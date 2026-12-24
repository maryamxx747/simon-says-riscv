# Submission checklist

## Completed deliverables

- [x] Part 1 game: `main.s`, `graphics.s`, `logic.s`, `score.s`
- [x] Part 2 analysis Q1, Q2, Q3 and Q6: `README.md`, `MEMBER3.md`
- [x] Score tests: `test_score.s`, `ScoreTest.java`
- [x] Part 3 Ripes programs and measured results: `ripes/`
- [x] Member 4 documentation: `MEMBER4.md`, `MEMBER4_VIVA_PREP.md`
- [x] Screenshots: `screenshots/`
- [x] Combined report: `Simon_Says_RISCV_Final_Report.docx`
- [ ] Part 2 Q4-5 text in the report, section 7.4 (Maryam Nor Hassan)

## Test results

All tests were run on 24 December 2026 with RARS 1.6, JDK 25 and Ripes 2.3.1.

| Test | Result |
|---|---|
| `test_logic.s` | PASS |
| `test_score.s` | PASS, 64 score changes |
| `test_graphics.s` | Ran to the end, final board in bitmap memory correct (1024 words). It prints no PASS message itself |
| `GameTest.java` | PASS, 897,265 instructions |
| `GameTest.java optimized` | PASS, 105,813 instructions |
| `GameTest.java fast` | PASS, 897,265 instructions |
| `GameTest.java fast optimized` | PASS, 105,813 instructions |
| `GameTest.java fast invalid` | PASS, 897,252 instructions |
| `ScoreTest.java` | PASS, 4 games, 85,210 checks |
| `ScoreTest.java ripes` | PASS, 4 games, 85,210 checks |
| `ScoreTest.java win` | PASS, 256 rounds, score 256, restart 000 |
| Ripes programs in Ripes | PASS, 5 of 5 and 8 of 8 tests in every version |
| Ripes programs in RARS | PASS, 5 of 5 and 8 of 8 tests in every version |

`test_score.s` was also run with six deliberately broken versions of `score.s`. It reported FAIL for all six.

## Files added

- `test_score.s`, `ScoreTest.java`
- `ripes/`: five `.s` programs, `run_experiments.py`, `README.md`, `results/`
- `screenshots/score_*.png` (6 files) and `screenshots/ripes_*.png` (10 files)
- `MEMBER4.md`, `MEMBER4_VIVA_PREP.md`, `SUBMISSION_CHECKLIST.md`
- `Simon_Says_RISCV_Final_Report.docx`

## Files modified

- `score.s`: header comment only, no instruction changed
- `README.md`: Member 4 row, file list, test and Ripes sections
- `MEMBER3.md`: Member 4 row only

All other files are unchanged.

## Known limitations

- The branchless `lfsr_next` is slower than the baseline (45 against 43 cycles). The game keeps the baseline.
- The optimized routines are not in `logic.s`, so the Part 2 numbers stay valid.
- Part 2 CPI values are estimates. Only the Part 3 values come from Ripes.
- The `win` test shows only the newest square of each round during playback. All 32,896 key presses are made.
- For the gameplay screenshots a script pressed the keys. The windows are real RARS windows.

## Remaining manual steps

1. Maryam Nor Hassan adds the Part 2 Q4-5 text to section 7.4 (marked yellow).
2. In Word, right-click the contents list and choose **Update Field** after the last edit.
3. All members read the report and confirm their part.
4. Muskan Ejaz repeats one Ripes run and one game before the viva.

## Commands

Run in the project folder. Adjust the paths to the jar and to Ripes.

~~~powershell
java -jar rars1_6.jar nc me sm test_logic.s
java -jar rars1_6.jar nc me sm test_score.s
java -jar rars1_6.jar nc me sm test_graphics.s
java -cp rars1_6.jar GameTest.java
java -cp rars1_6.jar GameTest.java optimized
java -cp rars1_6.jar GameTest.java fast
java -cp rars1_6.jar GameTest.java fast optimized
java -cp rars1_6.jar GameTest.java fast invalid
java -cp rars1_6.jar ScoreTest.java
java -cp rars1_6.jar ScoreTest.java ripes
java -cp rars1_6.jar ScoreTest.java win
python ripes/run_experiments.py C:\path\to\Ripes.exe
~~~
