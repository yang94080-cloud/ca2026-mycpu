// SPDX-License-Identifier: MIT
// quiz-arith: write the routines of Problem C of the quiz here, in RV32I
// assembly. The contracts are in quiz-arith.h; the checks in main.c say what each
// routine must compute, and `make -C <task> quiz` prints what it costs.
//
// Rules: base RV32I only (no M, no CSR, no ecall: scripts/quiz-check.py reads this
// object file); a0 and a1 carry the arguments and the results; s0 to s11 and sp
// must come back as they were; a routine may call another one of this file.
// Every routine below returns zeros, so every check fails until you replace it.

    .text

    .globl quiz_mulu
    .type quiz_mulu, @function
quiz_mulu:                      # a0 = a * b modulo 2^32, a = a0, b = a1
    li      t0, 0

.Lmulu_loop:
    andi    t1, a1, 1
    beq     t1, x0, .Lmulu_shift
    add     t0, t0, a0

.Lmulu_shift:
    slli     a0, a0, 1
    srli     a1, a1, 1
    bne      a1, x0, .Lmulu_loop
    mv       a0, t0
    ret
    .size quiz_mulu, .-quiz_mulu

    .globl quiz_qmul15
    .type quiz_qmul15, @function
quiz_qmul15:                    # a0 = a * b in Q15, rounded, a tie away from zero
    xor     t0, a0, a1
    slt     t0, t0, x0

    bge     a0, x0, .Lqmul15_abs_b
    sub     a0, x0, a0

.Lqmul15_abs_b:
    bge     a1, x0, .Lqmul15_multiply
    sub     a1, x0, a1

.Lqmul15_multiply:
    addi    sp, sp, -16
    sw      ra, 12(sp)
    sw      t0, 8(sp)

    jal     ra, quiz_mulu

    lw      t0, 8(sp)
    lw      ra, 12(sp)
    addi    sp, sp, 16

    li      t1, 16384
    add     a0, a0, t1
    srli    a0, a0, 15
    beq     t0, x0, .Lqmul15_done
    sub     a0, x0, a0

.Lqmul15_done:
    ret
    .size quiz_qmul15, .-quiz_qmul15

    .globl quiz_udivmod
    .type quiz_udivmod, @function
quiz_udivmod:                   # a0 = n / d, a1 = n % d (unsigned, d != 0)
    li      t0, 0
    li      t1, 32

.Ludivmod_loop:
    srli    t2, a0, 31
    slli    a0, a0, 1
    slli    t0, t0, 1
    or      t0, t0, t2
    bltu    t0, a1, .Ludivmod_next
    sub     t0, t0, a1
    ori     a0, a0, 1

.Ludivmod_next:
    addi    t1, t1, -1
    bne     t1, x0, .Ludivmod_loop
    mv      a1, t0
    ret


    ret
    .size quiz_udivmod, .-quiz_udivmod

    .globl quiz_isqrt
    .type quiz_isqrt, @function
quiz_isqrt:                     # a0 = floor(sqrt(x)), a1 = x - a0 * a0
    li      t0, 0
    li      t1, 0
    li      t2, 16

.Lisqrt_loop:
    srli    t3, a0, 30
    slli    a0, a0, 2
    slli    t0, t0, 2
    or      t0, t0, t3
    slli    t4, t1, 2
    addi    t4, t4, 1
    slli    t1, t1, 1
    bltu    t0, t4, .Lisqrt_next
    sub     t0, t0, t4
    ori     t1, t1, 1

.Lisqrt_next:
    addi    t2, t2, -1
    bne     t2, x0, .Lisqrt_loop
    mv      a1, t0
    mv      a0, t1
    ret
    .size quiz_isqrt, .-quiz_isqrt

    .globl quiz_smin
    .type quiz_smin, @function
quiz_smin:                      # a0 = the smaller of a0 and a1 (signed)
    slt     t0, a0, a1
    sub     t0, x0 ,t0
    and     a0, a0, t0
    xori    t0, t0, -1
    and     a1, a1, t0
    or      a0, a0, a1
    ret
    .size quiz_smin, .-quiz_smin

    .globl quiz_clz5
    .type quiz_clz5, @function
quiz_clz5:                      # a0 = the leading zeros of a0 (a0 != 0)
    li      t0, 0
    srli    t1, a0, 16
    bne     t1, x0, .Lclz_check8
    addi    t0, t0, 16
    slli    a0, a0, 16

.Lclz_check8:
    srli    t1, a0, 24
    bne     t1, x0, .Lclz_check4
    addi    t0, t0, 8
    slli    a0, a0, 8

.Lclz_check4:
    srli    t1, a0, 28
    bne     t1, x0, .Lclz_check2
    addi    t0, t0, 4
    slli    a0, a0, 4

.Lclz_check2:
    srli    t1, a0, 30
    bne     t1, x0, .Lclz_check
    addi    t0, t0, 2
    slli    a0, a0, 2

.Lclz_check:
    srli    t1, a0, 31
    bne     t1, x0, .Lclz_check_done
    addi    t0, t0, 1

.Lclz_check_done:
    mv      a0, t0
    ret
    .size quiz_clz5, .-quiz_clz5
