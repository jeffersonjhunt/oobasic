; MATH2.ASM @@HEADER@@ pieces: p1/dmath.s, p1/fin.s, p1/fout.s, p1/trans.s, res/math2.s, res/mathfar.s

.include "OOBASIC.INC"

.export CDS, CSD, CSI, DINT, DMULT, FIDIG, FIND, FINEX, FINS, FLT, FMULD, FOTAN, FOTCV, FOTED, FOTNV, FOUT
.export FOUT2, FRCDBL, FRCINT, FRCSNG, INT, LOG, NORMD, NORMS, POLY, POLYX, PUCMP, PUFOUT, QINT, RND, ROUND
.export ROUNS, ROUNX, SIGD
.import AEXPS, CHRGTR, COMPM, DADDH, DCMPA, DCMPM, DIV10, DP00, DP06, DP09, DZERO, FADDD, FADDS, FBUFF, FCERR
.import FCOMP, FCV40, FCV50, FDIVS, FINE, FMULS, FODTB, FOFMT, FOTB, FOTCI, FOTZ, FOTZC, FOTZS, GETYP, HIDBL
.import LOGP, LOGQ, MDPTEN, MOVAC, MOVFA, MOVFR, MOVRF, MUL10, OVERR, OVFLS, POPR, PUFE, PUFXE, PUSHF, RNDX
.import SETDB, SIGNS, TMERR, VADDH, VCMPM, VINT, VMOVAF, VMOVM, VMVFM, VMVMF, VNEG, VPOPF, VPSHF, ZERO

.code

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

; --- $FIDIG: a digit more (MATH2.ASM 21) ----------------------------------------

; A the digit's character, C set (CHRGTR's). DI counts the digits past the
; point: DI + CX + 1, CX being $FFFF before the point and 0 after. An
; integer goes single when it can't take another digit; a single goes double
; at 10^6, where another digit would lose accuracy.
FIDIG:          PHA
                LDA     FINDI
                ADC     FINCX
                STA     FINDI
                LDA     FINDI+1
                ADC     FINCX+1
                STA     FINDI+1
                PLA
                SEC
                SBC     #'0'
                STA     FINDIG
                JSR     GETYP
                BPL     FI05
                LDA     FACLO          ; an integer: under 3277?
                CMP     #<3277
                LDA     FACLO+1
                SBC     #>3277
                BCS     FFI10
                LDA     FACLO          ; BX * 10
                STA     T0
                LDA     FACLO+1
                STA     T1
                ASL     T0
                ROL     T1
                ASL     T0
                ROL     T1
                CLC
                LDA     T0
                ADC     FACLO
                STA     T0
                LDA     T1
                ADC     FACLO+1
                STA     T1
                ASL     T0
                ROL     T1
                CLC                    ; and the digit
                LDA     T0
                ADC     FINDIG
                STA     T0
                LDA     T1
                ADC     #0
                BMI     FFI10          ; 32768 or 32769
                STA     FACLO+1
                LDA     T0
                STA     FACLO
                RTS

FI05:           BCC     FFFI20         ; single
                BRA     FI40           ; double

FFI10:          JSR     CSI            ; too big: single first
                BRA     FI30

FFFI20:         STZ     RDL            ; under 10^6?
                LDA     #$24
                STA     RDH
                LDA     #$74
                STA     RBL
                LDA     #$94
                STA     RBH
                JSR     FCOMP
                BPL     FI35           ; no: double
FI30:           JSR     MUL10          ; times 10
                JSR     PUSHF
                LDA     FINDIG         ; plus the digit
                STA     RDL
                STZ     RDH
                JSR     FLT
                JSR     POPR
                JMP     FADDS

FI35:           JSR     CDS
FI40:           JSR     MUL10
                JSR     VMOVAF
                LDA     FINDIG
                STA     RDL
                STZ     RDH
                JSR     FLT
                JSR     CDS
                JMP     FADDD

; --- $FINEX: the exponent (MATH2.ASM 100) ----------------------------------------

; The FAC first forced to double (C set: "D") or single (C clear: "E"),
; unless it is double already. Then the exponent's digits to DX, its sign to
; SI ($FF negative); past 3275 it becomes 32767, for an overflow.
FINEX:          PHP
                LDA     VALTYP
                CMP     #VT_DBL
                BEQ     @d
                PLP
                BCC     @s
                JSR     FRCDBL
                BRA     EXB
@s:             JSR     FRCSNG
                BRA     EXB
@d:             PLP
EXB:            STZ     FINSI
                STZ     FINDX
                STZ     FINDX+1
                JSR     CHRGTR
                BCS     FX20           ; no sign: positive
                CMP     #'-'
                BNE     FX00
                DEC     FINSI
                BRA     FX10

FX00:           CMP     #'+'
                BEQ     FX10
                RTS                    ; something else: TXTPTR at it

FX10:           JSR     CHRGTR
                BCS     FX20
                RTS

FX20:           PHA
                LDA     FINDX          ; DX < 3276?
                CMP     #<3276
                LDA     FINDX+1
                SBC     #>3276
                BCC     FX30
                PLA
                LDA     #<32767        ; to be sure of overflow
                STA     FINDX
                LDA     #>32767
                STA     FINDX+1
                BRA     FX10

FX30:           LDA     FINDX          ; DX * 10
                STA     T0
                LDA     FINDX+1
                STA     T1
                ASL     FINDX
                ROL     FINDX+1
                ASL     FINDX
                ROL     FINDX+1
                CLC
                LDA     FINDX
                ADC     T0
                STA     FINDX
                LDA     FINDX+1
                ADC     T1
                STA     FINDX+1
                ASL     FINDX
                ROL     FINDX+1
                PLA                    ; plus the digit
                SEC
                SBC     #'0'
                CLC
                ADC     FINDX
                STA     FINDX
                BCC     FX10
                INC     FINDX+1
                BRA     FX10

; --- $FIND, $FINS: "#" and "!" (MATH2.ASM 165) -----------------------------------

FIND:           JSR     FRCDBL
                BRA     FC20

FINS:           JSR     FRCSNG
FC20:           STZ     FINSI          ; a forced number: no exponent
                STZ     FINDX
                STZ     FINDX+1
                JSR     FINE
                INCW    TXTPTR         ; past the "#" or "!"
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

; --- FINFC: forcing types -----------------------------------------------------

