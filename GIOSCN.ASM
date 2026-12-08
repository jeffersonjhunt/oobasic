; GIOSCN.ASM @@HEADER@@ pieces: p4/gioscn.s, res/oem.s(partly)

.include "OOBASIC.INC"

.export F_SPOS, SCNDSP, SCNGCW, SCNGPS, SCNGWD, SCNINI, SCNSCW, SCNSOT, SCNSWD
.import DERBFM, DEVBIN, DEVBOT, INIFDB, LINLEN, LSTCHR, NOTSPK, OUTDO, SCRMOD, SNGFLT, TXSYNC

.code

;@@ p4/gioscn.s
; GIOSCN.ASM's SCRN: device, translated, in block P4 (hw/oodos.md, "The plan,
; phase 7": 7c, the devices as files): a file OPENed on "SCRN:" for output,
; to the console through BASIC's own output, its column and width kept.
;
;   SCNDSP          its functions, by GIO86U's G_* (TBLDSP's table)
;   SCNINI          its start (GIOINI's): the width the console's (WDTFLG)
;   SCNOPN          OPEN: output only, the width WDTFLG, the console's column
;   SCNSOT SCNOL1   a byte out: a CR as CR LF, an LF straight after a CR
;   SCNOL2          dropped (LSTCHR), a CR LF first at the file's width
;   SCNGPS SCNGWD   the column (0 relative, within the line), the width
;
; OO-1, until the screen (7d): SCNOUT, the screen editor's output, is the
; console's (OUTDO with PTRFIL 0, as CALTTY does), whose column is TTYPOS
; (the 8086's CSRX is TTYPOS + 1) and which wraps at the line's end itself,
; so SCNOL2 has no cursor to move back there; the two-byte characters
; (TWOBYT, the editor's F_EDIT) never reach a file. In screen mode (7d1)
; OUTDO with PTRFIL 0 is GW-BASIC's own screen. SCNSWD, WIDTH "SCRN:"'s, is
; the screen's WIDTH (7d2). The keyboard's file (p4/giokyb.s)
; writes and asks its column here, as the 8086's KYBDSP does.
;@@

; SCNINI (GIOSCN.ASM 76): SCRN:'s width, the console's line.
SCNINI:         LDA     LINLEN
                STA     WDTFLG
; SCNCLS (93), SCNSCW, SCNGCW: nothing to do.
SCNCLS:
SCNSCW:
SCNGCW:         RTS

; SCNSWD (99): WIDTH's, DL the width: SCRN:'s for the next OPEN, and C
; clear for the home block's WIDTH to set the screen's (P6's SWIDP, the
; 8086's SWIDTH call here: P4 has no room for the far call).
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

; SCNSOT (174): A out to FDBP's file (OO-1: no two-byte character: 7d's),
; through SCNOL1. A kept.
SCNSOT:         PHA
                JSR     SCNOL1
                PLA
                RTS

; SCNOL1 (217): a CR goes as CR LF; an LF straight after a CR is dropped.
; OO-1: LSTCHR is resident (res/oem.s), where the console's OUTDO puts each
; byte it sends, as the 8086's console output passes SCNOL1 (W10); so
; SCNOL1 puts its own byte there once SCNOUT (OUTDO) has sent it.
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

; SCNOL2 (242): A out (SI is always a file's here): not a CR, and the next
; column (CSRX, 1 relative) past the file's width: a CR LF first, unless the
; width is the line's (the console wraps there). OO-1: past the line's end
; the console has wrapped already (no CSRX to move back).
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

; SCNOUT (OO-1: the screen editor's, 7d's): A to the console, by OUTDO with
; PTRFIL 0, as CALTTY sends it; PTRFIL and A kept.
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

; --- POS (GIOSCN.ASM 270) -----------------------------------------------------------------

; F_SPOS: POS(x), the screen's: CSRX (TTYPOS + 1, which OUTDO keeps and P6
; sets), 1 past the line's end. In console mode Illegal function call, as
; before (NOTSPK).
F_SPOS:         BIT     SCRMOD
                BMI     :+
                JMP     NOTSPK
:               JSR     TXSYNC         ; P6's cursor, TXBUF run first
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
