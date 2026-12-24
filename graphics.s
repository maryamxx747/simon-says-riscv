# graphics.s 
.eqv DISPLAY 0x10040000

.data
.align 2
sq_x:   .word 3, 17, 3, 17          # left x of squares 0-3
sq_y:   .word 0, 0, 20, 20          # top y of squares 0-3
dim:    .word 0x00400000, 0x00004000, 0x00000040, 0x00404000
bright: .word 0x00FF0000, 0x0000FF00, 0x000000FF, 0x00FFFF00

.text
# draw_pixel
# Inputs : a0 = x, a1 = y, a2 = colour
# Outputs: none
# Changes: t0, t1
draw_pixel:
    li   t0, DISPLAY
    slli t1, a1, 5
    add  t1, t1, a0
    slli t1, t1, 2
    add  t0, t0, t1
    sw   a2, 0(t0)
    ret

# draw_square (12 x 12)
# Inputs : a0 = left x, a1 = top y, a2 = colour
# Outputs: none
# Changes: a0, a1, t0, t1 (s registers and ra are saved and restored)
draw_square:
    addi sp, sp, -24
    sw   ra, 0(sp)
    sw   s0, 4(sp)
    sw   s1, 8(sp)
    sw   s2, 12(sp)
    sw   s3, 16(sp)
    sw   s4, 20(sp)
    mv   s0, a0                 # left x
    mv   s1, a1                 # current y
    li   s2, 0                  # row
    li   s4, 12                 # size
sq_row:
    li   s3, 0                  # column
sq_col:
    add  a0, s0, s3
    mv   a1, s1
    jal  draw_pixel             # a2 still holds the colour
    addi s3, s3, 1
    blt  s3, s4, sq_col
    addi s1, s1, 1
    addi s2, s2, 1
    blt  s2, s4, sq_row
    lw   ra, 0(sp)
    lw   s0, 4(sp)
    lw   s1, 8(sp)
    lw   s2, 12(sp)
    lw   s3, 16(sp)
    lw   s4, 20(sp)
    addi sp, sp, 24
    ret

# draw_board
# Inputs : a0 = square to light (0-3), or -1 for none
# Outputs: none
# Changes: a0, a1, a2, t0, t1
draw_board:
    addi sp, sp, -12
    sw   ra, 0(sp)
    sw   s0, 4(sp)
    sw   s1, 8(sp)
    mv   s0, a0                 # lit square
    li   s1, 0                  # i
board_loop:
    slli t1, s1, 2              # offset = i * 4
    la   t0, dim
    bne  s1, s0, pick
    la   t0, bright
pick:
    add  t0, t0, t1
    lw   a2, 0(t0)              # colour
    la   t0, sq_x
    add  t0, t0, t1
    lw   a0, 0(t0)
    la   t0, sq_y
    add  t0, t0, t1
    lw   a1, 0(t0)
    jal  draw_square
    addi s1, s1, 1
    li   t0, 4
    blt  s1, t0, board_loop
    lw   ra, 0(sp)
    lw   s0, 4(sp)
    lw   s1, 8(sp)
    addi sp, sp, 12
    ret

# flash: light one square, then turn it off
# Inputs : a0 = square (0-3)
# Outputs: none
# Changes: a0, a1, a2, a7, t0, t1
flash:
    addi sp, sp, -4
    sw   ra, 0(sp)
    jal  draw_board
    li   a0, 400
    li   a7, 32
    ecall
    li   a0, -1
    jal  draw_board
    li   a0, 200
    li   a7, 32
    ecall
    lw   ra, 0(sp)
    addi sp, sp, 4
    ret
