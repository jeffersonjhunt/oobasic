; Partly derived from Microsoft GW-BASIC (1983).
; Copyright (c) Microsoft Corporation. MIT licence, see LICENSE.
;
; GIOSCN.ASM: SCRN: as a file. Microsoft's GIOSCN.ASM, translated from the 8086 to the 65816, but for what is
; this project's own: F_SPOS and the changes marked OO-2.

.include "OOBASIC.INC"

.export F_SPOS, SCNDSP, SCNGCW, SCNGPS, SCNGWD, SCNINI, SCNSCW, SCNSOT, SCNSWD
.import DERBFM, DEVBIN, DEVBOT, INIFDB, LINLEN, LSTCHR, NOTSPK, OUTDO, SCRMOD, SNGFLT, TXSYNC

.code

;   SCNDSP          its functions, by GIO86U's G_* (TBLDSP's table)
;   SCNINI          its start (GIOINI's): the width the console's (WDTFLG)
;   SCNOPN          OPEN: output only, the width WDTFLG, the console's column
;   SCNSOT SCNOL1   a byte out: a CR as CR LF, an LF straight after a CR
;   SCNOL2          dropped (LSTCHR), a CR LF first at the file's width
;   SCNGPS SCNGWD   the column (0 relative, within the line), the width
;
; OO-2, until the screen: SCNOUT, the screen editor's output, is the console's (OUTDO with PTRFIL 0, as CALTTY
; does), whose column is TTYPOS (the 8086's CSRX is TTYPOS + 1) and which wraps at the line's end itself, so
; SCNOL2 has no cursor to move back there; the two-byte characters (TWOBYT, the editor's F_EDIT) never reach a
; file. In screen mode OUTDO with PTRFIL 0 is GW-BASIC's own screen. SCNSWD, WIDTH "SCRN:"'s, is the screen's
; WIDTH. The keyboard's file (GIOKYB.ASM) writes and asks its column here, as the 8086's KYBDSP does.

; SCNINI (GIOSCN.ASM 76): SCRN:'s width, the console's line.
SCNINI:         LDA     LINLEN
                STA     WDTFLG
; SCNCLS (93), SCNSCW, SCNGCW: nothing to do.
SCNCLS:
SCNSCW:
SCNGCW:         RTS

; SCNSWD (99): WIDTH's, DL the width: SCRN:'s for the next OPEN, and C clear for WIDTH to set the screen's
; (SWIDP, the 8086's SWIDTH call here).
SCNSWD:         LDA     RDL
                STA     WDTFLG
                CLC
                RTS

; SCNOPN (138): A the device id: output only, the width WDTFLG, the column
; the console's (SCNGPS).
SCNOPN:         PHA
                JSR     SCNGPS         ; DH: the column
                STA     RDH
                LDA     WDTFLG         ; DL: the width
                STA     RDL
                PLA
                LDX     #MD_SQO
                JMP     INIFDB

; SCNSOT (174): A out to FDBP's file (OO-2: no two-byte character), through SCNOL1. A kept.
SCNSOT:         PHA
                JSR     SCNOL1
                PLA
                RTS

; SCNOL1 (217): a CR goes as CR LF; an LF straight after a CR is dropped. OO-2: LSTCHR is (GIOKYB.ASM), where
; the console's OUTDO puts each byte it sends, as the 8086's console output passes SCNOL1 (W10); so SCNOL1 puts
; its own byte there once SCNOUT (OUTDO) has sent it.
SCNOL1:         LDX     LSTCHR         ; the last
                CPX     #13
                BNE     NTCRLF
                CMP     #10
                BEQ     SCNOLX         ; an LF after a CR: eaten
NTCRLF:         PHA
                JSR     SCNOL2
                PLA
                CMP     #13
                BNE     SCNOLX
                LDA     #10            ; a CR: an LF after it
                JSR     SCNOL2
                LDA     #13
SCNOLX:         STA     LSTCHR
RET22:          RTS

; SCNOL2 (242): A out (SI is always a file's here): not a CR, and the next column (CSRX, 1 relative) past the
; file's width: a CR LF first, unless the width is the line's (the console wraps there). OO-2: past the line's
; end the console has wrapped already (no CSRX to move back).
SCNOL2:         CMP     #13
                BEQ     SCNSO8         ; a CR: no wrap
                PHA
                LDA     TTYPOS         ; CSRX
                INC     A
                LDY     #F_WID
                CMP     (FDBP),Y
                BEQ     SCNSO7
                BCS     SCNSCR         ; past the width: a new line
SCNSO7:         PLA
SCNSO8:         JMP     SCNOUT

SCNSCR:         CMP     LINLEN
                BEQ     SCNSO7         ; the width the line's: its wrap
                LDA     #13
                JSR     SCNOUT
                LDA     #10
                JSR     SCNOUT
                BRA     SCNSO7

; SCNOUT (OO-2: the screen editor's): A to the console, by OUTDO with PTRFIL 0, as CALTTY sends it; PTRFIL and A
; kept.
SCNOUT:         PHA
                LDX     PTRFIL
                PHX
                LDX     PTRFIL+1
                PHX
                STZ     PTRFIL
                STZ     PTRFIL+1
                JSR     OUTDO
                PLX
                STX     PTRFIL+1
                PLX
                STX     PTRFIL
                PLA
                RTS

; --- POS (GIOSCN.ASM 270) -----------------------------------------------------------------

; F_SPOS: POS(x), the screen's: CSRX (TTYPOS + 1, which OUTDO keeps and the screen sets), 1 past the line's end.
; In console mode Illegal function call, as before (NOTSPK).
F_SPOS:         BIT     SCRMOD
                BMI     :+
                JMP     NOTSPK
:               JSR     TXSYNC         ; The screen's cursor, TXBUF run first
                LDA     TTYPOS
                INC     A
                CMP     LINLEN
                BCC     :+
                BEQ     :+
                LDA     #1
:               JMP     SNGFLT

; SCNGPS (330): A the column, 0 relative, within the line: CSRX, at most
; LINLEN, less 1.
SCNGPS:         LDA     TTYPOS         ; CSRX
                INC     A
                CMP     LINLEN
                BCC     SCNGP1
                LDA     LINLEN
SCNGP1:         DEC     A
                RTS

; SCNGWD (348): A the width, the file's (F_WID: SI is always a file's here).
SCNGWD:         LDY     #F_WID
                LDA     (FDBP),Y
                RTS

.rodata

; SCNDSP: the screen's functions, by G_*.
SCNDSP:         .addr   DERBFM         ; G_EOF
                .addr   DERBFM         ; G_LOC
                .addr   DERBFM         ; G_LOF
                .addr   SCNCLS         ; G_CLS
                .addr   SCNSWD         ; G_SWD
                .addr   DERBFM         ; G_RND
                .addr   SCNOPN         ; G_OPN
                .addr   DERBFM         ; G_SIN
                .addr   SCNSOT         ; G_SOT
                .addr   SCNGPS         ; G_GPS
                .addr   SCNGWD         ; G_GWD
                .addr   SCNSCW         ; G_SCW
                .addr   SCNGCW         ; G_GCW
                .addr   DEVBIN         ; G_BIN
                .addr   DEVBOT         ; G_BOT

.data

WDTFLG:         .res    1              ; GWDATA.ASM's: SCRN:'s width
