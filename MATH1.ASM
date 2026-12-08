; MATH1.ASM @@HEADER@@ pieces: p1/dmath.s, p1/fin.s, p1/fout.s, p1/trans.s, p2/gwmain.s, res/biptrg.s, res/bistrs.s, res/math1.s, res/math2.s, res/mathfar.s

.include "OOBASIC.INC"

.export AEXPS, ATN, BLTU, BLTUC, CHKSTR, COMPM, CONIA, CONSIH, COS, DADD, DADDH, DCMPA, DCMPM, DCOMP, DDIV
.export DIV10, DP00, DP06, DP09, DSUB, DZERO, EXP, FADDD, FADDH, FADDS, FCOMP, FCV40, FCV50, FDIVS, FDIVT, FIN
.export FINDBL, FINE, FIXER, FMULS, FODTB, FOFMT, FOTB, FOTCI, FOTZ, FOTZC, FOTZS, FOUTH, FOUTO, FPWR, FPWRQ
.export FSUBS, GETBCD, GETYP, HIDBL, IADD, ICOMP, IDIV, IMOD, IMULT, INEG2, INPRT, ISUB, LINOUT, LINPRT, LOGP
.export LOGQ, MAKINT, MDPTEN, MOVAC, MOVFA, MOVFR, MOVRF, MUL10, OVFLS, POPR, PUFE, PUFXE, PUSHF, RNDMN2
.export RNDMON, SETDB, SGN, SIGNS, SIN, SQR, STROUT, TAN, UMULT, VABS, VADDH, VCMPM, VFAC, VINT, VMOVAF, VMOVE
.export VMOVFM, VMOVM, VMVFM, VMVMF, VNEG, VPOPF, VPSHF, VSIGN, ZERO
.import BSERR, CDS, CHRGTR, CLROV, CODE8, CRFIN, CSD, CSI, DINT, DV0ERR, FBUFF, FCERR, FIDIG, FIND, FINEX
.import FINOVC, FINS, FLT, FMULD, FOTAN, FOTCV, FOTED, FOTNV, FOUT2, FRCDBL, FRCINT, FRCSNG, INT, INTXT, LOG
.import NORMD, NORMS, OCTCNS, OUTDO, OVERR, POLY, POLYX, PUCMP, QINT, REASON, RND, ROUND, ROUNS, ROUNX, SIGD
.import SPOP, SPUSH, STROUI, TMERR

.code

;@@ p1/fout.s
; Number output, from MATH1.ASM and MATH2.ASM, in block P1 (hw/oodos.md,
; "The plan, phase 7"):
;
;   $FOTCI $FCI4          an integer's digits (MATH1)
;   $FOUTO $FOUTH         OCT$ and HEX$'s digits (MATH1)
;   $FOTZS                leading zero suppression (MATH1)
;   $FOFMT                fixed or E format (MATH1)
;   $FOTAN $FOTED         the decimal point and commas (MATH2)
;   $FOTCV DSUBI DADDI    the digits of a single or a double (MATH2)
;   $FOTNV                bracketing the number (MATH2)
;   $FOUT $FOUT2 S        free-format output (MATH2)
;   $SIGD                 trailing zeros (MATH2)
;   LINPRT LINOUT         a line number (MATH1's F4)
;
; and PRINT USING's number (7b step d), for the field p3/biprtu.s's PRINUS
; scans:
;
;   PUFOUT $PUFOT         the sign, then an integer or a float (MATH2)
;   $PUI $PUIZ            an integer, and the zeros after the point (MATH2)
;   $PUF DPCOM            a single or a double in fixed format (MATH2)
;   $PUFE                 a single or a double in E format (MATH1)
;   $FOTZ $FOTZC          zeros, and zeros with the point and commas (MATH1)
;   $PUFXE                the fix-up: zeros suppressed, the number fitted
;                         to its field, or a "%" before it (MATH1)
;
; With the tables they need: $FOTB, $FODTB, $FOSTB, $FOITB, $FINCH, HIDBL,
; $NUMB, and dmath.s's powers of ten.
;@@

; --- $FOTCI: the 5 digits of the integer in FACLO (MATH1.ASM 74) ------------

; CX holds the point and comma counts for $FOTED, FBPTR the output position.
; $FCI4 is the entry for $FOTCV's last 4 digits, with RBP at the power of
; ten and T0 the count.
FOTCI:          LDA     #5
                STA     T0
                LDA     #<FOITB
                STA     RBP
                LDA     #>FOITB
                STA     RBP+1
FCI4:
FCI10:          JSR     FOTED
                LDA     CPTR(RBP)          ; DX = the power of ten
                STA     RDL
                LDY     #1
                LDA     CPTR(RBP),Y
                STA     RDH
                INCW    RBP
                INCW    RBP
                LDX     #'0'-1
FCI20:          INX                    ; subtract it until it borrows
                SEC
                LDA     FACLO
                SBC     RDL
                STA     FACLO
                LDA     FACLO+1
                SBC     RDH
                STA     FACLO+1
                BCS     FCI20
                CLC                    ; once too many
                LDA     FACLO
                ADC     RDL
                STA     FACLO
                LDA     FACLO+1
                ADC     RDH
                STA     FACLO+1
                TXA
                STA     (FBPTR)
                INCW    FBPTR
                DEC     T0
                BNE     FCI10
                JSR     FOTED
                LDA     #0
                STA     (FBPTR)
                RTS

; --- $FOUTO, $FOUTH: OCT$ and HEX$'s digits (MATH1.ASM 96) ----------------

; The integer in FACLO as 6 octal digits (the first from one bit) or 4 hex,
; at FBUFF; FBPTR returns at the first digit kept, leading zeros dropped
; but the last.
FOUTO:          LDA     #1             ; CL: the first digit's bits
                LDX     #3             ; CH: the others'
                LDY     #6             ; SI: the digits
                BRA     FTH10

FOUTH:          LDA     #4
                LDX     #4
                LDY     #4
FTH10:          STA     RCL
                STX     RCH
                STY     T0
                STY     T1             ; for the zero suppression
                LDA     #<FBUFF
                STA     FBPTR
                LDA     #>FBUFF
                STA     FBPTR+1
                LDA     FACLO          ; DX = the integer
                STA     RDL
                LDA     FACLO+1
                STA     RDH
FTH20:          LDA     #0             ; its top CL bits
                LDX     RCL
@sh:            ASL     RDL
                ROL     RDH
                ROL     A
                DEX
                BNE     @sh
                TAX
                LDA     CS NUMB,X
                STA     (FBPTR)
                INCW    FBPTR
                LDA     RCH
                STA     RCL
                DEC     T0
                BNE     FTH20
                LDA     #0
                STA     (FBPTR)
                LDA     #<FBUFF
                STA     FBPTR
                LDA     #>FBUFF
                STA     FBPTR+1
                LDX     T1             ; can't drop all the zeros
                DEX
FTH40:          LDA     (FBPTR)
                CMP     #'0'
                BNE     FTH50
                INCW    FBPTR
                DEX
                BNE     FTH40
FTH50:          RTS

; --- $PUFE: E format (MATH1.ASM 357) -------------------------------------------------

; A single or a double (an integer comes as a single), FBPTR on the 6502's
; stack. $FOTNV brackets the digits (7 or 16) into the integer part; if the
; field wants fewer, the number is divided by ten until the rest are after
; the point, rounded there and made an integer; if the rounding made it a
; digit longer (as big as the power of ten it was under), the exponent goes
; up and it is divided once more. $FOTCV then puts the digits in with the
; point after the field's places before it (and the sign's), zeros follow if
; the field wants more digits than there are, and $PUEXP the exponent. The
; 8086 keeps the exponent, the digit counts and the zero flag on its stack;
; here they are PFEEXP, PFEDIG, PFEZER, PFECMP and PFEFMT.
PUFE:           JSR     GETYP
                LDA     #7             ; AH: a single's 7 printable digits
                BCC     PFE10
                LDA     #16            ; a double's 16
PFE10:          STA     RAH
                JSR     SIGNS
                STA     RAL            ; AL: 0 if the number is zero
                PLA                    ; POP BX
                STA     FBPTR+1
                PLA
                STA     FBPTR
                SEC                    ; CF: the number is zero ($FOTNV's
                LDA     RAL            ; CF is clear)
                BEQ     PFE20
                LDA     RAH            ; PUSH AX
                PHA
                JSR     FOTNV          ; AL: the exponent (FBPTR kept)
                STA     RAL
                PLA                    ; POP DX: AH, the digits
                STA     RAH
                CLC
PFE20:          ROR     PFEZER         ; PUSHF, PUSH AX: bit 7 the zero flag
                LDA     RAL
                STA     PFEEXP
                LDA     RAH
                STA     PFEDIG
                LDA     FMTCX          ; DX = $FMTCX
                STA     RDL
                LDA     FMTCX+1
                STA     RDH
                LDA     RDL            ; DL: the digits after the point, the
                BEQ     PFE30          ; point not counted
                DEC     RDL
PFE30:          LDA     RDH            ; DH: the digits wanted in all
                CLC
                ADC     RDL
                LDX     RDH            ; (OR DH,DH; PUSHF, before the ADD)
                STA     RDH
                CPX     #0             ; places before the point: one of them
                BEQ     PFE40          ; is the sign's, unless it trails
                LDA     FMTAL
                AND     #$04
                BNE     PFE40
                DEC     RDH
PFE40:          LDA     RDH            ; AH: the digits wanted less those there
                SEC                    ; are; negative, too many
                SBC     PFEDIG
                STA     RAH
                STA     PFECMP         ; PUSH AX
                BMI     PFE45
                JMP     PFE65

PFE45:          LDA     RAH            ; (PUSH BX, PUSH AX: FBPTR kept)
PFE50:          PHA                    ; divided by ten for each one too many
                JSR     DIV10
                PLA
                INC     A
                BNE     PFE50
                JSR     VADDH          ; rounded there
                JSR     VINT           ; and an integer
                LDA     PFECMP         ; POP AX, PUSH AX: the divisions,
                ASL     A              ; negative, times 8 (the table's 8 bytes
                ASL     A              ; an entry) and sign-extended (CBW)
                ASL     A
                LDX     #0
                ORA     #0
                BPL     :+
                DEX
:               STA     T0
                STX     T1
                JSR     GETYP          ; under 10^(16 less the divisions), or
                LDA     #<(DP00+16*8)  ; 10^(7 less) for a single
                LDX     #>(DP00+16*8)
                BCS     PFE55
                LDA     #<(DP00+7*8)
                LDX     #>(DP00+7*8)
PFE55:          CLC
                ADC     T0
                STA     PTR
                TXA
                ADC     T1
                STA     PTR+1
                PTRCODE
                JSR     PUCMP          ; less: no carry into another digit
PFE57:          BMI     PFE60
                INC     PFEEXP         ; POP CX, INC CL, PUSH CX: the exponent up
                JSR     DIV10          ; and a digit more after the point
PFE60:          LDA     PFECMP         ; AH: the divisions, negative
                STA     RAH
                BRA     PFE66

PFE65:          STZ     RAH            ; no divisions
PFE66:          LDA     RAH            ; NEG AH
                EOR     #$FF
                INC     A
                CLC                    ; plus the places before the point,
                ADC     FMTCX+1        ; plus one ($FOTED counts down first)
                INC     A
                STA     RAH
                LDA     FMTCX+1        ; less one for the sign's place, unless
                BEQ     PFE70          ; there are none or the sign trails
                LDA     FMTAL
                AND     #$04
                BNE     PFE70
                DEC     RAH
PFE70:          LDA     RAH            ; CH: the point's place
                STA     RCH
                STZ     RCL            ; no commas in E format
                LDA     FMTCX          ; PUSH $FMTCX
                STA     PFEFMT
                LDA     FMTCX+1
                STA     PFEFMT+1
                LDA     RCH
                STA     FMTCX+1
                JSR     FOTCV
                LDA     PFECMP         ; trailing zeros if more were wanted
                BEQ     PFE80          ; (JLE)
                BMI     PFE80
                JSR     FOTZC
                JSR     FOTED          ; and the point, if it is next
PFE80:          LDA     PFEFMT         ; POP AX, MOV $FMTCX,AX
                STA     FMTCX
                LDA     PFEFMT+1
                STA     FMTCX+1
                LDA     FMTCX          ; no point wanted: one at the end goes
                BNE     PFE100
                DECW    FBPTR
                LDA     (FBPTR)
                CMP     #'.'
                BEQ     PFE90
                INCW    FBPTR
PFE90:          LDA     FBPTR
                STA     DPADR
                LDA     FBPTR+1
                STA     DPADR+1
PFE100:         LDA     PFEEXP         ; POP AX; POPF
                BIT     PFEZER         ; zero: its exponent is 0
                BMI     PFE110
                CLC                    ; the exponent plus the digits, less
                ADC     PFEDIG         ; the places before the point
                SEC
                SBC     FMTCX+1
                LDX     FMTCX+1        ; plus one for the sign's place, unless
                BEQ     PFE110         ; there are none or the sign trails
                TAX
                LDA     FMTAL
                AND     #$04
                BNE     @t
                INX
@t:             TXA
PFE110:         JSR     PUEXP          ; E or D and the exponent; the end in CX
                LDA     RCL            ; MOV BX,CX
                STA     FBPTR
                LDA     RCH
                STA     FBPTR+1
                ; falls into $PUFXE

; --- $PUFXE: the fix-up (MATH1.ASM 145) ------------------------------------------------

; With FBPTR at the number's end: $FOTZS suppresses the leading zeros, puts
; in the "$" and the sign (or returns a trailing sign, put in here). Then
; from FBUFF+1 the field is fitted: while there are more places before the
; point than the field has, a leading space or "*" is dropped, or a leading
; "0" before the point if a digit follows it (the signs and "$" before it
; moved up over it); if none can go, a "%" before the number. The 8086 walks
; the buffer with BX and $CHRGT (CHRGTR) and keeps the signs on its stack;
; here TXTPTR is lent to CHRGTR, as $FOTZS lends it, and the signs go on
; the 6502's stack above a 0. Returns FBPTR at the text.
PUFXE:          LDA     FBPTR          ; PUSH BX
                PHA
                LDA     FBPTR+1
                PHA
                JSR     FOTZS          ; A: a trailing sign, or 0
                LDX     FBPTR          ; (OO-1: the text's start, for below)
                STX     T0
                LDX     FBPTR+1
                STX     T1
                PLA                    ; POP BX
                STA     FBPTR+1
                PLA
                STA     FBPTR
                LDA     RCH
                BEQ     PFX10
                STA     (FBPTR)        ; the trailing sign
                INCW    FBPTR
PFX10:          LDA     #0             ; the end
                STA     (FBPTR)
                LDA     TXTPTR+1       ; the text pointer kept
                PHA
                LDA     TXTPTR
                PHA
                LDA     #<FBUFF        ; BX: TXTPTR, from FBUFF
                STA     TXTPTR
                LDA     #>FBUFF
                STA     TXTPTR+1
                LDA     T0             ; OO-1: $FOTZS's text from FBUFF itself
                CMP     #<FBUFF        ; (a sign before a leading "0", E format's
                BNE     PFX20          ; "-.3"): the fitting from there, so the
                LDA     T1             ; "0" can go and the sign stays (the IBM
                CMP     #>FBUFF        ; manual's p. 271; the source starts past
                BNE     PFX20          ; it and loses the sign)
                DECW    TXTPTR
