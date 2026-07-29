# Functional Evidence

These directories contain clean RTL and gate-level functional checks. The common eight-vector final-netlist functional check used for power is documented under `asic_evidence/workload_annotated_power/`.

| Directory | Functional evidence | Workload-power relation |
|---|---|---|
| `baseline_snapshot/` | Baseline 74 cycles; Snapshot 75 cycles; expected CT/TAG and Snapshot `reject=0` | The same cycle counts occur for all eight vectors |
| `offline_f4/` | Authorized and incorrect-credential checks; 109-cycle interface count | The gate-level power testbench observes 108 start-to-done cycles and the expected authorized CT/TAG |
| `online_f8/` | A 547-cycle fixed-input clean check and VCD | Eight authorized gate-level workload vectors complete in 464–525 cycles, average 479.125 |

The cycle-count difference for Offline Folded-4 follows the counting boundary. Online Folded-8 latency varies because of rejection sampling. These records are not physical fault-injection or silicon-power evidence.
