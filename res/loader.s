; GW-BASIC's loader (hw/oodos.md, "The plan, phase 7": the memory layout and
; question 6). The project's own, not Microsoft's.
;
; It runs once, from the end of the resident image (segment LOADER), before
; anything else, and BASIC's workspace starts where it was. In order:
;
;   0. The console's output state cleared (PTRFIL, TTYPOS, LPTPOS: what
;      the previous program left in zero page could send the messages to
;      LST:). (No test of OODOS's version: GW-BASIC and OODOS ship together
;      before 1.0, the owner's rule of 2026-11-24.)
;   1. FARCALL's address, from function 72.
;   2. GWBASIC.OVL opened on the drive GWBASIC.COM came from (the base page's
;      $0250), in the current user, and its header record read and checked:
;      the magic, format 1, 1-8 blocks; each entry's page 1-8 and named
;      once, its first record 1 or more, its length 1-12,288 and its
;      records the length's, rounded up to a record (96 at most).
;   3. A block allocated for each of its blocks (function 55: anywhere in
;      banks 1-5; the warm boot frees them, as it frees any).
;   4. (Nothing: common memory, $F800-$FFFF, is the north bridge's hole
;      under OODOS 0.16, the same whatever block W3 maps, so no block needs
;      a copy: interface 17.)
;   5. Each block's image loaded into a buffer by function 83's DM_LOAD, its
;      far call sites patched (FARCALL's address, and each page's block),
;      and the image put at the block's $0800 ($C800 in W3) by DM_COPY.
;   6. The resident core's own far call sites patched.
;
; Nothing the file says is used unchecked (a damaged or hostile GWBASIC.OVL
; must not write outside its own image): a block's site list must lie in
; its image, past the header; each site must have its three bytes (the
; JSR's operand and the page) in the image, past the header; and each
; site's page must be 1-8 and one the file has. The resident core's list is
; the link's, checked there (.assert, below), and its sites are checked the
; same way, against the resident image.
;
; Then INIT. Any failure says why and ends by the warm boot, which frees the
; blocks. The buffers are in the workspace, past this code: nothing of the
; loader is kept.

.include "gwbasic.inc"

.export INITSA, INITEND
.import STROUT, TOPS, HOMSTK, NODSKS, BUF, LRUN, GOREADY
; The resident core's FARFIX list (step 6): in the image, after the loader,
; before BSS (which isn't in the file), and whole sites.
BLK_MAX         = BLK_END - BLK_BASE   ; a block's image: 12,288 bytes at most, 96 records

.segment "LOADER"

; --- INITSA (ITSA86.ASM 52) ------------------------------------------------------

; The end of start-up, from the loader once P2's INIT has set memory up and
; printed the heading: the 6502's stack top kept, NEW, the zero before the
; program, and READY; or, with a program named on the command line (P2's
; GWINIT put its name in BUF, a quote first: the 8086's TEMP8), LRUN, with
; TXTPTR there and CURLIN start-up's 65534 (the 8086's data segment starts
; it so; OO-1: zero page isn't), so an error loading it ends GW-BASIC.
; OO-1 (7e3's S1, room for BASIC): it is the loader's, run straight after
; GWINIT, so its bytes are the workspace's once it has jumped away. What it
; writes there is behind it: the zero before the program is the loader's
; first byte (TXTTAB - 1) and NODSKS's end link the two after it; an LRUN's
; load reaches it only after its JMP. Before it runs, GWINIT's one write to
; the workspace is a /M: top's zero for VAL, and P2's DONCMD refuses a top
; that would put it here, INITSA to INITEND (7e3's review round 1, F1).
INITSA:         TSX
                STX     TOPS
                STX     HOMSTK         ; the base, under the home block's far call
                JSR     NODSKS
                LDA     TXTTAB
                STA     PTR
                LDA     TXTTAB+1
                STA     PTR+1
                DECW    PTR
                LDA     #0
                STA     (PTR)
                LDA     BUF            ; a file named?
                BEQ     GREADY
                LDA     #<BUF
                STA     TXTPTR
                LDA     #>BUF
                STA     TXTPTR+1
                LDA     #<65534
                STA     CURLIN
                LDA     #>65534
                STA     CURLIN+1
                JMP     LRUN           ; LRUN's far call into the home block
GREADY:         JMP     GOREADY        ; the far call into the home block
INITEND:                               ; (DONCMD's guard: the start-up code's end)
