; Partly derived from Microsoft GW-BASIC (1983): PUTC, from GIOSCN.ASM.
; Copyright (c) Microsoft Corporation. MIT licence, see LICENSE.
;
; OEMSCN.ASM: the text screen and the keyboard's events on the OO-2's video card and OODOS. The rest is this
; project's own code, what Microsoft left to the maker of the machine.

.include "OOBASIC.INC"
.include "os.inc"
.smart

.export APAGE, APGSET, ATTR, BANDS, BGC, BRDC, CGA16, CLREOL, CLRSCN, CSRFLG, CSRTYP, DSB816, DSDIR, DSO, DSV
.export EDTMAP, EVB, EVP816, EVWAIT, FGC, FKYADV, FKYFMT, FLUSH6, G8ARG, G8K, G8N, G8SC, GSH, GSM, GSTG, INRDW
.export KEYDP, KLED816, LCPYP, LOCLIM, NPAGES, P6IN, P6OUT, PALB, PGINIT6, PRTMAP, PUTC, SCNIPL, SCPAGP
.export SCRATR, SCRINP, SCROLL, SCROUT, SCRSTR, SETCSR, STCTYP, TXRUN, VBLK, VPAGE, VSHOW
.import A_FCERR, A_LPTOUT, A_OSX, CRTWID, CSRX, CSRY, ESCFLG, EVP7, FSTCOL, FSTLIN, F_CRET, F_EDIT, F_EDP6
.import F_INST, G8CGA, G8DS, GGRP, GMOD, KEYDSP, KEYEV, KEYINI, KEYSW, LINCNT, LINLEN, LSTCHR, LSTCOL, LSTLNE
.import OSA, OSF, OSR, OSY, SAVSEG, SCNBRK, SCNCLR, SCNIPL8, SCNOUT, SCNSWI, SCRMOD, TTCOL, TTTRM, TXBUF
.import TXLEN, xAH, xAL, xBH, xBL, xCH, xCL, xDH, xDL

PAGES           = 8
PGW             = 160                  ; a page's surface: 80 cells of 2 bytes a row,
PGROWS          = 30                   ;   30 rows
REPEAT          = $10                  ; ICB_REPEAT: after 500 ms ((1 + 1) x 250), every 33 ms ((0 + 1) x 33)

.segment "CODEB"

;   SCRSTR    start-up (GWINIT): VID_OPEN; the font, the console's whichever the kernel carries, on a surface of its
;             own, drawn from the console's by the card (CFONT); SCREEN 0's eight pages each a surface (VFMT_I8, 160 x
;             30: 80 x 30 cells; 40 columns use the first 2,400 bytes), each mapped into the aperture for good,
;             so the screen writes their cells there; IN_OPEN of the keys with INO_TAKE (and, the game port and
;             the sound card's events); the repeat at 500 ms and every 33 ms, and Caps Lock on where the card's
;             firmware has it (IN_CONFIG). SCRMOD bit 7 set. Anything refused (no video card, the display or the
;             keyboard held, no card memory): what was taken given back, SCRMOD 0, the console's mode
;   DMV816    DMCALL: DMB's run (+1-3 the source, +4-6 the destination, +7-8 the length; the operation byte not
;             looked at) moved by the CPU, ascending, so a run copied onto itself 2 bytes on repeats its first
;             cell (FILL) and one copied up over itself is exact (its scroll)
;   VSH816    VSHOW: A the layer's CONFIG (VLT_TEXT80 or VLT_TEXT40, with VCF_BLINK), X the visual page, Y the
;             rows (25: centred, VSCROLL 440, as OODOS 1.x; else 30): VID_LAYER on layer 0 over the font; the border
;             (BRDC, an index into the program's palette, the console's colours) by VID_DISPLAY
;   EVP816    EVPOLL's: the input queue read an event at a time (IN_READ; with EVWAIT set the first read waits,
;             so a wait for a key sleeps), each key pressed or repeated by the card to KEYEV. A $80 back for a
;             break (^C), else 0. Other kinds to EVP7: the game port's buttons (STRIG) and the sound card's
;             events (ON PLAY)
;   INRDW     one event into EVB, waited for (KPAUSE, ^S); C set if the call failed
;   KLED816   KLEDS: A's bit 1 Caps Lock's light; Num Lock's on (IN_CONFIG's ICB_LEDS)
;   DSB816    DSBYTE (PEEK and POKE with DEF SEG): segment 0 the workspace's byte, any offset; a 20-bit address
;             in &H80000-&H8FFFF (segments &H8000-&H8FFF, as OODOS 1.x), &HB8000-&HBFFFF or &HB0000-&HB7FFF (a PC's
;             &HB800 and &HB000) the active page's byte at its offset there, below the page's reach (SCPAGP);
;             anything else, and the page in the console's mode, Illegal function call
;
; The blocks the calls take are this layer's far RAM (OEMSCN.ASM, out of the workspace); OSX (OODOS.ASM) makes
; each call.

; --- SCRSTR -------------------------------------------------------------------------------------------------------

SCRSTR:         STZ     SCRMOD
                STZ     OSA            ; VID_OPEN, A 0
                STZ     OSA+1
                OSV     VID_OPEN
                BCC     :+
                RTS                    ; no card, or the display held: the console's mode
:               REP     #$30           ; no surfaces yet
                LDA     #0
                STA     f:FONTH
                LDX     #2 * PAGES - 2
:               STA     f:PGH,X
                DEX
                DEX
                BPL     :-
                SEP     #$30
                LDA     #16            ; the font: 16 x 256 bytes, a character's 16 rows in a row
                LDX     #0
                LDY     #0             ; (256)
                JSR     VALLOC
                BCC     :+
                JMP     SFAIL
:               STA     f:FONTH
                XBA
                STA     f:FONTH + 1
                XBA
                JSR     CFONT          ; the console's font drawn into it
                BCC     :+
                JMP     SFAIL
:               LDX     #0             ; the pages: each made (zeroed) and mapped, and kept so
@pg:            PHX                    ; (the page)
                LDA     #PGW
                LDX     #VSF_CLEAR
                LDY     #PGROWS
                JSR     VALLOC
                BCS     @mf
                PLX
                PHX
                PHA                    ; its number, at PGH + 2 x the page
                TXA
                ASL     A
                TAX
                PLA
                STA     f:PGH,X
                XBA
                STA     f:PGH + 1,X
                XBA
                JSR     VMAP           ; A/X/Y its address
                BCS     @mf
                STA     f:DSO
                TXA
                STA     f:DSO + 1
                TYA
                STA     f:DSO + 2
                PLX
                LDA     f:DSO
                STA     f:PGAL,X
                LDA     f:DSO + 1
                STA     f:PGAM,X
                LDA     f:DSO + 2
                STA     f:PGAB,X
                INX
                CPX     #PAGES
                BCC     @pg
                JSR     INOPEN         ; the keys, kept from the console (and the game port, the sound card)
                BCS     SFAIL
                LDA     #ICB_SIZE      ; the repeat, and Caps Lock on (ICW_CAPS, where the card's firmware has it);
                LDX     #ICW_REPEAT | ICW_CAPS ; refused, the repeat alone
                JSR     ICFG
                BCC     :+
                LDA     #12
                LDX     #ICW_REPEAT
                JSR     ICFG
:               JSR     G8CGA          ;  no graphics surfaces yet; the console's 16 colours, for their palettes
                LDA     #$80           ; GW-BASIC's own screen
                STA     SCRMOD
                RTS
@mf:            PLX
                ; (on into SFAIL)

; SFAIL: something refused after VID_OPEN: every surface made freed, the display given back; the console's mode.
SFAIL:          SEP     #$30
                LDX     #2 * PAGES     ; (2 x PAGES: the font)
