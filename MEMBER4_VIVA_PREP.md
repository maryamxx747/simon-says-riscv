# Viva preparation | Member 4 - Muskan Ejaz (522695)

## 1. My contribution in one minute

I am responsible for the score display, the Ripes experiments and putting the final report together. The score routine shows three digits between the squares. I documented it and wrote tests that read the real bitmap memory. For Part 3, I took two small routines from the game, `lfsr_next` and `check_sequence`, ran them on a simulated 5-stage processor, looked for lost cycles, tried to improve them and measured again. `check_sequence` became faster (13 to 10 cycles for a correct square). The branchless `lfsr_next` did not, and I can explain why.

Be honest if asked: `draw_score` was already in the project when I tested it. My new work there is the testing and documentation.

## 2. draw_score, instruction by instruction

| Code | Meaning |
|---|---|
| `li t0, 0x10040954` | Address of the bottom right pixel of the ones digit. 0x954 = 4 x (32 x 18 + 21), so x = 21, y = 18 |
| `li t1, 3` | Three digits to draw |
| `li t2, 10` | Decimal base |
| `remu t3, a0, t2` | Last decimal digit, for example 256 gives 6 |
| `divu a0, a0, t2` | Remove that digit, 256 becomes 25 |
| `slli t3, t3, 1` | Digit x 2, because each glyph is a 2-byte halfword |
| `la t4, digits` / `add` / `lhu t3, 0(t4)` | Load the 15-bit picture of the digit |
| `li t4, 5` | Five rows |
| `li t5, 3` | Three pixels per row |
| `andi t6, t3, 1` | Take the lowest bit |
| `neg t6, t6` | 1 becomes 0xFFFFFFFF, 0 stays 0 |
| `srli t6, t6, 8` | 0x00FFFFFF (white) or 0 (black) |
| `sw t6, 0(t0)` | Store the pixel. Black is stored too, which erases old digits |
| `srli t3, t3, 1` | Next bit of the picture |
| `addi t0, t0, -4` | One pixel to the left |
| `addi t5, t5, -1` / `bnez` | Repeat for the row |
| `addi t0, t0, -116` | Together with the three -4 steps this is -128 bytes: one row up |
| `addi t4, t4, -1` / `bnez` | Repeat for five rows |
| `addi t0, t0, 624` | Five rows up was -640. Adding 624 leaves -16 bytes: four pixels left, the next digit |
| `addi t1, t1, -1` / `bnez` | Repeat for three digits |
| `ret` | Return to the caller |

## 3. Score in bitmap memory

The display has 32 x 32 units and one word per unit. The word address is `0x10040000 + 4 x (32 x y + x)`. The colour format is 0x00RRGGBB. A digit is like a tiny 3 x 5 mosaic, and its 15 tiles are stored as 15 bits in one halfword. Digit 1 is 0x2492 = `010 010 010 010 010`.

## 4. RARS and Ripes

| RARS | Ripes |
|---|---|
| Runs and debugs the program | Simulates the processor hardware |
| Has bitmap display and MMIO keyboard | Shows pipeline stages, stalls and flushes |
| Can count instructions, no pipeline timing | Counts cycles and instructions, gives CPI |
| Used for the game and Part 2 estimates | Used for Part 3 measurements |

RARS is like reading a recipe step by step. Ripes is like watching the kitchen and timing each cook.

## 5. LFSR

An LFSR shifts a number to the right. If the bit that falls out is 1, it also XORs the number with a constant (0xB400). Starting from 1: 0xB400, 0x5A00, 0x2D00, 0x1680 and so on. It visits all 65,535 nonzero 16-bit values before it repeats. Zero would stay zero for ever, so `seed_game` replaces 0 by 1. The game takes the lowest two bits as the square ID.

## 6. check_sequence

It checks one key press.

1. `bgeu`: is the index inside the sequence? If not, return 0.
2. `add` and `lbu`: load the stored square.
3. `bne`: is it the same as the pressed square? If not, return 0.
4. If index + 1 equals the length, the round is complete: return 2. Otherwise return 1.

## 7. Pipelining

The processor splits each instruction into five stages: IF (fetch), ID (decode and read registers), EX (calculate), MEM (memory), WB (write register). It is like a laundry: while one load dries, the next is already washing. One instruction still takes five cycles, but ideally one finishes every cycle.

## 8. Hazards

