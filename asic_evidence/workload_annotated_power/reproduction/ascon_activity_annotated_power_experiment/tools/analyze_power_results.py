#!/usr/bin/env python3
from __future__ import annotations
import argparse
import csv
import gzip
import json
import re
from pathlib import Path

TARGETS = [
    ("baseline_total", "Baseline", "baseline"),
    ("snapshot_total", "Snapshot", "snapshot"),
    ("offline_f4_total", "Offline Folded-4", "offline_f4"),
    ("online_f8_total", "Online Folded-8 total", "online_f8"),
    ("online_f8_hgen", "Online Folded-8 H-generation phase", "online_f8"),
    ("online_f8_crypto", "Online Folded-8 post-generation crypto phase", "online_f8"),
]

UNIT_SECONDS = {
    "s": 1.0,
    "ms": 1e-3,
    "us": 1e-6,
    "ns": 1e-9,
    "ps": 1e-12,
    "fs": 1e-15,
}


def parse_power(path: Path) -> dict[str, float]:
    text = path.read_text(encoding="utf-8", errors="ignore")
    for line in text.splitlines():
        if re.match(r"^\s*Total\s+", line):
            values = re.findall(r"[-+]?\d+(?:\.\d+)?(?:[eE][-+]?\d+)?", line)
            if len(values) >= 4:
                internal, switching, leakage, total = map(float, values[:4])
                return {
                    "internal_w": internal,
                    "switching_w": switching,
                    "leakage_w": leakage,
                    "total_w": total,
                }
    raise ValueError(f"Could not parse Total power row: {path}")


def parse_vcd_duration(path: Path) -> dict[str, float | str | int]:
    opener = gzip.open if path.suffix == ".gz" else open
    timescale_text = ""
    first_time = None
    last_time = None
    in_timescale = False
    with opener(path, "rt", encoding="utf-8", errors="ignore") as handle:
        for line in handle:
            stripped = line.strip()
            if stripped.startswith("$timescale"):
                in_timescale = True
                timescale_text += " " + stripped.replace("$timescale", "")
                if "$end" in stripped:
                    in_timescale = False
            elif in_timescale:
                timescale_text += " " + stripped
                if "$end" in stripped:
                    in_timescale = False
            if stripped.startswith("#") and stripped[1:].isdigit():
                value = int(stripped[1:])
                if first_time is None:
                    first_time = value
                last_time = value
    match = re.search(r"(\d+)\s*(fs|ps|ns|us|ms|s)", timescale_text)
    if not match:
        raise ValueError(f"Could not parse VCD timescale from {path}: {timescale_text!r}")
    if first_time is None or last_time is None or last_time <= first_time:
        raise ValueError(f"Invalid VCD timestamp range in {path}")
    multiplier = int(match.group(1)) * UNIT_SECONDS[match.group(2)]
    duration_s = (last_time - first_time) * multiplier
    return {
        "timescale": f"{match.group(1)}{match.group(2)}",
        "first_timestamp": first_time,
        "last_timestamp": last_time,
        "duration_s": duration_s,
        "duration_ns": duration_s * 1e9,
    }


