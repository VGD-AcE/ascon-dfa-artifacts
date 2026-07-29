# Interpretation Limits

1. FPGA WNS values are out-of-context synthesis results, not routed FPGA or board timing.
2. ASIC area and timing use SKY130HD TT, 25 °C, 1.8 V and do not constitute all-PVT signoff.
3. Power uses eight deterministic authorized vectors and zero-delay final-netlist VCD activity. It is a workload-annotated post-route estimate, not a silicon measurement, and omits delay-induced glitches.
4. The eight vectors provide a reproducible cross-design workload but do not represent every input distribution.
5. Offline Folded-4 excludes external `H/H^-1` generation, secure storage, and provisioning; its reported cost is core-only.
6. Online Folded-8 includes internal PRESENT-based generation, rejection sampling, Fisher--Yates construction, `H/H^-1` storage, and folded permutation application.
7. The trusted-boundary campaigns use fixed inputs and scan only the documented RTL locations and times. They do not establish physical injection feasibility or probability.
8. Snapshot one-sided faults do not release a faulty output in the evaluated campaign; matched and data-control faults can invalidate that guarantee.
9. Online Folded-8 domain-control faults can produce a standard-domain bypass or leave an authorized execution locked; table-entry, generation-flow, and PRG-state faults can produce output errors or lock-domain variations.
10. No unconditional claim is made against arbitrary multiple faults, physical laser/EM/voltage/clock injection, SDF glitches, or layout-dependent coupling.
