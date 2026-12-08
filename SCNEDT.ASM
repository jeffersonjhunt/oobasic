; Derived from Microsoft GW-BASIC (1983).
; Copyright (c) Microsoft Corporation. MIT licence, see LICENSE.
;
; SCNEDT.ASM: the screen editor's line input. Microsoft's SCNEDT.ASM, translated from the 8086 to the 65816.

.include "OOBASIC.INC"

.export DSKCHP, EDITP, EDTBRK, ERREDT, PINLIN, QINLIN, SCINLN, SCNSEM, SINLIN
.import BUF, BUFLN2, BUFMIN, B_SCINLN, CHRGTR, CSRTYP, CSRX, CSRY, DOT, ERROR, FCERR, FNDLIN, F_EDIT, F_EDP6, FLHELD
.import F_EDPG, F_INST, INCHR, ITSCTC, KEYIN, KYBGET, LDRUN, LINOUT, LINSPC, MKINP, OUTDO, P6IN, P6OUT, PRELOD
.import PUTC, RBUF, SCNBRK, SCNMRK, SCNRDL, SCRMOD, SEMFLG, SETCSR, STCTYP, USERR, xBL, xCL, xDH, xDL

.macro  MOVB6   dst, src
                LDA     src
                STA     dst
.endmacro

.code

; --- PINLIN, QINLIN, INLIN (SCNEDT.ASM 132) --------------------------------------------

; PINLIN: a program line or a command (its trailing spaces and line feeds dropped). QINLIN: "? " first, INPUT's.
; INLIN, SINLIN: INPUT's line. Each returns TXTPTR at BUF-1 and C clear. (Loading a program, DSKCHI, is.)
PINLIN:         SEC
                BRA     INLIN0

QINLIN:         LDA     #'?'
                JSR     OUTDO
                LDA     #' '
                JSR     OUTDO
INLIN:
SINLIN:         CLC
INLIN0:         PHP
                JSR     FLHELD         ; the files' waiting bytes written
                PLP
                BIT     SCRMOD         ; on the screen, the screen's editor (C kept)
                BPL     :+
                JSL     B_SCINLN
                RTS
:               ROR     F_EDPG         ; bit 7: a program line
                LDX     #0             ; X: the characters given first
                LDA     PRELOD
                BEQ     @queue
                STZ     PRELOD
@pre:           LDA     BUF,X          ; ERREDT's line, to its zero
                BEQ     @queue
                INX
                CPX     #BUFLEN
                BCC     @pre
@queue:         JSR     KYBGET         ; then the keys typed ahead
                BCS     @go
                CPX     #BUFLEN
                BCS     @go
                STA     BUF,X
                INX
                BRA     @queue
@go:            STZ     BUF,X
                LDA     #BUFLEN        ; function 10's buffer: BUF-2 its size, BUF-1 the length
                STA     RBUF
                LDA     #<RBUF         ; at the DMA address, BUF's characters taken first
                LDX     #>RBUF
                LDY     #F_DMAOFF
                JSR     BDOS
                LDA     #0
                LDX     #0
                LDY     #C_READSTR
                JSR     BDOS
                LDX     BUFMIN         ; the length
                STX     T0
                LDA     #','           ; BUFMIN's comma back, for INPUT and READ
                STA     BUFMIN
                STZ     BUF,X
                LDY     #0             ; a ^C in it: the break
@cc:            CPY     T0
                BCS     @nocc
                LDA     BUF,Y
                INY
                CMP     #3
                BNE     @cc
                STZ     SEMFLG
                JMP     ITSCTC
@nocc:          BIT     F_EDPG         ; a program line: no trailing blanks or line feeds
                BPL     INCRTX2
@tr:            CPX     #0
                BEQ     @end
                LDA     BUF-1,X
                CMP     #' '
                BEQ     @dx
                CMP     #10
                BNE     @end
@dx:            DEX
                BRA     @tr
@end:           STZ     BUF,X
INCRTX2:        STZ     TTYPOS         ; function 10 echoed the CR
                LDA     SEMFLG         ; INPUT; keeps the line
                BNE     INCRTF2
                LDA     #10
                JSR     OUTDO
INCRTF2:        LDA     #<BUFMIN
                STA     TXTPTR
                LDA     #>BUFMIN
                STA     TXTPTR+1
                STZ     SEMFLG         ; CLRFLG
                STZ     F_EDPG
                CLC
                RTS

; SCNSEM (SCNEDT.ASM 216): INPUT's ";" after the keyword: no new line after
; the line typed.
SCNSEM:         CMP     #';'
                BNE     :+
                STA     SEMFLG
                JMP     CHRGTR
:               RTS

; --- ERREDT (SCNEDT.ASM 392) -------------------------------------------------------------

