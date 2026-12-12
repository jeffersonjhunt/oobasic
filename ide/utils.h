/* utils.h: the IDE's Utilities and the Edit menu's Upcase and Statistics (utils.c; docs/basic-ide-2.8.md, section 2).
 *
 * Copyright (c) 2024–2026 Jefferson J. Hunt. Released under the MIT License.
 */
#ifndef UTILS_H
#define UTILS_H

/* Utilities, ASCII table...: the dialog of the 256 characters over `parent`. The code chosen (0 to 255) when Enter or a
 * double click closes it, -1 for Esc. */
int ut_ascii(WINDOW parent);

/* `s` put in program window `w`'s text at the cursor (at its line's end, if the cursor is past it), as one step Undo
 * takes back: the column just after it, or -1 if the text would be too long. The caller puts the cursor there. */
int ut_insert(WINDOW w, const char *s);

/* Edit, Upcase: in window `w`, the marked text, or the cursor's line if none is marked, put in upper case as OOBASIC
 * lists a program: everything but strings, what follows REM or ', and DATA's items. One step Undo takes back, the
 * window painted again. The letters changed (0: nothing changed, and no step). */
unsigned ut_upcase(WINDOW w);

/* Edit, Statistics...: a message box of the lines, the bytes as saved and the first and last line numbers, of the
 * lines the marked text is on, or of the whole program if none is marked. */
void ut_stats(WINDOW w);

#endif
