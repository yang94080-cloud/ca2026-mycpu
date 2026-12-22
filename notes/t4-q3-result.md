# T4 Q3 — CSR serialization results

All three loop CPIs matched the [pushed prediction](https://github.com/yang94080-cloud/ca2026-mycpu/blob/55f19fc8ba1065da05847a21a1020682fa60f41b/notes/t4-q3.md).
The five iterations used the same RV32IM_Zicsr report-serialize ELF with
I_WAIT=0 and D_WAIT=0. Each run printed `report-serialize: complete` and exited with code 0.

### Loop measurements

Count from the first retirement of `addi t0,t0,-1` at 0x80000054 through
the fifth retirement of `bnez` at 0x80000060, inclusive. The other two PCs
are 0x80000058 (`csrr t1,mhpmcounter3`) and 0x8000005c (`add t2,t2,t1`).
Cycle and retire-log line numbers start at 1.

| Variant | Cycles (range) | Retire log lines | Retired | CSR other (8) | Load-use (4) | Flush (5) | CPI predicted / measured | Δ CPI |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Stall | 48 (55–102) | 40–73 | 20 | 20 | 0 | 8 | 2.40 / 2.40 | 0.00 |
| Forward | 48 (42–89) | 33–66 | 20 | 20 | 0 | 8 | 2.40 / 2.40 | 0.00 |
| EarlyBranch | 44 (38–81) | 34–67 | 20 | 20 | 0 | 4 | 2.20 / 2.20 | 0.00 |

Stall and Forward each took 20 + 20 + 8 = 48 cycles. EarlyBranch took
20 + 20 + 4 = 44. Divide each sum by 20 retirements. The prediction table
lists 8 EarlyBranch flush cycles, 4 more than measured. Its reasoning
gives one cycle per taken branch, consistent with the predicted total of
44 and CPI of 2.20. The first four branches each flushed two cycles in EX
on Stall and Forward or one in ID on EarlyBranch. The fifth fell through
to 0x80000064 with no flush on all three.

### Why the consumer waits

The [issue logic](https://github.com/yang94080-cloud/ca2026-mycpu/blob/55f19fc8ba1065da05847a21a1020682fa60f41b/4-pipeline/src/main/scala/mycpu/pipeline/CPU.scala#L478-L486)
holds the CSR read in ID until older instructions clear EX and MEM.
Then the younger add waits until the CSR read commits and its result is
available to read in WB. This second check applies to any younger
instruction, even one independent of t1. Forwarding cannot bypass it.
The producer is a CSR read. Even when the hazard probe also asserts,
serialization takes priority over event 4. The bubbles count as event 8.
The value read from mhpmcounter3 counts traps and does not measure this delay.

| First iteration | CSR held in ID | Add held in ID | Event 8 cycles | Event 5 cycles |
|---|---|---|---|---|
| Stall | 54–55 | 57–58 | 56–57, 59–60 | 63–64 |
| Forward | 41–42 | 44–45 | 43–44, 46–47 | 50–51 |
| EarlyBranch | 37–38 | 40–41 | 39–40, 42–43 | 46 |

In Stall, the decrement occupies EX at 54 and MEM at 55. The CSR read
occupies EX at 57 and MEM at 58. The add can issue at 59 and reaches EX
at 60. Across all five iterations, each pair of serial_wait cycles and
each pair of behind_serial cycles produced matching event 8 bubbles two
cycles later. These are the same 5 × (2 + 2) = 20 cycles, counted once.
The first ID hold overlaps an older slot before the retirement window.

### Initialization and exit costs

Each variant column gives total cycles / non-retiring cycles. The exit
path begins at 0x80000064 and includes the message and puts.

| Region | Retired | Stall | Forward | EarlyBranch |
|---|---:|---:|---:|---:|
| Runtime startup before main | 20 | 47 / 27 | 37 / 17 | 33 / 13 |
| Main setup at 0x80000044 through the gap before the first decrement | 4 | 7 / 3 | 4 / 0 | 4 / 0 |
| Message and puts | 228 | 502 / 274 | 417 / 189 | 363 / 135 |
| Main return from 0x80000070 | 4 | 7 / 3 | 6 / 2 | 6 / 2 |
| Runtime exit from 0x8000003c | 7 | 15 / 8 | 11 / 4 | 9 / 2 |
| Outside loop | 263 | 578 / 315 | 475 / 212 | 415 / 152 |
| Whole run | 283 | 626 / 343 | 523 / 240 | 459 / 176 |

Stall setup includes two cycles for the stack-pointer dependency and
one for the initial t0 dependency (ID hold at 52, event 4 at 54).
Outside-loop event 4 + 5 + 8 totals are 130 + 178 + 7, 27 + 178 + 7
and 56 + 89 + 7 respectively. Adding the loop overhead of 28, 28 and
24 reproduces each whole-run cycles minus instret.

### Local evidence and reproducibility

- Run directory `build/t4-q3/run-55f19fc.2SNQpA/`
- Original ELF `build/t4-q3/compile.AiQd7y/sw/mycpu/rv32im_zicsr/report-serialize.elf`
- SHA-256 `014ce33795300a5da9bd14cd310c9f10ed42e878fc0d1dffcc817bdad1175a11`

The prediction was verified on origin/main before simulation. The program
and its `report-serialize privileged T4` registration were local at run time.
The archive preserves the original stamps, source, expected output, ELF,
disassembly, commands.sh and each variant's .log, .retire, .fst and .csv.
For example, the Stall command used absolute ELF and OUT paths.

```bash
make -C 4-pipeline sim VARIANT=Stall ARCH=rv32im_zicsr I_WAIT=0 D_WAIT=0 \
  ELF="$ELF" SIM_ARGS="+retire-log=$OUT/Stall.retire +trace=$OUT/Stall.fst"
```

In the run directory, use `sha256sum -c evidence.sha256` and
`python3 analyze.py | diff - summary.txt` to check the saved measurements.
The analysis expands idle records and matches every retirement and idle
slot to clock-low FST samples through the harness end record. Codex ran
the simulations, checked the evidence and prepared this comparison.
