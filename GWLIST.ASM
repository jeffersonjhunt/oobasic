; GWLIST.ASM @@HEADER@@ pieces: p2/gwlist.s, p2/gwmain.s, p8/gwmain.s

.include "OOBASIC.INC"

.export BUFLN2, DEL, DELETE, EDIT, EDTMAI, INPRET, INPUT, LINE, LIST, LLIST, LPRINT, LSTRDY, TSTANM
.import BUF, B_GLINEP, CHEAD, CHRGTR, CONFC1, CRDO, DEPTR, DOT, EDITP, ERROR, FCERR, FINI, FNDLIN, FOUT, FOUTH
.import FOUTO, INPUTP, ISFLIO, ISLET2, LINEP, LINPRT, LISTX, MAIN, NAMSCN, NULOPM, OUTDO, POLKEY, PROCHK
.import READY, REDDY, RESLST, SCNLIN, SCRMOD, SNERR, STPEND, SYNCHR

.code

;@@ p8/gwmain.s
; GWMAIN.ASM, translated: the home block's part of the interpreter's frame
; (hw/oodos.md, "The plan, phase 7": 7c's home block). The statement loop
; (NEWSTT, CHRGTR, GONE) is resident; these are the statements and the
; main loop it reaches only with the home block in W3, which no banked
; block calls:
;
;   FNDFOR             a FOR entry on the BASIC stack
;   FOR                FOR, its NEXT found (NXTSCN) and run once (NEXTS,
;                      p8/next86.s)
;   NXTSCN WNDSCN      the matching NEXT, or WEND (WHILE: p8/fiveo.s)
;   RETURN             RETURN [line] (GOSUB is resident: GOSUB2 shares it)
;   DEFSTR DEFINT      DEFSTR DEFINT DEFSNG DEFDBL: DEFTBL, for PTRGET
;   DEFREA DEFDBL
;   READY MAIN         "Ok" (READY's far call, FTSITE, resident), a line
;                      read, then run at once or crunched into the program;
;                      FINI clears and goes round again
;   LIST LLIST ...     P2's statements' stubs: LIST, LLIST, DELETE, EDIT
;   PRINT LPRINT ...   P1's statements' stubs: PRINT, LPRINT, INPUT, LINE
;                      INPUT, READ
;   CONT TON TOFF      CONT, TRON, TROFF (BIMISC.ASM's; 7e3's S1)
;
; Resident code reaches READY, GONE4 and FINI only through res/home.s, which
; sets the 6502's stack back to its base and far calls the home block, so W3
; holds the home block whenever this code runs.
;@@

; --- LIST, LLIST, DELETE: P2's statements ----------------------------------------------

; LIST: P2's LISTP lists; then, as GW-BASIC's LIST, NEWSTT's return dropped
; and READY. LLIST: the same to LPT1 (PTRFIL; READY's FINLPT puts it back).
; DELETE: P2's DELETP, which ends at FINI.
; (GW5, the owner's answer 9: no printer under OODOS 2.x: LLIST and LPRINT Device unavailable.)
LLIST:
LPRINT:         LDA     #68
                JMP     ERROR
                PHA                    ; PUSH, MOV, POP keeps them (Z: the
                LDA     #$FF           ; statement's end)
                STA     PTRFIL
                STA     PTRFIL+1
                PLA
                PLP
LIST:           JSR     LISTP
LSTRDY:         PLA
                PLA
                JMP     READY

DELETE:         JSR     DELETP

; EDIT (7b step c): P2's EDITP puts the line in BUF to edit (SCNEDT.ASM's
; EDIT and EREDIT); then NEWSTT's return dropped and MAIN, as EREDIT's POP
; BX and JMP MAIN. AUTO's stub (res/far3.s) ends here too.
EDIT:           JSR     EDITP
EDTMAI:         PLA
                PLA
                JMP     MAIN

; --- PRINT, LPRINT, INPUT, LINE INPUT, READ: P1's statements -----------------------

; Each a far call to P1 (p1/gio86.s, p1/gwmain.s), back to NEWSTT. INPUT
; and LINE INPUT return C set for a ^C (the 8086's JMP STPEND): STPEND pops
; NEWSTT's return, so it is called from here, with nothing of the far call
; left on the 6502's stack. (OODOS's function 10 gives the ^C as a
; character, and SINLIN's ITSCTC breaks at once, so 7a's SINLIN doesn't
; return that way.) LINE alone, the graphics' (7e1), is P5's GLINEP in
; screen mode (no hop through P1), and in console mode P1's LINEP, Advanced
; Feature as it was.
INPUT:          JSR     INPUTP
                BRA     INPRET

LINE:           CMP     #INPUT_TK
                BEQ     :+
                BIT     SCRMOD
                BPL     :+
                JSL     B_GLINEP
                RTS
:               JSR     LINEP
INPRET:         BCC     :+
                JMP     STPEND
:               RTS

;@@ p2/gwlist.s
; GWLIST.ASM, in block P2 (hw/oodos.md, "The plan, phase 7"):
;
;   LISTP          LIST's lines: a range (SCNLIN), each line's number and
;                  its text as BUFLIN gives it, to the console or (LLIST,
;                  PTRFIL set) LPT1, or to a file named after a comma (file
;                  0, opened for output by P4's NAMSCN and NULOPM); ^C
;                  between lines (POLKEY). LIST's resident stub then goes to
;                  READY, as GW-BASIC's LIST does (READY's FINPRT closes the
;                  file)
;   BUFLIN BUFLN2  a line's tokens back to text in BUF: the reserved words
;                  (with the spaces GW-BASIC puts round them), embedded
;                  constants through P1's $FOUT ($FOUTO, $FOUTH for &O and
;                  &H, "!" or "#" where the type needs it), REM's and DATA's
;                  text and strings as they are, :REM' as '
;   LISPRT         BUF out
;   TSTANM         a letter or digit?
;   DELETP         DELETE's range: "Ok" first, then the lines out; FINI
;
; BUFLIN's text pointer is TXTPTR (the 8086's BX), as CHRGTR and CONFC1 want
; it; KDP is its deposit pointer (CX), KCNT the room left (DH), KCH the
; character in hand (DL). The reserved word table is walked with PTR and
; KRP, so nothing need be pushed round it as the 8086 does.
;@@

; --- LIST (GWLIST.ASM 279) ---------------------------------------------------------------

; LISTP: A and the flags as CHRGTR left them after LIST. ", name": the
; listing goes to file 0, opened for output (LIST4's NAMSCN and NULOPM).
LISTP:          JSR     SCNLIN         ; RCL: the first line; LSTMAX the last number
                JSR     PROCHK         ; not even a line number of a protected program
                LDA     TEMP           ; the text after the range
                STA     TXTPTR
                LDA     TEMP+1
                STA     TXTPTR+1
                DECW    TXTPTR
                JSR     CHRGTR
                BEQ     LIST4
                LDA     PTRFIL         ; OO-1: LLIST (PTRFIL the printer's
                AND     PTRFIL+1       ; $FFFF) takes no name: Syntax error (the
                INC     A              ; IBM manual's p. 166; the source's falls
                BNE     :+             ; into LIST's)
                JMP     SNERR
:               JSR     SYNCHR
                .byte   ','
                LDA     RCH            ; PUSH CX: the first line, round them
                PHA
                LDA     RCL
                PHA
                JSR     NAMSCN         ; the file's name
                LDA     #MD_SQO        ; file 0 opened for output
                JSR     NULOPM
                PLA
                STA     RCL
                PLA
                STA     RCH
LIST4:          LDA     #$FF           ; CONT isn't changed by a ^C here
                STA     CURLIN
                STA     CURLIN+1
                LDA     RCL
                STA     LSTLIN
                LDA     RCH
                STA     LSTLIN+1
LSTLP:          LDA     LSTLIN
                STA     PTR
                LDA     LSTLIN+1
                STA     PTR+1
                LDA     (PTR)          ; the link: zero at the end
                LDY     #1
                ORA     (PTR),Y
                BNE     :+
                RTS
:               JSR     POLKEY         ; ^C?
                LDY     #2             ; its number, against the last
                LDA     LSTMAX
                CMP     (PTR),Y
                INY
                LDA     LSTMAX+1
                SBC     (PTR),Y
                BCS     :+
                RTS                    ; past the range
:               LDY     #2
                LDA     (PTR),Y
                STA     RBL
                STA     DOT
                INY
                LDA     (PTR),Y
                STA     RBH
                STA     DOT+1
                JSR     LINPRT         ; with no space before it
                CLC                    ; the text
                LDA     LSTLIN
                ADC     #4
                STA     TXTPTR
                LDA     LSTLIN+1
                ADC     #0
                STA     TXTPTR+1
                LDA     (TXTPTR)
                CMP     #9             ; a space after the number, but before a tab
                BEQ     NOSPAL
                LDA     #' '
                JSR     OUTDO
NOSPAL:         JSR     BUFLIN
                JSR     LISPRT
                JSR     CRDO
                LDA     LSTLIN         ; the next line
                STA     PTR
                LDA     LSTLIN+1
                STA     PTR+1
                LDA     (PTR)
                TAX
                LDY     #1
                LDA     (PTR),Y
                STX     LSTLIN
                STA     LSTLIN+1
                BRA     LSTLP

; LISPRT: BUF out, to its zero. (LISEOL, the PC screen's erase to the end
; of the line after a line feed, has no counterpart on the console.) To a
; file or a device (ISFLIO), a line feed is followed by a CR, as OUTCH1
; sends it (SCNEDT.ASM's OUTCH2: W9, 2026-11-15); the console needs none.
LISPRT:         LDX     #0
@c:             LDA     BUF,X
                BNE     :+
                RTS
:               JSR     OUTDO
                CMP     #10
                BNE     @n
                JSR     ISFLIO
                BEQ     @n
                LDA     #13
                JSR     OUTDO
@n:             INX
                BRA     @c

; --- BUFLIN (GWLIST.ASM 372) -------------------------------------------------------------

; The line's text at TXTPTR to BUF, at most BUFLEN characters (a longer
; line is cut, as GW-BASIC cuts it); BUFLN2: to KDP, KCNT at most. DORES:
; bit 0 in quotes, bit 1 in DATA, bit 2 in REM, where it is kept as it is.
; TEMPA: what went last: 0 a special character (no space before a word),
; 1 a name or number, $FF a reserved word (a space before a name or word).
BUFLIN:         LDA     #<BUF
                STA     KDP
                LDA     #>BUF
                STA     KDP+1
                LDA     #BUFLEN
                STA     KCNT
BUFLN2:         STZ     DORES
                STZ     TEMPA
                JSR     PROCHK         ; only if not protected
                BRA     PLOOP2

PLOOP:          INCW    KDP
                INCW    TXTPTR
                DEC     KCNT
                BNE     PLOOP2
                RTS                    ; the buffer full

PLOOP2:         LDA     (TXTPTR)
                STA     (KDP)
                BNE     :+
                RTS                    ; the end of the line
:               CMP     #OCTCON
                BCC     NTEMBL
                CMP     #DBLCON+1
                STA     KCH
                BCC     PRTVAR         ; an embedded constant: a space before it?
                CMP     #'"'
                BNE     BFCHKC
                LDA     DORES          ; quotes in and out
                EOR     #1
                STA     DORES
                LDA     #'"'
BFCHKC:         CMP     #':'           ; a colon ends DATA, but in quotes
                BNE     NTEMBL
                LDA     DORES
                LSR     A
                BCS     QTCOLN
                LDA     DORES
                AND     #$FD
                STA     DORES
QTCOLN:         LDA     #':'
NTEMBL:         ORA     #0
                BPL     :+
                JMP     PLOOPR         ; a reserved word
:               STA     KCH
                CMP     #'.'           ; part of a name
                BEQ     PRTVAR
                JSR     TSTANM
                BCC     PRTVAR
                LDA     #0             ; special
                BRA     PLOOPH

PRTVAR:         LDA     TEMPA          ; after a reserved word: a space
                BEQ     PLOOPG
                INC     A
                BNE     PLOOPG
                LDA     #' '
                STA     (KDP)
                INCW    KDP
                DEC     KCNT
                BNE     PLOOPG
                RTS

PLOOPG:         LDA     #1
PLOOPH:         STA     TEMPA
                LDA     KCH
                CMP     #OCTCON
                BCC     PLOOPZ
                CMP     #DBLCON+1
                BCS     PLOOPZ
                JMP     NUMLIN

PLOOPZ:         STA     (KDP)          ; (again, after a space)
                JMP     PLOOP

; PLOOPR: a reserved word's byte. In quotes, DATA or REM it is a character
; (but REM's ' : the :REM before it taken back); else the word.
PLOOPR:         LDA     DORES
                LSR     A
                BCS     GPLOOP         ; in quotes
                LSR     A
                LSR     A
                BCC     CHKDRS
                LDA     (TXTPTR)       ; REM: its ' after ":REM"?
                CMP     #SNGQTK
                BNE     NOSNGQ
                SEC                    ; the four characters before it
                LDA     KDP
                SBC     #4
                STA     PTR
                LDA     KDP+1
                SBC     #0
                STA     PTR+1
                LDY     #3
@m:             LDA     (PTR),Y
                TABY    CMP, MREM
                BNE     NOSNGQ
                DEY
                BPL     @m
                LDA     PTR            ; ":REM" taken back
                STA     KDP
                LDA     PTR+1
                STA     KDP+1
                CLC
                LDA     KCNT
                ADC     #4
                STA     KCNT
                BRA     RESEXP

NOSNGQ:         LDA     (TXTPTR)
GPLOOP:         JMP     PLOOP

CHKDRS:         LDA     DORES          ; in DATA
                AND     #2
                BNE     GPLOOP
                LDA     (TXTPTR)
                CMP     #DATA_TK
                BNE     :+
                LDA     DORES          ; DATSET
                ORA     #2
                STA     DORES
                BRA     RESEXP
:               CMP     #REM_TK
                BNE     RESEXP
                LDA     DORES          ; REMSET
                ORA     #4
                STA     DORES
RESEXP:         LDA     (TXTPTR)       ; $FF: a function, the next byte its token
                CMP     #$FF
                BNE     NTFNTK
                INCW    TXTPTR
                LDA     (TXTPTR)
                AND     #$7F
NTFNTK:         INCW    TXTPTR
NTQTTK:         CMP     #ELSE_TK       ; ELSE: CRUNCH's colon before it taken back
                BNE     NOTELS
                DECW    KDP            ; (DECW takes A)
                INC     KCNT
                LDA     #ELSE_TK
NOTELS:         CMP     #WHILE_TK      ; WHILE: CRUNCH's "+" after it skipped
                BNE     BFNTWH
                LDA     (TXTPTR)
                CMP     #PLUSTK
                BNE     @nplus
                INCW    TXTPTR
@nplus:         LDA     #WHILE_TK
BFNTWH:         STA     KTRM           ; the token sought
                JSR     LISTX          ; an extended word?
                BCS     BUFRES
                LDA     #<(RESLST-1)
                LDX     #>(RESLST-1)
                CLC

; BUFRES: the word with token KTRM found in the table at A/X+1 (C set: the
; extended words', for LISTX), then put in the buffer with its spaces.
BUFRES:         STA     PTR
                STX     PTR+1
                ROR     KCOMMN         ; bit 7: an extended word
                LDA     #'A'-1         ; KLEAD: the table's first letter
                STA     KLEAD
RESSR3:         INC     KLEAD
RESSR1:         INCW    PTR
RESSRC:         LDA     PTR            ; KRP: the word's start
                STA     KRP
                LDA     PTR+1
                STA     KRP+1
RESSR2:         LDA     CPTR(PTR)
                BEQ     RESSR3         ; the end of a letter's table
                TAX
                INCW    PTR
                TXA
                BPL     RESSR2         ; to the word's last character
                LDA     CPTR(PTR)      ; its token
                CMP     KTRM
                BNE     RESSR1
                BIT     KCOMMN
                BMI     NTSPCH         ; an extended word: no special cases
                CMP     #USR_TK        ; USR and FN: no space before what follows
                BEQ     :+
                CMP     #FN_TK
                BNE     NTFNEX
:               LDA     KLEAD
                STA     KCH
                LDA     TEMPA          ; a space before it as before a word
                STZ     TEMPA
                ORA     #0
                BRA     MORLNZ

NTFNEX:         LDA     KLEAD          ; a special character: no spaces round it
                CMP     #'Z'+1
                BNE     NTSPCH
                STZ     TEMPA
                BRA     MORPUR

NTSPCH:         LDA     KLEAD
                STA     KCH
                LDA     TEMPA          ; a space after a name, number or word
                LDX     #$FF
                STX     TEMPA
                ORA     #0
MORLNZ:         BEQ     MORLN0
                LDA     #' '
                STA     (KDP)
                INCW    KDP
                DEC     KCNT
                BNE     MORLN0
                RTS                    ; (PPSWRT: the buffer full)

MORLN0:         LDA     KCH            ; the first letter
                BRA     MORLN1

MORPUR:         LDA     CPTR(KRP)      ; the rest of the word
                INCW    KRP
                STA     KCH
MORLN1:         AND     #$7F
                STA     (KDP)
                INCW    KDP
                DEC     KCNT
                BNE     :+
                RTS                    ; (PPSWRT)
:               ORA     KCH
                BPL     MORPUR         ; to the character with bit 7
                CMP     #'(' | $80     ; SPC( and TAB(: a space may follow
                BNE     NTSPCT
                STZ     TEMPA
NTSPCT:         BIT     KCOMMN         ; an extended word: past its second byte
                BPL     @nx
                INCW    TXTPTR
@nx:            JMP     PLOOP2

; TSTANM (GWLIST.ASM 660): C clear if A is a letter or a digit.
TSTANM:         JSR     ISLET2
                BCC     @r
                CMP     #'0'
                BCC     @no
                CMP     #'9'+1         ; C clear for a digit
@r:             RTS
@no:            SEC
                RTS

; NUMLIN (GWLIST.ASM 666): an embedded constant, by CONFC1 and $FOUT (&O and
; &H in their bases), its leading space dropped; "!" after a single, "#"
; after a double, unless its text says the type (a single's ".", or E or D).
NUMLIN:         DECW    TXTPTR
                JSR     CHRGTR         ; the constant scanned: CONSAV, CONTYP, CONTXT
                PHA
                JSR     CONFC1
                PLA
                CMP     #OCTCON
                BNE     :+
                JSR     FOUTO
                BRA     CONLIN
:               CMP     #HEXCON
                BNE     :+
                JSR     FOUTH
                BRA     CONLIN
:               JSR     FOUT
CONLIN:         LDA     CONSAV
                LDX     #'O'
                CMP     #OCTCON
                BEQ     SAVBAS
                LDX     #'H'
                CMP     #HEXCON
                BNE     NUMSLN
SAVBAS:         LDA     #'&'
                STA     (KDP)
                INCW    KDP
                DEC     KCNT
                BNE     :+
                RTS
:               TXA
                STA     (KDP)
                INCW    KDP
                DEC     KCNT
                BNE     NUMSLN
                RTS

NUMSLN:         LDX     #0             ; KCH: the type's character, or none
                LDA     CONTYP
                CMP     #VT_SNG
                BCC     TYPSET
                BNE     :+
                LDX     #'!'
                BRA     TYPSET
:               LDX     #'#'
TYPSET:         STX     KCH
                LDY     #0
                LDA     (FBPTR)        ; a leading space dropped
                CMP     #' '
                BNE     NUMSL2
                INY
NUMSL2:         LDA     (FBPTR),Y
                INY
                ORA     #0
                BEQ     NUMDN
                STA     (KDP)
                INCW    KDP
                DEC     KCNT
                BNE     :+
                RTS
:               LDX     CONTYP
                CPX     #VT_SNG
                BCC     NUMSL2         ; an integer: as it is
                BNE     DBLSCN         ; a double: "." doesn't say it
                CMP     #'.'
                BEQ     ZERE
DBLSCN:         CMP     #'D'
                BEQ     ZERE
                CMP     #'E'
                BNE     NUMSL2
ZERE:           STZ     KCH
                BRA     NUMSL2

NUMDN:          LDA     KCH
                BEQ     NOD
                STA     (KDP)
                INCW    KDP
                DEC     KCNT
                BNE     NOD
                RTS

NOD:            LDA     CONTXT         ; on past the constant
                STA     TXTPTR
                LDA     CONTXT+1
                STA     TXTPTR+1
                JMP     PLOOP2

; --- DELETE (GWLIST.ASM 771) -------------------------------------------------------------

; DELETE n, n-m, -m: the lines out (DEPTR first). The last must be a line
; of the program, and not before the first (else Illegal function call),
; and nothing may follow. "Ok" is printed first; then CHEAD from the first
; and FINI: DELETE doesn't come back.
DELETP:         JSR     SCNLIN         ; RCL: the first line
                LDA     RCH
                PHA
                LDA     RCL
                PHA
                JSR     DEPTR
                LDA     LSTMAX         ; the last must be there
                STA     RDL
                LDA     LSTMAX+1
                STA     RDH
                JSR     FNDLIN
                BCS     :+
                JMP     FCERR
:               PLA                    ; CX: the first; PTR2 the line after the last
                STA     RCL
                PLA
                STA     RCH
                LDA     RCL            ; the first before it
                CMP     PTR2
                LDA     RCH
                SBC     PTR2+1
                BCC     :+
                JMP     FCERR
:               LDA     TEMP           ; EOSCHK: nothing after the range
                STA     TXTPTR
                LDA     TEMP+1
                STA     TXTPTR+1
                DECW    TXTPTR
                JSR     CHRGTR
                BEQ     :+
                JMP     SNERR
:               LDA     #<REDDY
                STA     PTR
                LDA     #>REDDY
                STA     PTR+1
                JSR     STROUTC
                LDA     RCH            ; FINI's place
                PHA
                LDA     RCL
                PHA
                LDA     PTR2
                STA     RBL
                LDA     PTR2+1
                STA     RBH
                JSR     DEL
                PLA
                STA     RDL
                PLA
                STA     RDH
                JSR     CHEAD
                JMP     FINI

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

; DEL (GWLIST.ASM 816): the line at CX taken out, BX the next: the rest of
; the program moved down; VARTAB, ARYTAB and STREND where it ends (the
; variables go, as a replaced line may make BLTU collect).
DEL:            LDA     RCL
                STA     PTR
                LDA     RCH
                STA     PTR+1
                LDA     RBL
                STA     PTR2
                LDA     RBH
                STA     PTR2+1
MLOOP:          LDA     (PTR2)
                STA     (PTR)
                INCW    PTR
                INCW    PTR2
                LDA     PTR2
                CMP     VARTAB
                BNE     MLOOP
                LDA     PTR2+1
                CMP     VARTAB+1
                BNE     MLOOP
                LDA     PTR
                STA     VARTAB
                STA     ARYTAB
                STA     STREND
                LDA     PTR+1
                STA     VARTAB+1
                STA     ARYTAB+1
                STA     STREND+1
                RTS

.rodata

MREM:           .byte   ":REM"

.data

KCOMMN:         .res    1              ; BUFRES: bit 7, an extended word
