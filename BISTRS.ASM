; BISTRS.ASM @@HEADER@@ pieces: p1/strfn.s, p3/bistrs.s, res/bistrs.s, res/math1.s

.include "OOBASIC.INC"

.export ASC, CAT, CHR, DSOUT, FRE, FREFAC, FRESTR, FRETM2, FRETMS, GARBA2, GETSPA, INSTR, LEFT, LEFTUS, LEN
.export LHSMID, MID, PUTNEW, PUTTMP, RIGHT, SETSTR, SPACE, STR, STRCMP, STRCPY, STRH, STRIN1, STRINI, STRLIT
.export STRLT2, STRLT3, STRLTI, STRNGS, STRO, STROUI, STRPRT, VAL
.import BLTUC, CHKSTR, CHRGTR, CONINT, CRFIN, DSCTMP, ERROR, EVAL, FCERR, FINDBL, FOUT, FOUTH, FOUTO, FRMEQL
.import FRMEVL, FRMPRN, FRQINT, GETBCD, GETBYT, GETYP, GIVDBL, MEMSIZ, OUTDO, PRMSTK, PTRGET, SNGFLT, SPOP
.import SPOPA, SPUSH, SPUSHA, SYNCHR, TEMPST, TSTOP

ERRSO           = 14                   ; Out of string space
ERRLS           = 15                   ; String too long
ERRST           = 16                   ; String formula too complex

.code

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

; STROUTC: STROUT on a string in code (gwbasic.inc): PTR's bank byte is bank A's.
STOULC:         JSR     OUTDO
                CMP     #13
                BNE     STROUTC
                JSR     CRFIN
STROUTC:        LDA     CPTR(PTR)
                INCW    PTR
                ORA     #0
                BNE     STOULC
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

; --- STRCMP (BISTRS.ASM 61) ----------------------------------------------------

; The left string's descriptor on the BASIC stack (DORELS put it there), the
; right's in the FAC; both freed. A = 0 equal, 1 (C clear) if the left is
; less, $FF (C set) if greater: DOCMP's.
STRCMP:         JSR     FRESTR         ; BX: the right
                LDY     #1
                LDA     (RBL),Y
                STA     S2
                INY
                LDA     (RBL),Y
                STA     S2+1
                LDA     (RBL)
                PHA
                LDX     #RDL
                LDA     #2
                JSR     SPOP           ; DX: the left
                JSR     FRETMP         ; BX: the left
                PLA
                STA     RDH            ; DH: the right's length
                LDA     (RBL)
                STA     RDL            ; DL: the left's
                LDY     #1
                LDA     (RBL),Y
                STA     RCL            ; CX: the left's data
                INY
                LDA     (RBL),Y
                STA     RCH
                LDY     #0
CSLOOP:         LDA     RDL            ; both ended: equal
                ORA     RDH
                BEQ     @eq
                LDA     RDH            ; the right ended: greater
                BEQ     @gt
                LDA     RDL            ; the left ended: less
                BEQ     @lt
                DEC     RDH
                DEC     RDL
                LDA     (RCL),Y
                CMP     (S2),Y
                BNE     @ne
                INY
                BRA     CSLOOP
@ne:            BCS     @gt
@lt:            LDA     #1
                CLC
                RTS
@gt:            LDA     #$FF
                SEC
                RTS
@eq:            CLC
                RTS

;@@ p1/strfn.s
; BISTRS.ASM's string functions that need P1's number conversions, in block
; P1 (hw/oodos.md, "The plan, phase 7"), with GWMAIN.ASM's FRQINT:
;
;   STR$ (STR) OCT$ (STRO) HEX$ (STRH)   a number to text, the text a string
;   VAL                                   a string's number, by $FINDB
;   FRQINT                                OCT$ and HEX$'s -32768..65535, and
;                                         an entry for P3's FRMQNT (CLEAR's)
;
; FUNDSP reaches them through the resident core's F_ stubs (res/bistrs.s),
; back through LABBCK, which puts the text pointer back: so they may move
; TXTPTR, as the 8086's do BX. They call the resident string core by JSR.
;@@

; STRO$, STRH$, STR$ (BISTRS.ASM 104): the text $FOUT (or $FOUTO, $FOUTH)
; leaves in FBUFF as a literal, copied into the string space.
STRO:           JSR     FRQINT
                JSR     FOUTO
                BRA     STR1

STRH:           JSR     FRQINT
                JSR     FOUTH
                BRA     STR1

STR:            JSR     FOUT
STR1:           LDA     FBPTR          ; the 8086's BX at it: TXTPTR here
                STA     TXTPTR
                LDA     FBPTR+1
                STA     TXTPTR+1
                JSR     STRLIT
                JSR     FREFAC
                JSR     STRCPY
                JMP     PUTNEW         ; FINBCK

; --- STR$ VAL OCT$ HEX$: P1's (BISTRS.ASM 117, 792) ----------------------------

; PEEK (GWMAIN.ASM 3042): P1's, with STR$'s conversions (p1/peek.s; 7c's
; tail).

; --- STRCPY, STRINI, STRAD2 (BISTRS.ASM 138) -----------------------------------

