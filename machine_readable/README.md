# Machine-Readable Tables

| File | Contents |
|---|---|
| `fpga_summary.csv` | Retained POST-S-BOX FPGA synthesis configurations and report mapping. |
| `asic_summary.csv` / `.json` | Four-design area, timing, final gate-level cycles, VCD annotation, workload power, energy, routing checks, and retained vectorless control. |
| `model_energy.csv` | Final eight-vector workload-annotated power and energy values. |
| `vectorless_power_diagnostic.csv` | OpenROAD default-activity values retained as diagnostic controls. |

The manuscript runtime-power comparison must use the VCD fields, not the vectorless control fields.
