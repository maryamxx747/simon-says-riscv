# Simon Says | Member 3 - Input and integration

## Team responsibilities

| Member | Name | Registration | Contribution |
|---|---|---|---|
| 1 | Maryam Nor Hassan | 534344 | Graphics, screenshots, Part 2 Q4-5 |
| 2 | Juwairiya Haroon | 505494 | Sequence logic, Part 2 Q3 |
| 3 | Zainab Hashmi | 501868 | Input, integration, game flow, Part 2 Q1, Q2 and Q6 |
| 4 | Muskan Ejaz | 522695 | Score display, Ripes experiments and final report assembly |

## Part 1 - Game flow

At restart, main reads the clock with ecall 30, calls seed_game to reset the sequence length, clears the score and draws the dim board with 000. Each round appends one square with add_step. After a 650 ms pause, playback visits the sequence from index zero. Each flash lights one square for 400 ms and dims it for 200 ms. The gap makes consecutive identical colours distinguishable.

The program discards the pending MMIO character before asking the player to repeat the sequence. Keys 1 through 4 select red, green, blue and yellow respectively. Subtracting ASCII 49 gives an index from 0 to 3. An unsigned comparison rejects values below 0 as well as values above 3. The selected square stays in s4 across the call to check_sequence.

A matching prefix advances the input index and lights the selected square. A complete match copies the round length to the score, redraws the digits and holds the final highlight for 180 ms. A mismatch or invalid key ends the game without changing the score. Completing all 256 rounds takes the victory path when add_step reports a full array. Both endings clear pending input, print a prompt, dim the board and poll until a fresh key restarts the game.

## Part 2 Q1 - Code executed each input frame

The recurring path in main.s is frame -> read_key -> fade -> wait_frame -> frame when idle. Playback and restart have separate loops.

| Stage | Work |
|---|---|
| Read | read_key tests bit 0 of the receiver control word at 0xffff0000. It reads the byte at 0xffff0004 only when ready. Zero indicates idle. |
| Update | frame validates a key and calls check_sequence with the array, length, index and square. With no key, fade decrements a nonzero highlight timer. |
| Draw | A match lights a square. After eight idle ticks the board dims. An unchanged board needs no stores. The score changes only on completion or reset. |
| Sleep | wait_frame requests 20 ms with ecall 32 and jumps to frame. This allows at most about 50 polls per second before simulator overhead. |

On the idle path, read_key sets the idle result between the control load and andi, avoiding an immediate load dependency. The branches to key_done, fade and wait_frame are taken. The call, return and loop jump add three more transfers. On the input path, check_sequence has a byte load immediately followed by bne. The playback byte load feeds a later drawing routine through a call.

## Part 2 Q2 - Dynamic instruction mix

GameTest.java used the RARS 1.6 Java API to observe assembled instruction fetches. Both timed runs used seed 0xACE1, injected a pending x during playback and supplied one answer every 14 input frames. The script completed six rounds, missed the last answer of round seven and pressed r to restart. Counting starts at main and includes the first instruction at new_round after reset. Each run requested 30.150 seconds of sleep. Elapsed simulator times were 36.85 s and 35.30 s respectively, including observer overhead.

| Encoding | Baseline count | Baseline share | Optimized count | Optimized share |
|---|---:|---:|---:|---:|
| R | 263,386 | 29.35% | 3,034 | 2.87% |
| I including loads, jalr and ecall | 358,240 | 39.93% | 24,664 | 23.31% |
| S | 68,566 | 7.64% | 65,854 | 62.24% |
| B | 73,470 | 8.19% | 8,382 | 7.92% |
| U | 67,047 | 7.47% | 2,411 | 2.28% |
| J | 66,556 | 7.42% | 1,468 | 1.39% |
| Total | 897,265 | 100% | 105,813 | 100% |

Percentages use each run's total and are rounded independently. The I totals include 4,980 and 2,268 loads respectively, 66,141 and 1,053 jalr instructions, and 472 ecalls each.

## Part 2 Q6 - Before and after

Both runs use the revised read_key. Scheduling the idle result between lw and andi removed 401 immediate load dependencies from each trace, leaving 28 in check_sequence. Only draw_square changes between runs. The optimized routine calculates the first pixel address once, issues 12 stores per row and advances by 128 bytes. Removing per-pixel calls and returns reduces the number of taken transfers. Stores account for a larger percentage because the total instruction count falls much faster than the store count.

| Metric | Original | Optimized |
|---|---:|---:|
| Dynamic instructions | 897,265 | 105,813 |
| Immediate load consumers | 28 | 28 |
| Taken branches plus jumps | 199,554 | 9,714 |
| Estimated cycles | 1,296,401 | 125,269 |
| Estimated CPI | 1.445 | 1.184 |

Using the team's Q3 model, cycles = instructions + immediate load consumers + 2 x taken transfers. CPI is cycles divided by instructions. The model charges one base cycle per instruction, including ecalls, and excludes sleep time, host overhead and extra multiply/divide latency. RARS provided the instruction trace. Cycle counts are estimates.

The change removes 791,452 instructions (88.2%) and gives a modeled CPU speedup of 10.35x. The visible pace remains similar because the same sleeps control playback and input. Both traces produced the same rolling hash over all 1,024 bitmap words at every sleep, retained 006 after the error and reset to 000. A separate fast run verified that pressing 0 also ends the game.

## Reproduction

Run from the project folder with JDK 17 and the RARS 1.6 jar. Adjust the jar path as needed.

~~~powershell
java -cp rars1_6.jar GameTest.java
java -cp rars1_6.jar GameTest.java optimized
java -cp rars1_6.jar GameTest.java fast invalid
~~~

The driver substitutes the optimized source in memory, emulates the MMIO ready bit and stops at the next console call after reset. The optional fast argument suppresses sleep delays. Output lists hexadecimal opcodes and decimal counts. Group 33 as R, 03/13/67/73 as I, 23 as S, 63 as B, 17/37 as U and 6f as J. The bitmap hash is a regression check for this specific game and layout.
