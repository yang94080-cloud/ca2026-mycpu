# T1 Q3 Results — Counting Dhrystone Loops

Both Dhrystone builds passed their checks on the T1 model.

| Loops | `perf: cycles` | `perf: instret` | `perf: cycles/loop` | Whole-run cycles | Whole-run instret |
|---:|---:|---:|---:|---:|---:|
| 1700 | 831383 | 831382 | 489 | 864123 | 864123 |
| 1800 | 880283 | 880282 | 489 | 913023 | 913023 |

## Cost per loop

The extra 100 iterations used `880283 - 831383 = 48900` cycles.
This gives `48900 / 100 = 489` cycles per iteration. The fixed cost
within the measured region was `831383 - 1700 * 489 = 83` cycles.
Both printed averages were 489 cycles per loop because the program
uses integer division.

## Counter timing

In `build/loops1700/retire.log`, the low-word reads of SimCtrl's
`CYCLE` and `INSTRET` counters appear at these record numbers:

| Sample | `CYCLE_LO` | `INSTRET_LO` | Records strictly between the reads |
|---|---:|---:|---:|
| Before the loop | 11052 | 11092 | 39 |
| After the loop | 842435 | 842474 | 38 |

The cycle measurement spans `842435 - 11052 = 831383` cycles.
The retired-instruction measurement spans `842474 - 11092 = 831382`
instructions. The `INSTRET` start sample was 40 records after the
`CYCLE` start sample, and its end sample was 39 records after the
`CYCLE` end sample. This made the `INSTRET` interval one record
shorter, matching the prediction in [t1-q3.md](t1-q3.md).
The whole-run cycle and instruction counts were equal in both runs.