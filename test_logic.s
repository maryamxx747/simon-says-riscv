# main
# Inputs: fixed seeds and square IDs
# Outputs: PASS or FAIL in RARS Run I/O
# Changes: a0-a3, a7, s0, t0-t3, ra and game state
.data
ok_msg: .asciz "PASS\n"
bad_msg: .asciz "FAIL\n"
.text
main:
    li a0, 0
    jal seed_game
    lw a0, rng_state
    jal lfsr_next
    li t0, 0xb400
    bne a0, t0, failed
    li a0, 36
    jal seed_game
    jal add_step
    jal add_step
    li a1, 2
    bne a0, a1, failed
    la a0, sequence
    li a2, 0
    li a3, 1
    jal check_sequence
    li t0, 1
    bne a0, t0, failed
    la a0, sequence
    li a2, 1
    jal check_sequence
    bnez a0, failed
    la a0, sequence
    li a3, 2
    jal check_sequence
    bne a0, a1, failed
    la a0, sequence
    li a2, 2
    jal check_sequence
    bnez a0, failed
    li s0, 2
fill:
    jal add_step
    addi s0, s0, 1
    bne a0, s0, failed
    li t0, 256
    blt s0, t0, fill
    jal add_step
    bnez a0, failed
    lw t0, length
    bne t0, s0, failed
    li a0, 1
    jal seed_game
    lw t0, length
    bnez t0, failed
    la a0, ok_msg
    j report
failed:
    la a0, bad_msg
report:
    li a7, 4
    ecall
    li a7, 10
    ecall
.include "logic.s"
