> **OOBASIC is an altered version of Microsoft GW-BASIC.** It translates the source Microsoft
> [released](https://github.com/microsoft/GW-BASIC) under the MIT licence, GW-BASIC as of 1983, from the 8086 to the
> 65C816. It is not the original, and Microsoft is not responsible for it. Microsoft's licence and copyright notices
> are kept ([LICENSE](LICENSE), [NOTICE.md](NOTICE.md)).

# OOBASIC

BASIC for the OO-2, a 65C816 computer, under its operating system, OODOS 2.x. The program is `OOBASIC.816`: type
`OOBASIC` at OODOS's prompt.

`OOBASIC [file] [-F:n] [-S:n] [-C:n] [-M:n]` runs a program and sets the start-up switches, described in OODOS's
User's Guide, chapter 5. A switch is a `-`, a letter and a `:` at the start of a word; anything else is the file's
name, so `OOBASIC /GAMES/MY-GAME.BAS -S:256` runs that file. **The `/` forms of GW-BASIC (`/F:n`, `/S:n`, `/C:n`,
`/M:n`) are gone**, as OODOS 2.7 removed its `/` switches: on OODOS a switch starts with `-` and `/` starts a path, so
a `/F:3` is part of the file's name.

**The OO-AP**, the OO-2's optional math card: on OODOS 2.14 or later with one fitted, OOBASIC takes it as it starts
(OODOS's group `$15`) and keeps it until it ends; the card then does single precision's `+`, `-`, `*` and `/`, with
the same answers as the CPU's, bit for bit (`OEMAP.ASM`). A zero, an overflow, an underflow or a division by 0 is left
to the CPU, so what is said and trapped doesn't change. With no card, a card that fails OODOS's check, or an earlier
OODOS, the CPU does it all, as before; a card another program holds is said, "OO-AP in use" (on the errors stream), and left to it.

One more switch, `-I:address`, is for a program that runs OOBASIC and reads back how the run ended: the BASIC IDE
([docs/basic-ide.md](https://github.com/jeffersonjhunt/oobasic/blob/a7a02532a908b2e610ba6e0638a73d294c2d1a44/docs/basic-ide.md), section 2). `address` is 1 to 6 hex digits, the address of 64 bytes of the
caller's memory, zeroed; it has only the `-` form. Where OOBASIC would say `Ok` (the program's end, `END`, `STOP`,
^C, an error), it fills those bytes, says "Press any key to return to the IDE" below the program's output, waits for
a key and ends as `SYSTEM` does. `SYSTEM` in the program, or a program that can't be loaded, fills them and ends at
once. The bytes:

| Offset | Size | What |
|---|---|---|
| 0 | 2 | `OB`; zeros if it never got this far (Pause, OODOS's Break, ends OOBASIC without filling them) |
| 2 | 1 | the layout's version, 1 |
| 3 | 1 | how it ended, also the exit code: 0 the end (the program's, `END`, `SYSTEM`), 1 an error, 2 ^C, 3 `STOP`, 4 the program not loaded |
| 4 | 1 | the error's number (`ERR`), or 0 |
| 5 | 2 | the line: `ERL`, or the line ^C or `STOP` stopped at; `$FFFF` for none |
| 7 | 2 | the statement in that line, 1 for the first, 0 for none: counted at each `:` outside strings, and at each `ELSE` (stored with a `:` before it) |
| 9 | 41 | the message as OOBASIC says it, 0-ended ("Type mismatch", "Break"); nothing for an end |
| 50 | 14 | zeros |

**The BASIC IDE**, `BASIC.APP` (typed `BASIC`), is a full-screen editor on D-Flat that runs the program in OOBASIC
by F5 and, on an error, `STOP` or ^C, puts the cursor on the line and statement where it stopped; it checks the
lines (F7), renumbers them as `RENUM` does, numbers new lines as `AUTO` does, and has the clipboard, Find and Replace,
and Go to line; F1 opens help on the word at the cursor, from a help file of a page for each keyword and error
([docs/basic-ide.md](https://github.com/jeffersonjhunt/oobasic/blob/a7a02532a908b2e610ba6e0638a73d294c2d1a44/docs/basic-ide.md); its source is `ide/`). From OODOS 2.12 its screen is terminal 0's, at the
terminal's size (80 by 30 at least; 106 by 43 with a 6x11 font), and a font chosen in Options, Display lays it out
again at the size that font gives; OOBASIC's own screen, while a program runs, stays 40 or 80 columns. It is on OODOS's card from OODOS 2.7, built
by oodos at its `OOBASIC_PIN`; `make ide` builds it here, from oodos's D-Flat.

The version for the OO-1 (a 65C02 computer, OODOS 1.x) is finished, at the tag **`oobasic-1.0`**.

## Building

It needs make, Python 3 and oocc (1.0.0 or later; the card is built with the oocc oodos pins), the OO-2's C
toolchain, whose ca65 and ld65 assemble and link it. Build oocc, and set `OOCC` to its directory; or let oodos build it, at the commit oodos uses:

```
export OOCC=$(sh <oodos>/tools/toolchain/oocc.sh)
make                                     # build/OOBASIC.816, and a check of its code
make test816 EMU=<ooe-6502>/components   # the quick tests (test/README.md)
make test-oo2 OODOS=<oodos> OOE_6502_BUILD=<an ooe-6502 build>   # the whole program, under OODOS on the emulated OO-2
make ide OODOS=<oodos>                   # build/ide/BASIC.APP, the IDE, on D-Flat from oodos at the tests' commit
sh tools/check.sh                        # both tests, with oodos, oocc and the emulator fetched, each at its pin
```

## The source

The files are Microsoft's, by the same names, so the two can be read side by side. Each says in its first lines what it
is and whether it is Microsoft's, partly or not at all.

| Microsoft's file | What |
|---|---|
| `GWMAIN.ASM` | the interpreter: the main loop, and most of the statements |
| `GWEVAL.ASM` | expressions |
| `GWLIST.ASM` | LIST, and turning lines into tokens and back |
| `GWSTS.ASM` | the statements for events, sound, the clock and the screen |
| `GWDATA.ASM`, `IBMRES.ASM` | the variables; the reserved words and their tables |
| `GWINIT.ASM`, `ITSA86.ASM` | starting up |
| `BIMISC.ASM`, `BIPTRG.ASM`, `BISTRS.ASM`, `BIPRTU.ASM` | stack and program housekeeping; variables and arrays; strings; PRINT USING |
| `FIVEO.ASM`, `NEXT86.ASM`, `CALL86.ASM` | WHILE, CHAIN and others; NEXT; CALL |
| `MATH1.ASM`, `MATH2.ASM` | arithmetic and the functions |
| `GENGRP.ASM`, `ADVGRP.ASM`, `MACLNG.ASM` | PSET and LINE; CIRCLE, PAINT, GET, PUT and DRAW; DRAW's and PLAY's strings |
| `SCNDRV.ASM`, `SCNEDT.ASM` | the screen editor |
| `GIO86.ASM`, `DSKCOM.ASM` | files |
| `GIOTBL.ASM` and `GIO`...`.ASM` | the devices: `CON` the console, `DSK` disks, `KYB` the keyboard, `SCN` the screen, `LPT` the printer, `COM` serial |

| This project's file | What |
|---|---|
| `START.ASM` | the program's start |
| `OODOS.ASM` | calls to OODOS |
| `OEMSCN.ASM`, `OEMGFX.ASM`, `OEMSND.ASM`, `OEMCOM.ASM` | the OO-2's text screen, graphics, sound and clock, and serial port: the parts Microsoft left to each computer's maker |
| `OEMAP.ASM` | single precision's `+`, `-`, `*` and `/` on the OO-AP, the OO-2's math card, when one is fitted |
| `FARCALL.ASM` | calls between the program's two banks of code |
| `OOBASIC.INC`, `OOBASIC.CFG` | the definitions every file includes (partly Microsoft's); the memory layout |

`ide/` is the IDE, `BASIC.APP`, a separate program in C (`basic.c`, and `renum.c` its `RENUM`) with its own Makefile,
and its help (`help.txt`, which `help.py` checks against OOBASIC's own tables). `demos/` has BASIC programs to try, `test/` the tests and `tools/` what the build runs. The IDE's designs, once in `docs/`, are in the oocs wiki's archive and in git history
(AGENTS.md says where).

## Trademarks

The One Off names and logos (OOBASIC, OODOS and the rest) are trademarks of One Off Endeavors, LLC, not under the
licence: [TRADEMARKS.md](TRADEMARKS.md).
