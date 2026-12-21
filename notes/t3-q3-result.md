# T3 Q3 — Counters around a five-iteration division loop

The [prediction](https://github.com/yang94080-cloud/ca2026-mycpu/blob/83c2cbf662648383bee460cbe555824d4bf047c5/notes/t3-q3.md)
was verified on origin/main before either run. Both runs matched the prediction
of **4 taken branches** on event 2 (mhpmcounter4). Both returned work value
`0x00000046` and exited with code 0.

## Measurement boundaries

Both RV32IM_Zicsr binaries used T3 with DIV_LATENCY=34 and TICK_DIVISOR=1.
The counter setup assigned event n to mhpmcounter(n+2). Both binaries
released the counters at PC 0x800000f0. The disassembly through 0x80000118
was identical, including the inlined work loop.

```asm
80000104: lw   a4,20(sp)
80000108: divu a4,a5,a4
8000010c: addi a5,a5,1
80000110: add  a1,a1,a4
80000114: bne  a5,a3,80000104
80000118: li   a5,2045
```

The first four branch records have next PC 0x80000104 and the fifth has
next PC 0x80000118. No call or return occurs in the measured interval.
The inherited output line `taken branches counted: no` tests whether
the count exceeds 64. The numeric counter and both retire logs agree on 4.

## Effect of delaying the freeze

| Measurement | V1 | V2 |
|---|---:|---:|
| Freeze PC | 0x8000011c | 0x80000120 |
| mcycle | 201 | 202 |
| minstret | 31 | 32 |
| Event 1, divider busy | 170 | 170 |
| Event 2, taken branch or jump | 4 | 4 |
| Event 3, trap taken | 0 | 0 |
| Event 4, load-use stall | 0 | 0 |
| Event 5, flush bubble | 0 | 0 |
| Event 6, instruction wait | 0 | 0 |
| Event 7, data wait | 0 | 0 |
| Event 8, other | 0 | 0 |

V2 inserts a single `nop` (0x00000013) at 0x8000011c immediately before
the freezing `csrw mcountinhibit,a5`. The CSR write counts under the old
inhibit mask, so the release is excluded and the freeze is included in
both runs. The nop retires in one cycle, increasing mcycle and minstret
by one each. It performs no control transfer and causes no trap, divider
activity, stall, bubble or wait. It retires, so event 8 also stays unchanged.

Five divu operations each have 34 idle cycles. The partition identity
holds for both intervals. V1 gives 201 − 31 = 170 and V2 gives 202 − 32 = 170.
In each case events 1 + 4 + 5 + 6 + 7 + 8 sum to 170. Events 2 and 3
count occurrences outside this sum.

## Local evidence

Under `build/t3-q3/`, V1 uses `report-hpm.elf` and `report-hpm.dis`.
V2 uses the matching files in `v2/`. Each version has its own
`report-hpm/main.c`. The `run-83c2cbf.CYCE1t/` directory contains
both commands, raw simulator output and retire logs. Whole-program
cycles/instret were 12667/11273 and 12668/11274 respectively.

Codex prepared the second measurement boundary, ran the two binaries,
checked the retire logs and summarized the results.
