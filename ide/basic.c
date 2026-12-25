/* basic.c: BASIC.APP, the OOBASIC IDE (docs/basic-ide.md; several programs, docs/basic-ide-2.8.md, section 1). Each
 * program is in a window of its own, a D-Flat edit box in the application window: File New and Open each add one (Open
 * uses an untitled window with nothing typed, and brings a file already open to the front), Close (Ctrl+F4) closes the
 * active one, asking first whether to save it if it has changed, and Exit asks so for each changed one in turn (Cancel
 * at any keeps Basic running). Closing the last leaves an untitled one: Basic always has a program to type into. The
 * Window menu lists the windows in the order they were opened (the first nine; More windows... all of them), Close
 * all closes each in turn, and Alt+F6 moves to the next. Save and Save As save the active window's program.
 *
 * Run (F5) runs the active window's program: it writes it to RUN.BAS in the bundle, gives the screen and the keyboard
 * back, runs OOBASIC on it with -I: (the hook, section 2) in the folder of the program's file (an untitled one: the
 * current folder), and, back, lands the cursor in that window on the line and statement where the run stopped, the
 * message in the status bar. Last error (F8) says the active window's own last stop again and lands again: each window
 * keeps its own, as it keeps its own Undo (D-Flat's, per edit box), its changed state and the tidy question's answer.
 *
 * On Save and on Run the lines are checked: each starts with a line number from 0 to 65529, is at most 255
 * characters long, and no number is there twice. The first fault refuses, its message in the status bar and the
 * cursor on its line. Then the tidy copy is made: the lines in number order, blank lines and lines that are only a
 * number left out, as BASIC would hold the program. Run writes the tidy copy to RUN.BAS; Save writes the text as it
 * is. Neither changes the text unasked: if the tidy copy differs from it, they ask first whether to tidy the text
 * too (Yes tidies it, one step, then goes on; No goes on with the text as it is, and isn't asked again until the
 * text changes, or another program is opened in the window; Cancel or Esc does neither).
 *
 * Files are plain text, each line ended by CR LF, at most D-Flat's 65,000 bytes; OOBASIC's tokenized and protected
 * forms are refused. It is started as BASIC [path...]: each path (split at blanks) opened in a window, the last active.
 *
 * The line tools (Run menu): Check lines (F7) makes Save's and Run's checks alone, changing nothing; Renumber... is
 * RENUM new, from, step over the text (renum.c), after the checks and the text tidied (asked for, so not asked); Auto numbers, a toggle, starts the
 * line after a numbered one, when Enter is pressed at its end, with the number plus RENUM's step (or half way to the
 * next line's number, if that is nearer; none if there is no number between). The Edit menu is D-Flat's Undo and
 * Redo of many steps (Ctrl+Z, Ctrl+Y; the sort and Renumber each one step) and its clipboard, also on Ctrl+X, Ctrl+C
 * and Ctrl+V, then Upcase (the marked text, or the cursor's line, in upper case as OOBASIC lists it: strings, remarks
 * and DATA's items as they are; one step) and Statistics (the lines, the bytes as saved, the first and last line
 * numbers); Utilities, ASCII table... is a dialog of the 256 characters, whose Enter puts CHR$(n) in at the cursor
 * (these three utils.c's, in a code bank of their own; docs/basic-ide-2.8.md, section 2); the Search menu is
 * D-Flat's Find, Find next and Replace, and Go to line (Ctrl+G), which asks for a BASIC line number. Options, Display... is D-Flat's choice of three colour schemes (Color, Mono, Reverse) and (OODOS 2.9) of the screen's font, its Font list; Insert (Ins)
 * switches every window between insert and overtype; Tabs sets the Tab key's step (2, 4, 6 or 8 columns); Save options
 * writes them, the font, Auto numbers and Renumber's step, to OPTIONS.TXT in the bundle, which Basic reads as it starts
 * (docs/basic-ide-2.8.md, section 3). File, OODOS shell runs OODOS's shell as Run runs OOBASIC, Basic waiting with
 * every window as it is (nothing saved): EXIT there comes back. Then a window whose file was changed on the card
 * meanwhile (its entry's ID, modified time or length not as Basic last read or wrote it) asks whether to load it
 * again (section 2, "The OODOS shell"). The status bar shows, beside
 * the last message, "*" if the active program has changed, OVER in overtype, and the BASIC line number the cursor is
 * on and its column; what D-Flat says there for the program (Search's "Search wrapped to the top") is the message until
 * the next key.
 *
 * Help (help.txt, made into BASIC.HLP in the bundle by help.py and D-Flat's mkhelp.py) is D-Flat's help box: F1 opens
 * the page of the BASIC word at the cursor, or the contents; Shift+F1 the index; the Help menu the contents, the
 * index, the keys, the errors, how to use help, the page about the IDE, and the About box.
 *
 * (OODOS 2.12) The screen is terminal 0's, drawn by D-Flat's port: its size is the terminal's, 80 by 30 at least (80 by
 * 60, or 106 by 43, with a smaller font's cell), and a font chosen in Options, Display is the terminal's while Basic
 * runs, Basic laid out again at the new size: a program window that filled Basic's window fills it again.
 *
 * It says on COM1 (inside ESC _ and ESC \, which the screen drops: OODOS 2.12's D-Flat port), for the tests and for
 * anyone watching: "basic: at text=N" once its screen is up (N 0 since OODOS 2.12: the screen is the terminal's, not a
 * surface of Basic's), "basic: opened PATH (N bytes)" and
 * "basic: saved PATH (N bytes)", "basic: front PATH" when Open finds PATH open already, "basic: closed NAME" as a
 * window closes, "basic: tidy? yes", "no" or "cancel" for each answer to the question whether to
 * tidy, "basic: save NAME? yes", "no" or "cancel" for each answer to the question whether to save a changed program
 * as its window closes, "basic: RUN.BAS as it was" when F5 finds RUN.BAS holding the program already (it isn't written
 * again), "basic: in FOLDER" (the run's folder) and "basic: run" before a run and "basic: ran code C how H end E err N
 * line L stmt S"
 * after it (how, PROC_RUN's, end the block's, "end none" for no block), "basic: screen given up in A ms, back in B
 * ms, OOBASIC C ms" (tm_ms's; "the shell C ms" for the shell), "basic: shell" before the shell and "basic: shell code
 * C how H" (or "basic: shell error E") after it, "basic: changed NAME? yes" or "no" for each file changed meanwhile,
 * "basic: gone NAME" for one no longer there, and "basic: loaded again PATH (N bytes)", "basic: renumbered N lines"
 * and "basic: undefined line R in L" for each reference to a line not there, "basic: statistics N lines, B bytes, F
 * to L" (utils.c's) for Statistics, "basic: options from PATH (N bytes)"
 * when it reads OPTIONS.TXT and "basic: options saved PATH (N bytes)" when it writes it. It says nothing as it ends:
 * the console is the user's again by then (oobasic#15).
 *
 * Its file handling starts from oodos's DFEDIT (oodos2/dflat/demo/dfedit.c, MIT), whose own followed MemoPad's.
 *
 * Copyright (c) 2024–2026 Jefferson J. Hunt. Released under the MIT License.
 *
 * D-Flat itself is Al Stevens's, public domain, with its OO-2 port from oodos (MIT): DFLAT.TXT in the bundle.
 */
#include "dflat.h"
#include "os.h"
#include "renum.h"
#include "utils.h"

char DFlatApplication[] = "BASIC";

#define IDE_VERSION "2.0"
#define TITLE       "Basic " IDE_VERSION   /* the window's title, as Edit's is "Edit 1.0" */
#define OOBASIC     "SYSTEM:/System/Commands/OOBASIC.816"
#define SHELL       "SYSTEM:/System/SHELL.816"
#define HELPCMD     "SYSTEM:/System/Commands/HELP.816"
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
#define ID_CHECK    (ID_INPUTTEXT + 3)
#define ID_RENUM    (ID_INPUTTEXT + 4)
#define ID_AUTO     (ID_INPUTTEXT + 5)
#define ID_GOTOLINE (ID_INPUTTEXT + 6)
#define ID_RNEW     (ID_INPUTTEXT + 7)      /* the Renumber dialog's boxes */
#define ID_RFROM    (ID_INPUTTEXT + 8)
#define ID_RSTEP    (ID_INPUTTEXT + 9)
#define ID_HELPWORD (ID_INPUTTEXT + 10)
#define ID_ERRORS   (ID_INPUTTEXT + 11)
#define ID_CONTENTS (ID_INPUTTEXT + 12)     /* (D-Flat's menu bar keeps ID_HELP for itself) */
#define ID_TIDYNO   (ID_INPUTTEXT + 13)     /* the tidy question's No, and the save question's */
#define ID_CLOSE    (ID_INPUTTEXT + 14)     /* File, Close */
#define ID_UPCASE   (ID_INPUTTEXT + 15)     /* Edit, Upcase */
#define ID_STATS    (ID_INPUTTEXT + 16)     /* Edit, Statistics... */
#define ID_ASCII    (ID_INPUTTEXT + 17)     /* Utilities, ASCII table... */
#define ID_ALLHELP  (ID_INPUTTEXT + 18)     /* Help, All help... (oobasic#1) */

#ifndef SHIFT_F1
#define SHIFT_F1    (212 + OFFSET)          /* the port's code for Shift+F1 (oo2input.c), which keys.h doesn't name */
#endif

#define CTRL(c)     ((c) - '@')

static char Untitled[] = "Untitled";
static char chosen[256];                /* the dialogs' name */
static char bundle[DFP_PATHMAX];        /* the bundle's whole path, where RUN.BAS goes: argv[0]'s folder (find_bundle) */
static char runpath[DFP_PATHMAX + 16];
static char args[PROC_ARGMAX + 1];
static char message[64];                /* the status bar's message */
static char status[64];                 /* the status bar's text: the message, the line and column */
static BOOL passing;                    /* the message is D-Flat's, kept until the next key */
static unsigned char blk[64];           /* the hook's block, OOBASIC's to fill */
static WINDOW app, editor;              /* editor: the active program's window, NULL only while none is open */

/* A program's window's own (its edit box's extension): its file, its last run's stop, the tidy question's No. */
struct prog {
    char file[MAXPATH + 1];             /* the program's whole path, "" untitled */
    unsigned seq;                       /* the order the windows were opened in, the Window menu's */
    unsigned last_line, last_stmt;      /* the last run's stop, for F8: a line ($FFFF none) and its statement, */
    char last_msg[80];                  /* and its message ("" for none) */
    BOOL declined;                      /* No to the tidy question for the text as it was then (ask_tidy) */
    unsigned declined_len, declined_a, declined_b;
    BOOL stamped;                       /* its file on the card as Basic last read or wrote it (stamp): */
    unsigned long st_id, st_time, st_len;   /* its entry's ID, modified time and length */
};

#define PG(w)       ((struct prog *)(w)->extension)
static unsigned next_seq;
static BOOL insert_mode = TRUE;         /* Ins, and Options Insert: every window's */

/* Renumber's last new start, from line and step (AUTO's step too); Auto numbers on. */
static unsigned rn_new = 10, rn_from = 0, rn_step = 10;
static BOOL autonum;

static char tabs_title[] = "~Tabs (4)";  /* Options, Tabs: its digit the step in use, as EDIT shows it */

static int AppProc(WINDOW, MESSAGE, PARAM, PARAM);
static int ProgramProc(WINDOW, MESSAGE, PARAM, PARAM);
static void prep_edit(void *, struct Menu *);
static void prep_options(void *, struct Menu *);
static void prep_window(void *, struct Menu *);

