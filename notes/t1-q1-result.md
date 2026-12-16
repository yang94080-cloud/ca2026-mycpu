# T1 Q1 Results — UART Console

Both UART runs used the same `strings.elf`. The SimCtrl console counts
are the reference values given in the task README.

| Console configuration | Cycles | Retired instructions |
|---|---:|---:|
| SimCtrl reference | 33624 | 33624 |
| UART divider 17 | 58374 | 58374 |
| UART divider 1 | 36408 | 36408 |

## Polling and hardware stalls

At divider 17, the UART run used 24750 more cycles and retired 24750
more instructions than the SimCtrl reference. The retire log recorded
3138 taken branches from `0x80001354` back to the `STATUS` read at
`0x8000133c`. Each failed polling round executed seven instructions.

At divider 1, both counts fell by `3138 * 7 = 21966`, matching the
[prediction for the second run](t1-q1-divider1-prediction.md).
Both UART runs had `cycles - instret = 0`. The polling instructions
retired normally, and the UART introduced no hardware stall cycles
in either run.

## Writing without polling

Writing directly to `TXDATA` would remove the software polling
instructions. If the FIFO were full, the UART would hold the store
until an entry became available. That wait would add cycles without
adding retired instructions.

Exercise 1.5 supplies the correct store byte strobes, Exercise 1.6
keeps the request active and waits for the response before completing
the store, and Exercise 1.7 routes the request and response through
the data bus. Together these let the UART accept each store once,
including a store that arrives while the FIFO is full.

Retire logs: `build/t1-q1-uart17.retire.log` and
`build/t1-q1-uart1.retire.log`.