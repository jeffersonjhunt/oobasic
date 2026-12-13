# Basic 2.0: EDIT's other menus, and several programs at once

The design for Basic 2.0, the OOBASIC IDE (`BASIC.APP`, `ide/`) for OODOS 2.8. It covers what the owner found
missing when trying OODOS 2.7's candidate against EDIT (2026-12-11): several programs in windows, the Window and
Options menus, and the rest of EDIT's items, each kept, adapted or left out. The window frame and the bottom scroll
bar are 2.7's fix (`fix/ide-hscrollbar`) and are not repeated here; this note builds on them as merged.

Design only: nothing is built until the owner decides. Each section gives its recommendation first; the questions
are at the end (section 9). The owner approved writing it on 2026-12-11.

Written 2026-12-11 against oobasic `94acad2` (main), oodos `7bcbf9c` (its `OODOS_PIN`), and oocc `a06ad0a` (oodos's
`OOCC_PIN`, which has code segments `CODE5` to `CODE14`). The sizes in section 7 are from `build/ide/BASIC.map`, built
here at that commit by `make ide`.

## 0. What EDIT has, checked

The owner's list was made against EDIT. Read in oodos's `oodos2/edit/menus.c` and `hw/future/edit.md`, EDIT on OODOS
2.7 has fewer of these items than FreeDOS Edit does, because the port left out what OODOS or our D-Flat lacks:

| Item | EDIT on OODOS 2.7 | Why not, where it hasn't |
|---|---|---|
| File: Close | has | |
| File: Delete | no | switched off in FreeDOS Edit 0.7d itself (`#if 0`) |
| File: Print, Printer setup | no | OODOS 2.x has no printer (section 2) |
| File: DOS Shell | no | D-Flat's `ShellDOS` calls DOS's `COMSPEC`; the port didn't adapt it |
| Edit: Clear, Paragraph | has | |
| Edit: Upcase block, Downcase block, Stats of block | no | FreeDOS added them in its own (GPL) copy of D-Flat |
| Utilities: Calendar, ASCII table | no | the same; the calendar also needs D-Flat's picture box, not built |
| Options: Display, Insert, Word wrap, Tabs, Save options | has | |
| Options: Log messages | no | D-Flat's `INCLUDE_LOGGING` is off |
| Window: the documents, Close all, More windows | has | |
| Help: Help for help, Extended help | has | |

So Basic 2.0 can match EDIT on OODOS item for item, and go past it where an item helps a BASIC programmer. Section 2
takes the whole list, EDIT's or not.

## 1. Several programs at once

**Recommended: EDIT's way.** Each program is a document window in the application window, maximized at first so it
looks as Basic 1.0 does. D-Flat's own multi-window code is already on in our port (`INCLUDE_MULTI_WINDOWS`,
`INCLUDE_MINIMIZE`, `INCLUDE_MAXIMIZE`, `INCLUDE_RESTORE` in `dflat.h` under `OODOS2`) and already linked into
`BASIC.APP` (`applicat.c`, in `CODE2`), so the Window menu, Close all and the More Windows dialog cost the IDE only its
menu and its own code.

### The windows

- **File, New** opens a new, untitled window, as EDIT's does. **File, Open** opens the file in a new window, except
  that an untitled window with nothing typed is used instead, and a file already open has its window brought to the
  front (the same whole path).
