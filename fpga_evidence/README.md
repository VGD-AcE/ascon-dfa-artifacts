# FPGA Evidence

This directory archives the report pairs behind the nine reported FPGA configurations. The intent is report-level verification: a reader can check each top-level LUT/FF total and 100-MHz WNS without opening a Vivado project.

## Method and scope

- Tool: Vivado 2025.2.
- Device: Kintex-7 `xc7k160tfbg484-1`.
- Design state: out-of-context `Synthesized`.
- Constraint: 10 ns internal clock (100 MHz).
- Retained per configuration: one utilization report and one timing-summary report.
- Throughput basis: fixed 256-bit plaintext at 100 MHz, calculated as `256 × 100 MHz / latency_cycles`.
- Not claimed: routed FPGA implementation, bitstream success, board-level I/O timing, silicon measurement, or FPGA power comparison.

## Vivado top-level name mapping

For IS-Lock only, the retained Vivado top-level tokens map to the manuscript terminology as follows:

| Retained Vivado token | Manuscript meaning |
|---|---|
| `full` | online generation |
| `online` | offline/precomputed H/H^-1 |


## Complete retained results

| Configuration | H setting | LUTs | LUT Δ vs. base | FFs | WNS (ns) | Cycles | Throughput (Mb/s) |
|---|---|---:|---:|---:|---:|---:|---:|
| [Baseline](configurations/baseline/) | Not applicable | 1,406 | 0.00% | 858 | 7.308 | 74 | 345.95 |
| [Recommended Snapshot](configurations/snapshot/) | Not applicable | 1,656 | 17.78% | 1,311 | 5.207 | 75 | 341.33 |
| [Full-Snapshot](configurations/full_snapshot/) | Not applicable | 1,898 | 34.99% | 1,510 | 5.082 | 76 | 336.84 |
| [Inverse-Full-Snapshot](configurations/inverse_full_snapshot/) | Not applicable | 3,851 | 173.90% | 1,832 | 1.997 | 76 | 336.84 |
| [POST-S-BOX Folded-8 online](configurations/post_f8_online_shared_h/) | Default shared-H setting: the 64 locations use the same H | 5,329 | 279.02% | 1,481 | 6.234 | 547 | 46.80 |
| [POST-S-BOX Folded-8 offline/precomputed](configurations/post_f8_offline_shared_h/) | Default shared-H setting: the 64 locations use the same H | 4,050 | 188.05% | 858 | 6.184 | 93 | 275.27 |
| [POST-S-BOX Folded-8 offline/precomputed (64 distinct H)](configurations/post_f8_offline_64_distinct_h/) | 64 different H transforms | 9,038 | 542.82% | 876 | 6.051 | 93 | 275.27 |
| [POST-S-BOX Folded-4 offline/precomputed](configurations/post_f4_offline_shared_h/) | Shared H | 3,828 | 172.26% | 864 | 6.047 | 109 | 234.86 |
| [POST-S-BOX Folded-2 offline/precomputed](configurations/post_f2_offline_shared_h/) | Shared H | 3,926 | 179.23% | 872 | 5.280 | 141 | 181.56 |

## Main comparisons

- Recommended Snapshot increases LUTs by 17.78% and latency by one cycle relative to Baseline.
- Full-Snapshot adds another 242 LUTs over Recommended Snapshot, while Inverse-Full-Snapshot reaches 3,851 LUTs at the same 76-cycle latency.
- Shared-H Folded-8 offline uses 4,050 LUTs; 64-distinct-H Folded-8 offline uses 9,038 LUTs at the same 93-cycle latency. This is a 123.16% LUT increase with only a 2.10% FF increase.
- Folded-4 offline is the minimum-LUT retained POST-S-BOX configuration (3,828 LUTs). Folded-2 has more cycles and slightly more LUTs in this realization.
- Online Folded-8 has the largest latency because the online generation flow is included.

## Files

- `configuration_manifest.csv`: manuscript-facing configuration names, retained Vivado design identifiers, metrics, and exact repository report paths.
- `configurations/README.md`: directory-level map.
- `configurations/<configuration>/README.md`: explanation and result analysis for each row.
- `configurations/<configuration>/reports/`: Vivado report filenames.
