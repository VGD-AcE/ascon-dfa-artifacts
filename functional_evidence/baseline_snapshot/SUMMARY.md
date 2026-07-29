# Baseline and Recommended Snapshot Icarus Evidence

Configuration under test:
- Baseline Ascon-AEAD128
- Recommended Snapshot: S10 checkpoint, forward replay of rounds 11-12,
  comparison of the 128-bit Y3||Y4 tag-related projection

Checks:
- Baseline output equals the expected CT||TAG
- Snapshot output equals the expected CT||TAG
- Snapshot clean execution has reject=0
- Snapshot output equals baseline output
- Baseline latency = 74 cycles
- Snapshot latency = 75 cycles

This test is a clean functional and latency check. It is not a fault-injection
campaign and does not establish physical-fault robustness.
