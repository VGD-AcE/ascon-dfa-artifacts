#!/usr/bin/env python3
from __future__ import annotations
import argparse
import csv
from pathlib import Path

EXPECTED_LATENCY = {
    "baseline": 74,
    "snapshot": 75,
    "offline_f4": 109,
    "online_f8": 547,
}


def load(path: Path) -> list[dict[str, str]]:
    with path.open(newline="", encoding="utf-8") as handle:
        return list(csv.DictReader(handle))


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--outputs", type=Path, required=True)
    parser.add_argument("--report", type=Path, required=True)
    args = parser.parse_args()

    data = {}
    for design in EXPECTED_LATENCY:
        path = args.outputs / f"{design}_total.csv"
        if not path.is_file():
            raise SystemExit(f"Missing output CSV: {path}")
        data[design] = load(path)

    counts = {k: len(v) for k, v in data.items()}
    if len(set(counts.values())) != 1:
        raise SystemExit(f"Vector-count mismatch: {counts}")

    failures: list[str] = []
    for design, rows in data.items():
        for row in rows:
            if int(row["latency_cycles"]) != EXPECTED_LATENCY[design]:
                failures.append(
                    f"{design} vector {row['vector']} latency "
                    f"{row['latency_cycles']} != {EXPECTED_LATENCY[design]}"
                )

    for index in range(next(iter(counts.values()))):
        reference = data["baseline"][index]
        for design in ["snapshot", "offline_f4", "online_f8"]:
            row = data[design][index]
            if row["ct"].lower() != reference["ct"].lower():
                failures.append(f"vector {index}: {design} ciphertext differs from baseline")
            if row["tag"].lower() != reference["tag"].lower():
                failures.append(f"vector {index}: {design} tag differs from baseline")

    lines = [
        "# Gate-Level Functional Cross-Check",
        "",
        f"Vectors compared per design: **{next(iter(counts.values()))}**",
        "",
        "| Design | Expected latency | Result |",
        "|---|---:|---|",
    ]
    for design, latency in EXPECTED_LATENCY.items():
        design_failures = [x for x in failures if design in x]
        status = "FAIL" if design_failures else "PASS"
        lines.append(f"| {design} | {latency} | {status} |")
    lines.extend([
        "",
        "Authorized Snapshot/IS-Lock ciphertext and tag values are compared against the Baseline for every deterministic workload vector.",
        "",
    ])
    if failures:
        lines.append("## Failures")
        lines.extend(f"- {item}" for item in failures)
    else:
        lines.append("Overall result: **PASS**")

    args.report.parent.mkdir(parents=True, exist_ok=True)
    args.report.write_text("\n".join(lines) + "\n", encoding="utf-8")
    if failures:
        print("\n".join(failures))
        return 1
    print("FUNCTIONAL_CROSSCHECK_OK")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
