# T4 Q2 — Load-to-store address dependency

All three variants matched the [prediction on origin/main](https://github.com/yang94080-cloud/ca2026-mycpu/blob/c3f68e4d506b2f292aafb16f7d52f8cef80cab6a/notes/t4-q2.md).
Each ran the same RV32IM_Zicsr report-hazard ELF with I_WAIT=0 and D_WAIT=0,
printed `report-hazard: complete`, retired 268 instructions and exited with code 0.

## Five iterations

The window starts at the first retirement of the decrement at 0x80000060
and ends with the fifth retirement of bnez at 0x80000070, inclusive.
Each iteration retires five instructions. The branch returns to 0x80000060
four times and falls through to 0x80000074 once.

| Variant | lw → sw stalls predicted / observed | Back-edge flush cycles predicted / observed | Loop cycles | Cycle range | Retire log lines |
|---|---:|---:|---:|---:|---:|
| Stall | 5 / 5 | 8 / 8 | 38 | 60–97 | 44–77 |
| Forward | 0 / 0 | 8 / 8 | 33 | 45–77 | 36–64 |
| EarlyBranch | 0 / 0 | 4 / 4 | 29 | 41–69 | 37–65 |

The load at 0x80000064 reads the pointer 0x80001cd0 into a1. After the nop
at 0x80000068, the store at 0x8000006c uses a1 as the address base.
All five stores in each trace write 42 to 0x80001cd4. The data comes from
t1. No extra stall occurs between the decrement and the branch.

## Waveform evidence

Cycle numbers start at 1 after reset. The FST samples below are at clock
low. The pipeline PCs are shown as the final byte of 0x800000xx.

| Stall cycle | ID | EX | MEM | ID hazard | Retire log |
|---:|---|---|---|---:|---|
| 61 | 6c | 68 | 64 | 1 | lw |
| 62 | 6c | — | 68 | 0 | nop |
| 63 | 70 | 6c | — | 0 | idle 1, event 4 |
| 64 | 74 | 70 | 6c | 0 | sw |
| 65 | — | — | 70 | 0 | taken bnez |
| 66 | 60 | — | — | 0 | first flush cycle, event 5 |
| 67 | 64 | 60 | — | 0 | second flush cycle, event 5 |

The first store waits in ID at cycle 61 (3828 ps) while the load is in MEM.
It can read the register file during WB at cycle 62 and enters EX at 63.
The bubble created at 61 reaches MEM at 63. The five ID holds are at
61, 69, 77, 85 and 93. Their event-4 cycles are 63, 71, 79, 87 and 95.
These are two observations of the same five stalls.

Forward and EarlyBranch use MEM/WB forwarding for the store address in EX.
The first load is in MEM at cycle 46 or 42, respectively. The store enters
EX at 47 or 43 without waiting in ID. Neither trace has an idle line between
the nop and the store. The first taken branch leaves two flush cycles on
Stall (66–67) and Forward (50–51), which resolve it in EX. EarlyBranch
resolves it in ID and leaves one (46). The final fall-through adds none.

## Costs outside the loop

Each entry below counts non-retiring cycles. The breakdown uses the FST
event signals aligned to the retire log, stopping at the harness end record.
The initial gap before the first decrement belongs to setup. The output
region starts when 0x80000074 retires and ends just before 0x80000080
retires. It includes the flush after the return from puts.

| Outside region | Stall | Forward | EarlyBranch |
|---|---:|---:|---:|
| Startup through transfer to main | 27 | 17 | 13 |
| Main setup including first t0 dependency | 5 | 0 | 0 |
| Message setup, puts and return to main | 244 | 168 | 120 |
| Main epilogue and return | 3 | 2 | 2 |
| Runtime exit | 8 | 4 | 2 |
| **Outside extra cycles** | **287** | **191** | **137** |

The cycle ranges below are inclusive. Each output region retires 204
instructions. The final flush cycles are already included in the flush
column and count once.

| Variant | Output cycles | Stalls | Flushes | Last flush after puts | Extra cycles |
|---|---:|---:|---:|---:|---:|
| Stall | 98–545 | 100 | 144 | 544–545 | 448 − 204 = 244 |
| Forward | 78–449 | 24 | 144 | 448–449 | 372 − 204 = 168 |
| EarlyBranch | 70–393 | 48 | 72 | 393 | 324 − 204 = 120 |

In Stall, the initialization at 0x80000058 writes t0. The first decrement
is held in ID at cycle 57, producing an idle cycle at 59. This happens
only once and is separate from the five a1 dependencies.

| Variant | Outside stalls + flushes + other | Loop extras | Whole cycles − instret |
|---|---:|---:|---:|
| Stall | 120 + 160 + 7 | 13 | 568 − 268 = 300 |
| Forward | 24 + 160 + 7 | 8 | 467 − 268 = 199 |
| EarlyBranch | 50 + 80 + 7 | 4 | 409 − 268 = 141 |

The 243 retired instructions outside the loop are excluded from the extra
cycles. Each row balances exactly.

## Local evidence

The run directory is `build/t4-q2/run-c3f68e4.WQ9uFu/`. It contains the
original commands, logs, complete retire traces, FST waveforms, per-cycle
CSVs and a first-iteration timing diagram (`loop.svg`). The shared ELF
SHA-256 is `5a284f8fe003daa7beb5a9f9cd1763a65323d92431a73f58da1405a8f6cd39c6`.
The simulator stamps retain the dirty-tree marker. The checkout status is
recorded in `revisions`. The program source was local at measurement time.

The command for each variant used the following form, with OUT set to the
absolute run directory and v set to Stall, Forward or EarlyBranch.

```bash
make -C 4-pipeline sim VARIANT="$v" ARCH=rv32im_zicsr I_WAIT=0 D_WAIT=0 \
  ELF="$PWD/build/t4-q2/sw/mycpu/rv32im_zicsr/report-hazard.elf" \
  SIM_ARGS="+retire-log=$OUT/$v.retire +trace=$OUT/$v.fst"
```

Codex ran the three simulations, checked the waveform samples against the
retire logs and prepared this comparison.