; After a Syntax error in a program line: that line to edit, as GW-BASIC's
; EDIT gives it (EREDIT). GW-BASIC lists it and leaves the cursor in it;
; here the line, as LIST shows it, is put in BUF (PRELOD) for the next line
; read, which function 10 shows and lets be edited as if just typed. The
; caller goes on to MAIN.
ERREDT:         STZ     ERRFLG
                LDA     ERRLIN         ; DX: the line
                STA     RDL
                LDA     ERRLIN+1
                STA     RDH
ERRED2:         LDA     RDL            ; direct, or 0: nothing
                AND     RDH
                CMP     #$FF
                BEQ     ERRED3
                LDA     RDL
                ORA     RDH
                BNE     EREDIT
ERRED3:         RTS

; EDITP (SCNEDT.ASM 321 EDIT): EDIT n or EDIT., which must end the statement (else Illegal function call); then
; EREDIT, as for ERREDT: the line into BUF to edit, or Undefined line number. The source doesn't check for a
; program: EDIT in one ends it, and MAIN offers the line. EREDIT returns; the stub drops NEWSTT's return and
; goes to MAIN, as EREDIT's POP BX and JMP MAIN do.
EDITP:          JSR     LINSPC         ; DX
                BEQ     EREDIT
                JMP     FCERR          ; EFCERR

EREDIT:
                LDA     RDL
                STA     DOT
                LDA     RDH
                STA     DOT+1
                JSR     FNDLIN
                BCS     :+
                JMP     USERR
:               LDA     RCL            ; the line's number, as LINPRT prints it
                STA     PTR
                LDA     RCH
                STA     PTR+1
                CLC                    ; the text, at the line + 4, kept
                LDA     RCL            ; (LINOUT takes CX)
                ADC     #4
                STA     KSRC
                LDA     RCH
                ADC     #0
                STA     KSRC+1
                LDY     #2
                LDA     (PTR),Y
                STA     RBL
                INY
                LDA     (PTR),Y
                STA     RBH
                JSR     LINOUT         ; at FBPTR
                LDX     #0
                LDY     #0
@n:             LDA     (FBPTR),Y
                BEQ     @sp
                CMP     #' '
                BEQ     :+
                STA     BUF,X
                INX
:               INY
                BRA     @n
@sp:            LDA     KSRC
                STA     TXTPTR
                LDA     KSRC+1
                STA     TXTPTR+1
                LDA     (TXTPTR)
                CMP     #9             ; a space unless it starts with a tab
                BEQ     :+
                LDA     #' '
                STA     BUF,X
                INX
:               TXA                    ; BUFLIN from there
                CLC
                ADC     #<BUF
                STA     KDP
                LDA     #>BUF
                ADC     #0
                STA     KDP+1
                STX     KCNT
                SEC
                LDA     #BUFLEN
                SBC     KCNT
                STA     KCNT
                JSR     BUFLN2
                LDA     #1
                STA     PRELOD
                RTS

;   DSKCHP          the line into BUF, its CR dropped, to a zero; TXTPTR at BUF-1 (BUFMIN); C set back if the
;                   file's end runs the program (INCHR's NOTCHN, GIO86.ASM: LDRUN)

