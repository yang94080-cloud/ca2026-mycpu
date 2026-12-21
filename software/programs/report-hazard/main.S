    .text
    .globl main
    .type main, @function

main:
    addi    sp, sp, -16
    sw      ra, 12(sp)
    sw      s0, 8(sp)
    la      t2, src
    li      t0, 5
    li      t1, 42

.Lloop:
    addi    t0, t0, -1
    lw      a1, 8(t2)
    nop
    sw      t1, 4(a1)
    bnez    t0, .Lloop

    la      a0, message
    call    puts
    li      a0, 0
    lw      s0, 8(sp)
    lw      ra, 12(sp)
    addi    sp, sp, 16
    ret
    .size main, . - main

    .data
    .balign 4
src:
    .word 0
    .word 0
    .word dst

dst:
    .word 4
    .word 4
    .section .rodata

message:
    .string "report-hazard: complete"
