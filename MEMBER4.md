# Simon Says | Member 4 - Score and Ripes analysis

## 1. Member information

| Name | Registration | Responsibilities |
|---|---|---|
| Muskan Ejaz | 522695 | Score display, Ripes experiments and final report assembly |

The score routine `draw_score` was already in the project and already called by `main.s`. My work on it was to review it, document it and test it. No instruction was changed. The Ripes programs, their optimized versions, the measurements and the score tests are new.

## 2. Score display

The score is the length of the longest completed sequence, from 000 to 256. `main.s` keeps it in `s0` and calls `draw_score` at two places only: after a restart (score 0) and after a completed round. A wrong or invalid key jumps to `game_over`, which never calls `draw_score`, so the old score stays on the screen.

The display is 32 x 32 units. Each unit is one 32-bit word starting at 0x10040000:

    address = 0x10040000 + 4 x (32 x y + x)

The digits use rows 14-18. The hundreds digit is in columns 11-13, the tens in 15-17 and the ones in 19-21. The squares use rows 0-11 and 20-31, so the two can never overlap.

## 3. Digit glyphs

Each digit is a 3 x 5 picture, so it needs 15 bits and fits in one halfword. A 1 bit is a white pixel and a 0 bit is black. The most significant row comes first. Digit 2 is 0x73E7:

    111    ###
    001    ..#
    111    ###
    100    #..
    111    ###

## 4. Procedure interface

| Item | Value |
|---|---|
| Purpose | Show the score as three decimal digits with leading zeros |
| Input | `a0` = completed rounds, 0 to 256 |
| Output | 45 words in bitmap memory, no return register |
| Registers changed | `a0`, `t0`-`t6` |
| Registers preserved | `s0`-`s11`, `a1`-`a7`, `sp`, `gp`, `tp`, `ra` |

It works from right to left. `remu` by 10 gives the last digit and `divu` by 10 removes it. The routine starts at the bottom right pixel (x = 21, y = 18), because the lowest glyph bit is the bottom right pixel. Each bit becomes a colour without a branch: `neg` turns 1 into 0xFFFFFFFF and 0 into 0, and `srli` by 8 gives 0x00FFFFFF (white) or 0 (black). Since black pixels are also stored, every old digit is erased automatically.

## 5. Score tests

`test_score.s` runs in RARS and reads the real bitmap memory.

- Scores 000, 001, 009, 010, 099, 100, 255 and 256.
- Every score is drawn after every other score, 64 changes in total. This includes 100 to 000.
- After each change all 1024 words are compared. Digit cells must match a picture stored separately in the test. All other words must still hold a marker value.
- `s1`-`s11`, `a1`-`a7`, `sp`, `gp` and `tp` are checked after each call.
- `draw_board` is called after `draw_score` to show that the score survives.

`ScoreTest.java` plays the real `main.s` through the RARS 1.6 API and checks the whole screen before every input.

| No. | Behaviour | Checked by | Result |
|---:|---|---|---|
| 1 | Start shows 000 | ScoreTest, screenshot | PASS |
| 2 | Round 1 shows 001 | ScoreTest, screenshot | PASS |
| 3 | Round 2 shows 002 | ScoreTest | PASS |
| 4 | Partial match does not change the score | ScoreTest (round 4, two correct inputs) | PASS |
| 5 | Wrong answer keeps the score | ScoreTest (003 and 011 kept), GameTest (006), screenshot | PASS |
| 6 | Invalid key does not add to the score | ScoreTest (keys 0 and 5), GameTest | PASS |
| 7 | Restart shows 000 | ScoreTest, GameTest, screenshot | PASS |
| 8 | Winning all 256 rounds shows 256 | ScoreTest `win` | PASS |
| 9 | Old digit pixels are cleared | test_score.s | PASS |
| 10 | Score does not overlap the squares | test_score.s, ScoreTest | PASS |
| 11 | Drawing the board keeps the score | test_score.s, ScoreTest | PASS |
| 12 | Registers are preserved | test_score.s | PASS |

Output of the runs:

    test_score.s          PASS, 64 score changes
    ScoreTest             PASS, 4 games, 85210 checks, 83 full screens
    ScoreTest win         PASS, final score 256, restart 000, 622084 checks

To check that `test_score.s` can really fail, I also ran it with six broken copies of `score.s`: a wrong glyph, black pixels not stored, digits shifted by one pixel, and `a3`, `s5` or `s2` overwritten. All six gave FAIL.

## 6. Introduction to Ripes