; STRCPY: a copy, in the string space, of the string whose descriptor is at
; BX; DX returns at DSCTMP, which describes it.
STRCPY:         LDA     RBH
                PHA
                LDA     RBL
                PHA
                LDA     (RBL)
                JSR     GETSPA         ; DX: the space
                PLA
                STA     RBL
                PLA
                STA     RBH
                LDY     #1             ; CX: the data, after any collection
                LDA     (RBL),Y
                STA     RCL
                INY
                LDA     (RBL),Y
                STA     RCH
                LDA     (RBL)
                JSR     STRAD2
                JSR     MOVSTR
                LDA     #<DSCTMP
                STA     RDL
                LDA     #>DSCTMP
                STA     RDH
                RTS

; STRIN1, STRINI: space for 1 (CHR$, INKEY$) or A characters, described at
; DSCTMP. STRAD2: DSCTMP = A, DX; STRAD1: the same at BX. BX returns at the
; descriptor, A kept.
STRIN1:         LDA     #1
STRINI:         JSR     GETSPA
STRAD2:         LDX     #<DSCTMP
                STX     RBL
                LDX     #>DSCTMP
                STX     RBH
STRAD1:         STA     (RBL)
PUTDEI:         PHA
                LDY     #1
                LDA     RDL
                STA     (RBL),Y
                INY
                LDA     RDH
                STA     (RBL),Y
                PLA
                RTS

; --- STRLIT, STRLTI (BISTRS.ASM 168) -------------------------------------------

; A literal at TXTPTR+1 (STRLTI: TXTPTR at its opening quote; STRLIT: at its
; first character), to a quote, a zero, CH or DH (STRLT3, STRLT2: CH and DH
; given; a comma in CH drops trailing spaces, for INPUT and READ). Its
; descriptor points into the text, in a temporary; TXTPTR returns past it
; (and past a closing quote), A the character there.
STRLIT:         DECW    TXTPTR
STRLTI:         LDA     #'"'
                STA     RCH
STRLT3:         LDA     RCH
                STA     RDH
STRLT2:         LDA     TXTPTR         ; S1: where it starts, less one
                STA     S1
                LDA     TXTPTR+1
                STA     S1+1
                LDX     #$FF           ; CL: the count
STRGET:         INCW    TXTPTR
                INX
                LDA     (TXTPTR)
                BEQ     STRFIN
                CMP     RDH
                BEQ     STRFIN
                CMP     RCH
                BNE     STRGET
STRFIN:         STX     RCL
                CMP     #'"'           ; past a closing quote
                BNE     :+
                JSR     CHRGTR
:               LDA     RCH            ; unquoted: no trailing spaces
                CMP     #','
                BNE     NTTRLS
                LDA     TXTPTR
                STA     RBL
                LDA     TXTPTR+1
                STA     RBH
                INC     RCL
LPTRLS:         DEC     RCL
                BEQ     NTTRLS
                DECW    RBL
                LDA     (RBL)
                CMP     #' '
                BEQ     LPTRLS
NTTRLS:         CLC                    ; DX: the first character
                LDA     S1
                ADC     #1
                STA     RDL
                LDA     S1+1
                ADC     #0
                STA     RDH
                LDA     RCL
                JSR     STRAD2

; PUTNEW: DSCTMP's string the result: copied to the next temporary, the
; FAC at it. PUTTMP: DX's. String formula too complex when they are all used.
PUTNEW:         LDA     #<DSCTMP
                STA     RDL
                LDA     #>DSCTMP
                STA     RDH
PUTTMP:         LDA     TEMPPT
                STA     FACLO
                LDA     TEMPPT+1
                STA     FACLO+1
                LDA     #VT_STR
                STA     VALTYP
                LDY     #2
@m:             LDA     (RDL),Y
                STA     (TEMPPT),Y
                DEY
                BPL     @m
                CLC
                LDA     TEMPPT
                ADC     #3
                STA     TEMPPT
                BCC     :+
                INC     TEMPPT+1
:               CMP     #<(DSCTMP+3)   ; TEMPPT was DSCTMP: none free
                BNE     @ok
                LDA     TEMPPT+1
                CMP     #>(DSCTMP+3)
                BNE     @ok
                LDA     #ERRST
                JMP     ERROR
@ok:            LDA     (TXTPTR)
                RTS

; --- STRPRT (BISTRS.ASM 271) ---------------------------------------------------

; STROUI (BISTRS.ASM 247): print the zero-ended text at FBPTR+1 ($FOUT's,
; past the sign's place: LINPRT's). DSOUT: at FBPTR. A literal of it first
; (STRLIT, which reads at TXTPTR: the text pointer kept round it), then
; STRPRT.
STROUI:         INCW    FBPTR
DSOUT:          LDA     TXTPTR+1
                PHA
                LDA     TXTPTR
                PHA
                LDA     FBPTR
                STA     TXTPTR
                LDA     FBPTR+1
                STA     TXTPTR+1
                JSR     STRLIT
                PLA
                STA     TXTPTR
                PLA
                STA     TXTPTR+1
