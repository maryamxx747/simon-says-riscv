# Simon Says in RISC-V

CS-339 Computer Architecture Semester Project

Four coloured squares flash a growing random sequence and the player repeats it with keys 1–4. The score is the longest sequence completed.

## Team

| Group Member Name | Reg. No | Role in Team |
|---|---|---|
| Maryam Nor Hassan | 534344 | Graphics: drawing procedures and drawing loop optimization |
| | | |
| | | |
| | | |

## Files

| File | Contents |
|---|---|
| `graphics.s` | Drawing procedures |
| `test_graphics.s` | Test that flashes the four squares |
| `logic.s` | Random sequence and answer checking |
| `main.s` | Game loop, keyboard input, restart |
| `score.s` | Score display |
| `ripes_test.s` | Engine routine tests for Ripes |

## Setup in RARS

1. Download [RARS 1.6](https://github.com/TheThirdOne/rars/releases/tag/v1.6).
2. Open **Tools → Bitmap Display** and set:
   - Unit width and height: 8
   - Display width and height: 256
   - Base address: `0x10040000` (heap)
3. Click **Connect to Program**.
4. For keyboard input, open **Tools → Keyboard and Display MMIO Simulator** and click **Connect to Program**.
5. Open the file to run, press **F3** to assemble and **F5** to run.

To test the graphics, run `test_graphics.s`. To play the game, run `main.s`.
