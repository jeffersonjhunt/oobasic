# Changelog

## Unreleased

- **The emulator pin to ooe-6502 1d9bf6c8**: `tools/ooe-6502.pin` at ooe-6502 main 1d9bf6c8, which has kit
  oo2/0.18 (the video card's firmware 1.2 with SCOLS, the sound card's firmware 1.1, both cards' 32 MB, with BIOS
  0.18), which oodos's tests boot by default from its 2.19 (oodos#314). The tests' kits stay as they were.

- **The emulator pin to ooe-6502 997c2c14** (oobasic#59): `tools/ooe-6502.pin` at ooe-6502 main 997c2c14, which has
  kit oo2/0.17 (the north bridge's revision 7 multiply and divide unit, with BIOS 0.17); its test API is
  0.16.0, as before. The tests' kits stay as they were.

- **The OO-AP 0.7 card** (oobasic#57): `tools/ooe-6502.pin` at ooe-6502 33b4fa33, the emulator with the OO-AP 0.7
  card, and `OODOS_PIN` at oodos a5ed5943, OODOS on OO-AP 0.7, so OOBASIC's OO-AP tests run on the same card as
  OODOS and the compiler.

- **`OODOS_PIN` at oodos's rig without Docker** (oobasic#51): oodos e39b9b59, whose rig makes its CP/M images with
  the machine's cpmtools where `OODOS_CPMTOOLS=here`. The builder image sets it, and `tools/cpmtools-here.sh`, the
  stand-in for Docker, is gone. `build/run816` is made again when `tools/ooe-6502.pin` moves; `tools/check.sh`
  takes no `ONLY` or `OODOS_PIN` from its caller, and fetches a sibling again when its cached checkout is not at
  the pin. AGENTS.md: what gets the whole gate.

- **Single precision on the OO-AP** (oobasic#2, GW6, with OODOS 2.14's group $15, oodos#13): with the OO-2's optional
  math card fitted, OOBASIC takes it at start-up and the card does single precision's `+`, `-`, `*` and `/`, the
  functions' own steps among them, with the same answers as the CPU's, bit for bit (MBF, GW-BASIC's own steps). A
  zero, an overflow, an underflow or a division by 0 is still the CPU's, so the messages and `ON ERROR` are as before.
  A card that fails OODOS's check is refused, and the CPU does the arithmetic, as it does with no card. A card another
  program holds is said ("OO-AP in use") and left to it. OODOS gives the card back when OOBASIC ends.
- **The status bar keeps its words after a run at another font** (oobasic#38): after F5 at a font other than the
  console's, "Ended" (or the error that stopped the run) and the line and column showed for a moment, then the status
  bar was left with only F1=Help and the clock until the next key. Basic now paints them again whenever D-Flat makes
  the bar again.
- **The IDE on the terminal** (oobasic#18, with OODOS 2.12's terminal, oodos#94): Basic's editor draws on terminal 0
  through D-Flat's port instead of taking the display, so its screen is the terminal's size, 80 by 30 at least (106 by
  43 with Gohufont 6x11), and a font chosen in Options, Display lays it out again at the size that font gives: a
  program window that filled Basic's window fills it still. OOBASIC's own screen, while a program runs, stays 40 or
  80 columns. The IDE's lines on COM1 now come inside `ESC _` and `ESC \`, which the screen drops.
- **The IDE starts sooner: BASIC.HLP is read when help is first wanted** (oobasic#26, with OODOS 2.13's D-Flat,
  oodos#148): reading it took about half of the IDE's start; now the first F1 or Help menu page reads it. If it can't
  be read then, D-Flat's box says so ("No help: BASIC.HLP can't be read."), in place of the IDE's own line on the
  status bar.
- **No Caps Lock** (with oodos#183 and the USB card's firmware 1.2): OOBASIC keeps no Caps Lock of its own. It used
  to turn one on at start-up, so unshifted letters came as capitals and Shift gave lower case; now a letter is lower
  case, and a capital with Shift, as on any other keyboard. The Caps Lock key does nothing and its light stays as it
  was; Num Lock's is on as before. LIST still shows keywords in capitals. `KEY 15` to `KEY 20` drop a definition's
  Caps Lock (`&H40`) as they drop Num Lock's (`&H20`).
- **Basic finds its own bundle** (oobasic#35, with OODOS 2.15's program path, oodos#40): the IDE keeps its options,
  its help and `RUN.BAS` in the `BASIC.APP` it was run from, wherever the current folder is. It used to guess: the
  current folder's `BASIC.APP`, else the system's, so the system's Basic run by its path from a folder holding a copy
  used the copy's, and a copy run by its path from elsewhere used the system's. Its help is no longer the system's when
  the bundle's path is long. On an OODOS before 2.14 it guesses as before.
