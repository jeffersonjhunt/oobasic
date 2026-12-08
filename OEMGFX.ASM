; OEMGFX.ASM @@HEADER@@ pieces: 816/gfx.s(own), p1/window.s(own), p3/vpal.s(own), p5/gfx.s(own), p5/gfxoem.s(own), p5/seed.s(own), p8/far5.s(own), p8/home.s

.include "OOBASIC.INC"
.include "os.inc"
.smart

.export CBANK, CIRCLE, CPAT, CSAV, DOWNC, DOWNV, DRAW, DSBYTE, DSINFO, DSP816, DSR816, ERDEVP, FETCHC, G8BACK
.export G8CGA, G8DS, GCLS, GCOLOR, GETFBC, GGRP, GMODE, GMODEV, GMX, GPCPAT, GRPSIZ, GTASPC, GVIEW, GVWGET
.export GX_W1BACK, HFINI, HGONE4, HREADY, LEFTC, LEFTV, LSTYL, MAPABS, MAPXYC, NEWBNK, NREAD, NSETCX, NWRITE
.export PAINT, PCSX, PGINIT, PIXSIZ, PNTINI, PNX, PNY, PRESET, PSET, PSTOR, READC, REMAP, RIGHTC, RIGHTV
.export SCALXY, SCANL, SCANR, SETATR, SETC, STOREC, TBG, TBGF, TDOWNC, TILEF, TLEN, TROWS, TSET, TUPC, VCOLOR
.export VIEW, VWMX, VWRSTW, VWSX, VWSY, WINDOW, WINRAD, WINRSC, WINXY, WPNT
.import ADVERR, ATRBYT, A_FCERR, A_OSX, A_VCOLOR, A_WINRSC, BOXLIN, B_CIRCP, B_DSINFO, B_G8BACK, B_GVIEW
.import B_GVWGET, B_PAINTP, B_PRSETP, B_PSETP, B_XFUNP, CGA16, CHRGTR, DOBOXF, DRAWP, DSB816, DSBSV, DSCTMP
.import DSDIR, DSEGZ, DSO, DSV, ERDVGT, ERDVLN, ERDVOL, FADDS, FCERR, FCOMP, FDIVS, FINIH, FLT, FMULS, FRCINT
.import FRCSNG, FRMEVL, FSUBS, G8ARG, G8K, G8N, G8SC, GETBYT, GETIN2, GFLG, GONE4, GRPACX, GRPINI, GSH, GSM
.import GSTG, GXPOS, GYPOS, MAKINT, MOVFR, MOVRF, OSA, OSF, OSR, OSY, OVERR, PALB, POPR, PUSHF, PUTNEW, READY
.import SCPAGP, SCRMOD, SNERR, STRINI, SYNCHR, TOPS, TXBUF, TXSYNC, VBLK

DSR             = DBUFF + 23           ; p5/seed.s's DSGXY: the byte in the row
; W's layout (offsets): the corners, the axes (v0, s, o each), the viewport.
WC              = 0                    ; x1, y1, x2, y2 (4 bytes each)
WAX0            = 16                   ; x's v0, s, o; y's 12 on
WMX             = 40                   ; the viewport's last x, y, VIEW SCREEN's x, y (7e5: words)
WSX             = WMX + 4
WT              = 48                   ; WAXIS's span
WTX             = 52                   ; WINXY's x and y
WTY             = 56
WEND            = WTY + 4
WN2             = WFL                  ; (T7) PMAP's n
WK              = W + WTX              ; (T7) WAXIS's: WTX free then
WV              = W + WTX + 1
WB              = W + WTX + 2
WCX             = W + WT               ; (T7) WINXY's cursor: WT free then
WCY             = W + WT + 2
WPX             = W + WTX              ; (T7) after WTX is read
; 7e3: GET and PUT's row state, and DEF SEG's, in zero page: the floating
; point's scratch from DBUFF, which nothing uses while a statement draws or
; a PEEK runs (CIRCLE's too, p5/advgrp.s's CZ: never at once).
GPACT           = DBUFF                ; the action (PGINIT)
GOU             = DBUFF + 3            ;   a pixel's bits (3, 1)
GOUB            = DBUFF + 4            ;   a byte's complement ($33, $FF)
GPPN            = DBUFF + 5            ;   PIXSIZ
GPBYT           = DBUFF + 6            ;   the array's bytes a row
GPNB            = DBUFF + 7            ;   the byte path's CGA bytes a row
GPN0            = DBUFF + 8            ;   the pixels after them a row
GPN             = DBUFF + 10           ;   the pixels left
GPI             = DBUFF + 12           ;   the buffer's place
GPBB            = DBUFF + 13           ;   the byte being packed or unpacked
GPBN            = DBUFF + 14           ;   its bits so far, or left
GPV             = DBUFF + 15           ;   a pixel's bits
GOLD            = DBUFF + 16           ;   the pixel's old value (READC)
GOT             = DBUFF + 17           ;   TNIB's and GBRD's scratch
GOT2            = DBUFF + 18
GDN             = DBUFF + 19           ;   GBRD's and GBWR's bytes left
GTW             = DBUFF + 20           ;   GBWR: SCREEN 2's twin row's pointer
GTWD            = DBUFF + 22           ;   nonzero once GBWR has written the twin
.assert GTWD < FBPTR, error, "GET and PUT's zero page past the floating point's scratch"

; LDH v: A (low) and X (high) a far word.
.macro  LDH     v
                LDA     f:v + 1
                TAX
                LDA     f:v
.endmacro

.code

