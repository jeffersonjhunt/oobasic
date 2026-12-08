; ADVGRP.ASM @@HEADER@@ pieces: p3/advgrp.s, p3/draw.s, p5/advgrp.s

.include "OOBASIC.INC"

.export CIRCA, CIRCC, CIRCP, DRAWP, DRWANG, DRWOP, DRWSCL, DRWTA, GPUTA, GPUTG, PAINTP
.import ATRBYT, A_CHRGTR, A_CIRCA, A_CONINT, A_FCERR, A_FREFAC, A_FRESTR, A_FRMEVL, A_GARBA2, A_GETBYT
.import A_GPUTA, A_OMERR, A_POLKEY, B_CIRCC, B_DRWOP, CBANK, CHRGT2, CHRGTR, COS, CPAT, DECFET, DOGRPH, DOWNC
.import FADDS, FCERR, FCOMP, FDIVS, FETCHZ, FMULS, FRCINT, FRCSNG, FRMEVL, GETBYT, GETFBC, GETIN2, GFLG
.import GMODEV, GPCPAT, GRPACX, GRPACY, GTASPC, GXPOS, GX_W1BACK, GYPOS, LEFTC, MACLNG, MAKINT, MAPXYC, MCLOUT
.import MCLXEQ, MOVFR, NEGD, NEWBNK, NREAD, NWRITE, PCSX, PGINIT, PIXSIZ, PNTINI, PNX, PNY, POPR, PSTOR
.import PTRGET, PUSHF, SCALXY, SCAN1, SCAND, SCANL, SCANR, SETATR, SETC, SIN, SNERR, SUBFLG, SYNCHB, SYNCHR
.import TBG, TBGF, TDOWNC, TILEF, TLEN, TMERR, TROWS, TSET, TUPC, TXBUF, UMULT, VALSC3, VALSCN, VSOFF, WINRAD
.import XCHGX, XCHGY, XDELT, YDELT

