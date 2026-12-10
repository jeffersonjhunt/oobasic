/* renum.c: the IDE's RENUM (docs/basic-ide.md, section 3), written from what RENUM does: the lines from a given line
 * on take new numbers, and every reference to a line in the program's statements takes its line's new number.
 *
 * What a reference is follows how OOBASIC reads a line in, so that the IDE's RENUM changes what OOBASIC's own would:
 *
 * - A line number follows the words GOTO, GOSUB, THEN, ELSE, RETURN, RESTORE, RESUME, RUN, ERL, LIST, LLIST, DELETE,
 *   EDIT, AUTO and RENUM, and goes on doing so after commas, "-", "=", "<>" and the like (ON X GOTO 10,20,30;
 *   LIST 10-20; IF ERL = 20), until another word, a name, a ":" or the line's end. GO TO and GO SUB with blanks
 *   between are GOTO and GOSUB as OOBASIC reads them (go_word): GO SUB10 and GO  TO10 are references to line 10,
 *   GO  SUB 10 (two blanks) and GO TO10 (one) are not.
 * - A word is one only if no letter, digit or "." follows it: GOTO20 is a name, not GOTO and 20. FN and USR are words
 *   whatever follows them.
 * - Nothing is a reference inside a string, after REM or ', or in DATA (to the next ":" outside a string).
 * - A line number's digits may have blanks between them (GOTO 1 0 is line 10), and a digit that would take it past
 *   65529 starts another number.
 * - The 0 of ON ERROR GOTO 0 (ERROR, then GOTO, then 0) is not a line.
 * - A reference to a line that isn't there is left as it is, and said.
 *
 * Copyright (c) 2024–2026 Jefferson J. Hunt. Released under the MIT License.
 */
#include <ctype.h>
#include <stdlib.h>
#include <string.h>

#include "renum.h"

/* The words a line number follows. */
static const char *const linewords[] = {
    "GOTO", "GOSUB", "THEN", "ELSE", "RETURN", "RESTORE", "RESUME", "RUN", "ERL", "LIST", "LLIST", "DELETE", "EDIT",
    "AUTO", "RENUM", NULL
};

static int upper(int c)
{
    return c >= 'a' && c <= 'z' ? c - 32 : c;
}

