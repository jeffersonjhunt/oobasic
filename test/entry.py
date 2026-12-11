"""Putting numbered lines into the program, as typed or loaded from a text file. This project's own; `make test816`
runs it.

    python3 -I entry.py --runner RUN816 --image LINK [--seed N] [-v]

Each case types its lines into GW-BASIC from READY (harness.s's mode 2, the workspace to $FFF0) and reads the program
back from the workspace. A line past the program's last goes at its end without the search from the start (GWMAIN.ASM
FNDEND); every other goes where FNDLIN finds its place. The lines come in order, in reverse, shuffled, with lines
replaced and deleted (the last one too, then more after it), and round NEW, DELETE and Out of memory. The program each
builds must be, byte for byte, the one built by typing its final lines from the highest number down, every one of
which FNDLIN places; and LIST must show the final lines' numbers in order. A line number POKEd out of order must stop
the shortcut: a line typed after it goes where FNDLIN puts it, before the POKEd one.

Exits non-zero on any difference.
"""

import argparse
import os
import random
import struct
import subprocess
import sys
import tempfile

CTRL, PROGRAM, TOP = 0xCBF0, 0xC000, 0xFFF0  # harness.s's control block and program; the workspace's top here

STMTS = ['PRINT "A";I', "X=X+1", "GOTO {n}", "GOSUB {n}", "IF A>3 THEN {n} ELSE {n}", "REM a remark", "' a quote",
         'DATA 1,2,"three",0', 'A$="AB"+CHR$(0)', "Y=256*X+65535", "Z#=1.5D+10:W!=3.25", "ON I GOTO {n},{n},{n}",
         "FOR I=0 TO 10:NEXT", "PRINT 0;0;0", "RETURN", "X=&H100+&O10", "L=1000000!"]


def text(rng, n):
    """A line numbered n: one to three statements, some with line numbers and constants holding zero bytes."""
    parts = [rng.choice(STMTS).replace("{n}", str(rng.randint(0, 65529))) for _ in range(rng.randint(1, 3))]
    return "%d %s" % (n, ":".join(parts))


def run(runner, image, lines, work, memsiz=TOP):
    """The lines typed; the program's bytes from TXTTAB to its zero link, and what was printed."""
    inp, ctl, dump = (os.path.join(work, f) for f in ("in.txt", "ctrl.vec", "ws.bin"))
    open(inp, "w").write("".join(l + "\n" for l in lines))
    open(ctl, "wb").write(bytes([2, 0, 0, 0, 0, 0]) + struct.pack("<H", memsiz))
    p = subprocess.run([runner, image, "--load", "%X:%s" % (CTRL, ctl), "--input", inp,
                        "--dump", "%X:%X:%s" % (PROGRAM, TOP - PROGRAM, dump), "--max", "2000000000"],
                       capture_output=True)
    if p.returncode:
        sys.exit("run816 failed: %s" % p.stderr.decode().strip())
    mem = open(dump, "rb").read()
    at = 1
    while mem[at] | mem[at + 1] << 8:
        at = (mem[at] | mem[at + 1] << 8) - PROGRAM
    return mem[1:at + 2], p.stdout.decode("latin-1")


def listed(out):
    """The line numbers LIST printed after the last "LIST"."""
    nums = []
    for l in out.split("LIST\r\n")[-1].split("\r\n"):
        n = l.split(" ", 1)[0]
        if n.isdigit():
            nums.append(int(n))
    return nums


def entered(lines):
    """The program the lines leave: number to text (a bare number deletes; NEW empties; DELETE a-[b] deletes a range)."""
    prog = {}
    for l in lines:
        n, _, rest = l.partition(" ")
        if l == "NEW":
            prog = {}
        elif n == "DELETE":
            lo, _, hi = rest.partition("-")
            prog = {k: v for k, v in prog.items() if not int(lo) <= k <= int(hi or 65529)}
        elif n.isdigit():
            if rest:
                prog[int(n)] = l
            else:
                prog.pop(int(n), None)
    return prog


