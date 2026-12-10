/* basic.c: BASIC.APP, the OOBASIC IDE (docs/basic-ide.md). One program in D-Flat's edit box; File New, Open, Save and
 * Save As; Run (F5) writes the program to RUN.BAS in the bundle, gives the screen and the keyboard back, runs
 * OOBASIC on it with -I: (the hook, section 2) and, back, lands the cursor on the line and statement where the run
 * stopped, the message in the status bar. Last error (F8) says it again and lands again.
 *
 * On Save and on Run the lines are checked: each starts with a line number from 0 to 65529, is at most 255
 * characters long, and no number is there twice. The first fault refuses, its message in the status bar and the
 * cursor on its line. Then the lines are put in number order, and blank lines and lines that are only a number are
 * left out, as BASIC would hold the program.
 *
 * Files are plain text, each line ended by CR LF, at most D-Flat's 65,000 bytes; OOBASIC's tokenized and protected
 * forms are refused. It is started as BASIC [path].
 *
 * It says on COM1 (the console is COM1's alone while a program holds the display), for the tests and for anyone
 * watching: "basic: at text=N" once its screen is up (N its text surface), "basic: opened PATH (N bytes)" and
 * "basic: saved PATH (N bytes)", "basic: run" before a run and "basic: ran code C how H end E err N line L stmt S"
 * after it (how, PROC_RUN's, end the block's, "end none" for no block), "basic: screen given up in A ms, back in B
 * ms, OOBASIC C ms" (tm_ms's), and "basic: done" as it ends.
 *
 * Its file handling starts from oodos's DFEDIT (oodos2/dflat/demo/dfedit.c, MIT), whose own followed MemoPad's.
 *
 * Copyright (c) 2026 Jefferson J. Hunt (MIT). D-Flat itself is Al Stevens's, public domain, with its OO-2 port from
 * oodos (MIT): DFLAT.TXT in the bundle.
 */
#include "dflat.h"
#include "os.h"

char DFlatApplication[] = "BASIC";

#define TITLE       "OOBASIC IDE"
#define OOBASIC     "SYSTEM:/System/Commands/OOBASIC.816"
#define BUNDLE      "BASIC.APP"
#define SYS_BUNDLE  "SYSTEM:/System/Commands/BASIC.APP"
#define MAXLINENO   65529UL
#define MAXLINELEN  255
#define MAXLINES    8000                /* entries of 8 bytes in one C object (BASIC holds far fewer) */

/* The hook's block (docs/basic-ide.md, section 2). */
#define B_HOW       3                   /* how it ended: */
#define END_END     0
#define END_ERROR   1
#define END_BREAK   2
#define END_STOP    3
#define END_NOLOAD  4
#define B_ERR       4
#define B_LINE      5
#define B_STMT      7
#define B_MSG       9
#define B_MSGLEN    41

/* Ours, past D-Flat's commands (commands.h). */
#define ID_RUN      (ID_INPUTTEXT + 1)
#define ID_LASTERR  (ID_INPUTTEXT + 2)

#define CTRL(c)     ((c) - '@')

/* The OO-2's port (oo2screen.c): the sprites brought up to date. */
void dfp_sync(void);

static char Untitled[] = "Untitled";
static char file[MAXPATH + 1];          /* the program's whole path, "" untitled */
static char chosen[256];                /* the dialogs' name */
static char bundle[MAXPATH + 1];        /* the bundle's whole path, where RUN.BAS goes */
static char runpath[MAXPATH + 16];
static char args[PROC_ARGMAX + 1];
static char status[80];                 /* the status bar's text */
static unsigned char blk[64];           /* the hook's block, OOBASIC's to fill */
static WINDOW app, editor;

/* The last run's stop, for F8: a line ($FFFF none) and its statement, and its message. */
static unsigned last_line = 0xFFFFu, last_stmt;
static char last_msg[80];

static int AppProc(WINDOW, MESSAGE, PARAM, PARAM);

