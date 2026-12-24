# Ripes experiments

Member 4 - Muskan Ejaz (522695)

Two routines from `logic.s` run alone in Ripes, before and after optimization.
They use RV32I only and need no keyboard, screen or MMIO.

| File | Contents |
|---|---|
| `lfsr_baseline.s` | `lfsr_next` with the same instructions as `logic.s` |
| `lfsr_branchless_li.s` | First branchless attempt, builds the full 0xB400 constant |
| `lfsr_optimized.s` | Best branchless version, builds 0xB400 from 0x2D << 10 |
| `check_sequence_baseline.s` | `check_sequence` with the same instructions as `logic.s` |
| `check_sequence_optimized.s` | Fills the load-use slot and removes one branch |
| `run_experiments.py` | Runs everything in Ripes and writes `results/` |
| `results/summary.csv` | One line per program |
| `results/per_case.csv` | One line per fixed input |
| `results/pipeline_*.txt` | Raw Ripes pipeline tables for the main paths |

## Configuration

- Ripes 2.3.1 (official Windows release)
- Processor `RV32_5S`: 5-stage pipeline with forwarding and hazard detection, ISA RV32I
- No cache simulation, all other settings at their defaults

## Workload

- `lfsr_next`: 0x0001, 0x0002, 0xACE1, 0x8000, 0xFFFF (three odd, two even)
- `check_sequence` on `0, 2, 1, 3`: correct first, middle and last input, wrong
  square, index = length, index > length, negative index, empty sequence

Each program checks its own answers. At exit `s4` holds the number of passed
tests and `s6` is 1 for PASS. The array `results` holds the returned values.

## Results

| Program | Test | Instructions | Load-use stalls | Flush bubbles | Cycles | CPI |
|---|---|---:|---:|---:|---:|---:|
| `lfsr_baseline` | PASS | 29 | 0 | 14 | 43 | 1.483 |
| `lfsr_branchless_li` | PASS | 40 | 0 | 10 | 50 | 1.250 |
| `lfsr_optimized` | PASS | 35 | 0 | 10 | 45 | 1.286 |
| `check_sequence_baseline` | PASS | 43 | 4 | 30 | 77 | 1.791 |
| `check_sequence_optimized` | PASS | 43 | 0 | 26 | 69 | 1.605 |

These numbers cover the routine only. The whole programs, including the test
loop, take 137, 144, 139, 232 and 224 cycles in the same order.

`check_sequence_optimized` is faster. `lfsr_optimized` is **not** faster than its
baseline: it removes the branch but adds instructions. See `MEMBER4.md`.

## How the routine-only numbers are obtained

Ripes reports totals for a whole program. The runner therefore also runs each
input alone and reads the EX column of the Ripes pipeline table. Every cycle
with a routine instruction in EX counts as one instruction. Every empty EX
cycle after a routine instruction is a load-use stall (after a load) or a flush
bubble (after a taken branch or return). The flush after `jal` belongs to the
test loop. The runner checks that the difference between two versions is the
same with both methods.

## Reproduce

From the project folder, all experiments:

~~~powershell
python ripes/run_experiments.py C:\path\to\Ripes.exe
~~~

One program directly in Ripes:

~~~powershell
Ripes.exe --mode cli --src ripes/check_sequence_baseline.s -t asm --proc RV32_5S --cycles --iret --cpi --regs
~~~

In the Ripes window:

1. Click the chip icon and select **RISC-V > 32-bit > 5-stage processor** (the one
   with forwarding and hazard detection).
2. **File > Load Program**, choose the `.s` file, type Assembly.
3. Open the **Processor** tab and press **F8** (Run).
4. Read Cycles, Instrs. retired and CPI under **Execution info**. Check x20 and x22.
5. Click the table icon to open the pipeline diagram.
6. To see the stall, press **F3** (Reset) and then **F5** 21 times in
   `check_sequence_baseline.s`. The EX stage shows `nop (stall)`.