RARS runs a program and shows its registers and memory, but it does not model a pipeline. Ripes simulates a processor cycle by cycle. It shows which instruction is in each stage and counts clock cycles and retired instructions, so it can measure a real CPI for the chosen processor model.

## 7. Processor configuration

| Setting | Value |
|---|---|
| Version | Ripes 2.3.1, Windows |
| Processor | `RV32_5S`, 5 stages (IF, ID, EX, MEM, WB) |
| Forwarding | Yes |
| Hazard detection | Yes |
| ISA | RV32I |
| Cache simulation | Off |
| Branch handling | Next instruction is fetched as if not taken, decision in EX |

All versions use the same processor, the same fixed inputs and the same test loop. Only the routine is different.

## 8. LFSR baseline

An LFSR (linear feedback shift register) makes a pseudo-random series from a 16-bit number. If the lowest bit is 1, the shifted value is also XORed with 0xB400.

    lfsr_next:
        andi t0, a0, 1
        srli a0, a0, 1
        beqz t0, lfsr_done
        li   t1, 0xB400          # two instructions: lui + addi
        xor  a0, a0, t1
    lfsr_done:
        ret

| Input | Lowest bit | Expected | Ripes result |
|---|---:|---|---|
| 0x0001 | 1 | 0xB400 | PASS |
| 0x0002 | 0 | 0x0001 | PASS |
| 0xACE1 | 1 | 0xE270 | PASS |
| 0x8000 | 0 | 0x4000 | PASS |
| 0xFFFF | 1 | 0xCBFF | PASS |

## 9. LFSR pipeline analysis

**Branch not taken (odd input).** All seven instructions run one after another. Only `ret` loses two cycles. Cost: 7 + 2 = 9 cycles.

**Branch taken (even input).** The branch is decided in EX. By then two wrong instructions are already in the pipeline and must be thrown away. This part of the Ripes table is for input 0x0002:

| Instruction | 37 | 38 | 39 | 40 | 41 | 42 | 43 | 44 |
|---|---|---|---|---|---|---|---|---|
| `andi t0,a0,1` | IF | ID | EX | MEM | WB | | | |
| `srli a0,a0,1` | | IF | ID | EX | MEM | WB | | |
| `beqz t0,lfsr_done` | | | IF | ID | EX | MEM | WB | |
| `lui t1,0xB` | | | | IF | ID | flushed | | |
| `addi t1,t1,1024` | | | | | IF | flushed | | |
| `ret` | | | | | | IF | ID | EX |

Cost: 4 instructions + 2 (branch) + 2 (`ret`) = 8 cycles. The even path skips three instructions but pays two cycles for it, so it is only one cycle faster than the odd path.

**Data dependencies.** `beqz` needs `t0` from `andi`, `addi` needs `t1` from `lui`, and `xor` needs `a0` and `t1`. These are RAW dependencies between ALU instructions. Forwarding passes the values directly to EX, so there are no data stalls.

## 10. LFSR optimization

The idea was to remove the branch. A bitmask selects either 0 or 0xB400, and XOR with 0 changes nothing.

| Attempt | Method | Instructions per call | Cycles per call |
|---|---|---:|---:|
| Baseline | Branch | 7 odd, 4 even | 9 odd, 8 even |
| `lfsr_branchless_li.s` | Mask AND 0xB400 | 8 | 10 |
| `lfsr_optimized.s` | Mask AND 0x2D, then shift left 10 | 7 | 9 |

The second attempt uses 0xB400 = 0x2D << 10. The small constant fits in `andi`, so the `lui` + `addi` pair is not needed:

    andi t0, a0, 1
    sub  t0, zero, t0        # 0 or 0xFFFFFFFF
    andi t0, t0, 0x2D        # 0 or 0x2D
    slli t0, t0, 10          # 0 or 0xB400
    srli a0, a0, 1
    xor  a0, a0, t0
    ret

**Result: the branchless version is not faster.** It needs 9 cycles for every input. The baseline needs 9 for odd and 8 for even inputs. On the fixed workload it takes 45 cycles instead of 43.

The reason is that the taken branch costs only two cycles here and skips three instructions. Removing the branch removes the flush but adds those instructions back. The CPI becomes *lower* (1.286 against 1.483) while the time becomes *longer*. This shows that CPI alone cannot decide which program is faster; the instruction count matters too.

The branchless version has one advantage: its time does not depend on the data. It could win on a processor with a larger branch penalty. For our processor I recommend the baseline, so the game keeps it.

## 11. check_sequence baseline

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

It returns 0 for a wrong square or invalid index, 1 for a correct square with more to come, and 2 for a completed round. `bgeu` compares unsigned numbers, so a negative index looks like a very large number and is rejected by the same check.