def annotation_summary(path: Path) -> str:
    text = path.read_text(encoding="utf-8", errors="ignore")
    useful = []
    for line in text.splitlines():
        if re.search(r"annotat|activity|pin|net", line, re.I):
            useful.append(line.strip())
    return " | ".join(useful[:8]) if useful else "See raw annotation report"


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--root", type=Path, required=True)
    args = parser.parse_args()
    root = args.root
    power_dir = root / "results" / "power"
    vcd_dir = root / "results" / "vcd"
    metadata = json.loads((root / "results" / "run_metadata.json").read_text(encoding="utf-8"))
    nvec_total = int(metadata["vectors_per_total_run"])

    rows: list[dict[str, object]] = []
    for target, display, design in TARGETS:
        annotated = parse_power(power_dir / f"{target}_annotated_power.rpt")
        vectorless = parse_power(power_dir / f"{target}_vectorless_control.rpt")
        duration = parse_vcd_duration(vcd_dir / f"{target}.vcd.gz")
        nvec = 1 if target.endswith("_hgen") or target.endswith("_crypto") else nvec_total
        energy_nj = annotated["total_w"] * float(duration["duration_s"]) * 1e9
        rows.append({
            "target": target,
            "display_name": display,
            "design": design,
            "transactions": nvec,
            "vcd_duration_ns": round(float(duration["duration_ns"]), 3),
            "annotated_internal_mw": annotated["internal_w"] * 1e3,
            "annotated_switching_mw": annotated["switching_w"] * 1e3,
            "annotated_leakage_mw": annotated["leakage_w"] * 1e3,
            "annotated_total_mw": annotated["total_w"] * 1e3,
            "vectorless_control_total_mw": vectorless["total_w"] * 1e3,
            "total_window_energy_nj": energy_nj,
            "energy_per_transaction_nj": energy_nj / nvec,
            "timescale": duration["timescale"],
            "activity_annotation_note": annotation_summary(
                power_dir / f"{target}_activity_annotation.rpt"
            ),
        })

    baseline = next(r for r in rows if r["target"] == "baseline_total")
    base_power = float(baseline["annotated_total_mw"])
    base_energy = float(baseline["energy_per_transaction_nj"])
    for row in rows:
        row["power_ratio_vs_baseline"] = float(row["annotated_total_mw"]) / base_power
        row["energy_ratio_vs_baseline"] = float(row["energy_per_transaction_nj"]) / base_energy

    summary_dir = root / "results" / "summary"
    summary_dir.mkdir(parents=True, exist_ok=True)
    csv_path = summary_dir / "activity_annotated_power_energy.csv"
    with csv_path.open("w", newline="", encoding="utf-8") as handle:
        writer = csv.DictWriter(handle, fieldnames=list(rows[0].keys()))
        writer.writeheader()
        writer.writerows(rows)

    json_path = summary_dir / "activity_annotated_power_energy.json"
    json_path.write_text(json.dumps(rows, indent=2) + "\n", encoding="utf-8")

    lines = [
        "# Activity-Annotated Post-Route Power and Energy",
        "",
        f"Common authorized workload vectors per full-design run: **{nvec_total}**.",
        "",
        "The VCDs are generated from the final standard-cell netlists with zero-delay gate-level simulation. OpenROAD loads the routed database, re-extracts parasitics, imports the VCD with scope `tb_power/dut`, and reports Liberty-based power.",
        "",
        "| Target | Transactions | VCD window (ns) | Internal (mW) | Switching (mW) | Leakage (mW) | Total (mW) | Energy/transaction (nJ) |",
        "|---|---:|---:|---:|---:|---:|---:|---:|",
    ]
    for row in rows:
        lines.append(
            f"| {row['display_name']} | {row['transactions']} | "
            f"{float(row['vcd_duration_ns']):.3f} | "
            f"{float(row['annotated_internal_mw']):.6f} | "
            f"{float(row['annotated_switching_mw']):.6f} | "
            f"{float(row['annotated_leakage_mw']):.6f} | "
            f"{float(row['annotated_total_mw']):.6f} | "
            f"{float(row['energy_per_transaction_nj']):.6f} |"
        )
    lines.extend([
        "",
        "## Interpretation boundary",
        "",
        "These results use a common deterministic workload and gate-level VCD activity, so they are more appropriate for cross-design runtime comparison than the earlier vectorless estimates. They remain pre-silicon estimates. The zero-delay gate simulation does not capture delay-induced glitches; silicon measurement or SDF-annotated activity would be required for a stronger physical-runtime claim.",
        "",
        "For Offline Folded-4, external H/Hinv generation, secure storage, and provisioning remain outside the measured core boundary. Online Folded-8 includes internal generation and is additionally split into H-generation and post-generation cryptographic phases.",
        "",
        "See each `*_activity_annotation.rpt` file before using the numbers in the manuscript. Low annotation coverage must be treated as a failed experiment rather than a valid result.",
    ])
    (summary_dir / "SUMMARY.md").write_text("\n".join(lines) + "\n", encoding="utf-8")

    print("POWER_RESULT_ANALYSIS_OK")
    print(csv_path)
    print(summary_dir / "SUMMARY.md")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
