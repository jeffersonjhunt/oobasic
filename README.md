> **OOBASIC is an altered version of Microsoft GW-BASIC.** It translates the source Microsoft
> [released](https://github.com/microsoft/GW-BASIC) under the MIT licence, GW-BASIC as of 1983, from the 8086 to the
> 65C02 and the 65C816. It is not the original, and Microsoft is not responsible for it. Microsoft's licence and
> copyright notices are kept ([LICENSE](LICENSE), [NOTICE.md](NOTICE.md)).

# OOBASIC

BASIC for the One Off computers.

| Machine | Operating system | Program | Where |
|---|---|---|---|
| **OO-1** (W65C02S) | OODOS 1.x | `GWBASIC.COM` and `GWBASIC.OVL` | the tag **`oobasic-1.0`**: the same files, byte for byte, as OODOS 1.0.1's card |
| **OO-2** (W65C816S) | OODOS 2.x | `GWBASIC.816` | `main`, where the work goes on |

Until December 2026 this was `oodos/gwbasic/` in the OODOS repository; its history came with it.

## Building

It needs cc65 2.19 (ca65, ld65, od65), make and Python 3:

```
make                                        # build/GWBASIC.COM, GWBASIC.OVL and GWBASIC.816, and their checks
make test test816 EMU=<ooe-6502>/components # the arithmetic and the test programs, on the emulator's two CPUs
```

The tests also need a C++20 compiler and a checkout of the emulator, ooe-6502. [test/README.md](test/README.md) says
what they check.

## What is here

| Folder or file | What |
|---|---|
| `res/`, `p1/` to `p8/` | the interpreter. The OO-1 maps it a block at a time, so one of Microsoft's files can be in several: `res/` is always in memory, `p1/` to `p8/` are the blocks |
| `816/` | the OO-2's own layer: files, screen, graphics, sound and serial on OODOS 2.x |
| `gwbasic.inc`, `*.cfg` | the definitions every module includes, and the link layouts |
| `ledger.txt`, `srcnames.txt` | what has been translated, routine by routine, against the original's names |
| `tools/`, `test/` | the build's tools, and the tests |
| `demos/` | BASIC programs to try; `demos/oo2/` has the OO-2's copies |
| `oodos/` | what the build borrows from OODOS, unchanged ([its MANIFEST](oodos/MANIFEST)) |
| `font/` | the text font in `GWBASIC.816` |

A comment that names `hw/...` means the OODOS repository's design notes.
