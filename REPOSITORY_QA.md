# Repository Quality Checks

- Section VI and Section VII have dedicated entry pages.
- Documentation uses the same fault-class and outcome terminology as the manuscript.
- IS-Lock implementation evidence is POST-S-BOX only.
- Runtime-power tables use the eight-vector VCD-annotated results; default-activity power is identified only as a diagnostic control.
- Per-vector outputs and concise power-report extracts are retained under `asic_evidence/workload_annotated_power/raw_reports/`.
- Large raw VCDs are excluded under the repository size budget and can be regenerated with the included scripts.
- Snapshot counts are derived as `5×320`, `3×320`, and `4×320`.
- Online Folded-8 counts are derived as `2 + 4 + (32+32) + (5×2+5×2+5) + (5×2) = 105`.
- No private home path, hostname, personal email address, ODB, GDS, SPEF, or large raw VCD is included.
- Repository-wide SHA-256 verification covers every retained file except the manifest itself.