static int isletter(int c)
{
    return (c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z');
}

static int isdig(int c)
{
    return c >= '0' && c <= '9';
}

static int isnamechar(int c)
{
    return isletter(c) || isdig(c) || c == '.';
}

/* `s` (n characters) is `w`, without case. */
static int is_word(const char *s, unsigned n, const char *w)
{
    unsigned i;

    for (i = 0; i < n; i++)
        if (w[i] == '\0' || upper((unsigned char)s[i]) != w[i])
            return 0;
    return w[n] == '\0';
}

unsigned long rn_number(const char *s, unsigned len, unsigned *end)
{
    unsigned i = 0;
    unsigned long v = 0;

    while (i < len && (s[i] == ' ' || s[i] == '\t'))
        i++;
    if (i == len || !isdig(s[i])) {
        if (end)
            *end = 0;
        return 0;
    }
    while (i < len && isdig(s[i]) && v * 10 + (unsigned)(s[i] - '0') <= RN_MAXLINE)
        v = v * 10 + (unsigned)(s[i++] - '0');
    if (end)
        *end = i;
    return v;
}

/* GO TO or GO SUB at s[i], as OOBASIC reads them: 1 for GOTO, 2 for GOSUB, 0 for neither; *end past it. GO and one
 * blank; then one character passed over, whatever it is, and any blanks, tabs and line feeds after it; then TO is
 * GOTO, and UB is GOSUB (after a T that isn't TO's, too): GO SUB10, GO  TO10 (the second blank passed over) and
 * GO SUBX are words whatever follows. Else GO, one blank and TO is GOTO when no letter, digit or "." follows. */
static unsigned go_word(const char *s, unsigned i, unsigned len, unsigned *end)
{
    unsigned p;

    if (!(i + 3 < len && upper((unsigned char)s[i]) == 'G' && upper((unsigned char)s[i + 1]) == 'O' && s[i + 2] == ' '))
        return 0;
    for (p = i + 4; p < len && (s[p] == ' ' || s[p] == '\t' || s[p] == '\n'); p++)
        ;
    if (p < len && upper((unsigned char)s[p]) == 'T') {
        p++;
        if (p < len && upper((unsigned char)s[p]) == 'O') {
            *end = p + 1;
            return 1;
        }
    }
    if (p + 1 < len && upper((unsigned char)s[p]) == 'U' && upper((unsigned char)s[p + 1]) == 'B') {
        *end = p + 2;
        return 2;
    }
    if (i + 5 <= len && upper((unsigned char)s[i + 3]) == 'T' && upper((unsigned char)s[i + 4]) == 'O' &&
            !(i + 5 < len && isnamechar((unsigned char)s[i + 5]))) {
        *end = i + 5;
        return 1;
    }
    return 0;
}

/* How the scan stands, as to what a digit is: */
#define AFTER_OTHER 0                   /* a number */
#define AFTER_LINE  1                   /* a line number */
#define AFTER_NAME  2                   /* part of what is before it */

unsigned rn_refs(const char *s, unsigned len, rn_ref ref, void *ctx)
{
    unsigned i = 0, j, k, n = 0, state = AFTER_OTHER, err = 0;
    unsigned long v;
    int c;

    while (i < len) {
        c = (unsigned char)s[i];
        if (c == '"') {                 /* a string: to its closing quote */
            for (i++; i < len && s[i] != '"'; i++)
                ;
            if (i < len)
                i++;
            err = 0;
            continue;
        }
        if (c == ' ') {
            i++;
            continue;
        }
        if (c == '\'')
            break;
        if (c >= 0x80) {
            i++;
            continue;
        }
        if (c == ':') {
            state = AFTER_OTHER;
            err = 0;
            i++;
            continue;
        }
        if (isletter(c)) {
            j = go_word(s, i, len, &k);
            if (j != 0) {
                err = err == 1 && j == 1 ? 2 : 0;
                state = AFTER_LINE;
                i = k;
                continue;
            }
            for (j = i; j < len && isnamechar((unsigned char)s[j]); j++)
                ;
            if (j - i >= 2 && upper(c) == 'F' && upper((unsigned char)s[i + 1]) == 'N') {
                state = AFTER_OTHER;    /* FN, then its name */
                err = 0;
                i += 2;
                continue;
            }
            if (j - i >= 3 && upper(c) == 'U' && upper((unsigned char)s[i + 1]) == 'S' &&
                    upper((unsigned char)s[i + 2]) == 'R') {
                state = AFTER_OTHER;
                err = 0;
                i += 3;
                continue;
            }
            if (is_word(s + i, j - i, "REM"))
                break;
            if (is_word(s + i, j - i, "DATA")) {
                for (i = j; i < len && s[i] != ':'; i++)
                    if (s[i] == '"')
                        for (i++; i < len && s[i] != '"'; i++)
                            ;
                continue;               /* (the ':' next) */
            }
            state = AFTER_NAME;
            for (k = 0; linewords[k] != NULL; k++)
                if (is_word(s + i, j - i, linewords[k]))
                    state = AFTER_LINE;
            if (is_word(s + i, j - i, "GOTO"))
                err = err == 1 ? 2 : 0;
            else
                err = is_word(s + i, j - i, "ERROR") ? 1 : 0;
            i = j;
            continue;
        }
        if (isdig(c) || c == '.') {
            if (state == AFTER_LINE && c != '.') {
                /* a line number: digits, blanks between them, up to 65529 */
                v = 0;
                for (j = k = i; j < len && (isdig(s[j]) || s[j] == ' '); j++)
                    if (s[j] != ' ') {
                        if (v * 10 + (unsigned)(s[j] - '0') > RN_MAXLINE)
                            break;
                        v = v * 10 + (unsigned)(s[j] - '0');
                        k = j + 1;
                    }
                if (!(err == 2 && v == 0)) {
                    if (ref)
                        ref(i, k, (unsigned)v, ctx);
                    n++;
                }
                err = 0;
                i = k;
                continue;
            }
            if (state == AFTER_LINE || state == AFTER_NAME) {
                i++;                    /* LIST .; or a digit after a name */
                continue;
            }
            /* a number: digits, "." and blanks, an exponent (E or D not before a letter), a type */
            while (i < len && (isdig(s[i]) || s[i] == '.' || s[i] == ' '))
                i++;
            if (i < len && (upper((unsigned char)s[i]) == 'E' || upper((unsigned char)s[i]) == 'D') &&
                    !(i + 1 < len && isletter((unsigned char)s[i + 1]))) {
                i++;
                if (i < len && (s[i] == '+' || s[i] == '-'))
                    i++;
                while (i < len && isdig(s[i]))
                    i++;
            }
            if (i < len && (s[i] == '!' || s[i] == '#' || s[i] == '%'))
                i++;
            err = 0;
            continue;
        }
        if (c == '&') {                 /* &H and &O constants */
            i++;
            if (i < len && upper((unsigned char)s[i]) == 'H')
                for (i++; i < len && isxdigit((unsigned char)s[i]); i++)
                    ;
            else {
                if (i < len && upper((unsigned char)s[i]) == 'O')
                    i++;
                while (i < len && s[i] >= '0' && s[i] <= '7')
                    i++;
            }
            if (state == AFTER_NAME)
                state = AFTER_OTHER;
            err = 0;
            continue;
        }
        if (c == '?')                   /* PRINT */
            state = AFTER_OTHER;
        else if (state == AFTER_NAME)   /* anything else ends a name */
            state = AFTER_OTHER;
        err = 0;
        i++;
    }
    return n;
}

/* ---- RENUM ---- */

struct rline {
    const char *s;                      /* its text */
    unsigned len;                       /* and length, no '\n' */
    unsigned num, now;                  /* its number, and its number after */
    unsigned body;                      /* where its statements start (past its number) */
};

struct scan {                           /* rn_refs's context, for one line */
    const struct rline *ln, *line;
    unsigned n, at;
    char *o;                            /* where the line's text goes, or NULL to count */
    unsigned long size;                 /* the line's new length */
    unsigned done;                      /* how much of its body is out */
    rn_undefined undefined;
    void *ctx;
};

static unsigned digits(unsigned v, char *b)
{
    char t[6];
    unsigned n = 0, i;

    do {
        t[n++] = (char)('0' + v % 10);
        v /= 10;
    } while (v);
    for (i = 0; i < n; i++)
        b[i] = t[n - 1 - i];
    return n;
}

/* The line numbered `num`, or -1. */
static long find(const struct rline *ln, unsigned n, unsigned num)
{
    unsigned lo = 0, hi = n, m;

    while (lo < hi) {
        m = (lo + hi) / 2;
        if (ln[m].num == num)
            return (long)m;
        if (ln[m].num < num)
            lo = m + 1;
        else
            hi = m;
    }
    return -1;
}

static void each_ref(unsigned from, unsigned to, unsigned value, void *x)
{
    struct scan *sc = (struct scan *)x;
    const char *body = sc->line->s + sc->line->body;
    long t = find(sc->ln, sc->n, value);
    char b[6];
    unsigned k;

    if (t < 0) {
        if (sc->o == NULL && sc->undefined)
            sc->undefined(value, sc->line->now, sc->at, sc->ctx);
        return;
    }
    k = digits(sc->ln[t].now, b);
    if (sc->o != NULL) {
        memcpy(sc->o + sc->size, body + sc->done, from - sc->done);
        memcpy(sc->o + sc->size + (from - sc->done), b, k);
    }
    sc->size += (from - sc->done) + k;
    sc->done = to;
}

int renum(const char *text, unsigned new_, unsigned from, unsigned step, char **out, rn_undefined undefined,
          void *ctx)
{
    struct rline *ln;
    struct scan sc;
    const char *p, *e;
    unsigned n = 0, i, first, at_new, end;
    unsigned long v, total;
    char *o;
    int pass;

    *out = NULL;
    if (step == 0)
        return RN_STEP0;
    for (p = text; *p; n++) {
        e = strchr(p, '\n');
        if (e == NULL)
            break;
        p = e + 1;
    }
    if (*text)
        n++;
    ln = (struct rline *)malloc(sizeof(struct rline) * (n ? n : 1));
    if (ln == NULL)
        return RN_NOMEM;
    for (p = text, i = 0; i < n; i++) {
        e = strchr(p, '\n');
        if (e == NULL)
            e = p + strlen(p);
        ln[i].s = p;
        ln[i].len = (unsigned)(e - p);
        ln[i].num = ln[i].now = (unsigned)rn_number(p, ln[i].len, &end);
        ln[i].body = end;
        p = *e ? e + 1 : e;
    }

    /* The first line renumbered, and the first numbered `new` or more: not before it, as the new numbers would
     * run into the lines kept; and the last new number not past 65529. */
    for (first = 0; first < n && ln[first].num < from; first++)
        ;
    for (at_new = 0; at_new < n && ln[at_new].num < new_; at_new++)
        ;
    if (at_new < first) {
        free(ln);
        return RN_ONTOP;
    }
    for (v = new_, i = first; i < n; i++, v += step) {
        if (v > RN_MAXLINE) {
            free(ln);
            return RN_PAST;
        }
        ln[i].now = (unsigned)v;
    }

    /* Twice over the lines: the new text's size (and what is undefined, said), then the text. */
    sc.ln = ln;
    sc.n = n;
    sc.undefined = undefined;
    sc.ctx = ctx;
    o = NULL;
    total = 0;
    for (pass = 0; pass < 2; pass++) {
        unsigned long at = 0;

        for (i = 0; i < n; i++) {
            char b[6];
            unsigned k = digits(ln[i].now, b), lead = 0;

            while (lead < ln[i].len && (ln[i].s[lead] == ' ' || ln[i].s[lead] == '\t'))
                lead++;
            if (o != NULL) {
                memcpy(o + at, ln[i].s, lead);
                memcpy(o + at + lead, b, k);
            }
            at += lead + k;
            sc.line = &ln[i];
            sc.at = i;
            sc.o = o != NULL ? o + at : NULL;
            sc.size = 0;
            sc.done = 0;
            rn_refs(ln[i].s + ln[i].body, ln[i].len - ln[i].body, each_ref, &sc);
            if (o != NULL)
                memcpy(o + at + sc.size, ln[i].s + ln[i].body + sc.done, ln[i].len - ln[i].body - sc.done);
            at += sc.size + (ln[i].len - ln[i].body - sc.done);
            if (i + 1 < n) {
                if (o != NULL)
                    o[at] = '\n';
                at++;
            }
        }
        if (pass == 0) {
            total = at;
            o = total < 65000UL ? (char *)malloc((size_t)total + 1) : NULL;
            if (o == NULL) {
                free(ln);
                return RN_NOMEM;
            }
            sc.undefined = NULL;
        }
    }
    o[total] = '\0';
    free(ln);
    *out = o;
    return RN_OK;
}
