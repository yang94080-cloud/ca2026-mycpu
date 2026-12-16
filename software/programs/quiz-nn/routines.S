// SPDX-License-Identifier: MIT
// quiz-nn: write the routines of Problem E of the quiz here, in RV32I assembly.
// The contracts are in quiz-nn.h; the checks in main.c say what each routine
// must compute, and `make -C <task> quiz` prints what it costs.
//
// Rules: base RV32I only (no M, no CSR, no ecall: scripts/quiz-check.py reads this
// object file); a0 and a1 carry the arguments and the results; s0 to s11 and sp
// must come back as they were; a routine may call another one of this file.
// quiz_states (the array of states) is defined by main.c: use
// lui/addi with %hi(quiz_states) and %lo(quiz_states). The tables of the network
// come in through the pointer in a1 of quiz_net.
// Every routine below returns zeros, so every check fails until you replace it.

    .text

    .globl quiz_rank
    .type quiz_rank, @function
quiz_rank:                      # a0 = p * 1197 + o, p = a0, o = a1
    slli    t0, a0, 5
    add     t0, t0, a0
    slli    t0, t0, 2
    add     t0, t0, a0
    slli    t1, t0, 3
    add     t0, t0, t1
    add     a0, t0, a1
    ret
    .size quiz_rank, .-quiz_rank

    .globl quiz_slot
    .type quiz_slot, @function
quiz_slot:                      # a0 = quiz_states + 130 * i, i = a0
    slli    t0, a0, 7
    slli    t1, a0, 1
    add     t0, t0, t1
    lui     t1, %hi(quiz_states)
    addi    t1, t1,  %lo(quiz_states)
    add     a0, t0, t1
    ret
    .size quiz_slot, .-quiz_slot

    .globl quiz_state_copy
    .type quiz_state_copy, @function
quiz_state_copy:                # element dst = element src, dst = a0, src = a1 (even)
    slli    t0, a0, 7    # 128 × dst
    slli    t2, a0, 1    #   2 × dst
    add     t0, t0, t2   # 130 × dst
    slli    t1, a1, 7    # 128 × src
    slli    t2, a1, 1    #   2 × src
    add     t1, t1, t2   # 130 × src
    lui     t3, %hi(quiz_states)
    addi    t3, t3, %lo(quiz_states)
    add     t0, t0, t3    # dst addr
    add     t1, t1, t3    # src addr
    li      t4, 32

.Lstate_copy_loop:
    lw      t2, 0(t1)
    sw      t2, 0(t0)
    addi    t0, t0, 4
    addi    t1, t1, 4
    addi    t4, t4, -1
    bne     t4, x0, .Lstate_copy_loop
    lhu     t2, 0(t1)
    sh      t2, 0(t0)
    ret
    .size quiz_state_copy, .-quiz_state_copy

    .globl quiz_mul16
    .type quiz_mul16, @function
quiz_mul16:                     # a0 = a * b, a = a0, b = a1 from -4096 to 4096
    bge    a1, x0, .Lmul16_start
    sub    a0, x0, a0
    sub    a1, x0, a1

.Lmul16_start:
    li     t0, 0

.Lmul16_loop:
    andi    t1, a1, 1
    beq     t1, x0, .Lmul16_shift
    add     t0, t0, a0

.Lmul16_shift:
    slli     a0, a0, 1
    srli     a1, a1, 1
    bne      a1, x0, .Lmul16_loop
    mv       a0, t0
    ret
    .size quiz_mul16, .-quiz_mul16

    .globl quiz_net
    .type quiz_net, @function
quiz_net:                       # a0 = the sine of u in Q4.12, u = a0, tables at a1
    addi    sp, sp, -32
    sw      ra, 28(sp)
    sw      s0, 24(sp)
    sw      s1, 20(sp)
    sw      s2, 16(sp)
    sw      s3, 12(sp)
    mv      s0, a0
    mv      s1, a1
    lh      s2, 48(s1)
    slli    s2, s2, 12
    mv      s3, x0

.Lnet_loop:
    slli    t0, s3, 1
    add     t0, s1, t0
    lh      a0, 0(t0)
    mv      a1, s0
    jal quiz_mul16
    srai    a0, a0, 12
    slli    t0, s3, 1
    add     t0, s1, t0
    lh      t1, 16(t0)
    add     a0, a0, t1
    li      t2, 16384
    li      t3, 32767
    add     a0, a0, t2
    bge     a0, x0, .Lnet_check
    mv      a0, x0

.Lnet_check:
    bge     t3, a0,  .Lnet_lookup
    mv      a0, t3

.Lnet_lookup:
    srli    t4, a0, 10
    andi    t5, a0, 1023
    slli    t4, t4, 1
    add     t0, s1, t4
    lh      t1, 50(t0)
    lh      t2, 52(t0)
    sw      t1, 8(sp)
    sub     a0, t2, t1
    mv      a1, t5
    jal     quiz_mul16
    srai    a0, a0, 10
    lw      t1, 8(sp)
    add     a0, t1, a0
    mv      a1, a0
    slli    t0, s3, 1
    add     t0, s1, t0
    lh      a0, 32(t0)
    jal     quiz_mul16
    add     s2, s2, a0
    addi    s3, s3, 1
    li      t6, 8
    blt     s3, t6, .Lnet_loop
    srai    a0, s2, 12
    lw      ra, 28(sp)
    lw      s0, 24(sp)
    lw      s1, 20(sp)
    lw      s2, 16(sp)
    lw      s3, 12(sp)
    addi    sp, sp, 32
    ret
    .size quiz_net, .-quiz_net

    .globl quiz_dfs
    .type quiz_dfs, @function
quiz_dfs:                       # a0 = sum over m = n..0 of (x ^ m), n = a0, x = a1
    beq     a0, x0, .Ldfs_done
    addi    sp, sp, -16
    sw      ra, 12(sp)
    xor     t0, a0, a1
    sw      t0, 8(sp)
    addi    a0, a0, -1
    jal     quiz_dfs
    lw      t0, 8(sp)
    add     a0, a0, t0
    lw      ra, 12(sp)
    addi    sp, sp, 16
    ret

.Ldfs_done:
    mv      a0, a1
    ret
    .size quiz_dfs, .-quiz_dfs
