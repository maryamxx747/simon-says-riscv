# check_sequence optimized: scheduled load, one less branch
# Ripes experiment, processor RV32_5S. RV32I only, no keyboard, screen or MMIO.
# The harness is identical in both check_sequence_*.s files. Only the routine differs.
# Results at exit: s4 = tests passed, s6 = 1 PASS / 0 FAIL,
#                  the return values are in the array "results"
.data
# Each case is: length, index, square ID, expected result
cases:
    .word 4,  0, 0, 1           # correct first input
    .word 4,  1, 2, 1           # correct middle input
    .word 4,  3, 3, 2           # correct last input
    .word 4,  1, 3, 0           # wrong square ID
    .word 4,  4, 0, 0           # index equal to length
    .word 4,  7, 0, 0           # index greater than length
    .word 4, -1, 0, 0           # negative index is a huge unsigned number
    .word 0,  0, 0, 0           # empty sequence
results:  .word 0, 0, 0, 0, 0, 0, 0, 0
status:   .word 0
sequence: .byte 0, 2, 1, 3

.text
main:
    la   s0, cases
    la   s1, sequence
    la   s2, results
    li   s3, 8                  # tests left
    li   s4, 0                  # tests passed
test_loop:
    mv   a0, s1
    lw   a1, 0(s0)
    lw   a2, 4(s0)
    lw   a3, 8(s0)
    lw   s5, 12(s0)             # expected result
    jal  check_sequence
    sw   a0, 0(s2)
    bne  a0, s5, next_test
    addi s4, s4, 1
next_test:
    addi s0, s0, 16
    addi s2, s2, 4
    addi s3, s3, -1
    bnez s3, test_loop
    addi t0, s4, -8
    sltiu s6, t0, 1             # 1 only when all 8 tests passed
    la   t0, status
    sw   s6, 0(t0)
    j    program_end

# BEGIN ROUTINE
# check_sequence
# Purpose: check one player input against the stored sequence
# Inputs:  a0 = sequence address, a1 = valid length, a2 = index, a3 = square ID
# Outputs: a0 = 0 wrong/out of bounds, 1 correct so far, 2 round complete
# Changes: a0, t0
check_sequence:
    bgeu a2, a1, wrong_step     # bounds check is kept
    add  t0, a0, a2
    lbu  t0, 0(t0)
    sub  a0, a1, a2             # squares left, fills the load-use slot
    bne  t0, a3, wrong_step
    sltiu a0, a0, 2             # 1 only when this is the last square
    addi a0, a0, 1              # 1 = correct so far, 2 = round complete
    ret
wrong_step:
    li   a0, 0
    ret
# END ROUTINE
program_end:
    nop
