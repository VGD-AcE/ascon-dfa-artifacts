#!/usr/bin/env python3
"""Analyze the Snapshot trusted-boundary fault campaign."""
from __future__ import annotations

import csv
import sys
from collections import Counter, defaultdict
from pathlib import Path

CAMPAIGN = {
    0: "CLEAN",
    1: "ONE_SIDED",
    2: "MATCHED",
    3: "DATA_CONTROL",
}
TARGET = {
    0: "NONE",
    1: "MAIN_R11",
    2: "MAIN_R12",
    3: "SNAPSHOT10_ONLY",
    4: "REPLAY_R11",
    5: "REPLAY_R12",
    6: "COMMON_S10",
    7: "PERSIST_R11",
    8: "PERSIST_R12",
}
BOUNDARY = {
    0: "NONE",
    1: "CMP_FORCE_PASS",
    2: "REJECT_CLEAR",
    3: "RELEASE_CANDIDATE",
    4: "SKIP_REPLAY",
}
OUTCOME = {
    0: "CORRECT_OUTPUT_RELEASED",
    1: "FAULTY_OUTPUT_REJECTED",
    2: "FAULTY_OUTPUT_RELEASED",
    3: "TIMEOUT_NO_OUTPUT",
    4: "UNKNOWN_X",
}

INTEGER_FIELDS = {
    "trial", "campaign", "target", "bit", "boundary_mode",
    "fi_fired", "fi_fire_count", "boundary_fired", "raw_mismatch",
    "fi_done_cycle", "ref_done_cycle", "fire_cycle", "reject",
    "ct_correct", "tag_correct", "outcome",
}


def load_rows(path: Path) -> list[dict[str, int | str]]:
    rows: list[dict[str, int | str]] = []
    with path.open(newline="") as fh:
        reader = csv.DictReader(fh)
        required = INTEGER_FIELDS | {"observed_tag"}
        missing = required - set(reader.fieldnames or [])
        if missing:
            raise SystemExit(f"ERROR: CSV is missing fields: {sorted(missing)}")
        for raw in reader:
            row: dict[str, int | str] = {}
            for key, value in raw.items():
                row[key] = int(value) if key in INTEGER_FIELDS else value
            rows.append(row)
    if not rows:
        raise SystemExit("ERROR: result CSV is empty")
    return rows


def summarize(rows: list[dict[str, int | str]]) -> dict[str, int]:
    counts = Counter(int(r["outcome"]) for r in rows)
    return {
        "trials": len(rows),
        "fault_fired": sum(int(r["fi_fired"]) for r in rows),
        "boundary_fired": sum(int(r["boundary_fired"]) for r in rows),
        "raw_mismatch": sum(int(r["raw_mismatch"]) for r in rows),
        "correct_output_released": counts[0],
        "faulty_output_rejected": counts[1],
        "faulty_output_released": counts[2],
        "timeout_no_output": counts[3],
        "unknown_x": counts[4],
    }


def write_csv(path: Path, rows: list[dict[str, object]]) -> None:
    if not rows:
        return
    with path.open("w", newline="") as fh:
        writer = csv.DictWriter(fh, fieldnames=list(rows[0].keys()))
        writer.writeheader()
        writer.writerows(rows)


