# Eight-Vector Post-Route Activity-Annotated Power Experiment

## Goal

Reproduce the final cross-design ASIC power table using the same eight deterministic authorized vectors for Baseline, Recommended Snapshot, POST-S-BOX Offline Folded-4, and POST-S-BOX Online Folded-8.

## Required environment

- OpenROAD Flow Scripts with the four final routed results available under the usual `results/sky130hd/<design>/base/` paths.
- Final routed ODB, SDC, and SPEF for each design.
- SKY130HD TT, 25 °C, 1.8 V Liberty model.
- Host Icarus Verilog and a functional SKY130HD cell model.
- OpenROAD in the ORFS container.

## Procedure

1. `scripts/00_preflight.sh` checks paths and tools.
2. `scripts/01_run_gate_level_simulations.sh --full` runs eight zero-delay final-netlist vectors, verifies outputs, and generates VCD activity under `tb_power/dut`.
3. `scripts/02_run_openroad_power.sh` imports each VCD into the corresponding routed design and reports activity annotation and power.
4. `scripts/03_analyze_results.sh` creates the comparison tables.
5. `scripts/04_package_results.sh` packages the generated local results.
6. `scripts/run_all.sh --full` runs the complete sequence.

## Acceptance conditions

- Eight output rows for every design.
- Identical ciphertext and tag across all four authorized designs for each vector.
- `reject=0` for Snapshot and `auth_valid=1` for both IS-Lock designs.
- No timeout or unknown output.
- Activity annotation above 99% for every design.

## Accepted reference values

| Design | Cycles | Total power | Energy/vector |
|---|---:|---:|---:|
| Baseline | 74 | 16.50 mW | 12.5606 nJ |
| Recommended Snapshot | 75 | 20.80 mW | 16.0420 nJ |
| POST-S-BOX Offline Folded-4 | 108 | 21.10 mW | 23.2364 nJ |
| POST-S-BOX Online Folded-8 | 464–525, average 479.125 | 18.70 mW | 89.9938 nJ |

The generated VCDs can exceed the repository size budget and are not stored in the repository package.
