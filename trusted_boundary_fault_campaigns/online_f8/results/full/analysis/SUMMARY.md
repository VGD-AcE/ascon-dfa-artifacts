# Online Folded-8 IS-Lock Trusted-Boundary Fault Campaign

## Normal operation

The POST-S-BOX Online Folded-8 implementation generates runtime permutations `H` and `H^-1`. Both authorized and unauthorized executions first apply `H` after the protected S-box layer. An authorized execution then applies `H^-1` and returns to the standard Ascon domain. An unauthorized execution does not apply `H^-1` and remains in the lock domain.

All experiments use one fixed key, nonce, associated data, and plaintext. A table-entry fault remains active until the current execution completes. A PRG-state fault affects one selected PRESENT state update. A generation-flow fault acts at one selected generation step.

## Fault classes

### Domain-control faults

Four trials directly alter the domain decision or permutation execution:

1. force an unauthorized execution to be authorized, causing `H^-1` to execute;
2. force an authorized execution to be unauthorized, suppressing `H^-1`;
3. skip `H` during an unauthorized execution; or
4. force `H^-1` during an unauthorized execution.

### Table-entry faults

One selected output bit of one runtime table entry is flipped after generation and remains corrupted until execution completes:

- all 32 `H` entries are scanned on the unauthorized path; and
- all 32 `H^-1` entries are scanned on the authorized path.

This gives `32+32 = 64` trials. The testbench selects output bit 0 of each 5-bit entry.

### Generation-flow faults

At five selected generation indices, the campaign evaluates:

1. premature generation completion for authorized and unauthorized executions (`5×2`);
2. omission of the second Fisher--Yates swap write for both executions (`5×2`); and
3. omission of one inverse-table write `H^-1[H[x]] <- x` during authorized execution (`5`).

This gives `5×2 + 5×2 + 5 = 25` trials.

### PRG-state faults

One selected bit of the internal 64-bit PRESENT state is flipped during one of five selected rounds used to generate the pseudorandom sequence. Each location is evaluated under authorized and unauthorized execution, giving `5×2 = 10` trials.

## Exact operations and results

| Fault class | Fault operation | Path | Trials | Main result |
|---|---|---|---:|---|
| Domain-control | Authorization forced to authorized | Unauthorized | 1 | Standard-domain bypass |
| Domain-control | Authorization forced to unauthorized | Authorized | 1 | Authorized path locked |
| Domain-control | `H` skipped | Unauthorized | 1 | Standard-domain bypass |
| Domain-control | `H^-1` forced | Unauthorized | 1 | Standard-domain bypass |
| Table-entry | One `H^-1` entry bit flipped | Authorized | 32 | 30 authorized output errors; 2 unchanged outputs |
| Table-entry | One `H` entry bit flipped | Unauthorized | 32 | 30 lock-domain variations; 2 unchanged outputs |
| Generation-flow | Generation completed prematurely | Both | 10 | 5 authorized output errors; 5 lock-domain variations |
| Generation-flow | One inverse-table write skipped | Authorized | 5 | 1 authorized output error; 4 unchanged outputs |
| Generation-flow | Second Fisher--Yates write skipped | Both | 10 | 2 authorized output errors; 3 lock-domain variations; 5 unchanged outputs |
| PRG-state | Internal PRESENT state bit flipped | Both | 10 | 5 unchanged authorized outputs; 5 lock-domain variations |

Together with clean authorized and unauthorized references, the campaign contains

```text
2 + 4 + (32+32) + (5×2+5×2+5) + (5×2) = 105 trials.
```

## Outcome definitions and totals

| Outcome | Count | Meaning |
|---|---:|---|
| Unchanged output | 20 | Identical to the corresponding fault-free output |
| Standard-domain bypass | 3 | Unauthorized execution returns to the standard Ascon domain |
| Authorized path locked | 1 | Authorized execution remains in the lock domain because `H^-1` is not applied |
| Authorized output error | 38 | Authorized ciphertext or tag differs from the standard Ascon result |
| Lock-domain variation | 43 | Unauthorized output changes but remains outside the standard domain |
| **Total** | **105** | -- |

## Class totals

| Fault class | Trials | Unchanged output | Standard-domain bypass | Authorized path locked | Authorized output error | Lock-domain variation |
|---|---:|---:|---:|---:|---:|---:|
| Clean | 2 | 2 | 0 | 0 | 0 | 0 |
| Domain-control faults | 4 | 0 | 3 | 1 | 0 | 0 |
| Table-entry faults | 64 | 4 | 0 | 0 | 30 | 30 |
| Generation-flow faults | 25 | 9 | 0 | 0 | 8 | 8 |
| PRG-state faults | 10 | 5 | 0 | 0 | 0 | 5 |
| **Total** | **105** | **20** | **3** | **1** | **38** | **43** |

## Interpretation

All three standard-domain bypasses are domain-control faults: authorization is forced to pass, `H` is skipped, or `H^-1` is forced. The remaining domain-control fault suppresses `H^-1` on an authorized path and leaves that execution locked. Unauthorized execution must therefore always apply `H` and must never incorrectly apply `H^-1`.

Table-entry and generation-flow faults mainly produce authorized output errors or lock-domain variations. They do not restore the standard Ascon result in the evaluated experiments.

PRG-state faults can generate another mutually consistent pair satisfying `H^-1(H(x)) = x`. Authorized execution may remain correct even though the generated mappings are not the intended ones. Bijectivity and mutual inversion are therefore insufficient by themselves; the generated tables also require integrity and provenance verification with respect to the expected lock key, nonce, and domain-separation input.

## Hardening implications

The authorization decision and `H/H^-1` execution control should use redundant encoding, repeated checks, or hardened state transitions. Runtime-generated permutations should be checked for completeness, repeated entries, mutual inversion, integrity, and provenance. Any failure should place the design in a fail-closed state before a later controlled regeneration attempt.

## Files

- `rtl/`: reference RTL and simulation-only fault-injection RTL.
- `tb/`: deterministic campaign testbenches.
- `run_smoke.sh`, `run_full.sh`: compile, run, and analyze the campaign.
- `results/full/online_f8_boundary_results.csv`: one row per trial.
- `results/full/run.log`: complete simulator transcript.
- `results/full/analysis/`: class and target summaries, flagged trials, and campaign numbers.

## Scope

The campaign supports conclusions for the documented fixed input, logical fault targets, and injection points. It does not establish physical injection feasibility, spatial or temporal precision, or injection probability.