- **File, Close** (Ctrl+F4, the document's system menu key) closes the active window, asking first if it has changed.
  **Exit** asks for each changed window in turn; Cancel at any of them keeps Basic running.
- **`BASIC a.bas b.bas`** opens each, a window each, the last one active. Words are split on blanks, as EDIT splits
  its command line.
- **The Window menu** is D-Flat's: Close all, then the first nine windows by title (the active one checked), then More
  windows..., D-Flat's list of all of them. Alt+F6 moves to the next window, as in EDIT.
- **The title** of a window is its file's name; "Untitled" for a new one. Two files of one name from different
  folders show the same title; the Window menu and the status bar's message name the folder when a file is opened.

### What F5 runs, and what F8 refers to

- **F5 runs the active window's program**, checked and sorted first as today. Only one program runs at a time: Basic
  waits for OOBASIC, as it does now.
- **F8, Last error, belongs to each window.** Each window keeps the stop of its own last run (the line, the statement
  and the message). F8 in a window says that window's and lands on it; in a window never run it says "No run has
  stopped on a line", as now. Closing a window drops its stop. Why per window: the stop is a fact about one program's
  text, and a single "last error" for the IDE would send the cursor into a different program's lines that happen to
  share a number.
- **The status bar** after a run says the result, as now, while that window is active; switching windows shows the
  new window's line and column.

### `RUN.BAS`, the hook and the run's folder

- **The hook (`-I:`) doesn't change.** One block in the IDE's memory, zeroed before each run, as in Basic 1.0;
  OOBASIC is untouched.
- **One `RUN.BAS`** in the bundle, written for each run from whichever window runs. A window that has `RUN.BAS` itself
  open (taken back after a Pause) is unaffected: its text is in memory.
- **The run's folder: recommended, the program's own.** Today OOBASIC is given the IDE's current folder, which is
  wherever the Open and Save As dialogs last went. With one program that was nearly always the program's folder; with
  several from different folders it often won't be, and a program's `OPEN "DATA.TXT"` would look in the wrong place.
  So before a run the IDE moves to the folder of the window's file (an untitled program: the current folder, as now),
  and back afterwards.
- **`CHAIN` and `MERGE`** read the card, not the other windows: a program that chains to one open with unsaved
  changes gets the saved copy. The help says so (section 4). Recommended: no question before a run about other
  windows; a "Save all" is not proposed.

### Undo and the changed state, per window

- **Undo and Redo are already per window:** D-Flat keeps a log for each multi-line edit box (`undo.c`, `CODE5`;
  oodos's `hw/future/undo.md`, "Per document"). The sort on Save and Run and Renumber use `UndoSetText` on the window
  they change. Nothing new.
- **Changed** is D-Flat's `TextChanged`, per window, as now. **Recommended:** the status bar shows it as EDIT's does,
  a `*`, and also `Ins` or `Ovr` (Basic 1.0 shows neither; section 2, Insert).

### Limits

- **Memory, in the CPU's RAM (the OO-2 has about 15 MB free; OODOS's heap, banks 3 on), added for each window:** its
  text, at most 65,000 bytes (D-Flat's `MAXTEXTLEN`); its undo log, 0 until its first change, at most 65,529 bytes;
  D-Flat's line table, 2 bytes a line (16 KB at Basic's 8,000-line limit); the window itself, a few hundred bytes. At
  the worst, about 146 KB a window; for a typical program (10 KB of text, a few hundred steps of undo), about 20-30 KB.
  Ten windows at the worst are about 1.5 MB. While OOBASIC runs, its own 182 KB **in use** is beside them, as now.
- **Recommended: no limit of our own on the number of windows.** Memory is not what limits; D-Flat's Window menu shows
  nine and More windows shows the rest.
- **Code:** section 7.

## 2. EDIT's items, one by one

**Keep** means as EDIT has it, on D-Flat's code; **adapt** means changed for a BASIC programmer; **leave out** says why.

### File

| Item | Recommended | Why |
|---|---|---|
| Close | **keep** | needed once there are several windows (section 1) |
| Delete | **leave out** | EDIT itself has it switched off; deleting the file under an open window is a trap; the OODOS shell (below) and OOBASIC's `KILL` do it |
| Print, Printer setup | **leave out** | OODOS 2.x has no printer: the programmer's guide (chapter 7) says the serial card's printer port isn't a device, `freeze-2.0.md` lists the printer port as deferred, and OOBASIC's own `LPRINT`, `LLIST` and `LPT1:` give "Device unavailable" (the user's guide, chapter 5). Revisit when OODOS has a printer |
| DOS Shell | **adapt: "OODOS shell"** | below |

**The OODOS shell.** File, OODOS shell runs `SYSTEM:/System/SHELL.816` as Basic runs OOBASIC: the screen and the keys
given back (`dfp_close`), "Type EXIT to return to Basic" on the console, `PROC_RUN` with no arguments, then the
screen taken back (`dfp_open`) and repainted. The shell's `EXIT` already returns to the program that ran it (the
user's guide, chapter 3, EXIT), and Pause ends only the shell. Nothing is saved first: Basic stays loaded with every
window. On the way back, **a window whose file was changed on the card meanwhile** (its `fs_info` modified time differs
from when Basic read or wrote it) asks "NAME was changed outside Basic. Load it again?"; No keeps the window's text.
Without that check, a program edited in EDIT from the shell would be silently overwritten by Basic's next Save. A
Basic started inside that shell is a second Basic; both share the bundle's `RUN.BAS` and options file, and since the
first waits while the second runs, they never write at once.

### Edit

| Item | Recommended | Why |
|---|---|---|
| Clear | **leave out** | D-Flat's Clear empties a block but leaves its line breaks; the blank lines it leaves are dropped at the next Save. For BASIC it is Delete with extra steps, and two near-identical items confuse |
| Paragraph | **leave out** | it joins lines into a paragraph and breaks them at the window's width: every line after the first loses its number |
| Upcase block | **adapt: "Upcase"** | upper case outside strings, `REM`, `'` and `DATA`'s text, as OOBASIC itself lists a program; a plain upcase would change the program's strings. On the marked block, or the cursor's line with none. One undo step |
| Downcase block | **leave out** | OOBASIC lists keywords and names in upper case; lower case has no BASIC meaning, and a plain downcase would change strings |
| Stats of block | **adapt: "Statistics..."** | a message box: lines, bytes as saved (CR LF counted), the first and last line numbers, for the marked block or the whole program. The bytes help judge what fits OOBASIC's 60 KB program space |

Upcase and Statistics are the IDE's own C, written from what they do; FreeDOS Edit's (GPL) is not used, as no EDIT
code comes into oobasic (`basic-ide.md`, "What it builds on").

### Utilities

A new menu, **Utilities**, between Run and Options, as FreeDOS Edit places it.

| Item | Recommended | Why |
|---|---|---|
| ASCII table | **keep, adapted for `CHR$`** | below |
| Calendar | **leave out** | it needs D-Flat's picture box (`calendar.c`, `pictbox.c`, not built, with `INCLUDE_PICTUREBOX` off), and a calendar is no BASIC tool |

**The ASCII table** is a dialog of the 256 characters in a 16 by 16 grid, drawn in the console's font (code page 437,
the OO-2's), so each shows as `PRINT CHR$(n)` shows it. The arrow keys and the mouse choose one; a line below says
its code in decimal and in hex (`65  &H41  CHR$(65)`). **Enter inserts `CHR$(n)`** at the cursor and closes the
dialog; Esc closes it. The control characters (0-31) show their glyphs, and the help page says that `PRINT` acts on
some of them (7 the bell, 13 a new line) rather than showing them.

### Options

| Item | Recommended | Why |
|---|---|---|
| Display... | **keep** | D-Flat's dialog: Color, Mono, Reverse (the colour schemes EDIT's `-B` and `-I` choose). On the OO-2 its screen-lines part is taken out (`applicat.c`, as for a CGA), but that leaves CGA's "Snowy" box, which means nothing here; EDIT's dialog shows it too. Recommended: oodos's D-Flat takes "Snowy" out as well under `OODOS2`, a few bytes in `CODE2`, for both programs (an oodos change, question 4) |
| Insert (Ins) | **keep** | Basic 1.0 has no overtype: the edit box passes Ins up, and nothing in Basic takes it. The item and the key toggle it, the status bar says `Ins` or `Ovr` |
| Word wrap | **leave out; always off** | below |
| Tabs (2, 4, 6, 8) | **keep** | the Tab key's step (the edit box types blanks to the next stop, never a tab character). Default 4 |
| Save options | **keep** | section 3 |
| Log messages | **leave out** | D-Flat's message log is a tool for debugging D-Flat itself |

**Word wrap, a fault in Basic 1.0.** D-Flat turns word wrap on for every multi-line edit box it makes
(`editbox.c`, `CreateWindowMsg`), and Basic 1.0 never turns it off. So a BASIC line typed past the window's right edge
is broken at its last blank: the rest goes to a new line with no number, and the next Save or Run refuses it ("Line
number missing"). The 2.7 fix branch notes this as how the bar behaves. **Recommended:** each program window is made
with wrap off and there is no item for it: a BASIC line is never wrapped. With wrap off, D-Flat scrolls the text
sideways at the edge instead. The bar's note also says that while the *last* line of the text is typed D-Flat doesn't
know its width until Enter, so the text doesn't follow the cursor past the edge; with wrap off that is met more often,
and milestone 1 checks it, fixing it in oodos's D-Flat (MIT, `editbox.c`, `CODE3`) if it shows. Whether the one-line
wrap fix should go into 2.7 is question 3.

### Window

As section 1: Close all, the windows, More windows. **Keep.**

### Help

| Item | Recommended | Why |
|---|---|---|
| Help for help | **keep, as "Using help"** | the page exists (`HelpHelp`); only the menu item is missing |
| Extended help | **adapt: "The IDE"** | EDIT's opens a page about the editor's window; Basic's page about the IDE exists (`IDE`) |

Basic's Help menu becomes: Word at the cursor (F1), Contents, Index, Keys, Errors, Using help, The IDE, About.

### The menu bar, then

File (New, Open, Save, Save as, Close, OODOS shell, Exit), Edit (Undo, Redo, Cut, Copy, Paste, Delete, Upcase,
Statistics), Search (as now), Run (as now), Utilities (ASCII table), Options (Display, Insert, Tabs, Save options),
Window, Help. Eight titles, about 60 of the 80 columns.

## 3. Options, saved

**Recommended: Basic's own file, `OPTIONS.TXT` in its bundle, plain text, not shared with EDIT.**

- **Where:** beside `COMMAND.816` in the bundle Basic runs from (its current folder's `BASIC.APP`, else
  `SYSTEM:/System/Commands/BASIC.APP`), as EDIT keeps `Edit.cfg` in `EDIT.APP` and Basic already keeps `RUN.BAS`.
  The system volume is written by EDIT's Save options today (tested by EDIT's suite), so Basic can write there too.
- **Format:** one `NAME=value` a line, CR LF, for example:

  ```
  COLORS=COLOR
  INSERT=1
  TABS=4
  AUTONUMBERS=0
  STEP=10
  ```

  A name Basic doesn't know is ignored, and one missing takes its default, so a later Basic can add names and an
  older one still reads the file: the file only grows. A file that can't be read is the defaults.
- **What it holds:** the colour scheme, Insert, the tab step, and the IDE's own two, Auto numbers and Renumber's step
  (which Auto numbers uses). Not the open windows or their places: Basic starts with one window, or the files named.
- **Read** at the start; **written** by Options, Save options only, as EDIT does; never on its own.

Why not D-Flat's own `BASIC.cfg`: D-Flat's `SaveConfig` writes its `CONFIG` structure byte for byte behind a "Version
20" string. It can't hold the IDE's own options, and if the structure ever changes (a D-Flat class added makes its
colour table larger) an old file is read wrongly without a word. A text file costs about 1 KB of code and has neither
fault. The colours lose nothing: D-Flat's Display chooses one of three schemes, not single colours, so the scheme's
name is all there is to save.