DEFMENU(BasicMenu)
    POPDOWN( "~File", NULL, "New, open and save programs" )
        SELECTION( "~New",        ID_NEW,     CTRL('N'), 0 )
        SELECTION( "~Open...",    ID_OPEN,    CTRL('O'), 0 )
        SELECTION( "~Save",       ID_SAVE,    CTRL('S'), 0 )
        SELECTION( "Save ~as...", ID_SAVEAS,  0,         0 )
        SEPARATOR
        SELECTION( "E~xit",       ID_EXIT,    ALT_X,     0 )
    ENDPOPDOWN
    POPDOWN( "~Run", NULL, "Run the program and find its errors" )
        SELECTION( "~Run",        ID_RUN,     F5,        0 )
        SELECTION( "~Last error", ID_LASTERR, F8,        0 )
    ENDPOPDOWN
ENDMENU

/* ---- small things ---- */

static void addnum(char *s, unsigned long n)
{
    char b[12];
    int i = 11;

    b[i] = 0;
    do {
        b[--i] = (char)('0' + (unsigned)(n % 10u));
        n /= 10u;
    } while (n && i);
    strcat(s, b + i);
}

static void saynum(unsigned long n)
{
    char b[12];

    *b = 0;
    addnum(b, n);
    dfp_say(b);
}

static void sayfile(const char *what, const char *path, unsigned long n)
{
    dfp_say(what);
    dfp_say(path);
    dfp_say(" (");
    saynum(n);
    dfp_say(" bytes)\r\n");
}

static void say_status(const char *s)
{
    strncpy(status, s, sizeof status - 1);
    status[sizeof status - 1] = '\0';
    SendMessage(app, ADDSTATUS, (PARAM)status, 0);
}

static const char *name_of(const char *p)
{
    const char *s = strrchr(p, '/');
    if (s == NULL)
        s = strchr(p, ':');
    return s ? s + 1 : p;
}

static void entitle(void)
{
    AddTitle(editor, *file ? (char *)name_of(file) : Untitled);
    SendMessage(editor, BORDER, 0, 0);
}

/* A path made whole: the current folder and `name`. */
static void whole_path(char *out, const char *name)
{
    unsigned n;

    if (strchr(name, ':') != NULL) {
        strncpy(out, name, MAXPATH);
        out[MAXPATH] = '\0';
        return;
    }
    if (getcwd(out, MAXPATH) == NULL)
        *out = '\0';
    n = strlen(out);
    if (n && out[n - 1] != '/')
        strcat(out, "/");
    if (*name == '/' && strchr(out, ':') != NULL)
        strchr(out, ':')[1] = '\0';     /* "/x" from the volume's root */
    strncat(out, name, MAXPATH - strlen(out));
}

/* ---- the cursor ---- */

/* The cursor to line `line` (from 0) and column `col` of the text, shown, the line in view. */
static void land(int line, int col)
{
    WINDOW wnd = editor;
    int h = ClientHeight(wnd), w = ClientWidth(wnd);

    if (line >= wnd->wlines)
        line = wnd->wlines ? wnd->wlines - 1 : 0;
    if (line < 0)
        line = 0;
    ClearTextBlock(wnd);
    wnd->CurrLine = line;
    wnd->CurrCol = col;
    if (line < wnd->wtop || line >= wnd->wtop + h)
        wnd->wtop = line > h / 2 ? line - h / 2 : 0;
    if (col < wnd->wleft || col >= wnd->wleft + w)
        wnd->wleft = col >= w ? col - w / 2 : 0;
    wnd->WndRow = wnd->CurrLine - wnd->wtop;
    SendMessage(wnd, SETFOCUS, TRUE, 0);
    SendMessage(wnd, PAINT, 0, 0);
    SendMessage(wnd, KEYBOARD_CURSOR, WndCol, wnd->WndRow);
}

/* ---- the lines ---- */

struct line {
    unsigned num;                       /* its BASIC line number */
    unsigned off, len;                  /* where it is in the text, and its length (no '\n') */
    unsigned at;                        /* its line in the text, from 0 */
};

static int by_number(const void *a, const void *b)
{
    unsigned x = ((const struct line *)a)->num, y = ((const struct line *)b)->num;
    if (x != y)
        return x < y ? -1 : 1;
    x = ((const struct line *)a)->at;
    y = ((const struct line *)b)->at;
    return x < y ? -1 : x > y;
}

/* A fault: said, and the cursor on its line. */
static BOOL refuse(const char *msg, unsigned at)
{
    say_status(msg);
    land((int)at, 0);
    return FALSE;
}