@f:             CPX     #2 * PAGES
                BNE     :+
                LDA     f:FONTH
                STA     OSA
                LDA     f:FONTH + 1
                BRA     @h
:               LDA     f:PGH,X
                STA     OSA
                LDA     f:PGH + 1,X
@h:             STA     OSA+1
                ORA     OSA
                BEQ     :+
                PHX
                OSV     VID_FREE
                PLX
:               DEX
                DEX
                BPL     @f
                OSV     VID_CLOSE
                STZ     SCRMOD
                RTS

; CFONT: the console's font, whichever the kernel carries, into the font's surface (FONTH). A program can't name the
; console's font as a layer's TILE, but DRAWTEXT draws from it (font 0): its 256 characters are drawn into a 1-bit
; surface 2,048 pixels wide, a character every 8 (character c's row r at r x 256 + c), in two commands of 128, and
; turned into a text layer's font (c's row r at c x 16 + r) by TRN816; that surface is then freed. C set if anything
; was refused (the font's surface left to SFAIL).
CFONT:          LDA     #0             ; the glyphs: VFMT_I1, 2,048 x 16, 4,096 bytes
                STA     f:VBLK + VSB_WIDTH
                STA     f:VBLK + VSB_HEIGHT + 1
                LDA     #>2048
                STA     f:VBLK + VSB_WIDTH + 1
                LDA     #16
                STA     f:VBLK + VSB_HEIGHT
                LDX     #0
                LDA     #VFMT_I1
                JSR     VALLF
                BCC     :+
                RTS
:               STA     TMP            ; DRAWTEXT's arguments, in TMP (SCROLL's, free at start-up): +0 the surface;
                XBA
                STA     TMP + 1
                LDX     #13            ;   x and y 0, font 0 (the console's), height 16, opaque, foreground 1,
:               STZ     TMP + 2,X      ;   background 0
                DEX
                BPL     :-
                LDA     #16
                STA     TMP + 8
                INC     TMP + 10
                LDA     #128           ;   128 characters
                STA     TMP + 14
                LDA     #VWB_SIZE      ; VID_DRAW's block
                STA     f:VBLK + VWB_LEN
                LDA     #VOP_TEXT
                STA     f:VBLK + VWB_OP
                LDA     #15 + 128
                STA     f:VBLK + VWB_ARGLEN
                LDA     #<TMP
                STA     f:VBLK + VWB_ARGS
                LDA     #>TMP
                STA     f:VBLK + VWB_ARGS + 1
                PHB                    ; (the workspace's bank)
                PLA
                STA     f:VBLK + VWB_ARGS + 2
                LDA     #0
                STA     f:VBLK + VWB_LEN + 1
                STA     f:VBLK + VWB_OP + 1
                STA     f:VBLK + VWB_ARGLEN + 1
                STA     f:VBLK + VWB_ARGS + 3
                LDA     #0             ; characters 0-127 at x 0
@half:          STA     TMP + 15
                LDY     #0
:               INC     A
                INY
                STA     TMP + 15,Y
                CPY     #127
                BCC     :-
                OSB     VID_DRAW, VBLK
                BCS     @free
                LDA     TMP + 15
                BMI     :+
                LDA     #>1024         ; then 128-255 at x 1,024
                STA     TMP + 3
                LDA     #128
                BRA     @half
:               LDA     TMP            ; the glyphs mapped: TRN816's source
                XBA
                LDA     TMP + 1
                XBA
                JSR     VMAP
                BCS     @free
                STA     DMB + 1
                STX     DMB + 2
                STY     DMB + 3
                LDA     f:FONTH        ; the font mapped: its destination
                XBA
                LDA     f:FONTH + 1
                XBA
                JSR     VMAP
                BCS     @free
                STA     DMB + 4
                STX     DMB + 5
                STY     DMB + 6
                JSR     TRN816
                LDA     f:FONTH
                STA     OSA
                LDA     f:FONTH + 1
                STA     OSA+1
                OSV     VID_UNMAP
                CLC
@free:          PHP                    ; the glyphs unmapped (if they were) and freed, C kept
                LDA     TMP
                STA     OSA
                LDA     TMP + 1
                STA     OSA+1
                OSV     VID_UNMAP
                LDA     TMP
                STA     OSA
                LDA     TMP + 1
                STA     OSA+1
                OSV     VID_FREE
                PLP
                RTS

; VALLOC: A the width, Y the height (0: 256), X VSF_ flags (VSF_MAPPABLE added): a VFMT_I8 surface; A (low) and B
; (high: XBA) its number, C set if refused. VALLF: the same, VBLK's width and height set, A the format.
VALLOC:         STA     f:VBLK + VSB_WIDTH
                TYA
                STA     f:VBLK + VSB_HEIGHT
                LDA     #0
                STA     f:VBLK + VSB_WIDTH + 1
                CPY     #0
                BNE     :+
                INC     A              ; 256
:               STA     f:VBLK + VSB_HEIGHT + 1
                LDA     #VFMT_I8
VALLF:          STA     f:VBLK + VSB_FORMAT
                TXA
                ORA     #VSF_MAPPABLE
                STA     f:VBLK + VSB_FLAGS
                LDA     #0
                STA     f:VBLK + VSB_FLAGS + 1
                STA     f:VBLK + VSB_LEN + 1
                STA     f:VBLK + VSB_FORMAT + 1
                LDA     #VSB_BLOCK
                STA     f:VBLK + VSB_LEN
                OSB     VID_ALLOC, VBLK
                LDA     OSR + 1
                XBA
                LDA     OSR
                RTS

; VMAP: A (low) and B (high) a surface: mapped into the aperture; A, X and Y its address, low to bank. C set if
; refused.
VMAP:           STA     OSA
                XBA
                STA     OSA+1
                OSV     VID_MAP
                LDX     OSR + 1
                LDY     OSR + 2
                LDA     OSR
                RTS

; ICFG: A the block's length (14 with ICB_CAPS), X its ICW_ bits: IN_CONFIG with the repeat, Caps Lock on, Num Lock's
; light on; every other field 0, in range. C the call's.
ICFG:           STA     f:ICB + ICB_LEN
                TXA
                STA     f:ICB + ICB_WHICH
                LDA     #0
                STA     f:ICB + ICB_LEN + 1
                STA     f:ICB + ICB_WHICH + 1
                STA     f:ICB + ICB_LAYOUT
                STA     f:ICB + ICB_MOUSE
                STA     f:ICB + ICB_MAXX
                STA     f:ICB + ICB_MAXX + 1
                STA     f:ICB + ICB_MAXY
                STA     f:ICB + ICB_MAXY + 1
                STA     f:ICB + ICB_CAPS + 1
                LDA     #REPEAT
                STA     f:ICB + ICB_REPEAT
                LDA     #1             ; Num Lock's light
                STA     f:ICB + ICB_LEDS
                LDA     #ICC_ON
                STA     f:ICB + ICB_CAPS
                OSB     IN_CONFIG, ICB
                RTS

; --- DMV816 -------------------------------------------------------------------------------------------------------

; DMV816: DMB's run, by long pointers in GW-BASIC's direct page (PTR and T0-T2, kept: the screen runs from
; OUTDO, anywhere), a word at a time, then the odd byte. A, X and Y not kept; 8 bits back.
DMV816:         SEP     #$30
                LDX     #2
:               LDA     PTR,X
                PHA
                LDA     T0,X
                PHA
                LDA     DMB + 1,X
                STA     PTR,X
                LDA     DMB + 4,X
                STA     T0,X
                DEX
                BPL     :-
                REP     #$30
                LDX     DMB + 7
                LDY     #0
@w:             CPX     #2
                BCC     @t
                LDA     [PTR],Y
                STA     [T0],Y
                INY
                INY
                DEX
                DEX
                BRA     @w
@t:             SEP     #$20
                CPX     #0
                BEQ     :+
                LDA     [PTR],Y
                STA     [T0],Y
:               SEP     #$30
                LDX     #0
:               PLA
                STA     T0,X
                PLA
                STA     PTR,X
                INX
                CPX     #3
                BNE     :-
                RTS

; TRN816: CFONT's turn: the glyphs (DMB + 1-3, 16 rows of 256 bytes) into a text layer's font (DMB + 4-6, 256
; characters of 16 bytes), the font's byte c x 16 + r from the glyphs' r x 256 + c. PTR and T0 kept, as DMV816's. A,
; X and Y not kept; 8 bits back.
TRN816:         SEP     #$30
                LDX     #2
:               LDA     PTR,X
                PHA
                LDA     T0,X
                PHA
                LDA     DMB + 1,X
                STA     PTR,X
                LDA     DMB + 4,X
                STA     T0,X
                DEX
                BPL     :-
                REP     #$30
                LDX     #0             ; X the font's byte, c x 16 + r
@b:             TXA
                LSR     A
                LSR     A
                LSR     A
                LSR     A              ; c,
                PHA
                TXA
                AND     #$000F
                XBA                    ;   r x 256,
                ORA     1,S
                TAY                    ;   the glyphs' byte
                PLA
                SEP     #$20
                LDA     [PTR],Y
                TXY
                STA     [T0],Y
                REP     #$20
                INX
                CPX     #4096
                BCC     @b
                SEP     #$30
                LDX     #0
:               PLA
                STA     T0,X
                PLA
                STA     PTR,X
                INX
                CPX     #3
                BNE     :-
                RTS

; --- VSH816 -------------------------------------------------------------------------------------------------------

VSH816:         STA     f:VBLK + VLB_CONFIG
                LDA     #0
                STA     f:VBLK + VLB_CONFIG + 1
                STA     f:VBLK + VLB_LEN + 1
                STA     f:VBLK + VLB_LAYER
                STA     f:VBLK + VLB_LAYER + 1
                STA     f:VBLK + VLB_WHICH + 1
                STA     f:VBLK + VLB_FLAGS + 1
                STA     f:VBLK + VLB_HSCROLL
                STA     f:VBLK + VLB_HSCROLL + 1
                STA     f:VBLK + VLB_PALOFS
                STA     f:VBLK + VLB_PALOFS + 1
                LDA     #VLB_SIZE
                STA     f:VBLK + VLB_LEN
                LDA     #VLW_ON | VLW_CONFIG | VLW_MAP | VLW_TILE | VLW_SCROLL
                STA     f:VBLK + VLB_WHICH
                LDA     #VLF_ON
                STA     f:VBLK + VLB_FLAGS
                LDA     f:FONTH
                STA     f:VBLK + VLB_TILE
                LDA     f:FONTH + 1
                STA     f:VBLK + VLB_TILE + 1
                LDA     #0             ; 30 rows from the top; 25 centred, 40 lines above and below: VSCROLL 440, the
                STA     f:VBLK + VLB_VSCROLL ; layer's rows 26-30 the bands (BANDS)
                STA     f:VBLK + VLB_VSCROLL + 1
                CPY     #25
                BNE     :+
                LDA     #<440
                STA     f:VBLK + VLB_VSCROLL
                LDA     #>440
                STA     f:VBLK + VLB_VSCROLL + 1
:               TXA                    ; the visual page's surface
                ASL     A
                TAX
                LDA     f:PGH,X
                STA     f:VBLK + VLB_MAP
                LDA     f:PGH + 1,X
                STA     f:VBLK + VLB_MAP + 1
                LDA     #VLW_ON | VLW_CONFIG | VLW_MAP | VLW_TILE | VLW_SCROLL | VLW_PALOFS
                STA     f:VBLK + VLB_WHICH
                LDA     GMOD           ;  a graphics mode: layer 1, over them, in their palette group (the graphics'
                BEQ     :+             ; GGRP), as OODOS 1.x's TXMODE
                LDA     #1
                STA     f:VBLK + VLB_LAYER
                LDA     GGRP
                STA     f:VBLK + VLB_PALOFS
:               OSB     VID_LAYER, VBLK
                LDA     GMOD           ; SCREEN 0: layer 1 off (the graphics' text's, if it was)
                BNE     :+
                LDA     #1
                STA     f:VBLK + VLB_LAYER
                LDA     #VLW_ON
                STA     f:VBLK + VLB_WHICH
                LDA     #0
                STA     f:VBLK + VLB_FLAGS
                OSB     VID_LAYER, VBLK
:
                LDA     #VDB_SIZE      ; the border
                STA     f:VBLK + VDB_LEN
                LDA     #VDW_BORDER
                STA     f:VBLK + VDB_WHICH
                LDA     BRDC
                AND     #$0F
                STA     f:VBLK + VDB_BORDER
                LDA     #0
                STA     f:VBLK + VDB_LEN + 1
                STA     f:VBLK + VDB_WHICH + 1
                STA     f:VBLK + VDB_FLAGS
                STA     f:VBLK + VDB_FLAGS + 1
                STA     f:VBLK + VDB_BORDER + 1
                STA     f:VBLK + VDB_SPRIMG
                STA     f:VBLK + VDB_SPRIMG + 1
                OSB     VID_DISPLAY, VBLK
                RTS

; INOPEN: IN_OPEN of the keys with INO_TAKE, the game port's buttons (STRIG's) and the sound card's events (ON
; PLAY's) with them; refused, the keys alone. C set if that is refused too.
INOPEN:         LDA     #<(INK_KEY | INK_GAME | INK_SOUND | INO_TAKE)
                STA     OSA
                LDA     #>(INK_KEY | INK_GAME | INK_SOUND | INO_TAKE)
                STA     OSA+1
                OSV     IN_OPEN
                BCC     :+
                LDA     #<(INK_KEY | INO_TAKE)
                STA     OSA
                LDA     #>(INK_KEY | INO_TAKE)
                STA     OSA+1
                OSV     IN_OPEN
