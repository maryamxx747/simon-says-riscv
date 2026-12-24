# draw_square (12 x 12), optimized
# Inputs : a0 = left x, a1 = top y, a2 = colour
# Outputs: none
# Changes: t0, t1, t2
draw_square:
    slli t0, a1, 5              # y * 32
    add  t0, t0, a0             # + x
    slli t0, t0, 2              # * 4 bytes
    li   t1, DISPLAY
    add  t0, t0, t1             # address of top-left pixel
    li   t2, 12                 # rows left
sq_row:
    sw   a2, 0(t0)
    sw   a2, 4(t0)
    sw   a2, 8(t0)
    sw   a2, 12(t0)
    sw   a2, 16(t0)
    sw   a2, 20(t0)
    sw   a2, 24(t0)
    sw   a2, 28(t0)
    sw   a2, 32(t0)
    sw   a2, 36(t0)
    sw   a2, 40(t0)
    sw   a2, 44(t0)
    addi t0, t0, 128            # next row
    addi t2, t2, -1
    bnez t2, sq_row
    ret

