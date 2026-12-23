    .text
    .globl main
    .type main, @function
main:
    li   t1, 65
    li   t0, 5
    la   t2, ram_word

.Lram_loop:
    addi t0, t0, -1
    sw   t1, 0(t2)
    bnez t0, .Lram_loop

    li   t0, 5
    li   t2, 0x10001004

.Lputc_loop:
    addi t0, t0, -1
    sw   t1, 0(t2)
    bnez t0, .Lputc_loop
    li   t1, 10
    sw   t1, 0(t2)
    li   a0, 0
    ret
    .data
    .balign 4
ram_word:
    .word 0