; STRPRT: print the FAC's string, and free it.
STRPRT:         JSR     FREFAC
                JSR     GETBCD
@l:             LDA     RDH
                BEQ     @r
                DEC     RDH
                LDA     (RCL)
                JSR     OUTDO
                CMP     #13
                BNE     :+
                JSR     CRFIN
:               INCW    RCL
                BRA     @l
@r:             RTS

; --- GETSPA, GARBAG (BISTRS.ASM 302) -------------------------------------------

; GETSPA: A characters from the string space: DX returns at them, A kept.
; With no room, a collection and once more; then Out of string space. (For a
; null string the 8086's flag says collected already.)
GETSPA:         STA     GSLEN
                LDX     #0
                CMP     #0
                BNE     :+
                INX
:               STX     GSDONE
TRYGI3:         SEC                    ; BX = FRETOP - the length
                LDA     FRETOP
                SBC     GSLEN
                STA     RBL
                LDA     FRETOP+1
                SBC     #0
                STA     RBH
                LDA     RBL            ; below STREND: no room
                CMP     STREND
                LDA     RBH
                SBC     STREND+1
                BCC     GARBAG
                LDA     RBL
                STA     FRETOP
                LDA     RBH
                STA     FRETOP+1
                CLC
                LDA     RBL
                ADC     #1
                STA     RDL
                LDA     RBH
                ADC     #0
                STA     RDH
                LDA     GSLEN
                RTS

GARBAG:         LDA     GSDONE
                BEQ     :+
                LDA     #ERRSO
                JMP     ERROR
:               INC     GSDONE
                JSR     GARBA2
                BRA     TRYGI3

; GARBA2: each pass finds the highest string not yet moved (below FRETOP,
; above STREND, so not a literal in the text) among the temporaries, the
; simple variables and the string arrays, and moves it up to FRETOP; FRETOP
; then goes below it, and again, until no string is left. Uses BX, CX, DX,
; SI, DI, T0 and T1, and its own GCMAX, GCVAR and TEMP8.
GARBA2:         LDA     MEMSIZ
                STA     RBL
                LDA     MEMSIZ+1
                STA     RBH
FNDVAR:         LDA     RBL
                STA     FRETOP
                LDA     RBH
                STA     FRETOP+1
                STZ     GCVAR          ; none seen this pass
                STZ     GCVAR+1
                LDA     STREND         ; and none below STREND counts
                STA     GCMAX
                LDA     STREND+1
                STA     GCMAX+1
                LDA     #<TEMPST
                STA     RBL
                LDA     #>TEMPST
                STA     RBH
TVAR:           LDA     RBL            ; the temporaries
                CMP     TEMPPT
                BNE     @t
                LDA     RBH
                CMP     TEMPPT+1
                BEQ     @v
@t:             JSR     DVARS
                BRA     TVAR
@v:             LDA     #<PRMPRV       ; the parameter blocks' chain, after
                STA     TEMP9          ; the simple variables
                LDA     #>PRMPRV
                STA     TEMP9+1
                LDA     ARYTAB         ; the simple variables
                STA     ARYTA2
                LDA     ARYTAB+1
                STA     ARYTA2+1
                LDA     VARTAB
                STA     RBL
                LDA     VARTAB+1
                STA     RBH
SVAR:           LDA     RBL
                CMP     ARYTA2
                BNE     @s
                LDA     RBH
                CMP     ARYTA2+1
                BEQ     ARYVAR
@s:             LDA     (RBL)          ; the type
                PHA
                LDY     #3             ; past the name: 4 and its extra characters
                LDA     (RBL),Y
                CLC
                ADC     #4
                ADC     RBL
                STA     RBL
                BCC     :+
                INC     RBH
:               PLA
                CMP     #VT_STR
                BNE     SKPVAR
                JSR     DVARS
                BRA     SVAR

SKPVAR:         CLC
                ADC     RBL
                STA     RBL
                BCC     SVAR
                INC     RBH
                BRA     SVAR

; ARYVAR (BISTRS.ASM 361): the next parameter block, walked as the simple
; variables are: TEMP9 at the link to it (PRMPRV's, at first, to PRMSTK:
; PARM1 itself), the block its link, its length and its entries. A zero link:
; the arrays.
ARYVAR:         LDA     (TEMP9)        ; DX: the next block
                TAX
                LDY     #1
                LDA     (TEMP9),Y
                BNE     @blk
                CPX     #0
                BEQ     ARYVA0         ; the end of the chain
@blk:           STA     TEMP9+1        ; TEMP9 at it, to go on from
                STX     TEMP9
                CLC                    ; BX past the link and the length
                TXA
                ADC     #4
                STA     RBL
                LDA     TEMP9+1
                ADC     #0
                STA     RBH
                LDY     #2             ; ARYTA2: BX + the length
                CLC
                LDA     (TEMP9),Y
                ADC     RBL
                STA     ARYTA2
                INY
                LDA     (TEMP9),Y
                ADC     RBH
                STA     ARYTA2+1
                JMP     SVAR

ARYVA0:         LDA     ARYTAB         ; the arrays
                STA     RBL
                LDA     ARYTAB+1
                STA     RBH
ARYVA4:         LDA     RBL
                CMP     STREND
                BNE     @a
                LDA     RBH
                CMP     STREND+1
                BNE     @a
                JMP     GRBPAS
@a:             LDA     (RBL)
                PHA                    ; the type
                LDY     #3
                LDA     (RBL),Y
                CLC
                ADC     #4
                TAY                    ; the size
                LDA     (RBL),Y
                STA     RCL
                INY
                LDA     (RBL),Y
                STA     RCH
                INY
                TYA                    ; BX past it
                CLC
                ADC     RBL
                STA     RBL
                BCC     :+
                INC     RBH
:               CLC                    ; TEMP8: the array's end
                LDA     RBL
                ADC     RCL
                STA     TEMP8
                LDA     RBH
                ADC     RCH
                STA     TEMP8+1
                PLA
                CMP     #VT_STR
                BEQ     @str
                LDA     TEMP8          ; not strings: past it
                STA     RBL
                LDA     TEMP8+1
                STA     RBH
                BRA     ARYVA4
@str:           LDA     (RBL)          ; past the dimensions, 2 bytes each
                ASL     A
                STA     RCL
                LDA     #0
                ROL     A
                STA     RCH
                SEC
                LDA     RBL
                ADC     RCL
                STA     RBL
                LDA     RBH
                ADC     RCH
                STA     RBH
ARYSTR:         LDA     RBL            ; each descriptor
                CMP     TEMP8
                BNE     @d
                LDA     RBH
                CMP     TEMP8+1
                BEQ     ARYVA4
@d:             JSR     DVARS
                BRA     ARYSTR

; DVARS: the descriptor at BX (BX left past it): the highest so far?
DVARS:          LDY     #1
                LDA     (RBL),Y
                STA     RDL
                INY
                LDA     (RBL),Y
                STA     RDH
                LDA     (RBL)
                TAX
                CLC
                LDA     RBL
                ADC     #3
                STA     RBL
                BCC     :+
                INC     RBH
:               TXA                    ; the null string
                BEQ     @r
                LDA     FRETOP         ; moved already: above FRETOP
                CMP     RDL
                LDA     FRETOP+1
                SBC     RDH
                BCC     @r
                LDA     GCMAX          ; not above the highest so far
                CMP     RDL
                LDA     GCMAX+1
                SBC     RDH
                BCS     @r
                LDA     RDL
                STA     GCMAX
                LDA     RDH
                STA     GCMAX+1
                LDA     RBL
                STA     GCVAR
                LDA     RBH
                STA     GCVAR+1
@r:             RTS

; GRBPAS: a pass done. The highest string up to FRETOP, its descriptor
; changed, FRETOP below it, and another pass; none: done.
GRBPAS:         LDA     GCVAR
                ORA     GCVAR+1
                BNE     :+
                RTS
:               SEC                    ; GCVAR: the descriptor
                LDA     GCVAR
                SBC     #3
                STA     GCVAR
                BCS     :+
                DEC     GCVAR+1
:               LDY     #1             ; DX: the data
                LDA     (GCVAR),Y
                STA     RDL
                INY
                LDA     (GCVAR),Y
                STA     RDH
                LDA     (GCVAR)        ; CX: its last byte
                CLC
                ADC     RDL
                STA     RCL
                LDA     RDH
                ADC     #0
                STA     RCH
                DECW    RCL
                LDA     FRETOP         ; BX: where that goes
                STA     RBL
                LDA     FRETOP+1
                STA     RBH
                JSR     BLTUC          ; CX: where the first went
                LDY     #1
                LDA     RCL
                STA     (GCVAR),Y
                INY
                LDA     RCH
                STA     (GCVAR),Y
                SEC                    ; FRETOP below it
                LDA     RCL
                SBC     #1
                STA     RBL
                LDA     RCH
                SBC     #0
                STA     RBH
                JMP     FNDVAR

; --- CAT (BISTRS.ASM 496) ------------------------------------------------------

; "+" with a string on the left (TSTOP saw it): the next operand, which must
; be a string, joined to it, and back to TSTOP. CH: the old precedence.
CAT:            LDA     RCH            ; back on, for RETAOP
                JSR     SPUSHA
                LDX     #FACLO         ; the first's descriptor
                LDA     #2
                JSR     SPUSH
                JSR     EVAL           ; the second
                LDX     #S1
                LDA     #2
                JSR     SPOP           ; S1: the first
                JSR     CHKSTR
                LDA     FACLO          ; S2: the second
                STA     S2
                LDA     FACLO+1
                STA     S2+1
                LDA     (S1)
                CLC
                ADC     (S2)
                BCC     :+
                LDA     #ERRLS
                JMP     ERROR
:               JSR     STRINI         ; the space
                LDA     S2             ; both freed
                STA     RDL
                LDA     S2+1
                STA     RDH
                JSR     FRETMP
                LDA     S1
                STA     RBL
                LDA     S1+1
                STA     RBH
                JSR     FRETM2
                LDA     DSCTMP+1       ; DX: the copy
                STA     RDL
                LDA     DSCTMP+2
                STA     RDH
                LDA     S1
                STA     RBL
                LDA     S1+1
                STA     RBH
                JSR     MOVINS
                LDA     S2
                STA     RBL
                LDA     S2+1
                STA     RBH
                JSR     MOVINS
                JSR     PUTNEW
                JMP     TSTOP

; MOVINS: BX's string to DX. MOVSTR: A bytes from CX to DX; both left past.
MOVINS:         LDA     (RBL)
                PHA
                LDY     #1
                LDA     (RBL),Y
                STA     RCL
                INY
                LDA     (RBL),Y
                STA     RCH
                PLA
MOVSTR:         TAX
                BEQ     @r
                LDY     #0
@m:             LDA     (RCL),Y
                STA     (RDL),Y
                INY
                DEX
                BNE     @m
                TYA
                CLC
                ADC     RCL
                STA     RCL
                BCC     :+
                INC     RCH
:               TYA
                CLC
                ADC     RDL
                STA     RDL
                BCC     @r
                INC     RDH
@r:             RTS

; --- FRESTR, FREFAC, FRETMP, FRETMS (BISTRS.ASM 573) ---------------------------

; FRETMP: the descriptor at DX freed if it is the last temporary, and its
; data too if that is the lowest in the string space. BX returns at it
; (still good until the next temporary). FRESTR: the FAC's, which must be a
; string; FREFAC: the FAC's; FRETM2: BX's.
FRESTR:         JSR     CHKSTR
FREFAC:         LDA     FACLO
                STA     RBL
                LDA     FACLO+1
                STA     RBH
FRETM2:         LDA     RBL
                STA     RDL
                LDA     RBH
                STA     RDH
FRETMP:         JSR     FRETMS
                PHP
                LDA     RDL
                STA     RBL
                LDA     RDH
                STA     RBH
                PLP
                BNE     NOTLST
                SEC                    ; its data at FRETOP+1?
                LDA     RCL
                SBC     #1
                TAX
                LDA     RCH
                SBC     #0
                CPX     FRETOP
                BNE     NOTLST
                CMP     FRETOP+1
                BNE     NOTLST
                LDA     (RBL)          ; then FRETOP up past it
                CLC
                ADC     FRETOP
                STA     FRETOP
                BCC     NOTLST
                INC     FRETOP+1
NOTLST:         RTS

; FRETMS: if DX is the last temporary, it is freed: Z set. CX: the last
; temporary's data; BX: the last temporary.
FRETMS:         SEC
                LDA     TEMPPT
                SBC     #3
                STA     RBL
                LDA     TEMPPT+1
                SBC     #0
                STA     RBH
                LDY     #1
                LDA     (RBL),Y
                STA     RCL
                INY
                LDA     (RBL),Y
                STA     RCH
                LDA     RBL
                CMP     RDL
                BNE     @r
                LDA     RBH
                CMP     RDH
                BNE     @r
                LDA     RBL
                STA     TEMPPT
                LDA     RBH
                STA     TEMPPT+1
                LDA     #0
@r:             RTS

; --- LEN ASC CHR$ SPACE$ (BISTRS.ASM 619) --------------------------------------

; From FUNDSP, the argument in the FAC, back through LABBCK.
LEN:            JSR     LEN1
                JMP     SNGFLT

LEN1:           JSR     FRESTR         ; BX: the descriptor
                STZ     RDH            ; (for VAL)
                LDA     (RBL)          ; the length, Z by it
                RTS

ASC:            JSR     ASC2
                JMP     SNGFLT

ASC2:           JSR     LEN1
                BNE     :+
                JMP     FCERR          ; a null string
:               LDY     #1
                LDA     (RBL),Y
                STA     RDL
                INY
                LDA     (RBL),Y
                STA     RDH
                LDA     (RDL)
                RTS

CHR:            JSR     STRIN1         ; the space first
                JSR     CONINT         ; DL: the code, at most 255
SETSTR:         LDA     DSCTMP+1
                STA     RBL
                LDA     DSCTMP+2
                STA     RBH
                LDA     RDL
                STA     (RBL)
FINBCK:         JMP     PUTNEW

SPACE:          JSR     CONINT         ; DL: how many
                LDA     #' '
SPACE2:         PHA                    ; A: the character
                LDA     RDL
                JSR     STRINI
                TAY
                PLA
                CPY     #0
                BEQ     FINBCK
                LDX     DSCTMP+1
                STX     RBL
                LDX     DSCTMP+2
                STX     RBH
@f:             DEY
                STA     (RBL),Y
                BNE     @f
                BRA     FINBCK

;@@ p3/bistrs.s
; BISTRS.ASM's STRING$ and MID$ as a statement, in block P3 (hw/oodos.md,
; "The plan, phase 7"), each reached by its resident stub (res/far3.s), and
; PRINT USING's way into LEFT$ (7b step d):
;
;   STRNGS    STRING$(n, code) and STRING$(n, string$): n of one character,
;             through the resident SPACE$'s code (SPACE2)
;   LEFTUS    LEFT$ of BX's string to CH characters, for PRINUS's string
;             fields (p3/biprtu.s)
;   LHSMID   MID$(a$, n[, m]) = b$: b$'s characters into a$ from its n-th,
;             at most m of them and never past a$'s end; a$ copied into the
;             string space first if it is a literal in the program
;
; What the 8086 keeps on its stack across a formula (STRING$'s count, MID$'s
; descriptor and numbers) goes on the BASIC stack: the formula may reach P3
; itself. The far call rule: STRING$ ends in SPACE2, a tail call into
; resident code that returns to EVAL's caller (the 8086's FINBCK pops the
; return into STRING$ for the same end); MID$ returns by RTS.
;@@

