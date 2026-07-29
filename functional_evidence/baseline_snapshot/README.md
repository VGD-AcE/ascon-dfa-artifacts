# Baseline and Recommended Snapshot Functional Check

## Configurations

- Baseline Ascon-AEAD128.
- Recommended Snapshot: S10 checkpoint, forward replay of rounds 11–12, 128-bit Y3||Y4 projection.

## Observed result

- Baseline output equals the expected CT/TAG.
- Snapshot output equals the expected CT/TAG and equals Baseline.
- Snapshot clean execution has `reject=0`.
- Latency is 74 cycles for Baseline and 75 cycles for Snapshot.

## Files

- `logs/functional.log`: concise PASS record.
- `baseline_snapshot_recommended.vcd`: compact waveform.
- `rtl/`: functional RTL used by the check.
- `tb/`: testbench.
- `environment/tool_environment.txt`: retained simulator environment output.

This is a clean equivalence/latency check, not a fault campaign.