; $FS: force the FAC to single precision.
FRCSNG:         JSR     GETYP
                BCS     CSD            ; double: round it
                BEQ     @tm            ; a string can't be
                BMI     CSI            ; integer: float it
                RTS                    ; already single
@tm:            JMP     TMERR

; $CSD: double to single. The byte below the single's mantissa rounds it,
; with $40 set so an exact half rounds up rather than to even.
CSD:            LDA     #VT_SNG
                STA     VALTYP
                LDA     FACM1
                STA     FACSGN
                ORA     #$80           ; the understood 1
                STA     RBL
                LDA     FACLO
                STA     RDL
                LDA     FACLO+1
                STA     RDH
                LDA     DFACL+3
                ORA     #$40
                STA     RAH
                JMP     ROUNM

; $CSI: integer to single, keeping DX.
CSI:            LDA     RDL
                PHA
                LDA     RDH
                PHA
                LDA     FACLO
                STA     RDL
                LDA     FACLO+1
                STA     RDH
                JSR     FLT
                PLA
                STA     RDH
                PLA
                STA     RDL
                RTS

; $FD: force the FAC to double precision.
FRCDBL:         JSR     GETYP
                BCS     FC200          ; already double
                BEQ     FDTM
                BPL     CDS            ; single
                JSR     CSI            ; integer: float it first
CDS:            LDA     #VT_DBL
                STA     VALTYP
                STZ     DFACL          ; zero the low half
                STZ     DFACL+1
                STZ     DFACL+2
                STZ     DFACL+3
FC200:          RTS

FDTM:           JMP     TMERR

; $FI: force the FAC to integer, also returned in BX.
FRCINT:         JSR     GETYP
                BMI     @int
                BEQ     @tm
                BRA     CINC
@int:           LDA     FACLO
                STA     RBL
                LDA     FACLO+1
                STA     RBH
                RTS
@tm:            JMP     TMERR

; $CINC: a single (or the top of a double) to the nearest integer, halves
; away from zero; Overflow unless it fits in 16 bits.
CINC:           STZ     RBL            ; zero, if no integer part
                STZ     RBH
                LDA     FACEXP
                SEC
                SBC     #$80
                BCC     CXRET
                STA     RCH            ; the exponent, unbiased
                LDA     FACM1          ; BX = the mantissa's top 16 bits
                STA     RBH
                LDA     FACLO+1
                STA     RBL
                LDA     #16
                SEC
                SBC     RCH            ; bits to shift right
                BCC     OVRFLW         ; more than 16 bits
                BEQ     OVCHK          ; exactly 16: only -32768 fits
                TAX
                LDA     RBH
                STA     RAH            ; the sign
                ORA     #$80           ; the implied bit
                STA     RBH
@shift:         LSR     RBH
                ROR     RBL
                DEX
                BNE     @shift
                LDA     RBL            ; round, with the last bit shifted out
                ADC     #0
                STA     RBL
                LDA     RBH
                ADC     #0
                STA     RBH
                BVS     POSBOVER
                LDA     RAH
                BPL     CXRET
                SEC                    ; negative: NEG BX
                LDA     #0
                SBC     RBL
                STA     RBL
                LDA     #0
                SBC     RBH
                STA     RBH
CXRET:          LDA     RBL
                STA     FACLO
                LDA     RBH
                STA     FACLO+1
VALINT:         LDA     #VT_INT
                STA     VALTYP
                RTS

POSBOVER:       LDA     RAH            ; rounded up to $8000: -32768, or too big
                BMI     CXRET
                BRA     OVRFLW

OVCHK:          LDA     RBH            ; no shift: only $8000, and not rounding up
                CMP     #$80
                BNE     OVRFLW
                LDA     RBL
                BNE     OVRFLW
                LDA     FACLO
                BPL     CXRET
OVRFLW:         JMP     OVERR

; --- $FLT ---------------------------------------------------------------------

; $FLT: the signed integer in DX to a single in the FAC.
FLT:            STZ     RBL
                STZ     RBH
                STZ     RAH
                LDA     #$90           ; 2^16
                STA     FACEXP
                STZ     FACSGN
                LDA     RDH
                BPL     FLT10
                SEC                    ; NEG DX
                LDA     #0
                SBC     RDL
                STA     RDL
                LDA     #0
                SBC     RDH
                STA     RDH
                LDA     #$80
                STA     FACSGN
FLT10:          LDA     RDH            ; BL:DH:DL = DX:00
                STA     RBL
                LDA     RDL
                STA     RDH
                STZ     RDL
                LDA     #VT_SNG
                STA     VALTYP
                JMP     NORMS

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

; DMULT (MATH2.ASM 321, $FMULD), DDIV (MATH1.ASM 3441, DDIVFA).
DMULT:          JSR     FMULD
                RTS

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

; --- $FMULD: FAC = FAC * ARG, double (MATH2.ASM 322) -------------------------

; Knuth's algorithm M on 16-bit digits in the 8086; here a shift-and-add
; over the 56 bits of the FAC's mantissa. Both give the exact 112-bit
; product, of which the top 64 bits (FACX+7 .. FACM1) are kept and the rest
; becomes a sticky bit.
FMULD:          LDA     FACEXP
                BEQ     FMD10
                LDA     ARGEXP
                BNE     FMD20
                JMP     DZERO

FMD10:          RTS

FMD20:          LDA     ARGM1
                STA     RBL
                LDA     ARGEXP
                STA     RBH
                JSR     AEXPS          ; the exponent and sign; implied bits on
                LDA     FACEXP
                PHA
                LDA     FACSGN
                PHA
                LDA     RBL            ; the ARG's mantissa, unpacked
                STA     ARGM1
                LDA     RBH
                STA     ARGEXP
                JSR     SETDB          ; FAC to DBUFF+1, and zero the product
                LDX     #6             ; the multiplier: DBUFF+1..+7, in FACX+1..+7
@copy:          LDA     DBUFF+1,X
                STA     FACX+1,X
                DEX
                BPL     @copy
                LDA     #56
                STA     T0
@bit:           LDA     FACX+1         ; add the ARG in if the multiplier's bit is set
                LSR     A
                BCC     @shift
                LDX     #0
                LDY     #7
                CLC
@add:           LDA     DFACL,X
                ADC     ARGLO,X
                STA     DFACL,X
                INX
                DEY
                BNE     @add