| Case (sequence 0, 2, 1, 3) | Index | Length | Square | Expected | Baseline | Optimized |
|---|---:|---:|---:|---:|---|---|
| Correct first | 0 | 4 | 0 | 1 | PASS | PASS |
| Correct middle | 1 | 4 | 2 | 1 | PASS | PASS |
| Correct last | 3 | 4 | 3 | 2 | PASS | PASS |
| Wrong square | 1 | 4 | 3 | 0 | PASS | PASS |
| Index = length | 4 | 4 | 0 | 0 | PASS | PASS |
| Index > length | 7 | 4 | 0 | 0 | PASS | PASS |
| Negative index | -1 | 4 | 0 | 0 | PASS | PASS |
| Empty sequence | 0 | 0 | 0 | 0 | PASS | PASS |

## 12. Load-use and control hazards

`lbu` gets the byte from memory at the end of MEM. The next instruction, `bne`, wants it at the start of EX, which is the same cycle. Forwarding cannot send a value back in time, so the hazard unit holds `bne` in ID for one cycle and puts a bubble in EX. From the Ripes table:

| Instruction | 18 | 19 | 20 | 21 | 22 | 23 | 24 |
|---|---|---|---|---|---|---|---|
| `lbu t0,0(t0)` | IF | ID | EX | MEM | WB | | |
| `bne t0,a3` | | IF | ID | **stall** | EX | MEM | WB |
| `addi t0,a2,1` | | | IF | **stall** | ID | EX | MEM |

After the bubble, `t0` is forwarded from WB to EX.

Other observations:

- `add` to `lbu` is a RAW dependency solved by forwarding, without a stall.
- `addi t0` to the second `bne` is also solved by forwarding.
- `bne t0, a1, check_done` is taken for every correct square except the last one. It flushes two instructions to skip only one (`li a0, 2`).
- `ret` always flushes two instructions.

The second pipeline table in Ripes also shows a `-` for `ret` after the taken `bne`. This is not another stall. The wrong path had already fetched the same `ret`, and Ripes draws both fetches in one row.

## 13. check_sequence optimization

    check_sequence:
        bgeu a2, a1, wrong_step
        add  t0, a0, a2
        lbu  t0, 0(t0)
        sub  a0, a1, a2          # squares left, fills the slot
        bne  t0, a3, wrong_step
        sltiu a0, a0, 2          # 1 only for the last square
        addi a0, a0, 1           # result 1 or 2
        ret
    wrong_step:
        li   a0, 0
        ret

1. **Scheduling.** `sub` does not need the loaded byte, so it moves between `lbu` and `bne`. The processor does useful work instead of waiting.
2. **One branch less.** After the bounds check, `length - index` is at least 1. It equals 1 only for the last square. `sltiu` turns this into 1 or 0 and `addi` makes the result 2 or 1.

| Instruction | 18 | 19 | 20 | 21 | 22 | 23 | 24 |
|---|---|---|---|---|---|---|---|
| `lbu t0,0(t0)` | IF | ID | EX | MEM | WB | | |
| `sub a0,a1,a2` | | IF | ID | EX | MEM | WB | |
| `bne t0,a3` | | | IF | ID | EX | MEM | WB |

The bounds check, the arguments, the return values and the changed registers (`a0`, `t0`) are the same as before. No memory access was added.

| Path | Baseline cycles | Optimized cycles | Speedup |
|---|---:|---:|---:|
| Correct, more to come | 13 | 10 | 1.30x |
| Correct, last square | 12 | 10 | 1.20x |
| Wrong square | 11 | 11 | 1.00x |
| Invalid index or empty | 7 | 7 | 1.00x |

## 14. Performance comparison

Routine only, for the complete fixed workload (5 LFSR inputs, 8 check inputs):

| Metric | LFSR baseline | LFSR branchless | Check baseline | Check optimized |
|---|---:|---:|---:|---:|
| Instructions | 29 | 35 | 43 | 43 |
| Load-use stalls | 0 | 0 | 4 | 0 |
| Flush bubbles | 14 | 10 | 30 | 26 |
| Cycles | 43 | 45 | 77 | 69 |
| CPI | 1.483 | 1.286 | 1.791 | 1.605 |

Whole program as shown in the Ripes window, including the test loop:

| Metric | LFSR baseline | LFSR branchless | Check baseline | Check optimized |
|---|---:|---:|---:|---:|
| Instructions retired | 99 | 105 | 162 | 162 |
| Cycles | 137 | 139 | 232 | 224 |
| CPI | 1.384 | 1.324 | 1.432 | 1.383 |