:               RTS

; --- EVP816, INRDW, INRD1 -----------------------------------------------------------------------------------------

EVP816:         JSR     INRD1
                LDA     #0             ; (a wait only for the first)
                STA     f:EVWAIT
                BCS     @none
                LDA     OSR
                BEQ     @none
                LDA     f:EVB + IE_KIND
                CMP     #IEK_KEY
                BEQ     :+
                JSR     EVP7           ;  another kind: the sound and clock code's, A the kind (the game port's, the sound card's)
                BRA     EVP816
:
                LDA     f:EVB + IE_FLAGS
                AND     #IEF_UP
                BNE     EVP816         ; a release
                LDA     f:EVB + IE_MODS
                TAX
                LDA     f:EVB + IE_CODE
                JSR     KEYEV          ; (its $40, OODOS 1.x's own repeat, not wanted: the card repeats)
                ASL     A
                BCC     EVP816
                LDA     #$80           ; the break
                RTS
@none:          LDA     #0
                RTS

; INRDW: one event into EVB, waited for. INRD1: one if there is one (EVWAIT nonzero: waited for). OSR the count, C set
; if the call failed.
INRDW:          LDA     #1
                STA     f:EVWAIT
INRD1:          LDA     #IRB_SIZE
                STA     f:IRB + IRB_LEN
                LDA     #<EVB
                STA     f:IRB + IRB_BUF
                LDA     #>EVB
                STA     f:IRB + IRB_BUF + 1
                LDA     #^EVB
                STA     f:IRB + IRB_BUF + 2
                LDA     #1
                STA     f:IRB + IRB_MAX
                LDA     #0
                STA     f:IRB + IRB_LEN + 1
                STA     f:IRB + IRB_BUF + 3
                STA     f:IRB + IRB_MAX + 1
                STA     f:IRB + IRB_FLAGS + 1
                LDA     f:EVWAIT
                BEQ     :+
                LDA     #<IRF_WAIT
:               STA     f:IRB + IRB_FLAGS
                OSB     IN_READ, IRB
                RTS

; --- KLED816 ------------------------------------------------------------------------------------------------------

KLED816:        AND     #$02           ; Caps Lock's light, bit 1
                ORA     #$01           ; Num Lock's on (the keypad gives digits)
                PHA
                LDA     #12
                LDX     #ICW_LEDS
                JSR     ICFG           ; (the call made with Num Lock's alone, then again with A's)
                PLA
                STA     f:ICB + ICB_LEDS
                OSB     IN_CONFIG, ICB
                RTS

; --- DSB816 -------------------------------------------------------------------------------------------------------

; DSB816: A the byte (a POKE's), C set a POKE; RDL/RDH the offset, SAVSEG the segment. A the byte back (a PEEK's).
DSB816:         STA     f:DSV
                LDA     #0
                ROR     A
                STA     f:DSDIR        ; bit 7: a POKE
                LDA     SAVSEG
                ORA     SAVSEG+1
                BNE     @seg
                LDA     f:DSDIR        ; segment 0: the workspace's byte
                BMI     :+
                LDA     (RDL)
                RTS
:               LDA     f:DSV
                STA     (RDL)
                RTS
@seg:           LDA     SAVSEG+1       ; the 20-bit address: the segment x 16 + the offset, wrapping at 1 MB
                LSR     A
                LSR     A
                LSR     A
                LSR     A
                STA     f:DSO + 2
                REP     #$20
                LDA     SAVSEG
                ASL     A
                ASL     A
                ASL     A
                ASL     A
                CLC
                ADC     RDL
                STA     f:DSO
                SEP     #$20
                LDA     f:DSO + 2
                ADC     #0
                AND     #$0F
                CMP     #$08           ; &H80000-&H8FFFF: the page's offset the low 16 bits
                BEQ     @scr
                CMP     #$0B           ; &HB8000-&HBFFFF less &H8000; &HB0000-&HB7FFF as it is
                BNE     @fc
                LDA     f:DSO + 1
                AND     #$7F
                STA     f:DSO + 1
@scr:           BIT     SCRMOD         ; the console's mode: no page
                BPL     @fc
                LDA     GMOD           ;  a graphics mode: its page (OEMGFX.ASM)
                BEQ     :+
                JMP     G8DS
:
                LDA     f:DSDIR        ; C: a POKE (SCPAGP forgets the cache)
                ASL     A
                JSR     SCPAGP         ; A/X/Y the active page's address, GXT its reach
                STA     DMB + 1
                STX     DMB + 2
                STY     DMB + 3
                REP     #$20
                LDA     f:DSO          ; the offset below the reach
                CMP     GXT
                BCS     @fc16
                CLC
                ADC     DMB + 1
                STA     DMB + 1
                SEP     #$20
                LDA     DMB + 3
                ADC     #0
                STA     DMB + 3
                LDA     #<DSV          ; DSV the other end, one byte
                STA     DMB + 4
                LDA     #>DSV
                STA     DMB + 5
                LDA     #^DSV
                STA     DMB + 6
                LDA     #1
                STA     DMB + 7
                STZ     DMB + 8
                LDA     f:DSDIR
                BPL     @mv            ; a PEEK: from the page to DSV
                LDX     #2             ; a POKE: the other way
:               LDA     DMB + 1,X
                PHA
                LDA     DMB + 4,X
                STA     DMB + 1,X
                PLA
                STA     DMB + 4,X
                DEX
                BPL     :-
@mv:            JSR     DMV816
                LDA     f:DSV
                RTS
@fc16:          SEP     #$20
@fc:            JMP     A_FCERR

;   SCNIPL    start-up, from GWINIT in screen mode: A/X the text pages' first card page (GXSTRT allocated them);
;             the cache's physical address (function 73), 80 x 25, the pages cleared, the layer shown (TXMODE)
;   TXRUN     OUTDO's TXBUF (the console's bytes, LOWRAM) through PUTC
;   LCPYP     LCOPY (GWSTS.ASM's LCPY, the OEM's): the visual page's text to LST:
;
; The cursor: the cell's attribute made inverse and blinking while GW-BASIC waits for a key in the editor
; (CSRTYP 1 or 2); LOCATE's user cursor (3) isn't shown.

