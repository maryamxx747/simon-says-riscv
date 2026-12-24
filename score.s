.data
# 3x5 glyphs, most significant row first
digits: .half 0x7b6f,0x2492,0x73e7,0x73cf,0x5bc9,0x79cf,0x79ef,0x7249,0x7bef,0x7bcf
.text
# draw_score
# Purpose: show the score as three decimal digits (000-256) on the bitmap
# Inputs: a0 = completed rounds (0-256)
# Outputs: three decimal digits between the squares, including leading zeros
#          (white 0x00FFFFFF on black, no return value in a register)
# Changes: a0, t0-t6 (all s registers, a1-a7, sp and ra are preserved)
# Method: draws from the ones digit to the hundreds digit, bottom-right pixel
#         first. All 15 pixels of a digit are stored, so old pixels are cleared.
draw_score:
    li   t0, 0x10040954        # x=21, y=18, bottom right of last digit
    li   t1, 3
    li   t2, 10
score_digit:
    remu t3, a0, t2
    divu a0, a0, t2
    slli t3, t3, 1
    la   t4, digits
    add  t4, t4, t3
    lhu  t3, 0(t4)
    li   t4, 5
score_row:
    li   t5, 3
score_pixel:
    andi t6, t3, 1
    neg  t6, t6
    srli t6, t6, 8
    sw   t6, 0(t0)
    srli t3, t3, 1
    addi t0, t0, -4
    addi t5, t5, -1
    bnez t5, score_pixel
    addi t0, t0, -116
    addi t4, t4, -1
    bnez t4, score_row
    addi t0, t0, 624
    addi t1, t1, -1
    bnez t1, score_digit
    ret
