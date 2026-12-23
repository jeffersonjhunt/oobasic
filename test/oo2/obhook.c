/* obhook.c: OBHOOK.816, ob_console's and ob_screen's parent for OOBASIC's IDE hook (docs/basic-ide.md, section 2),
 * as the IDE will run OOBASIC: its command line is a program's path, which it runs by PROC_RUN as
 *
 *   SYSTEM:/System/Commands/OOBASIC.816 PATH -I:XXXXXX
 *
 * XXXXXX the address of its 64-byte block, zeroed first. It says "obhook: run" before the run, then one line:
 *
 *   obhook: code C how H took T block OB V end E err N line L stmt S msg TEXT|
 *
 * C and H PROC_RUN's exit code and how (PW_), T the run's ms (TM_MS before and after), then the block: its first two
 * characters, its version, how it ended, ERR, the line, the statement and the message, ended by "|". A block
 * without "OB" is said as "block none". PROC_RUN's error is "obhook: error E".
 *
 * With -A first (OBHOOK -A PATH), it takes the OO-AP before the run (ob_ooap's case of a card another program holds)
 * and says "obhook: ap E", E ap_open's result; OODOS gives the card back at its end.
 * Copyright (c) 2026 Jefferson J. Hunt (MIT) */
#include "os.h"

static unsigned char blk[64];
static char args[300];
static char ob[160];
static unsigned on;

static void adds(const char *s)
{
    while (*s && on < sizeof ob - 3)
        ob[on++] = *s++;
}

static void addn(unsigned long n)
{
    char b[11];
    int i = 0;

    do {
        b[i++] = (char)('0' + n % 10u);
        n /= 10u;
    } while (n);
    while (i && on < sizeof ob - 3)
        ob[on++] = b[--i];
}

static void eol(void)
{
    ob[on++] = '\r';
    ob[on++] = '\n';
    ob[on] = 0;
    con_puts(ob);
    on = 0;
}

static unsigned word(unsigned at)
{
    return blk[at] | (unsigned)blk[at + 1] << 8;
}

int main(void)
{
    const char *p = proc_args();
    unsigned long at = (unsigned long)blk, t;
    unsigned e, code, how, i, n = 0;
    int k;

    for (i = 0; i < sizeof blk; i++)
        blk[i] = 0;
    if (p[0] == '-' && p[1] == 'A' && p[2] == ' ') {
        volatile unsigned char *regs;

        adds("obhook: ap ");
        addn(ap_open(APM_SINGLE, &regs));
        eol();
        p += 3;
    }
    while (*p && n < sizeof args - 12)
        args[n++] = *p++;
    args[n++] = ' ';
    args[n++] = '-';
    args[n++] = 'I';
    args[n++] = ':';
    for (k = 20; k >= 0; k -= 4)
        args[n++] = "0123456789ABCDEF"[(unsigned)(at >> k) & 15u];
    args[n] = 0;
    con_puts("obhook: run\r\n");
    t = tm_ms();
    e = proc_run("SYSTEM:/System/Commands/OOBASIC.816", args, &code, &how);
    t = tm_ms() - t;
    if (e) {
        adds("obhook: error ");
        addn(e);
        eol();
        return 1;
    }
    adds("obhook: code ");
    addn(code);
    adds(" how ");
    addn(how);
    adds(" took ");
    addn(t);
    if (blk[0] != 'O' || blk[1] != 'B') {
        adds(" block none");
        eol();
        return 0;
    }
    adds(" block OB ");
    addn(blk[2]);
    adds(" end ");
    addn(blk[3]);
    adds(" err ");
    addn(blk[4]);
    adds(" line ");
    addn(word(5));
    adds(" stmt ");
    addn(word(7));
    adds(" msg ");
    for (i = 9; i < 50 && blk[i]; i++)
        if (on < sizeof ob - 4)
            ob[on++] = (char)blk[i];
    adds("|");
    for (i = 50; i < sizeof blk; i++)
        if (blk[i]) {
            adds(" tail not zero");
            break;
        }
    eol();
    return 0;
}
