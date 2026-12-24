# Square IDs match graphics.s. Only sequence[0..length-1] is live.
.eqv CAPACITY 256
.data
.align 2
rng_state: .word 1
length:    .word 0
sequence:  .space CAPACITY

.text
# seed_game
# Inputs: a0 = seed (e.g. milliseconds)
# Outputs: resets length and stores a nonzero 16-bit state
# Changes: a0, t0
seed_game:
    slli a0, a0, 16
    srli a0, a0, 16
    bnez a0, seed_ready
    li   a0, 1
seed_ready:
    sw   a0, rng_state, t0
    sw   zero, length, t0
    ret

# lfsr_next (project brief's Galois LFSR)
# Inputs: a0 = nonzero 16-bit state
# Outputs: a0 = next state
# Changes: a0, t0, t1
lfsr_next:
    andi t0, a0, 1
    srli a0, a0, 1
    beqz t0, lfsr_done
    li   t1, 0xB400
    xor  a0, a0, t1
lfsr_done:
    ret

# add_step
# Inputs: length, sequence and rng_state in memory
# Outputs: a0 = new length, or 0 if full (no state change)
# Changes: a0, t0, t1, t2, t3, updates sequence, length and rng_state
add_step:
    lw   t2, length
    li   t3, CAPACITY
    bgeu t2, t3, sequence_full
    addi sp, sp, -16
    sw   ra, 0(sp)
    sw   t2, 4(sp)
    lw   a0, rng_state
    jal  lfsr_next
    jal  lfsr_next             # consume two fresh bits per square
    sw   a0, rng_state, t0
    andi t1, a0, 3
    lw   t2, 4(sp)
    la   t3, sequence
    add  t3, t3, t2
    sb   t1, 0(t3)
    addi a0, t2, 1
    sw   a0, length, t0
    lw   ra, 0(sp)
    addi sp, sp, 16
    ret
sequence_full:
    li   a0, 0
    ret

# check_sequence
# Inputs: a0 = sequence address, a1 = valid length, a2 = index, a3 = square ID
# Outputs: a0 = 0 wrong/out of bounds, 1 correct so far, 2 round complete
# Changes: a0, t0
check_sequence:
    bgeu a2, a1, wrong_step
    add  t0, a0, a2
    lbu  t0, 0(t0)
    bne  t0, a3, wrong_step
    addi t0, a2, 1
    li   a0, 1
    bne  t0, a1, check_done
    li   a0, 2
check_done:
    ret
wrong_step:
    li   a0, 0
    ret
