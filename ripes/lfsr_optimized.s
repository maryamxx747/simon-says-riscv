# LFSR attempt 2: branchless, short constant (best branchless version)
# Measured result: constant time and lower CPI, but slightly MORE cycles than
# the baseline. See README.md. The game therefore keeps the baseline.
# Ripes experiment, processor RV32_5S. RV32I only, no keyboard, screen or MMIO.
# The harness is identical in every lfsr_*.s file. Only the routine differs.
# Results at exit: s4 = tests passed, s6 = 1 PASS / 0 FAIL,
#                  the returned states are in the array "results"
.data
inputs:   .word 0x0001, 0x0002, 0xACE1, 0x8000, 0xFFFF
expected: .word 0xB400, 0x0001, 0xE270, 0x4000, 0xCBFF
results:  .word 0, 0, 0, 0, 0
status:   .word 0

.text
main:
    la   s0, inputs
    la   s1, expected
    la   s2, results
    li   s3, 5                  # tests left
    li   s4, 0                  # tests passed
test_loop:
    lw   a0, 0(s0)              # fixed input state
    lw   s5, 0(s1)              # expected next state
    jal  lfsr_next
    sw   a0, 0(s2)
    bne  a0, s5, next_test
    addi s4, s4, 1
next_test:
    addi s0, s0, 4
    addi s1, s1, 4
    addi s2, s2, 4
    addi s3, s3, -1
    bnez s3, test_loop
    addi t0, s4, -5
    sltiu s6, t0, 1             # 1 only when all 5 tests passed
    la   t0, status
    sw   s6, 0(t0)
    j    program_end

# BEGIN ROUTINE
# lfsr_next
# Purpose: one LFSR step, selecting the XOR value with a bitmask
# Inputs:  a0 = nonzero 16-bit state
# Outputs: a0 = next state
# Changes: a0, t0
lfsr_next:
    andi t0, a0, 1              # low bit: 0 or 1
    sub  t0, zero, t0           # mask: 0x00000000 or 0xFFFFFFFF
    andi t0, t0, 0x2D           # 0 or 0x2D
    slli t0, t0, 10             # 0 or 0xB400, because 0x2D << 10 = 0xB400
    srli a0, a0, 1
    xor  a0, a0, t0             # XOR with 0 changes nothing
    ret
# END ROUTINE
program_end:
    nop