; --- STRING$ (BISTRS.ASM 659) ------------------------------------------------------------

; From EVAL, TXTPTR at STRING$: "(", the count (GETBYT: 0..255), ",", a
; formula, ")". A string's first character (ASC2: a null string is Illegal
; function call), or a number 0..255 (CONINT).
STRNGS:         JSR     CHRGTR
                JSR     SYNCHR
                .byte   '('
                JSR     GETBYT         ; the length
                LDA     RDL
                JSR     SPUSHA
                JSR     SYNCHR
                .byte   ','
                JSR     FRMEVL         ; the character
                JSR     SYNCHR
                .byte   ')'
                JSR     GETYP
                BEQ     STRSTR         ; a string
                JSR     CONINT         ; its code
                BRA     CALSPA

; STRSTR (BISTRS.ASM 679)
STRSTR:         JSR     ASC2
; CALSPA (BISTRS.ASM 680): the count back in DL, the character in A.
CALSPA:         PHA
                JSR     SPOPA
                STA     RDL
                PLA
                JMP     SPACE2

; --- LEFT$ RIGHT$ MID$ (BISTRS.ASM 707) ----------------------------------------

; From ISFUN, the string's descriptor and the first number on the BASIC
; stack, the number on top, TXTPTR after it; back to FRMEVL directly.
LEFT:           JSR     PREAM
                LDA     #0             ; LEFT$ keeps the start
