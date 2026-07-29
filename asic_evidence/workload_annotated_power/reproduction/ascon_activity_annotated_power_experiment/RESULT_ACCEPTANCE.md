# Result Acceptance Checklist

A result is accepted only when all four final-netlist simulations produce the expected CT/TAG for all eight deterministic vectors, no X output or timeout occurs, and OpenROAD reports substantial VCD annotation. The accepted run annotated 99.62%–99.75% of reportable pins. The four designs must use the same vector sequence and the same TT, 25 °C, 1.8 V, 100-MHz conditions.

Offline Folded-4 must be identified as core-only because external H/H^-1 generation and provisioning are excluded. Online Folded-8 must be reported with its variable total and H-generation cycle ranges. Results must be described as zero-delay final-netlist VCD-annotated post-route estimates, not silicon measurements.
