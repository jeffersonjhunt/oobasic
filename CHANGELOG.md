# Changelog

## Unreleased

- **The IDE on the terminal** (oobasic#18, with OODOS 2.12's terminal, oodos#94): Basic's editor draws on terminal 0
  through D-Flat's port instead of taking the display, so its screen is the terminal's size, 80 by 30 at least (106 by
  43 with Gohufont 6x11), and a font chosen in Options, Display lays it out again at the size that font gives: a
  program window that filled Basic's window fills it still. OOBASIC's own screen, while a program runs, stays 40 or
  80 columns. The IDE's lines on COM1 now come inside `ESC _` and `ESC \`, which the screen drops.
