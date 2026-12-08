; GIOKYB.ASM @@HEADER@@ pieces: p4/gio86.s, p4/giokyb.s, p6/key.s(partly), res/oem.s(partly)

.include "OOBASIC.INC"
.include "os.inc"

.export CHKINT, CHSNS, INCHRI, INKEY, ITSCTC, KEYEV, KEYIN, KEYINI, KTSET, KYBDSP, KYBINI, PKQUE, POLKEY
.export TIMHK, TRPDEV, TXSYNC
.import A_CHSNS, A_EVTRP, A_PKQUE, BCHRSI, B_DEVPOL, B_EDTBRK, B_EVP816, B_SNDRST, B_TXRUN, CHRGTR, CRDO
.import CSRTYP, DERBFM, DEVBIN, DEVBOT, DSCTMP, DSEGZ, EVB, EVWAIT, FILMOD, FINPRT, FLUSH6, INCHSI, INIFDB
.import INRDW, KLED816, KYBGET, KYBQ, KYBQIN, KYBQOUT, MAKINT, POLC8, POLCNT, PUTNEW, SCNGCW, SCNGPS, SCNGWD
.import SCNPOS, SCNSCW, SCNSOT, SCNSWD, SCRMOD, SETCSR, SETSTR, STOPRG, STRIN1, STRINI, STRTAB, TIMCNT, TIMN
.import TIMREQ, TXLEN, TXRUN, YIELD

ASCCTZ          = 26
K_CTRL          = $11                  ; EV_MODS: left or right
K_SHIFT         = $22
K_ALT           = $44
POLN            = 16                   ; CHKINT: statements between looks at the keys

.code