LEFT3:          STA     RCL            ; CL: the offset
                LDX     #RBL
                LDA     #2
                JSR     SPOP           ; BX: the descriptor
LEFT2:          LDA     (RBL)          ; CH characters, or all there are
                CMP     RCH
                BCC     ALLSTR
                LDA     RCH
                BRA     :+
ALLSTR:         STZ     RCL
:               STA     SLEN
                LDA     RBL
                STA     S1
                LDA     RBH
                STA     S1+1
                LDA     RCL
                PHA
                LDA     SLEN
                JSR     GETSPA         ; DX: the space
                PLA                    ; CX: the data, after any collection,
                LDY     #1             ; and the offset
                CLC
                ADC     (S1),Y
                STA     RCL
                INY
                LDA     (S1),Y
                ADC     #0
                STA     RCH
                LDA     SLEN
                JSR     STRAD2
                JSR     MOVSTR
                LDA     S1             ; the argument freed
                STA     RDL
                LDA     S1+1
                STA     RDH
                JSR     FRETMP
                JMP     PUTNEW

RIGHT:          JSR     PREAM
                LDA     (SSP)          ; the descriptor, left on the stack
                STA     RDL
                LDY     #1
                LDA     (SSP),Y
                STA     RDH
                LDA     (RDL)          ; the offset: the length less CH
                SEC
                SBC     RCH
                BRA     LEFT3

