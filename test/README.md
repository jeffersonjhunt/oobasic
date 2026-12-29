# The tests

    sh tools/check.sh [NAME...]     # the gate: both of the below, or the named ones, with what they need fetched at its pin

`tools/check.sh`'s head says what it fetches and the names it takes. By hand:

    make test816 EMU=<ooe-6502>/components              # all but the tests under OODOS, about a minute
    make test816 EMU=... CHECK="--seed 7 --count 1500"  # more arithmetic, from another seed
    make test816 EMU=... CHECK=--timing                 # cycle counts instead of the arithmetic
    make test816 EMU=... CHECK=--measure                # the model's accuracy too, printed, not checked

It needs a C++20 compiler and a checkout of the emulator, ooe-6502. `make` links the whole program once more with
`harness.s` first in it, and `run816` runs that link on the emulator's 65816, answering OODOS's console calls itself.

| File | What |
|---|---|
| `check.py` | the arithmetic, the conversions and the functions, bit for bit against `mbf.py` |
| `mbf.py` | a model in Python of Microsoft's MATH1.ASM and MATH2.ASM (derived: Microsoft's notice) |
| `programs.py`, `programs/` | BASIC programs: `NAME.bas`, and the output it must give |
| `basic.py` | turns a program's text into tokens, and reads simple programs as GW-BASIC does (derived, likewise) |
| `entry.py` | numbered lines put in, in order, in reverse, shuffled, replaced and deleted: the program byte for byte as FNDLIN alone builds it (`--seed N` for others) |
| `harness.s` | the test link's start: its comment has the layout of the test data |
| `run816.cpp` | the runner: its comment has its options |
| `oracle/` | arithmetic compared with PC-BASIC's: the program, PC-BASIC's output, and where the two differ and why |
| `test_ooap.py`, `ooap_data.py` | the answers for ooap, below |
| `oracle322/` | a comparison with GW-BASIC 3.22, run by hand ([its README](oracle322/README.md)) |

## Under OODOS

`oo2/` runs OOBASIC whole, started from OODOS's shell on the emulated OO-2: some minutes.

    make test-oo2 OODOS=<oodos> OOE_6502_BUILD=<an ooe-6502 build>
    make test-oo2 OODOS=... OOE_6502_BUILD=... ONLY=ob_dev                          # one suite
    OODOS_CASE=beep make test-oo2 OODOS=... OOE_6502_BUILD=... ONLY=ob_dev          # its cases with "beep" in their names
    OOBASIC_MEASURE=1 make test-oo2 OODOS=... OOE_6502_BUILD=... ONLY=ob_console    # OS_CALL's cost measured too, and said