/* The lines checked, then sorted, blank and number-only lines left out: FALSE (said, the cursor on the first fault)
 * if a line has no number, one over 65529, is over 255 characters, or has a number another line has. */
static BOOL tidy(void)
{
    const char *t = (const char *)GetText(editor), *p, *e;
    struct line *ln;
    unsigned n = 0, at, i, cur = (unsigned)editor->CurrLine, curcol = (unsigned)editor->CurrCol, to = 0, bad = 0xFFFFu;
    unsigned long v;
    char *out, *o;
    char msg[64];

    if (t == NULL)
        t = "";
    ln = DFmalloc(sizeof(struct line) * MAXLINES);
    for (p = t, at = 0; *p; at++) {
        e = strchr(p, '\n');
        if (e == NULL)
            e = p + strlen(p);
        if ((unsigned)(e - p) > MAXLINELEN) {
            strcpy(msg, "Line too long: 255 characters at most");
            bad = at;
            break;
        }
        {
            const char *q = p;
            while (q < e && (*q == ' ' || *q == '\t'))
                q++;
            if (q < e) {
                if (*q < '0' || *q > '9') {
                    strcpy(msg, "Line number missing");
                    bad = at;
                    break;
                }
                for (v = 0; q < e && *q >= '0' && *q <= '9'; q++)
                    if ((v = v * 10 + (unsigned)(*q - '0')) > MAXLINENO)
                        break;
                if (v > MAXLINENO) {
                    strcpy(msg, "Line number over 65529");
                    bad = at;
                    break;
                }
                while (q < e && (*q == ' ' || *q == '\t'))
                    q++;
                if (q < e) {            /* more than a number: kept */
                    if (n == MAXLINES) {
                        strcpy(msg, "Too many lines for OOBASIC");
                        bad = at;
                        break;
                    }
                    ln[n].num = (unsigned)v;
                    ln[n].off = (unsigned)(p - t);
                    ln[n].len = (unsigned)(e - p);
                    ln[n].at = at;
                    n++;
                }
            }
        }
        p = *e ? e + 1 : e;
    }
    qsort(ln, n, sizeof *ln, by_number);
    for (i = 1; i < n; i++)             /* a number twice: the first line, in the text, that repeats one */
        if (ln[i].num == ln[i - 1].num && ln[i].at < bad) {
            strcpy(msg, "Line ");
            addnum(msg, ln[i].num);
            strcat(msg, " appears twice");
            bad = ln[i].at;
        }
    if (bad != 0xFFFFu) {
        free(ln);
        return refuse(msg, bad);
    }
    /* The text as BASIC would hold it; the cursor kept on its line, or put on the next one kept. */
    out = DFmalloc(strlen(t) + 2);
    o = out;
    for (i = 0; i < n; i++) {
        if (i)
            *o++ = '\n';
        memcpy(o, t + ln[i].off, ln[i].len);
        o += ln[i].len;
    }
    *o = '\0';
    to = n;
    for (i = 0; i < n; i++)             /* the first line kept from the cursor's on */
        if (ln[i].at >= cur && (to == n || ln[i].at < ln[to].at))
            to = i;
    if (to == n)
        for (i = 0; i < n; i++)         /* else the last */
            if (to == n || ln[i].at > ln[to].at)
                to = i;
    if (strcmp(out, t) != 0) {
        if (to == n || ln[to].at != cur)
            curcol = 0;
        SendMessage(editor, SETTEXT, (PARAM)out, 0);
        editor->TextChanged = TRUE;
        land((int)to, (int)curcol);
    }
    free(out);
    free(ln);
    return TRUE;
}

/* The column where statement `stmt` (1 the first) of `line` starts, counted as OOBASIC counts it: a new statement
 * at each ':' outside strings and at each ELSE, none after REM or '. */
