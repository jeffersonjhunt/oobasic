; Derived from Microsoft GW-BASIC (1983).
; Copyright (c) Microsoft Corporation. MIT licence, see LICENSE.
;
; ITSA86.ASM: the last step of start-up: into the main loop, or a program named on the command line. Microsoft's
; ITSA86.ASM, translated from the 8086 to the 65816.

.include "OOBASIC.INC"

.export INITSA
.import BUF, GOREADY, HOMSTK, LRUN, NODSKS, TOPS

.code

; It runs once, from the end of the image (segment LOADER), before anything else, and BASIC's workspace starts
; where it was. In order:
;
; Then INIT. Any failure says why and ends by the warm boot, which frees the
; blocks. The buffers are in the workspace, past this code: nothing of the
; loader is kept.

; --- INITSA (ITSA86.ASM 52) ------------------------------------------------------

; The end of start-up, from the loader once INIT has set memory up and printed the heading: the 6502's stack top
; kept, NEW, the zero before the program, and READY; or, with a program named on the command line (GWINIT put
; its name in BUF, a quote first: the 8086's TEMP8), LRUN, with TXTPTR there and CURLIN start-up's 65534 (the
; 8086's data segment starts it so; OO-2: zero page isn't), so an error loading it ends GW-BASIC. OO-2 (S1, room
; for BASIC): it is the loader's, run straight after GWINIT, so its bytes are the workspace's once it has jumped
; away. What it writes there is behind it: the zero before the program is the loader's first byte (TXTTAB - 1)
; and NODSKS's end link the two after it; an LRUN's load reaches it only after its JMP. Before it runs, GWINIT's
; one write to the workspace is a /M: top's zero for VAL, and DONCMD refuses a top that would put it here,
; INITSA to INITEND (F1).
INITSA:         TSX
                STX     TOPS
                STX     HOMSTK         ; the base, under the statements' call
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
                JMP     LRUN           ; LRUN's call

GREADY:         JMP     GOREADY        ; the call
