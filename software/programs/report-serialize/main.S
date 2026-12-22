    .text
    .globl main
    .type main, @function

main:
    addi sp, sp, -16
    sw   ra, 12(sp)

    li   t0, 5
    li   t2, 0

.Lloop:
    addi t0, t0, -1

    .option push
    .option arch, +zicsr
    csrr t1, mhpmcounter3
    .option pop

    add  t2, t2, t1
    bnez t0, .Lloop

    la   a0, .Lmessage
    call puts
    li   a0, 0

    lw   ra, 12(sp)
    addi sp, sp, 16
    ret

    .size main, .-main

    .section .rodata
.Lmessage:
    .asciz "report-serialize: complete"