DEFMENU(BasicMenu)
    POPDOWN( "~File", NULL, "New, open and save programs" )
        SELECTION( "~New",        ID_NEW,     CTRL('N'), 0 )
        SELECTION( "~Open...",    ID_OPEN,    CTRL('O'), 0 )
        SELECTION( "~Save",       ID_SAVE,    CTRL('S'), 0 )
        SELECTION( "Save ~as...", ID_SAVEAS,  0,         0 )
        SELECTION( "~Close",      ID_CLOSE,   CTRL_F4,   0 )
        SEPARATOR
        SELECTION( "OO~DOS shell", ID_DOS,    0,         0 )
        SELECTION( "E~xit",       ID_EXIT,    ALT_X,     0 )
    ENDPOPDOWN
    POPDOWN( "~Edit", prep_edit, "Undo Ctrl+Z, redo Ctrl+Y; cut Ctrl+X, copy Ctrl+C, paste Ctrl+V" )
        SELECTION( "~Undo",       ID_UNDO,       CTRL('Z'), INACTIVE )
        SELECTION( "Red~o",       ID_REDO,       CTRL('Y'), INACTIVE )
        SEPARATOR
        SELECTION( "Cu~t",        ID_CUT,        SHIFT_DEL, 0 )
        SELECTION( "~Copy",       ID_COPY,       CTRL_INS,  0 )
        SELECTION( "~Paste",      ID_PASTE,      SHIFT_INS, 0 )
        SELECTION( "~Delete",     ID_DELETETEXT, DEL,       0 )
        SEPARATOR
        SELECTION( "Upc~ase",     ID_UPCASE,     0,         0 )
        SELECTION( "~Statistics...", ID_STATS,   0,         0 )
    ENDPOPDOWN
    POPDOWN( "~Search", NULL, "Find and replace text, go to a line" )
        SELECTION( "~Find...",       ID_SEARCH,     CTRL('F'), 0 )
        SELECTION( "Find ~next",     ID_SEARCHNEXT, F3,        0 )
        SELECTION( "~Replace...",    ID_REPLACE,    0,         0 )
        SEPARATOR
        SELECTION( "~Go to line...", ID_GOTOLINE,   CTRL('G'), 0 )
    ENDPOPDOWN
    POPDOWN( "~Run", NULL, "Run the program and find its errors; the line tools" )
        SELECTION( "~Run",          ID_RUN,     F5,        0 )
        SELECTION( "~Last error",   ID_LASTERR, F8,        0 )
        SELECTION( "~Check lines",  ID_CHECK,   F7,        0 )
        SEPARATOR
        SELECTION( "Re~number...",  ID_RENUM,   0,         0 )
        SELECTION( "~Auto numbers", ID_AUTO,    0,         TOGGLE )
    ENDPOPDOWN
    POPDOWN( "~Utilities", NULL, "The ASCII table: each character's code, CHR$(n) put in" )
        SELECTION( "~ASCII table...", ID_ASCII, 0,         0 )
    ENDPOPDOWN
    POPDOWN( "~Options", prep_options, "The colours, insert or overtype, the tab stops; saved for the next start" )
        SELECTION( "~Display...",   ID_DISPLAY, 0,         0 )
        SELECTION( "~Insert",       ID_INSERT,  INS,       TOGGLE )
        SELECTION( tabs_title,      ID_TABS,    0,         CASCADED )
        SEPARATOR
        SELECTION( "~Save options", ID_SAVEOPTIONS, 0,     0 )
    ENDPOPDOWN
    /* The windows: prep_window fills the ID_WINDOW slots and finds them, and More windows after them, by their
     * commands, not their places, so items may come before them. Above them D-Flat's arranging and Compare
     * (oodos's arrange.c and compare.c), as EDIT has them: Cascade by A, as C is Close all's, and More windows by O,
     * as M is Compare's. */
    POPDOWN( "~Window", prep_window, "Arrange, compare, choose or close the programs' windows (Alt+F6 the next)" )
        SELECTION( "Tile ~side by side",   ID_TILESIDE,    SHIFT_F4,        0 )
        SELECTION( "Tile s~tacked",        ID_TILESTACK,   0,               0 )
        SELECTION( "C~ascade",             ID_CASCADE,     0,               0 )
        SEPARATOR
        SELECTION( "Co~mpare...",          ID_COMPARE,     0,               0 )
        SELECTION( "~Next difference",     ID_NEXTDIFF,    ALT_DN,          0 )
        SELECTION( "~Previous difference", ID_PREVDIFF,    ALT_UP,          0 )
        SELECTION( "Copy to the ~right",   ID_COPYTORIGHT, ALT_SHIFT_RIGHT, 0 )
        SELECTION( "Copy to the ~left",    ID_COPYTOLEFT,  ALT_SHIFT_LEFT,  0 )
        SELECTION( "~End compare",         ID_ENDCOMPARE,  0,               0 )
        SEPARATOR
        SELECTION( "~Close all",    ID_CLOSEALL, 0,        0 )
        SEPARATOR
        SELECTION( NULL,            ID_WINDOW,   0,        0 )
        SELECTION( NULL,            ID_WINDOW,   0,        0 )
        SELECTION( NULL,            ID_WINDOW,   0,        0 )
        SELECTION( NULL,            ID_WINDOW,   0,        0 )
        SELECTION( NULL,            ID_WINDOW,   0,        0 )
        SELECTION( NULL,            ID_WINDOW,   0,        0 )
        SELECTION( NULL,            ID_WINDOW,   0,        0 )
        SELECTION( NULL,            ID_WINDOW,   0,        0 )
        SELECTION( NULL,            ID_WINDOW,   0,        0 )
        SELECTION( NULL,            ID_MOREWINDOWS, 0,     0 )
    ENDPOPDOWN
    POPDOWN( "~Help", NULL, "Help on the word at the cursor (F1), the index (Shift+F1)" )
        SELECTION( "~Word at the cursor", ID_HELPWORD,  F1,       0 )
        SELECTION( "~Contents",           ID_CONTENTS,  0,        0 )
        SELECTION( "~Index",              ID_HELPINDEX, SHIFT_F1, 0 )
        SELECTION( "~Keys",               ID_KEYSHELP,  0,        0 )
        SELECTION( "~Errors",             ID_ERRORS,    0,        0 )
        SELECTION( "~Using help",         ID_HELPHELP,  0,        0 )
        SELECTION( "The I~DE",            ID_EXTHELP,   0,        0 )
        SELECTION( "A~ll help...",        ID_ALLHELP,   0,        0 )
        SEPARATOR
        SELECTION( "~About...",           ID_ABOUT,     0,        0 )
    ENDPOPDOWN
    /* Options, Tabs: the Tab key's step (D-Flat's cfg.Tabs), the one in use checked (prep_options). */
    CASCADED_POPDOWN( ID_TABS, NULL )
        SELECTION( "Every ~2 columns", ID_TAB2, 0,        0 )
        SELECTION( "Every ~4 columns", ID_TAB4, 0,        0 )
        SELECTION( "Every ~6 columns", ID_TAB6, 0,        0 )
        SELECTION( "Every ~8 columns", ID_TAB8, 0,        0 )
    ENDPOPDOWN
ENDMENU

DIALOGBOX( RenumDB )
    DB_TITLE(        "Renumber",            -1,-1, 11, 34)
    CONTROL(TEXT,    "~New start:",           3, 1, 1, 11, ID_RNEW)
    CONTROL(EDITBOX, NULL,                   18, 1, 1,  7, ID_RNEW)
    CONTROL(TEXT,    "~From line:",           3, 3, 1, 11, ID_RFROM)
    CONTROL(EDITBOX, NULL,                   18, 3, 1,  7, ID_RFROM)
    CONTROL(TEXT,    "~Step:",                3, 5, 1,  5, ID_RSTEP)
    CONTROL(EDITBOX, NULL,                   18, 5, 1,  7, ID_RSTEP)
    CONTROL(BUTTON,  "   ~OK   ",             4, 7, 1,  8, ID_OK)
    CONTROL(BUTTON,  " ~Cancel ",            18, 7, 1,  8, ID_CANCEL)
ENDDB

/* Whether to tidy the text: its words (tidy_msg, made by ask_tidy) three lines of 52 characters at most. */
DIALOGBOX( TidyDB )
    DB_TITLE(        NULL,                  -1,-1,  9, 56)
    CONTROL(TEXT,    NULL,                   1, 1, 3, 52, 0)
    CONTROL(BUTTON,  Yes,                   13, 5, 1,  8, ID_OK)
    CONTROL(BUTTON,  No,                    23, 5, 1,  8, ID_TIDYNO)
    CONTROL(BUTTON,  Cancel,                33, 5, 1,  8, ID_CANCEL)
ENDDB

/* Whether to save a changed program as its window closes: its words (ask_save's) two lines of 52 characters at most. */
DIALOGBOX( SaveDB )
    DB_TITLE(        NULL,                  -1,-1,  8, 56)
    CONTROL(TEXT,    NULL,                   1, 1, 2, 52, 0)
    CONTROL(BUTTON,  Yes,                   13, 4, 1,  8, ID_OK)
    CONTROL(BUTTON,  No,                    23, 4, 1,  8, ID_TIDYNO)
    CONTROL(BUTTON,  Cancel,                33, 4, 1,  8, ID_CANCEL)
ENDDB

/* Whether to load again a file changed on the card while the shell ran: its words (check_files's) two lines of 52
 * characters at most. */
DIALOGBOX( ChangedDB )
    DB_TITLE(        NULL,                  -1,-1,  8, 56)
    CONTROL(TEXT,    NULL,                   1, 1, 2, 52, 0)
    CONTROL(BUTTON,  Yes,                   18, 4, 1,  8, ID_OK)
    CONTROL(BUTTON,  No,                    28, 4, 1,  8, ID_TIDYNO)
ENDDB

extern DBOX Windows;                    /* D-Flat's More windows dialog (dialogs.c) */
extern DBOX Display;                    /* and its Display dialog, Options Display... */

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

/* The status bar: the message, then at the right "*" if the program has changed since it was opened or saved (EDIT's
 * mark), "OVER" when Ins has put the edit box in overtype (EDIT's word; insert, the usual, says nothing, so the message
 * keeps its room), and "Line N  Col C" for the cursor (its line's BASIC number, if it has one), 60 characters in all,
 * which D-Flat centres between its "F1=Help" and its clock.
 * Painted only when it changes, and only once no key has come for STATUS_MS (main's loop): painting the bar at each
 * key would make typing slower than the keys come. Painted while the program has the focus: a menu's or a dialog's
 * own words stay. */
#define STATUS_MS   100
static BOOL status_due;
static unsigned long key_at;            /* tm_ms of the last key */

static void show_status(void)
{
    status_due = TRUE;
}

static void paint_status(void)
{
    char pos[56], s[64];
    const char *t;
    unsigned len = 0, end = 0, n, k;
    unsigned long v = 0;

    if (app == NULL || editor == NULL)
        return;
    t = NULL;
    if (editor->text != NULL && editor->wlines > 0 && editor->CurrLine < editor->wlines) {
        t = (const char *)TextLine(editor, editor->CurrLine);
        while (t[len] && t[len] != '\n')
            len++;
        v = rn_number(t, len, &end);
    }
    strcpy(pos, editor->TextChanged ? "* " : "  ");
    strcat(pos, editor->InsertMode ? "Line " : "OVER  Line ");
    if (t != NULL && end)
        addnum(pos, v);
    else
        strcat(pos, "-");
    strcat(pos, "  Col ");
    addnum(pos, (unsigned long)editor->CurrCol + 1);
    if (!*message && CompareOn) {      /* comparing: the count where a message would be, a message first */
        ut_comparetext(editor, s);
        n = strlen(s);
        memmove(pos + n + 2, pos, strlen(pos) + 1);
        memcpy(pos, s, n);
        pos[n] = pos[n + 1] = ' ';
    }
    n = strlen(message);
    k = strlen(pos);
    memset(s, ' ', 60);
    memcpy(s, message, n > 59 - k ? 59 - k : n);
    memcpy(s + 60 - k, pos, k);
    s[60] = '\0';
    if (strcmp(s, status) != 0) {
        strcpy(status, s);
        SendMessage(app, ADDSTATUS, (PARAM)status, 0);
    }
}