static int statement_col(const char *line, unsigned len, unsigned stmt)
{
    unsigned i = 0, k = 1;
    BOOL str = FALSE;

    while (i < len && (line[i] == ' ' || line[i] == '\t'))
        i++;
    while (i < len && line[i] >= '0' && line[i] <= '9')
        i++;
    for (;;) {
        while (i < len && (line[i] == ' ' || line[i] == '\t'))
            i++;
        if (k >= stmt)
            return (int)i;
        for (; i < len; i++) {
            char c = line[i];
            if (c == '"')
                str = !str;
            if (str)
                continue;
            if (c == '\'')
                return (int)i;
            if ((c == 'R' || c == 'r') && i + 3 <= len && strnicmp(line + i, "REM", 3) == 0 &&
                    (i == 0 || !isalnum((unsigned char)line[i - 1])))
                return (int)i;
            if (c == ':') {
                i++;
                break;
            }
            if ((c == 'E' || c == 'e') && i + 4 <= len && strnicmp(line + i, "ELSE", 4) == 0 &&
                    (i == 0 || !isalnum((unsigned char)line[i - 1]))) {
                i += 4;
                break;
            }
        }
        if (i >= len)
            return (int)len;
        k++;
    }
}

/* The cursor to BASIC line `num`, statement `stmt`: FALSE if no line has that number. */
static BOOL land_basic(unsigned num, unsigned stmt)
{
    const char *t = (const char *)GetText(editor), *p, *e, *q;
    unsigned long v;
    int at;

    if (t == NULL)
        return FALSE;
    for (p = t, at = 0; *p; at++) {
        e = strchr(p, '\n');
        if (e == NULL)
            e = p + strlen(p);
        for (q = p; q < e && (*q == ' ' || *q == '\t'); q++)
            ;
        for (v = 0; q < e && *q >= '0' && *q <= '9' && v <= MAXLINENO; q++)
            v = v * 10 + (unsigned)(*q - '0');
        if (q > p && v == num) {
            land(at, stmt ? statement_col(p, (unsigned)(e - p), stmt) : 0);
            return TRUE;
        }
        p = *e ? e + 1 : e;
    }
    return FALSE;
}

/* ---- files ---- */

static BOOL load(void)
{
    FILE *fp = fopen(file, "rb");
    char *buf = NULL;
    unsigned len = 0, got, i, j;

    if (fp == NULL) {
        ErrorMessage("That file can't be opened");
        return FALSE;
    }
    for (;;) {
        if (len > MAXTEXTLEN - 512) {
            fclose(fp);
            free(buf);
            ErrorMessage("The file is too long for the IDE:\n64 KB at most");
            return FALSE;
        }
        buf = DFrealloc(buf, len + 513);
        got = fread(buf + len, 1, 512, fp);
        if (got == 0)
            break;
        len += got;
    }
    fclose(fp);
    if (len && ((unsigned char)buf[0] == 0xFF || (unsigned char)buf[0] == 0xFE)) {
        free(buf);
        ErrorMessage("This program is in OOBASIC's own form.\n"
                     "In OOBASIC, LOAD it, then SAVE it\n"
                     "with ,A to make it text.");
        return FALSE;
    }
    for (i = j = 0; i < len; i++)       /* CR LF (or a lone CR) to '\n'; ^Z, the end */
        if (buf[i] == 0x1A)
            break;
        else if (buf[i] == '\r') {
            buf[j++] = '\n';
            if (i + 1 < len && buf[i + 1] == '\n')
                i++;
        } else
            buf[j++] = buf[i];
    while (j && buf[j - 1] == '\n')     /* the edit box keeps no break after the last line */
        j--;
    buf[j] = '\0';
    SendMessage(editor, SETTEXT, (PARAM)buf, 0);
    SendMessage(editor, PAINT, 0, 0);
    free(buf);
    editor->TextChanged = FALSE;
    entitle();
    sayfile("basic: opened ", file, len);
    return TRUE;
}

/* The text to `path`, each line ended by CR LF: the bytes written, or -1. */
static long write_text(const char *path)
{
    FILE *fp;
    const char *t, *e;
    unsigned long n = 0;
    BOOL ok = TRUE;

    if ((fp = fopen(path, "wb")) == NULL)
        return -1;
    t = (const char *)GetText(editor);
    while (t != NULL && *t && ok) {
        e = strchr(t, '\n');
        if (e == NULL)
            e = t + strlen(t);
        if (fwrite(t, 1, (unsigned)(e - t), fp) != (unsigned)(e - t))
            ok = FALSE;
        if (fwrite("\r\n", 1, 2, fp) != 2)
            ok = FALSE;
        n += (unsigned long)(e - t) + 2;
        t = *e ? e + 1 : e;
    }
    if (fclose(fp) != 0)
        ok = FALSE;
    return ok ? (long)n : -1;
}

