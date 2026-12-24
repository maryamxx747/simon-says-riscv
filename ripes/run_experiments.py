"""Run every Ripes experiment and save the measurements.

Usage (from the project folder):
    python ripes/run_experiments.py path/to/Ripes.exe [output_folder]

1. Whole program: each .s file runs once on RV32_5S. Ripes reports the
   cycles, retired instructions and CPI. These include the test harness.
2. Routine only: each fixed input also runs alone, so that the 100-cycle
   pipeline table printed by Ripes covers the whole program. The EX stage
   column then shows the instructions and bubbles that belong to the routine.
"""
import csv, json, re, subprocess, sys, tempfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

HERE = Path(__file__).resolve().parent
RIPES = str(Path(sys.argv[1]).resolve())
OUT = Path(sys.argv[2]) if len(sys.argv) > 2 else HERE / "results"
PROC = "RV32_5S"        # five stages, forwarding and hazard detection
LFSR = ["lfsr_baseline", "lfsr_branchless_li", "lfsr_optimized"]
CHECK = ["check_sequence_baseline", "check_sequence_optimized"]
LFSR_CASES = [("0x0001", "0xB400"), ("0x0002", "0x0001"), ("0xACE1", "0xE270"),
              ("0x8000", "0x4000"), ("0xFFFF", "0xCBFF")]
CHECK_CASES = ["correct first", "correct middle", "correct last", "wrong square",
               "index = length", "index > length", "negative index", "empty sequence"]


def ripes(src, *report):
    cmd = [RIPES, "--mode", "cli", "--src", str(src), "-t", "asm", "--proc", PROC, *report]
    run = subprocess.run(cmd, capture_output=True, text=True, timeout=30)
    if run.returncode:
        raise SystemExit(f"Ripes failed on {src}: {run.stdout}{run.stderr}")
    return run.stdout


def whole(name):
    text = ripes(HERE / f"{name}.s", "--cycles", "--iret", "--cpi", "--regs", "--runinfo", "--json")
    data = json.loads(text[text.index("{"):])
    return data


def one_case(name, k):
    """Return the source with only fixed input k left in the test table."""
    src = (HERE / f"{name}.s").read_text()
    if name in LFSR:
        src = re.sub(r"^inputs:.*$", f"inputs: .word {LFSR_CASES[k][0]}", src, flags=re.M)
        src = re.sub(r"^expected:.*$", f"expected: .word {LFSR_CASES[k][1]}", src, flags=re.M)
        count = 5
    else:
        rows = re.findall(r"^    \.word .*$", src, flags=re.M)
        assert len(rows) == 8
        for i, row in enumerate(rows):
            if i != k:
                src = src.replace(row + "\n", "", 1)
        count = 8
    src, a = re.subn(rf"li   s3, {count}\b", "li   s3, 1", src)
    src, b = re.subn(rf"addi t0, s4, -{count}\b", "addi t0, s4, -1", src)
    assert a == b == 1
    return src


def routine_cost(table):
    """Count EX-stage work of the routine: instructions, stalls and flushes."""
    lines = table.splitlines()
    start = next(i for i, l in enumerate(lines) if l.startswith("===== pipeline"))
    rows = [l.split("\t") for l in lines[start + 2:] if "\t" in l]
    first = next(i for i, r in enumerate(rows) if r[0].startswith("ecall")) + 1
    ex = {}
    for i, row in enumerate(rows):
        for cycle, cell in enumerate(row[1:]):
            if cell.strip() == "EX":
                assert cycle not in ex
                ex[cycle] = i
    assert max(ex) < 99, "pipeline table was cut off"
    count = stall = flush = 0
    last = None
    for cycle in range(min(ex), max(ex) + 1):
        if cycle in ex:
            last = ex[cycle]
            count += last >= first
        elif last >= first:                     # bubble caused by the last instruction
            if rows[last][0].split()[0] in ("lw", "lbu"):
                stall += 1
            else:
                flush += 1
    return count, stall, flush


def case(job):
    name, k = job
    with tempfile.TemporaryDirectory() as folder:
        src = Path(folder) / "case.s"
        src.write_text(one_case(name, k))
        table = ripes(src, "--pipeline", "--regs")
    passed = re.search(r"^x22:\s+(\d+)", table, flags=re.M).group(1) == "1"
    label = LFSR_CASES[k][0] if name in LFSR else CHECK_CASES[k]
    return (name, k, label, *routine_cost(table), passed, table)


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    names = LFSR + CHECK
    jobs = [(n, k) for n in names for k in range(5 if n in LFSR else 8)]
    with ThreadPoolExecutor(4) as pool:
        totals = dict(zip(names, pool.map(whole, names)))
        cases = list(pool.map(case, jobs))
    summary = []
    for n in names:
        d, mine = totals[n], [c for c in cases if c[0] == n]
        ins, stall, flush = (sum(c[i] for c in mine) for i in (3, 4, 5))
        ok = d["registers"]["x22"] == 1 and all(c[6] for c in mine)
        summary.append(dict(program=n, processor=d["runinfo"]["processor"], result="PASS" if ok else "FAIL",
            tests_passed=d["registers"]["x20"], total_instructions=d["# instructions retired"],
            total_cycles=d["cycles"], total_cpi=round(d["CPI"], 4), routine_instructions=ins,
            load_use_stalls=stall, flush_bubbles=flush, routine_cycles=ins + stall + flush,
            routine_cpi=round((ins + stall + flush) / ins, 4)))
    # The harness is the same, so both methods must give the same cycle difference.
    s = {r["program"]: r for r in summary}
    for group in (LFSR, CHECK):
        for n in group[1:]:
            for key in ("cycles", "instructions"):
                total = s[group[0]]["total_" + key] - s[n]["total_" + key]
                inner = s[group[0]]["routine_" + key] - s[n]["routine_" + key]
                assert total == inner, (n, key, total, inner)
    with open(OUT / "summary.csv", "w", newline="") as f:
        w = csv.DictWriter(f, summary[0].keys()); w.writeheader(); w.writerows(summary)
    with open(OUT / "per_case.csv", "w", newline="") as f:
        w = csv.writer(f)
        w.writerow(["program", "input", "instructions", "load_use_stalls", "flush_bubbles", "cycles", "result"])
        for n, k, label, i, st, fl, ok, _ in cases:
            w.writerow([n, label, i, st, fl, i + st + fl, "PASS" if ok else "FAIL"])
    # Raw Ripes output for the paths discussed in the report.
    for n, k, label, *_, table in cases:
        if (n in LFSR and k in (0, 1)) or (n in CHECK and k in (1, 2)):
            tag = label.replace(" ", "_")
            (OUT / f"pipeline_{n}_{tag}.txt").write_text(table)
    for r in summary:
        print(f"{r['result']} {r['program']:<26} total {r['total_instructions']:>4} instr {r['total_cycles']:>4} cycles"
              f" | routine {r['routine_instructions']:>3} instr {r['load_use_stalls']} stalls"
              f" {r['flush_bubbles']:>2} flush {r['routine_cycles']:>3} cycles CPI {r['routine_cpi']:.3f}")
    print("Cross-check passed: whole-program and routine-only differences agree.")
    if any(r["result"] != "PASS" for r in summary):
        raise SystemExit(1)


if __name__ == "__main__":
    main()