Why not EDIT's `Edit.cfg`: the two are different programs. A change in Basic's Display would change EDIT, a file in
another program's bundle would be written, and EDIT's file holds nothing of Basic's own. If the owner wants one look
for both, Basic can take EDIT's colour scheme at its start when it has no `OPTIONS.TXT` of its own (question 4).

**One thing to know:** a new OODOS card puts a new `BASIC.APP` on the system volume, and saved options go with the old
one, as EDIT's do today.

## 4. Help

Every page in our own words, by `help.py`'s rules: each menu item has a page named by its ID, each dialog by its name;
no page empty; every link names a page; at most 50 links a page; lines at most 70 columns; the index and the chains
made by `help.py`.

**Pages to add** (about 25):

- **Menu items:** `ID_CLOSE`, `ID_DOS` (OODOS shell), `ID_UPCASE`, `ID_STATS`, `ID_ASCII`, `ID_DISPLAY`, `ID_INSERT`,
  `ID_TABS` and one for each tab step (`ID_TAB2`, `ID_TAB4`, `ID_TAB6`, `ID_TAB8`: `help.py` asks a page for every
  item's ID, a cascaded menu's too, and F1 on one should open something), `ID_SAVEOPTIONS`, `ID_CLOSEALL`, `ID_WINDOW` (the window list), `ID_MOREWINDOWS`,
  `ID_HELPHELP`, `ID_EXTHELP`. The IDE's own IDs are named past `ID_INPUTTEXT + 12`, clear of `ID_REDO` (`+ 64`) and
  `ID_WRAPAROUND`.
- **Dialogs:** `Display` and `Windows` (D-Flat's), and the ASCII table's (`AsciiDB`, ours).
- **Topics:** "Several programs" (the windows, which one F5 runs, F8 per window, the run's folder, `CHAIN` and
  `MERGE` reading the card), "Options" (what each does, where they are saved), "The ASCII table" (with the control
  characters `PRINT` acts on).
- **Changed:** the contents and the menus' page (the new items); Keys (Ins, Ctrl+F4, Alt+F6); the IDE's messages (the
  new ones: "NAME was changed outside Basic", "Type EXIT to return to Basic" and the rest); Running (the run's
  folder); `CHR$` and `ASC` link the ASCII table; `KILL` names the shell as the other way to delete.

**`help.py` changes:** its search for menu items takes only items with a quoted title, so it would miss the Window
menu's `ID_CLOSEALL` and `ID_WINDOW`, whose titles D-Flat fills in (`NULL` in the menu). The search takes `NULL`
titles too. `DFLAT_DIALOGS` gains `Display` and `Windows`.

Estimated: 12-15 KB of text, about 9-11 KB added to `BASIC.HLP` (today 103,983 bytes; the file compresses to about
0.7 of its text).

## 5. Milestones

Each a branch from oobasic's `main`, with its tests in `ob_ide`, and **each ending with an owner UAT candidate**:
a card with that branch's `BASIC.APP`, run first in the real Mac app (`docs/releases.md` in oocs, step 6: the pointer,
the keys after a mouse move, each key timed), then put on the assets site's candidates folder for the owner with a
short list of what to try, EDIT beside it as the yardstick. The next milestone starts once the owner has tried it; the
merge is on the owner's word, after that. The whole test (`make test-oo2`) once at each branch's end.

