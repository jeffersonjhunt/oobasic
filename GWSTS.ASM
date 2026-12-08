; GWSTS.ASM @@HEADER@@ pieces: p3/gwsts.s, p3/oem.s(own), p4/gwsts.s, p6/gwsts.s, p7/event.s, p7/play.s, p7/time.s, p8/far4.s(own), p8/far6.s(own), p8/sound.s(own), res/far4.s(own), res/todo_i1.s(own)

.include "OOBASIC.INC"
.include "os.inc"

.export ADVERR, BEEP, CHDIR, CLSP, COLORP, COMS, CSRLNP, DATES, DATESP, EOSCHK2, EVP7, EVTRP, GET, GMOD
.export GTPRMS, GWWIDP, HPENST, JOYF, JOYFP, KEYSP, LCOPY, LOCATP, MKDIR, ONGOTP, ONSETP, PENTST, PFCERR
.export PLAYP, PLAYS, PLONP, PLYN, PUT, RMDIR, SCNDEV, SCNINT, SCRNFP, SCRNP, SETEV1, SETGSB, SKEYOP, SOUND
.export SWIDP, TIMERS, TIMES, TIMESP, TIMOFP, TIMONP, TIMPOL, TRPTBL, TSTCEV, VARPT2, XFUNP
.import APAGE, APGSET, ATTR, A_ADVERR, A_BDOS, A_CHRGTR, A_CONINT, A_EVTRP, A_FCERR, A_FDIVS, A_FRCSNG
.import A_FRESTR, A_FRMEVL, A_GETBYT, A_MAKINT, A_PARCHK, A_PENTST, A_PUTNEW, A_QINT, A_STRINI, A_TIMHK
.import A_TSTCEV, BANDS, BEATS, BGC, BLKNEW, BRDC, B_BEEPP, B_DATESP, B_GPUTG, B_JOYFP, B_LCPYP, B_ONSETP
.import B_PLAYP, B_PLONP, B_SOUNDP, B_TIMESP, B_TIMOFP, B_TIMONP, CHRGTR, CLRSCN, COMARM, CRTWID, CSRX, CSRY
.import DECFETB, DIR816, DOSND, DPUTG, DRVON, DSCTMP, ERROR, EVB, FCERR, FETCHRB, FETCHZB, FGC, FKYADV, FLUSH
.import FRESTR, FRETRP, FRMEVL, GCELL, GCLS, GCOLOR, GETBYT, GMODE, GPSTAT, GWCNT, ISB, KEYDSP, KEYSW, LINCNT
.import LINLEN, MACLNGB, MCLC2B, MCLXEQB, MMODE, MSCALE, MSN, MSNOW, NOTE1L, NOTEHZ, NOTELN, NOTEU, NPAGES
.import OCTAVE, OFFTRP, ONTRP, P6IN, P6OUT, PGINIT6, PLYST, PTRAIL, PTRGTN, PUTC, PUTNEW, REQTRP, SCNBRK
.import SCNPOS, SCNSWI, SCRATR, SCRINP, SCRMOD, SCROUT, SNEND, SNERR, STPTRP, STRINI, STRTAB, SYNCHB, SYNCHR
.import TH0, TIMCNT, TIMN, TIMNXT, TIMON, TIMREQ, TXSYNC, VALSC2B, VPAGE, VSHOW, xDH, xDL

