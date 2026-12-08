; GIOLPT.ASM @@HEADER@@ pieces: p4/giolpt.s, res/oem.s(partly)

.include "OOBASIC.INC"

.export LPOS, LPOUT1, LPTDSP, LPTINI
.import BXVEC, CONINT, CRDH, CRDL, CRIFEL, DERBFM, DERDNA, DERIFN, DEVBIN, DEVBOT, FCERR, FILOPT, INIFDB
.import LINLEN, LPCRF, SCDBIN, SNGFLT, UPDPOS

.code

;@@ p4/giolpt.s
; GIOLPT.ASM's line printer device, translated, in block P4 (hw/oodos.md,
; "The plan, phase 7": 7c, the devices as files): a file OPENed on "LPT1:".
;
;   LPTDSP          its functions, by GIO86U's G_* (TBLDSP's table)
;   LPTINI          its start (GIOINI's): width 80, column 0, no CR sent
;   LPTOPN          OPEN: output or random only, its options none or BIN
;   LPTSOT LPOUT1   a byte out: CRIFEL's CR LF at the width, then LPOUT1's
;   LPROUT          LF after a CR, an LF straight after a CR dropped; LPROUT
;                   the byte itself, to LST: by function 5 (SNDLPT, the OEM's)
;   LPTGPS LPTGWD   the column, the width; LPTSWD sets it (WIDTH's, 7d)
;   LPTSWD
;   LPOS           LPOS(n), from its resident stub (res/far4.s LPOS)
;
; OO-1: LPRINT and LLIST's pseudo FDB (PTRFIL $FFFF) is the OEM's OUTDO's
; (res/oem.s, 7a's), which drives LPT1 by the same rules; a file comes here.
; Both share LPT1's device control block, as the 8086's LP1DCB is shared:
; its width is the resident LINLEN+1, its column LPTPOS, its CR flag LPCRF
; (bit 7, the 8086's _LPCRF bit). LPT2 and LPT3 have no driver (DVPTR's 0:
; Device unavailable), so GLPDCB's DCB is always LPT1's. SNDLPT has no error
; to give (function 5 returns none), so LPROUT's LPERR is never reached.
;@@

; LPTINI (GIOLPT.ASM 59): at start-up: width 80, column 0, the flags clear.
LPTINI:         LDA     #80
                STA     LINLEN+1
                STZ     LPTPOS
                STZ     LPCRF
; LPTCLS (73), LPTTRM (52), LPTSCW, LPTGCW: nothing to do.
LPTCLS:
LPTSCW:
LPTGCW:         RTS

; LPTSWD (81): the width, DL.
LPTSWD:         LDA     RDL
                STA     LINLEN+1
                RTS

; LPTOPN (112): A the device id, OPNNUM the file, FILMOD its mode (output or
; random, else Bad file mode: INIFDB), FILOPT its options: none, or BIN (in
; either case; anything else is Bad file name). The FDB's width and column
; are the DCB's (DL, DH); BIN makes the file binary (SCDBIN): its bytes go
; to the printer as they are (LPTSOT's LPROUT).
LPTOPN:         JMP     DERDNA         ; (GW5, the owner's answer 9: no printer under OODOS 2.x, Device unavailable)
                LDA     FILOPT         ; SI: the options
                AND     #$DF           ; upper case (bit 5 off)
                STA     LPOPT          ; 0: no option (the 8086's PUSHF)
                BEQ     NOOPT          ; no option
                CMP     #'B'
                BNE     IFNERR
                LDA     FILOPT+1
                AND     #$DF
                CMP     #'I'
                BNE     IFNERR
                LDA     FILOPT+2
                AND     #$DF
                CMP     #'N'
                BNE     IFNERR
                LDA     FILOPT+3       ; the options' end
                BNE     IFNERR
NOOPT:          LDA     LPTPOS         ; DH: the column
                STA     RDH
                LDA     LINLEN+1       ; DL: the width
                STA     RDL
                PLA                    ; A: the device id
                LDX     #MD_SQO | MD_RND ; output or random
                JSR     INIFDB
                LDA     LPOPT          ; BIN?
                BEQ     NOBIN
                JMP     SCDBIN

NOBIN:          RTS

IFNERR:         JMP     DERIFN         ; Bad file name

; LPTSOT (159): A out to FDBP's file. Binary: as it is (LPROUT). Else
; CRIFEL with the FDB's width (DL) and the DCB's column (DH): a printable
; byte at the width after a CR LF, each through LPOUT1, and the column
; back in the DCB. (The pseudo FDB's path, with the device's width, is
; res/oem.s's.) A, X and Y used.
LPTSOT:         PHA
                LDY     #F_CODE
                LDA     (FDBP),Y
                CMP     #FC_BIN
                BNE     NOTBIN
                PLA
                JMP     LPROUT         ; binary: raw

NOTBIN:         LDY     #F_WID         ; DL: the file's width
                LDA     (FDBP),Y
                STA     CRDL
                LDA     LPTPOS         ; DH: the column
                STA     CRDH
                LDA     #<LPOUT1X      ; BX: the raw output, LPOUT1
                STA     BXVEC
                LDA     #>LPOUT1X
                STA     BXVEC+1
                PLA
                JSR     CRIFEL
                LDA     CRDH           ; the new column
                STA     LPTPOS
                RTS

; LPOUT1 (205): A out, the column (DH) moved first (UPDPOS). An LF straight
; after a CR is dropped; after a CR, an LF, unless the file is random and
; its width 255 (IBM's). A kept.
LPOUT1X:        JSR     UPDPOS
                PHA
                CMP     #10
                BNE     LPOUT2
                BIT     LPCRF          ; the last out a CR: eaten
                BMI     LPOUT3
LPOUT2:         JSR     LPROUT
LPOUT3:         PLA
                STZ     LPCRF
                CMP     #13
                BNE     LPOUTX
                LDX     #$80           ; the last out a CR
                STX     LPCRF
                LDY     #F_WID         ; (SI is never the pseudo FDB here)
                LDA     (FDBP),Y
                CMP     #255
                BNE     OUTLF
                LDY     #F_MODE
                LDA     (FDBP),Y
                CMP     #MD_RND
                BEQ     LPOUTC         ; no LF after the CR
OUTLF:          LDA     #10
                JSR     LPROUT
LPOUTC:         LDA     #13
LPOUTX:         RTS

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

; LPOUT1 (GIOLPT.ASM): A to LST:, LPTPOS moved as UPDPOS (GIO86.ASM) moves
; it: a printable character on one, a CR to 0, a BS back one, nothing else
; (a TAB, an LF). An LF straight after a CR (LPCRF) is dropped; a CR is
; followed by an LF (LPRINT's and LLIST's pseudo file: always). A, X and Y
; used.
LPOUT1:         CMP     #' '
                BCC     @ctl
                INC     LPTPOS
                BRA     @send
@ctl:           CMP     #13
                BNE     @bs
                STZ     LPTPOS
                BRA     @send
@bs:            CMP     #8
                BNE     @lf
                LDY     LPTPOS
                BEQ     @send
                DEC     LPTPOS
                BRA     @send
@lf:            CMP     #10
                BNE     @send
                BIT     LPCRF          ; after a CR: eaten
                BMI     @was
@send:          PHA
                LDY     #L_WRITE
                JSR     BDOS
                PLA
@was:           STZ     LPCRF
                CMP     #13
                BNE     @x
                LDA     #$80           ; a CR: an LF after it
                STA     LPCRF
                LDA     #10
                LDY     #L_WRITE
                JSR     BDOS
@x:             RTS

; LPROUT (248): A to the printer: SNDLPT, OO-1 LST: by function 5, which has
; no error to give. A kept.
LPROUT:         PHA
                LDY     #L_WRITE
                JSR     BDOS
                PLA
                RTS

; LPOS: LPOS(n) (272), n the FAC: the printer's column plus 1. OO-1 (the
; IBM manual's p. 178: 0 or 1 LPT1:, 2 LPT2:, 3 LPT3:; the source reads the
; DCB at (n - 1) / 2): 0 and 1 LPT1's; 2 and 3, which have no driver here,
; 1 (column 0); past 3 Illegal function call (a default, for the owner's
; veto).
LPOS:          JSR     CONINT         ; A: n, 0-255
                CMP     #4
                BCC     :+
                JMP     FCERR
:               CMP     #2
                LDA     #0             ; LPT2:, LPT3:
                BCS     @r
                LDA     LPTPOS         ; LP1DCB+_LPPOS: LPT1's column
@r:             INC     A              ; 1 relative
                JMP     SNGFLT

; LPTGPS (291): A the column. LPTGWD (300): A the width.
LPTGPS:         LDA     LPTPOS
                RTS

LPTGWD:         LDA     LINLEN+1
                RTS

.rodata

; LPTDSP: the line printer's functions, by G_*.
LPTDSP:         .addr   DERBFM         ; G_EOF
                .addr   DERBFM         ; G_LOC
                .addr   DERBFM         ; G_LOF
                .addr   LPTCLS         ; G_CLS
                .addr   LPTSWD         ; G_SWD
                .addr   DERBFM         ; G_RND
                .addr   LPTOPN         ; G_OPN
                .addr   DERBFM         ; G_SIN
                .addr   LPTSOT         ; G_SOT
                .addr   LPTGPS         ; G_GPS
                .addr   LPTGWD         ; G_GWD
                .addr   LPTSCW         ; G_SCW
                .addr   LPTGCW         ; G_GCW
                .addr   DEVBIN         ; G_BIN
                .addr   DEVBOT         ; G_BOT

.data

LPOPT:          .res    1              ; LPTOPN's: an option given (BIN), the 8086's flags
