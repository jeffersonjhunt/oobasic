; GIO86.ASM @@HEADER@@ pieces: p1/gio86.s, p4/gio86.s, p8/far4.s(own), p8/far6.s(own), res/far4.s(own), res/oem.s(partly)

.include "OOBASIC.INC"

.export BAKCHR, BCHRSI, BINPSV, BINSAV, BLOAD, BSAVE, BXVEC, CLOSE, CLS, CLSALL, CLSALP, CLSFIL, COLOR, CRDH
.export CRDL, CRDO, CRDONZ, CRFIN, CRIFEL, DERBFM, DERBRN, DERDFL, DERDNA, DERFAE, DERFAO, DERFNF, DERFNO
.export DERFOV, DERIFN, DERIOE, DERRAD, DERRPE, DERTMF, DEVBIN, DEVBOT, DPUTG, DSBSV, FDBTAB, FILFNP, FILGET
.export FILINP, FILMOD, FILNAM, FILOPT, FILSCN, FILSET, FINLPT, FINPRT, FLUSHR, FSTLOD, GETDAT, GETPTR, GFCODE
.export GIOINP, INCHR, INCHSI, INDSKC, INIFDB, KEY, KYBGET, LDFLG, LDRUN, LOCATE, NAMSCN, NULOPM, OPEN, OUTDO
.export PRGFIL, PRINT, PTRAIL, RUNFLG, SCDASC, SCDBIN, SCREEN, SETPTR, SNEND, UPDPOS, WIDTH
.import ADVERR, BUFPHY, BXFER, B_CLSP, B_COLORP, B_DSP816, B_DSR816, B_GWWIDP, B_KEYDP, B_KEYSP, B_KTSET
.import B_LOCATP, B_LOCLIM, B_SCRNP, B_SWIDP, B_TXRUN, CHRGTR, CONINT, DEVTBL, DVINI, DVPTR, EOSCHK2, ERROR
.import FADDH, FCERR, FILDVC, FILOPN, FILWID, FIXINPP, FOUT, FRCINT, FRCSNG, FREFAC, FREFDB, FRESTR, FRMEVL
.import FRQINT, GARBA2, GETBYT, GETYP, GTPRMS, IMOD, INCHRI, INTID2, ISFLIO, KYBQ, KYBQIN, KYBQOUT, LDBLK
.import LINLEN, LPOUT1, LSTCHR, MAKINT, MEMSIZ, MOERR, NHI, P73, PATHCP, PBAS, PEXT, PRGFIN, PRINUS, QINT
.import REDDY, RUNBUF, SAVFRE, SAVSEG, SCCPTR, SCNDEV, SCNINT, SCRMOD, SETEV1, SIGNS, SKPNAM, SNERR, STRLIT
.import STRPRT, STRTAB, SYNCHR, TXBUF, TXLEN, TXSYNC, WRITES

CLMWID          = 14                   ; OEM.H: the print zones' width
ERRBFN          = 52                   ; GWDATA.ASM's disk errors
ERRFNF          = 53
ERRBFM          = 54
ERRFNO          = ERRBFN               ; OO-1: the 1983 source maps it to ERRBFM; 52 is the IBM manual's A-4 (GET and PUT: 54, A-3)
ERRFAO          = 55
ERRIOE          = 57
ERRDFL          = 61
ERRRPE          = 62
ERRNMF          = 64
ERRTMF          = 67
ERRDNA          = 68
ERRFAE          = 58
ERRRAD          = 74
ERRFOV          = 50                   ; FIELD overflow
ERRBRN          = 63                   ; Bad record number
ERROM           = 7                    ; Out of memory
FNAML           = 11                   ; MSDOSU's: a name and type's bytes
BSVFID          = $FD                  ; GIO86U's: a BSAVE file's first byte
PMAX            = 8

.code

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

CLSALL:         PHA                    ; A kept, as the 8086's PUSH AX keeps it
                LDA     FILOPN
                BEQ     :+
                JSR     CLSALP
:               PLA
                RTS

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

; --- OPEN (GIO86.ASM 62) ------------------------------------------------------------------