static BOOL save(BOOL as)
{
    long n;

    if (!tidy())
        return FALSE;
    if (as || !*file) {
        if (!SaveAsDialogBox(*file ? (char *)name_of(file) : "*.BAS", "*.BAS", chosen))
            return FALSE;
        if (strchr(name_of(chosen), '.') == NULL)
            strncat(chosen, ".BAS", sizeof chosen - 1 - strlen(chosen));   /* as OOBASIC names a program */
        whole_path(file, chosen);
        entitle();
    }
    if ((n = write_text(file)) < 0) {
        ErrorMessage("The file wasn't all written");
        return FALSE;
    }
    editor->TextChanged = FALSE;
    sayfile("basic: saved ", file, (unsigned long)n);
    strcpy(status, "Saved ");
    strncat(status, name_of(file), 40);
    say_status(status);
    return TRUE;
}

/* Changed text offered for saving: FALSE if it should be kept and wasn't saved. */
static BOOL keep_or_save(void)
{
    if (!editor->TextChanged)
        return TRUE;
    if (!YesNoBox("The program has changed.\nSave it?"))
        return TRUE;
    return save(FALSE);
}

static void new_file(void)
{
    if (!keep_or_save())
        return;
    *file = '\0';
    SendMessage(editor, CLEARTEXT, 0, 0);
    SendMessage(editor, PAINT, 0, 0);
    editor->TextChanged = FALSE;
    last_line = 0xFFFFu;
    *last_msg = '\0';
    entitle();
    say_status("");
}

static void open_file(void)
{
    if (!keep_or_save())
        return;
    if (OpenFileDialogBox("*.BAS", chosen)) {
        whole_path(file, chosen);
        if (load()) {
            last_line = 0xFFFFu;
            *last_msg = '\0';
            say_status("");
        }
    }
}

/* ---- running ---- */

/* The bundle: BASIC.APP in the current folder if there is one there, else the system's. */
static void find_bundle(void)
{
    struct fs_info i;

    memset(&i, 0, sizeof i);
    i.len = sizeof i;
    whole_path(bundle, BUNDLE);
    i.path = bundle;
    if (fs_info(&i) != 0 || i.kind != FSK_FOLDER)
        strcpy(bundle, SYS_BUNDLE);
}

static unsigned word(unsigned at)
{
    return blk[at] | (unsigned)blk[at + 1] << 8;
}

/* The last stop said, and the cursor to its line and statement. */
static void last_error(void)
{
    if (!*last_msg) {
        say_status("No run has stopped on a line");
        return;
    }
    say_status(last_msg);
    if (last_line != 0xFFFFu && !land_basic(last_line, last_stmt))
        say_status("That line is no longer in the program");
}