PFX20:          INCW    TXTPTR
PFX30:          SEC                    ; the point's address, less here, less
                LDA     DPADR          ; the places before the point: 0 when
                SBC     TXTPTR         ; the number fits
                STA     T0
                LDA     DPADR+1
                SBC     TXTPTR+1
                STA     T1
                SEC
                LDA     T0
                SBC     FMTCX+1
                STA     T0
                LDA     T1
                SBC     #0
                ORA     T0
                BEQ     PFX90
                LDA     (TXTPTR)       ; a leading space or "*" goes
                CMP     #' '
                BEQ     PFX20
                CMP     #'*'
                BEQ     PFX20
                DECW    TXTPTR         ; CHRGTR goes on first
                LDA     TXTPTR+1       ; PUSH BX: the "%"'s place, if need be
                PHA
                LDA     TXTPTR
                PHA
                LDA     #0             ; the end of the signs (the 8086's AH 1)
PFX40:          PHA
                JSR     CHRGTR         ; (the first time, the same character)
                CMP     #'-'           ; a sign or "$": kept
                BEQ     PFX40
                CMP     #'+'
                BEQ     PFX40
                CMP     #'$'
                BEQ     PFX40
                CMP     #'0'           ; a "0" can go if a digit follows
                BNE     PFX70          ; the point after it
                INCW    TXTPTR
                JSR     CHRGTR
                BCC     PFX70          ; not a digit: no hope
                DECW    TXTPTR         ; at the point
                BRA     PFX60

PFX50:          TAX                    ; the signs moved up over the "0"
                DECW    TXTPTR
                TXA
                STA     (TXTPTR)
PFX60:          PLA
                BNE     PFX50
                PLA                    ; ADD SP,2: the "%"'s place dropped
                PLA
                BRA     PFX30          ; does it fit now?

PFX70:          PLA                    ; the signs dropped
                BNE     PFX70
                PLA                    ; POP BX: the "%" before the number
                STA     TXTPTR
                PLA
                STA     TXTPTR+1
                LDA     #'%'
                STA     (TXTPTR)
PFX90:          LDA     TXTPTR         ; BX: the text's start, in FBPTR
                STA     FBPTR
                LDA     TXTPTR+1
                STA     FBPTR+1
                PLA                    ; the text pointer back
                STA     TXTPTR
                PLA
                STA     TXTPTR+1
                RTS

; --- $FOTZS: leading zero suppression (MATH1.ASM 257) --------------------------

; Over the digits $FOTCI left in FBUFF: leading zeros become spaces (or *),
; and the sign moves up to the first digit. The 8086 scans with CHRGTR and
; BX; this lends CHRGTR the buffer through TXTPTR and puts it back.
FOTZS:          LDA     TXTPTR
                PHA
                LDA     TXTPTR+1
                PHA
                LDA     #<(FBUFF+1)
                STA     TXTPTR
                LDA     #>(FBUFF+1)
                STA     TXTPTR+1
                LDA     (TXTPTR)       ; the sign
                STA     RCH
                LDA     #' '
                STA     RCL
                LDA     FMTAL          ; fill with "*"?
                AND     #$20
                BEQ     FZ10
                LDA     #'*'
                STA     RCL
                LDA     RCH
                CMP     #' '
                BNE     FZ10
                LDA     FMTAL
                AND     #$04
                BNE     FZ10
                LDA     RCL
                STA     RCH
FZ10:           LDA     RCL
                STA     (TXTPTR)
                JSR     CHRGTR
                BEQ     FZ50           ; the end of the number
                LDX     #9             ; one of $FINCH's characters?
FZ20:           CMP     CS FINCH,X
                BEQ     FZ30
                DEX
                BPL     FZ20
                BRA     FZ60

FZ30:           TXA
                ASL     A
                TAX
                JMP     (.loword(FZ45),X)

FZ50:           DECW    TXTPTR         ; a leading "0" after all
                LDA     #'0'
                STA     (TXTPTR)
FZ60:           LDA     FMTAL          ; a floating "$"?
                AND     #$10
                BEQ     FZ70
                DECW    TXTPTR
                LDA     #'$'
                STA     (TXTPTR)
FZ70:           LDA     FMTAL          ; a trailing sign?
                AND     #$04
                BNE     FZ90
                DECW    TXTPTR
                LDA     RCH
                STA     (TXTPTR)
                STZ     RCH
FZ90:           LDA     TXTPTR
                STA     FBPTR
                LDA     TXTPTR+1
                STA     FBPTR+1
                PLA
                STA     TXTPTR+1
                PLA
                STA     TXTPTR
                LDA     RCH
                RTS

; --- $FOTZ, $FOTZC: zeros (MATH1.ASM 324) ----------------------------------------

; $FOTZ: A zeros at FBPTR (none for 0); A returns 0. $FOTZC: A zeros (one
; at least), $FOTED's point and commas between them, its counts in CX.
FOTZ:           TAX
                BRA     FTZ15

FTZ10:          LDA     #'0'
                STA     (FBPTR)
                INCW    FBPTR
                DEX
FTZ15:          BNE     FTZ10
                TXA
                RTS

FOTZC:          TAX
                BRA     FTZC20

FTZC10:         JSR     FOTED          ; (keeps X)
FTZC20:         LDA     #'0'
                STA     (FBPTR)
                INCW    FBPTR
                DEX
                BNE     FTZC10
                RTS

;@@ p1/trans.s
; The functions, in block P1 (hw/oodos.md, "The plan, phase 7"), from
; MATH1.ASM and MATH2.ASM:
;
;   $SQR                    square root, a bit at a time (MATH1)
;   $FPWR XTON              x^y, and x^n by squaring (MATH1)
;   $EXP                    e^x by Hart 1302 (MATH1)
;   $LOG                    by Hart 2524 (MATH2)
;   $SIN $COS $TAN RR       by Hart 3341, reduced in double precision (MATH1)
;   $ATAN                   by Hart 4940 (MATH1)
;   $POLY $POLYX            Horner's rule, and x*P(x^2) (MATH2)
;   $RND                    the linear congruential generator (MATH2)
;
; The resident core's FUNDSP reaches them through its stubs (res/mathfar.s),
; ^ through FPWRQ. The 8086 keeps x and partial results on its stack; here
; numbers go on the BASIC stack (PUSHF, POPR) and flags and return addresses
; on the 6502's, in the 8086's order. $POLY's x and coefficient pointer are
; in zero page (PX, PCP, PCN): it is never re-entered.
;@@

; --- $SIN, $COS, $TAN (MATH1.ASM 951) ----------------------------------------------

; The angle divided by 2*PI in double precision (RR), its fraction times 4:
; the integer part is the quadrant, the fraction the angle in it, from the
; other end in quadrants 1 and 3, negated in 2 and 3. Then single precision:
; Hart 3341, or 2*PI times a tiny angle. SIN(-x) = -SIN(x); a tiny x is its
; own sine. COS(x) = SIN(x + PI/2).
COS:            LDA     FACM1          ; COS(-x) = COS(x)
                AND     #$7F
                STA     FACM1
                JSR     RR
                JSR     ONEARG
                LDA     #$7F           ; .25: a quarter turn
                STA     ARGEXP
                JSR     FADDD
                JSR     RR1
                BRA     SIN30

SIN:            LDA     FACEXP
                CMP     #$77
                BCS     SIN10
                RTS

SIN10:          LDA     FACM1
                BPL     SIN20
                AND     #$7F
                STA     FACM1
                PUSHRET NEG
SIN20:          JSR     RR
SIN30:          LDA     FACEXP         ; times 4
                BEQ     SIN31
                CLC
                ADC     #2
                STA     FACEXP
SIN31:          JSR     RR3            ; the ARG = INT(FAC): the quadrant
                LDA     ARGEXP
                CMP     #$82           ; 2 or 3: negate at the end
                PHP
                AND     #1             ; 1, or 3: from the other end
                BNE     SIN40
                LDA     ARGM1
                AND     #$40
SIN40:          PHP
                JSR     RR2            ; the fraction
                PLP
                BEQ     SIN50
                LDA     #<DP00         ; 1 - it
                STA     PTR
                LDA     #>DP00
                STA     PTR+1
                PTRCODE
                JSR     MOVAC
                JSR     FSUBD
SIN50:          LDA     FACEXP         ; divided by 4
                SEC
                SBC     #2
                STA     FACEXP
                BCS     SIN51
                JSR     DZERO          ; underflow
SIN51:          JSR     CSD
                LDA     FACEXP
                CMP     #$74           ; tiny: times 2*PI
                BCS     SIN60
                LDBX    $DB, $0F, $49, $83
                JSR     FMULS
                BRA     SIN65

SIN60:          LDA     #<SINCN
                LDX     #>SINCN
                JSR     POLYX
SIN65:          PLP
                BNE     SIN70
                LDA     FACM1
                EOR     #$80
                STA     FACM1
SIN70:          RTS

; RR: the single in the FAC to double, divided by 2*PI, and its fraction.
; RR1: the fraction of the FAC. RR2: the FAC less the ARG (its INT),
; negated: X - INT(X). RR3: the ARG = INT(FAC), the FAC kept.
RR:             LDA     #<IN2PI
                STA     PTR
                LDA     #>IN2PI
                STA     PTR+1
                PTRCODE
                JSR     MOVAC
                JSR     CDS
                JSR     FMULD
RR1:            JSR     RR3
RR2:            JSR     FSUBD
                JMP     NEG

RR3:            JSR     VPSHF
                JSR     DINT
                JSR     VMOVAF
                JMP     VPOPF

ONEARG:         LDA     #<DP00
                STA     PTR
                LDA     #>DP00
                STA     PTR+1
                PTRCODE
                JMP     MOVAC

; TAN = SIN/COS.
TAN:            JSR     PUSHF          ; x
                JSR     SIN
                JSR     POPR           ; x
                JSR     PUSHF          ; SIN(x)
                JSR     MOVFR
                JSR     COS
                JSR     POPR           ; SIN(x)
                JMP     FDIVS

; --- $ATAN (MATH1.ASM 1093) --------------------------------------------------------

; ATN(-x) = -ATN(x); past 1, PI/2 - ATN(1/x); past TAN(PI/12),
; PI/6 + ATN((x*SQR(3)-1)/(x+SQR(3))); then Hart 4940. The corrections are
; return addresses, pushed as the 8086 pushes them.
ATN:            LDA     FACM1
                BPL     ATN10
                AND     #$7F
                STA     FACM1
                PUSHRET NEG
ATN10:          LDA     FACEXP
                CMP     #$81
                BCC     ATN20
                PUSHRET ATN100
                LDBX    $00, $00, $00, $81 ; 1/x
                JSR     FDIVS
ATN20:          LDBX    $A2, $30, $09, $7F ; TAN(PI/12)
                JSR     FCOMP
                BMI     ATN30
                PUSHRET ATN200
                JSR     PUSHF          ; x
                LDBX    $D7, $B3, $5D, $81 ; SQR(3)
                JSR     FADDS          ; x+SQR(3)
                JSR     POPR           ; x
                JSR     PUSHF          ; x+SQR(3)
                JSR     MOVFR
                LDA     #<ATNC1
                LDX     #>ATNC1
                JSR     POLY           ; x*SQR(3)-1
                JSR     POPR           ; x+SQR(3)
                JSR     PUSHF          ; x*SQR(3)-1
                JSR     MOVFR
                JSR     POPR
                JSR     FDIVS
ATN30:          LDA     #<ATNC2
                LDX     #>ATNC2
                JMP     POLYX

ATN100:         LDBX    $DB, $0F, $49, $81 ; PI/2 - it
                JMP     FSUBS

ATN200:         LDBX    $92, $0A, $06, $80 ; PI/6 + it
                JMP     FADDS

;@@ p1/fin.s
; Number input, in block P1 (hw/oodos.md, "The plan, phase 7"): the text at
; TXTPTR to the FAC, for VAL, INPUT and READ, and for digits typed where
; they weren't tokenised. From MATH1.ASM and MATH2.ASM:
;
;   $FIN $FINDB           the number, its own type or double (MATH1)
;   $FIDIG                a digit more (MATH2)
;   $FINEX                the exponent (MATH2)
;   $FINE                 times 10^(exponent - digits past the point) (MATH1)
;   $FIND $FINS           "#" and "!" (MATH2)
;   $CHKEL                "E" of ELSE or EQV, not an exponent (MATH1)
;   $CONI2                -32768 back to an integer (MATH1)
;
; and GWMAIN.ASM's $FLGOC (FINOVC), which $FIN returns through: OVCSTR says
; whether an overflow was printed, for INPUT, and the overflow mode goes back
; to normal. The 8086 keeps DI, CX, SI and DX through these; here they are
; FINDI, FINCX, FINSI and FINDX in zero page (gwbasic.inc).
;@@

; --- $FINE: the exponent applied (MATH1.ASM 1165) --------------------------------

; DX = the exponent, negated if SI says so, less the digits past the point;
; then MDPTEN. If the subtraction overflows (an exponent near -32768 with
; digits past the point) the 8086 jumps into MDPTEN's underflow with the
; stack wrong; the port takes it as underflow, as meant: -32768.
FINE:           LDA     FINDX
                STA     RDL
                LDA     FINDX+1
                STA     RDH
                LDA     FINSI
                BEQ     FIN05
                SEC                    ; NEG DX
                LDA     #0
                SBC     RDL
                STA     RDL
                LDA     #0
                SBC     RDH
                STA     RDH
FIN05:          SEC                    ; less DI
                LDA     RDL
                SBC     FINDI
                STA     RDL
                LDA     RDH
                SBC     FINDI+1
                STA     RDH
                BVC     @1
                STZ     RDL
                LDA     #$80
                STA     RDH
@1:             LDA     RDL
                ORA     RDH
                BNE     :+
                RTS                    ; complete as it is
:               JMP     MDPTEN

;@@ p1/dmath.s
; MATH1.ASM and MATH2.ASM's double precision, in block P1 (hw/oodos.md, "The
; plan, phase 7"):
;
;   MDPTEN MDP10 $MUL10 $DIV10   times a power of ten, 10 or .1
;   $MOVAC $MOVFC $MOVFA $XCGAF  constants to the ARG or the FAC; ARG to FAC
;   $FMULD $SETDB                double multiply (MATH2)
;   DDIV                         double divide
;   $FADDD $FSUBD $SHRA          double add and subtract
;   $NORMD $ROUND $ROUNX         normalise, round and pack (MATH2)
;   $DADDH $VADDH                add .5
;   $DCMPM $DCMPA                double compare
;   $DINT $FTDNT DINTA ADD1D     INT of a double (MATH2)
;
; The resident core reaches them through its far call stubs (res/mathfar.s:
; DADD DSUB DMULT DDIV DCOMP, VINT's and VCMPM's). Where the 8086 points BX
; at a double in memory, this names one in zero page by X.
;@@

; --- MDPTEN: the FAC times 10^DX, DX signed ----------------------------------------

; In double precision, then back to the FAC's own type (a single, or an
; integer made single). MATH1.ASM 1181.
MDPTEN:         JSR     GETYP
                PHP
                BCS     FIN20
                JSR     FRCDBL
FIN20:          LDA     RDH
                BMI     FIN30
                LDA     FACEXP         ; positive: zero stays zero
                BEQ     FIN80
                LDA     RDH            ; and 10^39 up is Overflow
                BNE     @ovf
                LDA     RDL
                CMP     #39
                BCC     FIN40
@ovf:           PLP
                BCS     FIN25
                JSR     CSD
FIN25:          LDA     #1             ; the 8086's BX is the text pointer here:
                STA     RBH            ; not zero, so a signed infinity
                JMP     OVFLS

FIN30:          LDA     RDH            ; negative: one division, if >= -38
                CMP     #$FF
                BNE     @two
                LDA     RDL
                CMP     #<-38
                BCS     FIN40