; Zero page: the loop's, and CIRCA's results from CZ, in the order
; CIRCA leaves them from DX on.
CRCX            = RSI                  ; the loop's X (twice the radius at first)
CRCY            = RDI                  ;   its Y
CRCSUM          = RBP                  ;   and SUM
CPC             = PTR                  ; CPLOT: this point's count
CZ              = DBUFF
ZSTCNT          = CZ                   ; the start's point count
ZENCNT          = CZ + 2               ; the end's
ZLINEF          = CZ + 4               ; bit 0: a line from the start; bit 7 from the end
ZPLOTF          = CZ + 5               ; 0: plot between start and end; $FF outside
ZNPNTS          = CZ + 6               ; the points an octant
ASPECT          = CZ + 8               ; the aspect, a fraction of 256
CZOUT           = 10                   ;   (CIRCA's to here)
ZSCLXY          = CZ + 10              ; 1: x scaled, not y
CPCNT           = CZ + 11              ; CPLOT8's point count
CPCNT8          = CZ + 13              ;   the octants' counts so far
CXOFF           = CZ + 15              ;   the offsets swapped between points
CYOFF           = CZ + 17
CHL             = CZ + 19              ; CPLOT: HL and DE (the 8086's stack)
CDE             = CZ + 21
CPLN            = CZ + 23              ;   the points left of four
.assert CPLN < FOEXP + 1, error, "CIRCLE's zero page past the floating point's scratch"

.macro  NEGW    zp
                SEC
                LDA     #0
                SBC     zp
                STA     zp
                LDA     #0
                SBC     zp + 1
                STA     zp + 1
.endmacro

.code

;@@ p3/advgrp.s
; ADVGRP.ASM's CIRCLE, its parsing, translated, in block P3 (hw/oodos.md,
; "The plan, phase 7": 7e2, U2; the owner's answer 1 and option 1 of
; 2026-11-19: a statement's parsing in P3, its drawing in P5):
;
;   CIRCA     from P5's CIRCP (p5/advgrp.s), by one far call a CIRCLE,
;             TXTPTR past the centre (P5's SCAN1, the source's, has made it
;             the graphics cursor): the rest of CIRCLE [STEP](x,y),r[,[c][,
;             [start][,[end][,aspect]]]], the radius (GETIN2), the colour
;             (ATRSCN's parse; 7e4: under a WINDOW scaled, P1's WINRAD), the
;             start and end (CGTCNT, CMPONE) and the
;             aspect, with CNPNTS (the radius x SQR(2)/2), all the floating
;             point of the statement
;
; In: RAL the mode's foreground (the default colour), RAH PIXSIZ (0 in
; SCREEN 0: Illegal function call after the colour, as ATRSCN's ATRFI2),
; RBL/RBH and RSI GTASPC's pair (the aspect x 256 and its inverse). Out, for
; P5 (P3 can't reach P5's RAM): RDL/RDH CSTCNT, RBL/RBH CENCNT, RAL CLINEF,
; RAH CPLOTF, RCL/RCH CNPNTS, RSI ASPECT, RDI the radius, T1 CSCLXY.
; Every error is raised here, before P5 draws anything. The attribute is
; P5's: the colour goes to it by a far call to P5's CIRCC as soon as it is
; parsed (ATRSCN's place: review round 1, F1). So an error anywhere after
; the centre leaves the cursor at the centre (the owner's U2b ruling, and
; its revision after F1) and one in the angles or the aspect the attribute
; the colour, as the source's do.
;
; And GPUTA (7e3): from P5's GPUTG, by one far call, GET's and PUT's array
; (GTARRY), GET's size check and header, PUT's action word (GFUNTB), header
; and far corner (below).
;@@

; --- CIRCLE (ADVGRP.ASM 460) ------------------------------------------------------------------

CIRCA:          LDA     RAL
                STA     CFG
                LDA     RAH
                STA     CPIX
                MOVW    CASP, RBL
                MOVW    CINV, RSI
                JSR     SYNCHR         ; (the centre P5's: its SCAN1)
                .byte   ','
                BIT     GFLG           ; 7e4: under a WINDOW the radius a single,
                BPL     @g             ; scaled by its x scale (P1's WINRAD: the
                JSR     FRMEVL         ; IBM manual's p. 373)
                JSR     FRCSNG
                JSR     WINRAD
                MOVW    RDL, RBL       ; (T5)
                BRA     @r
@g:             JSR     GETIN2         ; the radius
@r:             MOVW    CRAD, RDL
                MOVW    RBL, RDL       ; MKINTC
                JSR     MAKINT
                JSR     FRCSNG
                LDA     #$80           ; SQR(2)/2 (MOVRI 200O,65O,4O,363O)
                STA     RBH
                LDA     #$35
                STA     RBL
                LDA     #$04
                STA     RDH
                LDA     #$F3
                STA     RDL
                JSR     FMULS
                JSR     FRCINT
                MOVW    CNPNTS, RBL    ; the points an octant
                STZ     CLINEF         ; no lines to the centre
                STZ     CSCLXY         ; scaling y
                JSR     CATRS          ; the colour
                LDA     #1             ; CLINEF's bit 0: a line from the start
                STA     CGF
                STZ     RDL            ; the start's default: 0
                STZ     RDH
                JSR     CGTCNT
                PSHW    RDL
                LDA     #128           ; bit 7: a line from the end
                STA     CGF
                LDA     #$FF           ; the end's default: "infinity"
                STA     RDL
                STA     RDH
                JSR     CGTCNT
                MOVW    RBL, RDL       ; BX the end
                PULW    RDL            ; DX the start
                LDA     RBL            ; end >= start: plot between them
                CMP     RDL
                LDA     RBH
                SBC     RDH
                LDA     #0
                BCS     CSTPLT
                LDX     RBL            ; else above and below, start and
                LDY     RDL            ; end swapped (start < end)
                STX     RDL
                STY     RBL
                LDX     RBH
                LDY     RDH
                STX     RDH
                STY     RBH
                LDA     CLINEF         ; the centre lines' flags swapped
                ASL     A              ; (ROL AL twice, OR, ROR: 8-bit
                ADC     #0             ; rotates)
                ASL     A
                ADC     #0
                ORA     CLINEF
                LSR     A
                BCC     :+
                ORA     #$80
:               STA     CLINEF
                LDA     #$FF
CSTPLT:         STA     CPLOTF         ; the plot polarity
                MOVW    CSTCNT, RDL
                MOVW    CENCNT, RBL
                DECW    TXTPTR         ; an aspect?
                JSR     CHRGTR
                BNE     CIRC1
                MOVW    RBL, CASP      ; GTASPC's: past 1 (BH not 0) its inverse,
                LDA     CASP + 1       ; scaling x
                BEQ     CIRC2
                LDA     #1
                STA     CSCLXY
                MOVW    RBL, CINV
                BRA     CIRC2

CIRC1:          JSR     SYNCHR
                .byte   ','
                JSR     FRMEVL
                JSR     FRCSNG
                JSR     CMPONE         ; over 1?
                BNE     CIRC11         ; no: scaling y
                INC     A
                STA     CSCLXY         ; scaling x, by 1/the aspect
                JSR     CONE
                JSR     FDIVS
CIRC11:         CLC                    ; x 256: 8 on the exponent
                LDA     FACEXP
                ADC     #8
                STA     FACEXP
                JSR     FRCINT
CIRC2:          ; (BX the aspect, a fraction of 256)
                MOVW    RSI, RBL       ; out, for P5
                MOVW    RDL, CSTCNT
                MOVW    RBL, CENCNT
                LDA     CLINEF
                STA     RAL
                LDA     CPLOTF
                STA     RAH
                MOVW    RCL, CNPNTS
                MOVW    RDI, CRAD
                LDA     CSCLXY
                STA     T1
                RTS

; CATRS: ATRSCN's parse (GENGRP.ASM 226), the colour to CATR: the
; foreground if the statement ends or it is null, else GETBYT's; then
; PIXSIZ's test (ATRFI2). P5's SETATR takes it after (every attribute is
; legal: SETATR is the OEM's, its carry always clear).
CATRS:          LDA     CFG
                STA     RDL
                DECW    TXTPTR
                JSR     CHRGTR
                BEQ     @fin
                JSR     SYNCHR
                .byte   ','
                CMP     #','
                BEQ     @fin           ; another comma: null, the default
                JSR     GETBYT
@fin:           LDA     RDL
                STA     CATR
                JSL     B_CIRCC          ; to P5's CIRCC: the colour the attribute
                                       ; (SETATR, ATRBYT) as soon as it is parsed,
                                       ; the source's ATRSCN (review round 1, F1)
                LDA     CPIX
                BNE     :+
                JMP     FCERR          ; no graphics (SCREEN 0)
:               JMP     CHRGT2

; CGTCNT (ADVGRP.ASM 782): an angle, DX its point count (the default DX if
; there is none): a negative one made positive with CGF's bit set in
; CLINEF (a line to the centre); over 2 x PI Illegal function call; the
; count angle / (2 x PI) x CNPNTS x 8, rounded (FRCINT).
CGTCNT:         DECW    TXTPTR
                JSR     CHRGTR
                BEQ     CGTRET             ; nothing: the default
                JSR     SYNCHR
                .byte   ','
                CMP     #','
                BEQ     CGTRET             ; no argument: the default
                LDA     CGF
                PHA
                JSR     FRMEVL
                JSR     FRCSNG
                PLA
                STA     CGF
                LDA     FACEXP         ; negative?
                BEQ     CGTC2
                LDA     FACM1
                BPL     CGTC2
                AND     #$7F           ; made positive
                STA     FACM1
                LDA     CLINEF
                ORA     CGF
                STA     CLINEF
CGTC2:          LDA     #$83           ; 1/(2 x PI) (MOVRI 176O,42O,371O,203O)
                STA     RDL
                LDA     #$F9
                STA     RDH
                LDA     #$22
                STA     RBL
                LDA     #$7E
                STA     RBH
                JSR     FMULS
                JSR     CMPONE         ; over one: Illegal function call
                BNE     :+
                JMP     FCERR
:               JSR     PUSHF
                MOVW    RBL, CNPNTS    ; x 8, the circumference
                LDX     #3
@x8:            ASL     RBL
                ROL     RBH
                DEX
                BNE     @x8
                JSR     MAKINT
                JSR     FRCSNG
                JSR     POPR
                JSR     FMULS
                JSR     FRCINT
                MOVW    RDL, RBL
CGTRET:             RTS

; CMPONE (ADVGRP.ASM 838): the FAC against 1: A FCOMP's less one (0, Z,
; when the FAC is over 1). CONE: BXDX 1.
CMPONE:         JSR     CONE
                JSR     FCOMP
                DEC     A
                RTS

CONE:           LDA     #$81
                STA     RBH
                STZ     RBL
                STZ     RDH
                STZ     RDL
                RTS

; --- GET and PUT's array (ADVGRP.ASM 845, 950, 1060; 7e3) -------------------------------

; GPUTA (7e3): from P5's GPUTG (p5/advgrp.s) by one far call (the owner's
; answer 1), TXTPTR past the corners (P5's SCAN1 and SCAND: the cursor is
; P5's). In: RAL 0 GET, 1 PUT; RAH PIXSIZ; RCL/RCH, RDL/RDH the corner; for
; GET RBL/RBH the pixels a row (MAXDEL) and RSI the rows (MINDEL). GTARRY's
; array (numeric: the owner's answer 6), then for GET its size (MULBLP: the
; bits, the pixels x PIXSIZ; their bytes, (bits + 7) / 8, x the rows by
; UMULT, + 4) against the array's, Illegal function call with nothing
; written, then the header (element 0 the bits, 1 the rows); for PUT (PUT1's
; part) the action word (GFUNTB; none XOR; any other returns with carry set,
; nothing drawn, for NEWSTT's Syntax error), the header read, and the far
; corner (x + the bits over PIXSIZ - 1, y + the rows - 1: a carry Illegal
; function call; P5's CHKRNG then checks it). Out, carry clear: RSI the
; data's address past the header, RBL/RBH the bits a row, RDI the rows, RAL
; the action (0-4, GFUNTB's order); PUT's far corner in RCL/RCH, RDL/RDH.
; Nothing here moves W1, so the array is read and written wherever it is.
GPUTA:          LDA     RAL
                STA     GAPUT
                LDA     RAH
                STA     GAPIX
                MOVW    GAX, RCL
                MOVW    GAY, RDL
                MOVW    GABX, RBL
                MOVW    GARW, RSI
                LDA     #3             ; (GET: no action)
                STA     GAACT
                JSR     GTARRY
                LDA     GAPUT
                BEQ     :+
                JMP     PUT1
:               MOVW    RBL, GABX      ; MULBLP: the bits, MAXDEL x PIXSIZ (7e5: 1,
                LDA     GAPIX          ; 2, 4 or 8, a shift each halving)
@m:             LSR     A
                BEQ     :+
                ASL     RBL
                ROL     RBH
                BRA     @m
:               MOVW    GABT, RBL
                CLC                    ; their bytes, (bits + 7) / 8
                LDA     RBL
                ADC     #7
                STA     RDL
                LDA     RBH
                ADC     #0
                STA     RDH
                LDX     #3
@h:             LSR     RDH            ; HLFDE
                ROR     RDL
                DEX
                BNE     @h
                MOVW    RCL, GARW      ; x MINDEL (UMULT)
                JSR     UMULT
                CLC                    ; + 4, + the data's start: the end it needs
                LDA     RDL
                ADC     #4
                STA     RDL
                LDA     RDH
                ADC     #0
                STA     RDH
                CLC
                LDA     RDL
                ADC     GAD
                STA     RDL
                LDA     RDH
                ADC     GAD + 1
                STA     RDH
                BCS     GAFC           ; past 64 KB
                LDA     GAE            ; the array's end below it: too small
                CMP     RDL
                LDA     GAE + 1
                SBC     RDH
                BCC     GAFC
                MOVW    PTR, GAD       ; the header: the bits, the rows
                LDY     #3
@w:             LDA     GABT,Y         ; (GABT then GARW)
                STA     (PTR),Y
                DEY
                BPL     @w
GAOUT:          CLC                    ; out: past the header
                LDA     GAD
                ADC     #4
                STA     RSI
                LDA     GAD + 1
                ADC     #0
                STA     RSI + 1
                MOVW    RBL, GABT
                MOVW    RDI, GARW
                LDA     GAACT
                STA     RAL
                CLC
                RTS

GAFC:           JMP     FCERR

; PUT1 (ADVGRP.ASM 950): the action word, PFUNLP's search of GFUNTB.
PUT1:           DECW    TXTPTR
                JSR     CHRGTR
                BNE     :+
                LDX     #4             ; none: XOR
                BRA     PUT2
:               JSR     SYNCHR
                .byte   ','
                BNE     :+             ; OO-1: a comma and no word, Syntax error (the IBM
                JMP     SNERR          ; manual's form, p. 281; the source's NEWSTT finds the end)
:               LDX     #4
PFUNLP:         CMP     CS GFUNTB,X
                BEQ     PUT20
                DEX
                BPL     PFUNLP
                SEC                    ; none of them: for NEWSTT's Syntax error
                RTS

PUT20:          PHX
                JSR     CHRGTR         ; past the word
                PLX
PUT2:           STX     GAACT
                MOVW    PTR, GAD       ; the header
                LDY     #3
@r:             LDA     (PTR),Y
                STA     GABT,Y
                DEY
                BPL     @r
                MOVW    RCL, GABT      ; the pixels: the bits over PIXSIZ (DIVBLP;
                LDA     GAPIX          ; 7e5: 1, 2, 4 or 8)
@d:             LSR     A
                BEQ     :+
                LSR     RCH
                ROR     RCL
                BRA     @d
:               DECW    RCL            ; a count
                CLC                    ; + x: the far x
                LDA     RCL
                ADC     GAX
                STA     RCL
                LDA     RCH
                ADC     GAX + 1
                STA     RCH
                BCS     PFC            ; PRNGER
                MOVW    RDL, GARW      ; the far y: y + the rows - 1
                DECW    RDL
                CLC
                LDA     RDL
                ADC     GAY
                STA     RDL
                LDA     RDH
                ADC     GAY + 1
                STA     RDH
                BCS     PFC
                JMP     GAOUT

PFC:            JMP     FCERR

; GTARRY (ADVGRP.ASM 1060): the comma, then the array named (PTRGET with
; SUBFLG 1: arrays only, no subscripts, as ERASE's; not there, Illegal
; function call: no array is made). OO-1 (the owner's answer 6, the IBM
; manual's pp. 116, 281: the array must be numeric): a string array is Type
; mismatch, before anything is written. GAD its data's first byte (past the
; dimensions), GAE the byte past its end (the size before the dimensions'
; count, from it).
GTARRY:         JSR     SYNCHR
                .byte   ','
                LDA     #1
                STA     SUBFLG
                JSR     PTRGET
                BNE     PFC            ; not there
                STZ     SUBFLG
                LDA     VALTYP
                CMP     #VT_STR
                BNE     :+
                JMP     TMERR
:               SEC                    ; the size, the word before BX
                LDA     RBL
                SBC     #2
                STA     PTR
                LDA     RBH
                SBC     #0
                STA     PTR + 1
                CLC
                LDA     (PTR)
                ADC     RBL
                STA     GAE
                LDY     #1
                LDA     (PTR),Y
                ADC     RBH
                STA     GAE + 1
                LDA     (RBL)          ; the data: BX + 1 + 2 x the dimensions (the
                ASL     A              ; 8086's byte add)
                SEC
                ADC     RBL
                STA     GAD
                LDA     RBH
                ADC     #0
                STA     GAD + 1
                RTS

;@@ p3/draw.s
; ADVGRP.ASM's DRAW, translated, in block P3 (hw/oodos.md, "The plan, phase
; 7": 7e2, U4; the owner's answer 1: the parsing in P3, the drawing in P5):
;
;   DRAWP     DRAW string: P5's DRWOP 0 first (PIXSIZ: Illegal function call
;             in SCREEN 0 before the string is read; the scale, the angle,
;             TA's state and GTASPC's pair back), then MACLNG with DRWTAB
;
; Each command that draws, colours, paints or sets the state far calls P5's
; DRWOP (p5/advgrp.s), Y its operation: 1 a relative move (BX, DX: GTABSC
; and DRWABS there), 2 an absolute one (CX, DX), A DRWFLG (B and N) for
; both; 3 C (A the colour); 4 P; 5 the scale, the angle and TA's state
; stored (GRPRST, P5's, clears them, as the source's, and an error part way
; through a string keeps what was set).
;
; The IBM manual (the owner's spec): S 1-255, so S0 is Illegal function call
; (p. 74; the source takes it as no scaling). Not in the source (the manual's,
; 2.0 and later, p. 74-75; the owner's answer 9), written from the manual's
; meaning, the OO-1's:
;   TA n      the turn, -360 to 360 (else Illegal function call), positive
;             counter-clockwise. A n and TA n set the one angle: A n clears
;             TA's, TA n A's (the last given turns the moves). Each relative
;             move (U-H, M +-) is turned in single precision, in the
;             screen's square space: x' = x cos + y (1/aspect) sin, y' = y
;             cos - x aspect sin, each rounded (FRCINT), the aspect GTASPC's
;   P p,b     PAINT at the cursor in p to the border b, both required (else
;             Illegal function call), no tile; p becomes the drawing colour
;             (the manual's "figure color", the owner's G10). Its queue is
;             kept below the DRAW string when that lies in free memory (the
;             string MACLNG reads, which FRESTR may have freed: OO-1), and
;             it collects no garbage (that would move the string)
;@@

; --- DRAW (ADVGRP.ASM 1103) -------------------------------------------------------------------

DRAWP:          LDY     #0             ; PIXSIZ, the state
                JSL     B_DRWOP
                MOVW    DASP, RBL      ; GTASPC's pair
                MOVW    DINV, RDL
                LDA     RAL
                STA     DRWSCL2
                LDA     RAH
                STA     DRWANG2
                LDA     RCL
                STA     DTAON
                BEQ     :+
                JSR     TATRIG         ; (TA's turn for this mode's aspect)
:               STZ     DRWFLG
                LDA     #<DRWTAB
                LDX     #>DRWTAB
                JMP     MACLNG

; The commands (DRWTAB: bit 7 of the letter, a number taken).
DRUP:           NEGW    RDL            ; U: +0, -Y
DRDOWN:         STZ     RCL            ; D: +0, +Y
                STZ     RCH
                JMP     DOMOVR

DRLEFT:         NEGW    RDL            ; L: -X, +0
DRIGHT:         MOVW    RCL, RDL       ; R: +X, +0
                STZ     RDL
                STZ     RDH
                JMP     DOMOVR

DRWHHH:         NEGW    RDL            ; H: -X, -Y
DRWFFF:         MOVW    RCL, RDL       ; F: +X, +Y
                BRA     DOMOVR

DRWEEE:         MOVW    RCL, RDL       ; E: +X, -Y
DRWHHC:         NEGW    RDL
                BRA     DOMOVR

DRWGGG:         NEGW    RDL            ; G: -X, +Y
                MOVW    RCL, RDL
                BRA     DRWHHC

; DMOVE: M x,y: relative with a sign before x, else absolute.
DMOVE:          JSR     FETCHZ
                LDX     #0             ; relative
                CMP     #'+'
                BEQ     :+
                CMP     #'-'
                BEQ     :+
                INX
:               PHX
                JSR     DECFET         ; VALSCN sees the sign
                JSR     VALSCN         ; x
                PSHW    RDL
                JSR     FETCHZ
                CMP     #','
                BEQ     :+
                JMP     FCERR
:               JSR     VALSCN         ; y
                PULW    RCL
                PLA
                BEQ     DOMOVR
                LDY     #2             ; absolute: DRWABS
DRWOPF:         LDA     DRWFLG
                JSL     B_DRWOP
                STZ     DRWFLG         ; DNSTOR: the flags cleared
                RTS

; DOMOVR: a relative move by (CX, DX), scaled (DSCLDE), turned (A's odd
; angles by the aspect, GOSCAL; A2 and A3 negated; or TA's), then from the
; cursor (P5's GTABSC) to DRWABS.
DOMOVR:         JSR     DSCLDE         ; y
                PSHW    RDL
                MOVW    RDL, RCL
                JSR     DSCLDE         ; x
                MOVW    RBL, RDL
                PULW    RDL
                STZ     CSCLXY2
                LDA     DTAON          ; (OO-1) TA's turn
                BEQ     :+
                JSR     TATURN
                JMP     ANGPOS
:               LDA     DRWANG2
                LSR     A
                JCC     ANGEVN         ; even: no swap
                PHA
                PSHW    RDL            ; dy
                PSHW    RBL            ; dx
                MOVW    RBL, DASP      ; GTASPC's pair: past 1, its inverse
                MOVW    RDL, DINV
                LDA     RBH
                BEQ     ASPLS0
                LDA     #1
                STA     CSCLXY2
                JSR     XCHBD
ASPLS0:         LDA     RBL            ; CL the fraction for GOSCAL
                STA     GSCL
                PULW    RBL            ; dx
                LDA     CSCLXY2
                BEQ     ASPLS1
                PLA                    ; XTHL: BX dy, dx on the stack
                TAX
                PLA
                TAY
                LDA     RBH
                PHA
                LDA     RBL
                PHA
                STX     RBL
                STY     RBH
ASPLS1:         JSR     XCHBD          ; DX dx (or dy), BX 1/the aspect
                PSHW    RBL
                JSR     GOSCAL         ; x the aspect
                PULW    RCL            ; CX 1/the aspect
                PULW    RBL            ; dy (or dx)
                PSHW    RDL            ; scaled
                MOVW    RDL, RBL
                STZ     RBL            ; BX = DX x CH
                STZ     RBH
                LDX     RCH
                BEQ     @m2
@mul:           CLC
                LDA     RBL
                ADC     RDL
                STA     RBL
                LDA     RBH
                ADC     RDH
                STA     RBH
                DEX
                BNE     @mul
@m2:            PSHW    RBL
                LDA     RCL            ; x CL
                STA     GSCL
                JSR     GOSCAL
                PULW    RBL
                CLC                    ; BX = y x 1/the aspect
                LDA     RBL
                ADC     RDL
                STA     RBL
                LDA     RBH
                ADC     RDH
                STA     RBH
                PULW    RDL            ; DX the scaled x
                LDA     CSCLXY2
                BEQ     :+
                JSR     XCHBD
:               NEGW    RDL            ; the new y negated
                PLA
ANGEVN:         LSR     A              ; bit 1: both negated
                BCC     ANGPOS
                NEGW    RBL
                NEGW    RDL
ANGPOS:         LDY     #1             ; GTABSC, DRWABS (P5)
                JMP     DRWOPF

; XCHBD: XCHG BX,DX.
XCHBD:          LDX     RBL
                LDY     RDL
                STX     RDL
                STY     RBL
                LDX     RBH
                LDY     RDH
                STX     RDH
                STY     RBH
                RTS

; DNOMOV, DNOPLT: N and B, DRWFLG's bits 6 and 7.
DNOMOV:         LDA     #64
                BRA     DSTFLG

DNOPLT:         LDA     #128
DSTFLG:         ORA     DRWFLG
                STA     DRWFLG
                RTS

; DANGLE: A n, n under 4 (DL alone, the source's), TA's turn cleared (OO-1).
DANGLE:         BCC     NCFCER
                LDA     RDL
                CMP     #4
                BCS     NCFCER
                STA     DRWANG2
                STZ     DTAON
                BRA     DSTORE

NCFCER:         JMP     FCERR

; DSCALE: S n, 1-255 (the manual's p. 74: S0 Illegal function call).
DSCALE:         BCC     NCFCER
                LDA     RDH
                BNE     NCFCER
                LDA     RDL
                BEQ     NCFCER         ; (OO-1, the manual's)
                STA     DRWSCL2
DSTORE:         LDA     DRWSCL2        ; DRWOP 5: the state to P5
                STA     RAL
                LDA     DRWANG2
                STA     RAH
                LDA     DTAON
                STA     RCL
                LDY     #5
                JSL     B_DRWOP
                RTS

; DCOLR: C n, SETATR's (P5).
DCOLR:          BCC     NCFCER
                LDA     RDL
                LDY     #3
                JSL     B_DRWOP
                RTS

; DSCLDE (ADVGRP.ASM 1305): DX x DRWSCL / 4, toward zero (0: as it is).
DSCLDE:         LDX     DRWSCL2
                BEQ     DSCRT
                STZ     RBL            ; BX = DX x the scale
                STZ     RBH
@m:             CLC
                LDA     RBL
                ADC     RDL
                STA     RBL
                LDA     RBH
                ADC     RDH
                STA     RBH
                DEX
                BNE     @m
                MOVW    RDL, RBL
                LDA     RDH            ; negative: one less first
                PHP
                BPL     :+
                LDA     RDL
                BNE     @d
                DEC     RDH
@d:             DEC     RDL
:               LSR     RDH            ; / 4
                ROR     RDL
                LSR     RDH
                ROR     RDL
                PLP
                BPL     DSCRT
                LDA     RDH            ; negative: its top two bits set, one
                ORA     #$C0           ; more (so it truncates toward zero)
                STA     RDH
                INC     RDL
                BNE     DSCRT
                INC     RDH
DSCRT:          RTS

; GOSCAL (ADVGRP.ASM 1330): DX x GSCL / 256, rounded (SCALE2's), its sign
; kept.
GOSCAL:         LDA     RDH
                PHP
                BPL     :+
                JSR     NEGD
:               LDA     GSCL
                BEQ     @x             ; (0: x 1 or x 0 by BH; never here)
                STA     T0
                STZ     T1
                STZ     T2
                STZ     T3
                LDX     #8
@m:             ASL     T1
                ROL     T2
                ROL     T3
                ASL     T0
                BCC     @n
                CLC
                LDA     T1
                ADC     RDL
                STA     T1
                LDA     T2
                ADC     RDH
                STA     T2
                BCC     @n
                INC     T3
@n:             DEX
                BNE     @m
                CLC
                LDA     T1
                ADC     #128
                LDA     T2
                ADC     #0
                STA     RDL
                LDA     T3
                ADC     #0
                STA     RDH
@x:             PLP
                BPL     :+
                JMP     NEGD
:               RTS

; --- TA and P (OO-1, the manual's pp. 74-75) --------------------------------------------------

; DTURN: T: TA n, -360 to 360; its cosine and sine (P1's COS and SIN) kept,
; A's angle cleared, the state to P5 (0: no turn).
DTURN:          JSR     FETCHZ
                CMP     #'A'
                JNE     NCFCER
                JSR     VALSCN
                CLC                    ; -360 <= n <= 360: n + 360 <= 720
                LDA     RDL
                ADC     #<360
                TAX
                LDA     RDH
                ADC     #>360
                CPX     #<721
                SBC     #>721
                JCS     NCFCER
                STZ     DRWANG2
                STZ     DTAON
                LDA     RDL
                ORA     RDH
                JEQ     DSTORE
                INC     DTAON
                MOVW    RBL, RDL       ; n degrees in radians: n x PI/180
                JSR     MAKINT
                JSR     FRCSNG
                LDA     #$35           ; PI/180, single (MBF: 7B 0E FA 35)
                STA     RDL
                LDA     #$FA
                STA     RDH
                LDA     #$0E
                STA     RBL
                LDA     #$7B
                STA     RBH
                JSR     FMULS
                JSR     PUSHF
                JSR     COS
                LDX     #3
@c:             LDA     FACLO,X
                STA     TCOS,X
                DEX
                BPL     @c
                JSR     POPR
                JSR     MOVFR
                JSR     SIN
                LDX     #3
@s:             LDA     FACLO,X
                STA     TSIN,X
                DEX
                BPL     @s
                JSR     TATRIG
                JMP     DSTORE

; TATRIG: TSA = the aspect x the sine, TSI = 1/the aspect x the sine (the
; mode's GTASPC pair, DASP and DINV, a fraction of 256).
TATRIG:         MOVW    RBL, DASP
                LDX     #TSAX - TSIN
                JSR     TAMUL
                MOVW    RBL, DINV
                LDX     #TSI - TSIN
; TAMUL: TSIN,X = TSIN x BX / 256.
TAMUL:          PHX
                JSR     MAKINT
                JSR     FRCSNG
                DEC     FACEXP         ; / 256: 8 off the exponent
                DEC     FACEXP
                DEC     FACEXP
                DEC     FACEXP
                DEC     FACEXP
                DEC     FACEXP
                DEC     FACEXP
                DEC     FACEXP
                JSR     LDSIN
                JSR     FMULS
                PLY                    ; (zero page by X: the 65C816 rules)
                LDX     #0
@t:             LDA     FACLO,X
                STA     TSIN,Y
                INY
                INX
                CPX     #4
                BCC     @t
                RTS

LDSIN:          LDX     #3
@l:             LDA     TSIN,X
                STA     RDL,X
                DEX
                BPL     @l
                RTS

; TATURN: (BX, DX) turned by TA: BX = round(x cos + y TSI), DX = round(y cos
; - x TSA).
TATURN:         MOVW    TX, RBL
                MOVW    TY, RDL
                LDX     #TCOS - TSIN   ; x cos
                LDA     #TX - TX
                JSR     TAPROD
                JSR     PUSHF
                LDX     #TSI - TSIN    ; + y TSI
                LDA     #TY - TX
                JSR     TAPROD
                JSR     POPR
                JSR     FADDS
                JSR     FRCINT
                MOVW    TXN, RBL
                LDX     #TSAX - TSIN    ; -(x TSA)
                LDA     #TX - TX
                JSR     TAPROD
                LDA     FACEXP
                BEQ     :+
                LDA     FACM1
                EOR     #$80
                STA     FACM1
:               JSR     PUSHF
                LDX     #TCOS - TSIN   ; + y cos
                LDA     #TY - TX
                JSR     TAPROD
                JSR     POPR
                JSR     FADDS
                JSR     FRCINT
                MOVW    RDL, RBL
                MOVW    RBL, TXN
                RTS

; TAPROD: the FAC = TX or TY (A its offset) x TSIN,X.
TAPROD:         PHX
                TAX
                LDA     TX,X
                STA     RBL
                LDA     TX + 1,X
                STA     RBH
                JSR     MAKINT
                JSR     FRCSNG
                PLY
                LDX     #0
@l:             LDA     TSIN,Y
                STA     RDL,X
                INY
                INX
                CPX     #4
                BCC     @l
                JMP     FMULS

; DPAINT: P p,b: both numbers required; DRWOP 4, the queue's end below the
; string (MCLOUT) when that is in free memory, else FRETOP.
DPAINT:         JSR     DPARG
                PHA
                JSR     FETCHZ
                CMP     #','
                BNE     DPFC
                JSR     DPARG
                STA     RCH            ; the border
                PLA
                STA     RCL            ; the paint
                LDA     FRETOP
                STA     RBL
                LDA     FRETOP + 1
                STA     RBH
                LDA     MCLOUT         ; the string between STREND and FRETOP?
                CMP     STREND
                LDA     MCLOUT + 1
                SBC     STREND + 1
                BCC     @go
                LDA     FRETOP
                CMP     MCLOUT
                LDA     FRETOP + 1
                SBC     MCLOUT + 1
                BCC     @go
                MOVW    RBL, MCLOUT    ; the queue below it
@go:            LDY     #4
                JSL     B_DRWOP
                RTS

; DPARG: A a number's low byte; one must be there (not "," nor ";").
DPARG:          JSR     FETCHZ
                CMP     #','
                BEQ     DPFC
                CMP     #';'
                BEQ     DPFC
                JSR     VALSC3
                LDA     RDL
                RTS

DPFC:           JMP     FCERR

.segment "CODEB"

;@@ p5/advgrp.s
; ADVGRP.ASM's drawing, translated, in block P5 (hw/oodos.md, "The plan,
; phase 7": 7e2; the owner's answer 1 and option 1 of 2026-11-19: the
; parsing in P3, the drawing here, where the aperture is mapped):
;
;   CIRCP     CIRCLE: the centre by SCAN1 (the cursor at once, the source's),
;             the rest of its parse by one far call to P3's CIRCA (p3/advgrp.s),
;             then the circle's loop (CIRCLP) and its plotting (CPLOT8,
;             CPLOT4, CPLOT), with SCALE, GTABSC and CLINE2
;   GPUTG     7e3: GET and PUT of graphics, the corners here, the array and
;             the action by one far call to P3's GPUTA, the rows by the
;             OEM's PGINIT, NREAD and NWRITE (p5/gfxoem.s); CHKRNG
;
; The 8086's registers are the pseudo-registers, as in p5/gengrp.s: BX
; (HL in the source's comments) RBL/RBH, DX (DE) RDL/RDH, CX RCL/RCH. What
; the source keeps on the 8086's stack across CPLOT (the offsets, the loop
; count) and its data segment's CIRCLE words are zero page here: SI, DI, BP
; and PTR, which the drawing (DOGRPH, MAPXYC, SETC) doesn't use, and the
; floating point's scratch from DBUFF ($3A-$51), which nothing uses while a
; statement draws (OO-1: for room and speed). The drawing calls nothing resident: the aperture is in
; W1 from the first point, and block 1 is put back (GX_W1BACK) at the end.
;@@

; --- PAINT (ADVGRP.ASM 121) -------------------------------------------------------------------

; PAINTP: PAINT [STEP](x,y)[,[paint][,[boundary][,background]]]. The queue
; first (INTQUE, free memory, a garbage collection under 1,000 bytes), then
; the start (SCAN1: the cursor moves there), the paint (ATRSCN's: the
; foreground if none) and the boundary (the paint's if none: PNTINI). The
; IBM manual's p. 236 (the owner's ruling under the IBM spec): a start off
; the screen paints nothing, no error, the cursor moved there as SCAN1 has
; it (the source's CHKRNG gives Illegal function call). 7e4 (pp. 236-245;
; the owner's answers 5 and 7): a string paint is a tile, 1-64 bytes (else
; Illegal function call), copied to TXBUF here, before the aperture is
; mapped (PTILE); the boundary's default then the mode's foreground; the
; background a string's first byte ("" none; a number Type mismatch; with a
; numeric paint taken and not used); with none given CHR$(0) (the owner's
; answer 13: a blank area isn't "already painted"); a tile with three bytes
; in a row equal to the background, or wholly it, Illegal function call
; (p. 243), the default's as any.
PAINTP:         LDA     FRETOP         ; the queue: free memory to FRETOP
                LDX     FRETOP + 1
                LDY     #0             ;   with a collection
                JSR     INTQUE
                JSR     SCAN1
                PSHW    RCL            ; the start
                PSHW    RDL
                STZ     TILEF
                STZ     TBGF
                SEC                    ; the paint: ATRSCN's, or a tile
                JSR     GETFBC
                STA     RDL
                DECW    TXTPTR
                JSR     A_CHRGTR
                BEQ     @pfin
                JSR     SYNCHB
                .byte   ','
                CMP     #','
                BEQ     @pfin          ; null: the default
                JSR     A_FRMEVL
                LDA     VALTYP
                CMP     #VT_STR
                BNE     @num
                JSR     PTILE          ; a tile
                SEC                    ; the boundary's default: the foreground
                JSR     GETFBC
                STA     RDL
                BRA     @pix
@num:           JSR     A_CONINT
@pfin:          LDA     RDL
                JSR     SETATR
                STA     ATRBYT         ; the boundary's default: the paint
                STA     RDL
@pix:           JSR     PIXSIZ         ; (ATRFI2's)
                BNE     :+
                JMP     A_FCERR
:               DECW    TXTPTR
                JSR     A_CHRGTR
                BEQ     GOTBRD
                JSR     SYNCHB
                .byte   ','
                CMP     #','
                BEQ     @bg            ; a background with no boundary
                JSR     A_GETBYT
                LDA     (TXTPTR)
                CMP     #','
                BNE     GOTBRD
@bg:            LDA     RDL            ; the background (the boundary kept)
                PHA
                JSR     SYNCHB
                .byte   ','
                JSR     A_FRMEVL
                BIT     TILEF
                BMI     @t
                LDA     VALTYP         ; a numeric paint: not used, a string's
                CMP     #VT_STR        ; temporary freed (review round 1, F1)
                BNE     @bx
                JSR     A_FREFAC
                BRA     @bx
@t:             JSR     PBACK
@bx:            PLA
                STA     RDL
GOTBRD:         LDA     RDL
                JSR     PNTINI
                BIT     TILEF          ; 7e4: the tile refused, or set up
                BPL     :+
                JSR     PREFU
                JSR     TSET
:
                PULW    RDL
                PULW    RCL
                JSR     SCALXY         ; off the screen: nothing (p. 236)
                BCC     PNTX
                ; (on into PNTCOR)

; PNTCOR: the fill from (CX, DX), on the screen, in ATRBYT to PBORD, with
; the queue set up (INTQUE). DRAW's P comes here too.
PNTCOR:         JSR     MAPXYC
                MOVW    PNX, RCL
                MOVW    PNY, RDL       ; (7e5: y a word)
                JSR     TROWS          ; 7e4: the tile's row
                LDA     #1             ; the skip count: one (none of the border)
                STA     RDL
                STZ     RDH
                JSR     SCANR1         ; right from the start
                BEQ     PNTX           ; on the border: nothing
                PSHW    RBL            ; the count to the right
                JSR     SCANL1         ; and left
                PULW    RDL
                JSR     ADDBD          ; DX: the run's count
                LDA     #$40           ; an entry down
                JSR     ENTST1
                LDA     #$C0           ; and paint up now
                BRA     STPAIN

PNTX:           LDA     ATRBYT         ; 7e4: CPAT back (a tile's pixels set it)
                JSR     SETATR
                JMP     GX_W1BACK      ; (OO-1)

PNTLOP:         JSR     GX_W1BACK      ; CKCNTC, with block 1 in W1 (OO-1)
                JSR     A_POLKEY
PNTLP1:         JSR     GETQ           ; the next entry (A its direction, 0 none)
                BEQ     PNTX
                PHA
                JSR     PSTOR          ; STOREC
                PLA
STPAIN:         STA     PDIREC
                ASL     A              ; 0: done; C: up
                BEQ     PNTX
                PSHW    RDL
                BCC     PDOWN
                JSR     TUPC
                BRA     PDOWN2

PDOWN:          JSR     TDOWNC
PDOWN2:         PULW    RDL            ; (C kept)
                BCS     PNTLP1         ; past the screen: the next
PNTLP2:         JSR     SCANR1
                BEQ     PNTLP1         ; nothing painted: the next
                JSR     SCANL1
                MOVW    RDL, RBL       ; DX: the left count
                LDA     LFPROG         ; the line already painted: no overhang
                BEQ     PNTLP3
                LDA     RBH            ; the left count past 1: an overhang
                BNE     :+             ; entry the other way
                LDA     RBL
                CMP     #2
                BCC     PNTLP3
:               LDA     PDIREC
                EOR     #$FF
                JSR     ENTST1
PNTLP3:         MOVW    RBL, MOVCNT    ; the run's count: the right's and left's
                JSR     ADDBD
                JSR     ENTSLR
                MOVW    RCL, PCSX      ; back to the right scan's end
                JSR     PSTOR
PNTLP4:         SEC                    ; SKPCNT - MOVCNT: more border to skip?
                LDA     SKPCNT
                SBC     MOVCNT
                STA     RBL
                LDA     SKPCNT + 1
                SBC     MOVCNT + 1
                STA     RBH
                BMI     PNTLP6         ; a right overhang
                ORA     RBL
                BEQ     GOPLOP         ; none: the scan's end
                MOVW    RDL, RBL
                JSR     SCANR1         ; on right
                BEQ     GOPLOP
                LDA     RTPROG         ; already painted: no entry
                BEQ     PNTLP4
                MOVW    RDL, RBL       ; an entry at the run's start, this way
                MOVW    QX, PCSX
                LDA     PDIREC
                JSR     PUTQ
                BRA     PNTLP4

PNTLP6:         SEC                    ; -(SKPCNT - MOVCNT) - 2: an entry the
                LDA     #<-2           ; other way if it isn't negative
                SBC     RBL
                STA     RDL
                LDA     #>-2
                SBC     RBH
                STA     RDH
                BMI     GOPLOP
                INCW    RDL            ; from the overhang's start, -(SKPCNT -
                MOVW    RBL, RDL       ; MOVCNT) - 1 to the left
@l:             JSR     LEFTC
                DECW    PNX
                LDA     RBL
                BNE     :+
                DEC     RBH
:               DEC     RBL
                LDA     RBL
                ORA     RBH
                BNE     @l
                LDA     PDIREC
                EOR     #$FF
                JSR     ENTST1
GOPLOP:         JMP     PNTLOP

; ADDBD: DX = BX + DX.
ADDBD:          CLC
                LDA     RBL
                ADC     RDL
                STA     RDL
                LDA     RBH
                ADC     RDH
                STA     RDH
                RTS

; --- CIRCLE (ADVGRP.ASM 460) ------------------------------------------------------------------

CIRCP:          JSR     SCAN1          ; the centre: the cursor (the source's)
                JSR     GTASPC         ; for CIRCA: GTASPC's pair, the
                MOVW    RSI, RDL       ; foreground, PIXSIZ
                SEC
                JSR     GETFBC
                STA     RAL
                JSR     PIXSIZ
                STA     RAH
                JSR     A_CIRCA          ; the statement parsed (P3)
                LDX     #CZOUT - 1     ; ZSTCNT .. ASPECT, from DX .. SI
@o:             LDA     RDL,X
                STA     CZ,X
                DEX
                BPL     @o
                LDA     T1
                STA     ZSCLXY
                MOVW    CRCX, RDI      ; X = the radius x 2
                ASL     CRCX
                ROL     CRCX + 1
                STZ     CRCY           ; Y = 0
                STZ     CRCY + 1
                STZ     CRCSUM         ; SUM = 0
                STZ     CRCSUM + 1
; CIRCLP: the half-unit loop: at each even Y the eight points of
; ((X + 1) / 2, (Y + 1) / 2), until Y reaches X; SUM = SUM + 2Y + 1, Y + 1,
; and while SUM isn't negative SUM = SUM - 2X + 1, X - 1.
CIRCLP:         LDA     CRCY
                LSR     A
                BCS     CRCLP2         ; Y odd: no points
                CLC                    ; HL = (X + 1) / 2
                LDA     CRCX
                ADC     #1
                STA     RBL
                LDA     CRCX + 1
                ADC     #0
                LSR     A
                STA     RBH
                ROR     RBL
                CLC                    ; DE = (Y + 1) / 2
                LDA     CRCY
                ADC     #1
                STA     RDL
                LDA     CRCY + 1
                ADC     #0
                LSR     A
                STA     RDH
                ROR     RDL
                JSR     CPLOT8
                LDA     CRCY           ; Y >= X: done
                CMP     CRCX
                LDA     CRCY + 1
                SBC     CRCX + 1
                BCC     CRCLP2
                JMP     GX_W1BACK      ; (OO-1)

CRCLP2:         SEC                    ; SUM + 2Y + 1
                LDA     CRCY
                ROL     A
                STA     T0
                LDA     CRCY + 1
                ROL     A
                STA     T1
                CLC
                LDA     CRCSUM
                ADC     T0
                STA     CRCSUM
                LDA     CRCSUM + 1
                ADC     T1
                STA     CRCSUM + 1
                BMI     CNODEX         ; negative: X stays
                LDA     CRCX           ; SUM - (2X - 1), X - 1
                ASL     A
                STA     T0
                LDA     CRCX + 1
                ROL     A
                STA     T1
                LDA     T0
                BNE     :+
                DEC     T1
:               DEC     T0
                SEC
                LDA     CRCSUM
                SBC     T0
                STA     CRCSUM
                LDA     CRCSUM + 1
                SBC     T1
                STA     CRCSUM + 1
                DECW    CRCX
CNODEX:         INC     CRCY           ; Y + 1
                BNE     :+
                INC     CRCY + 1       ; OO-1 (the owner's ruling of 2026-11-19):
                JSR     GX_W1BACK      ; every 256 steps Ctrl-C's poll, block 1
                JSR     A_POLKEY       ; back (the next point's MAPXYC maps the
:               JMP     CIRCLP         ; aperture again), for a radius's long loop

; CIRCC: from P3's CIRCA, the colour (A) parsed: (with pixels: ATRFI2
; refuses SCREEN 0 first) the attribute, SETATR's and ATRBYT, as ATRSCN
; makes it (review round 1, F1).
CIRCC:          LDX     GMODEV         ; SCREEN 0: none
                BEQ     @x
                JSR     SETATR
                STA     ATRBYT
@x:             RTS

; ENTSLR: an entry this way at the cursor, unless the line was painted
; already (neither scan changed a pixel). ENTST1: A's way at the cursor.
; DX the count. PUTQ: the entry (QX, PNY, A, DX). 7e5: y's ninth bit in
; the direction's byte, bit 0 (the way is its bit 7, and bit 6 set: never
; 0), so an entry is 6 bytes as before.
ENTSLR:         LDA     LFPROG
                ORA     RTPROG
                BEQ     QRET
                LDA     PDIREC
ENTST1:         PHA
                MOVW    QX, PNX
                PLA
PUTQ:           AND     #$80           ; (7e5) the way, never 0, y's bit 8
                ORA     #$40
                ORA     PNY + 1
                STA     QDIR
                CLC                    ; the queue's length + 6
                LDA     PSNLEN
                ADC     #6
                STA     PSNLEN
                LDA     PSNLEN + 1
                ADC     #0
                STA     PSNLEN + 1
                LDA     PSNLEN         ; at its size or past: Out of memory
                CMP     QUELEN
                LDA     PSNLEN + 1
                SBC     QUELEN + 1
                BCC     :+
                JSR     GX_W1BACK      ; (OO-1)
                JMP     A_OMERR
:               LDX     #QUEINP - QPTRS
                JSR     QAT            ; PTR the entry's place, block 1 if needed
                LDY     #0
                LDA     QX
                STA     (PTR),Y
                INY
                LDA     QX + 1
                STA     (PTR),Y
                INY
                LDA     PNY
                STA     (PTR),Y
                INY
                LDA     QDIR
                STA     (PTR),Y
                INY
                LDA     RDL
                STA     (PTR),Y
                INY
                LDA     RDH
                STA     (PTR),Y
                BIT     QW1
                BPL     QRET
                LDA     CBANK          ; (OO-1) the aperture back
                JMP     NEWBNK

QRET:           RTS

; GETQ: an entry taken: A its direction (0: none left), CX its x, PNY its
; y, DX its count. Block 1 left in W1 if the entry was there.
GETQ:           LDA     PSNLEN
                ORA     PSNLEN + 1
                BEQ     QRET           ; (A 0)
                SEC
                LDA     PSNLEN
                SBC     #6
                STA     PSNLEN
                BCS     :+
                DEC     PSNLEN + 1
:               LDX     #QUEOUT - QPTRS
                JSR     QAT
                LDY     #5
                LDA     (PTR),Y
                STA     RDH
                DEY
                LDA     (PTR),Y
                STA     RDL
                DEY
                LDA     (PTR),Y
                PHA                    ; the direction
                AND     #1             ; (7e5) y's bit 8
                STA     PNY + 1
                DEY
                LDA     (PTR),Y
                STA     PNY
                DEY
                LDA     (PTR),Y
                STA     RCH
                LDA     (PTR)
                STA     RCL
                PLA
                RTS

; SCANR1: SCANR, SKPCNT and MOVCNT kept, RTPROG its flag; Z by BX.
SCANR1:         JSR     SCANR
                MOVW    SKPCNT, RDL
                MOVW    MOVCNT, RBL
                LDA     RCL
                STA     RTPROG
                LDA     RBL
                ORA     RBH
                RTS

; SCANL1: the cursor back at the run's start (PCSX), the right scan's end
; kept in PCSX; SCANL; LFPROG its flag (A).
SCANL1:         MOVW    RCL, PCSX
                MOVW    PCSX, PNX
                JSR     PSTOR
                JSR     SCANL
                LDA     RCL
                STA     LFPROG
                RTS

; INTQUE: the queue in free memory, from STREND to A/X (FRETOP, or DRAW's
; P's cap), Y 0 with a garbage collection if under 1,000 bytes are free
; (DRAW's P: none, Y not 0); under 12 bytes Out of memory.
INTQUE:         STA     QTOP
                STX     QTOP + 1
                TYA
                BNE     @len
                JSR     QFREE
                LDA     RBH
                CMP     #>1000
                BCC     :+
                BNE     @len
                LDA     RBL
                CMP     #<1000
                BCS     @len
:               JSR     A_GARBA2
                MOVW    QTOP, FRETOP
@len:           JSR     QFREE
                LDA     RBH
                BNE     :+
                LDA     RBL
                CMP     #12
                BCS     :+
                JMP     A_OMERR
:               MOVW    QUELEN, RBL
                STZ     PSNLEN
                STZ     PSNLEN + 1
                MOVW    QUEINP, STREND
                MOVW    QUEOUT, STREND
                RTS

; QFREE: BX = QTOP - STREND.
QFREE:          SEC
                LDA     QTOP
                SBC     STREND
                STA     RBL
                LDA     QTOP + 1
                SBC     STREND + 1
                STA     RBH
                RTS

; QAT: X QUEINP's or QUEOUT's offset in QPTRS: PTR its entry, wrapped (WRAP:
; to the queue's start when the entry wouldn't end before QTOP), the
; pointer moved past it; QW1 bit 7 and block 1 put back in W1 if the entry
; may lie in $4000-$7FFF (OO-1: the aperture is there while PAINT draws).
QAT:            CLC                    ; WRAP
                LDA     QPTRS,X
                ADC     #6
                TAY
                LDA     QPTRS + 1,X
                ADC     #0
                CPY     QTOP
                SBC     QTOP + 1
                BCC     :+
                LDA     STREND         ; past the end: the start
                STA     QPTRS,X
                LDA     STREND + 1
                STA     QPTRS + 1,X
:               LDA     QPTRS,X
                STA     PTR
                CLC
                ADC     #6
                STA     QPTRS,X
                LDA     QPTRS + 1,X
                STA     PTR + 1
                ADC     #0
                STA     QPTRS + 1,X
                STZ     QW1
                LDA     PTR + 1        ; $3F00-$7FFF: block 1 there
                CMP     #$3F
                BCC     @x
                CMP     #$80
                BCS     @x
                DEC     QW1
                JMP     GX_W1BACK
@x:             RTS

; CPLSCX: DE scaled by the aspect (SCALEY) to DX, BX the unscaled; the two
; swapped when the aspect was over 1 (ZSCLXY: x scaled, not y).
CPLSCX:         PSHW    RDL
                JSR     SCALEY
                PULW    RBL
                LDA     ZSCLXY
                BEQ     XCHRT
; XCHBD: XCHG BX,DX.
XCHBD2:         LDX     RBL
                LDY     RDL
                STX     RDL
                STY     RBL
                LDX     RBH
                LDY     RDH
                STX     RDH
                STY     RBH
XCHRT:          RTS

; CPLOT8: the eight points of HL (x) and DE (y), offsets from the centre:
; the even octants, then the odd ones backwards (the point count NP - DE).
CPLOT8:         MOVW    CPCNT, RDL     ; the point count: Y
                PSHW    RBL            ; X
                STZ     CPCNT8
                STZ     CPCNT8 + 1
                JSR     CPLSCX         ; Y scaled
                MOVW    CXOFF, RBL
                PULW    RBL
                JSR     XCHBD2
                PSHW    RBL
                JSR     CPLSCX         ; X scaled
                MOVW    CYOFF, RDL
                PULW    RDL
                NEGW    RDL            ; DE = -SY, HL = X, CXOFF Y, CYOFF SX
                JSR     CPLOT4
                SEC                    ; the odd octants: CPCNT8 NP, CPCNT NP - CPCNT,
                LDA     ZNPNTS         ; CXOFF and DE negated
                STA     CPCNT8
                SBC     CPCNT
                STA     CPCNT
                LDA     ZNPNTS + 1
                STA     CPCNT8 + 1
                SBC     CPCNT + 1
                STA     CPCNT + 1
                NEGW    CXOFF
                NEGW    RDL
CPLOT4:         LDA     #4             ; four points
                STA     CPLN
CPLOT:          MOVW    CHL, RBL
                MOVW    CDE, RDL
                CLC                    ; this point's count: CPCNT + CPCNT8, and
                LDA     CPCNT8         ; CPCNT8 + 2 NP for the next
                ADC     CPCNT
                STA     CPC
                LDA     CPCNT8 + 1
                ADC     CPCNT + 1
                STA     CPC + 1
                LDA     ZNPNTS
                ASL     A
                STA     T0
                LDA     ZNPNTS + 1
                ROL     A
                STA     T1
                CLC
                LDA     CPCNT8
                ADC     T0
                STA     CPCNT8
                LDA     CPCNT8 + 1
                ADC     T1
                STA     CPCNT8 + 1
                LDA     ZSTCNT         ; the start: the same, a line from it?
                CMP     CPC
                BNE     :+
                LDA     ZSTCNT + 1
                CMP     CPC + 1
                BEQ     CLINSC
:               LDA     CPC            ; past this point: not between
                CMP     ZSTCNT
                LDA     CPC + 1
                SBC     ZSTCNT + 1
                BCC     CNBTWN
                LDA     ZENCNT         ; the end
                CMP     CPC
                BNE     :+
                LDA     ZENCNT + 1
                CMP     CPC + 1
                BEQ     CLINEC
:               LDA     CPC            ; the end past this point: between
                CMP     ZENCNT
                LDA     CPC + 1
                SBC     ZENCNT + 1
                BCC     CBTWEN
CNBTWN:         LDA     ZPLOTF         ; not between: plotted if ZPLOTF says
                BNE     CPLTIT
                BRA     CPLFIN

CLINEC:         BIT     ZLINEF         ; bit 7: a line from the centre
                BPL     CPLTIT
                BRA     CLINE

CLINSC:         LDA     ZLINEF         ; bit 0: a line to the centre
                LSR     A
                BCC     CPLTIT
CLINE:          JSR     GTABSC
                JSR     CLINE2
                BRA     CPLFIN

CBTWEN:         LDA     ZPLOTF         ; between: plotted if ZPLOTF is 0
                BNE     CPLFIN
CPLTIT:         JSR     GTABSC
                JSR     SCALXY         ; off the screen: no plot
                BCC     CPLFIN
                JSR     MAPXYC
                JSR     SETC
CPLFIN:         DEC     CPLN
                BNE     :+
                MOVW    RBL, CHL
                MOVW    RDL, CDE
                RTS
:               SEC                    ; HL = -CXOFF, CXOFF = HL; DE = -CYOFF,
                LDA     #0             ; CYOFF = DE
                SBC     CXOFF
                STA     RBL
                LDA     #0
                SBC     CXOFF + 1
                STA     RBH
                MOVW    CXOFF, CHL
                SEC
                LDA     #0
                SBC     CYOFF
                STA     RDL
                LDA     #0
                SBC     CYOFF + 1
                STA     RDH
                MOVW    CYOFF, CDE
                JMP     CPLOT

; CLINE2: a line from (CX, DX) to the cursor (GRPACX, GRPACY).
CLINE2:         MOVW    GXPOS, GRPACX
                MOVW    GYPOS, GRPACY
                JMP     DOGRPH

; GTABSC: (CX, DX) = (GRPACX + HL, GRPACY + DE).
GTABSC:         CLC
                LDA     GRPACX
                ADC     RBL
                STA     RCL
                LDA     GRPACX + 1
                ADC     RBH
                STA     RCH
                CLC
                LDA     GRPACY
                ADC     RDL
                STA     RDL
                LDA     GRPACY + 1
                ADC     RDH
                STA     RDH
                RTS

; SCALEY: DE scaled by ASPECT; SCALE by BX: x BL / 256, rounded (SCAL2, the
; 8086's MUL as an 8 x 16 multiply here); BL 0 is x 1 if BH isn't 0, else x 0.
SCALEY:         MOVW    RBL, ASPECT
SCALE:          LDA     RBL
SCALE2:         BNE     SCAL2          ; A x DE (A not 0)
                ORA     RBH
                BEQ     :+
                RTS                    ; x 1
:               MOVW    RBL, RDL       ; x 0: XCHG BX,DX (BX 0)
                STZ     RDL
                STZ     RDH
                RTS

SCAL2:          STA     T0             ; T3:T2:T1 = A x DE
                STZ     T1
                STZ     T2
                STZ     T3
                LDX     #8
@m:             ASL     T1
                ROL     T2
                ROL     T3
                ASL     T0
                BCC     @n
                CLC
                LDA     T1
                ADC     RDL
                STA     T1
                LDA     T2
                ADC     RDH
                STA     T2
                BCC     @n
                INC     T3
@n:             DEX
                BNE     @m
                CLC                    ; + 128, the high 16 bits
                LDA     T1
                ADC     #128
                LDA     T2
                ADC     #0
                STA     RDL
                LDA     T3
                ADC     #0
                STA     RDH
                RTS

; --- GET and PUT (ADVGRP.ASM 845) ---------------------------------------------------------

; GPUTG (7e3): GET (A 0) or PUT (A 1) of graphics, from the home block's
; stubs (p8/far4.s: the character after the word "(" or "@", or GET's STEP,
; the owner's answer 5; screen mode; TXBUF emptied), TXTPTR at it.
;   GET [STEP](x1,y1)-[STEP](x2,y2),array
;   PUT (x,y),array[,OR|AND|PRESET|PSET|XOR]
; The mode's test (PIXSIZ), the first corner by SCAN1 (the cursor at once,
; as CIRCLE's centre), CHKRNG; for GET the "-", the second by SCAND, CHKRNG,
; and the deltas (MINDEL the rows, MAXDEL the pixels), the corner made the
; lesser of each. Then one far call to P3's GPUTA (p3/advgrp.s: the owner's
; answer 1) for the array (GTARRY, numeric: answer 6), GET's size check and
; header, PUT's action word, header and far corner; the corner and the deltas
; go in the pseudo-registers, the data's address, the bits a row, the rows
; and the action come back (and PUT's far corner, which CHKRNG checks here).
; An unknown action word comes back with carry set: nothing drawn, NEWSTT's
; Syntax error. Then MAPXYC, PGINIT and PGLOOP (the OEM's, p5/gfxoem.s), CPAT
; back, block 1 back. Every error comes before MAPXYC (7e1's rule).
GPUTG:          STA     GPPUT
                JSR     PIXSIZ
                BNE     :+
                JMP     A_FCERR        ; not a graphics mode
:               JSR     SCAN1          ; the first corner
                JSR     CHKRNG
                LDA     GPPUT
                BNE     PUT1X
                JSR     SYNCHB
                .byte   MINUTK
                PSHW    RCL
                PSHW    RDL
                JSR     SCAND          ; GET's second
                JSR     CHKRNG
                PULW    RDL
                PULW    RCL
                JSR     YDELT
                BCC     :+
                JSR     XCHGY          ; DX the lesser
:               INCW    RBL            ; a count
                MOVW    RSI, RBL       ; the rows (MINDEL)
                JSR     XDELT
                BCC     :+
                JSR     XCHGX          ; CX the lesser
:               INCW    RBL            ; the pixels (MAXDEL), BX for GPUTA
PUT1X:          MOVW    GPCX, RCL      ; the corner
                MOVW    GPCY, RDL
                LDA     GPPUT
                STA     RAL
                JSR     PIXSIZ
                STA     RAH
                JSR     A_GPUTA          ; the array, the header, the action (P3)
                BCS     GPUTX          ; an unknown action: NEWSTT's Syntax error
                LDA     GPPUT
                BEQ     GOPGIN
                JSR     CHKRNG         ; PUT's far corner on the screen
GOPGIN:         MOVW    GPROWS, RDI
                MOVW    RCL, GPCX
                MOVW    RDL, GPCY
                JSR     MAPXYC
                LDA     RAL            ; the action; RBL/RBH the bits, RSI the data
                JSR     PGINIT
; PGLOOP: each row NREAD or NWRITE, then DOWNC.
PGLOOP:         LDA     GPPUT
                BNE     :+
                JSR     NREAD
                BRA     @d
:               JSR     NWRITE
@d:             JSR     DOWNC
                DECW    GPROWS
                LDA     GPROWS
                ORA     GPROWS + 1
                BNE     PGLOOP
                LDA     GPCPAT         ; (OO-1) the attribute's pattern back
                STA     CPAT
                JMP     GX_W1BACK

GPUTX:          RTS

; --- DRAW's drawing (ADVGRP.ASM 1254) ---------------------------------------------------------

; DRWOP: from P3's DRAWP (p3/draw.s), Y the operation:
;   0  the start: PIXSIZ (SCREEN 0: Illegal function call, before the
;      string is read, the source's DRAW); out BX and DX GTASPC's pair, RAL
;      DRWSCL, RAH DRWANG, RCL TA's state (OO-1)
;   1  a relative move, BX and DX: GTABSC, then 2
;   2  DRWABS: CX, DX, A DRWFLG (bit 7 B: no line; bit 6 N: the cursor
;      stays); the line drawn as LINE's is (DOGRPH's clipping: the owner's
;      G11; DRWABS's SCALXY left out)
;   3  C: A the colour, SETATR's (ATRBYT)
;   4  P (OO-1): RCL the paint, RCH the border, BX the queue's end: the
;      paint becomes the drawing colour (ATRBYT), then PAINT's fill at the
;      cursor (none off the screen), the queue with no garbage collection
;   5  RAL DRWSCL, RAH DRWANG, RCL TA's state kept here (GRPRST clears them)
DRWOP:          CPY     #1
                BCC     DRW0
                BEQ     DRW1
                CPY     #3
                BCC     DRW2
                JEQ     DRW3
                CPY     #4
                JEQ     DRW4
                LDA     RAL            ; 5
                STA     DRWSCL
                LDA     RAH
                STA     DRWANG
                LDA     RCL
                STA     DRWTA
                RTS

DRW0:           JSR     PIXSIZ
                BNE     :+
                JMP     A_FCERR
:               LDA     ATRBYT         ; 7e4: CPAT ATRBYT's (a tiled PAINT broken off)
                JSR     SETATR
                JSR     GTASPC
                LDA     DRWSCL
                STA     RAL
                LDA     DRWANG
                STA     RAH
                LDA     DRWTA
                STA     RCL
                RTS

DRW1:           PHA
                JSR     GTABSC
                BRA     DRW2P

DRW2:           PHA                    ; 7e4: an absolute M, VIEW SCREEN's offset off
                JSR     VSOFF
DRW2P:          PLA
DRWABS:         STA     DRWFLG2
                BIT     DRWFLG2        ; B: just the position
                BMI     DSTPOS
                PSHW    RCL
                PSHW    RDL
                JSR     CLINE2
                JSR     GX_W1BACK      ; (OO-1)
                PULW    RDL
                PULW    RCL
DSTPOS:         BIT     DRWFLG2        ; N: the cursor stays
                BVS     DNSTOR
                MOVW    GRPACX, RCL
                MOVW    GRPACY, RDL
DNSTOR:         RTS

DRW3:           JSR     SETATR
                STA     ATRBYT
                RTS

DRW4:           STZ     TILEF          ; 7e4: no tile
                LDA     RCL            ; the paint: the colour from now
                JSR     SETATR
                STA     ATRBYT
                LDA     RCH
                JSR     PNTINI
                LDA     RBL            ; the queue, no collection
                LDX     RBH
                LDY     #1
                JSR     INTQUE
                MOVW    RCL, GRPACX
                MOVW    RDL, GRPACY
                JSR     SCALXY         ; off the screen: nothing
                BCS     :+
                RTS
:               JMP     PNTCOR

; CHKRNG (ADVGRP.ASM 1348): CX, DX on the screen (SCALXY), else Illegal
; function call.
CHKRNG:         JSR     SCALXY
                BCS     :+
                JMP     A_FCERR
:               RTS

; PTILE (7e4): the FAC's string the tile: 1-64 bytes, else Illegal function
; call; copied to TXBUF (TLEN its bytes), TILEF set.
PTILE:          JSR     A_FREFAC       ; BX: the descriptor
                LDA     (RBL)
                BEQ     PTFC
                CMP     #65
                BCS     PTFC
                STA     TLEN
                JSR     PSTR
@c:             LDA     (PTR),Y
                STA     TXBUF,Y
                INY
                CPY     TLEN
                BNE     @c
                LDA     #$80
                STA     TILEF
                STZ     TBG            ; the background CHR$(0) unless one is given (the
                INC     TBGF           ; owner's answer 13)
                RTS

PTFC:           JMP     A_FCERR

; PSTR: PTR the string's text (BX its descriptor), Y 0.
PSTR:           LDY     #1
                LDA     (RBL),Y
                STA     PTR
                INY
                LDA     (RBL),Y
                STA     PTR + 1
                LDY     #0
                RTS

; PBACK (7e4): the FAC the background, a string (else Type mismatch): its
; first byte TBG ("" none: the default's CHR$(0)).
PBACK:          JSR     A_FRESTR
                LDA     (RBL)
                BEQ     PRX
                JSR     PSTR
                LDA     (PTR)
                STA     TBG
PRX:            RTS

; PREFU (7e4): a tile refused (Illegal function call) if three of its bytes
; in a row, or all of them, are the background's (the IBM manual's p. 243;
; the default CHR$(0)'s too, the owner's answer 13).
PREFU:          LDY     #0
                LDX     #0             ; the run of tile bytes equal to it
@r:             LDA     TXBUF,Y
                CMP     TBG
                BEQ     :+
                LDX     #$FF
:               INX
                CPX     #3
                BCS     PTFC
                INY
                CPY     TLEN
                BNE     @r
                CPX     TLEN           ; a tile wholly the background
                BEQ     PTFC
                RTS

.rodata

GFUNTB:         .byte   OR_TK, AND_TK, PRESET_TK, PSET_TK, XOR_TK ; PUT's actions, 0-4

; DRWTAB (ADVGRP.ASM 1115): the letter (bit 7: a number taken), its routine.
DRWTAB:         .byte   'U' + $80
                .addr   DRUP
                .byte   'D' + $80
                .addr   DRDOWN
                .byte   'L' + $80
                .addr   DRLEFT
                .byte   'R' + $80
                .addr   DRIGHT
                .byte   'M'
                .addr   DMOVE
                .byte   'E' + $80
                .addr   DRWEEE
                .byte   'F' + $80
                .addr   DRWFFF
                .byte   'G' + $80
                .addr   DRWGGG
                .byte   'H' + $80
                .addr   DRWHHH
                .byte   'A' + $80
                .addr   DANGLE
                .byte   'B'
                .addr   DNOPLT
                .byte   'N'
                .addr   DNOMOV
                .byte   'X'
                .addr   MCLXEQ
                .byte   'C' + $80
                .addr   DCOLR
                .byte   'S' + $80
                .addr   DSCALE
                .byte   'T'                    ; (OO-1, the manual's: TA)
                .addr   DTURN
                .byte   'P'                    ; (OO-1, the manual's: P)
                .addr   DPAINT
                .byte   0

.data

CFG:            .res    1              ; the mode's foreground (in)
CPIX:           .res    1              ; PIXSIZ (in)
CASP:           .res    2              ; GTASPC's aspect (in)
CINV:           .res    2              ;   and its inverse
CRAD:           .res    2              ; the radius (the source's GXPOS)
CATR:           .res    1              ; the colour
CNPNTS:         .res    2              ; the points an octant
CSTCNT:         .res    2              ; the start's count
CENCNT:         .res    2              ; the end's
CLINEF:         .res    1              ; bit 0: a line from the start, bit 7 from the end
CPLOTF:         .res    1              ; 0: plot between start and end; $FF: outside
CSCLXY:         .res    1              ; 1: scaling x (an aspect over 1)
CGF:            .res    1              ; CGTCNT's flag for CLINEF
GAPUT:          .res    1              ; 7e3: GET 0, PUT 1 (in)
GAPIX:          .res    1              ;   PIXSIZ (in)
GAX:            .res    2              ;   the corner (in)
GAY:            .res    2
GABX:           .res    2              ;   GET's pixels a row (in)
.assert GARW = GABT + 2, error, "GPUTA's header: the bits, then the rows"
GABT:           .res    2              ;   the bits a row
GARW:           .res    2              ;   the rows
GAD:            .res    2              ;   the array's data
GAE:            .res    2              ;   the byte past its end
GAACT:          .res    1              ;   PUT's action

DRWFLG:         .res    1              ; bit 7: B, bit 6: N (the next move's)
DRWSCL2:        .res    1              ; S (0: none), P5's at each DRAW
DRWANG2:        .res    1              ; A
DTAON:          .res    1              ; 1: TA's turn (OO-1)
DASP:           .res    2              ; GTASPC's aspect x 256
DINV:           .res    2              ;   and its inverse
CSCLXY2:        .res    1              ; 1: the aspect past 1
GSCL:           .res    1              ; GOSCAL's fraction (CL)
TSIN:           .res    4              ; (OO-1) TA's sine, single
TCOS:           .res    4              ;   its cosine
TSAX:           .res    4              ;   the sine x the aspect
TSI:            .res    4              ;   x 1/the aspect
TX:             .res    2              ; TATURN's x and y
TY:             .res    2
TXN:            .res    2              ;   the new x

PDIREC:         .res    1              ; PAINT: the way, $40 down, $C0 up
SKPCNT:         .res    2              ;   SCANR's skip count left
MOVCNT:         .res    2              ;   its run's count
RTPROG:         .res    1              ;   the right scan changed a pixel
LFPROG:         .res    1              ;   the left scan
QX:             .res    2              ;   an entry's x
QDIR:           .res    1              ;   and its way
QW1:            .res    1              ;   bit 7: block 1 put in W1 for it
QTOP:           .res    2              ; the queue: its end (FRETOP, or a cap)
QUELEN:         .res    2              ;   its size
PSNLEN:         .res    2              ;   its length now
QPTRS:
QUEINP:         .res    2              ;   where an entry goes
QUEOUT:         .res    2              ;   where one is taken
DRWFLG2:        .res    1              ; DRAW: DRWABS's B and N (DRWOP 2)
DRWSCL:         .res    1              ;   S (0 none: GRPRST's)
DRWANG:         .res    1              ;   A
DRWTA:          .res    1              ;   1: TA's turn (OO-1)
GPPUT:          .res    1              ; 7e3: GET 0, PUT 1 (the source's PUTFLG)
GPCX:           .res    2              ;   the corner, MAPXYC's
GPCY:           .res    2
GPROWS:         .res    2              ;   the rows left
