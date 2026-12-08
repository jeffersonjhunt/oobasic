; GWEVAL.ASM @@HEADER@@ pieces: p3/gweval.s, res/gweval.s

.include "OOBASIC.INC"

.export CONINT, DEF, DOCNVF, EVAL, FRMCHK, FRMEQL, FRMEVL, FRMPRN, GETBYT, GETIN2, GIVDBL, GTBYTC, INTDIV
.export INTFR2, ISMID, LABBCK, MAKUPL, MAKUPS, OCTCNS, PARCHK, RETVAR, SNGFLT, TSTOP, USRTAB
.import B_CSRLNP, B_POINTP, B_SCRNFP, CAT, CHKSTR, CHRGTR, CONFAC, CONIA, CONSIH, CRDO, DATA, DBLDSP, DSCTMP
.import ERROR, EVALX, FCERR, FDIVT, FIN, FIXINP, FLGSCN, FPWRQ, FRCDBL, FRCINT, FRCSNG, FRCTBL, FREFAC, FRMQNT
.import FUNACT, FUNDSP, GETPTR, GETSTK, GETYP, IDIV, IMOD, INEG2, INKEY, INSTR, INTDSP, ISLET2, LETCN4, LHSMID
.import MAKINT, MOERR, MOVFR, MOVRF, OPTAB, OVERR, PARM1, POPR, PRMLEN, PRMLN2, PRMSTK, PRODIR, PTRGET, PTRGT2
.import PTRGTN, PUSHF, PUTTMP, RELBIT, RNDMON, SAVSEG, SCRMOD, SNERR, SNGDSP, SPOP, SPOPA, SPUSH, SPUSHA
.import STRCMP, STRCPY, STRLTI, STRNGS, SUBFLG, SYNCHR, TMERR, UFERR, VARPT2, VFAC, VMOVAF, VMOVE, VMOVFM
.import VNEG

ERRID           = 12                   ; Illegal direct
GETYPR          = GETYP                ; the 8086 has a copy of $GETYP here

.code

