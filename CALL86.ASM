; Derived from Microsoft GW-BASIC (1983).
; Copyright (c) Microsoft Corporation. MIT licence, see LICENSE.
;
; CALL86.ASM: CALL and CALLS. Microsoft's CALL86.ASM, translated from the 8086 to the 65816.

.include "OOBASIC.INC"

.export CALLS, CALLSL
.import CHRGTR, FCERR, FRQINT, GETSTK, LINORD, PTRGET, SAVSEG, SPUSHA, SUBFLG, SYNCHR, VMOVFM

.code

;   CALLS     CALL name[(var[, var] ...)] (the source's CALLS, its carry set)
;   CALLSL    CALLS name[(var[, var] ...)] (its CALLSL, the carry clear)
;
; The convention (the 8086's in the 6502's terms, as USR's: GWEVAL.ASM):

; CALLSL: CALLS, 4-byte entries; CALLS: CALL, 2-byte ones. The source's
; carry, pushed and popped round each PTRGET, is CLFLG's bit 7 here, set for
; CALLS (where the 8086's carry is clear).
CALLSL:         SEC
                BRA     CALLS1

CALLS:          CLC
CALLS1:         STZ     LINORD         ; OO-2: its routine may change the program (GWMAIN.ASM FNDEND)
                ROR     CLFLG          ; bit 7: CALLS (4-byte entries)
                LDA     CURLIN         ; PRODIR (inline): not direct, if protected
                AND     CURLIN+1
                INC     A
                BNE     :+
                LDA     PROFLG
                BNE     CLFC
:               LDA     #$80           ; the name a simple variable alone
                STA     SUBFLG
                JSR     PTRGET
                JSR     VMOVFM         ; its value to the FAC
                JSR     FRQINT         ; BX: the offset
; The address: SAVSEG x 16 + BX, 20 bits; below $0C000, the CPU's own, else
; Illegal function call.
                LDA     SAVSEG         ; (DEF SEG's segment 0, the workspace's bank, any
                ORA     SAVSEG+1       ;   offset; any other segment Illegal function call)
                BNE     CLFC
                LDA     RBL
                STA     CLADR
                LDA     RBH
                STA     CLADR+1
                BRA     CALLS2

CLFC:           JMP     FCERR

CALLS2:         LDA     #0             ; the stacks' room, a list or none (the source's
                JSR     GETSTK         ; GETSTK;)
                LDA     #2             ; an entry's bytes
                BIT     CLFLG
                BPL     :+
                LDA     #4
:               STA     CLE
                LDA     SSP            ; the list's top: the BASIC stack's now
                STA     CLSSP
                LDA     SSP+1
                STA     CLSSP+1
                STZ     CLN
                STZ     CLARY
                DECW    TXTPTR         ; the character after the name (CHRGT2)
                JSR     CHRGTR
                BEQ     CLGO           ; no list
                JSR     SYNCHR
                .byte   '('
; GETPAR: each parameter, PTRGET's address pushed (the BASIC stack grows down: the first pushed is the list's
; last, until CLGO turns it round). The source's rule: a simple variable PTRGET makes moves the arrays up
; (ARYTAB with them), so once an array element has been taken (SARYFL: here CLARY, an address at or past ARYTAB,
; so PTRGET is the source's without it) a new simple variable is Illegal function call.
@par:           LDA     #2             ; room for an entry (two words)
                JSR     GETSTK
                LDA     ARYTAB+1       ; ARYTAB before it
                PHA
                LDA     ARYTAB
                PHA
                JSR     PTRGET         ; PTR: its value
                LDA     PTR            ; an array element (SARYFL)?
                CMP     ARYTAB
                LDA     PTR+1
                SBC     ARYTAB+1
                BCC     :+
                INC     CLARY
:               PLX                    ; ARYTAB moved: a new simple variable
                PLA
                CPX     ARYTAB
                BNE     :+
                CMP     ARYTAB+1
                BEQ     @push          ; NONEWS
:               LDA     CLARY
                BNE     CLFC           ; after an array element: refused
@push:          BIT     CLFLG          ; SHTPRM: CALLS, the segment, 0
                BPL     :+
                LDA     #0
                JSR     SPUSHA
                JSR     SPUSHA
:               LDA     PTR+1          ; the offset
                JSR     SPUSHA
                LDA     PTR
                JSR     SPUSHA
                INC     CLN
                LDA     (TXTPTR)       ; the terminator: "," the next
                CMP     #','
                BNE     @end
                JSR     CHRGTR
                BRA     @par
@end:           JSR     SYNCHR         ; ENDPAR
                .byte   ')'
; CLGO (CALLST): the list put in CALL's order (R15):
; pushed first to last down the BASIC stack, so the last is at SSP; the
; entries swapped end for end, from the outside in, the first then at +0.
CLGO:           LDA     SSP            ; RCL: the lowest entry
                STA     RCL
                LDA     SSP+1
                STA     RCH
                SEC                    ; RDL: the highest, an entry under the top
                LDA     CLSSP
                SBC     CLE
                STA     RDL
                LDA     CLSSP+1
                SBC     #0
                STA     RDH
@sw:            LDA     RCL            ; until they meet
                CMP     RDL
                LDA     RCH
                SBC     RDH
                BCS     @call
                LDY     CLE
                DEY
@b:             LDA     (RCL),Y        ; an entry's bytes swapped
                TAX
                LDA     (RDL),Y
                STA     (RCL),Y
                TXA
                STA     (RDL),Y
                DEY
                BPL     @b
                CLC
                LDA     RCL
                ADC     CLE
                STA     RCL
                BCC     :+
                INC     RCH
:               SEC
                LDA     RDL
                SBC     CLE
                STA     RDL
                BCS     @sw
                DEC     RDH
                BRA     @sw
@call:          LDA     TXTPTR+1       ; the text pointer kept (CALLRT's TEMP)
                PHA
                LDA     TXTPTR
                PHA
                LDA     CLN            ; A the count, X/Y the list
                LDX     SSP
                LDY     SSP+1
                JSR     CLJMP          ; the routine
; CALLRT: the text pointer back, the list off the BASIC stack, and back to
; NEWSTT.
                PLA
                STA     TXTPTR
                PLA
                STA     TXTPTR+1
                LDA     CLSSP
                STA     SSP
                LDA     CLSSP+1
                STA     SSP+1
                RTS

; CLJMP: the routine at CLADR in the workspace's bank, by JSL (its RTL comes back to CLRT): A, X and Y as the
; convention says, kept; RTL to it from a pushed bank and address less one.
CLJMP:          STA     CLA
                PHK
                PER     CLRT - 1
                PHB
                LDA     CLADR          ; CLADR - 1
                BNE     :+
                DEC     CLADR+1
:               DEC     CLADR
                LDA     CLADR+1
                PHA
                LDA     CLADR
                PHA
                LDA     CLA
                RTL

CLRT:           SEP     #$30           ; (back by RTL: the widths 8 bits whatever it left)
                RTS

.data

CLFLG:          .res    1              ; bit 7: CALLS
CLE:            .res    1              ;   an entry's bytes, 2 or 4
CLADR:          .res    2              ; the routine's address
CLSSP:          .res    2              ; SSP before the list
CLN:            .res    1              ; the parameters
CLARY:          .res    1              ; nonzero: an array element taken (SARYFL)
CLA:            .res    1              ;  CLJMP's A
