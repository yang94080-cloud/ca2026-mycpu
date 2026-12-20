# T2 Q1 — Counting Divisions in the QR Encoder

I built one RV32IM QR encoder ELF with `QR_TEXT="MYCPU Q36141113 907"`
and ran it on both T2 divider models.

| `DIV_LATENCY` | Cycles | Retired instructions | Extra wait cycles |
|---:|---:|---:|---:|
| 34 | 2316743 | 2056269 | 260474 |
| 66 | 2561895 | 2056269 | 505626 |

## Deriving the counts

An ordinary division adds 34 or 66 wait cycles, while a special division
adds one wait cycle in either model. Subtracting the two wait totals
cancels the special divisions and leaves 32 extra cycles per ordinary
division.

- Ordinary divisions: `(505626 - 260474) / (66 - 34) = 7661`
- Special divisions: `260474 - 34 * 7661 = 0`

Both models retired 2056269 instructions. They ran the same ELF and
produced the same division results. The divider setting changed how
long the core waited before retiring a division.

## Retire log verification

In `build/t2-q1/div34.retire.log`, I counted 7661 `idle 34` entries
and zero `idle 1` entries. This agrees with the counts derived from
the two runs. The second trace is `build/t2-q1/div66.retire.log`.