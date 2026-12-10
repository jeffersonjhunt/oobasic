/* renum.h: the IDE's RENUM and the line-number references it changes (renum.c).
 *
 * Copyright (c) 2024–2026 Jefferson J. Hunt. Released under the MIT License.
 */
#ifndef RENUM_H
#define RENUM_H

#define RN_MAXLINE  65529UL             /* the highest line number */

/* renum()'s results. */
#define RN_OK       0
#define RN_STEP0    1                   /* the step is 0 */
#define RN_ONTOP    2                   /* the new numbers would come before lines that keep theirs */
#define RN_PAST     3                   /* the last new number would be past 65529 */
#define RN_NOMEM    4                   /* no room for the new text */

/* A reference to a line that isn't in the program: `ref` the number referred to, `line` the number of the line it
 * is in (as renumbered), `at` that line's place in the text, from 0. */
typedef void (*rn_undefined)(unsigned ref, unsigned line, unsigned at, void *ctx);

/* The number a line of text starts with, after any blanks: its value, and *end just past its digits (NULL: none).
 * Digits that would make it more than 65529 are not taken. */
unsigned long rn_number(const char *s, unsigned len, unsigned *end);

/* Each line-number reference in the statements of one line (`s`, `len` characters, from just past its own number),
 * as OOBASIC takes them when it reads the line in: `ref` called with where its digits start and end, and its value.
 * Returns how many there are. */
typedef void (*rn_ref)(unsigned from, unsigned to, unsigned value, void *ctx);
unsigned rn_refs(const char *s, unsigned len, rn_ref ref, void *ctx);

/* RENUM new, from, step over `text`: lines ended by '\n' (the last may not be), each starting with its number, in
 * number order, none twice. The lines from `from` on are numbered from `new` by `step`, and every reference to a
 * line changes to its new number; one to a line not there is left as it is and given to `undefined`. *out is the
 * new text (malloc'd) for RN_OK; nothing changes otherwise. */
int renum(const char *text, unsigned new_, unsigned from, unsigned step, char **out, rn_undefined undefined,
          void *ctx);

#endif
