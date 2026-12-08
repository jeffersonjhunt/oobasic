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

.include "gwbasic.inc"
.include "oolib.inc"
.include "p5/p5.inc"

;@entry GXSTRT
;@entry DSBYTE
;@entry DSINFO
;@entry TXMODE
;@entry DSPUT
; 7e1's entries (p5/gfx.s, p5/gengrp.s) after the seed's, so these keep
; their places in the jump table and the blocks that call them are as they
; were (gwgen.py numbers the entries by file, then by line).
;@entry GMODE
;@entry GCOLOR
;@entry GCLS
;@entry GRPRST
;@entry GRPINI
;@entry PSETP
;@entry PRSETP
;@entry POINTP
;@entry GLINEP
;@entry GCELL
; 7e2's (p5/advgrp.s), after the rest.
;@entry CIRCP
;@entry CIRCC
;@entry PAINTP
;@entry DRWOP
; 7e3's (p5/advgrp.s, here), after 7e2's.
;@entry GPUTG
;@entry DSGRUN
; 7e4's (p5/gfx.s), after 7e3's.
;@entry GVIEW
;@entry GVWGET
; (GW4: OODOS 2.x's build keeps DSBYTE, 816/scr.s's DSB816; DSINFO; DSGXY, for 816/gfx.s's SCREEN 1 and 2 page.
; GXSTRT, TXMODE and the OO-1's routes, bank 8 and function 83, are 1.x's alone.)
.export DSBYTE, DSINFO, DSPUT, DSGXY, DSA
.exportzp GXP, GXQ, GXT

; 7e3: DSGRUN's and DSGXY's, in zero page: the floating point's scratch past
; GET and PUT's rows' (p5/gfxoem.s), which nothing uses while a statement
; draws or a PEEK runs (DSK and DSN live only inside DSGRUN, a statement's).
DSR             = DBUFF + 23           ; DSGXY: the byte in the row
DSK             = FBPTR                ; DSGRUN: the offset
DSN             = FBPTR + 2            ;   the bytes left
.assert DSN + 1 < SPN, error, "DSGRUN's zero page past FOUT's scratch"

CON_CRT         = $80                  ; an SCB vector's high byte: bit 15, the CRT (the Programmer's
                                       ;   Guide, chapter 4: bit 15 CRT, 14 TTY, 13 LPT)

.code

DSBYTE:
                JMP     DSB816         ; (GW3: 816/scr.s's, the plan's DEF SEG map)
.import DSB816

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
DSPUT:          RTS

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


.segment "BRAM"
DSA:            .res    3              ; (GW4: DSGXY's offset, 816/gfx.s's)

.segment "RODATA"
TXPAGES         = 96                   ; card pages: 8 x 12, or 4 x 20
D80:            .addr   80 * 64, 80 * 32, 80 * 16, 80 * 8, 80 * 4, 80 * 2, 80 ; 7e3: DSGXY's \ 80
D80N            = * - D80
DSRCH:          .addr   61440, 0, 38400, 0 ; 7e5: DEF SEG's reach in SCREEN 10, 11, 12 (7g: 13's 64 KB, rows 0-63)