@shift:         LDX     #13            ; shift the product and multiplier right
@ror:           ROR     FACX+1,X
                DEX
                BPL     @ror
                DEC     T0
                BNE     @bit
                LDX     #6             ; M5: a sticky bit for the low 7 bytes
@low:           LDA     FACX,X
                BNE     @sticky
                DEX
                BPL     @low
                BRA     M5AB
@sticky:        LDA     FACX+7
                ORA     #$20
                STA     FACX+7
M5AB:           LDA     FACM1          ; normalised already?
                TAX
                PLA
                STA     FACSGN
                PLA
                STA     FACEXP
                TXA
                BMI     M6
                ASL     FACX+7         ; no: one bit left
                LDX     #0
                LDY     #7
@rol:           ROL     DFACL,X
                INX
                DEY
                BNE     @rol
                JMP     ROUND

M6:             INC     FACEXP
                BEQ     @ovf
                JMP     ROUND
@ovf:           LDA     #1             ; the 8086's BX points at $DBUFF here:
                STA     RBH            ; not zero, so a signed infinity
                JMP     OVFLS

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

; --- $FOTAN, $FOTED: the decimal point and commas (MATH2.ASM 510) --------------

; With CH the digits before the point, counted down, and CL to the next
; comma. FBPTR is the output position. Z is set on return if a point or a
; comma was put in.
FOTAN:          DEC     RCH
                BPL     FTD05
                LDA     FBPTR          ; leading zeros: ".000"
                STA     DPADR
                LDA     FBPTR+1
                STA     DPADR+1
                LDA     #'.'
                STA     (FBPTR)
FTN10:          INCW    FBPTR
                LDA     #'0'
                STA     (FBPTR)
                INC     RCH
                BNE     FTN10
                INCW    FBPTR
                BRA     FTD15

FOTED:          DEC     RCH
FTD05:          BNE     FTD10
                LDA     #'.'
                STA     (FBPTR)
                LDA     FBPTR
                STA     DPADR
                LDA     FBPTR+1
                STA     DPADR+1
                INCW    FBPTR
FTD15:          STZ     RCL            ; XOR CX,CX, which sets Z
                STZ     RCH
                LDA     #0
                BRA     FTD20

FTD10:          DEC     RCL
                BNE     FTD20
                LDA     #','
                STA     (FBPTR)
                INCW    FBPTR
                LDA     #3
                STA     RCL
                LDA     #0             ; Z as the 8086 leaves it
FTD20:          PHP
                LDA     RCL
                STA     FMTCX
                LDA     RCH
                STA     FMTCX+1
                PLP
                RTS

; --- $FOTCV: the digits of a single or a double (MATH2.ASM 556) --------------

; After $FOTNV the FAC holds the digits as its integer part: round it to an
; integer (unless it is one), then a double's first 9 digits by 7-byte powers
; of ten ($FODTB), and a single's (or the double's rest) 3 by 24-bit powers
; of ten and the last 4 by $FCI4's 16-bit ones.
FOTCV:          JSR     GETYP
                BCS     FCVD
                JMP     FCV40

FCVD:           LDA     RCL            ; a double: save CX and the buffer
                PHA
                LDA     RCH
                PHA
                LDA     FBPTR
                PHA
                LDA     FBPTR+1
                PHA
                JSR     VMOVAF         ; the number to the ARG
                JSR     DINT
                JSR     DCMPA          ; already an integer?
                PHP
                JSR     MOVFA          ; the number back
                PLP
                BEQ     FCV05
                JSR     DADDH          ; no: add .5
FCV05:          LDA     #$B8           ; CL = -(the exponent - $B8)
                SEC
                SBC     FACEXP
                CLC                    ; $FTDNT: right-adjusted, not normalised
                JSR     FTDNT
                PLA
                STA     FBPTR+1
                PLA
                STA     FBPTR
                PLA
                STA     RCH
                PLA
                STA     RCL
                LDA     #<FODTB
                STA     RBP
                LDA     #>FODTB
                STA     RBP+1
                LDA     #9             ; 9 digits by double powers of ten
                STA     T3
FCV10:          JSR     FOTED
                LDA     #'0'-1
                STA     T1
FCV20:          INC     T1             ; DSUBI until it borrows
                JSR     DSUBI
                BCS     FCV20
                JSR     DADDI          ; one too many: add it back
                CLC                    ; and on to the next power of ten
                LDA     RBP
                ADC     #7
                STA     RBP
                BCC     :+
                INC     RBP+1
:               LDA     T1
                STA     (FBPTR)
                INCW    FBPTR
                DEC     T3
                BNE     FCV10
                LDA     DFACL          ; the rest, under 10^7, as a single's
                STA     FACLO          ; 24 bits
                LDA     DFACL+1
                STA     FACLO+1
                LDA     DFACL+2
                STA     FACM1
                LDA     DFACL+3
                STA     FACEXP
                JMP     FCV50

; DSUBI, DADDI: the 7-byte integer at RBP from, or to, DFACL. DSUBI's C is
; clear if it borrowed.
DSUBI:          LDA     #7
                STA     T2
                LDX     #0
                LDY     #0
                SEC
@s:             LDA     DFACL,X
                SBC     CPTR(RBP),Y
                STA     DFACL,X
                INX
                INY
                DEC     T2
                BNE     @s
                RTS

DADDI:          LDA     #7
                STA     T2
                LDX     #0
                LDY     #0
                CLC
@a:             LDA     DFACL,X
                ADC     CPTR(RBP),Y
                STA     DFACL,X
                INX
                INY
                DEC     T2
                BNE     @a
                RTS

; --- $FOTNV: bracket the number (MATH2.ASM 716) --------------------------------

; Multiply the FAC by powers of ten until its 7 significant digits are its
; integer part (into 10^6..10^7); a double then times 10^9, and once by .1
; if past HIDBL, for its 16. Returns the decimal exponent in A, with N and Z
; set by it; keeps CX and FBPTR.
FOTNV:          LDA     RCL
                PHA
                LDA     RCH
                PHA
                LDA     FBPTR
                PHA
                LDA     FBPTR+1
                PHA
                STZ     FOEXP
FNV10:          LDX     FACEXP         ; the bracket table: a power of ten
                LDA     CS FOTB,X
                BEQ     FNV20
                STA     RDL            ; DX = that power, signed
                LDX     #0
                ORA     #0
                BPL     :+
                DEX
:               STX     RDH
                SEC
                LDA     FOEXP          ; DI = DI - AX
                SBC     RDL
                STA     FOEXP
                JSR     MDPTEN
                BRA     FNV10

