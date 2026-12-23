; OEMAP.ASM: single precision's +, -, * and / on the OO-AP, the OO-2's math card, when OOBASIC holds it. This project's
; own code; none of it is Microsoft's.
;
; The card is optional. APINI, at the start (START.ASM), asks OODOS for it (AP_OPEN, group $15, OODOS 2.14 and later) in
; APM_SINGLE: MBF, GW-BASIC's own steps, every result rounded to 24 bits, so its answers are the CPU's bit for bit.
; OODOS checks the card before it gives it; one that fails its check (E_IO), none (E_NODEV) or an OODOS without the
; group leaves APON 0, and the CPU does the arithmetic as it always has. One held by another program (E_BUSY) is said,
; "OO-AP in use", and the CPU does it too. OOBASIC keeps the card for its whole session; OODOS gives it back at its end,
; however that comes.
;
; With APON set, MATH1.ASM's $FADDS, $FSUBS, $FMULS and $FDIVS come here first. The card answers only what is plainly
; arithmetic: both numbers singles not 0 (VALTYP 4, exponents not 0), and a result neither 0 nor an error. Anything
; else (a zero, an underflow, an overflow, a division by 0) is the CPU's, from the same operands, which the card's
; attempt leaves as they were: so the messages, ON ERROR's traps and the infinities stay the CPU's own.
;
; The registers are the card's host contract's (ooap's contracts/host.md): its block is module 5's, $F85000, as
; AP_OPEN gives it. An operation is the CPU's BXDX into OPBUF and FLD (R0 = BXDX); the FAC into OPBUF and the command
; (R0 = R0 op OPBUF, so FSUB and FDIV are BXDX - FAC and BXDX / FAC, as $FSUBS and $FDIVS are); then FST (OPBUF = R0).
; After each command STATUS is read until BUSY clears, as OODOS's guide has a holder do (its open has checked that
; the card finishes every command). X and RAL aren't kept, as the CPU's routines don't keep them.

.include "OOBASIC.INC"
.include "os.inc"

.export APINI, APON, APADDS, APSUBS, APMULS, APDIVS
.import FADDC, FSUBC, FMULC, FDIVC, OSA, OSF, OSR, OSX, OSY

OOAP            = $F85000              ; module 5's block: the card's registers (AP_OPEN gives the address)
STATUS          = OOAP + $02           ; bit 7 BUSY: a command runs
CMD             = OOAP + $04           ; a command: writing it starts it
FMT             = OOAP + $06           ; OPBUF's format for FLD and FST
ERRCODE         = OOAP + $07           ; the last command's errors
OPBUF           = OOAP + $08           ; the operand and the result
C_FLD           = $01                  ; R0 = OPBUF (REGSEL 0, as AP_OPEN leaves it: d and s R0)
C_FST           = $02                  ; OPBUF = R0
C_FADD          = $08                  ; R0 = R0 + OPBUF, and so on
C_FSUB          = $09
C_FMUL          = $0A
C_FDIV          = $0B
F_MBF32         = 6                    ; GW-BASIC's single, in its memory order: BXDX's and the FAC's
EC_ERRS         = $7F                  ; ERRCODE's bits but INEXACT (an MBF64 load's alone, never MBF32's)

.code

; APINI: the card, if there is one to hold. A, X and Y used.
APINI:          STZ     APON
                LDA     #<AP_OPEN
                STA     OSF
                LDA     #>AP_OPEN
                STA     OSF+1
                LDA     #APM_SINGLE
                STA     OSA
                STZ     OSA+1
                STZ     OSY
                STZ     OSY+1
                JSR     OSX
                BCS     @no
                LDA     OSR            ; the registers where this code has them, or none of the card
                CMP     #<OOAP
                BNE     @back
                LDA     OSR+1
                CMP     #>OOAP
                BNE     @back
                LDA     OSR+2
                CMP     #^OOAP
                BNE     @back
                LDA     #F_MBF32
                STA     f:FMT
                LDA     #$80
                STA     APON
                RTS

@back:          LDA     #<AP_CLOSE
                STA     OSF
                LDA     #>AP_CLOSE
                STA     OSF+1
                STZ     OSA
                JMP     OSX