; --- LEFTUS (BISTRS.ASM 718) -------------------------------------------------------------

; BX the descriptor, CH the characters wanted, CL 0 (the offset). The
; 8086's LEFTUS is a dummy push and LEFT$'s own code (LEFT2): here the
; resident LEFT2, a tail call whose PUTNEW returns to PRINUS with the FAC at
; the new temporary.
LEFTUS:         JMP     LEFT2

MID:            JSR     PREAM2         ; CH: the start
                LDA     RCH
                BNE     :+
                JMP     FCERR
:               JSR     SPUSHA
                LDA     (TXTPTR)
                JSR     MIDRST         ; DL: the length
                JSR     SPOPA
                PHA
                LDX     #RBL
                LDA     #2
                JSR     SPOP           ; BX: the descriptor
                PLA
                DEC     A
                CMP     (RBL)          ; past the end: the null string
                BCC     :+
                STZ     RCH
                JMP     LEFT2
:               STA     RCL
                LDA     (RBL)
                SEC
                SBC     RCL
                CMP     RDL
                STA     RCH
                BCC     @l2
                LDA     RDL
                STA     RCH
@l2:            JMP     LEFT2

; VAL (BISTRS.ASM 792): $FINDB on the string's text, a zero put past it
; for the while (the byte there kept: it may be the next string's).
VAL:            JSR     LEN1           ; BX: the descriptor, A the length
                BNE     :+
                JMP     SNGFLT         ; "": 0
:               STA     RDL
                LDY     #1             ; S1: the data
                LDA     (RBL),Y
                STA     S1
                INY
                LDA     (RBL),Y
                STA     S1+1
                CLC                    ; S2: the byte past it
                LDA     S1
                ADC     RDL
                STA     S2
                LDA     S1+1
                ADC     #0
                STA     S2+1
                LDA     (S2)
                PHA
                LDA     S2
                PHA
                LDA     S2+1
                PHA
                LDA     #0
                STA     (S2)
                SEC                    ; the text pointer before it, so
                LDA     S1             ; CHRGTR skips leading spaces
                SBC     #1
                STA     TXTPTR
                LDA     S1+1
                SBC     #0
                STA     TXTPTR+1
                JSR     CHRGTR
                JSR     FINDBL
                PLA                    ; the byte back
                STA     S2+1
                PLA
                STA     S2
                PLA
                STA     (S2)
                RTS

; PREAM: ")" and the number off the BASIC stack, CH (DX) its value. PREAM2:
; without the ")".
PREAM:          JSR     SYNCHR
                .byte   ')'
PREAM2:         LDX     #RDL
                LDA     #2
                JSR     SPOP
                LDA     RDL
                STA     RCH
                RTS

; --- INSTR (BISTRS.ASM 855) ----------------------------------------------------

; From EVAL, TXTPTR at INSTR: INSTR([I,]S1$,S2$), the position of S2$ in
; S1$ from I (or 1), or 0; I if S2$ is null and I is within S1$. In the
; search, S1 and S2 keep where it started in S1$ and S2$, ATEMP3 the counts
; there and GCMAX the counts at the first (no allocation happens here).
INSTR:          JSR     CHRGTR
                JSR     FRMPRN
                JSR     GETYP
                BNE     @num
                LDA     #1             ; a string: from 1
                JSR     SPUSHA
                BRA     WUZSTR
@num:           JSR     CONINT
                LDA     RDL
                BNE     :+
                JMP     FCERR          ; not from 0
:               JSR     SPUSHA
                JSR     SYNCHR
                .byte   ','
                JSR     FRMEVL
                JSR     CHKSTR
WUZSTR:         JSR     SYNCHR
                .byte   ','
                LDX     #FACLO         ; S1$
                LDA     #2
                JSR     SPUSH
                JSR     FRMEVL
                JSR     SYNCHR
                .byte   ')'
                JSR     FRESTR         ; S2$, freed
                LDA     RBL
                STA     S2
                LDA     RBH
                STA     S2+1
                LDX     #S1
                LDA     #2
                JSR     SPOP
                JSR     SPOPA          ; the start
                PHA
                LDA     S1
                STA     RBL
                LDA     S1+1
                STA     RBH
                JSR     FRETM2         ; S1$ freed
                PLA
                STA     RCH            ; CH: the start as given
                DEC     A
                STA     RCL            ; CL: the offset
                CMP     (S1)
                BCS     RETZR1         ; past S1$: 0
                LDA     (S2)
                BNE     :+
                LDA     RCH            ; S2$ null: the start
                JMP     SNGFLT
:               LDY     #1             ; BX: S1$ from the offset
                LDA     (S1),Y
                CLC
                ADC     RCL
                STA     RBL
                INY
                LDA     (S1),Y
                ADC     #0
                STA     RBH
                LDA     (S1)           ; CH: what is left of S1$
                SEC
                SBC     RCL
                STA     RCH
                STA     GCMAX+1
                LDA     RCL
                STA     GCMAX
                LDA     (S2)           ; CL: S2$'s length; DX its data
                STA     RCL
                LDY     #1
                LDA     (S2),Y
                STA     RDL
                INY
                LDA     (S2),Y
                STA     RDH
CHK1:           LDA     RBL
                STA     S1
                LDA     RBH
                STA     S1+1
                LDA     RDL
                STA     S2
                LDA     RDH
                STA     S2+1
                LDA     RCL
                STA     ATEMP3
                LDA     RCH
                STA     ATEMP3+1
CHK:            LDA     (RDL)
                CMP     (RBL)
                BNE     OHWELL
                INCW    RDL
                DEC     RCL
                BEQ     GOTSTR         ; all of S2$
                INCW    RBL
                DEC     RCH
                BNE     CHK
RETZR1:         LDA     #0             ; S1$ ended
                JMP     SNGFLT

GOTSTR:         LDA     GCMAX+1        ; the position
                SEC
                SBC     ATEMP3+1
                CLC
                ADC     GCMAX
                INC     A
                JMP     SNGFLT

OHWELL:         LDA     ATEMP3         ; from the next character
                STA     RCL
                LDA     ATEMP3+1
                STA     RCH
                LDA     S2
                STA     RDL
                LDA     S2+1
                STA     RDH
                LDA     S1
                STA     RBL
                LDA     S1+1
                STA     RBH
                INCW    RBL
                DEC     RCH
                BNE     CHK1
                BRA     RETZR1

; --- LHSMID (BISTRS.ASM 974) -------------------------------------------------------------

; From ISMID, TXTPTR at the "(" after MID$. a$'s descriptor (PTRGET's PTR)
; on the BASIC stack. If a$'s text is above STREND (the string space) or at
; or below TXTTAB (a buffer: a FIELDed string's, 7c), it stays; else it is a
; literal in the program, copied (STRCPY) and the copy's descriptor put in
; a$'s (VMOVE, 3 bytes). Then n (GETBYT; 0 is Illegal function call), m
; (MIDRST: 255 if there is none; and ")"), "=" and b$, whose temporary is
; freed (FRESTR: its text stays until something is allocated).
LHSMID:        JSR     SYNCHR
                .byte   '('
                JSR     PTRGET         ; a string variable
                JSR     CHKSTR
                LDX     #PTR           ; its descriptor
                LDA     #2
                JSR     SPUSH
                LDY     #1             ; DX: its text
                LDA     (PTR),Y
                STA     RDL
                INY
                LDA     (PTR),Y
                STA     RDH
                LDA     STREND         ; in the string space already?
                CMP     RDL
                LDA     STREND+1
                SBC     RDH
                BCC     NCPMID
                LDA     TXTTAB         ; a FIELDed string's?
                CMP     RDL
                LDA     TXTTAB+1
                SBC     RDH
                BCS     NCPMID
; NCP1 (BISTRS.ASM 994): the literal copied into the string space.
NCP1:           LDA     PTR
                STA     RBL
                LDA     PTR+1
                STA     RBH
                JSR     STRCPY         ; DX: DSCTMP
                LDA     (SSP)          ; the descriptor, still on the stack
                STA     PTR
                LDY     #1
                LDA     (SSP),Y
                STA     PTR+1
                LDY     #2             ; VMOVE: the copy's descriptor into it
@m:             LDA     DSCTMP,Y
                STA     (PTR),Y
                DEY
                BPL     @m
; NCPMID (BISTRS.ASM 1000)
NCPMID:         JSR     SYNCHR
                .byte   ','
                JSR     GETBYT         ; n, the offset
                LDA     RDL            ; not zero (the 8086's OR AL,AL)
                BNE     :+
                JMP     FCERR
:               JSR     SPUSHA
                LDA     (TXTPTR)       ; the current character
                JSR     MIDRST         ; DL: m, or 255; and ")"
                LDA     RDL
                JSR     SPUSHA
                JSR     FRMEQL         ; "=" and b$
                JSR     FRESTR         ; BX: its descriptor, freed
                LDA     RBL            ; DX: b$'s descriptor
                STA     RDL
                LDA     RBH
                STA     RDH
                JSR     SPOPA          ; CL: m
                STA     RCL
                JSR     SPOPA          ; CH: n
                STA     RCH
                LDX     #RBL           ; BX: a$'s descriptor
                LDA     #2
                JSR     SPOP
                LDA     RCL            ; m 0: nothing
                BNE     :+
                RTS
:               LDA     (RBL)          ; a$'s length less n
                SEC
                SBC     RCH
                BCS     :+
                JMP     FCERR          ; n past a$'s end
:               INC     A              ; the characters from n on
                CMP     RCL            ; more than m: m
                BCC     BIGLEN
                LDA     RCL
; BIGLEN (BISTRS.ASM 1040): BX at a$'s n-th character, CH the count there.
BIGLEN:         PHA
                LDA     RCH            ; CX: the offset, n - 1
                DEC     A
                LDY     #1
                CLC
                ADC     (RBL),Y
                TAX
                INY
                LDA     (RBL),Y
                ADC     #0
                STX     RBL
                STA     RBH
                PLA
                STA     RCH            ; B: a$'s count
                LDA     (RDL)          ; C: b$'s length
                STA     RCL
                LDY     #1             ; DX: b$'s text
                LDA     (RDL),Y
                TAX
                INY
                LDA     (RDL),Y
                STX     RDL
                STA     RDH
                LDA     RCL            ; b$ null: done
                BNE     MIDSLP
                RTS

; MID$LP (BISTRS.ASM 1072): to the end of b$ or of a$'s count.
MIDSLP:         LDA     (RDL)
                STA     (RBL)
                INCW    RDL
                INCW    RBL
                DEC     RCL
                BNE     :+
                RTS
:               DEC     RCH
                BNE     MIDSLP
                RTS

; MIDRST: MID$'s third argument, or 255; and ")".
MIDRST:         LDX     #$FF
                STX     RDL
                CMP     #')'
                BEQ     MID2
                JSR     SYNCHR
                .byte   ','
                JSR     GETBYT
MID2:           JSR     SYNCHR
                .byte   ')'
                RTS

; --- FRE (BISTRS.ASM 1097) -----------------------------------------------------

; FRE(x): the bytes between STREND and FRETOP; for a string, after a
; collection.
FRE:            JSR     GETYP
                BNE     CLCDIF
                JSR     FREFAC
                JSR     GARBA2
CLCDIF:         LDA     STREND
                STA     RDL
                LDA     STREND+1
                STA     RDH
                LDA     FRETOP
                STA     RBL
                LDA     FRETOP+1
                STA     RBH
                JMP     GIVDBL

.data

PRMPRV:         .addr   PRMSTK         ; the link to PRMSTK: GARBA2 walks PARM1 first
