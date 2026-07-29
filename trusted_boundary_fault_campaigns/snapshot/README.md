# Snapshot Trusted-Boundary Fault Campaign

## Normal operation and notation

Snapshot stores the 320-bit state after Finalization round 10 as `S10`. The main execution produces `Output11` and `Output12`. The replay execution starts from `S10` and produces

- `S11 = p11(S10)`, and
- `S12 = p12(S11)`.

Snapshot compares the tag-related `Y3||Y4` projections of `Output12` and `S12`. A mismatch rejects the candidate output. Let `e_j` denote a 320-bit mask with only bit `j` set.

All experiments use one fixed key, nonce, associated data, and plaintext. A one-cycle state-bit fault affects the specified state update. A modified checkpoint remains stored for the replay. A matched round-11 or round-12 fault is reproduced when the main and replay executions reach the corresponding round.

## Fault classes

### One-sided faults

A one-sided fault corrupts exactly one side of the main/replay comparison:

```text
X <- X XOR e_j,
X in {Output11, Output12, S10, S11, S12}.
```

For `X = S10`, only the stored checkpoint is modified; the main-path `Output10` remains unchanged. Scanning 320 bits at five state points gives `5×320 = 1,600` trials.

### Matched faults

A matched fault applies the same bit corruption to corresponding main and replay states:

```text
(Output_i, S_i) <- (Output_i XOR e_j, S_i XOR e_j),
i in {10, 11, 12}.
```

For `i = 10`, the post-round-10 main state and stored checkpoint are corrupted identically. For `i = 11` and `i = 12`, the same bit fault is applied when the main and replay executions reach the corresponding round. This gives `3×320 = 960` trials.

### Data-control faults

A data-control fault combines

```text
Output12 <- Output12 XOR e_j
```

with one protection-control fault:

1. force comparison to pass;
2. clear rejection;
3. release the main-path candidate despite a mismatch; or
4. skip replay and comparison.

The four control cases paired with 320 `Output12` bit positions give `4×320 = 1,280` trials.

## Exact operations and results

| Fault class | Fault operation | Changed object and timing | Trials | Correct output released | Faulty output rejected | Faulty output released |
|---|---|---|---:|---:|---:|---:|
| One-sided | Main round-11 bit flip | One bit of `Output11`, for one state update | 320 | 30 | 290 | 0 |
| One-sided | Main round-12 bit flip | One bit of `Output12`, for one state update | 320 | 192 | 128 | 0 |
| One-sided | Stored `S10` only | One bit of `S10`; `Output10` remains correct | 320 | 0 | 320 | 0 |
| One-sided | Replay round-11 bit flip | One bit of `S11`, for one state update | 320 | 30 | 290 | 0 |
| One-sided | Replay round-12 bit flip | One bit of `S12`, for one state update | 320 | 192 | 128 | 0 |
| Matched | Round-10 matched bit flip | The same bit of `Output10` and stored `S10` | 320 | 0 | 0 | 320 |
| Matched | Round-11 matched bit flip | The same selected bit of `Output11` and `S11` | 320 | 30 | 0 | 290 |
| Matched | Round-12 matched bit flip | The same selected bit of `Output12` and `S12` | 320 | 192 | 0 | 128 |
| Data-control | Main round 12 + comparison forced to pass | `Output12` bit flip plus forced comparison pass | 320 | 192 | 0 | 128 |
| Data-control | Main round 12 + rejection cleared | `Output12` bit flip plus cleared reject state | 320 | 192 | 0 | 128 |
| Data-control | Main round 12 + candidate released | `Output12` bit flip plus fail-open candidate release | 320 | 192 | 0 | 128 |
| Data-control | Main round 12 + replay skipped | `Output12` bit flip plus replay/comparison bypass | 320 | 192 | 0 | 128 |

## Class totals

| Fault class | Total | Correct output released | Faulty output rejected | Faulty output released |
|---|---:|---:|---:|---:|
| Clean | 1 | 1 | 0 | 0 |
| One-sided faults | 1,600 | 444 | 1,156 | 0 |
| Matched faults | 960 | 222 | 0 | 738 |
| Data-control faults | 1,280 | 768 | 0 | 512 |
| **Total** | **3,841** | **1,435** | **1,156** | **1,250** |

## Interpretation

One-sided faults change only one side of the comparison. The 444 correct releases arise when the selected state difference disappears during later computation or does not change the observable ciphertext, tag, or compared projection for the fixed input. The remaining 1,156 trials are rejected. No faulty output is released.

Matched faults can make the main and replay computations contain the same error. The comparator then sees equal tag-related projections even though both are incorrect, producing 738 faulty releases.

Data-control faults combine a main-path data error with a fault in the mechanism that should suppress it. The 512 faulty releases occur when the `Output12` corruption changes the candidate result and the comparison, rejection, replay, or output-gating step is bypassed.

## Hardening implications

The results motivate protection of the write and storage of `S10`, separation or diversification of the main and replay executions, redundant comparison, latched error states, and fail-closed output gating. No tag should be released when replay is incomplete, comparison is abnormal, or checkpoint-integrity verification fails.

## Files

- `rtl/`: reference Snapshot RTL and simulation-only fault-injection RTL.
- `tb/`: deterministic campaign testbench.
- `run_smoke.sh`, `run_full.sh`: compile, run, and analyze the campaign.
- `results/full/snapshot_trusted_boundary_results.csv`: one row per trial.
- `results/full/run.log`: complete simulator transcript.
- `results/full/analysis/`: class and target summaries, flagged trials, and campaign numbers.

## Scope

The campaign supports conclusions for the documented fixed input, logical fault targets, and injection times. It does not establish physical injection feasibility, spatial or temporal precision, or injection probability.
