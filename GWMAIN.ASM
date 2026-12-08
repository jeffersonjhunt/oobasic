; GWMAIN.ASM @@HEADER@@ pieces: p1/fin.s, p1/gwmain.s, p1/peek.s, p1/strfn.s, p1/trans.s, p2/gwmain.s, p3/gwmain.s, p3/poke.s, p8/gwmain.s, res/bistrs.s, res/far3.s(own), res/gwmain.s, res/home.s(own), res/todo.s(own)

.include "OOBASIC.INC"

.ifdef TEST
.import ERRHOOK
.endif
.export AUTOP, BRKMSG, CHEAD, CHRGT2, CHRGTR, CLROV, CONFAC, CONFC1, DATA, DEFDBL, DEFINT, DEFREA, DEFSTR
.export DEPTR, DV0ERR, ELSES, ERROR, ERRORS, FCERR, FINI, FINIH, FINOVC, FNDFOR, FNDLIN, FOR, FORADV, FORSSP
.export FRMQNT, FRQINT, GONE2, GONE4, GOREADY, GOSPSH, GOSUB, GOTO, IFS, INPCOM, INPUTP, INTID2, INTIDX, LET
.export LETCN4, LINEP, LINGET, LINKER, LINSPC, MAIN, MOERR, NEWSTT, NFERR, NOTRFN, NOTSPK, ONGOTOP, OPTION
.export OVERR, PEEK, POKE, RANDOMP, READ, READY, REM, RENCRN, RESEQP, RESUME, RETURN, RUN, SCCPTR, SCNLIN
.export SNERR, TMERR, UFERR, USERR, WNDSCN
.import ADVERR, ALPTAB, BLTU, BRKTXT, BUF, BUFMIN, B_DSBYTE, CHKINT, CHKSTR, CHNRET, CLEARC, CMDERR, COMARM
.import CRDO, CRDONZ, CRUNCX, DATLIN, DATPTR, DDERR, DEFTBL, DEL, DLINE, DOCNVF, DOT, DSCTMP, DSKCHP, ENDCON
.import ENDFOR, ENDPRG, ERREDT, ERRTAB, ERRTXT, FADDS, FILIND, FILINP, FIN, FINDBL, FINLPT, FINPRT, FLGSCN
.import FORCNT, FORFLG, FORVAR, FRCINT, FRCSNG, FREFAC, FRETMS, FRMCHK, FRMEVL, FVALSV, GETBYT, GETIN2, GETSTK
.import GETYP, GOTRP, HFINI, HGONE4, HOMSTK, HPOLL, HREADY, HSUM, INEG2, INITFG, INPRT, ISFLIO, ISLET2, ISMID
.import KBUF, LINOUT, LINPRT, LINRES, LRUN, MAKUPL, MAKUPS, MEMSIZ, NEWSTX, NEXTS, NUMCON, NXTLIN, OCTCNS
.import OLDLIN, OLDTXT, ONE, ONEFLG, ONGOTP, ONTOK, OPTVAL, OUTDO, PINLIN, PRELOD, PROCHK, PRODIR, PTRGET
.import PTRGTN, QINLIN, REDDY, RESFIN, RNDMN2, RNDX, RSTTRP, RTNTXT, RUNC, RXCNT, SAVSEG, SCNERR, SCNSEM
.import SETGSB, SIGNS, SINLIN, SNGFLT, SPCTAB, SPOP, STKERR, STMDSP, STRCPY, STRLT2, STRLT3, STRLTI, STRPRT
.import SUBFLG, SYNCHR, SYSTME, TEMPST, TOCONS, TRPDEV, TSTANM, VMOVE, VSIGN

ERROD           = 4                    ; Out of DATA
ERRSN           = 2                    ; GWDATA.ASM's error numbers
ERRLBO          = 23                   ; Line buffer overflow
ERRUE           = 21                   ; Unprintable error
NONDSK          = 30                   ; the last of the errors before the disk's
DSKERR          = 49                   ; less one than the first disk error
LSTERR          = 77                   ; one past the last (OO-1: 75 and 76 added, p2/gwdata.s)
DSKER1          = DSKERR - NONDSK
ERRUE1          = ERRUE + DSKER1
F_TRPO          = T_ON                 ; GWMAIN.ASM 2172: after a trap's GOSUB, the trap
ERRRG           = 3
ERRFN           = 26
ERRWH           = 29
FORSIZ          = 20                   ; the BASIC stack's entries (the FOR section)
GOSSIZ          = 8
WHLSIZ          = 8
ERRNF           = 1                    ; GWDATA.ASM's error numbers
ERRFC           = 5
ERROV           = 6
ERRUS           = 8
ERRDV0          = 11
ERRTM           = 13
ERRUF           = 18
ERRNR           = 19
ERRRE           = 20
ERRMO           = 22

.code

