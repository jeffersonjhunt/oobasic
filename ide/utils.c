/* utils.c: the IDE's Utilities menu, the ASCII table, and the Edit menu's Upcase and Statistics (docs/basic-ide-2.8.md,
 * section 2), in a code bank of their own, CODE6 (section 7), called through utils.h.
 *
 * The ASCII table is a dialog of the 256 characters, 16 rows of 16, each drawn as the console's font draws it (code
 * page 437, the OO-2's), so a character shows as PRINT CHR$(n) shows it: the control characters too, though PRINT acts
 * on some of them instead. The arrows, Home, End, PgUp and PgDn, a key typed or the mouse choose one; the line under
 * the grid gives its code in decimal and in hex and as CHR$(n). Enter, or a double click, closes it and Basic puts
 * CHR$(n) in at the cursor; Esc closes it and puts nothing in. F1 opens its help page. It opens on the character
 * chosen last.
 *
 * Upcase puts the program in upper case as OOBASIC lists it, where its reading of a line (CRUNCH) would: a word or a
 * name, but not a string, nor what follows REM or ', nor DATA's items (to the next ":" outside a string). REM and DATA
 * are words only when no letter, digit or "." follows them (REMARK is a name, as OOBASIC reads it); FN and USR are
 * words whatever follows. The marked text, or the cursor's line with none; one step of Undo.
 *
 * Statistics counts the lines, the bytes they take as Save writes them (each line ended by CR LF, nothing after the
 * last), and gives the line numbers of the first and last numbered lines; of the lines the marked text is on, or of
 * the whole program. It says on COM1 "basic: statistics N lines, B bytes, F to L" ("none" for no numbered line).
 *
 * For Window, Compare, D-Flat's (oodos's compare.c), the key it pairs lines by, a line's number, and the count of
 * differences Basic shows on its status bar.
 *
 * Written from what they do; nothing of FreeDOS Edit's.
 *
 * Copyright (c) 2024–2026 Jefferson J. Hunt. Released under the MIT License.
 */
#include "dflat.h"
#include "os.h"
#include "utils.h"

/* ---- the ASCII table ---- */

#define GRID_X      5                   /* the client column of the first cell's left; a cell is 3 columns, */
#define GRID_Y      1                   /* its character in the middle; the first row of cells (the column numbers above) */
#define INFO_Y      18                  /* the line that names the character chosen */
#define CLIENT_W    54

DIALOGBOX( AsciiDB )
    DB_TITLE(        "ASCII table",          -1,-1, 22, 56)
    CONTROL(TEXT,    "Enter or a double click puts CHR$(n) in; Esc closes", 1, 19, 1, 52, 0)
ENDDB

static int chosen = 65;                 /* "A", at first */
static char line[CLIENT_W + 1];

/* A character D-Flat's wputs would take for something else (the end, its tab and form feed marks, its colour codes):
 * written by wputch alone. */
static BOOL special(int c)
{
    return c == 0 || c == 137 || c == 140 || c == CHANGECOLOR || c == RESETCOLOR;
}

/* The client's (x, y) as wputch and wputs take them, from the window's corner (its border's width and its title's
 * height, found as the grid is painted, before any key or click). */
static int ox, oy;
#define CX(wnd, x)  ((x) + ox)
#define CY(wnd, y)  ((y) + oy)

/* Code n's cell, its character between two blanks, in the chosen colours (`rev`) or the dialog's. */
static void cell(WINDOW wnd, int n, BOOL rev)
{
    int x = CX(wnd, GRID_X + 3 * (n & 15)), y = CY(wnd, GRID_Y + (n >> 4));

    if (rev)
        SetReverseColor(wnd);
    else
        SetStandardColor(wnd);
    wputch(wnd, ' ', x, y);
    wputch(wnd, n, x + 1, y);
    wputch(wnd, ' ', x + 2, y);
}

/* The line under the grid: the code chosen in decimal, in hex, and as CHR$(n). */
static void info(WINDOW wnd)
{
    memset(line, ' ', CLIENT_W);
    line[CLIENT_W] = '\0';
    line[sprintf(line + 1, "%d  &H%02X  CHR$(%d)", chosen, chosen, chosen) + 1] = ' ';
    SetStandardColor(wnd);
    ClipString++;
    wputs(wnd, line, CX(wnd, 0), CY(wnd, INFO_Y));
    --ClipString;
}