def cases(rng):
    nums = list(range(10, 3010, 10))
    yield "in order", [text(rng, n) for n in nums]
    yield "in reverse", [text(rng, n) for n in reversed(nums)]
    shuffled = nums[:]
    rng.shuffle(shuffled)
    yield "shuffled", [text(rng, n) for n in shuffled]
    for i in range(8):
        pool = range(0, 65530) if i % 3 == 0 else range(1, 400)
        ns = rng.sample(pool, rng.randint(20, 250))
        if i % 2:
            ns.sort()
        lines, present = [], set()
        for n in ns:
            lines.append(text(rng, n))
            present.add(n)
            r = rng.random()
            if r < 0.15:
                n = rng.choice(sorted(present))  # deleted
                lines.append(str(n))
                present.discard(n)
            elif r < 0.3:
                lines.append(text(rng, rng.choice(sorted(present))))  # replaced
            elif r < 0.35:
                n = max(present)  # the last deleted, more put after
                lines.append(str(n))
                present.discard(n)
            if not present:
                lines.append(text(rng, 5))
                present.add(5)
        yield "mixed %d" % i, lines
    yield "NEW and DELETE", [text(rng, n) for n in range(10, 500, 10)] + ["DELETE 300-"] + \
        [text(rng, n) for n in range(2000, 2300, 7)] + ["NEW"] + [text(rng, n) for n in range(5, 200, 5)] + \
        ["DELETE 150-195"] + [text(rng, n) for n in (150, 160, 140, 300, 299, 301)]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--runner", required=True)
    ap.add_argument("--image", required=True)
    ap.add_argument("--seed", type=int, default=2026)
    ap.add_argument("-v", action="store_true", help="each case's sizes")
    a = ap.parse_args()
    runner, image = os.path.abspath(a.runner), os.path.abspath(a.image)
    rng = random.Random(a.seed)
    failed = total = 0
    with tempfile.TemporaryDirectory() as work:
        for name, lines in cases(rng):
            prog = entered(lines)
            want, _ = run(runner, image, [prog[n] for n in sorted(prog, reverse=True)], work)
            got, out = run(runner, image, lines + ["LIST"], work)
            ok = got == want and listed(out) == sorted(prog)
            total += 1
            failed += not ok
            if a.v or not ok:
                print("Entry %-14s %s (%d lines typed, %d kept, %d bytes)" % (name, "ok" if ok else "DIFFERENT",
                                                                              len(lines), len(prog), len(got)))
        # Out of memory part way: the program as far as it got, then lines deleted and put in after it
        lines = [text(rng, n) for n in range(10, 2000, 10)]
        _, out = run(runner, image, lines + ["LIST"], work, 0xC900)
        kept = listed(out)
        gone = kept[1:4] + kept[-6:]
        more = ["%d" % n for n in gone] + [text(rng, n) for n in (5000, 5010, 15)]
        _, out = run(runner, image, lines + more + ["LIST"], work, 0xC900)
        want = sorted(set(kept) - set(gone) | {5000, 5010, 15})
        ok = "Out of memory" in out and listed(out) == want
        total += 1
        failed += not ok
        if a.v or not ok:
            print("Entry %-14s %s" % ("out of memory", "ok" if ok else "DIFFERENT"))
        # Line 50 POKEd to 500: line 300 then goes before it, where FNDLIN finds its place, not at the end
        lines = [text(rng, n) for n in range(10, 110, 10)] + \
            ["P=&HC001:FOR I=1 TO 4:P=PEEK(P)+256*PEEK(P+1):NEXT:POKE P+2,244:POKE P+3,1"] + \
            [text(rng, n) for n in (300, 600)] + ["LIST"]
        _, out = run(runner, image, lines, work)
        ok = listed(out) == [10, 20, 30, 40, 300, 500, 60, 70, 80, 90, 100, 600]
        total += 1
        failed += not ok
        if a.v or not ok:
            print("Entry %-14s %s" % ("after a POKE", "ok" if ok else "DIFFERENT"))
    print("%d entry cases (seed %d), %d failed: %s" % (total, a.seed, failed, "FAIL" if failed else "PASS"))
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