;@@ res/gweval.s
; GWEVAL.ASM, translated: the formula evaluator (README.md):
;
;   FRMEVL LPOPER RETAOP   operator precedence, the operands stacked
;   APPLOP                 the types matched, then the operator dispatched
;   EVAL                   a constant, a variable, a function, "(", -, NOT
;   ISFUN                  function dispatch
;   DOCMP NOTER DANDOR     relational, NOT, AND OR XOR EQV IMP MOD \
;   DOCNVF                 force a value to a type
;   GETBYT CONINT GETIN2   a byte or an integer from a formula
;   VARPTR GIVDBL          a variable's address; BX - DX as a number
;   MAKUPL MAKUPS          a character in capitals (step I1)
;   OCTCNS                 &O and &H: CRUNCH's, VAL's and INPUT's (step I1)
;   ISMID                  MID$ = as a statement (step I1), to P3's LHSMID
;
; Strings take BISTRS.ASM's routines (res/bistrs.s): a literal (STRLTI), "+"
; (CAT), the relations (STRCMP), INSTR. INKEY$ is the OEM's (res/oem.s).
; STRING$ and VARPTR$ are P3's (7b step a2), through res/far3.s's stubs;
; INPUT$ P4's (7c), through res/far4.s's.
; Left out (stubs): USR, FN; the extended functions (res/ibmres.s's EVALX)
; give Advanced Feature.
;
; The 8086 keeps each pending operator's entry on its stack: the address to
; go on at (RETAOP), the left operand, the operator and its type, and the
; addresses of APPLOP or DOCMP to apply it, interleaved. Here the addresses
; go on the 6502's stack and the data on the BASIC stack, in the same order,
; so each comes off where the 8086's does.
;@@

; --- FRMEVL ----------------------------------------------------------------------

FRMEQL:         JSR     SYNCHR         ; "=" then a formula
                .byte   EQULTK
                BRA     FRMEVL

FRMPRN:         JSR     SYNCHR         ; "(" then a formula
                .byte   '('
FRMEVL:         DECW    TXTPTR
FRMCHK:         LDA     #0             ; the dummy precedence
LPOPER:         JSR     SPUSHA         ; the precedence
                LDA     #1
                JSR     GETSTK
                JSR     EVAL
                STZ     FLGOVC
TSTOP:          LDA     TXTPTR
                STA     TEMP2
                LDA     TXTPTR+1
                STA     TEMP2+1
RETAOP:         LDA     TEMP2          ; an operator applied: back to the text
                STA     TXTPTR
                LDA     TEMP2+1
                STA     TXTPTR+1
                JSR     SPOPA          ; the old operator's precedence
                STA     RCH
NOTSTV:         LDA     TXTPTR
                STA     TEMP3
                LDA     TXTPTR+1
                STA     TEMP3+1
                LDA     (TXTPTR)
                CMP     #GREATK        ; an operator?
                BCS     :+
                RTS                    ; no: apply what's pending, or done
:               CMP     #LESSTK+1
                BCS     :+
                JMP     DORELS
:               SEC
                SBC     #PLUSTK
                STA     RDL            ; the operator
                BNE     NTPLUS
                LDA     VALTYP         ; + on a string
                CMP     #VT_STR
                BNE     :+
                JMP     CAT
:               LDA     RDL
NTPLUS:         CMP     #LSTOPK
                BCC     :+
                RTS
:               TAX
                LDA     CS OPTAB,X
                STA     RDH            ; its precedence
                LDA     RCH
                CMP     RDH
                BCC     :+
                RTS                    ; the old one first
:               LDA     RCH
                JSR     SPUSHA
                PUSHRET RETAOP
                LDA     RDH
                CMP     #127           ; ^
                BEQ     EXPSTK
                CMP     #81            ; AND OR XOR EQV IMP
                BCC     ANDORD
                AND     #$FE
                CMP     #122           ; MOD \
                BEQ     ANDORD
NUMREL:         LDA     VALTYP         ; the left operand, by type
                CMP     #VT_STR
                BNE     :+
                JMP     TMERR
:               JSR     VFAC
                LDA     VALTYP
                JSR     SPUSH
VPUSHD:         LDA     RDL            ; the operator, and the operand's type
                JSR     SPUSHA
                LDA     VALTYP
                JSR     SPUSHA
                PUSHRET APPLOP
FINTMP:         LDA     TEMP3
                STA     TXTPTR
                LDA     TEMP3+1
                STA     TXTPTR+1
                LDA     RDH
                JMP     LPOPER

EXPSTK:         JSR     FRCSNG         ; ^ works in single precision
                JSR     PUSHF
                PUSHRET FPWRQ
                LDA     #127
                STA     RDH
                JMP     FINTMP

ANDORD:         LDA     RDH            ; AND OR MOD \: integers
                PHA
                JSR     FRCINT
                PLA
                STA     RDH
                LDX     #RBL
                LDA     #2
                JSR     SPUSH
                PUSHRET DANDOR
                JMP     FINTMP

DORELS:         STZ     RDH            ; the relations seen: > = <
LOPREL:         SEC
                SBC     #GREATK
                BCC     FINREL
                CMP     #NMREL
                BCS     FINREL
                TAX
                LDA     CS RELBIT,X    ; 1, 2, 4
                EOR     RDH
                CMP     RDH
                BCS     :+
                JMP     SNERR          ; the same one twice
:               STA     RDH
                LDA     TXTPTR
                STA     TEMP3
                LDA     TXTPTR+1
                STA     TEMP3+1
                JSR     CHRGTR
                BRA     LOPREL

FINREL:         LDA     RCH
                CMP     #100
                BCC     :+
                RTS
:               JSR     SPUSHA         ; the old precedence
                LDA     RDH
                JSR     SPUSHA         ; the relations
                LDA     #100
                STA     RDH
                LDA     #OPCNT
                STA     RDL
                PUSHRET DOCMP
                JSR     GETYPR
                BEQ     :+
                JMP     NUMREL
:               LDX     #FACLO         ; strings: the descriptor's address
                LDA     #2
                JSR     SPUSH
                PUSHRET STRCMP
                JMP     FINTMP

; --- APPLOP -----------------------------------------------------------------------

; Match the two operands' types, then dispatch: integers left in DX and
; right in BX; singles left in BXDX and right in the FAC; doubles left in
; the FAC and right in the ARG.
APPLOP:         JSR     SPOPA          ; the stacked operand's type
                STA     RCH
                JSR     SPOPA          ; the operator
                STA     RCL
                STA     OPRTYP
                LDA     VALTYP
                CMP     RCH
                BNE     VALNSM
                CMP     #VT_INT
                BEQ     INTDPC
                CMP     #VT_SNG
                BNE     :+
                JMP     SNGDPC
:               BCS     DBLDPC
VALNSM:         STA     RDH
                LDA     RCH
                CMP     #VT_DBL
                BEQ     STKDBL
                LDA     RDH
                CMP     #VT_DBL
                BEQ     FACDBL
                LDA     RCH
                CMP     #VT_SNG
                BEQ     STKSNG
                LDA     RDH
                CMP     #VT_STR
                BNE     :+
                JMP     TMERR
:               BCS     FACSNG
INTDPC:         LDX     #RDL           ; integer, integer
                LDA     #2
                JSR     SPOP
                LDA     FACLO
                STA     RBL
                LDA     FACLO+1
                STA     RBH
                LDA     OPRTYP
                ASL     A
                TAX
                JMP     (.loword(INTDSP),X)

STKDBL:         JSR     FRCDBL
DBLDPC:         JSR     VMOVAF         ; the FAC to the ARG, the stacked to the FAC
                LDX     #DFACL
                LDA     #8
                JSR     SPOP
                BRA     SETDBL

FACDBL:         LDA     RCH
                PHA
                JSR     VMOVAF
                PLA
                STA     VALTYP
                CMP     #VT_SNG
                BNE     :+
                JSR     POPR           ; SNGDBL
                JSR     MOVFR
                BRA     SETDBL
:               LDX     #FACLO
                LDA     #2
                JSR     SPOP
SETDBL:         JSR     FRCDBL
                LDA     OPRTYP
                ASL     A
                TAX
                JMP     (.loword(DBLDSP),X)

STKSNG:         JSR     FRCSNG
SNGDPC:         JSR     POPR
SNGDO:          LDA     OPRTYP
                ASL     A
                TAX
                JMP     (.loword(SNGDSP),X)

FACSNG:         LDX     #RBL           ; the stacked integer
                LDA     #2
                JSR     SPOP
                JSR     PUSHF
                JSR     CONSIH
                JSR     MOVRF
                LDX     #FACLO
                LDA     #4
                JSR     SPOP
                BRA     SNGDO

; INTDIV: "/" of two integers is single: 1/3 is .3333334 (the source's $FOUT).
INTDIV:         LDX     #RBL
                LDA     #2
                JSR     SPUSH
                LDA     RDL
                STA     RBL
                LDA     RDH
                STA     RBH
                JSR     CONSIH
                LDX     #RBL
                LDA     #2
                JSR     SPOP
                JSR     PUSHF
                JSR     CONSIH
                JMP     FDIVT

; --- EVAL -----------------------------------------------------------------------------

EVAL:           JSR     CHRGTR
                BNE     :+
                JMP     MOERR          ; Missing operand
:               BCC     :+
                JMP     FIN          ; digits typed, not tokenised
:               JSR     ISLET2
                BCS     :+
                JMP     ISVAR
:               CMP     #DBLCON+1
                BCS     :+
                JMP     CONFAC
:               JSR     EVALX
                INC     A
                BNE     :+
                JMP     ISFUN          ; $FF: a function
:               DEC     A
                CMP     #PLUSTK        ; unary + is ignored
                BEQ     EVAL
                CMP     #MINUTK
                BNE     :+
                JMP     DOMIN
:               CMP     #'"'
                BNE     :+
                JMP     STRLTI
:               CMP     #NOT_TK
                BNE     :+
                JMP     NOTER
:               CMP     #'&'
                BNE     :+
                JMP     OCTCNS
:               CMP     #ERR_TK
                BNE     NTERC
                JSR     CHRGTR
                LDA     ERRFLG
NTDERC:         JMP     SNGFLT

NTERC:          CMP     #ERL_TK
                BNE     NTERL
                JSR     CHRGTR
                LDA     ERRLIN
                STA     RBL
                LDA     ERRLIN+1
                STA     RBH
                JMP     INEG2

NTERL:          CMP     #VARPTR_TK
                BNE     :+
                JMP     VARPTR
:               CMP     #USR_TK
                BNE     :+
                JMP     USRFN
:               CMP     #INSTR_TK
                BNE     :+
                JMP     INSTR
:               CMP     #SCREEN_TK     ; 7d1: SCREEN( and CSRLIN, P6's in screen mode
                BNE     :+             ; (in console mode as before: a formula in
                BIT     SCRMOD         ; parentheses, a variable)
                BPL     :+
                JSL     B_SCRNFP
                RTS
:               CMP     #CSRLIN_TK
                BNE     :+
                BIT     SCRMOD
                BPL     :+
                JSL     B_CSRLNP
                RTS
:               CMP     #POINT_TK      ; 7e1: POINT, P5's in screen mode (in console
                BNE     :+             ; mode a formula in parentheses, as before)
                BIT     SCRMOD
                BPL     :+
                JSL     B_POINTP
                RTS
:               CMP     #INKEYS_TK
                BNE     :+
                JMP     INKEY
:               CMP     #STRINGS_TK    ; STRING$ (P3's: res/far3.s)
                BNE     :+
                JMP     STRNGS
:               CMP     #INPUT_TK      ; INPUT$ (P4's: res/far4.s)
                BNE     :+
                JMP     FIXINP
:               CMP     #FN_TK
                BNE     PARCHK
                JMP     FNDOER

; Nothing else: a formula in parentheses.
PARCHK:         JSR     FRMPRN
                JSR     SYNCHR
                .byte   ')'
                RTS

; --- VARPTR (GWEVAL.ASM 678) ----------------------------------------------------------

; From EVAL, TXTPTR at VARPTR: VARPTR(variable), the address of its value as
; an integer; Illegal function call if it has none. VARPTR$ is P3's (a
; stub, res/far3.s). VARPTR(#n): file n's FDB, its F_MODE's address, from
; P4's GETPTR (OO-1: in P4's FDB table, $C800-$F7FF, so negative).
VARPTR:         JSR     CHRGTR
                CMP     #'$'
                BNE     :+
                JMP     VARPT2         ; VARPTR$ (P3's: res/far3.s)
:               JSR     SYNCHR
                .byte   '('
                CMP     #'#'
                BNE     NVRFIL
                JSR     GTBYTC         ; the file's number
                JSR     GETPTR         ; PTR: its FDB's
                BRA     VARRET

NVRFIL:         JSR     PTRGTN
VARRET:         JSR     SYNCHR
                .byte   ')'
                LDA     PTR
                STA     RBL
                ORA     PTR+1
                BNE     :+
                JMP     FCERR          ; not there
:               LDA     PTR+1
                STA     RBH
                JMP     MAKINT

DOMIN:          LDA     #125           ; below ^, above the rest
                JSR     LPOPER
                LDA     TEMP2
                STA     TXTPTR
                LDA     TEMP2+1
                STA     TXTPTR+1
                JMP     VNEG

LABBCK:         LDX     #TXTPTR        ; a function's return: the text pointer back
                LDA     #2
                JMP     SPOP

; ISVAR, RETVAR: a variable's value; a string's descriptor address.
ISVAR:          JSR     PTRGET
RETVAR:         LDA     PTR
                STA     FACLO
                LDA     PTR+1
                STA     FACLO+1
                JSR     GETYPR
                BEQ     :+
                JMP     VMOVFM
:               RTS

; --- MAKUPL, MAKUPS (GWEVAL.ASM 793) ------------------------------------------------

; MAKUPL: the character at TXTPTR, MAKUPS: A, as a capital if a small letter.
MAKUPL:         LDA     (TXTPTR)
MAKUPS:         CMP     #'a'
                BCC     @r
                CMP     #'z'+1
                BCS     @r
                AND     #$5F
@r:             RTS

; --- OCTCNS (GWEVAL.ASM 811) -----------------------------------------------------------

; &O or &H (or & alone: octal) at TXTPTR's "&": the number as an integer in
; the FAC and DX, TXTPTR at the character after it. Hex: up to 4 digits, a
; fifth is Overflow; octal: Overflow past 16 bits. A non-octal digit is
; Syntax error. In INPUT (FLGSCN set, 7a's I2) these print "Overflow" and
; count in FLGOVC instead, for INPUT to ask again.
OCTCNS:         STZ     RDL            ; DX: the value
                STZ     RDH
                JSR     CHRGTR
                JSR     MAKUPS
                CMP     #'O'
                BEQ     LOPOCT
                CMP     #'H'
                BNE     LOPOC2
                LDA     #5             ; CH: the digits allowed
                STA     RCH
LOPHEX:         INCW    TXTPTR
                LDA     (TXTPTR)
                JSR     MAKUPS
                JSR     ISLET2
                BCC     ALPTST
                CMP     #'9'+1         ; neither: the end
                BCS     OCTFIN
                SEC
                SBC     #'0'
                BCC     OCTFIN
                BRA     NXTHEX

ALPTST:         CMP     #'F'+1
                BCS     OCTFIN
                SEC
                SBC     #'A'-10
NXTHEX:         LDX     #4             ; DX * 16, the digit in
@s:             ASL     RDL
                ROL     RDH
                DEX
                BNE     @s
                ORA     RDL
                STA     RDL
                DEC     RCH
                BNE     LOPHEX
CKOVER:         LDA     FLGSCN         ; too many digits
                BNE     :+
                JMP     OVERR
:               LDA     #<OVRMSG
                STA     PTR
                LDA     #>OVRMSG
                STA     PTR+1
                JSR     STROUTC
                JSR     CRDO
CONER2:         INC     FLGOVC         ; INPUT's: an error came
                RTS

CONERR:         LDA     FLGSCN
                BNE     CONER2
                JMP     SNERR

LOPOC2:         DECW    TXTPTR         ; that character again
LOPOCT:         JSR     CHRGTR
                BCC     OCTFIN         ; not a digit: the end
                CMP     #'8'
                BCC     :+
                JMP     CONERR
:               LDX     #3             ; DX * 8
@s:             ASL     RDL
                ROL     RDH
                BCS     CKOVER
                DEX
                BNE     @s
                SEC
                SBC     #'0'
                CLC
                ADC     RDL
                STA     RDL
                BCC     LOPOCT
                INC     RDH
                BRA     LOPOCT

HEXFIN:
OCTFIN:
HOCFIN:         LDA     RDL            ; MAKINT: the FAC an integer
                STA     FACLO
                LDA     RDH
                STA     FACLO+1
                LDA     #VT_INT
                STA     VALTYP
                RTS

; ISFUN: $FF and a function token. Most take one argument in parentheses;
; LEFT$ RIGHT$ MID$ take a string and a byte first.
ISFUN:          INCW    TXTPTR
                LDA     (TXTPTR)
                SEC
                SBC     #ONEFUN
                CMP     #RNDFN         ; RND without "("?
                BNE     NTMRND
                LDA     TXTPTR
                PHA
                LDA     TXTPTR+1
                PHA
                JSR     CHRGTR
                TAX
                PLA
                STA     TXTPTR+1
                PLA
                STA     TXTPTR
                CPX     #'('
                BEQ     :+
                JMP     RNDMON
:               LDA     #RNDFN
NTMRND:         ASL     A
                STA     RCL
                JSR     SPUSHA         ; the function, times 2
                JSR     CHRGTR
                LDA     RCL
                CMP     #NUMGFN
                BCS     OKNORM
                JSR     FRMPRN         ; LEFT$ RIGHT$ MID$: the string
                JSR     SYNCHR
                .byte   ','
                JSR     CHKSTR
                JSR     SPOPA
                PHA
                LDX     #FACLO         ; its descriptor
                LDA     #2
                JSR     SPUSH
                JSR     GETBYT         ; the byte, in DX
                PLA
                TAX
                PHX
                LDX     #RDL
                LDA     #2
                JSR     SPUSH
                PLX
                BRA     FINGO

OKNORM:         JSR     PARCHK
                JSR     SPOPA
                PHA
                LDX     #TXTPTR        ; LABBCK will want the text pointer
                LDA     #2
                JSR     SPUSH
                PLA
                CMP     #BOTCON        ; SQR..ATN take a single
                BCC     NOTFRF
                CMP     #TOPCON
                PHA
                BCS     :+
                JSR     FRCSNG
:               PLA
NOTFRF:         TAX
                PUSHRET LABBCK
                LDA     #1             ; overflow printed once per function
                STA     FLGOVC
FINGO:          JMP     (.loword(FUNDSP),X)

; --- Relational, NOT, logical --------------------------------------------------------

; DOCMP: A and C from a compare routine, with the relations wanted stacked:
; true is -1, false 0.
DOCMP:          INC     A              ; 4 less, 2 equal, 1 greater
                STA     T0
                ADC     T0
                STA     T1
                JSR     SPOPA
                AND     T1
                BEQ     :+
                LDA     #$FF
:               JSR     CONIA
                JMP     RETAOP

NOTER:          LDA     #90            ; NOT's precedence
                JSR     LPOPER
                JSR     FRCINT
                LDA     RBL
                EOR     #$FF
                STA     FACLO
                LDA     RBH
                EOR     #$FF
                STA     FACLO+1
                PLA                    ; drop the return into LPOPER
                PLA
                JMP     RETAOP

; DANDOR: AND OR XOR EQV IMP (and MOD \): the right operand made integer,
; the left one stacked; the precedence tells them apart.
DANDOR:         LDA     RCH
                PHA
                JSR     FRCINT
                PLA
                STA     T0
                LDX     #RDL
                LDA     #2
                JSR     SPOP
                LDA     T0
                CMP     #122
                BNE     :+
                JMP     IMOD
:               CMP     #123
                BNE     :+
                JMP     IDIV
:               PUSHRET MAKINT
                LDA     T0
                CMP     #70
                BNE     NOTOR
                LDA     RBL            ; OR
                ORA     RDL
                STA     RBL
                LDA     RBH
                ORA     RDH
                STA     RBH
                RTS

NOTOR:          CMP     #80
                BNE     NOTAND
                LDA     RBL            ; AND
                AND     RDL
                STA     RBL
                LDA     RBH
                AND     RDH
                STA     RBH
                RTS

NOTAND:         CMP     #60
                BNE     NOTXOR
                LDA     RBL            ; XOR
                EOR     RDL
                STA     RBL
                LDA     RBH
                EOR     RDH
                STA     RBH
                RTS

NOTXOR:         CMP     #50
                BNE     NOTEQV
                LDA     RBL            ; EQV: NOT (A XOR B)
                EOR     RDL
                EOR     #$FF
                STA     RBL
                LDA     RBH
                EOR     RDH
                EOR     #$FF
                STA     RBH
                RTS

NOTEQV:         LDA     RBL            ; IMP: NOT (A AND NOT B)
                EOR     #$FF
                AND     RDL
                EOR     #$FF
                STA     RBL
                LDA     RBH
                EOR     #$FF
                AND     RDH
                EOR     #$FF
                STA     RBH
                RTS

; GIVDBL (GWEVAL.ASM 1113): BX - DX, unsigned, as a single.
GIVDBL:         SEC
                LDA     RBL
                SBC     RDL
                STA     RBL
                LDA     RBH
                SBC     RDH
                STA     RBH
                JMP     INEG2

; SNGFLT: A, unsigned, as an integer.
SNGFLT:         STA     RBL
                STZ     RBH
                JMP     MAKINT

;@@ p3/gweval.s
; GWEVAL.ASM's user functions, in block P3 (hw/oodos.md, "The plan, phase
; 7"), each reached by its resident stub (res/far3.s), with GIODSK.ASM's
; PRODIR (a protected program's direct line refused):
;
;   DEF      DEF FN (DEFNC3, SCNLIS), DEF USR (DEFUSR), DEF SEG (DEFNC2,
;             7c's tail: SAVSEG)
;   FNDOER   FNname[(arguments)]: the arguments bound to the parameters
;             (ASGMOR, POPASG, FINASG), the body evaluated (FINVLS), the
;             parameters put back (NOCPRS) and the result made the
;             function's type (DOCNVF)
;   USRFN    USR[n](argument): a 6502 routine in the TPA (SCNUSR), under
;             segment 0 only (7c's tail)
;   ERRDIR    Illegal direct in direct mode; GETFNM: FN's name to PTRGET
;
; A function is a simple variable whose name's first character has bit 7 set
; (GETFNM), of the function's type; its value is the text pointer just past
; its name in the DEF (0: never defined). Its parameters, while its body is
; evaluated, are PARM1: simple variables of their own, which the resident
; PTRGET searches first (NOFUNS) and the collector walks (PRMSTK's chain).
; The PARM1 of the function that called it, if any, is kept meanwhile in a
; block on the BASIC stack: the 8086 keeps these on its own stack, and so
; does it the arguments' values while they are evaluated (the BASIC stack
; here too: an argument may call a function itself). PARM2 is where the
; next PARM1 is built, the arguments bound into it last first.
;
; The far call rule (translate-7b-common.md): FN ends with DOCNVF's JMP, a
; tail call to a resident routine that returns by RTS (FRCTBL's); DEF FN's
; JMP DATA is one too; the errors reset both stacks. DEF SEG returns. USR
; calls its routine and returns. None goes into the statement loop.
;@@

; USRFN: USR[n](argument), from EVAL, TXTPTR at USR's token. PRODIR (a
; protected program in direct mode: Illegal function call). Then the argument, and
; the routine USR n was DEFined at: $FFFF, never DEFined, is Illegal function
; call. A string argument is freed first (FREFAC), as the 8086 does.
;
; The routine's address is CALL's (p8/call.s; 7g's G3c, question 5): DEF
; SEG's segment x 16 + DEF USR's offset, the 20-bit address PEEK takes,
; wrapping at 1 MB; it runs only where that is the CPU's own, below $0C000,
; by a JSR to its low 16 bits; anything else is Illegal function call and
; nothing is called (code in a block is GW-BASIC's own; 7c's tail took
; segment 0 alone; the 8086 far calls SAVSEG:address). The port's
; convention (the 8086's, in the 6502's terms): the routine is called by
; JSR, with
;
;   A         VALTYP: 2 integer, 3 string, 4 single, 8 double (the 8086's AL)
;   X         #FACLO: the FAC's zero page address (the 8086's BX = FACLO; a
;             number in zero page is named by X, never by a pointer)
;   RDL/RDH   for a string, its descriptor's address (the 8086's DX): the
;             length, then the data's address
;
; and returns by RTS with its result in the FAC (FACLO on, or DFACL for a
; double) and VALTYP. The text pointer is kept on the 6502's stack meanwhile,
; as the 8086 keeps BX on its own (POPHRT). As CALL's routine (7g, the plan's
; review R16), it may change A, X, Y and the flags, the pseudo-registers
; ($00-$0F) and the FAC ($28-$30) and VALTYP it returns in; it keeps the rest
; of $00-$EF, never touches $F0-$FF (the RSXs'), the windows or the vectors,
; and returns with D clear and I as it found it. CPU816 (GW5, the owner's
; answer 15): CALL's rule (p8/call.s): DEF SEG 0's workspace bank, by JSL
; (USRCAL), back by RTL, the same registers.
USRFN:         JSR     PRODIR         ; not direct, if protected
                JSR     SCNUSR         ; DX: USRTAB's entry
                LDX     #RDL
                LDA     #2
                JSR     SPUSH
                JSR     PARCHK         ; "(" formula ")"
                LDX     #PTR2          ; the entry
                LDA     #2
                JSR     SPOP
                LDA     (PTR2)         ; DX: the routine
                STA     RDL
                LDY     #1
                LDA     (PTR2),Y
                STA     RDH
                AND     RDL            ; $FFFF: never DEFined
                CMP     #$FF
                BEQ     @fc
                LDA     SAVSEG         ; (GW5, the owner's answer 15: DEF SEG's segment 0, the workspace's bank, any
                ORA     SAVSEG+1       ;   offset; any other segment Illegal function call)
                BEQ     :+
@fc:            JMP     FCERR
:               LDA     TXTPTR+1       ; the text pointer, kept
                PHA
                LDA     TXTPTR
                PHA
                JSR     USRCAL         ; the routine
                PLA                    ; POPHRT: the text pointer back
                STA     TXTPTR
                PLA
                STA     TXTPTR+1
                RTS

; USRCAL: the routine's address (less one) pushed for RTS to go to, then
; the registers as the convention says.
USRCAL:         PHK                    ; (GW5) by JSL: RTL's return first, to USRRT; the routine's bank (the
                PER     USRRT - 1      ;   workspace's) under its address
                PHB
                LDA     RDL            ; DX - 1
                BNE     :+
                DEC     RDH
:               DEC     RDL
                LDA     RDH
                PHA
                LDA     RDL
                PHA
                LDA     VALTYP         ; a string: freed (BX at its descriptor)
                CMP     #VT_STR
                BNE     :+
                JSR     FREFAC
                LDA     RBL            ; DX: the descriptor
                STA     RDL
                LDA     RBH
                STA     RDH
:               LDA     VALTYP         ; AL: VALTYP
                LDX     #FACLO         ; BX: the FAC
                RTL                    ; to the routine (GW5: JSL's, 8-bit registers, D and DBR GW-BASIC's)

USRRT:          SEP     #$30           ; (back by RTL: the widths 8 bits whatever it left)
                RTS

; SCNUSR (GWEVAL.ASM 1159): USR's number, a digit (CRUNCH makes it a one-byte
; constant, ONECON to ONECON+9: CHRGTR leaves its value in CONLO); none is
; USR0. DX returns at its entry in USRTAB, TXTPTR past it.
SCNUSR:         JSR     CHRGTR
                STZ     RCL            ; CX: USR0's
                STZ     RCH
                CMP     #ONECON+10     ; a one-byte constant 0-9?
                BCS     NOARGU
                CMP     #ONECON
                BCC     NOARGU
; USERCN (GWEVAL.ASM 1166)
USERCN:         JSR     CHRGTR         ; past it
                LDA     CONLO          ; its value, times 2
                ASL     A
                STA     RCL
; NOARGU (GWEVAL.ASM 1171)
NOARGU:         CLC
                LDA     #<USRTAB
                ADC     RCL
                STA     RDL
                LDA     #>USRTAB
                ADC     RCH
                STA     RDH
                RTS

; --- DEF (GWEVAL.ASM 1209) ---------------------------------------------------------------

; DEF: A the character after DEF, as CHRGTR left it. DEF USR, DEF FN, or
; else it must be DEF SEG (the letters S, E, G: not a reserved word). DEF
; SEG = n (FRMQNT: -32768 to 65535, taken unsigned) makes n the segment; DEF
; SEG alone the 8086's DS (MOV DX,DS), which is segment 0 here, the
; program's own memory from physical $00000 (hw/oodos.md, the DEF SEG
; section). DEFNC2 keeps it in SAVSEG, for PEEK, POKE, USR, BLOAD and BSAVE
; (7c's tail).
DEF:           CMP     #USR_TK        ; DEF USR?
                BEQ     DEFUSR
                CMP     #FN_TK         ; DEF FN?
                BEQ     DEFNC3
                JSR     SYNCHR         ; else SEG
                .byte   'S'
                JSR     SYNCHR
                .byte   'E'
                JSR     SYNCHR
                .byte   'G'
                BNE     @eq            ; Z: the statement's end, no "="
                STZ     RDL            ; MOV DX,DS: segment 0
                STZ     RDH
                BRA     DEFNC2
@eq:            JSR     SYNCHR         ; else "=" and the segment
                .byte   EQULTK
                JSR     FRMQNT         ; DX
; DEFNC2 (GWEVAL.ASM 1225): SAVSEG = DX.
DEFNC2:         LDA     RDL
                STA     SAVSEG
                LDA     RDH
                STA     SAVSEG+1
                RTS

; DEFNC3 (GWEVAL.ASM 1227): the function's variable (made if it is new) gets
; the text pointer past its name; Illegal direct in direct mode (after the
; variable is made, as the 8086's order has it). Then the parameter list, if
; any, is scanned, each parameter's variable made (SCNLIS), and the rest of
; the statement, the body, skipped by DATA (a tail call).
DEFNC3:         JSR     GETFNM         ; PTR: the function's value
                JSR     ERRDIR
                LDA     TXTPTR         ; the text pointer, its value
                STA     (PTR)
                LDY     #1
                LDA     TXTPTR+1
                STA     (PTR),Y
                LDA     (TXTPTR)       ; arguments?
                CMP     #'('
                BEQ     :+
                JMP     DATA           ; no
:               JSR     CHRGTR
; SCNLIS (GWEVAL.ASM 1241)
SCNLIS:         JSR     PTRGET         ; the parameter's variable, made
                LDA     (TXTPTR)       ; the list's end?
                CMP     #')'
                BNE     :+
                JMP     DATA           ; yes
:               JSR     SYNCHR         ; "," then the next
                .byte   ','
                BRA     SCNLIS

; --- DEF USR, USR (GWEVAL.ASM 1125) -----------------------------------------------------

; DEFUSR (GWEVAL.ASM 1176): DEF USR[n] = address, into USRTAB's entry n.
; The entry's address is kept on the BASIC stack across the formula, as the
; 8086 keeps DX on its own.
DEFUSR:         JSR     SCNUSR         ; DX: USRTAB's entry
                LDX     #RDL
                LDA     #2
                JSR     SPUSH
                JSR     SYNCHR         ; "="
                .byte   EQULTK
                JSR     FRMQNT         ; DX: the address, 0..65535
                LDX     #PTR2          ; the entry
                LDA     #2
                JSR     SPOP
                LDA     RDL
                STA     (PTR2)
                LDY     #1
                LDA     RDH
                STA     (PTR2),Y
                RTS

; --- FN (GWEVAL.ASM 1251) ----------------------------------------------------------------

; FNDOER: from EVAL, TXTPTR at FN's token. The function's type goes on the
; BASIC stack first (the result is made that type at the end); then its
; definition's text: 0 is Undefined user function. With no "(" after the
; name in the DEF, no arguments are taken (FINVLS). Else the call must have
; "(" too, and each argument is evaluated, in order, and made its
; parameter's type (DOCNVF: a string for a number, or the reverse, is Type
; mismatch), and goes on the BASIC stack with the parameter's variable (as
; PTRGET finds it now, in the variables or an outer function's PARM1) and
; its type, above a zero; the two lists must end together (else Syntax
; error).
;
; TEMP2 keeps the call's text pointer and TEMP3 the DEF's, between the
; formulas, which use both themselves (as the 8086's FRMEVL does); across a
; formula, the DEF's goes on the BASIC stack.
FNDOER:        JSR     GETFNM         ; PTR: the function's value, VALTYP its type
                LDA     VALTYP         ; PUSH AX: the function's type
                JSR     SPUSHA
                LDA     TXTPTR         ; TEMP2: the call, past the name
                STA     TEMP2
                LDA     TXTPTR+1
                STA     TEMP2+1
                LDA     (PTR)          ; BX: the definition's text
                STA     TXTPTR
                LDY     #1
                LDA     (PTR),Y
                STA     TXTPTR+1
                ORA     TXTPTR         ; zero: never defined
                BNE     :+
                JMP     UFERR
:               LDA     (TXTPTR)       ; parameters?
                CMP     #'('
                BEQ     :+
                JMP     FINVLS         ; no
:               JSR     CHRGTR         ; past the "("
                LDA     TXTPTR         ; TEMP3: the parameters
                STA     TEMP3
                LDA     TXTPTR+1
                STA     TEMP3+1
                LDA     TEMP2          ; the call's arguments
                STA     TXTPTR
                LDA     TEMP2+1
                STA     TXTPTR+1
                JSR     SYNCHR         ; must start with "("
                .byte   '('
                LDA     #0             ; the end of the values to bind
                JSR     SPUSHA
                LDX     #TXTPTR        ; the call's text pointer
                LDA     #2
                JSR     SPUSH
                LDA     TEMP3          ; to the parameters
                STA     TXTPTR
                LDA     TEMP3+1
                STA     TXTPTR+1
; ASGMOR (GWEVAL.ASM 1301): the next parameter, then its argument.
ASGMOR:         LDA     #128           ; no arrays
                STA     SUBFLG
                JSR     PTRGET         ; PTR: the parameter's variable
                LDA     TXTPTR         ; DX: the parameter list
                STA     RDL
                LDA     TXTPTR+1
                STA     RDH
                LDA     (SSP)          ; XTHL: the call's text pointer off the
                STA     TXTPTR         ; BASIC stack, the variable onto it
                LDY     #1
                LDA     (SSP),Y
                STA     TXTPTR+1
                LDA     PTR+1
                STA     (SSP),Y
                LDA     PTR
                STA     (SSP)
                LDA     VALTYP         ; its type, for the coercion
                JSR     SPUSHA
                LDX     #RDL           ; the parameter list
                LDA     #2
                JSR     SPUSH
                JSR     FRMEVL         ; the argument
                LDA     TXTPTR         ; TEMP2: the argument list
                STA     TEMP2
                LDA     TXTPTR+1
                STA     TEMP2+1
                LDX     #TEMP3         ; TEMP3: the parameter list
                LDA     #2
                JSR     SPOP
                JSR     SPOPA          ; the parameter's type
                JSR     DOCNVF         ; the argument made it
                LDA     #4             ; room for the value: eight bytes
                JSR     GETSTK
                SEC
                LDA     SSP
                SBC     #8
                STA     SSP
                STA     PTR
                LDA     SSP+1
                SBC     #0
                STA     SSP+1
                STA     PTR+1
                JSR     VMOVE          ; VMOVMF: the value into them
                LDA     VALTYP         ; its type, for the assignment
                JSR     SPUSHA
                LDA     TEMP2          ; after the argument:
                STA     TXTPTR
                LDA     TEMP2+1
                STA     TXTPTR+1
                LDA     (TXTPTR)       ; the list's end?
                CMP     #')'
                BEQ     POPASG         ; (the parameters' must end too)
                JSR     SYNCHR         ; past the arguments' comma
                .byte   ','
                LDX     #TXTPTR        ; the argument list kept
                LDA     #2
                JSR     SPUSH
                LDA     TEMP3          ; and the parameters' comma
                STA     TXTPTR
                LDA     TEMP3+1
                STA     TXTPTR+1
                JSR     SYNCHR
                .byte   ','
                JMP     ASGMOR         ; the next

; POPAS2 (GWEVAL.ASM 1349): a value bound, PRMLN2 counts it.
POPAS2:         JSR     SPOPA          ; the new size
                STA     PRMLN2
; POPASG (GWEVAL.ASM 1351): each value off the BASIC stack, the last first,
; into PARM2: its parameter's name (from the variable PTRGET found, back over
; its extra characters, bit 7 set, to the count and the type: 4 bytes and
; them), then the value, by LET's own assignment (LETCN4: a string copied
; if it must be). More than PRMSIZ bytes in all is Illegal function call.
POPASG:         JSR     SPOPA          ; the value's type
                BEQ     FINASG         ; zero: none left
                STA     VALTYP
                LDA     SSP            ; VMOVFM: the value into the FAC
                STA     PTR
                LDA     SSP+1
                STA     PTR+1
                JSR     VMOVFM
                CLC                    ; and its eight bytes off
                LDA     SSP
                ADC     #8
                STA     SSP
                BCC     :+
                INC     SSP+1
:               LDX     #RDL           ; DX: where it is to go
                LDA     #2
                JSR     SPOP
                LDA     #3             ; BL: the name's size
                STA     RBL
; LPSIZL (GWEVAL.ASM 1363)
LPSIZL:         INC     RBL
                DECW    RDL            ; the character before
                LDA     (RDL)
                BMI     LPSIZL         ; bit 7: still the name
                SEC                    ; back over the looks and the type
                LDA     RDL
                SBC     #3
                STA     RDL
                BCS     :+
                DEC     RDH
:               LDA     VALTYP         ; CH: the entry's size
                CLC
                ADC     RBL
                STA     RCH
                LDA     PRMLN2         ; CL: PARM2's
                STA     RCL
                CLC
                ADC     RCH            ; the new size
                CMP     #PRMSIZ        ; it mustn't reach PRMSIZ
                BCC     :+
                JMP     FCERR
:               JSR     SPUSHA         ; the new size, kept
                LDX     RCL            ; BCTRAN: the name to PARM2's end
                LDY     #0
@n:             LDA     (RDL),Y
                STA     PARM2,X
                INX
                INY
                CPY     RBL
                BNE     @n
                TXA                    ; PTR: the value's place, after it
                CLC
                ADC     #<PARM2
                STA     PTR
                LDA     #>PARM2
                ADC     #0
                STA     PTR+1
                JSR     LETCN4         ; the assignment
                BRA     POPAS2

; FINASG (GWEVAL.ASM 1394): past the call's ")"; the parameters must end
; there too.
FINASG:         LDA     TEMP2          ; the argument list
                STA     TXTPTR
                LDA     TEMP2+1
                STA     TXTPTR+1
                JSR     CHRGTR         ; past its ")"
                LDX     #TXTPTR        ; the caller's text pointer
                LDA     #2
                JSR     SPUSH
                LDA     TEMP3          ; the parameter list
                STA     TXTPTR
                LDA     TEMP3+1
                STA     TXTPTR+1
                JSR     SYNCHR         ; ended at the same time
                .byte   ')'
                BRA     FINVL1         ; (the 8086 skips FINVLS's PUSH)

; FINVLS (GWEVAL.ASM 1401): the caller's text pointer on the BASIC stack (from
; FNDOER: it has no parameters). Then PARM1 (with PRMSTK and PRMLEN) goes on
; the BASIC stack as a block, PRMSTK at it (the collector's chain), and
; PARM2 becomes PARM1: NOFUNS on, PTRGET searches it first. The body is
; evaluated (FRMEQL: it may call functions itself) and must end the DEF's
; statement: else Syntax error, in the caller's line (as the 8086 says: a
; cheat). A string result that is a parameter's (at DSCTMP or above: not a
; temporary) is copied first, as PARM1 is about to be put back over it.
FINVLS:         LDX     #TEMP2         ; PUSH DX: the caller's text pointer
                LDA     #2
                JSR     SPUSH
FINVL1:         LDA     TXTPTR         ; TEMP3: the definition's text
                STA     TEMP3
                LDA     TXTPTR+1
                STA     TEMP3+1
                LDA     PRMLEN         ; PRMSTK, PRMLEN and PARM1: the bytes
                CLC
                ADC     #4
                STA     RCL
                LSR     A              ; OO-1: as words, rounded down (the 8086's
                JSR     GETSTK         ; ROR asks for 128 more for an odd count)
                SEC                    ; the block's room
                LDA     SSP
                SBC     RCL
                STA     SSP
                BCS     :+
                DEC     SSP+1
:               LDY     #0             ; BCTRAN from PRMSTK
@b:             LDA     PRMSTK,Y
                STA     (SSP),Y
                INY
                CPY     RCL
                BNE     @b
                LDA     SSP            ; PRMSTK: the block, linked for the collector
                STA     PRMSTK
                LDA     SSP+1
                STA     PRMSTK+1
                LDA     PRMLN2         ; PARM2 into PARM1
                STA     PRMLEN
                LDA     PRMLN2+1
                STA     PRMLEN+1
                LDY     #0
                BRA     @p1
@p:             LDA     PARM2,Y
                STA     PARM1,Y
                INY
@p1:            CPY     PRMLEN         ; (less than PRMSIZ)
                BNE     @p
                STZ     PRMLN2         ; PARM2 empty
                STZ     PRMLN2+1
                INC     FUNACT         ; one more function active
                BNE     :+
                INC     FUNACT+1
:               LDA     FUNACT+1
                ORA     FUNACT
                STA     NOFUNS
                LDA     TEMP3          ; the definition's "="
                STA     TXTPTR
                LDA     TEMP3+1
                STA     TXTPTR+1
                JSR     FRMEQL         ; the body: recursion may happen here
                DECW    TXTPTR         ; the statement must end
                JSR     CHRGTR
                BEQ     :+
                JMP     SNERR
:               JSR     GETYPR         ; a string?
                BNE     NOCPRS
                LDA     FACLO          ; a temporary (below DSCTMP)?
                CMP     #<DSCTMP
                LDA     FACLO+1
                SBC     #>DSCTMP
                BCC     NOCPRS         ; yes: no copy
                LDA     FACLO          ; STRCPY: a copy, DX at DSCTMP
                STA     RBL
                LDA     FACLO+1
                STA     RBH
                JSR     STRCPY
                JSR     PUTTMP         ; in a temporary, the FAC at it

; NOCPRS (GWEVAL.ASM 1444): PARM1 (with PRMSTK and PRMLEN) put back from its
; block, the block off the BASIC stack; one function fewer. Then the
; caller's text pointer, and the result made the function's type: DOCNVF, a
; tail call (its FRCTBL routine's RTS returns through FARCALL to the stub).
NOCPRS:         LDA     PRMSTK         ; DX: the block
                STA     RDL
                LDA     PRMSTK+1
                STA     RDH
                LDY     #2             ; CX: its PRMLEN, and 4 (less than PRMSIZ:
                LDA     (RDL),Y        ; a byte)
                CLC
                ADC     #4
                STA     RCL
                LDY     #0             ; BCTRAN to PRMSTK
@r:             LDA     (RDL),Y
                STA     PRMSTK,Y
                INY
                CPY     RCL
                BNE     @r
                CLC                    ; the BASIC stack past it
                LDA     RDL
                ADC     RCL
                STA     SSP
                LDA     RDH
                ADC     #0
                STA     SSP+1
                LDA     FUNACT         ; one function fewer
                BNE     :+
                DEC     FUNACT+1
:               DEC     FUNACT
                LDA     FUNACT+1
                ORA     FUNACT
                STA     NOFUNS
                STZ     PRMFLG         ; OO-1: kept 0 with NOFUNS (res/biptrg.s NOARYS)
                LDX     #TXTPTR        ; the caller's text pointer
                LDA     #2
                JSR     SPOP
                JSR     SPOPA          ; the function's type
                JMP     DOCNVF         ; GWEVAL.ASM 1469 DOCNVF: resident

; DOCNVF: force the FAC to the type in A, through FRCTBL.
DOCNVF:         AND     #7
                ASL     A
                TAX
                JMP     (.loword(FRCTBL),X)

; --- ERRDIR, GETFNM (GWEVAL.ASM 1498) ---------------------------------------------------

; ERRDIR: Illegal direct if CURLIN is 65535 (a direct line).
ERRDIR:         LDA     CURLIN
                AND     CURLIN+1
                CMP     #$FF
                BEQ     :+
                RTS
:               LDA     #ERRID
                JMP     ERROR

; GETFNM (GWEVAL.ASM 1511): FN, then the name, as PTRGET's with bit 7 set in
; its first character (CL) and no array; PTRGET makes it if it is new. PTR
; returns at its value, VALTYP its type.
GETFNM:         JSR     SYNCHR
                .byte   FN_TK
                LDA     #128           ; no array: "(" isn't a subscript
                STA     SUBFLG
                ORA     (TXTPTR)       ; the function's bit
                STA     RCL
                JMP     PTRGT2

; --- ISMID$ (GWEVAL.ASM 1524) -----------------------------------------------------------

; A statement token NEWSTX didn't take: $FF and MID$ is MID$ = (LHSMID,
; P3's, through res/far3.s's stub); anything else is Syntax error.
ISMID:          CMP     #$FF - $81
                BEQ     :+
                JMP     SNERR
:               INCW    TXTPTR
                LDA     (TXTPTR)
                INCW    TXTPTR
                CMP     #MIDTK
                BEQ     :+
                JMP     SNERR
:               JMP     LHSMID

; --- GETBYT, CONINT, GETIN2 (GWEVAL.ASM 1602) ----------------------------------------

; GETIN2: a formula, as an integer in DX; A = DH, N and Z by it. INTFR2: the
; FAC's.
GETIN2:         JSR     FRMEVL
INTFR2:         JSR     FRCINT
                LDA     RBL
                STA     RDL
                LDA     RBH
                STA     RDH
                RTS

; GETBYT: a formula, as a byte: 0-255, or Illegal function call. CONINT: the
; FAC's. A and DL return it, with CHRGTR's flags for the character after.
GTBYTC:         JSR     CHRGTR
GETBYT:         JSR     FRMEVL
CONINT:         JSR     INTFR2
                BEQ     :+
                JMP     FCERR
:               DECW    TXTPTR
                JSR     CHRGTR
                PHP
                LDA     RDL
                PLP
                RTS

.rodata

OVRMSG:         .byte   "Overflow", 0  ; GWDATA.ASM's $OVMSG, as INPUT prints it

.data

; USRTAB (GWDATA.ASM 867): USR0 to USR9's addresses, $FFFF until DEFined
; (start-up's; RUN and NEW leave them; OO-1, 7g's G6, F2: the CLEAR
; statement sets them back, p3/bimisc.s GCLERC, as the manual's p. 33 says).
USRTAB:         .addr   $FFFF, $FFFF, $FFFF, $FFFF, $FFFF, $FFFF, $FFFF, $FFFF, $FFFF, $FFFF

; PARM2 (GWDATA.ASM 1329): the next PARM1, as FN binds it. Only FN uses it,
; so it is P3's; PRMLN2, its count, is resident, as STKERR resets it.
PARM2:          .res    PRMSIZ