| | Branch | What | Tests (`ob_ide`) |
|---|---|---|---|
| 1 | `feat/ide-windows` | Several programs (section 1): New and Open in windows, Close, Exit asking per window, the command line's files, the Window menu, Alt+F6; F5 the active window, F8 per window, the run in the program's folder; the status bar's `*` and `Ins`/`Ovr`; word wrap off; Options, Insert; `renum.c` moved to `CODE6` (section 7); help for these | two programs open, each run, F8 in each landing on its own stop; Undo in one leaves the other; Close asks only for the changed one; Exit's questions, Cancel; a long line typed past the edge stays one numbered line; the run's folder (a program opening a file beside it, its folder not the current one); Ins and the status bar; the Window menu's list and More windows |
| 2 | `feat/ide-options` | Options: Display, Tabs, Save options, `OPTIONS.TXT`; the Help menu's Using help and The IDE; help | Display's three schemes by a cell's colours; Tabs 2 and 8 by the cursor's column; Save options, the file's bytes by `oofs`, Basic started again with them; an unknown name and a missing file |
| 3 | `feat/ide-shell` | File, OODOS shell; the changed-on-the-card check on return; help | the shell run, a command typed, `EXIT`, the IDE back with its windows; Pause in the shell; a file changed from the shell (by `COPY` over it): the question, Yes reloads, No keeps |
| 4 | `feat/ide-utilities` | Utilities, ASCII table; Edit, Upcase and Statistics; help | the table's grid and line, Enter inserting `CHR$(65)`; Upcase of a line with a string, a `REM` and `DATA` (only the code changed), one Undo; Statistics' numbers for a program and a block |
| 5 | `feat/basic-2.0` (oobasic), then oodos's pin branch | the version, "Basic 2.0" (title, About); oodos's `OOBASIC_PIN` moved, the user's guide's Basic section, the card for OODOS 2.8 | oodos's `oo2_basic` cases as they are |

Milestone 1 is the first usable build: the owner can open two programs and run each. That candidate is where the
gaps against EDIT are collected before 2 to 4 build on it. 2, 3 and 4 depend only on 1 and could go in another order.

## 6. Speed

Nothing here changes a run's time (the IDE gives up the screen in 3-17 ms and takes it back in about 700 ms, most of
it copying the console's font, `basic-ide.md` milestone 2; the owner found the run slow to start in 2.7, which is not
this note's subject). Switching windows repaints the client area once; the OODOS shell costs a run's give-and-take
plus the shell's start. Each is printed by the tests, not checked.

## 7. Code size and card space

### Free today

`BASIC.APP` at oobasic `94acad2`, from `BASIC.map` (bytes of each 64 KB bank, **in use** while Basic runs):

| Segment | In use | Free | What |
|---|---|---|---|
| `CODE` | 52,313 | 13,223 | Basic's own (`basic.c` 22,073, `renum.c` 7,885), the port, the file dialogs, start-up |
| `LIBCODE` | 32,244 | 33,292 | the C library |
| `CODE2` | 59,284 | 6,252 | D-Flat: windows, messages, the application window (multi-window code included), `config.c` |
| `CODE3` | 61,662 | 3,874 | D-Flat: the edit box, search, the clipboard |
| `CODE4` | 55,996 | 9,540 | D-Flat: menus, dialogs, the help box |
| `CODE5` | 12,184 | 53,352 | D-Flat's `undo.c` |
| data (`RODATA`, `DATA`, `BSS`) | 40,597 | 24,938 of 65,535 | Basic's own 10,462 (its menus most of it) |

`COMMAND.816` is 342,961 bytes on the card, `BASIC.HLP` 103,983. A `.816` holds each segment's own bytes and their
relocations, about 13% more than the code (here 38,968 bytes over 303,993): a new code segment costs the card its
code, not a 64 KB bank, and in memory only its own pages.

**Everything this note asks of D-Flat is linked already:** the Window menu, Close all and More windows
(`applicat.c`), the Display and Windows dialogs (`dialogs.c`), `config.c`. So `CODE2` to `CODE4` grow only by the
Display dialog's few bytes (`CODE2`, question 4), and by a few dozen in `editbox.c` (`CODE3`, of its 3,874 free) if
milestone 1 finds the last line's scroll needs fixing. Upcase, Statistics and the ASCII table are the IDE's, not
D-Flat's, partly to keep out of those banks.

### By milestone (estimates, from `basic.c`'s 16-17 bytes of code a line of C; **added**)