/* The grid whole: the column numbers, then each row, its first code at its left; then the line under it. */
static void paint_grid(WINDOW wnd)
{
    int r, c, n;

    ox = GetClientLeft(wnd) - GetLeft(wnd);
    oy = GetClientTop(wnd) - GetTop(wnd);
    SetStandardColor(wnd);
    ClipString++;
    memset(line, ' ', CLIENT_W);
    line[CLIENT_W] = '\0';
    for (c = 0; c < 16; c++) {
        if (c >= 10)
            line[GRID_X + 3 * c] = '1';
        line[GRID_X + 3 * c + 1] = (char)('0' + c % 10);
    }
    wputs(wnd, line, CX(wnd, 0), CY(wnd, 0));
    for (r = 0; r < 16; r++) {
        memset(line, ' ', CLIENT_W);
        sprintf(line + 1, "%3d", r * 16);
        line[4] = ' ';
        for (c = 0; c < 16; c++) {
            n = r * 16 + c;
            line[GRID_X + 3 * c + 1] = special(n) ? ' ' : (char)n;
        }
        wputs(wnd, line, CX(wnd, 0), CY(wnd, GRID_Y + r));
        for (c = 0; c < 16; c++)
            if (special(r * 16 + c))
                wputch(wnd, r * 16 + c, CX(wnd, GRID_X + 3 * c + 1), CY(wnd, GRID_Y + r));
    }
    --ClipString;
    cell(wnd, chosen, TRUE);
    info(wnd);
}

static void choose(WINDOW wnd, int n)
{
    if (n == chosen || n < 0 || n > 255)
        return;
    cell(wnd, chosen, FALSE);
    chosen = n;
    cell(wnd, chosen, TRUE);
    info(wnd);
}

/* The code of the cell at the screen's (x, y), or -1 if none is there. */
static int hit(WINDOW wnd, int x, int y)
{
    x -= GetClientLeft(wnd) + GRID_X;
    y -= GetClientTop(wnd) + GRID_Y;
    if (x < 0 || x >= 48 || y < 0 || y >= 16)
        return -1;
    return y * 16 + x / 3;
}

static int AsciiProc(WINDOW wnd, MESSAGE msg, PARAM p1, PARAM p2)
{
    int rtn, n = chosen, k = (int)p1;

    switch (msg) {
    case PAINT:
        rtn = DefaultWndProc(wnd, msg, p1, p2);
        paint_grid(wnd);
        return rtn;
    case KEYBOARD:
        if ((int)p2 & (ALTKEY | CTRLKEY))
            break;
        if (k == FWD)
            n = chosen < 255 ? chosen + 1 : chosen;
        else if (k == BS)
            n = chosen > 0 ? chosen - 1 : chosen;
        else if (k == UP)
            n = chosen >= 16 ? chosen - 16 : chosen;
        else if (k == DN)
            n = chosen < 240 ? chosen + 16 : chosen;
        else if (k == HOME)
            n = chosen & 0xF0;
        else if (k == END)
            n = chosen | 15;
        else if (k == PGUP)
            n = chosen & 15;
        else if (k == PGDN)
            n = chosen | 0xF0;
        else if (k >= ' ' && k < 127)   /* a character typed: its own code */
            n = k;
        else if (k == '\r') {
            SendMessage(wnd, COMMAND, ID_OK, 0);
            return TRUE;
        } else if (k == F1) {
            DisplayHelp(wnd, "AsciiDB");
            return TRUE;
        } else
            break;
        choose(wnd, n);
        return TRUE;
    case LEFT_BUTTON:
    case DOUBLE_CLICK:
        if ((n = hit(wnd, (int)p1, (int)p2)) < 0)
            break;
        choose(wnd, n);
        if (msg == DOUBLE_CLICK)
            SendMessage(wnd, COMMAND, ID_OK, 0);
        return TRUE;
    default:
        break;
    }
    return DefaultWndProc(wnd, msg, p1, p2);
}

int ut_ascii(WINDOW parent)
{
    return DialogBox(parent, &AsciiDB, TRUE, AsciiProc) ? chosen : -1;
}