; DSKCHP (SCNEDT.ASM 408, ISLOAD): bytes to BUF (DCIDX the 8086's BX, DCCNT
; its CL: room for BUFLEN), to a CR. A CR after an LF is dropped, and so is
; an LF that starts the line; a line longer than BUFLEN is Line buffer
; overflow (a file BASIC didn't write).
DSKCHP:         STZ     LDRUN
                LDA     #BUFLEN
                STA     DCCNT
                STZ     DCIDX
LOPBUF:         JSR     INCHR          ; (the file's end: INCHR's)
                LDX     DCIDX
                STA     BUF,X
                BIT     LDRUN          ; the end runs the program: at once, as
                BMI     FINLIN         ; the 8086's NOTCHN jumps to RUNC
                CMP     #13
                BNE     INOTCR
                LDA     BUF-1,X        ; after an LF: dropped (BUF-1 is BUFMIN, a comma)
                CMP     #10
                BEQ     LOPBUF
                BRA     FINLIN

INOTCR:         LDY     DCCNT
                BEQ     LTLONG
                CMP     #10            ; a leading LF: dropped
                BNE     INOTLF
                CPY     #BUFLEN
                BEQ     LOPBUF
INOTLF:         INC     DCIDX
                DEC     DCCNT
                BRA     LOPBUF

FINLIN:         STZ     BUF,X
                LDA     #<(BUF-1)
                STA     TXTPTR
                LDA     #>(BUF-1)
                STA     TXTPTR+1
                LDA     LDRUN          ; C: run (OO-2)
                ASL     A
                RTS

LTLONG:         LDA     #LBOERN
                JMP     ERROR

.segment "CODEB"

;   SCINLN    INLIN0 to INCRTF: C set a program line or command (PINLIN's),
;             clear INPUT's. The keys echoed through the screen driver,
;             which does the editing; at a CR the logical line read back
;             from the cells (SCNRDL) into BUF, a program line's trailing
;             blanks and line feeds dropped, the cursor past the line.
;             TXTPTR at BUF-1, C clear
;   EDTBRK    a break's (CNTCCN's): the cursor off, the editor's flags
;             cleared, the cursor past the logical line, AUTO ended
;
; DSKCHI (a program line from a file) is SCNEDT.ASM. OO-2: INLHLP, the edit key the IBM keyboard hasn't, isn't
; reached (Ctrl-A is a character); ERREDT's and EDIT's line and AUTO's number come as BUF's preload (PRELOD way
; for function 10), printed here first as the source prints them, so the line read back holds them: EDIT's with
; the cursor at its start (PRELOD 1), AUTO's with it after them (2).

SCINLN:         PHP
                JSR     P6IN
                PLP
                LDA     #0             ; SBB AL,AL: F_EDPG
                BCC     :+
                LDA     #$FF
:               STA     F_EDP6
                EOR     #$FF
                STA     MKINP          ; the 8086's ZF: an INPUT statement
                LDA     F_EDIT         ; (1: EDIT's line)
                LDX     PRELOD
                BEQ     INLIN1
                STZ     PRELOD         ; the preload printed, as the source prints it:
                STX     F_EDIT         ;   EDIT's line (1: ERED5's F_EDIT, the cursor to
                PHX                    ;   its start, SCNMRK's LSTART) or AUTO's number
                LDX     #0             ;   (2: the cursor after it, MAINA's LINPRT)
@p:             LDA     BUF,X
                BEQ     @e
                PHX
                JSR     PUTC
                PLX
                INX
                BNE     @p
@e:             PLA
INLIN1:         LDX     #$FF
                STX     F_EDIT
                JSR     SCNMRK

; INLLOP (SCNEDT.ASM 164): each key echoed, to a CR.
INLLOP:         CLC
                JSR     STCTYP
                JSR     KEYIN
                BCS     INL2BY
                CMP     #CHRRET
                BEQ     INLRET
                CMP     #254
                BEQ     INLLOP
                BRA     INLOP3

INL2BY:         CPX     #$FF
                BNE     INLOP0
                CMP     #CHRDEL
                BEQ     INLP0
                CMP     #' '
                BCS     INLOP0
INLP0:          CMP     #CHRRET
                BEQ     INLRET
INLOP0:         PHA
                TXA
                JSR     PUTC
                PLA
INLOP3:         JSR     PUTC
                BRA     INLLOP

; INLRET (SCNEDT.ASM 243): the logical line into BUF.
INLRET:         STZ     xBL
                LDA     #255
                STA     xCL
                MOVB6   xDL, CSRY
                MOVB6   xDH, CSRX
                JSR     SCNRDL
                LDX     xBL
                LDA     F_EDP6
                BEQ     INCRTX
@t:             CPX     #0             ; a program line: no trailing blanks or line feeds
                BEQ     INCRTX
                LDA     BUF - 1,X
                CMP     #' '
                BEQ     @d
                CMP     #CHRLNF
                BNE     INCRTX
@d:             DEX
                BRA     @t

INCRTX:         STZ     BUF,X
                LDA     SEMFLG
                BNE     INCRTF
                LDA     #CHRAPP        ; to the logical line's end
                JSR     PUTC
                STZ     F_EDIT
                LDA     #13            ; CRDO
                JSR     PUTC
                LDA     #10
                JSR     PUTC
INCRTF:         LDA     #<BUFMIN
                STA     TXTPTR
                LDA     #>BUFMIN
                STA     TXTPTR + 1
                JSR     CLRFLG
                JSR     P6OUT
                CLC
                RTS

; EDTBRK (SCNEDT.ASM 278), and SCNBRK.
EDTBRK:         JSR     P6IN
                STZ     CSRTYP
                JSR     SETCSR
                JSR     CLRFLG
                LDA     #CHRAPP
                STA     F_EDIT
                JSR     PUTC
                STZ     F_EDIT
                LDA     #13
                JSR     PUTC
                LDA     #10
                JSR     PUTC
                STZ     AUTFLG
                JSR     SCNBRK
                JMP     P6OUT

; CLRFLG (SCNEDT.ASM 299)
CLRFLG:         STZ     F_EDIT
                STZ     F_EDP6
                STZ     F_INST
                STZ     SEMFLG
                RTS

.data

DCIDX:          .res    1              ; the place in BUF
DCCNT:          .res    1              ; the room left
