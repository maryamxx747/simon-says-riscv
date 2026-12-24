
.text
main:
    li   a0, -1
    jal  draw_board
    li   s5, 0
test_loop:
    mv   a0, s5
    jal  flash
    addi s5, s5, 1
    li   t0, 4
    blt  s5, t0, test_loop
    li   a7, 10
    ecall

.include "graphics.s"