static void say_status(const char *s)
{
    passing = FALSE;
    strncpy(message, s, sizeof message - 1);
    message[sizeof message - 1] = '\0';
    *status = '\0';                     /* painted again, whatever D-Flat put there */
    show_status();
}

static const char *name_of(const char *p)
{
    const char *s = strrchr(p, '/');
    if (s == NULL)
        s = strchr(p, ':');
    return s ? s + 1 : p;
}

static void entitle(WINDOW w)
{
    AddTitle(w, *PG(w)->file ? (char *)name_of(PG(w)->file) : Untitled);
    SendMessage(w, BORDER, 0, 0);
}

/* A path made whole, into out (MAXPATH + 1 bytes): the current folder and `name`. (OODOS 2.15, oodos#229) FALSE, out
 * "", if it would be longer than OODOS's 511 characters, or the current folder can't be said (its own path past 511):
 * refused, never cut short. */
static BOOL whole_path(char *out, const char *name)
{
    unsigned n;

    if (strchr(name, ':') != NULL) {
        if (strlen(name) > MAXPATH - 1u) {
            *out = '\0';
            return FALSE;
        }
        strcpy(out, name);
        return TRUE;
    }
    if (getcwd(out, MAXPATH) == NULL) {
        *out = '\0';
        return FALSE;
    }
    if (*name == '/' && strchr(out, ':') != NULL)
        strchr(out, ':')[1] = '\0';     /* "/x" from the volume's root */
    n = strlen(out);
    if (n && out[n - 1] != '/' && *name != '/')
        out[n++] = '/';                 /* (R229-2: "/x" after "V:" as "V:/x", not "V://x") */
    if (n + strlen(name) > MAXPATH - 1u) {
        *out = '\0';
        return FALSE;
    }
    strcpy(out + n, name);
    return TRUE;
}

/* (OODOS 2.15, oodos#229) a path's buffer, MAXPATH + 1 bytes, from the heap while it is used (the data bank has no
 * room for them all); NULL, and said, if there is no memory for it. */
static char *path_buf(void)
{
    char *p = malloc(MAXPATH + 1);

    if (p == NULL)
        ErrorMessage("There isn't memory enough for that");
    return p;
}

