# Section VII: Trusted-Boundary Fault Evaluation

This page indexes the RTL fault campaigns that target Snapshot and Online Folded-8 IS-Lock protection components.

## Snapshot

Start with [`trusted_boundary_fault_campaigns/snapshot/README.md`](trusted_boundary_fault_campaigns/snapshot/README.md).

The campaign contains one clean reference and 3,840 faulted executions:

- **One-sided faults**: one bit is corrupted in exactly one main-path, checkpoint, or replay state; 1,600 trials.
- **Matched faults**: the same bit corruption affects corresponding main-path and replay states; 960 trials.
- **Data-control faults**: a main round-12 state-bit fault is combined with one comparison, rejection, replay, or output-gating fault; 1,280 trials.

The complete CSV, log, derived summaries, reference RTL, simulation-only fault RTL, testbench, and run scripts are under [`trusted_boundary_fault_campaigns/snapshot/`](trusted_boundary_fault_campaigns/snapshot/).

## Online Folded-8 IS-Lock

Start with [`trusted_boundary_fault_campaigns/online_f8/README.md`](trusted_boundary_fault_campaigns/online_f8/README.md).

The campaign contains two clean references and 103 faulted executions:

- **Domain-control faults**: force authorization, skip `H`, or force `H^-1`; 4 trials.
- **Table-entry faults**: corrupt one selected output bit in one runtime `H` or `H^-1` table entry; 64 trials.
- **Generation-flow faults**: terminate generation early, skip the second Fisher--Yates write, or skip one inverse-table write; 25 trials.
- **PRG-state faults**: flip one selected internal PRESENT-state bit during one selected generator round; 10 trials.

The complete CSV, log, derived summaries, reference RTL, simulation-only fault RTL, testbench, and run scripts are under [`trusted_boundary_fault_campaigns/online_f8/`](trusted_boundary_fault_campaigns/online_f8/).

## Scope

These are deterministic pre-silicon RTL evaluations of documented logical fault manifestations. They do not establish the physical feasibility, precision, or success probability of electromagnetic, laser, voltage-glitch, or clock-glitch injection.