; OPEN: a formula first, the mode or the name. Followed by a comma it is the
; old form, its mode the string's first letter (O, I, A or R, in either
; case), then [#]n and the name, and a random file's length. Else the new:
; the name, then FOR INPUT, OUTPUT or APPEND (no FOR: random), AS [#]n and
; a random file's LEN = len. Then OPNFIL, and output back to the console.
; The file number waits in OPNNUM (the 8086's stack), CX's length in RCX.
OPEN:          JSR     FRMEVL
                LDA     (TXTPTR)       ; its terminator
                CMP     #','
                BNE     NOTNSO
                JSR     FRESTR         ; BX at its descriptor
                LDA     (RBL)          ; a null string: Bad file mode
                BEQ     ERBFM0
                LDY     #1
                LDA     (RBL),Y
                STA     PTR
                INY
                LDA     (RBL),Y
                STA     PTR+1
                LDA     (PTR)          ; the mode's letter, upper case
                AND     #$DF
                LDX     #MD_SQO
                CMP     #'O'
                BEQ     HAVMOD
                LDX     #MD_SQI
                CMP     #'I'
                BEQ     HAVMOD
                LDX     #MD_APP
                CMP     #'A'
                BEQ     HAVMOD
                LDX     #MD_RND
                CMP     #'R'
                BNE     ERBFM0
HAVMOD:         STX     FILMOD
                JSR     SYNCHR
                .byte   ','
HAVMD1:         JSR     POFNUM         ; the file number
                STA     OPNNUM
                JSR     SYNCHR
                .byte   ','
                JSR     NAMSCN
                JSR     PORLEN
                BRA     OPEN1

ERBFM0:         JMP     DERBFM

NOTNSO:         JSR     NAMSC1         ; the name, already evaluated
                LDX     #MD_RND        ; no FOR: random
                LDA     (TXTPTR)
                CMP     #FOR_TK
                BNE     GOTMOD
                JSR     CHRGTR
                LDX     #MD_SQI
                CMP     #INPUT_TK
                BEQ     GOTMD1
                CMP     #'A'
                BNE     NTAPP
                JSR     SYNCHR
                .byte   'A'
                JSR     SYNCHR
                .byte   'P'
                JSR     SYNCHR
                .byte   'P'
                JSR     SYNCHR
                .byte   'E'
                JSR     SYNCHR
                .byte   'N'
                JSR     SYNCHR
                .byte   'D'
                LDX     #MD_APP
                BRA     GOTMOD

NTAPP:          JSR     SYNCHR         ; it must be OUTPUT
                .byte   'O'
                JSR     SYNCHR
                .byte   'U'
                JSR     SYNCHR
                .byte   'T'
                JSR     SYNCHR
                .byte   'P'
                JSR     SYNCHR
                .byte   'U'
                JSR     SYNCHR
                .byte   'T'
                LDX     #MD_SQO
                BRA     GOTMOD

GOTMD1:         STX     FILMOD         ; (the 8086's DH, kept over CHRGTR)
                JSR     CHRGTR
                BRA     GOTMD2

GOTMOD:         STX     FILMOD
GOTMD2:         JSR     SYNCHR
                .byte   'A'
                JSR     SYNCHR
                .byte   'S'
                JSR     POFNUM
                STA     OPNNUM
                JSR     PNRLEN
OPEN1:          DECW    TXTPTR
                JSR     CHRGTR
                BNE     SNERR1         ; the statement must end
                LDA     OPNNUM
                JSR     OPNFIL
                JMP     FINPRT         ; PTRFIL back to the console

SNERR1:         JMP     SNERR

; PORLEN (GIO86.ASM 164): the old form's length, after a comma. PNRLEN
; (174): the new form's, LEN = len. Either: CX the length (1-32767; 0 is
; Illegal function call), or 0 if there is none. PRLENC (191): Z clear if a
; length is expected: a random file, the statement not ended.
PORLEN:         JSR     PRLENC
                BEQ     PRLENX
                JSR     SYNCHR
                .byte   ','
                BRA     VARECS

PNRLEN:         JSR     PRLENC
                BEQ     PRLENX
                JSR     SYNCHR
                .byte   $FF            ; LEN is a function's two-byte token
                JSR     SYNCHR
                .byte   LEN_FN
                JSR     SYNCHR
                .byte   EQULTK
VARECS:         JSR     INTID2         ; DX: 0..32767
                LDA     RDL
                STA     RCL
                LDA     RDH
                STA     RCH
                ORA     RCL
                BEQ     FCERR1
PRLENX:         RTS

FCERR1:         JMP     FCERR

PRLENC:         STZ     RCL
                STZ     RCH
                LDA     FILMOD
                CMP     #MD_RND
                BNE     NOLEN
                DECW    TXTPTR
                JSR     CHRGTR
                BEQ     NOLEN
                LDA     #1
                STA     RCL
NOLEN:          LDA     RCL            ; Z: no length
                ORA     RCH
                RTS

; --- CLOSE (GIO86.ASM 214) ----------------------------------------------------------------

; CLOSE alone closes every file; else each number in the list, with or
; without "#" (one that isn't open is passed over, as CLSFIL does).
CLOSE:         BNE     CLOS1
                JMP     CLSALP

CLOS1:          CMP     #'#'
                BNE     NOLBS
                JSR     CHRGTR
NOLBS:          JSR     GETBYT
                JSR     CLSFIL
                DECW    TXTPTR
                JSR     CHRGTR
                CMP     #','
                BNE     RET6
                JSR     CHRGTR
                BRA     CLOS1

RET6:           RTS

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

WIDTH:          CMP     #'#'
                BNE     :+
                JMP     WIDFIL
:                CMP     #','
                BEQ     CRTWD1
                CMP     #LPRINT_TK
                BNE     NOTLPR
                JSR     CHRGTR         ; WIDTH LPRINT n: LPT1's (LPTSWD's
                JSR     GETWDT         ; store, its width resident)
                STA     LINLEN+1
                RTS

NOTLPR:         LDA     TXTPTR+1       ; a string or a number?
                PHA
                LDA     TXTPTR
                PHA
                JSR     FRMEVL
                PLA
                STA     TXTPTR
                PLA
                STA     TXTPTR+1
                LDA     VALTYP
                CMP     #VT_STR
                BNE     CRTWD1         ; a number: the screen's
                JSR     FREFAC         ; its temporary freed
                JSR     NAMSCN         ; FILDEV: the device (evaluated again)
                JSR     SCNDEV         ; Z: the screen's, in console mode
                PHP
                JSR     SYNCHR
                .byte   ','
                JSR     GETWDT
                PLP
                BNE     :+
                JMP     ADVERR         ; P4 not called: nothing changed
:               CLC
                JSR     DEVSWD         ; its G_SWD
                BCS     @x             ; not the screen's
                LDA     RDL
                JSL     B_SWIDP          ; SCNSWD's SWIDTH
@x:             RTS

CRTWD1:         BIT     SCRMOD
                BMI     :+
                JMP     ADVERR
:               JSR     SCNINT         ; 7e5: the columns (LINLEN if none)
                BCC     :+
                LDA     LINLEN
:               STA     LCX
                JSR     SCNINT         ;   the rows (P6's LINCNT if none)
                STA     LCY
                ROR     LCYN
                JSR     EOSCHK2
                LDA     LCX
                STA     RDL
                LDA     LCY
                STA     RBL
                LDA     LCYN
                STA     RBH
                JSL     B_GWWIDP
                RTS

WIDFIL:         JSR     CHRGTR         ; WIDTH #f,n
                JSR     GETBYT
                PHA
                JSR     GETPTR         ; open? (else Bad file number)
                JSR     SYNCHR
                .byte   ','
                JSR     GETWDT
                PLA
                JSR     GETPTR         ; PTR: its FDB's F_MODE
                CLC
                LDA     PTR
                ADC     #F_WID - F_MODE
                STA     PTR
                BCC     :+
                INC     PTR+1
:               LDA     RDL
                SEC
                JSR     DEVSWD         ; F_WID set
                RTS

; GETWDT (GIO86.ASM's): a width, 1-255, in A and RDL.
GETWDT:         JSR     GETBYT
                LDA     RDL
                BEQ     FCER
                RTS

FCER:           JMP     FCERR

COLOR:          BIT     SCRMOD
                BPL     ADV
                JSR     GTPRMS         ; 7e5: P6's SETCLR or P5's GCOLOR checks them
                JSL     B_COLORP
                LDA     PTRAIL         ; 7g's G6, F6 (the manual's p. 41, note 3):
                BEQ     :+             ; ended in a comma: Missing operand, the
                JMP     MOERR          ; colours changed
:               RTS

CLS:            BIT     SCRMOD
                BPL     ADV
                JSR     SCNINT         ; 7e5: n, 0-2 (0 if none)
                BCS     :+
                CMP     #3             ; CLS 0-2 (the OEM's: 0 all, 1 graphics, 2 text)
                BCS     FCER
:               PHA
                JSR     EOSCHK2
                PLA
                JSL     B_CLSP           ; (A n)
                RTS

SCREEN:         BIT     SCRMOD
                BPL     ADV
                JSR     GTPRMS         ; 7e5: P6's SCRSTT checks them
                JSL     B_SCRNP
                RTS

KEY:            BIT     SCRMOD
                BPL     ADV
                CMP     #'('           ; 7f: KEY(n) ON, OFF, STOP
                BEQ     KEYSTT
                CMP     #ON_TK         ; ON, OFF, LIST: P6's
                BEQ     @p6
                CMP     #OFF_TK
                BEQ     @p6
                CMP     #LIST_TK
                BEQ     @p6
                JMP     KEYDEF
@p6:            JSL     B_KEYSP
                RTS

ADV:            JMP     ADVERR

; KEYSTT (GWSTS.ASM 1310, 7f): KEY(n) ON, OFF or STOP, n 1-20 (the manual's
; p. 147; OO-1: KEY(0), which SEVSTT would take as every key, Illegal
; function call too, the manual's), parsed here (the space plan's answer 1)
; in SEVSTT's order: "(", n, ")", the token, the statement's end, then n's
; range; then P3's SETEV1 on event KEYOFF + n - 1.
KEYSTT:         JSR     SYNCHR
                .byte   '('
                JSR     GETBYT         ; n
                PHA
                JSR     SYNCHR
                .byte   ')'
                PHA                    ; ON, OFF or STOP
                JSR     CHRGTR         ; the statement must end
                BEQ     :+
                JMP     SNERR
:               PLA
                PLX
                DEX                    ; 0-19
                CPX     #NMKEYT
                BCS     LFC
                PHA
                TXA
                CLC
                ADC     #KEYOFF
                TAX
                PLA
                JSR     SETEV1
                RTS

; --- LOCATE, KEY n,"text" (GWSTS.ASM 120, 1332; 7e5: M6) --------------------------------

; LOCATE [y][,[x][,[cursor][,[start][,stop]]]]: parsed here, the line not 0
; and the column on the line (LINLEN), the cursor, start and stop checked
; (CSRATR); then P6's LOCATP: RDL the line, RDH bit 7 not given (the
; cursor's then), RBL the column, RBH the same, P6 checking the line against
; its rows and the key line. The source's order kept (the owner's answer 13
; to the 7e5 build's report): a line given with more after it is checked
; against the last row as soon as it is parsed, by P6's LOCLIM (one more
; far call then), so LOCATE 99,"A" is Illegal function call, not Type
; mismatch; a line alone is checked by LOCATP, nothing after it to fail.
LOCATE:         BIT     SCRMOD
                BPL     ADV
                JSR     SCNINT         ; the line
                STA     LCY
                PHP                    ; (review round 1, F1: its own C, not ROR's)
                ROR     LCYN
                PLP
                BCS     :+
                TAX
                BEQ     LFC            ; 0
                LDA     SNEND          ; more after it: its row checked now
                BNE     :+
                JSL     B_LOCLIM         ; A: the last row (LINCNT, less 1 with the key line)
                CMP     LCY
                BCC     LFC
:               JSR     SCNINT         ; the column
                STA     LCX
                PHP
                ROR     LCXN
                PLP
                BCS     :+
                DEC     A              ; not 0
                CMP     LINLEN
                BCS     LFC
:               LDX     #0             ; the cursor, its start and stop: checked
@c:             PHX
                JSR     SCNINT
                PLX
                STA     LOCP,X
                LDA     #0
                ROL     A              ; 1: not given
                STA     LOCG,X
                INX
                CPX     #3
                BCC     @c
                JSR     EOSCHK2
                JSR     CSRATR
                BCS     LFC
                LDA     LCY
                STA     RDL
                LDA     LCYN
                STA     RDH
                LDA     LCX
                STA     RBL
                LDA     LCXN
                STA     RBH
                JSL     B_LOCATP
                RTS

LFC:            JMP     FCERR

; CSRATR (the OEM's): LOCATE's cursor (0 or 1), start and stop (0-31),
; checked; not kept (the owner's answer 9). C set: out of range.
CSRATR:         LDA     LOCG
                BNE     :+
                LDA     LOCP
                CMP     #2
                BCS     @x
:               LDX     #1
@s:             LDA     LOCG,X
                BNE     :+
                LDA     LOCP,X
                CMP     #32
                BCS     @x
:               INX
                CPX     #3
                BCC     @s
                CLC
@x:             RTS

; (NMKEYF, the soft keys: gwbasic.inc's)

; KEYDEF: KEY n,"text": key n (1-10), its text's first 15 characters (a 0
; after) in STRTAB (resident); then P6's KEYDP draws the line again if it
; is on.
KEYDEF:         JSR     GETBYT         ; the key's number
                CMP     #NMKEYF + 5    ; 7f: KEY 15-20
                BCC     :+
                CMP     #NMKEYF + 5 + NMKEYD
                BCS     :+
                JMP     KEYD15
:               DEC     A
                CMP     #NMKEYF
                BCS     LFC            ; 1 to 10, else Illegal function call
                ASL     A              ; x 16: its place in STRTAB
                ASL     A
                ASL     A
                ASL     A
                PHA
                JSR     SYNCHR
                .byte   ','
                JSR     FRMEVL
                JSR     FRESTR         ; BX: the descriptor
                PLX
                LDA     (RBL)
                CMP     #16
                BCC     :+
                LDA     #15            ; 0 to 15 characters
:               STA     LCX
                LDY     #1
                LDA     (RBL),Y
                STA     PTR
                INY
                LDA     (RBL),Y
                STA     PTR+1
                LDY     #0
@cp:            CPY     LCX
                BEQ     @end
                LDA     (PTR),Y
                STA     STRTAB,X
                INX
                INY
                BRA     @cp
@end:           STZ     STRTAB,X       ; the 0 after it
                JSL     B_KEYDP
                RTS

; KEYD15 (7f; the manual's pp. 144-147): KEY n,CHR$(KBflag)+CHR$(scan
; code), n 15-20, the string exactly 2 bytes (else Illegal function call).
; The scan code (the PC's, 1-83) to the USB key's HID usage (SCNHID); 0, the
; predefined keys' codes (59-68, 72, 75, 77, 80: "has no effect", p. 145)
; and past 83, never matched. KBflag kept as Caps Lock (&H40), Alt (&H08),
; Ctrl (&H04) and the Shifts as one (&H01, &H02 and &H03 each "a Shift"),
; in P6's order (KTSET's); OO-1 (the owner's answer 15): Num Lock's &H20 dropped (the OO-1's
; keypad is always digits: no Num Lock to latch); OO-1: Ctrl and C never
; matched (^C is the break, before any trap). Then P6's KTSET.
KEYD15:         SEC
                SBC     #NMKEYF + 5    ; 0-5
                PHA
                JSR     SYNCHR
                .byte   ','
                JSR     FRMEVL
                JSR     FRESTR         ; BX: the descriptor
                LDA     (RBL)
                CMP     #2
                BNE     KD15FC
                LDY     #1
                LDA     (RBL),Y
                STA     PTR
                INY
                LDA     (RBL),Y
                STA     PTR+1
                LDY     #1
                LDA     (PTR),Y        ; the scan code
                LDX     #0
                CMP     #SCNHN
                BCS     :+
                TAX
                LDA     CS SCNHID,X
                TAX
:               LDA     (PTR)          ; KBflag, in P6's order (EV_MODS's left
                STA     PTR            ; keys: bit 0 Ctrl, 1 Shift, 2 Alt), Caps
                AND     #$40           ; Lock bit 6
                LSR     PTR            ; &H01, &H02: a Shift
                BCC     :+
                ORA     #$02
:               LSR     PTR
                BCC     :+
                ORA     #$02
:               LSR     PTR            ; &H04: Ctrl
                BCC     :+
                ORA     #$01
:               LSR     PTR            ; &H08: Alt
                BCC     :+
                ORA     #$04
:               CPX     #$06           ; Ctrl-C: never
                BNE     :+
                BIT     #$01
                BEQ     :+
                LDX     #0
:               PHX                    ; Y: the usage, X: the state
                TAX
                PLY
                PLA                    ; A: n - 15
                SEC                    ; (C set: a definition)
                JSL     B_KTSET
                RTS

KD15FC:         JMP     FCERR

; DEVSWD (WIDTHS's tail, GIO86.ASM 234; the home block's WIDTH parses, in
; p8/far6.s): A and RDL the width, 1-255. C set: PTR at an open file's
; F_WID (FILWID's), which takes A. C clear: the device NAMSCN left in
; FILDEV, its set-width function (G_SWD) by TBLDSP; a disk is Bad file
; name (ERIFN0). C comes back clear from SCRN:'s and KYBD:'s (SCNSWD), for
; the home block to set the screen's width; set from the others (CDEVID's
; compare, which LPTSWD and COMSWD keep).
DEVSWD:         BCC     @dev
                STA     (PTR)
                RTS
@dev:           LDA     FILDEV
                JSR     CDEVID
                BEQ     ERIFN1
                LDY     #G_SWD
                STY     GFCODE
                JMP     TBLDSP

; --- NAMSCN, PARDEV (GIO86.ASM 1486) ------------------------------------------------------

; NAMSCN: a file's name, a string formula; NAMSC1: the one just evaluated.
; A device of the table (FILDEV negative, PARDEV's): the rest of the string,
; its options, goes to FILOPT, ended by a 0 (64 bytes or more is Bad file
; name), for the device's open to read; C clear. Else a disk file:
; FILDEV its drive (0 the current one, 1 A:), FILNM its name and type, 8
; and 3, padded with spaces: a "." starts the type, which C returns set
; for. "*", "?" or a control character is Bad file name; so is a name with
; only a type, or a "." in the type. A name of more than 8 with no "."
; runs on into the type, and what passes 11 is dropped (the 8086's). OO-1:
; the name goes upper case, as CP/M's FCBs take names. TXTPTR is kept. X
; counts the bytes put (the 8086's DX is FNAML less it).
NAMSCN:         JSR     FRMEVL
NAMSC1:         JSR     FRESTR         ; BX: the descriptor
                LDA     (RBL)
                STA     RCL            ; CX: its length
                LDY     #1
                LDA     (RBL),Y
                STA     PTR2           ; SI: its text
                INY
                LDA     (RBL),Y
                STA     PTR2+1
                JSR     PARDEV
                STA     FILDEV
                BPL     NAMDSK         ; a disk's
                LDY     #0             ; NOTDSK: the options to FILOPT
                LDA     RCL
                BEQ     SCOM1          ; none: a 0 alone
                CMP     #64            ; FOPTSZ, the buffer's size
                BCS     ERIFN1
@opt:           LDA     (PTR2),Y
                STA     FILOPT,Y
                INY
                CPY     RCL
                BNE     @opt
SCOM1:          LDA     #0
                STA     FILOPT,Y
                CLC                    ; "." not scanned
                RTS

NAMDSK:
; OODOS 2.x (the owner's answer 12 (a)): the whole string a path, PATHA's
; (816/dos.s's PATHCP: "\" made "/", a volume's "name:" kept, no wild
; cards); FILNM blank (the FCB's name bytes hold the file's identity:
; 816/dos.s's PSYS, SYSCHK's); C set if its last name has a ".".
                LDA     #0
                JSR     PATHCP
                BCS     ERIFN1
                LDX     #FNAML - 1
                LDA     #' '
:               STA     FILNM,X
                DEX
                BPL     :-
                LDX     #FNAML
                LDA     PEXT
                CMP     #1
                RTS
                CLC                    ; "." not scanned
                PHP
                LDX     #0             ; DI: FILNM (the disk's: no other device)
SCAN1:          LDA     RCL
                BEQ     FILSPC         ; the end
                DEC     RCL
                LDA     (PTR2)
                INCW    PTR2
                CMP     #'*'           ; no wild cards
                BEQ     ERIFN1
                CMP     #'?'
                BEQ     ERIFN1
                CMP     #' '
                BCS     SCNAM2
ERIFN1:         JMP     DERIFN

SCNAM2:         CMP     #'.'
                BEQ     FILLNM
                JSR     UPCASE         ; OO-1
                STA     FILNM,X
                INX
                CPX     #FNAML
                BNE     SCAN1
SCNAM3:         PLP
                RTS

FILLNM:         PLP                    ; "." scanned
                SEC
                PHP
FILNM0:         CPX     #0             ; a type alone
                BEQ     ERIFN1
                CPX     #FNAML - 3 + 1 ; a second "."
                BCS     ERIFN1
                CPX     #FNAML - 3     ; the type next
                BEQ     SCAN1
                LDA     #' '
                STA     FILNM,X
                INX
                BRA     FILNM0

FILSPC:         LDA     #' '           ; a short name padded
                STA     FILNM,X
                INX
                CPX     #FNAML
                BNE     FILSPC
                BRA     SCNAM3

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

; BSAVE, BLOAD (GIO86.ASM 307, 331; 7c's tail): BPARMS here, which is
; parsing alone (the name by P4's NAMSCN, whose FILNAM and FILDEV wait in
; P4's RAM, as LIST's NULOPM finds them; the numbers by P1's ADRGET), and
; the run checked whole by DSRUNH (BRUN; P5's DSRUN until 7e2) before P4's BSAVEP, or after
; BLOADP has read the file's header and before BLDRUN reads the bytes
; (p4/gio86.s). 7d3: a run on the screen page DSRUN stages in bank 8's RAM
; (the page's bytes, for BSAVEP to save), and after BLDRUN DSPUTH writes
; it to the card (nothing if the run isn't the page's). The text pointer is
; kept, as the 8086's PUSH BX and LODEND's POP BX. BSAVE needs both numbers,
; BLOAD at most the offset (SNERR2). BHD8 is the header: the segment, the
; offset, the length.
BSAVE:          JSR     BPARMS
                INC     A
                BNE     SNERR2         ; 1 or no numbers
                JSR     BKEEP
                LDX     #1             ; DEF SEG's segment, CX the offset, DX the length
@h:             LDA     SAVSEG,X
                STA     BHD8,X
                LDA     RCL,X
                STA     BHD8+2,X
                LDA     RDL,X
                STA     BHD8+4,X
                DEX
                BPL     @h
                DEC     DSBSV          ; 7e3: BSAVE's (DSGSR fills the graphics page's staging)
                JSR     BRUN
                LDX     BTYPE
                JSR     BSAVEP
                BRA     BBACK

BLOAD:          JSR     BPARMS
                CMP     #$FF
                BEQ     SNERR2         ; 2 numbers
                PHA                    ; BLODP: 1 none, 0 the offset
                JSR     BKEEP
                LDA     RCL
                STA     BOF8
                LDA     RCH
                STA     BOF8+1
                LDX     BTYPE
                JSR     BLOADP         ; RDL-RAH: the file's header
                LDX     #5
@f:             LDA     RDL,X
                STA     BHD8,X
                DEX
                BPL     @f
                PLA
                BNE     DEFSAD         ; no offset: the file's segment and offset
                LDX     #1             ; else DEF SEG's and the offset given
@g:             LDA     SAVSEG,X
                STA     BHD8,X
                LDA     BOF8,X
                STA     BHD8+2,X
                DEX
                BPL     @g
DEFSAD:         JSR     BRUN
                JSR     BLDRUN
                JSR     DSPUTH         ; 7d3: a run on the screen page, staged in bank 8, to the card
BBACK:          LDA     BTXP           ; POP BX
                STA     TXTPTR
                LDA     BTXP+1
                STA     TXTPTR+1
                RTS

SNERR2:         JMP     SNERR

; BKEEP: the text pointer kept (PUSH BX); A kept. 7e3: DSBSV cleared (a
; BLOAD's; BSAVE then sets it, for DSGSR).
BKEEP:          STZ     DSBSV
                LDY     TXTPTR
                STY     BTXP
                LDY     TXTPTR+1
                STY     BTXP+1
                RTS

; BRUN: BHD8's run checked by DSRUNH (DX the segment, BX the offset, CX the
; length): Illegal function call if refused. Then RSI-RDI's first byte its
; 20-bit start, RDL-RAH the header again, CX the length.
BRUN:
                JSR     TXSYNC         ; (GW4: TXBUF emptied, 816/gfx.s's G8RUN moves SCREEN 1 and 2's rows through it)
                LDX     #3
@a:             LDA     BHD8,X
                STA     RDL,X
                DEX
                BPL     @a
                LDA     BHD8+4
                STA     RCL
                LDA     BHD8+5
                STA     RCH
                JSR     DSRUNH         ; DX, BL: the start (7e2: the home block's)
                LDX     #2
@b:             LDA     RDL,X
                STA     RSI,X
                DEX
                BPL     @b
                LDX     #5
@c:             LDA     BHD8,X
                STA     RDL,X
                DEX
                BPL     @c
                RTS

; --- BSAVE, BLOAD (GIO86.ASM 296) ---------------------------------------------------------

; BSAVEP, BLOADP, BLDRUN (7c's tail): BSAVE's and BLOAD's file parts. The
; home block's stubs (p8/far4.s) parse the statements (BPARMS: the name by
; NAMSCN, the numbers by ADRGET) and have the run checked whole by P5's
; DSRUN before anything moves (Illegal function call: bank 8 outside the
; screen page, OODOS's memory, past $FFFFF), so a BSAVE so refused writes no
; file (the owner's answer 2). A run on the screen page (7d3) DSRUN stages
; in bank 8's RAM, so no byte here changes for it. X bit 7 set if the name
; had a type, else NAMBAS gives it .BAS; a device is Bad file mode (OO-1,
; the owner's answer 3: disk files only). The file is BSVFID ($FD), the
; segment, the offset and the length, each a word low byte first (BHDR),
; then the bytes.
;
; BSAVEP: RDL-RAH the header (DX the segment, BX the offset, AX the length),
; RSI-RDI's first byte the run's 20-bit start. The run is copied into file
; 0's buffer by DM_COPY a piece at a time (BXFER), a full record written
; first (WRITES); LODEND's close (FINPRT) writes the last.
BSAVEP:         JSR     BCHK
                LDX     #5
@h:             LDA     RDL,X
                STA     BHDR,X
                DEX
                BPL     @h
                JSR     BSTART
                LDA     #MD_SQO
                JSR     NULOPM
                JSR     SCDBIN
                JSR     BUFPHY
                LDA     #BSVFID
                JSR     BOUT
; OUT16 (GIO86.ASM 2223): BHDR's three words to the file.
OUT16:          LDY     #0
@o:             LDA     BHDR,Y
                PHY
                JSR     BOUT
                PLY
                INY
                CPY     #6
                BNE     @o
                LDA     BHDR+4         ; CX the length (OUTBLK's)
                STA     RCL
                LDA     BHDR+5
                STA     RCH
BSVLP:          LDA     RCL            ; the bytes left
                ORA     RCH
                BEQ     LODEND
                LDY     #F_ORCT
                LDA     (FDBP),Y
                CMP     #DATPSC
                BNE     :+
                JSR     WRITES         ; a full record: written, F_ORCT 0
                LDA     #0
:               PHA                    ; the place in the buffer
                EOR     #$FF           ; T0: the room left, or CX if less
                SEC
                ADC     #DATPSC
                STA     T0
                STZ     T1
                LDA     RCH
                BNE     :+
                LDA     RCL
                CMP     T0
                BCS     :+
                STA     T0
:               PLA
                PHA
                CLC
                ADC     T0
                LDY     #F_ORCT
                STA     (FDBP),Y
                PLA
                LDX     #3             ; to the buffer
                JSR     BXFER
                BRA     BSVLP

BLDRUN:         JSR     BSTART
                JSR     INPBLK
LODEND:         JMP     FINPRT

; BLOADP: file 0 opened; BSVFID first (else Bad file mode: ERBFM2), then
; the header (INP16) returned in RDL-RAH, for the stub to choose the run
; (BLODP, DEFSAD) and check it. BLDRUN: that run read (INPBLK: the disk's
; DFSTLD, to its physical address), RSI-RDI's first byte its start, CX its
; length; LODEND closes file 0.
BLOADP:         JSR     BCHK
                LDA     #MD_SQI
                JSR     NULOPM
                JSR     SCDBIN
                JSR     INCHR
                CMP     #BSVFID
                BEQ     INP16
                JMP     DERBFM         ; ERBFM2

; INP16 (GIO86.ASM 2235): the header's three words.
INP16:          LDY     #0
@i:             PHY
                JSR     INCHR
                PLY
                STA     BHDR,Y
                INY
                CPY     #6
                BNE     @i
                LDX     #5
@c:             LDA     BHDR,X
                STA     RDL,X
                DEX
                BPL     @c
                RTS

; BCHK: NAMBAS unless X says a type was given; a device's name is Bad file
; mode.
BCHK:           TXA
                BMI     :+
                JSR     NAMBAS
:               LDA     FILDEV
                BPL     :+
                JMP     DERBFM
:               RTS

; BSTART: LDBLK+8-10 the run's start, from RSI-RDI's first byte.
BSTART:         LDX     #2
@s:             LDA     RSI,X
                STA     LDBLK+8,X
                DEX
                BPL     @s
                RTS

; BOUT: A to file 0, by the disk's byte output (BINPSV's way).
BOUT:           LDX     #G_SOT
                JMP     PTRDSP

; BPARMS (GIO86.ASM 376): PRODIR (inline: a protected program's direct line
; is Illegal function call); the name (NAMSCN; BTYPE bit 7 if it had a
; type); then none, one or two numbers after commas, A 1, 0 or $FF; CX the
; first (the offset), DX the second (BSAVE's length), and the statement's
; end after two (SNERR3).
BPARMS:         LDA     CURLIN
                AND     CURLIN+1
                INC     A
                BNE     :+
                LDA     PROFLG
                BEQ     :+
                JMP     FCERR
:               JSR     NAMSCN
                ROR     BTYPE          ; C: a "."
                DECW    TXTPTR
                JSR     CHRGTR
                BNE     BPARM2
                LDA     #1             ; no numbers
                RTS

BPARM2:         JSR     SYNCHR
                .byte   ','
                JSR     ADRGET         ; DX
                LDA     RDH            ; PUSH DX
                PHA
                LDA     RDL
                PHA
                DECW    TXTPTR
                JSR     CHRGTR
                BNE     BPARM3
                PLA                    ; CX the offset
                STA     RCL
                PLA
                STA     RCH
                LDA     #0             ; one
                RTS

BPARM3:         JSR     SYNCHR
                .byte   ','
                JSR     ADRGET         ; DX the length
                DECW    TXTPTR
                JSR     CHRGTR
                BEQ     :+
                JMP     SNERR          ; SNERR3: the statement must end
:               PLA
                STA     RCL
                PLA
                STA     RCH
                LDA     #$FF           ; two
                RTS

; --- DSRUNH, DSPUTH: BLOAD's and BSAVE's runs (7c's tail, 7d3) -----------------------------

; 7e2 (the owner's option 3 of 2026-11-19): moved here from P5's seed
; (p5/seed.s) to give P5 room, the routines as they were there but for
; their names and two things: what they need of P5 (its graphics mode)
; comes by one far call to P5's DSINFO, on the screen page's path only; and the scratch byte (the probe's DM_COPY
; target, and DSPUTH's ^Z test) is this block's own, its physical address
; found by function 73 at the first run (DSSPH). BSAVE and BLOAD call them
; here without a far call. DSADR, BLKOF, DSPAGE, DSVX, DSSWAP and DSCALL are
; copies of P5's, which DSBYTE (PEEK and POKE) keeps.
;
;   DSRUNH    BLOAD's and BSAVE's run checked whole, before anything moves:
;             its 20-bit start returned; a run on the screen page staged
;             in bank 8's RAM (7d3)
;   DSPUTH    after BLOAD's BLDRUN: a run DSRUNH staged for the screen
;             page, from bank 8's RAM to the card, as far as the file gave
;             bytes (7d3)
;
; DSRUN's run is linear, from segment x 16 + offset for its length (the
; 8086 wraps the offset inside the segment: a recorded deviation). Refused,
; Illegal function call: a run past $FFFFF (it would meet bank F, OODOS's);
; one that meets bank 8 but for a run on the screen page; one with any
; 16 KB block that function 83 won't copy from, found by a one-byte DM_COPY
; from each block's first byte (83 decides by the block, so one byte
; answers for all of it). A length of 0 is no run: nothing checked.
;
; 7d3, the screen page (the owner's answers 3-6 of 2026-11-18): a run inside
; bank 8, in screen mode, whose last byte is below the page's reach (DSRUN
; routes it by the 20-bit address, as DSBYTE does) is staged in bank 8's own
; RAM at its own address, $80000 + its offset (GW-BASIC's after GX_BANK8,
; B7's question 1): DSSRUN copies the page's bytes there by DM_VREAD, P4's
; BSAVEP saves them from there and P4's BLDRUN loads the file over them, and
; DSPUT then writes to the card by DM_VWRITE the bytes the file gave (a
; file shorter than its header: those before its last record's ^Z), so the
; rest stays as it was, as a PC's BLOAD. P4 is unchanged: its DM_COPY and
; DM_LOAD reach only GW-BASIC's RAM, and the card only function 83's port
; operations. Refused, Illegal function call: in console mode, a run from
; bank 7 into bank 8 or from it into bank 9, and one past the reach. The staging takes $80000 up to the reach ($812BF at most):
; nothing else of GW-BASIC's uses bank 8's RAM.
;
; 7e3, SCREEN 1 and 2's page (the PC's CGA layout, 7e's answer 9; the owner's
; answers 2 and 7 of the 7e3 plan): DSSRUN's DSGSR, the run's last byte below
; &H4000, staged the same way, $80000 up to $83FFF; BSAVE's staging filled
; from the card and BLOAD's written to it by P5's DSGRUN (one far call each),
; which only P5 may do (the aperture). The gaps (&H1F40-&H1FFF, &H3F40-&H3FFF)
; are bank 8's RAM at their own address: never filled, never written to the
; card, so BSAVE saves them and BLOAD keeps the file's there.

; DSRUNH: DX the segment, BX the offset, CX the length (0: none). The run
; checked whole (above): Illegal function call, nothing moved, if refused;
; else DX and BL its 20-bit start (DSA).
DSRUNH:
; (GW4: OODOS 2.x's runs are 816/gfx.s's DSR816: segment 0 the workspace's bank, the screen page's segments the
; page's bytes in the aperture or SCREEN 1 and 2's staging; P4's DM_COPY and DM_LOAD take the 24-bit address)
                JSL     B_DSR816
                RTS

DSPUTH:         JSL     B_DSP816         ; (GW4: 816/gfx.s's, SCREEN 1 and 2's staging to the card)
                RTS

;@@ p1/gio86.s
; GIO86.ASM's PRINT and LPRINT, translated, in block P1 (hw/oodos.md, "The
; plan, phase 7"), with the device routines they use:
;
;   PRINT LPRNTP   PRINT and LPRINT (PRINT, LPRINT): items, ";", ","'s
;                   print zones, TAB( and SPC(, numbers as $FOUT gives them
;                   with a space after, the device's width
;   PTRGPS          the current output's column
;   PTRWDC          its width, and the last column a comma may go to
;   ADRGET          a formula as 0..65535 (TAB's and SPC's)
;
; The home block's PRINT and LPRINT stubs (p8/gwmain.s) far call these, once a
; statement. PRINT # is a file's (7c): FILGET, P4's (p4/gio86.s), a far call
; made only for a "#" (its first test is here, so a PRINT to the console pays
; nothing for it), sets PTRFIL to the file's FDB, and OUTDO sends the output
; there (res/oem.s). PRINT USING and LPRINT USING go to P3's PRINUS (p3/biprtu.s), as GIO86.ASM's
; JPRINU jumps: a far call, whose return is this statement's (PRINUS ends in
; FINPRT, as PRINT does). The 8086 keeps the width and the last comma column
; in CX on its stack, and the text pointer beside them; here they are PRTWID
; and PRTCMA, and the text pointer is TXTPTR, which the 8086's pushes keep
; and which nothing here moves but the scan itself.
;@@

; LPRINT (GIO86.ASM 431): to LPT1 (PTRFIL $FFFF), then as PRINT. PRINT
; (433): a "#" is a file's, for output (FILGET, MD_SQO in CL: P4's).
PRINT:         CMP     #'#'           ; FILGET's own first test
                BNE     PRINT1
                LDX     #MD_SQO
                STX     RCL
                JSR     FILGET
PRINT1:         JSR     PTRWDC
                STX     PRTWID
                STA     PRTCMA
NEWCHR:         DECW    TXTPTR
                JSR     CHRGTR
                BEQ     PRINTX         ; the end with no ";" or ",": CR LF
PRINTC:         BEQ     PRNTX1         ; the end after one
                CMP     #USING_TK      ; PRINT USING?
                BEQ     JPRINU
                CMP     #TAB_TK
                BEQ     TABERJ
                CMP     #SPC_TK
                BEQ     TABERJ
                CMP     #','
                JEQ     COMPRT
                CMP     #';'
                BNE     PRTS
                JMP     NOTABR

TABERJ:         JMP     TABER

; JPRINU (GIO86.ASM 425): PRINUS, TXTPTR at USING; its end is the statement's.
JPRINU:         JSR     PRINUS
                RTS

PRINTX:         JSR     CRDO
PRNTX1:         JMP     FINPRT

; An item: a string printed as it is; a number as $FOUT's text, a literal
; in FBUFF with a space put after it, which counts unless the number was
; followed by a comma and ends just before a print zone (so the next number
; starts at the zone, not a column past it). Either way, a new line first
; if it would pass the line's end and isn't at its start.
PRTS:           JSR     FRMEVL
                JSR     GETYP
                BEQ     STRDON
                DECW    TXTPTR         ; the number's terminator
                JSR     CHRGTR
                CMP     #','
                PHP                    ; Z: a comma
                LDA     TXTPTR+1
                PHA
                LDA     TXTPTR
                PHA
                JSR     FOUT           ; FBPTR at the text
                LDA     FBPTR          ; STRLIT reads at TXTPTR
                STA     TXTPTR
                LDA     FBPTR+1
                STA     TXTPTR+1
                JSR     STRLIT         ; TXTPTR at the zero after it
                LDA     #' '
                STA     (TXTPTR)
                PLA
                STA     TXTPTR
                PLA
                STA     TXTPTR+1
                PLP
                BNE     INCLEN         ; not a comma: the space counts
                JSR     PTRGPS         ; where the number ends, its space not
                CLC                    ; counted
                ADC     (FACLO)
                LDX     PRTWID         ; no width: by the zones alone
                CPX     #255
                BEQ     MODCOM
                CMP     PRTCMA         ; past the last zone: the space counts
                BCS     INCLEN
MODCOM:         INC     A              ; one before a zone?
MODCM1:         SEC
                SBC     #CLMWID
                BEQ     STRDON         ; yes: the space doesn't count
                BCS     MODCM1
INCLEN:         LDA     (FACLO)        ; the length, with the space
                INC     A
                STA     (FACLO)
STRDON:         LDA     PRTWID         ; no width: never a new line
                CMP     #255
                BEQ     LINCH2
                JSR     PTRGPS         ; at the margin: never either
                BEQ     LINCH2
                CLC
                ADC     (FACLO)        ; past 255, or past the width: a new line
                BCS     LINCRD
                DEC     A
                CMP     PRTWID
                BCC     LINCH2
LINCRD:         JSR     CRDO
LINCH2:         JSR     STRPRT
                JMP     NEWCHR

; COMPRT (GIO86.ASM 518): "," to the next print zone, or past the last a
; new line.
COMPRT:         JSR     PTRGPS
                LDX     PRTWID
                CPX     #255
                BEQ     MORCOM
                CMP     PRTCMA
                BCC     MORCOM
                JSR     CRDO
                BRA     NOTABR

MORCOM:         SEC                    ; the position mod CLMWID, less CLMWID
                SBC     #CLMWID
                BCS     MORCOM
                EOR     #$FF           ; NEG, DEC: CLMWID - mod - 1
                BRA     ASPA2

TBFC:           JMP     FCERR          ; (TABER's)

; TABER (GIO86.ASM 537): TAB(n) to column n-1 (0-based: n), a new line first
; if past it; SPC(n), n spaces. Both mod the width (unless 255). OO-1 (the
; IBM manual's pp. 327, 340: SPC 0-255, TAB 1-255): a negative n, TAB(0),
; and n past 255 are Illegal function call (a default, for the owner's veto;
; the source takes them as 0, and a large n mod the width).
TABER:          PHA                    ; TAB_TK or SPC_TK
                JSR     CHRGTR
                JSR     ADRGET         ; DX
                PLA
                PHA
                LDX     RDH            ; negative, or past 255 (review round 1, F5)
                BNE     TBFC
                CMP     #SPC_TK        ; SPC: n as it is
                BEQ     SPCNDC
                LDA     RDL            ; TAB(0)
                BEQ     TBFC
                DECW    RDL            ; TAB: less one
SPCNDC:         LDA     PRTWID         ; mod the width: DL the place to go
                CMP     #255
                BEQ     LNOMOD
                STA     RBL
                STZ     RBH
                JSR     IMOD
                LDA     FACLO
                STA     RDL
LNOMOD:         JSR     SYNCHR
                .byte   ')'
                DECW    TXTPTR
                PLA
                SEC
                SBC     #SPC_TK        ; SPC: A = 0, the count DL
                BEQ     DOSIZT
                JSR     PTRGPS         ; TAB: from the column
DOSIZT:         EOR     #$FF           ; NEG, DEC: DL - A - 1
                CLC
                ADC     RDL
                BCS     ASPA2          ; ahead: spaces to it
                INC     A
                BEQ     NOTABR         ; there already
                JSR     CRDO           ; behind: a new line, then DL spaces
                LDA     RDL
                DEC     A
                BMI     NOTABR
ASPA2:          INC     A
ASPAC:          STA     RDL            ; A spaces (none: 256, as the 8086)
                LDA     #' '
REPOUT:         JSR     OUTDO
                DEC     RDL
                BNE     REPOUT
NOTABR:         JSR     CHRGTR         ; past ";", "," or ")"
                JMP     PRINTC         ; a new line only if more follows

; --- PTRGPS, PTRWDC (GIO86.ASM 1208) ------------------------------------------------

; PTRGPS: the current output's column (the console's, LPT1's or a file's) in
; A, Z set at the margin. A file's is FILPOS (the 8086's G_GPS: OO-1, the
; FDB is P4's): a disk file's F_POS, as OUTDO keeps it beside the run it
; hands P4; a device's file's, the device's column, which P4's DEVSOT sets
; after each byte.
PTRGPS:         LDA     PTRFIL+1       ; 0 the console; a file's FDB in W3's
                BEQ     @con           ; window; else LPT1 ($FFFF), as OUTDO
                CMP     #FDB_HI        ; has it
                BCC     @lpt
                INC     A
                BEQ     @lpt
                LDA     FILPOS
                RTS
@lpt:           LDA     LPTPOS
                RTS
@con:           JSR     TXSYNC         ; 7d1: the screen's column is P6's cursor,
                LDA     TTYPOS         ; once what is waiting in TXBUF has run
                RTS

; --- EOF, LOC, LOF (GIO86.ASM 596) --------------------------------------------------------

; FILFNP (the project's own): the resident FILFUN's, X the function as FINGO
; has it (2 x its token's offset), or 0 for INPUT$ (FIXINP's). OUTDO's run
; is sent first (FLUSHR), so LOC and LOF inside a PRINT # to the same file
; count every byte printed before them, as the 8086's OUTDO has written
; each at once (W1, 2026-11-15).
FILFNP:         PHX
                JSR     FLUSHR
                PLX
                CPX     #0
                BNE     :+
                JMP     FIXINPP
:               CPX     #2 * (LOC_FN - ONEFUN)
                BEQ     LOC
                BCS     LOF

; EOF(n): -1 at the file's end, else 0. A byte backed up isn't the end; an
; end found (F_ORCT 0) is; else the device's EOF (DSKEOF).
EOF:            JSR     FACFPT
                BEQ     ERFNO4
                STZ     RBL            ; BX = 0
                STZ     RBH
                LDY     #F_FLGS
                LDA     (FDBP),Y
                AND     #FL_BKC
                BNE     GFUNX
                DEC     RBL            ; BX = -1
                DEC     RBH
                LDY     #F_ORCT
                LDA     (FDBP),Y
                BEQ     GFUNX
                LDX     #G_EOF
                JSR     SIDSP
                BRA     GFUNX

ERFNO4:         JMP     DERFNO

; LOC(n): the device's LOC (DSKLOC: the records read or written), as an
; integer; OO-1 (F3, the owner's answers 3 and 4): past 32,767 a disk file's
; is the FAC itself, an exact double, which DSKLOC makes (VALTYP double).
; LOF(n): its LOF, which makes the FAC itself (DSKLOF).
LOC:            LDX     #G_LOC
GENFUN:         JSR     FACDSP
                LDA     VALTYP
                CMP     #VT_DBL
                BNE     GFUNX
                RTS

GFUNX:          JMP     MAKINT

LOF:            LDX     #G_LOF
                JMP     FACDSP

; --- GET and PUT (GIO86.ASM 627) ----------------------------------------------------------

; DPUTG: GET or PUT [#]n[, record], X 0 GET, 1 PUT (the 8086's CX, PGTFLG
; here). The file must be open and random, else Bad file mode (54: the IBM
; manual's A-3, GET or PUT of a closed file, and the source's); with a
; record (OO-1, F3: RECNUM's, DX and NHI, where the source's ADRGET takes
; 16 bits), A is 2 GET or 3 PUT, else 0 or 1, for the device's random
; function (G_RND: the disk's DSKRND). FDBP is kept round the record's
; formula, as the 8086's PUSH SI (a function in it, LOF say, finds an FDB of
; its own).
DPUTG:          STX     PGTFLG
                JSR     POFNUM
                JSR     FDBPTR
                BEQ     ERBFM1         ; not open: 54, not ERRFNO's 52
                LDY     #F_MODE
                LDA     (FDBP),Y
                CMP     #MD_RND
                BNE     ERBFM1
                DECW    TXTPTR
                JSR     CHRGTR
                BEQ     RELRND         ; the statement's end: the next record
                JSR     SYNCHR
                .byte   ','
                LDA     FDBP
                PHA
                LDA     FDBP+1
                PHA
                JSR     FRMEVL
                PLA
                STA     FDBP+1
                PLA
                STA     FDBP
                JSR     RECNUM         ; DX, NHI: the record
                LDA     PGTFLG
                CLC
                ADC     #2
                BRA     RELRN1

RELRND:         LDA     PGTFLG
RELRN1:         LDX     #G_RND
                JMP     SIDSP

ERBFM1:         JMP     DERBFM

ERBRN1:         JMP     DERBRN

; RECNUM (OO-1, F3, the owner's answers 1 and 8): the FAC a record number,
; the IBM manual's 1 to 16,777,215 (pp. 113, 279, A-4), to DX and NHI (its
; top byte). A string is Type mismatch (SIGNS), a negative number Bad record
; number. An integer is itself; a number below 32,767.5 FRCINT's, as before
; F3 (ADRGET's); from 32,767.5 (the owner's answer 11: FRCINT would be
; Overflow there) the nearest integer, a half up: its single (FRCSNG), .5
; added below 2^23 (FADDH: above it a single has no fraction), then QINT's
; BL:DX. Past 16,777,215 Bad record number. 0 is DSKRND's.
RECNUM:         JSR     SIGNS
                BMI     ERBRN1
                STZ     NHI
                JSR     GETYP
                BMI     @i             ; an integer
                LDA     FACEXP
                CMP     #$80 + 16      ; 32,768 or more: the single's way
                BCS     @b
                CMP     #$80 + 15      ; below 16,384: FRCINT
                BNE     @i
                LDA     FACM1          ; 32,767.5 to 32,767.99...: the top 16
                CMP     #$7F           ; bits of the mantissa ones (positive;
                BNE     @i             ; the 16th the half's)
                LDA     FACLO+1
                CMP     #$FF
                BEQ     @b
@i:             JSR     FRCINT         ; BX
                LDA     RBL
                STA     RDL
                LDA     RBH
                STA     RDH
                RTS
@b:             JSR     FRCSNG
                LDA     FACEXP
                CMP     #$80 + 24      ; 2^23 or more: no fraction
                BCS     @q
                JSR     FADDH
@q:             LDA     FACEXP         ; past 2^24 - 1
                CMP     #$80 + 25
                BCS     ERBRN1
                JSR     QINT           ; BL:DX
                LDA     RBL
                STA     NHI
                RTS

; GETDAT (the project's own): A/X FDBP's FIELD buffer, the 8086's FD_DAT
; (FDDAT, by its number). Y used.
GETDAT:         LDY     #F_NUM
                LDA     (FDBP),Y
                ASL     A
                TAY
                LDA     FDDAT,Y
                LDX     FDDAT+1,Y
                RTS

; --- OUTDO's run, FINPRT's part, SETPTR (the project's own) -------------------------------

; FLUSHP: OUTDO's run full (res/oem.s). FLUSHR: the bytes OUTDO left in
; RUNBUF sent to PTRFIL's file, each as the 8086's OUTDO sends one (G_SOT,
; PTRDSP: DSKSOT). RUNLEN is 0 before the first, so an error on the way
; (Disk full) leaves nothing for FINPRT to send again. FDBP and A are
; kept; X and Y used.
FLUSHP:
FLUSHR:         PHA
                LDA     RUNLEN
                BEQ     @x
                STA     FLCNT
                STZ     RUNLEN
                STZ     FLIDX
                LDA     FDBP
                PHA
                LDA     FDBP+1
                PHA
@l:             LDX     FLIDX
                LDA     RUNBUF,X
                LDX     #G_SOT
                JSR     PTRDSP
                INC     FLIDX
                DEC     FLCNT
                BNE     @l
                PLA
                STA     FDBP+1
                PLA
                STA     FDBP
@x:             PLA
                RTS

; FINPRP: FINPRT's part (GIO86.ASM 2124, res/oem.s), when OUTDO's run waits,
; FREFDB is set or file 0 is open: the run sent, FREFDB's FDB freed, and
; file 0 closed (CLSFIL: not while a load is under way).
FINPRP:         JSR     FLUSHR
                LDA     FREFDB+1
                BEQ     NFRFDB
                STA     FDBP+1
                LDA     FREFDB
                STA     FDBP
                JSR     FFREE
NFRFDB:         STZ     FREFDB
                STZ     FREFDB+1
                LDA     #0
                JMP     CLSFIL

; SETPTR: PTRFIL = A/X (the 8086's MOV PTRFIL), OUTDO's run for the file it
; was first sent; for a file, FDBP at its FDB, and what the resident core
; reads of it without P4 (OO-1): FILPOS its column, the device's (G_GPS:
; the disk's F_POS, LPT1's LPTPOS, ...), as the 8086's PTRGPS asks it;
; FILWID its width (F_WID, the 8086's PTRWID); FILDVC bit 7 if it is a
; device's, whose bytes OUTDO sends to P4 one at a time (DEVSOT).
SETPTR:         PHA
                PHX
                JSR     FLUSHR
                PLX
                PLA
                STA     PTRFIL
                STX     PTRFIL+1
                CPX     #0             ; the console
                BEQ     @r
                CPX     #$FF           ; LPT1
                BEQ     @r
                STA     FDBP
                STX     FDBP+1
                LDY     #F_WID
                LDA     (FDBP),Y
                STA     FILWID
                LDY     #F_DEV
                LDA     (FDBP),Y
                AND     #$80
                STA     FILDVC
                LDX     #G_GPS
                JSR     SIDSP
                STA     FILPOS
@r:             RTS

; DEVSOT (the project's own): OUTDO's byte A for PTRFIL's file when it is a
; device's (FILDVC): the device's output (G_SOT), the 8086's OUTDO and
; PTRDSP, then FILPOS its column (G_GPS), for the resident PTRGPS. FDBP is
; kept (a P4 routine may be mid-way with its own); A, X and Y used.
DEVSOT:         LDX     FDBP
                PHX
                LDX     FDBP+1
                PHX
                LDX     #G_SOT
                JSR     PTRDSP
                LDX     #G_GPS
                JSR     PTRDSP
                STA     FILPOS
                PLX
                STX     FDBP+1
                PLX
                STX     FDBP
                RTS

; --- CRIFEL, UPDPOS (GIO86.ASM 1295) ------------------------------------------------------

; CRIFEL: for a device's output routine: A to the raw output at BXVEC (the
; 8086's BX), a CR and an LF first if A is printable, the width (CRDL, the
; 8086's DL) isn't 255 and the column (CRDH, DH) is at it or past. The raw
; routine moves CRDH (UPDPOS). A is kept round the CR LF.
CRIFEL:         CMP     #' '
                BCC     NOCR           ; not printable
                LDX     CRDL
                CPX     #255
                BEQ     NOCR           ; no width
                LDX     CRDH
                CPX     CRDL
                BCC     NOCR           ; room on the line
                PHA
                LDA     #13
                JSR     CALLBX
                LDA     #10
                JSR     CALLBX
                PLA
NOCR:
CALLBX:         JMPI    BXVEC          ; the byte out, the column moved

; UPDPOS (1314): CRDH (DH) moved for A: a printable byte on one, a CR to 0,
; a BS back one (not below 0); nothing else moves it. A and Y kept.
UPDPOS:         CMP     #' '
                BCC     NPRINT
                INC     CRDH
                RTS

NPRINT:         CMP     #13
                BNE     NOTCR
                STZ     CRDH           ; ZERPOS
                RTS

NOTCR:          CMP     #8
                BNE     UPPOSX
                LDX     CRDH
                BEQ     UPPOSX
                DEC     CRDH
UPPOSX:         RTS

; --- POFNUM, PRFNUM, GETNZB (GIO86.ASM 670) -----------------------------------------------

; POFNUM: [#]n; PRFNUM: #n; GETNZB: n. A the number, 1-255: 0 is Bad file
; number, and so (OO-1) is one past NMFILE, the FDB table's last.
POFNUM:         LDA     (TXTPTR)
                CMP     #'#'
                BNE     GETNZB
PRFNUM:         JSR     SYNCHR
                .byte   '#'
GETNZB:         JSR     GETBYT
                CMP     #0
                BEQ     ERBFN1
                CMP     #NMFILE + 1    ; OO-1
                BCS     ERBFN1
RET9:           RTS

ERBFN1:         JMP     DERBFN

; --- FILINP, FILGET, FILSET, FILSCN (GIO86.ASM 698) ---------------------------------------

; FILINP: "#n," for input (INPUT #, LINE INPUT #); FILGET: for the mode in
; CL (MD_SQO: PRINT #, WRITE #), A the character at TXTPTR. Not "#": nothing.
; The file must be open (else DERFNO) in that mode, or random (else Bad
; file mode; Input past end for input, OO-1: the IBM manual's A-11); then
; past the comma, and PTRFIL at its FDB (FILSET).
FILINP:         LDX     #MD_SQI
                STX     RCL
FILGET:         CMP     #'#'
                BNE     RET9
                LDA     RCL            ; PUSH CX: the mode wanted
                PHA
                JSR     FILSCN
                BEQ     ERFNO3
                STA     T0             ; the file's mode
                PLA
                CMP     T0
                BEQ     GDFILM
                TAX                    ; the mode wanted
                LDA     T0
                CMP     #MD_RND        ; a random file takes them all
                BEQ     GDFILM
                CPX     #MD_SQI        ; OO-1: reading a file opened for output
                BNE     ERBFM3         ; or append is Input past end (the IBM
                JMP     DERRPE         ; manual's A-11); writing one for input 54

GDFILM:         JSR     SYNCHR
                .byte   ','
; FILSET (712): PTRFIL at the FDB FILSCN found (the 8086's CX: FDBP).
FILSET:         LDA     FDBP
                LDX     FDBP+1
                JMP     SETPTR

ERBFM3:         JMP     DERBFM

ERFNO3:         JMP     DERFNO

; GETPTR (740): VARPTR(#n), A the number: PTR at file n's FDB, its F_MODE
; (OO-1: in P4's FDB table, FDB0 on, FDBLEN apart); Bad file number if the
; file isn't open.
GETPTR:         JSR     FDBPTR
                BEQ     ERFNO3
                CLC
                LDA     FDBP
                ADC     #F_MODE
                STA     PTR
                LDA     FDBP+1
                ADC     #0
                STA     PTR+1
                RTS

; FILSCN (726): [#]n; FILIDX: its number in A; FILID2: the same. DL the
; number, FDBP its FDB; A the file's mode, Z set if it isn't open (then no
; FDB is in use for it).
FILSCN:         JSR     POFNUM
FILIDX:         STA     RDL
FILID2:         JSR     FDBPTR
                BEQ     NTOPEN
                LDY     #F_MODE
                LDA     (FDBP),Y       ; (not zero: open)
NTOPEN:         RTS

; ADRGET (GIO86.ASM 766): a formula as 0..65535 in DX (FRQINT's), TXTPTR
; past it.
ADRGET:         JSR     FRMEVL
ADRGE2:         JSR     FRQINT
                LDA     FACLO
                STA     RDL
                LDA     FACLO+1
                STA     RDH
                RTS

; PRGFIL (GIO86.ASM 790): file 0 opened for LOAD, SAVE or MERGE, in mode A
; (the 8086's DH): the name (NAMSCN), TEMP past it (PRGFIN puts TXTPTR back
; there), ".BAS" if it has no type (NAMBAS); NULOPN: file 0, no length,
; OPNFIL. PTRFIL returns at its FDB, so every input and output is the file's.
PRGFIL:         STA     FILMOD
                JSR     NAMSCN         ; C set: a "." in it
                PHP
                LDA     TXTPTR
                STA     TEMP
                LDA     TXTPTR+1
                STA     TEMP+1
                PLP
                BCS     NULOPN
                JSR     NAMBAS
                BRA     NULOPN         ; PRGFIX

; NULOPM (815): file 0 opened in mode A, the name NAMSCN found (LIST's file).
NULOPM:         STA     FILMOD
NULOPN:         STZ     RCL
                STZ     RCH
                LDA     #0
                JMP     OPNFIL

; NAMBAS (GIO86.ASM 806): a disk file's blank type made BAS; a device's name
; (FILDEV negative) is left as it is.
NAMBAS:         LDA     FILDEV
                BMI     NAMBAX
                LDA     PEXT           ; OODOS 2.x: PATHA's last name with no "."
                BNE     NAMBAX         ; (816/dos.s), ".BAS" put on its end
                JSR     PBAS
                BCC     NAMBAX
                JMP     DERIFN
                LDA     FILNM+8
                CMP     #' '
                BNE     NAMBAX
                LDA     #'B'
                STA     FILNM+8
                LDA     #'A'
                STA     FILNM+9
                LDA     #'S'
                STA     FILNM+10
NAMBAX:         RTS

; --- OPNFIL, CLSALL, CLSFIL (GIO86.ASM 830) -----------------------------------------------

; OPNFIL: file A opened, CX its length (0 the default), FILMOD its mode,
; FILNAM its drive, name and type: File already open if it is; else the
; device's open (TBLDSP's G_OPN: the disk's DSKOPN, LPTOPN, COMOPN, ...),
; A the device id. PTRFIL returns at its FDB.
OPNFIL:         STA     OPNNUM         ; BX: the number
                JSR     FDBPTR
                BNE     ERFAO1
                LDA     FILDEV         ; the device id (0..n a disk, -1..-n the table's)
                JSR     CDEVID         ; X: its place in DVPTR
                LDY     #G_OPN         ; the open function (AL still the device id)
                STY     GFCODE
                JMP     TBLDSP

ERFAO1:         JMP     DERFAO

; CLSALP (862): every file closed. OO-1: each number of the table in turn
; (CLSFIL passes over one not open), where the 8086 walks its chain.
CLSALP:         STZ     CLSNUM
CLSAL1:         LDA     CLSNUM
                CMP     #NMFILE + 1
                BCS     CLSALX
                JSR     CLSFIL
                INC     CLSNUM
                BRA     CLSAL1

CLSALX:         RTS

; CLSFIL (880): file A closed: not while NLONLY says not (bit 7: none;
; bit 0: not file 0); nothing if it isn't open. FREFDB holds the FDB while
; the device closes it (DSKCLS), so an error there still frees it (FINPRT);
; then FFREE. OO-1: OUTDO's run is sent first, so a file is never closed
; with its last bytes still in RUNBUF.
CLSFIL:         JSR     FLUSHR         ; (OO-1; A kept)
                TAX                    ; the number
                LDA     NLONLY
                BMI     RET22
                LSR     A
                BCC     CLSFL1
                CPX     #0
                BEQ     RET22
CLSFL1:         TXA
                JSR     FDBPTR
                BEQ     RET22
                LDA     FDBP
                STA     FREFDB
                LDA     FDBP+1
                STA     FREFDB+1
                LDX     #G_CLS
                JSR     SIDSP
                STZ     FREFDB
                STZ     FREFDB+1
                JMP     FFREE

RET22:          RTS

; --- INCHR, INCHRE, INCHSI (GIO86.ASM 912) ------------------------------------------------

; INCHR: the next byte from PTRFIL's file in A. At its end Input past end;
; but file 0's end is a load's (FL0EOF): a binary one's, C set back (a
; BLOAD's, a later step's); a text one's (LDREOF) is a CHAIN's end if one
; is under way (CHNFLG: CHNRET, which MAIN far calls on LDRUN, as for a run:
; OO-1, the far call rule), else it ends the load (NOTCHN): every file
; but the others NLONLY keeps may be closed, file 0 closed (PRGFIN); then
; not run, "Ok" and a CR, which ends the line being read; or run: the
; 8086's RUNC and NEWSTT are the home block's (OO-1: the far call rule),
; so LDRUN says so and the line ends with a CR, which DSKCHP (p4/scnedt.s)
; returns to MAIN as C set.
INCHR:          JSR     INCHRE
                BCC     INCHRX
                LDY     #F_NUM
                LDA     (FDBP),Y
                BEQ     FL0EOF
                JMP     DERRPE

FL0EOF:         LDY     #F_CODE
                LDA     (FDBP),Y
                CMP     #FC_BIN
                BNE     LDREOF
                SEC
                RTS

LDREOF:         LDA     CHNFLG         ; a CHAIN: its end, CHNRET (OO-1: by
                BEQ     NOTCHN         ; MAIN, which far calls it, as the run)
                LDA     #$80
                STA     LDRUN
                BRA     NOTCH2

NOTCHN:         LDA     NLONLY
                AND     #$80
                STA     NLONLY
                JSR     PRGFIN
                LDA     RUNFLG
                BEQ     NORUNC
                LDA     #$80           ; OO-1: run, by MAIN
                STA     LDRUN
                BRA     NOTCH2

NORUNC:         LDA     #<REDDY        ; "Ok"
                STA     PTR
                LDA     #>REDDY
                STA     PTR+1
                JSR     STROUTC
NOTCH2:         LDA     #13
INCHRX:         RTS

; INDSKC, INCHRE: the next byte from PTRFIL's file, C set at its end.
; INCHSI: FDBP's. LPT1 can't be read (Bad file mode); the keyboard's is
; INCHRI. A file for output can't (Bad file mode); one whose end has been
; found is at its end again; a byte backed up comes first; else the
; device's (DSKSIN). At the end F_ORCT and F_BREM are 0, A as it came.
INDSKC:
INCHRE:         LDA     PTRFIL
                STA     FDBP
                LDA     PTRFIL+1
                STA     FDBP+1
INCHSI:         LDA     FDBP           ; $FFFF: LPT1
                AND     FDBP+1
                INC     A
                BEQ     ERBFM6
                LDA     FDBP           ; 0: the keyboard
                ORA     FDBP+1
                BNE     INGFDB
                JMP     INCHRI

INGFDB:         LDY     #F_MODE
                LDA     (FDBP),Y
                CMP     #MD_SQO
                BEQ     ERBFM6
                LDY     #F_ORCT
                LDA     (FDBP),Y
                BEQ     INCEOF
                LDY     #F_FLGS
                LDA     (FDBP),Y
                BMI     GETBKC         ; FL_BKC
                LDX     #G_SIN
                JSR     SIDSP
                BCS     INCEOF
                RTS

INCEOF:         PHA
                LDA     #0
                LDY     #F_ORCT
                STA     (FDBP),Y
                INY                    ; F_BREM
                STA     (FDBP),Y
                PLA
                SEC
                RTS

GETBKC:         AND     #$FF - FL_BKC
                STA     (FDBP),Y
                LDY     #F_BAKC
                LDA     (FDBP),Y
                CLC
                RTS

ERBFM6:         JMP     DERBFM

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

; CRDO (GIO86.ASM 1026): CR and LF; A = 0 and Z set. CRDONZ (1013): only if
; the current output isn't at its left margin. CRFIN (1006): A = 0.
CRDONZ:         LDX     #0             ; the device as OUTDO takes it
                JSR     ISFLIO
                BEQ     :+
                INX
:               LDA     TTYPOS,X
                BNE     CRDO
                RTS

CRDO:           LDA     #13
                JSR     OUTDO
                LDA     #10
                JSR     OUTDO
CRFIN:          LDA     #0
                RTS

; --- OUTDO (GIO86.ASM 1038) --------------------------------------------------------------

OUTDO:          PHP
                PHA
                PHX
                PHY
                LDX     #0             ; X: the column's index, 0 the console, 1 LPT1:
                LDY     PTRFIL         ; the console only if both of PTRFIL's bytes
                BNE     @tolpt         ; are 0, as ISFLIO has it (a file's FDB may
                LDY     PTRFIL+1       ; have a low byte of 0)
                BEQ     @con
@tolpt:         LDY     PTRFIL+1       ; a file's FDB is in P4's RAM, in W3's
                CPY     #FDB_HI        ; window; LPT1 is $FFFF, and so is any
                BCC     @tolp1         ; other PTRFIL, as 7a had it
                INY
                BEQ     @tolp1
                JMP     @file
@tolp1:         JMP     @lpt
@con:           BIT     SCRMOD         ; screen mode: LSTCHR is P6's PUTC's
                BMI     :+
                STA     LSTCHR         ; (SCRN:'s, p4/gioscn.s SCNOL1: W10)
:               CMP     #' '
                BCC     @ctl
                PHA
                LDA     TTYPOS,X       ; at the width: the console wraps itself,
                CMP     LINLEN,X       ; as the PC's screen does
                BCC     @col
                STZ     TTYPOS,X
@col:           INC     TTYPOS,X
                PLA
                CMP     #$FF           ; the "not typed" mark: a column, not sent
                BNE     @send          ; to the console (to the screen it is: P6's
                BIT     SCRMOD         ; PRTMAP marks the line with it)
                BPL     @done
                BRA     @send
@ctl:           CMP     #13
                BNE     @bs
                STZ     TTYPOS,X
                BRA     @send
@bs:            CMP     #8
                BNE     @tab
                LDY     TTYPOS,X
                BEQ     @send
                DEC     TTYPOS,X
                BRA     @send
@tab:           CMP     #9             ; to the next column of 8
                BNE     @send
                LDA     TTYPOS,X
                ORA     #7
                INC     A
                STA     TTYPOS,X
                LDA     #9
@send:          BIT     SCRMOD
                BMI     @txb
                JSR     @out
@done:          PLY
                PLX
                PLA
                PLP
                RTS
@lpt:           CMP     #' '           ; LPT1 (LPTSOT): CRIFEL, a printable
                BCC     @lpc           ; character at the width after a CR LF
                LDY     LPTPOS
                CPY     LINLEN+1
                BCC     @lpw
                PHA
                LDA     #13
                JSR     LPOUT1
                LDA     #10
                JSR     LPOUT1
                PLA
@lpw:           CMP     #$FF           ; the "not typed" mark: a column, not sent
                BNE     @lpc
                INC     LPTPOS
                BRA     @done
@lpc:           JSR     LPOUT1
                BRA     @done
; A file's byte (7c): the 8086's PTRDSP to the disk's DSKSOT (p4/giodsk.s).
; OO-1: the bytes wait in RUNBUF, and P4 takes them as a run, in one far
; call (FLUSHP) when RUNBUF is full or at FINPRT, or before anything else
; P4 does (hw/oodos.md, V1: the device interface takes runs). The column
; moves as SOUTPS moves F_POS: a CR to 0, a printable byte on one. A
; device's file (LPT1:, COM1:, SCRN:, CONS:: FILDVC, which P4's SETPTR
; sets) keeps its own column and line ends in P4, so its byte goes there at
; once, one far call each (DEVSOT, which sets FILPOS): a printer or a port
; is slower than the call.
@file:          BIT     FILDVC
                BMI     @dev
                LDX     RUNLEN
                STA     RUNBUF,X
                INX
                STX     RUNLEN
                CMP     #13
                BNE     @fp
                STZ     FILPOS
                BRA     @fful
@fp:            CMP     #' '
                BCC     @fful
                INC     FILPOS
@fful:          CPX     #RUNSIZ
                BCC     @done
                JSR     FLUSHP
                BRA     @done
@dev:           JSR     DEVSOT
                JMP     @done
; 7d1's screen mode: the byte into TXBUF, which P6 takes as a run (TXRUN,
; one far call) when it is full, at FINPRT, and at every entry of P6's (the
; editor's line, a break), as a file's bytes go to P4. TTYPOS has moved as
; for the console; P6 sets it from its cursor after each run, and the column's
; readers (PTRGPS: PRINT's commas, TAB and its line ends; POS) run TXBUF
; first (TXSYNC), since the screen's control codes move the cursor as OUTDO
; doesn't count.
@txb:           LDX     TXLEN
                STA     TXBUF,X
                INX
                STX     TXLEN
                BPL     @done          ; (TXBUF is 128)
                JSL     B_TXRUN
                JMP     @done
@out:           PHX                    ; X: the device
                LDY     #C_WRITE
                CPX     #0
                BEQ     :+
                LDY     #L_WRITE
:               JSR     BDOS
                PLX
                RTS

; BAKCHR (1074): A backed up into PTRFIL's file; BCHRSI: FDBP's. The next
; INCHSI gives it.
BAKCHR:         PHA
                LDA     PTRFIL
                STA     FDBP
                LDA     PTRFIL+1
                STA     FDBP+1
                PLA
BCHRSI:         LDY     #F_BAKC
                STA     (FDBP),Y
                LDY     #F_FLGS
                LDA     (FDBP),Y
                ORA     #FL_BKC
                STA     (FDBP),Y
                RTS

; --- BINSAV, DEVBOT, FSTLOD, SCDASC (GIO86.ASM 1095) ---------------------------------------

; BINSAV: a tokenised SAVE: the line pointers back to numbers (SCCPTR, P2's),
; not of a protected program (PROCHK, inline: Illegal function call),
; binary (SCDBIN), 255 first; BINPSV: A first (PROSAV's 254), then the text,
; TXTTAB to VARTAB, by the device's block output (OUTBLK: the disk's
; DEVBOT); then PRGFIN (file 0 closed, TXTPTR back). P4 sends each byte to
; the device itself, as the 8086's OUTDO (FILOU3) does, not through the
; resident OUTDO's run.
BINSAV:         JSR     SCCPTR
                LDA     PROFLG
                BEQ     :+
                JMP     FCERR
:               JSR     SCDBIN
                LDA     #255
BINPSV:         LDX     #G_SOT
                JSR     PTRDSP
                SEC                    ; CX: the bytes to save
                LDA     VARTAB
                SBC     TXTTAB
                STA     RCL
                LDA     VARTAB+1
                SBC     TXTTAB+1
                STA     RCH
                BCC     BINSVX         ; none (JBE)
                ORA     RCL
                BEQ     BINSVX
                LDA     TXTTAB
                STA     RBL
                LDA     TXTTAB+1
                STA     RBH
                JSR     OUTBLK
BINSVX:         JMP     PRGFIN

; DEVBOT (1144): CX bytes from BX to PTRFIL's file, each by the device's
; byte output; BX past them. OUTBLK (1164): PTRFIL's block output.
DEVBOT:         LDA     RCL
                ORA     RCH
                BEQ     RET27
                LDA     (RBL)
                LDX     #G_SOT
                JSR     PTRDSP
                INCW    RBL
                LDA     RCL
                BNE     :+
                DEC     RCH
:               DEC     RCL
                BRA     DEVBOT

RET27:          RTS

; DEVBIN (1120): CX bytes from PTRFIL's file to BX, each by the device's
; byte input (a device with no block input of its own: LOAD's FSTLOD from
; one); BX past them, C set if its end came first.
DEVBIN:         CLC
                LDA     RCL
                ORA     RCH
                BEQ     RET27
                LDX     #G_SIN
                JSR     PTRDSP
                BCS     RET27
                STA     (RBL)
                INCW    RBL
                LDA     RCL
                BNE     :+
                DEC     RCH
:               DEC     RCL
                BRA     DEVBIN

OUTBLK:         LDX     #G_BOT
                JMP     PTRDSP

; FSTLOD (1190): a tokenised program to BX (TXTTAB), its first byte (255 or
; 254) read: CX the most it may take, FRETOP - 86 - BX; binary (SCDBIN);
; the block read (INPBLK: the disk's DFSTLD, to BX's physical address,
; LDBLK+8-10, function 73's: 7c's tail). BX returns past it. OO-1:
; whether it fitted is BINLOD's (p4/dskcom.s), by the program's links, not
; the read's C (the 8086's OUTLOD when the file is longer than CX): CP/M's
; last record runs past the program's end.
FSTLOD:         SEC
                LDA     FRETOP
                SBC     #86
                STA     RCL
                LDA     FRETOP+1
                SBC     #0
                STA     RCH
                SEC
                LDA     RCL
                SBC     RBL
                STA     RCL
                LDA     RCH
                SBC     RBH
                STA     RCH
                BCS     :+
                STZ     RCL            ; (OO-1: no room at all is none)
                STZ     RCH
:               JSR     SCDBIN
                LDA     RBL            ; DFSTLD's destination
                LDX     RBH
                LDY     #0
                JSR     P73
INPBLK:         LDX     #G_BIN
                JMP     PTRDSP

; PTRWDC: X = the current output's width (LINLEN; WIDTH is 7d's), A the last
; column a comma may print at: the width less its remainder mod 14, less 14
; (80: 56). PTRWID: a file's width is its F_WID: OO-1, FILWID, which P4's
; SETPTR keeps with PTRFIL, so P1 needn't read P4's FDB for it (255 for a
; disk file; LPT1:'s 80, ...).
PTRWDC:         LDA     PTRFIL+1       ; 0 the console; a file's FDB in W3's
                BEQ     @con           ; window; else LPT1 ($FFFF), as OUTDO
                CMP     #FDB_HI        ; has it
                BCC     @lpt
                INC     A
                BEQ     @lpt
                LDA     FILWID
                BRA     @w
@lpt:           LDA     LINLEN+1
                BRA     @w
@con:           LDA     LINLEN
@w:             TAX
@m:             SEC
                SBC     #14
                BCS     @m
                CLC
                ADC     #28
                EOR     #$FF           ; NEG
                INC     A
                STX     T0
                CLC
                ADC     T0
                RTS

; --- FACDSP, FILDSP, PTRDSP, SIDSP (GIO86.ASM 1343) ---------------------------------------

; FACDSP: the device's function X for file FAC (0 is Bad file number);
; FILDSP: for file A, which must be open. PTRDSP: for PTRFIL's FDB; SIDSP:
; for FDBP's: its device (F_DEV, CDEVID) and TBLDSP. The function's own
; registers come back (A, BX). The console's and LPT1's pseudo FDBs (0,
; $FFFF) are the OEM's OUTDO's (res/oem.s), and never come here (OO-1).
FACDSP:         STX     GFCODE         ; the 8086's AH
                JSR     CONINT
                CMP     #0
                BEQ     ERBFN2
FILDSP:         JSR     FDBPTR
                BEQ     ERFNO2
                LDX     GFCODE
                BRA     SIDSP

ERBFN2:         JMP     DERBFN

ERFNO2:         JMP     DERFNO

PTRDSP:         PHA
                LDA     PTRFIL
                STA     FDBP
                LDA     PTRFIL+1
                STA     FDBP+1
                PLA
SIDSP:          STX     GFCODE         ; the function (the 8086's AH)
                PHA
                LDY     #F_DEV
                LDA     (FDBP),Y       ; (AL) = device number
                JSR     CDEVID         ; X: its place in DVPTR
                PLA
; TBLDSP (GIO86.ASM 1418): function GFCODE of the device whose DVPTR place
; is X (0 the disk, 2 KYBD:, ...): an entry of 0 is Device unavailable.
; OO-1: each entry is the device's own two-instruction jump (p4/giotbl.s),
; which indexes its table by GFCODE, where the 8086's TBLDSP indexes it
; (IOJUMP); A, and the caller's FDBP and pseudo-registers, reach the
; routine as they came.
TBLDSP:         PHA
                LDA     CS DVPTR+1,X
                BEQ     ERDNA2
                PLA
                JMP     (.loword(DVPTR),X)

ERDNA2:         JMP     DERDNA

; CDEVID (GIO86.ASM 1452): A a device id (0..n a disk, -1..-n a device of
; the table): X its place in DVPTR, 0 for a disk, 2 * -A for a device, and
; Z set for a disk. A is kept.
CDEVID:         LDX     #0
                PHA
                ORA     #0
                BPL     CDEV2          ; a disk
                EOR     #$FF           ; NEG: the device's number
                INC     A
                ASL     A              ; * 2
                TAX
CDEV2:          PLA
                CPX     #0             ; Z: a disk
                RTS

; PARDEV (1577): a device at the name's start, CX bytes at SI: A its number
; (0 none), CX and SI past its ":". A ":" first is Bad file name; one letter
; is a drive, OO-1 A: to P: (1-16, CP/M's; the 8086's A: to Y:); a longer
; name is a device of the table (DEVSRC: DEVTBL, p4/giotbl.s, in either
; case), its number negative; a name the table hasn't is Bad file name.
PARDEV:         LDY     #0             ; the ":"'s place
@scan:          CPY     RCL
                BEQ     NODVNM
                LDA     (PTR2),Y
                CMP     #':'
                BEQ     DEVNM
                INY
                BRA     @scan

NODVNM:         LDA     #0             ; no device
                RTS

DEVNM:          CPY     #0             ; the device's name: Y bytes
                BEQ     ERIFN2
; DEVSRC (1608): the name's Y bytes against each of DEVTBL's names (X its
; place; each name is followed by its number, which has bit 7 set, and a 0
; ends the table): every byte alike and then a number is the device.
                STY     DVLEN          ; DX: the name's length
                LDX     #0             ; DI: the table
DEVSRC:         LDY     #0             ; SI: the name's start
DEVLOP:         LDA     (PTR2),Y
                JSR     UPCASE
                STA     DVCH
                LDA     CS DEVTBL,X
                BMI     NMTCH2         ; the table's name is shorter
                CMP     DVCH
                BNE     NOMTCH
                INX
                INY
                CPY     DVLEN
                BNE     DEVLOP
FNDDEV:         LDA     CS DEVTBL,X    ; the device's number must follow
                BPL     NOMTCH
                PHA                    ; DEVRET: past "name:"
                SEC
                LDA     PTR2
                ADC     DVLEN          ; (C: the ":")
                STA     PTR2
                BCC     :+
                INC     PTR2+1
:               CLC
                LDA     RCL
                SBC     DVLEN          ; CX less the name and the ":"
                STA     RCL
                PLA
                RTS

NMTCH1:         INX
NOMTCH:         LDA     CS DEVTBL,X    ; to this entry's number
                BPL     NMTCH1
NMTCH2:         LDA     CS DEVTBL+1,X  ; the end of the table?
                BEQ     VOLNAM         ; OODOS 2.x: not a device, a volume
                INX                    ; the next entry
                BRA     DEVSRC

VOLNAM:         LDA     #1             ; a disk's: the name, its volume and
                RTS                    ; all, a path (NAMDSK)

ERIFN2:         JMP     DERIFN

UPCASE:         CMP     #'a'
                BCC     UPRET
                CMP     #'z' + 1
                BCS     UPRET
                AND     #$FF - ' '
UPRET:          RTS

; --- INIFDB, FDBPTR, FALLOC, FFREE (GIO86.ASM 1683) ---------------------------------------

; INIFDB: an FDB for file OPNNUM, of device A, if FILMOD is one of the modes
; in X (else Bad file mode); RDL its width, RDH its column. Its fields set,
; F_ORCT 1 (not at the end); PTRFIL and FDBP at it. OO-1: FALLOC's FDB is
; the table's for the number (GETNZB keeps it in range), and FILOPN
; counts it.
INIFDB:         PHA                    ; the device (kept round FALLOC, whose
                TXA                    ; collection uses T0)
                AND     FILMOD
                BEQ     ERBFM4
                JSR     FALLOC
                LDY     #F_NUM
                LDA     OPNNUM
                STA     (FDBP),Y
                LDY     #F_DEV
                PLA
                STA     (FDBP),Y
                LDY     #F_FLGS
                LDA     #0
                STA     (FDBP),Y
                LDY     #F_CODE
                LDA     #FC_ASC
                STA     (FDBP),Y
                LDY     #F_MODE
                LDA     FILMOD
                STA     (FDBP),Y
                LDY     #F_WID
                LDA     RDL
                STA     (FDBP),Y
                LDY     #F_POS
                LDA     RDH
                STA     (FDBP),Y
                LDY     #F_ORCT
                LDA     #1
                STA     (FDBP),Y
                INC     FILOPN
                LDA     FDBP           ; PTRFIL at it
                LDX     FDBP+1
                JMP     SETPTR

ERBFM4:         JMP     DERBFM

; SCDASC (1709), SCDBIN (1719): PTRFIL's file text, or binary (F_CODE).
SCDASC:         LDA     #FC_ASC
                BRA     SCDCOD

SCDBIN:         LDA     #FC_BIN
SCDCOD:         PHA
                LDA     PTRFIL
                STA     FDBP
                LDA     PTRFIL+1
                STA     FDBP+1
                PLA
                LDY     #F_CODE
                STA     (FDBP),Y
                RTS

; FACFPT: FDBPTR for file FAC. FDBPTR: file A's FDB in FDBP, Z clear if it
; is open; Z set if not (a number past the table's too). A is kept.
FACFPT:         JSR     CONINT
FDBPTR:         CMP     #NMFILE + 1
                BCS     @none
                PHA
                ASL     A
                TAX
                LDA     CS FDBTAB,X
                STA     FDBP
                LDA     CS FDBTAB+1,X
                STA     FDBP+1
                LDY     #F_MODE
                LDA     (FDBP),Y
                TAX
                PLA
                CPX     #0
                RTS
@none:          LDX     #0
                RTS

; FALLOC (GIO86.ASM 1765): OO-1, file OPNNUM's FDB of the table in FDBP
; (the 8086 makes room for the whole FDB below the strings); F0OPN (OO-1) is
; set while file 0 has its FDB, so FINPRT knows to close it. Then a random
; file's FIELD buffer, CX bytes (DSKOPN's length; 0 for any other file: no
; buffer), as the 8086 takes its FDB: room in the string space (FRETOP -
; STREND more than CX), after a collection if there isn't, else Out of
; memory; the string space moved down CX (XFRSTR, SI at FILTAB), and the
; buffer is the new FILTAB (OO-1: FILTAB is always MEMSIZ + 2, as start-up
; and CLEAR leave it, so it has no byte of its own). FALDL is the 8086's DL.
FALLOC:         LDA     OPNNUM
                BNE     :+
                DEC     A              ; file 0: F0OPN for FINPRT (OO-1)
                STA     F0OPN
                INC     A
:               ASL     A
                TAX
                LDA     CS FDBTAB,X
                STA     FDBP
                LDA     CS FDBTAB+1,X
                STA     FDBP+1
                LDA     RCL            ; a FIELD buffer?
                ORA     RCH
                BEQ     FALCX
                LDX     #RDL           ; PUSH BX, CX, DX: kept, as the 8086's
@sv:            LDA     0,X            ; FALLOC keeps AX-DX (INIFDB's width and
                PHA                    ; column, DX, and the length, CX)
                INX
                CPX     #RCH + 1
                BNE     @sv
                LDA     #1             ; DL: the first attempt
                STA     FALDL
FALC1:          SEC                    ; BX: FRETOP - STREND
                LDA     FRETOP
                SBC     STREND
                STA     RBL
                LDA     FRETOP+1
                SBC     STREND+1
                STA     RBH
                LDA     RCL            ; CX below it: room
                CMP     RBL
                LDA     RCH
                SBC     RBH
                BCC     FALCOK
                DEC     FALDL
                BEQ     FAPAS1         ; the first attempt: collect
                LDA     #ERROM
                JMP     ERROR

FAPAS1:         LDA     RCL            ; PUSH AX round the collection
                PHA
                LDA     RCH
                PHA
                JSR     GARBA2
                PLA
                STA     RCH
                PLA
                STA     RCL
                BRA     FALC1

FALCOK:         JSR     FILTAB         ; SI: FILTAB
                STA     RSI
                STX     RSI+1
                SEC                    ; DX: -CX, down
                LDA     #0
                SBC     RCL
                STA     RDL
                LDA     #0
                SBC     RCH
                STA     RDH
                JSR     XFRSTR
                LDA     OPNNUM         ; the buffer: FILTAB now
                ASL     A
                TAY
                JSR     FILTAB
                STA     FDDAT,Y
                TXA
                STA     FDDAT+1,Y
                LDX     #RCH           ; POP DX, CX, BX
@rs:            PLA
                STA     0,X
                DEX
                BPL     @rs            ; (RDL is 0)
.assert RDL = 0, error, "FALLOC's POP: RDL at 0"
                LDY     #FD_SIZ        ; OO-1: its size, which FFREE gives back
                LDA     RCL            ; (a device's file too: the 8086's FDB
                STA     (FDBP),Y       ; size is its chain's own)
                INY
                LDA     RCH
                STA     (FDBP),Y
FALCX:          RTS

; FILTAB (OO-1): A/X the 8086's FILTAB, the lowest FIELD buffer's address
; or, with none, the string space's top: MEMSIZ + 2 (VAL's zero between).
FILTAB:         CLC
                LDA     MEMSIZ
                ADC     #2
                PHA
                LDA     MEMSIZ+1
                ADC     #0
                TAX
                PLA
                RTS

; FFREE (GIO86.ASM 1814): FDBP's FDB freed (OO-1: marked free, F0OPN clear
; for file 0), and a random file's FIELD buffer given back: AX its size
; (FD_SIZ); each FIELD buffer below it moves up with the strings, so its
; address goes up by AX (FFNDL, STILOK: the 8086's chain's FDBs below it);
; then XFRSTR, SI the buffer, DX AX, which makes each string FIELDed into it
; null. FFIDX is its number's place in FDDAT. AX, BX, CX and DX (RDL-RCH)
; are kept, as the 8086's PUSHes keep them: STKERR's FINPRT, on an error's
; way (ERESET), keeps its return in CX and the error in DL, and XFRSTR uses
; both (an error in a random OPEN, its FDB FREFDB's, would return to CX's
; garbage: 2026-11-15).
FFREE:          LDX     #RCH           ; PUSH AX, BX, CX, DX
@s:             LDA     0,X
                PHA
                DEX
                BPL     @s
.assert RDL = 0 && RCH = 7, error, "FFREE: AX-DX at $00-$07"
                JSR     FFREEB
                LDX     #0             ; POP them
@r:             PLA
                STA     0,X
                INX
                CPX     #RCH + 1
                BNE     @r
                RTS

FFREEB:         LDY     #F_NUM
                LDA     (FDBP),Y
                ASL     A
                TAX
                LDA     FDDAT,X
                ORA     FDDAT+1,X
                BEQ     FFREE2         ; no FIELD buffer
                LDA     FDDAT,X        ; SI: the buffer
                STA     RSI
                LDA     FDDAT+1,X
                STA     RSI+1
                STZ     FDDAT,X
                STZ     FDDAT+1,X
                LDY     #FD_SIZ        ; AX (DX): its size
                LDA     (FDBP),Y
                STA     RDL
                INY
                LDA     (FDBP),Y
                STA     RDH
                LDX     #0
FFNDL:          LDA     FDDAT,X        ; each other buffer below it
                ORA     FDDAT+1,X
                BEQ     FFNXT
                LDA     FDDAT,X
                CMP     RSI
                LDA     FDDAT+1,X
                SBC     RSI+1
                BCS     FFNXT
                CLC                    ; STILOK: up by AX
                LDA     FDDAT,X
                ADC     RDL
                STA     FDDAT,X
                LDA     FDDAT+1,X
                ADC     RDH
                STA     FDDAT+1,X
FFNXT:          INX
                INX
                CPX     #2 * (NMFILE + 1)
                BNE     FFNDL
                JSR     XFRSTR         ; FFOUND
FFREE2:         LDY     #F_MODE
                LDA     #0
                STA     (FDBP),Y
                DEC     FILOPN
                LDY     #F_NUM         ; file 0: F0OPN clear
                LDA     (FDBP),Y
                BNE     :+
                STZ     F0OPN
:               RTS

; XFRSTR (GIO86.ASM 1858): the string space moved by DX bytes (negative:
; down), from FRETOP + 1 to SI - 1 (SI: FILTAB, to make room below it; a
; freed FIELD buffer's address, to close it up: what is below it moves up);
; then every string variable's and string array element's descriptor
; (UPDSTD): data that moved moves with it; data in the freed buffer (above
; the block's top, up to its top's new place) is a FIELDed string, made null.
; Then FRETOP and MEMSIZ by DX, and with MEMSIZ FILTAB (OO-1: MEMSIZ + 2).
; OO-1: PTRFIL (an FDB in P4's RAM) never moves. SAVFRE (CHAIN's) moves by
; DX too. RSI is the 8086's SI less one (the block's top), RDI its DI (that
; top's new place), RCX its count; PTR and PTR2 the move's places; BX the
; descriptor walk's, the 8086's.
XFRSTR:         DECW    RSI            ; SI: the block's top
                CLC                    ; DI: where it goes
                LDA     RSI
                ADC     RDL
                STA     RDI
                LDA     RSI+1
                ADC     RDH
                STA     RDI+1
                SEC                    ; CX: SI - FRETOP bytes
                LDA     RSI
                SBC     FRETOP
                STA     RCL
                LDA     RSI+1
                SBC     FRETOP+1
                STA     RCH
                ORA     RCL
                JEQ     XFRSTX         ; the string space empty
                LDA     RDH
                BPL     XFRSUP         ; up: from the top down
                SEC                    ; down: from the bottom up, SI - CX + 1
                LDA     RSI            ; to DI - CX + 1
                SBC     RCL
                STA     PTR
                LDA     RSI+1
                SBC     RCH
                STA     PTR+1
                INCW    PTR
                SEC
                LDA     RDI
                SBC     RCL
                STA     PTR2
                LDA     RDI+1
                SBC     RCH
                STA     PTR2+1
                INCW    PTR2
@dn:            LDA     (PTR)
                STA     (PTR2)
                INCW    PTR
                INCW    PTR2
                JSR     XFRCNT
                BNE     @dn
                BRA     XFRVAR

XFRSUP:         LDA     RSI
                STA     PTR
                LDA     RSI+1
                STA     PTR+1
                LDA     RDI
                STA     PTR2
                LDA     RDI+1
                STA     PTR2+1
@up:            LDA     (PTR)
                STA     (PTR2)
                DECW    PTR
                DECW    PTR2
                JSR     XFRCNT
                BNE     @up
XFRVAR:         LDA     VARTAB         ; the simple variables
                STA     RBL
                LDA     VARTAB+1
                STA     RBH
CSVAR:          LDA     RBL
                CMP     ARYTAB
                BNE     :+
                LDA     RBH
                CMP     ARYTAB+1
                BEQ     CAYVAR
:               JSR     SKPNAM         ; a string?
                BNE     CSKPVA
                JSR     UPDSTD
                BRA     CSVAR

CSKPVA:         CLC                    ; past its value, VALTYP bytes
                ADC     RBL
                STA     RBL
                BCC     CSVAR
                INC     RBH
                BRA     CSVAR

CAYVA2:         LDA     ARYEND         ; BX: the next array
                STA     RBL
                LDA     ARYEND+1
                STA     RBH
CAYVAR:         LDA     RBL            ; the arrays, to STREND
                CMP     STREND
                BNE     :+
                LDA     RBH
                CMP     STREND+1
                BEQ     XFRSTX
:               JSR     SKPNAM
                PHP                    ; a string array?
                CLC                    ; AX: past its length, the array's end
                LDA     (RBL)
                ADC     #2
                PHA
                LDY     #1
                LDA     (RBL),Y
                ADC     #0
                TAX
                PLA
                CLC
                ADC     RBL
                STA     ARYEND
                TXA
                ADC     RBH
                STA     ARYEND+1
                INCW    RBL
                INCW    RBL
                PLP
                BNE     CAYVA2         ; not strings
                LDA     (RBL)          ; past its dimensions, 2 bytes each, and their count
                ASL     A
                BCC     :+
                INC     RBH
:               SEC
                ADC     RBL
                STA     RBL
                BCC     CAYSTR
                INC     RBH
CAYSTR:         LDA     RBL            ; each element
                CMP     ARYEND
                BNE     :+
                LDA     RBH
                CMP     ARYEND+1
                BEQ     CAYVAR
:               JSR     UPDSTD
                BRA     CAYSTR

XFRSTX:         CLC                    ; FRETOP and MEMSIZ by DX (XFSTX1)
                LDA     FRETOP
                ADC     RDL
                STA     FRETOP
                LDA     FRETOP+1
                ADC     RDH
                STA     FRETOP+1
                CLC
                LDA     MEMSIZ
                ADC     RDL
                STA     MEMSIZ
                LDA     MEMSIZ+1
                ADC     RDH
                STA     MEMSIZ+1
                CLC                    ; and SAVFRE, CHAIN's (p4/fiveo.s)
                LDA     SAVFRE
                ADC     RDL
                STA     SAVFRE
                LDA     SAVFRE+1
                ADC     RDH
                STA     SAVFRE+1
                RTS

; (The project's own: CX one less, Z at 0.)
XFRCNT:         LDA     RCL
                BNE     :+
                DEC     RCH
:               DEC     RCL
                LDA     RCL
                ORA     RCH
                RTS

; UPDSTD (GIO86.ASM 1950): the descriptor at BX, BX past it. Its data (CX)
; at or below FRETOP: not moved; at or below SI: moved, its address by DX;
; at or below DI (in the freed buffer): null, and moved; above: not moved.
UPDSTD:         LDY     #1
                LDA     (RBL),Y
                STA     RCL
                INY
                LDA     (RBL),Y
                STA     RCH
                LDA     FRETOP         ; CX <= FRETOP: below the strings
                CMP     RCL
                LDA     FRETOP+1
                SBC     RCH
                BCS     UPDSTX
                LDA     RSI            ; CX <= SI: moved
                CMP     RCL
                LDA     RSI+1
                SBC     RCH
                BCS     UPDSTU
                LDA     RDI            ; CX > DI: not in the freed buffer
                CMP     RCL
                LDA     RDI+1
                SBC     RCH
                BCC     UPDSTX
                LDA     #0             ; a FIELDed string: null
                STA     (RBL)
UPDSTU:         LDY     #1
                CLC
                LDA     RCL
                ADC     RDL
                STA     (RBL),Y
                INY
                LDA     RCH
                ADC     RDH
                STA     (RBL),Y
UPDSTX:         CLC                    ; BX past it
                LDA     RBL
                ADC     #3
                STA     RBL
                BCC     :+
                INC     RBH
:               RTS

KYBGET:         PHY
                LDY     KYBQOUT
                CPY     KYBQIN
                SEC
                BEQ     @r
                LDA     KYBQ,Y
                PHA
                TYA
                INC     A
                AND     #KYBQLN - 1
                STA     KYBQOUT
                PLA
                CLC
@r:             PLY
                RTS

; --- GIOINI (GIO86.ASM 2053) --------------------------------------------------------------

; GIOINP: GIOINI's devices, at start-up (p2/gwinit.s, which does its other
; parts: NLONLY, PTRFIL; OO-1: no MS-DOS vectors, MSISET, nor STKLOW). DOALDV:
; each device's initialisation (DVINI, p4/giotbl.s), the last first, X its
; DVPTR place (the 8086's DI). FINPRT's PTRFIL is start-up's.
GIOINP:         LDX     #2 * NDEV
DOALLP:         PHX
                JSR     DOALL1
                PLX
                DEX
                DEX
                BNE     DOALLP
                RTS

DOALL1:         JMP     (.loword(DVINI - 2),X)

; --- The errors (GWMAIN.ASM 397, DERMAK) ----------------------------------------------------

DERBFN:         LDA     #ERRBFN
                BRA     DERGO

DERFNF:         LDA     #ERRFNF
                BRA     DERGO

DERBFM:         LDA     #ERRBFM
                BRA     DERGO

DERFNO:         LDA     #ERRFNO
                BRA     DERGO

DERFAO:         LDA     #ERRFAO
                BRA     DERGO

DERIOE:         LDA     #ERRIOE
                BRA     DERGO

DERDFL:         LDA     #ERRDFL
                BRA     DERGO

DERRPE:         LDA     #ERRRPE
                BRA     DERGO

DERIFN:         LDA     #ERRNMF
                BRA     DERGO

DERTMF:         LDA     #ERRTMF
                BRA     DERGO

DERFAE:         LDA     #ERRFAE
                BRA     DERGO

DERRAD:         LDA     #ERRRAD
                BRA     DERGO

DERFOV:         LDA     #ERRFOV
                BRA     DERGO

DERBRN:         LDA     #ERRBRN
                BRA     DERGO

DERDNA:         LDA     #ERRDNA
DERGO:          JMP     ERROR

; FINLPT (GIO86.ASM 2088): LPT1 to its left margin, then FINPRT (2124):
; output to the console. Before it, P4's part (FINPRP, p4/gio86.s), only
; when there is something for it to do: a file's run still in RUNBUF, an
; FDB an OPEN left half made (FREFDB), which it frees, or file 0 open
; (F0OPN, OO-1), which it closes unless a load is under way (NLONLY's bit
; 0: CLSFIL's). While one is, PTRFIL stays at file 0 (RET45). (The cursor
; is 7d's.) A, X, Y used.
FINLPT:         LDA     LPTPOS
                BEQ     FINPRT
                LDA     #$FF
                STA     PTRFIL
                STA     PTRFIL+1
                JSR     CRDO
FINPRT:         JSR     TXSYNC         ; 7d1: the screen's run out first
                LDA     RUNLEN
                ORA     FREFDB+1
                BNE     @far
                LDA     NLONLY         ; loading: nothing to close
                LSR     A
                BCS     @x
                LDA     F0OPN
                BEQ     @clr
@far:           JSR     FINPRP
                LDA     NLONLY         ; loading: PTRFIL kept
                LSR     A
                BCS     @x
@clr:           STZ     PTRFIL
                STZ     PTRFIL+1
@x:             RTS

.rodata

; FDBTAB: each file number's FDB, 0 to NMFILE.
FDBTAB:
.repeat NMFILE + 1, i
                .addr   FDB0 + i * FDBLEN
.endrepeat

; SCNHID (7f): the PC's scan codes 0-83 (the IBM manual's appendix E) as the
; USB keys' HID usages, 0 none or a predefined key's (KEY 15-20's, KEYD15).
SCNHID:
                .byte   $00, $29, $1E, $1F, $20, $21, $22, $23, $24, $25, $26, $27   ; 0-11
                .byte   $2D, $2E, $2A, $2B, $14, $1A, $08, $15, $17, $1C, $18, $0C   ; 12-23
                .byte   $12, $13, $2F, $30, $28, $E0, $04, $16, $07, $09, $0A, $0B   ; 24-35
                .byte   $0D, $0E, $0F, $33, $34, $35, $E1, $31, $1D, $1B, $06, $19   ; 36-47
                .byte   $05, $11, $10, $36, $37, $38, $E5, $55, $E2, $2C, $39, $00   ; 48-59
                .byte   $00, $00, $00, $00, $00, $00, $00, $00, $00, $53, $47, $4A   ; 60-71
                .byte   $00, $4B, $56, $00, $5D, $00, $57, $4D, $00, $4E, $49, $4C   ; 72-83
SCNHN           = * - SCNHID

.data

PRTWID:         .res    1              ; the 8086's CH: the width
PRTCMA:         .res    1              ; and CL: the last comma column

BHDR:           .res    6              ; BSAVE's and BLOAD's header: the segment, the offset, the length
; GWDATA.ASM's, and what the 8086 keeps on its stack
FILMOD:         .res    1              ; the mode an OPEN asks for
FILNAM:                                ; the name an OPEN gives: its drive, name and type
FILDEV:         .res    1              ; 0 the current drive, 1 A:
FILNM:          .res    FNAML
                .res    36 - 1 - FNAML ; the rest of an FCB: FILFCB's (KILL, NAME, FILES; F_PARSE fills 0-23)
RUNFLG:         .res    1              ; a load's: 0 not run, 1 run, $81 run with the files kept
LDRUN:          .res    1              ; OO-1: bit 7, a text load's end runs it (MAIN's NEWSTT)
OPNNUM:         .res    1              ; the number of the file being opened (the 8086's BX)
CLSNUM:         .res    1              ; CLSALP's number
GFCODE:         .res    1              ; FACDSP's function (the 8086's AH)
FLCNT:          .res    1              ; FLUSHR's count and place
FLIDX:          .res    1
FALDL:          .res    1              ; FALLOC's attempt (the 8086's DL)
ARYEND:         .res    2              ; XFRSTR's array's end (the 8086's AX)
PGTFLG:         .res    1              ; DPUTG's GET or PUT (GWDATA.ASM's PGTFLG; the 8086's CX)
DVLEN:          .res    1              ; DEVSRC's name length (the 8086's DX)
DVCH:           .res    1              ; and the name's byte, upper case
FILOPT:         .res    64             ; GWRAM.ASM's: a device's options (FOPTSZ), 0 ended
CRDL:           .res    1              ; CRIFEL's width (the 8086's DL)
CRDH:           .res    1              ; and column (DH), UPDPOS's
BXVEC:          .res    2              ; and the raw output routine (BX)
; FDDAT: each file number's FIELD buffer in the TPA (the 8086's FD_DAT), 0
; for none (not random, or not open).
FDDAT:          .res    2 * (NMFILE + 1)
; The FDBs (V1, route (c)): the table's, each FDBLEN bytes, its record's
; buffer at DATOFS, where the BDOS reads and writes it.
FDB0:           .res    (NMFILE + 1) * FDBLEN

LDFLG:          .res    1              ; LDBIN's RUNFLG, kept over RUNC
BTYPE:          .res    1              ; BPARMS: bit 7, the name had a type
BTXP:           .res    2              ; BSAVE's and BLOAD's text pointer, kept
BHD8:           .res    6              ; their header: the segment, the offset, the length
BOF8:           .res    2              ; BLOAD's offset given (CX)
DSBSV:          .res    1              ; 7e3: bit 7 a BSAVE (BRUN serves both)

PCNT:           .res    1              ; GTPRMS's list
PFLG:           .res    PMAX
PVAL:           .res    PMAX
PTERM:          .res    1              ; SCNINT's terminator
SNEND:          .res    1              ; and whether the statement ended
PTRAIL:         .res    1              ; (7g) GTPRMS: nonzero if the list ended in a comma
LCY:            .res    1              ; LOCATE's line, WIDTH's rows
LCYN:           .res    1              ;   bit 7: not given
LCX:            .res    1              ; LOCATE's column, WIDTH's columns, KEY's length
LCXN:           .res    1              ;   bit 7: not given
LOCP:           .res    3              ; LOCATE's cursor, start, stop
LOCG:           .res    3              ;   each: 1 not given
.assert RBL + PMAX <= PTR, error, "GTPRMS's values in the pseudo-registers"
