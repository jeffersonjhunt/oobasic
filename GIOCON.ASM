; Derived from Microsoft GW-BASIC (1983).
; Copyright (c) Microsoft Corporation. MIT licence, see LICENSE.
;
; GIOCON.ASM: CONS: as a file. Microsoft's GIOCON.ASM, translated from the 8086 to the 65816.

.include "OOBASIC.INC"

.export CONDSP
.import DERBFM, DEVBIN, DEVBOT, INIFDB

.code

;   CONDSP   its functions, by GIO86U's G_* (TBLDSP's table)
;   CONOPN   OPEN: output only; width 255, column 0
;   CONSOT   a byte to the console as it is, by CONOUT (MS-DOS's direct
;            console I/O): no column, no width, no CR LF of BASIC's
;   CONGPS   its column, always 0; CONGWD its width, 255
;
; OO-2: CONSOT doesn't send $FD, $FE or $FF (the source leaves out $FF alone, which MS-DOS's function 6 reads as its
; request).

; CONOPN (GIOCON.ASM 81): A the device id: output only, width 255, column 0.
CONOPN:         LDX     #255           ; DX: width 255, column 0
                STX     RDL
                STZ     RDH
                LDX     #MD_SQO
                JMP     INIFDB

; CONGPS (91): A the column, 0. CONGWD (99): A the width, 255.
CONGPS:         LDA     #0
CONRET:         RTS                    ; _RET

CONGWD:         LDA     #255
                RTS

; CONSOT (108): A to the console, raw. A kept.
CONSOT:         CMP     #$FD           ; OO-2: $FD-$FF aren't sent
                BCS     CONSOX
                PHA
                JSR     CONOUT
                PLA
CONSOX:         RTS

.rodata

; CONDSP: the raw console's functions, by G_*.
CONDSP:         .addr   DERBFM         ; G_EOF
                .addr   DERBFM         ; G_LOC
                .addr   DERBFM         ; G_LOF
                .addr   CONRET         ; G_CLS
                .addr   DERBFM         ; G_SWD
                .addr   DERBFM         ; G_RND
                .addr   CONOPN         ; G_OPN
                .addr   DERBFM         ; G_SIN
                .addr   CONSOT         ; G_SOT
                .addr   CONGPS         ; G_GPS
                .addr   CONGWD         ; G_GWD
                .addr   CONRET         ; G_SCW
                .addr   CONRET         ; G_GCW
                .addr   DEVBIN         ; G_BIN
                .addr   DEVBOT         ; G_BOT
