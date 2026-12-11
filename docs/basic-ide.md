# The BASIC IDE: the design

Phase 3 of oocs's plan for developing on the OO-2 itself (`docs/plans/on-oo2-development.md`): a full-screen
environment on D-Flat, in the manner of EDIT, where a program in OOBASIC is written, run, and on an error the cursor
lands on the line that failed. For OOBASIC as it is, with line numbers (the owner, 2026-12-09). Design only: nothing
is built until the owner decides. Each recommendation comes first in its section; the questions are at the end.

**Decided** (the owner, 2026-12-10, "go"): every recommendation in section 10, as written. An IDE program,
`BASIC.APP`, running OOBASIC through the hook; an `ide/` folder in oobasic, as an exception to "no new folders"; lines
sorted and blank ones dropped on Save and Run without asking (superseded by the owner, 2026-12-11: Run and Save ask
first, and Run sorts only the copy it runs; [below](#run-and-save-never-tidy-unasked-as-built)); each run from `RUN.BAS` in the bundle; syntax colour
and F4 decided after milestone 4; shipped in the first OODOS release after milestone 4. Milestone 1 starts now.

Written 2026-12-10 against oobasic `c7f6fd0`, oodos's `release/2.5.1` (D-Flat's hourglass and status message, the
mouse in absolute mode, the blinking cursor, Edit 1.0) and oocc `a06ad0a` (code segments `CODE5` to `CODE14`).
It sits in `docs/`, as oobasic keeps no `plans` folder and its rules ask for no new folders.

**Basic 2.0, for OODOS 2.8:** [basic-ide-2.8.md](basic-ide-2.8.md) designs the next step: several programs in windows,
and the rest of EDIT's menus, each item kept, adapted or left out (for the owner's decision, 2026-12-11).

## What it builds on

- **OODOS runs one program from another and waits:** `PROC_RUN` gives the child's exit code (16 bits) and how it
  ended (`PW_EXIT`, `PW_BREAK`, `PW_FAULT`). The child has the console, its parent's current folder, and a command line
  of up to 255 characters. A parent may hand its child the address of memory to use (programmer's guide, chapter 2).
- **The display and the input device are exclusive,** and a program run by their holder can't take them. OOBASIC
  takes both when it starts (its own screen), so the IDE must give them back before running it. D-Flat's port has
  `dfp_close` and `dfp_open` for that, and D-Flat repaints its windows by `SHOW_WINDOW`, as its own `ShellDOS` did.
- **OOBASIC** is `OOBASIC.816`, 95,743 bytes (built here at `c7f6fd0` with oocc `a06ad0a`). `OOBASIC name` loads and
  runs a program; an error prints its message and line ("Type mismatch in 20") and goes to the `Ok` prompt (`READY`). ^C is BASIC's break
  ("Break in 120"); Pause is OODOS's Break, which ends OOBASIC itself.
- **EDIT** (`EDIT.APP`) is the model for the build, the bundle, the help file (`mkhelp.py`) and the headless tests.
  **Its code is GPL v2 and none of it comes into oobasic** unless the owner decides so (that would make the IDE's
  bundle GPL as a whole). The IDE is written on D-Flat 20's own code and oodos's MIT demo `DFEDIT`
  (`oodos2/dflat/demo/dfedit.c`), whose file handling (whole paths, CR LF, the changed-text question) is what it needs.

## 1. The shape: an IDE program, `BASIC.APP`, that runs OOBASIC

**Recommended: B.** A C program on D-Flat, `BASIC.APP` (typed `BASIC`; its title bar "OOBASIC IDE"), runs
`SYSTEM:/System/Commands/OOBASIC.816` by `PROC_RUN` with a switch, and reads the result back. OOBASIC stays one
program, unchanged for everyone else.

| | A. OOBASIC with D-Flat built in | **B. `BASIC.APP` runs OOBASIC** | C. OOBASIC as a library |
|---|---|---|---|
| OOBASIC changed | a great deal: a C runtime (data bank its data segment) beside an interpreter whose data bank is its workspace; two screens and two keyboard readers in one program; start-up and every way out | **a hook of about 0.3 KB** (section 2); nothing else. Built (milestone 1): 674 bytes in code bank A (633 of code, 41 of text) and 7 of far RAM; `OOBASIC.816` 762 bytes larger | as A, and its start-up and `END` made to return, its state reset between runs |
| Program size, on the card | about 0.4 MB, one file | `BASIC.APP` about 0.4 MB **added** (by EDIT's: its `COMMAND.816` is 297 KB, as each bank is stored whole, plus help); `OOBASIC.816` 96 KB as today | as A |
| Memory while a BASIC program runs | about 0.45 MB | about 0.5 MB: the IDE's 0.3 MB **added** to OOBASIC's 0.18 MB **in use today** (below) | as A |
| Edit → run → back | saves loading OOBASIC and rebuilding the IDE's font: under a second a run | estimated 1-2 s more a round trip (below). Measured in milestone 1, OOBASIC's part: 1.35 s from `PROC_RUN` to its "Press any key" on its own screen (0.98 s in the console's mode), and 0.05 s from the key back to the parent; the IDE's own part (giving the screen up and taking it back) is milestone 2's to measure | as A |
| Risk to OOBASIC's tests | everything retested | the hook's own tests only | everything retested |

Memory, in the CPU's RAM (the OO-2 has about 15 MB free, by oocc's study):
- **OOBASIC, in use today:** code bank A 53.3 KB, code bank B 38.2 KB, its far RAM 26.7 KB, its workspace a bank of
  64 KB: about 182 KB, and on the video card its font (4 KB) and eight text pages (38 KB).
- **The IDE, added:** by EDIT's map, code about 233 KB (D-Flat's banks 169 KB, the C library 31 KB, its own 20-30 KB)
  and a data segment of about 40 KB: about 0.3 MB, and the program's text on the heap. On the video card its text
  surface and font (9 KB), given back before OOBASIC runs, so the two never hold card memory at once.

Speed (estimates, not measured): writing the program for the run is one file write (about 0.16 s, as OODOS's writes
cost, `docs/native-files.md`); loading OOBASIC's 96 KB is a fraction of `DFDEMO`'s 0.9 s from its command to its
screen (260 KB, with its font); coming back, D-Flat's `dfp_open` redraws the console font into its own (a part of
that 0.9 s) and repaints. OOBASIC's tokenizing of the program on load is the same in every shape. A, by keeping
everything loaded, would save about a second a run, at the price of rewriting how OOBASIC starts, ends, and holds
the screen: not worth it. An OODOS addition dflat.md already lists (the console's font usable as a layer's font)
would cut the return further, for any D-Flat program.

