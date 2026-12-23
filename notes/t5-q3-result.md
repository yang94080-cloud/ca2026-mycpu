# T5 Q3 — RAM and SimCtrl PUTC stores

**Both loops matched the [pushed prediction](https://github.com/yang94080-cloud/ca2026-mycpu/blob/f302a0a8c384fc82381e0c82c11ff49d88ba1f82/notes/t5-q3.md).**
PUTC took one extra cycle per store. Both loops ran on the same Forward core
with SYNC_READ=1, RAM_WAIT=0, DIV_LATENCY=34 and ARCH=rv32im_zicsr.

### Loop measurements

Each window starts at the first retirement of the decrement and includes
the fifth retirement of bnez. Cycles and retire-log lines are one-based.
Cycles per store includes loop control. Each loop writes the 32-bit value
65 five times and takes four branches.

| Metric | RAM | SimCtrl PUTC |
|---|---:|---:|
| Loop PCs | 0x80000054–0x8000005c | 0x8000006c–0x80000074 |
| Store PC | 0x80000058 | 0x80000070 |
| Destination | 0x80001ca0 | 0x10001004 |
| Retire-log lines | 45–68 | 72–95 |
| Cycle range | 65–96 | 100–136 |
| Stores | 5 | 5 |
| Retired instructions | 15 | 15 |
| Data waits (event 7) | 5 | 10 |
| Flush bubbles (event 5) | 8 | 8 |
| Instruction waits (event 6) | 4 | 4 |
| Predicted / measured cycles | 32 / 32 | 37 / 37 |
| Predicted / measured cycles per store | 6.4 / 6.4 | 7.4 / 7.4 |
| Measured minus predicted | 0.0 | 0.0 |

The clock-low event signals match every idle slot in the retire log.
RAM took 15 + 5 + 8 + 4 = 32 cycles. PUTC took 15 + 10 + 8 + 4 = 37.
The four redirects cost 12 cycles in both loops. No additional stall
or overlap correction was needed. The newline store at 0x8000007c wrote
0x0a to PUTC at cycle 140 (line 98), outside both windows. The program
printed five As followed by a newline and exited with code 0.

### AXI write handshakes

AW and W transferred together for every measured store. The B transfer
coincided with store retirement. The first PUTC store used address
0x10001004, data 0x00000041, WSTRB 0xf and response OKAY.

| Store | RAM AW + W | RAM B | PUTC AW + W | PUTC B |
|---:|---:|---:|---:|---:|
| 1 | 66 | 67 | 101 | 103 |
| 2 | 73 | 74 | 109 | 111 |
| 3 | 80 | 81 | 117 | 119 |
| 4 | 87 | 88 | 125 | 127 |
| 5 | 94 | 95 | 133 | 135 |

The first PUTC waveform below uses the D-side master interface at
checker_1. Both VALID and READY must be high for a channel to transfer.

![First PUTC store with AW and W at cycle 101 and B at cycle 103](../5-soc/doc/t5-q3-putc.svg)

| Cycle | ps | AWVALID | AWREADY | WVALID | WREADY | BVALID | BREADY | Action |
|---:|---:|---:|---:|---:|---:|---:|---:|---|
| 101 | 3882 | 1 | 1 | 1 | 1 | 0 | 1 | AW and W handshake |
| 102 | 3884 | 0 | 0 | 0 | 0 | 0 | 1 | SimCtrl PUTC pulse |
| 103 | 3886 | 0 | 0 | 0 | 0 | 1 | 1 | B handshake and store retirement |

The [crossbar](https://github.com/yang94080-cloud/ca2026-mycpu/blob/f302a0a8c384fc82381e0c82c11ff49d88ba1f82/5-soc/src/main/scala/mycpu/soc/Axi4LiteXbar.scala#L99-L127)
uses AW to route W and remembers the selected slave for B. It returns
the response after both request channels have transferred. With zero
RAM wait states the [RAM write channel](https://github.com/yang94080-cloud/ca2026-mycpu/blob/f302a0a8c384fc82381e0c82c11ff49d88ba1f82/5-soc/src/main/scala/mycpu/soc/Axi4LiteSlave.scala#L115-L144)
can respond on the next cycle. On the device route,
[MemPortSlave](https://github.com/yang94080-cloud/ca2026-mycpu/blob/f302a0a8c384fc82381e0c82c11ff49d88ba1f82/5-soc/src/main/scala/mycpu/soc/MemPortSlave.scala#L43-L98)
queues AW and W at 101 and presents the write at 102.
[SimCtrl](https://github.com/yang94080-cloud/ca2026-mycpu/blob/f302a0a8c384fc82381e0c82c11ff49d88ba1f82/common/src/main/scala/mycpu/common/SimCtrl.scala#L45-L68)
accepts and answers in that same cycle. The registered b_valid makes
the response visible at 103. BREADY remained high throughout.

### Reproduction and local evidence

The prediction on origin/main was checked before simulation. The original
ELF SHA-256 is `d6b00d1a840bcf494c79ddbca8b75ddfe261c1d869af5fb742e97f5a400d9506`.
To repeat the measurement from the repository root in a new directory:

```bash
ELF="$PWD/build/t5-q3/compile.XhR8UK/sw/mycpu/rv32im_zicsr/report-device.elf"
OUT=$(mktemp -d "$PWD/build/t5-q3/repeat.XXXXXX")
make -C 5-soc sim ARCH=rv32im_zicsr VARIANT=Forward SYNC_READ=1 \
  RAM_WAIT=0 DIV_LATENCY=34 ELF="$ELF" \
  SIM_ARGS="+retire-log=$OUT/device.retire +trace=$OUT/device.fst" > "$OUT/device.log" 2>&1
```

The archive at `build/t5-q3/run-f302a0a.owL5cz/` includes command.sh,
device.log, device.retire, device.fst and the first PUTC store in putc.fst,
putc.vcd, putc.csv and putc.svg. The clip preserves the original stamp.
Use `sha256sum -c evidence.sha256` and `python3 analyze.py | diff - summary.txt`
there to verify the files and counts. Codex ran the simulation, aligned the
waveform with the retire log and prepared this comparison.