@two:           CLC                    ; two, if >= -76
                LDA     RDL
                ADC     #38
                STA     RDL
                LDA     RDH
                ADC     #0
                STA     RDH
                CMP     #$FF
                BNE     FIN80
                LDA     RDL
                CMP     #<-38
                BCC     FIN80
                JSR     MDP10
                LDA     #<-38
                STA     RDL
                LDA     #>-38
                STA     RDH
FIN40:          JSR     MDP10
FIN45:          PLP
                BCS     FIN50
                JSR     CSD
FIN50:          RTS

FIN80:          JSR     ZERO           ; underflow
                BRA     FIN45

; MDP10: multiply by 10^DX, or divide by 10^-DX. MATH1.ASM 1234.
MDP10:          LDA     RDH
                PHP
                BPL     POSEXP
                SEC
                LDA     #0
                SBC     RDL
                STA     RDL
POSEXP:         STZ     PTR+1          ; PTR = $DP00 + DX * 8
                LDA     RDL
                ASL     A
                ROL     PTR+1
                ASL     A
                ROL     PTR+1
                ASL     A
                ROL     PTR+1
                CLC
                ADC     #<DP00
                STA     PTR
                LDA     PTR+1
                ADC     #>DP00
                STA     PTR+1
                PTRCODE
                JSR     MOVAC
                PLP
                BMI     DBLDIV
                JMP     FMULD

DBLDIV:         JMP     DDIVFA

