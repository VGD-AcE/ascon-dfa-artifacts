# Four-Design ASIC Summary

Technology: SKY130HD, TT, 25 °C, 1.8 V, 100 MHz.

| Design | Area (µm²) | Area Δ | Gate-level cycles | VCD power (mW) | Energy/vector (nJ) |
|---|---:|---:|---:|---:|---:|
| Baseline | 88,980.3 | — | 74 | 16.50 | 12.5606 |
| Recommended Snapshot | 111,562 | +25.38% | 75 | 20.80 | 16.0420 |
| POST-S-BOX Offline Folded-4 | 133,994 | +50.59% | 108 | 21.10 | 23.2364 |
| POST-S-BOX Online Folded-8 | 192,825 | +116.71% | 464–525, avg. 479.125 | 18.70 | 89.9938 |

Power uses the common eight-vector zero-delay final-netlist VCD experiment. All annotation rates exceed 99.6%. The values are pre-silicon estimates, not measured silicon power.
