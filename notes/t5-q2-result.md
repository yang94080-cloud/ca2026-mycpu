# T5 Q2 — RAM wait states on qrcode-table-Q

With three RAM wait states, **ECC Q took 3,936,100 HPM cycles at CPI 4.768129**.
This was 2,422,432 cycles above the zero-wait baseline and 1,007,488 below
the [pushed prediction](https://github.com/yang94080-cloud/ca2026-mycpu/blob/f356b4400cb22ef4680edbba22cc32af6e950abe/notes/t5-q2.md).
The predicted AR-to-R latency and data wait total were correct.

### ECC Q only

Both runs used the same table-based RV32IM_Zicsr ELF, Forward, SYNC_READ=1
and DIV_LATENCY=34. The third enable/freeze pair selects Q in the L, M, Q, H
sequence. Exclude the write of zero to mcountinhibit at 0x80002d40 and
include the write of 0x7fd at 0x80002c20. CPI uses hpm_cycles / hpm_instret.

| Metric | Wait 0 | Wait 3 prediction | Wait 3 measured | Change vs 0 | Measured − predicted |
|---|---:|---:|---:|---:|---:|
| hpm_instret | 825,502 | 825,502 | 825,502 | 0 | 0 |
| hpm_cycles | 1,513,668 | 4,943,588 | 3,936,100 | +2,422,432 | −1,007,488 |
| HPM CPI | 1.833633 | 5.989 | 4.768129 | +2.934496 | −1.220455 |
| hpm1 divider | 133,824 | 133,824 | 133,824 | 0 | 0 |
| hpm2 taken branches and jumps | 108,706 | 108,706 | 108,706 | 0 | 0 |
| hpm3 traps | 0 | 0 | 0 | 0 | 0 |
| hpm4 data hazards | 56,218 | 56,218 | 56,218 | 0 | 0 |
| hpm5 flush | 217,412 | 217,412 | 217,412 | 0 | 0 |
| hpm6 instruction wait | 108,706 | 3,022,710 | 2,015,256 | +1,906,550 | −1,007,454 |
| hpm7 data wait | 171,972 | 687,888 | 687,888 | +515,916 | 0 |
| hpm8 other | 34 | 34 | 0 | −34 | −34 |

The signed CPI errors use the full cycle counts before rounding. The
prediction implies 4,943,588 / 825,502 = 5.988584. Events 2 and 3 are
occurrence counts. The measured cycle partition is
825,502 + 133,824 + 56,218 + 217,412 + 2,015,256 + 687,888 + 0 = 3,936,100.

### Why the estimate was high

The paired retire logs match for all 825,502 PCs, instruction words,
next PCs and memory operation types, addresses and widths. The same
3,936 divisions and remainders account for 3,936 × 34 = 133,824 divider
cycles. The redirect count and two Forward flush slots per redirect
remain unchanged. The measured data hazard count is also unchanged.

**Fetch count and spacing.** Counting ARVALID and ARREADY together on
the instruction master (checker_0) gives **963,361** accepted requests,
down from 1,235,897. The slower fetch path issues fewer speculative
requests ahead of redirects. The difference in accepted requests is
measured directly. The window boundaries prevent treating every request
in excess of retirements as a confirmed wrong-path instruction.

The first AR was at Q cycle 1 and the last at 3,936,097. Of 963,360
successive AR intervals, 959,424 lasted four cycles and 3,936 lasted
25 cycles. All 3,936 long intervals ended on a DIV/REM retirement.
For their extra 21 cycles, ARREADY was high and ARVALID low. During a
long division, the fetch queue can fill and stop new requests under
[Fetch.scala's issue condition](https://github.com/yang94080-cloud/ca2026-mycpu/blob/f356b4400cb22ef4680edbba22cc32af6e950abe/4-pipeline/src/main/scala/mycpu/pipeline/Fetch.scala#L99).
The four-cycle service estimate therefore needs two corrections.

- Fewer requests remove (1,235,897 − 963,361) × 4 = 1,090,144 cycles.
- Gaps add 3,936 × (25 − 4) = 82,656 cycles.
- 4,943,588 − 1,090,144 + 82,656 = **3,936,100**.

This calculation and the HPM partition describe the same cycles. The
AXI service time overlaps retirement, execution and data waits. Adding
all four cycles per request to hpm6 would double count work. The
[ID bubble selection](https://github.com/yang94080-cloud/ca2026-mycpu/blob/f356b4400cb22ef4680edbba22cc32af6e950abe/4-pipeline/src/main/scala/mycpu/pipeline/CPU.scala#L478-L486)
uses the fetch gap when ID is empty. Wider instruction spacing can absorb
CSR serialization delays. No separate other cycles remained in the Q
window. The hpm6 shortfall of 1,007,454 and the 34 fewer hpm8 cycles
explain the entire prediction error.

**Data waits.** The data master (checker_1) accepted 127,552 loads
and 44,420 writes. Every load completed four cycles after AR. For every
store, B transferred four cycles after both AW and W had transferred.
This confirms the provisional store assumption. The increase is
127,552 × 3 + 44,420 × 3 = 515,916 cycles. The resulting hpm7 is
171,972 × 4 = 687,888.

### AXI waveform evidence

The instruction at 0x800000f8 is `lw a2,4(sp)`. Its instruction fetch
returned 0x00412603. Its data read at 0x803fff74 returned 0x00000002.
Q cycle 1 is the first cycle after counter enable. A transfer requires
both VALID and READY high. Times are clock-low samples in picoseconds.

| Transaction | Wait 0 AR → R (Q cycles) | Wait 3 AR → R (Q cycles) | Wait 3 AR → R (ps) | Latency change |
|---|---|---|---|---|
| Instruction fetch | 18 → 19 | 37 → 41 | 12,545,118 → 12,545,126 | 1 → 4 cycles |
| Data load | 29 → 30 | 44 → 48 | 12,545,132 → 12,545,140 | 1 → 4 cycles |

Each pair below is VALID/READY in that order. T is the selected AR
transfer on each port. The three intervening cycles have no transfer.

| Relative cycle | I AR | I R | D AR | D R |
|---|---|---|---|---|
| T | **1/1** | 1/1 | **1/1** | 0/1 |
| T+1 | 0/0 | 0/1 | 0/0 | 0/1 |
| T+2 | 0/0 | 0/1 | 0/0 | 0/1 |
| T+3 | 0/0 | 0/1 | 0/0 | 0/1 |
| T+4 | 1/1 | **1/1** | 0/1 | **1/1** |

The I-side R at Q cycle 37 belongs to the preceding address 0x800000f4.
At cycle 41 the selected instruction returns while AR accepts 0x800000fc.
The two simultaneous transfers illustrate why the addresses matter.

### Reproduction and local evidence

The pushed prediction was checked on origin/main before the run. The
build recorded `pred=T5.Q2@f356b4400c`. Both runs used the archived
`build/t5-q2/materials.zsQaw5/qrcode.elf` with SHA-256
`e9841fe79e2e01af4284cb971055ab397937784155774723e11f29be0272ca51`.
Both exited with code 0.

| Directory under build/t5-q2/ | HPM cycles (inclusive) | Retire log lines (inclusive) |
|---|---:|---:|
| `baseline.e7ZAzQ/` | 2,406,496–3,920,163 | 1,803,209–2,933,334 |
| `run-f356b44.Wy6DBg/` | 6,268,402–10,204,501 | 2,449,375–3,986,084 |

Each archive contains command.sh, qrcode.log, qrcode.retire, qrcode.fst
and the fetch and load clips in FST, VCD, CSV and SVG formats. The
following command uses a fresh output directory for each run from the
repository root.

```bash
ELF="$PWD/build/t5-q2/materials.zsQaw5/qrcode.elf"
for w in 0 3; do
  OUT=$(mktemp -d "$PWD/build/t5-q2/repeat-w$w.XXXXXX")
  make -C 5-soc sim ARCH=rv32im_zicsr VARIANT=Forward SYNC_READ=1 \
    RAM_WAIT="$w" DIV_LATENCY=34 ELF="$ELF" \
    SIM_ARGS="+retire-log=$OUT/qrcode.retire +trace=$OUT/qrcode.fst" \
    > "$OUT/qrcode.log" 2>&1 || break
done
```

In the wait-3 archive, `sha256sum -c evidence.sha256` verifies the saved
files. compare.py pairs the retire logs, bus.py checks the waveform
against every retired PC and idle slot, and gaps.py aligns fetch spacing
with divider retirements. Codex ran the simulations, extracted the
waveforms and prepared this comparison.
