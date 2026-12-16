# T1 Q1 — Prediction for UART Divider 1

## Parameter

I will run the same UART-console `strings.elf` with `UART_DIVIDER=1`.
In the first run, with `UART_DIVIDER=17`, both `cycles` and `instret`
were 58374. The retire log showed 3138 taken branches back to the
`STATUS` read in `uart_putc`.

## Prediction

With `UART_DIVIDER=1`, I expect 0 failed polling rounds and
0 hardware stall cycles. My predicted counts are:

- `cycles = 36408`
- `instret = 36408`

## Reasoning

At divider 1, a 10-bit UART frame takes 10 cycles to transmit.
From the disassembly, the minimum interval between two writes to
`TXDATA` is `1 + 1 + 5 + 7 + 1 = 15` cycles. The terms count the
return, the next call, the setup instructions, one `STATUS` check,
and the next store. Comparing these two timings, I expect the TX FIFO
to have space for each new byte.

Each taken branch back to `STATUS` adds 7 retired instructions.
If those retries disappear, I subtract `3138 * 7 = 21966` from the
first run's count of 58374. The successful `STATUS` check before
each byte remains in the instruction count.