# T2 Q3 — Tracing One Division

I selected a `divu` at PC `0x80001E7C` from the Q1 QR run with
`DIV_LATENCY=34`. The operands were 6 and 10, and the destination
register was `x10`. I reran the same ELF with
`SIM_ARGS="+trace=$PWD/build/t2-q1/q3.fst +trace-start=2316501"`.

## Request and response

The request cycle began at `4641273 ps`, with `req.valid` and
`req.ready` both high. The response cycle began at `4641341 ps`,
when `resp.valid` and the register-file write enable went high.
The difference was 68 ps, or 34 cycles at 2 ps per cycle.
These correspond to cycles 2316507 and 2316541 in the retire log.

| Offset from request | PC | Register write enable |
|---:|---|---:|
| 0–33 | `0x80001E7C` | 0 |
| 34, response and retirement | `0x80001E7C` | 1 |

At the rising edge ending the response cycle, the core wrote
the quotient 0 to `x10` and advanced the PC to `0x80001E80`.

## First two iterations

| State after the rising edge | Waveform time | `quotient` | `remainder` |
|---|---:|---:|---:|
| Setup complete | `4641277 ps` | `0x00000006` | `0x00000000` |
| Iteration 1 complete | `4641279 ps` | `0x0000000C` | `0x00000000` |
| Iteration 2 complete | `4641281 ps` | `0x00000018` | `0x00000000` |

In both iterations, the top bit shifted out of `quotient` was 0.
The trial remainder therefore stayed at 0, which is below the
divisor 10. Each iteration appended a quotient bit of 0 and
shifted `quotient` left by one bit, giving `6 << 1 = 12` and
`12 << 1 = 24`.

## If the core completed the instruction early

If `completes` ignored `execute.io.done`, the core could retire the
division, enable register writeback, and advance the PC before
`resp.valid` went high. `T2CpuSpec` would catch this on the first
waiting cycle because it checks that `retire.valid` and the
register-file write enable remain low until the instruction completes.