static void run(void)
{
    unsigned long t0, t1, t2, t3;
    unsigned e, code = 0, how = 0, i;
    unsigned long at = (unsigned long)blk;
    int k;
    long n;

    if (!tidy())
        return;
    if (GetText(editor) == NULL || *GetText(editor) == '\0') {
        say_status("There is no program to run");
        return;
    }
    strcpy(runpath, bundle);
    strcat(runpath, "/RUN.BAS");
    if ((n = write_text(runpath)) < 0) {
        ErrorMessage("RUN.BAS couldn't be written\nin the IDE's bundle");
        return;
    }
    strcpy(args, runpath);
    strcat(args, " -I:");
    k = (int)strlen(args);
    for (i = 0; i < 6; i++)
        args[k++] = "0123456789ABCDEF"[(unsigned)(at >> (20 - 4 * i)) & 15u];
    args[k] = '\0';
    memset(blk, 0, sizeof blk);
    dfp_say("basic: run\r\n");

    /* The screen and the keyboard given back, OOBASIC run, and both taken again. */
    t0 = tm_ms();
    dfp_close();
    t1 = tm_ms();
    con_puts("Running ");
    con_puts(*file ? name_of(file) : Untitled);
    con_puts("...\r\n");
    e = proc_run(OOBASIC, args, &code, &how);
    t2 = tm_ms();
    if (!dfp_open())
        return;                         /* (no screen to come back to: the program's end gives all back) */
    /* The port's sprites are new after the open, its note of what they show isn't: the cursor and the pointer sent
     * again (a hidden state, then the real one, each brought up to date). */
    hidecursor();
    set_cursor_type(0x0007);
    dfp_sync();
    set_cursor_type(0x0607);
    SendMessage(NULL, HIDE_MOUSE, 0, 0);
    dfp_sync();
    SendMessage(app, SHOW_WINDOW, 0, 0);
    SendMessage(editor, SETFOCUS, TRUE, 0);
    SendMessage(NULL, SHOW_MOUSE, 0, 0);
    dfp_sync();
    t3 = tm_ms();

    dfp_say("basic: screen given up in ");
    saynum(t1 - t0);
    dfp_say(" ms, back in ");
    saynum(t3 - t2);
    dfp_say(" ms, OOBASIC ");
    saynum(t2 - t1);
    dfp_say(" ms\r\n");
    if (e) {
        dfp_say("basic: ran error ");
        saynum(e);
        dfp_say("\r\n");
        say_status("OOBASIC couldn't be run");
        return;
    }
    dfp_say("basic: ran code ");
    saynum(code);
    dfp_say(" how ");
    saynum(how);
    if (blk[0] != 'O' || blk[1] != 'B') {
        dfp_say(" end none\r\n");
        *last_msg = '\0';
        last_line = 0xFFFFu;
        say_status(how == PW_BREAK ? "Stopped by Break" : how == PW_FAULT ? "OOBASIC stopped on a fault"
                                                                          : "OOBASIC gave no result");
        return;
    }
    dfp_say(" end ");
    saynum(blk[B_HOW]);
    dfp_say(" err ");
    saynum(blk[B_ERR]);
    dfp_say(" line ");
    saynum(word(B_LINE));
    dfp_say(" stmt ");
    saynum(word(B_STMT));
    dfp_say("\r\n");

    blk[B_MSG + B_MSGLEN - 1] = 0;
    if (blk[B_HOW] == END_END) {
        last_line = 0xFFFFu;
        *last_msg = '\0';
        say_status("Ended");
        return;
    }
    strcpy(last_msg, (const char *)blk + B_MSG);
    if (!*last_msg)
        strcpy(last_msg, blk[B_HOW] == END_ERROR ? "Error" : "Break");
    last_line = word(B_LINE);
    last_stmt = word(B_STMT);
    if (last_line != 0xFFFFu) {
        strcat(last_msg, " in ");
        addnum(last_msg, last_line);
    }
    last_error();
}

/* ---- the windows ---- */

static int AppProc(WINDOW wnd, MESSAGE msg, PARAM p1, PARAM p2)
{
    if (msg == COMMAND) {
        switch ((int)p1) {
        case ID_NEW:
            new_file();
            break;
        case ID_OPEN:
            open_file();
            break;
        case ID_SAVE:
            save(FALSE);
            break;
        case ID_SAVEAS:
            save(TRUE);
            break;
        case ID_RUN:
            run();
            break;
        case ID_LASTERR:
            last_error();
            break;
        case ID_EXIT:
            if (!keep_or_save())
                return TRUE;
            return DefaultWndProc(wnd, msg, p1, p2);
        default:
            return DefaultWndProc(wnd, msg, p1, p2);
        }
        if (editor != NULL && inFocus != editor)
            SendMessage(editor, SETFOCUS, TRUE, 0);
        return TRUE;
    }
    return DefaultWndProc(wnd, msg, p1, p2);
}

int main(void)
{
    const char *a;

    if (!init_messages())
        return 1;
    find_bundle();
    app = CreateWindow(APPLICATION, TITLE, 0, 0, -1, -1, &BasicMenu, NULL, AppProc,
                       MOVEABLE | SIZEABLE | HASBORDER | HASSTATUSBAR);
    editor = CreateWindow(EDITBOX, Untitled, 1, 2, SCREENHEIGHT - 3, SCREENWIDTH - 2, NULL, app, NULL,
                          HASBORDER | MULTILINE | VSCROLLBAR);
    SendMessage(editor, SETFOCUS, TRUE, 0);
    dfp_say("basic: at text=");
    saynum(dfp_text_surface());
    dfp_say("\r\n");
    a = proc_args();
    while (*a == ' ')
        a++;
    if (*a) {
        whole_path(file, a);
        load();
    }
    while (dispatch_message())
        ;
    dfp_say("basic: done\r\n");
    return 0;
}
