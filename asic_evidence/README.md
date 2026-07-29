# ASIC Evidence

The four designs were routed with OpenROAD Flow Scripts using SKY130HD at TT, 25 °C, 1.8 V, and a 10-ns clock target. Per-design directories retain RTL, constraints, final netlists, implementation logs, timing reports, route checks, and layout images.

Cross-design runtime power is reported from the final eight-vector VCD-annotated experiment under `workload_annotated_power/`. Default-activity values present in each tool-generated `6_finish.rpt` are retained only as diagnostic controls.

| Design | Final cell area | Area Δ | Setup/Hold WNS | VCD total power | Energy/vector |
|---|---:|---:|---:|---:|---:|
| Baseline | 88,980.3 µm² | — | 4.897 / 0.281 ns | 16.50 mW | 12.5606 nJ |
| Recommended Snapshot | 111,562 µm² | +25.38% | 3.032 / 0.344 ns | 20.80 mW | 16.0420 nJ |
| POST-S-BOX Offline Folded-4 | 133,994 µm² | +50.59% | 2.036 / 0.300 ns | 21.10 mW | 23.2364 nJ |
| POST-S-BOX Online Folded-8 | 192,825 µm² | +116.71% | 2.477 / 0.277 ns | 18.70 mW | 89.9938 nJ |

Offline Folded-4 excludes external H/H^-1 generation and secure provisioning. Online Folded-8 includes internal PRESENT-based generation, rejection sampling, Fisher–Yates construction, and table storage.
