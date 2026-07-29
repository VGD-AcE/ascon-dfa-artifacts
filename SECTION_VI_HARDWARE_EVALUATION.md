# Section VI: Hardware and Cost Evaluation

This page indexes the artifacts supporting the FPGA, ASIC, runtime-power, and energy results.

## FPGA synthesis

- Start here: [`fpga_evidence/README.md`](fpga_evidence/README.md)
- Configuration manifest: [`fpga_evidence/configuration_manifest.csv`](fpga_evidence/configuration_manifest.csv)
- Per-configuration reports: [`fpga_evidence/configurations/`](fpga_evidence/configurations/)

## ASIC area and timing

- Start here: [`asic_evidence/README.md`](asic_evidence/README.md)
- Per-design RTL, constraints, reports, and routed results: [`asic_evidence/designs/`](asic_evidence/designs/)
- Consolidated summary: [`asic_evidence/SUMMARY.md`](asic_evidence/SUMMARY.md)

## Runtime power and per-operation energy

- Method and results: [`asic_evidence/workload_annotated_power/README.md`](asic_evidence/workload_annotated_power/README.md)
- Retained simulation and OpenROAD records: [`asic_evidence/workload_annotated_power/raw_reports/`](asic_evidence/workload_annotated_power/raw_reports/)
- Reproduction scripts: [`asic_evidence/workload_annotated_power/reproduction/`](asic_evidence/workload_annotated_power/reproduction/)
- Machine-readable results: [`asic_evidence/workload_annotated_power/results/`](asic_evidence/workload_annotated_power/results/)

## Functional and machine-readable records

- Clean functional checks: [`functional_evidence/`](functional_evidence/)
- Consolidated tables: [`machine_readable/`](machine_readable/)
- Tool and operating conditions: [`environment/`](environment/)

The reported power values are zero-delay final-netlist VCD-annotated post-route estimates, not silicon measurements.