; --- SCNIPL, TXRUN ------------------------------------------------------------------------

SCNIPL:
                LDA     #<CACHE        ; (the cache's long address, the workspace's bank)
                STA     CACHEP
                LDA     #>CACHE
                STA     CACHEP + 1
                PHB
                PLA
                STA     CACHEP + 2
                LDA     #7             ; COLOR 7,0,0
                STA     FGC
                STA     ATTR
                STZ     BGC
                STZ     BRDC
                STZ     APAGE
                STZ     VPAGE
                STZ     CROW
                LDA     #$FF
                STA     CDLO
                STZ     CDHI
                STZ     CSRTYP
                STZ     CSRFLG
                STZ     CURON
                STZ     TWOBYT
                STZ     KEYSW
                STZ     F_EDIT
                STZ     F_INST
                STZ     F_EDP6
                JSR     SCNIPL8
                LDA     #80
                LDX     #25
                JSR     SCNSWI
                JSR     PGINIT6        ; every page blank (page 0 too, so CLRSCN's
                JSR     SCNBRK         ;   fill isn't done again: its CURON and SCNCLR)
                STZ     CURON
                JSR     SCNCLR
                JSR     VSHOW
                JSR     KEYINI
                JMP     P6OUT

TXRUN:          JSR     P6IN
                JMP     P6OUT

; LCPYP: the visual page's LINCNT rows, the key line's too, to LST: by
; function 5, as text: each row's trailing blanks left out, a character
; below 32 or $FF sent as a blank, a CR and an LF after each; LPT1's column
; 0 after. TXBUF's bytes and the cached row reach the card first; the rows
; are read into the cache (ROWIN on the visual page), which is then
; forgotten (APGSET).
LCPYP:          JSR     P6IN
                JSR     FLUSH6
                LDA     VPAGE
                JSR     PGSET
                LDA     #1
                STA     LCR
@row:           LDA     LCR
                JSR     ROWIN
                LDA     CRTWID         ; the last cell that isn't a blank
                ASL     A
                TAY
@trim:          LDA     CACHE - 2,Y
                JSR     LCHAR
                BNE     @last
                DEY
                DEY
                BNE     @trim
@last:          STY     LCN
                LDY     #0
@out:           CPY     LCN
                BEQ     @eol
                INY
                INY
                PHY
                LDA     CACHE - 2,Y
                JSR     LCHAR
                JSR     LSTOUT
                PLY
                BRA     @out
@eol:           LDA     #13
                JSR     LSTOUT
                LDA     #10
                JSR     LSTOUT
                LDA     LCR
                INC     LCR
                CMP     LINCNT
                BCC     @row
                STZ     LPTPOS
                JSR     APGSET         ; the active page's again, the cache empty
                JMP     P6OUT

; LCHAR: A a cell's character as LCOPY sends it (a blank for one below 32
; or $FF); Z set for a blank.
LCHAR:          CMP     #' '
                BCC     @b
                CMP     #$FF
                BNE     @x
@b:             LDA     #' '
@x:             CMP     #' '
                RTS

LSTOUT:         JMP     A_LPTOUT

