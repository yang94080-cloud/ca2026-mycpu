# T4 Q1 — Dhrystone with RAM wait states

The [pushed prediction](https://github.com/yang94080-cloud/ca2026-mycpu/blob/80af2ae7e2238c55ef2723e52dacd9abc3c6e976/notes/t4-q1.md)
estimated 698,109 HPM cycles. The measured **636,605 cycles** were 61,504
lower. HPM CPI rose from **1.323159 to 2.619332** (+1.296172). Data waits
matched the prediction. Some redirects overlapped older data accesses.

## Same workload and counting interval

Both runs used EarlyBranch, fetchDepth=4, RV32IM_Zicsr, 500 passes and the
same Dhrystone ELF (SHA-256 `c7cabbfdd4406ee8e8e50b4328f19c9e7533512e67417de86a30d4a54ed59200`).
Both passed the benchmark check and exited with code 0. The formal stamp
contains `pred=T4.Q1@80af2ae7e2`. Both logs retain their original stamps.

Both traces wrote 0 to CSR 0x320 at PC 0x80002130 and then 0x7fd at
0x80002010. The old inhibit mask applies on the write cycle, so the interval
excludes the release and includes the freeze. The PC, instruction and next PC
sequences matched for all 243,041 retirements.

| Measurement | Baseline (0,0) | Prediction (2,3) | Measured (2,3) | Measured − predicted |
|---|---:|---:|---:|---:|
| HPM cycles | 321,582 | 698,109 | 636,605 | −61,504 |
| HPM instret | 243,041 | 243,041 | 243,041 | 0 |
| HPM CPI | 1.323159 | 2.872 | 2.619332 | −0.252668 |
| hpm1 divider busy | 0 | 0 | 0 | 0 |
| hpm2 taken branch or jump | 43,509 | 43,509 | 43,509 | 0 |
| hpm3 trap | 0 | 0 | 0 | 0 |
| hpm4 load-use stall | 35,000 | 35,000 | 35,000 | 0 |
| hpm5 flush bubble | 43,509 | 43,509 | 23,009 | −20,500 |
| hpm6 instruction wait | 0 | 87,018 | 46,018 | −41,000 |
| hpm7 data wait | 0 | 289,509 | 289,509 | 0 |
| hpm8 other | 32 | 32 | 28 | −4 |

The unchanged event predictions reflect the stated baseline assumption.
The committed CPI is rounded. Dividing the predicted cycles by 243,041
gives 2.872392, so the unrounded CPI error is −0.253060.
For comparison with the README benchmark table, the separate benchmark
columns give 321,538 / 243,020 and 636,551 / 243,020 (CPI 1.323 and 2.619).
The partition checks below use only the HPM window.

## Why the counters changed

Both traces contain 58,000 RAM loads and 38,503 RAM stores between the CSR
writes, with no MMIO access in the window. Each of the 96,503 accesses
adds three MEM wait cycles, giving hpm7 = 289,509. The 43,509 redirects
also agree in both traces (27,999 taken branches, 8,505 jal and 7,005 jalr).

With ID redirect at T, the target request can fire at T+1, return at T+3
and reach ID at T+4. For an unobstructed pipeline, the three empty slots
give one flush bubble and two instruction waits. But the
[EX hold logic](https://github.com/yang94080-cloud/ca2026-mycpu/blob/80af2ae7e2238c55ef2723e52dacd9abc3c6e976/4-pipeline/src/main/scala/mycpu/pipeline/CPU.scala#L292-L302)
holds the redirecting instruction in EX while an older RAM operation
occupies MEM. Fetch can refill during those three cycles. The empty ID
slots then do not advance as bubbles. The
[HPM logic](https://github.com/yang94080-cloud/ca2026-mycpu/blob/80af2ae7e2238c55ef2723e52dacd9abc3c6e976/4-pipeline/src/main/scala/mycpu/pipeline/CPU.scala#L544-L556)
counts data waits on a valid MEM operation and bubble events only when MEM
is invalid and there is no trap.

The paired traces identify 20,500 such redirects after 19,500 stores and
1,000 loads. For each, after subtracting any new wait on the target's own
data access, the target had one fewer idle cycle than in the baseline.
For example, the store at 0x80000b28 precedes the taken branch at
0x80000b2c. Its target load at 0x80000b1c has one idle cycle before it in
the baseline and three in the experiment. All three are the load's data
wait. The baseline flush gap has disappeared. A further 1,000 redirects
following loads already had a two-cycle gap before the branch in the
baseline and did not show this overlap.

That leaves 43,509 − 20,500 = 23,009 exposed redirects. The measured
hpm5 is 23,009 and hpm6 is 2 × 23,009 = 46,018. Among these, 23,005
targets add two net cycles after removing their own data waits. Four add
only one. Those four target serializing CSR reads at 0x80000044
(`rdcycleh`) and 0x80000058 (`rdinstreth`), twice each. The later fetch
absorbs one baseline serialization slot each time, consistent with hpm8
falling by four. The total prediction error is −20,500 − 41,000 − 4 =
−61,504 cycles.

## Fetch depth

[Fetch.scala, line 99](https://github.com/yang94080-cloud/ca2026-mycpu/blob/80af2ae7e2238c55ef2723e52dacd9abc3c6e976/4-pipeline/src/main/scala/mycpu/pipeline/Fetch.scala#L97-L114)
uses the current registered occupancy.

```scala
req.valid := io.active && (outstanding + queue.io.count < depth.U)
```

An accepted request at cycle 0 returns at cycle w under
[fixed wait states](https://github.com/yang94080-cloud/ca2026-mycpu/blob/80af2ae7e2238c55ef2723e52dacd9abc3c6e976/4-pipeline/src/main/scala/mycpu/pipeline/WaitStates.scala#L11-L16).
The queue has no flow-through, so the first dequeue is at w+1. Before
that dequeue, w+1 entries are occupied. The strict comparison requires
depth ≥ w+2 to continue issuing every cycle with a ready port and ID
consuming one instruction per cycle. For w=2, three entries are occupied
and 3 < 4. The configured depth of four suffices. The prediction's final
phrase “w + 4” conflicts with its general formula and numeric prediction
of four. The latter two agree with the implementation. The observed hpm6
is fully accounted for by exposed redirects, with no residual for
steady-state fetch starvation.

## Cycle checks and local evidence

- Baseline: 321,582 − 243,041 = 78,541 = 35,000 + 43,509 + 32.
- Experiment: 636,605 − 243,041 = 393,564 = 35,000 + 23,009 + 46,018 + 289,509 + 28.
- Both sums use events 1, 4, 5, 6, 7 and 8. Events 2 and 3 count occurrences.

Under `build/t4-q1/`, the baseline is `baseline.MEPPrD/` (trace lines
13,838–324,401) and the experiment is `run-80af2ae.seFO4Z/` (lines
16,582–390,147). Each has `dhrystone.log` and `dhrystone.retire`.
The experiment also contains `commands.sh`, `bench.log`, `experiment.csv`,
`summary.txt` and `overlap.txt`. The two make targets were run with the
following settings, with OUT set to the absolute experiment directory.

```bash
make -C 4-pipeline sim VARIANT=EarlyBranch ARCH=rv32im_zicsr I_WAIT=2 D_WAIT=3 \
  ELF="$PWD/build/sw/mycpu/rv32im_zicsr/dhrystone.elf" SIM_ARGS="+retire-log=$OUT/dhrystone.retire"
make -C 4-pipeline bench-one VARIANT=EarlyBranch ARCH=rv32im_zicsr I_WAIT=2 D_WAIT=3 \
  BENCH_OUT="$OUT/experiment.csv"
```

To recheck the existing logs, run `python3 count.py` and `python3 overlap.py`
in the experiment directory. Codex ran the simulations, compared the two
traces and prepared this measurement summary.
