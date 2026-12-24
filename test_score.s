# main
# Purpose: test draw_score against the real bitmap memory
# Inputs: fixed scores 0, 1, 9, 10, 99, 100, 255 and 256
# Outputs: PASS or FAIL in RARS Run I/O, s11 = number of score changes tested
# Changes: all registers, bitmap memory
#
# Every score is drawn after every other score (8 x 8 = 64 changes, so 100 to
# 000 is included). After each change all 1024 bitmap words are compared:
#   digit cell  -> must be exactly white or black as in the picture below
#   other word  -> must be unchanged (draw_score may not touch the squares)
# Finally draw_board runs to prove that it does not erase the score.
.data
score_list: .word 0, 1, 9, 10, 99, 100, 255, 256
ok_msg:  .asciz "PASS\n"
bad_msg: .asciz "FAIL\n"
# Expected digits as pictures, 5 rows of 3. Kept separate from score.s on purpose.
font:
    .ascii "###" "#.#" "#.#" "#.#" "###"    # 0
    .ascii ".#." ".#." ".#." ".#." ".#."    # 1
    .ascii "###" "..#" "###" "#.." "###"    # 2
    .ascii "###" "..#" "###" "..#" "###"    # 3
    .ascii "#.#" "#.#" "###" "..#" "..#"    # 4
    .ascii "###" "#.." "###" "..#" "###"    # 5
    .ascii "###" "#.." "###" "#.#" "###"    # 6
    .ascii "###" "..#" "..#" "..#" "..#"    # 7
    .ascii "###" "#.#" "###" "#.#" "###"    # 8
    .ascii "###" "#.#" "###" "..#" "###"    # 9
.eqv SENTINEL 0x00123456
.eqv SCREEN 0x10040000

.text
.globl main
main:
    # Fill the whole display so that any missed or extra store is visible.
    li   t0, SCREEN
    li   t1, 1024
    li   t2, SENTINEL
fill:
    sw   t2, 0(t0)
    addi t0, t0, 4
    addi t1, t1, -1
    bnez t1, fill

    li   s11, 0
    li   s9, 0                  # index of old score
old_loop:
    li   s10, 0                 # index of new score
new_loop:
    mv   a0, s9
    jal  load_score
    jal  draw_checked
    beqz a0, failed
    mv   a0, s10
    jal  load_score
    mv   s8, a0
    jal  draw_checked           # draw and check preserved registers
    beqz a0, failed
    mv   a0, s8
    li   a1, SENTINEL
    jal  check_bitmap
    beqz a0, failed
    addi s11, s11, 1
    addi s10, s10, 1
    li   t0, 8
    blt  s10, t0, new_loop
    addi s9, s9, 1
    blt  s9, t0, old_loop

    # Clear the display, show 256, then draw the board over it.
    li   t0, SCREEN
    li   t1, 1024
clear:
    sw   zero, 0(t0)
    addi t0, t0, 4
    addi t1, t1, -1
    bnez t1, clear
    li   a0, 256
    jal  draw_score
    mv   a0, zero
    jal  draw_board             # square 0 lit
    li   a0, -1
    jal  draw_board             # all squares dim
    li   a0, 256
    li   a1, -1                 # board mode: outside words are not compared
    jal  check_bitmap
    beqz a0, failed
    la   a0, ok_msg
    j    report
failed:
    la   a0, bad_msg
report:
    li   a7, 4
    ecall
    li   a7, 10
    ecall

# load_score: a0 = list index -> a0 = score. Changes: a0, t0
load_score:
    slli a0, a0, 2
    la   t0, score_list
    add  t0, t0, a0
    lw   a0, 0(t0)
    ret

