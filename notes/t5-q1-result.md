# T5 Q1 — The price of the bus

EarlyBranch took **1,687,001 HPM cycles**, 11,416 fewer than the
[pushed prediction](https://github.com/yang94080-cloud/ca2026-mycpu/blob/f16b065173f51cb3c6ab1ad32bafd8b19117d224/notes/t5-q1.md).
Forward matched at **1,736,616 cycles**. Both variants matched the predicted
instruction and data waits. The EarlyBranch difference came from 11,414
fewer flush bubbles and two fewer serialization cycles.

### Matched HPM interval

The same RV32IM_Zicsr DureMark ELF ran on T4 with zero waits and on T5 with
SYNC_READ=1, RAM_WAIT=0 and DIV_LATENCY=34. All four runs exited with code 0
and checksum 1111990183. Each trace wrote 0x7fd to mcountinhibit at
0x800024bc, then zero at 0x80002530 and 0x7fd at 0x80002410. The old mask
applies on the write cycle. Exclude the enabling write and include the freeze.
HPM CPI is hpm_cycles divided by hpm_instret. Predictions below use the
precision recorded in the original table.

| Metric | EarlyBranch T4 | T5 predicted | T5 measured | Forward T4 | T5 predicted | T5 measured |
|---|---:|---:|---:|---:|---:|---:|
| hpm_instret | 921,147 | 921,147 | 921,147 | 921,147 | 921,147 | 921,147 |
| hpm_cycles | 1,226,249 | 1,698,417 | 1,687,001 | 1,264,448 | 1,736,616 | 1,736,616 |
| HPM CPI | 1.331220 | 1.844 | 1.831413 | 1.372689 | 1.885 | 1.885276 |
| hpm1 divider | 0 | 0 | 0 | 0 | 0 | 0 |
| hpm2 taken branches and jumps | 142,033 | 142,033 | 142,033 | 142,033 | 142,033 | 142,033 |
| hpm3 traps | 0 | 0 | 0 | 0 | 0 | 0 |
| hpm4 data hazards | 163,009 | 163,009 | 163,009 | 59,183 | 59,183 | 59,183 |
| hpm5 flush | 142,033 | 142,033 | 130,619 | 284,066 | 284,066 | 284,066 |
| hpm6 instruction wait | 0 | 142,033 | 142,033 | 0 | 142,033 | 142,033 |
| hpm7 data wait | 0 | 330,135 | 330,135 | 0 | 330,135 | 330,135 |
| hpm8 other | 60 | 60 | 58 | 52 | 52 | 52 |

Using the predicted cycle counts before rounding CPI, the measured CPI
errors were −11,416 / 921,147 = −0.012393 and 0 respectively.

### Where the waits overlap

For each variant, all 921,147 retired PCs, instruction words, next PCs
and memory operation types, addresses and widths matched across T4 and T5.
The 256,236 loads and 73,899 stores each added one data wait. The total
of 330,135 explains hpm7. Each of the 142,033 redirects incurred an
instruction wait, accounting for hpm6. Both costs remain fully visible.

For each redirect, compare the idle gap before its target on T5 and T4,
subtracting one cycle if the target itself accesses RAM. On Forward all
142,033 adjusted gaps grew by one. On EarlyBranch 130,617 grew by one
and 11,416 stayed unchanged. All other gaps matched after accounting for
data waits.

- **11,414 flush overlaps.** In 11,274 cases a store immediately preceded
  the redirect and in 140 cases a load did, with no intervening idle slot.
  EarlyBranch redirects in ID. When the older access holds MEM, the branch
  stays in EX. The empty fetch slot tagged as a flush cannot advance.
  The next gap carries the instruction-wait tag. Forward delays its EX
  redirect until EX can move, so both flush slots remain visible.
  See [CPU.scala](https://github.com/yang94080-cloud/ca2026-mycpu/blob/f16b065173f51cb3c6ab1ad32bafd8b19117d224/4-pipeline/src/main/scala/mycpu/pipeline/CPU.scala#L290-L302)
  and [Fetch.scala](https://github.com/yang94080-cloud/ca2026-mycpu/blob/f16b065173f51cb3c6ab1ad32bafd8b19117d224/4-pipeline/src/main/scala/mycpu/pipeline/Fetch.scala#L109-L115).
- **Two serialization overlaps.** The remaining two redirects had no
  immediately preceding memory access and targeted rdinstreth at 0x800001f0
  and rdcycleh at 0x800001dc. Each already had two idle cycles on T4.
  Later arrival of the CSR read removed one cycle of waiting for older
  instructions in each case. The gap remained two cycles.

### EarlyBranch waveform checks

At T5 time 3,409,110 ps the store at 0x80000a88 was waiting in MEM while
the branch at 0x80000a8c stayed in EX. The store retired at 3,409,112 ps
and the branch at 3,409,114 ps. The next two events were instruction wait
and data wait for the target load at 0x800009e8. T4 had a flush at
2,481,592 ps before the same load. See T5 retire lines 1,442,843–1,442,848
and the T4 branch at line 1,179,859.

For the jump at 0x800005a8 to rdcycleh, T4 recorded flush then other at
2,482,090 and 2,482,092 ps. T5 recorded flush then instruction wait at
3,409,770 and 3,409,772 ps. The target retired immediately after these
two slots on each core. Times are clock-low samples from separate runs.

### Cycle reconciliation

Events 2 and 3 count occurrences. Events 1, 4, 5, 6, 7 and 8 partition the
cycles without retirement.

- EarlyBranch gained 460,752 cycles over T4. The sum is
  921,147 + 163,009 + 130,619 + 142,033 + 330,135 + 58 = 1,687,001.
- Forward gained 472,168 cycles over T4. The sum is
  921,147 + 59,183 + 284,066 + 142,033 + 330,135 + 52 = 1,736,616.

### Commands and local evidence

The prediction was verified on origin/main before measurement. ELF SHA-256
was `e96646e97285c2b527dd0861203a40a5afcfecd38b6b30801d139e5f5fd64dbf`.
Use a new directory for a repeat run from the repository root.

```bash
ELF="$PWD/build/sw/mycpu/rv32im_zicsr/duremark.elf"
OUT=$(mktemp -d "$PWD/build/t5-q1/repeat.XXXXXX")
for v in EarlyBranch Forward; do
  make -C 5-soc sim VARIANT="$v" SYNC_READ=1 RAM_WAIT=0 DIV_LATENCY=34 \
    ARCH=rv32im_zicsr ELF="$ELF" SIM_ARGS="+retire-log=$OUT/$v.retire" \
    > "$OUT/$v.log" 2>&1 || break
done
```

| Archive under build/t5-q1/ | EarlyBranch retire lines | Forward retire lines |
|---|---:|---:|
| T4 `t4-baseline.PAT3np/` | 11,280–1,180,165 | 11,182–1,133,570 |
| T5 `run-f16b065.6S17jA/` | 12,921–1,443,213 | 12,823–1,396,618 |

The T5 directory contains commands.sh, both .log and .retire files, the ELF,
disassembly and prediction snapshot. The EarlyBranch follow-up runs saved
partial T4 and T5 waveforms in t4tail.fst and tail.fst with their respective
scripts, logs and CSVs. Both reproduced the original HPM counts.
Run `sha256sum -c evidence.sha256` and `python3 compare.py | diff - summary.txt`
there to verify the archive and paired analysis. Codex ran the measurements,
compared the traces and prepared this report.