| Suite | What |
|---|---|
| `ob_console` | the start, the test programs, memory, the clock and files, in the console's mode; the IDE's hook (`-I:`), run by `obhook.c` |
| `ob_screen` | the screen, the editor and the keyboard; the IDE's hook on the screen |
| `ob_gfx` | the graphics, and BLOAD and BSAVE; `oo2/gfx/` has the programs it types, and PC-BASIC's output |
| `ob_dev` | sound, the joysticks, COM2, the traps, CALL and USR |
| `ob_ooap` | single precision on the OO-AP (`OEMAP.ASM`), fitted by the test API: ooap's vectors and GW-BASIC's answers for `+`, `-`, `*` and `/`, and the test programs, with the card off and on, the same; the card held, a failing card refused, one another program holds said (`OBHOOK -A`) |
| `ob_ide` | the IDE, `BASIC.APP` (`ide/`): its start and menus, F5 and back, landing on an error, ^C, `STOP` and Pause, the line checks, Save's tidying on Yes and the saved file; Check lines (F7), Renumber against OOBASIC's own `RENUM` (both files read back and compared), Auto numbers, cut, copy and paste, Find, Replace and Go to line, and the status bar's line and column; F1, the index (against `IBMRES.ASM`'s words), a link and the Help menu; the
cursor and pointer after a run; the bottom scroll bar; a run that sorts nothing changing nothing; EDIT's window frame, moved, sized, maximized and closed; Save and F5 writing a long program in one `FS_WRITE`, and RUN.BAS left when it holds the program; a long typed line staying one line; Ins's overtype, on the status bar and undone; a key pressed as "Press any key" shows; F5 and Save asking before they tidy the program (Yes tidies, one step; No runs the tidy copy from RUN.BAS and saves the text as it is, and isn't asked again until the text changes; Esc does neither), and the demo `FIB.BAS` run unchanged; several programs, each in a window: F5 and F8 each window's own, Undo, the status bar's `*` and Insert, Close and Exit asking for the changed ones (Cancel), the Window menu and More windows, the run in the program's folder, and `BASIC A.BAS B.BAS`; Options: Display's three colour schemes by a cell's colours, Tabs 2 and 8 by the cursor's column, Save options (`OPTIONS.TXT`'s bytes by `oofs`, and Basic started again with them), a file with names Basic doesn't know, and none; Basic's own bundle, by `argv[0]`, when run by its path from a folder holding a copy and a copy run by its path from elsewhere; the Help menu's Using help and The IDE; File, OODOS shell: the windows, their text, cursor and Undo as they were after EXIT, a program never saved kept, EXIT's code and Pause said, a file changed in the shell asked about (Yes loads it again, No keeps the text; a file deleted said), a change of the same length seen by its time, and the shell run again and again with its memory given back; Utilities, ASCII table: each of the 256 codes in its cell, the line naming the one chosen, the keys and the mouse, Enter and a double click putting `CHR$(n)` in, one step of Undo; Edit, Upcase (strings, remarks and `DATA`'s items left, one step each) and Statistics (the whole program and the marked lines); Window, Compare (by line number: a changed line, one put in and one taken out, marked and coloured, Alt+Down and Alt+Up and the status bar's count, Alt+Shift+Right and Alt+Shift+Left each taken back by one Ctrl+Z, End compare; by text, a renumbered copy matched line for line), Tile side by side, Tile stacked and Cascade with one, two and three windows; on a card of its own (`idecard.img`, with `demos/fib.bas` as `SYSTEM:/Demos/FIB.BAS`); `OB_IDE_FRAMES=<folder>` writes a few frames there |

They use oodos's test rig (its card builder and `test/oo2/kernel_rig.h`), not a copy of it: `make` takes oodos at the
Makefile's `OODOS_PIN`, the commit these are tested with, by `git archive` from the checkout `OODOS` names, and oodos's
`test/oo2/CMakeLists.txt` includes `oo2/tests.cmake`. OOBASIC is this working tree's. `OODOS_PIN=<a commit>` tries another.

It needs what oodos's own tests do: CMake, a C++ compiler, Docker (or, with none, cpmtools, with `OODOS_CPMTOOLS=here` and `CPMTOOLS_SRC`: oodos's `tools/toolchain/build.sh` says how), the repositories of oofs, oocc and ooap (`OOFS_REPO`,
`OOCC_REPO`, `OOAP_REPO`), and a build of ooe-6502 for `OOE_6502_BUILD`, its target `emu_test_api` made. oodos's README, "The OO-2's
tests", has the commands.

In the suites' comments, "the plan", its stages (GW2 to GW7), T2 and T3, and "the owner's answers" are those of oodos's
[`hw/future/gwbasic2.md`](https://github.com/jeffersonjhunt/oodos/blob/8029a99b0b9814687c6a024a46f9597677a0aab5/hw/future/gwbasic2.md); 1.x is the OO-1's version.

## The programs

`programs/NAME.out` is what PC-BASIC prints for `NAME.bas`. `tools/oracle.sh` makes it, with PC-BASIC in a throwaway
container; run it only when a program changes. Where the 1983 source or IBM's manual and PC-BASIC disagree, OOBASIC
follows the source or the manual, and `NAME.differ` says why and what it prints. The one exception is in
[AGENTS.md](../AGENTS.md): GO SUB and GO  TO keep the character after them, as PC-BASIC does.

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
