# Supplementary Artifacts for Ascon DFA Countermeasures

This anonymous repository contains FPGA synthesis evidence, routed SKY130HD implementation evidence, workload-annotated runtime-power results, clean functional checks, and trusted-boundary RTL fault campaigns.

## Manuscript entry points

- [Section VI: Hardware and Cost Evaluation](SECTION_VI_HARDWARE_EVALUATION.md)
- [Section VII: Trusted-Boundary Fault Evaluation](SECTION_VII_TRUSTED_BOUNDARY_EVALUATION.md)

## Results at a glance

### FPGA synthesis

Vivado 2025.2, Kintex-7 `xc7k160tfbg484-1`, out-of-context synthesis, 10 ns clock constraint.

| Configuration | LUTs | FFs | Cycles | Throughput |
|---|---:|---:|---:|---:|
| Baseline | 1,406 | 858 | 74 | 345.95 Mb/s |
| Recommended Snapshot | 1,656 | 1,311 | 75 | 341.33 Mb/s |
| POST-S-BOX Offline Folded-4 | 3,828 | 864 | 109 | 234.86 Mb/s |
| POST-S-BOX Online Folded-8 | 5,329 | 1,481 | 547 | 46.80 Mb/s |

### ASIC implementation and workload-annotated power

OpenROAD Flow Scripts, SKY130HD TT, 25 °C, 1.8 V, 100 MHz.

| Design | Final cell area | Setup/Hold WNS | Eight-vector power | Energy/vector |
|---|---:|---:|---:|---:|
| Baseline | 88,980.3 µm² | 4.897 / 0.281 ns | 16.50 mW | 12.5606 nJ |
| Recommended Snapshot | 111,562 µm² | 3.032 / 0.344 ns | 20.80 mW | 16.0420 nJ |
| POST-S-BOX Offline Folded-4 | 133,994 µm² | 2.036 / 0.300 ns | 21.10 mW | 23.2364 nJ |
| POST-S-BOX Online Folded-8 | 192,825 µm² | 2.477 / 0.277 ns | 18.70 mW | 89.9938 nJ |

All four routed designs have zero route DRC violations and zero antenna violations. Power values are zero-delay final-netlist VCD-annotated post-route estimates, not silicon measurements. Annotation coverage exceeds 99.6% for every design.

### Snapshot trusted-boundary campaign

- **One-sided faults**: 1,600 trials; no faulty output released.
- **Matched faults**: 960 trials; 738 faulty outputs released.
- **Data-control faults**: 1,280 trials; 512 faulty outputs released.

### Online Folded-8 trusted-boundary campaign

- **Domain-control faults**: 4 trials; 3 standard-domain bypasses and 1 authorized path locked.
- **Table-entry faults**: 64 trials; mainly authorized output errors or lock-domain variations.
- **Generation-flow faults**: 25 trials; authorized output errors, lock-domain variations, or unchanged outputs.
- **PRG-state faults**: 10 trials; authorized outputs remain unchanged and unauthorized outputs vary within the lock domain.

## Repository map

- `fpga_evidence/`: synthesis reports and configuration explanations.
- `asic_evidence/designs/`: RTL, constraints, routed reports, final netlists, and per-design summaries.
- `asic_evidence/workload_annotated_power/`: power method, results, retained records, and reproduction scripts.
- `functional_evidence/`: clean functional records.
- `trusted_boundary_fault_campaigns/`: complete fault definitions, RTL, testbenches, raw CSVs, logs, scripts, and results.
- `machine_readable/`: consolidated CSV and JSON tables.
- `environment/`: tool and operating conditions.
- `checksums/`: repository-wide SHA-256 manifest.

## Interpretation limits

The repository contains deterministic RTL simulation and pre-silicon implementation evidence. It does not establish physical fault-injection feasibility, silicon power measurement, SDF glitch-aware power, all-PVT signoff, or unconditional resistance to arbitrary multiple faults. See `LIMITATIONS.md`.
