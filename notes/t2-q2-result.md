# T2 Q2 — Software and Hardware Division

I ran Dhrystone with `LOOPS=800` on the same T2 model with
`DIV_LATENCY=34`, using one RV32I build and one RV32IM build.
Both runs passed the program checks.

| Build | `perf: cycles` | `perf: instret` | `perf: cycles/loop` | Whole-run cycles | Whole-run instret |
|---|---:|---:|---:|---:|---:|
| RV32I | 391283 | 391282 | 489 | 423535 | 423535 |
| RV32IM | 388883 | 388882 | 486 | 417865 | 416437 |

## Why the measured loop changed little

RV32IM saved 2400 cycles in the measured region, or 3 cycles per
iteration. The RV32IM retire log shows 42 hardware division or remainder
instructions, all after the closing benchmark marker. None executed
inside the measured loop. The whole-run wait of `417865 - 416437 = 1428`
cycles matches `42 * 34`.

## An operand pair that favors libgcc

The RV32IM trace showed `divu` at PC `0x80001320` and `remu` at
PC `0x80001308`, both with dividend 3 and divisor 10. In the RV32I
trace, the matching libgcc calls retired the following instructions,
counted from entry through return:

| Operation | Result | Retired instructions in the helper |
|---|---:|---:|
| `__udivsi3(3, 10)` | 0 | 12 |
| `__umodsi3(3, 10)` | 3 | 16 |

The dividend is smaller than the nonzero divisor. The quotient is
zero, so libgcc takes a short path. Even including the caller's
instruction, both calls finish in fewer cycles than the hardware
divider spends waiting on this pair.

Retire logs: `build/t2-q2/rv32i.retire.log` and
`build/t2-q2/rv32im.retire.log`.