@no:            LDA     OSR+1          ; E_BUSY: said
                BNE     @x
                LDA     OSR
                CMP     #E_BUSY
                BNE     @x
                LDA     #<CON_EWRITE   ; (the errors stream, so > OUT.TXT doesn't take it; OODOS's own, since
                STA     OSF            ;   before GWINIT BASIC's output isn't up)
                LDA     #>CON_EWRITE
                STA     OSF+1
                LDA     #<INUSE
                STA     OSA
                LDA     #>INUSE
                STA     OSA+1
                PHK
                PLA
                STA     OSY
                JMP     OSX
@x:             RTS

; APADDS, APSUBS: $FADDS's and $FSUBS's on the card, else the CPU's. The CPU's leave BH 0 where they add the
; mantissas, or the exponents are 25 or more apart, and DOINF (MATH1.ASM) reads BH later for an infinity's sign, so
; the card's answer leaves BH zero where theirs is zero, and not zero where theirs isn't (DOINF reads only that): RAL
; bit 7 set while it is to be kept.
APADDS:         LDA     RBL
                EOR     FACM1
                JSR     APKEEP
                LDX     #C_FADD
                JSR     APOP
                BCS     @cpu
                BIT     RAL
                BMI     :+
                STZ     RBH
:               RTS
@cpu:           JMP     FADDC

APSUBS:         LDA     RBL
                EOR     FACM1
                EOR     #$80
                JSR     APKEEP
                LDX     #C_FSUB
                JSR     APOP
                BCS     @cpu
                BIT     RAL
                BMI     :+
                STZ     RBH
:               RTS
@cpu:           JMP     FSUBC

; APKEEP: RAL bit 7 set if BH is to be kept: A's bit 7 set (the signs differ, so the mantissas are subtracted) and the
; exponents less than 25 apart.
APKEEP:         AND     #$80
                STA     RAL
                LDA     RBH
                SEC
                SBC     FACEXP
                BCS     :+
                EOR     #$FF
                INC     A
:               CMP     #25
                BCC     :+
                STZ     RAL
:               RTS

APMULS:         LDX     #C_FMUL
                JSR     APOP
                BCS     @cpu
                RTS
@cpu:           JMP     FMULC

APDIVS:         LDX     #C_FDIV
                JSR     APOP
                BCS     @cpu
                RTS
@cpu:           JMP     FDIVC

; APOP: FAC = BXDX op FAC on the card, X the command. C clear: done, the FAC the answer and FACSGN its sign, as the
; CPU's routines leave it. C set: the CPU's to do, the FAC and BXDX as they were. A and Y used; X kept.
APOP:           LDA     VALTYP
                CMP     #4
                BNE     @cpu
                LDA     RBH
                BEQ     @cpu
                LDA     FACEXP
                BEQ     @cpu
                REP     #$20
                .a16
                LDA     RDL            ; R0 = BXDX
                STA     f:OPBUF
                LDA     RBL
                STA     f:OPBUF+2
                SEP     #$20
                .a8
                LDA     #C_FLD
                JSR     APCMD
                REP     #$20
                .a16
                LDA     FACLO          ; R0 op= the FAC
                STA     f:OPBUF
                LDA     FACM1
                STA     f:OPBUF+2
                SEP     #$20
                .a8
                TXA
                JSR     APCMD
                LDA     f:ERRCODE
                AND     #EC_ERRS
                BNE     @cpu
                LDA     #C_FST         ; (its ERRCODE isn't read: in APM_SINGLE R0 is already 24 bits and in MBF's
                JSR     APCMD          ;   range, so an MBF32 store can't round, overflow or underflow, host.md;
                                       ;   another mode or format would need it read)
                LDA     f:OPBUF+3      ; 0: the CPU's zero
                BEQ     @cpu
                REP     #$20
                .a16
                LDA     f:OPBUF
                STA     FACLO
                LDA     f:OPBUF+2
                STA     FACM1
                SEP     #$20
                .a8
                STA     FACSGN
                CLC
                RTS
@cpu:           SEC
                RTS

; APCMD: the command A, and STATUS read until BUSY clears. A used.
APCMD:          STA     f:CMD
@busy:          LDA     f:STATUS
                BMI     @busy
                RTS

.rodata

INUSE:          .byte   "OO-AP in use", 13, 10, 0

.data

APON:           .byte   0              ; bit 7 set: OOBASIC holds the card, and it does +, -, * and /