;@@ res/oem.s
; GW-BASIC's OEM layer for the console, 7a's (hw/oodos.md, "The plan, phase
; 7": 7a, the console through the BDOS). The release has no OEM code
; (hw/oodos.md, "GW-BASIC"), so most of this is the project's own. But
; OUTDO, LPOUT1, CRDO, CRDONZ, CRFIN, FINLPT, FINPRT, ISFLIO, SCNSEM, ITSCTC and
; CNTCCN are translated from GIO86.ASM, GIOLPT.ASM, BIMISC.ASM, SCNEDT.ASM and
; GIOKYB.ASM (ledger.txt), and are Microsoft's, under its MIT licence. It
; stands where GIO86.ASM's device dispatch, SCNEDT.ASM's screen editor and
; GIOKYB.ASM's keyboard are on the PC, and keeps their entries' contracts:
;
;   OUTDO     A to the current output (PTRFIL): the console by function 2,
;             or LPT1 by LST: (function 5); A, X, Y and the flags kept.
;             TTYPOS and LPTPOS are the columns: at the width (LINLEN, 80)
;             the console wraps itself (OODOS's CRT does, as the PC's screen
;             does). LPT1 is GIOLPT.ASM's LPTSOT: a printable character at
;             the width goes after a CR LF (CRIFEL); only printable
;             characters move its column, a CR to 0, a BS back (UPDPOS: a
;             TAB doesn't); a CR is followed by an LF, and an LF straight
;             after a CR is dropped (LPOUT1). $FF, which GW-BASIC sends
;             after a message to mark the line "not typed", counts a column
;             and isn't sent (the PC shows it as a blank). A disk file's
;             byte (7c) goes into RUNBUF for P4, its column in FILPOS; a
;             device's file's (FILDVC) goes to P4 at once (DEVSOT)
;   CRDO CRDONZ CRFIN  CR LF; CR LF unless at the margin; A = 0 (CRDONZ:
;                      the console's or LPT1's; no file's comes here yet)
;   FINLPT FINPRT      LPT1 to its margin; output back to the console, a
;                      file's run sent and a half-opened FDB freed first
;   ISFLIO             Z clear when output isn't the console
;   PINLIN INLIN       a line into BUF by function 10, BUF-1 returned in
;   QINLIN SINLIN      TXTPTR, as GW-BASIC's buffer: the characters, then a
;                      zero; a typed line's trailing spaces dropped. Keys
;                      queued by POLKEY, and a line ERREDT put in BUF
;                      (PRELOD), are given to function 10 as typed first.
;                      A ^C in the line is GW-BASIC's break: the line is
;                      dropped, as POLKEY's ^C (function 10 takes a ^C as a
;                      character, with bit 3 of the console mode, so it acts
;                      when the line is ended)
;   SCNSEM             INPUT's ";": no new line after its line
;   POLKEY CHKINT      the keys typed while BASIC runs: function 11 says one
;                      waits, function 6 reads it. ^C breaks (ITSCTC, as
;                      GIOKYB.ASM's); ^S waits for another key; the others
;                      go in the keyboard queue for INKEY$ and the next
;                      line. CHKINT, NEWSTT's, looks once in POLN
;                      statements, so a statement doesn't pay a BDOS call
;   CHSNS INKEY        INKEY$: a key from the queue, or the null string
;   SYSTEM SYSTME      the console mode put back, the keys typed ahead
;                      drained (X2), and the warm boot
;   FARMISS            a far call made before the loader patched it: can't
;                      happen once loaded, so it says so and ends
;@@

KYBINI:         STZ     KYBQIN         ; INITQ
                STZ     KYBQOUT
                JMP     FINPRT         ; output to the console again (W12: a

                                       ; break's new line goes to the screen)

; TXSYNC (7d1): the screen's bytes waiting in TXBUF run, if any (TXRUN, one
; far call: TTYPOS then P6's cursor). TXLEN is 0 in console mode. A, X, Y
; and the flags used.
TXSYNC:         LDA     TXLEN
                BEQ     :+
                JSL     B_TXRUN
:               RTS

; TIMHK (7f, the owner's answer 23): ON TIMER's tick hook, OOLIB's (function
; 80's FT_TICKHOOK, every 1,000 ms, set and taken off by P7's TIMONP and
; TIMOFP): resident, as a hook must be (no far call, no BDOS, interrupts off,
; within its 300 cycles). TIMCNT, the seconds left, counted down; at 0 the
; trap asked for, once until P3 takes it (TIMREQ 0 to 1 and ONGSBF one up, so NEWSTT's poll goes to P3's GOTRP,
; which turns TIMREQ into TIMER's request: P3's EVTRP) and the count from
; TIMN again.
TIMHK:          LDX     #0             ; TIMCNT less 1, 24 bits
@d:             DEC     TIMCNT,X
                LDA     TIMCNT,X
                CMP     #$FF           ; a borrow: the next byte
                BNE     @z
                INX
                CPX     #3
                BNE     @d
@z:             LDA     TIMCNT
                ORA     TIMCNT+1
                ORA     TIMCNT+2
                BNE     @x
                LDX     #2             ; run out: from TIMN again
@r:             LDA     TIMN,X
                STA     TIMCNT,X
                DEX
                BPL     @r
                LDA     TIMREQ         ; the trap asked for, once (review round 1, C1:
                BNE     @x             ; ONGSBF counted only as TIMREQ goes 0 to 1)
                INC     TIMREQ
                INC     ONGSBF
@x:             RTS

; TRPDEV (GW5): NEWSTT's TRPOLL's, while a trap is on: every 8th time, 816/sio.s's DEVPOL (ON TIMER's seconds, COM2's
; count into RXCNT + 1). A, X and Y used.
TRPDEV:         DEC     POLC8
                BNE     :+
                LDA     #8
                STA     POLC8
                JSL     B_DEVPOL
:               RTS

; EVPOLL (7d1, hw/oodos.md, "The OEM layer": V2): the event queue (layout 2,
; EVAREA) taken from its tail, in order. A key pressed goes to P6's KEYEV,
; one far call, which queues its code in KYBQ; a break it reports goes to
; ITSCTC. 7f: every other event goes to P7's EVP7, one far call, Y its
; slot's offset in the queue (EVAREA + EV_QUEUE + Y), which takes a note's
; end (EK_SOUND: SNDEV) and a controller's change (EK_CTL: STREV) and drops
; the rest; a key's release is dropped here. The repeat (the
; owner's answer 8): the last key KEYEV says repeats, while it is held
; (EV_KEYS), again 500 ms after its press and every 33 ms after that, by
; EV_MS. A, X, Y and the flags used.
; (CPU816, GW3: 816/scr.s's EVP816 reads the input group's queue, each key to KEYEV; the card repeats the keys, by
; IN_CONFIG. A $80 back: the break.)
EVPOLL:         JSL     B_EVP816
                ASL     A
                BCC     :+
                JMP     ITSCTC
:               RTS

;@@ p4/giokyb.s
; GIOKYB.ASM's KYBD: device, translated, in block P4 (hw/oodos.md, "The plan,
; phase 7": 7c, the devices as files): a file OPENed on "KYBD:" for input,
; read from the keys typed.
;
;   KYBDSP          its functions, by GIO86U's G_* (TBLDSP's table): its
;                   output, column and width are the screen's (p4/gioscn.s)
;   KYBEOF          EOF: the next key read (waited for); ^Z the end
;   KYBLOC KYBLOF   LOC: the keys waiting; LOF: the room in the queue
;   KYBOPN          OPEN: input only (a random OPEN made input)
;   KYBSIN          the next key; ^Z is the end
;
; OO-1: the keys are the OEM's queue (res/oem.s's KYBQ, CHSNS's: POLKEY
; fills it, ^C breaks); KYBSIN reads them by INCHRI (the OEM's: CHSNS until a
; key comes), where the 8086's KEYIN works the screen editor's cursor (7d).
; The two-byte keys are 7d's. KYBINI is the OEM's (res/oem.s).
;@@

; KYBEOF (GIOKYB.ASM 138): BX -1 at the end, else 0: the next key read, ^Z
; the end, else backed up (SI is always a file's here).
KYBEOF:         STZ     RBL
                STZ     RBH
                JSR     INCHSI
                BCS     YKYEOF         ; ^Z
                JSR     BCHRSI
                RTS

YKYEOF:         DEC     RBL            ; -1
                DEC     RBH
KYBCLS:         RTS                    ; KYBCLS (179), KYBTRM

; KYBLOC (152): BX the keys waiting (NUMQ), one more if one is backed up.
KYBLOC:         JSR     NUMQ
                STA     RBL
                STZ     RBH
                LDY     #F_FLGS
                LDA     (FDBP),Y
                AND     #FL_BKC
                BEQ     KYLOCX
                INC     RBL
KYLOCX:         RTS

; KYBLOF (167): the room left in the queue (LFTQ: its size less one, less
; what waits), an integer in the FAC.
KYBLOF:         JSR     NUMQ
                EOR     #$FF           ; KYBQLN - 1 - NUMQ
                SEC
                ADC     #KYBQLN - 1
                STA     RBL
                STZ     RBH
                JMP     MAKINT

; NUMQ (GIO86.ASM 2036): A the keys in the queue.
NUMQ:           LDA     KYBQIN
                SEC
                SBC     KYBQOUT
                AND     #KYBQLN - 1
                RTS

; KYBOPN (203): A the device id: input only, and a random OPEN made input.
; OO-1: the width 255 and the column 0 (the 8086 passes on whatever DX the
; OPEN left; a keyboard file is never written).
KYBOPN:         LDX     FILMOD
                CPX     #MD_RND
                BNE     KYBOPX
                LDX     #MD_SQI
                STX     FILMOD
KYBOPX:         LDX     #255
                STX     RDL
                STZ     RDH
                LDX     #MD_SQI
                JMP     INIFDB

;@@ p4/gio86.s
; GIO86.ASM's file statements, functions and file data blocks, translated, in
; block P4, the file layer (hw/oodos.md, "The plan, phase 7": 7c):
;
;   OPEN           OPEN mode, [#]n, name[, len] and OPEN name [FOR mode] AS
;                   [#]n [LEN = len] (PORLEN, PNRLEN, PRLENC: the length)
;   CLOSE          CLOSE [[#]n[, [#]n ...]]: the files named, or all
;   EOF LOC LOF     the functions, from FILFNP (the resident FILFUN's)
;   POFNUM PRFNUM   [#]n, #n, n: a file number (GETNZB)
;   FILINP FILGET   PRINT #, WRITE #, INPUT #'s file: PTRFIL at its FDB
;   FILSET FILSCN   (FILSCN: the number, its FDB and its mode)
;   GETPTR          VARPTR(#n)'s: file n's FDB (its F_MODE's address)
;   OPNFIL          a file opened (its device's open: DSKOPN, p4/giodsk.s, ...)
;   CLSALP CLSFIL   every file closed, or one
;   INCHR INCHRE    the next byte from PTRFIL's file (INCHR: Input past end at
;   INDSKC INCHSI   its end; the others C set), BAKCHR to back one up
;   NAMSCN PARDEV   a file's name, drive and type to FILNAM
;   INIFDB FDBPTR   an FDB made, or found by its number; FFREE frees one
;   FALLOC XFRSTR   and a random file's FIELD buffer taken from the string
;   UPDSTD SKPNAM   space, or given back, the strings moved (FIVEO.ASM's
;                   SKPNAM)
;   DPUTG           GET and PUT [#]n[, record] of a random file (GWSTS.ASM's
;                   PUT and GET, p4/gwsts.s, come here)
;   PTRDSP SIDSP    the device's function for an FDB (DVPTR's: the disk's
;   TBLDSP CDEVID   DSKDSP, LPTDSP, ...); DEVBIN a device's block input
;   DEVBIN          (LOAD's); CRIFEL UPDPOS, the devices' output's column
;   CRIFEL UPDPOS   and width rules; GIOINP (GIOINI's DOALDV) their start
;   GIOINP
;   PRGFIL NAMBAS   file 0 opened for LOAD, SAVE and MERGE, ".BAS" the type
;   NULOPN          if it has none (7c's LOAD step); NULOPM in a mode (LIST's
;   NULOPM          file, p2/gwlist.s)
;   SCDASC SCDBIN   PTRFIL's file made text, or binary
;   FSTLOD INPBLK   a tokenised program read (the disk's DFSTLD)
;   BSAVEP BLOADP   BSAVE and BLOAD (7c's tail), once the home block has
;   OUT16 INP16     parsed them (BPARMS: p8/far4.s), their header's words
;   BINSAV BINPSV   and one written (OUTBLK: the disk's DEVBOT, each byte
;   OUTBLK DEVBOT   out)
;
; and the project's own (the OO-1's, beside them):
;
;   FILFNP          FILFUN's dispatch (res/far4.s): EOF, LOC, LOF, INPUT$
;   FLUSHP FLUSHR   OUTDO's run (RUNBUF, res/oem.s) to PTRFIL's file, the 8086's
;                   OUTDO and PTRDSP for each byte
;   FINPRP          FINPRT's part (res/oem.s): the run sent, FREFDB's FDB freed
;   SETPTR          PTRFIL set, the run for the old one sent first, and a
;                   file's column (FILPOS, the device's), width (FILWID)
;                   and kind (FILDVC) for the resident core
;   DEVSOT          OUTDO's byte for a device's file (res/oem.s)
;   INCHRI          the console's next key, unechoed (GIOKYB.ASM's: the OEM's)
;   GETDAT          a random file's FIELD buffer's address (FDDAT)
;   PRGFIN          DSKCOM.ASM's: output to the console, file 0 closed, TXTPTR
;                   from TEMP (here for INCHR's NOTCHN, the first to need it)
;
; The FDBs are a table in this block's RAM (FDBTAB), one for each file number
; 0 to NMFILE: OO-1 (V1, route (c)), where the 8086 allocates them in the
; string space as a chain (FALLOC, FFREE, XFRSTR). So a file's FCB and
; record buffer are reached only while P4 is in W3, and the BDOS reads and
; writes a record straight into the buffer at its address here, through the
; W3 block its entry saved. FDBP is the 8086's SI; the pseudo-registers its
; other registers, as elsewhere. The 8086's file numbers may be any of
; 1-255 (its FDBs only take memory); here a number past NMFILE is Bad file
; number, as GW-BASIC's own /F: makes it later (OO-1). A file's device is a
; disk, or one of GIOTBL.ASM's table (p4/giotbl.s: KYBD, SCRN, CONS, LPT1-3,
; COM1-2, the 7c devices step's), each with its functions (SIDSP, TBLDSP); a
; device's file's bytes go to P4 one at a time (DEVSOT), not as runs.
;
; A random file's FIELD buffer (the 8086's FD_DAT, the FDB's last field) is
; in the TPA, as the plan has it (the string functions read a FIELDed string
; there): FALLOC takes it from the top of the string space when the file is
; opened, as the 8086's FALLOC takes the whole FDB, and FFREE gives it back,
; moving the strings (XFRSTR). So it costs no byte until a random file is
; open, and then its LEN. Its address is FDDAT's, by the file's number
; (OO-1: the FDB's own size is kept).
;
; The far call rule: every routine here returns by RTS, or ends in an error
; or a tail call to resident code that returns (FINPRT, MAKINT, PUTNEW).
;@@

; INCHRI (GIOKYB.ASM's, the OEM's: the project's own): the next key typed,
; not echoed, waited for (CHSNS: the keys polled, ^C breaks).
INCHRI:         JSR     CHSNS
                BNE     @x             ; (GW3: none queued, so the next poll's first read waits, in screen mode: the
                LDA     #1             ; wait sleeps; the console's mode doesn't read it)
                STA     f:EVWAIT
                BRA     INCHRI
@x:
                RTS

; KYBSIN (243): the next key in A (INCHRI: waited for); ^Z is the end, C set;
; else C clear.
KYBSIN:         JSR     INCHRI
                CMP     #ASCCTZ
                BNE     KB1X
                SEC
                RTS

KB1X:           CLC
                RTS

; --- POLKEY, CHKINT (GIOKYB.ASM 346; GWSTS.ASM 996) ---------------------------------------

; CHKINT: NEWSTT's look at the keys, every POLN statements; in screen
; mode (7d1) EVPOLL's at every statement (A, X, Y and the flags not kept:
; NEWSTT needs none).
; (CPU816, GW3: in screen mode EVPOLL's every 8th statement, the plan's section 5 and the owner's answer 7 (b): an
; OS_CALL each, where 1.x's read memory.)
CHKINT:         BIT     SCRMOD
                BPL     :+
                DEC     POLCNT
                BNE     @x
                LDA     #8
                STA     POLCNT
                JMP     EVPOLL
@x:             RTS
:                DEC     POLCNT
                BEQ     :+
                RTS
:               PHA
                LDA     #POLN
                STA     POLCNT
                PLA

; POLKEY: every key waiting read; ^C breaks, ^S waits for a key that isn't
; ^S (and that key is dropped, or breaks if it is ^C), the rest queued.
; A, X, Y and the flags kept.
POLKEY:         PHP
                PHA
                PHX
                PHY
                BIT     SCRMOD         ; 7d1: the event queue, what was printed
                BPL     GETKLP         ; on the screen first (a wait for a key
                JSR     TXSYNC         ; may follow: INPUT$, INKEY$)
                JSR     EVPOLL
                BRA     POLKYX

GETKLP:         LDY     #C_STAT
                JSR     BDOS
                CMP     #0
                BEQ     POLKYX
                LDA     #$FF
                LDY     #C_RAWIO
                JSR     BDOS
                CMP     #3
                BEQ     ITSCTC
                CMP     #$13
                BEQ     GOTCTS
                JSR     PKQUE
                BRA     GETKLP

GOTCTS:         LDA     #$FD           ; CNTCCN's pause: the next key
                LDY     #C_RAWIO
                JSR     BDOS
                CMP     #$13
                BEQ     GOTCTS
                CMP     #3
                BEQ     ITSCTC
                BRA     GETKLP

POLKYX:         PLY
                PLX
                PLA
                PLP
                RTS

; ITSCTC: the break. The keyboard queue emptied, both stacks and the text
; pointer as the statement began (SAVSTK, SAVTXT); then CNTCCN, which goes
; to STOP as GW-BASIC's does: "Break in 20", or in direct mode nothing.
; (The music's reset, SNDRST, is 7f's.)
ITSCTC:         JSL     B_SNDRST         ; 7f: the music stopped (POLKEY's SNDRST)
                JSR     KYBINI
                LDX     SAVSTK
                TXSS
                LDA     SAVSTK+1
                STA     SSP
                LDA     SAVSTK+2
                STA     SSP+1
                LDA     SAVTXT
                STA     TXTPTR
                LDA     SAVTXT+1
                STA     TXTPTR+1
                JSR     CNTCCN         ; (its return, popped by STOP's CONPOP)
CNTCCN:         BIT     SCRMOD         ; EDTBRK: to a new line, AUTO ended
                BPL     @con
                JSL     B_EDTBRK         ; (7d1: P6's, past the logical line)
                BRA     :+
@con:           JSR     CRDO
:               STZ     AUTFLG
                JSR     FINPRT
                LDA     CURLIN         ; $FF in direct mode: STOPRG makes it 0, no message
                AND     CURLIN+1
                JMP     STOPRG

; The keyboard queue (GIOKYB.ASM's KYBQDS): PKQUE puts A in (dropped if
; full), KYBGET takes one (C set if none), KYBINI empties it and then, as
; GIOKYB.ASM's does, FINPRT.
PKQUE:          PHX
                PHA
                LDX     KYBQIN
                TXA
                INC     A
                AND     #KYBQLN - 1
                CMP     KYBQOUT
                BEQ     @full
                STA     KYBQIN
                PLA
                STA     KYBQ,X
                PLX
                RTS
@full:          PLA
                PLX
                RTS

; --- CHSNS, INKEY$ (GIOKYB.ASM 520, 817) --------------------------------------------------

; CHSNS: the keys polled, then the next from the queue: Z clear and A the
; key, or Z set if none.
CHSNS:          JSR     POLKEY
                JSR     KYBGET
                BCS     @none
                LDX     #1             ; Z clear
                RTS
@none:          LDX     #0
                RTS

; INKEY$: a one-character string of the next key, or the null string (the
; 8086's DSEGZ, a zero in the data). A console key is one byte: the PC's
; two-byte keys and INKMAP are 7d's, with the screen's keyboard.
INKEY:          JSR     CHRGTR
                JSR     CHSNS
                BNE     :+
                JSR     YIELD          ; (GW5, the owner's answer 17: nothing waits, the slice given away, where
                BRA     NULRT          ;   group $04 has PROC_YIELD: 816/bdos.s)
:
                CMP     #0             ; 7d1: 0 and a scan code, the PC's two-byte
                BNE     INKEY1         ; key: only the screen's keyboard gives
                BIT     SCRMOD         ; them (in console mode a 0 is one key),
                BPL     INKEY1         ; and only if its scan code is queued
                JSR     KYBGET         ; (else the 0 alone: A still 0)
                BCS     INKEY1
                PHA
                LDA     #2
                JSR     STRINI         ; DSCTMP: its place
                LDA     DSCTMP+1
                STA     RBL
                LDA     DSCTMP+2
                STA     RBH
                LDA     #0
                STA     (RBL)
                LDY     #1
                PLA
                STA     (RBL),Y
                JMP     PUTNEW

INKEY1:         PHA
                JSR     STRIN1
                PLA
                STA     RDL
                JMP     SETSTR

NULRT:          LDA     #<DSEGZ
                STA     FACLO
                LDA     #>DSEGZ
                STA     FACLO+1
                LDA     #VT_STR
                STA     VALTYP
                RTS

.segment "CODEB"

;@@ p6/key.s
; Block P6's keyboard, from the event queue alone (hw/oodos.md, "The OEM
; layer": V2; 7d1). The project's own: the OEM's KEYINP, which on the PC
; maps the BIOS's keys, and its maps; KEYIN's and KEYSIN's waits follow
; GIOKYB.ASM's.
;
;   KEYEV     the resident EVPOLL's far call for each key pressed (A its HID
;             usage, X the modifiers), or repeating (EVPOLL's own repeat,
;             the owner's answer 8): its code queued (KYBQ) as the PC gives
;             it to INKEY$: a character, or 0 and a scan code for a key with
;             none; Ctrl-C the break (A = $80 back, EVPOLL's to take); Ctrl-S
;             the pause, here, until another key (dropped; Ctrl-C breaks);
;             Caps Lock GW-BASIC's own, on at start-up, its light by function
;             81's IN_LEDS. An unshifted F1-F10 (59-68, GIOKYB.ASM's
;             CHKFKY) whose soft key (STRTAB) has a text queues the text
;             instead, whole or not at all if the queue hasn't room for it
;             (7d2, the owner's answer 2; the source expands it as it is
;             read, CHSNS's GETFKY). Then the key's cooked twin drained (W1:
;             while function 11 says ready, function 6 reads and drops). A =
;             $40 back if the key repeats, else 0
;   KEYINI    Caps Lock on, its light
;   KTSET     7f: C clear, A nonzero if a key's trap is on (P3's POLUPD); C
;             set, KEY 15-20's definition n - 15 in A, X its shift state
;             (KBflag in EV_MODS's order: bit 0 Ctrl, 1 a Shift, 2 Alt, 6
;             Caps Lock; Num Lock's dropped: the owner's answer 15), Y the
;             key's HID usage (0 never: the home block's parse, from the scan
;             code)
;
; ON KEY(n) (7f, the manual's pp. 144-148): while a key's trap is on, a key
; pressed is matched before it is queued: keys 1-14 by the PC's code that
; KXLAT gives (0 and F1-F10's 59-68, the cursor keys' 72, 75, 77, 80), then
; 15-20 by their definitions (the usage, and the shift state: either Shift,
; Ctrl, Alt, Caps Lock as GW-BASIC latches it); a match is P3's EVTRP, and a
; key it traps (the trap on, a program running) is dropped, not queued
; (p. 145). Ctrl-C is the break before any trap (OO-1, recorded).
;   KEYSIN    the next byte of the keyboard queue, waited for with the
;             editor's cursor shown, the cooked keys drained each time round
;   KEYIN     the editor's next key: A AL; C set for a two-byte one, X its
;             first byte ($FF: an editor function, SCNDRV.ASM's control
;             codes); a PC two-byte key with no function (a function key with
;             no text, a shifted one) is passed over
;
; The US layout, as OOUI's UCHAR has it; the keypad as digits (Num Lock on).
; (7f: KTSET's entry is p6/scpag.s's, P6's last file.)
;@@

; KEYIN (GIOKYB.ASM 271): the editor's key. ESC is the line's delete
; (CHRLDL), as the PC's; 0 and a scan code an editor function by EDSCN.
KEYIN:          JSR     KEYSIN
                CMP     #0
                BNE     @one
                JSR     KEYSIN
                LDX     #EDCNT - 1
@f:             CMP     CS EDSCN,X
                BEQ     @fn
                DEX
                BPL     @f
                BRA     KEYIN          ; none: passed over (IGNNFK's null function keys)
@fn:            LDA     CS EDFUN,X
                LDX     #$FF
                SEC
                RTS
@one:           CMP     #27
                BNE     @c
                LDA     #CHRLDL
                LDX     #$FF
                SEC
                RTS
@c:             LDX     #0
                CLC
                RTS

; KEYSIN (GIOKYB.ASM 293): a byte from the keyboard queue (CHSNS: EVPOLL,
; then the queue). None waiting: the cursor shown where SCNPOS puts it,
; written to the card, and the wait; then the user's cursor (3: none).
KEYSIN:         JSR     A_CHSNS
                BNE     @got
                JSR     SCNPOS
                JSR     SETCSR
                JSR     FLUSH6
@w:             LDA     #1             ; (GW3: the queue empty, so the poll's first read waits: the wait sleeps)
                STA     f:EVWAIT
                JSR     A_CHSNS
                BEQ     @w
@got:           PHA
                LDA     #3
                STA     CSRTYP
                JSR     SETCSR
                PLA
                RTS

; KTRAP (7f): the key (KUSE, KMOD; KXLAT's KTWO, KC2) against the traps: C set
; back if P3's EVTRP took it (its trap on, a program running).
KTRAP:          LDA     KTWO           ; keys 1-14: F1-F10 (59-68), 72 75 77 80
                BEQ     @def
                LDA     KC2
                SEC
                SBC     #59
                CMP     #10
                BCC     @hit
                LDX     #3
:               LDA     KC2
                CMP     CS KCUR,X
                BEQ     @cur
                DEX
                BPL     :-
@def:           LDA     KMOD           ; 15-20: the shift state now: EV_MODS's
                LSR     A              ; left and right as one (bit 0 Ctrl, 1
                LSR     A              ; Shift, 2 Alt), Caps Lock bit 6
                LSR     A
                LSR     A
                ORA     KMOD
                AND     #$07
                BIT     CAPS
                BPL     :+
                ORA     #$40
:               STA     KTNX
                LDX     #NMKEYD - 1
@d:             LDA     KDUSE,X
                BEQ     @n
                CMP     KUSE
                BNE     @n
                LDA     KDFLG,X
                CMP     KTNX
                BEQ     @dhit
@n:             DEX
                BPL     @d
                CLC
                RTS
@cur:           TXA                    ; 11-14
                CLC
                ADC     #10
                BRA     @hit
@dhit:          TXA                    ; 15-20
                CLC
                ADC     #14
@hit:           CLC                    ; the key's event id
                ADC     #KEYOFF
                JSR     A_EVTRP          ; Z clear: trapped
                CLC
                BEQ     :+
                SEC
:               RTS

KEYINI:         LDA     #$FF
                STA     CAPS
                JMP     KLEDS

KEYEV:          STA     KUSE
                STX     KMOD
                CMP     #$39           ; Caps Lock
                BNE     @nc
                LDA     CAPS
                EOR     #$FF
                STA     CAPS
                JSR     KLEDS
                JMP     @none
@nc:            JSR     KXLAT
                JCS     @none
                LDA     KTWO
                BNE     @t
                LDA     KC1
                CMP     #3             ; ^C: the break
                BNE     @t
                LDA     #$80
                RTS
@t:             LDA     KTON           ; 7f: a key's trap on?
                BEQ     @nt
                JSR     KTRAP
                JCS     @none          ; trapped: not queued
@nt:            LDA     KTWO
                BNE     @q
                LDA     KC1
@ns:            CMP     #$13           ; ^S: the pause, what was printed on
                BNE     @q             ; the screen first (as LIST's lines)
                LDA     TXLEN
                BEQ     :+
                JSR     TXRUN
:               JMP     KPAUSE
@q:             SEC                    ; the queue's room
                LDA     KYBQOUT
                SBC     KYBQIN
                SEC
                SBC     #1
                AND     #KYBQLN - 1
                STA     KROOM
                LDA     KTWO           ; CHKFKY: F1-F10 unshifted, 59-68
                BEQ     @one
                LDA     KC2
                SEC
                SBC     #59
                CMP     #10
                BCS     @one
                ASL     A              ; its text, STRTAB + 16 x n
                ASL     A
                ASL     A
                ASL     A
                TAX
                STX     KSX
                LDY     #0
@len:           LDA     STRTAB,X
                BEQ     :+
                INX
                INY
                BRA     @len
:               TYA
                BEQ     @one           ; none: the PC's code, 0 and the scan code
                CPY     KROOM
                BEQ     :+
                BCS     @full          ; no room for it all: dropped
:               LDX     KSX            ; GETFKY's characters, queued now
@txt:           LDA     STRTAB,X
                BEQ     @full
                JSR     A_PKQUE        ; (X kept)
                INX
                BRA     @txt
@one:           LDA     KROOM          ; room for both bytes of a two-byte key
                CMP     #2
                BCC     @full
                LDA     KC1
                JSR     A_PKQUE
                LDA     KTWO
                BEQ     @full
                LDA     KC2
                JSR     A_PKQUE
@full:          LDA     #$40
                RTS
@none:          LDA     #0
                RTS

; KPAUSE: GIOKYB.ASM's CNTCCN pause: the queue read until a key that isn't
; ^S, dropped; ^C: A = $80 (the break), else 0.
; (GW3: the input group's queue, each event waited for: 816/scr.s's INRDW.)
KPAUSE:         JSR     INRDW
                BCS     @go            ; (the call refused: the pause ends)
                LDA     f:EVB + IE_KIND
                CMP     #IEK_KEY
                BNE     KPAUSE
                LDA     f:EVB + IE_FLAGS
                AND     #IEF_UP
                BNE     KPAUSE
                LDA     f:EVB + IE_MODS
                STA     KMOD
                LDA     f:EVB + IE_CODE
                STA     KUSE
                JSR     KXLAT
                BCS     KPAUSE
                LDA     KTWO
                BNE     @go
                LDA     KC1
                CMP     #$13
                BEQ     KPAUSE
                CMP     #3
                BNE     @go
                LDA     #$80
                RTS
@go:            LDA     #0
                RTS

; KXLAT: KUSE, KMOD a key's code: KC1, or (KTWO set) 0 and KC2, the scan
; code. C set: none.
KXLAT:          STZ     KTWO
                LDA     KUSE
                CMP     #$04
                JCC     KNO
                CMP     #$1E
                BCS     KX_pairs
                SEC                    ; a letter
                SBC     #$04
                TAX
                LDA     KMOD
                AND     #K_CTRL
                BEQ     :+
                TXA
                INC     A              ; ^A-^Z
                JMP     KONE
:               LDA     KMOD
                AND     #K_ALT
                BEQ     :+
                LDA     CS ALTLET,X
                JMP     KTW
:               TXA
                CLC
                ADC     #'a'
                TAX
                LDA     KMOD
                AND     #K_SHIFT
                BEQ     :+
                LDA     #$FF
:               EOR     CAPS           ; Shift against Caps Lock
                BPL     :+
                TXA
                AND     #$DF
                JMP     KONE
:               TXA
                JMP     KONE

KX_pairs:         CMP     #$39
                BCSX    KX_fkeys
                LDA     KMOD
                AND     #K_CTRL
                BEQ     KX_plain
                LDX     #CTLN - 1      ; Ctrl and a key: the PC's few
KX_c:             LDA     CS CTLU,X
                CMP     KUSE
                BEQ     KX_cf
                DEX
                BPL     KX_c
KNO:            SEC
                RTS

KX_cf:            LDA     CS CTLC,X
                JNE     KONE
                LDA     #3             ; Ctrl-2: 0, 3
                JMP     KTW

KX_plain:         LDA     KMOD
                AND     #K_ALT
                BEQ     KX_pl
                LDA     KUSE           ; Alt and a digit: 0, 120-129
                CMP     #$28
                BCC     :+
                CMP     #$2D           ; (7g's G6, F8; the manual's App. D)
                BCC     KNO            ; Alt and - or =: 0, 130, 131
                CMP     #$2F
                BCS     KNO
                SBC     #5             ; (C clear: 6 off, then ADC's C set 1 on: $2D 130)
:               ADC     #120 - $1E
                JMP     KTW

KX_pl:            LDA     KUSE
                CMP     #$2B           ; Shift-Tab: 0, 15
                BNE     :+
                LDA     KMOD
                AND     #K_SHIFT
                BEQ     :+
                LDA     #15
                JMP     KTW
:               LDA     KUSE
                SEC
                SBC     #$1E
                ASL     A
                TAX
                LDA     KMOD
                AND     #K_SHIFT
                BEQ     :+
                INX
:               LDA     CS KPAIR,X
                JEQ     KNO
KONE:           STA     KC1
                CLC
                RTS

KTW:           STA     KC2
                STZ     KC1
                LDA     #1
                STA     KTWO
                CLC
                RTS

KX_fkeys:         CMP     #$44           ; F1-F10: 59-68, Shift 84, Ctrl 94, Alt 104
                BCS     KX_nav
                CLC
                ADC     #59 - $3A
                TAX
                LDA     KMOD
                AND     #K_ALT
                BEQ     :+
                TXA
                CLC
                ADC     #45
                JMP     KTW
:               LDA     KMOD
                AND     #K_CTRL
                BEQ     :+
                TXA
                CLC
                ADC     #35
                JMP     KTW
:               LDA     KMOD
                AND     #K_SHIFT
                BEQ     :+
                TXA
                CLC
                ADC     #25
                JMP     KTW
:               TXA
                JMP     KTW

KX_nav:           CMP     #$49
                JCC     KNO
                CMP     #$53
                BCS     KX_pad
                SEC
                SBC     #$49
                TAX
                LDA     KMOD
                AND     #K_CTRL
                BEQ     :+
                LDA     CS NAVC,X
                JMP     KTW
:               LDA     CS NAVP,X
                JMP     KTW

KX_pad:           CMP     #$54
                JCC     KNO
                CMP     #$64
                JCS     KNO
                SEC
                SBC     #$54
                TAX
                LDA     CS KPAD,X
                JMP     KONE

; KLEDS: the keyboard's lights (function 81's IN_LEDS): Caps Lock as CAPS, Num Lock on.
KLEDS:
                LDA     CAPS           ; (GW3: by IN_CONFIG, 816/scr.s's KLED816)
                JMP     KLED816

; KTSET (7f): see above.
KTSET:          BCS     @def
                STA     KTON
                RTS
@def:           STA     KTNX
                TYA
                LDY     KTNX
                STA     KDUSE,Y
                TXA
                STA     KDFLG,Y
                RTS

.rodata

; KYBDSP: the keyboard's functions, by G_*.
KYBDSP:         .addr   KYBEOF         ; G_EOF
                .addr   KYBLOC         ; G_LOC
                .addr   KYBLOF         ; G_LOF
                .addr   KYBCLS         ; G_CLS
                .addr   SCNSWD         ; G_SWD
                .addr   DERBFM         ; G_RND
                .addr   KYBOPN         ; G_OPN
                .addr   KYBSIN         ; G_SIN
                .addr   SCNSOT         ; G_SOT
                .addr   SCNGPS         ; G_GPS
                .addr   SCNGWD         ; G_GWD
                .addr   SCNSCW         ; G_SCW
                .addr   SCNGCW         ; G_GCW
                .addr   DEVBIN         ; G_BIN
                .addr   DEVBOT         ; G_BOT

.segment "RODATAB"

; KPAIR: usages $1E-$38, unshifted and shifted; 0 none.
KPAIR:          .byte   "1!2@3#4$5%6^7&8*9(0)"
                .byte   13, 13, 27, 27, 8, 8, 9, 9, ' ', ' '
                .byte   "-_=+[{]}\|", 0, 0, ";:'", '"', "`~,<.>/?"
.assert * - KPAIR = 2 * ($39 - $1E), error, "KPAIR: two a usage"
; Ctrl and these: the PC's codes (0: Ctrl-2's two-byte 0, 3).
CTLU:           .byte   $1F, $23, $2D, $2F, $30, $31, $28, $2A
CTLC:           .byte   0, 30, 31, 27, 29, 28, 10, 127
CTLN            = * - CTLC
; ALTLET: Alt and a letter's scan code.
ALTLET:         .byte   30, 48, 46, 32, 18, 33, 34, 35, 23, 36, 37, 38, 50
                .byte   49, 24, 25, 16, 19, 31, 20, 22, 47, 17, 45, 21, 44
; NAVP, NAVC: Insert, Home, Page Up, Delete, End, Page Down, Right, Left,
; Down, Up ($49-$52), and with Ctrl.
NAVP:           .byte   82, 71, 73, 83, 79, 81, 77, 75, 80, 72
NAVC:           .byte   82, 119, 132, 83, 117, 118, 116, 115, 80, 72
KPAD:           .byte   "/*-+", 13, "1234567890."
; KCUR (7f): keys 11-14's codes, Cursor Up, Left, Right, Down (the manual's p. 148).
KCUR:           .byte   72, 75, 77, 80
; EDSCN, EDFUN: the editor's keys (the IBM editor's): Up, Down, Left,
; Right, Home, End, Ins, Del, Ctrl-Left, Ctrl-Right, Ctrl-End, Ctrl-Home.
EDSCN:          .byte   72, 80, 75, 77, 71, 79, 82, 83, 115, 116, 117, 119
EDFUN:          .byte   CHRUP, CHRDWN, CHRREG, CHRADV, CHRHOM, CHRAPP, CHRINS, CHRDEL
                .byte   CHRBKW, CHRFDW, CHRCLE, CHRERA
EDCNT           = * - EDFUN

.data

KUSE:           .res    1
KMOD:           .res    1
KC1:            .res    1
KC2:            .res    1
KTWO:           .res    1
KROOM:          .res    1              ; the queue's room
KSX:            .res    1              ; the soft key's text, its place in STRTAB
CAPS:           .res    1              ; bit 7: Caps Lock on
KTON:           .res    1              ; 7f: nonzero while a key's trap is on (KTSET)
KTNX:           .res    1              ;   KTSET's and KTRAP's
KDUSE:          .res    NMKEYD         ; KEY 15-20: each one's usage (0: none, or never),
KDFLG:          .res    NMKEYD         ;   and its shift state