ERRPAE          = 75                   ; Path/File access error
ERRPNF          = 76                   ; Path not found
GMTILE          = 1                    ; the modes (P5's GMODEV)
GMMONO          = 2
GMM10           = 3                    ; 7e5: SCREEN 10, 11, 12
GMM12           = 5
GMM13           = 6                    ; 7g: SCREEN 13
PMAX            = 4                    ; 7e5: the stub's GTPRMS's list (PREGS), the first 4
CB_FIRE2        = CB_FIRE * 2          ; the second fire button (the DE-9 sticks have one)
ERRADV          = 73                   ; Advanced Feature

.macro  MOVB7   dst, src
                LDA     src
                STA     dst
.endmacro

.code

;@@ p8/far4.s
; P4's statements' stubs, in the home block (the project's own; 7c's file
; layer, hw/oodos.md, "The plan, phase 7"). Each statement of block P4 that
; STMDSP or STMDSX names (p8/home.s) is reached through a stub here, a far
; call to its banked routine and back to NEWSTT, as p8/far3.s's are. FARCALL
; keeps A and the flags both ways, so the banked routine starts with
; CHRGTR's character and flags, as the statement would.
;
;   OPEN      OPEN mode, [#]n, name[, len] and OPEN name [FOR mode] AS [#]n
;             [LEN = len] (p4/gio86.s OPEN)
;   CLOSE     CLOSE [[#]n[, [#]n ...]] (p4/gio86.s CLOSE)
;   RESET     RESET (p4/giodsk.s RESET)
;   LOADS     LOAD name[,R] (DSKCOM.ASM's LOAD and LRUN3, p4/dskcom.s LOADP
;             and LOADP2)
;   HLRUN     RUN name[,R] and a program named on the command line, from
;             the resident LRUN (res/far4.s): a home block entry, S set back
;             to HOMSTK first, as for HREADY; LOAD with its flag 1
;   MERGES    MERGE name (DSKCOM.ASM's MERGE, p4/dskcom.s MERGEP)
;   SAVES     SAVE name[,A|,P] (DSKCOM.ASM's SAVE, p4/dskcom.s SAVEP)
;   FILES     FILES [name] (p4/giodsk.s FILESP)
;   KILL      KILL name (p4/giodsk.s KILL)
;   NAME      NAME old AS new (p4/giodsk.s NAME)
;   CHDIR     CHDIR, MKDIR, RMDIR path: the directory hook, X which of the
;   MKDIR     three (p4/oem.s DIRHK; OO-1: words the 1983 table hasn't,
;   RMDIR     p2/ibmres.s)
;   FIELD     FIELD [#]n, w AS v$, ... (p4/dskcom.s FIELD)
;   LSET      LSET, RSET v$ = s$ (p4/dskcom.s LSET, RSET)
;   RSET
;   PUT       PUT, GET [#]n[, record] (p4/gwsts.s PUTP, GETP); a graphics
;   GET       PUT or GET, P5's GPUTG (7e3)
;   BSAVE     BSAVE name, offset, length and BLOAD name[, offset] (7c's
;   BLOAD     tail): BPARMS here, then p4/gio86.s BSAVEP and BLOADP
;   CHAIN     CHAIN [MERGE] name[, [line][, ALL][, DELETE range]]
;             (FIVEO.ASM's CHAIN, p8/chain.s CHAINP, by JSR since F3's M4;
;             its end, CHNRET, from LDBIN here and from MAIN, p8/gwmain.s)
;
; LOAD, RUN name and MERGE end in the main loop, as the 8086's do: from the
; home block, never from P4. P4 opens file 0 and reads it, and returns what
; comes next: SCRTCH (which resets both stacks) between LOADP and LOADP2,
; then MAIN (a text file: its lines are read as typed, p8/gwmain.s MAIN),
; RUNC and READY or NEWSTT (a tokenised one, BINLOD's end), or SCRTCH and
; Out of memory (OUTLOD). MERGE's MAIN drops NEWSTT's return first, as
; its POP CX does (EDTMAI). SAVE returns, or (",A") goes to LIST, which
; lists to file 0; READY then closes it (FINPRT). CHAIN too: CHAINP (the
; home block's p8/chain.s since F3's M4, its file opened and its load begun
; by P4) does its steps 1-5 and returns which way step 6 goes, CHAIN MERGE's
; MAIN (OKGETM's: NEWSTT's return dropped first, as MERGE's) or CHNENT's
; SCRTCH and file read, LOAD's (CHNSCR); at the load's end CHNRET moves the
; variables back and sets TXTPTR, and NEWSTT runs the program from here (the 8086's
; JMP NEWSTT in CHNRET). None leaves a far call's frame behind: each far
; call has returned before the stub goes on.
;@@

; PUT, GET (7e3): GWSTS.ASM's PARSE's test here: "(" or "@" after the word
; is the graphics statement (P5's GPUTG, the corners there: the owner's
; answer 1), and so is GET's STEP (answer 5: the IBM manual's p. 115, a
; relative first corner; a file's GET can't begin with it), in screen mode,
; TXBUF emptied first (P5's rows pass through it: answer 3). Anything else,
; and every graphics form in console mode, P4's PUTP and GETP as before
; (Advanced Feature for the graphics there, its GRPVER).
PUT:            CMP     #'('
                BEQ     :+
                CMP     #'@'
                BNE     PUTF
:               BIT     SCRMOD
                BPL     PUTF
                LDX     #1
                BRA     GPUTH

PUTF:           JSR     PUTP
                RTS

GET:            BIT     SCRMOD
                BPL     GETF
                CMP     #'('
                BEQ     :+
                CMP     #'@'
                BEQ     :+
                CMP     #STEP_TK
                BNE     GETF
:               LDX     #0
GPUTH:          PHX
                JSR     TXSYNC
                PLA
                JSL     B_GPUTG
                RTS

GETF:           JSR     GETP
                RTS

CHDIR:          LDX     #0
                BRA     DIRGO

MKDIR:          LDX     #1
                BRA     DIRGO

RMDIR:          LDX     #2
DIRGO:          JSR     DIRHK
                RTS

;@@ res/far4.s
; P4's resident stubs (the project's own): what resident code calls of the
; file layer, block P4 (hw/oodos.md, "The plan, phase 7": 7c), each a far
; call to its banked routine and back to its caller. FARCALL keeps A, X, Y
; and the flags both ways. P4's statements' stubs (OPEN, CLOSE, RESET) are
; in the home block, p8/far4.s, since only its STMDSP and STMDSX name them.
;
;   CLSALL    every file closed (p4/gio86.s CLSALP), for END, CLEARC (RUN,
;             NEW, CLEAR) and SYSTEM; A kept. OO-1: with no file open
;             (FILOPN, res/oem.s) there is nothing to close, and no far call
;   FILFUN    EOF(n), LOC(n), LOF(n) from FUNDSP (res/tables.s), the
;             function in X as FINGO has it (p4/gio86.s FILFNP)
;   FIXINP    INPUT$(n[, [#]f]) from EVAL (res/gweval.s): FILFUN with X 0
;             (p4/dskcom.s FIXINPP)
;   JOYF      7f: PEN(n), STICK(n), STRIG(n) from FUNDSP (res/tables.s): P7's
;             JOYFP, X the function as FINGO has it (here beside FILFUN, its
;             like: one far call for three)
;   LPOS      LPOS(n) from FUNDSP (res/tables.s): GIOLPT.ASM's, P4's
;             (p4/giolpt.s LPOS), beside LPT1:'s file
;   LRUN      RUN "file" (DSKCOM.ASM's LRUN), from the resident RUN, and a
;             program named on the command line (INITSA): S set back to
;             HOMSTK, as res/home.s's GOREADY does, then the home block's
;             HLRUN (p8/far4.s), LOAD's way with its flag 1, which never
;             returns: it ends in the main loop or an error (its SCRTCH
;             resets the stack). TXTPTR is at the file's name.
;
; None but LRUN ever jumps into the statement loop: each returns through its
; stub, or ends in an error.
;
; And one variable P4 reads (OO-1):
;
;   MAXREC    /S:, the most a random file's LEN may be: GW-BASIC's own
;             default, 128, or /S:n's n, 1 to 32,767 (OO-1, F3: the owner's
;             answer 2; W4's 1,024 gone, as records are moved a 128-byte
;             record at a time through the FDB's buffer). Resident, so
;             start-up (P2's WASS) sets it from the command line.
;@@

JOYF:           JSL     B_JOYFP
                RTS

;@@ p3/gwsts.s
; GWSTS.ASM's VARPTR$, in block P3 (hw/oodos.md, "The plan, phase 7"),
; reached from the resident VARPTR (res/gweval.s) by its stub (res/far3.s):
;
;   VARPT2   VARPTR$(v): a 3-byte string, v's type and the address of its
;             value (low, high), as VARPTR gives it
;
; It returns by PUTNEW, a tail call into resident code that returns to EVAL's
; caller (the far call rule).
;
; And step e's, GWSTS.ASM's general event trapping code (955-1275), with
; GWRAM.ASM's TRPTBL:
;
;   SEVSTT SET1EV   event-id ON, OFF or STOP, for a class's statement, and
;   SEVALL EVSET    for one event, for a class's every event (0), and the
;                   change itself (the statements, KEYSTT, COMS, STRIGS,
;                   PENS, are 7c's and 7f's: entries)
;   EVADR           an event id to its flag's address in TRPTBL
;   ONGOTP GETSUB   ON's test for ON KEY(n), ON COM(n), ON PEN, ON STRIG(n)
;   SETGSB          ON event GOSUB's line for an event (p3/gwmain.s's ONGSB0)
;   EVTRP EVCLR     a source's event signalled, reset, or tested and reset
;   TSTCEV          (the sources are 7c's to 7f's: entries)
;   EOSCHK EOSCH1   the statement must end here
;
; Each returns by RTS or ends in an error. The events are numbered from 0 in
; TRPTBL's order: PENOFF, KEYOFF, COMOFF, STROFF (gwbasic.inc).
;@@

; LCOPY: LCOPYS, LCOPY [n]: n 0 if not given (a byte, GETBYT), and the
; statement's end; then LCPY, the OEM's copy of the screen to the printer:
; OO-1, P6's LCPYP in screen mode (7d2; n taken and not used, the owner's
; answer 9), Advanced Feature in console mode (the console's screen is
; OODOS's, AGENTS.md).
LCOPY:         STZ     RDL            ; DL: 0, the default
                BEQ     NOPARM         ; the statement's end
                JSR     GETBYT
NOPARM:         JSR     EOSCHK
                BIT     SCRMOD
                BPL     @adv
                JSL     B_LCPYP          ; LCPY
                RTS
@adv:           JMP     ADVERR

;@@ p8/far6.s
; The screen statements' stubs, in the home block (the project's own; 7d1,
; hw/oodos.md, "The plan, phase 7"). Each far calls its routine in block P6
; (p6/gwsts.s) in screen mode, and is Advanced Feature in console mode, as it
; was (the owner's answer 7). FARCALL keeps A and the flags both ways.
;
;   WIDTH     GIO86.ASM's WIDTHS: WIDTH n[,m], the screen's (GWWID: screen
;             mode only); WIDTH #f,n a file's (FILWID); WIDTH LPRINT n
;             LPT1's; WIDTH "device",n the device's set-width function, by
;             P4's DEVSWD (SCRN: and KYBD: the screen's too, P6's SWIDP, so
;             screen mode only, and refused here in console mode before
;             DEVSWD, whose SCNSWD would set SCRN:'s width: SCNDEV, 7d2's
;             review round 1, F2; CONS: Bad file mode; a disk Bad file name;
;             P4's room: 7d2's answer 7). The file, LPRINT and printer
;             forms work in console mode too (7d2's answer 6). OO-1: the
;             device's name is evaluated twice, once here for its type and
;             once by P4's NAMSCN (a recorded deviation: only a user
;             function with side effects could tell)
;   COLOR CLS SCREEN LOCATE KEY   GWSTS.ASM's (KEY: 7d2)
;
; 7e5 (U0, the space plan's M6; the owner's answers to it of 2026-11-19 and
; to the 7e5 plan, 2026-11-20): each stub here parses its statement's
; arguments, GWSTS.ASM's SCNINT, EOSCHK and GTPRMS translated (moved from P6,
; their code unchanged), with the checks that need nothing of P6's (CLS's n,
; LOCATE's 0, its column against LINLEN, its cursor, start and stop: the
; OEM's CSRATR), then makes the one far call it made before, the values in
; the pseudo-registers, to the same entry of P6's, which checks what needs
; its state (LOCATE's line against LINCNT and the key line, WIDTH's rows,
; the mode's colours) and acts. KEY n,"text" is all here (STRTAB is
; resident), the line then drawn again by P6's KEYDP. In console mode every
; stub is Advanced Feature first, nothing parsed.
;@@

; GTPRMS (GWSTS.ASM 359): byte parameters to the statement's end, each one
; there or not: PCNT of them, PFLG,X nonzero for one given, PVAL,X its value.
; OO-1: every PFLG cleared first, so one past PCNT reads "not given" (the
; 8086's are on its stack, counted; SCRSTT reads the pages' flags whatever
; the count: a COLOR's third parameter was taken for SCREEN's apage). 7e5:
; then the list in the pseudo-registers for P6's PREGS: RDL PCNT, RDH a bit
; for each given (bit 0 the first), RBL on the values.
GTPRMS:         STZ     PTRAIL         ; (7g) no comma at the end yet
                LDX     #PMAX - 1
:               STZ     PFLG,X
                DEX
                BPL     :-
                STZ     PCNT
@l:             JSR     SCNINT
                LDX     PCNT
                BCS     @null
                STA     PVAL,X
                LDA     #$FF
                STA     PFLG,X
                INC     PCNT
                LDA     SNEND
                BNE     @x
                LDA     PCNT
                CMP     #PMAX
                BCC     @l
                JMP     FCERR
@null:          LDA     SNEND          ; nothing at the end: not counted
                BEQ     :+
                STX     PTRAIL         ; (7g) after a comma (PCNT not 0): COLOR's
                BRA     @x
:
                STZ     PFLG,X
                STZ     PVAL,X
                INC     PCNT
                LDA     PCNT
                CMP     #PMAX
                BCC     @l
                JMP     FCERR
@x:             LDX     #PMAX - 1      ; 7e5: the list to the pseudo-registers
@m:             LDA     PFLG,X
                CMP     #1
                ROL     RDH
                LDA     PVAL,X
                STA     RBL,X
                DEX
                BPL     @m
                LDA     PCNT
                STA     RDL
                RTS

; SCNDEV: Z set in console mode if the device NAMSCN has just taken is
; SCRN: or KYBD: (its string's descriptor still at RBL, FRESTR's; its text
; read by PTR2, which NAMSCN's caller doesn't use again). A name NAMSCN
; takes with its ":" fifth, none second, is a device's (a disk's has one
; letter before it; there are no devices of 2 or 3), and of the devices'
; (CONS, LPTn, COMn the others) only SCRN and KYBD end in N and D.
SCNDEV:         LDA     SCRMOD
                BMI     @no            ; screen mode: P6's SWIDP
                LDA     (RBL)
                CMP     #5
                BCC     @no
                LDY     #1
                LDA     (RBL),Y
                STA     PTR2
                INY
                LDA     (RBL),Y
                STA     PTR2+1
                LDY     #1
                LDA     (PTR2),Y
                CMP     #':'
                BEQ     @no            ; a disk's
                LDY     #4
                LDA     (PTR2),Y
                CMP     #':'
                BNE     @no
                DEY
                LDA     (PTR2),Y
                AND     #$DF           ; upper case
                CMP     #'N'
                BEQ     @x
                CMP     #'D'
@x:             RTS
@no:            LDA     #1             ; Z clear
                RTS

;@@ p4/gwsts.s
; GWSTS.ASM's PUT and GET, translated, in block P4, the file layer
; (hw/oodos.md, "The plan, phase 7": 7c):
;
;   PUTP GETP       PUT and GET: a "(" or "@" after the word is the graphics
;                   statement's, Advanced Feature here (GRPVER): since 7e3
;                   the home block's stubs send it to P5's GPUTG in screen
;                   mode, so only console mode's comes here; anything else
;                   is a file's (DPUTG, p4/gio86.s)
;
; Their stubs are in the home block (p8/far4.s), as STMDSX's statements'
; are. A is the character after the word, CHRGTR's (FARCALL keeps it).
;@@

; PUT, GET (GWSTS.ASM 404): X the PUT flag (1) or GET's (0), the 8086's CX.
PUTP:           LDX     #1
                BRA     PARSE

GETP:           LDX     #0
PARSE:          CMP     #'('
                BEQ     GRPVER
                CMP     #'@'
                BNE     DSKVER
GRPVER:         JMP     ADVERR         ; console mode's (7e3: GPUTG is P5's)

DSKVER:         JMP     DPUTG

; --- SCNINT, EOSCHK, GTPRMS (GWSTS.ASM 432, 359; 7e5: moved from P6) -------------------

; SCNINT: an optional byte parameter. C clear: A its value, PTERM what ended
; it (a comma or ")" passed over); C set: none (A 0). SNEND nonzero when the
; statement ended there (the 8086's ZF).
SCNINT:         DECW    TXTPTR
                JSR     CHRGTR
                BEQ     @nomore
                CMP     #','
                BEQ     @omit
                JSR     GETBYT
                PHA
                DECW    TXTPTR
                JSR     CHRGTR
                BEQ     @trmok
                CMP     #','
                BEQ     @trmcom
                CMP     #')'
                BEQ     @trmcom
                PLA
                JMP     FCERR
@trmcom:        STA     PTERM
                INCW    TXTPTR
                STZ     SNEND
                PLA
                CLC
                RTS
@trmok:         STA     PTERM
                LDA     #1
                STA     SNEND
                PLA
                CLC
                RTS
@omit:          INCW    TXTPTR
                STA     PTERM
                STZ     SNEND
                LDA     #0
                SEC
                RTS
@nomore:        STA     PTERM
                LDA     #1
                STA     SNEND
                LDA     #0
                SEC
                RTS

; EOSCHK: the statement must end here, else Syntax error.
EOSCHK2:        DECW    TXTPTR
                JSR     CHRGTR
                BEQ     :+
                JMP     SNERR
:               RTS

; EOSCHK (GWSTS.ASM 467): the statement must end at TXTPTR (EOSCHK) or after
; it (EOSCH1), else Syntax error.
EOSCHK:         DECW    TXTPTR         ; back up the text pointer
EOSCH1:         JSR     CHRGTR         ; the next character, spaces skipped
                BEQ     EOSCKX         ; the end of the statement
                JMP     SNERR

EOSCKX:         RTS                    ; GWSTS.ASM 473

; --- VARPT2 (GWSTS.ASM 512) --------------------------------------------------------------

; TXTPTR at the "$": "(", the variable (PTRGTN: PTR 0 if there is none, an
; Illegal function call), ")". The type and the address go on the 6502's
; stack round STRINI (which may collect), as on the 8086's.
VARPT2:        JSR     CHRGTR         ; past the "$"
                JSR     SYNCHR
                .byte   '('
                JSR     PTRGTN
                JSR     SYNCHR
                .byte   ')'
                LDA     PTR            ; undefined: Illegal function call
                ORA     PTR+1
                BNE     VARRT2
                JMP     FCERR

; VARRT2 (GWSTS.ASM 528)
VARRT2:         LDA     PTR+1          ; the address
                PHA
                LDA     PTR
                PHA
                LDA     VALTYP         ; the type
                PHA
                LDA     #3
                JSR     STRINI         ; DX: 3 bytes (DSCTMP's address)
                PLA
                STA     (RDL)          ; byte 0: the type
                LDY     #1
                PLA
                STA     (RDL),Y        ; bytes 1 and 2: the address
                INY
                PLA
                STA     (RDL),Y
                JMP     PUTNEW         ; the FAC at it

; --- General event trapping (GWSTS.ASM 955) ---------------------------------------------

; SEVSTT (GWSTS.ASM 1023): "(" event-id ")" and ON, OFF or STOP, then the
; statement's end (EOSCH1), for a class's statement: CL the class's count of
; events, CH its first event id; TXTPTR at the "(". Event-id 0 is the whole
; class (SEVALL); n is the class's n-th event, but STRIG's, whose 0, 2, 4 and
; 6 are halved (ROR AL,1, bit 0 into bit 7, so an odd one comes out 128 or
; more). Past the class: Illegal function call. The 8086's JGE is a signed
; compare, kept: an id of 128 or more passes it (as negative), and would be
; a flag past TRPTBL's end. OO-1 (G10, the owner's, 2026-11-14; the guard is
; 7c's, whose COM statement first calls SEVSTT): such an id is Illegal
; function call too, as PC-BASIC gives it, never a write past the table.
SEVSTT:         LDA     RCL            ; save the class's count and first id
                PHA
                LDA     RCH
                PHA
                JSR     SYNCHR
                .byte   '('
                JSR     GETBYT         ; A: the class-relative event-id
                PHA
                JSR     SYNCHR
                .byte   ')'
                PHA                    ; ON, OFF or STOP
                JSR     EOSCH1         ; past it; the statement must end
                PLA                    ; DX: ON, OFF or STOP
                STA     RDL
                PLA                    ; AL: the event-id
                STA     RAL
                PLA                    ; CX: the class's count and first id
                STA     RCH
                PLA
                STA     RCL
                LDA     RAL
                LDX     RCH
                CPX     #STROFF        ; STRIG(x)?
                BNE     SEVST1
                LSR     A              ; ROR AL,1: 0, 1, 2 or 3
                BCC     SEVST2
                ORA     #$80
                BRA     SEVST2

; SEVST1 (GWSTS.ASM 1040)
SEVST1:         CMP     #0
                BEQ     SEVALL         ; 0: every event of the class
                DEC     A              ; 0-relative
; SEVST2 (GWSTS.ASM 1044)
SEVST2:         STA     RAL
                LDX     RDL            ; save ON, OFF or STOP
                PHX
                SEC                    ; JGE: signed, at or past the count?
                SBC     RCL
                BVC     :+
                EOR     #$80
:               BPL     FCERR1         ; not in range
                LDA     RAL            ; G10: and unsigned (OO-1), so never
                CMP     RCL            ; past TRPTBL
                BCS     FCERR1
                LDA     RAL            ; the event id
                CLC
                ADC     RCH
                JSR     EVADR          ; DX: its flag
                PLA                    ; A: ON, OFF or STOP
; SET1EV (GWSTS.ASM 1057): one event ON, OFF or STOP (A), its flag at DX.
SET1EV:         JSR     EVSET
                RTS

; SETEV1 (OO-1, 7f): event X ON, OFF or STOP (A, the token; another Syntax
; error), for the home block's KEY(n), PEN, PLAY and TIMER statements, their
; parse their stubs' (the space plan's answer 1).
SETEV1:         PHA
                TXA
                JSR     EVADR          ; DX: its flag
                PLA
                BRA     SET1EV

FCERR1:         JMP     FCERR          ; GWSTS.ASM 1060

; SEVALL (GWSTS.ASM 1068): every event of the class ON, OFF or STOP (DL), CH
; its first id, CL its count. The 8086's LOOPNE also tests Z from ADD DX,3,
; which is never set (DX is TRPTBL's address and more).
SEVALL:         LDA     RDL            ; save ON, OFF or STOP
                PHA
                LDA     RCH            ; AL: the class's first id
                STZ     RCH            ; CX: the count
                JSR     EVADR          ; DX: its flag
                PLA                    ; A: ON, OFF or STOP
SEVAL1:         JSR     EVSET          ; A and DX kept
                TAY
                CLC                    ; DX: the next event's flag
                LDA     RDL
                ADC     #3
                STA     RDL
                BCC     :+
                INC     RDH
:               TYA
                DEC     RCL
                BNE     SEVAL1
                RTS

SNERR1:         JMP     SNERR          ; GWSTS.ASM 1061

; EVSET (GWSTS.ASM 1083): one event's trap ON, OFF or STOP (A, the token),
; its flag at DX; another token is Syntax error. A, DX and CX are kept, as
; the 8086 keeps its registers (its BX, the text pointer, is TXTPTR here);
; RBL and X are used.
EVSET:          PHA
                LDX     RDL            ; BX: the flag
                STX     RBL
                LDX     RDH
                STX     RBH
                CMP     #ON_TK
                BEQ     EVON
                CMP     #OFF_TK
                BEQ     EVOFF
                CMP     #STOP_TK
                BNE     SNERR1
EVSTP:          JSR     STPTRP         ; GWSTS.ASM 1095: stop the event
                BRA     EVONX

EVON:           JSR     ONTRP          ; GWSTS.ASM 1097: enable it
                BRA     EVONX

EVOFF:          JSR     OFFTRP         ; GWSTS.ASM 1099: disable it
EVONX:          PLA                    ; GWSTS.ASM 1100
                RTS

; EVADR (GWSTS.ASM 1110): DX the address of event A's flag, TRPTBL + 3 * A,
; in 16 bits as the 8086's AX (AH 0). A is used.
EVADR:          STZ     RDH            ; DX = AX: the event id
                STA     RDL
                ASL     A              ; AX + AX
                ROL     RDH
                CLC
                ADC     RDL            ; + DX: 3 * the id
                BCC     :+
                INC     RDH
:               CLC
                ADC     #<TRPTBL
                STA     RDL
                LDA     RDH
                ADC     #>TRPTBL
                STA     RDH
                RTS

; ONGOTP (GWSTS.ASM 1140): from ON (p3/gwmain.s NTOERR), A the token after
; ON, TXTPTR at it. ON KEY(n), ON COM(n), ON PEN, ON STRIG(n): C clear, CH the
; event's id, CL 1 (the most line numbers its GOSUB takes), TXTPTR backed up
; for CHRGTR to the event's last character (")", or PEN's second byte).
; Anything else: C set, TXTPTR as it came, for ON's numeric form. A is the
; character at TXTPTR either way. A two-byte token ($FD-$FF and a byte) is
; compared as AX, CH its first byte; a one-byte token with CH 0 (the 8086's
; AH, which ON's dispatch left 0). The text pointer saved goes on the 6502's
; stack, as the 8086's PUSH BX. OO-1 (7f; the source has neither): ON
; PLAY(n) and ON TIMER(n), n a formula (the manual's 1-32 and 1-86,400),
; which P7's ONSETP checks and keeps (A 0 PLAY, 1 TIMER).
ONGOTP:         LDX     TXTPTR+1       ; the text pointer, in case it isn't ours
                PHX
                LDX     TXTPTR
                PHX
                STZ     RCH            ; assume a one-byte token
                CMP     #$FD           ; a two-byte token?
                BCC     NT2BTK         ; not $FF, $FE or $FD
                STA     RCH            ; CH: its first byte
                JSR     CHRGTR         ; A: its second
; NT2BTK (GWSTS.ASM 1147): AX against each event's token.
NT2BTK:         LDX     RCH
                CMP     #KEY_TK        ; $KEY2B: ON KEY(n)?
                BNE     @com
                CPX     #0
                BNE     @com
                LDA     #KEYOFF        ; CX: the class's first id and count
                LDX     #NMKEYT
                BRA     ONFUNC
@com:           CMP     #COM_XS        ; $COM2B: ON COM(n)?
                BNE     @pen
                CPX     #$FE
                BNE     @pen
                LDA     #COMOFF
                LDX     #NMCOMT
                BRA     ONFUNC
@pen:           CMP     #PEN_FN        ; $PEN2B: ON PEN?
                BNE     NTONPN
                CPX     #$FF
                BNE     NTONPN
                LDA     #PENOFF        ; CX: 256 * PENOFF
                STA     RCH
                STZ     RCL
                JSR     CHRGTR         ; the next token
                BRA     ONSTM

; NTONPN (GWSTS.ASM 1159)
NTONPN:         CMP     #STRIG_FN      ; $STR2B: ON STRIG(n)?
                BNE     @not
                CPX     #$FF
                BNE     @not
                LDA     #STROFF
                LDX     #NMSTRT
                BRA     ONFUNC
@not:           CPX     #$FE           ; OO-1 (7f): ON PLAY(n), ON TIMER(n)?
                BNE     @no
                LDY     #0
                CMP     #PLAY_XS
                BEQ     @pt
                INY
                CMP     #TIMER_XS
                BNE     @no
@pt:            PHY
                JSR     CHRGTR         ; past the token
                JSR     SYNCHR
                .byte   '('
                JSR     FRMEVL         ; n
                JSR     SYNCHR
                .byte   ')'
                PLA
                JSL     B_ONSETP         ; P7: n checked and kept; A the event's id
                STA     RCH
                STZ     RCL
                JMP     ONSTM
@no:            PLX                    ; not an event: the entry's text pointer
                STX     TXTPTR
                PLX
                STX     TXTPTR+1
                SEC                    ; C set: not an event
                BRA     ONGOTX

ONFUNC:         STA     RCH            ; (the 8086's MOV CX before each test)
                STX     RCL
; ONFUN (GWSTS.ASM 1171): "(" n ")": n - 1 (STRIG's n halved, ROR as SEVSTT's)
; must be below the class's count (unsigned), else Illegal function call.
ONFUN:          JSR     GETSUB         ; A: the event's number in (x)
                DEC     A              ; 0-relative (if not STRIG(x))
                LDX     RCH
                CPX     #STROFF        ; STRIG(x)?
                BNE     ONFUN1
                INC     A              ; STRIG's number back
                LSR     A              ; ROR AL,1: 0, 1, 2 or 3
                BCC     ONFUN1
                ORA     #$80
; ONFUN1 (GWSTS.ASM 1178)
ONFUN1:         CMP     RCL            ; at or past the count?
                BCC     :+
                JMP     FCERR          ; FCERR2: Illegal function call
:               STA     RCL            ; CL: the event's index
; ONSTM (GWSTS.ASM 1182)
ONSTM:          CLC                    ; CH: the event's id
                LDA     RCH
                ADC     RCL
                STA     RCH
                LDA     #1             ; CL: at most one line number
                STA     RCL
                PLA                    ; the saved text pointer dropped
                PLA
                DECW    TXTPTR         ; back for CHRGTR
                CLC                    ; C clear: an event
; ONGOTX (GWSTS.ASM 1188): A the token back (C kept).
ONGOTX:         LDA     (TXTPTR)
                RTS

; GETSUB (GWSTS.ASM 1191): past the token, then "(" a byte ")": A the byte.
; CX is kept.
GETSUB:         LDA     RCL
                PHA
                LDA     RCH
                PHA
                JSR     CHRGTR         ; skip the current token
; GETSU2 (GWSTS.ASM 1193)
GETSU2:         JSR     SYNCHR
                .byte   '('
                JSR     GETBYT         ; the event class's index
                PHA
                JSR     SYNCHR
                .byte   ')'
                PLA
                PLX
                STX     RCH
                PLX
                STX     RCL
                RTS

; SETGSB (GWSTS.ASM 1207): event A's GOSUB line, DX (the line's link, or 0),
; after its flag in TRPTBL. DX is kept; RSI is used (the 8086 keeps SI).
SETGSB:         LDX     RDL            ; save the line's pointer
                PHX
                LDX     RDH
                PHX
                JSR     EVADR          ; DX: the event's flag
                LDA     RDL            ; SI: the flag
                STA     RSI
                LDA     RDH
                STA     RSI+1
                PLA                    ; DX: the line's pointer back
                STA     RDH
                PLA
                STA     RDL
                LDY     #1             ; at SI + 1
                STA     (RSI),Y
                INY
                LDA     RDH
                STA     (RSI),Y
                RTS

; EVTRP (GWSTS.ASM 1222): event A has happened, from its source (7c-7f's; the
; test trigger, p3/trptst.s, in 7b): its trap requested (REQTRP) if it is on
; and a program is running (not CURLIN 65535). Z set back: not trapped. (The
; 8086's comment says NZ for that; its code gives Z, kept.) DX and CX are
; kept (the 8086 keeps DX, CX and BX); A, X, RBL are used.
EVTRP:          LDX     RDL            ; save DX
                STX     EVSVDX
                LDX     RDH
                STX     EVSVDX+1
                LDX     CURLIN         ; direct mode: no event trapping
                INX
                BNE     @run
                LDX     CURLIN+1
                INX
                BEQ     NOT_ON         ; (Z set)
@run:           JSR     EVADR          ; DX: the event's flag
                LDX     RDL            ; BX: the flag
                STX     RBL
                LDX     RDH
                STX     RBH
                LDA     (RBL)
                AND     #T_ON          ; Z clear if trapping is on for it
                BEQ     NOT_ON
                PHP
                JSR     REQTRP         ; on: issue a request
                PLP
; NOT_ON (GWSTS.ASM 1236): DX back, the flags kept.
NOT_ON:         PHP
                LDX     EVSVDX
                STX     RDL
                LDX     EVSVDX+1
                STX     RDH
                PLP
                RTS

; PENTST (OO-1, 7g's G6, F3; the manual's p. 248): PEN(n)'s, P7's JOYFP, A
; n (0-9): with the pen off (its flag's T_ON clear: PEN ON never given, or
; PEN OFF since) Illegal function call; PEN STOP leaves it on. Else PEN(0)
; goes on as TSTCEV (A is PENOFF, 0), PEN(1)-(9) back at once.
PENTST:         PHA
                LDA     TRPTBL + PENOFF ; the pen's flag
                LSR     A              ; T_ON into C
                PLA                    ; (Z: n is 0)
                BCC     @fc
                BEQ     TSTCEV
                RTS
@fc:            JMP     FCERR
.assert T_ON = 1 && PENOFF = 0, error, "PENTST: T_ON in bit 0, PEN(0)'s A the pen's event"

; TSTCEV (GWSTS.ASM 1259): test and clear event A (its index from 0): BX
; (RBL, RBH, the 8086's result) -1 if it had happened (T_REQ), else 0; its
; request freed (FRETRP). DX is used.
TSTCEV:         JSR     EVADR          ; DX: the event's flag
                LDX     RDL            ; BX: the flag
                STX     RBL
                LDX     RDH
                STX     RBH
                LDA     (RBL)          ; the event's state
                PHA
                JSR     FRETRP         ; reset the request (T_REQ cleared)
                PLA
                LDX     #0             ; BX 0: not occurred
                AND     #T_REQ
                BEQ     TSTEVX
                DEX                    ; BX -1: it occurred
; TSTEVX (GWSTS.ASM 1270)
TSTEVX:         STX     RBL
                STX     RBH
                RTS

; --- COMS, LCOPYS (GWSTS.ASM 1280, 227) ------------------------------------------------

; COMS: COMS, COM(n) ON, OFF or STOP: SEVSTT for the COM class (NMCOMT
; events from COMOFF), TXTPTR at the "(". The trap's flag is set as the
; source sets it. OO-1 (7g, ON COM(n): the home block's HPOLL): a port whose
; trap goes from OFF to ON has its count taken afresh at the next poll
; (COMARM's CA_FRESH and CA_LOOK), so bytes that came while it was off are
; forgotten (the manual's p. 198); from STOP it isn't (7g's review r1, R13:
; the poll kept its count, and STOP remembers).
COMS:          LDY     TRPTBL + 3 * (COMOFF + 1) ; the flags before (A, the
                PHY                    ; character, kept for SEVSTT's SYNCHR)
                LDY     TRPTBL + 3 * COMOFF
                PHY
.assert NMCOMT = 2, error, "COMS: two ports"
                LDY     #NMCOMT
                STY     RCL
                LDY     #COMOFF
                STY     RCH
                JSR     SEVSTT
                LDX     #0             ; COM1, then COM2
                LDY     #CA_FRESH | CA_LOOK
@p:             PLA
                AND     #T_ON
                BNE     @n             ; on before: no change of count
                LDA     TRPTBL + 3 * COMOFF,X
                AND     #T_ON
                BEQ     @n             ; not on now
                TYA
                TSB     COMARM
@n:             TYA                    ; the next port's bit
                AND     #$FF - CA_LOOK
                ASL     A
                ORA     #CA_LOOK
                TAY
                INX
                INX
                INX
                CPX     #3 * NMCOMT
                BNE     @p
                RTS

;@@ p8/sound.s
; The home block's stubs for 7f's statements (hw/oodos.md, "The plan, phase
; 7": 7f, sound, input and events; block P7's), the project's own. In a file
; of its own, the home block's last, so its entry comes after the others
; (tools/gwgen.py numbers them by file, then by line):
;
;   HPENST    PEN and STRIG as statements (the resident NEWSTX's, TXTPTR at
;             the function's byte; GWSTS.ASM's PENS and STRIGS): PEN ON, OFF
;             or STOP (both modes: the owner's answer 4) by P3's SETEV1 on
;             PENOFF (the source's RDPEN call has no light pen to switch:
;             none, 7e4's answer 1); STRIG(n) ON, OFF or STOP by P3's SEVSTT,
;             STRIG ON and STRIG OFF taken and doing nothing (the source's),
;             both Advanced Feature in console mode (answer 4)
;   SOUND     SOUND x,y: P7's SOUNDP in screen mode; Advanced Feature in
;             console mode (the owner's answer 4: it needs the event queue)
;   BEEP      BEEP: P7's BEEPP, in both modes (answer 3)
;   DATES     DATE$ = string, TIMES TIME$ = string: P7's DATESP, TIMESP, both
;             modes (the owner's answer 4)
;   TIMERS    TIMER ON, OFF, STOP (OO-1; the manual's p. 344): ON TIMER(n)'s
;             trap by P3's SETEV1 on TIMOFF; TIMER ON sets the tick hook
;             first (P7's TIMONP), TIMER OFF takes it off (TIMOFP); both modes
;   PLAYS     PLAY string: P7's PLAYP in screen mode; Advanced Feature in
;             console mode (answer 4). OO-1 (7f): PLAY ON, OFF or STOP, ON
;             PLAY(n)'s trap, by P3's SETEV1 on PLYOFF; PLAY ON then P7's
;             PLONP (branch C: with the buffer empty, no remembered trap)
;@@

HPENST:         LDA     (TXTPTR)
                CMP     #PEN_FN
                BEQ     @pen
                BIT     SCRMOD         ; STRIG: screen mode only
                BPL     SADV
                JSR     CHRGTR
                CMP     #'('
                BNE     @onoff
                LDA     #NMSTRT        ; STRIG(n): SEVSTT's class
                STA     RCL
                LDA     #STROFF
                STA     RCH
                JSR     SEVSTT
                RTS
@onoff:         CMP     #ON_TK         ; STRIG ON, STRIG OFF: nothing more
                BEQ     :+
                CMP     #OFF_TK
                BNE     SSNERR
:               JSR     CHRGTR
                BNE     SSNERR
                RTS
@pen:           LDX     #PENOFF
; EVSTM: X the event; TXTPTR before its ON, OFF or STOP: the token, the
; statement's end, then SETEV1 (Syntax error for another token).
EVSTM:          PHX
                JSR     CHRGTR
                BEQ     SSNERR         ; nothing: Syntax error
                PHA
                JSR     CHRGTR         ; the statement's end
                BNE     SSNERR
                PLA
                PLX
                JSR     SETEV1
                RTS

SSNERR:         JMP     SNERR

SOUND:          BIT     SCRMOD
                BPL     SADV
                JSL     B_SOUNDP
                RTS

SADV:           JMP     ADVERR

BEEP:           JSL     B_BEEPP
                RTS

PLAYS:          BIT     SCRMOD
                BPL     SADV
                CMP     #ON_TK         ; PLAY ON, OFF, STOP: its trap
                BEQ     @on
                CMP     #OFF_TK
                BEQ     :+
                CMP     #STOP_TK
                BNE     @play
:               DECW    TXTPTR         ; (EVSTM takes the token by CHRGTR)
                LDX     #PLYOFF
                BRA     EVSTM
@on:            DECW    TXTPTR         ; PLAY ON: then, the buffer empty, a
                LDX     #PLYOFF        ;   remembered trap dropped (P7's PLONP:
                JSR     EVSTM          ;   the manual's p. 212, note 2)
                JSL     B_PLONP
                RTS
@play:          JSL     B_PLAYP
                RTS

DATES:          JSL     B_DATESP
                RTS

TIMES:          JSL     B_TIMESP
                RTS

TIMERS:         PHA                    ; (review round 1, C4: the statement's end
                JSR     CHRGTR         ; checked before anything is done)
                BEQ     :+
                JMP     SNERR
:               PLA
                PHA
                CMP     #ON_TK         ; TIMER ON: the tick hook first; OFF: off
                BNE     :+
                JSL     B_TIMONP
:               PLA
                PHA
                CMP     #OFF_TK
                BNE     :+
                JSL     B_TIMOFP
:               PLA
                LDX     #TIMOFF
                JSR     SETEV1         ; (another token: Syntax error)
                RTS

;@@ res/todo_i1.s
; Stand-ins of step I1 (7a's interpreter frame), the project's own: what the
; frame reaches that is a later sub-phase's. Each gives Advanced Feature
; (error 73) until its sub-phase translates it (ledger.txt):
;
;   ADVERR        the statements and functions of 7b to 7g in STMDSP, STMDSX
;                 and EVALX (AUTO, RENUM, EDIT, the files, the screen, the
;                 sound and the rest)
;
; (LRUN, RUN "file", went at 7c's LOAD step: res/far4.s.)
;
; (LHSMID, MID$ as a statement, went at 7b's step a2: res/far3.s.)
;@@

ADVERR:         LDA     #ERRADV
                JMP     ERROR

;@@ p3/oem.s
; The OEM layer's part in block P3 (the project's own; hw/oodos.md, "The
; plan, phase 7": 7c, and the owner's decision of 2026-11-13): the directory
; hook, moved from P4 by the IBM spec's fix-up (review round 1, P4's room).
; OODOS has no directories, so CHDIR, MKDIR and RMDIR (GWSTS.ASM's, Advanced
; Feature in the 1983 source, which has no word for them) all come here, and
; a later OODOS directory call replaces only this routine:
;
;   DIRHK   X 0 CHDIR, 1 MKDIR, 2 RMDIR; the path a string formula (a number
;           is Type mismatch, as NAMFIL's names are). CHDIR to "\", "." or ""
;           (the root, the only directory) is done; any other CHDIR and any
;           RMDIR are Path not found (76); MKDIR is Path/file access error
;           (75), as GW-BASIC gives them under MS-DOS.
;
; Their stubs are in the home block (p8/far4.s), as STMDSX's statements' are.
; DIRHK returns by RTS, or ends in an error.
;@@

DIRHK:          PHX
                JSR     FRMEVL         ; the path
                JSR     FRESTR         ; a string, its temporary freed; RBL its descriptor
; OODOS 2.x (the owner's answer 12 (a)): the name a path, 816/dos.s's
; DIR816 the statement (FS_CHDIR, FS_MKDIR, FS_DELETE of a folder).
                LDA     (RBL)
                STA     RCL
                LDY     #1
                LDA     (RBL),Y
                STA     PTR2
                INY
                LDA     (RBL),Y
                STA     PTR2+1
                PLX
                JMP     DIR816
                PLX
                BNE     NOTCHD
                LDA     (RBL)          ; CHDIR: "" is the root
                BEQ     DIROK
                CMP     #1
                BNE     ERPNF
                LDY     #1
                LDA     (RBL),Y
                STA     PTR
                INY
                LDA     (RBL),Y
                STA     PTR+1
                LDA     (PTR)
                CMP     #$5C           ; "\"
                BEQ     DIROK
                CMP     #'.'
                BEQ     DIROK
ERPNF:          LDA     #ERRPNF
                JMP     ERROR

NOTCHD:         DEX                    ; RMDIR
                BNE     ERPNF
                LDA     #ERRPAE        ; MKDIR
                JMP     ERROR

DIROK:          RTS

.segment "CODEB"

;@@ p6/gwsts.s
; GWSTS.ASM's screen statements, translated, in block P6 (hw/oodos.md,
; "The plan, phase 7": 7d1, U4), with the OEM's parts they call (SWIDTH,
; SETCLR, SCRSTT: the OO-1's, the project's own; CSRATR the home block's
; since 7e5). Each is reached in
; screen mode only, from its home block stub (p8/far6.s) or the resident
; evaluator's (res/oem.s); in console mode they stay Advanced Feature (the
; owner's answer 7).
;
;   CLSP      CLS [n]: the active page cleared (CLRSCN), the cursor home;
;             in a graphics mode (7e1) the graphics' page too (P5's GCLS),
;             CLS 1 the graphics alone, CLS 2 the text alone
;   LOCATP    LOCATE [y][,[x][,[cursor][,[start][,stop]]]]
;   GWWIDP    WIDTH n[,m] for the screen: 40 or 80 columns, 25 or 30 rows
;             (30: decision 8's OO-1 extension); the pages cleared; in a
;             graphics mode (7e1) the mode: 40 SCREEN 1, 80 SCREEN 2
;   SWIDP     WIDTH "SCRN:",n (P4's SCNSWD, GIOSCN.ASM's): A the width,
;             40 or 80 with the rows kept, 255 (the source's infinite) no
;             change; Advanced Feature in console mode (7d2's answer 6)
;   COLORP    COLOR [fg][,[bg][,border]]: each 0-255 (the manual's p. 41,
;             note 4; 7g's G6, F5), its low bits taken: fg's 5 (0-15 the
;             colour, 16 on blinking), bg's 4 (its low 3 shown), the
;             border's 4; in a graphics mode
;             (7e1) P5's GCOLOR: COLOR [background][,palette]
;   SCRNP     SCREEN [mode][,[burst][,[apage][,vpage]]]: modes 0, 1 and 2
;             (7e1: 1 and 2 P5's GMODE, their text on layer 1 over the
;             graphics; the others Illegal function call), SCREEN 0's pages
;             0-3 at 80 columns, 0-7 at 40 (the owner's answer 6), a
;             graphics mode's 0 only; vpage apage's if not given
;   SCRNFP    SCREEN(y,x[,z]): the cell's character, or with z not 0 its
;             attribute
;   CSRLNP    CSRLIN: the line the next character goes on (GTLINE)
;   KEYSP     KEY ON, KEY OFF, KEY LIST, KEY n,"text" (7d2; KEY(n) is 7f's,
;             Advanced Feature until then: the owner's answer 5)
;   SKEYOP    SKEYON at start-up (P2's PRNTND, in screen mode with no
;             program named: the owner's answer 1)
;
; 7e5 (U0, the space plan's M6): the statements' arguments are parsed by
; their home block stubs (p8/far6.s: SCNINT, GTPRMS and the parses, moved
; there), which far call these once, as before, with the values in the
; pseudo-registers; each entry here checks what needs P6's state (LINCNT,
; KEYSW, the mode) and acts. KEY n,"text" is written by its stub (STRTAB is
; resident) and the line drawn again by P6's KEYDP (p6/scpag.s). SCREEN('s
; parse is its own (SFINT: the owner's answer 7 to the 7e5 plan).
;@@

; --- PREGS (7e5: M6) ---------------------------------------------------------------------

; PREGS: the home block's GTPRMS (p8/far6.s), from the pseudo-registers:
; RDL the count, RDH a bit for each given (bit 0 the first), RBL on their
; values (0 not given); PCNT, PFLG,X ($80 given, else 0) and PVAL,X for the
; first PMAX, as GTPRMS left them.
PREGS:          LDA     RDL
                STA     PCNT
                LDX     #0
@u:             LDA     RBL,X
                STA     PVAL,X
                LDA     #0
                LSR     RDH
                ROR     A
                STA     PFLG,X
                INX
                CPX     #PMAX
                BCC     @u
                RTS

; --- CLS (GWSTS.ASM 104) ------------------------------------------------------------------

; CLSP: A n, 0-2 (the OEM's: 0 all, 1 graphics, 2 text; 0 not given),
; checked by the stub.
CLSP:           STA     LOCP
                JSR     P6IN
                LDA     GMOD           ; 7e1: a graphics mode's page, P5's GCLS
                BEQ     @t             ; (carry set: CLS 1, the graphics alone)
                LDA     LOCP
                JSR     GCLS
                BCS     @x
@t:             JSR     CLRSCN
@x:             JMP     P6OUT

; --- LOCATE (GWSTS.ASM 120) ---------------------------------------------------------------

; LOCATP: from the stub, which has parsed and checked the rest (the column
; on the line, the cursor, its start and stop): RDL the line, RDH bit 7 not
; given; RBL the column, RBH bit 7 not given.
LOCATP:         LDA     RDL
                STA     LOCY
                LDA     RBL
                STA     LOCX
                LDA     RDH
                STA     LOCG
                LDA     RBH
                STA     LOCG + 1
                JSR     P6IN
                LDA     LOCY
                BIT     LOCG           ; the line not given: the cursor's
                BPL     YLCPRM
                JSR     GTLINE
                STA     LOCY
YLCPRM:         LDA     LINCNT         ; the last row: LINCNT, less 1 with the key
                CLC                    ; line (KEYSW $FF: 7d2), the line compared
                ADC     KEYSW          ; with it, so no row wraps (255 is past it)
                CMP     LOCY
                BCC     GOFCER
                BIT     LOCG + 1       ; the column not given: the cursor's
                BPL     :+
                JSR     SCNPOS
                LDA     xDH
                STA     LOCX
:               MOVB7   CSRX, LOCX     ; SCNLOC
                MOVB7   CSRY, LOCY
                JMP     P6OUT          ; (CSRDSP's user cursor, 3: none shown, answer 9)

GOFCER:         JMP     A_FCERR

; --- WIDTH (GWSTS.ASM 190) ----------------------------------------------------------------

; GWWIDP: from the stub: RDL the columns (LINLEN if not given), RBL the
; rows, RBH bit 7 not given (LINCNT then).
GWWIDP:         LDA     RDL
                STA     LOCX
                LDA     RBL
                BIT     RBH
                BPL     :+
                LDA     LINCNT
:               STA     LOCY
                JSR     P6IN
                LDA     LOCX
                CMP     LINLEN
                BNE     :+
                LDA     LOCY
                CMP     LINCNT
                BEQ     @x             ; no change
:               JSR     SWIDTH
                BCS     GOFCER
@x:             JMP     P6OUT

SWIDP:          BIT     SCRMOD
                BMI     :+
                JMP     A_ADVERR
:               CMP     #255
                BEQ     @x
                STA     LOCX
                JSR     P6IN
                LDA     LINCNT
                STA     LOCY
                JSR     SWIDTH
                BCS     GOFCER
                JMP     P6OUT
@x:             RTS

; SWIDTH (the OEM's): LOCX columns (40, 80), LOCY rows (25, 30): the
; driver set for them, every page cleared, page 0 active and shown, home.
; 7e1: in a graphics mode WIDTH chooses the mode (PC-BASIC's): 40 SCREEN 1,
; 80 SCREEN 2, 25 rows only; the same mode, nothing. 7e5 (the owner's answer
; 4, the OO-1's): in SCREEN 10 and 11 the pair's other at the other width
; (80 in SCREEN 10 is SCREEN 11, 40 in 11 is 10), in SCREEN 12 80 alone,
; their 30 rows only. 7g (G2a): SCREEN 13 as SCREEN 12, 80 alone.
SWIDTH:         LDA     GMOD
                BEQ     @txt
                LDX     #GMTILE        ; the pair: 1 and 2, 25 rows; or 10 and 11, 30
                LDA     #25
                LDY     GMOD
                CPY     #GMM10
                BCC     :+
                LDX     #GMM10
                LDA     #30
:               CMP     LOCY
                BNE     @bad
                LDA     LOCX
                CMP     #40
                BEQ     @w
                CMP     #80
                BNE     @bad
                INX
                CPY     #GMM12         ; SCREEN 12's and 13's 80: itself
                BCS     @same
                BRA     @c
@w:             CPY     #GMM12         ; SCREEN 12's and 13's 40: none
                BCS     @bad
@c:             CPX     GMOD
                BEQ     @same
                STX     NMODE
                JMP     SMODE
@same:          CLC
                RTS
@txt:           LDA     LOCX
                CMP     #40
                BEQ     :+
                CMP     #80
                BNE     @bad
:               LDA     LOCY
                CMP     #25
                BEQ     SWSET
                CMP     #30
                BEQ     SWSET
@bad:           SEC
                RTS

; SWSET: SWIDTH's LOCX and LOCY, checked (SMODE's). The border black (the
; IBM manual's p. 367: a change of width clears the screen and sets it so;
; the foreground and background as they were).
SWSET:          STZ     BRDC
                LDA     LOCX
                LDX     LOCY
                JSR     SCNSWI
                STZ     APAGE
                STZ     VPAGE
                JSR     PGINIT6
                JSR     SCNBRK
                JSR     CLRSCN         ; (SCNCLR's KEYDSP: the key line on the new last line)
                JSR     VSHOW
                CLC
                RTS

; --- COLOR (GWSTS.ASM 244) ----------------------------------------------------------------

COLORP:         JSR     PREGS          ; 7e5: the stub's GTPRMS
                JSR     P6IN
                LDA     GMOD           ; 7e1: a graphics mode's, P5's GCOLOR
                BNE     @g
                JSR     SETCLR
                JCS     GOFCER
                JMP     P6OUT
@g:             LDA     PVAL           ; the background, the palette
                STA     RDL
                LDA     PFLG
                STA     RDH
                LDA     PVAL + 1
                STA     RBL
                LDA     PFLG + 1
                STA     RBH
                LDA     PCNT
                JSR     GCOLOR
                JCS     GOFCER
                JMP     P6OUT

; SETCLR (the OEM's): at most 3: the foreground, background and border, each
; 0-255 (GETBYT's), one not given kept. OO-1 (7g's G6, F5; the owner's
; answer 3 (a)): the low bits taken, where 7d1 refused past 31, 15 and 15:
; the foreground's 5, the background's 4 and the border's 4. The attribute
; then the PC's: blink in bit 7 (16-31), the background's 3 bits in 6-4, the
; foreground in 3-0 (the layer's BLINK mode: bit 7 blinks, 3 background bits).
SETCLR:         LDA     PCNT
                CMP     #4
                BCS     @bad
                LDX     FGC
                LDA     PFLG
                BEQ     :+
                LDA     PVAL
                AND     #$1F
                TAX
:               STX     NFG
                LDX     BGC
                LDA     PFLG + 1
                BEQ     :+
                LDA     PVAL + 1
                AND     #$0F
                TAX
:               STX     NBG
                LDX     BRDC
                LDA     PFLG + 2
                BEQ     :+
                LDA     PVAL + 2
                AND     #$0F
                TAX
:               CPX     BRDC
                STX     BRDC
                PHP
                MOVB7   FGC, NFG
                MOVB7   BGC, NBG
                AND     #$07
                ASL     A
                ASL     A
                ASL     A
                ASL     A
                STA     ATTR
                LDA     FGC
                AND     #$0F
                ORA     ATTR
                STA     ATTR
                LDA     FGC
                AND     #$10
                BEQ     :+
                LDA     ATTR
                ORA     #$80
                STA     ATTR
:               PLP
                BEQ     :+
                JSR     BANDS          ; the border changed: the bands, and
                JSR     VSHOW          ; the card's own
:               CLC
                RTS
@bad:           SEC
                RTS

; CSRLNP: TXTPTR at CSRLIN's token: the FAC CSRLIN.
CSRLNP:         JSR     P6IN
                JSR     GTLINE
                STA     RBL
                STZ     RBH
                JSR     A_MAKINT
                JSR     A_CHRGTR
                PHP
                JSR     P6OUT
                PLP
                RTS

; GTLINE (GWSTS.ASM 273): A the line the next character goes on: CSRY, or
; the next if the cursor is past the line's end and that won't scroll.
GTLINE:         LDA     CSRY
                LDX     CSRX
                CPX     LINLEN
                BCC     @x
                BEQ     @x
                LDX     LINCNT
                DEX
                STX     LOCP
                CMP     LOCP
                BCS     @x
                INC     A
@x:             RTS

; --- SCREEN(, CSRLIN (GWSTS.ASM 258) ------------------------------------------------------

FCERGO:         JMP     A_FCERR

; SFINT (7e5: the owner's answer 7): SCREEN('s byte parameter, as SCNINT
; (GWSTS.ASM's) takes one that must be there: none (the statement's end, or
; a comma) Illegal function call, else GETBYT's value in A, PTERM what ended
; it (a comma or ")" passed over; the statement's end not).
SFINT:          DECW    TXTPTR
                JSR     A_CHRGTR
                BEQ     FCERGO
                CMP     #','
                BEQ     FCERGO
                JSR     A_GETBYT
                PHA
                DECW    TXTPTR
                JSR     A_CHRGTR
                STA     PTERM
                BEQ     @x
                CMP     #','
                BEQ     @p
                CMP     #')'
                BNE     FCERGO
@p:             INCW    TXTPTR
@x:             PLA
                RTS

; SCRNFP: TXTPTR at SCREEN's token in a formula: SCREEN(y,x[,z]), the FAC
; its value. In a graphics mode (the IBM manual, pp. 310-311): z Illegal
; function call, and a blank cell whose pixels aren't all 0 is 0 (the text
; is over the graphics here, so a character there is the character).
SCRNFP:         JSR     P6IN
                JSR     A_CHRGTR
                JSR     SYNCHB
                .byte   '('
                JSR     SFINT          ; y, 1-LINCNT
                STA     LOCY
                DEC     A
                CMP     LINCNT
                BCS     FCERGO
                JSR     SFINT          ; x, 1-LINLEN
                STA     LOCX
                DEC     A
                CMP     LINLEN
                BCS     FCERGO
                STZ     LOCP
                LDA     PTERM
                CMP     #')'
                BEQ     SCRCHR
                JSR     SFINT          ; z
                STA     LOCP
                LDA     PTERM
                CMP     #')'
                BNE     FCERGO
                LDA     GMOD           ; z in text mode only (the IBM manual's
                BNE     FCERGO         ; p. 310)
SCRCHR:         MOVB7   xDL, LOCY
                MOVB7   xDH, LOCX
                LDA     LOCP
                BEQ     :+
                JSR     SCRATR
                BRA     SCRENX
:               JSR     SCRINP
                LDX     GMOD           ; a graphics mode: 0 for a blank cell over
                BEQ     SCRENX         ; graphics (p. 311; P5's GCELL looks at the
                CMP     #' '           ; 8 x 8 pixels under it)
                BNE     SCRENX
                LDX     LOCY
                DEX
                STX     RDL
                LDX     LOCX
                DEX
                STX     RCL
                JSR     GCELL
                LDA     #' '
                BCC     SCRENX
                LDA     #0
SCRENX:         STA     RBL
                STZ     RBH
                JSR     A_MAKINT
                DECW    TXTPTR
                JSR     A_CHRGTR
                PHP
                JSR     P6OUT
                PLP
                RTS

; --- SCREEN (GWSTS.ASM 350) ---------------------------------------------------------------

SCRNP:          JSR     PREGS          ; 7e5: the stub's GTPRMS
                JSR     P6IN
                JSR     SCRSTT
                BCS     GOFCER2
                JMP     P6OUT

GOFCER2:        JMP     A_FCERR

; SCRSTT (the OEM's): the mode (0, 1, 2; as it is if not given: 7e1; 3-9
; and 14 on Illegal function call; 7e5: 10, 11 and 12 the OO-1's own, modes
; 3-5, an OO-1 extension past the IBM manual's 0-2; 7g: and 13, mode 6,
; bitmap 640); the burst taken and
; passed over; the active page and the visual one, SCREEN 0's (a graphics
; mode has one, CGA's: 0 only). A change of mode (SMODE) sets the new one up
; (P5's GMODE: its page, its palette, layer 0) and the text for it: its
; colours the PC's (7, or the mode's 3 or 1 on 0, transparent over the
; graphics), 40 columns for SCREEN 1, 80 for SCREEN 2, SCREEN 0 the width
; the mode left (40 after SCREEN 1, 80 after SCREEN 2: PC-BASIC's), 25 rows, every page cleared, on layer 1 over the graphics (VSHOW).
; The same mode again changes nothing (PC-BASIC's: the picture stays).
SSBAD:          SEC                    ; (7e5: within reach)
                RTS

SCRSTT:         LDA     PCNT
                CMP     #5
                BCS     SSBAD
                LDX     GMOD
                LDA     PFLG
                BEQ     @m
                LDX     PVAL
                CPX     #GMMONO + 1
                BCC     @m
                TXA                    ; 7e5: SCREEN 10-12, modes 3-5 (C set)
                SBC     #10 - GMM10
                CMP     #GMM10
                BCC     @bad           ; SCREEN 3-9: no such mode
                CMP     #GMM13 + 1
                BCS     @bad           ; 14 on (7g: 13 the OO-1's)
                TAX
@m:             STX     NMODE
                TXA
                BEQ     @s0
                LDA     PFLG + 2       ; a graphics mode: page 0 only
                BEQ     :+
                LDA     PVAL + 2
                BNE     @bad
:               LDA     PFLG + 3
                BEQ     :+
                LDA     PVAL + 3
                BNE     @bad
:               CPX     GMOD
                BEQ     @ok
                JMP     SMODE
@s0:            LDX     APAGE
                LDA     PFLG + 2
                BEQ     :+
                LDX     PVAL + 2
                CPX     NPAGES
                BCS     @bad
:               STX     NAP
                LDA     PFLG + 3
                BEQ     :+
                LDX     PVAL + 3
                CPX     NPAGES
                BCS     @bad
:               STX     NVP            ; (not given: apage's)
                LDA     GMOD           ; from a graphics mode: SCREEN 0 first
                BEQ     :+
                JSR     SMODE
                BCS     @bad
:               LDA     NAP
                CMP     APAGE
                BEQ     :+
                STA     APAGE
                JSR     APGSET         ; the cache written back and forgotten
                JSR     KEYDSP         ; the key line on the new page
:               LDA     NVP
                CMP     VPAGE
                BEQ     @ok
                STA     VPAGE
                JSR     VSHOW
@ok:            CLC
                RTS
@bad:           SEC
                RTS

; SMODE (7e1): the mode NMODE, from another (SCRSTT, SWIDTH); carry set,
; nothing changed, if P5 can't set it up (the card's memory taken).
SMODE:
                LDA     NMODE
                JSR     GMODE
                BCS     @x
                LDX     NMODE
                STX     GMOD
                LDA     CS MODEFG,X    ; the text's colours: COLOR 7,0 or the mode's
                STA     FGC
                STA     ATTR
                STZ     BGC
                STZ     BRDC
                LDA     CS MODEW,X     ; its width (SCREEN 0: the current, CRTWID)
                BNE     :+
                LDA     CRTWID
:               STA     LOCX
                LDA     #25            ; 25 rows; 7e5: SCREEN 10-12 the layer's 30
                CPX     #GMM10
                BCC     :+
                LDA     #30
:               STA     LOCY
                JMP     SWSET
@x:
                LDA     GMOD           ; (GW4: refused, the old graphics mode's surfaces already freed, 816/gfx.s's
                BEQ     :+             ; G8MODE: SCREEN 0 instead, and the error)
                STZ     NMODE
                JSR     SMODE
:               SEC
                RTS

;@@ p7/play.s
; GWSTS.ASM's PLAY (541-822), in block P7 (hw/oodos.md, "The plan, phase 7":
; 7f), on P7's own copy of MACLNG (p7/maclng.s) and the OEM's DONOTE
; (p7/sound.s: the card's music sequencer, its tone generator voice):
;
;   PLAYP     PLAY string (the home block's stub, screen mode: the owner's
;             answer 4): MACLNG with PLYTAB
;   PLAYN     PLAY(n) (XFUNP's): the notes in MB's buffer (p7/sound.s
;             GWCNT: the card's waiting, and the one sounding, the owner's
;             answer 1 to branch C's plan); 0 in MF (the manual's p. 255) or
;             with no music started in this run; n parsed and not used;
;             console mode Advanced Feature (the owner's answer 4)
;
; Each command as the source's, its number in DX (1 if none) and C set if
; one was given (MACLNG's). What the OO-1 does differently:
;   - a note is one entry of the statement's note block, its gate time MN's
;     7/8, MS's 3/4 or the whole (ML), where the source sends the shortened
;     note and then a pause (PLYNO6-PLYNO9): so MB's 32 entries are the
;     manual's 32 notes; the length and the gate are the source's 2.5 ms
;     units as us, exactly (x 2,500: branch C's answer 4);
;   - the octave: the manual's (the owner's answer 2): O3 starts with middle
;     C, so NOTTAB's top octave is shifted right by 7 - O (the source's
;     6 - O puts each note an octave higher), rounded by the last bit out
;     (PLYNU4's ADC);
;   - `>` and `<` (the manual's pp. 250-251, the source has neither): the
;     octave one up or down, held at 6 and 0, then the note that follows is
;     played as any is;
;   - P0 Illegal function call (the manual: P is 1-64; the source takes it as
;     no pause); and each number checked whole against its range (the
;     manual's: N 0-84, O 0-6, L and P 1-64, T 32-255), where the source
;     tests its low byte alone.
;
; The far call rule: each returns by RTS, or ends in an error.
;@@

; PLAYS (GWSTS.ASM 556): MACLNG with PLYTAB.
PLAYP:          LDA     #1             ; sound used this run (the owner's answer 20)
                STA     SNDUSE
                STA     PLYST          ; (OO-1, sound card revision 3: the notes into one block,
                JSR     BLKNEW         ;   sent at the statement's end, or as BASIC's 32 need room)
                LDA     #<PLYTAB
                LDX     #>PLYTAB
                JSR     MACLNGB
                JMP     FLUSH

; PFCERR (OO-1): Illegal function call, the notes before it sent first (the
; manual: an error leaves what was queued playing). P7's MACLNG's and PLAY's.
PFCERR:         JSR     FLUSH
                JMP     A_FCERR

; PLAY(n) (OO-1): TXTPTR at PLAY's token; returns as EVAL, past ")".
PLAYN:          BIT     SCRMOD         ; console mode: Advanced Feature (answer 4)
                BMI     :+
                JMP     A_ADVERR
:               JSR     A_CHRGTR       ; to "("
                JSR     A_PARCHK       ; n (not used)
                LDX     #0
                LDA     MMODE          ; MF: 0
                AND     DRVON          ; nothing played this run: 0
                BEQ     :+
                JSR     GWCNT          ; (OO-1: the card's count, the note sounding with them)
                TAX
:               STX     RBL
                STZ     RBH
                JSR     A_MAKINT
                DECW    TXTPTR         ; CHRGTR's flags for what follows ")"
                JMP     A_CHRGTR

; --- The commands ---------------------------------------------------------------------------

; DLARG: DX (MACLNG's number) at most A - 1, else Illegal function call;
; DL in A, Z by it.
DLARG:          LDX     RDH
                BNE     PLGOFC
                CMP     RDL
                BEQ     PLGOFC
                BCC     PLGOFC
                LDA     RDL
                RTS

; PLYLEN (GWSTS.ASM 636): L n, 1-64.
PLYLEN:         BCC     PLGOFC         ; no number
                LDA     #65
                JSR     DLARG
                BEQ     PLGOFC         ; 0
                STA     NOTELN
                RTS

; PTEMPO (GWSTS.ASM 645): T n, 32-255.
PTEMPO:         LDA     RDH
                BNE     PLGOFC
                LDA     RDL
                CMP     #32
                BCC     PLGOFC
                STA     BEATS
                RTS

; PPAUSE (GWSTS.ASM 651): P n, 1-64 (OO-1: P0 too is Illegal function
; call, the manual's); a rest of that length, PPAUS2.
PPAUSE:         BCC     PLGOFC
                LDA     #65
                JSR     DLARG
                BEQ     PLGOFC
                STZ     NOTEHZ         ; CX 0: a rest
                STZ     NOTEHZ+1
                JMP     PPAUS2

; POCTAV (GWSTS.ASM 661): O n, 0-6.
POCTAV:         BCC     PLGOFC
                LDA     #7
                JSR     DLARG
                STA     OCTAVE
PLYRET:         RTS

; POCTUP, POCTDN (OO-1, the manual's p. 250): > and <: the octave one up or
; down, held at 6 and 0.
POCTUP:         LDA     OCTAVE
                CMP     #6
                BCS     PLYRET
                INC     OCTAVE
                RTS

POCTDN:         LDA     OCTAVE
                BEQ     PLYRET
                DEC     OCTAVE
                RTS

PLGOFC:         JMP     PFCERR         ; GWSTS.ASM 685 (OO-1: the notes before it sent)

; PLYNUM (GWSTS.ASM 667): N n, 0-84: 0 a rest; else n - 1 into its octave
; (/ 12) and its note (the remainder + 1, doubled).
PLYNUM:         BCC     PLGOFC
                LDA     #85
                JSR     DLARG
                BEQ     PLYNO3         ; 0: the rest (AL 0)
                DEC     A
                LDX     #0
:               CMP     #12            ; DH: the octave
                BCC     :+
                SBC     #12
                INX
                BRA     :-
:               INC     A              ; AL: (the note + 1) x 2
                ASL     A
                STX     RDH
                BRA     PLYNU3

; PLYNOT (GWSTS.ASM 687): A-G, then #, + (sharp) or - (flat), into NOTXLT's
; index of NOTTAB; 255 there (B#, C-, E#, F-) Illegal function call.
PLYNOT:         LDA     MCLC2B         ; the note's letter x 2
                LSR     A
                SEC
                SBC     #'A' - 1       ; 1-7
                ASL     A              ; 2-14, as a sharp
                STA     PCL
                JSR     FETCHRB
                BCC     PLYNO2         ; the string's end: no sharp nor flat
                CMP     #'#'
                BEQ     PLYSHP
                CMP     #'+'
                BEQ     PLYSHP
                CMP     #'-'
                BEQ     PLYFLT
                JSR     DECFETB        ; not one: back
                BRA     PLYNO2

PLYFLT:         DEC     PCL            ; flat: twice down
PLYNO2:         DEC     PCL            ; natural: once
PLYSHP:         LDX     PCL
                LDA     CS NOTXLT,X
                BMI     PLGOFC         ; not a note
; PLYNO3: the note in A (0 a rest, 2-24 NOTTAB's index), the octave OCTAVE.
PLYNO3:         LDX     OCTAVE
                STX     RDH
; PLYNU3 (GWSTS.ASM 716): the note in A, its octave in DH; this note's length
; NOTELN, or a number after it (1-64; 0 or none: NOTELN's).
PLYNU3:         STA     PNOTE
                LDA     RDH
                STA     POCT
                LDA     NOTELN
                STA     NOTE1L
                JSR     FETCHRB
                BCC     PLYNU4         ; the string's end
                JSR     VALSC2B        ; a length?
                LDA     #65
                JSR     DLARG
                BEQ     PLYNU4         ; none
                STA     NOTE1L
; PLYNU4 (GWSTS.ASM 728): the frequency: NOTTAB's (the top octave's) shifted
; right by 7 - the octave (OO-1, the owner's answer 2: the manual's octave),
; rounded up by the last bit out; a rest 0.
PLYNU4:         LDX     PNOTE
                STZ     NOTEHZ
                STZ     NOTEHZ+1
                BEQ     PLYNO4         ; a rest
                LDA     CS NOTTAB - 2,X
                STA     NOTEHZ
                LDA     CS NOTTAB - 1,X
                STA     NOTEHZ+1
                SEC                    ; 7 - the octave
                LDA     #7
                SBC     POCT
                TAX
                CLC
:               LSR     NOTEHZ+1
                ROR     NOTEHZ
                DEX
                BNE     :-
                BCC     PLYNO4         ; ADC BX,0: the carry rounds up
                INC     NOTEHZ
                BNE     PLYNO4
                INC     NOTEHZ+1
PLYNO4:         LDA     NOTE1L         ; DL: this note's length
; PPAUS2 (GWSTS.ASM 742): the duration 96,000 / (BEATS x the length), the
; units DONOTE takes (2.5 ms: 400 a second); 0 nothing. OO-1: the last
; tempo and length's quotient kept (PDBEAT, PDLEN, PDU), so a run of notes
; of one length divides once (the owner's gate: a note at most 8,000 cycles).
PPAUS2:         CMP     PDLEN
                BNE     :+
                LDX     BEATS
                CPX     PDBEAT
                BNE     :+
                LDA     PDU
                STA     NOTEU
                LDA     PDU+1
                STA     NOTEU+1
                BRA     PDIV1
:               STA     PDLEN
                LDX     BEATS
                STX     PDBEAT
                STA     T2             ; T0-T1: BEATS x DL
                STZ     T0
                STZ     T1
                LDX     #8
@m:             ASL     T0
                ROL     T1
                ASL     T2
                BCC     :+
                CLC
                LDA     T0
                ADC     BEATS
                STA     T0
                BCC     :+
                INC     T1
:               DEX
                BNE     @m
                LDA     #<96000        ; T2-T4: 96,000, divided by T0-T1
                STA     T2
                LDA     #>96000
                STA     T3
                LDA     #^96000
                STA     T4
                STZ     T5             ; T5-T6: the remainder
                STZ     T6
                LDX     #24
@d:             ASL     T2
                ROL     T3
                ROL     T4
                ROL     T5
                ROL     T6
                SEC
                LDA     T5
                SBC     T0
                TAY
                LDA     T6
                SBC     T1
                BCC     :+
                STA     T6
                STY     T5
                INC     T2
:               DEX
                BNE     @d
                LDA     T2             ; AX: the quotient (below 65,536: BEATS x DL is 32 at least)
                STA     NOTEU
                STA     PDU
                LDA     T3
                STA     NOTEU+1
                STA     PDU+1
PDIV1:          LDA     NOTEU
                ORA     NOTEU+1
                BNE     PLYDOT
                RTS                    ; 0: nothing

; PLYDOT (GWSTS.ASM 754): each "." after it: the duration x 3 / 2, its
; product's high word (DX) halved nonzero Illegal function call; as the
; source, the low word (AX) halved alone.
PLYDOT:         JSR     FETCHRB
                BCC     PLYDOX         ; the string's end
                CMP     #'.'
                BNE     PLYDO2
                LDA     NOTEU          ; T0-T2: x 3
                STA     T0
                LDA     NOTEU+1
                STA     T1
                STZ     T2
                ASL     T0
                ROL     T1
                ROL     T2
                CLC
                LDA     T0
                ADC     NOTEU
                STA     T0
                LDA     T1
                ADC     NOTEU+1
                STA     T1
                BCC     :+
                INC     T2
:               LDA     T2             ; DX / 2 nonzero: too big
                LSR     A
                BEQ     :+
                JMP     PFCERR
:               LSR     T1             ; AX / 2
                ROR     T0
                LDA     T0
                STA     NOTEU
                LDA     T1
                STA     NOTEU+1
                BRA     PLYDOT

PLYDO2:         JSR     DECFETB
; PLYDOX: a rest whole (legato); a note by MSCALE (DOSND's A: 1 legato, 2
; staccato, 3 normal).
PLYDOX:         LDA     NOTEHZ
                ORA     NOTEHZ+1
                BEQ     :+
                LDA     MSCALE
                JMP     DOSND
:               LDA     #1
                JMP     DOSND

; PLYMET (GWSTS.ASM 803): M and L, S, N (MSCALE 1, 2, 3), F or B (MMODE 0,
; 1); anything else, or the end, Illegal function call.
PLYMET:         JSR     FETCHZB
                LDX     #1
                CMP     #'L'
                BEQ     PLYDUR
                INX
                CMP     #'S'
                BEQ     PLYDUR
                INX
                CMP     #'N'
                BEQ     PLYDUR
                LDX     #0
                CMP     #'F'
                BEQ     PLYMOD
                INX
                CMP     #'B'
                BEQ     PLYMOD
                JMP     PFCERR

PLYMOD:         STX     MMODE
                RTS

PLYDUR:         STX     MSCALE
                RTS

; --- KEY (GWSTS.ASM 1332) -----------------------------------------------------------------

; (NMKEYF, the soft keys: gwbasic.inc's)

; KEYSP: TXTPTR at what follows KEY, A it: "(", ON, OFF or LIST (7e5: KEY
; n,"text" is the home block's, p8/far6.s, its line drawn by KEYDP).
KEYSP:          PHA
                JSR     P6IN
                PLA
                CMP     #'('
                BNE     :+
                JMP     A_ADVERR       ; KEYSTT: KEY(n), 7f's
:               CMP     #ON_TK
                BEQ     KEYON
                CMP     #OFF_TK
                BNE     KEYLST         ; (LIST)
                LDA     #0
                JSR     KEYOX
                BRA     KEYOXX

KEYON:          JSR     SKEYON
KEYOXX:         JSR     A_CHRGTR       ; past ON, OFF, LIST
                JMP     P6OUT

; SKEYOP: SKEYON from P2's start-up.
SKEYOP:         JSR     P6IN
                JSR     SKEYON
                JMP     P6OUT

; KEYLST: the ten keys, "F", the number, a blank, the text (KEYLSP: a CR as
; 27), a new line each. OO-1: 27 printed would be ESC (DOESC: written where
; the cursor is, which doesn't move, so the next character covers it); so a
; blank is printed, and 27 written by SCROUT over its cell (SCNOUT leaves DX
; at it), as the PC shows the CR (7d2's review round 1, F3).
KEYLST:         LDA     #1
                STA     KLEN           ; the key's number
                STZ     KOFS           ; its place in STRTAB
@k:             LDA     #'F'
                JSR     PUTC
                LDA     KLEN
                CMP     #10
                BCC     @one
                LDA     #'1'
                JSR     PUTC
                LDA     #0
@one:           ORA     #'0'
                JSR     PUTC
                LDA     #' '
                JSR     PUTC
                LDX     KOFS
@c:             LDA     STRTAB,X
                BEQ     @e
                PHX
                CMP     #13            ; KEYLSP
                BNE     @p
                LDA     #' '
                JSR     PUTC
                LDA     #27
                JSR     SCROUT
                BRA     @n
@p:             JSR     PUTC
@n:             PLX
                INX
                BRA     @c
@e:             LDA     #13            ; (PUTC: and an LF)
                JSR     PUTC
                LDA     KOFS
                CLC
                ADC     #16
                STA     KOFS
                INC     KLEN
                LDA     KLEN
                CMP     #NMKEYF + 1
                BCC     @k
                JMP     KEYOXX

; SKEYON: the key line on; KEYOX: A the new KEYSW (0 or $FF): if that
; changes it, the line drawn or cleared (turned on: its first keys,
; FKYADV's). OO-1: the scroll window's foot doesn't move (KEYOX's AH): the
; last line is outside it whether the line is on or off (SCNSWI).
SKEYON:         LDA     #$FF
KEYOX:          CMP     KEYSW
                STA     KEYSW
                BEQ     @x
                CMP     #$FF
                BNE     @d
                JSR     FKYADV         ; (Z set: the first keys)
@d:             JMP     KEYDSP
@x:             RTS

;@@ p7/event.s
; Block P7's events (hw/oodos.md, "The plan, phase 7": 7f), the hand-offs
; from the resident core and the home block (their entries are listed in
; p7/sound.s, so the jump table's order is as U1 made it):
;
;   EVP7      EVPOLL's: an event that isn't a key's, Y its slot's offset in
;             the queue (EVAREA + EV_QUEUE + Y). EK_SOUND: SNDEV, ON PLAY(n)'s
;             request when the notes in MB fall from n to n - 1 (the card's
;             MUSIC_COUNT, or MUSIC_DONE for n = 1; OO-1: the source has no
;             PLAY event); EK_CTL: STREV; the rest dropped
;   STREV     a controller's change (EC_BITS, controllers 1 and 2): each
;             fire button newly pressed: its trap requested (P3's EVTRP:
;             GWSTS.ASM's POLSTR, on the events) and, if that didn't trap
;             it, latched for STRIG(0), (2), (4), (6) (pressed since the last
;             read: the manual's p. 333)
;   TRPPOL    retired: an RTS (the owner's answers 23-24: ON TIMER by the tick
;             hook, ON COM's trap deferred until AUX: has a receive buffer)
;   ONSETP    ON PLAY(n) and ON TIMER(n) (P3's ONGOTP): A 0 PLAY, n 1-32
;             (the manual's p. 211), kept for SNDEV and the card's threshold
;             set for it at once if music has started (TH0); A 1 TIMER
;             (p7/time.s TIMSET); A the event's id back
;   PLONP     PLAY ON's (the home block's PLAYS, after P3's SETEV1): with
;             nothing in the buffer (GWCNT 0), a trap remembered under PLAY
;             STOP (or still pending) dropped, not taken (the manual's p.
;             212, its note 2: the owner's answer 6 to branch C's plan; PLAY
;             OFF remembers nothing)
;   JOYFP     PEN(n), STICK(n), STRIG(n) from FUNDSP (the resident JOYF), X
;             the function as FINGO has it: PEN(n) GWSTS.ASM's PENF, n 0-9,
;             the OEM's RDPEN reporting no pen (0; PEN(0) the trap's
;             request tested and cleared, TSTCEV), past 9 Illegal function
;             call (7e4's answer 1), and so with the pen off (7g's G6, F3:
;             P3's PENTST); STICK(n) (STICKF, the OEM's RDSTIK on
;             EV_CTL): STICK(0) latches controllers 1 and 2's X and Y (0-255:
;             a digital stick 0, 128, 255) and gives 1's X, STICK(1)-(3) the
;             latched 1's Y, 2's X and Y, past 3 Illegal function call;
;             STRIG(n) (STRIGF, the OEM's RDTRIG): an even n pressed since the
;             last read (STREV's latch, cleared), an odd n down now
;             (EC_BITS), STRIG(0)-(3) the controllers' first fire button,
;             (4)-(7) their second (the DE-9 sticks have none: 0), past 7
;             Illegal function call. STICK and STRIG Advanced Feature in
;             console mode (the owner's answer 4: no event area)
;   XFUNP     the home block's ERDEVP, A the token: PLAY(n) (p7/play.s
;             PLAYN), TIMER, DATE$ and TIME$ (p7/time.s TIMEP, DATEF, TIMEF)
;
; CPU816 (GW5, hw/future/gwbasic2.md, "STICK and STRIG"; the owner's answer
; 11): no event area. EVP7 is 816/scr.s's EVP816's, A the input event's kind
; and the event in EVB: IEK_GAME's buttons (IE_CODE) to STREV, as 1.x's two
; controllers' fire bits (GPCTL: stick A the game port's first two buttons,
; stick B its third); IEK_SOUND's SEV_MUSIC_COUNT and SEV_MUSIC_DONE to SNDEV.
; STICK and STRIG's now read IN_STATUS (816/snd.s's GPSTAT): STICK(0) latches
; the four paddles, A's X and Y, then B's.
;
; The far call rule: each returns by RTS, or ends in an error.
;@@

; --- JOYFP ---------------------------------------------------------------------------------

; PENF (GWSTS.ASM 1640): ONESUB's n, 0-9, else Illegal function call; PEN(0)
; the trap's request tested and cleared (TSTCEV), PEN(1)-(9) the OEM's RDPEN:
; no pen, 0. OO-1 (7g's G6, F3; the manual's p. 248): with the pen off,
; Illegal function call (P3's PENTST, which goes on to TSTCEV for PEN(0)).
; As FUNDSP's: the argument in the FAC, the value back in it.
JOYFP:          CPX     #2 * (PEN_FN - ONEFUN)
                BNE     JOYSS          ; STICK, STRIG
                JSR     A_CONINT
                CMP     #10
                BCS     @fc
                STZ     RBL            ; RDPEN: 0
                STZ     RBH
                JSR     A_PENTST         ; off: FC; PEN(0): TSTCEV's -1 or 0 in BX
                JMP     A_MAKINT
@fc:            JMP     A_FCERR

; STICKF, STRIGF (GWSTS.ASM 1771, 1813): console mode Advanced Feature.
JOYSS:          BIT     SCRMOD
                BMI     :+
                JMP     A_ADVERR
:               PHX
                JSR     A_CONINT       ; n
                PLX
                STZ     RBH
                CPX     #2 * (STICK_FN - ONEFUN)
                BNE     STRIGF
                CMP     #4             ; STICK: 0-3
                BCS     JFC
                TAY
                BNE     @lat
                JSR     GPSTAT         ; (GW5) STICK(0): the game port's four paddles latched (A's X and Y, B's)
                LDX     #3
:               LDA     f:ISB + ISB_PADDLES,X
                STA     STKL,X
                DEX
                BPL     :-
                LDY     #0
@lat:           LDA     STKL,Y
                STA     RBL
                JMP     A_MAKINT

STRIGF:         CMP     #8             ; STRIG: 0-7
                BCS     JFC
                LSR     A              ; k, C: odd (now)
                TAY
                LDX     #0
                BCS     @now
                LDA     STRLAT,Y       ; pressed since: the latch, cleared
                PHA
                LDA     #0
                STA     STRLAT,Y
                PLA
                BRA     @ret
@now:
                PHY                    ; (GW5) the game port's buttons now, as controller k AND 1's fire bits
                JSR     GPSTAT
                LDA     f:ISB + ISB_GAME
                PLY
                PHY
                PHA
                TYA
                AND     #1
                TAX
                PLA
                JSR     GPCTL
                PLY
                STA     STT
                LDA     #CB_FIRE       ; the first button, or (k 2, 3) the second
                CPY     #2
                BCC     :+
                ASL     A
:               AND     STT
                BEQ     @ret
                LDA     #$FF
@ret:           STA     RBL            ; -1 or 0
                STA     RBH
                JMP     A_MAKINT

JFC:            JMP     A_FCERR

; GPCTL (GW5): A the game port's buttons (bits 0-2), X a controller: A its fire bits as 1.x's EC_BITS had them.
; Stick A (controller 1, X 0) the first two buttons, its CB_FIRE and CB_FIRE2; stick B (X 1) the third, its CB_FIRE
; (the game port has three: STRIG(6)'s B2 never pressed).
GPCTL:          CPX     #0
                BNE     :+
                AND     #3
                ASL     A
                ASL     A
                ASL     A
                ASL     A
                RTS
:               AND     #4
                ASL     A
                ASL     A
                RTS
.assert CB_FIRE = $10, error, "GPCTL's shifts assume CB_FIRE is bit 4"

XFUNP:          CMP     #PLAY_XS
                BNE     :+
                JMP     PLAYN
:               CMP     #TIMER_XS
                BNE     :+
                JMP     TIMEP
:               CMP     #DATES_XS
                BNE     :+
                JMP     DATEF
:               JMP     TIMEF          ; (TIME$: ERDEVP's last)

; --- EVP7, SNDEV, STREV --------------------------------------------------------------------

; (GW5: 816/scr.s's EVP816, A the input event's kind, the event in EVB: the game port's, STREV; the sound card's,
; SNDEV)
EVP7:           CMP     #IEK_GAME
                BEQ     STREV
                CMP     #IEK_SOUND
                BNE     EVPX
; SNDEV (OO-1, sound card revision 3): the card's threshold is ON PLAY(n)'s
; alone (p7/sound.s TH0: n - 1), so in MB with ON PLAY(n) given a
; MUSIC_COUNT (n 2-32) or a MUSIC_DONE (n = 1) is the count's fall from n to
; n - 1: the request (EVTRP tests the trap's T_ON).
SNDEV:          LDA     f:EVB + IES_EVENT ; (GW5: the card's kind, SEV_)
                LDX     PLYN
                CMP     #SEV_MUSIC_COUNT
                BEQ     @count
                CMP     #SEV_MUSIC_DONE
                BNE     EVPX
                DEX                    ; MUSIC_DONE: n = 1
                BNE     EVPX
                BRA     @mb
@count:         CPX     #2             ; MUSIC_COUNT: n 2-32
                BCC     EVPX
@mb:            LDA     MMODE          ; MB only
                BEQ     EVPX
                LDA     #PLYOFF
                JSR     A_EVTRP
EVPX:           RTS

; (GW5) The game port's buttons (IE_CODE's bits 0-2) as 1.x's two controllers' fire bits (GPCTL), each to STRV1.
STREV:          LDA     f:EVB + IE_CODE
                PHA
                LDX     #0
                JSR     GPCTL
                JSR     STRV1
                PLA
                LDX     #1
                JSR     GPCTL
; STRV1: X the controller (0, 1), A its fire bits now.
STRV1:          PHA
                EOR     CTLB,X         ; changed,
                STA     STT
                PLA
                STA     CTLB,X
                AND     STT            ; and down now: pressed
                STA     STT
                AND     #CB_FIRE       ; STRIG(0) or (2)
                BEQ     :+
                TXA
                JSR     STRHIT
:               LDA     STT
                AND     #CB_FIRE2      ; STRIG(4) or (6)
                BEQ     EVPX
                TXA
                ORA     #2
; STRHIT: trigger A (0-3: STRIG(2A)) pressed: its trap asked (EVTRP), and,
; unless that trapped it, latched (the manual's p. 333: a press that a trap
; takes doesn't count for the even STRIG functions; the source's STRIGF tests
; and clears the trap's request there instead: the manual's meaning followed).
STRHIT:         PHX
                PHA
                CLC
                ADC     #STROFF
                JSR     A_EVTRP          ; Z clear: trapped
                BNE     @t
                PLX
                LDA     #$FF
                STA     STRLAT,X
                PLX
                RTS
@t:             PLX                    ; (k dropped)
                PLX
                RTS

; --- ONSETP ------------------------------------------------------------------------

ONSETP:         CMP     #0
                BNE     @tim
                JSR     A_CONINT       ; PLAY(n): 1-32
                CMP     #1
                BCC     @fc
                CMP     #MUQMAX + 1
                BCS     @fc
                STA     PLYN
                LDA     DRVON          ; music started: the card's threshold now
                BEQ     :+             ;   (else FLUSH's, at the first block)
                JSR     TH0
:               LDA     #PLYOFF
                RTS
@tim:           JSR     TIMSET         ; TIMER(n): 1-86,400
                LDA     #TIMOFF
                RTS
@fc:            JMP     A_FCERR

; PLONP: PLAY ON just done (SETEV1's): the buffer empty, the trap's request
; freed (P3's TSTCEV: after ONTRP has counted it, so ONGSBF stays right).
PLONP:          JSR     GWCNT
                CMP     #0             ; (GWCNT's flags aren't A's)
                BNE     :+
                LDA     #PLYOFF
                JSR     A_TSTCEV
:               RTS

;@@ p7/time.s
; Block P7's time (hw/oodos.md, "The plan, phase 7": 7f; the space plan's
; answer 9: DATE$ and TIME$ in P7, on function 105), both modes (the owner's
; answer 4):
;
;   TIMEP     TIMER (OO-1, the manual's p. 344; the source's TIMER is
;             ADVERR): the seconds since midnight, a single: the ms counter
;             against a base taken once at the turn of function 105's second
;             (7g, the owner's 2026-11-30: it supersedes 7f's answer 7, the
;             counter's time since TIMER first saw the second), checked
;             against 105 at each call and taken again when they part
;   DATEF     DATE$ (GWSTS.ASM's DATEF): "mm-dd-yyyy" from 105's day count
;   TIMEF     TIME$ (TIMEF): "hh:mm:ss"
;   DATESP    DATE$ = string (DATES, PRSDAT): m, d, y each with / or -
;             between (GNUM8, GNUM16, DATSEP); OO-1 (the owner's answer 8): a
;             year outside 2000-2099 Illegal function call, a two-digit year
;             included (the manual's 19yy, past what the clock holds); the
;             month and the day checked (the source's DYOFYR); then function
;             104 with the hour and the minute as they are (its seconds 0:
;             104's)
;   TIMESP    TIME$ = string (TIMES, PRSTIM): h, m, s (and hundredths) with :
;             or . between, each part may be left off (0); OO-1 (answer 8):
;             104 sets the hour and the minute, the seconds 0
;   TIMONP    TIMER ON (the owner's answer 23): the resident TIMHK set as
;             OOLIB's tick hook, every 1,000 ms, counting ON TIMER(n)'s n down
;             (TIMCNT) and asking for the trap when it runs out; TIMOFP the
;             hook off (TIMER OFF; CLEARC by P3's INITRP; SYSTEM by SNDINI)
;             CPU816 (GW5): 2.x has no tick hook: TIMONP sets the next second's time
;             (TIMNXT, from TM_MS) and the trap poll's TIMPOL calls TIMHK for each
;             second gone by
;   TIMSET    ON TIMER(n)'s n (ONSETP's): 1-86,400 (the manual's p. 217), else
;             Illegal function call; kept in TIMN (resident, the hook's)
;
; The far call rule: each returns by RTS, or ends in an error.
;@@

; --- DATE$, TIME$ (GWSTS.ASM 1865, 2117) -----------------------------------------------------

; DATEF: "mm-dd-yyyy". TXTPTR at DATE$'s token.
DATEF:          LDA     #10
                JSR     STRBEG
                JSR     GETDT
                JSR     DAYYMD         ; TY: the year, TM the month, TD the day
                LDA     TM
                JSR     PUTCHR
                LDA     #'-'
                JSR     PUTCH2
                LDA     TD
                JSR     PUTCHR
                LDA     #'-'
                JSR     PUTCH2
                SEC                    ; the century, then the year in it
                LDA     TY
                SBC     #<2000
                TAY
                LDA     TY+1
                SBC     #>2000
                LDA     #20
                BCS     :+
                TYA
                CLC
                ADC     #100
                TAY
                LDA     #19
:               PHY
                JSR     PUTCHR
                PLA
                JSR     PUTCHR
                BRA     TSTREND

; TIMEF: "hh:mm:ss".
TIMEF:          LDA     #8
                JSR     STRBEG
                JSR     GETDT
                LDA     DAT+2
                JSR     PUTBCD
                LDA     #':'
                JSR     PUTCH2
                LDA     DAT+3
                JSR     PUTBCD
                LDA     #':'
                JSR     PUTCH2
                LDA     TSS
                JSR     PUTCHR
TSTREND:         JSR     A_PUTNEW       ; the FAC at it
                JMP     A_CHRGTR

; STRBEG: a string of A bytes (STRINI), PTR2 at its first.
STRBEG:         JSR     A_STRINI
                LDA     DSCTMP+1
                STA     PTR2
                LDA     DSCTMP+2
                STA     PTR2+1
                RTS

; PUTCHR: A, 0-99, as two digits; PUTBCD: A BCD; PUTCH2: a character.
PUTCHR:         JSR     BINBCD
PUTBCD:         PHA
                LSR     A
                LSR     A
                LSR     A
                LSR     A
                ORA     #'0'
                JSR     PUTCH2
                PLA
                AND     #$0F
                ORA     #'0'
PUTCH2:         STA     (PTR2)
                INCW    PTR2
                RTS

; DAYYMD: DAT's day (1 January 1978 day 1) to TY, TM, TD.
DAYYMD:         LDA     DAT
                STA     T0
                LDA     DAT+1
                STA     T1
                LDA     #<1978
                STA     TY
                LDA     #>1978
                STA     TY+1
@y:             JSR     YLEN           ; T2-T3: the year's days
                LDA     T1
                CMP     T3
                BNE     :+
                LDA     T0
                CMP     T2
:               BEQ     @m             ; the year's last day
                BCC     @m
                SEC
                LDA     T0
                SBC     T2
                STA     T0
                LDA     T1
                SBC     T3
                STA     T1
                INCW    TY
                BRA     @y
@m:             LDX     #0             ; the month
@ml:            JSR     MLEN           ; A: month X's days
                STA     T2
                LDA     T1
                BNE     :+
                LDA     T0
                CMP     T2
                BEQ     @d
                BCC     @d
:               SEC
                LDA     T0
                SBC     T2
                STA     T0
                BCS     :+
                DEC     T1
:               INX
                BRA     @ml
@d:             INX
                STX     TM
                LDA     T0
                STA     TD
                RTS

; YLEN: T2-T3 the days of year TY; Z set (leap: LEAP) if TY MOD 4 is 0.
YLEN:           LDA     #<365
                STA     T2
                LDA     #>365
                STA     T3
                LDA     TY
                AND     #3
                BNE     :+
                INC     T2
:               RTS

; DATESP (DATES, PRSDAT): TXTPTR after DATE$'s token.
DATESP:         JSR     TMSTR          ; the string: TSP, TSN
                JSR     GNUM8          ; the month
                STA     TM
                JSR     DATSEP
                JSR     GNUM8          ; the day
                STA     TD
                JSR     DATSEP
                JSR     GNUM16         ; the year
                SEC                    ; OO-1: 2000-2099 only
                LDA     T0
                SBC     #<2000
                TAX
                LDA     T1
                SBC     #>2000
                JNE     DATERR
                CPX     #100
                JCS     DATERR
                LDA     T0
                STA     TY
                LDA     T1
                STA     TY+1
                LDX     TM             ; the month 1-12, the day in it
                DEX
                CPX     #12
                BCS     DATERR
                JSR     MLEN
                CMP     TD
                BCC     DATERR
                LDA     TD
                BEQ     DATERR
                STA     T0             ; T0-T1: the day of the year
                STZ     T1
                LDX     TM
                DEX
:               DEX
                BMI     :+
                JSR     MLEN
                CLC
                ADC     T0
                STA     T0
                BCC     :-
                INC     T1
                BRA     :-
:               LDA     TY             ; + the years from 1978
                PHA
                LDA     TY+1
                PHA
@yl:            LDA     TY
                BNE     :+
                DEC     TY+1
:               DEC     TY
                LDA     TY+1
                CMP     #>1978
                BNE     :+
                LDA     TY
                CMP     #<1978
:               BCC     @yd
                JSR     YLEN
                CLC
                LDA     T0
                ADC     T2
                STA     T0
                LDA     T1
                ADC     T3
                STA     T1
                BRA     @yl
@yd:            PLA
                STA     TY+1
                PLA
                STA     TY
                JSR     GETDT          ; the hour and the minute kept
                LDA     T0
                STA     DAT
                LDA     T1
                STA     DAT+1
SETDT:          LDA     #<DAT          ; function 104 (its seconds 0)
                LDX     #>DAT
                LDY     #T_SET
                JSR     A_BDOS
                STZ     TCAL           ; TIMER's base taken anew
                RTS

DATERR:         JMP     A_FCERR

; TIMESP (TIMES, PRSTIM): TXTPTR after TIME$'s token.
TIMESP:         JSR     TMSTR
                JSR     GNUM8          ; the hour
                CMP     #24
                BCS     DATERR
                STA     TM
                JSR     TIMSEP
                JSR     GNUM8          ; the minute
                CMP     #60
                BCS     DATERR
                STA     TD
                JSR     TIMSEP
                JSR     GNUM8          ; the second (OO-1: 104 sets it to 0)
                CMP     #60
                BCS     DATERR
                JSR     TIMSEP
                JSR     GNUM8          ; its hundredths
                CMP     #100
                BCS     DATERR
                JSR     GETDT          ; the day kept
                LDA     TM
                JSR     BINBCD
                STA     DAT+2
                LDA     TD
                JSR     BINBCD
                STA     DAT+3
                BRA     SETDT

; TMSTR: "=" and a string formula (SYNCHR EQULTK, FRMEVL, FRESTR): TSP its
; text, TSN its length; a null string Illegal function call.
TMSTR:          JSR     SYNCHB
                .byte   EQULTK
                JSR     A_FRMEVL
                JSR     A_FRESTR       ; BX: the descriptor
                LDA     (RBL)
                BEQ     DATERR
                STA     TSN
                LDY     #1
                LDA     (RBL),Y
                STA     TSP
                INY
                LDA     (RBL),Y
                STA     TSP+1
                RTS

; DATSEP: a / or a -, else (the end too) Illegal function call. TIMSEP: a :
; or a ., or the end.
DATSEP:         LDA     TSN
                BEQ     DATERR
                JSR     TCH
                CMP     #'/'
                BEQ     TNEXT
                CMP     #'-'
                BEQ     TNEXT
                BRA     DATERR

TIMSEP:         LDA     TSN
                BEQ     TSXIT
                JSR     TCH
                CMP     #':'
                BEQ     @f
                CMP     #'.'
                JNE     DATERR
@f:             JSR     TNEXT          ; (7g's G6, F7) a field must follow it
                LDA     TSN
                JEQ     DATERR
                RTS

TNEXT:          DEC     TSN
                INCW    TSP
TSXIT:          RTS

TCH:            LDA     TSP
                STA     PTR2
                LDA     TSP+1
                STA     PTR2+1
                LDA     (PTR2)
                RTS

; GNUM8: GNUM16 at most 255, in A. GNUM16: T0-T1 the digits at TSP (none 0),
; past 65,535 Illegal function call. OO-1 (7g's G6, F7; the manual's p. 343:
; at least one digit): a field with no digit is Illegal function call unless
; the string has ended (a part left off: 0).
GNUM8:          JSR     GNUM16
                LDA     T1
                JNE     DATERR
                LDA     T0
                RTS

GNUM16:         STZ     T0
                STZ     T1
                LDA     TSN            ; (7g) the bytes left at the field's start
                STA     T4
@l:             LDA     TSN
                BEQ     @x
                JSR     TCH
                SEC
                SBC     #'0'
                CMP     #10
                BCS     @x
                PHA                    ; T0-T1 x 10 + the digit
                LDA     T0
                STA     T2
                LDA     T1
                STA     T3
                LDX     #9
:               CLC
                LDA     T0
                ADC     T2
                STA     T0
                LDA     T1
                ADC     T3
                STA     T1
                BCS     @ov
                DEX
                BNE     :-
                PLA
                CLC
                ADC     T0
                STA     T0
                BCC     :+
                INC     T1
                BEQ     @ov1
:               JSR     TNEXT
                BRA     @l
@ov:            PLA
@ov1:           JMP     A_FCERR
@x:             LDA     T4             ; (7g) the string not ended, and no
                BEQ     :+             ; digit taken: Illegal function call
                CMP     TSN
                BEQ     @ov1
:               RTS

; --- ON TIMER ------------------------------------------------------------------------------

; TIMSET: ON TIMER(n)'s n in the FAC: 1-86,400, else Illegal function call;
; TIMN n.
TIMSET:         JSR     A_FRCSNG
                BIT     FACM1          ; negative
                BMI     @fc
                JSR     A_QINT         ; BL:DX
                LDA     RDL            ; 0
                ORA     RDH
                ORA     RBL
                BEQ     @fc
                LDA     RBL            ; past 86,400 ($015180)
                CMP     #$01
                BCC     @ok
                BNE     @fc
                LDA     RDH
                CMP     #$51
                BCC     @ok
                BNE     @fc
                LDA     RDL
                CMP     #$81
                BCS     @fc
@ok:            LDA     TIMON          ; (review round 1, C3: the hook off while TIMN
                PHA                    ; is written)
                BEQ     :+
                JSR     TIMOFP
:               LDA     RDL
                STA     TIMN
                LDA     RDH
                STA     TIMN+1
                LDA     RBL
                STA     TIMN+2
                PLA                    ; C2 (the manual's p. 217): with TIMER on, the
                BEQ     :+             ; count starts again from the new n
                JMP     TIMONP
:               RTS
@fc:            JMP     A_FCERR

; TIMONP (the owner's answer 23): TIMER ON: the countdown from n (TIMN) and
; the resident TIMHK set as OOLIB's tick hook, every 1,000 ms (FT_TICKHOOK),
; TIMON its flag. TIMOFP: the hook taken off (TIMER OFF, CLEARC, SYSTEM).
TIMONP:         JSR     TIMOFP         ; (review round 1, C3: the hook off while
                LDX     #2             ; TIMCNT is written, and a request given back)
:               LDA     TIMN,X
                STA     TIMCNT,X
                DEX
                BPL     :-
                JSR     MSNOW          ; (GW5: no tick hook in 2.x; the trap poll's TIMPOL counts the seconds, from
                LDX     #0             ;   a second from now: TIMNXT)
                CLC
                LDA     MSN
                ADC     #<1000
                STA     f:TIMNXT
                LDA     MSN+1
                ADC     #>1000
                STA     f:TIMNXT+1
:               LDA     MSN+2,X
                ADC     #0
                STA     f:TIMNXT+2,X
                INX
                CPX     #2
                BNE     :-
                LDA     #1
                STA     TIMON
                RTS

TIMOFP:
                STZ     TIMON
                LDA     TIMREQ         ; (C1: a request not yet taken: its ONGSBF given
                BEQ     :+             ; back)
                STZ     TIMREQ
                LDA     ONGSBF
                BEQ     :+
                DEC     ONGSBF
:               RTS

; TIMPOL (GW5: the trap poll's, 816/sio.s's DEVPOL, every 8th statement while a trap is on): with TIMER on, the
; resident TIMHK once for each second past TIMNXT (the hook's work, as 1.x's tick hook did it every 1,000 ms), TIMNXT
; a second on each time; so the seconds count while BASIC waits too, and are caught up at the next poll.
TIMPOL:         LDA     TIMON
                BEQ     @x
                JSR     MSNOW
@l:             SEC                    ; MSN - TIMNXT: negative, not yet
                LDA     MSN
                SBC     f:TIMNXT
                LDA     MSN+1
                SBC     f:TIMNXT+1
                LDA     MSN+2
                SBC     f:TIMNXT+2
                LDA     MSN+3
                SBC     f:TIMNXT+3
                BMI     @x
                JSR     A_TIMHK
                LDX     #0
                CLC
                LDA     f:TIMNXT
                ADC     #<1000
                STA     f:TIMNXT
                LDA     f:TIMNXT+1
                ADC     #>1000
                STA     f:TIMNXT+1
:               LDA     f:TIMNXT+2,X
                ADC     #0
                STA     f:TIMNXT+2,X
                INX
                CPX     #2
                BNE     :-
                BRA     @l
@x:             RTS

; MLEN: A the days of month X (0-11) of year TY (a February 29 in a year
; divisible by 4: the DS3231's and OODOS's rule, right for 2000-2099).
MLEN:           CPX     #1
                BNE     :+
                LDA     TY
                AND     #3
                BNE     :+
                LDA     #29
                RTS
:               LDA     CS DAYSPM,X
                RTS

; GETDT: function 105: DAT (the day, the hour and minute BCD), TSEC the
; seconds since midnight (24 bits), TSS the second; no clock: all 0.
GETDT:          LDA     #<DAT
                LDX     #>DAT
                LDY     #T_GET
                JSR     A_BDOS
                CPX     #$FF
                BNE     :+
                STZ     DAT
                STZ     DAT+1
                STZ     DAT+2
                STZ     DAT+3
                LDA     #0
:               JSR     BCDBIN
                STA     TSS
                STA     TSEC           ; the second
                STZ     TSEC+1
                STZ     TSEC+2
                LDA     DAT+3          ; + the minute x 60
                JSR     BCDBIN
                LDX     #<60
                LDY     #>60
                JSR     ADDMUL
                LDA     DAT+2          ; + the hour x 3,600
                JSR     BCDBIN
                LDX     #<3600
                LDY     #>3600
; ADDMUL: TSEC += A x Y:X.
ADDMUL:         STX     T6
                STY     T7
                TAX
                BEQ     @x
:               CLC
                LDA     TSEC
                ADC     T6
                STA     TSEC
                LDA     TSEC+1
                ADC     T7
                STA     TSEC+1
                BCC     @d
                INC     TSEC+2
@d:             DEX
                BNE     :-
@x:             RTS

; BINBCD: A, 0-99, as BCD.
BINBCD:         LDX     #0
:               CMP     #10
                BCC     :+
                SBC     #10
                INX
                BRA     :-
:               STA     T6
                TXA
                ASL     A
                ASL     A
                ASL     A
                ASL     A
                ORA     T6
                RTS

; BCDBIN: A, BCD, as binary.
BCDBIN:         PHA
                LSR     A
                LSR     A
                LSR     A
                LSR     A
                TAX
                PLA
                AND     #$0F
                CLC
:               DEX
                BMI     :+
                ADC     #10
                BRA     :-
:               RTS

; --- TIMER ---------------------------------------------------------------------------------

; TIMEP: TXTPTR at TIMER's token; returns as EVAL, past it. OO-1 (7g, the
; owner's 2026-11-30, superseding answer 7 to 7f's plan): the time is the ms
; counter's against a base taken once at the turn of a second (TCALIB), so the
; difference of two TIMERs is the time between them. Each call checks the
; base against function 105's second (SEC1K): outside -256 to +1,279 ms of
; it (the clock set, midnight, the two clocks' drift), the base is taken
; again. The value: the base plus the counter, in ms, over 1,000.
TIMEP:          LDA     TCAL           ; the base, once
                BNE     @have
                JSR     TCALIB
@have:          JSR     GETDT          ; TSEC: the clock's second
                JSR     MSNOW
                JSR     SEC1K          ; T0-T3: TSEC x 1,000
                CLC                    ; TV: the counter plus the base, ms
                LDX     #0
                LDY     #4
:               LDA     MSN,X
                ADC     TB,X
                STA     TV,X
                INX
                DEY
                BNE     :-
                SEC                    ; T0-T3: TV - TSEC x 1,000
                LDX     #0
                LDY     #4
:               LDA     TV,X
                SBC     T0,X
                STA     T0,X
                INX
                DEY
                BNE     :-
                LDA     TCAL           ; no clock (TCALIB's 2): not checked
                CMP     #2
                BEQ     @ok
                CLC                    ; that + 256, below 1,536: within -256
                LDA     T1             ; to +1,279 ms of the clock's second
                ADC     #1
                TAX
                LDA     T2
                ADC     #0
                BNE     @again
                LDA     T3
                ADC     #0
                BNE     @again
                CPX     #6
                BCS     @again         ; far from it: the base again
@ok:            LDX     #3             ; T0-T3: TV
:               LDA     TV,X
                STA     T0,X
                DEX
                BPL     :-
                BRA     @single
@again:         STZ     TCAL
                BRA     TIMEP
@single:        JSR     U32BX          ; BXDX: it, a single
                STZ     FACLO          ; FAC: 1,000
                STZ     FACLO+1
                LDA     #$7A
                STA     FACM1
                LDA     #$8A
                STA     FACEXP
                LDA     #VT_SNG
                STA     VALTYP
                JSR     A_FDIVS        ; FAC = BXDX / FAC
                JMP     A_CHRGTR

; TCALIB: TIMER's base (TB, ms: so the counter plus TB is the time since
; midnight), taken at the turn of a second: function 105 asked until its
; second changes (at most about 1.1 s by the counter: with no clock, at
; once), then TB = the new second x 1,000 less the counter. TCAL 1, or 2
; with no clock (its second never turned: TIMEP doesn't check against it).
TCALIB:         JSR     GETDT
                JSR     MSNOW
                LDX     #2
:               LDA     TSEC,X
                STA     TLAST,X
                DEX
                BPL     :-
                LDX     #3
:               LDA     MSN,X
                STA     TMS0,X
                DEX
                BPL     :-
@w:             JSR     GETDT
                JSR     MSNOW
                LDX     #2             ; the second turned?
:               LDA     TSEC,X
                CMP     TLAST,X
                BNE     @turn
                DEX
                BPL     :-
                SEC                    ; 1,100 ms gone: no clock, go on
                LDA     MSN
                SBC     TMS0
                LDA     MSN+1
                SBC     TMS0+1
                TAX
                LDA     MSN+2
                SBC     TMS0+2
                BNE     @none
                CPX     #>1100
                BCC     @w
@none:          LDA     #2             ; no clock: the base kept, unchecked
                BRA     @set
@turn:          LDA     #1
@set:           PHA
                JSR     SEC1K
                SEC
                LDX     #0
                LDY     #4
:               LDA     T0,X
                SBC     MSN,X
                STA     TB,X
                INX
                DEY
                BNE     :-
                PLA
                STA     TCAL
                RTS

; SEC1K: T0-T3 = TSEC x 1,000 (x 1,024 - x 16 - x 8).
SEC1K:          LDX     #3
:               STZ     T0,X
                DEX
                BPL     :-
                LDX     #10
                JSR     ADDSH
                LDX     #4
                JSR     SUBSH
                LDX     #3
                JMP     SUBSH

; ADDSH, SUBSH: T0-T3 plus or less TSEC shifted left X (in RAL-RCH, AX and
; CX: the pseudo-registers' four bytes in a row).
ADDSH:          JSR     SHSEC
                CLC
                LDX     #0
                LDY     #4             ; (DEY keeps C: CPX wouldn't)
:               LDA     T0,X
                ADC     RAL,X
                STA     T0,X
                INX
                DEY
                BNE     :-
                RTS

SUBSH:          JSR     SHSEC
                SEC
                LDX     #0
                LDY     #4             ; (DEY keeps C: CPX wouldn't)
:               LDA     T0,X
                SBC     RAL,X
                STA     T0,X
                INX
                DEY
                BNE     :-
                RTS

SHSEC:          LDA     TSEC
                STA     RAL
                LDA     TSEC+1
                STA     RAH
                LDA     TSEC+2
                STA     RCL
                STZ     RCH
:               ASL     RAL
                ROL     RAH
                ROL     RCL
                ROL     RCH
                DEX
                BNE     :-
                RTS
.assert RAH = RAL + 1 && RCL = RAL + 2 && RCH = RAL + 3, error, "SHSEC: AX and CX in a row"

; U32BX: T0-T3 (unsigned) as a single in BXDX, rounded.
U32BX:          LDX     #160           ; 2^32's exponent
                LDA     T0
                ORA     T1
                ORA     T2
                ORA     T3
                BNE     @n
                STZ     RBH            ; 0
                RTS
@n:             BIT     T3
                BMI     @r
                ASL     T0
                ROL     T1
                ROL     T2
                ROL     T3
                DEX
                BRA     @n
@r:             BIT     T0             ; rounded by the bit below
                BPL     :+
                INC     T1
                BNE     :+
                INC     T2
                BNE     :+
                INC     T3
                BNE     :+
                LDA     #$80
                STA     T3
                INX
:               STX     RBH
                LDA     T3
                AND     #$7F           ; positive
                STA     RBL
                LDA     T2
                STA     RDH
                LDA     T1
                STA     RDL
                RTS

.segment "RODATAB"

MODEFG:         .byte   7, 3, 1, 15, 15, 1, 15 ; by mode: the text's colour (the mode's last)
MODEW:          .byte   0, 40, 80, 40, 80, 80, 80 ; its width (0: the current one)

; PLYTAB (GWSTS.ASM 559): each command's letter (+128: it takes a number)
; and its routine; 0 the end.
PLYTAB:         .byte   'A'
                .addr   PLYNOT
                .byte   'B'
                .addr   PLYNOT
                .byte   'C'
                .addr   PLYNOT
                .byte   'D'
                .addr   PLYNOT
                .byte   'E'
                .addr   PLYNOT
                .byte   'F'
                .addr   PLYNOT
                .byte   'G'
                .addr   PLYNOT
                .byte   'M'
                .addr   PLYMET
                .byte   'N' + 128
                .addr   PLYNUM
                .byte   'O' + 128
                .addr   POCTAV
                .byte   'P' + 128
                .addr   PPAUSE
                .byte   'T' + 128
                .addr   PTEMPO
                .byte   'L' + 128
                .addr   PLYLEN
                .byte   'X'
                .addr   MCLXEQB
                .byte   '>'            ; OO-1, the manual's
                .addr   POCTUP
                .byte   '<'
                .addr   POCTDN
                .byte   0
; NOTXLT (GWSTS.ASM 594): A- A A# B (B#) C C# D D# E (E#) F F# G G#, each
; NOTTAB's index (2 a note), 255 none.
NOTXLT:         .byte   9 * 2, 10 * 2, 11 * 2, 12 * 2, 255, 1 * 2, 2 * 2, 3 * 2
                .byte   4 * 2, 5 * 2, 255, 6 * 2, 7 * 2, 8 * 2, 9 * 2
; NOTTAB (GWSTS.ASM 613): the top octave's frequencies in Hz, C to B.
NOTTAB:         .addr   4186, 4435, 4699, 4978, 5274, 5588, 5920, 6272, 6645, 7040, 7459, 7902

DAYSPM:         .byte   31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31

.data

; TRPTBL (GWRAM.ASM 460): NUMTRP traps, each its flag (T_ON, T_STOP, T_REQ)
; and its GOSUB line's pointer (the line's link; 0 for none), in event id
; order (gwbasic.inc). Only P3 touches it: the resident RETURN's entry keeps
; a flag's address and hands it back to P3 (RTNTRP, p3/gwmain.s).
TRPTBL:         .res    3 * NUMTRP
EVSVDX:         .res    2              ; EVTRP's and EVCLR's DX (the 8086's PUSH DX)

GMOD:           .res    1              ; 7e1: the mode, 0-2 (7e5: 0-5; 7g: 0-6), as P5's GMODEV
NMODE:          .res    1              ;   SCRSTT's and SWIDTH's new one
KLEN:           .res    1              ; KEYLST's number
KOFS:           .res    1              ; KEYLST's place
PCNT:           .res    1
PFLG:           .res    PMAX
PVAL:           .res    PMAX
PTERM:          .res    1              ; SFINT's terminator
LOCX:           .res    1
LOCY:           .res    1
LOCP:           .res    1              ; CLS's n, SCREEN('s z
LOCG:           .res    2              ; LOCATP's: bit 7, the line, the column not given
NFG:            .res    1
NBG:            .res    1
NAP:            .res    1
NVP:            .res    1

PLYN:           .res    1              ; ON PLAY(n)'s n, 0 none
CTLB:           .res    2              ; controllers 1 and 2's EC_BITS as last seen
STT:            .res    1              ; STREV's
STRLAT:         .res    4              ; STRIG(0), (2), (4), (6): pressed since the last read ($FF)
STKL:           .res    4              ; STICK(0)'s latch: 1's X, Y, 2's X, Y

PCL:            .res    1              ; PLYNOT's CL
PNOTE:          .res    1              ; PLYNU3's note (AL)
POCT:           .res    1              ; and octave (DH)
PDBEAT:         .res    1              ; PPAUS2's last tempo,
PDLEN:          .res    1              ;   length (0: none yet),
PDU:            .res    2              ;   and their quotient

DAT:            .res    4              ; function 105's and 104's: the day, the hour, the minute
TSS:            .res    1              ; the second (binary)
TSEC:           .res    3              ; the seconds since midnight
TLAST:          .res    3              ; TCALIB's: the second it waits to turn
TMS0:           .res    4              ;   and the ms counter when it began
TCAL:           .res    1              ; TIMER's base taken (0: not yet; SETDT clears it)
TB:             .res    4              ; the base: the time since midnight less the ms counter, ms
TV:             .res    4              ; TIMEP's time, ms
TY:             .res    2              ; the year,
TM:             .res    1              ;   the month, and the hour (TIMESP's)
TD:             .res    1              ;   the day, and the minute
TSP:            .res    2              ; DATE$= and TIME$='s string
TSN:            .res    1              ;   and its bytes left
