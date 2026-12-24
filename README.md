# Simon Says in RISC-V

CS-339 Computer Architecture Semester Project

Four coloured squares flash a growing random sequence and the player repeats it with keys 1–4. The score is the longest sequence completed.

## Team

| Group Member Name | Reg. No | Role in Team |
|---|---|---|
| Maryam Nor Hassan | 534344 | Graphics: drawing procedures and drawing loop optimization |
| Juwairiya Haroon | 505494 | Game logic and baseline CPI |
| Zainab Hashmi | 501868 | Input and integration |
| | | Score and Ripes analysis |

## Files

| File | Contents |
|---|---|
| `graphics.s` | Drawing procedures |
| `draw_square_optimized.s` | Alternative drawing routine for Part 2 |
| `test_graphics.s` | Test that flashes the four squares |
| `logic.s` | Random sequence and answer checking |
| `main.s` | Game loop, keyboard input, restart |
| `score.s` | Score display |
| `test_logic.s` | Fixed-input RARS regression tests |

## Setup in RARS

1. Download [RARS 1.6](https://github.com/TheThirdOne/rars/releases/tag/v1.6).
2. Under **Settings**, uncheck **Assemble all files in directory**.
3. Open `main.s` and press **F3** to assemble. It includes `logic.s`, `graphics.s` and `score.s` automatically.
4. Open **Tools → Bitmap Display** and set:
   - Unit width and height: 8
   - Display width and height: 256
   - Base address: `0x10040000` (heap)
5. Click **Connect to Program**.
6. Open **Tools → Keyboard and Display MMIO Simulator** and click **Connect to Program**.
7. Set execution speed to **Max** and press **F5**.

If RARS reports a `DISPLAY` operand error in `draw_square_optimized.s`,
repeat steps 2 and 3. The optimized routine is a separate experiment.

## How to play

Watch Run I/O
for the repeat prompt, then type in the MMIO keyboard area without Enter.
Use **1** for red, **2** for green, **3** for blue and **4** for yellow.
A wrong key ends the game. Press any key to restart.

## Tests

Open each test separately, press **F3**, then **F5**.

- `test_logic.s` prints `PASS` in Run I/O if seeding, sequence growth,
  answer checking, the capacity limit and reset work. No tools are needed.
- `test_graphics.s` flashes all four squares with the Bitmap Display connected.

## Game logic

On restart, `seed_game` takes the low 16 bits of the clock and substitutes
1 for zero to prevent the LFSR from getting stuck. Resetting the length
makes old entries inaccessible. Each round, `add_step` advances the brief's
0xB400 LFSR twice so successive two-bit selections do not share a bit.
It appends one byte (0 through 3) and preserves the previous sequence.
Completing all 256 entries wins the game.

`check_sequence` compares one square at a time. It returns 0 for a mismatch
or invalid index, 1 for a matching prefix and 2 for a completed round.
Only 2 updates the displayed score. For example, failing on the last key
of round 3 leaves 002 on screen. Both `check_sequence` and `lfsr_next`
use RV32I and require no peripherals. The test driver uses RARS console calls.

## Part 2 Q3 baseline CPI

The estimates below count assembled instructions in RARS 1.6. Each
immediate load dependency costs one cycle and each taken branch or jump
costs two. Sleep duration and simulator overhead are excluded.

* **Drawing** — In the original `graphics.s`, each `sq_col` iteration
  executes five instructions plus eight in `draw_pixel`. RARS expands
  the display address into two instructions. One 12-pixel row executes
  156 instructions with no loads, 12 calls, 12 returns and 11 taken
  loop branches. The inner loop CPI is 1 + 2(35/156) = **1.449**.
* **Waiting for input** — With no key or highlight, one pass from
  `frame` back to `frame` executes 14 instructions including seven in
  `read_key`. Setting the idle result between the load and `andi`
  removes the immediate load dependency.
  The call, return, three taken conditional branches and loop jump
  give six transfers. CPI is 1 + 2(6/14) = **1.857**.

These estimates cover different paths. A whole-game estimate requires
dynamic counts from the same gameplay sample, weighted by instruction count.

## Member 3 integration

See [game flow, Part 2 Q1, Q2 and Q6, and test instructions](MEMBER3.md).
Run `java -cp rars1_6.jar GameTest.java fast` with JDK 17 for a scripted
keyboard, score, bitmap and restart regression test.