;@@ p1/window.s
; WINDOW's map, PMAP and POINT(2) and (3), in block P1 (hw/oodos.md, "The
; plan, phase 7": 7e4; the space plan's answer 6: the math block): the
; OO-1's, written from the IBM manual (pp. 256-260, 370-374), the source
; having no code for them (GWSTS.ASM's WINDOW and PMAP fall into ADVERR).
;
;   WINSET  WINDOW, from the home block's stub (p8/far5.s): A bit 7 corners
;           given, bit 6 SCREEN; the four corners singles in the pseudo-
;           registers, x1 RDL-RBH, y1 RAL-RCH, x2 RSI-RDI, y2 RBP-PTR (each
;           in memory order). Not a graphics mode (GFLG bit 0): Illegal
;           function call. No corners: the window ended. Else each pair
;           sorted (x1 = x2 or y1 = y2 Illegal function call), GFLG's bits 7
;           (a window) and 6 (WINDOW SCREEN) set, the viewport asked of P5
;           (GVWGET), and the map made (WINRSC)
;   WINRSC  the map for a viewport (from P5's GVIEW, or WINSET): RDL/RDH its
;           last x, RBL/RBH its last y, RAL/RAH and RCL/RCH VIEW SCREEN's
;           offset (7e5: y a word, past 255)
;   WINXY   a world point to the viewport's: x in BXDX, y in the FAC
;           (singles), A bit 7 STEP (the cursor, RCL/RCH and RSI, mapped back
;           and the point added), out CX, DX; Overflow past 32,767
;   PMAPP   PMAP(x,n), from the home block's ERDEVP: x in BXDX, A n; the
;           value in the FAC
;   WPNT    POINT(2) and (3), from P5's POINTP: A 0 x, 1 y, RCL/RCH the
;           cursor's; the world value in the FAC
;   WINRAD  CIRCLE's radius under a window, from P3's CIRCA: the FAC's x
;           the x scale, to the nearest integer in DX
;
; The map, each axis: p = FRCINT((v - v0) x s), s = (the viewport's last) /
; (v2 - v1), v0 = v1, but for y without SCREEN (y up: v0 = y2, s negated);
; the cursor stays physical (the owner's answer 7). Back: v = (p - o) / s,
; o = -(v0 x s), the more accurate of the forms compared (the owner's answer
; 11; hw/oodos.md, 7e4 as built). PMAP 0 and 1, and POINT(0) and (1), are
; absolute under VIEW SCREEN: its offset added, as PMAP 2 and 3 take it off.
;@@

; WAXB: Y A's axis's place (0 x, 1 y).
WAXB:           LDY     #WAX0
                CMP     #0
                BEQ     WSRTS
                LDY     #WAX0 + 12
WSRTS:          RTS

WINSET:         STA     WFL            ; (review trim T1: checked and sorted by P8)
                LDA     GFLG
                AND     #$3F
                ORA     WFL
                STA     GFLG
                BPL     WSRTS          ; WINDOW alone: ended
                LDX     #15
@m:             LDA     RDL,X
                STA     W + WC,X
                DEX
                BPL     @m
                LDA     KRPB           ; (GW4: the block ran over $0E, RBPB: FOUT's powers' bank, bank A, back)
                STA     RBPB
                JSL     B_GVWGET
WINRSC:         LDX     #7             ; (7e5: P5's GVWGET, four words)
@v:             LDA     RDL,X
                STA     W + WMX,X
                DEX
                BPL     @v
                LDX     #0
                JSR     WAXIS
                LDX     #1
                ; (on into WAXIS)

; WAXIS: X the axis (0 x, 1 y): its v0, s and o.
WAXIS:          STX     WAX
                TXA
                ASL     A
                ASL     A
                STA     WK             ; the corners' offset: 0, 4
                CLC
                ADC     #8
                TAY
                JSR     LDR            ; v2
                LDY     WK
                JSR     LDF            ; v1
                JSR     FSUBS          ; v2 - v1
                LDY     #WT
                JSR     STF
                LDA     WAX
                BNE     @y
                MOVW    RDL, W + WMX
                BRA     @n
@y:             MOVW    RDL, W + WMX + 2
@n:             JSR     FLT            ; the viewport's last
                JSR     MOVRF
                LDY     #WT
                JSR     LDF
                JSR     FDIVS          ; s
                LDY     WK             ; v0: v1
                LDA     WAX
                BEQ     @p
                BIT     GFLG
                BVS     @p             ; WINDOW SCREEN: y down
                LDA     FACM1          ; y up: s negated, v0 y2
                EOR     #$80
                STA     FACM1
                TYA
                ORA     #8
                TAY
@p:             STY     WV
                LDA     WAX
                JSR     WAXB
                STY     WB
                INY
                INY
                INY
                INY
                JSR     STF            ; s (the FAC kept)
                LDY     WV
                JSR     LDR            ; v0
                LDY     WB             ; (T2) v0 to its place
                LDX     #RDL
                JSR     Z2W
                JSR     FMULS
                LDA     FACM1          ; o = -(v0 x s)
                EOR     #$80
                STA     FACM1
                LDA     WB
                CLC
                ADC     #8
                TAY
                JMP     STF

WINXY:          STA     WFL
                LDY     #WTX
                LDX     #RDL
                JSR     Z2W            ; x
                LDY     #WTY
                JSR     STF            ; y
                MOVW    WCX, RCL
                MOVW    WCY, RSI
                BIT     WFL
                BPL     @m
                MOVW    RDL, WCX       ; STEP: the cursor mapped back, the step added
                LDA     #0
                JSR     WINV
                LDY     #WTX
                JSR     WADD
                MOVW    RDL, WCY
                LDA     #1
                JSR     WINV
                LDY     #WTY
                JSR     WADD
@m:             LDY     #WTX
                JSR     LDF
                LDA     #0
                JSR     WFWD
                MOVW    WPX, RBL
                LDY     #WTY
                JSR     LDF
                LDA     #1
                JSR     WFWD
                MOVW    RDL, RBL
                MOVW    RCL, WPX
                RTS

; WADD: W + Y's single plus the FAC, back there.
WADD:           PHY
                JSR     LDR
                JSR     FADDS
                PLY
                ; (on into STF)

; STF: the FAC to W + Y; LDF: W + Y to the FAC (a single); LDR: to BXDX;
; W2Z, Z2W: 4 bytes between W + Y and zero page X on. Y past them.
STF:            LDX     #FACLO
Z2W:            LDA     #4
                STA     WN
@l:             LDA     0,X
                STA     W,Y
                INX
                INY
                DEC     WN
                BNE     @l
                RTS

LDF:            LDA     #VT_SNG
                STA     VALTYP
                LDX     #FACLO
                BRA     W2Z

LDR:            LDX     #RDL
W2Z:            LDA     #4
                STA     WN
@l:             LDA     W,Y
                STA     0,X
                INX
                INY
                DEC     WN
                BNE     @l
                RTS

; WFWD: A the axis, the FAC v: BX = FRCINT((v - v0) x s).
WFWD:           JSR     WAXB
                JSR     LDR            ; v0
                PHY
                JSR     FSUBS          ; v0 - v
                PLY
                JSR     LDR            ; s
                JSR     FMULS
                LDA     FACM1          ; (v - v0) x s
                EOR     #$80
                STA     FACM1
                JMP     FRCINT

; WINV: A the axis, DX p: the FAC = (p - o) / s. WPNT (T4) falls in.
WPNT:           LDX     RCL
                STX     RDL
                LDX     RCH
                STX     RDH
WINV:           STA     WAX
                JSR     FLT
                JSR     MOVRF          ; p
                LDA     WAX
                JSR     WAXB
                TYA
                CLC
                ADC     #8
                TAY
                JSR     LDF            ; o
                JSR     FSUBS          ; p - o
                JSR     MOVRF
                LDA     WAX
                JSR     WAXB
                INY
                INY
                INY
                INY
                JSR     LDF            ; s
                JMP     FDIVS

PMAPP:          STA     WN2            ; (T6: the mode and n checked by P8)
                JSR     MOVFR
                LDA     #VT_SNG
                STA     VALTYP
                LDA     WN2
                CMP     #2
                BCS     @inv
                BIT     GFLG           ; 0, 1: no window, the integer
                BMI     :+
                JMP     FRCINT
:               JSR     WFWD           ; (A the axis)
                LDA     WN2            ; + VIEW SCREEN's offset (T3)
                ASL     A
                TAX
                CLC
                LDA     RBL
                ADC     W + WSX,X
                STA     RBL
                LDA     RBH
                ADC     W + WSX + 1,X
                STA     RBH
                BVS     WOV            ; (review round 1, F2: past 32,767 Overflow)
                JMP     MAKINT
@inv:           JSR     FRCINT         ; 2, 3: the integer physical point
                MOVW    RDL, RBL
                BIT     GFLG
                BMI     :+
                JMP     FLT            ; no window: as a single
:               LDA     WN2
                AND     #1
                ASL     A
                TAX
                SEC
                LDA     RDL
                SBC     W + WSX,X
                STA     RDL
                LDA     RDH
                SBC     W + WSX + 1,X
                STA     RDH
                BVS     WOV
                LDA     WN2
                AND     #1
                JMP     WINV

WOV:            JMP     OVERR

WINRAD:         LDY     #WAX0 + 4      ; x's s
                JSR     LDR
                JSR     FMULS
                JMP     FRCINT         ; (T5: BX; P3 takes it)

;@@ p3/vpal.s
; The palette's writes, in block P3 (hw/oodos.md, "The plan, phase 7": 7e5,
; U1; the space plan's reserve (a), planned from the start by the owner's
; answer 8 to the 7e5 plan): the OEM's, the project's own, moved from P5's
; p5/gfx.s for P5's room. They are function 83's card-to-card copies and
; writes (no W1: nothing of OOLIB's), so P5 far calls them with the
; palette's card page in the pseudo-registers, and the mode's colours stay
; P5's (GGRP, PALOFS). Named after p3/trptst.s, so P3's other entries keep
; their places in the jump table.
;
;   VPAL     A the operation, RCL/RCH a palette's card page (4 pages, 256
;            entries of 2 bytes):
;            0  entry 0 the console's entry RDL (a CGA colour, 0-15): the
;               backdrop behind every transparent pixel (BACKG)
;            1  GW-BASIC's palette's first use (7e1's answer 10): the
;               console's 512 bytes copied in, then its groups' entries
;               (17-19 SCREEN 1's palette 0: the console's 2, 4 and 6; 33-35
;               palette 1: 3, 5 and 7; 49 SCREEN 2's: 15) from its CGA ones
;            2  (U3) SCREEN 10's own palette's first use (the owner's answer
;               2 to the 7e5 plan): entries 0-15 the console's CGA colours,
;               16-255 the OO-1's 6 x 8 x 5 set, entry 16 + 40r + 5g + b with
;               r 0-5, g 0-7 and b 0-4 each spread over the levels 0-15
;               ((v x 15 + n / 2) / n, n the top of its range): 16 black, 255
;               white. Fixed: there is no PALETTE (dropped, the IBM spec's G13)
;   VCOLOR   COLOR's graphics part, from P5's GCOLOR: A the parameters'
;            count, RAL the mode (P5's GMODEV), RDL the background (RDH 0:
;            not given), RBL the palette (RBH 0: not given), RCL/RCH the
;            mode's palette. SCREEN 1 (the PC's COLOR [background]
;            [,palette]: two at most, none changes nothing, the IBM
;            manual's pp. 43-44): the background's low 4 bits to entry 0
;            (VPAL 0's); A the palette's group, 1 for an even one, 2 for an
;            odd (0: none given). Carry set (Illegal function call) for a
;            third parameter and in SCREEN 2. 7e5: SCREEN 10 and 11 COLOR
;            [background] (the owner's answer 3), a second parameter Illegal
;            function call; A 0; SCREEN 12 as SCREEN 2. 7g: SCREEN 13 as
;            SCREEN 10 (COLOR [background])
;@@

VBACK:          JSL     B_G8BACK
                RTS

VCOLOR:         LDX     RAL
                LDY     #3             ; SCREEN 1: two parameters at most (7e1)
                CPX     #1
                BEQ     @ok
                DEY                    ; 7e5: SCREEN 10 and 11, one
                CPX     #3
                BCC     @fc            ; SCREEN 2
                CPX     #5
                BEQ     @fc            ; SCREEN 12 (7g: 13, mode 6, as 10 and 11)
@ok:            STY     T0
                CMP     T0             ; one too many: the manual's form has two
                BCS     @fc
                LDA     RDH
                BEQ     @pal
                LDA     RDL
                AND     #$0F
                JSR     VBACK
@pal:           LDA     RBH            ; even: group 1; odd: 2; none: 0
                BEQ     @x
                LDA     RBL
                AND     #1
                INC     A
@x:             CLC
                RTS
@fc:            SEC
                RTS

;@@ p8/far5.s
; The graphics statements' stubs, in the home block (the project's own;
; 7e1, hw/oodos.md, "The plan, phase 7"). Each far calls its routine in
; block P5 (p5/gengrp.s) in screen mode, and is Advanced Feature in console
; mode, as it was (7d's answer 7: a serial terminal has no card memory
; GW-BASIC set up). LINE's is p8/gwmain.s's (LINE INPUT's too).
;
;   PSET PRESET   GENGRP.ASM's
;   CIRCLE        ADVGRP.ASM's (7e2): P5's CIRCP, which parses it in P3
;   PAINT         ADVGRP.ASM's (7e2): P5's PAINTP
;   DRAW          ADVGRP.ASM's (7e2): P3's DRAWP (its drawing P5's DRWOP)
;   VIEW WINDOW   the OO-1's (7e4; the source's are Advanced Feature):
;                 P5's GVIEW, P1's WINSET
;@@

PSET:           BIT     SCRMOD
                BPL     ADV
                JSL     B_PSETP
                RTS

PRESET:         BIT     SCRMOD
                BPL     ADV
                JSL     B_PRSETP
                RTS

CIRCLE:         BIT     SCRMOD
                BPL     ADV
                JSL     B_CIRCP
                RTS

PAINT:          BIT     SCRMOD
                BPL     ADV
                JSR     TXSYNC         ; 7e4: TXBUF emptied, for a tile (7e3's answer 3)
                JSL     B_PAINTP
                RTS

DRAW:           BIT     SCRMOD
                BPL     ADV
                JSR     DRAWP
                RTS

ADV:            JMP     ADVERR

; VIEW (7e4; the IBM manual's pp. 357-360): VIEW [[SCREEN](x1,y1)-(x2,y2)
; [,[fill][,[border]]]], each coordinate an integer (GETIN2: rounded), the
; colours 0-255 (GETBYT); no STEP (Syntax error at the "("). VIEW SCREEN
; alone is VIEW alone, the whole screen (OO-1: the manual's brackets, the
; owner's answer 7, E6). The parse is kept in this block's RAM (a statement
; never re-enters it), then checked: a graphics mode (P5's DSINFO: GMODEV),
; each corner on the screen (0 to 319 or 639, 0 to 199; 7e5: to the mode's
; last x and y, DSINFO's RDI and RBP), x1 <> x2 and y1 <>
; y2, else Illegal function call; the corners sorted. Then one far call to
; P5's GVIEW (p5/gfx.s), which draws: A the flags (bit 7 corners, 6
; SCREEN, 5 a fill, 4 a border), RSI on the viewport's corner (2 bytes and
; 2), its last x and y from the corner (2 and 2), the fill and the border
; (T0, T1: 7e5's words);
; the border box (x1 - 1, y1 - 1)-(x2 + 1, y2 + 1) in RCL/RCH, RDL/RDH,
; RBL/RBH, RAL/RAH.
VIEW:           BIT     SCRMOD
                BPL     ADV
                STZ     VWF
                JSR     VEND
                BEQ     @call          ; VIEW alone
                LDX     #$80
                CMP     #SCREEN_TK
                BNE     :+
                JSR     CHRGTR
                BEQ     @call          ; VIEW SCREEN alone
                LDX     #$C0
:               STX     VWF
                JSR     VPAIR          ; (x1,y1)
                MOVW    VX1, VX2
                MOVW    VY1, VY2
                JSR     SYNCHR
                .byte   MINUTK
                JSR     VPAIR          ; (x2,y2)
                JSR     VEND
                BEQ     @call
                JSR     SYNCHR
                .byte   ','
                CMP     #','
                BEQ     @nf            ; no fill
                JSR     GETBYT
                STA     VFIL
                LDA     #$20
                TSB     VWF
                JSR     VEND
                BEQ     @call
@nf:            JSR     SYNCHR
                .byte   ','
                JSR     GETBYT
                STA     VBRD
                LDA     #$10
                TSB     VWF
@call:          JSL     B_DSINFO         ; A: the mode
                TAX
                BNE     :+
                JMP     FCERR          ; SCREEN 0
:               BIT     VWF
                BMI     :+
                JMP     @go            ; no corners
:
                MOVW    VLIM, RDI      ; x: 0 to the mode's last (7e5: DSINFO's)
                LDX     #VX1 - VX1
                JSR     VCHK
                LDX     #VX2 - VX1
                JSR     VCHK
                MOVW    VLIM, RBP      ; y: 0 to the mode's last
                LDX     #VY1 - VX1
                JSR     VCHK
                LDX     #VY2 - VX1
                JSR     VCHK
                LDX     #VX1 - VX1     ; sorted, each pair unequal
                JSR     VSORT
                LDX     #VY1 - VX1
                JSR     VSORT
                MOVW    RSI, VX1       ; the viewport: the corner, the last x and y
                MOVW    RSI + 2, VY1
                SEC
                LDA     VX2
                SBC     VX1
                STA     RSI + 4
                LDA     VX2 + 1
                SBC     VX1 + 1
                STA     RSI + 5
                SEC
                LDA     VY2
                SBC     VY1
                STA     RSI + 6
                LDA     VY2 + 1
                SBC     VY1 + 1
                STA     RSI + 7
                LDA     VFIL
                STA     RSI + 8
                LDA     VBRD
                STA     RSI + 9
                SEC                    ; the border box
                LDA     VX1
                SBC     #1
                STA     RCL
                LDA     VX1 + 1
                SBC     #0
                STA     RCH
                SEC
                LDA     VY1
                SBC     #1
                STA     RDL
                LDA     VY1 + 1
                SBC     #0
                STA     RDH
                CLC
                LDA     VX2
                ADC     #1
                STA     RBL
                LDA     VX2 + 1
                ADC     #0
                STA     RBH
                CLC
                LDA     VY2
                ADC     #1
                STA     RAL
                LDA     VY2 + 1
                ADC     #0
                STA     RAH
@go:            LDA     VWF
                JSL     B_GVIEW
                RTS

; VCHK: the corner word at VX1 + X no more than VLIM (unsigned: a negative
; one is past it), else Illegal function call.
VCHK:           LDA     VLIM
                CMP     VX1,X
                LDA     VLIM + 1
                SBC     VX1 + 1,X
                BCC     VFC
                RTS

; VSORT: the pair at VX1 + X and VX2 + X sorted; equal, Illegal function call.
VSORT:          LDA     VX2,X
                CMP     VX1,X
                LDA     VX2 + 1,X
                SBC     VX1 + 1,X
                BCS     @s
                LDY     #2             ; swapped
@w:             LDA     VX1,X
                PHA
                LDA     VX2,X
                STA     VX1,X
                PLA
                STA     VX2,X
                INX
                DEY
                BNE     @w
                RTS
@s:             LDA     VX2,X
                CMP     VX1,X
                BNE     @x
                LDA     VX2 + 1,X
                CMP     VX1 + 1,X
                BEQ     VFC
@x:             RTS

VFC:            JMP     FCERR

; VPAIR: "(x,y)": VX2 x, VY2 y (the last pair's; the first copied by the
; caller). VEND: Z at the statement's end, A the character.
VPAIR:          JSR     SYNCHR
                .byte   '('
                JSR     GETIN2
                MOVW    VX2, RDL
                JSR     SYNCHR
                .byte   ','
                JSR     GETIN2
                MOVW    VY2, RDL
                JSR     SYNCHR
                .byte   ')'
VEND:           DECW    TXTPTR
                JMP     CHRGTR

; WINDOW (7e4; the IBM manual's pp. 370-374): WINDOW [[SCREEN](x1,y1)-
; (x2,y2)], each coordinate a single (FRMEVL, FRCSNG), kept in this block's
; RAM; then one far call to P1's WINSET (p1/window.s), which checks the
; mode and the corners: A the flags (bit 7 corners, 6 SCREEN), x1, y1, x2
; and y2 in the pseudo-registers, 4 bytes each from RDL.
WINDOW:         BIT     SCRMOD
                BMI     :+
                JMP     ADVERR
:               STZ     VWF
                JSR     VEND
                BEQ     @call          ; WINDOW alone
                LDX     #$80
                CMP     #SCREEN_TK
                BNE     :+
                JSR     CHRGTR
                LDX     #$C0
:               STX     VWF
                JSR     SYNCHR
                .byte   '('
                LDY     #0
                JSR     WSNG           ; x1
                JSR     SYNCHR
                .byte   ','
                LDY     #4
                JSR     WSNG           ; y1
                JSR     SYNCHR
                .byte   ')'
                JSR     SYNCHR
                .byte   MINUTK
                JSR     SYNCHR
                .byte   '('
                LDY     #8
                JSR     WSNG           ; x2
                JSR     SYNCHR
                .byte   ','
                LDY     #12
                JSR     WSNG           ; y2
                JSR     SYNCHR
                .byte   ')'
                JSR     WMODE          ; (T1: P1's checks, here)
                LDX     #0
                JSR     WSRT           ; x
                LDX     #4
                JSR     WSRT           ; y
                LDX     #15
@c:             LDA     WCRN,X
                STA     RDL,X
                DEX
                BPL     @c
                BRA     @go
@call:          JSR     WMODE
@go:            LDA     VWF
                JSR     WINSET
                RTS

WMODE:          LDA     GFLG           ; not a graphics mode
                LSR     A
                BCS     :+
                JMP     FCERR
:               RTS

; WSRT: WCRN + X and WCRN + 8 + X sorted; equal, Illegal function call.
WSRT:           PHX
                TXA
                TAY
                LDX     #0
@l:             LDA     WCRN,Y
                STA     RDL,X
                LDA     WCRN + 8,Y
                STA     FACLO,X
                INX
                INY
                CPX     #4
                BNE     @l
                LDA     #VT_SNG
                STA     VALTYP
                JSR     FCOMP          ; 1: the second the greater
                PLX
                CMP     #0
                BNE     :+
                JMP     FCERR
:               BPL     @x
                LDY     #4
@w:             LDA     WCRN,X
                PHA
                LDA     WCRN + 8,X
                STA     WCRN,X
                PLA
                STA     WCRN + 8,X
                INX
                DEY
                BNE     @w
@x:             RTS

; WSNG: a single, to WCRN + Y.
WSNG:           PHY
                JSR     FRMEVL
                JSR     FRCSNG
                PLY
                LDX     #0
@s:             LDA     FACLO,X
                STA     WCRN,Y
                INY
                INX
                CPX     #4
                BCC     @s
                RTS

;@@ p8/home.s
; The home block, P8 (hw/oodos.md, "The plan, phase 7": 7c's home block):
; its entries, and IBMRES.ASM's statement table.
;
; The home block holds code that no banked block calls: the statements the
; resident NEWSTT dispatches and the main loop. Start-up far calls it once
; (res/home.s) and never returns to the caller, so W3 holds it whenever the
; statement loop runs, and FARCALL puts it back after each far call. Code
; the blocks call stays resident. The build keeps the rule: a block links
; with the resident core's exports alone, and only the resident core and
; this block see the home block's entries (homent.inc, tools/gwgen.py).
;
; Resident code that ends in the main loop, from wherever W3 is (an error,
; a ^C, P2's FINI), first sets the 6502's stack back to its base, HOMSTK,
; below the outermost far call, then far calls one of these:
;
;   HREADY   READY: TOPS, STKINI's stack top, is the S it finds, the same
;            at every entry (the base less the far call's frame)
;   HGONE4   GONE4 (resident), ON ERROR's routine started from its line
;   HFINI    FINI: the program changed, its variables cleared, then MAIN
;
; STMDSP is at a fixed address, HOMTAB (gwbasic.inc), right after the
; header (home.cfg), so the resident GONE2 reads it there, in W3; STMDSX,
; the extended statements', follows it, for the resident GONE4.
;@@

HREADY:         TSX                    ; STKINI's top: the S under the far call
                STX     TOPS
                JMP     READY

HGONE4:         JMP     GONE4

HFINI:          JMP     FINIH

; ERDEVP (OO-1: the IBM manual's pp. 91-93): ERDEV or ERDEV$ in a formula
; (the resident EVALX's, TXTPTR at its $FE), read-only variables: the last
; device error's code, and its device's name. The OO-1's (the owner's answer
; 2): a device error is a physical error of OODOS's (appendix A of the
; Programmer's Guide: 1 Disk I/O, 2 Read Only, 3 File R/O, 4 Invalid Drive,
; 7 Password Error, 8 File Exists, 9 ? in Filename), which P4's PBDOS keeps
; (ERDVGT): ERDEV is its code (the high byte 0, where a PC's has the device's
; attributes), 0 before any; ERDEV$ the drive it was on, "A:" to "P:" (the
; SCB's error drive, $51), "" before any. Returns as EVAL, past the token,
; CHRGTR's flags. 7e4: and PMAP (PMAPH, below). 7f: DATE$, TIME$, PLAY(n)
; and TIMER are P7's (XFUNP, one far call, A the token, TXTPTR at it).
ERDEVP:         INCW    TXTPTR         ; the token
                LDA     (TXTPTR)
                CMP     #PMAP_XS
                BEQ     PMAPH
                CMP     #ERDEV_XS      ; 7f: not ERDEV or ERDEV$: P7's
                BEQ     :+
                CMP     #ERDEVS_XS
                BEQ     :+
                JSL     B_XFUNP
                RTS
:
                JSR     ERDVGT         ; RBL: the code
                STZ     RBH
                LDA     (TXTPTR)
                CMP     #ERDEVS_XS
                BEQ     @s
                JSR     MAKINT         ; ERDEV
                JMP     CHRGTR
@s:             LDA     RBL            ; ERDEV$: none, the null string
                BNE     @d
                LDA     #<DSEGZ
                STA     FACLO
                LDA     #>DSEGZ
                STA     FACLO+1
                LDA     #VT_STR
                STA     VALTYP
                JMP     CHRGTR
@d:
                LDA     f:ERDVLN       ; (GW3: the volume's name and its ":", 816/dos.s's ERD816; none known, "")
                JSR     STRINI
                LDA     DSCTMP+1
                STA     PTR
                LDA     DSCTMP+2
                STA     PTR+1
                LDA     f:ERDVLN
                BEQ     :++
                TAX
:               DEX                    ; its bytes, from the last
                LDA     f:ERDVOL,X
                TXY
                STA     (PTR),Y
                TXA
                BNE     :-
:               JSR     PUTNEW
                JMP     CHRGTR

; PMAPH (OO-1, 7e4; the IBM manual's pp. 256-257: the source has no PMAP
; function): PMAP(x,n), TXTPTR at its second token byte. Console mode:
; Syntax error, as it was (no graphics there: 7d's answer 7). x a single
; (FRMEVL, FRCSNG), n a byte (GETBYT: rounded, 0-255 else Illegal function
; call); then P1's PMAPP (p1/window.s) by one far call, x in BXDX and n in
; A, which leaves the value in the FAC. Returns as EVAL, CHRGTR's flags for
; what follows ")".
PMAPH:          BIT     SCRMOD
                BMI     :+
                JMP     SNERR
:               JSR     CHRGTR
                JSR     SYNCHR
                .byte   '('
                JSR     FRMEVL         ; x
                JSR     FRCSNG
                JSR     PUSHF
                JSR     SYNCHR
                .byte   ','
                JSR     GETBYT         ; n
                PHA
                JSR     SYNCHR
                .byte   ')'
                JSR     POPR           ; BXDX: x
                LDA     GFLG           ; (T6: P1's checks, here)
                LSR     A
                PLA
                BCC     PMFC
                CMP     #4
                BCS     PMFC
                JSR     PMAPP
                DECW    TXTPTR         ; the flags for what follows ")"
                JMP     CHRGTR

PMFC:           JMP     FCERR

.segment "CODEB"

;@@ 816/gfx.s
; GW-BASIC's graphics under OODOS 2.x (stage GW4: hw/future/gwbasic2.md, section 3, "Graphics: SCREEN 1, 2,
; 10-13" and "DEF SEG, PEEK, POKE, BLOAD, BSAVE"). The project's own.
;
; 1.x's graphics (P5: p5/gfx.s the modes, p5/gfxoem.s the pixels, p5/gengrp.s and p5/advgrp.s the statements) are
; kept; what they stood on, OOLIB's gxmem (card memory by pages, slot 1 in W1, function 83's port) and P3's palette
; writes, is replaced here by 2.x's video group, in bank B with P5. A mode's page is a surface of GW-BASIC's own,
; made with the mode, mapped into the aperture for good (GAP, p5/gfx.s: the pixel routines reach its bytes by a long
; pointer, p5/p5.inc's GXA) and freed with it, so at most two surfaces are the graphics' (SCREEN 1's tiles and map)
; beside GW3's nine (the font and SCREEN 0's eight pages):
;
;   mode (GMODEV)   SCREEN   the surface(s)                             layer 0
;   1               1        tiles I8 32 x 1,001 (tile n at n x 32),     VLT_TILE, 4-bit 8 x 8 tiles, the map 64 wide;
;                            map I8 128 x 32 (64 x 32 entries)          VSCROLL 236 (200 lines centred in 240)
;   2               2        I1 640 x 480, each row drawn twice          VLT_MONO, VSCROLL 440 (400 lines centred)
;   3               10       I8 256 x 240                               VLT_BITMAP256
;   4               11       I4 512 x 480                               VLT_BITMAP512
;   5               12       I1 640 x 480                               VLT_MONO
;   6               13       I8 640 x 480 (rows of 640: the card's      VLT_BITMAP640
;                            pitch; 1.x's had 1,024)
;
;   G8MODE    A a mode (1-6), from P5's GMODE: the old mode's surfaces freed first (SCREEN 13's 300 KB and
;             SCREEN 11's don't fit the 512 KB aperture together), the new made (zeroed, VSF_MAPPABLE), SCREEN 1's map
;             written, the page mapped (GAP), the mode's palette set (G8PAL). C set if the card refuses (no card
;             memory, 32 surfaces, no aperture room): none kept, P6's SMODE goes to SCREEN 0
;   G8TEXT    SCREEN 0 again: the graphics' surfaces freed, entries 0-15 the console's colours again
;   G8LAY     layer 0 the mode's: A its CONFIG, X the mode, Y its PALOFS (P5's GGRP)
;   G8POFS    X a palette group: both layers' PALOFS (COLOR's palette in SCREEN 1)
;   G8CLR     the page cleared by the card (VOP_FILL), then mapped again: GAP afresh (a draw command takes a surface
;             back from the aperture)
;   G8BACK    A a CGA colour (0-15): palette entry 0, the backdrop, the console's colour A (P3's VCOLOR, COLOR's
;             background)
;   G8CGA     start-up (816/scr.s's SCRSTR, the display held): no graphics surfaces; the console's 16 colours
;             read (VID_PALGET), the program's palette being its copy of the console's
;   G8DS      DEF SEG's byte in a graphics mode (816/scr.s's DSB816): SCREEN 10-13 the page's own bytes below the
;             reach (P5's DSINFO); SCREEN 1 and 2 the PC's CGA layout (P5's DSGXY, GROWR, GROWW), its gaps
;             (&H1F40-&H1FFF, &H3F40-&H3FFF) bytes of the staging (GSTG) at their own offsets, as 1.x's bank 8
;   DSR816    BLOAD's and BSAVE's run (the home block's DSRUNH, p8/far4.s), checked whole: A the 24-bit address
;             P4 moves the bytes to or from (RDL, RDH, RBL). Segment 0 the workspace's bank, the run inside it; the
;             screen page's segments (&H8000-&H8FFF, &HB800, &HB000: DSB816's) the active page or the graphics'
;             page, the run below its reach: SCREEN 0's and 10-13's the page's own bytes in the aperture, SCREEN 1
;             and 2's the staging (GSTG), filled from the card first for a BSAVE (G8RUN); any other segment,
;             the console's mode, or a run past the reach, Illegal function call
;   DSP816    after BLOAD's BLDRUN (the home block's DSPUTH): a run staged for SCREEN 1 or 2, the bytes the file
;             gave (the run less the CX left; a file that ended early, its last record to its first ^Z, as 1.x's)
;             from the staging to the card (G8RUN)
;   GX_W1BACK OOLIB's, which P5 calls after drawing: nothing (no W1 to put back)
;
; The blocks and the staging are this layer's far RAM (816/scrram.s, out of the workspace).
;@@

GX_W1BACK:      RTS

; --- G8MODE, G8TEXT -----------------------------------------------------------------------------------------------

G8MODE:         BIT     SCRMOD         ; the console's mode: no graphics
                BMI     :+
                SEC
                RTS
:               STA     G8NM           ; (always another mode's: P6's SMODE)
                LDA     f:GSH          ; the old mode's freed first: SCREEN 13's 300 KB and another's
                ORA     f:GSH + 1      ;   don't fit the aperture together
                ORA     f:GSM
                ORA     f:GSM + 1
                PHA
                JSR     G8FREE
                PLA
                BEQ     :+
                JSR     G8VBL          ; (the card keeps a freed surface's memory till the vertical blank
                JSR     G8VBL          ;   after which no layer reads it: two)
:               STZ     G8NS
                STZ     G8NS + 1
                STZ     G8NP
                STZ     G8NP + 1
                LDX     G8NM           ; the page
                JSR     G8ALC
                BCC     :+
                JMP     @f
:
                LDA     OSR
                STA     G8NS
                LDA     OSR + 1
                STA     G8NS + 1
                LDA     G8NM
                CMP     #GM_TILE
                BNE     @m
                LDX     #0             ; SCREEN 1's map: made, mapped, written, unmapped
                JSR     G8ALC
                BCC     :+
                JMP     @f
:
                LDA     OSR
                STA     G8NP
                STA     OSA
                LDA     OSR + 1
                STA     G8NP + 1
                STA     OSA + 1
                OSV     VID_MAP
                BCC     :+
                JMP     @f
:
                LDA     OSR
                STA     T0
                LDA     OSR + 1
                STA     T1
                LDA     OSR + 2
                STA     T2
                JSR     G8TMAP
                LDA     G8NP
                STA     OSA
                LDA     G8NP + 1
                STA     OSA + 1
                OSV     VID_UNMAP
@m:             LDA     G8NS           ; the page, mapped for good
                STA     OSA
                LDA     G8NS + 1
                STA     OSA + 1
                OSV     VID_MAP
                BCC     :+
                JMP     @f
:
                LDA     OSR
                STA     GAP
                LDA     OSR + 1
                STA     GAP + 1
                LDA     OSR + 2
                STA     GAP + 2
                LDA     G8NS
                STA     f:GSH
                LDA     G8NS + 1
                STA     f:GSH + 1
                LDA     G8NP
                STA     f:GSM
                LDA     G8NP + 1
                STA     f:GSM + 1
                LDA     G8NM           ; the palette: SCREEN 10's and 13's own, else GW-BASIC's
                LDX     #1
                CMP     #GM_M10
                BEQ     :+
                CMP     #GM_M13
                BEQ     :+
                DEX
:               TXA
                JSR     G8PAL
                CLC
                RTS
@f:             LDA     G8NS           ; refused: the new ones freed
                LDX     G8NS + 1
                JSR     FREEH
                LDA     G8NP
                LDX     G8NP + 1
                JSR     FREEH
                SEC
                RTS

G8TEXT:         JSR     G8FREE
                LDA     #<CGA16        ; entries 0-15 the console's
                STA     T3
                LDA     #>CGA16
                STA     T4
                LDA     #^CGA16
                STA     T5
                LDA     #0
                LDX     #16
                LDY     #0
                JMP     PSET2

; G8VBL: back at the start of the next vertical blank (VID_DRAW's VOP_VSYNC).
G8VBL:          LDA     #VWB_SIZE
                STA     f:VBLK + VWB_LEN
                LDA     #VOP_VSYNC
                STA     f:VBLK + VWB_OP
                LDA     #0
                STA     f:VBLK + VWB_LEN + 1
                STA     f:VBLK + VWB_OP + 1
                STA     f:VBLK + VWB_ARGLEN
                STA     f:VBLK + VWB_ARGLEN + 1
                STA     f:VBLK + VWB_ARGS
                STA     f:VBLK + VWB_ARGS + 1
                STA     f:VBLK + VWB_ARGS + 2
                STA     f:VBLK + VWB_ARGS + 3
                OSB     VID_DRAW, VBLK
                RTS

; G8FREE: the graphics' surfaces freed (GSH, GSM), and none kept.
G8FREE:         LDH     GSH
                JSR     FREEH
                LDH     GSM
                JSR     FREEH
                LDA     #0
                STA     f:GSH
                STA     f:GSH + 1
                STA     f:GSM
                STA     f:GSM + 1
                RTS

; FREEH: A (low) and X (high) a surface, 0 none: VID_FREE.
FREEH:          STA     OSA
                STX     OSA + 1
                ORA     OSA + 1
                BEQ     :+
                OSV     VID_FREE
:               RTS

; G8ALC: X a shape (0 SCREEN 1's map, 1-6 a mode's page): VID_ALLOC, zeroed and VSF_MAPPABLE. OSR the surface, C
; set if refused.
G8ALC:          LDA     CS G8F,X
                STA     f:VBLK + VSB_FORMAT
                TXA
                ASL     A
                TAX
                LDA     CS G8W,X
                STA     f:VBLK + VSB_WIDTH
                LDA     CS G8W + 1,X
                STA     f:VBLK + VSB_WIDTH + 1
                LDA     CS G8H,X
                STA     f:VBLK + VSB_HEIGHT
                LDA     CS G8H + 1,X
                STA     f:VBLK + VSB_HEIGHT + 1
                LDA     #VSB_BLOCK
                STA     f:VBLK + VSB_LEN
                LDA     #VSF_CLEAR | VSF_MAPPABLE
                STA     f:VBLK + VSB_FLAGS
                LDA     #0
                STA     f:VBLK + VSB_LEN + 1
                STA     f:VBLK + VSB_FORMAT + 1
                STA     f:VBLK + VSB_FLAGS + 1
                OSB     VID_ALLOC, VBLK
                RTS

; G8TMAP: SCREEN 1's map at the long address T0-T2: row r's columns 0-39 tile 40r + the column for r < 25, the rest
; the blank tile (1.x's TMAP's, written through the aperture). A map entry: the tile's bits 0-7, then its bits 8-9.
G8TMAP:         STZ     T3             ; the row
                STZ     T4             ; 40 x the row
                STZ     T5
@row:           LDA     T4
                STA     T6
                LDA     T5
                STA     T7
                LDX     #0
                LDY     #0
@col:           CPX     #40
                BCS     @bl
                LDA     T3
                CMP     #25
                BCS     @bl
                LDA     T6
                STA     [T0],Y
                INY
                LDA     T7
                STA     [T0],Y
                INY
                INC     T6
                BNE     @n
                INC     T7
                BRA     @n
@bl:            LDA     #<TILES
                STA     [T0],Y
                INY
                LDA     #>TILES
                STA     [T0],Y
                INY
@n:             INX
                CPX     #64
                BCC     @col
                CLC                    ; the next row, 128 bytes on
                LDA     T0
                ADC     #128
                STA     T0
                BCC     :+
                INC     T1
                BNE     :+
                INC     T2
:               CLC
                LDA     T4
                ADC     #40
                STA     T4
                BCC     :+
                INC     T5
:               INC     T3
                LDA     T3
                CMP     #32
                BCC     @row
                RTS

; --- The palette: G8PAL, G8BACK, G8CGA, PSET ----------------------------------------------------------------------

; G8PAL: A 0 GW-BASIC's palette (1.x's VPAL 1: the console's colours, then its groups: 17-19 SCREEN 1's palette 0,
; the console's 2, 4 and 6; 33-35 palette 1, its 3, 5 and 7; 49 SCREEN 2's, its 15; the rest black), else SCREEN 10's
; (VPAL 2: the console's 16, then entry 16 + 40r + 5g + b the OO-1's 6 x 8 x 5 levels); made in PALB, all 256 set.
G8PAL:          PHA
                LDX     #31            ; entries 0-15
:               LDA     f:CGA16,X
                STA     f:PALB,X
                DEX
                BPL     :-
                LDA     #<(PALB + 32)  ; T3-T5 entry 16 on
                STA     T3
                LDA     #>(PALB + 32)
                STA     T4
                LDA     #^(PALB + 32)
                STA     T5
                PLA
                BNE     @cube
                LDY     #0             ; GW-BASIC's: 16-255 black (480 bytes, two runs of 240)
                LDA     #0
:               STA     [T3],Y
                INY
                CPY     #240
                BCC     :-
                LDY     #0
                LDX     #240
:               JSR     @inc
                DEX
                BNE     :-
                LDA     #0
:               STA     [T3],Y
                INY
                CPY     #240
                BCC     :-
                LDX     #VGRPN - 1     ; the groups
@g:             LDA     CS PALSRC,X
                ASL     A
                TAY
                LDA     CS PALDST,X
                ASL     A
                PHX
                TAX
                PHX
                TYX
                LDA     f:CGA16,X
                STA     T0
                LDA     f:CGA16 + 1,X
                STA     T1
                PLX
                LDA     T0
                STA     f:PALB,X
                LDA     T1
                STA     f:PALB + 1,X
                PLX
                DEX
                BPL     @g
                BRA     @set
@cube:          STZ     T2             ; r
@r:             STZ     T0             ; g
@gg:            STZ     T1             ; b
@b:             LDX     T0             ; green high, blue low; then red
                LDA     CS LEVG,X
                LDX     T1
                ORA     CS LEVB,X
                STA     [T3]
                JSR     @inc
                LDX     T2
                LDA     CS LEVR,X
                STA     [T3]
                JSR     @inc
                INC     T1
                LDA     T1
                CMP     #5
                BCC     @b
                INC     T0
                LDA     T0
                CMP     #8
                BCC     @gg
                INC     T2
                LDA     T2
                CMP     #6
                BCC     @r
@set:           LDA     #<PALB
                STA     T3
                LDA     #>PALB
                STA     T4
                LDA     #^PALB
                STA     T5
                LDA     #0
                LDX     #0
                LDY     #1             ; 256
                JMP     PSET2
@inc:           INC     T3             ; (PALB is in one bank: the segment never crosses one)
                BNE     :+
                INC     T4
:               RTS

G8BACK:         ASL     A              ; CGA16 + 2A
                CLC
                ADC     #<CGA16
                STA     T3
                LDA     #>CGA16
                ADC     #0
                STA     T4
                LDA     #^CGA16
                STA     T5
                LDA     #0
                LDX     #1
                LDY     #0
                JMP     PSET2

G8CGA:          LDA     #0             ; no surfaces yet
                STA     f:GSH
                STA     f:GSH + 1
                STA     f:GSM
                STA     f:GSM + 1
                JSR     VPBSET
                LDA     #<CGA16
                STA     f:VBLK + VPB_BUF
                LDA     #>CGA16
                STA     f:VBLK + VPB_BUF + 1
                LDA     #^CGA16
                STA     f:VBLK + VPB_BUF + 2
                LDA     #0
                STA     f:VBLK + VPB_FIRST
                LDA     #16
                STA     f:VBLK + VPB_COUNT
                OSB     VID_PALGET, VBLK
                RTS

; PSET: VID_PALSET, A the first entry, X and Y the count (low, high), T3-T5 the entries.
PSET2:          PHA
                JSR     VPBSET
                PLA
                STA     f:VBLK + VPB_FIRST
                TXA
                STA     f:VBLK + VPB_COUNT
                TYA
                STA     f:VBLK + VPB_COUNT + 1
                LDA     T3
                STA     f:VBLK + VPB_BUF
                LDA     T4
                STA     f:VBLK + VPB_BUF + 1
                LDA     T5
                STA     f:VBLK + VPB_BUF + 2
                OSB     VID_PALSET, VBLK
                RTS

VPBSET:         LDA     #VPB_SIZE
                STA     f:VBLK + VPB_LEN
                LDA     #0
                STA     f:VBLK + VPB_LEN + 1
                STA     f:VBLK + VPB_FIRST + 1
                STA     f:VBLK + VPB_COUNT + 1
                STA     f:VBLK + VPB_BUF + 3
                RTS

; --- G8LAY, G8POFS, G8CLR -----------------------------------------------------------------------------------------

G8LAY:          STA     f:VBLK + VLB_CONFIG
                TYA
                STA     f:VBLK + VLB_PALOFS
                TXA
                ASL     A
                TAY
                LDA     #0
                STA     f:VBLK + VLB_LEN + 1
                STA     f:VBLK + VLB_LAYER
                STA     f:VBLK + VLB_LAYER + 1
                STA     f:VBLK + VLB_WHICH + 1
                STA     f:VBLK + VLB_FLAGS + 1
                STA     f:VBLK + VLB_CONFIG + 1
                STA     f:VBLK + VLB_HSCROLL
                STA     f:VBLK + VLB_HSCROLL + 1
                STA     f:VBLK + VLB_PALOFS + 1
                STA     f:VBLK + VLB_TILE
                STA     f:VBLK + VLB_TILE + 1
                LDA     #VLB_SIZE
                STA     f:VBLK + VLB_LEN
                LDA     #VLW_ON | VLW_CONFIG | VLW_MAP | VLW_TILE | VLW_SCROLL | VLW_PALOFS
                STA     f:VBLK + VLB_WHICH
                LDA     #VLF_ON
                STA     f:VBLK + VLB_FLAGS
                TYX
                LDA     CS G8VS,X
                STA     f:VBLK + VLB_VSCROLL
                LDA     CS G8VS + 1,X
                STA     f:VBLK + VLB_VSCROLL + 1
                LDA     f:GSH          ; MAP the page; SCREEN 1's the map, its TILE the page
                STA     f:VBLK + VLB_MAP
                LDA     f:GSH + 1
                STA     f:VBLK + VLB_MAP + 1
                CPX     #2 * GM_TILE
                BNE     :+
                LDA     f:GSH
                STA     f:VBLK + VLB_TILE
                LDA     f:GSH + 1
                STA     f:VBLK + VLB_TILE + 1
                LDA     f:GSM
                STA     f:VBLK + VLB_MAP
                LDA     f:GSM + 1
                STA     f:VBLK + VLB_MAP + 1
:               OSB     VID_LAYER, VBLK
                RTS

G8POFS:         TXA
                STA     f:VBLK + VLB_PALOFS
                LDA     #0
                STA     f:VBLK + VLB_PALOFS + 1
                STA     f:VBLK + VLB_LEN + 1
                STA     f:VBLK + VLB_LAYER
                STA     f:VBLK + VLB_LAYER + 1
                STA     f:VBLK + VLB_WHICH + 1
                LDA     #VLB_SIZE
                STA     f:VBLK + VLB_LEN
                LDA     #VLW_PALOFS
                STA     f:VBLK + VLB_WHICH
                OSB     VID_LAYER, VBLK
                LDA     #1
                STA     f:VBLK + VLB_LAYER
                OSB     VID_LAYER, VBLK
                RTS

G8CLR:          LDA     GMODEV         ; FILL: the whole page, 0
                ASL     A
                TAX
                LDA     CS G8W,X
                STA     f:G8ARG + 6
                LDA     CS G8W + 1,X
                STA     f:G8ARG + 7
                LDA     CS G8H,X
                STA     f:G8ARG + 8
                LDA     CS G8H + 1,X
                STA     f:G8ARG + 9
                LDA     f:GSH
                STA     f:G8ARG
                LDA     f:GSH + 1
                STA     f:G8ARG + 1
                LDA     #0
                LDX     #2
:               STA     f:G8ARG,X
                INX
                CPX     #6
                BCC     :-
                STA     f:G8ARG + 10
                STA     f:G8ARG + 11
                LDA     #VWB_SIZE
                STA     f:VBLK + VWB_LEN
                LDA     #VOP_FILL
                STA     f:VBLK + VWB_OP
                LDA     #12
                STA     f:VBLK + VWB_ARGLEN
                LDA     #<G8ARG
                STA     f:VBLK + VWB_ARGS
                LDA     #>G8ARG
                STA     f:VBLK + VWB_ARGS + 1
                LDA     #^G8ARG
                STA     f:VBLK + VWB_ARGS + 2
                LDA     #0
                STA     f:VBLK + VWB_LEN + 1
                STA     f:VBLK + VWB_OP + 1
                STA     f:VBLK + VWB_ARGLEN + 1
                STA     f:VBLK + VWB_ARGS + 3
                OSB     VID_DRAW, VBLK
                LDA     f:GSH          ; mapped again
                STA     OSA
                LDA     f:GSH + 1
                STA     OSA + 1
                OSV     VID_MAP
                BCS     :+
                LDA     OSR
                STA     GAP
                LDA     OSR + 1
                STA     GAP + 1
                LDA     OSR + 2
                STA     GAP + 2
:               RTS

; --- G8DS ---------------------------------------------------------------------------------------------------------

; G8DS: DSB816's in a graphics mode: DSO the offset in the page, DSDIR bit 7 a POKE of DSV; A the byte back.
G8DS:           LDA     GMODEV
                CMP     #GM_M10
                BCC     @cga
                JSR     LINEAR         ; T0-T2 the byte, C set past the reach
                BCS     @fc
                LDA     f:DSDIR
                BMI     :+
                LDA     [T0]
                RTS
:               LDA     f:DSV
                STA     [T0]
                RTS
@fc:            JMP     A_FCERR
@cga:           LDA     f:DSO + 1      ; SCREEN 1 and 2: below &H4000
                CMP     #$40
                BCS     @fc
                STA     DSA + 1
                LDA     f:DSO
                STA     DSA
                JSR     DSGXY
                BCS     @gap
                JSR     MAPABS         ; the screen's point, whatever the viewport
                LDA     #1
                JSR     GPSETN
                LDA     #<G8B
                STA     PTR
                LDA     #>G8B
                STA     PTR + 1
                LDA     f:DSDIR
                BMI     :+
                JSR     GROWR
                LDA     G8B
                RTS
:               LDA     f:DSV
                STA     G8B
                JSR     GROWW
                LDA     f:DSV
                RTS
@gap:           LDA     f:DSO + 1      ; a gap: the staging's byte at its own offset
                TAX
                LDA     f:DSO
                JSR     STGAT
                LDA     f:DSDIR
                BMI     :+
                LDA     [T0]
                RTS
:               LDA     f:DSV
                STA     [T0]
                RTS

; LINEAR: SCREEN 10-13's page (P5's DSINFO: its first byte, its reach): T0-T2 the byte at DSO's offset; C set if
; past the reach (0: the whole 64 KB).
LINEAR:         JSR     DSINFO
                LDA     GXT
                ORA     GXT + 1
                BEQ     :+
                LDA     f:DSO
                CMP     GXT
                LDA     f:DSO + 1
                SBC     GXT + 1
                BCS     @x
:               CLC
                LDA     T0
                ADC     f:DSO
                STA     T0
                LDA     T1
                ADC     f:DSO + 1
                STA     T1
                LDA     T2
                ADC     #0
                STA     T2
                CLC
@x:             RTS

; STGAT: A (low) and X (high) an offset: T0-T2 the staging's byte there.
STGAT:          CLC
                ADC     #<GSTG
                STA     T0
                TXA
                ADC     #>GSTG
                STA     T1
                LDA     #^GSTG
                ADC     #0
                STA     T2
                RTS

; --- DSR816, DSP816, G8RUN ----------------------------------------------------------------------------------------

; DSR816: RDL/RDH the segment, RBL/RBH the offset, RCL/RCH the length (0: none). The run checked whole (Illegal
; function call, nothing moved, if refused); RDL, RDH and RBL its 24-bit start for P4.
DSR816:         LDA     #0
                STA     f:G8SC         ; nothing staged
                LDA     RDL
                ORA     RDH
                BNE     @seg
                LDA     RCL            ; segment 0: the workspace's bank, the run inside it (its last byte at $FFFF
                ORA     RCH            ; at most)
                BEQ     @ws
                CLC
                LDA     RBL
                ADC     RCL
                TAX
                LDA     RBH
                ADC     RCH
                BCC     @ws
                BNE     @fc
                CPX     #0
                BNE     @fc
@ws:            LDA     RBL
                STA     RDL
                LDA     RBH
                STA     RDH
                PHB
                PLA
                STA     RBL
                RTS
@fc:            JMP     A_FCERR
@seg:           BIT     SCRMOD         ; the screen page: the console's mode has none
                BPL     @fc
                LDA     RDH            ; the 20-bit address: the segment x 16 + the offset, wrapping at 1 MB
                LSR     A
                LSR     A
                LSR     A
                LSR     A
                STA     T2
                LDA     RDL
                ASL     A
                ASL     A
                ASL     A
                ASL     A
                STA     T0
                LDA     RDL
                LSR     A
                LSR     A
                LSR     A
                LSR     A
                STA     T1
                LDA     RDH
                ASL     A
                ASL     A
                ASL     A
                ASL     A
                ORA     T1
                STA     T1
                CLC
                LDA     T0
                ADC     RBL
                STA     T0
                LDA     T1
                ADC     RBH
                STA     T1
                LDA     T2
                ADC     #0
                AND     #$0F
                LDX     #$FF           ; &H80000-&H8FFFF: the page's offset the low 16 bits
                CMP     #$08
                BEQ     :+
                CMP     #$0B           ; &HB0000-&HBFFFF: its low 15 bits (&HB800's and &HB000's both)
                BNE     @fc
                LDX     #$7F
:               STX     T3             ; T3: the offset's last high byte
                TXA
                AND     T1
                STA     T1
                STA     f:DSO + 1      ; DSO: the offset in the page
                LDA     T0
                STA     f:DSO
                LDA     RCL            ; T4/T5: its last byte, the offset + the length - 1 (a length of 0: the
                ORA     RCH            ; offset), inside the region
                BNE     :+
                LDA     T0
                STA     T4
                LDA     T1
                STA     T5
                BRA     @in
:               SEC
                LDA     RCL
                SBC     #1
                STA     T4
                LDA     RCH
                SBC     #0
                STA     T5
                CLC
                LDA     T4
                ADC     T0
                STA     T4
                LDA     T5
                ADC     T1
                STA     T5
                BCS     @fc0           ; past 64 KB
@in:            LDA     T3
                CMP     T5
                BCC     @fc0           ; past the region
                LDA     GMODEV
                BEQ     @txt
                CMP     #GM_M10
                BCC     @cga
                JSR     DSINFO         ; SCREEN 10-13: the page's own bytes, below the reach
                JSR     REACH
                BCS     @fc0
                CLC
                LDA     T0
                ADC     f:DSO
                STA     RDL
                LDA     T1
                ADC     f:DSO + 1
                STA     RDH
                LDA     T2
                ADC     #0
                STA     RBL
                RTS
@fc0:           JMP     A_FCERR
@txt:           SEC                    ; SCREEN 0: the active page (the cache written back and forgotten)
                JSR     SCPAGP         ; A/X/Y its address, GXT its reach
                PHA
                JSR     REACH
                PLA
                BCS     @fc0
                CLC
                ADC     f:DSO
                STA     RDL
                TXA
                ADC     f:DSO + 1
                STA     RDH
                TYA
                ADC     #0
                STA     RBL
                RTS
@cga:           LDA     T5             ; SCREEN 1 and 2: the CGA page, below &H4000, staged at its own offset
                CMP     #$40
                BCS     @fc0
                LDA     f:DSO + 1
                STA     f:G8K + 1
                TAX
                LDA     f:DSO
                STA     f:G8K
                JSR     STGAT
                LDA     T0
                STA     RDL
                LDA     T1
                STA     RDH
                LDA     T2
                STA     RBL
                LDA     RCL
                STA     f:G8N
                LDA     RCH
                STA     f:G8N + 1
                LDA     #1
                STA     f:G8SC
                BIT     DSBSV          ; BSAVE's: the staging filled from the card first
                BPL     :+
                LDA     RDL            ; (the start kept)
                PHA
                LDA     RDH
                PHA
                LDA     RBL
                PHA
                LDA     RCL
                PHA
                LDA     RCH
                PHA
                SEC
                JSR     G8RUN
                PLA
                STA     RCH
                PLA
                STA     RCL
                PLA
                STA     RBL
                PLA
                STA     RDH
                PLA
                STA     RDL
:               RTS

; REACH: T4/T5 the run's last offset against GXT, the page's reach (0: the whole 64 KB): C set if not below it.
REACH:          LDA     GXT
                ORA     GXT + 1
                CMP     #1             ; (0: C clear)
                BCC     :+
                LDA     T4
                CMP     GXT
                LDA     T5
                SBC     GXT + 1
:               RTS

; DSP816: RCL/RCH the run's bytes BLDRUN didn't read.
DSP816:         LDA     f:G8SC
                BNE     :+
                RTS                    ; no run staged
:               LDA     #0
                STA     f:G8SC
                SEC                    ; G8N: the bytes read, the run less CX
                LDA     f:G8N
                SBC     RCL
                STA     f:G8N
                LDA     f:G8N + 1
                SBC     RCH
                STA     f:G8N + 1
                LDA     RCL
                ORA     RCH
                BEQ     @w             ; the whole run read
                SEC                    ; the file ended: its last record, G8N - 128 on (or 0), to its first ^Z
                LDA     f:G8N
                SBC     #128
                STA     T4
                LDA     f:G8N + 1
                SBC     #0
                STA     T5
                BCS     @z
                STZ     T4
                STZ     T5
@z:             LDA     T4             ; past the bytes read: no ^Z
                CMP     f:G8N
                LDA     T5
                SBC     f:G8N + 1
                BCS     @w
                CLC
                LDA     T4
                ADC     f:G8K
                PHA
                LDA     T5
                ADC     f:G8K + 1
                TAX
                PLA
                JSR     STGAT
                LDA     [T0]
                CMP     #26            ; ^Z
                BEQ     @end
                INC     T4
                BNE     @z
                INC     T5
                BRA     @z
@end:           LDA     T4
                STA     f:G8N
                LDA     T5
                STA     f:G8N + 1
@w:             CLC                    ; to the card
                ; (on into G8RUN)

; G8RUN: C set BSAVE's (the card's bytes to the staging), clear BLOAD's (the staging's to the card): G8K the run's
; first offset, G8N its bytes. In pieces along the rows (at most 80 bytes each) through TXBUF, the card's side by
; P5's GROWR or GROWW with PSET at the piece's point (DSGXY, MAPABS), 1.x's DSGRUN's; a gap is passed over (its
; bytes the staging's own).
G8RUN:          ROR     G8DIR
                LDA     f:G8K
                STA     G8RK
                LDA     f:G8K + 1
                STA     G8RK + 1
                LDA     f:G8N
                STA     G8RN
                LDA     f:G8N + 1
                STA     G8RN + 1
@p:             LDA     G8RN
                ORA     G8RN + 1
                BNE     :+
                RTS
:               LDA     G8RK
                STA     DSA
                LDA     G8RK + 1
                STA     DSA + 1
                JSR     DSGXY
                BCS     @gap
                SEC                    ; the piece: to the row's end, at most the rest
                LDA     #80
                SBC     DSR
                JSR     PMIN
                LDA     G8RK
                LDX     G8RK + 1
                JSR     STGAT
                BIT     G8DIR
                BMI     @save
                LDY     #0             ; BLOAD: the staging's bytes to TXBUF, then the card
:               LDA     [T0],Y
                STA     TXBUF,Y
                INY
                CPY     G8RP
                BCC     :-
                JSR     PCUR
                JSR     GROWW
                BRA     @n
@save:          LDA     T0             ; BSAVE: the card's to TXBUF, then the staging
                PHA
                LDA     T1
                PHA
                LDA     T2
                PHA
                JSR     PCUR
                JSR     GROWR
                PLA
                STA     T2
                PLA
                STA     T1
                PLA
                STA     T0
                LDY     #0
:               LDA     TXBUF,Y
                STA     [T0],Y
                INY
                CPY     G8RP
                BCC     :-
                BRA     @n
@gap:           SEC                    ; a gap, to its end: &H2000 - (k AND &H1FFF), 1-192
                LDA     #0
                SBC     DSA
                JSR     PMIN
@n:             CLC
                LDA     G8RK
                ADC     G8RP
                STA     G8RK
                BCC     :+
                INC     G8RK + 1
:               SEC
                LDA     G8RN
                SBC     G8RP
                STA     G8RN
                BCS     :+
                DEC     G8RN + 1
:               JMP     @p

; PMIN: G8RP the piece, A or the bytes left if fewer.
PMIN:           STA     G8RP
                LDA     G8RN + 1
                BNE     :+
                LDA     G8RN
                CMP     G8RP
                BCS     :+
                STA     G8RP
:               RTS

; PCUR: the piece's cursor (the screen's point DSGXY made), G8RP CGA bytes by PSET, PTR TXBUF.
PCUR:           JSR     MAPABS
                LDA     G8RP
                JSR     GPSETN
                JMP     GPTX

;@@ p5/gfx.s
; The graphics modes, in block P5 (hw/oodos.md, "The plan, phase 7": 7e1,
; U1; the owner's answers of 2026-11-19): the OEM's, the project's own. The
; 1983 source hands SCREEN's modes past 0 to the OEM's SCRSTT (P6's), and
; this is what SCRSTT, COLOR and CLS call for a graphics mode:
;
;   GMODE     A the mode (0, 1, 2), from P6's SCRSTT when it changes. 1 and
;             2: the mode's page of card memory (one GX_VALLOC at its first
;             use, kept until SYSTEM; SCREEN 1's tile map written then) and
;             GW-BASIC's palette (one GX_VALLOC of 4 pages at the first
;             graphics mode: the console's 512 bytes copied in, then its
;             groups: answer 10; 7e5, its writes P3's VPAL, the space
;             plan's reserve (a)) allocated, the page cleared (DM_VFILL),
;             layer 0 the graphics (GX_LAYER, GX_SCROLL, its PALOFS the
;             mode's group), PALBASE GW-BASIC's palette, the background
;             black, the graphics cursor centred (GRPINI). 0: PALBASE the
;             console's again (P6's VSHOW then puts the text back on layer
;             0, layer 1 off). Carry set, nothing changed, if card memory
;             runs out
;   GCOLOR    COLOR in SCREEN 1 (the PC's COLOR [background][,palette]):
;             A the parameters (0-2; none changes nothing, the IBM manual's
;             p. 44), RDL the background (RDH 0: not given),
;             RBL the palette (RBH 0: not given). The background's CGA
;             colour (0-15, the low 4 bits) to palette entry 0, the backdrop
;             behind every transparent pixel; an even palette is group 1
;             (green, red, brown), an odd one group 2 (cyan, magenta, light
;             grey), on both layers, so the text's colour 3 follows it as a
;             PC's does. Carry set (Illegal function call) for a third
;             parameter (p. 43's form has two) and in SCREEN 2 (p. 43).
;             7e5: the checks and the background P3's VCOLOR
;   GCLS      CLS's graphics part, A CLS's n (0 if not given): the page
;             cleared and the cursor centred, but for CLS 2 (the text's);
;             carry set for CLS 1, the graphics alone (no text cleared)
;
; and inside P5: GRPSIZ, PIXSIZ, GETFBC and SETATR, the OEM's routines
; GENGRP.ASM calls. The palette's groups (PALOFS): 1 SCREEN 1's palette 0,
; entries 17-19 the console's 2, 4 and 6; 2 palette 1, 33-35 its 3, 5 and 7;
; 3 SCREEN 2's, 49 its 15 (white). A 2-bit or 1-bit pixel's colour is the
; group x 16 + the pixel, its 0 transparent; the text over it (layer 1, P5's
; TXMODE) is the mode's colour 3 or 1 in the same group, background 0.
;@@

; --- GMODE ------------------------------------------------------------------------------------

GMODE:          STA     GNEW
                CMP     #GM_TEXT
                BNE     GMGFX
                STZ     GMODEV         ; SCREEN 0: the console's palette back
                STZ     GMX
                STZ     GFLG           ; 7e4: no graphics, no window
                JSR     G8TEXT         ; (GW4: the graphics' surfaces freed, the console's 16 colours)
                CLC
GMFAIL:         RTS                    ; (and carry set: no card memory)

; GW4: the old mode's surfaces freed, the mode's made and mapped (GAP the page's first byte), its palette set
; (816/gfx.s's G8MODE: carry set, none kept, if the card refuses: P6's SMODE then SCREEN 0); then 1.x's set-up,
; and layer 0 last.
GMGFX:          LDA     GNEW
                JSR     G8MODE
                BCS     GMFAIL
                LDA     GNEW
                STA     GMODEV
                ASL     A
                STA     GMX
                TAX
                LDA     CS GMAXT - 2,X
                STA     GMAXX
                LDA     CS GMAXT - 1,X
                STA     GMAXX + 1
                LDA     CS GMAXYT - 2,X
                STA     GMAXY
                LDA     CS GMAXYT - 1,X
                STA     GMAXY + 1
                LDX     GMODEV
                LDA     CS GGRPT - 1,X
                STA     GGRP
                LDA     #1
                STA     GFLG
                JSR     VWRST
                JSR     GRPINI         ; (the surfaces made zeroed: no clear)
                SEC
                JSR     GETFBC
                JSR     SETATR
                STA     ATRBYT
                LDX     GMODEV         ; layer 0: A its CONFIG, X the mode, Y its PALOFS
                LDA     CS GCONF - 1,X
                LDY     GGRP
                JSR     G8LAY
                CLC
                RTS

; GPAGE: the mode's page cleared (its tiles, or all its rows: rows 400-479
; of the mono layer, under the bands, too), and the graphics cursor centred.
; 7e5: in pieces of at most 61,440 bytes (GX_VFILL's count is 16 bits:
; SCREEN 11's 122,880 two).
GPAGE:
                JSR     G8CLR          ; (GW4: VOP_FILL, the page mapped again)
                JMP     GRPINI

; TMAP: SCREEN 1's map, its 32 rows of 64 entries, each written by one
; DM_VWRITE from BUF (the line buffer, free while a statement runs: GWSTS.ASM's
; SCREEN takes its parameters there): row r's columns 0-39 tile 40r + the
; column for r < 25, the rest the blank tile. A/X the page, Y kept.

; --- GCOLOR, GCLS -----------------------------------------------------------------------------

; 7e5 (U1): the parameters' checks and the background by P3's VCOLOR (the
; palette's write is P3's: the reserve's (a)), the group here.
GCOLOR:         LDX     GMODEV
                STX     RAL
                JSR     A_VCOLOR
                BCS     @x
                TAX                    ; the palette's group, if given: both layers
                BEQ     @x
                STA     GGRP
                JSR     G8POFS         ; (GW4: VID_LAYER's PALOFS, on both)
                CLC
@x:             RTS

GCLS:           CMP     #2             ; CLS 2: the text alone
                BEQ     @t
                LDX     VWON           ; 7e4: a viewport
                BNE     @v
                PHA
                JSR     GPAGE
                PLA
                CMP     #1             ; C: CLS 1, the graphics alone
                RTS
@v:             LDA     #0             ; the viewport alone cleared, the cursor at its
                JSR     VFILL          ; centre, and the text left (CLS 1's path: the
                JSR     GRPINI         ; IBM manual's p. 36, no home; 7e's answer 5,
                SEC                    ; the overlay: the text isn't the graphics')
                RTS
@t:             CLC
                RTS

; --- The viewport (7e4): VWRST, GVIEW, GVWGET, VFILL ---------------------------------------

; The OO-1's (the IBM manual's pp. 357-360; the source's VIEW falls into
; ADVERR). Every coordinate this block keeps (the graphics cursor GRPACX and
; GRPACY, GXPOS and GYPOS, LINCLP's LX and LY, PAINT's PNX and PNY) is the
; viewport's, from its corner: 0 to VWMX across and 0 to VWMY down, the
; screen's GMAXX and 199 with no viewport. MAPXYC adds the corner (VWOX,
; VWOY) for the card; SCAND takes VIEW SCREEN's offset (VWSX, VWSY: the
; corner under VIEW SCREEN, else 0) off an absolute point. So every
; statement's clipping is the viewport's with no code of its own.
;
;   VWRST   the viewport the whole screen, and the line style solid (LSTYL:
;           GLINEP's, p5/gengrp.s); VWRSTW the same and the window ended
;           (GFLG's bits 7 and 6): GMODE and GRPRST (RUN, CLEAR, NEW)
;   GVIEW   VIEW, from the home block's stub (p8/far5.s), which has parsed
;           and checked it (the mode, the corners on the screen, sorted,
;           unequal): A bit 7 corners given, bit 6 SCREEN, bit 5 a fill,
;           bit 4 a border; RSI on the viewport (GVB: VWOX, VWOY, VWMX,
;           VWMY, words since 7e5, then the fill and the border: on into T0
;           and T1), RCL/RCH, RDL/RDH the border box's
;           first corner (x1 - 1, y1 - 1), RBL/RBH, RAL/RAH its second. The
;           viewport the whole screen; the border box drawn there, each side
;           clipped to the screen as any line; the viewport set (VIEW SCREEN
;           its points absolute: VWSX, VWSY its corner), the fill over it;
;           no corners (VIEW, VIEW SCREEN alone) the whole screen. Then the
;           cursor at its centre (GRPINI), and with a WINDOW on P1's WINRSC
;           maps it onto the new viewport
;   GVWGET  RDL/RDH VWMX, RBL/RBH VWMY, RAL/RAH VWSX, RCL/RCH VWSY (for
;           P1; 7e5: each a word)
;   VFILL   A an attribute (SETATR's): the viewport filled with it
;           (DOBOXF), CPAT back to ATRBYT's
VWRSTW:         LDA     GFLG
                AND     #$3F
                STA     GFLG
VWRST:          LDX     #VWON - VWOX
@z:             STZ     VWOX,X
                DEX
                BPL     @z
                LDA     GMAXX
                STA     VWMX
                LDA     GMAXX + 1
                STA     VWMX + 1
                LDA     GMAXY          ; 7e5: the mode's last y, a word
                STA     VWMY
                LDA     GMAXY + 1
                STA     VWMY + 1
                LDA     #$FF
                STA     LSTYL
                STA     LSTYL + 1
                RTS

GVIEW:          STA     GVF
                LDX     #GVBN - 1      ; the viewport, the fill and the border kept
@k:             LDA     RSI,X
                STA     GVB,X
                DEX
                BPL     @k
                LDA     KRPB           ; (GW4: the block ran over $0E, RBPB: FOUT's powers' bank, bank A, back)
                STA     RBPB
                JSR     VWRST
                BIT     GVF
                BPL     @end           ; VIEW alone: the whole screen
                LDA     GVF
                AND     #$10
                BEQ     @set
                LDA     GVB + 9        ; the border, one pixel outside
                JSR     SETATR
                LDX     #3             ; the second corner (and the cursor's,
@b:             LDA     RBL,X          ;   which DOLINE takes back for BOXLIN)
                STA     GXPOS,X
                STA     GRPACX,X
                DEX
                BPL     @b
                JSR     BOXLIN
@set:           LDX     #VWMY + 1 - VWOX ; the viewport
@v:             LDA     GVB,X
                STA     VWOX,X
                DEX
                BPL     @v
                INC     VWON
                BIT     GVF            ; VIEW SCREEN: its points absolute
                BVC     @f
                LDX     #VWMX - VWOX - 1
@s:             LDA     VWOX,X         ; (VWSX, VWSY as VWOX, VWOY, words)
                STA     VWSX,X
                DEX
                BPL     @s
@f:             LDA     GVF
                AND     #$20
                BEQ     @end
                LDA     GVB + 8        ; the fill
                JSR     VFILL
@end:           JSR     GRPINI         ; the cursor at the centre
                LDA     ATRBYT         ; CPAT back (the border's)
                JSR     SETATR
                BIT     GFLG           ; a WINDOW: onto the new viewport
                BPL     @x
                JSR     GVWGET
                JSR     A_WINRSC
@x:             RTS

GVWGET:         LDX     #VWSY + 1 - VWMX ; (VWMX to VWSY, words)
@g:             LDA     VWMX,X
                STA     RDL,X
                DEX
                BPL     @g
                RTS

VFILL:          JSR     SETATR
                STZ     RCL
                STZ     RCH
                STZ     RDL
                STZ     RDH
                LDA     VWMX
                STA     GXPOS
                LDA     VWMX + 1
                STA     GXPOS + 1
                LDA     VWMY
                STA     GYPOS
                LDA     VWMY + 1
                STA     GYPOS + 1
                JSR     DOBOXF
                LDA     ATRBYT
                JMP     SETATR

; --- The OEM's: GRPSIZ, PIXSIZ, GETFBC, SETATR ----------------------------------------------

; GRPSIZ: CX the last x (319, 639), DX the last y (199); 7e4: the
; viewport's (VWMX, VWMY; 7e5: a word).
GRPSIZ:         LDA     VWMX
                STA     RCL
                LDA     VWMX + 1
                STA     RCH
                LDA     VWMY
                STA     RDL
                LDA     VWMY + 1
                STA     RDH
                RTS

; PIXSIZ: A the bits a pixel (2, 1; 0 in SCREEN 0: no graphics), Z by it.
PIXSIZ:         LDX     GMODEV
                LDA     CS PIXBIT,X
                RTS

; GETFBC (carry set: the graphics' colours): A the foreground (SCREEN 1's
; 3, SCREEN 2's 1), X the background (0).
GETFBC:         LDX     GMODEV
                LDA     CS PIXFG,X
                LDX     #0
                RTS

; SETATR: A an attribute (0-255) made the current one, the mode's last
; colour for any past it (PC-BASIC's: PSET of 7 or 255 in SCREEN 1 is 3, of
; 2 in SCREEN 2 is 1), and SETC's pattern of it. Carry clear: every
; attribute is legal.
SETATR:         LDX     GMODEV
                CMP     CS PIXMSK,X
                BCC     :+
                LDA     CS PIXMSK,X
:               PHA
                JSR     CPATOF
                STA     CPAT
                PLA
                CLC
                RTS

; CPATOF (7e5): A an attribute (at most the mode's last) as a byte with it
; in every pixel: in each nibble in SCREEN 1 (a 4-bit tile's) and SCREEN 11,
; in every bit in SCREEN 2 and 12, SCREEN 10's (7g: and 13's) the byte
; itself. Y kept.
CPATOF:         LDX     GMODEV
                CPX     #GM_TILE
                BEQ     @n
                CPX     #GM_M11        ; 7e5: SCREEN 11 a nibble a pixel too
                BEQ     @n
                CPX     #GM_M10        ;   SCREEN 10 a byte: itself
                BEQ     @x
                CPX     #GM_M13        ;   7g: SCREEN 13's too
                BEQ     @x
                TAX                    ; a bit a pixel: 0 or every bit
                BEQ     @x
                LDA     #$FF
@x:             RTS
@n:             PHA                    ; a nibble a pixel
                ASL     A
                ASL     A
                ASL     A
                ASL     A
                STA     CPT
                PLA
                ORA     CPT
                RTS

; GTASPC (7e2; the OEM's, OEM.H names it): BX the screen's aspect x 256 and
; DX its inverse x 256, for CIRCLE's default and DRAW's A1 and A3: the IBM
; manual's 5/6 in SCREEN 1 and 5/12 in SCREEN 2 (pp. 30, 77), each x 256 to
; the nearest (213, 107; 307, 614: the owner's G8). SCREEN 0's (no
; graphics: CIRCLE and DRAW are Illegal function call there) 1.
GTASPC:         LDX     GMX
                LDA     CS ASPBX,X
                STA     RBL
                LDA     CS ASPBX + 1,X
                STA     RBH
                LDA     CS ASPDX,X
                STA     RDL
                LDA     CS ASPDX + 1,X
                STA     RDH
                RTS

;@@ p5/gfxoem.s
; The OEM's pixel routines, in block P5 (hw/oodos.md, "The plan, phase 7":
; 7e1, U2): the project's own. GENGRP.ASM calls them and the release leaves
; them to the OEM (OEM.H names them), so they are the OO-1's, written for
; the two frames P5's GMODE sets up (p5/p5.inc), and drawn by the CPU
; through aperture slot 1 in W1 (OOLIB's gxmem, the W1 contract):
;
;   SCALXY    CX, DX (x, y, signed) made a point of the screen: each clipped
;             to 0 and the mode's last (7e4: the viewport's, VWMX and VWMY);
;             carry set if both were on it already
;             (PSET, POINT, and BF's corners; a line's ends are clipped by
;             p5/gengrp.s's LINCLP)
;   MAPXYC    C, the graphics cursor, made the pixel at CX, DX (on the
;             screen), and the aperture put in W1 on its card bank. 7e4: CX,
;             DX the viewport's, its corner (VWOX, VWOY) added for the card,
;             CX and DX kept; MAPABS the same of a point of the screen
;   SETC      the cursor's pixel set to the attribute's colour (SETATR's)
;   READC     A the cursor's pixel's attribute
;   RIGHTC LEFTC DOWNC UPC   the cursor moved by a pixel (off the screen
;             too: nothing is drawn there, and the bank isn't mapped)
;   NSETCX    BX pixels from the cursor rightwards set (BX at least 1), a
;             byte at a time where the run covers a whole one
;   FETCHC STOREC   the cursor kept (in CSAV) and put back; REMAP: the
;             cursor's bank put back in slot 1 after a STOREC
;
; The cursor C is GXP, the byte's address in W1 ($4000-$7FFF), CBANK its
; bank in the page (the page is on a bank, GALIGN: so a byte's bank is its
; offset's top 2 bits), CMASK the pixel's bits in it, and for the tiles CXB
; (the byte in the tile's row, 0-3) and CY7 (the row in the tile, 0-7).
; SCREEN 1: the byte of (x, y) is (y / 8) x 1,280 + (x / 8) x 32 + (y mod 8)
; x 4 + (x mod 8) / 2 from the page, the left pixel in its high 4 bits
; (CMASK $F0, else $0F). SCREEN 2: y x 160 + x / 8, CMASK bit 7 - x mod 8,
; and the row's twin 80 bytes on, both written (SETC). The slot is moved
; only when the cursor crosses a bank (NEWBNK: GX_VMAP), so a line or box
; maps it once and at each 16 KB. The caller puts block 1 back (GX_W1BACK)
; once it has drawn, before it returns and before anything else runs: W1
; holds the aperture only inside a statement's drawing, which calls nothing
; resident and no BDOS function but gxmem's GX_VMAP.
;@@

; --- SCALXY -----------------------------------------------------------------------------------

SCALXY:         LDY     #0             ; Y: 1 once a coordinate was clipped
                LDA     RCH
                BPL     :+
                STZ     RCL            ; x < 0
                STZ     RCH
                INY
                BRA     @y
:               LDA     VWMX           ; x > the last
                CMP     RCL
                LDA     VWMX + 1
                SBC     RCH
                BCS     @y
                LDA     VWMX
                STA     RCL
                LDA     VWMX + 1
                STA     RCH
                INY
@y:             LDA     RDH
                BPL     :+
                STZ     RDL
                STZ     RDH
                INY
                BRA     @f
:               LDA     VWMY           ; y > the last (7e5: a word)
                CMP     RDL
                LDA     VWMY + 1
                SBC     RDH
                BCS     @f
                LDA     VWMY
                STA     RDL
                LDA     VWMY + 1
                STA     RDH
                INY
@f:             CPY     #1             ; C: Y 0, on the screen
                ROL     A
                EOR     #1
                LSR     A
                RTS

; --- MAPXYC -----------------------------------------------------------------------------------

MAPXYC:         LDA     RCL            ; 7e4: the viewport's corner added, CX and DX kept
                PHA
                CLC
                ADC     VWOX
                STA     RCL
                LDA     RCH
                PHA
                ADC     VWOX + 1
                STA     RCH
                LDA     RDL
                PHA
                CLC
                ADC     VWOY
                STA     RDL
                LDA     RDH            ; (7e5: y a word)
                PHA
                ADC     VWOY + 1
                STA     RDH
                JSR     MAPABS
                PLA
                STA     RDH
                PLA
                STA     RDL
                PLA
                STA     RCH
                PLA
                STA     RCL
                RTS

MAPABS:         STZ     T3             ; 7e5: the offset's third byte (MAPC's)
                LDX     GMX
                JMP     (.loword(MAPV - 2),X)

; The tiles: T2:T1 the byte's offset (above).
MAPT:           LDA     RDL            ; (y mod 8) x 4
                AND     #7
                STA     CY7
                ASL     A
                ASL     A
                STA     T0
                LDA     RCL            ; + (x mod 8) / 2
                LSR     A
                AND     #3
                STA     CXB
                ORA     T0
                STA     T0
                LDA     RCL            ; + (x / 8) x 32
                AND     #$F8
                STA     T1
                LDA     RCH
                STA     T2
                ASL     T1
                ROL     T2
                ASL     T1
                ROL     T2
                LDA     T1
                ORA     T0
                STA     T1
                LDA     RDL            ; + (y / 8) x 1,280: x 5 in the high byte
                LSR     A
                LSR     A
                LSR     A
                STA     T0
                ASL     A
                ASL     A
                ADC     T0
                ADC     T2
                STA     T2
                LDA     RCL            ; the left pixel: the high 4 bits
                LSR     A
                LDA     #$F0
                BCC     MAPC
                LDA     #$0F
                BRA     MAPC

; The mono rows: T2:T1 = y x 160 + x / 8.
MAPM:           LDA     RDL            ; y x 32
                STA     T1
                STZ     T2
                LDX     #5
                JSR     MSHL
                LDX     #2             ; y x 128
                ; (on into MROW)
; MROW (7e5): T2:T1 + T2:T1 x 2^X (a row's offset, its two parts), then MXB.
MROW:           LDA     T1
                STA     T4
                LDA     T2
                STA     T5
                JSR     MSHL
                CLC
                LDA     T1
                ADC     T4
                STA     T1
                LDA     T2
                ADC     T5
                STA     T2
; MXB (7e5): + x / 8, CMASK x's bit (bit 7 the leftmost), on into MAPC.
MXB:            LDA     RCH            ; + x / 8
                STA     T4
                LDA     RCL
                LSR     T4
                ROR     A
                LSR     T4
                ROR     A
                LSR     A
                CLC
                ADC     T1
                STA     T1
                BCC     :+
                INC     T2
:               LDA     RCL
                AND     #7
                TAX
                LDA     CS BIT7,X
; MAPC: CMASK A; GXP the offset T2:T1's place in W1, its bank mapped. 7e5:
; the offset three bytes, T3 the third: its bank its bits 14 and up.
MAPC:           STA     CMASK
                CLC                    ; (GW4: GXP the byte itself, the page's place in the aperture (GAP, p5/gfx.s)
                LDA     T1             ; + the offset; no slot, so no bank to map)
                ADC     GAP
                STA     GXP
                LDA     T2
                ADC     GAP + 1
                STA     GXP + 1
                LDA     T3
                ADC     GAP + 2
                STA     GXP + 2
                RTS
                LDA     T1
                STA     GXP
                LDA     T2
                AND     #$3F
                ORA     #>G_CPU
                STA     GXP + 1
                LDA     T2             ; its bank: T3 x 4 and T2's top 2 bits
                ASL     A
                ROL     T3
                ASL     A
                ROL     T3
                LDA     T3
                ; (on into NEWBNK)

; NEWBNK: the page's bank A (0-2; 7e5: to the mode's last, GNBNK's, 0-7;
; 7g: 0-29, SCREEN 13's) in slot 1 and W1 (GX_VMAP), CBANK A; GXP kept. A
; bank off the page (past the screen: no pixel is drawn there) is only noted.
NEWBNK:         STA     CBANK
                RTS                    ; (GW4: nothing to map)

; MSHL (7e5): T2:T1 shifted left X times (X at least 1).
MSHL:           ASL     T1
                ROL     T2
                DEX
                BNE     MSHL
                RTS

; The OO-1's (7e5): SCREEN 10, a byte a pixel, 256 a row: the offset y x
; 256 + x; SCREEN 11, a nibble a pixel, the left high, 256 bytes a row: y x
; 256 + x / 2; SCREEN 12, a bit, 80 bytes a row: y x 80 + x / 8 (y x 16 +
; y x 64).
MAP10:          LDA     RCL
                STA     T1
                LDA     #$FF
MAPY:           LDX     RDL            ; T3:T2 y
                STX     T2
                LDX     RDH
                STX     T3
                JMP     MAPC           ; (GW4: MAPC's sum out of a branch's reach)

MAP11:          LDA     RCH
                LSR     A
                LDA     RCL
                ROR     A
                STA     T1
                LDA     #$F0           ; x even: the high nibble
                BCC     MAPY
                LDA     #$0F
                BRA     MAPY

MAP12:          LDA     RDL            ; y x 16
                STA     T1
                LDA     RDH
                STA     T2
                LDX     #4
                JSR     MSHL
                LDX     #2             ; + y x 64
                JMP     MROW

; REMAP: after STOREC, the cursor's bank mapped if a move left another.
REMAP:          LDA     CBANK
                CMP     MAPBANK
                BNE     NEWBNK
                RTS

; --- SETC, READC, NSETCX ----------------------------------------------------------------------

SETC:           LDX     GMX
                JMP     (.loword(SETV - 2),X)

SETT:           LDA     GXA            ; the old pixel's bits replaced by CPAT's
                EOR     CPAT
                AND     CMASK
                EOR     GXA
                STA     GXA
                RTS

SETM:           LDA     GXA
                EOR     CPAT
                AND     CMASK
                EOR     GXA
                STA     GXA
                BRA     @same          ; (GW4: the twin 80 bytes on, the long pointer's own carry)
                LDA     GXP + 1        ; its twin 80 bytes on, in this bank?
                CMP     #>(G_CPU + G_BANK - 80)
                BCC     @same
                BNE     @next
                LDA     GXP
                CMP     #<(G_CPU + G_BANK - 80)
                BCS     @next
@same:          LDY     #80
                LDA     GXA,Y
                EOR     CPAT
                AND     CMASK
                EOR     GXA,Y
                STA     GXA,Y
                RTS
@next:          LDA     GXP            ; in the next: there, then back
                PHA
                LDA     GXP + 1
                PHA
                CLC
                LDA     GXP
                ADC     #80
                STA     GXP
                LDA     GXP + 1
                ADC     #0
                SEC
                SBC     #>G_BANK
                STA     GXP + 1
                LDA     CBANK
                INC     A
                JSR     NEWBNK
                JSR     SETT
                LDA     CBANK
                DEC     A
                JSR     NEWBNK
                PLA
                STA     GXP + 1
                PLA
                STA     GXP
                RTS

; READC: 7e5, by the mode's bits a pixel (PIXBIT): a nibble's (SCREEN 1's
; tiles, SCREEN 11), the left down 4 bits; a byte's (SCREEN 10) itself; a
; bit's 0 or 1.
READC:          LDA     GXA
                AND     CMASK
                LDX     GMODEV
                LDYX    PIXBIT
                DEY
                BEQ     @m             ; a bit
                BIT     CMASK          ; the left pixel, or the byte: bit 7
                BPL     @x
                CPY     #7
                BEQ     @x             ; the byte
                LSR     A
                LSR     A
                LSR     A
                LSR     A
@x:             RTS
@m:             CMP     #1             ; mono: 0 or 1
                LDA     #0
                ROL     A
                RTS

; NSETCX: a whole byte at once where the run covers it (CMASK at its first
; pixel and a byte's pixels left): SETC with every bit, then RIGHTC from its
; last pixel to the next byte's first.
NSETCX:         LDX     GMODEV
                LDA     CMASK
                CMP     CS NSFST - 1,X
                BNE     @one
                LDA     RBH
                BNE     @byte
                LDA     RBL
                CMP     CS NSPPB - 1,X
                BCC     @one
@byte:          LDA     #$FF
                STA     CMASK
                JSR     SETC
                LDX     GMODEV
                LDA     CS NSLST - 1,X
                STA     CMASK
                JSR     RIGHTC
                LDX     GMODEV
                SEC
                LDA     RBL
                SBC     CS NSPPB - 1,X
                STA     RBL
                BCS     @n
                DEC     RBH
                BRA     @n
@one:           JSR     SETC
                JSR     RIGHTC
                LDA     RBL
                BNE     :+
                DEC     RBH
:               DEC     RBL
@n:             LDA     RBL
                ORA     RBH
                BNE     NSETCX
                RTS

; --- FETCHC, STOREC ---------------------------------------------------------------------------

FETCHC:         LDX     #CSIZ - 1
@c:             LDA     CBANK,X
                STA     CSAV,X
                DEX
                BPL     @c
                LDA     GXP
                STA     CSAVP
                LDA     GXP + 1
                STA     CSAVP + 1
                LDA     GXP + 2
                STA     CSAVP + 2
                RTS

STOREC:         LDX     #CSIZ - 1
@c:             LDA     CSAV,X
                STA     CBANK,X
                DEX
                BPL     @c
                LDA     CSAVP
                STA     GXP
                LDA     CSAVP + 1
                STA     GXP + 1
                LDA     CSAVP + 2
                STA     GXP + 2
                RTS

; --- The moves --------------------------------------------------------------------------------

RIGHTC:         LDX     GMX
                JMP     (.loword(RIGHTV - 2),X)

LEFTC:          LDX     GMX
                JMP     (.loword(LEFTV - 2),X)

DOWNC:          LDX     GMX
                JMP     (.loword(DOWNV - 2),X)

UPC:            LDX     GMX
                JMP     (.loword(UPV - 2),X)

; The tiles. Right: the right pixel of the byte, else the next byte, the
; next tile's from the row's last (32 - 3 on).
RIGHTT:         LDA     CMASK
                EOR     #$FF
                STA     CMASK
                BPL     MVX            ; $0F: the same byte
                LDA     CXB
                CMP     #3
                BEQ     @t
                INC     CXB
                INC     GXP
                BNE     MVX
                INC     GXP + 1
                BRA     BANKUP
@t:             STZ     CXB
                LDA     #29
ADDP:           CLC
                ADC     GXP
                STA     GXP
                BCC     MVX
                INC     GXP + 1
; BANKUP: past W1's $7FFF: on into the next bank.
BANKUP:         LDA     GXP + 1
                BNE     MVX            ; (GW4: GXP's high byte carried to 0: the next bank)
                INC     GXP + 2
                RTS
                BPL     MVX
                SEC
                SBC     #>G_BANK
                STA     GXP + 1
                LDA     CBANK
                INC     A
                JMP     NEWBNK

MVX:            RTS

; The mono rows: a bit right or left (the next or last byte past its end),
; two rows (160 bytes) down or up.
RIGHTM:         LSR     CMASK
                BCC     MVX
                ROR     CMASK          ; $80
                INC     GXP
                BNE     MVX
                INC     GXP + 1
                BRA     BANKUP

LEFTM:          ASL     CMASK
                BCC     MVX
                ROL     CMASK          ; $01
                LDA     #1
                BRA     SUBP

DOWNM:          LDA     #160
                BRA     ADDP

UPM:            LDA     #160
                BRA     SUBP

LEFTT:          LDA     CMASK
                EOR     #$FF
                STA     CMASK
                BMI     MVX            ; $F0: the same byte
                LDA     CXB
                BEQ     @t
                DEC     CXB
                LDA     #1
                BRA     SUBP
@t:             LDA     #3
                STA     CXB
                LDA     #29
SUBP:           STA     T7
                SEC
                LDA     GXP
                SBC     T7
                STA     GXP
                BCS     MVX            ; (GW4: no borrow, no bank)
                DEC     GXP + 1
; BANKDN: below W1's $4000: on into the bank before.
BANKDN:         LDA     GXP + 1
                INC     A              ; (GW4: past $xx0000, from $FF: the bank before)
                BNE     MVX
                DEC     GXP + 2
                RTS
                CMP     #>G_CPU
                BCS     MVX
                ADC     #>G_BANK
                STA     GXP + 1
                LDA     CBANK
                DEC     A
                JMP     NEWBNK

; Down: 4 bytes on in the tile, or the next tile row's (1,280 - 28 on).
DOWNT:          LDA     CY7
                CMP     #7
                BEQ     @r
                INC     CY7
                LDA     #4
                JMP     ADDP
@r:             STZ     CY7
                CLC
                LDA     GXP
                ADC     #<(1280 - 28)
                STA     GXP
                LDA     GXP + 1
                ADC     #>(1280 - 28)
                STA     GXP + 1
                BCC     MV2            ; (GW4: the carry, into the bank byte)
                INC     GXP + 2
                RTS

UPT:            LDA     CY7
                BEQ     @r
                DEC     CY7
                LDA     #4
                BRA     SUBP
@r:             LDA     #7
                STA     CY7
                SEC
                LDA     GXP
                SBC     #<(1280 - 28)
                STA     GXP
                LDA     GXP + 1
                SBC     #>(1280 - 28)
                STA     GXP + 1
                BCS     MV2            ; (GW4: the borrow, from the bank byte)
                DEC     GXP + 2
                RTS

; 7e5: SCREEN 12's rows, 80 bytes; SCREEN 11's nibbles (a byte for two);
; SCREEN 10's bytes; both 256 bytes a row, GXP's high byte.
DOWN12:         LDA     #80
                JMP     ADDP

UP12:           LDA     #80
                JMP     SUBP

RIGHT11:        LDA     CMASK
                EOR     #$FF
                STA     CMASK
                BPL     MV2            ; $0F: the same byte
RIGHT10:        INC     GXP
                BNE     MV2
DOWN256:        INC     GXP + 1
                JMP     BANKUP

LEFT11:         LDA     CMASK
                EOR     #$FF
                STA     CMASK
                BMI     MV2            ; $F0: the same byte
LEFT10:         LDA     #1
                JMP     SUBP

UP256:          DEC     GXP + 1
                JMP     BANKDN

MV2:            RTS

; 7g (G2a): SCREEN 13, bitmap 640, a byte a pixel, 1,024 bytes a row: the
; offset y x 1,024 + x, its bytes T1 x's low, T2 y's low 6 bits x 4 and x's
; high, T3 y / 64 (no multiply: y shifted).
MAP13:
; (GW4: OODOS 2.x's SCREEN 13 surface is 640 wide, its rows 640 bytes, the card's pitch: the offset y x 640 + x,
; y x 5 shifted 7 left, T3:T2:T1)
                LDA     RDL
                STA     T1
                LDA     RDH
                STA     T2
                ASL     T1
                ROL     T2
                ASL     T1
                ROL     T2
                CLC
                LDA     T1
                ADC     RDL
                STA     T1
                LDA     T2
                ADC     RDH
                STA     T2             ; y x 5
                LDA     #0
                LSR     T2
                ROR     T1
                ROR     A              ; x 128: T2:T1:A
                CLC
                ADC     RCL            ; + x
                PHA
                LDA     T1
                ADC     RCH
                TAX
                LDA     T2
                ADC     #0
                STA     T3
                STX     T2
                PLA
                STA     T1
                LDA     #$FF
                JMP     MAPC
                LDA     RDH
                STA     T3
                LDA     RDL
                ASL     A
                ROL     T3
                ASL     A
                ROL     T3
                ORA     RCH
                STA     T2
                LDA     RCL
                STA     T1
                LDA     #$FF
                JMP     MAPC

; 7g: SCREEN 13's rows, 1,024 bytes: GXP's high byte by 4.
DOWN13:
                CLC                    ; (GW4: 640 bytes on, the carry into the bank byte)
                LDA     GXP
                ADC     #<640
                STA     GXP
                LDA     GXP + 1
                ADC     #>640
                STA     GXP + 1
                BCC     @x
                INC     GXP + 2
@x:             RTS
                LDA     #4
                CLC
                ADC     GXP + 1
                STA     GXP + 1
                JMP     BANKUP

UP13:
                SEC                    ; (GW4: 640 back)
                LDA     GXP
                SBC     #<640
                STA     GXP
                LDA     GXP + 1
                SBC     #>640
                STA     GXP + 1
                BCS     @x
                DEC     GXP + 2
@x:             RTS
                LDA     GXP + 1
                SEC
                SBC     #4
                STA     GXP + 1
                JMP     BANKDN

; --- PAINT's (7e2, U1): SCANR, SCANL, TUPC, TDOWNC, PNTINI, PSTOR -------------------------

; The OEM's routines ADVGRP.ASM's PAINT calls and the release leaves to the
; OEM (OEM.H names them), the OO-1's, their contracts read from how PAINT
; uses them. PAINT keeps the cursor's pixel (PNX, PNY) beside C, so a queue
; entry is (x, y), re-made by PSTOR (MAPXYC), and the edges are known.
; READC's attribute is compared with the border's (PBORD, PNTINI's) and the
; fill's (ATRBYT, SETATR's).
;
;   SCANR   DX the skip count. Over border pixels rightwards while DX is
;           above 0, DX less one each; none left, or the screen's edge: BX
;           0. Else PCSX the run's first pixel's x, and each pixel from it
;           that isn't the border set to the fill, to the border or the
;           edge: BX the count, CL 1 if any pixel changed (else 0), DX what
;           was left, the cursor one past the run (x the last + 1 at the
;           edge: nothing is drawn there)
;   SCANL   from the pixel left of the cursor leftwards, the same without
;           the skip: BX the count, CL the flag; the cursor left at the
;           run's leftmost pixel (the cursor's own if none)
;   TUPC    a row up, TDOWNC down: carry set, and no move, at row 0 or 199
;           (7e4: the viewport's last, VWMY; 7e5: PNY a word)
;   PNTINI  A the border's attribute: past the mode's last colour the last
;           (as SETATR); carry clear (every attribute is legal)
;   PSTOR   C made (RCL/RCH, PNY), PNX that x (MAPXYC); DX kept
SCANR:          STZ     RCL
@skip:          LDA     VWMX           ; past the edge: none (7e4: the viewport's)
                CMP     PNX
                LDA     VWMX + 1
                SBC     PNX + 1
                BCC     @none
                JSR     READC
                CMP     PBORD
                BNE     @run
                LDA     RDL            ; a border pixel skipped
                BNE     :+
                DEC     RDH
:               DEC     RDL
                JSR     RIGHTC
                INCW    PNX
                LDA     RDL
                ORA     RDH
                BNE     @skip
@none:          STZ     RBL
                STZ     RBH
                RTS
@run:           LDX     PNX            ; (A the pixel, kept)
                STX     PCSX
                LDX     PNX + 1
                STX     PCSX + 1
                LDX     TBGF           ; 7e4: the run all the background's, so far
                STX     TALLB
                STZ     RBL
                STZ     RBH
                BRA     @in
@r:             LDA     VWMX           ; the edge: the run's end
                CMP     PNX
                LDA     VWMX + 1
                SBC     PNX + 1
                BCC     @x
                JSR     READC
@in:            CMP     PBORD
                BEQ     @x
                JSR     PCHG
                INCW    RBL
                JSR     RIGHTC
                INCW    PNX
                BRA     @r
@x:             JMP     TEND

SCANL:          STZ     RBL
                STZ     RBH
                STZ     RCL
                LDX     TBGF           ; 7e4: (SCANR's)
                STX     TALLB
@l:             LDA     PNX             ; x 0: the edge
                ORA     PNX + 1
                BEQ     @x
                JSR     LEFTC
                DECW    PNX
                JSR     READC
                CMP     PBORD
                BEQ     @back
                JSR     PCHG
                INCW    RBL
                BRA     @l
@back:          JSR     RIGHTC         ; the border: back to the run's leftmost
                INCW    PNX
@x:             JMP     TEND

TUPC:           LDA     PNY
                ORA     PNY + 1
                BEQ     TEDGE
                DECW    PNY
                JSR     UPC
                JSR     TROWS          ; 7e4: the tile's row
                CLC
                RTS

TDOWNC:         LDA     PNY
                CMP     VWMY
                LDA     PNY + 1
                SBC     VWMY + 1
                BCS     TEDGE
                INCW    PNY
                JSR     DOWNC
                JSR     TROWS
                CLC
                RTS

TEDGE:          SEC
                RTS

PNTINI:         LDX     GMODEV
                CMP     CS PIXMSK,X
                BCC     :+
                LDA     CS PIXMSK,X
:               STA     PBORD
                CLC
                RTS

PSTOR:          LDA     RCL
                STA     PNX
                LDA     RCH
                STA     PNX + 1
                LDA     RDH            ; DX kept (an entry's count)
                PHA
                LDA     RDL
                PHA
                LDA     PNY
                STA     RDL
                LDA     PNY + 1
                STA     RDH
                JSR     MAPXYC
                PLA
                STA     RDL
                PLA
                STA     RDH
                ; (on into TROWS: 7e4, the tile's row)

; --- PAINT's tiles (7e4) --------------------------------------------------------------------

; The OO-1's (the IBM manual's pp. 236-245; the source has no tiles). A
; string paint is a tile of 1-64 bytes, copied by PAINTP (p5/advgrp.s) to
; TXBUF before the aperture is mapped (TXBUF is below $4000: readable with
; the aperture in W1; the home block's PAINT stub emptied it, TXSYNC). Row y
; takes byte y MOD TLEN; each byte's pixels across from the high bits (2
; bits a pixel in SCREEN 1, 1 in SCREEN 2), the pixel at x MOD 4 or 8 of
; the viewport's own x (the owner's answer 7). The background (TBG, a
; string's first byte) lets the fill pass through rows already painted with
; it: a run that changed nothing still counts as painted when its old pixels
; are all the background's row pattern (TEND).
;
;   TROWS   PNY's row of the tile split into TCOL (a pixel's colour at each
;           place); nothing if no tile
;   TSET    the tile's set-up, after the parse: TBITS, TPN, TPM, the
;           background's row (TBGP)
;   PCHG    A a run's pixel's old value (not the border): set to the fill's
;           (ATRBYT's, or the tile's at PNX, CPAT its pattern), RCL 1 if it
;           changed
;   TEND    a run's end: with a background, RCL 1 if every pixel of the run
;           was the background's
TROWS:          BIT     TILEF
                BPL     TRX
                LDA     PNY            ; y MOD TLEN (7e5: y a word)
                LDX     PNY + 1
@m:             SEC
@n:             SBC     TLEN
                BCS     @n
                DEX
                BPL     @m
                ADC     TLEN           ; (C clear)
                TAY
                LDA     TXBUF,Y
                LDY     #0
                ; (on into TSPLIT)
; TSPLIT: the tile byte A's pixels' colours to TCOL + Y on.
TSPLIT:         STA     TROW
                TYA
                CLC
                ADC     TPN
                STA     TTOP
@p:             LDA     #0
                LDX     TBITS
@b:             ASL     TROW
                ROL     A
                DEX
                BNE     @b
                STA     TCOL,Y
                INY
                CPY     TTOP
                BNE     @p
TRX:            RTS

TSET:           JSR     PIXSIZ         ; 2, 1: a pixel's bits (7e5: 8, 4, 1 too)
                STA     TBITS
                LDA     CS TPNT - 1,X  ; the pixels a byte: 4, 8 (1, 2, 8); less one
                STA     TPN
                DEC     A
                STA     TPM
                LDA     TBG
                LDY     #TBGP - TCOL
                BRA     TSPLIT

PCHG:           BIT     TILEF
                BMI     @t
                CMP     ATRBYT
                BEQ     @x
@s:             LDA     #1             ; changed
                STA     RCL
                JMP     SETC
@t:             TAY                    ; the tile's pixel here
                LDA     PNX
                AND     TPM
                TAX
                TYA
                CMP     TBGP,X
                BEQ     :+
                STZ     TALLB          ; not the background's
:               CMP     TCOL,X
                BEQ     @x
                LDA     TCOL,X         ; its pattern, as SETATR's
                JSR     CPATOF
                STA     CPAT
                BRA     @s
@x:             RTS

TEND:           BIT     TILEF
                BPL     @x
                LDA     TALLB
                BEQ     @x
                LDA     RBL
                ORA     RBH
                BEQ     @x
                LDA     #1
                STA     RCL
@x:             RTS

; --- GET and PUT's rows, DEF SEG's bytes (7e3, U1): PGINIT, NREAD, NWRITE ---------------

; The OEM's routines ADVGRP.ASM's GET and PUT call and the release leaves to
; the OEM (OEM.H names PGINIT, NREAD and NWRITE), the OO-1's: their contract
; read from PGLOOP's use (a row from the cursor rightwards, the cursor left
; at the row's first pixel for PGLOOP's DOWNC), their format the IBM
; manual's (pp. 116-117): each pixel PIXSIZ bits, high bits first, the row
; left-justified on a byte, its last byte's spare bits 0, the bytes in
; screen order. While the aperture is in W1 the array may not be readable
; (any of it may lie in $4000-$7FFF), so each row passes through TXBUF
; (LOWRAM, below $4000, which the home block's stubs emptied by TXSYNC, and
; nothing in a GET or PUT prints): NREAD reads the row into TXBUF, puts block
; 1 back and copies it to the array; NWRITE copies it from the array with
; block 1 in W1, then draws it from TXBUF. Each maps the cursor's bank again
; after (NEWBNK). Nothing here can end in an error.
;
;   PGINIT  RBL/RBH the bits a row, RSI the data's address, A the action (0
;           OR, 1 AND, 2 PRESET, 3 PSET, 4 XOR: GFUNTB's order), the cursor
;           at the row's first pixel (MAPXYC): the bytes a row, the pixels
;           (the bits over PIXSIZ, the source's: a part pixel isn't drawn),
;           the byte path's bytes, CPAT kept (GPCPAT, for the caller to put
;           back)
;   NREAD   GET's row: the cursor's row into the array at RSI, RSI past it
;   NWRITE  PUT's: the array's row at RSI onto the screen by the action,
;           RSI past it
;   GROWR GROWW   the row to or from (PTR) alone (DEF SEG's pieces through
;           TXBUF, and PEEK's and POKE's byte, DSVAL)
;   GPSETN  GROWR and GROWW set for A whole CGA bytes by PSET (DEF SEG)
;
; A pixel: READC, the action with the array's bits (GOPP), SETC with the new
; value's pattern in CPAT, RIGHTC. The byte paths (the owner's answer 4),
; where the row starts on a CGA byte (SCREEN 2 x MOD 8 = 0, SCREEN 1 x MOD
; 4 = 0): a CGA byte at a time (GBRD, GBWR), SCREEN 2's the card byte itself,
; its twin row written after in a second pass from the results, SCREEN 1's
; two tile bytes of two nibbles each (T16, TNIB), the action on them bit by
; bit (GOPB); the rest of the row by the pixels.
PGINIT:         STA     GPACT
                ASL     A
                TAX
                LDA     CS GOPT,X
                STA     GOPV
                LDA     CS GOPT + 1,X
                STA     GOPV + 1
                LDA     CPAT
                STA     GPCPAT
                LDX     GMODEV
                LDA     CS PIXMSK,X    ; a pixel's bits: 3, 1
                STA     GOU
                LDA     CS GOUBT - 1,X ; a byte's: $33 (two nibbles), $FF
                STA     GOUB
                JSR     PIXSIZ
                STA     GPPN
                LDA     RBL            ; 7e5: the row's bits, for its pieces (PGPCE)
                STA     GPRB
                LDA     RBH
                STA     GPRB + 1
                RTS

; PGPCE (7e5): the row's next piece, GPRL its bits left: at most 1,024 bits
; (TXBUF's 128 bytes; a row of SCREEN 10 or 11 is up to 2,048), GPRL less
; them. Its bytes, its whole CGA bytes if it starts on one and its pixels
; after (7e3's PGINIT's): every piece but the last is whole bytes, so the
; next starts on a byte of the array.
PGPCE:          LDA     GPRL + 1
                CMP     #>1024
                BCC     @all
                STZ     RBL
                LDA     #>1024
                STA     RBH
                BRA     @s
@all:           LDA     GPRL
                STA     RBL
                LDA     GPRL + 1
                STA     RBH
@s:             SEC
                LDA     GPRL
                SBC     RBL
                STA     GPRL
                LDA     GPRL + 1
                SBC     RBH
                STA     GPRL + 1
                LDA     RBL            ; T2 the bits past the whole bytes, T0 those
                AND     #7             ; (a piece's at most 1,024 bits)
                STA     T2
                LDA     RBH
                STA     T1
                LDA     RBL
                LDX     #3
@b:             LSR     T1
                ROR     A
                DEX
                BNE     @b
                STA     T0
                LDX     T2             ; the bytes a row: and one for a part
                CPX     #1
                ADC     #0
                STA     GPBYT
                LDA     RBL            ; the pixels, unaligned: all of them
                STA     GPN0
                LDA     RBH
                STA     GPN0 + 1
; GPNB: the whole CGA bytes, if the row starts on one (8 bits each, either
; mode); GPN0 the pixels after.
                STZ     GPNB
                LDX     GMODEV
                LDA     CMASK
                CMP     CS NSFST - 1,X
                BNE     @p
                CPX     #GM_TILE
                BNE     :+
                LDA     CXB            ; SCREEN 1: a tile byte pair's first
                LSR     A
                BCS     @p
:               LDA     T0
                STA     GPNB
                LDA     T2
                STA     GPN0
                STZ     GPN0 + 1
@p:             LDA     GPPN           ; bits over PIXSIZ: the pixels (a part pixel left;
@d:             LSR     A              ; 7e5: PIXSIZ 1, 2, 4 or 8)
                BEQ     :+
                LSR     GPN0 + 1
                ROR     GPN0
                BRA     @d
:               RTS

; GPSETN: A whole CGA bytes, by PSET (DEF SEG's page).
GPSETN:         STA     GPNB
                STZ     GPN0
                STZ     GPN0 + 1
                LDA     #3
                STA     GPACT
                LDA     #<GBPS
                STA     GOPV
                LDA     #>GBPS
                STA     GOPV + 1
                RTS

; NREAD, NWRITE: a row through TXBUF (above); then RSI past it (GADV) and
; the cursor's bank mapped again. 7e5: in pieces (PGPCE), the cursor
; carried on from one to the next and put back at the row's first pixel
; after the last (GBACK).
NREAD:          JSR     FETCHC
                JSR     GPROW
@p:             JSR     PGPCE
                JSR     GPTX
                JSR     GROWR1
                JSR     GX_W1BACK
                LDY     #0
@c:             LDA     TXBUF,Y
                STA     (RSI),Y
                INY
                CPY     GPBYT
                BNE     @c
                JSR     GADV
                JSR     GPMORE
                BNE     @p
                JMP     GBACK

NWRITE:         JSR     FETCHC
                JSR     GPROW
@p:             JSR     PGPCE
                JSR     GX_W1BACK
                LDY     #0
@c:             LDA     (RSI),Y
                STA     TXBUF,Y
                INY
                CPY     GPBYT
                BNE     @c
                JSR     GADV
                JSR     GPTX
                JSR     GROWW1
                JSR     GPMORE
                BNE     @p
                JMP     GBACK

; GPROW (7e5): GPRL the row's bits; GPMORE: Z if none are left.
GPROW:          LDA     GPRB
                STA     GPRL
                LDA     GPRB + 1
                STA     GPRL + 1
                RTS

GPMORE:         LDA     GPRL
                ORA     GPRL + 1
                RTS

GADV:           CLC
                LDA     RSI
                ADC     GPBYT
                STA     RSI
                BCC     :+
                INC     RSI + 1
:               LDA     CBANK
                JMP     NEWBNK

GPTX:           LDA     #<TXBUF
                STA     PTR
                LDA     #>TXBUF
                STA     PTR + 1
                RTS

; GROWR: the row into (PTR): GPNB CGA bytes, then GPN0 pixels packed. The
; cursor back at the row's first pixel (GBACK). 7e5: GROWR1 the same, the
; cursor left past the row (NREAD's pieces).
GROWR:          JSR     FETCHC
                JSR     GROWR1
GBACK:          JSR     STOREC
                JMP     REMAP

GROWR1:         LDY     #0
                LDX     GPNB
                BEQ     :+
                JSR     GBRD
:               JSR     GPPX
@px:            LDA     GPN
                ORA     GPN + 1
                BEQ     @end
                JSR     READC
                AND     GOU
                LDX     GPPN
@s:             ASL     GPBB
                DEX
                BNE     @s
                ORA     GPBB
                STA     GPBB
                CLC
                LDA     GPBN
                ADC     GPPN
                STA     GPBN
                CMP     #8
                BCC     :+
                JSR     GPSTB
:               JSR     RIGHTC
                DECW    GPN
                BRA     @px
@end:           LDA     GPBN           ; a part byte: left-justified, its spare bits 0
                BEQ     GPRTS
@al:            ASL     GPBB
                INC     GPBN
                LDA     GPBN
                CMP     #8
                BCC     @al
GPSTB:          LDA     GPBB
                LDY     GPI
                STA     (PTR),Y
                INC     GPI
                STZ     GPBN
GPRTS:          RTS

; GPPX: the pixel loop's start, Y the buffer's place.
GPPX:           STY     GPI
                STZ     GPBN
                LDA     GPN0
                STA     GPN
                LDA     GPN0 + 1
                STA     GPN + 1
                RTS

; GROWW: the row from (PTR), by the action: GPNB CGA bytes, then GPN0 pixels;
; SCREEN 2's byte path's twin row last. The cursor back (GBACK). 7e5:
; GROWW1 the same, the cursor left past the row but for SCREEN 2's twin.
GROWW:          JSR     FETCHC
                JSR     GROWW1
                JMP     GBACK

GROWW1:         STZ     GTWD
                LDY     #0
                LDX     GPNB
                BEQ     :+
                JSR     GBWR
:               JSR     GPPX
@px:            LDA     GPN
                ORA     GPN + 1
                BEQ     @end
                LDA     GPBN           ; the array's next bits
                BNE     :+
                LDY     GPI
                LDA     (PTR),Y
                STA     GPBB
                INC     GPI
                LDA     #8
                STA     GPBN
:               LDA     #0
                LDX     GPPN
@g:             ASL     GPBB
                ROL     A
                DEX
                BNE     @g
                STA     GPV
                SEC
                LDA     GPBN
                SBC     GPPN
                STA     GPBN
                JSR     READC
                STA     GOLD
                LDA     GPV
                JSR     GOPP
                AND     GOU
                JSR     CPATOF         ; its pattern (SETATR's)
                STA     CPAT
                JSR     SETC
                JSR     RIGHTC
                DECW    GPN
                BRA     @px
@end:           LDX     GMX            ; SCREEN 2's byte path: the twin row, 80 on,
                CPX     #2 * GM_MONO   ; unless GBWR wrote it
                BNE     @b
                LDA     GTWD
                BNE     @b
                LDA     GPNB
                BNE     :+
@b:             RTS
:
                JSR     STOREC
                JSR     REMAP
                LDA     #80
                JSR     ADDP
                LDX     GPNB
                LDY     #0
@w:             LDA     (PTR),Y
                STA     GXA
                INY
                INC     GXP
                BNE     :+
                JSR     GNXHI
:               DEX
                BNE     @w
                RTS

; GBRD: X CGA bytes from the cursor into (PTR),Y on; Y and the cursor past
; them.
GBRD:           STX     GDN
                LDX     GMX
                CPX     #2 * GM_TILE
                BEQ     @t
                CLC                    ; SCREEN 2: by Y at once (Y 0, the row's start) where
                LDA     GXP            ; they don't pass W1's end
                ADC     GDN
                LDA     GXP + 1
                ADC     #0
                LDX     GDN
@f:             LDA     GXA,Y
                STA     (PTR),Y
                INY
                DEX
                BNE     @f
                BRA     GSKIP
@m:             LDA     GXA
                STA     (PTR),Y
                INY
                INC     GXP
                BNE     :+
                JSR     GNXHI
:               DEC     GDN
                BNE     @m
                RTS
@t:             LDA     GXA            ; SCREEN 1: two tile bytes, the left pixel high
                JSR     TNIB
                ASL     A
                ASL     A
                ASL     A
                ASL     A
                STA     GOT
                INC     GXP            ; (never wraps: the pair's first byte is 0 or 2 mod 4)
                LDA     GXA
                JSR     TNIB
                ORA     GOT
                STA     (PTR),Y
                INY
                JSR     TSTEP
                DEC     GDN
                BNE     @t
                RTS

; GSKIP: GXP past the Y bytes done by Y (inside W1, no bank crossed).
GSKIP:          TYA
                CLC
                ADC     GXP
                STA     GXP
                BCC     :+
                INC     GXP + 1
                BNE     :+             ; (GW4: and into the bank byte)
                INC     GXP + 2
:               RTS

; TNIB: a tile byte's two pixels (nibbles, 0-3) as a CGA nibble, the left
; pixel in bits 3-2.
TNIB:           TAX
                AND     #$30
                LSR     A
                LSR     A
                STA     GOT2
                TXA
                AND     #$03
                ORA     GOT2
                RTS

; GBWR: X CGA bytes from (PTR),Y on to the cursor by the action, SCREEN 2's
; results back in (PTR) for the twin; Y and the cursor past them.
GBWR:           STX     GDN
                LDA     GPACT
                LDX     GMODEV
                CPX     #GM_TILE
                BEQ     @t
                CPX     #GM_MONO       ; 7e5: the twin's PSET at once SCREEN 2's alone; the
                BNE     @m             ; OO-1's modes have none, each action byte by byte
                CMP     #3
                BNE     @m
                BRA     @m             ; (GW4: as any action, the twin after: GTW isn't a long pointer)
                CLC                    ; PSET: the row and its twin at once by Y (Y 0, the
                LDA     GXP            ; row's start) where they don't pass W1's end
                ADC     #80
                STA     GTW
                LDA     GXP + 1
                ADC     #0
                STA     GTW + 1
                CLC
                LDA     GTW
                ADC     GDN
                LDA     GTW + 1
                ADC     #0
                BMI     @m             ; (past it: as any action, GBPS's, the twin after)
                LDX     GDN
@f:             LDA     (PTR),Y
                STA     GXA,Y
                STA     (GTW),Y
                INY
                DEX
                BNE     @f
                INC     GTWD           ; the twin written
                BRA     GSKIP
@m:             LDA     (PTR),Y
                JSR     GOPB
                STA     GXA
                STA     (PTR),Y
                INY
                INC     GXP
                BNE     :+
                JSR     GNXHI
:               DEC     GDN
                BNE     @m
                RTS
@t:             CMP     #3             ; SCREEN 1: the high nibble to the pair's first
                BNE     @to
@tp:            LDA     (PTR),Y        ; (PSET: no action)
                LSR     A
                LSR     A
                LSR     A
                LSR     A
                TAX
                LDA     CS T16,X
                STA     GXA
                INC     GXP
                LDA     (PTR),Y
                AND     #$0F
                TAX
                LDA     CS T16,X
                STA     GXA
                INY
                LDA     CXB            ; (TSTEP, inline)
                EOR     #2
                STA     CXB
                BEQ     :+
                INC     GXP
                DEC     GDN
                BNE     @tp
                RTS
:               JSR     TSTEP2
                DEC     GDN
                BNE     @tp
                RTS
@to:            LDA     (PTR),Y
                LSR     A
                LSR     A
                LSR     A
                LSR     A
                TAX
                LDA     CS T16,X
                JSR     GOPB
                STA     GXA
                INC     GXP
                LDA     (PTR),Y
                AND     #$0F
                TAX
                LDA     CS T16,X
                JSR     GOPB
                STA     GXA
                INY
                JSR     TSTEP
                DEC     GDN
                BNE     @to
                RTS

; TSTEP: SCREEN 1, from a pair's second tile byte to the next pair: the
; tile's other half (CXB 0 to 2), or the next tile's first (2 to 0, 29 on).
TSTEP:          LDA     CXB
                EOR     #2
                STA     CXB
                BEQ     TSTEP2
                INC     GXP            ; (1 mod 4: never wraps)
                RTS

TSTEP2:         LDA     #29
                CLC
                ADC     GXP
                STA     GXP
                BCC     @x
                PHY
                INC     GXP + 1
                JSR     BANKUP
                PLY
@x:             RTS

; GNXHI: GXP's high byte on, into the next bank past W1's end; X and Y kept.
GNXHI:          PHX
                PHY
                INC     GXP + 1
                JSR     BANKUP
                PLY
                PLX
                RTS

; GOPB: A the array's bits (a card byte, or a tile byte's two nibbles) by
; the action with (GXP)'s. GOPP: A the array's pixel by the action with
; GOLD's; the caller masks it (GOU).
GOPB:           JMPI    GOPV

GBOR:           ORA     GXA
                RTS

GBAND:          AND     GXA
                RTS

GBPRE:          EOR     GOUB           ; the complement: 3 - v, 1 - v in each pixel
GBPS:           RTS

GBXOR:          EOR     GXA
                RTS

GOPP:           LDX     GPACT
                BEQ     @or
                DEX
                BEQ     @and
                DEX
                BEQ     @pre
                DEX
                BEQ     @x
                EOR     GOLD           ; XOR
                RTS
@or:            ORA     GOLD
                RTS
@and:           AND     GOLD
                RTS
@pre:           EOR     #$FF
@x:             RTS

;@@ p5/seed.s
; P5's seed (hw/oodos.md, "The plan, phase 7": 7c's tail; V3, and B7's
; question 5): block P5, which 7d and 7e fill later. The project's own, the
; OEM's (GW-BASIC's PEKFLT and POKFLT were IBM's, and its 8086 needs no
; router: a segment is a segment). For now it holds OOLIB's gxmem.s, linked
; in (../lib/gxmem.s: GX_INIT, GX_BANK8, GX_BLOCK, GX_W1BACK), and:
;
;   GXSTRT    start-up, from P2's GWINIT, once: CON:'s output read (the
;             SCB's $24, function 49), GX_INIT with no event area (A/X 0),
;             and the screen chosen from the two (7d1, the owner's answer 2
;             of 2026-11-18): GW-BASIC's own text layer (SCRMOD bit 7) only
;             when GX_INIT took it (the video card, with DMA) and CON:'s
;             output includes the CRT; else 7a's console mode. Then
;             GX_BANK8 whatever GX_INIT answered (with no video card
;             GX_BANK8 is a success that changes nothing, bank 8 being RAM
;             already: oolib.inc), then the scratch byte's physical address
;             (function 73)
;   DSBYTE    PEEK's and POKE's byte, for an address that isn't segment 0
;             below $C000 (the callers' own fast path): the 20-bit address
;             SAVSEG x 16 + DX routed as hw/oodos.md's DEF SEG section has
;             it (below)
;   DSINFO    7e2: for the home block's DSRUNH (p8/far4.s: BLOAD's and
;             BSAVE's run checks, 7c's tail and 7d3, the home block's since
;             7e2), A the graphics mode; DSPUT's entry a stub
;   DSGRUN    7e3: a BSAVE's or BLOAD's run on SCREEN 1 or 2's page, between
;             bank 8's RAM (the staging) and the card, from the home block's
;             DSSRUN and DSPUTH (below)
;   TXMODE    P6's text page shown: on layer 0, or (7e1) on layer 1 over
;             the graphics (below)
;
; 7e1: the graphics are p5/gfx.s (the modes), p5/gfxoem.s (the pixels) and
; p5/gengrp.s (the statements). 7e3: in SCREEN 1 and 2 the screen page is
; the PC's CGA layout (DSGPK, DSGRUN, below).
;
; The address is the segment x 16 + the offset, wrapping at 1 MB as an
; 8088's does. DSBYTE's routes:
;   1. bank 8, $80000-$8FFFF, by the 20-bit address, not the segment (B7's
;      question 2; 7d3's answer 1), so &H7FFF:&H100 is in it: in screen mode
;      the active page's card memory (7d3, question 10: DSSCR), its offset
;      the page's, up to the reach (25 rows the PC's page, 4,096 or 2,048
;      bytes; 30 rows the text, 4,800 or 2,400), by function 83's DM_VREAD
;      and DM_VWRITE; past the reach, in console mode, and the rest of bank
;      8: Illegal function call, PEEK included;
;   2. blocks 0-2 (the program's TPA, W0-W2): a load or store there;
;   3. any other block: GX_BLOCK, the load or store at $4000 + its place in
;      the block, GX_W1BACK (an allocated block, P1-P8's among them, or
;      banks 9-B);
;   4. if GX_BLOCK refuses (the block isn't in OOLIB's W1 map, or there is
;      no video card, B7's question 3): one byte by function 83's
;      DM_COPY through the scratch byte, so OODOS decides what may be
;      reached and nothing of its own list is copied here. A refused PEEK
;      is 0 (the scratch byte cleared first); a refused POKE is Illegal
;      function call (OODOS's banks 6, 7, C, D, F).
; While W1 holds another block (route 3) DSBYTE touches only zero page and
; this block's own RAM, and calls nothing resident, FCERR included: P5 calls
; resident code only with block 1 in W1 (the program's $4000-$7FFF).
;
; BLOAD's and BSAVE's runs (DSRUN, DSSRUN, DSPUT: 7c's tail and 7d3) are
; the home block's since 7e2 (p8/far4.s, the owner's option 3).
;
; The far call rule: every routine returns by RTS, or ends in FCERR with
; block 1 in W1.
;@@

DSBYTE:
                JMP     DSB816         ; (GW3: 816/scr.s's, the plan's DEF SEG map)

; --- DSINFO, DSPUT (7e2) ------------------------------------------------------------------

; 7e2 (the owner's option 3 of 2026-11-19): BLOAD's and BSAVE's run checks
; and copies (DSRUN, DSSRUN, DSPUT) are the home block's now (p8/far4.s's
; DSRUNH, DSPUTH), which calls them without a far call; their entries keep
; their places in the jump table. DSINFO, DSRUN's: what DSRUNH needs of this
; block, A the graphics mode (GMODEV);
; 7e5: and for VIEW's checks (p8/far5.s) RDI the mode's last x, RBP its last
; y; in the OO-1's modes, for DEF SEG's page (the layer's own bytes, by
; SCREEN 0's route: the owner's answer 6), T0-T2 the page's card address
; and GXT its reach (61,440; 0, the whole 64 KB, SCREEN 11's rows 0-255;
; 38,400; 7g: 0, SCREEN 13's rows 0-63, 1,024 bytes each with their 384
; unshown). DSPUT's is a stub, unused.
DSINFO:         LDA     GMODEV
                CMP     #GM_M10
                BCC     @n
                LDA     GAP            ; (GW4: the page's first byte in the aperture)
                STA     T0
                LDA     GAP + 1
                STA     T1
                LDA     GAP + 2
                STA     T2
                LDX     GMX
                LDA     CS DSRCH - 2 * GM_M10,X
                STA     GXT
                LDA     CS DSRCH - 2 * GM_M10 + 1,X
                STA     GXT+1
@n:             LDA     GMAXX
                STA     RDI
                LDA     GMAXX + 1
                STA     RDI + 1
                LDA     GMAXY
                STA     RBP
                LDA     GMAXY + 1
                STA     RBP + 1
                LDA     GMODEV
                RTS

; --- SCREEN 1 and 2's page (7e3) ----------------------------------------------------------

; 7e3 (7e's answer 9; the owner's answers 2 and 7 to the 7e3 plan): in a
; graphics mode bank 8's byte k (&H8000:k) is the PC's CGA byte k: the even
; rows from 0 and the odd from &H2000, 80 bytes a row, the leftmost pixel in
; the high bits; its row 2 x ((k AND &H1FFF) \ 80) + (k >= &H2000), its byte
; in the row (k AND &H1FFF) MOD 80, from x = that x 4 (SCREEN 1) or x 8
; (SCREEN 2). The reach is &H4000; past it Illegal function call (7d3's
; rule). The gaps, &H1F40-&H1FFF and &H3F40-&H3FFF, no row's, are bank 8's
; RAM at their own address (answer 7: real bytes, as a PC's CGA RAM is; a
; PEEK reads back a POKE, BSAVE and BLOAD carry them, a change of mode
; doesn't clear them: the OO-1's choice, the source and the manual silent).
; The page is the graphics alone: the text over them isn't in it (7e's
; answer 5), and no SCPAGP (the text page isn't reached).
;
;   DSGPK   PEEK's and POKE's byte (DSSCR's branch): one CGA byte by GROWR
;           or GROWW with PSET (p5/gfxoem.s), through DSVAL, not TXBUF (a PEEK
;           may come in the middle of a PRINT); a gap's by GX_BLOCK, or PEEK
;           0 and POKE nothing where bank 8 isn't GW-BASIC's RAM
;   DSGRUN  BSAVE's or BLOAD's run, from the home block (p8/far4.s): RBL/RBH
;           its first offset, RDL/RDH its bytes (0: none); C set BSAVE (the
;           card to the staging, bank 8's RAM at the run's own address,
;           $80000 + k, for P4's BSAVEP), clear BLOAD (the staging, where P4's
;           BLDRUN put the file, to the card: the bytes the file gave,
;           DSPUTH's count). In pieces along the rows, at most 80 bytes each,
;           through TXBUF: the staging's side with it in W1 (GX_BLOCK, no
;           BDOS call), the card's by GROWR or GROWW through the aperture;
;           block 1 back at the end. A gap is passed over: its bytes are the
;           staging's own.

; DSGXY: DSA's offset k (below &H4000) as the cursor's point: RCL/RCH x,
; RDL/RDH y, DSR the byte in the row; C set (nothing else) if it is a gap's.
DSGXY:          LDA     DSA
                STA     T0
                LDA     DSA+1
                AND     #$1F
                STA     T1
                LDA     T0             ; (k AND &H1FFF) >= &H1F40: a gap
                CMP     #<$1F40
                LDA     T1
                SBC     #>$1F40
                BCS     @x
                STZ     T2             ; T2 its row in the bank, T0 the byte: \ 80, MOD 80
                LDX     #0
@d:             SEC
                LDA     T0
                SBC     CS D80,X
                TAY
                LDA     T1
                SBC     CS D80+1,X
                BCC     :+
                STA     T1
                STY     T0
:               ROL     T2
                INX
                INX
                CPX     #D80N
                BNE     @d
                LDA     T0
                STA     DSR
                LDA     DSA+1          ; y: twice the row, and the odd bank's bit
                AND     #$20
                CMP     #$20
                LDA     T2
                ROL     A
                STA     RDL
                STZ     RDH
                STZ     RCH            ; x: the byte x 4, or x 8
                LDA     T0
                ASL     A
                ROL     RCH
                ASL     A
                ROL     RCH
                LDX     GMODEV
                CPX     #GM_MONO
                BNE     :+
                ASL     A
                ROL     RCH
:               STA     RCL
                CLC
@x:             RTS

.segment "RODATAB"

; G8ALC's shapes: 0 SCREEN 1's map, then modes 1-6's pages; layer 0's VSCROLL by mode (0 none).
G8W:            .word   128, 32, 640, 256, 512, 640, 640
G8H:            .word   32, TILES + 1, 480, 240, 480, 480, 480
G8F:            .byte   VFMT_I8, VFMT_I8, VFMT_I1, VFMT_I8, VFMT_I4, VFMT_I1, VFMT_I8
G8VS:           .word   0, 256 - 20, 480 - 40, 0, 0, 0, 0
; GW-BASIC's palette's groups: the console's CGA entries (PALSRC) to theirs (1.x's p3/vpal.s's).
PALSRC:         .byte   2, 4, 6, 3, 5, 7, 15
PALDST:         .byte   17, 18, 19, 33, 34, 35, 49
VGRPN           = * - PALDST
; SCREEN 10's levels, (v x 15 + n / 2) / n: red (n 5) in byte 1's low bits, green (n 7) in byte 0's high, blue (n 4)
; its low (1.x's).
LEVR:           .byte   0, 3, 6, 9, 12, 15
LEVG:           .byte   $00, $20, $40, $60, $90, $B0, $D0, $F0
LEVB:           .byte   0, 4, 8, 11, 15

; By mode, 1 and 2 (the tables from mode 1): page size, its cleared bytes,
; layer 0's CONFIG (tiles: 4 bits, 8 x 8, the map 64 wide; mono), its map
; past the page (SCREEN 1's after the tiles), VSCROLL (the tiles' 20 layer
; lines above the 200, the mono layer's 40 above the 400).
; 7e5 (U3): and the OO-1's, SCREEN 10, 11 and 12, modes 3-5 (GM_M10 on: the
; OO-1's choices, the owner's answer 11 to the 7e5 plan): bitmap 256 (type
; 3, 240 pages: 61,440 bytes, a byte a pixel), bitmap 512 (type 4, 480
; pages, two pieces to clear, a nibble a pixel, the left high), mono (type
; 5, 150 pages, a row 80 bytes); none scrolled; SCREEN 10's colours its own
; palette's entries (PALOFS 15 for the text over it: entry 255), SCREEN
; 11's GW-BASIC's group 0 (the console's CGA colours), SCREEN 12's group 3.
; 7g (G2a, question 4): and SCREEN 13, mode 6, bitmap 640 (type 6, 1,920
; pages: 1,024-byte rows, 640 shown, the whole screen; eight pieces of
; 61,440 to clear), a byte a pixel in SCREEN 10's palette, as SCREEN 10.
GMAXT:          .addr   319, 639, 255, 511, 639, 639
GMAXYT:         .addr   199, 199, 239, 479, 479, 479 ; 7e5: the last y
GCONF:          .byte   $22, $05, $03, $04, $05, $06 ; 7e5: bytes, by GMODEV from 1
GGRPT:          .byte   2, 3, 15, 0, 3, 15
; By mode, 0-5 (7g: 0-6).
PIXBIT:         .byte   0, 2, 1, 8, 4, 1, 8
PIXFG:          .byte   0, 3, 1, 255, 15, 1, 255
PIXMSK:         .byte   0, 3, 1, 255, 15, 1, 255 ; the last colour
ASPBX:          .addr   256, 213, 107, 256, 256, 256, 256 ; GTASPC, by mode (GMX); 7e5: the
ASPDX:          .addr   256, 307, 614, 256, 256, 256, 256 ;   OO-1's, 1 (7e's answer 4)

; By mode, 1 and 2.
; 7e5: and 3-5, SCREEN 10, 11, 12 (one row a pixel: SETT, no twin); 7g: and
; 6, SCREEN 13 (SCREEN 10's but for its rows of 1,024 and its 30 banks).
MAPV:           .addr   MAPT, MAPM, MAP10, MAP11, MAP12, MAP13
SETV:           .addr   SETT, SETM, SETT, SETT, SETT, SETT
RIGHTV:         .addr   RIGHTT, RIGHTM, RIGHT10, RIGHT11, RIGHTM, RIGHT10
LEFTV:          .addr   LEFTT, LEFTM, LEFT10, LEFT11, LEFTM, LEFT10
DOWNV:          .addr   DOWNT, DOWNM, DOWN256, DOWN256, DOWN12, DOWN13
UPV:            .addr   UPT, UPM, UP256, UP256, UP12, UP13
BIT7:           .byte   $80, $40, $20, $10, $08, $04, $02, $01
NSFST:          .byte   $F0, $80, $FF, $F0, $80, $FF ; NSETCX's: a byte's first pixel (7e5:
NSLST:          .byte   $0F, $01, $FF, $0F, $01, $FF ;   bytes, by GMODEV from 1), its last,
NSPPB:          .byte   2, 8, 1, 2, 8, 1 ;   its pixels
TPNT:           .byte   4, 8, 1, 2, 8, 1 ; 7e5: a tile byte's pixels (TSET: 8 / the bits)
GOUBT:          .byte   $33, $FF, $FF, $FF, $FF, $FF ; 7e3: GBPRE's complement, by mode (1-6)
GOPT:           .addr   GBOR, GBAND, GBPRE, GBPS, GBXOR ; 7e3: GOPB's, by action
; 7e3: T16, a CGA nibble (two pixels, the left in bits 3-2) as a tile byte
; (the left pixel's nibble high).
T16:            .byte   $00, $01, $02, $03, $10, $11, $12, $13
                .byte   $20, $21, $22, $23, $30, $31, $32, $33

D80:            .addr   80 * 64, 80 * 32, 80 * 16, 80 * 8, 80 * 4, 80 * 2, 80 ; 7e3: DSGXY's \ 80
D80N            = * - D80
DSRCH:          .addr   61440, 0, 38400, 0 ; 7e5: DEF SEG's reach in SCREEN 10, 11, 12 (7g: 13's 64 KB, rows 0-63)

.data

G8NM:           .res    1              ; G8MODE's mode,
G8NS:           .res    2              ;   its new page
G8NP:           .res    2              ;   and SCREEN 1's new map
G8B:            .res    1              ; G8DS's byte, for GROWR and GROWW
G8DIR:          .res    1              ; G8RUN's: bit 7 a BSAVE
G8RK:           .res    2              ;   the piece's offset,
G8RN:           .res    2              ;   the bytes left,
G8RP:           .res    1              ;   the piece's

W:              .res    WEND           ; (above)
WFL:            .res    1              ; WINSET's flags, WINXY's STEP
WAX:            .res    1              ; an axis
WN:             .res    1              ; a count

GMODEV:         .res    1              ; the mode: GM_TEXT, GM_TILE, GM_MONO
GMX:            .res    1              ;   x 2, the tables' index
GNEW:           .res    1              ; GMODE's
GGRP:           .res    1              ; the graphics' palette group (PALOFS)
GMAXX:          .res    2              ; its last x
GMAXY:          .res    2              ;   and y (7e5)
GAP:            .res    3              ; (GW4) the page's first byte in the aperture (816/gfx.s's G8MODE, G8CLR)
CPAT:           .res    1              ; SETATR's pattern: the attribute in every pixel of a byte
CPT:            .res    1              ; CPATOF's
; 7e4: the viewport, in GVIEW's order (VWOX to VWMY), then VIEW SCREEN's
; (VWSX, VWSY as VWOX, VWOY) and P1's (GVWGET: VWMX to VWSY)
VWOX:           .res    2              ; its corner on the screen, for MAPXYC
VWOY:           .res    2              ;   (7e5: y a word, as each below)
VWMX:           .res    2              ; its last x and y, from the corner (GMAXX and GMAXY without)
VWMY:           .res    2
VWSX:           .res    2              ; VIEW SCREEN's offset (its corner; else 0), for SCAND
VWSY:           .res    2
VWON:           .res    1              ; nonzero: a viewport set (GCLS)
LSTYL:          .res    2              ; LINE's style (p5/gengrp.s): $FFFF, solid, but inside GLINEP
GVF:            .res    1              ; GVIEW's flags
GVB:            .res    10             ;   the viewport (VWOX to VWMY), the fill, the border
GVBN            = * - GVB
.assert VWMY - VWOX = 6 && VWSX - VWOX = 8 && VWSY - VWSX = 2 && VWMY - VWMX = 2, error, "the viewport's RAM: GVIEW's, GVWGET's and XPAST's order"

CBANK:          .res    1              ; C, the cursor: its bank in the page
CMASK:          .res    1              ;   its pixel's bits
CXB:            .res    1              ;   the tiles: the byte in the tile's row
CY7:            .res    1              ;   the row in the tile
CSIZ            = * - CBANK            ;   (and GXP, its byte)
CSAV:           .res    CSIZ           ; FETCHC's
CSAVP:          .res    3              ; (GW4: GXP's bank byte too)
.assert * - CSAV = CSIZE, error, "CSIZE (p5/p5.inc): CSAV and CSAVP"
MAPBANK:        .res    1              ; the bank NEWBNK put in slot 1
PNX:             .res    2              ; 7e2: PAINT's pixel, the cursor's x
PNY:            .res    2              ;   and y (7e5: a word)
PCSX:           .res    2              ;   SCANR's run's first pixel's x (the source's CSAVEA)
PBORD:          .res    1              ;   the border's attribute (PNTINI)
GPCPAT:         .res    1              ; 7e3: CPAT, kept for PGINIT's caller
GOPV:           .res    2              ;   GOPB's routine, by the action (not zero page: rule 2)
GPRB:           .res    2              ; 7e5: a row's bits (PGINIT)
GPRL:           .res    2              ;   and those left for its pieces (PGPCE)
TILEF:          .res    1              ; 7e4: bit 7, PAINT's paint a tile (TXBUF)
TLEN:           .res    1              ;   its bytes
TBG:            .res    1              ;   the background's byte
TBGF:           .res    1              ;   1: a background given
TALLB:          .res    1              ;   a run's pixels all the background's so far
TBITS:          .res    1              ;   a pixel's bits
TPN:            .res    1              ;   the pixels a byte
TPM:            .res    1              ;   less one
TROW:           .res    1              ;   TSPLIT's byte
TTOP:           .res    1              ;   and its end
TCOL:           .res    8              ;   the row's pixels' colours, by x MOD TPN
TBGP:           .res    8              ;   the background's

DSA:            .res    3              ; (GW4: DSGXY's offset, 816/gfx.s's)

VWF:            .res    1              ; VIEW's flags (GVIEW's A)
VX1:            .res    2              ;   its corners: x1, y1 (VSORT's: VX2 4 on)
VY1:            .res    2
VX2:            .res    2
VY2:            .res    2
.assert VX2 - VX1 = 4 && VY2 - VY1 = 4, error, "VIEW's corners: VSORT's order"
.assert RSI + 9 = T1, error, "GVIEW's viewport, the fill and the border: RSI on to T1"
VFIL:           .res    1              ;   the fill
VBRD:           .res    1              ;   the border
VLIM:           .res    2              ;   VCHK's limit
WCRN:           .res    16             ; WINDOW's corners, x1, y1, x2, y2
