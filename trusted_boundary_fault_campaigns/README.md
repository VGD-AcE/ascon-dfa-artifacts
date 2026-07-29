# Trusted-Boundary RTL Fault Campaigns

## Purpose

These deterministic campaigns target the protection components assumed by the Snapshot and IS-Lock security analyses. They identify which conditions preserve the stated guarantees and which faults invalidate them.

All runs use fixed key, nonce, associated data, and plaintext. The campaigns evaluate documented logical fault manifestations and do not model physical pulse shape, spatial coupling, injection precision, or success probability.

## Snapshot

See [`snapshot/README.md`](snapshot/README.md) for the complete definitions and results.

| Fault class | Definition | Trials | Main outcome |
|---|---|---:|---|
| One-sided faults | One bit is corrupted in exactly one main-path, checkpoint, or replay state | 1,600 | 444 correct outputs released; 1,156 faulty outputs rejected; no faulty output released |
| Matched faults | The same bit corruption affects corresponding main and replay states | 960 | 738 faulty outputs released |
| Data-control faults | A main round-12 state-bit fault is combined with one comparison, rejection, replay, or output-gating fault | 1,280 | 512 faulty outputs released |

Including one clean reference, the Snapshot campaign contains 3,841 trials.

## Online Folded-8 IS-Lock

See [`online_f8/README.md`](online_f8/README.md) for the complete definitions and results.

| Fault class | Definition | Trials | Main outcome |
|---|---|---:|---|
| Domain-control faults | Force authorization, skip `H`, or force `H^-1` | 4 | 3 standard-domain bypasses; 1 authorized path locked |
| Table-entry faults | Corrupt one selected output bit in one runtime `H` or `H^-1` entry | 64 | 30 authorized output errors; 30 lock-domain variations; 4 unchanged outputs |
| Generation-flow faults | Terminate generation early, skip a Fisher--Yates write, or skip an inverse-table write | 25 | 8 authorized output errors; 8 lock-domain variations; 9 unchanged outputs |
| PRG-state faults | Corrupt one selected internal PRESENT-state bit during generation | 10 | 5 unchanged authorized outputs; 5 lock-domain variations |

Including two clean references, the Online Folded-8 campaign contains 105 trials.

## Reproduction

Each campaign directory contains reference RTL, simulation-only fault RTL, testbenches, run scripts, raw CSVs, logs, analysis scripts, and derived summaries.