FNV20:          LDA     #<(DP06+4)     ; one more times 10 if below 10^6
                STA     PTR
                LDA     #>(DP06+4)
                STA     PTR+1
                PTRCODE
                JSR     COMPM
                BCC     FNV30
                JSR     MUL10
                DEC     FOEXP
FNV30:          JSR     GETYP          ; a double: 9 more digits
                BCC     FNV40
                LDA     #<DP09
                STA     PTR
                LDA     #>DP09
                STA     PTR+1
                PTRCODE
                JSR     MOVAC
                JSR     FMULD
                LDA     FOEXP
                SEC
                SBC     #9
                STA     FOEXP
                LDX     #7             ; too big to add .5 to?
@h:             LDA     CS HIDBL,X
                STA     DBUFF,X
                DEX
                BPL     @h
                LDX     #DBUFF
                JSR     DCMPM
                BEQ     FNV40
                BCS     FNV40
                JSR     DIV10          ; yes: a tenth, and the exponent up
                INC     FOEXP
FNV40:          PLA
                STA     FBPTR+1
                PLA
                STA     FBPTR
                PLA
                STA     RCH
                PLA
                STA     RCL
                LDA     FOEXP
                RTS

; --- $FOUT: free-format output (MATH2.ASM 789) --------------------------------

