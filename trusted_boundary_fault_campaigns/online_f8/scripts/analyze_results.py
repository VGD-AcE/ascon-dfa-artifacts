#!/usr/bin/env python3
"""Analyze the Online Folded-8 trusted-boundary fault campaign."""
from __future__ import annotations

import csv
import sys
from collections import Counter, defaultdict
from pathlib import Path

CAMPAIGN = {
    0: "CLEAN",
    1: "DOMAIN_CONTROL",
    2: "TABLE_ENTRY",
    3: "GENERATION_FLOW",
    4: "PRG_STATE",
}
CORE = {
    0: "NONE",
    1: "AUTH_FORCE_PASS",
    2: "AUTH_FORCE_FAIL",
    3: "SKIP_H",
    4: "FORCE_HINV",
    5: "H_ENTRY_FLIP",
    6: "HINV_ENTRY_FLIP",
}
GEN = {
    0: "NONE",
    1: "PREMATURE_DONE",
    2: "SKIP_SWAP1",
    3: "SKIP_INV_WRITE",
    4: "PRG_BITFLIP",
}
OUTCOME = {
    0: "UNCHANGED_OUTPUT",
    1: "STANDARD_DOMAIN_BYPASS",
    2: "AUTHORIZED_PATH_LOCKED",
    3: "AUTHORIZED_OUTPUT_ERROR",
    4: "LOCK_DOMAIN_VARIATION",
    5: "TIMEOUT_NO_OUTPUT",
    6: "UNKNOWN_X",
}


def as_int(row: dict[str, str], key: str) -> int:
    return int(row[key], 0)


def target_name(row: dict[str, str]) -> str:
    core = CORE[as_int(row, "core_mode")]
    return core if core != "NONE" else GEN[as_int(row, "gen_mode")]


def write_csv(path: Path, fields: list[str], rows: list[dict[str, object]]) -> None:
    with path.open("w", newline="") as fh:
        writer = csv.DictWriter(fh, fieldnames=fields)
        writer.writeheader()
        writer.writerows(rows)


