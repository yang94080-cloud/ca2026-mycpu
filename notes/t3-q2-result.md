# T3 Q2 — Timer tick measurements

The divider-8 run took **100,209 cycles**, 51 fewer than the 100,260 in the
[committed prediction](https://github.com/yang94080-cloud/ca2026-mycpu/blob/fd2101bc39342732a5ed2fc591f0142ed64fee75/notes/t3-q2.md).
The remote main branch matched that commit before measurement. The simulator
stamp includes `pred=T3.Q2@fd2101bc39`.

## irqtrap

| Observation | TICK_DIVISOR=1 | TICK_DIVISOR=8 |
|---|---:|---:|
| Whole-program cycles | 35,528 | 100,209 |
| Retired instructions | 31,550 | 75,240 |
| Timer interrupts in checksum | 6 of 8 | 2 of 8 |
| Sixth interrupt cycle | 9,251 | 72,209 |
| Sixth interrupt PC | `0x80000240` | `0x80000268` |
| First WFI idle cycles | 1,485 | 11,982 |
| Second WFI idle cycles | 1,465 | 11,959 |
| Exit code | 0 | 0 |

Both runs printed these four lines unchanged.

```text
checksum: 88080046
ticks: 6
wfi: 2 more ticks, woken at least twice
mie: 00000000, mip.MTIP: 1, bad causes: 0
```

Only the program's `perf:` line changed, from `6 of 8 ticks landed in the checksum`
to `2 of 8 ticks landed in the checksum`. With the slower timer, the checksum
finished after two interrupts. Interrupts 3 through 6 arrived during
`while (ticks < TICKS)`. The loop kept retiring instructions while it polled.
In contrast, the WFI waits added idle cycles.

The sixth timer trap is on line 71,681 of `irqtrap-8.retire`. The preceding
load at `0x80000264` read 5 from `ticks`. The interrupt arrived before the
branch at `0x80000268` (`bgeu a4,a5,0x80000264`). At cycle 72,265, `mret`
returned to that branch. The loop loaded the updated value 6 and fell through
to `0x8000026c` at cycle 72,269. The two WFI records at `0x800002d8` are on
lines 72,090 and 72,164. Their immediately preceding `idle` counts exclude
the WFI retirement cycles.

## Accounting for the difference

The sixth trap arrived 42 cycles earlier than the estimated 72,251.
The first trap was 7 cycles earlier than the baseline plus 10,500.
The next five intervals each took 12,032 cycles, 7 fewer than the
baseline interval of 1,539 plus 10,500. The handler schedules the next
deadline from the current integer `mtime`, so the phase of the timer
at the read matters.

The store of 8 to `limit` occurred at cycle 72,663, exactly 454 cycles after
the sixth trap. The remaining 27,546 cycles were 9 below the estimate of
27,555. Together these differences account for all 51 cycles.

## perf

Both runs produced identical program output and byte-identical retire logs.
The full program took 17,028 cycles and retired 12,846 instructions. Within
the measured loop, `work` was `50cc2483`, `mcycle` was 3,552, and `minstret`
was 1,410. Events 1 through 8 were 2,142, 128, 0, 0, 0, 0, 0, 0.
The loop had no traps. Changing the CLINT timer rate left its instruction
sequence and divider cost unchanged.

## Local evidence

Paths below are relative to `build/report-validation/pass1/`.

- `t3-q2-tick1.Qi1LEa/` contains the shared `irqtrap.elf`, `irqtrap.log`
  and `irqtrap.retire` for the baseline.
- `t3-q2-tick8.enpxLN/` contains `irqtrap-8.log`, `irqtrap-8.retire`,
  `perf.elf`, `perf-1.log`, `perf-8.log`, both perf retire logs,
  `events.txt`, `analyze.py`, `remote`, `sha256` and `measure.sh`.
- The shared irqtrap ELF has SHA-256
  `afeb1e7304399a4aa1fdbc1bf679cadb1f0dcb0b27b4ae9b3f825bd94464c2ca`.

## Co-simulation

`make -C 3-csr-trap cosim-programs TICK_DIVISOR=8` passed all 16 programs.
The checker used the same timer divisor as the core. For irqtrap, the
75,248 records comprise 75,240 retired instructions and eight interrupt
records. Adding the 24,961 cycles without a record gives 100,209 cycles.
For perf, 12,846 records plus 4,182 cycles without a record gives 17,028.
The raw output is in `t3-q2-tick8.enpxLN/cosim-8.log` under the same directory.
