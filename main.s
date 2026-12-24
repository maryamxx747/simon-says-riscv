# main
# Inputs: MMIO keyboard and RARS clock
# Outputs: bitmap board, score and Run I/O prompts
# Changes: s0-s4, a0-a3, a7, t0-t6, ra
# s0 = score, s1 = round length, s2 = playback/input index
# s3 = highlight timer, s4 = selected square across procedure calls
.data
watch: .asciz "\nWatch the sequence.\n"
play:  .asciz "Repeat with 1-4.\n"
lost:  .asciz "Game over. Any key restarts.\n"
won:   .asciz "All 256 rounds complete! Any key restarts.\n"
.text
.globl main
main:
restart:
    li   a7, 30
    ecall
    jal  seed_game
    li   s0, 0                  # completed length
    li   a0, -1
    jal  draw_board
    mv   a0, s0
    jal  draw_score
new_round:
    jal  add_step
    beqz a0, victory
    mv   s1, a0
    la   a0, watch
    li   a7, 4
    ecall
    li   a0, 650
    li   a7, 32
    ecall
    li   s2, 0
playback:
    la   t0, sequence
    add  t0, t0, s2
    lbu  a0, 0(t0)
    jal  flash
    addi s2, s2, 1
    blt  s2, s1, playback
    jal  read_key               # discard input left from playback
    la   a0, play
    li   a7, 4
    ecall
    li   s2, 0
    li   s3, 0                  # frames remaining on player highlight
frame:
    jal  read_key
    beqz a0, fade
    addi s4, a0, -49           # ASCII '1'..'4' -> 0..3
    li   t0, 4
    bgeu s4, t0, game_over     # unsigned comparison also rejects negatives
    mv   a3, s4
    la   a0, sequence
    mv   a1, s1
    mv   a2, s2
    jal  check_sequence
    beqz a0, game_over
    mv   s3, a0                # temporarily hold check result across drawing
    mv   a0, s4
    jal  draw_board
    addi s2, s2, 1
    li   t0, 2
    beq  s3, t0, complete
    li   s3, 8
    j    wait_frame
fade:
    beqz s3, wait_frame
    addi s3, s3, -1
    bnez s3, wait_frame
    li   a0, -1
    jal  draw_board
wait_frame:
    li   a0, 20
    li   a7, 32
    ecall
    j    frame
complete:
    mv   s0, s1
    mv   a0, s0
    jal  draw_score
    li   a0, 180
    li   a7, 32
    ecall
    li   a0, -1
    jal  draw_board
    j    new_round
game_over:
    la   a0, lost
    j    end_game
victory:
    la   a0, won
end_game:
    mv   s4, a0
    jal  read_key               # ignore any key buffered before the prompt
    mv   a0, s4
    li   a7, 4
    ecall
    li   a0, -1
    jal  draw_board
restart_wait:
    li   a0, 20
    li   a7, 32
    ecall
    jal  read_key
    beqz a0, restart_wait
    j    restart

# read_key
# Inputs: keyboard MMIO
# Outputs: a0 = ASCII or zero when idle
# Changes: a0, t0, t1
read_key:
    li   t0, 0xffff0000
    lw   t1, 0(t0)
    li   a0, 0                  # idle result fills the load-use delay
    andi t1, t1, 1
    beqz t1, key_done
    lbu  a0, 4(t0)
key_done:
    ret

.include "logic.s"
.include "graphics.s"
.include "score.s"