| | Code | In which segment | Data segment | Card (`COMMAND.816` + `BASIC.HLP`) |
|---|---|---|---|---|
| 1 Windows | about 3.5 KB (per-window state, Close, the Window menu, F8, the run's folder, Insert, the status bar) | `CODE`; `renum.c`'s 7,885 bytes move to **`CODE6`** | about 2.5 KB (the Window menu's 14 entries, Close, Insert) | about 7 KB + 3 KB |
| 2 Options | about 1.5 KB (`OPTIONS.TXT` read and written, Display, Tabs) | `CODE` | about 1.5 KB | about 3.5 KB + 2 KB |
| 3 Shell | about 1 KB (the run's code shared; the changed-file check) | `CODE` | about 0.3 KB | about 1.5 KB + 1.5 KB |
| 4 Utilities | about 3.5 KB (the table's window, Upcase, Statistics) | **`CODE6`**, in a file of its own | about 1 KB | about 5 KB + 3 KB |
| 5 Card | a few bytes | | | the system volume (below) |
| **All** | **about 9.5 KB** | | **about 5.3 KB** | **about 26 KB** |

After all four: **`CODE`** about 52,313 - 7,885 + 6,000 = 50.4 KB in use, about 15 KB free; **`CODE6`** about 11.4 KB
(`renum.c` and the utilities); the data segment about 45.9 KB of 65,535; `CODE2`-`CODE5` as today.

**Does oocc need another code bank? No.** oocc at oodos's pin already has `CODE5` to `CODE14`
(`feat/oodos-code5`, merged), and D-Flat already uses `CODE5`. Basic's `ide/Makefile` compiles `renum.c` (and
milestone 4's file) with `--code-name CODE6`, as D-Flat's Makefile places its files; calls between banks are what the
large model does already. Why move `renum.c` at milestone 1 rather than wait: without it, `CODE` would end with about
7 KB free, little for what comes after 2.8; with it, about 15 KB. `renum.c` is self-contained, called only through
`renum.h`, and has its own tests (Renumber against OOBASIC's `RENUM`, byte for byte), which say whether the move
changed anything.

**Card space:** at Basic 1.0's milestone 5 the system volume (`SYSTEM.OOF`, 2,048 blocks of 1 KB) had 979 blocks free
with `BASIC.APP` on it; `COMMAND.816` and `BASIC.HLP` have grown about 21 KB since (Undo and the search wrap). This
note adds about 26 KB more, about 27 blocks. Milestone 5 measures the card as it is then.

## 8. What is left out, in one place

Print and Printer setup (no printer in OODOS 2.x), Delete (a trap, and the shell does it), Clear (Delete does it for
BASIC), Paragraph and Word wrap (they break numbered lines), Downcase (no BASIC meaning), Calendar (needs the picture
box; not a BASIC tool), Log messages (D-Flat's debugging tool). Each could come back by the owner's word; none is
blocked except Print, which waits for OODOS.

## 9. Questions for the owner

1. **Several programs, EDIT's way:** New and Open each in a window, F5 runs the active window's program, and F8 is
   each window's own last stop? *Recommended: yes.*
2. **The run's folder:** a program runs in its own file's folder, not wherever the dialogs last went? *Recommended:
   yes; it matters once programs from several folders are open.*
3. **Word wrap:** always off in Basic, with no item, and Paragraph left out? And, as Basic 1.0 has the fault (a long
   line typed is broken into an unnumbered one), should the one-line fix go into 2.7's `fix/ide-hscrollbar` rather
   than wait for 2.8? *Recommended: always off; into 2.7 if 2.7 gets another candidate for the frame and bar anyway,
   with a test that a long line typed stays one line; otherwise 2.8's milestone 1.*
4. **Options:** Basic's own `OPTIONS.TXT` in its bundle, plain text, not shared with EDIT? And D-Flat's Display
   dialog without CGA's meaningless "Snowy" box, for EDIT and Basic both (a small oodos change before milestone 2)?
   *Recommended: yes to both. If one look for both programs is wanted, Basic takes EDIT's colour scheme only when it
   has no options of its own.*
5. **Print:** left out until OODOS has a printer? *Recommended: yes.*
6. **The OODOS shell** in File, with the check for files changed on the card on return? *Recommended: yes.*
7. **Utilities:** the ASCII table, Enter inserting `CHR$(n)`; no Calendar? *Recommended: yes.*
8. **Edit:** Upcase as OOBASIC lists (strings and remarks kept) and Statistics; Clear, Downcase and Delete file left
   out? *Recommended: yes.*
9. **Code:** `renum.c` and the utilities in `CODE6`, so `CODE` keeps about 15 KB free? *Recommended: yes; no oocc
   change.*
10. **Milestones:** five branches as section 5, a UAT candidate at the end of each, the next started after the owner
    has tried it, milestone 1 first? *Recommended: yes.*
11. **The version:** the title and About say "Basic 2.0" from milestone 5, for OODOS 2.8? *Recommended: yes.*

## 10. The owner's answers (2026-12-11)

The owner took every recommendation in section 9 ("go"):

1. Several programs, EDIT's way; F5 runs the active window's program; F8 is each window's own.
2. A program runs in its own file's folder.
3. Word wrap always off in Basic, with no item; Paragraph left out. The one-line fix goes into OODOS 2.7, with the
   Ins key's overtype, as 2.7 gets another candidate anyway.
4. Basic's own `OPTIONS.TXT`, not shared with EDIT; the Display dialog loses "Snowy" (a small oodos change).
5. Print left out until OODOS has a printer.
6. The OODOS shell in File, with the changed-file check on return.
7. The ASCII table inserting `CHR$(n)`; no Calendar.
8. Upcase as OOBASIC lists, and Statistics; Clear, Downcase and Delete left out.
9. `renum.c` and the utilities in `CODE6`.
10. Five milestones, each ending with a candidate the owner tries before the next starts; milestone 1 first, after
    OODOS 2.7 is released.
11. "Basic 2.0" from milestone 5, for OODOS 2.8.

Also for 2.8: OOBASIC's loading of a text program checks the last line first before `FNDLIN` searches from the
start (an OO-2 difference from Microsoft's source, the owner's third), and clears only the shown text page at start.

## 11. Milestone 1, as built (`feat/ide-windows`)

Section 1 as designed, with these choices made in the building, for the owner to judge at the candidate:

- **A window's place:** each new window fills Basic's window, as Basic 1.0's one did (not maximized: its maximize
  button is there, and a window moved or sized stays so). EDIT maximizes each; the two look the same until a window is
  moved.
- **Closing the last window** leaves a new untitled one, as 1.0's Close did, so Basic always has a program to type
  into. EDIT leaves an empty desktop.
- **Close, Close all and Exit** ask "The program has changed. Save NAME?" with Yes, No and Cancel (EDIT's Close asks
  Yes or No). Close all and Exit ask for every changed program first, in the order the windows were opened, and close
  nothing if Cancel is pressed at any; Yes whose save doesn't happen (Save as cancelled) counts as Cancel.
- **The Window menu** lists the windows in the order they were opened, not D-Flat's (which moves the active window to
  the end). Basic fills the menu itself (`prep_window`), finding the `ID_WINDOW` slots and More windows by their
  commands, and handles `ID_WINDOW`, Close all and More windows (D-Flat's `Windows` dialog, its own list) without
  `applicat.c`'s positions: no D-Flat change was needed, and items put above the slots later (Tile, Cascade, Compare)
  leave the choices right. More windows shows past nine windows.
- **The status bar** has EDIT's `*` for a changed program, two columns before Line. Insert shows nothing and overtype
  `OVER`, as 2.7 has it: an `INS` too would take four more columns from the message, and the longest of them
  ("Undefined line number 999 in 1055, 2 more") would no longer fit.
- **Open** says the file's whole path in the status bar ("Opened GW:/SUB/READ.BAS"), and "Open already: PATH" when
  it brings an open file's window to the front.
- **The run's folder:** the IDE moves to the folder of the window's file just before OOBASIC runs and back as soon as
  it ends; an untitled program runs in the current folder (where the dialogs last went). COM1 says "basic: in
  FOLDER" before "basic: run".

**Sizes** (`BASIC.map`, against main at `0426ba8`): `basic.c`'s code 33,959 bytes, **added** 6,867 (about twice
section 7's estimate: the Window menu, the close and exit questions and the command line took more than guessed);
`CODE` **in use** 56,271 of 65,536 (9,265 free), with `renum.c`'s 7,885 moved to `CODE6`; the data segment 43,690
in use (1,732 added), 21,845 free. On the card `COMMAND.816` is 359,604 bytes (9,206 added) and `BASIC.HLP` 108,109
(3,252 added). Each window open takes 223 bytes of Basic's own beside D-Flat's window, text and undo log (section 1,
Limits).

## 12. Milestone 2, as built (`feat/ide-options`)

Sections 2 (Options) and 3 as designed, with these choices made in the building, for the owner to judge at the
candidate:

- **Snowy:** oodos's D-Flat still has CGA's "Snowy" box (question 4's oodos change isn't made). Basic takes it out of
  the Display dialog itself, once at its start, as D-Flat does on a VGA: the controls after it moved up, the buttons a
  row higher. EDIT keeps it until the oodos change; once D-Flat leaves it out, Basic's few lines find nothing to do.
- **Tabs** is a cascaded item, as EDIT's: its title shows the step in use, `Tabs (4)`, and its four items are "Every
  2 columns" to "Every 8 columns", the one in use checked (EDIT's say "tab size 2" and check none).
- **`OPTIONS.TXT`:** the names and the values are read without case, blanks round them dropped; a value out of range
  (`TABS=5`, `INSERT=X`) is passed over like an unknown name, keeping the default or an earlier line's value; the
  scheme's values are D-Flat's words, `COLOR`, `MONO` and `REVERSE`; `STEP` is 1 to 65529, as Renumber takes it. The
  first 512 bytes are read (a line cut there is passed over); Save options writes all five names, about 55 bytes.
  If it can't be written, a message box says so.
- **Messages:** the status bar says "Options saved"; COM1 says "basic: options from PATH (N bytes)" at the start when
  there is a file, and "basic: options saved PATH (N bytes)".
- **The Help menu:** Using help (U) and The IDE (D), after Errors.
- **The help:** pages for each new item and the Display dialog, and a topic, "Options" (what each does, the file's
  form and where it is, the defaults), linked from the contents, the IDE's page and the menus' page.

**Sizes** (`BASIC.map`, against main at `2223aff`): `CODE` **in use** 59,921 of 65,536 (9,051 free before, 5,615
free now), **added** 3,436, about twice section 7's estimate again (the file's reading and writing, the Display
dialog's tidying and the Tabs menu); `LIBCODE` 159 added; the data segment 44,898 in use (1,208 added: the
menus' words and 512 bytes to read the file into), 20,637 free; `CODE2` to `CODE6` unchanged. On the card
`COMMAND.816` is 364,874 bytes (4,994 added) and `BASIC.HLP` 111,524 (3,415 added).

## 13. Milestone 3, as built (`feat/ide-shell`)

Section 2's OODOS shell as designed, with these choices made in the building, for the owner to judge at the
candidate:

- **The item:** File, OODOS shell, after Close and a separator, before Exit; its letter D, as EDIT's "DOS Shell". No
  key of its own, as EDIT's has none.
- **The run:** `SYSTEM:/System/SHELL.816` by `PROC_RUN` with an empty command line (so no script), in Basic's current
  folder (the one the Open and Save as dialogs went to last), after "Type EXIT to return to Basic." on the console.
  The screen is given and taken back by the same code as a run's (`away`, shared with F5). Nothing is saved.
- **Back:** the status bar says "Back from the OODOS shell", or "The shell ended with exit code N" (`EXIT N`), "The
  shell was ended by Break" (Pause at the prompt ends the shell alone), or "The OODOS shell couldn't be run".
- **The check:** each window's file is noted (`FS_INFO`: its entry's ID, modified time and length) when Basic opens or
  saves it; back from the shell, a file whose three aren't as noted is asked about, its window brought to the front,
  in the order the windows were opened: "NAME was changed outside Basic. Load it again? No keeps the text here."
  **Yes** loads it again as one step of Undo (Ctrl+Z gives back what the window had, unsaved changes too), the window
  then unchanged; **No** (or Esc) keeps the text and marks the window changed (`*`), since it now differs from the
  file, so Exit asks and Save writes it over the file. A file **deleted** in the shell is said in a message box, its
  text kept and marked changed. Either way the file is noted again, so it isn't asked about twice; then the window
  that was active before the shell is again. The ID and length are checked beside the time because `COPY` keeps the
  copied file's dates, and FAT's dates step by two seconds; a machine whose clock is lost writes dates of 0, and then
  only an ID or a length that changed is seen.
- **Help:** a page for the item (`ID_DOS`) and the question (`ChangedDB`), the item in the contents, the IDE's page
  and the menus' page, the four status messages, and `KILL` naming the shell's `DELETE`.

**Times** (ob_ide, on the emulated OO-2, the machine's milliseconds): the item chosen to the shell's prompt 220-300 ms;
`EXIT` typed to Basic's screen back 324-436 ms. Within that, Basic gives the screen up in 2-15 ms and takes it back,
repainted, in 180-304 ms (two windows: the more); the shell itself, from its start to `EXIT`, 216-1,053 ms with the
typing. Basic started again from the shell instead would take about 1,700 ms, and lose its windows.

**Memory:** `STATUS` in the shell says the same each of five times from one Basic (14,434 KB free, bank 0's pool 50,944
bytes free on the test card): the shell's memory is all given back.

**Sizes** (`BASIC.map`, against main at `cba9da4`): `CODE` **in use** 61,881 of 65,536 (5,615 free before, 3,655 free
now), **added** 1,960 (about twice section 7's estimate again: the check, its question and the reload as an Undo
step); the data segment 46,649 in use (1,751 added, most of it the question's dialog), 18,886 free; `LIBCODE` and
`CODE2` to `CODE6` unchanged. On the card `COMMAND.816` is 368,939 bytes (4,065 added) and `BASIC.HLP` 112,884 (1,373
added). Each window's note of its file adds 14 bytes.

## 14. Milestone 4, as built (`feat/ide-utilities`)

Section 2's Utilities menu, Upcase and Statistics as designed, in `ide/utils.c` (compiled into `CODE6`, beside
`renum.c`, section 7), with these choices made in the building, for the owner to judge at the candidate:

- **The menus:** Utilities, between Run and Options, has one item, ASCII table (letter A). Edit gains, after a
  separator, Upcase (letter A: U is Undo's) and Statistics (letter S). Calendar is left out, as decided.
- **The ASCII table:** a dialog of 22 rows by 56 columns, centred: column numbers 0-15 across the top, each row's first
  code down the left, the 256 characters in the console's font, the chosen one in reverse, and below the grid the
  chosen code as `65  &H41  CHR$(65)`. It has no buttons: its last line says "Enter or a double click puts CHR$(n) in;
  Esc closes". The arrows, Home and End (the row's first and last), PgUp and PgDn (the column's top and bottom), a
  printable key (that character) and a click choose; Enter or a double click puts `CHR$(n)` in at the cursor as one Undo step, the cursor
  after it; Esc puts nothing in; F1 gives its help page. It opens on the last character chosen (`A` the first time).
  The characters D-Flat's `wputs` takes for its own (0, its tab and form feed marks, its colour codes) are written one
  by one with `wputch`, so all 256 show. A program already at the editor's limit (`MAXTEXTLEN`) gets "No room in the program
  for it".
- **Upcase:** the marked lines (from the start of the first), or the cursor's line with none marked. A line is read as
  OOBASIC's CRUNCH reads it: a keyword followed by a letter, digit or "." is part of a name (except `FN` and `USR`), so
  only what LIST would show in capitals changes; strings, what follows `REM` or `'`, and `DATA`'s items (to a ":"
  outside quotes) are kept. The status bar says "N letters put in upper case" or "Nothing to put in upper case"; one
  Undo step, the cursor left where it was.
- **Statistics:** a message box: "The whole program" or "The lines marked", the lines, the bytes as saved (CR LF
  counted at each line's end, said in the box) and the first and last line numbers (by place, so an unsorted program
  says its first and last lines'; "none" without numbers). The whole program's trailing empty lines aren't counted,
  as Save doesn't write them; a block counts each line it touches, less its last when marked only to that line's
  start. COM1 says `basic: statistics N lines, B bytes, F to L`, for the tests.
- **Help:** pages for Upcase (`ID_UPCASE`), Statistics (`ID_STATS`), the item (`ID_ASCII`) and the dialog (`AsciiDB`,
  its keys and the characters PRINT acts on: 7, 9 to 13 and 28 to 31); the contents, the menus' page, the IDE's page
  and its messages name them; `CHR$` and `ASC` link to the table. `help.py` now reads more than one C file, so
  `utils.c`'s dialog is held to having its page.

**Times** (ob_ide, on the emulated OO-2, the machine's milliseconds): the item chosen to the table drawn 260-270 ms.
Upcase and Statistics are within a key's time. In the Mac app (One Off Emulator 1.3.1 at ooe-6502 `cb8fd0e`, a card
of oodos `6065e7c` with this branch), A in the Utilities menu to the table on the screen took 0.64-0.70 s, as a
screenshot first showed it; a key in the table, 0.68-0.85 s.

**Sizes** (`BASIC.map`, against the Makefile's oodos pin `f7ee2c5`, as section 13's): `CODE` **in use** 62,386 of
65,536 (**added** 505, the menus' glue; 3,150 free); **`CODE6`** 15,730 in use (**added** 7,845, about twice section
7's estimate, as before: the table's drawing and its keys and mouse, Upcase's reading of a line, Statistics; 49,806
free); the data segment 48,482 in use (1,833 added: the dialog, the menus, the messages), 17,053 free; `LIBCODE` and
`CODE2` to `CODE5` unchanged. On the card `COMMAND.816` is 380,251 bytes (11,312 added) and `BASIC.HLP` 115,261
(2,377 added). Built on oodos main (`6065e7c`), where D-Flat is larger, the same code adds the same: `CODE` 58,033 in
use, `CODE6` 15,730, the data segment 52,533; `COMMAND.816` 413,258 bytes, `BASIC.HLP` 129,206.

**Left out:** Calendar (decided), and a Downcase (EDIT has none for BASIC either; not asked).

## 15. Milestone D (Compare), as built (`feat/ide-compare`)

oodos's `hw/future/dflat-compare.md` (sections 1 and 2, milestone D): D-Flat's Tile, Cascade and Compare in Basic's
Window menu, Basic giving Compare its key, the line's number. It needed two things D-Flat's milestone B hadn't built,
added first in oodos (`feat/dflat-compare-key`, `dflat-compare.md` section 13): `CompareKeyed`, the program's key for
a line and the dialog's box for it, and `CompareWhere` with `CompareOwnStatus`, so Basic lays out the count itself. The
choices made in the building, for the owner to judge at the candidate:

- **The Window menu,** as EDIT's: Tile side by side (Shift+F4; again, stacked), Tile stacked, Cascade (A), a
  separator, Compare... (M), Next difference (Alt+Down), Previous difference (Alt+Up), Copy to the right
  (Alt+Shift+Right), Copy to the left (Alt+Shift+Left), End compare, a separator, then Close all and the windows as
  milestone 1 has them. `prep_window` finds Close all by its command (`WindowMenuSlots`) and lets D-Flat's
  `PrepArrangeItems` dim Tile and Cascade with one window and the compare's items outside a compare. **More windows'
  letter is now O** (`M~ore windows...`): M is Compare's, as in EDIT (where D-Flat's own "~More Windows..." is never
  reached by its letter, the first M taking it).
- **The key:** a line's number, the digits after any blanks (to 65529, as `RENUM` reads them), and the blanks after
  it its characters (`ut_linekey`, `utils.c`). The dialog's box is "Match lines by number", on at first and kept until
  Basic ends: on, lines are paired by number; off, matched by their text with the numbers left out, for a renumbered
  copy. A changed line next to one put in or taken out is one block marked changed on both sides, as D-Flat's
  differences are blocks between alike lines.
- **The status bar:** while the active window is one of the two compared, "Difference 2 of 5", "5 differences" or
  "No differences" takes the message's place before the `*`, Line and Col; a message, while there is one, comes first
  (until the next key). Compare's commands clear the message, so the count shows at once.
- **Copying** is D-Flat's: one step of Undo in the window that takes the lines; Basic adds nothing. On a Mac,
  Option+Shift+Left and Right reach the machine as Alt+Shift since ooe-6502 `c736636`.
- **Help:** a page for each of the nine items, the Compare dialog (`CompareDB`, now among `help.py`'s D-Flat dialogs)
  and a topic, "Comparing programs"; the menus' page, the IDE's, the keys and the messages name them. The menus' page
  links Compare's items through the topic, as D-Flat's help box holds 50 links a page.
- **The title** stays "Basic 1.0" (milestone 5 names the version).

**Sizes** (`BASIC.map`: this branch built on oodos `feat/dflat-compare-key` `6ea61ad`, against main `a68c4ad` built on
oodos main `fb7d0b9`; in use counted from each bank's start):

| Bank | **Added** | **In use** after | Free | What |
|---|---|---|---|---|
| `CODE` | 811 | 58,872 | 6,664 | the Window menu's glue: `prep_window`, the status bar's count, the compare commands' cases, the start |
| `CODE6` | 983 | 16,713 | 48,823 | `ut_linekey` and `ut_comparetext` (`utils.c`) |
| `CODE5` (D-Flat's) | 2,630 | 45,726 | 19,810 | oodos's pairing by key, the dialog's box, `CompareWhere` |
| data | 366 | 53,838 | 11,698 | the menu's items and help names |
| `LIBCODE`, `CODE2`-`CODE4` | 0 | | | |

On the card `COMMAND.816` is 422,499 bytes (5,664 added) and `BASIC.HLP` 134,430 (5,224 added). Basic's own code
grows by 1,794 bytes, 811 of them in `CODE`; `dflat-compare.md`'s section 4 guessed about 300 bytes of `CODE` for the
key and the items, with the pairing by key counted as Basic's: it is D-Flat's (2,630 bytes there).

**In the Mac app** (ooe-6502 `c736636` built, a card of oodos `feat/dflat-compare-key` with this branch's
`BASIC.APP`): two programs compared by number, Option+Down, Option+Shift+Right copying to the right, Ctrl+Z there,
Option+Shift+Left copying to the left, Ctrl+Z there, Option+Up, End compare, then three windows by Shift+F4 twice and
Cascade, each as in `ob_ide`. From the key to the picture settled: OK to the two compared 1.9 s; Next difference
0.6-1.0 s; a copy 1.1-1.6 s; Ctrl+Z 1.0-1.9 s; Shift+F4 0.9-1.4 s; Cascade 1.4 s (a measurement, not pinned).

**Left out:** linked scrolling without a compare, as decided; and the User's Guide's BASIC chapter, which still
describes Basic 1.0's one window (milestone 5 brings it to Basic 2.0, these menus with it).


## 16. Milestone 5, as built (`feat/basic-2.0`)

Section 5's last row, oobasic's part: the name, and the help brought to it. oodos's part (`OOBASIC_PIN` moved, the
User's Guide's chapter 7 rewritten for Basic 2.0) is its own branch after this one is merged.

- **The name:** `IDE_VERSION` (`basic.c`), the one place the IDE states its version, is "2.0": the title bar says
  "Basic 2.0" and About "Basic 2.0 for OODOS". Comments that tell of Basic 1.0's one window stay as history; `ob_ide`'s
  checks of the title and About say "Basic 2.0".
- **The help:** the pages for each item of milestones 1 to D were written with them, so the help already described
  2.0's windows, Window menu, Options, OODOS shell, Utilities, Upcase, Statistics and Undo. The IDE's page gains a
  paragraph naming Basic 2.0 and what it has that 1.0 hadn't; About's page names the version.

**Sizes** (`BASIC.map` at the Makefile's oodos pin `2669d16`, in use counted from each bank's start; nothing added
since milestone D but 177 bytes of help, as "2.0" is as long as "1.0"):

| Bank | **In use** | Free | What |
|---|---|---|---|
| `CODE` | 58,872 | 6,664 | Basic's own (`basic.c`), the port, the file dialogs, start-up |
| `LIBCODE` | 32,690 | 32,846 | the C library |
| `CODE2` | 59,899 | 5,637 | D-Flat: windows, messages, the application window |
| `CODE3` | 61,752 | 3,784 | D-Flat: the edit box, search, the clipboard |
| `CODE4` | 56,155 | 9,381 | D-Flat: menus, dialogs, the help box |
| `CODE5` | 45,726 | 19,810 | D-Flat: `undo.c`, Compare |
| `CODE6` | 16,713 | 48,823 | `renum.c`, `utils.c` |
| data (`RODATA`, `DATA`, `BSS`) | 53,838 | 11,698 | |

`BASIC.APP`'s files: `COMMAND.816` 422,499 bytes, `BASIC.HLP` 134,607, `DFLAT.TXT` 4,954, `LICENSE.TXT` 2,552; 564,612
in all. Built on oodos main (`5f23403`), `COMMAND.816` is the same size.

**Card space:** `make -C oodos2 card` at oodos main `5f23403` with this branch as `OOBASIC_SRC`, then `fsck.oofs` (oofs
at oodos's `OOFS_PIN`) on its `SYSTEM.OOF`: clean, **490 of 2,048 blocks free**, as with milestone D's Basic (oodos's
own pin, `3ea98ae`): the help's 177 bytes fit in blocks already taken. Basic 1.0's milestone 5 left 979 free;
`BASIC.APP` is 131,966 bytes larger than 1.0's 432,646 (about 129 blocks, D-Flat's own growth in `COMMAND.816` with it),
against section 7's estimate of about 27 blocks for Basic 2.0, as each milestone's code came in at about twice its
estimate and D-Flat gained Undo and Compare. The rest of the 489 blocks went to what else the card gained in 2.7 and
2.8.