# draw_checked
# Purpose: call draw_score and check every register it must preserve
# Inputs:  a0 = score
# Outputs: a0 = 1 when sp, gp, tp, s0-s11 and a1-a7 are unchanged, else 0
# Changes: a0-a7, s3-s7, t0-t6
draw_checked:
    addi sp, sp, -48
    sw   ra, 0(sp)
    sw   s0, 4(sp)
    sw   s1, 8(sp)
    sw   s2, 12(sp)
    mv   s0, sp
    li   a1, 101
    li   a2, 102
    li   a3, 103
    li   a4, 104
    li   a5, 105
    li   a6, 106
    li   a7, 107
    li   s2, 202                # known values in the s registers main does not use
    li   s3, 203
    li   s4, 204
    li   s5, 205
    li   s6, 206
    li   s7, 207
    # One sum covers s1-s11, gp and tp. Compare it before and after.
    add  s1, s2, s3
    add  s1, s1, s4
    add  s1, s1, s5
    add  s1, s1, s6
    add  s1, s1, s7
    add  s1, s1, s8
    add  s1, s1, s9
    add  s1, s1, s10
    add  s1, s1, s11
    add  s1, s1, gp
    add  s1, s1, tp
    jal  draw_score
    li   a0, 0
    bne  sp, s0, draw_bad
    sub  s1, s1, s2
    sub  s1, s1, s3
    sub  s1, s1, s4
    sub  s1, s1, s5
    sub  s1, s1, s6
    sub  s1, s1, s7
    sub  s1, s1, s8
    sub  s1, s1, s9
    sub  s1, s1, s10
    sub  s1, s1, s11
    sub  s1, s1, gp
    sub  s1, s1, tp
    bnez s1, draw_bad
    addi a1, a1, -101
    addi a2, a2, -102
    addi a3, a3, -103
    addi a4, a4, -104
    addi a5, a5, -105
    addi a6, a6, -106
    addi a7, a7, -107
    or   a1, a1, a2
    or   a1, a1, a3
    or   a1, a1, a4
    or   a1, a1, a5
    or   a1, a1, a6
    or   a1, a1, a7
    bnez a1, draw_bad
    li   a0, 1
draw_bad:
    mv   sp, s0
    lw   ra, 0(sp)
    lw   s0, 4(sp)
    lw   s1, 8(sp)
    lw   s2, 12(sp)
    addi sp, sp, 48
    ret

# check_bitmap
# Purpose: compare all 1024 bitmap words with the expected picture
# Inputs:  a0 = score, a1 = colour expected outside the digits, -1 = ignore
# Outputs: a0 = 1 when every word is correct, else 0
# Changes: a0, a2-a6, t0-t6
# Digit cells: rows 14-18, columns 11-13 (hundreds), 15-17 (tens), 19-21 (ones)
check_bitmap:
    li   t0, 10
    remu a4, a0, t0             # ones
    divu a0, a0, t0
    remu a3, a0, t0             # tens
    divu a2, a0, t0             # hundreds
    li   t0, SCREEN
    li   t1, 0                  # y
check_row:
    li   t2, 0                  # x
check_pixel:
    lw   t3, 0(t0)
    addi t4, t1, -14            # row inside a digit
    li   t5, 5
    bgeu t4, t5, outside
    addi t5, t2, -11
    li   t6, 11
    bgeu t5, t6, outside
    andi t6, t5, 3              # column inside a digit, 3 = gap
    li   a5, 3
    beq  t6, a5, outside
    srli t5, t5, 2              # 0 hundreds, 1 tens, 2 ones
    mv   a5, a2
    beqz t5, have_digit
    mv   a5, a3
    addi t5, t5, -1
    beqz t5, have_digit
    mv   a5, a4
have_digit:
    slli a6, a5, 4
    sub  a5, a6, a5             # digit * 15
    add  a5, a5, t6
    add  a5, a5, t4             # + row * 3
    slli t4, t4, 1
    add  a5, a5, t4
    la   t5, font
    add  t5, t5, a5
    lbu  t5, 0(t5)
    li   t6, 35                 # '#'
    li   t4, 0
    bne  t5, t6, compare
    li   t4, 0x00FFFFFF
compare:
    bne  t3, t4, bitmap_bad
    j    next_pixel
outside:
    li   t5, -1
    beq  a1, t5, next_pixel
    bne  t3, a1, bitmap_bad
next_pixel:
    addi t0, t0, 4
    addi t2, t2, 1
    li   t5, 32
    blt  t2, t5, check_pixel
    addi t1, t1, 1
    blt  t1, t5, check_row
    li   a0, 1
    ret
bitmap_bad:
    li   a0, 0
    ret

.include "graphics.s"
.include "score.s"
