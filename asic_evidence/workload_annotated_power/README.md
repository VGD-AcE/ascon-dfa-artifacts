# Eight-Vector Workload-Annotated ASIC Power

## Purpose and method

Default OpenROAD activity assumptions produced inconsistent cross-design estimates, especially for the serialized Online Folded-8 design. The accepted comparison therefore uses the same eight deterministic authorized vectors for all four final routed netlists.

Each design was simulated as a zero-delay post-route gate-level netlist. VCD activity was recorded under `tb_power/dut`, then imported into OpenROAD with the final routed database, SDC, SPEF, and SKY130HD TT, 25 °C, 1.8 V Liberty model at 100 MHz. Annotation coverage is above 99.6% for every design.

This is a workload-annotated post-route power estimate, not a silicon measurement. Zero-delay VCD does not include delay-induced glitches.

## Accepted results

| Design | Cycles | Annotation | Sequential | Combinational | Clock | Total power | Energy/vector |
|---|---:|---:|---:|---:|---:|---:|---:|
| Baseline | 74 | 99.7496% | 4.96 mW | 7.11 mW | 4.47 mW | 16.50 mW | 12.5606 nJ |
| Recommended Snapshot | 75 | 99.7069% | 6.71 mW | 7.39 mW | 6.66 mW | 20.80 mW | 16.0420 nJ |
| POST-S-BOX Offline Folded-4 | 108 | 99.6222% | 4.32 mW | 11.80 mW | 4.97 mW | 21.10 mW | 23.2364 nJ |
| POST-S-BOX Online Folded-8 | 464–525, average 479.125 | 99.6455% | 6.32 mW | 3.65 mW | 8.73 mW | 18.70 mW | 89.9938 nJ |

Online Folded-8 spends 371–432 cycles, average 386.125 cycles, generating `H/H^-1`. Its serialized execution limits average combinational activity, but the long generation time dominates energy per operation. Offline Folded-4 excludes external `H/H^-1` generation and secure provisioning.

## Evidence layout

- `raw_reports/README.md`: reader-readable explanation, per-vector outputs, simulation transcripts, OpenROAD report extracts, and VCD retention manifest.
- `results/`: consolidated text, CSV, and JSON tables used by the manuscript.
- `reproduction/ascon_activity_annotated_power_experiment/`: testbenches, deterministic vectors, OpenROAD scripts, acceptance checks, and analysis tools.

The default-activity values are retained only in `machine_readable/vectorless_power_diagnostic.csv` and must not be used for the cross-design workload comparison.