;@@ res/home.s
; The way back into the home block (the project's own; hw/oodos.md, "The
; plan, phase 7": 7c's home block, p8/home.s). Start-up (INITSA) keeps the
; 6502's S in HOMSTK just before its far call into the home block, which
; never returns. Resident code that ends in the main loop, wherever W3 is
; (an error raised in a block, a ^C, P2's line entry), comes here: S set
; back to HOMSTK, which drops every far call's frame, then the far call
; again. So the stack under the home block is the same far call frame at
; every entry, never one more (SAVSTK would leave one at each).
;
;   GOREADY   READY (ERROR's message, ENDCON's end, ^C, start-up)
;   GOGON4    GONE4: ON ERROR's routine, TXTPTR at its line
;   FINI      P2's way to FINI, its name kept: P2's lines entered and
;             deleted end there
;
; ONTOK: ON's GOTO or GOSUB token, from P3's ONGOTOP to its home stub
; (p8/far3.s), zero otherwise.
;@@

GOREADY:        LDX     HOMSTK
                TXSS
                JSR     HREADY         ; never returns
GOGON4:         LDX     HOMSTK
                TXSS
                JSR     HGONE4
FINI:           LDX     HOMSTK
                TXSS
                JSR     HFINI

;@@ res/todo.s
; Stand-ins, the project's own: what the translated code calls but 7a hasn't
; translated yet, so it links and runs (the spike's stubs.s, at first). Each
; goes as its routine is translated; what is left at 7a's end is listed in the
; ledger (ledger.txt) as later sub-phases' work. (The errors, END, OUTDO,
; EVALX, OCTCNS, NEWSTX, ISMID and CHKINT went at step I1; PRINT and
; STROUI at step I2.)
;
;   NOTSPK        Illegal function call, for a function not translated yet
;
; (USR and FN went at 7b's step b: res/far3.s; GOTRP at step e: p3/bimisc.s.)
;@@

; The untranslated routines.
NOTSPK:         JMP     FCERR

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

; --- The BASIC stack's entries (GWMAIN.ASM 300, 1430, 2035; FIVEO.ASM 46) -------------
;
; FOR, GOSUB and WHILE leave an entry on the BASIC stack (the 8086's own
; stack: the spike's advice, so nothing walks page 1). Each is laid out as
; the 8086's, which keeps each an even length: a pad byte, then the token
; (the high byte of the 8086's word), then the rest, from the low address
; (SSP) up. FNDFOR and FNDWND walk them from SSP; the zero word STKINI puts
; at the bottom stops the walk, as anything not a FOR or a WHILE does.
;
;   FOR    +1 FOR_TK, +2 the loop variable, +4 the text of its NEXT, +6 the
;          step's sign (2 for a zero step), +7 VALTYP-3 (minus: an integer
;          loop), +8 the step (an integer's at +12, +8 unused), +12 the
;          limit (an integer's at +14), +16 the FOR's line, +18 the text at
;          the FOR statement's end: 20 bytes (the 8086's FORSZC is 19, the
;          pad not counted)
;   GOSUB  +1 GOSUB_TK, +2 an event's flag (0: a GOSUB; ON ... GOSUB is
;          7b's), +4 the line, +6 the text after its line number: 8 bytes
;   WHILE  +1 WHILE_TK, +2 the text after its WEND, +4 the text after the
;          WHILE, +6 its line: 8 bytes

; FNDFOR (GWMAIN.ASM 306): the FOR entry for the variable at DX (0: the
; first FOR), from SSP, past any WHILE. C set: found, FORPTR at the entry,
; DX its variable. C clear: not found, FORPTR at the entry that stopped the
; walk and A its token. (The 8086 says it in Z; A may be zero here.) LOOPER
; goes on from the entry at FORPTR.
FNDFOR:         LDA     SSP
                STA     FORPTR
                LDA     SSP+1
                STA     FORPTR+1
LOOPER:         LDY     #1             ; the entry's token
                LDA     (FORPTR),Y
                CMP     #WHILE_TK
                BNE     STKSRC
                LDA     #WHLSIZ        ; a WHILE: past it
LOOPNX:         JSR     FORADV
                BRA     LOOPER

STKSRC:         CMP     #FOR_TK        ; anything else ends the walk
                BEQ     :+
                CLC
                RTS
:               LDA     RDL            ; NEXT alone matches any
                ORA     RDH
                BNE     @var
                INY                    ; DX = the entry's variable
                LDA     (FORPTR),Y
                STA     RDL
                INY
                LDA     (FORPTR),Y
                STA     RDH
                SEC
                RTS
@var:           INY                    ; POPGOF: this variable's?
                LDA     (FORPTR),Y
                CMP     RDL
                BNE     @no
                INY
                LDA     (FORPTR),Y
                CMP     RDH
                BNE     @no
                SEC
                RTS
@no:            LDA     #FORSIZ
                BRA     LOOPNX

; FORADV: FORPTR up by A.
FORADV:         CLC
                ADC     FORPTR
                STA     FORPTR
                BCC     :+
                INC     FORPTR+1
:               RTS

; FORSSP: SSP, and SAVSTK's, at FORPTR: the stack cut there (the 8086's
; MOV SP,BX / MOV SAVSTK,BX).
FORSSP:         LDA     FORPTR
                STA     SSP
                STA     SAVSTK+1
                LDA     FORPTR+1
                STA     SSP+1
                STA     SAVSTK+2
                RTS

;@@ res/gwmain.s
; GWMAIN.ASM, translated: the resident part of the interpreter's frame.
;
;   ERROR SNERR ...    the errors' entry: the stacks reset, the message (P2's
;                      ERRPRT), then READY, or ON ERROR's trap (NTMDCN); the
;                      xxERR labels the code jumps to
;   FTSITE             READY's far call, timed by test_gwbasic_core
;   BAKSP              back over spaces after a number
;   PRGEND             the end of the program, or of a direct line
;   RUN                RUN and RUN line (RUN "file" is 7c's)
;   NEWSTT GONE        the statement fetcher and dispatch (STMDSP is the home
;                      block's, at HOMTAB)
;   TRPOLL GOSUB2      OO-1: the event traps' poll, NEWSTT's while a trap is
;                      on (7b step e); an event's GOSUB
;   CHRGTR CHRCON      the next character, and embedded constants
;   CONFC1             an embedded constant to the FAC
;   FNDLIN LOOP        find a line
;   LINGET             read a line number
;   GOTO               with the line number turned into a pointer (CONCH2)
;   DATA REM ELSES     skip a statement or the line
;   LET                (a string's copy: LETSTR, res/bistrs.s)
;   IFS                IF ... THEN ... ELSE
;   INTIDX             a subscript: a formula, a positive integer
;   GOSUB              GOSUB (GOSPSH: GOSUB2's too)
;
; The home block, P8 (7c, hw/oodos.md, "The plan, phase 7"), holds the rest
; of GWMAIN.ASM's frame that no banked block calls: FOR and NEXT, RETURN,
; the DEF types, READY and MAIN, and the statements' stubs (p8/gwmain.s).
; Start-up far calls it and never comes back, so W3 holds it whenever
; NEWSTT runs; NEWSTT dispatches into it by STMDSP, there too.
;
; Statements dispatch as in the 8086: NEWSTT is pushed as the return
; address, then the statement's (from STMDSP, less one) for CHRGTR's RTS to
; go to, so a statement starts with its first character in A and CHRGTR's
; flags: C set for a digit, Z for the end (":" or zero).
;
; The two stacks. SAVSTK holds both at a statement's start: the 6502's S,
; then the BASIC stack's SSP. An error (ERESET), a ^C (the OEM's ITSCTC)
; and RUN, NEW and CLEAR (STKINI, res/bimisc.s) set them back, which drops
; any far call's frame: so the main loop is never left inside a block. A
; block that would end at READY or MAIN (LIST, ERREDT) returns instead, and
; its caller goes on. An error or a ^C may come with a banked block in W3:
; READY and ON ERROR's GONE4 are reached from them by res/home.s, which
; sets S to the base and far calls the home block again.
;@@

; --- PRGEND (GWMAIN.ASM 384) ----------------------------------------------------------

; The end of the program or of a direct line: ENDCON, with no "Break". In ON
; ERROR's routine (ONEFLG), No RESUME.
PRGEND:         LDA     CURLIN
                AND     CURLIN+1
                CMP     #$FF
                BEQ     ENDCNJ
                LDA     ONEFLG
                BEQ     ENDCNJ
                LDA     #ERRNR
                JMP     ERROR

ENDCNJ:         JMP     ENDCON

; --- The errors (GWMAIN.ASM 423) ---------------------------------------------------------

; Each xxERR loads its number, as the 8086's MOV DL / skip chain does.
; DATSNE (GWMAIN.ASM 419): READ's Syntax error, in the DATA's line.
DATSNE:         LDA     DATLIN
                STA     CURLIN
                LDA     DATLIN+1
                STA     CURLIN+1
SNERR:          LDA     #ERRSN
                BRA     ERROR

DV0ERR:         LDA     #ERRDV0
                BRA     ERROR

NFERR:          LDA     #ERRNF
                BRA     ERROR

UFERR:          LDA     #ERRUF
                BRA     ERROR

REERR:          LDA     #ERRRE
                BRA     ERROR

OVERR:          LDA     #ERROV
                BRA     ERROR

MOERR:          LDA     #ERRMO
                BRA     ERROR

TMERR:          LDA     #ERRTM
                BRA     ERROR

FCERR:          LDA     #ERRFC         ; GWMAIN.ASM 1938 $FCERR

; ERROR (GWMAIN.ASM 455): error A (the 8086's DL). Before start-up is done
; (INITFG), P2's CMDERR says so and ends. Then ERL's line and the line for
; EDIT and LIST, the stacks back as the statement began, the line and text
; for CONT; then ON ERROR's trap (NTMDCN), or the message: "Syntax error
; in 20", on a line of its own. ERRESM is the way in for an error forced
; again (ON ERROR GOTO 0 in the handler, p3/gwmain.s RESTRP): ERRLIN and DOT
; as they were.
ERROR:
.ifdef TEST
                LDX     ERRHOOK+1      ; the math harness takes it?
                BEQ     :+
                JMPI    ERRHOOK
:
.endif
                STA     RDL
                STZ     NLONLY         ; files may be closed again (7c)
                LDA     INITFG
                BNE     INITOK
                JSR     CMDERR         ; never returns
INITOK:         LDA     CURLIN         ; ERRLIN, for ERL
                STA     ERRLIN
                LDA     CURLIN+1
                STA     ERRLIN+1
                STZ     MRGFLG         ; no CHAIN goes on (7c)
                STZ     CHNFLG
                AND     CURLIN
                CMP     #$FF
                BEQ     ERRESM         ; a direct line: DOT stays
                LDA     CURLIN
                STA     DOT
                LDA     CURLIN+1
                STA     DOT+1
ERRESM:         LDA     #<(ERRMOR-1)   ; CX: where STKERR returns to
                STA     RCL
                LDA     #>(ERRMOR-1)
                STA     RCH
; ERESET: the stacks as SAVSTK has them, then STKERR, which returns to CX.
ERESET:         LDX     SAVSTK
                TXSS
                LDA     SAVSTK+1
                STA     SSP
                LDA     SAVSTK+2
                STA     SSP+1
                JMP     STKERR

ERRMOR:         LDX     #RCL           ; the FNDFOR stopper STKERR pushed
                LDA     #2
                JSR     SPOP
                LDA     RDL
                STA     ERRFLG         ; for READY: a Syntax error edits its line
                LDA     SAVTXT         ; RESUME's
                STA     ERRTXT
                LDA     SAVTXT+1
                STA     ERRTXT+1
                LDA     ERRLIN
                AND     ERRLIN+1
                INC     A              ; the 8086's AL: zero for a direct line,
                TAY                    ; kept in Y for NTMDCN
                BEQ     NTMDCN         ; direct: no CONT
                LDA     ERRLIN
                STA     OLDLIN
                LDA     ERRLIN+1
                STA     OLDLIN+1
                LDA     SAVTXT
                STA     OLDTXT
                LDA     SAVTXT+1
                STA     OLDTXT+1
; NTMDCN (GWMAIN.ASM 501): ON ERROR's trap. With ONELIN 0, no trap. Else
; AL AND ONEFLG, as the 8086 has it: AL is zero for a direct line, so a
; direct line's error is always trapped, even in the handler; in a program
; line it is the line number's two bytes ANDed, plus one (not zero), so the
; handler's own error (ONEFLG $FF) is printed. Trapped: ONEFLG decremented,
; and the line ONELIN points at run (its link at TXTPTR, as GONE4 wants it),
; with both stacks as the statement began (ERESET), RESUME's text in ERRTXT.
NTMDCN:         LDA     ONELIN
                ORA     ONELIN+1
                BEQ     NOTRAP         ; no trapping
                TYA
                AND     ONEFLG
                BNE     NOTRAP         ; in the handler already: the message
                DEC     ONEFLG
                LDA     ONELIN
                STA     TXTPTR
                LDA     ONELIN+1
                STA     TXTPTR+1
                JMP     GOGON4         ; GONE4, with the home block back in W3

NOTRAP:         STZ     ONEFLG
                JSR     CRDONZ
                LDA     RDL
                JSR     ERRPRT         ; the message, " in " ERRLIN, P2's
                JMP     GOREADY        ; READY, in the home block (res/home.s)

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

; --- ERRPRT, ERRFIN (GWMAIN.ASM 511) -----------------------------------------------------

; ERRPRT: error A's message from ERRTAB (past the last, or one of its "?",
; Unprintable error; the disk errors, 50 on, follow the others in it), and
; ERRLIN. ERRFIN: the message at PTR, and line RBL; " in" and the line
; unless direct ($FFFF); start-up's own line 65534 ends GW-BASIC (SYSTME).
; Then the "not typed" mark, $FF, and back: the caller goes to READY.
ERRPRT:         CMP     #LSTERR
                BCS     UPERR
                CMP     #DSKERR+1
                BCS     NTDER2
                CMP     #NONDSK+1
                BCC     NTDERR
UPERR:          LDA     #ERRUE1
NTDER2:         SEC
                SBC     #DSKER1
NTDERR:         STA     KCH
                LDA     #<ERRTAB
                STA     PTR
                LDA     #>ERRTAB
                STA     PTR+1
LEPSKP:         LDA     CPTR(PTR)      ; past KCH messages
                INCW    PTR
                ORA     #0
                BNE     LEPSKP
                DEC     KCH
                BNE     LEPSKP
                LDA     ERRLIN
                STA     RBL
                LDA     ERRLIN+1
                STA     RBH
ERRFIN:         LDA     CPTR(PTR)
                CMP     #'?'           ; a gap in the table
                BNE     ERRFN1
                LDA     #ERRUE1
                BRA     NTDER2

ERRFN1:
                LDA     RBL            ; (GW7: start-up's line: said on the console)
                CMP     #<65534
                BNE     :+
                LDA     RBH
                CMP     #>65534
                BNE     :+
                JSR     TOCONS
:
                JSR     STROUTC
                LDA     RBL
                CMP     #<65534
                BNE     :+
                LDA     RBH
                CMP     #>65534
                BNE     :+
                JSR     CRDO
                JMP     SYSTME
:               LDA     RBL
                AND     RBH
                CMP     #$FF
                BEQ     :+
                JSR     INPRT
:               LDA     #$FF
                JMP     OUTDO

; BRKMSG (BIMISC.ASM 611, ENDCON's): "Break" and CURLIN.
BRKMSG:         LDA     #<BRKTXT
                STA     PTR
                LDA     #>BRKTXT
                STA     PTR+1
                LDA     CURLIN
                STA     RBL
                LDA     CURLIN+1
                STA     RBH
                BRA     ERRFIN

; --- READY, MAIN (GWMAIN.ASM 586) ----------------------------------------------------------

; READY: "Ok". FTSITE's far call to P1's FARTST, which does nothing, is the
; project's own: test_gwbasic_core times it, the built FARCALL's crossing
; (FTSITE is resident, res/gwmain.s, so its site is the resident core's).
; (The 8086's STPRDY pops the line ENDCON or LIST left on its stack; here
; nothing is left there, so STPRDY is READY.)
READY:
                JSR     FINLPT         ; LPT1 to its left margin
                JSR     CRDONZ
                LDA     #<REDDY
                STA     PTR
                LDA     #>REDDY
                STA     PTR+1
                JSR     STROUTC
REPINI:         LDA     ERRFLG         ; a Syntax error: its line to edit
                CMP     #ERRSN
                BNE     MAIN
                JSR     ERREDT

; MAIN: a line from the console. A blank one is read again; one starting
; with a number goes into the program; any other runs at once, from KBUF,
; as the end of a program would (CRUNCH leaves three zeros after it). In
; AUTO (AUTFLG), P3's MAINA offers the line's number first, and AUTAST
; skips the "*" offered after it (p3/gwmain.s). (PINLIN never returns C set
; on OODOS: a ^C breaks inside it, and CNTCCN ends AUTO, so the 8086's
; AUTFLG reset on that way back isn't needed.) While PTRFIL is a file (7c:
; LOAD or MERGE of a text file, file 0), the line is the file's, PINLIN's
; DSKCHI: P4 reads it whole into BUF (DSKCHP, one far call a line), and at
; the file's end, if the LOAD runs it, RUNC and NEWSTT, as INCHR's NOTCHN
; does (a CHAIN's end, CHNFLG, CHNRET and NEWSTT, as its LDREOF does); a
; direct statement in it is Direct statement in file (DIRDO), a
; line number too big isn't Syntax error.
MAIN:           STZ     RUNPND         ; (OO-1: an error on the way, no run)
                LDA     #$FF           ; CURLIN: direct
                STA     CURLIN
                STA     CURLIN+1
                LDA     #<ENDPRG
                STA     SAVTXT
                LDA     #>ENDPRG
                STA     SAVTXT+1
                LDA     AUTFLG         ; in an AUTO command?
                BEQ     NTAUTO
                JSR     MAINA          ; its line number into BUF, and "*"
NTAUTO:         JSR     ISFLIO         ; PINLIN's DSKCHI: a line of a file
                BEQ     @kbd           ; LOAD or MERGE reads as text
                JSR     DSKCHP         ; TXTPTR at BUF-1; C set: its end, run
                BCC     NTSTOP
                LDA     CHNFLG         ; a CHAIN's end: LDREOF's CHNRET (p8/chain.s;
                BEQ     :+             ; TXTPTR where NEWSTT starts)
                JSR     CHNRET
                JMP     NEWSTT
:               LDX     #0             ; OO-1: the file's last line, with no CR,
@w:             LDA     BUF,X          ; goes in first, as LOAD's does (the IBM
                BEQ     @run           ; manual's p. 306, RUN filespec loads it);
                INX                    ; FINIH then runs it. Only blanks and
                CMP     #' '           ; tabs: nothing to put in, the run at
                BEQ     @w             ; once (review round 1, F4)
                CMP     #9
                BEQ     @w
                DEC     RUNPND
                BRA     NTSTOP
@run:           JSR     RUNC           ; NOTCHN's RUNC and NEWSTT (INCHR's)
                JMP     NEWSTT
@kbd:           JSR     PINLIN         ; TXTPTR at BUF-1
                BCC     NTSTOP
                BRA     MAIN

NTSTOP:         JSR     CHRGTR
                INC     A              ; zero? (C kept)
                DEC     A
                BEQ     MAIN
                PHP                    ; C: a digit first
                JSR     LINGET
                BCC     MAINBX
                JSR     ISFLIO         ; a digit left over: the number is too
                BNE     MAINBX         ; big, unless the line is a file's
                JMP     SNERR

MAINBX:         JSR     BAKSP
                LDA     AUTFLG         ; AUTO: its "*" skipped
                BEQ     NTASTC
                JSR     AUTAST
NTASTC:         LDA     RDL            ; a line number: one space after it is dropped
                ORA     RDH
                BEQ     EDENT
                LDA     (TXTPTR)
                CMP     #' '
                BNE     EDENT
                INCW    TXTPTR
EDENT:          LDA     RDH            ; the line number, kept
                PHA
                LDA     RDL
                PHA
                JSR     CRUNCH         ; to KBUF; TXTPTR at KBUF-1, KCNT its length
                PLA
                STA     RDL
                PLA
                STA     RDH
                LDA     TXTPTR
                STA     SAVTXT
                LDA     TXTPTR+1
                STA     SAVTXT+1
                PLP
                BCS     :+
                JSR     ISFLIO         ; DIRDO: direct, from the keyboard; from
                BEQ     @dir           ; a file, Direct statement in file
                LDA     #ERRFDR        ; (ERFDR)
                JMP     ERROR
@dir:           JMP     GONE
:               JSR     EDENT2         ; into the program; it ends at FINI
; FINI: after the program has changed, the variables cleared, and MAIN.
FINIH:          JSR     RUNC           ; FINI (resident FINI, res/home.s, comes here)
                BIT     RUNPND         ; OO-1: a text file's last line put in by
                BPL     :+             ; a run (MAIN): now NEWSTT, as INCHR's
                JMP     NEWSTT         ; NOTCHN (RUNC done)
:               JMP     MAIN

;@@ p3/gwmain.s
; GWMAIN.ASM's ON, RESUME and ERROR statements, in block P3 (hw/oodos.md,
; "The plan, phase 7"), each reached by its resident stub (res/far3.s):
;
;   ONGOTOP   ON ERROR GOTO line (and GOTO 0, which in the handler forces
;             the error again: RESTRP), ON n GOTO and ON n GOSUB (NTONGS,
;             NTONG1, ISGOSU, LOOPON); ON event GOSUB (step e's: NTOERR,
;             ONGSB0, RSTRAP, with p3/gwsts.s's ONGOTP and SETGSB)
;   RESUME   RESUME, RESUME 0, RESUME NEXT, RESUME line
;   ERRORS   ERROR n
;
; and step a2's:
;
;   OPTION   OPTION BASE 0 or 1
;   RANDOMP   RANDOMIZE n, and RANDOMIZE alone, which asks for the seed
;   FRMQNT    a formula as 0..65535 in DX (CLEAR's GETMPM, p3/bimisc.s)
;
; and step c's:
;
;   AUTOP     AUTO [n][, [i]]: AUTLIN, AUTINC and AUTFLG set for MAIN
;   MAINA     MAIN's AUTO part, before a line is read: the line number
;             offered, with "*" if the line exists
;   AUTAST    MAINBX's AUTO part: the "*" after the number skipped
;   RESEQP    RENUM [new][, [old][, inc]] (SCCLIN and SCCPTR, P2's, turn
;             the line numbers in the text into pointers and back)
;
; and step e's:
;
;   RTNTRP    RETURN's part for an event's GOSUB entry (GWMAIN.ASM 2172):
;             the stop taken off its trap (RSTTRP), if the trap is on; the
;             home block's RETURN calls it, since the flag is in P3's TRPTBL
;
; The far call rule (translate-7b-common.md): ON's chosen GOTO or GOSUB is
; the 8086's tail call, JMP GONE2, made by the home block's stub (p8/far3.s)
; with the token ONGOTOP leaves in ONTOK: GONE2 reads STMDSP in the home
; block, which isn't in W3 while P3 runs (7c's home block). RESUME's
; JMP DATA is one too. RESTRP's JMP ERRESM and the errors reset both stacks.
; RANDOMIZE returns C set for a ^C at its prompt (the 8086's JMP STPEND),
; which the stub takes to STPEND, as INPUT's is. AUTO and RENUM return, and
; their stubs drop NEWSTT's return and go to MAIN and READY, as the 8086's
; POP CX / JMP MAIN and SCCALL's STPRDY do (a jump from here would leave
; the far call's frame on the 6502's stack).
;@@

; MAINA (GWMAIN.ASM 609, MAIN's AUTO part): with AUTFLG set, AUTLIN
; offered as the line's start, then "*" if that line exists (FNDLIN's C)
; or a space, and AUTFLG becomes that character, for AUTAST. OO-1: GW-BASIC
; prints the number (LINPRT) and the character (OUTDO) on the screen, and
; its screen editor reads them back with the line. On OODOS's console the
; line comes from function 10, so they go in BUF as its preload instead
; (PRELOD, as ERREDT's line does): function 10 shows them at once and they
; begin the line read, as the screen's do; and they can be rubbed out,
; which on the PC is moving the cursor over them. LINOUT gives the number's
; digits (its blank left out, as LINPRT's isn't shown either).
MAINA:          LDA     AUTLIN
                STA     RBL
                LDA     AUTLIN+1
                STA     RBH
                JSR     LINOUT         ; at FBPTR
                LDX     #0
                LDY     #0
@n:             LDA     (FBPTR),Y
                BEQ     @f
                CMP     #' '
                BEQ     :+
                STA     BUF,X
                INX
:               INY
                BRA     @n
@f:             PHX
                LDA     AUTLIN
                STA     RDL
                LDA     AUTLIN+1
                STA     RDH
                JSR     FNDLIN         ; does it exist?
                PLX
                LDA     #'*'           ; C set: it does
                BCS     AUTELN
                LDA     #' '
; AUTELN (GWMAIN.ASM 621)
AUTELN:         STA     BUF,X          ; OUTDO's character, into BUF
                STZ     BUF+1,X
                STA     AUTFLG         ; whether there is a "*"
                LDA     #2             ; (7d1: 2, AUTO's: on the screen the cursor stays
                STA     PRELOD         ;   after it, where EDIT's 1 puts it at the start)
                RTS

; AUTAST (GWMAIN.ASM 644, MAINBX's AUTO part, the project's name): A
; AUTFLG (nonzero: the resident MAIN tests it). With a "*" offered and the
; line read having it after the number, it is skipped (INXHRT).
AUTAST:         CMP     #'*'
                BNE     @r             ; AUTO did not append an asterisk
                CMP     (TXTPTR)
                BNE     @r
                INCW    TXTPTR
@r:             RTS

; --- EDENT2 (GWMAIN.ASM 665) -------------------------------------------------------------

; A numbered line: DX its number, KCNT its length (CRUNCH's), TXTPTR at
; KBUF-1. The line with that number is taken out, if there is one; a line
; with nothing after the number deletes it (Undefined line number if there
; is none), else it goes in its place. The strings are dropped, so REASON
; doesn't count them; then CHEAD and FINI (resident: RUNC, MAIN). Out of
; memory from BLTU fixes the links itself (OMERR). A protected program
; takes no line (PROCHK). (CHAIN's CHNFLG is a later step's.)
;
; AUTO's part (7b step c): every numbered line sets AUTO's next line,
; AUTLIN, to its number plus AUTINC, as the 8086 does whether AUTO is on or
; not; past 65529 (or a carry), AUTO ends (AUTRES). In AUTO, an empty line
; (the number offered and nothing typed) neither deletes a line nor gives
; Undefined line number: it goes straight to FINI.
EDENT2:         JSR     PROCHK         ; no change to a protected program
                JSR     CHRGTR         ; the line empty? (KTRM 0)
                STA     KTRM
                LDA     RDL
                STA     DOT
                LDA     RDH
                STA     DOT+1
                CLC                    ; BX = AUTINC + DX
                LDA     AUTINC
                ADC     RDL
                STA     RBL
                LDA     AUTINC+1
                ADC     RDH
                STA     RBH
                BCS     AUTRES         ; the pathetic case: a carry
                LDA     RBL            ; 65530 or more: too big, AUTO ends
                CMP     #<65530
                LDA     RBH
                SBC     #>65530
                BCS     AUTRES
                LDA     RBL
                STA     AUTLIN
                LDA     RBH
                STA     AUTLIN+1
                BRA     AUTGOD

; AUTRES (GWMAIN.ASM 694)
AUTRES:         STZ     AUTFLG
AUTGOD:         JSR     FNDLIN         ; RCL: the line, or where it goes; PTR2 the next
                BCS     LEXIST
                LDA     KTRM
                BNE     LXISTS
                LDA     AUTFLG         ; not AUTO: nothing to delete
                BNE     AUTFIN
                JMP     USERR

LXISTS:         CLC                    ; in, nothing to take out
                BRA     INONLY

LEXIST:         LDA     KTRM           ; the line there: AUTO doesn't erase it for
                BNE     ERAINS         ; an empty line
                LDA     AUTFLG
                BEQ     ERAINS
AUTFIN:         LDA     RCL            ; PUSH CX, JMP FINI: the links from the line
                STA     KSRC
                LDA     RCH
                STA     KSRC+1
                JMP     FINI2

ERAINS:         SEC                    ; out, and in if not empty
INONLY:         PHP                    ; C: take the old one out
                LDA     RCH            ; the place
                PHA
                LDA     RCL
                PHA
                LDA     PTR2+1         ; and the next line
                PHA
                LDA     PTR2
                PHA
                JSR     DEPTR          ; line pointers back to numbers first
                PLA
                STA     RBL
                PLA
                STA     RBH
                PLA
                STA     RCL
                PLA
                STA     RCH
                PLP
                BCC     NODEL
                JSR     DEL            ; CX the line, BX the next
NODEL:          LDA     RCL            ; DX: the place, for CHEAD too
                STA     KSRC
                LDA     RCH
                STA     KSRC+1
                LDA     KTRM
                JEQ     FINI2          ; empty: deleted, done
                LDA     CHNFLG         ; a CHAIN's load: FRETOP left, below
                BNE     LEVFRE         ; the variables it keeps (7c)
                LDA     MEMSIZ         ; the strings dropped
                STA     FRETOP
                LDA     MEMSIZ+1
                STA     FRETOP+1
LEVFRE:         STZ     ONELIN         ; no ON ERROR, so Out of memory isn't trapped
                STZ     ONELIN+1
                LDA     KSRC           ; DX: the place
                STA     RDL
                LDA     KSRC+1
                STA     RDH
                LDA     VARTAB         ; CX: the old VARTAB
                STA     RCL
                LDA     VARTAB+1
                STA     RCH
                CLC                    ; BX: the new
                LDA     VARTAB
                ADC     KCNT
                STA     RBL
                LDA     VARTAB+1
                ADC     KCNT+1
                STA     RBH
                PHA
                LDA     RBL
                PHA
                JSR     BLTU
                PLA
                STA     VARTAB
                PLA
                STA     VARTAB+1
                LDA     KSRC           ; the line: a link that isn't zero, its number,
                STA     PTR            ; then its tokens and zero from KBUF
                LDA     KSRC+1
                STA     PTR+1
                LDY     #1
                STA     (PTR),Y
                INY
                LDA     DOT
                STA     (PTR),Y
                INY
                LDA     DOT+1
                STA     (PTR),Y
                SEC                    ; KCNT - 4 bytes
                LDA     KCNT
                SBC     #4
                STA     KCNT
                BCS     :+
                DEC     KCNT+1
:               CLC
                LDA     PTR
                ADC     #4
                STA     PTR
                BCC     :+
                INC     PTR+1
:               LDA     #<KBUF
                STA     PTR2
                LDA     #>KBUF
                STA     PTR2+1
MLOOPR:         LDA     (PTR2)
                STA     (PTR)
                INCW    PTR
                INCW    PTR2
                LDA     KCNT
                BNE     :+
                DEC     KCNT+1
:               DEC     KCNT
                LDA     KCNT
                ORA     KCNT+1
                BNE     MLOOPR
FINI2:          LDA     KSRC           ; FINI: the links from the place on
                STA     RDL
                LDA     KSRC+1
                STA     RDH
                JSR     CHEAD
                JMP     FINI

; --- LINKER, CHEAD (GWMAIN.ASM 799) ------------------------------------------------------

; LINKER: from the start; CHEAD: from the line at DX. Each line's end found
; by its zero (stepping over embedded constants, which may hold one), and
; its link made to point past it, to the zero link at the end.
LINKER:         LDA     TXTTAB
                STA     RDL
                LDA     TXTTAB+1
                STA     RDH
CHEAD:          LDA     RDL
                STA     TXTPTR
                LDA     RDH
                STA     TXTPTR+1
                LDA     (TXTPTR)
                LDY     #1
                ORA     (TXTPTR),Y
                BNE     :+
                RTS
:               CLC                    ; to the byte before the text
                LDA     TXTPTR
                ADC     #3
                STA     TXTPTR
                BCC     CZLOOP
                INC     TXTPTR+1
CZLOOP:         INCW    TXTPTR
                LDA     (TXTPTR)
CZLOO2:         BEQ     CZLIN
                CMP     #DBLCON+1
                BCS     CZLOOP
                CMP     #11
                BCC     CZLOOP
                JSR     CHRGT2         ; the constant
                JSR     CHRGTR         ; and past it
                ORA     #0
                BRA     CZLOO2

CZLIN:          INCW    TXTPTR         ; the next line
                LDA     RDL
                STA     PTR
                LDA     RDH
                STA     PTR+1
                LDA     TXTPTR
                STA     (PTR)
                STA     RDL
                LDY     #1
                LDA     TXTPTR+1
                STA     (PTR),Y
                STA     RDH
                BRA     CHEAD

; --- SCNLIN, LINSPC (GWMAIN.ASM 842, 1950) -----------------------------------------------

; SCNLIN: a range, at A (CHRGTR's) and TXTPTR: n, n-, -n, n-m or none (a
; comma may end it: LIST's file, 7c). Returns RCL the first line in it (as
; FNDLIN finds it), LSTMAX its last number, TEMP the text pointer.
SCNLIN:         STZ     KSRC           ; the first: 0, if none
                STZ     KSRC+1
                BEQ     ALLLST
                CMP     #','
                BEQ     ALLLST
                JSR     LINSPC         ; the first
                PHP
                PHA
                LDA     RDL
                STA     KSRC
                LDA     RDH
                STA     KSRC+1
                PLA
                PLP
                BEQ     SNGLIN         ; n alone: the last is the first
                CMP     #','
                BEQ     SNGLIN
                JSR     SYNCHR
                .byte   MINUTK
                BEQ     ALLLST
                CMP     #','
ALLLST:         PHP                    ; to the end, unless a last is given
                LDA     #<65530
                STA     RDL
                LDA     #>65530
                STA     RDH
                PLP
                BEQ     SNGLIN
                JSR     LINSPC
                BEQ     SNGLIN
                CMP     #','
                BEQ     SNGLIN
                JMP     SNERR

SNGLIN:         LDA     TXTPTR
                STA     TEMP
                LDA     TXTPTR+1
                STA     TEMP+1
                LDA     RDL            ; the last
                STA     LSTMAX
                LDA     RDH
                STA     LSTMAX+1
FNDLN1:         LDA     KSRC           ; and the first's line
                STA     RDL
                LDA     KSRC+1
                STA     RDH
                JMP     FNDLIN

; --- FNDLIN ---------------------------------------------------------------------

; Find line DX from the start (FNDLIN) or from the line at PTR2 (LOOP).
;   Z set, C clear: not found, nothing beyond; CX at the end's two zeros.
;   Z and C set: found; CX at its link, PTR2 at the next line's.
;   Z and C clear: not found; CX at the first line beyond it.
FNDLIN:         LDA     TXTTAB
                STA     PTR2
                LDA     TXTTAB+1
                STA     PTR2+1
LOOP:           LDA     PTR2
                STA     RCL
                LDA     PTR2+1
                STA     RCH
                LDY     #0
                LDA     (PTR2),Y
                INY
                ORA     (PTR2),Y
                BNE     @line
                CLC
                RTS
@line:          LDY     #3             ; its number against DX
                LDA     (PTR2),Y
                CMP     RDH
                BNE     @ne
                DEY
                LDA     (PTR2),Y
                CMP     RDL
                BNE     @ne
                JSR     @link
                SEC
                LDA     #0
                RTS
@ne:            PHP
                JSR     @link
                PLP
                BCC     LOOP           ; still below it
                LDA     #1
                CLC
                RTS
@link:          LDY     #0             ; PTR2 = the link
                LDA     (PTR2),Y
                TAX
                INY
                LDA     (PTR2),Y
                STA     PTR2+1
                STX     PTR2
                RTS

; --- CRUNCH (GWMAIN.ASM 948) -------------------------------------------------------------

; TXTPTR at the line's first character. Returns TXTPTR at KBUF-1 (as GONE
; wants it), and KCNT the line's length in the program: its link, number,
; tokens and zero. Three zeros end KBUF: a line's end, and a zero link so a
; direct line ends as a program does. Line buffer overflow past KBFLEN.
CRUNCH:         STZ     DONUM          ; numbers, not line numbers
                STZ     DORES          ; crunching allowed
                LDA     #<(KBFLEN-3)
                STA     KCNT
                LDA     #>(KBFLEN-3)
                STA     KCNT+1
                LDA     #<KBUF
                STA     KDP
                LDA     #>KBUF
                STA     KDP+1
KLOOP:          LDA     (TXTPTR)
                BNE     NCRDON
CRDONE:         SEC                    ; KCNT = KBFLEN+2 - KCNT: the length plus 5
                LDA     #<(KBFLEN+2)
                SBC     KCNT
                STA     KCNT
                LDA     #>(KBFLEN+2)
                SBC     KCNT+1
                STA     KCNT+1
                LDA     #<(KBUF-1)
                STA     TXTPTR
                LDA     #>(KBUF-1)
                STA     TXTPTR+1
                LDA     #0
                LDY     #2
@z:             STA     (KDP),Y
                DEY
                BPL     @z
                RTS

NCRDON:         CMP     #'"'
                BNE     :+
                JMP     STRNG
:               CMP     #' '
                BEQ     STUFFH
                LDX     DORES          ; in DATA: as typed
                BNE     STUFFH
                JMP     NTDATA

STUFFH:         INCW    TXTPTR
                PHA
                JSR     KRNSAV
                PLA
                SEC
                SBC     #':'
                BEQ     COLIS          ; a colon: crunching again
                CMP     #DATCO
                BNE     NODATT
                LDA     #1             ; DATA: no crunching, line numbers allowed
COLIS:          STA     DORES
                STA     DONUM
NODATT:         SEC
                SBC     #REMCO
                BNE     KLOOP
                STA     KTRM           ; REM: the rest as typed (terminator 0)
STR1:           LDA     (TXTPTR)
                BEQ     CRDONE
                CMP     KTRM
                BEQ     STUFFH         ; the closing quote
                BRA     STRNG2

STRNG:          STA     KTRM           ; a string: to its closing quote
STRNG2:         INCW    TXTPTR
                JSR     KRNSAV
                BRA     STR1

; NTDATA: not a string, a space, or DATA's. A character with bit 7 set is
; dropped; "?" is PRINT; a letter starts a reserved word or a name.
NTDATA:         INCW    TXTPTR
                ORA     #0
                BPL     :+
                JMP     KLOOP
:               DECW    TXTPTR         ; (DECW takes A)
                LDA     (TXTPTR)
                CMP     #'?'
                BNE     :+
                LDA     #PRINT_TK
                JMP     NOTFN2
:               JSR     MAKUPL
                JSR     ISLET2
                BCC     :+
                JMP     TSTNUM
:               LDA     TXTPTR         ; GO TO and GO SUB with any spaces
                STA     KSRC
                LDA     TXTPTR+1
                STA     KSRC+1
                LDA     #<GOSTEX
                LDX     #>GOSTEX
                JSR     CHKRES
                BNE     NOTGOS
                JSR     CHRGTR
                LDA     #<TOTEX
                LDX     #>TOTEX
                JSR     CHKRES
                BNE     :+
                LDA     #GOTO_TK
                BRA     GPUTRS
:
                LDA     #<SUBTEX
                LDX     #>SUBTEX
                JSR     CHKRES
                BNE     NOTGOS
                LDA     #GOSUB_TK
GPUTRS:         JMP     NOTFN2

; NOTGOS: the letter's table (ALPTAB), each word tried from the character
; after the first.
NOTGOS:         LDA     KSRC
                STA     TXTPTR
                LDA     KSRC+1
                STA     TXTPTR+1
                JSR     MAKUPL
                SEC
                SBC     #'A'
                ASL     A
                TAX
                LDA     CS ALPTAB,X
                STA     KRP
                LDA     CS ALPTAB+1,X
                STA     KRP+1
                INCW    TXTPTR
TRYAGA:         LDA     TXTPTR
                STA     KSRC
                LDA     TXTPTR+1
                STA     KSRC+1
LOPPSI:         JSR     MAKUPL
                STA     KCH
                LDA     CPTR(KRP)
                AND     #$7F
                BNE     :+
                JMP     NOTRES         ; the end of this letter's words
:               INCW    TXTPTR
                CMP     KCH
                BNE     LOPSKP
                LDA     CPTR(KRP)
                INCW    KRP
                ORA     #0
                BPL     LOPPSI         ; more of the word
                LDA     KCH            ; TAB( and SPC(: anything may follow
                CMP     #'('
                BEQ     ISRESW
                LDA     CPTR(KRP)          ; and FN and USR
                CMP     #FN_TK
                BEQ     ISRESW
                CMP     #USR_TK
                BEQ     ISRESW
                JSR     MAKUPL         ; a letter, digit or "." after it: a name
                CMP     #'.'
                BEQ     NOTRES
                JSR     TSTANM
                BCC     NOTRES
ISRESW:         LDA     CPTR(KRP)          ; the token
                BPL     :+
                JMP     NOTFNT         ; a statement or operator
:               ORA     #$80           ; a function: $FF and its token
                PHA
                LDA     #$FF
; RENCRN: A, then the byte on the 6502's stack; numbers again (CRUNCX's way
; in too).
RENCRN:         JSR     KRNSAV
                STZ     DONUM
                PLA
                JSR     KRNSAV
                JMP     KLOOP

LOPSKP:         LDA     KSRC           ; the next word
                STA     TXTPTR
                LDA     KSRC+1
                STA     TXTPTR+1
@sk:            LDA     CPTR(KRP)
                INCW    KRP
                ORA     #0
                BPL     @sk
                INCW    KRP            ; past the token
                BRA     TRYAGA

NOTRES:         JMP     CRUNCX         ; the extended words (p2/ibmres.s)

; CHKRES: the text at TXTPTR against the word at A/X, to its zero: Z set if
; it is there (TXTPTR past it), Z clear if not (TXTPTR where it differs).
CHKRES:         STA     KRP
                STX     KRP+1
@l:             LDA     CPTR(KRP)
                BNE     :+
                RTS
:               STA     KCH
                JSR     MAKUPL
                CMP     KCH
                BEQ     :+
                RTS
:               INCW    TXTPTR
                INCW    KRP
                BRA     @l

; NOTFNT: a statement's or operator's token (TXTPTR back one, as STUFFH
; steps over it). NOTFN2: A is to be stored. After the words of LINRES, a
; number is a line number; ELSE has a colon before it; WHILE a "+" after
; it, so its formula doesn't start with a constant; ' is :REM' and the rest
; as typed.
NOTFNT:         PHA                    ; (DECW takes A)
                DECW    TXTPTR
                PLA
NOTFN2:         PHA
                STA     KCH
                LDX     #0
NOTFN3:         LDA     CS LINRES,X
                BEQ     NOTFN4
                INX
                CMP     KCH
                BNE     NOTFN3
                LDA     #1             ; NOTRS2: line numbers
                BRA     NOTRS6

NOTFN4:         LDA     #0
NOTRS6:         STA     DONUM
                PLA
                CMP     #ELSE_TK
                BNE     :+
                PHA
                JSR     KRNSVC
                PLA
:               CMP     #WHILE_TK
                BNE     CKSNGQ
                JSR     KRNSAV
                LDA     #PLUSTK
CKSNGQ:         CMP     #SNGQTK
                BEQ     :+
                JMP     NTSNGT
:               PHA
                JSR     KRNSVC
                LDA     #REM_TK
                JSR     KRNSAV
                PLA
                STZ     KTRM           ; to the end of the line
                JMP     STRNG2

; TSTNUM: a digit or ".": a line number (DONUM 1; a "." is EDIT's and
; LIST's line), a number by $FIN (DONUM 0), or part of a name (DONUM $FF).
TSTNUM:         LDA     (TXTPTR)
                CMP     #'.'
                BEQ     NUMTRY
                CMP     #'9'+1
                BCS     SRCSPC
                CMP     #'0'
                BCC     SRCSPC
NUMTRY:         LDX     DONUM
                BPL     :+
                JMP     STUFFH
:               BEQ     FLTGET
                CMP     #'.'
                BNE     :+
                JMP     STUFFH
:               LDA     #LINCON
                JSR     KRNSAV
                JSR     LINGET
                JSR     BAKSP
SAVINT:         LDA     RDL            ; DX, low then high
                STA     RBL
                LDA     RDH
                STA     RBH
SAVI:           LDA     RBL            ; BX, low then high
                JSR     KRNSAV
                LDA     RBH
POPSTF:         JSR     KRNSAV
                JMP     KLOOP

; FLTGET: the number to the FAC by $FIN; 0-9 as ONECON+n, 10-255 as IN2CON
; and a byte, a larger integer INTCON and two, a single SNGCON and four, a
; double DBLCON and eight.
FLTGET:         JSR     FIN
                JSR     BAKSP
                LDA     VALTYP
                CMP     #VT_INT
                BNE     NTINTG
                LDA     FACLO+1
                BNE     NTINTG2
                LDA     FACLO
                STA     RBH
                LDX     #IN2CON
                STX     RBL
                CMP     #10
                BCS     SAVI
                CLC
                ADC     #ONECON
                BRA     POPSTF

NTINTG2:        LDA     #VT_INT
NTINTG:         PHA
                LSR     A              ; 2, 4, 8: INTCON, SNGCON, DBLCON
                CLC
                ADC     #INTCON - 1
                JSR     KRNSAV
                LDX     #FACLO
                PLA
                TAY
                CMP     #VT_DBL
                BNE     MOVCON
                LDX     #DFACL
MOVCON:         LDA     0,X
                JSR     KRNSAV
                INX
                DEY
                BNE     MOVCON
                JMP     KLOOP

; SRCSPC: a special character's token (SPCTAB), which ends a name; or the
; character itself (a control character as a space, but tab and line feed).
SRCSPC:         LDX     #0
SRCSP2:         LDA     CS SPCTAB,X
                AND     #$7F
                BEQ     NOTRS5
                INX
                CMP     (TXTPTR)
                BEQ     :+
                INX
                BRA     SRCSP2
:               LDA     CS SPCTAB,X
                BRA     NOTRS1

NOTRS5:         LDA     (TXTPTR)
                CMP     #' '
                BCS     NOTRS1
                CMP     #9
                BEQ     NOTRS1
                CMP     #10
                BEQ     NOTRS1
                LDA     #' '
NOTRS1:         PHA
                LDA     DONUM          ; after a name: numbers again
                INC     A
                BEQ     :+
                DEC     A
:               JMP     NOTRS6

; NTSNGT: "&": &H or &O and its value (OCTCNS), as an integer; anything
; else as it is.
NTSNGT:         CMP     #'&'
                BEQ     :+
                JMP     STUFFH
:               LDA     TXTPTR
                PHA
                LDA     TXTPTR+1
                PHA
                JSR     CHRGTR
                TAX
                PLA
                STA     TXTPTR+1
                PLA
                STA     TXTPTR
                TXA
                JSR     MAKUPS
                CMP     #'H'
                BEQ     :+
                LDA     #OCTCON
                BRA     WUZOCT
:               LDA     #HEXCON
WUZOCT:         JSR     KRNSAV
                JSR     OCTCNS
                JMP     SAVINT

; KRNSAV: A into KBUF; KRNSVC: a colon. Line buffer overflow when it's
; full. X and Y kept.
KRNSVC:         LDA     #':'
KRNSAV:         STA     (KDP)
                INCW    KDP
                LDA     KCNT
                BNE     :+
                DEC     KCNT+1
:               DEC     KCNT
                LDA     KCNT
                ORA     KCNT+1
                BEQ     LBOERR
                RTS

LBOERR:         LDA     #ERRLBO
                JMP     ERROR

; NOTRFN (GWMAIN.ASM 1373): a name, from its first letter, in capitals, to
; the first character that isn't a letter, digit or "."; DONUM $FF.
NOTRFN:         LDA     KSRC
                STA     TXTPTR
                LDA     KSRC+1
                STA     TXTPTR+1
                DECW    TXTPTR
                LDA     #$FF
                STA     DONUM
                JSR     MAKUPL
KRNVAR:         JSR     KRNSAV
                INCW    TXTPTR
                JSR     MAKUPL
                JSR     ISLET2
                BCC     KRNVAR
                CMP     #'9'+1
                BCS     JKLOOP
                CMP     #'0'
                BCS     KRNVAR
                CMP     #'.'
                BEQ     KRNVAR
JKLOOP:         JMP     KLOOP

; BAKSP (GWMAIN.ASM 1412): TXTPTR back over the spaces, tabs and line feeds
; before it.
BAKSP:          DECW    TXTPTR
                LDA     (TXTPTR)
                CMP     #' '
                BEQ     BAKSP
                CMP     #9
                BEQ     BAKSP
                CMP     #10
                BEQ     BAKSP
                INCW    TXTPTR
                RTS

; --- FOR (GWMAIN.ASM 1445) -----------------------------------------------------------

; FOR v = start TO limit [STEP step]: the start to FVALSV; any FOR entry of
; the same variable ending at this same place dropped, with everything
; above it; the entry made; then the matching NEXT found (NXTSCN) and run
; once with the start (NEXTS), so a loop that runs no times goes on past
; its NEXT. The loop is integer or single; a string or a double is Type
; mismatch. NEWSTT's return stays on the 6502's stack (the 8086 pops it and
; makes a stand-in for NEXT): NEXT returns to it.
FOR:            LDA     #$40           ; SUBFLG 100 (octal): no subscripts
                STA     SUBFLG
                JSR     PTRGET
                JSR     SYNCHR
                .byte   EQULTK
                LDA     PTR            ; the variable (the 8086's TEMP)
                STA     FORVAR
                LDA     PTR+1
                STA     FORVAR+1
                LDA     VALTYP         ; its type
                PHA
                JSR     FRMEVL         ; the start
                PLA
                JSR     DOCNVF         ; as the loop's type
                LDX     #3             ; MOVMF: to FVALSV, for NEXT
@sv:            LDA     FACLO,X
                STA     FVALSV,X
                DEX
                BPL     @sv
                LDA     TXTPTR+1       ; the text pointer kept
                PHA
                LDA     TXTPTR
                PHA
                JSR     DATA           ; the end of the statement: ENDFOR
                LDA     TXTPTR
                STA     ENDFOR
                LDA     TXTPTR+1
                STA     ENDFOR+1
                LDA     SSP
                STA     FORPTR
                LDA     SSP+1
                STA     FORPTR+1
LPFORM:         LDA     FORVAR         ; DX: the variable
                STA     RDL
                LDA     FORVAR+1
                STA     RDH
                JSR     LOOPER
                BCC     NOTOL          ; none: nothing dropped
                LDY     #18            ; ending where this one ends?
                LDA     (FORPTR),Y
                CMP     ENDFOR
                BNE     @no
                INY
                LDA     (FORPTR),Y
                CMP     ENDFOR+1
                BEQ     @cut
@no:            LDA     #FORSIZ        ; no: look on past it
                JSR     FORADV
                BRA     LPFORM
@cut:           LDA     #FORSIZ        ; it and everything above it go
                JSR     FORADV
                JSR     FORSSP
NOTOL:          PLA
                STA     TXTPTR
                PLA
                STA     TXTPTR+1
                LDA     #8             ; 16 bytes free, as the 8086 asks
                JSR     GETSTK
                SEC                    ; the entry's room
                LDA     SSP
                SBC     #FORSIZ
                STA     SSP
                STA     FORPTR
                LDA     SSP+1
                SBC     #0
                STA     SSP+1
                STA     FORPTR+1
                LDY     #18            ; the FOR's end, and its line
                LDA     ENDFOR
                STA     (FORPTR),Y
                INY
                LDA     ENDFOR+1
                STA     (FORPTR),Y
                LDY     #16
                LDA     CURLIN
                STA     (FORPTR),Y
                INY
                LDA     CURLIN+1
                STA     (FORPTR),Y
                JSR     SYNCHR
                .byte   TO_TK
                JSR     GETYP          ; a string or a double: Type mismatch
                BNE     :+
                JMP     TMERR
:               BCC     :+
                JMP     TMERR
:               STA     FORFLG         ; minus: an integer loop
                JSR     FRMEVL         ; the limit
                BIT     FORFLG
                BPL     SNGFOR
                JSR     FRCINT         ; an integer loop: the limit in BX
                LDY     #14
                LDA     RBL
                STA     (FORPTR),Y
                INY
                LDA     RBH
                STA     (FORPTR),Y
                LDA     #1             ; the step: 1, or GETINT's
                STA     RDL
                STZ     RDH
                LDA     (TXTPTR)
                CMP     #STEP_TK
                BNE     :+
                JSR     CHRGTR
                JSR     GETIN2
:               LDY     #12
                LDA     RDL
                STA     (FORPTR),Y
                INY
                LDA     RDH
                STA     (FORPTR),Y
                ORA     RDL            ; ISIGN: its sign
                BEQ     STPSGN
                LDA     RDH
                BMI     :+
                LDA     #1
                BRA     STPSGN
:               LDA     #$FF
                BRA     STPSGN

SNGFOR:         JSR     FRCSNG         ; a single loop: the limit
                LDY     #12
                JSR     FACFOR
                LDY     #11            ; the step: 1.0, or the formula's
@one:           TABY    LDA, ONE-8
                STA     (FORPTR),Y
                DEY
                CPY     #8
                BCS     @one
                LDA     (TXTPTR)
                CMP     #STEP_TK
                BEQ     :+
                LDA     #1
                BRA     STPSGN
:               JSR     FRMCHK
                JSR     FRCSNG
                LDY     #8
                JSR     FACFOR
                JSR     SIGNS
; A zero step's sign is made 2, so the loop never ends, as ANSI asks: NEXT
; ends it when the sign of (value - limit) less the step's sign is zero.
STPSGN:         CMP     #0
                BNE     NT0STP
                LDA     #2
NT0STP:         LDY     #6
                STA     (FORPTR),Y
                JSR     GETYP          ; the integer flag
                INY
                STA     (FORPTR),Y
                DECW    TXTPTR         ; the FOR must end here
                JSR     CHRGTR
                BEQ     :+
                JMP     SNERR
:               JSR     NXTSCN         ; its NEXT
                JSR     CHRGTR         ; NEXT's first character
                PHP
                LDY     #4             ; the entry's NEXT text and variable
                LDA     TXTPTR
                STA     (FORPTR),Y
                INY
                LDA     TXTPTR+1
                STA     (FORPTR),Y
                LDA     NXTLIN         ; NEXT's line, current
                STA     CURLIN
                LDA     NXTLIN+1
                STA     CURLIN+1
                LDY     #2
                LDA     FORVAR
                STA     (FORPTR),Y
                INY
                LDA     FORVAR+1
                STA     (FORPTR),Y
                LDY     #1
                LDA     #FOR_TK        ; and the token: the entry is whole
                STA     (FORPTR),Y
                PLP
                JMP     NEXTS          ; NEXT, with the start (NXTFLG 0)

; FACFOR: the FAC's single to the entry at FORPTR+Y.
FACFOR:         LDX     #0
@m:             LDA     FACLO,X
                STA     (FORPTR),Y
                INY
                INX
                CPX     #4
                BNE     @m
                RTS

; GONZER, GONE4: the end of a line; the next line's number to CURLIN.
GOPRGD:         JMP     PRGEND         ; the end of the program

GOSNER:         JMP     SNERR

GONZER:         CMP     #0             ; the end of a line must be a zero
                BNE     GOSNER
                INCW    TXTPTR
GONE4:          LDA     (TXTPTR)       ; the link: zero at the end of the program
                INCW    TXTPTR
                ORA     (TXTPTR)
                BEQ     GOPRGD
                INCW    TXTPTR         ; the line number to CURLIN
                LDA     (TXTPTR)
                STA     CURLIN
                INCW    TXTPTR
                LDA     (TXTPTR)
                STA     CURLIN+1
                LDA     TRCFLG         ; TRON: "[line]"
                BNE     :+
                JMP     GONE
:
                LDA     #'['
                JSR     OUTDO
                LDA     CURLIN
                STA     RBL
                LDA     CURLIN+1
                STA     RBH
                JSR     LINPRT
                LDA     #']'
                JSR     OUTDO
                JMP     GONE

; --- NEWSTT --------------------------------------------------------------------

GORET:          RTS

GONCHR:         JSR     CHRCON
                BRA     GONE0

GISMD:          JSR     NEWSTX         ; an extended statement, or MID$ =
                JMP     ISMID

GONLET:         JMP     LET

; TRPOLL: OO-1, the event traps' poll (hw/oodos.md, "The plan, phase 7": 7b).
; The 8086's sources raise a trap's request from an interrupt, and NEWSTT
; tests ONGSBF each statement. Here NEWSTT tests TRPON alone (gwbasic.inc:
; nonzero while any trap is on, which P3 keeps), and only then comes here:
; the sources polled, then ONGSBF's test (which can be nonzero only while a
; trap is on) and GOTRP (P3). GOTRP returns C set for a trap taken, its
; entry made (GOSUB2's work, P3's since 7g: the far call rule, the 8086's
; GOTRP jumping to GOSUB2 itself), and the poll goes on at GONE4; else back
; to NEWST1. Most sources are polled elsewhere (7d-7f: the keys, the sticks
; and PLAY in EVPOLL, TIMER by its tick hook); TRPTST, the test-only
; trigger, stands in for any (p3/trptst.s).
; 7g (G1, ON COM(n): the plan's R1): the poll's own source is the serial
; ports' receive counts (the event area's EV_RXCNT, EV_RXCNT2). While the
; trigger is clear and no COM file is open (COMARM 0) the poll costs 4
; cycles more than 7f's; else their sum with COMARM and TRPTST, against the
; home block's at its last poll (HSUM, in W3 as NEWSTT runs, read as GONE2
; reads STMDSP), and a far call to its HPOLL only on a change, or with
; COMARM's look bit (or the trigger's ops) in bit 7. HPOLL asks COM(n)'s
; trap for each port whose count moved, and makes HSUM again.
; (CPU816, GW5: the plan's section 5, the owner's answer 7: res/oem.s's TRPDEV, every 8th statement while a trap
; is on, 816/sio.s's DEVPOL: ON TIMER's seconds, and COM2's count into RXCNT + 1, which stands for 1.x's EV_RXCNT2;
; RXCNT, COM1's, 0.)
TRPOLL:         JSR     TRPDEV
                LDA     COMARM         ; a COM file open?
                BEQ     TRPOL1
                BMI     TRPOLH         ; COMARM's look bit (or the trigger's)
                CLC
                ADC     RXCNT
                CLC
                ADC     RXCNT + 1
                CMP     HSUM           ; as HPOLL left it: nothing new?
                BEQ     TRPOL1
TRPOLH:         JSR     HPOLL
TRPOL1:         LDA     ONGSBF         ; NEWSTT's own test: an event's GOSUB?
                BEQ     NEWST1
                JSR     GOTRP          ; possible ON GOSUB, its entry made
                BCC     NEWST1         ; none taken
                JMP     GONE4          ; continue with the subroutine

NEWSTT:         LDA     TRPON          ; OO-1: any trap on? (5 cycles, none)
                BNE     TRPOLL
NEWST1:         TSX                    ; SAVSTK: both stacks
                STX     SAVSTK
                LDA     SSP
                STA     SAVSTK+1
                LDA     SSP+1
                STA     SAVSTK+2
                LDA     TXTPTR
                STA     SAVTXT
                LDA     TXTPTR+1
                STA     SAVTXT+1
                JSR     CHKINT         ; Ctrl-C?
GONGET:         LDA     (TXTPTR)       ; what ended the last statement
                CMP     #':'
                BEQ     GONE
                JMP     GONZER

GONE:           INCW    TXTPTR         ; CHRGET's work, inline
                LDA     (TXTPTR)
                CMP     #':'
                BCC     GONCHR
GONE0:          TAX
                PUSHRET NEWSTT
                TXA
GONE3:          BEQ     GORET          ; a terminator: try again
                CMP     #':'
                BEQ     GORET
GONE2:          SEC                    ; a statement token, or LET
                SBC     #END_TK
                BCC     GONLET
                CMP     #NUMCMD
                BCS     GISMD
                ASL     A
                TAX
                LDA     CS STMDSP+1,X
                PHA
                LDA     CS STMDSP,X
                PHA
                ; falls into CHRGTR, whose RTS starts the statement

; --- CHRGTR ----------------------------------------------------------------------

; The next character: spaces skipped, C set for a digit, Z for ":" or zero.
; An embedded constant is read into CONLO and returned as its token, with
; TXTPTR left at NUMCON so the next CHRGTR comes back to the real text.
CHRGTR:         INCW    TXTPTR
CHRGT2:         LDA     (TXTPTR)
                CMP     #':'
                BCC     CHRCON
                CLC
                RTS

CHRCON:         CMP     #' '
                BEQ     CHRGTR
                BCC     LOWCHR
                CMP     #'0'           ; C for a digit
                INC     A              ; and Z clear
                DEC     A
                RTS

NOTCON:         CMP     #9             ; tab and line feed are eaten
                BCC     NOTLFT
                JMP     CHRGTR

NOTLFT:         CMP     #'0'
                INC     A
                DEC     A
                RTS

LOWCHR:         ORA     #0             ; zero: the end of the line
                BNE     :+
                RTS
:               CMP     #OCTCON
                BCC     NOTCON
                CMP     #CONCON        ; re-scanning a constant?
                BNE     NTRSCC
                LDA     CONSAV
                CLC
                RTS

NTRSCC:         CMP     #CONCN2        ; past one?
                BEQ     CONSCN
NTRSC2:         PHA                    ; the token, to return
                INCW    TXTPTR
                STA     CONSAV
                SEC
                SBC     #INTCON
                BCS     MAKTKN         ; a 2, 4 or 8 byte number
                SEC
                SBC     #<(ONECON-INTCON)
                BCS     ONEI           ; 0-9 in the token itself
                CMP     #<(IN2CON-ONECON)
                BNE     FRCINC         ; 2 bytes
                LDA     (TXTPTR)       ; 1 byte
                INCW    TXTPTR
ONEI:           LDX     TXTPTR
                STX     CONTXT
                LDX     TXTPTR+1
                STX     CONTXT+1
                LDX     #0
ONEI2:          STA     CONLO
                STX     CONLO+1
                LDA     #VT_INT
                STA     CONTYP
                LDA     #<NUMCON
                STA     TXTPTR
                LDA     #>NUMCON
                STA     TXTPTR+1
                PLA                    ; the token; C and Z clear
                CLC
                RTS

FRCINC:         LDY     #1
                LDA     (TXTPTR),Y
                TAX
                LDA     (TXTPTR)
                PHA
                INCW    TXTPTR
                INCW    TXTPTR
                LDA     TXTPTR
                STA     CONTXT
                LDA     TXTPTR+1
                STA     CONTXT+1
                PLA
                BRA     ONEI2

CONFAC:         JSR     CONFC1         ; the constant to the FAC
CONSCN:         LDA     CONTXT         ; and on past it
                STA     TXTPTR
                LDA     CONTXT+1
                STA     TXTPTR+1
                JMP     CHRGT2

MAKTKN:         INC     A              ; VALTYP: 0, 1, 3 -> 2, 4, 8
                ASL     A
                STA     CONTYP
                LDX     #0
@move:          LDA     (TXTPTR)
                STA     CONLO,X
                INCW    TXTPTR
                INX
                CPX     CONTYP
                BNE     @move
FININ1:         LDA     TXTPTR
                STA     CONTXT
                LDA     TXTPTR+1
                STA     CONTXT+1
                PLA
                LDX     #<NUMCON
                STX     TXTPTR
                LDX     #>NUMCON
                STX     TXTPTR+1
                CLC
                ORA     #0
                RTS

; CONFC1: the saved constant to the FAC. A line number, or a line pointer's
; line number, is floated as unsigned.
CONFC1:         LDA     CONSAV
                CMP     #LINCON+1
                BCS     NTLINE
                CMP     #PTRCON
                BCC     NTLINE
                BNE     @lin
                CLC                    ; a pointer: its line's number
                LDA     CONLO
                ADC     #3
                STA     PTR
                LDA     CONLO+1
                ADC     #0
                STA     PTR+1
                LDA     (PTR)
                STA     RBL
                LDY     #1
                LDA     (PTR),Y
                STA     RBH
                BRA     FLTLIN
@lin:           LDA     CONLO
                STA     RBL
                LDA     CONLO+1
                STA     RBH
FLTLIN:         JMP     INEG2

NTLINE:         LDA     CONTYP
                STA     VALTYP
                CMP     #VT_DBL
                BEQ     CONFDB
                LDX     #3
@m:             LDA     CONLO,X
                STA     FACLO,X
                DEX
                BPL     @m
                RTS

CONFDB:         LDX     #7
@m:             LDA     CONLO,X
                STA     DFACL,X
                DEX
                BPL     @m
                RTS

; --- DEFSTR, DEFINT, DEFSNG, DEFDBL (GWMAIN.ASM 1872) -------------------------------

; DEFxxx letter[-letter][,...]: those letters' default type, in DEFTBL.
DEFSTR:         LDA     #VT_STR
                BRA     DEFCON

DEFINT:         LDA     #VT_INT
                BRA     DEFCON

DEFREA:         LDA     #VT_SNG
                BRA     DEFCON

DEFDBL:         LDA     #VT_DBL
DEFCON:         STA     RDL            ; DL: the type
DEFCN1:         LDA     (TXTPTR)       ; ISLET: a letter, or Syntax error
                JSR     ISLET2
                BCS     DEFSN
                SEC
                SBC     #'A'
                STA     RCL            ; CL: the first
                STA     RCH            ; CH: the last, so far
                JSR     CHRGTR
                CMP     #MINUTK        ; a range?
                BNE     NOTRNG
                JSR     CHRGTR
                LDA     (TXTPTR)
                JSR     ISLET2
                BCS     DEFSN
                SEC
                SBC     #'A'
                STA     RCH
                JSR     CHRGTR
NOTRNG:         LDA     RCH            ; backwards is nonsense
                SEC
                SBC     RCL
                BCC     DEFSN
                TAY                    ; Y+1 letters from CL
                LDX     RCL
                LDA     RDL
LPDCHG:         STA     DEFTBL,X
                INX
                DEY
                BPL     LPDCHG
                LDA     (TXTPTR)       ; a comma: another
                CMP     #','
                BEQ     :+
                RTS
:               JSR     CHRGTR
                BRA     DEFCN1

DEFSN:            JMP     SNERR

; --- INTIDX (GWMAIN.ASM 1929) --------------------------------------------------------

; A formula past the character at TXTPTR, as an integer in DX: not negative,
; or Illegal function call. TXTPTR returns at the character after it.
INTIDX:         JSR     CHRGTR
INTID2:         JSR     GETIN2
                BPL     :+
                JMP     FCERR
:               RTS

; LINSPC: a line number, or "." (DOT, the last line typed, listed or in an
; error).
LINSPC:         LDA     (TXTPTR)
                CMP     #'.'
                BEQ     :+
                JMP     LINGET
:               LDA     DOT
                STA     RDL
                LDA     DOT+1
                STA     RDH
                JMP     CHRGTR

; --- LINGET --------------------------------------------------------------------

; A line number from the text to DX: an embedded one, or digits (0-65529);
; returns at the character after it.
LINGET:         DECW    TXTPTR
LINGT2:         JSR     CHRGTR
                CMP     #LINCON
                BEQ     LINGT3
                CMP     #PTRCON
LINGT3:         PHP
                LDA     CONLO
                STA     RDL
                LDA     CONLO+1
                STA     RDH
                PLP
                BNE     :+
                JMP     CHRGTR
:               STZ     CONSAV         ; no constant: GOTO2 mustn't make a pointer
                STZ     RDL
                STZ     RDH
                DECW    TXTPTR
MORLIN:         JSR     CHRGTR
                BCS     :+
                RTS
:               TAX
                LDA     #<6552         ; too big already? leave the digit unread
                CMP     RDL
                LDA     #>6552
                SBC     RDH
                BCC     POPHSR
                LDA     RDL            ; DX = DX * 10 + the digit
                STA     T0
                LDA     RDH
                STA     T1
                ASL     RDL
                ROL     RDH
                ASL     RDL
                ROL     RDH
                CLC
                LDA     RDL
                ADC     T0
                STA     RDL
                LDA     RDH
                ADC     T1
                STA     RDH
                ASL     RDL
                ROL     RDH
                TXA
                SEC
                SBC     #'0'
                CLC
                ADC     RDL
                STA     RDL
                BCC     MORLIN
                INC     RDH
                BRA     MORLIN

POPHSR:         TXA
                SEC
                RTS

; --- RUN (GWMAIN.ASM 2018) -------------------------------------------------------------

; RUN: from the start (RUNC, which returns to NEWSTT at TXTTAB-1); RUN line:
; cleared, then GOTO it with NEWSTT to return to; RUN "file": LRUN (res/far4.s).
RUN:            BNE     :+
                JMP     RUNC
:               CMP     #LINCON
                BEQ     CONRUN
                CMP     #PTRCON
                BEQ     CONRUN
                JMP     LRUN

CONRUN:         JSR     CLEARC         ; TXTPTR kept
                PUSHRET NEWSTT         ; RUNC2
                JMP     GOTO

; --- GOSUB, RETURN (GWMAIN.ASM 2049, 2154) -------------------------------------------

; GOSUB line: the entry (CURLIN, and the text after the line number, for
; RETURN; no event's flag, CX 0), then GOTO's search. GOSPSH makes the entry
; from CX and TXTPTR, for GOSUB and for an event's GOSUB (GOSUB2, P3's since
; 7g: p3/bimisc.s).
GOSUB:          LDA     #3
                JSR     GETSTK
                JSR     LINGET
                STZ     RCL            ; not an event's flag (ON event GOSUB)
                STZ     RCH
                JSR     GOSPSH
                JMP     GOTO2

GOSPSH:         SEC                    ; the entry, by the 8086's pushes
                LDA     SSP
                SBC     #GOSSIZ
                STA     SSP
                STA     PTR
                LDA     SSP+1
                SBC     #0
                STA     SSP+1
                STA     PTR+1
                LDY     #1
                LDA     #GOSUB_TK
                STA     (PTR),Y
                INY                    ; CX: the event's flag, or 0
                LDA     RCL
                STA     (PTR),Y
                INY
                LDA     RCH
                STA     (PTR),Y
                INY
                LDA     CURLIN
                STA     (PTR),Y
                INY
                LDA     CURLIN+1
                STA     (PTR),Y
                INY
                LDA     TXTPTR
                STA     (PTR),Y
                INY
                LDA     TXTPTR+1
                STA     (PTR),Y
                RTS

; --- GOTO ------------------------------------------------------------------------

; Find the line and continue there. The first time, the line number in the
; text becomes a pointer to the line (CONCH2), so the next GOTO from here
; doesn't search.
GOTO:           JSR     LINGET
GOTO2:          LDA     CONSAV
                CMP     #PTRCON
                BNE     @num
                LDA     RDL            ; a pointer: there already
                STA     TXTPTR
                LDA     RDH
                STA     TXTPTR+1
                RTS
@num:           CMP     #LINCON
                BEQ     :+
                JMP     SNERR
:               LDA     CONTXT+1       ; the text after the constant
                PHA
                LDA     CONTXT
                PHA
                JSR     REM            ; to the end of this line
                INCW    TXTPTR         ; the next line's link
                LDA     TXTPTR
                STA     PTR2
                LDA     TXTPTR+1
                STA     PTR2+1
                LDA     CURLIN         ; ahead of here: search from here
                CMP     RDL
                LDA     CURLIN+1
                SBC     RDH
                BCS     @start
                JSR     LOOP
                BCS     @found
@start:         JSR     FNDLIN
                BCC     USERR
@found:         LDA     RCL            ; CX at the zero before the line
                BNE     :+
                DEC     RCH
:               DEC     RCL
                LDA     #PTRCON
                STA     PTRFLG
                PLA
                STA     TXTPTR
                PLA
                STA     TXTPTR+1
                LDA     #PTRCON
                JSR     CONCH2         ; the line number becomes CX
                LDA     RCL
                STA     TXTPTR
                LDA     RCH
                STA     TXTPTR+1
                RTS

USERR:          LDA     #ERRUS
                JMP     ERROR

; RETURN [line]: every FOR and WHILE above the GOSUB's entry dropped (FNDFOR
; with a variable no entry has), then its line and text back, and the rest
; of the GOSUB statement skipped; RETURN line goes there instead, from here.
; With no GOSUB entry, RETURN without GOSUB, the stack cut at what stopped
; the walk. (The 8086 leaves SAVSTK just past the GOSUB's token: so here.)
; An event's GOSUB entry (GOSUB2's, its trap's flag address not 0) has P3
; take the stop off its trap (RTNTRP: RSTTRP, if the trap is on).
RETURN:         LDA     TXTPTR
                STA     RTNTXT
                LDA     TXTPTR+1
                STA     RTNTXT+1
                LDA     #$FF           ; a variable pointer no entry has
                STA     RDH
                JSR     FNDFOR
                CMP     #GOSUB_TK
                BEQ     RTRNOK
                JSR     FORSSP
                LDA     #ERRRG
                JMP     ERROR

RTRNOK:         LDA     #2             ; past the token
                JSR     FORADV
                JSR     FORSSP
                LDA     (FORPTR)       ; the trap's flag address, if an event's
                LDY     #1
                ORA     (FORPTR),Y
                BEQ     NOTEVT         ; not ON event GOSUB's
                JSR     RTNTRP         ; its stop taken off (P3: RSTTRP)
NOTEVT:         LDY     #2             ; the GOSUB's line in CX,
                LDA     (FORPTR),Y     ; its text in DX
                STA     RCL
                INY
                LDA     (FORPTR),Y
                STA     RCH
                INY
                LDA     (FORPTR),Y
                STA     RDL
                INY
                LDA     (FORPTR),Y
                STA     RDH
                LDA     #GOSSIZ - 2    ; the entry popped
                JSR     FORADV
                LDA     FORPTR
                STA     SSP
                LDA     FORPTR+1
                STA     SSP+1
                LDA     RTNTXT         ; RETURN line?
                STA     TXTPTR
                LDA     RTNTXT+1
                STA     TXTPTR+1
                DECW    TXTPTR
                JSR     CHRGTR
                BEQ     :+
                JMP     GOTO
:               LDA     RCL            ; CURLIN back
                STA     CURLIN
                LDA     RCH
                STA     CURLIN+1
                LDA     RDL            ; and the text: the GOSUB's rest skipped
                STA     TXTPTR
                LDA     RDH
                STA     TXTPTR+1
                JMP     DATA

; --- DATA, REM ------------------------------------------------------------------

; Skip to the end of the statement (DATA: ":" or zero, outside quotes) or of
; the line (REM, and an executed ELSE). DATA counts the IFs it passes in DH,
; for FALSIF. Keeps DX otherwise.
DATA:           LDA     #':'
                STA     RCL
                BRA     REMZER

ELSES:
REM:            STZ     RCL
REMZER:         STZ     RCH
EXCHQT:         LDA     RCL            ; a quote swaps the second terminator
                LDX     RCH
                STA     RCH
                STX     RCL
REMER:          DECW    TXTPTR
REMER1:         JSR     CHRGTR
                CMP     #0
                BEQ     @ret
                CMP     RCH
                BEQ     @ret
                INCW    TXTPTR
                CMP     #'"'
                BEQ     EXCHQT
                INC     A              ; $FF: a function token follows
                BEQ     REMER1
                CMP     #IF_TK+1
                BNE     REMER
                LDA     RCH            ; an IF, counted in DATA only
                BEQ     REMER
                INC     RDH
                BRA     REMER
@ret:           RTS

; --- LET ---------------------------------------------------------------------------

LET:            JSR     PTRGET         ; PTR: the variable, VALTYP its type
                JSR     SYNCHR
                .byte   EQULTK
                LDA     PTR
                STA     TEMP
                LDA     PTR+1
                STA     TEMP+1
REDINP:         LDA     PTR+1
                PHA
                LDA     PTR
                PHA
                LDA     VALTYP
                PHA
                JSR     FRMEVL
                PLA                    ; the variable's type
LETCN2:         STA     RCH
                PLA
                STA     PTR
                PLA
                STA     PTR+1
                LDA     RCH
INPCOM:         CMP     VALTYP
                BEQ     LETCN5
                JSR     DOCNVF         ; the value to the variable's type
LETCN4:         LDA     VALTYP
LETCN5:         CMP     #VT_STR
                BNE     COPNUM
                JMP     LETSTR

COPNUM:         JSR     VMOVE
                LDA     PTR            ; DX: the variable, for FOR
                STA     RDL
                LDA     PTR+1
                STA     RDH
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

; --- LET of a string (GWMAIN.ASM 2305, LETCN6's string half) -----------------

; From LET, PTR at the variable's descriptor, the FAC a string. A new copy
; of the data is made if it is in a buffer (at or below TXTTAB), or in the
; string space but named by another variable; not for a literal in the text,
; nor for a temporary's, which the variable takes over. DX returns at the
; variable, for FOR.
LETSTR:         LDA     PTR+1
                PHA
                LDA     PTR
                PHA
                LDA     FACLO          ; DX: the result's descriptor
                STA     RDL
                LDA     FACLO+1
                STA     RDH
                LDY     #1             ; CX: its data
                LDA     (RDL),Y
                STA     RCL
                INY
                LDA     (RDL),Y
                STA     RCH
                LDA     TXTTAB         ; in a buffer: copied
                CMP     RCL
                LDA     TXTTAB+1
                SBC     RCH
                BCS     INBUFC
                LDA     STREND         ; not in the string space: not copied
                CMP     RCL
                LDA     STREND+1
                SBC     RCH
                BCS     DNTCPY
                LDA     #<(DSCTMP-1)   ; a variable's: copied
                CMP     RDL
                LDA     #>(DSCTMP-1)
                SBC     RDH
                BCC     INBUFC
                LDA     #<(TEMPST-1)   ; a temporary's: not copied
                CMP     RDL
                LDA     #>(TEMPST-1)
                SBC     RDH
                BCC     DNTCPY
INBUFC:         JSR     FRETMS         ; (a temporary freed: its data stays)
                LDA     RDL
                STA     RBL
                LDA     RDH
                STA     RBH
                JSR     STRCPY         ; DX: DSCTMP
DNTCPY:         JSR     FRETMS         ; the temporary freed, not its space
                PLA
                STA     PTR
                PLA
                STA     PTR+1
                LDY     #2             ; COPNUM: the descriptor in
@m:             LDA     (RDL),Y
                STA     (PTR),Y
                DEY
                BPL     @m
                LDA     PTR
                STA     RDL
                LDA     PTR+1
                STA     RDH
                RTS

; --- ON (GWMAIN.ASM 2357) --------------------------------------------------------------

; ONGOTO: A the character after ON, as CHRGTR left it. ON ERROR GOTO line:
; the line's link to ONELIN (0 for GOTO 0). FNDLIN keeps TXTPTR, so it is
; the 8086's FNDLN1 (which saves BX round FNDLIN) as it stands. C at RESTRP
; is the 8086's: set, a line was found; clear, GOTO 0.
ONGOTOP:        CMP     #ERROR_TK      ; ON ERROR?
                BNE     NTOERR
                JSR     CHRGTR
                JSR     SYNCHR
                .byte   GOTO_TK
                JSR     LINGET
                LDA     RDL            ; line 0: the trap off
                ORA     RDH
                CLC                    ; (the 8086's OR clears C)
                BEQ     RESTRP
                JSR     FNDLIN         ; FNDLN1: C set, found
                BCS     :+
                JMP     USERR
:               LDA     RCL            ; DX: the line's link (C kept)
                STA     RDL
                LDA     RCH
                STA     RDH
; RESTRP (GWMAIN.ASM 2373)
RESTRP:         LDA     RDL
                STA     ONELIN
                LDA     RDH
                STA     ONELIN+1
                BCC     :+
                RTS                    ; a line: done
:               LDA     ONEFLG         ; GOTO 0 in the handler?
                BNE     :+
                RTS
:               LDA     ERRFLG         ; yes: the error happens after all
                STA     RDL
                JMP     ERRESM

; NTOERR (GWMAIN.ASM 2384): ON event GOSUB line (ONGOTP, p3/gwsts.s: C
; clear, CH the event's id, CL the line numbers it takes, 1): each line's
; link set as its event's GOSUB line (SETGSB), line 0 clearing it; a line not
; there is Undefined line number, more lines than CL Syntax error. The 8086
; keeps CX and its count on its stack round LINGET and FNDLN1: ONGCX and
; ONGCNT here. Not an event (C set): ON's numeric form, NTONGS.
NTOERR:         JSR     ONGOTP         ; ON event GOSUB?
                BCS     NTONGS         ; not an event trap
                LDA     RCL            ; save the event's id (CH) and the
                STA     ONGCX          ; lines it may have (CL)
                LDA     RCH
                STA     ONGCX+1
                JSR     CHRGTR         ; skip over the event's last token
                JSR     SYNCHR
                .byte   GOSUB_TK       ; ON event GOSUB nn
                LDA     #0             ; AL: the line number count
; ONGSB0 (GWMAIN.ASM 2394)
ONGSB0:         CMP     ONGCX          ; within the range of traps allowed?
                BCC     :+
                JMP     SNERR
:               STA     ONGCNT
                JSR     LINGET
                LDA     RDL            ; line 0?
                ORA     RDH
                BEQ     RSTRAP         ; yes: just reset the trap's line
                JSR     FNDLIN         ; FNDLN1 (TXTPTR kept): C set, found
                LDA     RCL            ; DX: the line's link (C kept)
                STA     RDL
                LDA     RCH
                STA     RDH
                BCS     RSTRAP
                JMP     USERR          ; the line isn't there

; RSTRAP (GWMAIN.ASM 2415)
RSTRAP:         LDA     ONGCNT         ; the event: CH + the count
                CLC
                ADC     ONGCX+1
                JSR     SETGSB         ; its GOSUB line, DX
                DECW    TXTPTR
                JSR     CHRGTR
                BNE     :+
                RTS                    ; the statement's end
:               JSR     SYNCHR
                .byte   ','
                LDA     ONGCNT         ; the next
                INC     A
                BRA     ONGSB0

; NTONGS (GWMAIN.ASM 2443): the index, 0-255, or Illegal function call.
NTONGS:         JSR     GETBYT         ; DL
; NTONG1 (GWMAIN.ASM 2447): GOSUB, or GOTO; CH the token, CL the count.
NTONG1:         LDA     (TXTPTR)
                STA     RCH
                CMP     #GOSUB_TK
                BEQ     ISGOSU
                JSR     SYNCHR
                .byte   GOTO_TK
                DECW    TXTPTR
ISGOSU:         LDA     RDL
                STA     RCL
; LOOPON (GWMAIN.ASM 2456): CL-1 line numbers skipped, then the statement
; started at the comma before its line number (or, for the first, where
; the 8086 leaves it). A list too short: on to the next statement.
LOOPON:         DEC     RCL
                BNE     :+
                LDA     RCH            ; done: GOTO or GOSUB, for the home
                STA     ONTOK          ; block's stub to start (p8/far3.s)
                RTS
:               JSR     LINGT2         ; past a line number
                CMP     #','
                BEQ     LOOPON
                RTS

; --- RETURN's event part (GWMAIN.ASM 2172) ----------------------------------------------

; RTNTRP: from the home block's RETURN (p8/gwmain.s RTRNOK), FORPTR at the
; GOSUB entry's flag address, which isn't 0 (an ON event GOSUB's: GOSUB2).
; The 8086's POP BX, and if the trap is on (F_TRPO), RSTTRP: the stop GOTRP
; put on it taken off, so a request kept meanwhile is taken now.
RTNTRP:         LDA     (FORPTR)       ; BX: the trap's flag
                STA     RBL
                LDY     #1
                LDA     (FORPTR),Y
                STA     RBH
                LDA     (RBL)          ; is the trap on?
                AND     #F_TRPO
                BEQ     :+
                JMP     RSTTRP         ; yes: reset its stop (a tail call)
:               RTS

; --- RESUME (GWMAIN.ASM 2471) ------------------------------------------------------------

; RESUME: only in the handler (ONEFLG), else RESUME without error. ERR
; becomes 0. RESUME and RESUME 0: the erring statement again (TXTPTR at
; ERRTXT, NEWSTT's). RESUME NEXT: the statement after it (ERRTXT's, skipped
; by DATA). RESUME line: GOTO2's. ONEFLG cleared on each way out, after
; GOTO2 (so its Undefined line number isn't trapped); a statement not ended
; is left to NEWSTT's Syntax error.
RESUME:        LDA     ONEFLG
                BNE     :+
                JMP     REERR
:               STZ     ERRFLG
                LDA     (TXTPTR)       ; the current character
                CMP     #NEXT_TK
                BEQ     RESNXT
                JSR     LINGET
                BEQ     :+
                RTS                    ; not ended
:               LDA     RDL            ; RESUME 0, or plain?
                ORA     RDH
                BEQ     RES0
                JSR     GOTO2
                STZ     ONEFLG
                RTS

; RESNXT (GWMAIN.ASM 2495)
RESNXT:         JSR     CHRGTR         ; must end here
                BEQ     RESTXT         ; Z: RESUME NEXT
                RTS

; RES0 (GWMAIN.ASM 2500)
RES0:           STZ     ONEFLG
                LDA     #1             ; Z clear: RESUME
; RESTXT (GWMAIN.ASM 2503): the 8086's moves keep Z; PHP and PLP keep it
; here.
RESTXT:         PHP
                LDA     ERRTXT
                STA     TXTPTR
                LDA     ERRTXT+1
                STA     TXTPTR+1
                LDA     ERRLIN         ; CURLIN: the error's
                STA     CURLIN
                LDA     ERRLIN+1
                STA     CURLIN+1
                PLP
                BEQ     :+
                RTS                    ; RESUME: to NEWSTT
:               LDA     (TXTPTR)       ; ":", or the zero before a line
                BNE     NOTBGL
                CLC                    ; past the line's link and number
                LDA     TXTPTR
                ADC     #4
                STA     TXTPTR
                BCC     NOTBGL
                INC     TXTPTR+1
; NOTBGL (GWMAIN.ASM 2517)
NOTBGL:         INCW    TXTPTR         ; the statement's start
                STZ     ONEFLG
                JMP     DATA           ; past it: a tail call

; --- ERROR (GWMAIN.ASM 2528) ----------------------------------------------------------------

; ERRORS: ERROR n, 1-255: error n (0, or more than 255: Illegal function
; call); a statement not ended is left to NEWSTT's Syntax error.
ERRORS:        JSR     GETBYT
                BEQ     :+
                RTS
:               LDA     RDL
                BNE     GOERR
                JMP     FCERR

GOERR:          JMP     ERROR          ; GWMAIN.ASM 2535 GOERR

; --- AUTO (GWMAIN.ASM 2546) ------------------------------------------------------------------

; AUTO: the first line 10 unless given (LINSPC: n, or "." for DOT), the
; increment 10 unless given after a comma; a comma alone, AUTINC's old one.
; An increment of 0 is Illegal function call; anything after it, Syntax
; error. Then AUTINC, AUTFLG (the increment's two bytes ORed, nonzero, as
; the 8086's AL) and AUTLIN, and back: the stub drops NEWSTT's return and
; goes to MAIN. Z on entry is CHRGTR's: the statement's end. The first line
; is kept in AUFST (P3's), where the 8086 keeps it on its stack.
AUTOP:          PHP                    ; (the flags kept round the moves)
                LDX     #10            ; DX = 10
                STX     RDL
                STZ     RDH
                STX     AUFST          ; PUSH DX: the first line, 10
                STZ     AUFST+1
                PLP
                BEQ     SNGAUT         ; AUTO alone: 10, 10
                JSR     LINSPC         ; the first line (Z: the end)
                PHP
                LDA     RDL            ; XTHL: it kept, and BX = 10
                STA     AUFST
                LDA     RDH
                STA     AUFST+1
                LDA     #10
                STA     RBL
                STZ     RBH
                PLP
                BEQ     SNGAU1         ; AUTO n: an increment of 10
                JSR     SYNCHR         ; a comma must follow
                .byte   ','
                PHP
                LDA     AUTINC         ; DX: the old increment
                STA     RDL
                LDA     AUTINC+1
                STA     RDH
                PLP
                BEQ     SNGAUT         ; AUTO n,: the old one
                JSR     LINGET         ; the increment
                BEQ     SNGAUT
                JMP     SNERR          ; should have ended

; SNGAUT (GWMAIN.ASM 2563): BX = DX
SNGAUT:         LDA     RDL
                STA     RBL
                LDA     RDH
                STA     RBH
; SNGAU1 (GWMAIN.ASM 2564)
SNGAU1:         LDA     RBH            ; an increment of 0: Illegal function call
                ORA     RBL
                BNE     :+
                JMP     FCERR
:               LDX     RBL
                STX     AUTINC
                LDX     RBH
                STX     AUTINC+1
                STA     AUTFLG         ; AUTO from MAIN on
                LDA     AUFST          ; POP BX: AUTLIN, the first line
                STA     AUTLIN
                LDA     AUFST+1
                STA     AUTLIN+1
                RTS

; --- IF ... THEN ... ELSE -----------------------------------------------------------

IFS:            JSR     FRMEVL
                LDA     (TXTPTR)
                CMP     #','
                BNE     :+
                JSR     CHRGTR
:               CMP     #GOTO_TK
                BEQ     OKGOTO
                JSR     SYNCHR
                .byte   THEN_TK
                DECW    TXTPTR
OKGOTO:         JSR     VSIGN
                BEQ     FALSIF
DOCOND:         JSR     CHRGTR         ; "THEN 100", "THEN statement"
                BNE     :+
                RTS
:               CMP     #LINCON
                BNE     :+
                JMP     GOTO
:               CMP     #PTRCON
                BEQ     :+
                JMP     GONE2
:               LDA     CONLO
                STA     TXTPTR
                LDA     CONLO+1
                STA     TXTPTR+1
                RTS

FALSIF:         LDA     #1             ; the ELSEs to see
                STA     RDH
SKPMRF:         JSR     DATA
                CMP     #0
                BNE     :+
                RTS
:               JSR     CHRGTR
                CMP     #ELSE_TK
                BNE     SKPMRF
                DEC     RDH
                BNE     SKPMRF
                BRA     DOCOND

;@@ p1/gwmain.s
; GWMAIN.ASM's LINE INPUT, INPUT and READ, translated, in block P1
; (hw/oodos.md, "The plan, phase 7"):
;
;   LINEP           LINE INPUT [;]["prompt";]v$: the line as it was typed
;   INPUTP          INPUT [;]["prompt";|,]v[,v...]: a line typed, checked
;                   whole first (pass 1: each value's type and the count,
;                   nothing assigned), then assigned (pass 2); a bad line is
;                   "?Redo from start" and the statement again
;   READ           READ v[,v...]: from DATA, DATPTR on; a value READ can't
;                   take is Syntax error in the DATA's line
;   QTINP           the prompt
;   SCNVAL          a value from the data: a string (quoted, or to a comma,
;                   or to a colon in DATA) or a number ($FIN)
;
; The home block's INPUT, LINE and READ stubs (p8/gwmain.s) far call these.
; The 8086 holds two text pointers, the variable list's and the data's (the
; line typed, or the DATA statements), swapping them with XTHL; every
; routine reads at TXTPTR, so here XTHL swaps TXTPTR with OTHPTR. What the
; 8086 keeps on its stack is in this block's RAM: the list's start
; (VLSTRT; pass 2's data starts at BUFMIN), the variable (INPVAR), the
; value's type (INPTYP). A return with C set is INPUT's ^C (STPEND, the
; resident caller's). The graphics LINE is 7e's: Advanced Feature.
;
; A file's (7c): INPUT # (FILSTI) has P4's FILINP set PTRFIL to the file,
; then goes on as INPUT's pass 2 with BUFMIN's comma for its data, and each
; value is P4's FILIND (SCNVAL's ISFLIO), an item read from the file into
; BUF in one far call. LINE INPUT # is P4's DLINE, whole.
;@@

; --- LINE INPUT (GWMAIN.ASM 2636) ------------------------------------------------

LINEP:          CMP     #INPUT_TK      ; LINE alone: GLINE, the graphics' (7e)
                BEQ     :+
                JMP     ADVERR
:               JSR     SYNCHR
                .byte   INPUT_TK
                CMP     #'#'           ; DLINE, a file's (P4's)
                BNE     :+
                JSR     DLINE
                CLC
                RTS
:               JSR     SCNSEM
                JSR     QTINP
                JSR     PTRGET         ; the string to set
                JSR     CHKSTR
                LDA     PTR
                STA     INPVAR
                LDA     PTR+1
                STA     INPVAR+1
                LDA     TXTPTR         ; the text pointer, kept
                STA     OTHPTR
                LDA     TXTPTR+1
                STA     OTHPTR+1
                JSR     SINLIN         ; TXTPTR at BUFMIN
                BCS     XTHLC          ; ^C: STPEND
RELINE:         STZ     RCH            ; the line a literal, to its zero
                JSR     STRLT3
                JSR     XTHL           ; the text pointer back
                LDA     INPVAR         ; LETCN2: the assignment
                STA     PTR
                LDA     INPVAR+1
                STA     PTR+1
                LDA     #VT_STR
                JSR     INPCOM
                CLC
                RTS

XTHLC:          JSR     XTHL
                SEC
                RTS

; --- INPUT (GWMAIN.ASM 2713) -----------------------------------------------------

; FILSTI (GWMAIN.ASM 2709): INPUT #: the file set up for input (P4's FILINP,
; past its comma), the variable list kept, and BUFMIN's comma as the data,
; at INPCN3, as pass 2 (a file's values are read one at a time, each when
; its variable wants it: SCNVAL's FILIND).
FILSTI:         JSR     FILINP
                LDA     TXTPTR         ; PUSH BX: the variable list
                STA     VLSTRT
                LDA     TXTPTR+1
                STA     VLSTRT+1
                LDA     #<BUFMIN
                STA     TXTPTR
                LDA     #>BUFMIN
                STA     TXTPTR+1
                JMP     INPCN3

INPUTP:         CMP     #'#'           ; FILSTI, a file's
                BEQ     FILSTI
                JSR     SCNSEM
                JSR     QTINP
NOTQTI:         LDA     TXTPTR         ; the variable list
                STA     VLSTRT
                LDA     TXTPTR+1
                STA     VLSTRT+1
GETAGN:         LDA     INPQM          ; "? " unless the prompt had a comma
                BEQ     SUPPRS
                LDA     #'?'
                JSR     OUTDO
                LDA     #' '
                JSR     OUTDO
SUPPRS:         JSR     SINLIN         ; TXTPTR at BUFMIN
                BCC     :+
                LDA     VLSTRT         ; ^C: STPEND
                STA     TXTPTR
                LDA     VLSTRT+1
                STA     TXTPTR+1
                RTS
; Pass 1, as ANSI asks: no value assigned before the types and the count are
; checked. The list is scanned without its subscripts (SUBFLG $80; PTRGTN
; makes no variable), each value scanned (SCNVAL with INPPAS 0).
:               STZ     FLGINP         ; INPUT (SCNVAL's strings end at no ":")
                LDA     #','           ; a comma before the data
                STA     (TXTPTR)
                LDA     TXTPTR         ; the data's pointer, pass 1's
                STA     OTHPTR
                LDA     TXTPTR+1
                STA     OTHPTR+1
                LDA     VLSTRT
                STA     TXTPTR
                LDA     VLSTRT+1
                STA     TXTPTR+1
                DECW    TXTPTR
VARLOP:         LDA     #$80           ; no subscripts: back at the "("
                STA     SUBFLG
                JSR     CHRGTR
                JSR     PTRGTN
                DECW    TXTPTR         ; the terminator rescanned (DECW uses A)
                LDY     #1
                LDA     (TXTPTR),Y
                CMP     #'['
                BEQ     SCNBKT
                CMP     #'('
                BNE     ENDSCN
SCNBKT:         INCW    TXTPTR         ; the subscripts skipped, by their brackets
                STZ     PARCNT
SCNOPN:         INC     PARCNT
SCNCON:         JSR     CHRGTR
                BNE     :+
                JMP     SNERR          ; the statement ends inside them
:               CMP     #'"'
                BEQ     SCNSTR
                CMP     #'('
                BEQ     SCNOPN
                CMP     #'['           ; (a "[" isn't counted: the 8086's)
                BEQ     SCNCON
                CMP     #']'
                BEQ     LEFPRN
                CMP     #')'
                BNE     SCNCON
LEFPRN:         DEC     PARCNT
                BNE     SCNCON
ENDSCN:         JSR     CHRGTR         ; the variable's end: the list's, or a comma
                BEQ     OKVLST
                CMP     #','
                BEQ     OKVLST
                JMP     SNERR

SCNSTR:         INCW    TXTPTR         ; a string in a subscript, to its quote
                LDA     (TXTPTR)
                BNE     :+
                JMP     SNERR
:               CMP     #'"'
                BNE     SCNSTR
                BRA     SCNCON

OKVLST:         JSR     XTHL           ; the data: a comma, then the value
                LDA     (TXTPTR)
                CMP     #','
                BNE     INPBAK
                LDA     #1
                STA     OVCSTR
                STA     FLGSCN         ; $FIN's overflows print, and come back
                JSR     SCNVAL
                DEC     FLGSCN
                LDA     OVCSTR         ; an overflow printed: again
                DEC     A
                BNE     INPBAK
                JSR     GETYP          ; a string's temporary freed
                BNE     :+
                JSR     FREFAC
:               DECW    TXTPTR         ; past spaces after it
                JSR     CHRGTR
                JSR     XTHL
                LDA     (TXTPTR)       ; more variables?
                CMP     #','
                JEQ     VARLOP
                LDA     OTHPTR         ; no: the data must end too
                STA     TXTPTR
                LDA     OTHPTR+1
                STA     TXTPTR+1
                DECW    TXTPTR
                JSR     CHRGTR
                CMP     #0             ; a true end (GWMAIN.ASM's OR AL,AL): a ':'
                BNE     RDOINP         ; isn't one, and asks again
                LDA     #<BUFMIN       ; pass 2, from the data's start
                STA     TXTPTR
                LDA     #>BUFMIN
                STA     TXTPTR+1
INPCN3:         LDA     #','
                STA     (TXTPTR)
INPCON:         STZ     FLGINP         ; the list in TXTPTR, the data in OTHPTR
                LDA     TXTPTR
                STA     OTHPTR
                LDA     TXTPTR+1
                STA     OTHPTR+1
                LDA     VLSTRT
                STA     TXTPTR
                LDA     VLSTRT+1
                STA     TXTPTR+1
                BRA     LOPDAT

; INPBAK, RDOIN2, RDOINP (GWMAIN.ASM 2687): the data badly formed: "?Redo
; from start", and back to NEWSTT at the statement's start, to run INPUT
; again. TRMNOK: a READ's value badly formed: Syntax error in its DATA.
TRMNOK:         LDA     FLGINP
                BEQ     RDOINP
                JMP     DATSNE

INPBAK:
RDOIN2:
RDOINP:         LDA     #<TRYAGN
                STA     PTR
                LDA     #>TRYAGN
                STA     PTR+1
                JSR     STROUTC
                LDA     SAVTXT
                STA     TXTPTR
                LDA     SAVTXT+1
                STA     TXTPTR+1
                CLC
                RTS

; --- READ (GWMAIN.ASM 2866) ------------------------------------------------------

; READ: the list in TXTPTR, DATPTR's data in OTHPTR; FLGINP 1. Both READ and
; INPUT's pass 2 go on at LOPDAT, the data pointer always at a terminator
; (",", ":" or a line's end) before each value.
READ:          LDA     TXTPTR
                STA     OTHPTR
                LDA     TXTPTR+1
                STA     OTHPTR+1
                LDA     #1
                STA     FLGINP
                LDA     DATPTR
                STA     TXTPTR
                LDA     DATPTR+1
                STA     TXTPTR+1
                JSR     XTHL
                BRA     LOPDAT

LOPDT2:         JSR     SYNCHR
                .byte   ','
LOPDAT:         JSR     PTRGET         ; the next variable
                JSR     XTHL           ; to the data
                LDA     PTR
                STA     INPVAR
                LDA     PTR+1
                STA     INPVAR+1
                LDA     (TXTPTR)       ; a comma: a value follows
                CMP     #','
                BEQ     DATBK
                LDA     FLGINP         ; READ: the next DATA statement
                BEQ     DATBK
                JMP     DATLOP

DATBK:          LDA     #1             ; pass 2: SCNVAL assigns
                STA     INPPAS
                JSR     SCNVL1
STRDN2:         DECW    TXTPTR         ; the value must end at a terminator
                JSR     CHRGTR
                BEQ     TRMOK
                CMP     #','
                BNE     TRMNOK
TRMOK:          JSR     XTHL           ; to the list: more?
                DECW    TXTPTR
                JSR     CHRGTR
                BNE     LOPDT2
                LDA     FLGINP         ; the end: READ keeps its place in DATPTR
                BEQ     FINPRG
                LDA     OTHPTR
                LDX     OTHPTR+1
                JSR     RESFIN
                CLC
                RTS

FINPRG:         JSR     FINPRT
                CLC
                RTS

; DATLOP, DATFND, NOWLIN (GWMAIN.ASM 3036): the next DATA statement, by
; DATA's own skip; each line's number to DATLIN, for DATSNE. None left: Out
; of DATA.
DATLOP:         JSR     DATA
DATFND:         CMP     #0
                BNE     NOWLIN
                INCW    TXTPTR         ; the next line's link
                LDA     (TXTPTR)
                INCW    TXTPTR
                ORA     (TXTPTR)
                BNE     :+
                LDA     #ERROD
                JMP     ERROR
:               INCW    TXTPTR
                LDA     (TXTPTR)
                STA     DATLIN
                INCW    TXTPTR
                LDA     (TXTPTR)
                STA     DATLIN+1
NOWLIN:         JSR     CHRGTR         ; the statement: DATA?
                CMP     #DATA_TK
                BNE     DATLOP
                BRA     DATBK

; --- QTINP (GWMAIN.ASM 2721) -----------------------------------------------------

; A prompt: a string, then ";" ("? " after it) or "," (no "? "). INPQM is
; the 8086's TEMPA+1: nonzero for "? ".
QTINP:          LDX     #$FF
                STX     INPQM
                CMP     #'"'
                BEQ     :+
                RTS
:               JSR     STRLTI
                CMP     #','
                BNE     NTICMA
                STZ     INPQM
                JSR     CHRGTR
                BRA     INPCMA

NTICMA:         JSR     SYNCHR
                .byte   ';'
INPCMA:         JMP     STRPRT

; XTHL: TXTPTR and OTHPTR swapped.
XTHL:           LDA     TXTPTR
                LDX     OTHPTR
                STA     OTHPTR
                STX     TXTPTR
                LDA     TXTPTR+1
                LDX     OTHPTR+1
                STA     OTHPTR+1
                STX     TXTPTR+1
                RTS

; --- SCNVAL (GWMAIN.ASM 2916) ----------------------------------------------------

; A value at TXTPTR+1 for the variable PTRGET (or PTRGTN) last found,
; VALTYP its type. A string: quoted, to its quote; else to a comma, or, in
; DATA, a colon, its trailing spaces dropped (STRLT2 with CH ","). Unquoted
; it may be all digits: only the variable's type decides. A number: $FIN
; ($FINDB for a double). DOASIG: in pass 2 (INPPAS not 0), assigned to
; INPVAR as LET assigns (INPCOM). A file's value is P4's FILIND (DSKCOM.ASM),
; which reads it from the file and makes it, TXTPTR kept; the variable's
; type, which FILIND's GETYPR gives the 8086's DOASIG on its stack, is in
; INPTYP first (VALTYP changes as the value is made).
SCNVAL:         STZ     INPPAS         ; pass 1: scanned only
SCNVL1:         JSR     ISFLIO
                BEQ     :+
                JSR     GETYP
                STA     INPTYP
                JSR     FILIND
                BRA     DOASIG
:               JSR     GETYP
                STA     INPTYP
                BNE     NUMINS
                JSR     CHRGTR         ; a string
                STA     RDH            ; DH and CH: quoted, the quote
                STA     RCH
                CMP     #'"'
                BEQ     NOWGET
                LDA     FLGINP         ; else a comma, and in DATA a colon
                STA     RDH
                BEQ     NCOLST
                LDA     #':'
                STA     RDH
NCOLST:         LDA     #','
                STA     RCH
                DECW    TXTPTR         ; its first character is in it
NOWGET:         JSR     STRLT2
                BRA     DOASIG

NUMINS:         JSR     CHRGTR
                LDA     INPTYP
                CMP     #VT_DBL - 3
                BCS     :+
                JSR     FIN
                BRA     DOASIG
:               JSR     FINDBL
DOASIG:         LDA     INPPAS
                BNE     :+
                RTS                    ; pass 1
:               LDA     INPVAR
                STA     PTR
                LDA     INPVAR+1
                STA     PTR+1
                LDA     INPTYP         ; the variable's VALTYP
                CLC
                ADC     #3
                JMP     INPCOM

;@@ p1/peek.s
; GWMAIN.ASM's PEEK, in block P1 (hw/oodos.md, "The plan, phase 7": 7c's
; tail), beside FRQINT (p1/strfn.s), reached from FUNDSP by the resident
; PEEK (res/bistrs.s), back through LABBCK:
;
;   PEEK     PEEK(address): the byte at DEF SEG's segment x 16 + the
;             address, as an integer
;
; The 8086 loads ES from SAVSEG and asks the OEM's PEKFLT first. Here the
; byte comes straight from the CPU's own address when the segment is 0 and
; the address is below $C000 (the program's blocks 0-2: VARPTR's results);
; any other comes from P5's DSBYTE, the OEM's router (p5/seed.s), one far
; call more: blocks 0-2 by another segment, an allocated block or banks 9-B
; by GX_BLOCK, the rest by function 83; bank 8 the screen page in screen
; mode (7d3: the active page, up to its reach), else Illegal function call.
; IBM's BASVAR words, which PEKFLT gave in place of some of BASIC's own, aren't
; given (the owner, 2026-11-18: ledger.txt): VARPTR serves.
;@@

; PEEK: the FAC (PARCHK's) the address; FRQINT: -32768..65535, unsigned.
; PRODIR inline: a protected program's direct line is Illegal function
; call (GIODSK.ASM's; P3 has it, P1 not).
PEEK:          JSR     FRQINT         ; BX
                LDA     CURLIN         ; PRODIR: direct (CURLIN $FFFF)
                AND     CURLIN+1
                INC     A
                BNE     @seg
                LDA     PROFLG         ; and protected
                BEQ     @seg
                JMP     FCERR
@seg:           LDA     SAVSEG         ; segment 0 below $C000: the CPU's own
                ORA     SAVSEG+1
                BNE     @far
                LDA     RBH
                CMP     #$C0
                BCS     @far
                LDA     (RBL)
                JMP     SNGFLT         ; PEKVAL
@far:           LDA     RBL            ; DSBYTE: DX the address, C clear a PEEK
                STA     RDL
                LDA     RBH
                STA     RDH
                CLC
                JSL     B_DSBYTE
                JMP     SNGFLT

;@@ p3/poke.s
; GWMAIN.ASM's POKE, in block P3 (hw/oodos.md, "The plan, phase 7": 7c's
; tail), reached by its home block stub (p8/far3.s):
;
;   POKE     POKE address, byte: the byte to DEF SEG's segment x 16 + the
;             address
;
; As PEEK (p1/peek.s): straight to the CPU's own address under segment 0
; below $C000, else by P5's DSBYTE (p5/seed.s), the OEM's POKFLT's place;
; there a byte OODOS's function 83 won't write, and bank 8 outside the
; screen page (7d3: in screen mode the active page, up to its reach), are
; Illegal function call.
;@@

; POKE (GWMAIN.ASM 3062): the address (FRMQNT: DX), kept on the 6502's
; stack as the 8086 keeps it on its own; PRODIR; ","; the byte (GETBYT).
POKE:          JSR     FRMQNT
                LDA     RDH            ; PUSH DX
                PHA
                LDA     RDL
                PHA
                JSR     PRODIR
                JSR     SYNCHR
                .byte   ','
                JSR     GETBYT         ; A
                PLX                    ; POP DX
                STX     RDL
                PLX
                STX     RDH
                LDX     SAVSEG         ; segment 0 below $C000: the CPU's own
                BNE     @far
                LDX     SAVSEG+1
                BNE     @far
                LDX     RDH
                CPX     #$C0
                BCS     @far
                STA     (RDL)          ; STOSB
                RTS
@far:           SEC                    ; DSBYTE: C set a POKE of A
                JSL     B_DSBYTE
                RTS

; --- FRMQNT (GWMAIN.ASM 3076) -------------------------------------------------------------

; A formula, then FRQINT (P1's: 32768..65535 taken as such), the value in
; DX: FRCINT's BX, which the 8086 exchanges into DX.
FRMQNT:         JSR     FRMEVL
                JSR     FRQINT
                LDA     RBL
                STA     RDL
                LDA     RBH
                STA     RDH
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

; FRQINT (GWMAIN.ASM 3084): the FAC to an integer, 32768..65535 taken as
; that less 65536.
FRQINT:         JSR     GETYP
                BMI     @int           ; an integer already
                LDA     FACEXP
                CMP     #$90           ; 32768 to 65535?
                BNE     @int
                JSR     SIGNS
                BMI     @int           ; negative: only -32768 will do
                JSR     FRCSNG
                STZ     RDL            ; BXDX = -65536
                STZ     RDH
                LDA     #$80
                STA     RBL
                LDA     #$91
                STA     RBH
                JSR     FADDS
@int:           JMP     FRCINT

; --- RENUM (GWMAIN.ASM 3108 RESEQ) ----------------------------------------------------------

; RESEQP: RENUM [new][, [old][, inc]]: the lines from old on (0, all of
; them, if not given) numbered from new (10) by inc (10). "." for new or
; old is DOT (LINSPC). Illegal function call for an increment of 0, for a
; new number at or below a line kept (the first line numbered new or more
; would come before the first line renumbered), and for a last number past
; 65529; all checked before anything changes. Then SCCLIN turns each line
; number in the text into a pointer to its line (saying "Undefined line"
; for one not there, which keeps its number), the lines get their new
; numbers, and SCCPTR turns the pointers back into the lines' numbers, the
; new ones (SCCALL). The 8086 keeps new, the increment and the first line
; on its stack; here they are RSNN, RSINC and RSPTR (P3's), and new is CX,
; old DX, while the arguments are read.
RESEQP:         PHP                    ; Z: CHRGTR's, the statement's end
                LDX     #10            ; CX = 10: new, and the increment
                STX     RCL
                STX     RSINC
                STZ     RCH
                STZ     RSINC+1
                STZ     RDL            ; DX = 0: old, all the lines
                STZ     RDH
                PLP
                BEQ     RESNN          ; RENUM alone: 10 by 10
                CMP     #','
                BEQ     EATCOM         ; no new: 10
                JSR     LINSPC         ; new
                PHP
                LDA     RDL
                STA     RCL
                LDA     RDH
                STA     RCH
                STZ     RDL            ; DX back: 0
                STZ     RDH
                PLP
                BEQ     RESNN
; EATCOM (GWMAIN.ASM 3122)
EATCOM:         JSR     SYNCHR
                .byte   ','
                JSR     LINSPC         ; old
                BEQ     RESNN
                JSR     SYNCHR         ; (the old increment dropped)
                .byte   ','
                LDA     RDH            ; old kept
                PHA
                LDA     RDL
                PHA
                JSR     LINGET         ; the increment
                BEQ     :+
                JMP     SNERR          ; should have ended
:               LDA     RDL            ; 0: Illegal function call
                ORA     RDH
                BNE     :+
                JMP     FCERR
:               LDA     RDL
                STA     RSINC
                LDA     RDH
                STA     RSINC+1
                PLA
                STA     RDL
                PLA
                STA     RDH
; RESNN (GWMAIN.ASM 3141): CX new, DX old.
RESNN:          LDA     RCL
                STA     RSNN
                LDA     RCH
                STA     RSNN+1
                JSR     FNDLIN         ; old's line, or the one after it
                LDA     RCL
                STA     RSPTR
                LDA     RCH
                STA     RSPTR+1
                LDA     RSNN           ; new's
                STA     RDL
                LDA     RSNN+1
                STA     RDH
                JSR     FNDLIN
                LDA     RCL            ; new's at or after old's, or Illegal
                CMP     RSPTR          ; function call: the program can't be
                LDA     RCH            ; renumbered on top of itself
                SBC     RSPTR+1
                BCS     :+
                JMP     FCERR
:               LDA     RSPTR          ; BX: the first line to renumber
                STA     PTR
                LDA     RSPTR+1
                STA     PTR+1
                LDA     RSNN           ; DX: the line numbers counted up
                STA     RDL
                LDA     RSNN+1
                STA     RDH
; NXTRSL (GWMAIN.ASM 3175): the last new number found, before anything
; changes. Each line's link; at the end's zero link, done; and none added
; for the last line (the one whose next is the end).
NXTRSL:         LDY     #1             ; the link
                LDA     (PTR)
                TAX
                ORA     (PTR),Y
                BEQ     RESSD1         ; zero: done
                LDA     (PTR),Y
                STA     PTR+1
                STX     PTR
                LDA     (PTR)          ; the next line's link
                ORA     (PTR),Y
                BEQ     RESSD1
; NXTRSC (GWMAIN.ASM 3164)
NXTRSC:         CLC                    ; one increment more
                LDA     RDL
                ADC     RSINC
                STA     RDL
                LDA     RDH
                ADC     RSINC+1
                STA     RDH
                BCC     :+
                JMP     FCERR          ; the increment was too large
:               LDA     #<65529        ; past 65529: the same
                CMP     RDL
                LDA     #>65529
                SBC     RDH
                BCS     NXTRSL
                JMP     FCERR

; RESSD1 (GWMAIN.ASM 3191): the numbers to pointers, then the lines
; numbered.
RESSD1:         JSR     SCCLIN
                LDA     RSPTR
                STA     PTR
                LDA     RSPTR+1
                STA     PTR+1
                LDA     RSNN
                STA     RDL
                LDA     RSNN+1
                STA     RDH
; RESNX1 (GWMAIN.ASM 3197)
RESNX1:         LDY     #1             ; the link: zero at the end
                LDA     (PTR)
                TAX
                ORA     (PTR),Y
                BEQ     SCCALL
                LDA     (PTR),Y
                PHA
                INY                    ; the new number
                LDA     RDL
                STA     (PTR),Y
                INY
                LDA     RDH
                STA     (PTR),Y
                CLC                    ; and the next
                LDA     RDL
                ADC     RSINC
                STA     RDL
                LDA     RDH
                ADC     RSINC+1
                STA     RDH
                PLA                    ; on to the next line
                STA     PTR+1
                STX     PTR
                BRA     RESNX1

; SCCALL (GWMAIN.ASM 3214): the pointers back to numbers; the stub goes to
; READY (STPRDY).
SCCALL:         JSR     SCCPTR
                RTS

; --- DEPTR, SCCPTR (GWMAIN.ASM 3316, 3221) -----------------------------------------------

; DEPTR: if GOTO and the rest have turned line numbers into pointers
; (PTRFLG), back to numbers, before the program moves. SCCPTR: each PTRCON
; becomes LINCON and its line's number. SCCLIN (7b step c), the other way,
; for RENUM: PTRFLG set, and each LINCON becomes PTRCON and a pointer to
; the zero before its line; one to a line not there is left as it is, with
; "Undefined line number 100 in 20" (CRDONZ first; " in" the scanned line's
; number, SCNLN). The one special case: ON ERROR GOTO 0's 0 stays a
; LINCON, so RENUM doesn't change it. (The 8086 enters SCCLIN by skipping
; SCCPTR's XOR AL,AL, so AL is nonzero: here PTRCON, as GOTO2 sets it.)
DEPTR:          LDA     PTRFLG
                BNE     SCCPTR
                RTS

SCCLIN:         LDA     #PTRCON        ; nonzero: numbers to pointers
                BRA     SCCPT1

SCCPTR:         LDA     #0             ; pointers to numbers
SCCPT1:         STA     PTRFLG
SCNPGM:         LDA     TXTTAB
                STA     TXTPTR
                LDA     TXTTAB+1
                STA     TXTPTR+1
                DECW    TXTPTR
SCNPLN:         INCW    TXTPTR         ; the link
                LDA     (TXTPTR)
                INCW    TXTPTR
                ORA     (TXTPTR)
                BNE     :+
                RTS
:               INCW    TXTPTR         ; the line number (the 8086's DX)
                LDA     (TXTPTR)
                STA     SCNLN
                INCW    TXTPTR
                LDA     (TXTPTR)
                STA     SCNLN+1
SCNEXT:         JSR     CHRGTR
SCNEX2:         CMP     #0
                BEQ     SCNPLN
                LDX     PTRFLG         ; which way? (A kept)
                BEQ     SCNPT2         ; pointers to numbers
                CMP     #ERROR_TK      ; ERROR GOTO?
                BNE     NTERRG
                JSR     CHRGTR
                CMP     #GOTO_TK
                BNE     SCNEX2
                JSR     CHRGTR
                CMP     #LINCON
                BNE     SCNEX2
                JSR     CONDX          ; LINGT3: DX the line, then past it
                LDA     RDL            ; not line 0: a pointer
                ORA     RDH
                BNE     CHGPTR
                DECW    TXTPTR         ; SCNEX3: line 0 left a number
                BRA     SCNEXT

; NTERRG (GWMAIN.ASM 3258)
NTERRG:         CMP     #LINCON
                BNE     SCNEXT
                JSR     CONDX          ; LINGT3: DX the line, then past it
; CHGPTR (GWMAIN.ASM 3262): TXTPTR, just past the constant, kept in KSRC.
CHGPTR:         LDA     TXTPTR
                STA     KSRC
                LDA     TXTPTR+1
                STA     KSRC+1
                JSR     FNDLIN         ; DX: the line (CONDX's)         ; C set: found, CX at it
                LDA     RCL            ; CX - 1: the zero before it (C kept)
                BNE     :+
                DEC     RCH
:               DEC     RCL
                LDA     #PTRCON
                BCS     MAKPTR
                JSR     CRDONZ         ; "Undefined line number 100 in 20"
                LDA     #<LINM
                STA     PTR
                LDA     #>LINM
                STA     PTR+1
                JSR     STROUTC
                LDA     RDL
                STA     RBL
                LDA     RDH
                STA     RBH
                JSR     LINPRT
                LDA     SCNLN
                STA     RBL
                LDA     SCNLN+1
                STA     RBH
                JSR     INPRT
                BRA     SCNPOP

SCNPT2:         CMP     #PTRCON
                BNE     JSCNXT
                JSR     CONDX          ; LINGT3: DX the pointer, then past it
                LDA     TXTPTR
                STA     KSRC
                LDA     TXTPTR+1
                STA     KSRC+1
                CLC                    ; CX: its line's number
                LDA     RDL
                ADC     #3
                STA     PTR
                LDA     RDH
                ADC     #0
                STA     PTR+1
                LDA     (PTR)
                STA     RCL
                LDY     #1
                LDA     (PTR),Y
                STA     RCH
                LDA     #LINCON
MAKPTR:         LDX     CNTXT2         ; CONCHG: at the constant's end, A the token
                STX     TXTPTR
                LDX     CNTXT2+1
                STX     TXTPTR+1
                JSR     CONCH2
SCNPOP:         LDA     KSRC           ; on from the character after it
                STA     TXTPTR
                LDA     KSRC+1
                STA     TXTPTR+1
                DECW    TXTPTR
JSCNXT:         JMP     SCNEXT

; CONDX: LINGT3's way (GWMAIN.ASM 1972): DX = CONLO, the constant CHRGTR has
; just read, before CHRGTR goes past it (and may read the next constant into
; CONLO: "GOTO 30 40"; review U2). Z and C as CHRGTR leaves them. OO-1:
; CONTXT, the end of that constant, kept too (CNTXT2) for MAKPTR, so RENUM
; changes the reference itself, not a constant after it (the IBM manual's
; p. 293; the source writes at the last constant CHRGTR read).
CONDX:          LDA     CONLO
                STA     RDL
                LDA     CONLO+1
                STA     RDH
                LDA     CONTXT
                STA     CNTXT2
                LDA     CONTXT+1
                STA     CNTXT2+1
                JMP     CHRGTR

; CONCH2: overwrite the 3 bytes before TXTPTR with the token in A and CX.
CONCH2:         PHA
                SEC
                LDA     TXTPTR
                SBC     #3
                STA     PTR
                LDA     TXTPTR+1
                SBC     #0
                STA     PTR+1
                PLA
                STA     (PTR)
                LDY     #1
                LDA     RCL
                STA     (PTR),Y
                INY
                LDA     RCH
                STA     (PTR),Y
                RTS

; --- OPTION BASE (GWMAIN.ASM 3327) --------------------------------------------------------

; OPTION BASE n: the letters BASE (not a reserved word, so in the text as
; they were typed), then the digit as a character (CRUNCH keeps a digit after
; a name as it is): 0 or 1, else Syntax error. The base it has already: nothing
; more. Another: Duplicate Definition if OPTION BASE has set one before, or if
; there is an array (ARYTAB not STREND); else OPTVAL, and OPTFLG set.
OPTION:        JSR     SYNCHR
                .byte   'B'
                JSR     SYNCHR
                .byte   'A'
                JSR     SYNCHR
                .byte   'S'
                JSR     SYNCHR
                .byte   'E'
                LDA     (TXTPTR)       ; the base
                SEC
                SBC     #'0'
                BCS     :+
                JMP     SNERR
:               CMP     #2             ; only 0 and 1
                BCC     :+
                JMP     SNERR
:               STA     RCH
                LDA     OPTVAL
                CMP     RCH
                BEQ     OLDOPT         ; the base it has
                LDA     OPTFLG         ; OPTION BASE seen before?
                BEQ     :+
                JMP     DDERR
:               LDA     ARYTAB         ; any arrays yet?
                CMP     STREND
                BNE     @dd
                LDA     ARYTAB+1
                CMP     STREND+1
                BEQ     :+
@dd:            JMP     DDERR
:               LDA     RCH
                STA     OPTVAL
                INC     A              ; nonzero
                STA     OPTFLG
OLDOPT:         JMP     CHRGTR         ; GWMAIN.ASM 3363: the terminator

; --- RANDOMIZE (GWMAIN.ASM 3383) ----------------------------------------------------------

; RANDOMIZE n: n as an integer (-32768..32767) in RNDX+1 and RNDX+2 (OO-1:
; past them, its single's bytes folded, FACLO's two and FACM1 with FACEXP),
; then RNDMN2 (RND(1)'s step). RANDOMIZE alone: "Random Number Seed
; (-32768 to 32767)? " and a line typed (QINLIN), read by $FIN; anything
; after the number asks again. The text pointer is kept on the 6502's stack,
; as the 8086 keeps BX on its own; C set back for a ^C (QINLIN's C: OODOS's
; ^C breaks inside it, res/oem.s, so it comes back clear).
RANDOMP:        BEQ     INPRG          ; no argument: ask
                JSR     FRMEVL
                LDA     TXTPTR+1
                PHA
                LDA     TXTPTR
                PHA
                JSR     GETYP          ; OO-1: a single or a double FRCINT would
                BMI     @int           ; refuse (the IBM manual's p. 286 takes any
                BEQ     @int           ; number) seeds from its single's bytes
                LDA     FACEXP         ; folded, where the source's FRCINT gives
                CMP     #$90           ; Overflow (a default, for the owner's
                BCC     @lo            ; veto); what it takes, and a string, as
                BNE     @fold          ; before. By the value (review round 1,
                LDA     FACM1          ; F6): 32,768 to 65,535.99: only -32768
                CMP     #$80           ; to -32768.49 rounds into the integers
                BNE     @fold          ; (the mantissa $800000-$80007F, negative)
                LDA     FACLO+1
                BNE     @fold
                LDA     FACLO
                BPL     @int
                BRA     @fold
@lo:            CMP     #$8F           ; 16,384 to 32,767.99: 32,767.5 and past
                BNE     @int           ; round out of them (the mantissa $FFFE00
                LDA     FACM1          ; on, positive)
                CMP     #$7F
                BNE     @int
                LDA     FACLO+1
                CMP     #$FE
                BCC     @int
@fold:          JSR     FRCSNG
                LDA     FACLO
                EOR     FACLO+1
                STA     RBL
                LDA     FACM1
                EOR     FACEXP
                STA     RBH
                BRA     STRNDS
@int:           JSR     FRCINT         ; normal integers
                BRA     STRNDS

; INPRG (GWMAIN.ASM 3389)
INPRG:          LDA     TXTPTR+1
                PHA
                LDA     TXTPTR
                PHA
; INPRAG (GWMAIN.ASM 3390)
INPRAG:         LDA     #<RANMES
                STA     PTR
                LDA     #>RANMES
                STA     PTR+1
                JSR     STROUTC
                JSR     QINLIN         ; TXTPTR at BUFMIN
                BCC     :+
                PLA                    ; ^C: the text pointer back, STPEND
                STA     TXTPTR
                PLA
                STA     TXTPTR+1
                SEC
                RTS
:               INCW    TXTPTR         ; past BUFMIN to BUF
                JSR     FIN            ; a number
                LDA     (TXTPTR)       ; the terminator: only the end
                BNE     INPRAG
                JSR     FRCINT
; STRNDS (GWMAIN.ASM 3405)
STRNDS:         LDA     RBL            ; the seed: FRCINT's BX
                STA     RNDX+1
                LDA     RBH
                STA     RNDX+2
                JSR     RNDMN2
                PLA                    ; the text pointer back
                STA     TXTPTR
                PLA
                STA     TXTPTR+1
                CLC
                RTS

; --- NXTSCN, WNDSCN (GWMAIN.ASM 3418) -------------------------------------------------

; The matching NEXT (NXTSCN) or WEND (WNDSCN), from TXTPTR: each statement's
; first token looked at (after ":", THEN, ELSE and a line's start), strings
; skipped, and REM and DATA skipped whole, as their colons could look like
; statements' ends. FOR and NEXT (WHILE and WEND) are counted. NXTLIN
; follows the lines. Returns TXTPTR at the matching token (for a NEXT that
; names several variables, at the comma before the matching one); at the
; program's end, FOR Without NEXT (WHILE without WEND) in the line where it
; started. The 8086 keeps the count and the error in CX: FORCNT and SCNERR.
WNDSCN:         LDA     #ERRWH
                BRA     SCNCNT

NXTSCN:         LDA     #ERRFN
SCNCNT:         STA     SCNERR
                STZ     FORCNT
                LDA     CURLIN         ; NEXT on the same line
                STA     NXTLIN
                LDA     CURLIN+1
                STA     NXTLIN+1
FORINC:         INC     FORCNT
FNLOP:          DECW    TXTPTR
SCANWF:         JSR     CHRGTR
                BEQ     FORTRM
                CMP     #'"'           ; a string may hold any byte
                BNE     NTQTSC
QTLOPF:         JSR     CHRGTR
                CMP     #0
                BEQ     FORTRM         ; only a zero ends it, not ":"
                CMP     #'"'
                BNE     QTLOPF
NTQTSC:         CMP     #ELSE_TK       ; a statement after ELSE or THEN
                BEQ     FNNWST
                CMP     #THEN_TK
                BNE     SCANWF
FORTRM:         CMP     #0             ; ":": the next statement
                BNE     FNNWST
                INCW    TXTPTR         ; the next line's link: none, the error
                LDA     (TXTPTR)
                INCW    TXTPTR
                ORA     (TXTPTR)
                BNE     :+
                LDA     SCNERR
                JMP     ERROR
:               INCW    TXTPTR         ; its number to NXTLIN
                LDA     (TXTPTR)
                STA     NXTLIN
                INCW    TXTPTR
                LDA     (TXTPTR)
                STA     NXTLIN+1
FNNWST:         JSR     CHRGTR         ; the statement's first token
                CMP     #REM_TK
                BNE     NTREMR
                JSR     REM
                BRA     FORTRM

NTREMR:         CMP     #DATA_TK
                BNE     NTDATR
                JSR     DATA
                BRA     FORTRM

NTDATR:         LDX     SCNERR         ; FOR and NEXT, or WHILE and WEND?
                CPX     #ERRFN
                BEQ     NXTLOK
                CMP     #WHILE_TK
                BEQ     FORINC
                CMP     #WEND_TK
                BNE     FNLOP
                DEC     FORCNT
                BNE     FNLOP
                RTS

NXTLOK:         CMP     #FOR_TK
                JEQ     FORINC
                CMP     #NEXT_TK
                JNE     FNLOP
DECNXT:         DEC     FORCNT
                BNE     :+
                RTS                    ; at the NEXT, or the comma
; The variables a NEXT names, each one a FOR's: PTRGET steps over each,
; with CURLIN NEXT's line for its errors.
:               JSR     CHRGTR
                BEQ     FORTRM         ; NEXT alone
                LDA     CURLIN+1
                PHA
                LDA     CURLIN
                PHA
                LDA     NXTLIN
                STA     CURLIN
                LDA     NXTLIN+1
                STA     CURLIN+1
                JSR     PTRGET
                DECW    TXTPTR
                JSR     CHRGTR
                BEQ     TRMNXT         ; its end (A the terminator)
                JSR     SYNCHR
                .byte   ','
                DECW    TXTPTR
                PLA
                STA     CURLIN
                PLA
                STA     CURLIN+1
                BRA     DECNXT

TRMNXT:         PLX                    ; CURLIN back, A kept
                STX     CURLIN
                PLX
                STX     CURLIN+1
                JMP     FORTRM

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

; FINOVC (GWMAIN.ASM 3535, $FLGOC): whether an overflow was printed to
; OVCSTR, and the overflow mode back to normal ($CLROV). Keeps A and the
; flags.
FINOVC:         PHP
                PHA
                LDA     FLGOV
                STA     OVCSTR
                STZ     FLGOV
                PLA
                PLP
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

; $CLROV (GWMAIN.ASM 3544): the overflow mode back to normal. A and the flags
; kept.
CLROV:          STZ     FLGOV
                RTS

.rodata

TRYAGN:         .byte   "?Redo from start", 13, 10, 0

GOSTEX:         .byte   "GO ", 0       ; CHKRES's words
TOTEX:          .byte   "TO", 0
SUBTEX:         .byte   "UB", 0
LINM:           .byte   "Undefined line number ", 0 ; GWMAIN.ASM 3286 (7g's G6, F9: the manual's p. 293 words)

RANMES:         .byte   "Random Number Seed (-32768 to 32767)", 0 ; GWMAIN.ASM 3412; OO-1: the IBM manual's case (pp. 286-287)

.data

OVCSTR:         .res    1              ; an overflow was printed in $FIN

; GWDATA.ASM's, and what the 8086 keeps on its stack
OTHPTR:         .res    2              ; the other text pointer (XTHL's)
VLSTRT:         .res    2              ; INPUT's variable list
INPVAR:         .res    2              ; the variable a value goes to
INPTYP:         .res    1              ; its VALTYP-3
FLGINP:         .res    1              ; 0 INPUT, else READ
INPPAS:         .res    1              ; 0 pass 1, else pass 2
INPQM:          .res    1              ; "? " after the prompt (the 8086's TEMPA+1)
PARCNT:         .res    1              ; the brackets open (the 8086's CH)

CNTXT2:         .res    2              ; CONDX's CONTXT (OO-1)
SCNLN:          .res    2              ; SCNPLN: the line being scanned (the 8086's DX)

ONGCX:          .res    2              ; ON event GOSUB: CL, CH (the 8086 keeps CX on its stack)
ONGCNT:         .res    1              ; and the line numbers so far (its AX)
RSNN:           .res    2              ; RENUM: the first new number (the 8086's NN)
RSINC:          .res    2              ; its increment (INC)
RSPTR:          .res    2              ; the first line renumbered (old's)
AUFST:          .res    2              ; AUTO: its first line, till the rest is read

RUNPND:         .res    1              ; OO-1: bit 7, run once the line is in (MAIN, FINIH)