; P6IN: OUTDO's bytes waiting in TXBUF, out first (every entry of the screen's but TXRUN's own does this before
; anything else). OO-2: a run of PRINT's characters goes straight into the cached row (FASTRN), as PUTC and
; SCNOUT's own fast path would put them one by one, while nothing needs more: not in the editor, no escape,
; insert or cursor, the cursor's line EOL-terminated and the cursor on it (the 30,000-cycle gate).
P6IN:           LDX     #0
@l:             CPX     TXLEN
                BCS     @d
                LDA     F_EDIT
                ORA     ESCFLG
                ORA     F_INST
                ORA     CSRFLG
                ORA     TWOBYT
                BNE     @one
                LDA     LINLEN
                CMP     CSRX
                BCC     @one
                LDY     CSRY
                LDA     TTTRM,Y
                AND     #$7F
                CMP     #TRMEOL
                BNE     @one
                LDA     TXBUF,X
                CMP     #' '
                BCC     @one
                CMP     #$FF
                BEQ     @one
                LDA     CSRY
                CMP     CROW
                BEQ     @c
                PHX
                JSR     ROWIN
                PLX
                BCS     @one
@c:             JSR     FASTRN
                BRA     @l
@one:           LDA     TXBUF,X
                PHX
                JSR     PUTC
                PLX
                INX
                BRA     @l
@d:             STZ     TXLEN
                RTS

; FASTRN: TXBUF's printable characters from X into the cached row, to its
; end at most: X past them. The terminator, LSTPOS and FSTPOS, LSTCHR,
; F_CRET and the cursor as SCNOUT leaves them after the last.
FASTRN:         LDA     CSRX
                STA     FRC0
                ASL     A
                TAY
                LDA     LINLEN
                ASL     A
                STA     FRLIM
@lp:            LDA     TXBUF,X
                CMP     #' '
                BCC     @e
                CMP     #$FF
                BEQ     @e
                STA     CACHE - 2,Y
                LDA     ATTR
                STA     CACHE - 1,Y
                INY
                INY
                INX
                CPX     TXLEN
                BCS     @e
                CPY     FRLIM
                BCC     @lp
                BEQ     @lp
@e:             TYA
                LSR     A
                STA     CSRX
                DEC     A
                STA     FRL            ; the last place written
                LDA     FRC0
                ASL     A
                CMP     CDLO
                BCS     :+
                STA     CDLO
:               LDA     FRL
                ASL     A
                CMP     CDHI
                BCC     :+
                STA     CDHI
:               LDY     CSRY
                LDA     FRL
                CMP     TTCOL,Y
                BCC     :+
                STA     TTCOL,Y
:               CPY     LSTLNE
                BNE     :+
                CMP     LSTCOL
                BCC     :+
                STA     LSTCOL
:               CPY     FSTLIN
                BNE     :+
                LDA     FRC0
                CMP     FSTCOL
                BCS     :+
                STA     FSTCOL
:               LDA     TXBUF - 1,X
                STA     LSTCHR
                LDA     #$FF
                STA     F_CRET
                STZ     CSRTYP
                RTS

; P6OUT: before every return from the screen: the cached row written back (it is kept: only the screen writes
; the text pages, and a scroll, a clear or a page's change forgets it), and TTYPOS (OUTDO's column) the
; cursor's, CSRX less 1.
P6OUT:          JSR     FLUSH6
                LDA     CSRX
                DEC     A
                STA     TTYPOS
                RTS