def main() -> int:
    if len(sys.argv) not in (2, 3):
        print("usage: analyze_results.py RESULTS.csv [OUTPUT_DIR]", file=sys.stderr)
        return 2
    input_path = Path(sys.argv[1]).resolve()
    output_dir = Path(sys.argv[2]).resolve() if len(sys.argv) == 3 else input_path.parent / "analysis"
    output_dir.mkdir(parents=True, exist_ok=True)

    with input_path.open(newline="") as fh:
        rows = list(csv.DictReader(fh))
    if not rows:
        raise SystemExit("ERROR: result CSV is empty")

    for row in rows:
        row["campaign_name"] = CAMPAIGN[as_int(row, "campaign")]
        row["target_name"] = target_name(row)
        row["path_name"] = "AUTHORIZED" if as_int(row, "authorized") else "UNAUTHORIZED"
        row["outcome_name"] = OUTCOME[as_int(row, "outcome")]

    table_entries = sum(1 for r in rows if r["campaign_name"] == "TABLE_ENTRY" and r["target_name"] == "H_ENTRY_FLIP")
    gen_points = sum(1 for r in rows if r["campaign_name"] == "GENERATION_FLOW" and r["target_name"] == "SKIP_INV_WRITE")
    expected = 2 + 4 + 2 * table_entries + 7 * gen_points
    if len(rows) != expected:
        raise SystemExit(f"ERROR: expected {expected} rows, found {len(rows)}")

    clean = [r for r in rows if r["campaign_name"] == "CLEAN"]
    if len(clean) != 2 or any(as_int(r, "outcome") != 0 for r in clean):
        raise SystemExit("ERROR: clean references failed")
    if any(as_int(r, "ref_latency") != 547 for r in rows):
        raise SystemExit("ERROR: reference latency changed")
    if any(as_int(r, "h_bijective") != 1 or as_int(r, "h_inverse_ok") != 1 for r in clean):
        raise SystemExit("ERROR: clean H/H^-1 integrity failed")
    core_faults = [r for r in rows if as_int(r, "core_mode") != 0]
    gen_faults = [r for r in rows if as_int(r, "gen_mode") != 0]
    if any(as_int(r, "core_fired") != 1 for r in core_faults):
        raise SystemExit("ERROR: a domain/table fault did not fire")
    if any(as_int(r, "gen_fired") != 1 for r in gen_faults):
        raise SystemExit("ERROR: a generator fault did not fire")

    by_campaign: dict[str, list[dict[str, str]]] = defaultdict(list)
    by_target: dict[tuple[str, str, str], list[dict[str, str]]] = defaultdict(list)
    for r in rows:
        by_campaign[r["campaign_name"]].append(r)
        by_target[(r["campaign_name"], r["target_name"], r["path_name"])].append(r)

    outcome_names = list(OUTCOME.values())
    campaign_rows: list[dict[str, object]] = []
    for name in CAMPAIGN.values():
        group = by_campaign.get(name, [])
        if not group: continue
        counts = Counter(r["outcome_name"] for r in group)
        record: dict[str, object] = {"campaign": name, "trials": len(group)}
        for outcome in outcome_names:
            record[outcome.lower()] = counts[outcome]
        record["invalid_h"] = sum(as_int(r, "h_bijective") == 0 for r in group)
        record["inverse_failure"] = sum(as_int(r, "h_inverse_ok") == 0 for r in group)
        campaign_rows.append(record)

    target_rows: list[dict[str, object]] = []
    for (campaign, target, path), group in sorted(by_target.items(), key=lambda x: (list(CAMPAIGN.values()).index(x[0][0]), x[0][1], x[0][2])):
        counts = Counter(r["outcome_name"] for r in group)
        record: dict[str, object] = {"campaign": campaign, "target": target, "path": path, "trials": len(group)}
        for outcome in outcome_names:
            record[outcome.lower()] = counts[outcome]
        record.update({
            "invalid_h": sum(as_int(r, "h_bijective") == 0 for r in group),
            "inverse_failure": sum(as_int(r, "h_inverse_ok") == 0 for r in group),
            "min_fi_latency": min(as_int(r, "fi_latency") for r in group),
            "max_fi_latency": max(as_int(r, "fi_latency") for r in group),
        })
        target_rows.append(record)

    campaign_fields = ["campaign", "trials", *[n.lower() for n in outcome_names], "invalid_h", "inverse_failure"]
    target_fields = ["campaign", "target", "path", "trials", *[n.lower() for n in outcome_names], "invalid_h", "inverse_failure", "min_fi_latency", "max_fi_latency"]
    write_csv(output_dir / "campaign_summary.csv", campaign_fields, campaign_rows)
    write_csv(output_dir / "target_summary.csv", target_fields, target_rows)

    problem = [r for r in rows if r["outcome_name"] not in {"UNCHANGED_OUTPUT", "LOCK_DOMAIN_VARIATION"}]
    write_csv(output_dir / "problem_trials.csv", list(rows[0].keys()), problem)

    lines = [
        "# Online Folded-8 Trusted-Boundary Fault Campaign", "", f"Input: `{input_path.name}`", "",
        "## Campaign-level results", "",
        "| Fault class | Trials | Unchanged output | Standard-domain bypass | Authorized path locked | Authorized output error | Lock-domain variation |",
        "|---|---:|---:|---:|---:|---:|---:|",
    ]
    for r in campaign_rows:
        lines.append(
            f"| {r['campaign']} | {r['trials']} | {r['unchanged_output']} | {r['standard_domain_bypass']} | "
            f"{r['authorized_path_locked']} | {r['authorized_output_error']} | {r['lock_domain_variation']} |"
        )
    lines += [
        "", "## Class definitions", "",
        "- `DOMAIN_CONTROL`: force authorization, skip `H`, or force `H^-1`.",
        "- `TABLE_ENTRY`: flip one selected output bit in one runtime `H` or `H^-1` entry.",
        "- `GENERATION_FLOW`: terminate generation early, skip the second Fisher--Yates write, or skip one inverse-table write.",
        "- `PRG_STATE`: flip one selected bit of the internal PRESENT state during one selected generator round.",
        "", "## Integrity checks", "",
        "PASS: clean equivalence, 547-cycle reference latency, fault-trigger records, and row counts are consistent.", "",
    ]
    (output_dir / "SUMMARY.md").write_text("\n".join(lines))

    totals = Counter(r["outcome_name"] for r in rows)
    text = (
        f"Total trials: {len(rows)}\n"
        f"Unchanged output: {totals['UNCHANGED_OUTPUT']}\n"
        f"Standard-domain bypass: {totals['STANDARD_DOMAIN_BYPASS']}\n"
        f"Authorized path locked: {totals['AUTHORIZED_PATH_LOCKED']}\n"
        f"Authorized output error: {totals['AUTHORIZED_OUTPUT_ERROR']}\n"
        f"Lock-domain variation: {totals['LOCK_DOMAIN_VARIATION']}\n"
    )
    (output_dir / "campaign_numbers.txt").write_text(text)

    print("ANALYSIS_INTEGRITY_OK")
    print(f"Rows: {len(rows)}")
    print(f"Output: {output_dir}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
