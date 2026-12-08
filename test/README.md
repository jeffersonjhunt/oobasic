# The tests

    make test816 EMU=<ooe-6502>/components              # all of it, about a minute
    make test816 EMU=... CHECK="--seed 7 --count 1500"  # more arithmetic, from another seed
    make test816 EMU=... CHECK=--timing                 # cycle counts instead of the arithmetic

It needs a C++20 compiler and a checkout of the emulator, ooe-6502. `make` links the whole program once more with
`harness.s` first in it, and `run816` runs that link on the emulator's 65816, answering OODOS's console calls itself.

| File | What |
|---|---|
| `check.py` | the arithmetic, the conversions and the functions, bit for bit against `mbf.py` |
| `mbf.py` | a model in Python of Microsoft's MATH1.ASM and MATH2.ASM (derived: Microsoft's notice) |
| `programs.py`, `programs/` | BASIC programs: `NAME.bas`, and the output it must give |
| `basic.py` | turns a program's text into tokens, and reads simple programs as GW-BASIC does (derived, likewise) |
| `harness.s` | the test link's start: its comment has the layout of the test data |
| `run816.cpp` | the runner: its comment has its options |
| `oracle/` | arithmetic compared with PC-BASIC's: the program, PC-BASIC's output, and where the two differ and why |
| `test_ooap.py`, `ooap_data.py` | the answers for ooap, below |
| `oracle322/` | a comparison with GW-BASIC 3.22, run by hand ([its README](oracle322/README.md)) |

OODOS's own tests run OOBASIC whole, on its machine: the screen, the graphics, the files and the devices.

## The programs

`programs/NAME.out` is what PC-BASIC prints for `NAME.bas`. `tools/oracle.sh` makes it, with PC-BASIC in a throwaway
container; run it only when a program changes. Where the 1983 source or IBM's manual and PC-BASIC disagree, OOBASIC
follows the source or the manual, and `NAME.differ` says why and what it prints.

The program's links are for `$C000`, and its variables and strings end at `$CBEE`; a line `REM @memsize N` gives it N
bytes instead.

To try lines typed at the prompt, without OODOS:

    printf '\x02\0\0\0\0\0\0\0' > ctrl.vec
    build/run816 build/test/oobasic --load CBF0:ctrl.vec --input lines.txt

## The answers for ooap

ooap, the OO-AP's repository, checks its arithmetic against GW-BASIC's (its `contracts/gwbasic.md`, "contract (d)").

    make ooap-data OOAP=<an ooap checkout> OUT=<a folder> EMU=...

runs `run816 --ooap-operands` on each of ooap's vectors files that the contract names, and writes OOBASIC's answers to
`OUT/gwbasic/`, with a README and checksums, then compares them with ooap's. Commit first: the files name the commit.