- **RAW hazard** (read after write): an instruction needs a value that an earlier one has not written yet. Example: `add t0,...` then `lbu t0, 0(t0)`.
- **Forwarding**: the result is sent directly from a later pipeline register to EX, without waiting for WB. It solves most RAW hazards.
- **Load-use hazard**: a loaded value is ready only after MEM, but the next instruction needs it in EX in the same cycle. Forwarding is too late, so one stall is needed. Example: `lbu t0, 0(t0)` then `bne t0, a3`.
- **Control hazard**: after a branch, the processor does not yet know what to fetch. Ripes continues with the next instruction. If the branch is taken, two fetched instructions are thrown away (flushed).
- **Stall or bubble**: an empty slot in the pipeline. Nothing useful happens in that cycle.

## 9. CPI and speedup

`CPI = cycles / instructions`. Check baseline: 77 / 43 = 1.791. Optimized: 69 / 43 = 1.605.

`Speedup = old cycles / new cycles`. Check: 77 / 69 = 1.116. LFSR: 43 / 45 = 0.956, so it is slower.

CPI alone is not enough: `time = instructions x CPI x clock period`.

## 10. The optimizations

**check_sequence, scheduling.** `sub a0, a1, a2` moves between `lbu` and `bne`. It does not need the loaded byte. The stall slot now does useful work. Saves 1 cycle.

**check_sequence, one branch less.** `length - index` is 1 only for the last square. `sltiu a0, a0, 2` gives 1 for the last square and 0 otherwise, then `addi` gives 2 or 1. No branch, no flush. Correct with more to come: 13 to 10 cycles. Last square: 12 to 10.

**lfsr_next, branchless.** `andi` takes the low bit, `sub` from zero makes a mask of all zeros or all ones, `andi 0x2D` and `slli 10` turn it into 0 or 0xB400, then the normal shift and XOR follow. It takes 9 cycles always. The baseline takes 9 (odd) or 8 (even). So the branch version stays in the game.

## 11. Viva questions

1. **What does a0 contain when draw_score is called?** The number of completed rounds, 0 to 256.
2. **Why are the digits drawn from right to left?** `remu` by 10 gives the last digit first.
3. **Why does the old score disappear?** Every digit cell writes all 15 pixels, including the black ones.
4. **Why is a halfword enough for a digit?** 3 x 5 = 15 pixels, one bit each.
5. **Why do score and squares not overlap?** The squares use rows 0-11 and 20-31. The score uses rows 14-18.
6. **Why does the score stay after a wrong answer?** `game_over` never calls `draw_score` and `draw_board` only writes the squares.
7. **Why is the maximum 256?** The sequence array holds 256 bytes. Then `add_step` returns 0 and the game is won.
8. **How did you test the score?** The test reads all 1024 bitmap words after each of 64 score changes. A second test plays the real game, including 256 rounds.
9. **How do you know your test can find errors?** I ran it with six broken versions of `score.s`. All six failed.
10. **Which processor did you use in Ripes?** RV32_5S: five stages, forwarding and hazard detection, RV32I.
11. **Why could these routines run in Ripes?** They use only RV32I and no screen, keyboard or RARS services.
12. **Does forwarding remove all data hazards?** No. A load followed directly by its user still needs one stall.
13. **Where is the load-use hazard?** `lbu t0, 0(t0)` followed by `bne t0, a3, wrong_step`.
14. **How many cycles does a taken branch lose?** Two in this processor, because the decision is made in EX.
15. **And a branch that is not taken?** None. The next instruction was already the right one.
16. **Why did you choose sub for the empty slot?** It needs only `a1` and `a2`, not the loaded byte, and its result is needed later anyway.
17. **What if the square is wrong after sub changed a0?** `wrong_step` sets `a0` to 0, so the return value is still correct.
18. **How is a negative index rejected?** `bgeu` is unsigned. -1 is read as 4294967295, which is larger than the length.
19. **Why is the branchless LFSR not faster?** The branch costs two cycles but skips three instructions. Without it, all inputs pay for all instructions.
20. **How can CPI go down while time goes up?** More simple instructions lower the average, but the total number of cycles grew from 43 to 45.
21. **When would branchless code win?** With a larger branch penalty, for example a deeper pipeline and badly predictable branches.
22. **Why does the whole program show a smaller speedup (1.036x)?** It includes the test loop, which did not change.
23. **Is the Ripes CPI comparable with the RARS CPI in Part 2?** No. Ripes measured these two routines. Part 2 is an estimate for other code with an assumed cost model.
24. **Did you put the optimized code in the game?** Not in `logic.s`, to keep the baseline and earlier measurements valid. I tested it inside the game and all checks passed.
25. **How did you separate the routine from the test loop?** I used the EX column of the Ripes pipeline table and checked that the difference matches the whole-program totals.
26. **Why replace a seed of zero?** An LFSR with state 0 stays 0, so every square would be the same.
27. **Why does ret cost extra cycles?** It is a jump (`jalr`) decided in EX, so two fetched instructions are flushed.