/* (OODOS 2.15, oodos#229) a file whose whole path would be longer than OODOS's 511 characters, said */
static void too_long(const char *name)
{
    static char msg[180];

    sprintf(msg, "The path would be longer than\n%u characters:\n%s", MAXPATH - 1u,
            strlen(name) > 120 ? "(this file)" : name);
    ErrorMessage(msg);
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

/* The tidy copy, as check_lines made it last: the lines BASIC keeps, in number order, '\n' between them and none after
 * the last (DFmalloc'd; NULL when there is none); how many; the one the cursor's line becomes (or the first kept after
 * it, else the last), and whether that is the cursor's own line; whether it differs from the text, and why: a line left
 * out (blank, or only a number), lines out of number order. */
static char *tidied;
static unsigned tidied_n, tidied_to;
static BOOL tidied_same_line, tidied_differs, tidied_blank, tidied_order;

static void free_tidied(void)
{
    free(tidied);
    tidied = NULL;
}

/* The lines checked: FALSE (said, the cursor on the first fault) if a line has no number, one over 65529, is over
 * 255 characters, or has a number another line has. Then, if `say`, the check's result is said; if not, the tidy copy
 * is made (above). Neither changes the text. */
static BOOL check_lines(BOOL say)
{
    const char *t = (const char *)GetText(editor), *p, *e;
    struct line *ln;
    unsigned n = 0, at, i, cur = (unsigned)editor->CurrLine, to = 0, bad = 0xFFFFu, rows;
    unsigned long v;
    char *o;
    char msg[64];

    free_tidied();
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
    if (say) {
        strcpy(msg, "No faults in ");
        addnum(msg, n);
        strcat(msg, n == 1 ? " line" : " lines");
        say_status(msg);
        free(ln);
        return TRUE;
    }
    /* The text as BASIC would hold it; the cursor's line, or the next one kept, noted. */
    tidied = DFmalloc(strlen(t) + 2);
    o = tidied;
    tidied_order = FALSE;
    for (i = 0; i < n; i++) {
        if (i) {
            *o++ = '\n';
            if (ln[i].at < ln[i - 1].at)
                tidied_order = TRUE;
        }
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
    tidied_n = n;
    tidied_to = to;
    tidied_same_line = to < n && ln[to].at == cur;
    /* The same lines in the same order are no difference: the breaks after the last line (the edit box's own, and any
     * empty rows below it) hold nothing BASIC keeps, and put_text writes nothing for them. */
    i = (unsigned)strlen(t);
    while (i && t[i - 1] == '\n')
        i--;
    for (rows = i ? 1 : 0, p = t; p < t + i; p++)   /* the text's lines, up to its last */
        if (*p == '\n')
            rows++;
    tidied_blank = rows != n;
    tidied_differs = strlen(tidied) != i || memcmp(tidied, t, i) != 0;
    free(ln);
    return TRUE;
}

/* The text made the tidy copy: one step, which Undo takes back; the cursor kept on its line (or put on the next kept). */
static void tidy_text(void)
{
    unsigned col = tidied_same_line ? (unsigned)editor->CurrCol : 0;

    UndoSetText(editor, tidied);
    land((int)tidied_to, (int)col);
}

/* No to the question below: not asked again while the window's text is as it was then (its length and two sums over
 * it, the breaks after its last line left out: struct prog's). Forgotten when another program is opened in it. */

static void text_sums(unsigned *len, unsigned *a, unsigned *b)
{
    const unsigned char *t = (const unsigned char *)GetText(editor);
    unsigned n = 0, x = 0, y = 0, i;

    if (t != NULL) {
        n = (unsigned)strlen((const char *)t);
        while (n && t[n - 1] == '\n')
            n--;
    }
    for (i = 0; i < n; i++) {           /* (Fletcher's sums, 16 bits each: a change, moved or not, changes them) */
        x += t[i];
        y += x;
    }
    *len = n;
    *a = x;
    *b = y;
}

static char tidy_msg[160];
static BOOL tidy_no;

/* The tidy question's and the save question's procedure: Yes, No (tidy_no set) and Cancel, also on Y, N and C. */
static int TidyProc(WINDOW wnd, MESSAGE msg, PARAM p1, PARAM p2)
{
    switch (msg) {
    case CREATE_WINDOW:
        GetClass(wnd) = MESSAGEBOX;     /* as D-Flat's own Yes and No box */
        InitWindowColors(wnd);
        ClearAttribute(wnd, CONTROLBOX);
        break;
    case KEYBOARD: {
        int c = tolower((int)p1);
        if (c == 'y')
            SendMessage(wnd, COMMAND, ID_OK, 0);
        else if (c == 'n')
            SendMessage(wnd, COMMAND, ID_TIDYNO, 0);
        else if (c == 'c')
            SendMessage(wnd, COMMAND, ID_CANCEL, 0);
        break;
    }
    case COMMAND:
        if ((int)p1 == ID_TIDYNO && (int)p2 == 0) {
            tidy_no = TRUE;
            SendMessage(wnd, COMMAND, ID_CANCEL, 0);
            return TRUE;
        }
        break;
    default:
        break;
    }
    return BaseWndProc(MESSAGEBOX, wnd, msg, p1, p2);
}

/* Before Run and Save, check_lines having made the tidy copy: if it differs from the text, whether to tidy the text
 * too, asked unless No was the answer for the text as it is. Yes tidies it; FALSE for Cancel (or Esc): neither run
 * nor save. */
static BOOL ask_tidy(void)
{
    struct prog *pg = PG(editor);
    unsigned len, a, b;
    BOOL yes;

    if (!tidied_differs)
        return TRUE;
    text_sums(&len, &a, &b);
    if (pg->declined && len == pg->declined_len && a == pg->declined_a && b == pg->declined_b)
        return TRUE;
    strcpy(tidy_msg, "This program has ");
    if (tidied_blank || !tidied_order)
        strcat(tidy_msg, "blank lines");
    if (tidied_blank && tidied_order)
        strcat(tidy_msg, " and ");
    if (tidied_order)
        strcat(tidy_msg, "lines out of order");
    strcat(tidy_msg, ".\nOOBASIC runs it");
    if (tidied_order)
        strcat(tidy_msg, " sorted");
    if (tidied_order && tidied_blank)
        strcat(tidy_msg, ",");
    if (tidied_blank || !tidied_order)
        strcat(tidy_msg, " without them");
    strcat(tidy_msg, ".\nTidy the program in the editor too?");
    TidyDB.ctl[0].itext = tidy_msg;
    tidy_no = FALSE;
    yes = DialogBox(app, &TidyDB, TRUE, TidyProc);
    dfp_say(yes ? "basic: tidy? yes\r\n" : tidy_no ? "basic: tidy? no\r\n" : "basic: tidy? cancel\r\n");
    if (yes) {
        tidy_text();
        return TRUE;
    }
    if (!tidy_no)
        return FALSE;
    pg->declined = TRUE;
    pg->declined_len = len;
    pg->declined_a = a;
    pg->declined_b = b;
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

/* An entry's metadata (FS_INFO), into fi: FALSE if there is no such entry. */
static struct fs_info fi;

static BOOL info(const char *path)
{
    memset(&fi, 0, sizeof fi);
    fi.len = sizeof fi;
    fi.path = path;
    return fs_info(&fi) == 0;
}

/* Window `w`'s file noted as it is on the card now, just read or written (struct prog's stamped). */
static void stamp(WINDOW w)
{
    struct prog *pg = PG(w);

    pg->stamped = info(pg->file) && fi.kind != FSK_FOLDER;
    pg->st_id = fi.id;
    pg->st_time = fi.modified;
    pg->st_len = fi.length;
}

/* The file at `path` (whole) read into window `w`, which takes its name; its last stop and the tidy question's No
 * forgotten. Read `again` (the active window's own file, changed on the card), the text is replaced as one step Undo
 * takes back, the cursor kept on its line. FALSE (said) if it can't be: the window is left as it was. */
static BOOL load(WINDOW w, const char *path, BOOL again)
{
    struct prog *pg = PG(w);
    FILE *fp = fopen(path, "rb");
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
    if (again) {
        i = (unsigned)w->CurrLine;
        UndoSetText(w, buf);
        land((int)i, 0);
    } else {
        SendMessage(w, SETTEXT, (PARAM)buf, 0);
        SendMessage(w, PAINT, 0, 0);
    }
    free(buf);
    w->TextChanged = FALSE;
    if (pg->file != path)
        strcpy(pg->file, path);
    pg->declined = FALSE;
    pg->last_line = 0xFFFFu;
    *pg->last_msg = '\0';
    entitle(w);
    stamp(w);
    sayfile(again ? "basic: loaded again " : "basic: opened ", path, len);
    return TRUE;
}

/* The file's bytes, made a buffer at a time and written by OODOS's own calls: one FS_WRITE for each buffer, so one
 * for any program up to CHUNK bytes. (C's streams write a line at a time to a file, and each FS_WRITE costs OOFS
 * about a tenth of a second, so a program of 200 lines took 25 seconds.) */
#define CHUNK       0x8000u

struct out {
    unsigned h;                         /* the file's handle */
    char *buf;
    char *got;                          /* not NULL: the file read and compared, not written */
    unsigned cap, used;
    BOOL ok;                            /* written, or (compared) the same so far */
};

/* Up to `n` bytes of the file read into `b`, a short read read again for the rest: the bytes read (fewer at its
 * end). */
static unsigned read_full(unsigned h, char *b, unsigned n)
{
    unsigned got = 0, done;

    while (got < n && fs_read(h, b + got, n - got, &done) == 0 && done != 0)
        got += done;
    return got;
}

static void out_flush(struct out *o)
{
    unsigned done;

    if (o->used && o->ok) {
        if (o->got != NULL)
            o->ok = read_full(o->h, o->got, o->used) == o->used && memcmp(o->got, o->buf, o->used) == 0;
        else if (fs_write(o->h, o->buf, o->used, &done) != 0 || done != o->used)
            o->ok = FALSE;
    }
    o->used = 0;
}

static void out_put(struct out *o, const char *p, unsigned n)
{
    unsigned k;

    while (n) {
        k = o->cap - o->used < n ? o->cap - o->used : n;
        memcpy(o->buf + o->used, p, k);
        o->used += k;
        p += k;
        n -= k;
        if (o->used == o->cap)
            out_flush(o);
    }
}

/* The lines of `t` (the text, or the tidy copy), each ended by CR LF, to `o` if it isn't NULL (the breaks after the
 * last line: nothing): the file's length. */
static unsigned long put_text(struct out *o, const char *t)
{
    const char *e;
    unsigned long n = 0;

    while (t != NULL && *t) {
        if (!t[strspn(t, "\n")])
            break;
        e = strchr(t, '\n');
        if (e == NULL)
            e = t + strlen(t);
        if (o != NULL) {
            out_put(o, t, (unsigned)(e - t));
            out_put(o, "\r\n", 2);
        }
        n += (unsigned long)(e - t) + 2;
        t = *e ? e + 1 : e;
    }
    return n;
}

/* A buffer for the file of `n` bytes, and one to compare with if `cmp`: FALSE if there is no room. */
static BOOL out_room(struct out *o, unsigned long n, BOOL cmp)
{
    o->cap = n < CHUNK ? (unsigned)n : CHUNK;
    if (o->cap < 16)
        o->cap = 16;
    o->got = NULL;
    for (;;) {                          /* (less room: more writes) */
        if ((o->buf = malloc(o->cap)) != NULL && (!cmp || (o->got = malloc(o->cap)) != NULL))
            break;
        free(o->buf);
        o->buf = NULL;
        if (o->cap <= 256)
            return FALSE;
        o->cap /= 2;
    }
    o->used = 0;
    o->ok = TRUE;
    return TRUE;
}

/* `t` to `path`, each line ended by CR LF: the bytes written, or -1. */
static long write_text(const char *path, const char *t)
{
    struct out o;
    unsigned long n = put_text(NULL, t);

    if (!out_room(&o, n, FALSE))
        return -1;
    if (fs_open(path, FSO_WRITE | FSO_CREATE | FSO_TRUNC, &o.h) != 0) {
        free(o.buf);
        return -1;
    }
    put_text(&o, t);
    out_flush(&o);
    if (fs_close(o.h) != 0)
        o.ok = FALSE;
    free(o.buf);
    return o.ok ? (long)n : -1;
}

/* `path` holds `t` already, byte for byte as write_text would write it: read back and compared, so a file changed or
 * removed since it was written (by a run, or anything else) is never taken for the same. Reading it is quicker than
 * writing it (OOFS's FS_OPEN to empty a file and its FS_WRITE are each about a tenth of a second). */
static BOOL same_text(const char *path, const char *t)
{
    struct out o;
    char end[1];
    BOOL same;

    if (!out_room(&o, put_text(NULL, t), TRUE))
        return FALSE;
    if (fs_open(path, FSO_READ, &o.h) != 0) {
        free(o.got);
        free(o.buf);
        return FALSE;
    }
    put_text(&o, t);
    out_flush(&o);
    same = o.ok && read_full(o.h, end, 1) == 0;      /* and nothing more */
    fs_close(o.h);
    free(o.got);
    free(o.buf);
    return same;
}

/* write_text, the status bar saying `doing` meanwhile (and the pointer D-Flat's hourglass), as EDIT says "Loading...":
 * shown before the write starts. If `skip`, a file that holds `t` already is left as it is (0). */
static long write_busy(const char *path, const char *doing, BOOL skip, const char *t)
{
    WINDOW w = WatchIconMessage(doing);
    long n;

    if (skip && same_text(path, t)) {
        dfp_say("basic: ");
        dfp_say(name_of(path));
        dfp_say(" as it was\r\n");
        n = 0;
    } else
        n = write_text(path, t);

    SendMessage(w, CLOSE_WINDOW, 0, 0);
    say_status("");
    return n;
}

/* The active program saved as it is (asked first whether to tidy it, if the tidy copy differs). */
static BOOL save(BOOL as)
{
    char *file = PG(editor)->file;
    char msg[48];
    long n;
    BOOL go;

    if (!check_lines(FALSE))
        return FALSE;
    go = ask_tidy();
    free_tidied();
    if (!go)
        return FALSE;
    if (as || !*file) {
        if (!SaveAsDialogBox(*file ? (char *)name_of(file) : "*.BAS", "*.BAS", chosen))
            return FALSE;
        char *whole;

        if (strchr(name_of(chosen), '.') == NULL)
            strncat(chosen, ".BAS", sizeof chosen - 1 - strlen(chosen));   /* as OOBASIC names a program */
        if ((whole = path_buf()) == NULL)
            return FALSE;
        if (!whole_path(whole, chosen)) {   /* (OODOS 2.15, oodos#229) past 511: refused, the file's name kept */
            too_long(chosen);
            free(whole);
            return FALSE;
        }
        strcpy(file, whole);
        free(whole);
        entitle(editor);
    }
    if ((n = write_busy(file, "Saving...", FALSE, (const char *)GetText(editor))) < 0) {
        ErrorMessage("The file wasn't all written");
        return FALSE;
    }
    editor->TextChanged = FALSE;
    stamp(editor);
    sayfile("basic: saved ", file, (unsigned long)n);
    strcpy(msg, "Saved ");
    strncat(msg, name_of(file), 40);
    say_status(msg);
    return TRUE;
}

/* ---- the windows ---- */

#define ASK_YES     0
#define ASK_NO      1
#define ASK_CANCEL  2

static BOOL closing;                    /* Basic is ending: its windows close, asked about already */
static BOOL asked;                      /* Close all: its windows close, asked about already */

static BOOL is_program(WINDOW w)
{
    return w != NULL && w->wndproc == ProgramProc && w->extension != NULL;
}

static const char *title_of(WINDOW w)
{
    return *PG(w)->file ? name_of(PG(w)->file) : Untitled;
}

/* The program window opened first from `*from` on (struct prog's seq), and *from moved past it; NULL if none. */
static WINDOW by_seq(unsigned *from)
{
    WINDOW w, best = NULL;

    for (w = FirstWindow(app); w != NULL; w = NextWindow(w))
        if (is_program(w) && PG(w)->seq >= *from && (best == NULL || PG(w)->seq < PG(best)->seq))
            best = w;
    if (best != NULL)
        *from = PG(best)->seq + 1;
    return best;
}

/* The program window in front (D-Flat keeps the window last given the focus last among its parent's), or NULL. */
static WINDOW front_program(void)
{
    WINDOW w;

    for (w = LastWindow(app); w != NULL; w = PrevWindow(w))
        if (is_program(w))
            return w;
    return NULL;
}

/* A new window, untitled and empty, the active one: as Basic 1.0's one window, filling Basic's; word wrap off (a long
 * line wrapped at a blank would leave its rest without a number), Insert as the others are. */
static WINDOW new_window(void)
{
    struct prog *pg = DFcalloc(1, sizeof(struct prog));
    WINDOW w;

    pg->seq = next_seq++;
    pg->last_line = 0xFFFFu;
    w = CreateWindow(EDITBOX, Untitled, 1, 2, SCREENHEIGHT - 3, SCREENWIDTH - 2, pg, app, ProgramProc,
                     SHADOW | MINMAXBOX | CONTROLBOX | VSCROLLBAR | HSCROLLBAR | MOVEABLE | HASBORDER | SIZEABLE |
                         MULTILINE);
    w->WordWrapMode = FALSE;
    w->InsertMode = insert_mode;
    SendMessage(w, SETFOCUS, TRUE, 0);
    return w;
}

/* A window brought to the front and made active (restored, if it was minimized). */
static void to_front(WINDOW w)
{
    SendMessage(w, SETFOCUS, TRUE, 0);
    if (w->condition == ISMINIMIZED)
        SendMessage(w, RESTORE, 0, 0);
}

/* Whether to save the changed program in `w` as its window closes, asked with its window active. */
static int ask_save(WINDOW w)
{
    const char *name = title_of(w);
    BOOL yes;
    int a;

    if (inFocus != w)
        to_front(w);
    strcpy(tidy_msg, "The program has changed.\nSave ");
    strncat(tidy_msg, name, 40);
    strcat(tidy_msg, "?");
    SaveDB.ctl[0].itext = tidy_msg;
    tidy_no = FALSE;
    yes = DialogBox(app, &SaveDB, TRUE, TidyProc);
    a = yes ? ASK_YES : tidy_no ? ASK_NO : ASK_CANCEL;
    dfp_say("basic: save ");
    dfp_say(name);
    dfp_say(a == ASK_YES ? "? yes\r\n" : a == ASK_NO ? "? no\r\n" : "? cancel\r\n");
    return a;
}

/* Each changed program asked about, in the order the windows were opened, and saved on Yes: FALSE at Cancel, or at a
 * Yes whose save didn't happen (its window is the active one). */
static BOOL ask_all(void)
{
    WINDOW w;
    unsigned seq = 0;
    int a;

    while ((w = by_seq(&seq)) != NULL)
        if (w->TextChanged) {
            a = ask_save(w);
            if (a == ASK_CANCEL || (a == ASK_YES && !save(FALSE)))
                return FALSE;
        }
    return TRUE;
}

/* A program window closing (File Close, Ctrl+F4, its system menu, Close all, Exit): asked first, unless Basic is
 * ending or Close all has asked; Cancel keeps it. Then the window in front is the active one, or, if it was the
 * last, a new untitled one. */
static int close_program(WINDOW wnd, PARAM p1, PARAM p2)
{
    struct prog *pg = PG(wnd);
    char name[24];
    int a, rtn;

    if (!closing && !asked && wnd->TextChanged) {
        a = ask_save(wnd);
        if (a == ASK_CANCEL || (a == ASK_YES && !save(FALSE)))
            return TRUE;
    }
    strncpy(name, title_of(wnd), sizeof name - 1);
    name[sizeof name - 1] = '\0';
    if (editor == wnd)
        editor = NULL;
    rtn = DefaultWndProc(wnd, CLOSE_WINDOW, p1, p2);
    free(pg);                           /* (the window is gone: nothing reads it now) */
    dfp_say("basic: closed ");
    dfp_say(name);
    dfp_say("\r\n");
    if (!closing) {
        if ((editor = front_program()) == NULL)
            new_window();
        else
            SendMessage(editor, SETFOCUS, TRUE, 0);
        say_status("");
    }
    return rtn;
}

/* Close all: each changed program asked about, then every window that was open closed, and a new untitled one. */
static void close_all(void)
{
    WINDOW w;
    unsigned seq = 0, end = next_seq;

    if (!ask_all())
        return;
    asked = TRUE;
    while ((w = by_seq(&seq)) != NULL && PG(w)->seq < end)
        SendMessage(w, CLOSE_WINDOW, 0, 0);
    asked = FALSE;
}

/* The window with `path` (whole) open, or NULL. */
static WINDOW open_already(const char *path)
{
    WINDOW w;
    unsigned seq = 0;

    while ((w = by_seq(&seq)) != NULL)
        if (stricmp(PG(w)->file, path) == 0)
            return w;
    return NULL;
}

/* An untitled window with nothing typed in it, that Open may use. */
static BOOL unused(WINDOW w)
{
    const char *t = (const char *)GetText(w);

    return !*PG(w)->file && !w->TextChanged && (t == NULL || !t[strspn(t, "\n")]);
}

/* The program at `path` (whole) opened: its window brought to the front if it is open already; else read into the
 * active window if that is untitled and unused, or into a new one. */
static void open_path(const char *path)
{
    WINDOW w = open_already(path);
    BOOL fresh = FALSE;
    char msg[64];

    if (w != NULL) {
        to_front(w);
        dfp_say("basic: front ");
        dfp_say(path);
        dfp_say("\r\n");
        strcpy(msg, "Open already: ");
    } else {
        if ((w = editor) == NULL || !unused(w)) {
            w = new_window();
            fresh = TRUE;
        }
        if (!load(w, path, FALSE)) {
            if (fresh)
                SendMessage(w, CLOSE_WINDOW, 0, 0);     /* (unchanged: nothing asked) */
            return;
        }
        strcpy(msg, "Opened ");
    }
    strncat(msg, path, sizeof msg - 1 - strlen(msg));   /* the whole path: two files of one name tell apart */
    say_status(msg);
}

static void open_file(void)
{
    char *path;

    if (OpenFileDialogBox("*.BAS", chosen) && (path = path_buf()) != NULL) {
        if (whole_path(path, chosen))
            open_path(path);
        else
            too_long(chosen);
        free(path);
    }
}

/* The Window menu, before it opens and before its keys are looked for: its first ID_WINDOW slot found, and the slots
 * after it, then the windows' titles put in them in the order the windows were opened ("~1. NAME"), the active one
 * checked; more windows than slots, and the item after the slots (More windows) shown. */
#define WINDOW_SLOTS 9
static char window_items[WINDOW_SLOTS][26];
static char more_windows[] = "M~ore windows...";

static struct PopDown *window_slots(struct Menu *mnu, unsigned *slots)
{
    struct PopDown *pd = mnu->Selections;
    unsigned i, n;

    for (i = 0; i < MAXSELECTIONS && pd[i].ActionId != ID_WINDOW; i++)
        ;
    for (n = 0; i + n < MAXSELECTIONS && pd[i + n].ActionId == ID_WINDOW && n < WINDOW_SLOTS; n++)
        ;
    *slots = n;
    return pd + i;
}

static void prep_window(void *w, struct Menu *mnu)
{
    struct PopDown *slot;
    unsigned slots, n = 0, seq = 0;
    int closeall, more;
    WINDOW p;

    (void)w;
    slot = window_slots(mnu, &slots);
    if (!slots)
        return;
    WindowMenuSlots(mnu, &closeall, &more);
    mnu->Selection = closeall > 0 ? closeall : 0; /* (Close all, unless the active window is listed) */
    while ((p = by_seq(&seq)) != NULL) {
        if (n < slots) {
            strcpy(window_items[n], "~1. ");
            window_items[n][1] = (char)('1' + n);
            strncat(window_items[n], title_of(p), 20);
            slot[n].SelectionTitle = (unsigned char *)window_items[n];
            if (p == editor) {
                slot[n].Attrib |= CHECKED;
                mnu->Selection = (int)(slot - mnu->Selections) + (int)n;
            } else
                slot[n].Attrib &= ~CHECKED;
        }
        n++;
    }
    if (closeall > 0)                   /* Tile and Cascade dim with one window; Compare's items, D-Flat's */
        PrepArrangeItems(mnu, closeall, (int)n);
    if (n < slots)
        slot[n].SelectionTitle = NULL;  /* (the menu ends at the first item with no title) */
    else if (slot[slots].ActionId == ID_MOREWINDOWS)
        slot[slots].SelectionTitle = n > slots ? (unsigned char *)more_windows : NULL;
}

/* The `k`th window (from 0) in the order they were opened, made active. */
static void choose_window(unsigned k)
{
    WINDOW w;
    unsigned seq = 0;

    while ((w = by_seq(&seq)) != NULL && k--)
        ;
    if (w != NULL)
        to_front(w);
}

/* The Window menu's ID_WINDOW chosen: which slot, counted from the first. */
static void window_item(void)
{
    MENU *m;
    struct PopDown *slot;
    unsigned slots;

    for (m = BasicMenu.PullDown; m->Title != (void *)-1; m++)
        if (m->PrepMenu == prep_window) {
            slot = window_slots(m, &slots);
            if (CurrentMenuSelection >= (int)(slot - m->Selections))
                choose_window((unsigned)(CurrentMenuSelection - (int)(slot - m->Selections)));
            return;
        }
}

/* More windows...: D-Flat's Windows dialog, its list every window in the order they were opened, the active one
 * chosen at first. */
static int window_sel;

static int MoreProc(WINDOW wnd, MESSAGE msg, PARAM p1, PARAM p2)
{
    WINDOW lb = ControlWindow(&Windows, ID_WINDOWLIST), w;
    unsigned seq = 0;
    int n = 0;

    switch (msg) {
    case INITIATE_DIALOG:
        if (lb == NULL)
            return FALSE;
        window_sel = 0;
        while ((w = by_seq(&seq)) != NULL) {
            if (w == editor)
                window_sel = n;
            SendMessage(lb, ADDTEXT, (PARAM)title_of(w), 0);
            n++;
        }
        SendMessage(lb, LB_SETSELECTION, window_sel, 0);
        AddAttribute(lb, VSCROLLBAR);
        PostMessage(lb, SHOW_WINDOW, 0, 0);
        break;
    case COMMAND:
        if ((int)p1 == ID_OK && (int)p2 == 0 && lb != NULL)
            window_sel = (int)SendMessage(lb, LB_CURRENTSELECTION, 0, 0);
        else if ((int)p1 == ID_WINDOWLIST && (int)p2 == LB_CHOOSE)
            SendMessage(wnd, COMMAND, ID_OK, 0);
        break;
    default:
        break;
    }
    return DefaultWndProc(wnd, msg, p1, p2);
}

static void more_windows_box(void)
{
    if (DialogBox(app, &Windows, TRUE, MoreProc) && window_sel >= 0)
        choose_window((unsigned)window_sel);
}

/* ---- running ---- */

/* The bundle, and `self`, Basic's own file in it, where D-Flat finds BASIC.HLP (load_help). (OODOS 2.15, oodos#40) the
 * bundle is argv[0]'s folder: oocc's argv[0] is the program's own file by PROC_PATH, a bundle's COMMAND.816, however
 * Basic was run and from wherever, a full path of up to 511 characters. Only when it is "" (an OODOS before 2.14, with
 * no PROC_PATH) is the bundle guessed: BASIC.APP in the current folder if there is one there, as the shell looks
 * first, else the system's. */
static char *self;

/* FALSE if there is no memory for the guessed bundle's path (OODOS 2.15, oodos#229: from the heap, not the data bank's
 * room). */
static BOOL find_bundle(char *argv0)
{
    char *e;

    if (argv0 != NULL && *argv0 != '\0' && strlen(argv0) < sizeof bundle) {
        strcpy(bundle, argv0);
        if ((e = strrchr(bundle, '/')) != NULL) {
            *e = '\0';                  /* (a file at a volume's root: "X:", and its files "X:/RUN.BAS") */
            self = argv0;
            return TRUE;
        }
    }
    if (!whole_path(bundle, BUNDLE) || !info(bundle) || fi.kind != FSK_FOLDER)
        strcpy(bundle, SYS_BUNDLE);
    if ((self = malloc(strlen(bundle) + sizeof "/COMMAND.816")) == NULL)
        return FALSE;
    strcpy(self, bundle);
    strcat(self, "/COMMAND.816");
    return TRUE;                        /* (kept while Basic runs: D-Flat reads BASIC.HLP beside it) */
}

static unsigned word(unsigned at)
{
    return blk[at] | (unsigned)blk[at + 1] << 8;
}

/* The last stop said, and the cursor to its line and statement. */
static void last_error(void)
{
    struct prog *pg = PG(editor);

    if (!*pg->last_msg) {
        say_status("No run has stopped on a line");
        return;
    }
    say_status(pg->last_msg);
    if (pg->last_line != 0xFFFFu && !land_basic(pg->last_line, pg->last_stmt))
        say_status("That line is no longer in the program");
}

/* The folder of the file at `path` (whole) into `out`: "VOL:/a" for "VOL:/a/F.BAS", "VOL:/" for "VOL:/F.BAS". */
static void folder_of(char *out, const char *path)
{
    const char *e = strrchr(path, '/');
    unsigned n;

    if (e == NULL)
        e = strchr(path, ':');
    n = e == NULL ? 0 : (unsigned)(e - path) + 1;
    if (n > 1 && path[n - 1] == '/' && path[n - 2] != ':')
        n--;                            /* (a folder's own '/' dropped; a volume's root keeps it) */
    memcpy(out, path, n);
    out[n] = '\0';
}

/* The screen and the keyboard given back, `path` run with `args` (`says` on the console first), and both taken
 * again, the windows drawn again (the new screen's cells are blank; the port shows the cursor and the pointer again
 * by itself, where they were). The times said on COM1, `what` the program's name there. PROC_RUN's error in *e, its
 * exit code and how it ended in *code and *how. FALSE if the screen can't be had again (then nothing is drawn: the
 * program's end gives all back). */
static BOOL away(const char *path, const char *args, const char *says, const char *what, unsigned *e, unsigned *code,
                 unsigned *how)
{
    unsigned long t0, t1, t2, t3;

    t0 = tm_ms();
    dfp_close();
    t1 = tm_ms();
    con_puts(says);
    *e = proc_run(path, args, code, how);
    t2 = tm_ms();
    if (!dfp_open())
        return FALSE;
    SendMessage(app, SHOW_WINDOW, 0, 0);
    SendMessage(editor, SETFOCUS, TRUE, 0);
    t3 = tm_ms();
    dfp_say("basic: screen given up in ");
    saynum(t1 - t0);
    dfp_say(" ms, back in ");
    saynum(t3 - t2);
    dfp_say(" ms, ");
    dfp_say(what);
    saynum(t2 - t1);
    dfp_say(" ms\r\n");
    return TRUE;
}

/* The active program run, in its file's folder (an untitled one in the current folder), and the window's last stop
 * kept. */
static void run(void)
{
    struct prog *pg = PG(editor);
    char *was, *dir;                    /* (OODOS 2.15, oodos#229) from the heap for the run, freed after it */
    BOOL moved = FALSE, back;
    unsigned e, code = 0, how = 0, i;
    unsigned long at = (unsigned long)blk;
    int k;
    long n;

    if (!check_lines(FALSE))
        return;
    if (tidied_n == 0) {
        free_tidied();
        say_status("There is no program to run");
        return;
    }
    if (!ask_tidy()) {
        free_tidied();
        return;
    }
    strcpy(runpath, bundle);
    strcat(runpath, "/RUN.BAS");
    if (strlen(runpath) + 10 > PROC_ARGMAX) {   /* (its path and " -I:" and 6 digits: OOBASIC's command line) */
        free_tidied();
        ErrorMessage("RUN.BAS's path is too long\nfor OOBASIC's command line");
        return;
    }
    n = write_busy(runpath, "Running...", TRUE, tidied);   /* the tidy copy: the text is left as it is */
    free_tidied();
    if (n < 0) {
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
    if ((was = path_buf()) == NULL)
        return;
    if ((dir = path_buf()) == NULL) {
        free(was);
        return;
    }
    /* The program's folder, for the run: what it opens by a name alone is beside it, whatever folder the dialogs went
     * to last. A child starts in its parent's current folder. */
    if (*pg->file && getcwd(was, MAXPATH) != NULL) {
        folder_of(dir, pg->file);
        moved = *dir && chdir(dir) == 0;
    }
    dfp_say("basic: in ");
    dfp_say(getcwd(dir, MAXPATH) != NULL ? dir : "?");
    dfp_say("\r\nbasic: run\r\n");     /* (the last word before the screen is given up) */

    strcpy(dir, "Running ");
    strncat(dir, title_of(editor), 40);
    strcat(dir, "...\r\n");
    back = away(OOBASIC, args, dir, "OOBASIC ", &e, &code, &how);
    if (moved)
        chdir(was);
    free(dir);
    free(was);
    if (!back)
        return;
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
        *pg->last_msg = '\0';
        pg->last_line = 0xFFFFu;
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
        pg->last_line = 0xFFFFu;
        *pg->last_msg = '\0';
        say_status("Ended");
        return;
    }
    strcpy(pg->last_msg, (const char *)blk + B_MSG);
    if (!*pg->last_msg)
        strcpy(pg->last_msg, blk[B_HOW] == END_ERROR ? "Error" : "Break");
    pg->last_line = word(B_LINE);
    pg->last_stmt = word(B_STMT);
    if (pg->last_line != 0xFFFFu) {
        strcat(pg->last_msg, " in ");
        addnum(pg->last_msg, pg->last_line);
    }
    last_error();
}

/* ---- the OODOS shell (docs/basic-ide-2.8.md, section 2) ---- */

/* After the shell, each program window whose file was changed on the card meanwhile (its entry's ID, modified time or
 * length not as Basic last read or wrote it), in the order the windows were opened, its window brought to the front
 * and asked whether to load it again: Yes does, as one step Undo takes back; No (or Esc) keeps its text, marked
 * changed, as it now differs from the file. A file no longer there is said, and its text kept, marked changed. Either
 * way it isn't asked about again until the file changes again. Then the window that was active is again. */
static void check_files(void)
{
    WINDOW w, was = editor;
    struct prog *pg;
    unsigned seq = 0;
    BOOL gone, yes;

    while ((w = by_seq(&seq)) != NULL) {
        pg = PG(w);
        if (!pg->stamped)
            continue;
        gone = !info(pg->file);
        if (!gone && fi.id == pg->st_id && fi.modified == pg->st_time && fi.length == pg->st_len)
            continue;
        to_front(w);
        strncpy(tidy_msg, name_of(pg->file), 40);
        tidy_msg[40] = '\0';
        dfp_say(gone ? "basic: gone " : "basic: changed ");
        dfp_say(tidy_msg);
        if (gone) {
            dfp_say("\r\n");
            strcat(tidy_msg, " is no longer on the card.\nBasic keeps its text: Save writes it again.");
            MessageBox("OODOS shell", tidy_msg);
            pg->stamped = FALSE;
            w->TextChanged = TRUE;
            continue;
        }
        strcat(tidy_msg, " was changed outside Basic.\nLoad it again? No keeps the text here.");
        ChangedDB.ctl[0].itext = tidy_msg;
        yes = DialogBox(app, &ChangedDB, TRUE, TidyProc);
        dfp_say(yes ? "? yes\r\n" : "? no\r\n");
        if (!yes || !load(w, pg->file, TRUE)) {
            stamp(w);
            w->TextChanged = TRUE;
        }
    }
    if (was != NULL && editor != was)
        to_front(was);
}

/* Help, All help... (oobasic#1): HELP.816 run as the shell is, with no word, so that it opens at its index of every
 * book on the system, on the whole screen; Esc ends it, and Basic is back, every window as it was. */
static void all_help(void)
{
    unsigned e, code = 0, how = 0;

    dfp_say("basic: help\r\n");
    if (!away(HELPCMD, "", "", "HELP ", &e, &code, &how))
        return;
    if (e) {
        dfp_say("basic: help error ");
        saynum(e);
        dfp_say("\r\n");
        say_status("HELP couldn't be run");
    }
}

/* File, OODOS shell: SHELL.816 run as Run runs OOBASIC, with no command line, so it runs no script. Basic waits, every
 * window as it is: nothing is saved. EXIT ends the shell, and Basic is back; its exit code (EXIT N) is said. */
static void shell(void)
{
    unsigned e, code = 0, how = 0;
    char msg[48];

    dfp_say("basic: shell\r\n");
    if (!away(SHELL, "", "Type EXIT to return to Basic.\r\n", "the shell ", &e, &code, &how))
        return;
    if (e) {
        dfp_say("basic: shell error ");
        saynum(e);
        dfp_say("\r\n");
        say_status("The OODOS shell couldn't be run");
        return;
    }
    dfp_say("basic: shell code ");
    saynum(code);
    dfp_say(" how ");
    saynum(how);
    dfp_say("\r\n");
    check_files();
    if (how == PW_BREAK)
        strcpy(msg, "The shell was ended by Break");
    else if (how != PW_EXIT)
        strcpy(msg, "The shell stopped on a fault");
    else if (code == 0)
        strcpy(msg, "Back from the OODOS shell");
    else {
        strcpy(msg, "The shell ended with exit code ");
        addnum(msg, code);
    }
    say_status(msg);
}

/* ---- the line tools ---- */

/* A box's text as a line number (0 to 65529, blanks around it allowed): FALSE if it isn't one, or is empty and
 * `empty` isn't given. */
static BOOL box_number(const char *b, unsigned *v, const unsigned *empty)
{
    unsigned len, end;
    unsigned long n;

    if (b == NULL)
        b = "";
    len = strlen(b);
    n = rn_number(b, len, &end);
    if (!end) {
        while (*b == ' ')
            b++;
        if (*b || empty == NULL)
            return FALSE;
        *v = *empty;
        return TRUE;
    }
    while (end < len && b[end] == ' ')
        end++;
    if (end < len)
        return FALSE;
    *v = (unsigned)n;
    return TRUE;
}

/* Go to line: a BASIC line number asked for, and the cursor to that line. */
static void goto_line(void)
{
    char b[8], msg[48];
    unsigned v;

    *b = '\0';
    if (!InputBox(app, "Go to line", "BASIC line number:", b, 5, 0))
        return;
    if (!box_number(b, &v, NULL)) {
        say_status("That isn't a line number");
        return;
    }
    if (land_basic(v, 0)) {
        say_status("");
        return;
    }
    strcpy(msg, "Line ");
    addnum(msg, v);
    strcat(msg, " isn't in the program");
    say_status(msg);
}

static void set_box(unsigned id, unsigned v)
{
    char b[8];

    *b = '\0';
    addnum(b, v);
    SetEditBoxText(&RenumDB, id, b);
}

/* Renumber's report of references to lines that aren't there: the first, and how many. */
struct undefs {
    unsigned n, ref, line, at;
};

static void undefined(unsigned ref, unsigned line, unsigned at, void *ctx)
{
    struct undefs *u = (struct undefs *)ctx;

    dfp_say("basic: undefined line ");
    saynum(ref);
    dfp_say(" in ");
    saynum(line);
    dfp_say("\r\n");
    if (u->n++ == 0) {
        u->ref = ref;
        u->line = line;
        u->at = at;
    }
}

/* Renumber...: the lines checked and sorted, the dialog's new start, from line and step (each as last time; a box
 * emptied is RENUM's own default, 10, all the lines, 10), and RENUM over the text. */
static void renumber(void)
{
    static const unsigned zero = 0, ten = 10;
    struct undefs u;
    char *out = NULL, msg[64];
    unsigned nw, from, step, line, col;
    int r;

    if (!check_lines(FALSE))
        return;
    if (tidied_differs)
        tidy_text();                    /* asked for: Renumber changes the text */
    free_tidied();
    line = (unsigned)editor->CurrLine;
    col = (unsigned)editor->CurrCol;
    if (GetText(editor) == NULL || !GetText(editor)[strspn((const char *)GetText(editor), "\n")]) {
        say_status("There is no program to renumber");
        return;
    }
    set_box(ID_RNEW, rn_new);
    set_box(ID_RFROM, rn_from);
    set_box(ID_RSTEP, rn_step);
    if (!DialogBox(app, &RenumDB, TRUE, NULL))
        return;
    if (!box_number(GetEditBoxText(&RenumDB, ID_RNEW), &nw, &ten) ||
            !box_number(GetEditBoxText(&RenumDB, ID_RFROM), &from, &zero) ||
            !box_number(GetEditBoxText(&RenumDB, ID_RSTEP), &step, &ten)) {
        say_status("Renumber takes line numbers, 0 to 65529");
        return;
    }
    memset(&u, 0, sizeof u);
    {                                   /* the lines alone: the breaks after the last line put back after */
        const char *t = (const char *)GetText(editor);
        unsigned len = (unsigned)strlen(t), i = len;
        char *src, *o;

        while (i && t[i - 1] == '\n')
            i--;
        src = DFmalloc(i + 1);
        memcpy(src, t, i);
        src[i] = '\0';
        r = renum(src, nw, from, step, &out, undefined, &u);
        free(src);
        if (r == RN_OK) {
            if ((o = realloc(out, strlen(out) + (len - i) + 1)) == NULL) {
                free(out);
                r = RN_NOMEM;
            } else
                strcat(out = o, t + i);
        }
    }
    switch (r) {
    case RN_OK:
        break;
    case RN_STEP0:
        say_status("The step can't be 0");
        return;
    case RN_ONTOP:
        say_status("The new numbers would run into lines before");
        return;
    case RN_PAST:
        say_status("The new numbers would pass 65529");
        return;
    default:
        say_status("No room to renumber the program");
        return;
    }
    rn_new = nw;
    rn_from = from;
    rn_step = step;
    UndoSetText(editor, out);           /* one step, which Undo takes back; none if nothing changed */
    free(out);
    dfp_say("basic: renumbered ");
    saynum(editor->wlines);
    dfp_say(" lines\r\n");
    if (u.n) {
        strcpy(msg, "Undefined line number ");
        addnum(msg, u.ref);
        strcat(msg, " in ");
        addnum(msg, u.line);
        if (u.n > 1) {
            strcat(msg, ", ");
            addnum(msg, u.n - 1);
            strcat(msg, " more");
        }
        say_status(msg);
        land((int)u.at, 0);
        return;
    }
    land((int)line, (int)col);
    say_status("Renumbered");
}

/* Auto numbers: the number for a new line after the cursor's, when Enter is pressed at its end, the line numbered:
 * its number plus the step, or half way to the next numbered line's if that is no more; FALSE for none. */
static BOOL auto_number(unsigned *next)
{
    const char *t;
    unsigned len, end, l, nlen;
    unsigned long v, m, nx;

    if (editor->text == NULL || editor->CurrLine >= editor->wlines)
        return FALSE;
    t = (const char *)TextLine(editor, editor->CurrLine);
    for (len = 0; t[len] && t[len] != '\n'; len++)
        ;
    if ((unsigned)editor->CurrCol < len)
        return FALSE;
    v = rn_number(t, len, &end);
    if (!end)
        return FALSE;
    nx = v + rn_step;
    for (l = (unsigned)editor->CurrLine + 1; l < (unsigned)editor->wlines; l++) {
        t = (const char *)TextLine(editor, l);
        for (nlen = 0; t[nlen] && t[nlen] != '\n'; nlen++)
            ;
        m = rn_number(t, nlen, &end);
        if (end) {
            if (m > v && nx >= m) {
                if (m - v < 2)
                    return FALSE;
                nx = v + (m - v) / 2;
            }
            break;
        }
    }
    if (nx > MAXLINENO)
        return FALSE;
    *next = (unsigned)nx;
    return TRUE;
}

/* ---- help ---- */

/* BASIC.HLP (help.txt, made by help.py and mkhelp.py) is D-Flat's help file: D-Flat finds it beside Argv[0], so Argv[0]
 * is `self`, Basic's own file in its bundle ((OODOS 2.15, oodos#40) D-Flat's path for it takes argv[0]'s 511
 * characters). LoadHelpFile only names it: D-Flat reads it the first time help is shown (OODOS 2.13, oodos#148), so
 * Argv stays as set here. */
static char *help_argv[2];

static void load_help(void)
{
    help_argv[0] = self;
    Argv = help_argv;
    LoadHelpFile(DFlatApplication);
}

/* A help page shown, until it is closed: FALSE if there is none of that name. */
static BOOL help_page(const char *name)
{
    return DisplayHelp(app, (char *)name);
}

/* The contents. (If BASIC.HLP can't be read, D-Flat says so itself, oodos#148.) */
static void help_contents(void)
{
    help_page(DFlatApplication);
}

static BOOL is_word(char c)
{
    return isalnum((unsigned char)c) || c == '.';
}

/* The page of the word at the cursor (or just before it): the word, its "$" too; else the longest start of it that
 * has a page, as OOBASIC reads a keyword at the start of a name (GOTO20, FORI, FNA); a word with the next or the last
 * (LINE INPUT, ON ERROR, DEF FN, DEF SEG, DEF USR, GO TO, GO SUB). An operator's character opens its operators' page,
 * ' REM's and ? PRINT's. Anything else, the contents. */
static void help_word(void)
{
    static const char *const pairs[][3] = {
        {"LINE", "INPUT", "LINE INPUT"}, {"ON", "ERROR", "ON ERROR"}, {"DEF", "FN", "DEF FN"},
        {"DEF", "SEG", "DEF SEG"}, {"DEF", "USR", "DEF USR"}, {"GO", "TO", "GOTO"}, {"GO", "SUB", "GOSUB"}};
    const char *t, *page = NULL;
    char w[30], o[30];
    unsigned len = 0, a, b, c, i, n, oa, ob;

    if (editor->text == NULL || editor->CurrLine >= editor->wlines) {
        help_contents();
        return;
    }
    t = (const char *)TextLine(editor, editor->CurrLine);
    while (t[len] && t[len] != '\n')
        len++;
    c = (unsigned)editor->CurrCol < len ? (unsigned)editor->CurrCol : len;
    if (!(c < len && (is_word(t[c]) || t[c] == '$')) && c > 0 && (is_word(t[c - 1]) || t[c - 1] == '$'))
        c--;
    if (c < len && !is_word(t[c])) {
        switch (t[c]) {
        case '+': case '-': case '*': case '/': case '\\': case '^':
            page = "Arithmetic";
            break;
        case '=': case '<': case '>':
            page = "Relational";
            break;
        case '\'':
            page = "REM";
            break;
        case '?':
            page = "PRINT";
            break;
        case '$':
            if (c > 0 && is_word(t[c - 1]))
                c--;
            break;
        }
        if (page != NULL) {
            if (!help_page(page))
                help_contents();
            return;
        }
    }
    if (c >= len || !is_word(t[c])) {
        help_contents();
        return;
    }
    for (a = c; a > 0 && is_word(t[a - 1]); a--)
        ;
    while (a < c && isdigit((unsigned char)t[a]))   /* a line number or a number before it: not the word's */
        a++;
    for (b = c + 1; b < len && is_word(t[b]); b++)
        ;
    if (b < len && t[b] == '$')
        b++;
    if (!isalpha((unsigned char)t[a])) {
        help_contents();
        return;
    }
    n = b - a < sizeof w - 1 ? b - a : sizeof w - 1;
    for (i = 0; i < n; i++)
        w[i] = (char)toupper((unsigned char)t[a + i]);
    w[n] = '\0';

    /* The word with the one after it, or before it. */
    for (ob = b; ob < len && t[ob] == ' '; ob++)
        ;
    for (oa = a; oa > 0 && t[oa - 1] == ' '; oa--)
        ;
    for (i = 0; i < sizeof pairs / sizeof pairs[0]; i++) {
        const char *other = NULL;
        unsigned k;
        if (strcmp(w, pairs[i][0]) == 0 && ob > b)
            other = t + ob;
        else if (strncmp(w, pairs[i][1], strlen(pairs[i][1])) == 0 && oa < a) {
            for (k = oa; k > 0 && is_word(t[k - 1]); k--)
                ;
            if (oa - k == strlen(pairs[i][0]) && strnicmp(t + k, pairs[i][0], oa - k) == 0 && help_page(pairs[i][2]))
                return;
            continue;
        }
        if (other != NULL && strnicmp(other, pairs[i][1], strlen(pairs[i][1])) == 0 && help_page(pairs[i][2]))
            return;
    }
    /* The word, then each shorter start of it, down to two letters. */
    strcpy(o, w);
    for (n = strlen(o); n >= 2; n--) {
        o[n] = '\0';
        if (help_page(o))
            return;
    }
    help_contents();
}

static void about(void)
{
    MessageBox("About Basic",
               "        Basic " IDE_VERSION " for OODOS\n"
               "\n"
               "The OOBASIC IDE: BASIC.APP, for OOBASIC on\n"
               "the OO-2.\n\n"
               "Copyright (c) 2024-2026 Jefferson J. Hunt.\n"
               "Released under the MIT License.\n"
               "OOBASIC, OODOS and OO-2 are trademarks of\n"
               "One Off Endeavors, LLC.\n\n"
               "OOBASIC is an altered version of Microsoft\n"
               "GW-BASIC (1983, MIT licence); Microsoft is not\n"
               "responsible for it: LICENSE.TXT.\n\n"
               "D-Flat is Al Stevens's, first published by\n"
               "Dr. Dobb's Journal; public domain, with its OO-2\n"
               "port from OODOS (MIT): DFLAT.TXT.");
}

/* ---- the utilities (docs/basic-ide-2.8.md, section 2; utils.c) ---- */

/* Utilities, ASCII table...: the character chosen put in at the cursor as CHR$(n), one step of Undo. */
static void ascii_table(void)
{
    char s[12];
    int c = ut_ascii(app);

    if (c < 0)
        return;
    strcpy(s, "CHR$(");
    addnum(s, (unsigned long)c);
    strcat(s, ")");
    if ((c = ut_insert(editor, s)) < 0)
        say_status("No room in the program for it");
    else
        land(editor->CurrLine, c);
}

/* Edit, Upcase: the marked text, or the cursor's line, in upper case as OOBASIC lists it; how many letters said. */
static void upcase(void)
{
    char msg[40];
    unsigned n = ut_upcase(editor);

    *msg = '\0';
    if (n) {
        addnum(msg, n);
        strcat(msg, n == 1 ? " letter put in upper case" : " letters put in upper case");
    } else
        strcpy(msg, "Nothing to put in upper case");
    say_status(msg);
}

/* ---- the options (docs/basic-ide-2.8.md, section 3) ---- */

/* OPTIONS.TXT in the bundle, Basic's own: a NAME=value a line, each ended by CR LF; the colour scheme (D-Flat's
 * cfg.mono, the Display dialog's), (OODOS 2.9) the screen's font (FONT, the Display dialog's Font list: "Spleen 8x16",
 * empty for the console's), Insert, the tab step (cfg.Tabs), Auto numbers and Renumber's step. Read at the start,
 * before the application window is made, so it is drawn in its colours and font from the first; written by Options,
 * Save options alone. A name not known here, a value out of range, or a line with no "=", is passed over, and a
 * name missing keeps its default, so a later Basic can add names and this one still reads its file; a file that
 * can't be read is the defaults. Names and values are taken without case (a font's family as written, which OODOS
 * matches in either case), blanks round them dropped. A font that can't be had (removed, or its file spoilt since it
 * was saved) is the console's, with no word: D-Flat's port (dfp_font) leaves the screen as it was. */
#define OPTIONS_TXT "/OPTIONS.TXT"
#define OPT_MAX     512                 /* the bytes read; a line cut at the end of them is passed over */

static const char *const schemes[] = {"COLOR", "MONO", "REVERSE"};  /* cfg.mono's 0, 1 and 2 */
static char optpath[DFP_PATHMAX + 16];

static void options_path(void)
{
    strcpy(optpath, bundle);
    strcat(optpath, OPTIONS_TXT);
}

/* `s` without the blanks round it. */
static char *trim(char *s)
{
    char *e;

    while (*s == ' ' || *s == '\t')
        s++;
    e = s + strlen(s);
    while (e > s && (e[-1] == ' ' || e[-1] == '\t'))
        *--e = '\0';
    return s;
}

/* One NAME=value, both upper case. */
static void take_option(const char *name, const char *v)
{
    unsigned long n = 0;
    unsigned i;
    BOOL num = *v != '\0';

    for (i = 0; v[i] && num; i++)
        if (v[i] < '0' || v[i] > '9' || n > MAXLINENO)
            num = FALSE;
        else
            n = n * 10 + (unsigned)(v[i] - '0');
    if (strcmp(name, "COLORS") == 0) {
        for (i = 0; i < 3; i++)
            if (strcmp(v, schemes[i]) == 0)
                cfg.mono = (char)i;
    } else if (!num)
        return;
    else if (strcmp(name, "INSERT") == 0 && n <= 1)
        insert_mode = (BOOL)n;
    else if (strcmp(name, "TABS") == 0 && (n == 2 || n == 4 || n == 6 || n == 8))
        cfg.Tabs = (int)n;
    else if (strcmp(name, "AUTONUMBERS") == 0 && n <= 1)
        autonum = (BOOL)n;
    else if (strcmp(name, "STEP") == 0 && n >= 1 && n <= MAXLINENO)
        rn_step = (unsigned)n;
}

static void read_options(void)
{
    static char b[OPT_MAX + 1];
    FILE *fp;
    char *p, *e, *q, *v;
    unsigned len;

    options_path();
    if ((fp = fopen(optpath, "rb")) == NULL)
        return;
    len = fread(b, 1, OPT_MAX, fp);
    fclose(fp);
    sayfile("basic: options from ", optpath, len);
    if (len == OPT_MAX)                 /* more than is read: the last line read may be cut short */
        while (len && b[len - 1] != '\n' && b[len - 1] != '\r')
            len--;
    b[len] = '\0';
    for (p = b; *p; p = e) {
        e = p + strcspn(p, "\r\n");
        if (*e)
            *e++ = '\0';
        if ((v = strchr(p, '=')) == NULL)
            continue;
        *v++ = '\0';
        for (q = p; *q; q++)
            *q = (char)toupper((unsigned char)*q);
        p = trim(p);
        v = trim(v);
        if (strcmp(p, "FONT") == 0) {   /* (its value as written) */
            if (*v)
                dfp_font(v);
            continue;
        }
        for (q = v; *q; q++)
            *q = (char)toupper((unsigned char)*q);
        take_option(p, v);
    }
}

/* Options, Save options: OPTIONS.TXT written whole, the names in the order the design gives them. */
static void save_options(void)
{
    char t[96 + 64];
    long n;

    strcpy(t, "COLORS=");
    strcat(t, schemes[(unsigned char)cfg.mono <= 2 ? cfg.mono : 0]);
    strcat(t, "\nFONT=");
    strcat(t, dfp_fontname());
    strcat(t, insert_mode ? "\nINSERT=1\nTABS=" : "\nINSERT=0\nTABS=");
    addnum(t, (unsigned long)cfg.Tabs);
    strcat(t, autonum ? "\nAUTONUMBERS=1\nSTEP=" : "\nAUTONUMBERS=0\nSTEP=");
    addnum(t, rn_step);
    strcat(t, "\n");
    options_path();
    if ((n = write_text(optpath, t)) < 0) {
        ErrorMessage("The options weren't saved:\nBASIC.APP's OPTIONS.TXT can't be written");
        return;
    }
    sayfile("basic: options saved ", optpath, (unsigned long)n);
    say_status("Options saved");
}

/* Options, Tabs: the menu's title shows the step in use, as EDIT's does. */
static void set_tabs(int n)
{
    cfg.Tabs = n;
    tabs_title[7] = (char)('0' + n);
}

/* D-Flat's Display dialog without CGA's Snowy box, which means nothing on the OO-2 (D-Flat leaves it out on a VGA, as
 * here): the controls after it moved up over it, and the buttons up a row. Once, after the application window is made
 * (D-Flat takes out the screen lines' part then). Nothing, once D-Flat leaves it out itself. */
static void display_without_snowy(void)
{
    CTLWINDOW *ct = FindCommand(&Display, ID_SNOWY, CHECKBOX);
    int i;

    if (ct == NULL)
        return;
    for (i = 0; ct[i + 2].Class; i++) {
        ct[i] = ct[i + 2];
        ct[i].dwnd.y--;
    }
    ct[i] = ct[i + 2];                  /* (the end of the list) */
    Display.dwnd.h--;
}

/* ---- the procedures ---- */

/* A program's window, its edit box: Ctrl+X, Ctrl+C and Ctrl+V as Cut, Copy and Paste, Ins, and Enter's auto number,
 * before D-Flat's own procedure; after it, the status bar kept up with the cursor. Given the focus, it is the active
 * program (editor). Closed (File Close, Ctrl+F4, its system menu), close_program. */
static int ProgramProc(WINDOW wnd, MESSAGE msg, PARAM p1, PARAM p2)
{
    int rtn, c = (int)p1;
    unsigned n;
    char b[8], *p;

    if (msg == CLOSE_WINDOW && is_program(wnd))
        return close_program(wnd, p1, p2);
    if (msg == SETFOCUS && p1 && is_program(wnd)) {
        wnd->InsertMode = insert_mode;
        rtn = DefaultWndProc(wnd, msg, p1, p2);
        if (editor != wnd) {
            editor = wnd;
            say_status("");             /* another program: its own line and column */
        }
        show_status();
        return rtn;
    }

    if (msg == KEYBOARD) {
        key_at = tm_ms();
        if (passing)
            say_status("");
    }
    if (msg == KEYBOARD && (c == F1 || c == SHIFT_F1)) {
        if (c == F1)
            help_word();
        else if (!help_page("HelpIndex"))
            help_contents();
        show_status();
        return TRUE;
    }
    if (msg == KEYBOARD && !((int)p2 & ALTKEY)) {
        if (c == INS) {                 /* insert or overtype, as in EDIT; the cursor's shape shows which */
            wnd->InsertMode = insert_mode = !insert_mode;
            SendMessage(NULL, SHOW_CURSOR, wnd->InsertMode, 0);
            show_status();
            return TRUE;
        }
        if ((int)p2 & CTRLKEY) {
            if (c == CTRL('X') || c == CTRL('C') || c == CTRL('V')) {
                SendMessage(wnd, COMMAND, c == CTRL('X') ? ID_CUT : c == CTRL('C') ? ID_COPY : ID_PASTE, 0);
                show_status();
                return TRUE;
            }
        } else if (c == '\r' && autonum && auto_number(&n)) {
            rtn = DefaultWndProc(wnd, msg, p1, p2);
            *b = '\0';
            addnum(b, n);
            strcat(b, " ");
            for (p = b; *p; p++)
                DefaultWndProc(wnd, KEYBOARD, *p, 0);
            show_status();
            return rtn;
        }
    }
    rtn = DefaultWndProc(wnd, msg, p1, p2);
    switch (msg) {
    case KEYBOARD:
    case KEYBOARD_CURSOR:
    case LEFT_BUTTON:
    case BUTTON_RELEASED:
    case COMMAND:
    case SETTEXT:
        show_status();
        break;
    default:
        break;
    }
    return rtn;
}

/* The Edit menu, before it opens and before its keys are looked for: Undo and Redo enabled when the program has a
 * step to undo or redo. */
static void prep_edit(void *w, struct Menu *mnu)
{
    (void)w;
    (void)mnu;
    DeactivateCommand(&BasicMenu, ID_UNDO);
    DeactivateCommand(&BasicMenu, ID_REDO);
    if (editor != NULL && CanUndo(editor))
        ActivateCommand(&BasicMenu, ID_UNDO);
    if (editor != NULL && CanRedo(editor))
        ActivateCommand(&BasicMenu, ID_REDO);
}

/* The Options menu, likewise: Insert checked when the windows insert, and the tab step in use in Tabs. */
static void prep_options(void *w, struct Menu *mnu)
{
    int k;

    (void)w;
    (void)mnu;
    if (insert_mode)
        SetCommandToggle(&BasicMenu, ID_INSERT);
    else
        ClearCommandToggle(&BasicMenu, ID_INSERT);
    for (k = 0; k < 4; k++)
        if (cfg.Tabs == 2 + 2 * k)
            SetCommandToggle(&BasicMenu, ID_TAB2 + k);
        else
            ClearCommandToggle(&BasicMenu, ID_TAB2 + k);
}

static int AppProc(WINDOW wnd, MESSAGE msg, PARAM p1, PARAM p2)
{
    if (msg == CLOSE_WINDOW) {          /* Exit, Alt+F4, or Close on its system menu: each change offered for saving */
        if (!closing && !ask_all())
            return TRUE;
        closing = TRUE;
        return DefaultWndProc(wnd, msg, p1, p2);
    }
    if (msg == SIZE) {                  /* Basic's window sized: by the terminal's new size (OODOS 2.12, a font chosen:
                                           D-Flat's newlayout), or by its own frame. Each program window that filled it,
                                           as new_window makes one, fills it again; the others stay as they are (D-Flat
                                           moves one that falls off the screen back on it) */
        int right = GetRight(wnd), bottom = GetBottom(wnd), rtn;
        WINDOW w;

        rtn = DefaultWndProc(wnd, msg, p1, p2);
        if (GetRight(wnd) != right || GetBottom(wnd) != bottom) {
            for (w = FirstWindow(wnd); w != NULL; w = NextWindow(w))
                if (is_program(w) && w->condition == ISRESTORED && GetLeft(w) == GetLeft(wnd) + 1 &&
                        GetTop(w) == GetTop(wnd) + 2 && GetRight(w) == right - 1 && GetBottom(w) == bottom - 1)
                    SendMessage(w, SIZE, (PARAM)(GetRight(wnd) - 1), (PARAM)(GetBottom(wnd) - 1));
        }
        *status = '\0';                 /* D-Flat makes the status bar again, empty, on every SIZE, the same size too
                                           (newlayout's after a run at another font): ours painted on it again */
        show_status();
        return rtn;
    }
    if (msg == ADDSTATUS && p1 != (PARAM)status) {
        if (p1 && *(const char *)p1 && inFocus == editor) {
            say_status((const char *)p1);   /* D-Flat's words for the program: the message, until the next key */
            passing = TRUE;
        } else {
            *status = '\0';             /* a menu's words: ours again once the program has the focus */
            show_status();
        }
        return DefaultWndProc(wnd, msg, p1, p2);
    }
    if (msg == COMMAND) {
        switch ((int)p1) {
        case ID_NEW:
            new_window();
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
        case ID_CLOSE:
            SendMessage(editor, CLOSE_WINDOW, 0, 0);
            break;
        case ID_CLOSEALL:
            close_all();
            break;
        case ID_DOS:
            shell();
            break;
        case ID_WINDOW:
            window_item();
            break;
        case ID_MOREWINDOWS:
            more_windows_box();
            break;
        case ID_INSERT:
            insert_mode = GetCommandToggle(&BasicMenu, ID_INSERT);
            editor->InsertMode = insert_mode;
            SendMessage(NULL, SHOW_CURSOR, insert_mode, 0);
            break;
        case ID_DISPLAY:                /* D-Flat's dialog, and the windows' colours from the scheme chosen */
            DefaultWndProc(wnd, msg, p1, p2);
            *status = '\0';             /* (the status bar made again: ours painted on it) */
            break;
        case ID_TAB2:
        case ID_TAB4:
        case ID_TAB6:
        case ID_TAB8:
            set_tabs(2 + 2 * ((int)p1 - ID_TAB2));
            break;
        case ID_SAVEOPTIONS:            /* (not D-Flat's, which would write its BASIC.cfg) */
            save_options();
            break;
        case ID_RUN:
            run();
            break;
        case ID_LASTERR:
            last_error();
            break;
        case ID_CHECK:
            check_lines(TRUE);
            break;
        case ID_RENUM:
            renumber();
            break;
        case ID_AUTO:
            autonum = GetCommandToggle(&BasicMenu, ID_AUTO);
            say_status(autonum ? "Auto numbers on" : "Auto numbers off");
            break;
        case ID_GOTOLINE:
            goto_line();
            break;
        case ID_HELPWORD:
            help_word();
            break;
        case ID_CONTENTS:
            help_contents();
            break;
        case ID_HELPINDEX:
            if (!help_page("HelpIndex"))
                help_contents();
            break;
        case ID_KEYSHELP:
            if (!help_page("KeysHelp"))
                help_contents();
            break;
        case ID_ERRORS:
            if (!help_page("Errors"))
                help_contents();
            break;
        case ID_HELPHELP:
            if (!help_page("HelpHelp"))
                help_contents();
            break;
        case ID_EXTHELP:
            if (!help_page("IDE"))
                help_contents();
            break;
        case ID_ALLHELP:
            all_help();
            break;
        case ID_ABOUT:
            about();
            break;
        case ID_ASCII:
            ascii_table();
            break;
        case ID_UPCASE:
            upcase();
            break;
        case ID_STATS:
            ut_stats(editor);
            break;
        case ID_UNDO:
        case ID_REDO:
        case ID_CUT:
        case ID_COPY:
        case ID_PASTE:
        case ID_DELETETEXT:
        case ID_SEARCH:
        case ID_SEARCHNEXT:
        case ID_REPLACE:
            SendMessage(editor, COMMAND, p1, 0);
            break;
        case ID_COMPARE:                /* D-Flat's (compare.c); then its count on the status bar, no message */
        case ID_NEXTDIFF:
        case ID_PREVDIFF:
        case ID_COPYTORIGHT:
        case ID_COPYTOLEFT:
        case ID_ENDCOMPARE:
            DefaultWndProc(wnd, msg, p1, p2);
            say_status("");
            break;
        case ID_EXIT:                   /* (CLOSE_WINDOW, above, asks) */
            return DefaultWndProc(wnd, msg, p1, p2);
        default:
            return DefaultWndProc(wnd, msg, p1, p2);
        }
        if (editor != NULL && inFocus != editor)
            SendMessage(editor, SETFOCUS, TRUE, 0);
        show_status();
        return TRUE;
    }
    return DefaultWndProc(wnd, msg, p1, p2);
}

int main(int argc, char *argv[])
{
    const char *a;
    char *word, *path;                  /* (OODOS 2.15, oodos#229) from the heap while the command line is read */
    unsigned n;

    if (!init_messages())
        return 1;
    if (!find_bundle(argc > 0 ? argv[0] : NULL)) {
        con_puts("BASIC: there isn't memory enough to start\r\n");
        return 1;
    }
    load_help();
    read_options();
    set_tabs(cfg.Tabs);
    if (autonum)
        SetCommandToggle(&BasicMenu, ID_AUTO);
    app = CreateWindow(APPLICATION, TITLE, 0, 0, -1, -1, &BasicMenu, NULL, AppProc,
                       MOVEABLE | SIZEABLE | HASBORDER | MINMAXBOX | HASSTATUSBAR);
    display_without_snowy();
    CompareKeyed(ut_linekey, "Match lines by ~number:"); /* Compare pairs a program's lines by number, or not */
    CompareOwnStatus = TRUE;            /* (its count laid out by paint_status, beside the line and column) */
    new_window();
    say_status("");
    dfp_say("basic: at text=");
    saynum(dfp_text_surface());
    dfp_say("\r\n");
    a = proc_args();
    word = path = NULL;
    if (*a && ((word = path_buf()) == NULL || (path = path_buf()) == NULL))
        a = "";                         /* (said: no memory for the names) */
    for (; *a;) {                       /* BASIC [path...]: each in a window, the first in the untitled one */
        while (*a == ' ')
            a++;
        for (n = 0; a[n] && a[n] != ' '; n++)
            ;
        if (n > MAXPATH)
            too_long(a);                /* (R229-5: said, not passed over; a name that long is said as "this file") */
        else if (n) {
            memcpy(word, a, n);
            word[n] = '\0';
            if (!whole_path(path, word))
                too_long(word);
            else if (CreatePath(NULL, word, FALSE, FALSE) == CP_NOFOLDER)
                dfp_pathsaid(CP_NOFOLDER, word);    /* (oodos#238) its folder not there, or a file: said as the
                                                       dialogs say it, in place of "That file can't be opened" */
            else
                open_path(path);
        }
        a += n;
    }
    free(path);
    free(word);
    while (dispatch_message())
        if (status_due && inFocus == editor && !keyhit() && tm_ms() - key_at >= STATUS_MS) {
            status_due = FALSE;
            paint_status();
        }
    return 0;                           /* (oobasic#15: quietly, as EDIT ends) */
}
