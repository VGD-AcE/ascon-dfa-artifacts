# Reproducibility Guide

## Integrity check

Run from the repository root:

```bash
sha256sum -c checksums/MANIFEST_SHA256.txt
```

## Section VI: workload-annotated power

Use `asic_evidence/workload_annotated_power/reproduction/ascon_activity_annotated_power_experiment/` inside an OpenROAD Flow Scripts `flow/` directory containing the four routed databases and parasitic files. The host requires Icarus Verilog; OpenROAD runs in the ORFS container.

The scripts simulate the four final netlists with the same eight deterministic authorized vectors, verify ciphertext and tag outputs, generate VCD activity, annotate the routed designs with the final SDC/SPEF/Liberty data, and produce power, latency, and energy summaries.

Large raw VCD files are not included. The retained records contain per-vector outputs, concise simulation transcripts, activity-annotation counts, and the accepted OpenROAD power values.

## Section VII: trusted-boundary fault campaigns

Both campaign directories contain reference RTL, simulation-only fault RTL, testbenches, `run_smoke.sh`, `run_full.sh`, raw CSV and log files, analysis scripts, and detailed fault definitions.

- Snapshot: 3,841 trials, classified as one-sided, matched, and data-control faults.
- Online Folded-8: 105 trials, classified as domain-control, table-entry, generation-flow, and PRG-state faults.

These are deterministic RTL experiments and do not model physical pulse shape, spatial location, precision, or injection probability.