**Code bank room** is no problem: OOBASIC's bank A has 12 KB free and bank B 27 KB; the IDE has `CODE` for its own
code (31 KB free in EDIT's case) and `CODE5` onward if it needs more.

## 2. The hook in OOBASIC

**Recommended: one switch, `-I:address`,** given only by the IDE. Its value is the 24-bit address, in hex, of a
result block in the IDE's memory. With it, OOBASIC:

1. **loads and runs the program named** as it does today (no heading);
2. **wherever it would go back to `Ok`** (the program's end, `END`, `STOP`, an error not trapped by `ON ERROR`, ^C, a
   Syntax error that would open the line for editing) fills the block instead, shows "Press any key to return to the
   IDE" where `Ok` would have been (below the program's output and its message, not forced to the last row), waits for
   a key (any, ^C too; keys typed during the run don't count), and ends as `SYSTEM` does (files closed, the display
   given back). The program's output stays on the screen until that key;
3. **`SYSTEM` in the program** fills the block and ends at once;
4. **a program that can't be loaded** fills the block with the error and ends.

The block (the IDE's, 64 bytes, zeroed before each run: no `OB` is "not run"). As built in milestone 1
(`OODOS.ASM`, `IDEFIL`; oobasic's README has the same table):

| Offset | Size | What |
|---|---|---|
| 0 | 2 | `OB`: the IDE refuses an OOBASIC that doesn't fill it |
| 2 | 1 | the layout's version, 1 |
| 3 | 1 | how it ended, also the exit code: 0 ended (end, `END`, `SYSTEM`), 1 error, 2 break (^C), 3 `STOP`, 4 not loaded |
| 4 | 1 | the error's number (`ERR`), or 0 |
| 5 | 2 | the line (`ERL`, or the line ^C or `STOP` stopped at); `$FFFF` for none |
| 7 | 2 | the statement's number in that line, 1 for the first, 0 for none, so the cursor can go to the statement as well as the line |
| 9 | 41 | the message as OOBASIC prints it, 0-ended ("Type mismatch", "Break"; nothing for an end): the IDE has no copy of OOBASIC's message table |
| 50 | 14 | zeros |

**Built differently from the first draft (milestone 1):** the statement is given by its **number** in the line, not
a byte offset. OOBASIC knows the statement only as a place in the line as it is stored, tokenized, and the IDE
holds the line as typed, so an offset into the one isn't one into the other. A number is the same in both: the
statements are counted at each `:` outside strings and at each `ELSE` (OOBASIC stores `ELSE` with a `:` before
it), up to a `REM` or `'`. The IDE counts the same way in its text. The version is its own byte (2), after the two of
`OB`, and "ended" is 0, so an end's exit code is 0, as `SYSTEM`'s always was.

Why a block, not a file or the exit code: the exit code is one word and the result needs three numbers and a
message; a file would be another write and read on the card each run, and a file left behind. The guide allows a
parent to hand its child memory to use. The exit code still says how it ended, as a check.

**Pause** (OODOS's Break) still ends OOBASIC outright: `PROC_RUN` gives `PW_BREAK`, the block says "not run", and the
IDE says "Stopped by Break" with no line. ^C is the way to stop a program and land on its line, as the user's guide
already teaches. **`CONT` can't follow:** OOBASIC has ended, so a run always starts from the beginning.

**Where it goes:** the switch in `GWINIT.ASM`'s switch scan, and the call at `READY` in `GWMAIN.ASM` (Microsoft's
files, each marked "OO-2"); the routine that fills the block and waits, in `OODOS.ASM` (our own). It takes only the
`-` form, as OODOS's switches are. As built, how a run ended is noted where it is known, each place
marked "OO-2" too: an error not trapped (`NOTRAP`) and ^C (`BRKMSG`) in `GWMAIN.ASM`, `STOP` in `BIMISC.ASM`; `SYSTEM`
fills the block in `GIODSK.ASM`, a program not loaded in `GWMAIN.ASM`'s `ERRFIN`; and `ERRPRT`'s search of the message
table is a routine of its own, `ERRMSG`, for the block's message.

## 3. Editing line-numbered BASIC

**Recommended: a free text editor that checks and tidies on Save and Run,** over D-Flat's edit box, as EDIT and
`DFEDIT` are, with one program open at a time (BASIC holds one). A line-aware editor (one record per line, the number
apart) would be a new D-Flat control, in banks that are tight, for little a user would notice.

- **On Save and on Run** the IDE checks every line: a number from 0 to 65529 first, at most 255 characters, no number
  twice. The first fault refuses the save or run and puts the cursor on its line ("Line number missing", "Line 120
  appears twice"). Then it **sorts the lines into number order** (the cursor staying on its line) and leaves out blank
  lines, so the text shown is the program BASIC will hold. A line that is only a number is left out, as BASIC drops it.
  (Superseded, the owner, 2026-12-11: the text is tidied only when the user says Yes;
  [below](#run-and-save-never-tidy-unasked-as-built).)
- **Files** are written as OOBASIC's `SAVE "name",A` writes them: plain text, each line ended by CR LF. A file in
  OOBASIC's tokenized or protected form is refused with how to convert it (`LOAD` it in OOBASIC, then
  `SAVE "name",A`). Text is at most 64 KB (one D-Flat buffer, one C object): about the size of OOBASIC's own 60 KB
  program space once tokenized.
- **Go to line** (Ctrl+G) asks a BASIC line number and moves there; an error lands by the same search.
- **AUTO** (Run, Auto numbers, a toggle): Enter at the end of a numbered line starts the next with the number plus
  10, or half way to the next line when there is no room; none is offered when there is no gap.
- **RENUM** (Run, Renumber...: new start, from line, step, as BASIC's): in the IDE's own C, written from the meaning,
  renumbering the lines and every reference after `GOTO`, `GOSUB`, `THEN`, `ELSE`, `RESTORE`, `RESUME`, `RUN`,
  `ON ... GOTO/GOSUB` and the rest of the words OOBASIC tokenizes a line number after, skipping strings, `REM`, `'`
  and `DATA`. It works on the unsaved text at once, and a reference to a missing line is reported on its line, as
  BASIC's own reports it. The test checks it against OOBASIC's own `RENUM` (section 8).
- **Syntax colour is not cheap:** D-Flat's edit box draws a line in one colour, so colour needs a per-character hook
  in D-Flat's text drawing (oodos's, MIT). Recommended later, if at all.

## 4. Where D-Flat comes from

**Recommended: oodos's source at a pin, as oobasic already takes oodos for its tests.** `make test-oo2` already
unpacks oodos at `OODOS_PIN` by `git archive`; the IDE's build uses the same tree: `oodos2/dflat` (its Makefile builds
`dflat.lib`), `oodos2/lib` (`os.lib`), `oodos2/include` (`os.h`) and `oodos2/dflat/mkhelp.py` for the help file.
Nothing is copied into oobasic.

When oodos builds its card, it passes its own `oodos2` tree, so the card's IDE links the card's D-Flat, as `EDIT.APP`
does. Vendoring would put a second copy of D-Flat in a second repository to keep in step. The SDK carries no D-Flat
yet; once it does, building from the SDK becomes a third way, not needed for this.

The licence stays as it is: D-Flat 20 is public domain with credit to Dr. Dobb's Journal, its OO-2 port MIT, and the
bundle carries D-Flat's `NOTICE` as `DFLAT.TXT` beside oobasic's `LICENSE.TXT`.

`OODOS_PIN` must move to an oodos `main` that has 2.5.1's D-Flat, so the IDE waits for 2.5.1's merge. **Done in
milestone 2:** `OODOS_PIN` is oodos `468a84c` (2.5.1, build 45, with the shell 6), a commit of its own.

## 5. Menus and keys

D-Flat's menu bar, pull-downs, Alt+letter and mouse, laid out for BASIC. Our own menus and words; the keys follow the
conventions of the DOS IDEs of the day.

| Menu | Items (keys) |
|---|---|
| **File** | New (Ctrl+N), Open... (Ctrl+O), Save (Ctrl+S), Save as..., Exit (Alt+X) |
| **Edit** | Undo (Ctrl+Z), Redo (Ctrl+Y), Cut (Shift+Del, Ctrl+X), Copy (Ctrl+Ins, Ctrl+C), Paste (Shift+Ins, Ctrl+V), Delete (Del) |
| **Search** | Find... (Ctrl+F), Find next (F3), Replace..., Go to line... (Ctrl+G) |
| **Run** | Run (F5), Check lines (F7), Renumber..., Auto numbers (toggle), Last error (F8: the message again, the cursor to its line) |
| **Help** | Help on the word at the cursor (F1), Index (Shift+F1), Errors, Keys, About |

- The status bar shows the BASIC line number the cursor is on, its column, insert or overtype, and whether the text
  has changed; after a run, the result ("Type mismatch in 120", or "Ended").
- While OOBASIC starts, the IDE's screen has gone and the console's text shows for a moment; the IDE writes "Running
  NAME..." to the console first.
- ^C in the IDE is Copy; in a running program it is BASIC's break, as at OOBASIC's prompt.

## 6. Help

**Recommended: a help file of our own words, `BASIC.HLP`,** made from a plain text source (`ide/help.txt`) by oodos's
`mkhelp.py`, shown by D-Flat's help box (F1 on a word opens its page). A page for each statement, function and
variable OOBASIC has (about 180), each with its form, what it does in a few lines, one example, and how the OO-2
differs; pages for the errors, the keys and the IDE. Sources: OOBASIC's own behaviour and code, and oodos's user's
guide chapter on OOBASIC (ours). Nothing from IBM's or Microsoft's manuals. EDIT's help is 29 KB compressed for 127
pages; this one will be about 60-80 KB on the card (estimated).

## 7. Shipping

**Recommended: `BASIC.APP` in `SYSTEM:/System/Commands`, beside `OOBASIC.816` and `EDIT.APP`,** built by oodos's card
build from oobasic at `OOBASIC_PIN`, as `OOBASIC.816` is today:

- **oobasic:** `make ide` builds `BASIC.APP/` (`COMMAND.816`, `BASIC.HLP`, `LICENSE.TXT`, `DFLAT.TXT`), taking D-Flat
  from an oodos tree (`OODOS_SRC`, default the pin's).
- **oodos:** `tools/toolchain/oocc.sh` gains `oobasic-ide SRC OODOS OUT`, as it has `oobasic SRC OUT`;
  `oodos2/Makefile` builds it with its own `oodos2` and adds `--command BASIC.APP=...`; the user's guide gets a section.
  The test rig's card for oobasic's tests takes the bundle too. That is an oodos branch after oobasic's merge, with
  the pin moved.
- **The run's copy:** for each run the IDE writes the program to `RUN.BAS` inside its bundle (as EDIT keeps
  `Edit.cfg` in its own) and runs that, so an unsaved program can be run and the user's file isn't written unasked.
  It is also what is left if the IDE itself is ended by Pause: File, Open can take it back.
- **Card space:** about 0.4 MB added to the 2 MB system volume. To be checked against the volume's free space when
  the card build takes it.

## 8. Tests

Headless, in oobasic's `test/oo2` on oodos's rig, as EDIT's are: a new suite, `ob_ide`, its card holding `BASIC.APP`,
`OOBASIC.816` and a second volume. The screen's cells are read through the test API, and saved files through `oofs`.

1. `BASIC` starts: the title, the menu bar, an empty program.
2. A program typed, F5: OOBASIC's screen shows its output and the "Press any key" row; a key, and the IDE is back with
   the text as it was.
3. An error (`20 A = "X"`): the status bar says "Type mismatch in 20" and the cursor is on line 20. Then a
   multi-statement line, the cursor at the failing statement.
4. A loop stopped by ^C: back on its line. Pause during a run: "Stopped by Break", the IDE intact.
5. A line with no number, and one number twice: Run refuses and lands on each; lines typed out of order are sorted.
6. Save as on the second volume, New, Open: the text back; the file's bytes, by `oofs`, sorted, with CR LF.
7. Renumber a program with `GOTO`, `GOSUB`, `ON ... GOTO`, `THEN`, `RESTORE` and `RESUME`: the text equals what
   OOBASIC's own `RENUM` and `LIST` give for the same program.
8. F1 on `PRINT`: its help page; Escape closes it.
9. Go to line and AUTO.

The hook alone gets a case in `ob_console`: a small C program runs OOBASIC with a block, and prints the block to COM1.
Times (the run, the return) are printed, not checked.

## 9. Milestones

Each a branch and a merge on the owner's word, the smallest first.

| | Branch | What | Repo |
|---|---|---|---|
| 1 | `feat/ide-hook` | the `-I:` switch, the block, the key before the end; its test; the times of a run and a return measured | oobasic |
| 2 | `feat/basic-ide` | `BASIC.APP`: the editor, Open and Save, F5, landing on the error, **and the line checks and sorting** (moved here from 3 by the owner's brief); `make ide`; tests 1-6 | oobasic |
| 3 | `feat/ide-lines` | Go to line, AUTO, RENUM, Check lines (F7); the status bar's line and column; tests 7, 9 | oobasic |
| 4 | `feat/ide-help` | `BASIC.HLP`, F1 and the index; test 8 | oobasic |
| 5 | `feat/basic-app-card` | the card takes `BASIC.APP`; the user's guide; the pin moved | oodos |

Milestone 2 waits for 2.5.1's D-Flat on oodos's `main`; milestone 5 for an OODOS release the owner names.

### Milestone 2, as built

`ide/basic.c` (ours, MIT, started from oodos's MIT demo `DFEDIT`; nothing from EDIT) and `ide/Makefile`; `make ide`
builds `build/ide/BASIC.APP` from oodos at `OODOS_PIN`. Where it differs from the sections above:

- **Menus:** File (New Ctrl+N, Open... Ctrl+O, Save Ctrl+S, Save as..., Exit Alt+X) and Run (Run F5, Last error F8).
  Edit, Search, Help, and Run's Check lines, Renumber... and Auto numbers are for milestones 3 and 4. The edit box's
  own keys work as in any D-Flat program. D-Flat shows F5 and F8 beside their items; it has no names for Ctrl+letter
  keys, so the File menu shows none (the keys work).
- **The status bar** says a run's result ("Type mismatch in 20", "Break in 120", "Ended", "Stopped by Break"), a
  check's fault, and "Saved NAME"; the line, column, insert and changed flags wait for milestone 3. D-Flat's own
  "F1=Help" and clock are on it; F1 has no help file until milestone 4.
- **The checks** (section 3) are on Save and Run here, with these messages: "Line number missing", "Line number over
  65529", "Line too long: 255 characters at most", "Line N appears twice" (the cursor on the second), and "Too many
  lines for OOBASIC" past 8,000 kept lines. Leading blanks before the number are allowed. When sorting moves the
  cursor's line, the cursor goes with it.
- **The statement** is found in the typed line as OOBASIC counts it: after the number, a new statement at each `:`
  outside strings and at each `ELSE`, none after `REM` or `'`; the cursor goes to the statement's first character.
  `ELSE` and `REM` are taken as words only where no letter or digit is before them, which is how they are normally
  written; OOBASIC's own scan of a name with a reserved word inside it can differ.
- **Files:** a name saved with no `.` gets `.BAS`, as OOBASIC names programs. A trailing ^Z is dropped on opening.
- **The run:** `RUN.BAS` in the bundle (`BASIC.APP` in the current folder at the start if there is one, else
  `SYSTEM:/System/Commands/BASIC.APP`, as EDIT finds its own), then `dfp_close`, "Running NAME..." on the console,
  `PROC_RUN` of OOBASIC with `RUN.BAS -I:address`, `dfp_open`, and `SHOW_WINDOW` to repaint.
- **A port gap, worked round in the IDE:** after `dfp_close` and `dfp_open`, D-Flat's port keeps its note of what
  sprites 0 and 1 (the pointer and the cursor) showed, but the new `VID_OPEN` has turned them off, so neither would
  show again until it moved. The IDE hides and shows both once with `dfp_sync` between. The fix belongs in oodos's
  `dfp_open` (forget the note); that is oodos's change, for the owner.
- **On COM1** it says `basic: at text=N`, `opened`/`saved PATH (N bytes)`, `run`, `ran code C how H end E err N line L
  stmt S` (or `end none`), the times below, and `done`.
- **Bundle:** `COMMAND.816`, `LICENSE.TXT` (oobasic's `LICENSE`) and `DFLAT.TXT` (D-Flat's `NOTICE`, then oodos's
  `LICENSE`, which the notice names). `BASIC.HLP` comes with milestone 4.
- **The tests** (`ob_ide`, `test/oo2/test_ide.cpp`) use a card of their own, `idecard.img` (the shell, `OOBASIC.816`,
  `BASIC.APP`, and the empty volume `GWV.IMG`), so the other suites don't wait for the IDE's build.

**Measured** (the machine's time, emulated; printed by the tests, not checked): the IDE gives up the screen in 3-17 ms
(`dfp_close`) and takes it back in about 700 ms (`dfp_open`, which copies the console's font into its own, and the
repaint). From the key at "Press any key" to the IDE's screen back is 764-796 ms; from F5 to OOBASIC's "Press any key"
for a short program, 280-350 ms. `BASIC` typed to its screen up: about 1.14 s. The font copy is most of the return;
the OODOS addition section 1 names (the console's font as a layer's font) would remove it.

**Sizes:** `COMMAND.816` 298,970 bytes on the card (each code bank stored whole). In the CPU's RAM while the IDE runs,
**added** to what OODOS uses: code `CODE` 32,935 bytes (the IDE's own 12,440, the port and the file dialogs the rest;
about 31 KB of the bank free), `LIBCODE` 32,085, D-Flat's `CODE2`-`CODE4` 57,238, 59,652 and 55,996; the data
segment 37,130 of 64 KB (the IDE's own 7,331, its menus most of it); and on the heap the program's text and the
windows' saved cells. The IDE stays loaded while OOBASIC runs, so its memory and OOBASIC's (about 182 KB **in use
today**) are both in use then; on the video card the IDE's surfaces are freed before OOBASIC starts.

### Milestone 3, as built

`ide/renum.c` (ours, MIT: RENUM written from what it does, with `renum.h`) beside `ide/basic.c`. The brief for
milestone 3 added the Edit and Search menus to the table's line tools. Where it differs from the sections above:

- **Menus:** Edit (Undo Alt+Backspace, Cut Shift+Del, Copy Ctrl+Ins, Paste Shift+Ins, Delete Del; Ctrl+X, Ctrl+C
  and Ctrl+V as well), Search (Find... Ctrl+F, Find next F3, Replace..., Go to line... Ctrl+G), and Run's Check lines
  (F7), Renumber... and Auto numbers. Run keeps Run and Last error first, as milestone 2 had them, then Check lines,
  then the two line tools. D-Flat shows each key beside its item, Ctrl+letter keys too.
- **The clipboard, Undo, Find and Replace are D-Flat's own,** on its edit box: Undo puts back the last block deleted
  or cut (not typing); Find and Replace are its "Search Text" and "Replace Text" dialogs (match case; replace every
  match, or one at a time with a question). Their Help buttons have no help file until milestone 4.
- **Check lines** makes section 3's checks alone: the first fault said and landed on, as Save and Run do; nothing is
  sorted or left out; with none, "No faults in N lines".
- **Renumber...** asks New start, From line and Step, each as it was last time (10, 0, 10 at first); a box left
  empty is RENUM's own default (10, all the lines, 10). The lines are checked and sorted first, as for Save and Run.
  It refuses what OOBASIC's RENUM refuses with Illegal function call, in words: a step of 0, new numbers that would
  come before lines that keep theirs ("The new numbers would run into lines before"), and a last number past 65529.
  What is a reference follows how OOBASIC reads a line in (`renum.c`'s first comment): a number after GOTO, GOSUB,
  THEN, ELSE, RETURN, RESTORE, RESUME, RUN, ERL, LIST, LLIST, DELETE, EDIT, AUTO and RENUM, and after commas, "-",
  "=" and the like that follow them, up to another word, a name or a ":"; a word only where no letter, digit or "."
  follows it (GOTO20 is a name, as OOBASIC takes it); never in strings, REM, ' or DATA; ON ERROR GOTO 0's 0 left; a
  number's digits may have blanks between them, and a digit past 65529 starts another number, as OOBASIC reads them.
  A reference to a line that isn't there is left, the status bar says the first ("Undefined line number 999 in 120,
  2 more"), the cursor goes to it, and COM1 has each. **One difference from OOBASIC:** its message names the line
  by the number it had before renumbering, the IDE's by the number it has after, the one on the screen.
- **Auto numbers** is a toggle, off at the start, with a check mark in the menu when on. Enter at the end of a
  numbered line starts the next with the number plus RENUM's step (the last Renumber's, 10 at first) and a blank; if
  the next numbered line below is no higher than that, half way to it; no number if there is none between, or past
  65529. Enter elsewhere in a line is an ordinary Enter.
- **Go to line** asks "BASIC line number:" and puts the cursor at that line's start, or says "Line 50 isn't in the
  program".
- **The status bar** has the message at the left and "Line 120  Col 5" at the right ("Line -" on a line with no
  number). It is painted once no key has come for 0.1 s: painted at each key, it made the edit box take keys more
  slowly than the tests type them, and keys were lost. It is painted only while the program has the focus, so a
  menu's or a dialog's own words stay. Insert or overtype and the changed flag (section 5) aren't on it (overtype is
  since `fix/ide-run-speed`: below).
- **GO TO and GO SUB** with blanks between are taken as GOTO and GOSUB. OOBASIC's own reading of them is uneven
  (found here, not changed): "GO TO 10" is GOTO 10, but "GO TO10" stays text, and "GO SUB10" becomes GOSUB 0, the
  character after SUB lost. That is OOBASIC's, for the owner.
- **On COM1** it says `basic: renumbered N lines`, and `basic: undefined line R in L` for each missing line.
- The port gap of milestone 2 (the sprites after `dfp_open`) keeps its workaround in the IDE.

**The tests** (`ob_ide`, cases 8-13): Check lines landing on a fault with nothing sorted; Renumber against OOBASIC's
own RENUM: three programs with every kind of reference (and references to missing lines: 999, `RESUME 0`, the 5 of
`GOTO 20.5`, 65529), typed in the IDE, saved, renumbered four ways (RENUM's defaults; 1000 by 5; 500 from 1000 by 20,
the lines before kept; 25 from 25 by 1) and saved again; then OOBASIC, at its prompt, LOADs each, RENUMs it the same
way and SAVEs it with ,A. All four pairs of files are the same byte for byte (573, 653, 125 and 188 bytes), and the
missing lines the same, in the same order; the IDE's text has its strings, REM and DATA as they were. Auto numbers,
with the gap and the step; Find, Find next, Replace and Go to line; cut, copy, paste and Undo on the keys; and the
status bar's line and column. The edit box takes about 50 characters a second as the tests type (554 in 11.0 s of the
machine's time, printed, not checked), so the tests' `program()` waits for each line to show before typing the next.

**Sizes:** `COMMAND.816` 317,455 bytes on the card (18,485 more). In the CPU's RAM while the IDE runs, **added** to
what OODOS uses: code `CODE` 46,763 bytes (the IDE's own 26,268: `basic.c` 19,023 and `renum.c` 7,245; about 18 KB
of the bank free), `LIBCODE` 32,260, D-Flat's `CODE2`-`CODE4` as in milestone 2 (its search and clipboard were
linked already); the data segment 39,142 of 64 KB (the IDE's own 9,343); and on the heap the program's text, and
during a Renumber a second copy of it.

### Milestone 4, as built

The help (section 6), the Help menu, and two fixes the brief for milestone 4 added. `ide/help.txt` is the help's text
(ours, MIT), `ide/help.py` checks it and completes it, and oodos's `mkhelp.py` at `OODOS_PIN` compresses it into
`BASIC.HLP` in the bundle. Where it differs from the sections above:

- **The format:** D-Flat's own help file, Huffman-compressed, as `EDIT.APP` ships its help, because D-Flat's help box
  reads only that: links, Back, Prev and Next come with it, nothing new in D-Flat, and only the table of pages is
  held in memory while a page is read from the card as it is shown. `help.txt` is D-Flat's text format with one
  addition, `{WORD}` and `{text|NAME}` for links, which `help.py` turns into D-Flat's `[..text]<NAME>`.
- **The pages: 288.** 172 keyword pages: one for each of the 167 words of OOBASIC's own table (`RESLST` and `RESLSX`
  in `IBMRES.ASM`; `GO TO` is `GOTO`'s page, `SPC(` and `TAB(` are `SPC` and `TAB`), and `INPUT$`, `LINE INPUT`,
  `ON ERROR`, `DEF FN`, `DEF SEG` and `DEF USR`. Each says what the word does, its form, an example, how the OO-2
  differs where it does (from oodos's user's guide, chapter 5, and the source's "OO-2" notes), and related words. 52
  error pages, one for each message of `GWDATA.ASM`'s `ERRTAB`, and two that list them. 14 topic pages (program lines,
  flow, variables, numbers, the operators, strings, the screen, graphics, sound, files, events, the machine), the
  contents, the IDE's own pages (the IDE, running, the line tools, its messages, keys, menus, using help), one for
  each menu item and each dialog (F1 in a menu or a dialog opens it), and the index's 8 parts. Written in our own
  words from OOBASIC's behaviour, its source and OODOS's guide; nothing from IBM's or Microsoft's manuals.
- **The build checks it** (`help.py`, run by `make ide` and so by `ob_ide`'s build): every word of OOBASIC's table and
  every error of `ERRTAB` has its page, every menu item and dialog of `basic.c` too; no page is empty; no two pages
  have one name (D-Flat ignores case, so the topic on files is "Disk files", beside `FILES`); every link names a
  page; at most 50 links a page (D-Flat's limit, which it doesn't check); lines at most 70 columns. It adds the index
  (every page but its own parts, at most 45 links and 20 rows a part), and chains the keyword pages A to Z and the
  error pages by number for Prev and Next.
- **F1** in the program opens the page of the word at the cursor, or just before it, its `$` included; if the word
  has no page, the longest start of it that has one, as OOBASIC reads a keyword at a name's start (`GOTO20`, `FORI`,
  `FNA`); `LINE INPUT`, `ON ERROR`, `DEF FN`/`SEG`/`USR`, `GO TO` and `GO SUB` with the word beside it. `+ - * / \ ^`
  open the arithmetic operators' page, `= < >` the comparisons', `'` REM's and `?` PRINT's. Anything else (a number,
  a variable, a blank) opens the contents. **Shift+F1** opens the index.
- **The Help menu:** Word at the cursor (F1), Contents, Index, Keys, Errors, About.... D-Flat has no name for Shift+F1
  to show beside Index (its menus name only the keys in `keys.c`); the menu's status line says it. Contents is the
  IDE's own command, as D-Flat's menu bar keeps `ID_HELP` for itself. **About** is a message box: "OOBASIC IDE 0.4"
  (a version of our choosing until the owner names one), the IDE's copyright and MIT licence, OOBASIC's credit
  (an altered GW-BASIC, MIT; `LICENSE.TXT`) and D-Flat's (Al Stevens, Dr. Dobb's Journal, public domain; the port
  MIT; `DFLAT.TXT`).
- **Where the file is found:** D-Flat looks for `BASIC.hlp` beside its `Argv[0]`, in a path of at most 64
  characters, so the IDE makes `Argv[0]` its bundle's `COMMAND.816` (the system's bundle if the current folder's
  path is longer than that allows). With no help file, F1 says so on the status bar.
- **Speed** (the machine's time, printed by the tests, not checked): the help box shows a page once it has read 20
  lines of it, or all of it: F1 to the contents' text about 1.1 s; a short page such as PRINT's, drawn whole 0.15 s
  after its first lines.
- **OODOS_PIN** moved to oodos `1581ed3` (its own commit): D-Flat's `dfp_open` forgets what the old display's
  sprites showed, so the IDE's workaround (milestone 2) is gone; after a run it sends `SHOW_WINDOW` and `SETFOCUS`
  only, and the port shows the cursor and pointer by itself. The pin brings too: a click on a dialog's button no
  longer holds a D-Flat program; the kernel's file stack 2 KB and the shell's 1 KB; OOFS.BIN's CRCs in 65C816,
  with `OOFS_PIN` at oofs `f92241b`.
- **The Makefile:** the top Makefile exported `OOCC` even when empty, and `make ide` then took `cl65` from PATH
  (cc65's, with no OODOS). `OOCC` is exported only when set; `ide/` takes oocc from the pin's `oocc.sh` when it is
  empty or unset, and says how to set it when there is none. A plain `make` without `OOCC` now stops at once with the
  command that sets it.

**The tests** (`ob_ide`, cases 14-18): F1 on `PRINT` opens its page and Escape closes it; F1 on `GOTO20` opens GOTO's;
on a line number and on a variable, the contents; on `=`, the comparisons'. Shift+F1 opens the index, Next goes
through its parts, and every word of OOBASIC's table, read from `IBMRES.ASM` by the test, is listed; Help, Index, a
link to part 1 and its first link, ABS's page. Help, Contents, a link followed and Back. The Help menu's items, Keys,
Errors and About. And after F5's return, the pointer and the cursor shown where they were within 0.2 s, with nothing
moved.

**Sizes:** `BASIC.HLP` 102,780 bytes on the card (from 146,912 bytes of text, 122 KB of it `help.txt`'s), more than
section 6's estimate of 60-80 KB, as the pages are more and longer. `COMMAND.816` 322,122 bytes (4,667 more). In the
CPU's RAM while the IDE runs, **added** to milestone 3's: code `CODE` 49,640 bytes (2,877 more: `basic.c` 21,900);
D-Flat's help box was linked already; the data segment 40,113 of 64 KB (971 more); and on the heap the help's table,
about 12 KB (288 pages of 34 bytes, and their names), held from the start, and while a page is shown its text in the
help box and the Huffman tree (under 1 KB). The help file itself stays on the card.

### Milestone 5, as built

The IDE ships on the OODOS card as `SYSTEM:/System/Commands/BASIC.APP`, for OODOS 2.7 (the owner, 2026-12-10). This
repository's part, branch `feat/ide-1.0`; the card's is oodos's `feat/basic-app`. Where it differs from the sections
above:

- **The name: Basic 1.0,** as EDIT is "Edit 1.0": the application's title bar says "Basic 1.0" (no longer "OOBASIC
  IDE"), and About is "About Basic", "Basic 1.0 for OODOS", then the credits as in milestone 4. "The OOBASIC IDE"
  stays the help's name for what it is.
- **What the card takes:** `ide/Makefile` as it is, given oodos's own tree: `make -C ide OODOS_SRC=<oodos> OUT=<dir>`
  builds `<dir>/BASIC.APP/` holding exactly `COMMAND.816`, `BASIC.HLP`, `LICENSE.TXT` and `DFLAT.TXT`; `RUN.BAS` is
  written there on the card by the first run. oodos's `oodos2/Makefile` calls it directly, as it calls `edit/`'s,
  rather than through a new `oocc.sh oobasic-ide` (section 7): `ide/Makefile` finds oocc through that tree's
  `oocc.sh` already, and a change to `oocc.sh` would choose every suite in oodos's check.
- **oodos's tests:** `oo2_basic`'s card holds `BASIC.APP` and `/Demos/FIB.BAS`; two cases, `BASIC` with a program
  typed and run by F5 and the IDE back, and `BASIC /Demos/FIB.BAS` opening it. `ob_ide` here stays the IDE's own.
- **Card space** (section 7's estimate was about 0.4 MB), on the card's 2 MB system volume, `SYSTEM.OOF`, in its
  1 KB blocks: `BASIC.APP` **added**, 432,646 bytes in 424 blocks (`COMMAND.816` 323,013, `BASIC.HLP` 102,792,
  `DFLAT.TXT` 3,910, `LICENSE.TXT` 2,931), and `OOBASIC.816` one block more (96,555 bytes, 762 more for the hook).
  Free: 1,404 of 2,048 blocks before, 979 after.

### Undo and Redo, as built

Milestone 3 of oodos's `hw/future/undo.md` (the owner approved it, 2026-12-10, for OODOS 2.7), branch
`feat/ide-undo`: the IDE takes D-Flat's Undo and Redo of many steps. D-Flat does the work (its `undo.c`, `CODE5`);
the IDE changes by its menu, its sort and Renumber, and its help.

- **OODOS_PIN** moved to oodos `721e863` (its own commit), the merge of D-Flat's `undo.c`: `CanUndo`, `CanRedo`,
  `UndoSetText` and `ID_REDO` (`ID_INPUTTEXT + 64`, clear of the IDE's own commands, `ID_INPUTTEXT + 1` to `+ 12`).
  All of `make test-oo2` passed at the new pin before the IDE changed.
- **The Edit menu:** Undo (Ctrl+Z) and Redo (Ctrl+Y), in place of Undo (Alt+Backspace). Its prepare function,
  `prep_edit`, enables each when the program has a step to undo or redo and dims it otherwise; D-Flat calls it before
  the menu opens and before it looks for a menu's key. Edit's status line names Undo and Redo's keys first.
- **The keys:** Ctrl+Z and Alt+Backspace undo, Ctrl+Y and Shift+Alt+Backspace redo, all four taken by D-Flat's
  edit box itself, before the menu bar sees them; the IDE's `ProgramProc` takes only Ctrl+X, C and V, so the four
  pass through. OOBASIC's own editor, outside the IDE, keeps Ctrl+Z as it was.
- **The sort and Renumber are each one step:** the sort on Save and Run, and Renumber, set the new text by
  `UndoSetText` instead of `SETTEXT` (which starts a new history). One Undo gives back the lines as they were, blank
  lines and all; Redo makes the change again. A Renumber of a program out of order is two steps, the sort and then
  the Renumber. Auto numbers needs nothing: Enter and the number are typed in one event, so one step.
- **The help:** the Undo page says what it does now, and a Redo page is new; Keys lists the four keys; the menus'
  page links Redo; Checking and renumbering, and Renumber's page, say Ctrl+Z takes either back. `help.py` checks,
  as for every menu item, that `ID_REDO` has its page.

**The tests** (`ob_ide`, cases 19-21): "10 PRINT ONE TWO" typed, Ctrl+Z and Alt+Backspace each take back a word,
Ctrl+Y and Shift+Alt+Backspace each make one again, the cursor where each should be; a word typed after an Undo ends
the redo. Lines typed out of order and saved: one Ctrl+Z gives the order typed back, one more the last word typed,
Ctrl+Y twice the sorted lines; New then asks nothing, the text being as saved. A program renumbered, one Ctrl+Z
gives its lines back, saved and read back by oofs byte for byte as typed; Ctrl+Y renumbers it again. The Edit
menu's Undo and Redo, by their cells' colours, dim in a new program, Undo enabled after typing, both after an Undo,
Redo alone after all is undone; Ctrl+Z and Ctrl+Y shown beside them; Redo and then Undo chosen from the menu by
their letters.

**Sizes**, of `COMMAND.816`'s banks while the IDE runs (oocc's map), from main's IDE to this branch's: `CODE` (with
the port's and the IDE's code) 51,398 bytes (993 more: 949 from the pin's D-Flat port, 44 from the IDE); D-Flat's
`CODE2` 59,091 (1,858 more) and `CODE3` 60,942 (1,290 more), the pin's; `CODE4` 55,996, the same; `CODE5`, D-Flat's
`undo.c`, 12,184, new; the C library's `LIBCODE` 32,244 (167 fewer); the data bank (`RODATA`, `DATA`, `BSS`)
40,538 (299 more, 23 of them the IDE's). On the heap, each program's log of changes, up to 64 KB, made at its first
change. `COMMAND.816` 340,724 bytes (17,620 more), `BASIC.HLP` 103,474 (682 more).

### Search wrap-around, as built

oodos's Search and Replace that wrap around (its `hw/future/dflat.md`, OODOS 2.7; the owner approved the IDE's part,
2026-12-10), branch `feat/ide-search-wrap`. D-Flat does the search; the IDE changes by its status bar and its help.

- **OODOS_PIN** moved to oodos `c3ded81` (its own commit), the merge of D-Flat's search wrap: the Find and Replace
  dialogs' "Wrap around" box (Alt+W, on at first, kept until Basic ends), `ID_WRAPAROUND` after `ID_REDO`, clear of
  the IDE's own commands. All of `make test-oo2` passed at the new pin before the IDE changed.
- **The status bar:** D-Flat says "Search wrapped to the top" by `ADDSTATUS` when what it found is above where the
  search began. The IDE painted its own message and line and column over that `STATUS_MS` later, so it only flashed.
  Now words D-Flat sends while the program has the focus become the IDE's message, beside the line and column, until
  the next key; a menu's words are painted over once the program has the focus, as before.
- **The help:** the Find and Replace dialogs' pages say what Wrap around does, and what Replace every match does with
  it; Find's and Find next's pages say they wrap; the IDE's messages list "Search wrapped to the top".

**The test** (`ob_ide`, case 22): the Find dialog has the box, on; GOSUB found from the program's end, on line 10;
the status bar says "Search wrapped to the top" beside "Line 10  Col 4", and still does half a second on; the next
key clears it, "Line 10  Col 5".

### The bottom scroll bar, as built

The owner, trying the OODOS 2.7 candidate (2026-12-11), found the edit box had no bottom scroll bar, which EDIT's
windows have; branch `fix/ide-hscrollbar`. The edit box is made with `HSCROLLBAR` beside `VSCROLLBAR`, as EDIT makes its
own. D-Flat draws the bar in the edit box's bottom border, above the status bar: ◄, the bar and its thumb, ►. The
border's row was there already, so the edit box keeps its 25 rows of text. D-Flat keeps the thumb where the text is
scrolled to, and takes the mouse on it as in EDIT: an arrow scrolls a column, the bar beside the thumb a page, and
the thumb can be dragged.

D-Flat's edit box wrapped a typed line at its last blank when it reached the right edge (EDIT has an option for it,
the IDE none), so a long line scrolled sideways only where it had no blank or was opened from a file; since
`fix/ide-run-speed` the IDE turns word wrap off (below), and every long line scrolls. And while the
last line of the text is typed, D-Flat doesn't know its width until Enter, so the text doesn't follow the cursor past
the right edge until then.

**The test** (`ob_ide`, case 23): the bar's cells in the bottom border, the corners beside the arrows, and 25 lines
above it; a line of 150 characters, Right from its start to column 81 scrolls the text and moves the thumb; Home
scrolls back, and a click on ► scrolls one column.

### A run that sorts nothing, as built

The owner, trying the same candidate, found F5 marked a program changed that he hadn't edited, so Exit, New and Open
asked to save it; branch `fix/ide-hscrollbar`. The sort on Run (and on Save and Renumber) compared the sorted lines
with the edit box's text, which keeps a break after its last line once a key is typed there, and the sorted text has
none: so it always differed, and the sort replaced the text with `UndoSetText`, an undo step and the changed flag.

- **The sort** now compares the lines alone: breaks after the last line (that one, and any empty rows under the
  last line) are no change. The same lines in the same order leave the text, its changed flag and its undo as they
  were; lines put in order, or blank lines taken out, are a change, one step, as before.
- **`write_text`** writes nothing for the breaks after the last line, so RUN.BAS and a saved file are as before.
- **Renumber** works on the lines alone and puts those breaks back after, so a Renumber that changes no number is no
  step, as before; Run's and Renumber's "There is no program" count a text of breaks alone as empty.
- Check lines (F7) never changed the text; writing RUN.BAS and coming back from the run don't touch it.

**The tests** (`ob_ide`, cases 24 and 25): a program typed in order, F5 and back, and one Ctrl+Z takes back the last
word typed; saved, opened, F7 and F5, and Alt+X ends Basic with no question, the title the file's name. A file
written out of order (by a program run in the IDE) opened and run: sorted, Ctrl+Z puts the order back and Ctrl+Y sorts
again, and Alt+X asks to save.

### EDIT's window frame, as built

The owner approved it for OODOS 2.7 (2026-12-11), on branch `fix/ide-hscrollbar`. The edit box is made as EDIT makes
its windows: `SHADOW`, `MINMAXBOX`, `CONTROLBOX`, both scroll bars, `MOVEABLE`, `SIZEABLE`. Basic's own window gets
`MINMAXBOX`, as EDIT's has. D-Flat does the rest: the control box opens the system menu (Restore, Move, Size,
Minimize, Maximize, Close), the buttons minimize, maximize and restore, and the title bar and the corner drag. The
IDE keeps nothing of its own about where the box is (`land` asks D-Flat for its size), so the run, Find, Undo and the
status bar work wherever it is, and a run comes back with it where it was.

- **Close** (the system menu, Ctrl+F4, a double click on the control box) is File New: the program offered for saving
  if it has changed, then an empty program in the same box. There is one program window, so it is never closed while
  Basic runs.
- **Ending Basic** asks in one place, when Basic's window closes: so Alt+F4 and Close on Basic's own system menu now
  ask to save a changed program, as Exit (Alt+X) did; before, they ended Basic without asking.

**The test** (`ob_ide`, case 26): the control box and the buttons, and Basic's two buttons; the system menu's six
items; the box sized from the menu 20 columns narrower and 10 rows shorter and moved 5 right and 3 down by the
keyboard; a line typed there, F5 and back with the box and the cursor where they were, Find and Undo; maximize fills
Basic's window, restore puts it back; Close asks to save, and No leaves an empty program in the same box.

### Faster saves and runs, as built

The owner, on the OODOS 2.7 card (2026-12-11), found F5 on a program of 200 lines kept the screen still for 25 s;
branch `fix/ide-run-speed`.

- **One write.** The IDE wrote the program (RUN.BAS for F5, the file for Save) by C's `fwrite`, a line and then its
  CR LF at a time; oocc's library opens a file line-buffered, so each line was an `FS_WRITE` of its own, and OOFS takes
  about a tenth of a second for each. Now the IDE makes the file's bytes in a buffer as big as the program (32 KB at
  most a buffer) and writes them by OODOS's `FS_OPEN`, `FS_WRITE` and `FS_CLOSE`: one write for any program up to
  32 KB, whatever oocc's library does. While it writes, the status bar says "Saving..." (Save) or "Running..." (F5)
  and the pointer is D-Flat's hourglass, as EDIT says "Loading...". On the 2.7 card a program of 200 lines (7.8 KB)
  now shows its output 1.9 s after F5, of which OOBASIC loading it is about 1.1 s; it was 26.4 s. Save takes 0.75 s.
- **RUN.BAS not written again** when it holds the program already. F5 first reads RUN.BAS back and compares it, byte
  for byte, with what it would write; the same, it is left (COM1: "basic: RUN.BAS as it was"). Comparing the file
  itself, rather than remembering what was written, means a RUN.BAS that a run changed (a program may write it), or
  anything else did, or that is gone, is always written again. Reading is the cheaper part of OOFS: emptying a file
  as it is opened and the write each take about a tenth of a second.
- **Word wrap off.** D-Flat turns word wrap on for every edit box of many lines, and the IDE never turned it off: a
  line typed past the right edge was split at its last blank, its rest a new line with no number, so the next Save or
  Run said "Line number missing". The IDE turns it off as it makes the edit box, with no menu item: a BASIC line is
  one line, and a long one scrolls sideways (the bottom scroll bar, above).
- **Ins** toggles insert and overtype, as in EDIT: in overtype a key typed replaces the character under the cursor
  (Enter still breaks the line, and a key at a line's end is put in). The status bar says "OVER" before "Line N
  Col C" while it is on, EDIT's word; insert, the usual, says nothing there (EDIT says "INS"), so a message keeps its
  room. The cursor's shape changes as EDIT's does. D-Flat's Undo records an overtyped key with the character it
  replaced, and a word overtyped is one step, as a word typed is.
- **A key at "Press any key" always counts.** OOBASIC (its hook, `OODOS.ASM`) put "Press any key to return to the
  IDE" on the screen and only then dropped the keys typed during the run, so a key pressed as the prompt appeared
  could be dropped with them, and the run never came back to the IDE until another key. It now drops them first
  (`IDEDRN`: the events waiting taken and the queue emptied; in the console's mode the keys waiting read), then says
  the prompt and waits. Keys typed during the run are still dropped; one pressed once the prompt shows is never.
  The ob_ide gate found it, failing now one case and now another that pressed the key as soon as the row appeared.

**The test** (`ob_ide`, case 27): a program of 200 lines, made by a program run in the IDE and opened; F5 writes
RUN.BAS in at most a few `FS_WRITE`s (counted at OODOS's call entry) and its output shows within 5 s of the machine's
(the time said); Save writes the file in at most a few, and the file read back is the program, each line ended by
CR LF. Case 28: F5 again with no change makes no `FS_WRITE` and says so; a change, then F5, writes RUN.BAS and runs the
change; a program that writes RUN.BAS as it runs, then F5 with no change: RUN.BAS is written again, and the IDE's
program is the one that runs. Case 29: a PRINT of 91 characters with blanks, typed: the row below stays empty, the
status bar says line 10, column 92, and F5 runs it. Case 30: Ins, and "OVER" on the status bar; "45" typed over
"12", Ctrl+Z puts "12" back in one step; Ins again, "OVER" gone, and a key at the end is put in. Case 31: five times, F5 and a key pressed within 50 us of
the machine's of "Press any key" showing: the IDE back each time.

### Run and Save never tidy unasked, as built

The owner, 2026-12-11, for OODOS 2.7: the demo `FIB.BAS` (a blank line between 100 and 999) changed on the screen at
every F5, and Exit then asked to save a program he hadn't edited. His rule: running never changes the code on the
screen or in the user's file; only the copy OOBASIC runs, `RUN.BAS`, may differ. This **supersedes the decision of
2026-12-10** (section 10, question 3) that Save and Run sort the lines and drop blank ones without asking. Branch
`fix/ide-no-silent-tidy`.

- **The checks are as before** (missing number, over 65529, too long, a number twice, too many lines), on Run and Save,
  each refusing with the cursor on its line.
- **The tidy copy:** after the checks the IDE makes, in memory, the lines in number order with blank lines and lines
  that are only a number left out. **F5 writes it to `RUN.BAS`** (one write, and none if `RUN.BAS` holds it already,
  compared byte for byte, as before) and runs that. The text, its changed flag and its undo are not touched by a run.
- **Asked first:** if the tidy copy differs from the text (blank lines, number-only lines, or lines out of order; the
  breaks after the last line are no difference), Run and Save ask, in a box of D-Flat's made as its Yes and No box is:
  "This program has blank lines and lines out of order. / OOBASIC runs it sorted, without them. / Tidy the program in
  the editor too?", naming only the reasons that apply ("This program has blank lines." / "OOBASIC runs it without
  them."; "...lines out of order." / "...runs it sorted."). Yes (Y, Enter) tidies the text as the sort did before, one
  step for Ctrl+Z, the cursor kept on its line, then runs or saves; No (N) runs or saves the text as it is; Cancel (C,
  Esc) does neither.
- **No is remembered** while the text stays as it was: the IDE keeps its length and two 16-bit sums over it (Fletcher's,
  so a change or a move changes them; the breaks after the last line left out), and asks again once they differ, so
  any edit asks again. Opening a program or New forgets it. Run and Save share it: No to one isn't asked again by the
  other.
- **Save writes exactly the text,** each line ended by CR LF as before, blank lines and order as they are, after No.
- **Renumber** still tidies the text first without asking (one step, then the Renumber's), as the user asked for a
  change; **Check lines** (F7) changes nothing, as before. There is no separate Sort item.
- **On COM1:** "basic: tidy? yes", "no" or "cancel" for each answer.
- **The help:** the IDE page, Running, Checking and renumbering, Run and Save say so; a page for the box, `TidyDB`
  (`help.py` asks a page for each dialog).

**The tests** (`ob_ide`): cases 7, 20 and 25 relied on the tidy unasked and now answer Yes where they sorted before
(Save in 7 and 20, F5 in 25), keeping what they guard: Yes sorts, as one step. Case 24 also checks nothing is asked
for a program already tidy. Case 32: a program out of order, with a blank line and a line starting with a blank,
typed; Save, No, and the file is the text byte for byte; opened again, F5 asks (both reasons), No runs it sorted, the
text back byte for byte and its title the name alone, RUN.BAS on the card the tidy copy; F5 again asks nothing and
leaves RUN.BAS; Alt+X asks nothing. Case 33: blank lines alone named; No runs; an edit asks again, Esc runs nothing;
No, then F5 asks nothing; New and the same text typed asks again. Case 34: `demos/fib.bas` (on the IDE's card as
`SYSTEM:/Demos/FIB.BAS`), F5, No, 12 terms (the 12th, 144), the text as the file has it, Alt+X asks nothing.

**Sizes** (oocc's map, from main's IDE): `CODE` 57,289 bytes (2,023 more), `RODATA` 6,557 (220 more), `DATA` 24,933
(915 more, most of it the box's `DBOX`), `BSS` 10,468 (180 more); the other banks the same. `COMMAND.816` 350,398 bytes
(3,738 more), `BASIC.HLP` 104,857 (830 more). On the heap while F5 or Save asks, the tidy copy, as big as the text.

## 10. Questions for the owner

1. **The shape:** an IDE program, `BASIC.APP`, typed `BASIC`, its title "OOBASIC IDE", running OOBASIC with a small
   hook? *Recommended: yes.*
2. **A new folder, `ide/`,** for the IDE's C source, Makefile and help text. oobasic's rules say no new folders, written
   for the interpreter's source; the IDE is a separate program. *Recommended: yes, as an exception for it.*
3. **Sorting on Save and Run:** the IDE sorts lines into number order and drops blank ones, the cursor kept on its
   line, without asking? *Recommended: yes; it is what BASIC holds anyway.* (Decided yes, 2026-12-10; superseded by
   the owner, 2026-12-11: running or saving never changes the program without asking;
   [below](#run-and-save-never-tidy-unasked-as-built).)
4. **The run's copy** in the bundle (`RUN.BAS`), rather than saving the user's file before each run? *Recommended:
   the copy.*
5. **Later, not now:** syntax colour (a hook in oodos's D-Flat), and an "output screen" key (F4) that shows the last
   run's text screen again, which OOBASIC could copy into a 4.8 KB buffer the IDE gives it. *Recommended: decide after
   milestone 4.*
6. **Which OODOS release ships it.** *Recommended: the first after milestone 4, not 2.5.1.*