;@@ res/math1.s
; MATH1.ASM, translated: the resident part (hw/oodos.md, "The plan, phase
; 7": single and integer arithmetic). In the 8086's order:
;
;   $OVFLS $DIV0S DOINF TRAPER  Overflow and Division by zero
;   UTILS                       zero, sign, type, compare, move, negate, .5
;   F4                          the interpreter's entries: integer
;                               arithmetic, compare and conversion
;   $AEXPS $SEXPS               the exponents of a product
;   $FADDS $FSUBS               single add and subtract
;   SDIV $FDIVS                 single divide
;
; The rest is block P1's (p1/): number output, $FIN, double precision, the
; powers of ten and the functions; the far call stubs to it are
; res/mathfar.s. Left out: the PRINT USING routines (7b's) and the variable
; search inner loop (LOPFND, BIPTRG's).
;
; Where the 8086 points BX or DI at a number, this passes a zero page
; address in X, or a memory address in PTR (gwbasic.inc).
;@@

; --- $OVFLS, $DIV0S ------------------------------------------------------------

; Put the right infinity in the FAC; trap the error if ON ERROR is set, or
; print the message (once, if $FLGOV says so) and carry on.
OVFLS:          JSR     DOINF
                LDA     ONELIN
                ORA     ONELIN+1
                BEQ     :+
                JMP     OVERR
:               LDA     #<OVMSG
                LDX     #>OVMSG
                BRA     DV010

DIV0S:          JSR     DOINF
                LDA     ONELIN
                ORA     ONELIN+1
                BEQ     :+
                JMP     DV0ERR
:               LDA     #<DIV0M
                LDX     #>DIV0M
DV010:          STA     PTR
                STX     PTR+1
                LDA     FLGOV
                CMP     #1
                BCC     DV015          ; 0: print
                BNE     DV020          ; 2: don't
                LDA     #2             ; 1: print, and not again
                STA     FLGOV
DV015:          LDA     PTRFIL+1       ; $STPRN, $CATTY: to the console, whatever
                PHA                    ; the output (LPRINT's LPT1)
                LDA     PTRFIL
                PHA
                STZ     PTRFIL
                STZ     PTRFIL+1
                JSR     STROUTC        ; (OVMSG or DIV0M)
                LDA     #13
                JSR     OUTDO
                LDA     #10
                JSR     OUTDO
                PLA
                STA     PTRFIL
                PLA
                STA     PTRFIL+1
DV020:          RTS

; DOINF: +infinity for zero to a negative power (BH zero), else the FAC's
; sign's.
DOINF:          LDY     #0
                LDA     RBH
                BEQ     INF10
                BIT     FACSGN
                BPL     INF10
                LDY     #INFMD - INFPD
INF10:          JSR     GETYP
                BCS     INF20
                LDX     #0             ; single: the second half
INF15:          TABY    LDA, INFPD+4
                STA     FACLO,X
                INY
                INX
                CPX     #4
                BNE     INF15
                RTS

INF20:          LDX     #0             ; double
INF25:          TABY    LDA, INFPD
                STA     DFACL,X
                INY
                INX
                CPX     #8
                BNE     INF25
                RTS

; --- $FOFMT: fixed or E format (MATH1.ASM 1335) ----------------------------------

; If the number is as exact in fixed format as in scientific, use fixed.
; FBPTR is the output position.
FOFMT:          LDA     FBPTR
                PHA
                LDA     FBPTR+1
                PHA
                JSR     GETYP
                LDA     #8             ; single: 7 digits
                BCC     FFM10
                LDA     #17            ; double: 16
FFM10:          STA     RCH
                STA     RCL
                PHA
                JSR     FOTNV          ; the digits into the integer part
                STA     RAL            ; and the exponent that needs
                BEQ     FFM11
                BPL     FFM15
FFM11:          PLA
                STA     RCL
                STA     RCH
                JSR     GETYP
                BCC     FFM16
                LDA     RAL
                CLC
                ADC     #16
                BPL     FFM18
                BRA     FFM17

FFM15:          PLA
                STA     RCL
                STA     RCH
                BRA     FFM20

FFM16:          LDA     RAL
                CLC
                ADC     #7
                BPL     FFM18
FFM17:          LDA     RAL
                PHA
                JSR     SIGD           ; CL up by the zeros on the right
                PLA
                STA     RAL
                CLC
                ADC     RCL
                BEQ     FFM20          ; JLE: E format if too small
                BVS     @v
                BMI     FFM20
                BRA     @ok
@v:             BPL     FFM20
@ok:            LDA     RCH
                CLC
                ADC     RAL
                STA     RCH
                BRA     FFM19

FFM18:          LDA     RAL
                CLC
                ADC     RCH
                STA     RAL
                INC     RCH
                LDA     RCH
                CMP     RAL
                BCS     @f
                LDA     #3             ; "E" format
                STA     RCH
                BRA     FFM30
@f:             LDA     RAL
                STA     RCH
FFM19:          INC     RCH            ; CH = the digits + 2
                LDA     #2             ; fixed
                STA     RAL
                BRA     FFM30

FFM20:          LDA     RAL
                CLC
                ADC     RCH
                STA     RAL
                LDA     #3             ; "E" format
                STA     RCH
FFM30:          LDA     RAL            ; AL is 2 too big
                SEC
                SBC     #2
                STA     RAL
                PLA
                STA     FBPTR+1
                PLA
                STA     FBPTR
                LDA     RAL
                PHA                    ; the exponent, and its flags
                STZ     RCL            ; no commas
                JSR     FOTAN          ; the point and leading zeros
                PHP
                LDA     #'0'
                STA     (FBPTR)
                PLP
                BNE     FFM40
                INCW    FBPTR
FFM40:          JSR     FOTCV          ; the digits
FFM50:          DECW    FBPTR          ; drop trailing zeros
                LDA     (FBPTR)
                CMP     #'0'
                BEQ     FFM50
                CMP     #'.'           ; and the point, if it's last
                BEQ     FFM60
                INCW    FBPTR
FFM60:          PLA
                BEQ     FFM100         ; no exponent
PUEXP:          STA     RAL            ; $PUEXP (PRINT USING's $PUFE's too)
                JSR     GETYP
                LDA     #'E'
                BCC     FFM70
                LDA     #'D'
FFM70:          STA     (FBPTR)
                INCW    FBPTR
                LDA     #'+'
                STA     (FBPTR)
                LDA     RAL
                BPL     FFM80
                LDA     #'-'
                STA     (FBPTR)
                LDA     #0
                SEC
                SBC     RAL
FFM80:          LDX     #'0'-1         ; two digits
FFM90:          INX
                SEC
                SBC     #10
                BCS     FFM90
                ADC     #'0'+10
                PHA
                INCW    FBPTR
                TXA
                STA     (FBPTR)
                INCW    FBPTR
                PLA
                STA     (FBPTR)
                INCW    FBPTR
FFM100:         LDA     #0
                STA     (FBPTR)
                LDA     FBPTR          ; XCHG BX,CX: the end in CX ($PUFE's)
                STA     RCL
                LDA     FBPTR+1
                STA     RCH
                LDA     #<(FBUFF+1)
                STA     FBPTR
                LDA     #>(FBUFF+1)
                STA     FBPTR+1
                RTS

; --- UTILS -------------------------------------------------------------------------

; STROUT: print the string at PTR, to its zero; after a CR, CRFIN.
STOULP:         JSR     OUTDO
                CMP     #13
                BNE     STROUT
                JSR     CRFIN
STROUT:         LDA     (PTR)
                INCW    PTR
                ORA     #0
                BNE     STOULP
                RTS

; PTRC8: the 8 bytes at PTR, in code (bank A), to CODE8, and PTR there (gwbasic.inc's PTRCODE); every
; register and flag kept.
PTRC8:          PHP
                PHA
                PHY
                LDY     #7
@c:             LDA     CPTR(PTR),Y
                STA     CODE8,Y
                DEY
                BPL     @c
                LDA     #<CODE8
                STA     PTR
                LDA     #>CODE8
                STA     PTR+1
                PLY
                PLA
                PLP
                RTS

DZERO:          LDX     #7             ; zero a double
@z:             STZ     DFACL,X
                DEX
                BPL     @z
                RTS

ZERO:           STZ     FACLO          ; zero the FAC
                STZ     FACLO+1
                STZ     FACM1
                STZ     FACEXP
                RTS

; $SIGNS: A = 0, 1 or $FF, with Z and N, for the FAC zero, positive or
; negative.
SIGNS:          JSR     GETYP
                BNE     SIS01
                JMP     TMERR

SIS01:          BPL     SIS05
                LDA     FACLO          ; an integer
                ORA     FACLO+1
                BEQ     SIS10
                LDA     FACLO+1
                BRA     SIGNAL

SIS05:          LDA     FACEXP
                BEQ     SIS10
                LDA     FACM1
SIGNAL:         ASL     A              ; the sign bit decides
                LDA     #1
                BCC     SIS10
                LDA     #$FF
SIS10:          RTS

; $GETYP: A = VALTYP-3, so Z for a string and N for an integer; C set for a
; double. (The 8086's carry is the other way round, and its parity flag picks
; out a single: here that is none of Z, N and C.)
GETYP:          LDA     VALTYP
                CMP     #VT_DBL
                DEC     A
                DEC     A
                DEC     A
                RTS

; --- $DADDH, $VADDH: add .5 (MATH1.ASM 1526) -------------------------------------

VADDH:          JSR     GETYP
                BCS     DADDH
                JMP     FADDH

DADDH:          LDA     #<DHALF
                STA     PTR
                LDA     #>DHALF
                STA     PTR+1
                PTRCODE
                JSR     MOVAC
                JMP     FADDD

; $FADDH: add .5. ($VADDH and $DADDH are P1's.)
FADDH:          STZ     RDL            ; BXDX = .5
                STZ     RDH
                STZ     RBL
                LDA     #$80
                STA     RBH
                JMP     FADDS

; --- $DIV10, $MUL10, $MOVAC, $MOVFC (MATH1.ASM 1541-1660) ----------------------

; $DIV10, $MUL10: the FAC times .1 or 10, in its own precision.
DIV10:          JSR     GETYP
                LDA     #<DPM01
                STA     PTR
                LDA     #>DPM01
                STA     PTR+1
                PTRCODE
                BCC     ML10
                BRA     ML05

MUL10:          JSR     GETYP
                LDA     #<DP01
                STA     PTR
                LDA     #>DP01
                STA     PTR+1
                PTRCODE
                BCC     ML10
ML05:           JSR     MOVAC
                JMP     FMULD

ML10:                                  ; $MLSP: the constant, rounded to single
                LDA     FACLO
                PHA
                LDA     FACLO+1
                PHA
                LDA     FACM1
                PHA
                LDA     FACEXP
                PHA
                LDA     #VT_DBL
                STA     VALTYP
                JSR     MOVFC
                JSR     CSD
                PLA
                STA     RBH
                PLA
                STA     RBL
                PLA
                STA     RDH
                PLA
                STA     RDL
                JMP     FMULS

; $SHRA (MATH1.ASM 1583): the ARG, 7 bytes over its overflow byte, right by A
; bits. A whole byte at a time keeps only the overflow byte's ST bit ($20);
; a bit at a time, a bit that passes bit 4 of the overflow byte sets ST.
SHRA:           STA     T0
SHRA10:         LDA     T0
                CMP     #8
                BCC     SHRA30
                SBC     #8
                STA     T0
                LDA     ARGX           ; a byte right
                AND     #$20
                STA     T1
                LDX     #0
@mv:            LDA     ARGLO,X
                STA     ARGX,X
                INX
                CPX     #7
                BNE     @mv
                STZ     ARGM1
                LDA     ARGX
                ORA     T1
                STA     ARGX
                BRA     SHRA10

SHRA30:         LDA     T0
                BEQ     SHRA40
                LSR     ARGM1          ; a bit right
                LDX     #5
@ror:           ROR     ARGLO,X
                DEX
                BPL     @ror
                ROR     ARGX
                LDA     ARGX
                AND     #$10
                BEQ     :+
                LDA     ARGX           ; through ST: SHST
                ORA     #$20
                STA     ARGX
:               DEC     T0
                BRA     SHRA30

SHRA40:         RTS

XCGAF:          LDX     #7
@x:             LDA     DFACL,X
                LDY     ARGLO,X
                STA     ARGLO,X
                STY     DFACL,X
                DEX
                BPL     @x
                RTS

; $MOVAC, $MOVFC: a double constant at PTR to the ARG, or to the FAC.
MOVAC:          LDX     #0
                LDY     #0
@m:             LDA     (PTR),Y
                STA     ARGLO,X
                INX
                INY
                CPY     #8
                BNE     @m
                RTS

MOVFC:          LDX     #0
                LDY     #0
@m:             LDA     (PTR),Y
                STA     DFACL,X
                INX
                INY
                CPY     #8
                BNE     @m
                RTS

; VMOVAF: the FAC to the ARG (a double).
VMOVAF:         LDX     #7
@m:             LDA     DFACL,X
                STA     ARGLO,X
                DEX
                BPL     @m
                RTS

; $MOVFA: the ARG to the FAC (MATH1.ASM 1691). $XCGAF: the FAC and the ARG
; exchanged, all 8 bytes (MATH1.ASM 1619).
MOVFA:          LDX     #7
@m:             LDA     ARGLO,X
                STA     DFACL,X
                DEX
                BPL     @m
                RTS

; $MOVFR, $MOVRF: BXDX to the FAC, and back.
MOVFR:          LDX     #3
@m:             LDA     RDL,X
                STA     FACLO,X
                DEX
                BPL     @m
                RTS

MOVRF:          LDX     #3
@m:             LDA     FACLO,X
                STA     RDL,X
                DEX
                BPL     @m
                RTS

; ZCMPCK: a zero exponent on either side decides the compare. C set if it
; did, with the result in A.
ZCMPCK:         LDA     RBH
                BNE     NZCOMP
                JSR     SIS05          ; the comperand is zero: the FAC's sign
                SEC
                RTS

NZCOMP:         LDA     FACEXP
                BNE     ZCMPRT
                LDA     RBL            ; the FAC is zero: the other's sign, reversed
                EOR     #$FF
                JSR     SIGNAL
                SEC
                RTS

ZCMPRT:         CLC
                RTS

; --- $DCMPM, $DCMPA: double compare (MATH1.ASM 1860) ----------------------------

; The FAC against the double at X (the 8086: BX at its sign byte), or the
; ARG. As $FCOMP: A = 1 if the FAC is greater, 0 if equal, $FF (and C set)
; if less; Z and N follow A. The signs the same, the 8 bytes compare from
; the exponent down, the other way round if negative.
DCMPA:          LDX     #ARGLO
DCMPM:          STX     T0
                LDA     7,X            ; ZCMPBX: BH its exponent, BL its sign
                STA     RBH
                LDA     6,X
                STA     RBL
                JSR     ZCMPCK
                BCC     :+
                JMP     ZEREXP
:               LDA     FACM1
                EOR     RBL
                BPL     DC10
                JMP     CPM05          ; the signs differ

DC10:           LDA     #7
                STA     T1
@c:             CLC
                ADC     T0
                TAX
                LDA     0,X            ; its byte
                LDX     T1
                CMP     DFACL,X        ; less the FAC's
                BNE     @ne
                DEC     T1
                LDA     T1
                BPL     @c
                LDA     #0             ; equal
                CLC
                RTS
@ne:            LDA     #0             ; C: it is the larger in magnitude
                ROR     A
                EOR     FACM1          ; and the smaller, if negative
                BMI     @lt
                JMP     CPM06
@lt:            JMP     CPM10

; $FCOMP: the FAC against BXDX. A = 1 if the FAC is greater, 0 if equal, $FF
; (and C set) if less; Z and N follow A.
FCOMP:          JSR     ZCMPCK
                BCS     ZEREXP
                LDA     RBL
                EOR     FACM1
                BMI     CPM05          ; the signs differ
                LDA     RBL
                BMI     UFC10
                LDA     FACEXP         ; both positive
                CMP     RBH
                BNE     TSTFLG
                LDA     FACM1
                CMP     RBL
                BNE     TSTFLG
                LDA     FACLO+1
                CMP     RDH
                BNE     TSTFLG
                LDA     FACLO
                CMP     RDL
                BRA     TSTFLG

UFC10:          LDA     RBH            ; both negative: the larger magnitude is less
                CMP     FACEXP
                BNE     TSTFLG
                LDA     RBL
                CMP     FACM1
                BNE     TSTFLG
                LDA     RDH
                CMP     FACLO+1
                BNE     TSTFLG
                LDA     RDL
                CMP     FACLO
TSTFLG:         BCC     CPM10
                BNE     CPM06
                LDA     #0
                CLC
                RTS

CPM05:          LDA     FACM1
                BMI     CPM10
CPM06:          LDA     #1
                CLC
                RTS

CPM10:          LDA     #$FF
                SEC
                RTS

ZEREXP:         CMP     #$FF           ; C for "less", then Z and N from A
                ORA     #0
                RTS

; $COMPM: the FAC against the single at PTR.
COMPM:          LDY     #3
                LDX     #3
@l:             LDA     (PTR),Y
                STA     RDL,X
                DEY
                DEX
                BPL     @l
                JMP     FCOMP

; --- $CONI2: -32768 back to an integer (MATH1.ASM 1882) --------------------------

CONI2:          STZ     RDL            ; the single -32768
                STZ     RDH
                LDA     #$80
                STA     RBL
                LDA     #$90
                STA     RBH
                JSR     FCOMP
                BNE     CON10
                LDA     #VT_INT
                STA     VALTYP
                STZ     FACLO
                LDA     #$80
                STA     FACLO+1
CON10:          RTS

FCV40:          LDA     RCL            ; save CX
                PHA
                LDA     RCH
                PHA
                LDA     FACLO          ; and the FAC
                PHA
                LDA     FACLO+1
                PHA
                LDA     FACM1
                PHA
                LDA     FACEXP
                PHA
                JSR     INT
                PLA                    ; and get it back in BXDX
                STA     RBH
                PLA
                STA     RBL
                PLA
                STA     RDH
                PLA
                STA     RDL
                JSR     FCOMP          ; already an integer?
                BEQ     FCV45
                LDA     RDL            ; no: put it back and add .5
                STA     FACLO
                LDA     RDH
                STA     FACLO+1
                LDA     RBL
                STA     FACM1
                LDA     RBH
                STA     FACEXP
                JSR     FADDH
FCV45:          JSR     QINT           ; BL:DX = the integer
                PLA                    ; CX back
                STA     RCH
                PLA
                STA     RCL
                LDA     RDL
                STA     FACLO
                LDA     RDH
                STA     FACLO+1
                LDA     RBL
                STA     FACM1
                LDA     RBH
                STA     FACEXP
FCV50:          LDA     #3             ; 3 digits
                STA     T0
                LDA     #<FOSTB
                STA     RBP
                LDA     #>FOSTB
                STA     RBP+1
FCV60:          JSR     FOTED
                LDX     #'0'-1
FCV70:          INX                    ; $RSUBM until it borrows
                LDY     #0
                SEC
                LDA     FACLO
                SBC     CPTR(RBP),Y
                STA     FACLO
                INY
                LDA     FACLO+1
                SBC     CPTR(RBP),Y
                STA     FACLO+1
                INY
                LDA     FACM1
                SBC     CPTR(RBP),Y
                STA     FACM1
                BCS     FCV70
                LDY     #0             ; one too many: add it back
                CLC
                LDA     FACLO
                ADC     CPTR(RBP),Y
                STA     FACLO
                INY
                LDA     FACLO+1
                ADC     CPTR(RBP),Y
                STA     FACLO+1
                INY
                LDA     FACM1
                ADC     CPTR(RBP),Y
                STA     FACM1
                CLC                    ; the next power of ten
                LDA     RBP
                ADC     #3
                STA     RBP
                BCC     :+
                INC     RBP+1
:               TXA
                STA     (FBPTR)
                INCW    FBPTR
                DEC     T0
                BNE     FCV60
                CLC                    ; past 10000: $FCI4 does 1000 down
                LDA     RBP
                ADC     #2
                STA     RBP
                BCC     :+
                INC     RBP+1
:               LDA     #4
                STA     T0
                JMP     FCI4

; $VABS, $VNEG, $NEG, $INEG.
VABS:           JSR     GETYP
                BMI     IABS
                LDA     FACM1
                BMI     NEG
                RTS

IABS:           LDA     FACLO+1
                BMI     VN15
                RTS

VNEG:           JSR     GETYP
                BMI     INEG
NEG:            LDA     FACM1
                EOR     #$80
                STA     FACM1
                RTS

INEG:
VN15:           LDA     FACLO+1        ; -32768 becomes the single 32768
                CMP     #$80
                BNE     VN20
                LDA     FACLO
                BNE     VN20
                JSR     CSI
                JMP     NEG

VN20:           SEC
                LDA     #0
                SBC     FACLO
                STA     FACLO
                LDA     #0
                SBC     FACLO+1
                STA     FACLO+1
                RTS

; $SETDB (MATH1): the FAC to DBUFF+1, then zero the 16 product bytes and the
; overflow bytes. Kept beside its one caller.
SETDB:          LDX     #7
@move:          LDA     DFACL,X
                STA     DBUFF+1,X
                DEX
                BPL     @move
                LDX     #15
@zero:          STZ     FACX,X
                DEX
                BPL     @zero
                STZ     DBUFF
                STZ     ARGX
                RTS

; $VMOVM, $VMVMF, $VMVFM, $VCMPM: by type, between zero page numbers (X the
; source, Y the destination), and the FAC. Only $SIGD uses them here.
VMOVM:          STX     T0
                STY     T1
VMOVM1:         JSR     VLEN
                STA     T2
@m:             LDX     T0
                LDA     0,X
                LDX     T1
                STA     0,X
                INC     T0
                INC     T1
                DEC     T2
                BNE     @m
                RTS

VMVMF:          STX     T1             ; the FAC to X
                JSR     VFAC
                STX     T0
                BRA     VMOVM1

VMVFM:          STX     T0             ; X to the FAC
                JSR     VFAC
                STX     T1
                BRA     VMOVM1

VCMPM:          JSR     GETYP          ; the FAC against X
                BCC     @s
                JSR     DCMPM          ; a double: P1's
                RTS
@s:             STX     T0
                LDX     #0
@l:             STX     T1
                LDX     T0
                LDA     0,X
                INC     T0
                LDX     T1
                STA     RDL,X
                INX
                CPX     #4
                BNE     @l
                JMP     FCOMP

VLEN:           LDA     #4             ; a number's length: 4 or 8
                LDX     VALTYP
                CPX     #VT_DBL
                BNE     :+
                LDA     #8
:               RTS

; $VPSHF, $VPOPF: the FAC to and from the BASIC stack, by type.
VPSHF:          JSR     VLEN
                PHA
                JSR     VFAC
                PLA
                JMP     SPUSH

; PUSHF: the FAC onto the BASIC stack; POPR: from it into BXDX.
PUSHF:          LDX     #FACLO
                LDA     #4
                JMP     SPUSH

POPR:           LDX     #RDL
                LDA     #4
                JMP     SPOP

VPOPF:          JSR     VLEN
                PHA
                JSR     VFAC
                PLA
                JMP     SPOP

; $VINT: INT() by type.
VINT:           JSR     GETYP
                BMI     VIN00
                BCC     VIN10
                JSR     DINT           ; a double: P1's
                RTS

VIN10:          JMP     INT

VIN00:          RTS

; --- F4: the interpreter's entries ------------------------------------------------

; The 8086 swaps BX and CX before each: the interpreter's left operand comes
; in CX:DX and the text pointer in BX. Here the operand is already in BXDX
; and the text pointer is TXTPTR, so these are the routines themselves.
; (The double ones, DADD DSUB DMULT DDIV DCOMP, are far call stubs:
; res/mathfar.s.)

; CONSIH: the integer in BX to a single in the FAC.
CONSIH:         LDA     RBL
                STA     FACLO
                LDA     RBH
                STA     FACLO+1
                JMP     CSI

; --- $FIN, $FINDB (MATH1.ASM 2059) ------------------------------------------------

; TXTPTR at the number's first character; it returns past the number. The
; FAC starts as an integer (or, from $FINDB, a double) and goes to single
; and double as the digits need, or as "!", "#", "%", "E" or "D" say.
FIN:            LDA     #0
                BRA     FN20

FINDBL:         LDA     #VT_DBL
                STA     VALTYP
                LDA     #1
FN20:           STA     FINNEG         ; for now: 1 if forced double
                LDA     #1             ; overflow printed once
                STA     FLGOV
                PUSHRET FINOVC         ; and back through FINOVC
                STZ     FINDI          ; digits past the point
                STZ     FINDI+1
                LDA     #$FF           ; no point yet
                STA     FINCX
                STA     FINCX+1
                STZ     FINSI
                JSR     ZERO
                LDA     FINNEG
                BNE     FN30
                LDA     #VT_INT
                STA     VALTYP
FN30:           LDA     (TXTPTR)
                CMP     #'&'
                BNE     FN40
                JMP     OCTCNS         ; &H or &O

FN40:           STZ     FINNEG
                CMP     #'-'
                BNE     @1
                DEC     FINNEG         ; negative: negated once formed
                BRA     FN50
@1:             CMP     #'+'
                BEQ     FN50
                DECW    TXTPTR
FN50:           JSR     CHRGTR
                BCC     FN60
FN55:           JSR     FIDIG
                BRA     FN50

FN60:           STZ     FINDX          ; the exponent is zero
                STZ     FINDX+1
                STZ     FINSI
                LDX     #7             ; one of . e E % # ! D d?
FN70:           CMP     CS FINCH,X
                BEQ     FN80
                DEX
                BPL     FN70
                BRA     FN96           ; no: the end of the number

FN80:           TXA
                ASL     A
                TAX
                JMP     (.loword(FN95),X)

FN92:           SEC                    ; "D": double
FN94:           JSR     FINEX
FN96:           JSR     FINE
                BRA     FINF

FN100:          INCW    FINCX          ; "."
                LDA     FINCX
                ORA     FINCX+1
                BNE     FN96           ; a second one ends it
                JSR     GETYP
                BPL     FN50
                JSR     CSI            ; an integer becomes single
                BRA     FN50

FN200:          JSR     CHKEL          ; "E": ELSE or EQV?
                BEQ     FN96
                CLC                    ; no: single
                BRA     FN94

FN400:          INCW    TXTPTR         ; "%": eaten
                BRA     FN96

FN500:          JSR     FIND           ; "#"
                BRA     FINF

FN600:          JSR     FINS           ; "!"
FINF:           LDA     FINNEG
                BEQ     FN990
                JSR     VNEG
                LDA     VALTYP
                CMP     #VT_SNG
                BNE     FN990
                JSR     CONI2
FN990:          RTS

; --- $SQR (MATH1.ASM 2177) ---------------------------------------------------------

; FC error for a negative number (even a negative zero). The exponent is
; halved (the mantissa too, if it is odd); then 25 bits of root from the
; mantissa's 32 (DX:BX, shifted into BP:DI two bits a step), the partial
; root (twice the root) in AX:SI; the 25th bit rounds the 24th up.
SQR:            LDA     FACM1
                BPL     :+
                JMP     FCERR
:               LDA     FACEXP
                BNE     :+
                RTS                    ; SQR(0) = 0
:               LDA     FACLO+1        ; DX = the mantissa's top 16 bits
                STA     RDL
                LDA     FACM1
                ORA     #$80
                STA     RDH
                STZ     RBL            ; BX = its low byte, then 0
                LDA     FACLO
                STA     RBH
                LDA     FACEXP
                LSR     A
                BCC     EVENEX
                LSR     RDH            ; odd: half the mantissa
                ROR     RDL
                ROR     RBH
                ROR     RBL
                SEC
EVENEX:         ADC     #$40           ; half the bias back
                STA     FACEXP
                LDX     #5             ; BP DI SI AX = 0
@z:             STZ     RSI,X
                DEX
                BPL     @z
                STZ     RAL
                STZ     RAH
                LDA     #25
                STA     RCL
RTLP:           LDX     #2             ; the input two bits left
@sh:            ASL     RBL
                ROL     RBH
                ROL     RDL
                ROL     RDH
                ROL     RDI
                ROL     RDI+1
                ROL     RBP
                ROL     RBP+1
                DEX
                BNE     @sh
                SEC                    ; the test bit into the partial root
                ROL     RSI
                ROL     RSI+1
                ROL     RAL
                ROL     RAH
                SEC                    ; does it fit?
                LDA     RDI
                SBC     RSI
                STA     T0
                LDA     RDI+1
                SBC     RSI+1
                STA     T1
                LDA     RBP
                SBC     RAL
                STA     T2
                LDA     RBP+1
                SBC     RAH
                BCC     @no
                STA     RBP+1
                LDA     T2
                STA     RBP
                LDA     T1
                STA     RDI+1
                LDA     T0
                STA     RDI
                INC     RSI            ; ROOTBT: the bit is 1 (SI's low bit
                BRA     @next          ; is 1 here: no carry)
@no:            DEC     RSI            ; it isn't: 0 (no borrow, likewise)
@next:          DEC     RCL
                BNE     RTLP
FPWRND:         LDX     #2             ; to a 24-bit result
@r:             LSR     RAH
                ROR     RAL
                ROR     RSI+1
                ROR     RSI
                DEX
                BNE     @r
                LDA     RSI            ; rounded up by the bit shifted out
                ADC     #0
                STA     FACLO
                LDA     RSI+1
                ADC     #0
                STA     FACLO+1
                LDA     RAL
                ADC     #0
                AND     #$7F
                STA     FACM1
                RTS

; --- $FPWR: FAC = BXDX ^ FAC (MATH1.ASM 2238) --------------------------------------

; In once-only overflow mode, and back to normal at the end ($CLROV). y = 0
; gives 1 (EXP(0)); 0 to a negative power, Division by zero; 0 to a positive
; one, 0. A negative x needs an integer y. A negative y is x^|y| inverted;
; an integer |y| < 32768 is XTON's, the rest EXP(y*LOG(x)).
FPWR:           PUSHRET CLROV
                LDA     #1
                STA     FLGOV
                JSR     SIGNS          ; y = 0?
                BNE     FP10
                JMP     EXP

FP10:           BPL     FP20
                LDA     RBH
                BNE     FP25
                JMP     DIV0S          ; 0 to a negative power (BH 0: +infinity)

FP20:           LDA     RBH
                BNE     FP25
                JMP     ZERO

FP25:           LDA     RBL            ; x negative?
                BPL     FP30
                LDA     FACEXP         ; then y must be an integer
                CMP     #$99
                BCC     FP27
FPFC:           JMP     FCERR

FP27:           PUSHB                  ; x
                JSR     PUSHF          ; y
                JSR     INT
                JSR     POPR           ; y
                JSR     FCOMP
                PHP
                JSR     MOVFR          ; y back to the FAC
                JSR     POPR           ; x
                PLP
                BNE     FPFC
FP30:           LDA     FACM1          ; y negative?
                BPL     FP30A
                AND     #$7F           ; x^|y|, then inverted
                STA     FACM1
                LDA     RBL            ; x's sign
                PHA
                JSR     PUSHF          ; |y|
                JSR     FP30A
                LDA     FACEXP
                BNE     INVERT
                POPF                   ; underflowed: |y|
                JSR     QINT           ; DL: its low byte
                PLA                    ; negative if x is and y is odd
                STA     T0
                LDA     RDL
                LSR     A
                LDA     #0
                ROR     A
                AND     T0
                STA     FACSGN
                LDA     #$FF           ; BH not zero: the sign is FACSGN's
                STA     RBH
                JMP     OVFLS

INVERT:         PLA                    ; drop x's sign and |y|
                LDX     #RDL
                LDA     #4
                JSR     SPOP
                LDBX    $00, $00, $00, $81
                JMP     FDIVS          ; 1/x^|y|

FP30A:          PUSHB                  ; x
                LDA     RBL            ; its sign
                PHA
                JSR     PUSHF          ; y
                JSR     INT
                JSR     POPR           ; y
                JSR     FCOMP          ; an integer?
                BNE     FP34
                PUSHB                  ; y
                LDBX    $00, $00, $00, $90 ; under 32768?
                JSR     FCOMP
                PHP
                JSR     POPR           ; y
                PLP
                BPL     FP34
                PLA
                JSR     POPR           ; x
                JMP     XTON

FP34:           PLA                    ; x negative?
                CLC
                BPL     FP40
                PUSHB                  ; y
                JSR     QINT           ; even or odd
                LDA     RDL            ; (the 8086's $NORMS here only
                PHA                    ; rebuilds the FAC, which x replaces)
                JSR     POPR           ; y
                PLA
                LSR     A              ; C: odd
FP40:           PHP
                POPF                   ; x
                LDA     FACM1
                AND     #$7F
                STA     FACM1
                PLP
                BCC     FP60
                PUSHRET NEG            ; negated at the end if y is odd
FP60:           PUSHB                  ; y
                JSR     LOG
                JSR     POPR
                JSR     FMULS          ; y*LOG(x)
                JMP     EXP

; XTON (MATH1.ASM 2373): FAC = BXDX ^ FAC, FAC an integer 0 < n < 32768.
; Knuth's algorithm: y = 1, z = x; for each bit of n from the bottom, y = y*z
; if it is 1, then z = z*z. z is on the BASIC stack, n in FINDI.
XTON:           PUSHB                  ; z
                JSR     QINT
                LDA     RDL
                STA     FINDI
                LDA     RDH
                STA     FINDI+1
                STZ     FACLO          ; y = 1.0
                STZ     FACLO+1
                STZ     FACM1
                LDA     #$81
                STA     FACEXP
XTON10:         LSR     FINDI+1
                ROR     FINDI
                BCC     XTON20
                JSR     POPR           ; z
                PUSHB
                JSR     FMULS          ; y = y*z
XTON20:         LDA     FINDI
                ORA     FINDI+1
                BEQ     XTON30
                JSR     POPR           ; z
                JSR     PUSHF          ; y
                JSR     MOVFR
                JSR     FMULS          ; z*z
                JSR     POPR           ; y
                JSR     PUSHF          ; the new z
                JSR     MOVFR
                BRA     XTON10

XTON30:         JMP     POPR           ; z off the stack

;@@ res/mathfar.s
; The resident core's way into P1's math (hw/oodos.md, "The plan, phase 7":
; far calls). A dispatch table entry, or a routine pushed as a return
; address, must be resident, so each banked routine they name has a stub here
; that far calls it. From MATH1.ASM's F4, the interpreter's entries:
;
;   DADD DSUB DMULT DDIV DCOMP   DBLDSP's double operators
;   FPWRQ FPWRT                  the formula evaluator's ^
;   RNDMON RNDMN2                RND without an argument, and RANDOMIZE's
;                                seed (GWMAIN.ASM's RANDOMIZE is 7b's)
;
; and the project's own F_ stubs for FUNDSP (SQR to ATN) and for EVAL's
; digits typed (FIN). RNDX, the generator's state, is GWDATA.ASM's; RUN
; starting it again from RNDCOP is 7b's (BIMISC.ASM's RUN).
;@@

; DSUB (MATH1.ASM 2408): FAC = FAC - ARG: both signs flipped, then $FSUBD.
DSUB:           LDA     FACM1
                EOR     #$80
                STA     FACM1
                LDA     ARGM1
                EOR     #$80
                STA     ARGM1
                JSR     FSUBD
                RTS

; --- $FADDS, $FSUBS: FAC = BXDX + FAC, or BXDX - FAC ---------------------------

; The larger number goes in AX:SI (AH the exponent), the smaller in BX:DX,
; which shifts right until the points line up, its bits falling into AH;
; bit 5 of AH is sticky. Then the mantissas are added or subtracted.
FEXIT1:         JSR     MOVFR          ; BXDX is the answer
EXIT2:          RTS

FSUBS:          LDA     FACEXP
                BEQ     FEXIT1
                LDA     FACM1
                EOR     #$80
                STA     FACM1
FADDS:          LDA     RBH
                BEQ     EXIT2          ; adding zero
                LDA     FACEXP
                BEQ     FEXIT1
                LDA     FACM1          ; AX:SI = the FAC
                STA     RAL
                STA     FACSGN
                LDA     FACEXP
                STA     RAH
                LDA     FACLO
                STA     RSI
                LDA     FACLO+1
                STA     RSI+1
                LDA     RAH            ; CL = the difference of the exponents
                SEC
                SBC     RBH
                STA     RCL
                BCS     FA20
                EOR     #$FF           ; BXDX is larger: swap
                INC     A
                STA     RCL
                LDA     RBH
                STA     FACEXP
                LDA     RBL
                STA     FACSGN
                LDX     #1             ; XCHG DX,SI
@swap:          LDA     RDL,X
                LDY     RSI,X
                STA     RSI,X
                STY     RDL,X
                DEX
                BPL     @swap
                LDA     RBL            ; XCHG BX,AX
                LDY     RAL
                STA     RAL
                STY     RBL
                LDA     RBH
                LDY     RAH
                STA     RAH
                STY     RBH
FA20:           LDA     RAL            ; the signs: add or subtract?
                EOR     RBL
                STA     FSUBF
                LDA     RAL            ; the understood 1s
                ORA     #$80
                STA     RAL
                LDA     RBL
                ORA     #$80
                STA     RBL
                STZ     RAH            ; the overflow byte
                STZ     RBH
FA22:           LDA     RCL
                BEQ     FA40           ; lined up
                CMP     #25
                BCC     FA23
                LDA     RSI            ; too far apart: the larger is the answer
                STA     FACLO
                LDA     RSI+1
                STA     FACLO+1
                LDA     RAL
                AND     #$7F
                BIT     FACSGN
                BPL     :+
                ORA     #$80
:               STA     FACM1
                RTS

FA23:           CMP     #8             ; whole bytes first
                BCC     FA27
                LDX     RAH            ; a byte falling out of AH is sticky
                LDA     RDL
                STA     RAH
                CPX     #0
                BEQ     FA24
                ORA     #$20
                STA     RAH
FA24:           LDA     RDH
                STA     RDL
                LDA     RBL
                STA     RDH
                STZ     RBL
                LDA     RCL
                SEC
                SBC     #8
                STA     RCL
                LDA     RAH
                BIT     #$1F           ; and so are bits below ST
                BEQ     FA22
                ORA     #$20
                STA     RAH
                BRA     FA22

FA25:           LDA     RAH            ; shifted through ST: put it back
                ORA     #$20
                STA     RAH
                DEC     RCL
                BNE     FA30
                BRA     FA40

FA27:
FA30:           LSR     RBL
                ROR     RDH
                ROR     RDL
                ROR     RAH
                LDA     RAH
                AND     #$10
                BNE     FA25
                DEC     RCL
                BNE     FA30
FA40:           BIT     FSUBF
                BPL     FA50
                SEC                    ; subtract: AX:SI - BX:DX
                LDA     #0
                SBC     RAH
                STA     RAH
                LDA     RSI
                SBC     RDL
                STA     RDL
                LDA     RSI+1
                SBC     RDH
                STA     RDH
                LDA     RAL
                SBC     RBL
                STA     RBL
                BCS     FA90
                LDA     FACSGN         ; the FAC wasn't larger: negate
                EOR     #$FF
                STA     FACSGN
                SEC
                LDA     #0
                SBC     RAH
                STA     RAH
                LDA     #0
                SBC     RDL
                STA     RDL
                LDA     #0
                SBC     RDH
                STA     RDH
                LDA     #0
                SBC     RBL
                STA     RBL
                BRA     FA90

FA50:           CLC                    ; add
                LDA     RDL
                ADC     RSI
                STA     RDL
                LDA     RDH
                ADC     RSI+1
                STA     RDH
                LDA     RBL
                ADC     RAL
                STA     RBL
                BCC     FA70
FA60:           INC     FACEXP         ; a carry out: one bit right
                BEQ     FA80
                ROR     RBL
                ROR     RDH
                ROR     RDL
                ROR     RAH
FA70:           JMP     ROUNS

FA80:           JMP     OVFLS

FA90:           JMP     NORMS

; --- SDIV, $FDIVS: FAC = BXDX / FAC ------------------------------------------------

; A 32-bit quotient of the mantissas, a bit at a time (the 8086: two 16-bit
; DIVs), a sticky bit for the remainder, and round to even. The remainder is
; CL:CH:SI, with SI+1 its 25th bit; the divisor is FACLO, FACLO+1 and DI.
FDIVS:          JSR     SIGNS
                BNE     FDS00
                LDA     RBL            ; the sign of the infinity
                STA     FACSGN
                JMP     DIV0S

FDS00:          LDA     RBH
                BNE     SDIV
FDS05:          JMP     ZERO

SDIV:           LDA     RBL            ; the sign
                EOR     FACM1
                STA     FACSGN
                STA     T6
                LDA     RBH            ; the exponent, unbiased, through V
                EOR     #$80
                STA     T7
                LDA     FACEXP
                EOR     #$80
                STA     T5
                LDA     T7
                SEC
                SBC     T5
                BVC     @1
                BPL     FDS05          ; OVCHKJ
                JMP     OVFLS
@1:             EOR     #$80
                STA     T7
                LDA     RDL            ; the remainder starts as the dividend
                STA     RCL
                LDA     RDH
                STA     RCH
                LDA     RBL
                ORA     #$80
                STA     RSI
                STZ     RSI+1
                LDA     FACM1
                ORA     #$80
                STA     RDI
                LDX     #32
@bit:           SEC
                LDA     RCL
                SBC     FACLO
                STA     T0
                LDA     RCH
                SBC     FACLO+1
                STA     T1
                LDA     RSI
                SBC     RDI
                STA     T2
                LDA     RSI+1
                SBC     #0
                BCC     @q
                LDA     T0
                STA     RCL
                LDA     T1
                STA     RCH
                LDA     T2
                STA     RSI
                STZ     RSI+1
@q:             ROL     RDL            ; the quotient bit
                ROL     RDH
                ROL     RBL
                ROL     RBH
                DEX
                BEQ     @done
                ASL     RCL
                ROL     RCH
                ROL     RSI
                ROL     RSI+1
                BRA     @bit
@done:          LDA     RCL            ; sticky
                ORA     RCH
                ORA     RSI
                BEQ     NORMCHK
                LDA     RDL
                ORA     #1
                STA     RDL
NORMCHK:        LDA     RBH
                BMI     INCEXP
                ASL     RDL            ; normalise
                ROL     RDH
                ROL     RBL
                ROL     RBH
                LDA     T7
                BNE     SROUND
                JMP     ZERO

INCEXP:         INC     T7
                BEQ     SDIVOVFL
SROUND:         LDA     RDL            ; $SRND: the extended bits
                CMP     #$80
                BCC     SAVE
                BNE     ROUNDUP
                LDA     RDH
                LSR     A
                BCC     SAVE
ROUNDUP:        INC     RDH
                BNE     SAVE
                INC     RBL
                BNE     SAVE
                INC     RBH
                BNE     SAVE
                INC     T7
                BNE     SAVE
SDIVOVFL:       JMP     OVFLS

SAVE:           LDA     RBH
                AND     #$7F
                BIT     T6
                BPL     :+
                ORA     #$80
:               STA     FACM1
                LDA     T7
                STA     FACEXP
                LDA     RBL
                STA     FACLO+1
                LDA     RDH
                STA     FACLO
                RTS

;@@ res/math2.s
; MATH2.ASM, translated: the resident part (hw/oodos.md, "The plan, phase
; 7": single and integer arithmetic with their conversions). In the 8086's
; order:
;
;   $FS $CSD $FD $CDS $CSI $FI $CINC   forcing a value's type (FINFC)
;   $FLT                               integer to single
;   $FMULS                             single multiply
;   $INT $QINT                         INT, and the integer part
;   $NORMS                             single normalisation
;   $ROUNS $ROUNM PAKSP                single rounding and packing
;
; The rest is block P1's (p1/): $FIDIG $FINEX and the input forcing, $FMULD,
; number output ($FOTAN $FOTED $FOTCV $FOTNV $FOUT $SIGD), $DINT, $LOG,
; $NORMD, $POLY, $RND and $ROUND. Left out: the PRINT USING code ($PUF,
; $PUFOT, $PUI), 7b's.
;
; The 8086 multiplies with MUL and divides with DIV; the 6502 shifts and
; adds. Each routine gives the 8086's result bit for bit: where the 8086
; keeps only part of a product, so does this, and the reference model
; (mbf.py) checks it.
;@@

; --- $FMULS: FAC = BXDX * FAC, single -----------------------------------------

; The 8086 forms the product in 16-bit partial products and drops the low 16
; bits of the lowest: that is floor(A * B / 2^16), which a 24-step
; shift-and-add gives exactly (its low 16 bits are never used). The 3 bits
; below the mantissa round it; nothing below them is kept.
FMULS:          JSR     SIGNS
                BEQ     FMS00
                LDA     RBH
                BNE     FMS05
FMS00:          JMP     ZERO

FMS05:          JSR     AEXPS
                STZ     T0             ; T2:T1:T0 the product's high half
                STZ     T1
                STZ     T2
                LDX     #24
@bit:           LDA     RDL
                LSR     A
                BCC     @shift
                CLC
                LDA     T0
                ADC     FACLO
                STA     T0
                LDA     T1
                ADC     FACLO+1
                STA     T1
                LDA     T2
                ADC     FACM1
                STA     T2
@shift:         ROR     T2
                ROR     T1
                ROR     T0
                ROR     RBL
                ROR     RDH
                ROR     RDL
                DEX
                BNE     @bit
                LDA     T2             ; BX:CX = T2 T1 T0 RBL
                BMI     @inc
                ASL     RBL            ; FMS35: left justify
                ROL     T0
                ROL     T1
                ROL     T2
                BRA     FMS37
@inc:           INC     FACEXP
                BNE     FMS37
                STA     RBH            ; BH: the product's top byte, not 0,
                JMP     OVFLS          ; so DOINF signs the infinity

FMS37:          LDA     RBL            ; the overflow byte
                STA     RAH
                LDA     T0
                STA     RDL
                LDA     T1
                STA     RDH
                LDA     T2
                STA     RBL
                STA     RBH            ; BH kept, for an overflow in ROUNS
                JMP     ROUNS

; ISUB: BX = DX - BX, overflowing into single precision. Only -32768 can't
; be negated, so that one is done in single precision and forced back.
ISUB:           LDA     RBH
                CMP     #$80
                BNE     IS10
                LDA     RBL
                BNE     IS10
                JSR     FLT            ; DX as a single
                STZ     RDL            ; BXDX = -32768.0
                STZ     RDH
                LDA     #$80
                STA     RBL
                LDA     #$90
                STA     RBH
                JSR     FSUBS
                JSR     NEG
                JMP     FRCINT

IS10:           SEC                    ; NEG BX
                LDA     #0
                SBC     RBL
                STA     RBL
                LDA     #0
                SBC     RBH
                STA     RBH
; IADD: BX = DX + BX; if it overflows, the sum of the two as singles.
IADD:           CLC
                LDA     RDL
                ADC     RBL
                STA     T0
                LDA     RDH
                ADC     RBH
                BVS     IAD10
                STA     RBH
                LDA     T0
                STA     RBL
                JMP     MAKINT

IAD10:          PUSHRET FADDS
; Float both and go on to the single routine pushed, as IAD10 and IM10 do.
; (Not JMP (PTR2): that reads zero page by an absolute address, rule 2.)
FLOAT2:         LDA     RBL            ; the right one
                PHA
                LDA     RBH
                PHA
                JSR     FLT            ; the left one, DX
                PLA
                STA     RDH
                PLA
                STA     RDL
                LDA     FACLO          ; push it
                PHA
                LDA     FACLO+1
                PHA
                LDA     FACM1
                PHA
                LDA     FACEXP
                PHA
                JSR     FLT            ; the right one
                PLA                    ; and the left one in BXDX
                STA     RBH
                PLA
                STA     RBL
                PLA
                STA     RDH
                PLA
                STA     RDL
                RTS

; IMULT: BX = BX * DX, or the single product if it doesn't fit.
IMULT:          JSR     IMUL16
                BCS     IM10
                LDA     T0
                STA     RBL
                LDA     T1
                STA     RBH
                JMP     MAKINT

IM10:           PUSHRET FMULS
                BRA     FLOAT2

; IDIV: BX = DX \ BX. -32768 \ -1 is the single 32768.
IDIV:           LDA     RBL
                ORA     RBH
                BNE     IDIV10
IDIV0:          LDA     RDH            ; the sign of the infinity
                STA     FACSGN
                INC     RBH            ; and a non-zero BH for DOINF
                LDA     #VT_SNG
                STA     VALTYP
                JMP     DIV0S

IDIV10:         JSR     MINCHK
                BNE     IDIV15
                JSR     ONECHK
                BEQ     IDIV15
                BPL     IDIV11
                JSR     FLT            ; -32768 \ -1
                JMP     NEG

IDIV11:         LDA     RDL            ; -32768 \ 1
                STA     RBL
                LDA     RDH
                STA     RBH
                JMP     MAKINT

IDIV15:         JSR     IDIV16
                LDA     T0
                STA     RBL
                LDA     T1
                STA     RBH
                JMP     MAKINT

; IMOD: FACLO = DX MOD BX, with the dividend's sign. OO-1: BX 0 is Division
; by zero first, so 0 MOD 0 is too (the IBM manual's A-8, error 11; the
; source's equal operands, tested first, made it 0).
IMOD:           LDA     RBL
                ORA     RBH
                BEQ     IDIV0
                LDA     RBL
                CMP     RDL
                BNE     IMD10
                LDA     RBH
                CMP     RDH
                BNE     IMD10
IMD05:          STZ     RBL
                STZ     RBH
                BRA     IMD40

IMD10:          JSR     MINCHK         ; -32768 MOD 1 or -1
                BNE     IMD15
                JSR     ONECHK
                BNE     IMD05
IMD15:          JSR     IDIV16
                LDA     T2
                STA     RBL
                LDA     T3
                STA     RBH
IMD40:          LDA     RBL
                STA     FACLO
                LDA     RBH
                STA     FACLO+1
                RTS

; Z if DX is -32768.
MINCHK:         LDA     RDH
                CMP     #$80
                BNE     :+
                LDA     RDL
:               RTS

; A = 1 if BX is 1, $FF if it is -1, else 0; N and Z by A.
ONECHK:         LDA     RBH
                BNE     @m
                LDA     RBL
                CMP     #1
                BEQ     @one
@no:            LDA     #0
                RTS
@one:           LDA     #1
                RTS
@m:             CMP     #$FF
                BNE     @no
                LDA     RBL
                CMP     #$FF
                BNE     @no
                LDA     #$FF
                RTS

; IMUL16 (the 8086's IMUL): T3..T0 = DX * BX, signed; C set if the product
; doesn't fit in 16 bits. Keeps DX and BX.
IMUL16:         LDA     RDH
                EOR     RBH
                PHA                    ; the product's sign
                LDX     #RDL
                JSR     ABS16
                STA     T4
                STY     T5
                LDX     #RBL
                JSR     ABS16
                STA     T6
                STY     T7
                STZ     T2
                STZ     T3
                LDX     #16
@bit:           LSR     T7
                ROR     T6
                BCC     @shift
                CLC
                LDA     T2
                ADC     T4
                STA     T2
                LDA     T3
                ADC     T5
                STA     T3
@shift:         ROR     T3
                ROR     T2
                ROR     T1
                ROR     T0
                DEX
                BNE     @bit
                PLA
                BPL     @fit
                LDX     #0             ; negative: negate all 32 bits
                LDY     #4
                SEC
@neg:           LDA     #0
                SBC     T0,X
                STA     T0,X
                INX
                DEY
                BNE     @neg
@fit:           LDX     #0             ; the high half must copy bit 15
                LDA     T1
                BPL     :+
                DEX
:               CPX     T2
                BNE     @no
                CPX     T3
                BNE     @no
                CLC
                RTS
@no:            SEC
                RTS

; IDIV16 (the 8086's IDIV): T1:T0 = DX / BX truncated, T3:T2 the remainder
; with DX's sign.
IDIV16:         LDX     #RBL
                JSR     ABS16
                STA     T4
                STY     T5
                LDX     #RDL
                JSR     ABS16
                STA     T0
                STY     T1
                STZ     T2
                STZ     T3
                LDX     #16
@bit:           ASL     T0
                ROL     T1
                ROL     T2
                ROL     T3
                SEC
                LDA     T2
                SBC     T4
                TAY
                LDA     T3
                SBC     T5
                BCC     @next
                STA     T3
                STY     T2
                INC     T0
@next:          DEX
                BNE     @bit
                LDA     RDH            ; the quotient's sign
                EOR     RBH
                BPL     @rem
                LDX     #T0
                JSR     NEG16
@rem:           LDA     RDH            ; the remainder's
                BPL     @done
                LDX     #T2
                JSR     NEG16
@done:          RTS

; A:Y = |the word at X|; NEG16 negates the word at X.
ABS16:          LDA     0,X
                LDY     1,X
                CPY     #$80
                BCC     @pos
                SEC
                EOR     #$FF
                ADC     #0
                PHA
                TYA
                EOR     #$FF
                ADC     #0
                TAY
                PLA
@pos:           RTS

NEG16:          SEC
                LDA     #0
                SBC     0,X
                STA     0,X
                LDA     #0
                SBC     1,X
                STA     1,X
                RTS

; VMOVFM: the variable at PTR to the FAC, VALTYP bytes. VMOVE: the FAC to the
; variable at PTR.
VMOVFM:         LDX     #FACLO
                LDA     VALTYP
                CMP     #VT_DBL
                BNE     :+
                LDX     #DFACL
:               LDY     #0
@m:             LDA     (PTR),Y
                STA     0,X
                INX
                INY
                CPY     VALTYP
                BNE     @m
                RTS

VMOVE:          LDX     #FACLO
                LDA     VALTYP
                CMP     #VT_DBL
                BNE     :+
                LDX     #DFACL
:               LDY     #0
@m:             LDA     0,X
                STA     (PTR),Y
                INX
                INY
                CPY     VALTYP
                BNE     @m
                RTS

; CHKSTR: Type mismatch unless a string.
CHKSTR:         JSR     GETYP
                BEQ     :+
                JMP     TMERR
:               RTS

; INEG2: the unsigned integer in BX to a single. FLOATR floats CL:DX with
; the exponent in CH.
INEG2:          LDA     RBL
                STA     RDL
                LDA     RBH
                STA     RDH
                JSR     VALSNG
                LDA     #0
                LDX     #$98           ; INEGAD: 2^24
FLOATR:         STX     FACEXP
                STA     RCL
                STZ     RCH            ; no overflow byte
                STZ     FACSGN
                ASL     A
                BCC     FL10           ; FADFLT
                JSR     NEGR
FL10:           LDA     RCH
                STA     RAH
                LDA     RCL
                STA     RBL
                JMP     NORMS

; RNDMON (MATH1.ASM 2583): RND with no "(", as RND(1). RNDMN2: from
; RANDOMIZE, which has put the seed in RNDX+1.
RNDMON:         JSR     CHRGTR
RNDMN2:         STZ     FACLO
                STZ     FACLO+1
                STZ     FACM1
                LDA     #$81
                STA     FACEXP
                LDA     #VT_SNG
                STA     VALTYP
                JSR     RND
                LDA     #VT_SNG
                STA     VALTYP
                RTS

; FUNDSP's functions in P1 (IBMRES.ASM's SQR RND SIN LOG EXP COS TAN ATN),
; and $FIN for EVAL.

;@@ res/biptrg.s
; BIPTRG.ASM, translated: the variables, resident (hw/oodos.md, "The plan,
; phase 7"). With MATH1.ASM's search loops and block moves, and BIMISC.ASM's
; REASON, which only this and the string space use so far:
;
;   PTRGET PTRGT1 PTRGT2   a variable's name to its value's address
;   DIM DIMCON             DIM: PTRGET with DIMFLG set, for each name
;   LOPFND LOPFD1          the searches, simple and array (MATH1.ASM)
;   SMKVAR FINZER VARNOT   a simple variable made, or not
;   ISARY ARYEXT GETDEF    an array's subscripts and its element
;   NOTFDD                 an array made, DIM's sizes or 11 each
;   NPUTSB                 the name's extra characters into an entry
;   UMULT BLTU BLTUC       MATH1.ASM's multiply and block move up
;   REASON                 BIMISC.ASM's room check, collecting strings first
;
; A simple variable is its VALTYP, the name's first two characters, the count
; of the characters past them (NAMCNT) and those characters, with bit 7 set,
; then the value: VALTYP bytes (a string's is its descriptor, 3). An array is
; the same name part, then its size past the size field, the number of
; dimensions, the size of each (the last subscript's first) and the values,
; the first subscript varying fastest. Names keep 40 characters.
;
; The 8086 keeps a subscript's state on its stack across the recursive
; FRMEVL; here it goes on the BASIC stack (SPUSH), and so do the subscripts
; until the element is found. SMKVAR asks who called PTRGET, as the 8086
; does, by the return address on top of the 6502's stack: EVAL's RETVAR
; doesn't make a variable it hasn't got (FINZER gives zero), and VARPTR's
; PTRGTN gets 0.
;
; ERASE (P3, 7b step a2) calls PTRGET with SUBFLG 1: ERSFIN searches the
; arrays for the name with no subscripts (NDIM 0, the 8086's dummy count
; with Z set); ARYEXT returns at the array found, Z set, and NOTFDD, for one
; not there, returns Z clear (PTRRNZ). While a user function is evaluated
; (NOFUNS, 7b step b), its parameters, PARM1, are searched first (NOARYS,
; NOTFNS). Left for later: CALL's SARYFL (7g). OPTION BASE is P3's, but OPTVAL
; is read here.
;@@

; --- MATH1.ASM's helpers --------------------------------------------------------

; UMULT (MATH1.ASM 2594): DX = CX * DX, unsigned; past 16 bits, Subscript
; out of range.
UMULT:          LDA     RDL
                STA     T0
                LDA     RDH
                STA     T1
                STZ     T2
                STZ     T3
                LDX     #16
@l:             ASL     T2
                ROL     T3
                BCS     @ov
                ASL     T0
                ROL     T1
                BCC     @n
                CLC
                LDA     T2
                ADC     RCL
                STA     T2
                LDA     T3
                ADC     RCH
                STA     T3
                BCS     @ov
@n:             DEX
                BNE     @l
                LDA     T2
                STA     RDL
                LDA     T3
                STA     RDH
                RTS
@ov:            JMP     BSERR

VFAC:           LDX     #FACLO         ; where it starts in the FAC: VDFACS
                LDA     VALTYP
                CMP     #VT_DBL
                BNE     :+
                LDX     #DFACL
:               RTS

; BLTU (MATH1.ASM 2640): move DX..CX up so CX's byte lands at BX, once
; REASON has made sure BX is below the strings. BLTUC moves without asking.
; Returns BX = DX, the low address, and CX where it went.
BLTU:           JSR     REASON
BLTUC:          SEC                    ; T1:T0 = CX - DX + 1 bytes
                LDA     RCL
                SBC     RDL
                STA     T0
                LDA     RCH
                SBC     RDH
                STA     T1
                INCW    T0
                LDA     RCL            ; SI, DI: down from the top
                STA     RSI
                LDA     RCH
                STA     RSI+1
                LDA     RBL
                STA     RDI
                LDA     RBH
                STA     RDI+1
@m:             LDA     (RSI)
                STA     (RDI)
                DECW    RSI
                DECW    RDI
                DECW    T0
                LDA     T0
                ORA     T1
                BNE     @m
                CLC                    ; CX: where the low byte went
                LDA     RDI
                ADC     #1
                STA     RCL
                LDA     RDI+1
                ADC     #0
                STA     RCH
                LDA     RDL
                STA     RBL
                LDA     RDH
                STA     RBH
                RTS

; VSIGN: the FAC's sign by type, as $SIGNS.
VSIGN:          JSR     GETYP
                BNE     VS10
                JMP     TMERR

VS10:           BMI     ISI10
                JMP     SIGNS

ISI10:          LDA     FACLO
                ORA     FACLO+1
                BEQ     ISIGN1
                LDA     FACLO+1
                BMI     @n
                LDA     #1
                RTS
@n:             LDA     #$FF
ISIGN1:         RTS

; CONIA: A, signed, as an integer. MAKINT: BX as the integer result.
CONIA:          STA     RBL
                LDX     #0
                CMP     #$80
                BCC     :+
                DEX
:               STX     RBH
MAKINT:         LDA     #VT_INT
                STA     VALTYP
                LDA     RBL
                STA     FACLO
                LDA     RBH
                STA     FACLO+1
                RTS

VALSNG:         LDA     #VT_SNG
                STA     VALTYP
                RTS

; SGN() and FDIVT, the formula evaluator's "/" (the left operand stacked).
SGN:            JSR     VSIGN
                JMP     CONIA

FDIVT:          JSR     POPR
                JMP     FDIVS

; FPWRQ (MATH1.ASM 2691): the right operand forced to single, the left off
; the BASIC stack, then $FPWR.
FPWRQ:          JSR     FRCSNG
FPWRT:          JSR     POPR
                JSR     FPWR
                RTS

;@@ res/bistrs.s
; BISTRS.ASM, translated: the string core, resident (hw/oodos.md, "The plan,
; phase 7"). With GWMAIN.ASM's LET of a string (LETSTR, the string half of
; LETCN6) and MATH1.ASM's GETBCD:
;
;   STRCMP                     compare, for DOCMP
;   STRCPY STRINI STRAD2       a copy; space and DSCTMP for a result
;   STRLIT STRLTI STRLT2       a literal's descriptor (in the text: no copy)
;   PUTNEW PUTTMP              DSCTMP to a temporary, the FAC at it
;   STROUI DSOUT STRPRT        print a zero-ended text, or the FAC's string
;   GETSPA GARBAG GARBA2 DVARS space in the string space, collecting it
;   CAT MOVINS MOVSTR          concatenation
;   FRESTR FREFAC FRETMP FRETMS temporaries freed (and their space, if lowest)
;   LEN ASC CHR$ SPACE$        the functions, as LEFT$ RIGHT$ MID$ INSTR FRE
;
; A string is its descriptor: the length, then the address of the data. The
; FAC holds the address of a descriptor (FACLO), VALTYP 3. A descriptor is in
; a variable, an array, or one of the NUMTMP temporaries at TEMPST, which a
; function's result goes into (PUTNEW) and its user frees (FRETMP), last
; first. The data is in the program's text (a literal), in a buffer below
; TXTTAB, or in the string space: down from MEMSIZ, FRETOP the highest free
; byte. GETSPA takes from FRETOP; when it can't, the collector (GARBA2) moves
; every string still named by a descriptor to the top, the highest first, and
; GETSPA tries once more: then Out of string space.
;
; Registers as the 8086's: BX (RBL), DX (RDL) and CX (RCL) are pointers when
; the 8086's are, used as (RBL),Y. Where the 8086 keeps a descriptor on its
; stack across an evaluation, here it is the BASIC stack; across GETSPA,
; whose collection moves data (never descriptors), it is S1 and S2, which the
; collector doesn't touch.
;
; STR$ VAL HEX$ OCT$ are in P1 (p1/strfn.s), through the F_ stubs here.
; MID$ as a statement (LHSMID) and STRING$ are P3's (7b step a2), with
; their stubs in res/far3.s; MIDRST is LHSMID's too. PRINT USING's entry
; (LEFTUS, p3/bistrs.s, 7b step d) jumps to LEFT2. The collector walks DEF FN's parameter blocks too
; (7b step b): PARM1, the active function's, and those of the functions it
; was called from, on the BASIC stack (p3/gweval.s FNDOER), chained from
; PRMSTK; their state (PRMSTK, PRMLEN, PARM1, PRMLN2, FUNACT) is here, after
; DSCTMP, as GWDATA.ASM has it: a descriptor at DSCTMP or above isn't a
; temporary (LETSTR, FNDOER's NOCPRS).
;@@

; GETBCD (MATH1.ASM 2701): DH = the length, CX = the data, of BX's string.
GETBCD:         LDA     (RBL)
                STA     RDH
                LDY     #1
                LDA     (RBL),Y
                STA     RCL
                INY
                LDA     (RBL),Y
                STA     RCH
                RTS

;@@ p2/gwmain.s
; GWMAIN.ASM's program entry and errors, in block P2 (hw/oodos.md, "The
; plan, phase 7"):
;
;   CRUNCH         a line typed (BUF) to tokens (KBUF): the reserved words
;                  (p2/ibmres.s), numbers through P1's $FIN as embedded
;                  constants, line numbers after GOTO and the rest, &H and
;                  &O, "?" for PRINT, ' for :REM', DATA's and REM's text
;                  and strings kept as typed
;   EDENT2         a numbered line put in the program, replacing one with
;                  its number, or deleting it if empty; then CHEAD and FINI
;   LINKER CHEAD   the links put right, from the start or a line
;   SCNLIN LINSPC  a line range (LIST, DELETE); a line number or "."
;   SCCPTR DEPTR   the line pointers in the text back to line numbers (DEPTR,
;                  and DEL, a line taken out: entries for P4's CHAIN)
;   SCCLIN         and line numbers to pointers, for RENUM (p3/gwmain.s
;                  RESEQP): "Undefined line number 100 in 20" for one not there
;                  (the manual's p. 293; the source's "Undefined line": 7g)
;   ERRPRT ERRFIN  an error's message and " in 20" (and BIMISC.ASM's
;   BRKMSG INPRT   "Break"); MATH1.ASM's INPRT
;   ERREDT         after a Syntax error, its line to edit (SCNEDT.ASM)
;   EDITP          EDIT n, the same way (SCNEDT.ASM's EDIT, reached by
;                  p8/gwmain.s's stub)
;
; CRUNCH's text pointer is TXTPTR (the 8086's BX), as CHRGTR, LINGET and
; $FIN want it; its deposit pointer and count are KDP and KCNT (DX, CX), and
; what the 8086 pushes while it tries a word is in KSRC, KRP and KCH.
;@@

; INPRT (MATH1.ASM 2711): " in " and BX, by P1's LINPRT.
INPRT:          LDA     #<INTXT
                STA     PTR
                LDA     #>INTXT
                STA     PTR+1
                JSR     STROUTC
                JSR     LINPRT
                RTS

; LINPRT (MATH1.ASM 2715): print BX as a number (a line number, for TRON).
; LINOUT leaves it in
; FBUFF.
LINPRT:         JSR     LINOUT
                JMP     STROUI

LINOUT:         JSR     MAKINT
                LDA     #0
                STA     TEMP3          ; FOUINI
                LDA     #<(FBUFF+1)
                STA     FBPTR
                LDA     #>(FBUFF+1)
                STA     FBPTR+1
                LDA     #' '
                STA     (FBPTR)
                INCW    FBPTR
                LDA     #'0'
                STA     (FBPTR)
                JMP     FOUT2

; DCOMP (MATH1.ASM 2730): the FAC (left) against the ARG (right), the other
; way round from $DCMPA, as ICOMP: A = 1 (C clear) if left < right, 0 if
; equal, $FF (C set) if greater; Z and N by A.
DCOMP:          JSR     DCMPA
                BEQ     @eq
                BMI     @lt
                LDA     #$FF
                SEC
                RTS
@lt:            LDA     #1
                CLC
                RTS
@eq:            CLC
                RTS

; NEGR: negate CL:DX:CH and the sign.
NEGR:           LDA     FACSGN
                EOR     #$80
                STA     FACSGN
                SEC
                LDA     #0
                SBC     RCH
                STA     RCH
                LDA     #0
                SBC     RDL
                STA     RDL
                LDA     #0
                SBC     RDH
                STA     RDH
                LDA     #0
                SBC     RCL
                STA     RCL
NG10:           RTS

; FIXER: FIX(), INT() towards zero.
FIXER:          JSR     GETYP
                BMI     NG10
                JSR     SIGNS
                BMI     F4FX20
                JMP     VINT

F4FX20:         JSR     NEG
                JSR     VINT
                JMP     NEG

; ICOMP: DX against BX: A = 1 if DX < BX, 0 if equal, $FF (C set) if
; greater, as $FCOMP with the FAC on the right.
ICOMP:          SEC
                LDA     RBL
                SBC     RDL
                STA     T0
                LDA     RBH
                SBC     RDH
                STA     T1
                ORA     T0
                BEQ     IC40
                LDA     T1             ; the sign, through any overflow
                BVC     :+
                EOR     #$80
:               BMI     IC30
                LDA     #1
                CLC
                RTS

IC30:           LDA     #$FF
                SEC
                RTS

IC40:           CLC                    ; A is 0
                RTS

; --- $AEXPS, $SEXPS: the exponent of a product or quotient ----------------------

; The FAC's and BH's exponents added ($AEXPS) or subtracted ($SEXPS) into the
; FAC; the sign into FACSGN; the implied bits set in FACM1 and BL, BH zero.
; Overflow and underflow return to the caller's caller, as the 8086's ADD
; SP,2 does.
AEXPS:          SEC
                BRA     SES00

SEXPS:          CLC
SES00:          PHP
                LDA     RBL
                EOR     FACM1
                STA     FACSGN
                PLP
                BCC     SES05
                LDA     RBH            ; AX = BH + FAC - $101
                CLC
                ADC     FACEXP
                STA     T0
                LDA     #0
                ROL     A
                STA     T1
                SEC
                LDA     T0
                SBC     #1
                STA     T0
                LDA     T1
                SBC     #1
                STA     T1
                BRA     SES07

SES05:          LDA     RBH            ; AX = BH - FAC
                SEC
                SBC     FACEXP
                STA     T0
                LDA     #0
                SBC     #0
                STA     T1
SES07:          LDA     T1
                BMI     SES10
                BNE     @ovf
                LDA     T0
                CMP     #$80
                BCC     SES20
@ovf:           PLA
                PLA
                JMP     OVFLS

SES10:          LDA     T0             ; maybe underflow
                CLC
                ADC     #$80
                STA     T0
                LDA     T1
                ADC     #0
                BPL     SES30
                PLA
                PLA
                JMP     ZERO

SES20:          LDA     T0
                CLC
                ADC     #$80
                STA     T0
SES30:          LDA     T0
                STA     FACEXP
                LDA     FACM1
                ORA     #$80
                STA     FACM1
                STZ     RBH
                LDA     RBL
                ORA     #$80
                STA     RBL
                RTS

; --- $CHKEL: ELSE or EQV after all? (MATH1.ASM 2984) ----------------------------

; Z set if the "E" at TXTPTR begins one: the next character is L or Q.
; TXTPTR is kept (in FINDX, zero again after).
CHKEL:          LDA     TXTPTR
                STA     FINDX
                LDA     TXTPTR+1
                STA     FINDX+1
                JSR     CHRGTR
                CMP     #'l'
                BEQ     CK10
                CMP     #'L'
                BEQ     CK10
                CMP     #'q'
                BEQ     CK10
                CMP     #'Q'
CK10:           PHP
                LDA     FINDX
                STA     TXTPTR
                LDA     FINDX+1
                STA     TXTPTR+1
                STZ     FINDX
                STZ     FINDX+1
                PLP
                RTS

; --- $EXP (MATH1.ASM 3028) ---------------------------------------------------------

; e^x = 2^y, y = x*LOG2(e): 2^INT(y) is an exponent, 2^(y-INT(y)) Hart 1302.
; |y| >= 128 is Overflow (or 0 for a negative y); |y| < 2^-24, 1.
EXP:            LDBX    $3B, $AA, $38, $81 ; LOG2(e)
                JSR     FMULS
                LDA     FACEXP
                CMP     #$88
                BCS     EXP110
                CMP     #$68
                BCC     EXP200
                JSR     PUSHF          ; y
                JSR     QINT           ; INT(y)
                LDA     RDL            ; its exponent as a power of 2
                CLC
                ADC     #$81
                BEQ     EXP100
                PHA
                BIT     FACSGN         ; (QINT keeps the sign there)
                BPL     :+
                SEC                    ; NGBLDX: its magnitude
                LDA     #0
                SBC     RDL
                STA     RDL
                LDA     #0
                SBC     RDH
                STA     RDH
                LDA     #0
                SBC     RBL
                STA     RBL
:               STZ     RAH
                JSR     NORMS          ; the FAC = INT(y)
                JSR     POPR           ; y
                JSR     FSUBS          ; y - INT(y)
                LDA     #<EXPCN
                LDX     #>EXPCN
                JSR     POLY
                PLA                    ; times 2^INT(y)
                STA     RBH
                STZ     RBL
                STZ     RDL
                STZ     RDH
                JMP     FMULS

EXP100:         LDX     #RDL           ; y off the stack
                LDA     #4
                JSR     SPOP
EXP110:         LDA     FACM1          ; positive: too big
                AND     #$80
                STA     FACM1
                BEQ     EXP115
                JMP     ZERO           ; negative: too small

EXP115:         STZ     FACSGN         ; +infinity
                JMP     OVFLS

EXP200:         STZ     FACLO          ; 1.0
                STZ     FACLO+1
                STZ     FACM1
                LDA     #$81
                STA     FACEXP
                RTS

; --- $FADDD, $FSUBD: FAC = ARG + FAC, or ARG - FAC (MATH1.ASM 3131) ------------

; The larger exponent's number goes in the FAC (the two exchanged, $XCGAF),
; the other, in the ARG, shifts right ($SHRA) until the points line up, its
; bits falling into the ARG's overflow byte. Then the 7 bytes and the
; overflow byte are added or subtracted. 57 bits apart or more, the larger
; is the answer. FACSGN keeps the answer's sign. The 8086 works in 16-bit
; words from the overflow byte up; this works in bytes, the same sum.
FADDX1:         JSR     MOVFA          ; the FAC is zero: the ARG is the answer
FADDX2:         RTS

FSUBD:          LDA     FACEXP
                BEQ     FADDX1
                LDA     FACM1
                EOR     #$80
                STA     FACM1
FADDD:          STZ     FACX+7         ; the overflow bytes
                STZ     ARGX
                LDA     ARGEXP
                BEQ     FADDX2
                LDA     FACEXP
                BEQ     FADDX1
                LDA     FACM1          ; AL, and FAC+1: the FAC's sign
                STA     RAL
                STA     FACSGN
                LDA     ARGM1          ; BL
                STA     RBL
                LDA     FACM1          ; the hidden 1s
                ORA     #$80
                STA     FACM1
                LDA     ARGM1
                ORA     #$80
                STA     ARGM1
                LDA     FACEXP         ; CL = the FAC's exponent less the ARG's
                SEC
                SBC     ARGEXP
                BEQ     FDD25
                BCS     FDD20
                EOR     #$FF           ; the ARG is larger: NEG CL
                INC     A
                PHA
                LDA     RAL            ; XCHG AL,BL; its sign is the answer's
                LDX     RBL
                STA     RBL
                STX     RAL
                STX     FACSGN
                JSR     XCGAF          ; the exponents too
                PLA
FDD20:          CMP     #57
                BCS     FDD95
                JSR     SHRA
FDD25:          LDA     RAL            ; the signs: add or subtract?
                EOR     RBL
                BMI     FDD50
                CLC
                LDX     #0
                LDY     #8
@add:           LDA     FACX+7,X
                ADC     ARGX,X
                STA     FACX+7,X
                INX
                DEY
                BNE     @add
                BCC     FDD40
FDD35:          INC     FACEXP         ; a carry out: one bit right, the carry in
                BEQ     FDD90
                LDX     #7
@ror:           ROR     FACX+7,X
                DEX
                BPL     @ror
FDD40:          JMP     ROUND

FDD50:          SEC                    ; subtract
                LDX     #0
                LDY     #8
@sub:           LDA     FACX+7,X
                SBC     ARGX,X
                STA     FACX+7,X
                INX
                DEY
                BNE     @sub
                BCS     FDD80
                LDA     FACSGN         ; the FAC was the smaller: negate the
                EOR     #$FF           ; 8 bytes and the sign. (The 8086's way
                STA     FACSGN         ; back to FDD35, a carry out of all of
                SEC                    ; them, can't happen: the difference
                LDX     #0             ; isn't zero.)
                LDY     #8
@neg:           LDA     #0
                SBC     FACX+7,X
                STA     FACX+7,X
                INX
                DEY
                BNE     @neg
FDD80:          JMP     NORMD

FDD90:          LDA     #1             ; BX is an address in the 8086: signed
                STA     RBH
                JMP     OVFLS

FDD95:          JMP     ROUNX

; DADD (MATH1.ASM 3136, $FADDD): FAC = FAC + ARG.
DADD:           JSR     FADDD
                RTS

DDIV:           JSR     DDIVFA
                RTS

; --- DDIV: FAC = FAC / ARG, double (MATH1.ASM 3441) ----------------------------

; The 8086 divides by 16-bit digits (Knuth's algorithm D). This divides a
; bit at a time; both give the exact 64-bit quotient of the mantissas, with a
; sticky bit for a remainder, rounded to even. The remainder is in FACX, the
; divisor's copy in ZLO and the quotient in DBUFF.
DDIVFA:         LDA     FACM1
                EOR     ARGM1
                STA     FACSGN
                STA     T6
                LDA     #1             ; BX is the caller's pointer: never zero
                STA     RBH
                LDA     ARGEXP
                BNE     @1
                JMP     DIV0S          ; DDIV0
@1:             LDA     FACEXP
                BNE     @2
                JMP     DZERO          ; EXIT1
@2:             LDA     FACEXP         ; the exponent, unbiased, through V
                EOR     #$80
                STA     T7
                LDA     ARGEXP
                EOR     #$80
                STA     T5
                LDA     T7
                SEC
                SBC     T5
                BVC     @3
                BPL     @z             ; DOVCKJ
                JMP     OVFLS
@z:             JMP     DZERO
@3:             EOR     #$80
                STA     T7
                LDX     #6
@copy:          LDA     DFACL,X        ; the dividend's mantissa, implied bit on
                STA     FACX,X
                LDA     ARGLO,X        ; the divisor's
                STA     ZLO,X
                DEX
                BPL     @copy
                LDA     FACX+6
                ORA     #$80
                STA     FACX+6
                LDA     ZLO+6
                ORA     #$80
                STA     ZLO+6
                STZ     FACX+7
                LDA     #64
                STA     T4
@bit:           LDA     FACX+7         ; remainder >= divisor?
                BNE     @ge
                LDX     #6
@cmp:           LDA     FACX,X
                CMP     ZLO,X
                BCC     @lt
                BNE     @ge
                DEX
                BPL     @cmp
@ge:            LDX     #0
                LDY     #7
                SEC
@sub:           LDA     FACX,X
                SBC     ZLO,X
                STA     FACX,X
                INX
                DEY
                BNE     @sub
                STZ     FACX+7
                SEC
                BRA     @q
@lt:            CLC
@q:             LDX     #0
                LDY     #8
@rol:           ROL     DBUFF,X
                INX
                DEY
                BNE     @rol
                DEC     T4
                BEQ     @done
                ASL     FACX           ; remainder times 2
                LDX     #1
                LDY     #7
@dbl:           ROL     FACX,X
                INX
                DEY
                BNE     @dbl
                BRA     @bit
@done:          LDX     #7             ; a sticky bit if the remainder isn't 0
@rem:           LDA     FACX,X
                BNE     @sticky
                DEX
                BPL     @rem
                BRA     DNRMCHK
@sticky:        LDA     DBUFF
                ORA     #1
                STA     DBUFF
DNRMCHK:        LDA     DBUFF+7
                BMI     DINCEX
                ASL     DBUFF          ; normalise
                LDX     #1
                LDY     #7
@n:             ROL     DBUFF,X
                INX
                DEY
                BNE     @n
                LDA     T7
                BNE     DDRND
                JMP     DZERO

DINCEX:         INC     T7
                BNE     DDRND
                LDA     DBUFF+5        ; BH: the top byte of BX, the quotient's second word
                STA     RBH
                JMP     OVFLS

DDRND:          LDA     DBUFF          ; the extended bits
                CMP     #$80
                BCC     DDSV
                BNE     FPRNDUP
                LDA     DBUFF+1        ; exactly a half: round to even
                LSR     A
                BCC     DDSV
FPRNDUP:        LDX     #1
@up:            INC     DBUFF,X
                BNE     DDSV
                INX
                CPX     #8
                BNE     @up
                INC     T7             ; all ones became zero: the next exponent
                BNE     DDSV
                STZ     RBH            ; BX is zero now
                JMP     OVFLS

DDSV:           LDX     #6
@st:            LDA     DBUFF+1,X
                STA     DFACL,X
                DEX
                BPL     @st
                LDA     FACM1
                AND     #$7F
                BIT     T6
                BPL     :+
                ORA     #$80
:               STA     FACM1
                LDA     T7
                STA     FACEXP
                RTS

.rodata

; $DHALF: .5D00 (MATH1.ASM 612).
DHALF:          .byte   $00,$00,$00,$00,$00,$00,$00,$80

; Double precision powers of ten, 10^-1 and 10^0 to 10^38 (MATH1.ASM's
; CON86, octal there).
DPM01:          .byte   $CD,$CC,$CC,$CC,$CC,$CC,$4C,$7D
DP00:           .byte   $00,$00,$00,$00,$00,$00,$00,$81
DP01:           .byte   $00,$00,$00,$00,$00,$00,$20,$84
                .byte   $00,$00,$00,$00,$00,$00,$48,$87
                .byte   $00,$00,$00,$00,$00,$00,$7A,$8A
                .byte   $00,$00,$00,$00,$00,$40,$1C,$8E
                .byte   $00,$00,$00,$00,$00,$50,$43,$91
DP06:           .byte   $00,$00,$00,$00,$00,$24,$74,$94
                .byte   $00,$00,$00,$00,$80,$96,$18,$98
                .byte   $00,$00,$00,$00,$20,$BC,$3E,$9B
DP09:           .byte   $00,$00,$00,$00,$28,$6B,$6E,$9E
                .byte   $00,$00,$00,$00,$F9,$02,$15,$A2
                .byte   $00,$00,$00,$40,$B7,$43,$3A,$A5
                .byte   $00,$00,$00,$10,$A5,$D4,$68,$A8
                .byte   $00,$00,$00,$2A,$E7,$84,$11,$AC
                .byte   $00,$00,$80,$F4,$20,$E6,$35,$AF
                .byte   $00,$00,$A0,$31,$A9,$5F,$63,$B2
                .byte   $00,$00,$04,$BF,$C9,$1B,$0E,$B6
                .byte   $00,$00,$C5,$2E,$BC,$A2,$31,$B9
                .byte   $00,$40,$76,$3A,$6B,$0B,$5E,$BC
                .byte   $00,$E8,$89,$04,$23,$C7,$0A,$C0
                .byte   $00,$62,$AC,$C5,$EB,$78,$2D,$C3
                .byte   $80,$7A,$17,$B7,$26,$D7,$58,$C6
                .byte   $90,$AC,$6E,$32,$78,$86,$07,$CA
                .byte   $B4,$57,$0A,$3F,$16,$68,$29,$CD
                .byte   $A1,$ED,$CC,$CE,$1B,$C2,$53,$D0
                .byte   $85,$14,$40,$61,$51,$59,$04,$D4
                .byte   $A6,$19,$90,$B9,$A5,$6F,$25,$D7
                .byte   $0F,$20,$F4,$27,$8F,$CB,$4E,$DA
                .byte   $0A,$94,$F8,$78,$39,$3F,$01,$DE
                .byte   $0C,$B9,$36,$D7,$07,$8F,$21,$E1
                .byte   $4F,$67,$04,$CD,$C9,$F2,$49,$E4
                .byte   $23,$81,$45,$40,$7C,$6F,$7C,$E7
                .byte   $B6,$70,$2B,$A8,$AD,$C5,$1D,$EB
                .byte   $E3,$4C,$36,$12,$19,$37,$45,$EE
                .byte   $1C,$E0,$C3,$56,$DF,$84,$76,$F1
                .byte   $11,$6C,$3A,$96,$0B,$13,$1A,$F5
                .byte   $16,$07,$C9,$7B,$CE,$97,$40,$F8
                .byte   $DB,$48,$BB,$1A,$C2,$BD,$70,$FB
                .byte   $89,$0D,$B5,$50,$99,$76,$16,$FF

; FN95: $FIN's dispatch, by $FINCH's characters . e E % # ! D d.
FN95:           .addr   FN100, FN200, FN200, FN400, FN500, FN600, FN92, FN92

; $FOTZS's jump table.
FZ45:           .addr   FZ50, FZ50, FZ60, FZ60, FZ60, FZ60, FZ50, FZ60, FZ10, FZ10

; $FOTB: for each exponent, the power of ten that brings the number near
; 10^6..10^7.
FOTB:           .byte   38,38,38,38,38,38,38,38
                .byte   38,38,38,38,38,38,38,38
                .byte   38,38,38,38,38,38,38,38
                .byte   38,37,37,37,36,36,36,35
                .byte   35,35,34,34,34,34,33,33
                .byte   33,32,32,32,31,31,31,31
                .byte   30,30,30,29,29,29,29,28
                .byte   28,28,27,27,27,26,26,26
                .byte   25,25,25,25,24,24,24,23
                .byte   23,23,23,22,22,22,22,21
                .byte   21,21,20,20,20,19,19,19
                .byte   19,18,18,18,17,17,17,16
                .byte   16,16,16,15,15,15,14,14
                .byte   14,13,13,13,13,12,12,12
                .byte   11,11,11,10,10,10,10,09
                .byte   09,09,08,08,08,07,07,07
                .byte   06,06,06,06,05,05,05,04
                .byte   04,04,03,03,03,03,02,02
                .byte   02,01,01,01,00,00,00,00
                .byte   <-01,<-01,<-01,<-02,<-02,<-02,<-03,<-03
                .byte   <-03,<-03,<-04,<-04,<-04,<-05,<-05,<-05
                .byte   <-06,<-06,<-06,<-06,<-07,<-07,<-07,<-08
                .byte   <-08,<-08,<-09,<-09,<-09,<-09,<-10,<-10
                .byte   <-10,<-11,<-11,<-11,<-12,<-12,<-12,<-12
                .byte   <-13,<-13,<-13,<-14,<-14,<-14,<-15,<-15
                .byte   <-15,<-15,<-16,<-16,<-16,<-17,<-17,<-17
                .byte   <-18,<-18,<-18,<-18,<-19,<-19,<-19,<-20
                .byte   <-20,<-20,<-21,<-21,<-21,<-21,<-22,<-22
                .byte   <-22,<-23,<-23,<-23,<-24,<-24,<-24,<-25
                .byte   <-25,<-25,<-25,<-26,<-26,<-26,<-27,<-27
                .byte   <-27,<-28,<-28,<-28,<-28,<-29,<-29,<-29
                .byte   <-30,<-30,<-30,<-31,<-31,<-31,<-31,<-32

; $FINCH: the characters $FOTZS stops at.
FINCH:          .byte   ".", "e", "E", "%", "#", "!", "D", "d", ",", "0"

; $FOSTB then $FOITB, which must follow it: powers of ten for $FOTCV's
; first 3 digits (24-bit) and $FOTCI's (16-bit).
FOSTB:          .byte   $40,$42,$0F    ; 1000000
                .byte   $A0,$86,$01    ; 100000
                .byte   $10,$27,$00    ; 10000
FOITB:          .addr   10000, 1000, 100, 10, 1

; $FODTB: 10^15 down to 10^7, 7-byte integers, for a double's first 9
; digits (MATH1.ASM 681).
FODTB:          .byte   $00,$80,$C6,$A4,$7E,$8D,$03    ; 1D15
                .byte   $00,$40,$7A,$10,$F3,$5A,$00    ; 1D14
                .byte   $00,$A0,$72,$4E,$18,$09,$00    ; 1D13
                .byte   $00,$10,$A5,$D4,$E8,$00,$00    ; 1D12
                .byte   $00,$E8,$76,$48,$17,$00,$00    ; 1D11
                .byte   $00,$E4,$0B,$54,$02,$00,$00    ; 1D10
                .byte   $00,$CA,$9A,$3B,$00,$00,$00    ; 1D9
                .byte   $00,$E1,$F5,$05,$00,$00,$00    ; 1D8
                .byte   $80,$96,$98,$00,$00,$00,$00    ; 1D7

; HIDBL (MATH2.ASM 776): 9999999999999999, the largest double .5 can be
; added to without overflow.
HIDBL:          .byte   $FD,$FF,$03,$BF,$C9,$1B,$0E,$B6

; $NUMB: OCT$ and HEX$'s digits.
NUMB:           .byte   "0123456789ABCDEF"

; The constants (MATH1.ASM's CON86, octal there): each polynomial its count,
; then its coefficients, the highest first.
LOGP:           .byte   4                       ; Hart 2524, P
                .byte   $9A, $F7, $19, $83      ; 4.8114746
                .byte   $24, $63, $43, $83      ; 6.105852
                .byte   $75, $CD, $8D, $84      ; -8.86266
                .byte   $A9, $7F, $83, $82      ; -2.054667
LOGQ:           .byte   4                       ; and Q
                .byte   $00, $00, $00, $81      ; 1.
                .byte   $E2, $B0, $4D, $83      ; 6.427842
                .byte   $0A, $72, $11, $83      ; 4.545171
                .byte   $F4, $04, $35, $7F      ; .3535534
EXPCN:          .byte   7                       ; Hart 1302
                .byte   $7C, $88, $59, $74      ; .00020745577403-
                .byte   $E0, $97, $26, $77      ; .00127100574569-
                .byte   $C4, $1D, $1E, $7A      ; .00965065093202+
                .byte   $5E, $50, $63, $7C      ; .05549656508324+
                .byte   $1A, $FE, $75, $7E      ; .24022713817633-
                .byte   $18, $72, $31, $80      ; .69314717213716+
                .byte   $00, $00, $00, $81      ; 1.0
SINCN:          .byte   5                       ; Hart 3341
                .byte   $FB, $D7, $1E, $86      ; 39.71091766+
                .byte   $65, $26, $99, $87      ; -76.57498378-
                .byte   $58, $34, $23, $87      ; 81.60223119+
                .byte   $E1, $5D, $A5, $86      ; -41.34167747+
                .byte   $DB, $0F, $49, $83      ; 6.283185272+
ATNC1:          .byte   2                       ; the reduction by PI/6
                .byte   $D7, $B3, $5D, $81      ; SQR(3)
                .byte   $00, $00, $80, $81      ; -1.0
ATNC2:          .byte   4                       ; Hart 4940
                .byte   $62, $35, $83, $7E      ; -.1281333
                .byte   $50, $24, $4C, $7E      ; .1993573
                .byte   $79, $A9, $AA, $7F      ; -.3333324
                .byte   $00, $00, $00, $81      ; 1.0
; $IN2PI: 1/(2*PI), a double.
IN2PI:          .byte   $0B, $44, $4E, $6E, $83, $F9, $22, $7E

; The messages (GWDATA's in the 8086). $FOUT's constants are P1's.
OVMSG:          .byte   "Overflow", 0
DIV0M:          .byte   "Division by zero", 0
; The infinities: a double, then a single, positive then negative.
INFPD:          .byte   $FF,$FF,$FF,$FF,$FF,$FF,$7F,$FF
INFMD:          .byte   $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF

.data

; $PUFE's: what the 8086 keeps on its stack.
PFEZER:         .res    1              ; bit 7: the number is zero (the pushed CF)
PFEEXP:         .res    1              ; the exponent (the pushed AL)
PFEDIG:         .res    1              ; the printable digits, 7 or 16 (the pushed AH)
PFECMP:         .res    1              ; the digits wanted less those there are
PFEFMT:         .res    2              ; $FMTCX kept round $FOTCV