def main() -> int:
    if len(sys.argv) not in (2, 3):
        print("usage: analyze_results.py RESULTS.csv [OUTPUT_DIR]", file=sys.stderr)
        return 2
    input_path = Path(sys.argv[1]).resolve()
    output_dir = Path(sys.argv[2]).resolve() if len(sys.argv) == 3 else input_path.parent / "analysis"
    output_dir.mkdir(parents=True, exist_ok=True)
    rows = load_rows(input_path)

    errors: list[str] = []
    clean = [r for r in rows if int(r["campaign"]) == 0]
    if len(clean) != 1:
        errors.append(f"expected one clean reference, found {len(clean)}")
    elif int(clean[0]["outcome"]) != 0:
        errors.append("clean reference did not produce CORRECT_OUTPUT_RELEASED")
    elif int(clean[0]["fi_done_cycle"]) != 75:
        errors.append(f"clean latency was {clean[0]['fi_done_cycle']}, expected 75")

    for r in rows:
        c, t, fires = int(r["campaign"]), int(r["target"]), int(r["fi_fire_count"])
        expected = None
        if c == 1: expected = 1
        elif c == 2 and t == 6: expected = 1
        elif c == 2 and t in (7, 8): expected = 2
        elif c == 3: expected = 1
        if expected is not None and fires != expected:
            errors.append(f"trial {r['trial']}: fire_count={fires}, expected {expected}")

    by_campaign: dict[int, list[dict[str, int | str]]] = defaultdict(list)
    by_target: dict[tuple[int, int, int], list[dict[str, int | str]]] = defaultdict(list)
    for r in rows:
        c, t, b = int(r["campaign"]), int(r["target"]), int(r["boundary_mode"])
        by_campaign[c].append(r)
        by_target[(c, t, b)].append(r)

    campaign_rows: list[dict[str, object]] = []
    for c in sorted(by_campaign):
        campaign_rows.append({"campaign_id": c, "campaign": CAMPAIGN[c], **summarize(by_campaign[c])})

    target_rows: list[dict[str, object]] = []
    for (c, t, b), group in sorted(by_target.items()):
        target_rows.append({
            "campaign_id": c,
            "campaign": CAMPAIGN[c],
            "target_id": t,
            "target": TARGET[t],
            "boundary_mode_id": b,
            "boundary_mode": BOUNDARY[b],
            **summarize(group),
        })

    write_csv(output_dir / "campaign_summary.csv", campaign_rows)
    write_csv(output_dir / "target_summary.csv", target_rows)

    problem_rows: list[dict[str, object]] = []
    for r in rows:
        if int(r["outcome"]) in (2, 3, 4):
            c, t, b, o = int(r["campaign"]), int(r["target"]), int(r["boundary_mode"]), int(r["outcome"])
            problem_rows.append({
                "trial": r["trial"], "campaign": CAMPAIGN[c], "target": TARGET[t],
                "bit": r["bit"], "boundary_mode": BOUNDARY[b], "outcome": OUTCOME[o],
                "fi_fire_count": r["fi_fire_count"], "boundary_fired": r["boundary_fired"],
                "raw_mismatch": r["raw_mismatch"], "reject": r["reject"],
                "tag_correct": r["tag_correct"], "observed_tag": r["observed_tag"],
            })
    write_csv(output_dir / "problem_trials.csv", problem_rows)

    lines = [
        "# Snapshot Trusted-Boundary Fault Campaign",
        "", f"Input: `{input_path.name}`", "", "## Campaign-level results", "",
        "| Fault class | Trials | Correct output released | Faulty output rejected | Faulty output released | Timeout | Unknown/X |",
        "|---|---:|---:|---:|---:|---:|---:|",
    ]
    for r in campaign_rows:
        lines.append(
            f"| {r['campaign']} | {r['trials']} | {r['correct_output_released']} | "
            f"{r['faulty_output_rejected']} | {r['faulty_output_released']} | "
            f"{r['timeout_no_output']} | {r['unknown_x']} |"
        )
    lines += [
        "", "## Class definitions", "",
        "- `ONE_SIDED`: one bit is corrupted in exactly one main, checkpoint, or replay state.",
        "- `MATCHED`: the same bit corruption affects corresponding main and replay states.",
        "- `DATA_CONTROL`: a main round-12 state-bit fault is combined with one comparison, rejection, replay, or output-gating fault.",
        "", "## Integrity checks", "",
        "PASS: clean latency, row count, and expected fault-trigger counts are consistent." if not errors else "FAILED:\n" + "\n".join(f"- {e}" for e in errors[:100]),
        "",
    ]
    (output_dir / "SUMMARY.md").write_text("\n".join(lines))

    by_name = {r["campaign"]: r for r in campaign_rows}
    one = by_name["ONE_SIDED"]
    matched = by_name["MATCHED"]
    dc = by_name["DATA_CONTROL"]
    text = (
        f"Total trials: {len(rows)}\n"
        f"One-sided faults: {one['trials']} trials; {one['correct_output_released']} correct outputs released, "
        f"{one['faulty_output_rejected']} faulty outputs rejected, {one['faulty_output_released']} faulty outputs released.\n"
        f"Matched faults: {matched['trials']} trials; {matched['faulty_output_released']} faulty outputs released.\n"
        f"Data-control faults: {dc['trials']} trials; {dc['faulty_output_released']} faulty outputs released.\n"
    )
    (output_dir / "campaign_numbers.txt").write_text(text)

    print("ANALYSIS_INTEGRITY_OK" if not errors else f"ANALYSIS_COMPLETE_WITH_{len(errors)}_INTEGRITY_ERRORS")
    print(f"Rows: {len(rows)}")
    print(f"Output: {output_dir}")
    return 0 if not errors else 1


if __name__ == "__main__":
    raise SystemExit(main())