; --- PUTC (GIOSCN.ASM 191, SCNSOT and SCNOL1, the console's: no file) ----------------------

; PUTC: A, a byte to the screen. In the editor a $FF starts a two-byte function (TWOBYT); a CR is a CR and an
; LF, and an LF straight after a CR is dropped (LSTCHR, shared with SCRN:, GIOSCN.ASM).
PUTC:           LDX     TWOBYT
                BEQ     @one
                STZ     TWOBYT
                STX     xAH
                BRA     SCNOL1
@one:           LDX     F_EDIT
                BEQ     @n
                CMP     #$FF
                BNE     @n
                STA     TWOBYT
                RTS
@n:             STZ     xAH
SCNOL1:         LDX     LSTCHR
                STA     LSTCHR
                CPX     #13
                BNE     @nt
                CMP     #10
                BEQ     @r
@nt:            PHA
                JSR     SCNOUT
                PLA
                CMP     #13
                BNE     @r
                STZ     xAH
                LDA     #10
                JMP     SCNOUT
@r:             RTS

; --- PRTMAP, EDTMAP (the OEM's maps) ------------------------------------------------------

; PRTMAP: PRINT's characters. Z clear always (nothing ignored); AH $FF for
; a function: the PC's BEL, TAB, LF, home, clear, CR and the four cursor
; moves (7, 9-13, 28-31), and $FF, the "not typed" mark; anything else its
; glyph.
PRTMAP:         LDA     xAH
                BNE     @pr
                LDA     xAL
                CMP     #$FF
                BEQ     @fn
                CMP     #7
                BEQ     @fn
                CMP     #9
                BCC     @pr
                CMP     #14
                BCC     @fn
                CMP     #28
                BCC     @pr
                CMP     #32
                BCS     @pr
@fn:            LDA     #$FF
                STA     xAH
@pr:            LDA     #1
                RTS

; EDTMAP: the editor's characters. A two-byte function ($FF, code) as it
; is; a control character or DEL typed is its function ($FF, it); anything
; else printed. Z clear always.
EDTMAP:         LDA     xAH
                BNE     @pr
                LDA     xAL
                CMP     #$7F
                BEQ     @fn
                CMP     #' '
                BCS     @pr
@fn:            LDA     #$FF
                STA     xAH
@pr:            LDA     #1
                RTS

; --- The row cache ------------------------------------------------------------------------

; ROWADR: A a row (1-LINCNT): CRADR its card address on the active page. C
; set: no such row.
ROWADR:         CMP     #1
                BCC     @bad
                CMP     LINCNT
                BEQ     :+
                BCS     @bad
:               TAX
                CLC
                LDA     APG
                ADC     RWOLO,X
                STA     CRADR
                LDA     APG + 1
                ADC     RWOHI,X
                STA     CRADR + 1
                LDA     APG + 2
                ADC     #0
                STA     CRADR + 2
                CLC
                RTS
@bad:           SEC
                RTS

; ROWIN: A a row: the cache on it, read from the card if it wasn't there.
; C set: no such row.
ROWIN:          CMP     CROW
                BEQ     @in
                PHA
                JSR     FLUSH6
                PLA
                JSR     ROWADR
                BCS     @x
                STX     CROW
                LDA     #DM_VREAD
                STA     DMB
                LDX     #2
@a:             LDA     CRADR,X
                STA     DMB + 1,X
                LDA     CACHEP,X
                STA     DMB + 4,X
                DEX
                BPL     @a
                JSR     ROWLEN
                JSR     DMCALL
@in:            CLC
@x:             RTS

; ROWLEN: DMB's length a row's bytes, CRTWID x 2.
ROWLEN:         LDA     CRTWID
                ASL     A
                STA     DMB + 7
                STZ     DMB + 8
                RTS

; FLUSH6: the cached row's written span back to the card.
FLUSH6:          LDA     CDHI
                BEQ     @x
                LDA     #DM_VWRITE
                STA     DMB
                SEC
                LDA     CDLO
                SBC     #2
                STA     FLO
                CLC
                LDA     CACHEP
                ADC     FLO
                STA     DMB + 1
                LDA     CACHEP + 1
                ADC     #0
                STA     DMB + 2
                LDA     CACHEP + 2
                ADC     #0
                STA     DMB + 3
                CLC
                LDA     CRADR
                ADC     FLO
                STA     DMB + 4
                LDA     CRADR + 1
                ADC     #0
                STA     DMB + 5
                LDA     CRADR + 2
                ADC     #0
                STA     DMB + 6
                SEC
                LDA     CDHI
                SBC     CDLO
                CLC
                ADC     #2
                STA     DMB + 7
                STZ     DMB + 8
                JSR     DMCALL
                LDA     #$FF
                STA     CDLO
                STZ     CDHI
@x:             RTS

; DMCALL: function 83 on DMB. (the pages are in the aperture, and the CPU moves the run: OEMSCN.ASM DMV816.)
DMCALL:
                JMP     DMV816

; CELL: A a row, X a column: the cache on the row, Y the cell's place
; (CACHE-2,Y the character, CACHE-1,Y the attribute). C set: no such cell.
CELL:           PHX
                JSR     ROWIN
                PLX
                BCS     @x
                TXA
                BEQ     @bad
                CMP     CRTWID
                BEQ     :+
                BCS     @bad
:               ASL     A
                TAY
                CLC
@x:             RTS
@bad:           SEC
                RTS

; DIRTY: Y a cell just written: in the span to write back.
DIRTY:          CPY     CDLO
                BCS     :+
                STY     CDLO
:               CPY     CDHI
                BCC     :+
                STY     CDHI
:               RTS

; --- SCROUT, SCRINP, SCRATR, CLREOL -------------------------------------------------------

; SCROUT: A at (DH, DL) in the current attribute. xD* kept; C clear (no
; escape sequence).
SCROUT:         LDX     xDL            ; the cached row: no call
                CPX     CROW
                BNE     @far
                LDX     xDH
                BEQ     @x
                CPX     CRTWID
                BEQ     :+
                BCS     @x
:               PHA
                TXA
                ASL     A
                TAY
                PLA
                BRA     @st
@far:           PHA
                LDA     xDL
                LDX     xDH
                JSR     CELL
                PLA
                BCS     @x
@st:            STA     CACHE - 2,Y
                LDA     ATTR
                STA     CACHE - 1,Y
                CPY     CDLO           ; DIRTY's
                BCS     :+
                STY     CDLO
:               CPY     CDHI
                BCC     @x
                STY     CDHI
@x:             CLC
                RTS

; SCRINP: the character at (DH, DL): A and AL (AH 0); a blank off the
; screen. C clear.
SCRINP:         LDA     xDL
                LDX     xDH
                JSR     CELL
                LDA     #' '
                BCS     @x
                LDA     CACHE - 2,Y
@x:             STA     xAL
                STZ     xAH
                CLC
                RTS

; SCRATR: the attribute at (DH, DL): A; 0 off the screen.
SCRATR:         LDA     xDL
                LDX     xDH
                JSR     CELL
                LDA     #0
                BCS     @x
                LDA     CACHE - 1,Y
@x:             RTS

; CLREOL: DL from DH to its end blank, in the current attribute. A whole
; row needs no read: the cache is put on it as it is written. xD* kept.
CLREOL:         LDA     xDH
                CMP     #2
                BCC     :+
                JMP     @part
:
                LDA     xDL
                CMP     CROW
                BEQ     @fill
                JSR     FLUSH6
                LDA     xDL
                JSR     ROWADR
                BCC     :+
                RTS
:               STX     CROW
@fill:          LDA     CRTWID         ; the scroll's blank row: 16 cells a turn
                ASL     A
                STA     CDHI
                TAY
                LDX     ATTR
@f:             CPY     #32            ; (40 columns: 2 turns, then 8 cells left)
                BCS     :+
                JMP     @f8
:               LDA     #' '
                STA     CACHE - 2,Y
                STA     CACHE - 4,Y
                STA     CACHE - 6,Y
                STA     CACHE - 8,Y
                STA     CACHE - 10,Y
                STA     CACHE - 12,Y
                STA     CACHE - 14,Y
                STA     CACHE - 16,Y
                STA     CACHE - 18,Y
                STA     CACHE - 20,Y
                STA     CACHE - 22,Y
                STA     CACHE - 24,Y
                STA     CACHE - 26,Y
                STA     CACHE - 28,Y
                STA     CACHE - 30,Y
                STA     CACHE - 32,Y
                TXA
                STA     CACHE - 1,Y
                STA     CACHE - 3,Y
                STA     CACHE - 5,Y
                STA     CACHE - 7,Y
                STA     CACHE - 9,Y
                STA     CACHE - 11,Y
                STA     CACHE - 13,Y
                STA     CACHE - 15,Y
                STA     CACHE - 17,Y
                STA     CACHE - 19,Y
                STA     CACHE - 21,Y
                STA     CACHE - 23,Y
                STA     CACHE - 25,Y
                STA     CACHE - 27,Y
                STA     CACHE - 29,Y
                STA     CACHE - 31,Y
                TYA
                SEC
                SBC     #32
                TAY
                BEQ     @fd
                JMP     @f
@f8:            LDA     #' '           ; (cells 1-8: bytes 0-15)
                STA     CACHE + 0
                STA     CACHE + 2
                STA     CACHE + 4
                STA     CACHE + 6
                STA     CACHE + 8
                STA     CACHE + 10
                STA     CACHE + 12
                STA     CACHE + 14
                TXA
                STA     CACHE + 1
                STA     CACHE + 3
                STA     CACHE + 5
                STA     CACHE + 7
                STA     CACHE + 9
                STA     CACHE + 11
                STA     CACHE + 13
                STA     CACHE + 15
@fd:            LDA     #2
                STA     CDLO
@r:             RTS
@part:          LDA     xDH
                PHA
@l:             LDA     xDH
                CMP     CRTWID
                BEQ     :+
                BCS     @d
:               LDA     #' '
                JSR     SCROUT
                INC     xDH
                BRA     @l
@d:             PLA
                STA     xDH
                RTS

; --- SCROLL -------------------------------------------------------------------------------

; SCROLL: CH columns of CL rows from (AH, AL) to (BH, BL). Rows (CL 2 or
; more: always whole ones) by DM_VCOPY on the card, the cache written back
; and forgotten first; up in one copy (forward over itself is exact), down
; a row at a time from the last. One row's part through the cache, by TMP.
; xA*, xB*, xC*, xD* kept.
SCROLL:         LDA     xCL
                CMP     #2
                BCS     @rows
                LDA     xCH
                BEQ     @x
                LDX     #0             ; the source's cells into TMP
                STZ     SCI
@rd:            CLC
                LDA     xAH
                ADC     SCI
                TAX
                LDA     xAL
                JSR     CELL
                LDX     SCI
                LDA     #' '
                STA     TMP,X
                LDA     ATTR
                STA     TMP + 80,X
                BCS     :+
                LDA     CACHE - 2,Y
                STA     TMP,X
                LDA     CACHE - 1,Y
                STA     TMP + 80,X
:               INC     SCI
                LDA     SCI
                CMP     xCH
                BCC     @rd
                STZ     SCI            ; then to the destination
@wr:            CLC
                LDA     xBH
                ADC     SCI
                TAX
                LDA     xBL
                JSR     CELL
                BCS     :+
                LDX     SCI
                LDA     TMP,X
                STA     CACHE - 2,Y
                LDA     TMP + 80,X
                STA     CACHE - 1,Y
                JSR     DIRTY
:               INC     SCI
                LDA     SCI
                CMP     xCH
                BCC     @wr
@x:             RTS
@rows:          JSR     FLUSH6
                STZ     CROW
                LDA     #DM_VCOPY
                STA     DMB
                LDA     xBL
                CMP     xAL
                BCS     @down
                LDX     xAL            ; up: CL rows in one copy, from row AL
                CLC                    ;   to row BL of the active page
                LDA     APG
                ADC     RWOLO,X
                STA     DMB + 1
                LDA     APG + 1
                ADC     RWOHI,X
                STA     DMB + 2
                LDA     APG + 2
                ADC     #0
                STA     DMB + 3
                LDX     xBL
                CLC
                LDA     APG
                ADC     RWOLO,X
                STA     DMB + 4
                LDA     APG + 1
                ADC     RWOHI,X
                STA     DMB + 5
                LDA     APG + 2
                ADC     #0
                STA     DMB + 6
                LDX     xCL            ; CL x the stride: row CL+1's offset
                LDA     RWOLO + 1,X
                STA     DMB + 7
                LDA     RWOHI + 1,X
                STA     DMB + 8
                JMP     DMCALL
@down:          LDA     xCL            ; down: from the last row
                STA     SCI
@dl:            DEC     SCI
                CLC
                LDA     xAL
                ADC     SCI
                JSR     ROWADR
                LDX     #2
@s2:            LDA     CRADR,X
                STA     DMB + 1,X
                DEX
                BPL     @s2
                CLC
                LDA     xBL
                ADC     SCI
                JSR     ROWADR
                BCS     @dn
                LDX     #2
@d2:            LDA     CRADR,X
                STA     DMB + 4,X
                DEX
                BPL     @d2
                LDA     STRIDE
                STA     DMB + 7
                STZ     DMB + 8
                LDA     #DM_VCOPY
                STA     DMB
                JSR     DMCALL
@dn:            LDA     SCI
                BNE     @dl
                RTS

; --- CLRSCN, PGINIT6 -----------------------------------------------------------------------

; CLRSCN: the active page's rows 1-LINCNT blank in the current attribute
; (one cell written, then a forward DM_VCOPY over itself repeats it, as
; DM_FILL does), then SCNCLR: the terminators, the cursor home, the key line.
CLRSCN:         LDA     LINCNT
                STA     SCI
                LDA     APG
                LDX     APG + 1
                LDY     APG + 2
                JSR     FILL
                STZ     CURON
                JMP     SCNCLR

; FILL: SCI rows of STRIDE bytes from the card address A, X, Y blank.
FILL:           PHA                    ; the cached row written back first (FLUSH6 uses DMB)
                PHX
                PHY
                JSR     FLUSH6
                STZ     CROW
                PLY
                PLX
                PLA
                STA     DMB + 4
                STX     DMB + 5
                STY     DMB + 6
                LDA     #' '
                STA     CACHE
                LDA     ATTR
                STA     CACHE + 1
                LDA     #DM_VWRITE
                STA     DMB
                LDX     #2
@s:             LDA     CACHEP,X
                STA     DMB + 1,X
                DEX
                BPL     @s
                LDA     #2
                STA     DMB + 7
                STZ     DMB + 8
                JSR     DMCALL
                LDA     #DM_VCOPY      ; the cell repeated over the rest
                STA     DMB
                LDX     #2
@c:             LDA     DMB + 4,X
                STA     DMB + 1,X
                DEX
                BPL     @c
                CLC
                LDA     DMB + 4
                ADC     #2
                STA     DMB + 4
                BCC     :+
                INC     DMB + 5
                BNE     :+
                INC     DMB + 6
:               LDX     SCI            ; SCI x STRIDE - 2: row SCI+1's offset less 2
                SEC
                LDA     RWOLO + 1,X
                SBC     #2
                STA     DMB + 7
                LDA     RWOHI + 1,X
                SBC     #0
                STA     DMB + 8
                JMP     DMCALL

; PGINIT6: for the width (CRTWID): the pages' size (20 card pages at 80 columns, 12 at 40) and count (4, 8), the
; stride, the rows' offsets, the active page's address; and every page blank: its LINCNT rows in ATTR, then BANDS the
; rest.
PGINIT6:         LDX     #20
                LDY     #4
                LDA     CRTWID
                ASL     A
                STA     STRIDE
                CMP     #160
                BEQ     :+
                LDX     #12
                LDY     #8
:               STX     PGSIZE
                STY     NPAGES
                STZ     RWOLO + 1
                STZ     RWOHI + 1
                LDX     #1
@r:             CLC
                LDA     RWOLO,X
                ADC     STRIDE
                STA     RWOLO + 1,X
                LDA     RWOHI,X
                ADC     #0
                STA     RWOHI + 1,X
                INX
                CPX     #NMLINE + 1
                BCC     @r
                JSR     APGSET
                LDA     LINCNT         ; (every page a surface of its own, of 30 rows: BANDS
                STA     SCI            ;   fills those past LINCNT)
                LDA     NPAGES
@p8:            DEC     A
                PHA
                JSR     PGADR
                JSR     FILL
                PLA
                BNE     @p8
                ; (on into BANDS)

; BANDS: with 25 rows, the 30-row layer's rows 26-30 (the bands above and
; below the text, centred by VSCROLL 440) blank in the border's colour, as
; the background, on every page: the border shows as the PC's overscan
; (PGINIT6, and COLOR's border). The text's rows, CLS and the scroll never
; touch them. The border's 3 bits, as the background's (bit 7 is BLINK).
BANDS:          SEC
                LDA     #NMLINE
                SBC     LINCNT
                BEQ     @x
                STA     SCI
                LDA     ATTR
                PHA
                LDA     BRDC
                AND     #$07
                ASL     A
                ASL     A
                ASL     A
                ASL     A
                STA     ATTR
                LDA     NPAGES
@p:             DEC     A
                PHA
                JSR     PGADR          ; (A/X/Y the page's address)
                STA     DMB + 4
                STX     DMB + 5
                STY     DMB + 6
                LDY     LINCNT         ; row LINCNT+1's offset added
                CLC
                LDA     DMB + 4
                ADC     RWOLO + 1,Y
                PHA
                LDA     DMB + 5
                ADC     RWOHI + 1,Y
                TAX
                LDA     DMB + 6
                ADC     #0
                TAY
                PLA
                JSR     FILL
                PLA
                BNE     @p
                PLA
                STA     ATTR
@x:             RTS

; APGSET: APG the active page's card address, PGBASE + APAGE x PGSIZE pages;
; PGSET: page A's (LCPYP's visual page). The cache forgotten.
APGSET:         LDA     APAGE
PGSET:          JSR     PGADR
                STA     APG
                STX     APG + 1
                STY     APG + 2
                STZ     CROW
                RTS

; PGADR: A a page: A/X/Y its address in the aperture, low to bank (OEMSCN.ASM SCRSTR mapped it).
PGADR:          TAX
                LDA     f:PGAB,X
                TAY
                LDA     f:PGAM,X
                PHA
                LDA     f:PGAL,X
                PLX
                RTS

; VSHOW: the visual page on layer 0, through TXMODE (OOLIB's GX_LAYER, GX_SCROLL, GX_BORDER, GX_SHOW): A/X its
; card page, Y BLINK, 25 rows centred (VSCROLL 440, 40 lines above and below), the border in bits 5-2, 40
; columns in bit 0; in a graphics mode on layer 1, over the graphics, bit 1.
VSHOW:
                LDA     #VLT_TEXT80 | VCF_BLINK ; (OEMSCN.ASM VSH816, layer 0 by VID_LAYER, the border by
                LDX     CRTWID         ; VID_DISPLAY; in a graphics mode layer 1, over them, GMOD's)
                CPX     #40
                BNE     :+
                LDA     #VLT_TEXT40 | VCF_BLINK
:               LDX     VPAGE
                LDY     LINCNT
                JMP     VSH816

; --- FKYFMT, FKYADV (the OEM's: the key line's format) ----------------------------------

; FKYFMT: X the keys the line shows, A the first: 10 from F1 at 80 columns,
; 5 from FKYST (F1 or F6) at 40; 6 characters each (KEYDSP's).
FKYFMT:         LDX     #10
                LDA     #1
                LDY     CRTWID
                CPY     #40
                BNE     @x
                LDX     #5
                LDA     FKYST
@x:             RTS

; FKYADV: Z set (the line off): its first keys; A $FF (on). Z clear: the next keys, at 40 columns F6-F10 after
; F1-F5, A $FF; past the last (F6-F10, or any at 80 columns) A 0 (off).
FKYADV:         BNE     @adv
                LDA     #1
@set:           STA     FKYST
                LDA     #$FF
                RTS
@adv:           LDA     CRTWID
                CMP     #40
                BNE     @off
                LDA     FKYST
                CMP     #6
                BEQ     @off
                LDA     #6
                BRA     @set
@off:           LDA     #0
                RTS

; --- The cursor (GIOKYB.ASM's STCTYP and SETCSR; CSRDSP the OEM's) ------------------------

; STCTYP: C set: the user's cursor (3); else the editor's, insert (1) or
; overwrite (2). The flags and A kept.
STCTYP:         PHP
                PHA
                LDA     #3
                BCS     @s
                DEC     A
                LDX     F_INST
                BEQ     @s
                DEC     A
@s:             STA     CSRTYP
                PLA
                PLP
                RTS

; SETCSR: the cursor as CSRTYP says, if that changed.
SETCSR:         LDA     CSRTYP
                CMP     CSRFLG
                BEQ     @x
                STA     CSRFLG
                JMP     CSRDSP
@x:             RTS

; CSRDSP: A the cursor's type at DX: the old cell's attribute put back; then for 1 and 2 the cell
; inverse and blinking. 0 and 3 show none.
CSRDSP:         PHA
                LDA     CURON
                BEQ     @show
                STZ     CURON
                LDA     CURR
                LDX     CURC
                JSR     CELL
                BCS     @show
                LDA     CURA
                STA     CACHE - 1,Y
                JSR     DIRTY
@show:          PLA
                CMP     #1
                BEQ     @on
                CMP     #2
                BNE     @x
@on:            LDA     xDL
                LDX     xDH
                JSR     CELL
                BCS     @x
                LDA     xDL
                STA     CURR
                LDA     xDH
                STA     CURC
                LDA     CACHE - 1,Y
                STA     CURA
                AND     #$07           ; the foreground's low 3 bits the background
                ASL     A
                ASL     A
                ASL     A
                ASL     A
                STA     SCI
                LDA     CURA
                LSR     A
                LSR     A
                LSR     A
                LSR     A
                AND     #$07           ; the background the foreground
                ORA     SCI
                ORA     #$80           ; blinking
                STA     CACHE - 1,Y
                JSR     DIRTY
                LDA     #1
                STA     CURON
@x:             RTS

; SCPAGP: DEF SEG's screen page, for DSBYTE and DSRUN: TXBUF's bytes out and the cached row written back (P6IN,
; P6OUT), and with C set (the graphics will write the page) the cache forgotten. A/X/Y the active page's card
; address, GXT its reach in bytes: LINCNT rows, or the PC's page (4,096 at 80 columns, 2,048 at 40) with 25.
SCPAGP:         PHP
                JSR     P6IN
                JSR     P6OUT
                PLP
                BCC     :+
                STZ     CROW
:               LDX     LINCNT
                LDA     RWOLO + 1,X
                STA     GXT
                LDA     RWOHI + 1,X
                CPX     #25
                BNE     :+
                STZ     GXT
                LDA     #$10
                LDX     CRTWID
                CPX     #80
                BEQ     :+
                LSR     A
:               STA     GXT + 1
                LDA     APG
                LDX     APG + 1
                LDY     APG + 2
                RTS

; KEYDP : after KEY n,"text" (GIO86.ASM) has written the key's text (STRTAB), the key line drawn again if it is
; on (GWSTS.ASM's KEY's end); else the last line as it is.
KEYDP:          JSR     P6IN
                LDA     KEYSW
                BEQ     :+
                JSR     KEYDSP
:               JMP     P6OUT

; LOCLIM: for LOCATE (GIO86.ASM), A the last row a line may name: LINCNT, less 1 with the key line on (KEYSW
; $FF), as LOCATP checks it.
LOCLIM:         LDA     LINCNT
                CLC
                ADC     KEYSW
                RTS

.data

CSRTYP:         .res    1              ; the cursor wanted (GIOKYB.ASM's)
CSRFLG:         .res    1              ; and shown
TWOBYT:         .res    1              ; SCNSOT's two-byte function's first byte
ATTR:           .res    1              ; the attribute characters are written in
FGC:            .res    1              ; COLOR's: foreground (0-31), background, border
BGC:            .res    1
BRDC:           .res    1
APAGE:          .res    1              ; SCREEN's active page
VPAGE:          .res    1              ; and visual page
NPAGES:         .res    1
PGSIZE:         .res    1              ; a page's card pages
STRIDE:         .res    1              ; a row's bytes
APG:            .res    3              ; the active page's card address
RWOLO:          .res    NMLINE + 2     ; a row's offset in a page, by row from 1 (row
RWOHI:          .res    NMLINE + 2     ;   n+1's is n rows' bytes, to 31)
CROW:           .res    1              ; the row in the cache, 0 none
CDLO:           .res    1              ; its span to write back: cells CDLO/2 .. CDHI/2
CDHI:           .res    1              ;   (0: none)
CRADR:          .res    3              ; its card address
FLO:            .res    1
FRC0:           .res    1              ; FASTRN's first place, last, and limit
FRL:            .res    1
FRLIM:          .res    1
SCI:            .res    1              ; a count
FKYST:          .res    1              ; the key line's first key at 40 columns: 1 or 6
LCR:            .res    1              ; LCPYP's row
LCN:            .res    1              ;   and its last cell x 2
CURON:          .res    1              ; the cursor shown: at CURR, CURC, over CURA
CURR:           .res    1
CURC:           .res    1
CURA:           .res    1
DMB:            .res    9              ; function 83's block
CACHEP:         .res    3              ; the cache's physical address
CACHE:          .res    160            ; the row: a character and an attribute a cell
TMP:            .res    160            ; SCROLL's: 80 characters, then their attributes (and CFONT's DRAWTEXT, at start-up)

.segment "FARRAM"

; The OODOS OEM layer's own RAM for the screen and the keyboard (OEMSCN.ASM, bank B's), out of the workspace as
; OODOS.ASM's is (816a.cfg's FARRAM: GWBASIC.816's third segment), so FRE loses none of it: the surfaces'
; numbers and their places in the aperture, and the blocks the video and input calls take, each reached by a
; long address.

FONTH:          .res    2              ; the font's surface (VFMT_I8, 256 x 16: 4,096 bytes)
PGH:            .res    2 * PAGES      ; each page's surface (80 x 30 cells, 4,800 bytes; 40 columns use 2,400)
PGAL:           .res    PAGES          ;   and its first byte in the aperture: low,
PGAM:           .res    PAGES          ;   middle
PGAB:           .res    PAGES          ;   and bank bytes
VBLK:           .res    20             ; VID_ALLOC's, VID_LAYER's and VID_DISPLAY's block
IRB:            .res    12             ; IN_READ's
EVB:            .res    16             ;   and the one event it reads
ICB:            .res    14             ; IN_CONFIG's
EVWAIT:         .res    1              ; nonzero: the next IN_READ waits for an event (OEMSCN.ASM EVP816)
DSV:            .res    1              ; DEF SEG's byte (OEMSCN.ASM DSB816),
DSDIR:          .res    1              ;   bit 7 a POKE,
DSO:            .res    3              ;   and the 20-bit address, then the offset in the page
; (OEMGFX.ASM): the graphics' surfaces, palettes and staging
GSH:            .res    2              ; the graphics mode's page (0: none)
GSM:            .res    2              ;   and SCREEN 1's map
CGA16:          .res    32             ; the console's entries 0-15, read at the start (G8CGA)
PALB:           .res    512            ; the 256 entries a mode's palette is made in (G8PAL)
G8ARG:          .res    12             ; VOP_FILL's arguments (G8CLR)
G8SC:           .res    1              ; nonzero: BLOAD's run staged (DSR816, DSP816)
G8K:            .res    2              ;   its first offset in the page,
G8N:            .res    2              ;   its bytes
GSTG:           .res    $4000          ; SCREEN 1's and 2's page as the PC's (&H0000-&H3FFF): BLOAD's and BSAVE's
                                       ;   staging, and the gaps' bytes (&H1F40-&H1FFF, &H3F40-&H3FFF)