The difference between versions is the same in both tables (+2 and -8 cycles), because the test loop is identical.

These CPI values are measured by Ripes. The CPI values in README.md (1.449, 1.857) and MEMBER3.md (1.445, 1.184) are estimates made from RARS instruction counts for other code. The two groups must not be compared directly.

## 15. CPI and speedup calculations

    CPI             = cycles / instructions
    Speedup         = baseline cycles / optimized cycles
    Cycle reduction = (baseline cycles - optimized cycles) / baseline cycles x 100
    CPI reduction   = (baseline CPI - optimized CPI) / baseline CPI x 100

| Routine only | lfsr_next | check_sequence |
|---|---:|---:|
| Baseline CPI | 43 / 29 = 1.483 | 77 / 43 = 1.791 |
| Optimized CPI | 45 / 35 = 1.286 | 69 / 43 = 1.605 |
| Speedup | 43 / 45 = 0.956x (slower) | 77 / 69 = 1.116x |
| Cycle reduction | -4.7% (more cycles) | 10.4% |
| CPI reduction | 13.3% | 10.4% |

For the whole programs the speedups are 137 / 139 = 0.986x and 232 / 224 = 1.036x. They are closer to 1 because the unchanged test loop is included.

## 16. Screenshot evidence

All images are real captures of the RARS 1.6 and Ripes 2.3.1 windows, cropped to the window edges. For the gameplay images a small script pressed the keys in the MMIO keyboard tool. The original images `1.1.png` and `1.2.png` are kept.

| Evidence | File in `screenshots/` |
|---|---|
| Initial game, 000 | `score_01_initial_000.png` |
| After round 1 and round 3 | `score_02_round1_001.png`, `score_03_round3_003.png` |
| Game over, 003 kept | `score_04_game_over_keeps_003.png`, `score_06_rars_run_io_game_over.png` |
| Restart, 000 | `score_05_restart_000.png` |
| LFSR baseline and branchless statistics | `ripes_lfsr_baseline_stats.png`, `ripes_lfsr_optimized_stats.png` |
| Check baseline and optimized statistics | `ripes_check_sequence_baseline_stats.png`, `ripes_check_sequence_optimized_stats.png` |
| Load-use stall | `ripes_check_sequence_baseline_pipeline_stall.png`, `ripes_check_sequence_baseline_stall_cycle21.png` |
| Stall removed | `ripes_check_sequence_optimized_pipeline.png` |
| Branch not taken and taken | `ripes_lfsr_baseline_pipeline_not_taken.png`, `ripes_lfsr_baseline_pipeline_taken_flush.png` |
| Branchless pipeline | `ripes_lfsr_optimized_pipeline.png` |

## 17. Limitations and conclusion

- The workloads are small and fixed. The total `check_sequence` speedup depends on the mix of cases. Four of the eight cases are invalid-index tests, which are not improved and do not happen in normal play.
- The numbers are for one Ripes processor model without a cache.
- Splitting stalls and flushes per routine comes from the Ripes pipeline table, not from a Ripes counter.
- The optimized routines were also tested inside the full game (`ScoreTest.java ripes`), but `logic.s` keeps the baseline so that Member 2's code and Member 3's measurements stay valid.
- In the 256-round win test, playback shows only the newest square of each round to save time. All 32,896 key presses are made.
- Both routines are tiny compared with drawing and sleeping, so the player cannot notice the difference.

The score display works correctly for the full range. Scheduling one instruction and removing one branch made `check_sequence` up to 1.30x faster per call. Removing the branch from `lfsr_next` lowered the CPI but not the time, so the baseline is the better choice there.

## 18. Reproduction

From the project folder. Adjust the paths to the jar and to Ripes.

~~~powershell
java -jar rars1_6.jar nc me sm test_logic.s
java -jar rars1_6.jar nc me sm test_score.s
java -jar rars1_6.jar nc me sm test_graphics.s
java -cp rars1_6.jar ScoreTest.java
java -cp rars1_6.jar ScoreTest.java win
java -cp rars1_6.jar ScoreTest.java ripes
java -cp rars1_6.jar GameTest.java fast
java -cp rars1_6.jar GameTest.java fast optimized
java -cp rars1_6.jar GameTest.java fast invalid
python ripes/run_experiments.py C:\path\to\Ripes.exe
~~~

The steps for the Ripes window are in [ripes/README.md](ripes/README.md). The Java tests were run with JDK 25; a deprecation warning about `Observable` is normal. The `win` test takes about one minute.