int ut_insert(WINDOW w, const char *s)
{
    const char *t = (const char *)GetText(w), *ln;
    unsigned len = (unsigned)strlen(s), tlen, at, n = 0;
    char *nt;

    if (t == NULL)
        t = "";
    tlen = (unsigned)strlen(t);
    if (tlen + len > MAXTEXTLEN)
        return -1;
    ln = w->wlines > 0 && w->CurrLine < w->wlines ? (const char *)TextLine(w, w->CurrLine) : t + tlen;
    while (ln[n] && ln[n] != '\n' && n < (unsigned)w->CurrCol)
        n++;
    at = (unsigned)(ln - t) + n;
    nt = DFmalloc(tlen + len + 1);
    memcpy(nt, t, at);
    memcpy(nt + at, s, len);
    strcpy(nt + at + len, t + at);
    UndoSetText(w, nt);
    free(nt);
    return (int)(n + len);
}

/* ---- Upcase ---- */

static BOOL letter(int c)
{
    return (c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z');
}

static BOOL namechar(int c)
{
    return letter(c) || (c >= '0' && c <= '9') || c == '.';
}

/* `s` (n characters) is the word `w` (upper case), without case. */
static BOOL is(const char *s, unsigned n, const char *w)
{
    return strlen(w) == n && strnicmp(s, w, n) == 0;
}

/* The line from t[i] (to its '\n' or the end) read as OOBASIC reads it, and the letters of its words and names in
 * t[a] to t[b - 1] put in upper case: how many changed. */
static unsigned upcase_line(char *t, unsigned i, unsigned a, unsigned b)
{
    unsigned j, k, changed = 0;
    BOOL code;

    while (t[i] && t[i] != '\n') {
        if (t[i] == '"') {              /* a string, to its closing quote */
            for (i++; t[i] && t[i] != '\n' && t[i] != '"'; i++)
                ;
            if (t[i] == '"')
                i++;
            continue;
        }
        if (t[i] == '\'')
            break;
        if (!letter((unsigned char)t[i])) {
            i++;
            continue;
        }
        for (j = i; namechar((unsigned char)t[j]); j++)
            ;
        if (j - i >= 2 && strnicmp(t + i, "FN", 2) == 0)
            j = i + 2;                  /* FN and USR: words, whatever follows */
        else if (j - i >= 3 && strnicmp(t + i, "USR", 3) == 0)
            j = i + 3;
        for (k = i; k < j; k++)
            if (k >= a && k < b && t[k] >= 'a' && t[k] <= 'z') {
                t[k] = (char)(t[k] - 32);
                changed++;
            }
        code = !is(t + i, j - i, "REM");
        if (code && is(t + i, j - i, "DATA")) {
            for (i = j; t[i] && t[i] != '\n' && t[i] != ':'; i++)
                if (t[i] == '"') {      /* DATA's items: as typed, to a ":" outside a string */
                    for (i++; t[i] && t[i] != '\n' && t[i] != '"'; i++)
                        ;
                    if (t[i] != '"')
                        break;
                }
            continue;
        }
        if (!code)
            break;
        i = j;
    }
    return changed;
}

unsigned ut_upcase(WINDOW w)
{
    const char *t = (const char *)GetText(w), *p, *q;
    unsigned a, b, i, changed = 0;
    char *nt;

    if (t == NULL || !*t)
        return 0;
    if (TextBlockMarked(w)) {
        p = (const char *)TextBlockBegin(w);
        q = (const char *)TextBlockEnd(w);
        if (p > q) {
            const char *s = p;
            p = q;
            q = s;
        }
    } else {
        p = w->CurrLine < w->wlines ? (const char *)TextLine(w, w->CurrLine) : t + strlen(t);
        for (q = p; *q && *q != '\n'; q++)
            ;
    }
    a = (unsigned)(p - t);
    b = (unsigned)(q - t);
    nt = DFmalloc(strlen(t) + 1);
    strcpy(nt, t);
    for (i = a; i > 0 && nt[i - 1] != '\n'; i--)    /* from the start of the first line marked */
        ;
    while (i < b) {
        changed += upcase_line(nt, i, a, b);
        while (nt[i] && nt[i] != '\n')
            i++;
        if (!nt[i])
            break;
        i++;
    }
    if (changed) {
        UndoSetText(w, nt);
        SendMessage(w, PAINT, 0, 0);
    }
    free(nt);
    return changed;
}

/* ---- Statistics ---- */

static char stats_msg[200], said[48];

void ut_stats(WINDOW w)
{
    const char *t = (const char *)GetText(w), *p, *e, *end;
    unsigned long bytes = 0, v;
    unsigned lines = 0, first = 0, last = 0, from, to, k;
    BOOL numbered = FALSE, block = TextBlockMarked(w);

    if (t == NULL)
        t = "";
    end = t + strlen(t);
    while (end > t && end[-1] == '\n')  /* the breaks after the last line: nothing, as Save writes it */
        end--;
    if (block) {
        from = (unsigned)w->BlkBegLine;
        to = (unsigned)w->BlkEndLine;
        if (from > to || (from == to && w->BlkBegCol > w->BlkEndCol)) {
            k = from;
            from = to;
            to = k;
            k = (unsigned)w->BlkBegCol;
        } else
            k = (unsigned)w->BlkEndCol;
        if (k == 0 && to > from)        /* marked to the start of a line: that line isn't */
            to--;
    } else {
        from = 0;
        to = 0xFFFFu;
    }
    for (p = t, k = 0; p < end && k <= to; k++) {
        for (e = p; e < end && *e != '\n'; e++)
            ;
        if (k >= from) {
            lines++;
            bytes += (unsigned long)(e - p) + 2;
            for (; p < e && (*p == ' ' || *p == '\t'); p++)
                ;
            if (p < e && *p >= '0' && *p <= '9') {
                for (v = 0; p < e && *p >= '0' && *p <= '9' && v <= 65529UL; p++)
                    v = v * 10 + (unsigned)(*p - '0');
                if (v <= 65529UL) {
                    if (!numbered)
                        first = (unsigned)v;
                    last = (unsigned)v;
                    numbered = TRUE;
                }
            }
        }
        p = e + 1;
    }
    k = (unsigned)sprintf(stats_msg, "%s\n\n Lines:           %u\n Bytes as saved:  %lu\n Line numbers:    ",
                          block ? "The lines marked" : "The whole program", lines, bytes);
    if (numbered)
        sprintf(stats_msg + k, "%u to %u", first, last);
    else
        strcpy(stats_msg + k, "none");
    strcat(stats_msg, "\n\nBytes as saved count CR LF at each line's end.");
    dfp_say("basic: statistics ");
    sprintf(said, "%u lines, %lu bytes, ", lines, bytes);
    dfp_say(said);
    if (numbered)
        sprintf(said, "%u to %u\r\n", first, last);
    else
        strcpy(said, "none\r\n");
    dfp_say(said);
    MessageBox("Statistics", stats_msg);
}

/* ---- Window, Compare: the key and the count ---- */

unsigned ut_linekey(const char *line, unsigned *skip)
{
    unsigned i = 0, n = 0, d = 0;

    while (line[i] == ' ' || line[i] == '\t')
        i++;
    while (line[i] >= '0' && line[i] <= '9' && n * 10UL + (unsigned)(line[i] - '0') <= 65529UL) {
        n = n * 10 + (unsigned)(line[i++] - '0');
        d++;
    }
    if (!d)
        return CK_NONE;
    while (line[i] == ' ' || line[i] == '\t')
        i++;
    *skip = i;
    return n;
}

static char *put_num(char *s, unsigned n)
{
    char d[6];
    int i = 0;

    do {
        d[i++] = (char)('0' + n % 10);
        n /= 10;
    } while (n);
    while (i)
        *s++ = d[--i];
    *s = '\0';
    return s;
}

void ut_comparetext(WINDOW w, char *s)
{
    unsigned count;
    int d = CompareWhere(w, &count);

    *s = '\0';
    if (d == -2)
        return;
    if (count == 0)
        strcpy(s, "No differences");
    else if (d >= 0) {
        strcpy(s, "Difference ");
        s = put_num(s + 11, (unsigned)d + 1);
        strcpy(s, " of ");
        put_num(s + 4, count);
    } else {
        s = put_num(s, count);
        strcpy(s, count == 1 ? " difference" : " differences");
    }
}