; S: the sign and a "0" in case the number is zero. Returns Z if it is.
; (CPU816: FOUTS, since S is the 65816's stack register to ca65.)
FOUTS:
                LDA     #<(FBUFF+1)
                STA     FBPTR
                LDA     #>(FBUFF+1)
                STA     FBPTR+1
                LDA     #' '
                STA     (FBPTR)
                JSR     SIGNS
                PHP
                BPL     FO20
                LDA     #'-'
                STA     (FBPTR)
                JSR     VNEG           ; work on the magnitude
FO20:           INCW    FBPTR
                LDA     #'0'
                STA     (FBPTR)
                PLP
                RTS

; $FOUT: the FAC as text in FBUFF; returns FBPTR at its start.
FOUT:           JSR     FOUTS
                BNE     FOUT2
                INCW    FBPTR
                LDA     #0
                STA     (FBPTR)
                LDA     #<(FBUFF+1)
                STA     FBPTR
                LDA     #>(FBUFF+1)
                STA     FBPTR+1
                RTS

FOUT2:          JSR     GETYP
                BPL     FO50
                STZ     RCL            ; CX = 7 digits before the point, no commas
                LDA     #7
                STA     RCH
                STZ     FMTAL
                STZ     FMTAH
                LDA     RCL
                STA     FMTCX
                LDA     RCH
                STA     FMTCX+1
                JSR     FOTCI
                JMP     FOTZS

FO50:           JMP     FOFMT

; --- $DINT, $FTDNT: INT of a double (MATH2.ASM 855) -----------------------------

; As $INT: the mantissa shifted right until the point is at its end, a
; negative number less one before and plus one after, then normalised.
; $FTDNT is $FOTCV's entry, with A the shift and C clear: it leaves the
; integer right-adjusted in the 7 bytes, not normalised. A zero exponent is
; left alone (the mantissa may be anything).
DINT:           LDA     FACEXP
                SEC
                SBC     #$B8
                BCS     DNT20          ; no fraction bits
                EOR     #$FF           ; NEG CL
                INC     A
                SEC                    ; normalise after
FTDNT:          PHP
                STA     T0
                LDA     FACEXP
                BNE     DINTNZ
                PLP
                RTS

DINTNZ:         LDA     FACM1          ; the sign, for $NORMD
                STA     FACSGN
                ORA     #$80           ; the hidden 1
                STA     FACM1
                LDA     #$B8           ; the exponent after the shift
                STA     FACEXP
                BIT     FACSGN
                BPL     DNT10
                JSR     DINTA
DNT10:          LDA     T0             ; $SHRD: the 7 bytes and the overflow
                CMP     #8             ; byte right by CL: whole bytes first
                BCC     DNT12          ; (what falls out isn't kept)
                SBC     #8
                STA     T0
                LDX     #0
@mv:            LDA     DFACL,X
                STA     FACX+7,X
                INX
                CPX     #7
                BNE     @mv
                STZ     FACM1
                BRA     DNT10

DNT12:          TAY
                BEQ     DNT14
@bit:           LSR     FACM1
                LDX     #5
@ror:           ROR     DFACL,X
                DEX
                BPL     @ror
                ROR     FACX+7
                DEY
                BNE     @bit
DNT14:          BIT     FACSGN
                BPL     DNT15
                JSR     ADD1D
DNT15:          STZ     FACX+7         ; zero the overflow byte
                PLP
                BCC     DNT20          ; $FOTCV's call: done
                JMP     NORMD

DNT20:          RTS

; DINTA: the mantissa less 1 (its top bit keeps it off the exponent).
; ADD1D: plus 1.
DINTA:          LDX     #0
@d:             LDA     DFACL,X
                DEC     DFACL,X
                CMP     #0
                BNE     @r
                INX
                BRA     @d
@r:             RTS

ADD1D:          LDX     #0
@i:             INC     DFACL,X
                BNE     @r
                INX
                BRA     @i
@r:             RTS

; --- $INT: INT() of a single ------------------------------------------------

; Shift the mantissa right until the binary point is at its end, rounding
; towards minus infinity (a negative number is decremented first and
; incremented after), then normalise. $QINT leaves the integer in BL:DX,
; two's complement, instead.
INT:            LDA     FACEXP
                SEC
                SBC     #$98
                BCS     INT20          ; no fraction bits: already an integer
                EOR     #$FF           ; NEG CL
                INC     A
                STA     RCL
                LDA     #$80           ; not a QINT call
                STA     T7
QINTX:          LDA     FACLO
                STA     RDL
                LDA     FACLO+1
                STA     RDH
                LDA     FACM1
                STA     RBL
                LDA     FACEXP
                STA     RBH
                BNE     QINTNZ
                STZ     RBL            ; zero, whatever the mantissa holds
                STZ     RDL
                STZ     RDH
INT20:          RTS

QINTNZ:         LDA     RBL
                STA     FACSGN         ; the sign, for $NORMS
                ORA     #$80           ; the hidden 1
                STA     RBL
                LDA     #$98
                STA     FACEXP
                BIT     FACSGN
                BPL     INT10
                LDA     RDL            ; negative: subtract 1 first
                SEC
                SBC     #1
                STA     RDL
                LDA     RDH
                SBC     #0
                STA     RDH
                LDA     RBL
                SBC     #0
                STA     RBL
INT10:          LDX     RCL
                BEQ     INT12
INT11:          LSR     RBL
                ROR     RDH
                ROR     RDL
                DEX
                BNE     INT11
INT12:          BIT     FACSGN         ; and add it back
                BPL     INT15
                INC     RDL
                BNE     INT15
                INC     RDH
                BNE     INT15
                INC     RBL
INT15:          BIT     T7
                BPL     INT25
                STZ     RAH
                JMP     NORMS

INT25:          BIT     FACSGN         ; QINT: NGBLDX
                BPL     INT30
                SEC
                LDA     #0
                SBC     RDL
                STA     RDL
                LDA     #0
                SBC     RDH
                STA     RDH
                LDA     #0
                SBC     RBL
                STA     RBL
INT30:          RTS

QINT:           LDA     #$98
                SEC
                SBC     FACEXP
                STA     RCL
                STZ     T7             ; a QINT call
                JMP     QINTX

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

; --- $LOG (MATH2.ASM 1009) ---------------------------------------------------------

; FC error unless positive; LOG(1) = 0. The mantissa as x in .5..1:
; P(x)/Q(x) is its log to base 2, plus the exponent, times LN(2).
LOG:            JSR     SIGNS
                BEQ     LG100
                BPL     LOG05
LG100:          JMP     FCERR

LOG05:          LDBX    $00, $00, $00, $81 ; 1.0?
                JSR     FCOMP
                BNE     LOG10
                STZ     FACLO
                STZ     FACLO+1
                STZ     FACM1
                STZ     FACEXP
                RTS

LOG10:          LDA     FACEXP         ; the exponent, unbiased
                SEC
                SBC     #$80
                PHA
                LDA     #$80
                STA     FACEXP
                JSR     PUSHF          ; x
                LDA     #<LOGP
                LDX     #>LOGP
                JSR     POLY
                JSR     POPR           ; x
                JSR     PUSHF          ; P(x)
                JSR     MOVFR
                LDA     #<LOGQ
                LDX     #>LOGQ
                JSR     POLY
                JSR     POPR           ; P(x)
                JSR     FDIVS          ; P(x)/Q(x)
                PLA                    ; DX = the exponent (CBW)
                STA     RDL
                LDX     #0
                CMP     #$80
                BCC     :+
                DEX
:               STX     RDH
                JSR     PUSHF
                JSR     FLT
                JSR     POPR
                JSR     FADDS
MLLN2:          LDBX    $18, $72, $31, $80 ; LN(2)
                JMP     FMULS

; --- $NORMD: normalise a double, then round (MATH2.ASM 1064) -------------------

; Shift the 7 bytes and the overflow byte left until the top bit is set: a
; byte at a time while the top byte is zero, else a bit. At most 57 bits
; (DL): more, or the exponent run out, is zero.
NORMD:          LDA     #57
                STA     T0             ; DL
NORD30:         LDA     FACM1
                BMI     NORD40         ; normalised
                BEQ     NORD60
                ASL     FACX+7         ; a bit left
                LDX     #0
                LDY     #7
@rol:           ROL     DFACL,X
                INX
                DEY
                BNE     @rol
                DEC     FACEXP
                BEQ     NORD50
                DEC     T0
                BEQ     NORD50
                BRA     NORD30

NORD60:         LDA     FACEXP         ; the top byte is zero: a byte left
                SEC
                SBC     #8
                STA     FACEXP
                BCC     NORD50
                BEQ     NORD50
                LDA     T0
                SEC
                SBC     #8
                STA     T0
                BCC     NORD50
                BEQ     NORD50
                LDX     #6
@mv:            LDA     FACX+7,X
                STA     DFACL,X
                DEX
                BPL     @mv
                STZ     FACX+7
                BRA     NORD30

NORD40:         JMP     ROUND

NORD50:         JMP     DZERO

; --- $NORMS: normalise BL:DX:AH, then round ----------------------------------

NORMS:          LDA     FACEXP
                STA     RBH
                LDA     #4
                STA     RCL
NOR10:          LDA     RBL
                BMI     NOR20
                BNE     NOR15
                LDA     RBH            ; a zero byte: move a byte at a time
                SEC
                SBC     #8
                BCC     NOR17
                BEQ     NOR17
                STA     RBH
                LDA     RDH
                STA     RBL
                LDA     RDL
                STA     RDH
                LDA     RAH
                STA     RDL
                STZ     RAH
                DEC     RCL
                BNE     NOR10
                BRA     NOR17          ; all zero

NOR15:          ASL     RAH
                ROL     RDL
                ROL     RDH
                ROL     RBL
                DEC     RBH
                BNE     NOR10
NOR17:          JMP     ZERO

NOR20:          LDA     RBH
                STA     FACEXP
                ; falls into ROUNS

; --- $ROUNS: round BL:DX by AH and pack the FAC -------------------------------

ROUNS:          LDA     RAH
                AND     #$E0           ; the guard, round and sticky bits
                BRA     ROUNM1

ROUNM:          LDA     RAH
ROUNM1:         CLC
                ADC     #$80
                BCC     PAKSP
                TAX                    ; zero: exactly a half, round to even
                INC     RDL
                BNE     TSTEVN
                INC     RDH
                BNE     TSTEVN
                INC     RBL            ; a carry out of DX: even already
                BNE     PAKSP
                LDA     #$80           ; out of BL too: STC / RCR BL
                STA     RBL
                INC     FACEXP
                BNE     PAKSP
                JMP     OVFLS

TSTEVN:         TXA
                BNE     PAKSP
                LDA     RDL
                AND     #$FE
                STA     RDL
PAKSP:          LDA     RDL
                STA     FACLO
                LDA     RDH
                STA     FACLO+1
                LDA     RBL
                AND     #$7F
                BIT     FACSGN
                BPL     :+
                ORA     #$80
:               STA     FACM1
                RTS

; --- $POLY, $POLYX (MATH2.ASM 1167) ------------------------------------------------

; $POLY: the polynomial at A (low), X (high) in x, the FAC: the coefficient
; count, then each, the highest first. $POLYX: x * P(x^2).
POLYX:          PHA
                PHX
                JSR     PUSHF          ; x
                JSR     MOVRF
                JSR     FMULS          ; x^2
                PLX
                PLA
                JSR     POLY
                JSR     POPR           ; x
                JMP     FMULS

POLY:           STA     PCP
                STX     PCP+1
                LDA     CPTR(PCP)          ; the count
                STA     PCN
                INCW    PCP
                LDX     #3             ; x
@x:             LDA     FACLO,X
                STA     PX,X
                DEX
                BPL     @x
                JSR     PCOEF          ; the first coefficient to the FAC
                JSR     MOVFR
POL10:          DEC     PCN
                BEQ     POL30
                LDX     #3             ; times x
@m:             LDA     PX,X
                STA     RDL,X
                DEX
                BPL     @m
                JSR     FMULS
                JSR     PCOEF          ; plus the next
                JSR     FADDS
                BRA     POL10

POL30:          RTS

PCOEF:          LDY     #0             ; BXDX = the coefficient at PCP
                LDX     #0
@c:             LDA     CPTR(PCP),Y
                STA     RDL,X
                INY
                INX
                CPX     #4
                BNE     @c
                CLC
                LDA     PCP
                ADC     #4
                STA     PCP
                BCC     :+
                INC     PCP+1
:               RTS

; --- $PUF: a single or a double (MATH2.ASM 1262) ------------------------------------

; FBPTR at FBUFF+2. E format is $PUFE's. Fixed: 10^16 and more is $FOUT's
; free format with a "%" before it (OO-1: and the number's sign, which the
; source loses: FOUT is given the magnitude). Else $FOTNV brackets the digits into the
; integer part, A the exponent that undoes it: positive or zero, the digits
; are all before the point (zeros first if the field wants them, the
; exponent's zeros after them, by $FOTZC, with the commas); negative, the
; number is divided by ten until the digits after the point are as many as
; the field has, so that $FOTCV's rounding rounds at the field's last digit,
; and the zeros before and after them are the field's. $PUFXE fits it.
PUF:            LDA     FBPTR          ; PUSH BX
                PHA
                LDA     FBPTR+1
                PHA
                LDA     FMTAL
                LSR     A              ; E format?
                BCC     PUF10
                JMP     PUFE

PUF10:          LDA     #<(DP00+16*8)  ; $DP16: 10^16
                STA     PTR
                LDA     #>(DP00+16*8)
                STA     PTR+1
                PTRCODE
                JSR     PUCMP          ; less: C set
                BCS     PUF30
                PLA                    ; POP BX
                STA     FBPTR+1
                PLA
                STA     FBPTR
                LDA     FBUFF+1        ; OO-1: the sign PUFOUT put there kept
                PHA                    ; (the IBM manual's p. 272; FOUT's is the
                JSR     FOUT           ; magnitude's): free format, FBPTR at FBUFF+1
                PLA
                STA     FBUFF+1
                DECW    FBPTR
                LDA     #'%'           ; and the overflow mark before it
                STA     (FBPTR)
                RTS

PUF30:          JSR     GETYP          ; CH: the printable digits
                LDA     #16            ; a double's 16
                BCS     PUF40
                LDA     #7             ; a single's 7
PUF40:          STA     RCH
                JSR     SIGNS          ; zero: A = 0, and no $FOTNV
                BEQ     PUF50
                JSR     FOTNV          ; A: the exponent, N if negative
PUF50:          TAX
                PLA                    ; POP BX
                STA     FBPTR+1
                PLA
                STA     FBPTR
                TXA
                BMI     PUF80          ; digits after the point
                STA     RDL            ; DL: the exponent
                CLC
                ADC     RCH            ; the places the digits need, less the
                SEC                    ; field's: zeros if negative
                SBC     FMTCX+1
                BPL     PUF60
                EOR     #$FF           ; NEG
                INC     A
                JSR     FOTZ
PUF60:          STZ     RCL            ; no zeros made
                JSR     DPCOM
                LDA     FMTCX+1        ; PUSH $FMTCX
                PHA
                LDA     FMTCX
                PHA
                LDA     RDH            ; PUSH DX
                PHA
                LDA     RDL
                PHA
                JSR     FOTCV          ; the printable digits
                PLA                    ; POP DX
                STA     RDL
                PLA
                STA     RDH
                PLA                    ; POP $FMTCX
                STA     FMTCX
                PLA
                STA     FMTCX+1
                PHA                    ; PUSH $FMTCX
                LDA     FMTCX
                PHA
                LDA     RDL            ; the exponent's zeros before the point,
                BEQ     PUF70          ; with its commas, then the point
                JSR     FOTZC
                JSR     FOTED
PUF70:          PLA                    ; POP $FMTCX
                STA     FMTCX
                PLA
                STA     FMTCX+1
                PHA                    ; PUSH $FMTCX
                LDA     FMTCX          ; AL: the places after the point
                PHA
                JMP     PUIZ

PUF80:          STA     RDL            ; DL: the exponent, negative
                LDA     FMTCX          ; the digits wanted after the point
                BEQ     PUF90          ; (the point counted in FMTCX)
                DEC     A
PUF90:          STA     RDH            ; DH
                CLC
                ADC     RDL            ; less those there are
                STA     RCL            ; CL: minus the digits to shift off
                BMI     PUF100
                LDA     #0             ; all the digits wanted: none shifted
                STA     RCL
                BRA     PUF110

PUF100:         PHA                    ; PUSH AX, CX, DX (BX: $DIV10 keeps FBPTR)
                LDA     RCL
                PHA
                LDA     RCH
                PHA
                LDA     RDL
                PHA
                LDA     RDH
                PHA
                JSR     DIV10          ; a digit shifted off
                PLA                    ; POP DX, CX, AX
                STA     RDH
                PLA
                STA     RDL
                PLA
                STA     RCH
                PLA
                STA     RCL
                PLA
                INC     A
                BMI     PUF100
                ; (MOV AH,CL: AH isn't used after)
PUF110:         LDA     RDL            ; the exponent, less the zeros made,
                SEC                    ; plus the digits: negative, no digits
                SBC     RCL            ; before the point
                CLC
                ADC     RCH
                BPL     PUF120
                LDA     FMTCX+1        ; the field's zeros before the point
                JSR     FOTZ
                LDA     #'.'
                STA     (FBPTR)
                LDA     FBPTR          ; for $FOTED and $PUFXE
                STA     DPADR
                LDA     FBPTR+1
                STA     DPADR+1
                INCW    FBPTR
                STZ     RCL            ; no commas
                LDA     RDH            ; zeros after the point, before the
                SEC                    ; digits $FOTCV puts in
                SBC     RCH
                JSR     FOTZ
                STZ     RCL            ; XOR CX,CX: no point, no commas
                STZ     RCH
                LDA     RDH            ; PUSH DX
                PHA
                LDA     RDL
                PHA
                LDA     FMTCX+1        ; PUSH $FMTCX
                PHA
                LDA     FMTCX
                PHA
                BRA     PUF140

PUF120:         LDA     RDH            ; PUSH DX
                PHA
                LDA     RDL
                PHA
                LDA     FMTCX+1        ; PUSH $FMTCX
                PHA
                LDA     FMTCX
                PHA
                LDA     FMTCX+1        ; zeros before the digits: the places
                SEC                    ; wanted less (the printable digits,
                SBC     RCH            ; plus the exponent, less the zeros
                SEC                    ; made)
                SBC     RDL
                CLC
                ADC     RCL
                BMI     PUF130
                JSR     FOTZ
PUF130:         JSR     DPCOM
PUF140:         LDA     FMTCX+1        ; PUSH $FMTCX
                PHA
                LDA     FMTCX
                PHA
                JSR     FOTCV          ; the digits, with the point and commas
                PLA                    ; POP $FMTCX
                STA     FMTCX
                PLA
                STA     FMTCX+1
                PLA                    ; POP AX: the places after the point
                STA     RAL
                PLA
                STA     RAH
                PLA                    ; POP DX
                STA     RDL
                PLA
                STA     RDH
                LDA     FMTCX          ; no places after the point: back to
                BNE     PUF150         ; the point, which goes
                LDA     DPADR
                STA     FBPTR
                LDA     DPADR+1
                STA     FBPTR+1
                JMP     PUFXE

PUF150:         LDA     RAL            ; trailing zeros: the places after the
                CLC                    ; point (and the point), less the
                ADC     RDL            ; digits there are
                DEC     A
                BMI     PUF160
                JSR     FOTZ
PUF160:         JMP     PUFXE

; PUCMP: $MOVBF and $VCOMP, or $MOVBS and $COMPM: the FAC against the power
; of ten at PTR (a double of dmath.s's table), by the FAC's type: a single
; against its high 4 bytes, a double against the 8 copied to DBUFF, there
; being no code segment. As $FCOMP: C set if the FAC is less, N with it.
PUCMP:          JSR     GETYP
                BCS     @dbl
                CLC
                LDA     PTR
                ADC     #4
                STA     PTR
                BCC     :+
                INC     PTR+1
:               JMP     COMPM
@dbl:           LDY     #7
                LDX     #7
@m:             LDA     (PTR),Y
                STA     DBUFF,X
                DEY
                DEX
                BPL     @m
                LDX     #DBUFF
                JMP     DCMPM

; --- DPCOM: the point's and the commas' counts (MATH2.ASM 1500) -------------------

; CH = the printable digits (CH), plus the exponent (DL), less the zeros
; made (CL), plus one for the sign: $FOTED's count to the point. CL = that
; count mod 3 (3 for 0) to the first comma, or 0 without commas.
DPCOM:          LDA     RCH
                CLC
                ADC     RDL
                SEC
                SBC     RCL
                INC     A
                STA     RCH
DPC10:          SEC                    ; less 3 while greater than 0, signed
                SBC     #3
                BEQ     @le            ; (JG)
                BVS     @v
                BPL     DPC10
                BRA     @le
@v:             BMI     DPC10
@le:            CLC
                ADC     #3
                STA     RCL
                LDA     FMTAL
                AND     #$40           ; commas?
                BNE     DPC20
                STA     RCL            ; no: the count 0
DPC20:          RTS

; --- PUFOUT, $PUFOT: PRINT USING's number (MATH2.ASM 1551) ------------------------

; The number in the FAC as its field says: A the format's flags, RCH the
; places before the point and RCL those after it (the point included):
;
;   bit 7  PRINT USING (set by PRINUS; nothing here tests it)
;       6  commas between the integer part's groups of three
;       5  the leading spaces filled with "*"
;       4  a floating "$"
;       3  "+" for a positive number's sign, not a space
;       2  the sign after the number
;       0  E format (bit 6 then ignored)
;
; FMTAL keeps the flags and FMTAH the comma count (3, or 0 without commas):
; the 8086's $FMTAX. FMTCX keeps CX. Returns FBPTR at the text, zero-ended,
; in FBUFF. FBUFF+1 is the sign's place, the digits from FBUFF+2.
PUFOUT:
PUFOT:          STA     FMTAL
                AND     #$40           ; commas?
                BEQ     PFO05          ; no: AH = 0 (and A is)
                LDA     #3
PFO05:          STA     FMTAH
                LDA     RCL
                STA     FMTCX
                LDA     RCH
                STA     FMTCX+1
                LDA     #<(FBUFF+1)
                STA     FBPTR
                LDA     #>(FBUFF+1)
                STA     FBPTR+1
                LDA     #' '           ; the sign's place
                STA     (FBPTR)
                LDA     FMTAL
                AND     #$08           ; "+" wanted?
                BEQ     PFO10
                LDA     #'+'
                STA     (FBPTR)
PFO10:          JSR     SIGNS
                BPL     PFO20
                LDA     #'-'
                STA     (FBPTR)
                JSR     VNEG           ; the magnitude from here on
PFO20:          INCW    FBPTR
                LDA     #'0'           ; in case the number is zero
                STA     (FBPTR)
                LDA     FMTCX          ; MOV CX,$FMTCX
                STA     RCL
                LDA     FMTCX+1
                STA     RCH
                JSR     GETYP
                BMI     PFO40          ; an integer
                JMP     PUF

PFO40:          JMP     PUI

; --- $PUI: an integer (MATH2.ASM 1615) -----------------------------------------------

; $FOTCI's 5 digits with the point after them (CH 6) and its commas (CL the
; count, FMTAH), any leading zeros the field wants first; in E format, as a
; single by $PUFE. $PUIZ: the point dropped if none is wanted (A, the places
; after it, 0), or zeros after it; FMTCX popped back; then $PUFXE.
PUI:            LDA     FMTAH          ; CL: $FOTCI's commas
                STA     RCL
                LDA     #6             ; CH: at most 5 digits before the point
                STA     RCH
                LDA     FMTCX          ; DX = $FMTCX
                STA     RDL
                LDA     FMTCX+1
                STA     RDH
                LDA     FMTAL
                LSR     A              ; E format?
                BCC     PI10
                LDA     FBPTR          ; PUSH BX, for $PUFE
                PHA
                LDA     FBPTR+1
                PHA
                JSR     CSI            ; (the 6502's $CSI keeps DX itself)
                JMP     PUFE

PI10:           LDA     RDH            ; more than 5 places before the point:
                SEC                    ; zeros for the rest
                SBC     #5
                BMI     PI20
                JSR     FOTZ
PI20:           LDA     RDH            ; PUSH DX
                PHA
                LDA     RDL
                PHA
                JSR     FOTCI
                PLA                    ; POP AX: the places after the point
                PHA                    ; PUSH AX
PUIZ:           CMP     #0             ; none: the point dropped
                BNE     PI30
                DECW    FBPTR
                LDA     #0
PI30:           DEC     A              ; zeros after the point?
                BMI     PI40
                JSR     FOTZ
                LDA     #0             ; the end again
                STA     (FBPTR)
PI40:           PLA                    ; POP $FMTCX
                STA     FMTCX
                PLA
                STA     FMTCX+1
                JMP     PUFXE

; --- $RND (MATH2.ASM 1675) ---------------------------------------------------------

; RND(0) repeats the last; a negative argument reseeds from its own bytes;
; then RNDX = (RNDX * 214013 + 2531011) MOD 2^24, the result RNDX / 2^24. The
; 8086 multiplies by MUL in three partial products; here a shift and add,
; the same 24 bits.
RND:            JSR     SIGNS
                BNE     :+
                JMP     OLDRN
:               BPL     RND10
                LDA     FACLO          ; reseed
                STA     RNDX
                LDA     FACLO+1
                STA     RNDX+1
                LDA     FACM1
                STA     RNDX+2
RND10:          STZ     T0             ; T2:T1:T0 the product
                STZ     T1
                STZ     T2
                LDA     #<214013       ; T5:T4:T3 = A, shifted left
                STA     T3
                LDA     #>214013
                STA     T4
                LDA     #^214013
                STA     T5
                LDA     RNDX           ; RAL RAH RCL: RNDX, shifted right
                STA     RAL
                LDA     RNDX+1
                STA     RAH
                LDA     RNDX+2
                STA     RCL
                LDX     #24
@b:             LSR     RCL
                ROR     RAH
                ROR     RAL
                BCC     @s
                CLC
                LDA     T0
                ADC     T3
                STA     T0
                LDA     T1
                ADC     T4
                STA     T1
                LDA     T2
                ADC     T5
                STA     T2
@s:             ASL     T3
                ROL     T4
                ROL     T5
                DEX
                BNE     @b
                CLC                    ; plus C
                LDA     T0
                ADC     #<2531011
                STA     RNDX
                STA     RDL
                LDA     T1
                ADC     #>2531011
                STA     RNDX+1
                STA     RDH
                LDA     T2
                ADC     #^2531011
                STA     RNDX+2
                STA     RBL
                STZ     RAH
                STZ     FACSGN         ; positive, under 1
                LDA     #$80
                STA     FACEXP
                LDA     #VT_SNG
                STA     VALTYP
                JMP     NORMS

OLDRN:          LDA     RNDX           ; the last one again
                STA     RDL
                LDA     RNDX+1
                STA     RDH
                LDA     RNDX+2
                STA     RBL
                STZ     RAH
                LDA     #$80
                STA     FACEXP
                STZ     FACSGN
                JMP     NORMS

; --- $ROUND, $ROUNX: round a double and pack its sign (MATH2.ASM 1739) -------

ROUND:          CLC                    ; $80 to the overflow byte's word
                LDA     FACX+7
                ADC     #$80
                STA     FACX+7
                LDA     DFACL
                ADC     #0
                STA     DFACL
                BCC     RDD20
                LDX     #0             ; carry up through the mantissa's words
@up:            INC     DFACL+1,X
                BNE     RDD20
                INX
                CPX     #6
                BNE     @up
                INC     FACEXP         ; out of the top: 1.0 at the next exponent
                BEQ     RDD30
                LDA     #$80
                STA     FACM1
RDD20:          LDA     FACX+7         ; exactly a half: make it even
                BNE     ROUNX
                LDA     DFACL
                AND     #$FE
                STA     DFACL
ROUNX:          LDA     FACM1
                AND     #$7F
                BIT     FACSGN
                BPL     :+
                ORA     #$80
:               STA     FACM1
                RTS

RDD30:          LDA     #1             ; BX is an address in the 8086: signed
                STA     RBH
                JMP     OVFLS

; --- $SIGD: count the zero digits at the right of the FAC (MATH2.ASM 1827) ---

; For each zero digit found at the right of the bracketed FAC, CL goes up by
; one. Keeps the FAC.
SIGD:           LDA     RCH
                PHA
                LDA     RCL
                PHA
                JSR     VPSHF
                PLA
                STA     RCL
                PHA
                JSR     GETYP          ; already an integer? then no .5
                BCC     SI31
                LDA     FACEXP
                SEC
                SBC     #$B8
                BPL     SI20
                BRA     SI32

SI31:           LDA     FACEXP
                SEC
                SBC     #$98
                BPL     SI20
SI32:           JSR     VADDH
                JSR     VINT
SI20:           LDX     #ZLO           ; Z = INT(FAC+.5)
                JSR     VMVMF
                PLA
                STA     RCL
SI30:           LDA     RCL
                PHA
                LDX     #ZLO           ; Z1 = Z
                LDY     #Z1LO
                JSR     VMOVM
                LDX     #ZLO           ; FAC = Z
                JSR     VMVFM
                JSR     DIV10
                JSR     VINT           ; FAC = INT(Z/10)
                LDX     #ZLO
                JSR     VMVMF          ; Z = INT(Z/10)
                JSR     MUL10          ; FAC = INT(Z/10)*10
                LDX     #Z1LO
                JSR     VCMPM          ; = Z1?
                TAX
                PLA
                STA     RCL
                TXA
                BNE     SI40
                INC     RCL
                BRA     SI30

SI40:           JSR     VPOPF          ; the FAC back
                PLA
                STA     RCH
                RTS
