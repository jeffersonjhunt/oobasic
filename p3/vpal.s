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

.include "gwbasic.inc"

;@entry VPAL
;@entry VCOLOR
; 7f's (p3/gwsts.s SETEV1), here, P3's last file, so the entries before it
; keep their places (tools/gwgen.py numbers them by file, then by line).
;@entry SETEV1
.export VPAL, VCOLOR
.import BUF

.code

; (GW4: OODOS 2.x's palettes are 816/gfx.s's, by VID_PALSET: VPAL isn't called, and VBACK is G8BACK's)
VPAL:           RTS
VBACK:          BJSR    G8BACK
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

