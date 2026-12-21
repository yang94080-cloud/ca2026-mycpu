# T3 Q1 — Timer interrupts during unsigned division

The [pushed prediction](https://github.com/yang94080-cloud/ca2026-mycpu/blob/9c4301758b5c99183f11903b8d0cd9f84f460040/notes/t3-q1.md)
and the GitHub main branch both resolved to `9c4301758b5c99183f11903b8d0cd9f84f460040`
before the run. The verified RV32IM_Zicsr ELF used PERIOD=1477, TICK_DIVISOR=1
and DIV_LATENCY=34. The simulator exited with code 0. Its stamp has a `+`
because the checkout had a pending change in T3 CPU.scala. The original
stamp and the working-tree diff are preserved.

## Output

```text
checksum: 17fff77d
ticks: 6
wfi: 2 more ticks, woken at least twice
mie: 00000000, mip.MTIP: 1, bad causes: 0
perf: 6 of 8 ticks landed in the checksum
cycles=146606 instret=40552
```

## Timer deadlines and trap records

Cycle 1 is the first cycle after reset. Each PC record counts as one cycle,
and each idle line contributes its stated count. The waveform shows the
timer reaching its deadline at the rising edge ending cycle N. MTIP then
goes high and the simulator records the interrupt in cycle N+1.

| Interrupt | mtime = mtimecmp | Equality at end of cycle | FST time (ps) | Trap cycle | Retire log line | Interrupted PC |
|---|---:|---:|---:|---:|---:|---|
| 1 | 1532 | 1532 | 7267 | 1533 | 494 | `0x80000250` |
| 2 | 3048 | 3048 | 10299 | 3049 | 967 | `0x80000250` |
| 3 | 4564 | 4564 | 13331 | 4565 | 1440 | `0x80000250` |

All three lines contain the same raw trap record.

```text
pc=80000250 inst=00000000 next=80000044 rd=0 val=00000000 mem=- csr=- trap=80000007:00000000 halt=0 mip=00000080
```

The interrupt record carries a zero instruction field. The ELF disassembly
identifies the interrupted instruction as `02e7d6b3 divu a3,a5,a4`.
The waveform shows `mepc=0x80000250` after trap entry. The handler computes
the next deadline from its current mtime read, so the first three deadlines
are 1,516 cycles apart even though PERIOD is 1,477.

## First interruption and comparison with the prediction

The low-word read at PC `0x800001c8` returned 55 in cycle 56. The first
loop head at `0x80000234` retired in cycle 83. The measured gap is 27
cycles, matching the subtraction in the prediction. The prose also gives
46 for this gap. The trace shows 46 cycles between uninterrupted loop
heads (83 and 129).

| Cycle | Observation |
|---:|---|
| 1509 | Zero-based iteration 31 starts. |
| 1516 | At offset 7, the divider accepts a request from idle. |
| 1516–1532 | The first attempt consumes 17 idle cycles. |
| 1533 | At offset 24, execute kill is high. The divider returns to idle and the interrupt redirects to `0x80000044`. |
| 1601 | `mret` at `0x800000d0` returns to `0x80000250`. |
| 1602–1635 | A fresh request at cycle 1602 waits 34 cycles. |
| 1636 | Response valid and retirement coincide. Register a3 receives `0x00c0e471` and the next PC is `0x80000254`. |

The predicted iteration, offset, interrupted PC and 17-cycle delay all
match the trap record. The deadline transition occurred one edge earlier,
at the end of offset 23. The prediction left the post-mret behavior blank.
The measured restart took 34 waiting cycles plus one retirement cycle,
35 cycles inclusive. The 17 cancelled cycles contributed no partial result.

## Whole-run cycle accounting

| Source | Calculation | Extra cycles |
|---|---:|---:|
| Completed checksum divu at `0x80000250`, including retries that succeeded | 3000 × 34 | 102000 |
| Formatting remu at `0x80000c88` | 15 × 34 | 510 |
| Formatting divu at `0x80000ca0` | 15 × 34 | 510 |
| Six cancelled checksum divisions | 17 + 5 × 21 | 122 |
| Two WFI waits at `0x800002ec` | 1462 + 1442 | 2904 |
| Timer trap records | 8 × 1 | 8 |
| **Total** | **146606 − 40552** | **106054** |

The log has 106,046 cycles without a record and eight trap records.
Handler instructions, mret and successful division retirements already
count toward instret. The unexplained difference is zero.

## Evidence and reproduction

The local directory `build/t3-q1/run-9c43017.rmE8v0/` contains
`irqdiv.log`, `irqdiv.retire`, `irqdiv.fst`, `wave.csv`, the ELF, disassembly,
source, checksums, exact command and analysis scripts. The ELF SHA-256 is
`f90b745e35e4cd924244347c020daa41f4c50a67b7e7e0475c7aeedd1c67bfe7`.
To check the archived data without rerunning the simulation, run the following
from the repository root.

```bash
cd build/t3-q1/run-9c43017.rmE8v0
python3 verify.py
```

Codex ran the simulation, extracted the waveform signals, checked the
retire-log totals and prepared this measurement summary.
