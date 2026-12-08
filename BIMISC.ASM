; BIMISC.ASM @@HEADER@@ pieces: 816/synchb.s, p3/bimisc.s, p8/far3.s(own), p8/gwmain.s, res/bimisc.s, res/biptrg.s, res/oem.s(partly)

.include "OOBASIC.INC"

.export AUTO, CLEAR, CLEARC, CONT, ENDCON, ENDST, ERASE, FRETRP, GETSTK, GOTRP, GTMPRT, ISFLIO, ISLET2, NODSKS
.export OFFTRP, OMERR, ONGOTO, ONTRP, RANDOM, REASON, REQTRP, RESEQ, RESFIN, RESTORE, RSTTRP, RUNC, SCRATH
.export SCRTCH, SPOP, SPOPA, SPUSH, SPUSHA, STKERR, STOP, STOPRG, STPEND, STPTRP, SWAP, SYNCHB, SYNCHR, TOFF
.export TON
.import AUTOP, A_CHRGTR, A_SNERR, BRKMSG, BSTACK, B_GRPRST, B_KTSET, B_SNDINI, B_TIMOFP, CHRGTR, CLSALL
.import CRDONZ, DATPTR, DEFTBL, EDTMAI, ERROR, EVTRP, FCERR, FINLPT, FINPRT, FNDLIN, FRMQNT, GARBA2, GONE2
.import GOREADY, GOSPSH, INPRET, INTID2, LINGET, LINKER, LSTRDY, MEMSIZ, OLDLIN, OLDTXT, ONEFLG, ONGOTOP
.import ONTOK, OPTVAL, PRMLN2, PTRGET, RANDOMP, RESEQP, RNDCOP, RNDX, SAVSEG, SCRMOD, SNERR, SUBFLG, TEMPST
.import TIMON, TIMREQ, TMERR, TOPMEM, TOPS, TRPTBL, USERR, USRTAB

CLRMIN          = 2 * 110 + 20         ; (2*NUMLEV)+20: OEM.H's NUMLEV, 110
ERRCN           = 17                   ; Can't continue
NUMLEV          = 16                   ; words GETSTK keeps spare, as the 8086's NUMLEV
ERROM           = 7                    ; Out of memory

.code

;@@ p8/far3.s
; P3's statements' stubs, in the home block (the project's own; 7c's home
; block, hw/oodos.md, "The plan, phase 7"). Each statement of block P3 that
; STMDSP names (p8/home.s) is reached through a stub here, a far call to
; its banked routine and back to NEWSTT, as p8/gwmain.s's PRINT stub is.
; FARCALL keeps A and the flags both ways, so the banked routine starts with
; CHRGTR's character and flags, as the statement would.
;
;   ONGOTO    ON ... GOTO, ON ... GOSUB, ON ERROR GOTO (p3/gwmain.s ONGOTOP).
;             The chosen GOTO or GOSUB is started here, from the home block:
;             ONGOTOP leaves its token in ONTOK (res/home.s) and returns,
;             and the stub goes into GONE2 with it, as the 8086's tail call
;             does. (GONE2 reads STMDSP, which is in this block.)
;   ERRORS    ERROR n (p3/gwmain.s ERRORS)
;   RESUME    RESUME, RESUME NEXT, RESUME n (p3/gwmain.s RESUME)
;   SWAP      SWAP a, b (p3/bimisc.s SWAP)
;   ERASE     ERASE a[, b ...] (p3/bimisc.s ERASE)
;   CLEAR     CLEAR [x][, n][, m] (p3/bimisc.s CLEARP). The banked part
;             checks and sets the memory map and returns; the stub then
;             jumps to CLEARC, as the 8086's CLEAR ends (GCLERC). CLEARC's
;             STKINI resets the 6502's stack, which a jump from the block
;             would leave its far call frame below; from here only NEWSTT's
;             return is on it, which STKINI keeps.
;   OPTION    OPTION BASE n (p3/gwmain.s OPTION)
;   RANDOM    RANDOMIZE [n] (p3/gwmain.s RANDOMP): C set back is a ^C at
;             the seed's prompt, STPEND's, as INPUT's (p8/gwmain.s INPRET)
;   WRITE     WRITE (p3/fiveo.s WRITE)
;   DEF       DEF FN, DEF USR, DEF SEG (p3/gweval.s DEF)
;   POKE      POKE address, byte (p3/poke.s POKE; 7c's tail)
;   AUTO      AUTO [n][, [i]] (p3/gwmain.s AUTOP), then MAIN
;   RESEQ     RENUM [n][, [m][, i]] (p3/gwmain.s RESEQP), then READY
;
; AUTO and RENUM end in the main loop, as LIST does. The 8086's AUTO pops
; NEWSTT's return and jumps to MAIN, RENUM's SCCALL returns to STPRDY: here
; the banked routine returns, and the stub drops NEWSTT's return and goes
; on, so no far call frame is left behind.
;@@

ONGOTO:         JSR     ONGOTOP
                LDA     ONTOK          ; GOTO or GOSUB chosen?
                BNE     :+
                RTS
:               STZ     ONTOK
                JMP     GONE2          ; the tail call, its token in A

CLEAR:          JSR     CLEARP
                JMP     CLEARC         ; GCLERC (BIMISC.ASM 811)

RANDOM:         JSR     RANDOMP
                JMP     INPRET         ; C set: STPEND

AUTO:           JSR     AUTOP
                JMP     EDTMAI         ; POP CX, JMP MAIN

RESEQ:          JSR     RESEQP
                JMP     LSTRDY         ; STPRDY

; 7c's devices: COM(n) ON/OFF/STOP and LCOPY, STMDSX's (P3's: p3/gwsts.s).

;@@ res/bimisc.s
; BIMISC.ASM's SYNCHR, GETSTK and ISLET2, translated (segment BIMISC), and
; the BASIC stack (segment RUNTIME), which has no 8086 counterpart: it is
; what the 8086's PUSH and POP of BASIC's own data become (gwbasic.inc).
;
; And the program's life (step I1), from BIMISC.ASM:
;
;   SCRATH SCRTCH NODSKS   NEW: no program, then RUNC
;   RUNC CLEARC            the variables, arrays, strings and DATA reset
;   STKINI STKERR          both stacks reset, the string temporaries freed
;   RESTORE RESFIN         the DATA pointer
;   STOP ENDST CONSTP      STOP, END, and ^C's break (STPEND, ENDCON):
;   STPEND ENDCON          "Break in 20" or nothing, then READY
;   OMERR                  Out of memory, the links fixed first
;
; CONT, TRON and TROFF are the home block's (p8/gwmain.s), and ITSA86.ASM's
; INITSA, the end of start-up, the loader's (res/loader.s): 7e3's S1, room
; for BASIC.
;@@

; GETSTK: make sure the BASIC stack has room for A more words and NUMLEV
; spare, and the 6502's stack a little, or Out of memory.
GETSTK:         ASL     A
                ADC     #2*NUMLEV
                STA     SPN
                SEC
                LDA     SSP
                SBC     SPN
                TAY
                LDA     SSP+1
                SBC     #0
                BCC     @om
                CMP     STKLOW+1
                BCC     @om
                BNE     @hw
                CPY     STKLOW
                BCC     @om
@hw:            TSX
                CPX     #$40
                BCC     @om
                RTS
@om:            JMP     OMERR

; OMERR (BIMISC.ASM 128): Out of memory. The links are fixed first (a line
; being replaced may have been taken out already), and SAVSTK made the top
; of both stacks, so the error drops every FOR and GOSUB.
OMERR:          JSR     LINKER
                LDA     TOPS
                STA     SAVSTK
                SEC
                LDA     TOPMEM
                SBC     #2             ; the FNDFOR stopper kept
                STA     SAVSTK+1
                LDA     TOPMEM+1
                SBC     #0
                STA     SAVSTK+2
OMERRR:         LDA     #ERROM
                JMP     ERROR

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

; REASON (BIMISC.ASM 143): BX must not pass FRETOP. If it does, the strings
; are collected (BX, CX and DX kept: $00-$07, RDL to RCH, as the 8086 pushes
; CX, DX and BX; GARBA2 writes DX, and MKVAR and NOTFDD use it after) and it
; is asked again; then Out of memory. While a CHAIN is under way (CHNFLG,
; 7c) there is no collection: the variables it keeps are just above FRETOP.
REASON:         LDA     FRETOP
                CMP     RBL
                LDA     FRETOP+1
                SBC     RBH
                BCS     @ok
                LDA     CHNFLG
                BNE     @om
                LDX     #7
@s:             LDA     RDL,X
                PHA
                DEX
                BPL     @s
                JSR     GARBA2
                LDX     #0
@r:             PLA
                STA     RDL,X
                INX
                CPX     #8
                BNE     @r
                LDA     FRETOP
                CMP     RBL
                LDA     FRETOP+1
                SBC     RBH
                BCS     @ok
@om:            JMP     OMERR
@ok:            RTS

; --- SCRATH, SCRTCH, RUNC, CLEARC, STKINI (BIMISC.ASM 168) -------------------

; NEW (SCRATH: nothing may follow it): no program, no trace, no line
; pointers, no AUTO, no protected program (PROFLG); then RUNC. NODSKS is
; start-up's way in (so AUTFLG starts clear).
SCRATH:         BEQ     SCRTCH
                RTS

NODSKS:
SCRTCH:         LDA     TXTTAB
                STA     PTR
                LDA     TXTTAB+1
                STA     PTR+1
                LDA     #0             ; TROFF (the source's CALL TOFF: TOFF is the
                STA     TRCFLG         ; home block's, 7e3's S1)
                STZ     PROFLG         ; no longer a protected program
                STZ     AUTFLG
                STZ     PTRFLG
                STA     (PTR)          ; the program: its end link alone
                LDY     #1
                STA     (PTR),Y
                CLC
                LDA     PTR
                ADC     #2
                STA     VARTAB
                LDA     PTR+1
                ADC     #0
                STA     VARTAB+1
; RUNC: CLEARC with TXTPTR at TXTTAB-1, where NEWSTT starts the program.
RUNC:           LDA     TXTTAB
                STA     TXTPTR
                LDA     TXTTAB+1
                STA     TXTPTR+1
                DECW    TXTPTR
; CLEARC: the variables and arrays gone, every letter single, no OPTION
; BASE, RND's seed back, no ON ERROR, nothing to CONT, the strings gone, DATA
; from the start; then STKINI. TXTPTR is kept. Every event trap off, with
; no line (P3's INITRP); the source calls INITRP twice, round GRPRST (the
; graphics' reset), and the second finds nothing more to do: once here, and
; GRPRST after it (P5's, 7e1: in screen mode only, so console mode's far
; calls are as they were). Every file is closed (CLSALL), but those NLONLY keeps
; (file 0 while a load is under way, or all for LOAD ,R and CHAIN); NLONLY
; then 0 unless a load is under way (CLRDS1). A CHAIN MERGE (MRGFLG) leaves
; the DEF types, OPTION BASE and every file as they are (LEVDTB); a CHAIN
; (CHNFLG) leaves FRETOP, below the variables it keeps (GODFRE). (The
; screen and the sound it resets too are 7d's to 7f's.)
CLEARC:         LDA     TXTPTR
                STA     TEMP
                LDA     TXTPTR+1
                STA     TEMP+1
                JSR     INITRP         ; init the trap table
                BIT     SCRMOD         ; reset the graphics (7e1)
                BPL     :+
                JSL     B_GRPRST
:               LDA     MRGFLG         ; a CHAIN MERGE: the types left alone
                BNE     LEVDTB
                STZ     OPTFLG         ; no OPTION BASE seen
                STZ     OPTVAL         ; OPTION BASE 0
                LDX     #25
                LDA     #VT_SNG
LOPDFT:         STA     DEFTBL,X
                DEX
                BPL     LOPDFT
LEVDTB:         LDX     #3             ; RNDX = RNDCOP
@r:             LDA     RNDCOP,X
                STA     RNDX,X
                DEX
                BPL     @r
                STZ     ONEFLG
                STZ     ONELIN
                STZ     ONELIN+1
                STZ     OLDTXT
                STZ     OLDTXT+1
                STZ     ERRLIN
                STZ     ERRLIN+1
                LDA     CHNFLG         ; a CHAIN: FRETOP is good
                BNE     GODFRE
                LDA     MEMSIZ         ; the string space empty
                STA     FRETOP
                LDA     MEMSIZ+1
                STA     FRETOP+1
GODFRE:         LDA     #0             ; Z: RESTORE from the start
                JSR     RESTORE
                LDA     VARTAB
                STA     ARYTAB
                STA     STREND
                LDA     VARTAB+1
                STA     ARYTAB+1
                STA     STREND+1
                LDA     MRGFLG         ; a CHAIN MERGE: no file closed
                BNE     :+
                JSR     CLSALL
:               LDA     NLONLY         ; a load under way: the others left
                LSR     A              ; open (LOAD ,R) or file 0 (CLRDS1)
                BCS     STKINI
                STZ     NLONLY         ; else every file may be closed
; STKINI: both stacks empty, with a zero word (the FNDFOR stopper) on the
; BASIC stack, SAVSTK at it; the string temporaries free, the overflow
; message back to normal, output to the console, no user function being
; evaluated (DEF FN's parameter state: PRMLEN, NOFUNS, PRMLN2, FUNACT and
; PRMSTK zero; PRMFLG too, which the 8086 needn't: NOARYS's), subscripts
; allowed. Returns to its caller (popped first, pushed back), TXTPTR from
; TEMP.
STKINI:         PLA                    ; the return address, in CX
                STA     RCL
                PLA
                STA     RCH
                LDX     TOPS
                STX     SAVSTK
                TXSS
                SEC
                LDA     TOPMEM
                SBC     #2
                STA     SAVSTK+1
                LDA     TOPMEM+1
                SBC     #0
                STA     SAVSTK+2
                LDA     TOPMEM
                STA     SSP
                LDA     TOPMEM+1
                STA     SSP+1
; STKERR: from here with S and SSP set (ERESET's way in).
STKERR:         LDA     #<TEMPST
                STA     TEMPPT
                LDA     #>TEMPST
                STA     TEMPPT+1
                STZ     FLGOVC         ; CLROVC
                JSR     FINPRT
                LDX     #7             ; PRMLN2, FUNACT, PRMSTK, PRMLEN: together
@p:             STZ     PRMLN2,X
                DEX
                BPL     @p
                STZ     NOFUNS
                STZ     PRMFLG
                STZ     SUBFLG
                LDA     #0             ; the stopper
                JSR     SPUSHA
                JSR     SPUSHA
                LDA     RCH
                PHA
                LDA     RCL
                PHA
GTMPRT:         LDA     TEMP
                STA     TXTPTR
                LDA     TEMP+1
                STA     TXTPTR+1
                RTS

; SYNCHR: JSR SYNCHR / .byte c. The character at TXTPTR must be c (else
; Syntax error); then CHRGTR past it. Returns past the inline byte. Reading
; the return address with PLA is a stack instruction, which OODOS's rule 3
; allows.
SYNCHR:         PLA
                STA     SYNPTR
                PLA
                STA     SYNPTR+1
                INCW    SYNPTR         ; the inline byte
                PHK
                PLA
                STA     SYNPTRB
                LDA     (TXTPTR)
                CMP     CPTR(SYNPTR)
                BNE     SYNERR
                LDA     SYNPTR+1
                PHA
                LDA     SYNPTR
                PHA
                JMP     CHRGTR

SYNERR:         JMP     SNERR

;@@ p3/bimisc.s
; BIMISC.ASM's SWAP, ERASE and CLEAR, in block P3 (hw/oodos.md, "The plan,
; phase 7"), each reached by its resident stub (res/far3.s):
;
;   SWAP     SWAP a, b: two variables (or elements) of one type exchanged
;   ERASE    ERASE a[, b ...]: arrays removed, the ones above moved down
;   CLEARP    CLEAR [x][, n][, m]: the memory map's checks and settings; the
;             stub then jumps to CLEARC (the 8086's GCLERC)
;
; and step e's, the event traps' routines (BIMISC.ASM 338-545), on a trap's
; flag in TRPTBL (p3/gwsts.s):
;
;   ONTRP OFFTRP STPTRP    a trap on, off or stopped (EVSET's)
;   RSTTRP REQTRP          the stop taken off (RETURN's); a request
;   SETTRP FRETRP          ONGSBF counted up; a request freed
;   INITRP                 every trap off with no line (CLEARC's, an entry)
;   GOTRP                  NEWSTT's poll: the first trap on and requested,
;                          for the resident GOSUB2 (an entry)
;   TRPCNT                 OO-1: TRPON counted from the table
;
; Where the 8086 keeps a pointer or a value on its stack across PTRGET or a
; formula (which may itself reach P3: STRING$, VARPTR$), it goes on the BASIC
; stack here; the pointers are PTR and PTR2, the counts and addresses the
; pseudo-registers, as the 8086's registers.
;
; The far call rule (translate-7b-common.md): each returns by RTS, or ends in
; an error. CLEAR's JMP GCLERC is the stub's, not the block's: CLEARC's
; STKINI resets the 6502's stack. GOTRP's JMP GOSUB2 is the poll's too: GOTRP
; returns C set, and the resident poll jumps (a jump from here into the
; statement loop would leave the far call's frame on the 6502's stack). OO-1
; (7g): GOSUB2's work, the entry and the text pointer, is done here before
; GOTRP returns, the resident poll jumping to GONE4 (the resident room for
; ON COM's gate).
;@@

; --- The traps: ON, OFF, STOP, INIT, REQUEST, FREE, RESET (BIMISC.ASM 338) ---------------

; Each takes a trap's flag at (RBL), the 8086's [BX] (TRPTBL, p3/gwsts.s; BX,
; the 8086's text pointer, is TXTPTR here, which none of them touches). Its
; bits are T_ON, T_STOP and T_REQ (gwbasic.inc). ONGSBF counts the traps
; that are on and requested and not stopped (T_ON+T_REQ exactly), for
; NEWSTT's poll; FRETP2 never takes it below 0. The 8086's CLI and STI have
; no counterpart: the OO-1's sources are polled at NEWSTT, never raised in an
; interrupt (OO-1:), so nothing can come between a flag's load and its store;
; but for 7f's tick hook (res/oem.s TIMHK), which in an interrupt sets TIMREQ
; and adds one to ONGSBF, each by a single instruction, once until GOTRP takes
; it (review round 1, C1).
;
; OO-1: TRPON, NEWSTT's gate (gwbasic.inc), is kept here, right after each
; change to a trap's T_ON: ONTRP sets it, OFFTRP counts the table again
; (TRPCNT), INITRP clears it. No other routine changes T_ON. 7f: with it,
; POLUPD tells P6 whether any key's trap is on (KTSET, one far call, only
; when that changes: P6's KEYEV matches a key against the traps only then).

; ONTRP (BIMISC.ASM 352): the trap on, its request kept. A request kept while
; it was off or stopped now counts (SETTP2). The STAs keep CMP's Z.
ONTRP:          LDA     (RBL)
                AND     #T_REQ         ; leave the request bit
                ORA     #T_ON          ; add the on bit
                CMP     (RBL)
                STA     (RBL)
                STA     TRPON          ; OO-1: a trap is on (A has T_ON)
                JSR     POLUPD         ; (7f; the flags and A kept)
                BEQ     ONTRP0         ; no change in status
                AND     #T_REQ
                BNE     SETTP2         ; a delayed trap request
ONTRP0:         RTS

; RSTTRP (BIMISC.ASM 394): the stop taken off; if that leaves the trap on
; and requested, it counts again (SETCHK). The STA keeps CMP's Z.
RSTTRP:         LDA     (RBL)
                AND     #T_ON+T_REQ
                CMP     (RBL)
                STA     (RBL)
                BNE     SETCHK         ; a new status: check for SETTRP
                RTS

; REQTRP (BIMISC.ASM 406): the trap requested, if it is on; a new request on
; a trap not stopped counts (SETCHK).
REQTRP:         LDA     (RBL)
                AND     #T_ON
                BEQ     REQTPX         ; the trap isn't on
                LDA     (RBL)
                ORA     #T_REQ
                CMP     (RBL)
                BEQ     REQTPX         ; no change
                STA     (RBL)
SETCHK:         EOR     #T_ON+T_REQ
                BEQ     SETTP2         ; on and requested: set the global flag
REQTPX:         RTS

; SETTRP (BIMISC.ASM 423): one more trap waiting, in ONGSBF.
SETTRP:
SETTP2:         INC     ONGSBF
                RTS

; OFFTRP (BIMISC.ASM 367): the trap off, its request dropped, and one fewer
; counted if it was on and requested (FRECHK, with A the old flag).
OFFTRP:         LDA     (RBL)
                PHA
                LDA     #0
                STA     (RBL)
                JSR     TRPCNT         ; OO-1: TRPON counted again
                PLA
                BRA     FRECHK

; STPTRP (BIMISC.ASM 375): the trap stopped; one fewer counted if it was on
; and requested (FRECHK, A the old flag: the 8086 keeps AL and its flags
; round the OR by LAHF and SAHF).
STPTRP:         LDA     (RBL)
                PHA
                ORA     #T_STOP
                STA     (RBL)
                PLA
FRECHK:         EOR     #T_ON+T_REQ    ; stop or off an active request?
                BEQ     FRETP2         ; yes: free the active request's count
                RTS

; FRETRP (BIMISC.ASM 433): the request freed; one fewer counted if there was
; one (FRETP2: if ONGSBF is 0 already, it stays 0). The STA keeps CMP's Z.
FRETRP:         LDA     (RBL)
                AND     #T_ON+T_STOP
                CMP     (RBL)
                STA     (RBL)
                BNE     FRETP2         ; decrement the global flag too
FRETP1:         RTS

FRETP2:         LDA     ONGSBF         ; SUB AL,1 / JB: not below 0
                BEQ     FRETP1
                DEC     ONGSBF
                RTS

; INITRP (BIMISC.ASM 454): every trap off, with no GOSUB line; none waiting.
; OO-1 (7f): then CLEARC's SNDINI (P7's: PLAY's state, the driver quit), by
; one far call, as CLEARC reaches INITRP by one, only if the run used sound
; (SNDUSE, gwbasic.inc: the owner's answer 20).
INITRP:         LDA     TIMON          ; OO-1 (7f): ON TIMER's tick hook off first,
                BEQ     :+             ; so it can't count ONGSBF up after it is 0
                JSL     B_TIMOFP         ; (review round 1, C1)
:               LDX     #NUMTRP - 1    ; OO-1 (7f): a third of the table a pass
                LDA     #0
INITP0:         STA     TRPTBL,X       ; the flag, and the line's pointer too
                STA     TRPTBL + NUMTRP,X
                STA     TRPTBL + 2 * NUMTRP,X
                DEX
                BPL     INITP0
                STA     ONGSBF
                STA     TRPON          ; OO-1: no trap on
                LDA     KTARM          ; (7f: POLUPD's, every trap off: P6 told if
                                       ;   a key's trap was on)
                BEQ     :+
                STZ     KTARM
                LDA     #0
                CLC
                JSL     B_KTSET
:               LDA     SNDUSE         ; OO-1 (7f): CLEARC's sound reset, if
                BEQ     :+             ; this run used sound (the owner's
                JSL     B_SNDINI         ; answer 20)
:               RTS

; GOTRP (BIMISC.ASM 475): from NEWSTT's poll, with ONGSBF nonzero. Not in ON
; ERROR's handler (ONEFLG), nor in a direct statement (CURLIN 65535): C
; clear. Else the first trap in TRPTBL that is on and requested and not
; stopped, and has a GOSUB line (one at line 0 is passed over), is freed and
; stopped, the BASIC stack's room checked (GETSTK, as GOSUB's), and GOSUB2's
; entry made (OO-1, 7g: below, from here), C set back: the resident poll
; then jumps to GONE4 (the far call rule: the 8086 drops its return and
; jumps to GOSUB2 from here). None: C clear.
GOTRP:          LDA     TIMREQ         ; OO-1 (7f): the tick hook's ON TIMER: its
                BEQ     :+             ; ONGSBF given back, and TIMER's request
                STZ     TIMREQ         ; as a source's (EVTRP: it counts ONGSBF
                LDA     ONGSBF         ; if the trap is on and not stopped)
                BEQ     @t
                DEC     ONGSBF
@t:             LDA     #TIMOFF
                JSR     EVTRP
                LDA     ONGSBF
                BNE     :+
                CLC                    ; nothing waiting now
                RTS
:               LDA     ONEFLG
                BEQ     :+
                CLC
                RTS                    ; can't trap from the error trap
:               LDA     CURLIN
                AND     CURLIN+1
                INC     A
                BEQ     GOTRPX         ; can't trap from a direct statement
                LDA     #<TRPTBL       ; BX: the trap table, CH: the traps
                STA     RBL
                LDA     #>TRPTBL
                STA     RBH
                LDA     #NUMTRP
                STA     RCH
GOTRPL:         LDA     (RBL)
                CMP     #T_ON+T_REQ
                BEQ     GOTRP2         ; enabled and requested
GOTRP1:         CLC                    ; the next entry
                LDA     RBL
                ADC     #3
                STA     RBL
                BCC     :+
                INC     RBH
:               DEC     RCH
                BNE     GOTRPL
GOTRPX:         CLC
                RTS

; GOTRP2 (BIMISC.ASM 509): a request found.
GOTRP2:         LDY     #1             ; DX: the trap's GOSUB line
                LDA     (RBL),Y
                STA     RDL
                INY
                LDA     (RBL),Y
                STA     RDH
                ORA     RDL
                BEQ     GOTRP1         ; no GOSUB line: try the next trap
                JSR     FRETRP         ; free the trap request
                JSR     STPTRP         ; put stop on the trap
                LDA     #3
                JSR     GETSTK         ; make sure there is room on the stack
                LDA     RBL            ; CX: the trap's flag address
                STA     RCL
                LDA     RBH
                STA     RCH
; GOSUB2 (GWMAIN.ASM 2073; OO-1, 7g: P3's, the resident poll's room for ON
; COM's gate): the entry for an event's GOSUB, DX the line's pointer (its
; link), CX the trap's flag address (P3's, which RETURN hands back to P3:
; RTNTRP), and TXTPTR the text where NEWSTT was; TXTPTR then the line,
; SAVTXT just before it. C set: the resident poll's JMP GONE4 runs it.
GOSUB2:         JSR     GOSPSH         ; the entry: text, CURLIN, CX, GOSUB
                LDA     RDL            ; HL: the subroutine's text
                STA     TXTPTR
                SEC                    ; SAVTXT one before it (NEWSTT's INX)
                SBC     #1
                STA     SAVTXT
                LDA     RDH
                STA     TXTPTR+1
                SBC     #0
                STA     SAVTXT+1
                SEC
                RTS

; TRPCNT (OO-1: the project's own): TRPON nonzero if any trap in the table is
; on, else 0. X is used.
TRPCNT:         LDA     #0
                LDX     #3 * NUMTRP - 3
@t:             ORA     TRPTBL,X       ; the flags
                DEX
                DEX
                DEX
                BPL     @t
                AND     #T_ON
                STA     TRPON
; POLUPD (OO-1, 7f): P6 told by KTSET if whether a key's trap is on has
; changed (KTARM, its last). A, X, the flags kept.
POLUPD:         PHP
                PHA
                PHX
                LDA     #0             ; any key's trap on?
                LDX     #3 * (NMKEYT - 1)
:               ORA     TRPTBL + 3 * KEYOFF,X
                DEX
                DEX
                DEX
                BPL     :-
                AND     #T_ON
                CMP     KTARM
                BEQ     :+
                STA     KTARM
                CLC                    ; (C clear: the flag)
                JSL     B_KTSET
:               PLX
                PLA
                PLP
                RTS

; --- RESTORE (BIMISC.ASM 552) ----------------------------------------------------

; RESTORE (Z: the end of the statement): DATA from the start; RESTORE line:
; from that line, or Undefined line number. DATPTR is left at the byte
; before, as READ wants it; RESFIN is READ's way out.
RESTORE:        BNE     @line
                LDA     TXTTAB
                LDX     TXTTAB+1
                BRA     BGNRST
@line:          JSR     LINGET
                LDA     TXTPTR+1
                PHA
                LDA     TXTPTR
                PHA
                JSR     FNDLIN
                PLA
                STA     TXTPTR
                PLA
                STA     TXTPTR+1
                BCS     :+
                JMP     USERR
:               LDA     RCL
                LDX     RCH
BGNRST:         SEC                    ; less one
                SBC     #1
                BCS     RESFIN
                DEX
RESFIN:         STA     DATPTR
                STX     DATPTR+1
                RTS

; --- STOP, END (BIMISC.ASM 566) ------------------------------------------------

; STOP and END must end their statement (else back to NEWSTT, which gives
; Syntax error). Both keep the text for CONT and free the string
; temporaries, and pop NEWSTT's return; then ENDCON. STOP says "Break"
; (STOPRG, with A = 0 when ^C came in direct mode: no message). END leaves
; ON ERROR's routine (ONEFLG) and closes every file (ENDS1's CLSALL, which
; the 8086 makes with Z set: END's only way here). STPEND: INPUT's ^C, which
; says "Break" too. The message flag is C here (the 8086 keeps it in Z
; through a PUSHF).
STOP:           BEQ     STOPRG
                RTS

STOPRG:         INC     A
                BRA     CONSTP

ENDST:          BEQ     :+
                RTS
:               STZ     ONEFLG
ENDS1:          JSR     CLSALL
                LDA     #0
CONSTP:         PHP
                LDA     TXTPTR         ; for CONT
                STA     SAVTXT
                LDA     TXTPTR+1
                STA     SAVTXT+1
                LDA     #<TEMPST
                STA     TEMPPT
                LDA     #>TEMPST
                STA     TEMPPT+1
                PLP
                CLC                    ; Z: no message
                BEQ     CONPOP
STPEND:         SEC
CONPOP:         PLX                    ; NEWSTT's return address (C kept)
                PLX
                BRA     ENDCN2

; ENDCON: the end, from PRGEND: no message. CONT's line and text, unless
; direct; LPT1 to its margin, the console to a new line; then "Break in
; 20" (P2's BRKMSG) if C, and READY.
ENDCON:         CLC
ENDCN2:         PHP
                LDA     CURLIN
                AND     CURLIN+1
                CMP     #$FF
                BEQ     DIRIS
                LDA     CURLIN
                STA     OLDLIN
                LDA     CURLIN+1
                STA     OLDLIN+1
                LDA     SAVTXT
                STA     OLDTXT
                LDA     SAVTXT+1
                STA     OLDTXT+1
DIRIS:          JSR     FINLPT
                JSR     CRDONZ
                PLP
                BCC     :+
                JSR     BRKMSG
:               JMP     GOREADY        ; READY, in the home block (res/home.s)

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

; --- CONT, TRON, TROFF (BIMISC.ASM 639) ----------------------------------------------

; CONT: on from OLDTXT (0: Can't continue), at OLDLIN. OO-1 (7e3's S1): the
; home block's, as HOMTAB alone dispatches them; the resident SCRTCH clears
; TRCFLG itself.
CONT:           LDA     OLDTXT
                ORA     OLDTXT+1
                BNE     :+
                LDA     #ERRCN         ; RESERR
                JMP     ERROR
:               LDA     OLDTXT
                STA     TXTPTR
                LDA     OLDTXT+1
                STA     TXTPTR+1
                LDA     OLDLIN
                STA     CURLIN
                LDA     OLDLIN+1
                STA     CURLIN+1
                RTS

TON:            LDA     #$FF
                BRA     TONOFF

TOFF:           LDA     #0
TONOFF:         STA     TRCFLG
                RTS

; --- SWAP (BIMISC.ASM 675) ---------------------------------------------------------------

; SWAP: the first variable's value to SWPTMP, ARYTAB and its type kept; the
; second must have the same type (Type mismatch), and making it mustn't have
; moved the arrays (a new simple variable: the first's address would be
; stale; Illegal function call). Then the second into the first, SWPTMP
; into the second. The 8086's VMOVE copies VALTYP bytes.
SWAP:          JSR     PTRGET         ; PTR: value 1
                LDX     #PTR
                LDA     #2
                JSR     SPUSH          ; its address
                LDY     #0             ; SWPTMP = value 1
@t:             LDA     (PTR),Y
                STA     SWPTMP,Y
                INY
                CPY     VALTYP
                BNE     @t
                LDX     #ARYTAB        ; ARYTAB, to see a change
                LDA     #2
                JSR     SPUSH
                LDA     VALTYP         ; GETYPR: value 1's type
                JSR     SPUSHA
                JSR     SYNCHR
                .byte   ','
                JSR     PTRGET         ; PTR: value 2
                JSR     SPOPA
                STA     RCH            ; CH: value 1's type
                LDA     VALTYP
                CMP     RCH
                BEQ     :+
                JMP     TMERR
:               LDX     #RDL           ; DX: the old ARYTAB
                LDA     #2
                JSR     SPOP
                LDA     ARYTAB
                CMP     RDL
                BNE     GFCERR
                LDA     ARYTAB+1
                CMP     RDH
                BNE     GFCERR
                LDX     #PTR2          ; PTR2: value 1's address
                LDA     #2
                JSR     SPOP
                LDY     #0             ; value 2 into value 1's place
@a:             LDA     (PTR),Y
                STA     (PTR2),Y
                INY
                CPY     VALTYP
                BNE     @a
                LDY     #0             ; SWPTMP (value 1) into value 2's
@b:             LDA     SWPTMP,Y
                STA     (PTR),Y
                INY
                CPY     VALTYP
                BNE     @b
                RTS

GFCERR:         JMP     FCERR          ; BIMISC.ASM 721

; --- ERASE (BIMISC.ASM 725) --------------------------------------------------------------

; ERASE: PTRGET with SUBFLG 1 (ERSFIN) finds the array: Z set, BX at its
; number of dimensions, the size before it (the 8086's DX from CNOMAT); Z
; clear, not there: Illegal function call. CX goes back from the size over
; the name's extra characters (bit 7 set) and its count (clear) to the entry's
; start; then everything from the entry's end to STREND moves down to it, the
; 8086's way: the compare before each byte, the byte at STREND moved too, so
; STREND is where the last went. Then a comma and the next name.
ERASE:         LDA     #1             ; ERASE calling PTRGET
                STA     SUBFLG
                JSR     PTRGET
                BNE     GFCERR         ; not there
                STZ     SUBFLG         ; (the 8086 stores AL, 0)
                SEC                    ; CX = BX - 3
                LDA     RBL
                SBC     #3
                STA     RCL
                LDA     RBH
                SBC     #0
                STA     RCH
; LPBKNM (BIMISC.ASM 739): back to the count, the one without bit 7.
LPBKNM:         LDA     (RCL)
                PHA
                DECW    RCL
                PLA
                BMI     LPBKNM
                DECW    RCL            ; past the name's two characters: the
                DECW    RCL            ; entry's start
                LDY     #1             ; DX: the size, before the dimensions
                SEC
                LDA     RBL
                SBC     #2
                STA     PTR
                LDA     RBH
                SBC     #0
                STA     PTR+1
                CLC                    ; DX = BX + the size: the entry's end
                LDA     (PTR)
                ADC     RBL
                STA     RDL
                LDA     (PTR),Y
                ADC     RBH
                STA     RDH
                LDA     STREND         ; BX: the last byte to move
                STA     RBL
                LDA     STREND+1
                STA     RBH
; ERSLOP (BIMISC.ASM 750): the 8086's LAHF and SAHF keep the compare's Z
; across the move and the increments; PHP and PLP here.
ERSLOP:         LDA     RBL
                CMP     RDL
                BNE     :+
                LDA     RBH
                CMP     RDH
:               PHP
                LDA     (RDL)
                STA     (RCL)
                INCW    RDL
                INCW    RCL
                PLP
                BNE     ERSLOP
                DECW    RCL            ; the new STREND
                LDA     RCL
                STA     STREND
                LDA     RCH
                STA     STREND+1
                LDA     (TXTPTR)       ; more?
                CMP     #','
                BEQ     :+
                RTS
:               JSR     CHRGTR
                JMP     ERASE

; ISLET2: C clear if A is a letter.
ISLET2:         CMP     #'A'
                BCC     @no
                CMP     #'Z'+1
                RTS
@no:            SEC
                RTS

; SPUSH: A bytes from zero page at X onto the BASIC stack, as one block.
; SPOP: the top block of A bytes back to zero page at X. A block pushed
; with SPUSH comes back whole with SPOP of the same length.
SPUSH:          STA     SPN
                SEC
                LDA     SSP
                SBC     SPN
                STA     SSP
                BCS     :+
                DEC     SSP+1
:               LDY     #0
@m:             LDA     0,X
                STA     (SSP),Y
                INX
                INY
                CPY     SPN
                BNE     @m
                RTS

SPOP:           STA     SPN
                LDY     #0
@m:             LDA     (SSP),Y
                STA     0,X
                INX
                INY
                CPY     SPN
                BNE     @m
                CLC
                LDA     SSP
                ADC     SPN
                STA     SSP
                BCC     :+
                INC     SSP+1
:               RTS

; SPUSHA, SPOPA: one byte, in A; SPOPA sets N and Z by it.
SPUSHA:         PHA
                LDA     SSP
                BNE     :+
                DEC     SSP+1
:               DEC     SSP
                PLA
                STA     (SSP)
                RTS

SPOPA:          LDA     (SSP)
                INCW    SSP
                ORA     #0
                RTS

; --- CLEAR (BIMISC.ASM 807) --------------------------------------------------------------

; CLEAR [x][, n][, m]. x is a relic, an integer, ignored. On a PC, n is the
; data segment's size, the top of BASIC's memory (TOPMEM), and m the stack's
; size, which is taken from the top: the string space ends m + 2 below n.
;
; OO-1: the BASIC stack is fixed RAM below the workspace (hw/oodos.md, "The
; plan, phase 7": the memory layout), so the two part:
;
;   n         the workspace's top: one past the byte that is VAL's zero, the
;             string space ending below it (MEMSIZ = n - 2), as start-up
;             leaves it at the TPA's top; the bytes above n are left alone,
;             as a PC's above TOPMEM. Its default is the current top
;             (MEMSIZ + 2), its most the TPA's top that start-up used (the
;             base page's BDOS address, the 8086's MAXMEM): more is Illegal
;             function call.
;   m         the BASIC stack's size, within its fixed 512 bytes: STKLOW is
;             TOPMEM - m, or BSTACK (all of it) for m over 512; its default
;             is the current size, TOPMEM - STKLOW.
;
; The source's checks are kept, in its order: n or m 0 (GETMPM), Illegal
; function call; m 240 or less, Out of memory; m more than n (SUBDE's
; borrow), Out of memory; VARTAB + 20 not below the top, Out of memory, but
; the top is n here, not n - m (OO-1: the stack isn't taken from the
; workspace). A bad end is Syntax error. FILTAB, the file blocks' base, is
; 7c's (OO-1: the files' blocks are P4's).
;
; The files are closed first (CLSALL, res/far4.s), NLONLY cleared first as
; the 8086 does, so file 0 goes too. CLEARC (the stub's) resets the rest, the event traps' table
; too (INITRP, below).
;
; OO-1 (7g's G6, F2; the manual's p. 33): what DEF SEG and DEF USR set is lost
; too, when the statement is taken (GCLERC, every way to the stub's CLEARC):
; DEF SEG back to start-up's 0, BASIC's segment, and USR0-USR9 never DEFined
; ($FFFF). The source's CLEAR keeps both. CLEARC itself doesn't, so RUN keeps
; DEF SEG (the manual's p. 62) and DEF USR, and CHAIN, NEW and LOAD both.
GCLERC:         STZ     SAVSEG         ; DEF SEG: BASIC's
                STZ     SAVSEG+1
                LDX     #2 * 10 - 1    ; DEF USR0-9: none
                LDA     #$FF
:               STA     USRTAB,X
                DEX
                BPL     :-
                RTS                    ; BIMISC.ASM 805: to the stub's JMP CLEARC

CLEARP:         PHP                    ; Z: the statement's end
                STZ     NLONLY         ; every file closed, file 0 too
                JSR     CLSALL
                PLP
                BEQ     GCLERC         ; no formula: just clear
                CMP     #','           ; no x
                BEQ     CSKPCM
                JSR     INTID2         ; x: a dummy integer
                DECW    TXTPTR
                JSR     CHRGTR
                BEQ     GCLERC
; CSKPCM (BIMISC.ASM 825)
CSKPCM:         JSR     SYNCHR
                .byte   ','
                BEQ     GCLERC
                PHA                    ; DX: the current top, n's default
                CLC                    ; (OO-1: MEMSIZ + 2; the 8086's TOPMEM)
                LDA     MEMSIZ
                ADC     #2
                STA     RDL
                LDA     MEMSIZ+1
                ADC     #0
                STA     RDH
                PLA
                CMP     #','
                BEQ     CLEARS         ; no n
                JSR     GETMPM         ; n
                TPALO           ; MAXMEM >= n? (OO-1: the TPA's top)
                CMP     RDL
                TPAHI
                SBC     RDH
                BCS     CLEARS
                JMP     FCERR

; CLEARS (BIMISC.ASM 842): n kept; then m, or the stack's size as it is.
CLEARS:         DECW    TXTPTR
                JSR     CHRGTR
                PHP
                LDX     #RDL
                LDA     #2
                JSR     SPUSH          ; n
                PLP
                BEQ     CDFSTK
                JSR     SYNCHR
                .byte   ','
                BEQ     CDFSTK
                JSR     GETMPM         ; m
                DECW    TXTPTR
                JSR     CHRGTR
                BEQ     CLEART
                JMP     SNERR

; CDFSTK (BIMISC.ASM 896): m = the stack's size now, TOPMEM - STKLOW.
CDFSTK:         SEC
                LDA     TOPMEM
                SBC     STKLOW
                STA     RDL
                LDA     TOPMEM+1
                SBC     STKLOW+1
                STA     RDH
; CLEART (BIMISC.ASM 855): DX m, BX n.
CLEART:         LDX     #RBL
                LDA     #2
                JSR     SPOP           ; BX: n
                LDA     #<CLRMIN       ; m reasonable?
                CMP     RDL
                LDA     #>CLRMIN
                SBC     RDH
                BCS     GOMERR
                LDA     RBL            ; SUBDE: n - m, a borrow wanted more than
                CMP     RDL            ; there is
                LDA     RBH
                SBC     RDH
                BCC     GOMERR
                CLC                    ; room: VARTAB + 20 below the top
                LDA     VARTAB         ; (OO-1: n, not n - m)
                ADC     #20
                TAX
                LDA     VARTAB+1
                ADC     #0
                CPX     RBL
                SBC     RBH
                BCS     GOMERR
                SEC                    ; OO-1: STKLOW = TOPMEM - m, at most all
                LDA     TOPMEM         ; of BSTACK
                SBC     RDL
                TAX
                LDA     TOPMEM+1
                SBC     RDH
                BCC     @all
                CPX     #<BSTACK
                PHA
                SBC     #>BSTACK
                PLA
                BCS     @set
@all:           LDX     #<BSTACK
                LDA     #>BSTACK
@set:           STX     STKLOW
                STA     STKLOW+1
                DECW    RBL            ; VAL's zero, below n
                LDA     #0
                STA     (RBL)
                DECW    RBL            ; MEMSIZ: the string space's top
                LDA     RBL
                STA     MEMSIZ
                LDA     RBH
                STA     MEMSIZ+1
                JMP     GCLERC

GOMERR:         JMP     OMERR          ; BIMISC.ASM 892

; GETMPM (BIMISC.ASM 885): a formula, 0..65535, in DX; 0 is Illegal
; function call.
GETMPM:         JSR     FRMQNT
                LDA     RDL
                ORA     RDH
                BNE     :+
                JMP     FCERR
:               RTS

;@@ res/oem.s
; GW-BASIC's OEM layer for the console, 7a's (hw/oodos.md, "The plan, phase
; 7": 7a, the console through the BDOS). The release has no OEM code
; (hw/oodos.md, "GW-BASIC"), so most of this is the project's own. But
; OUTDO, LPOUT1, CRDO, CRDONZ, CRFIN, FINLPT, FINPRT, ISFLIO, SCNSEM, ITSCTC and
; CNTCCN are translated from GIO86.ASM, GIOLPT.ASM, BIMISC.ASM, SCNEDT.ASM and
; GIOKYB.ASM (ledger.txt), and are Microsoft's, under its MIT licence. It
; stands where GIO86.ASM's device dispatch, SCNEDT.ASM's screen editor and
; GIOKYB.ASM's keyboard are on the PC, and keeps their entries' contracts:
;
;   OUTDO     A to the current output (PTRFIL): the console by function 2,
;             or LPT1 by LST: (function 5); A, X, Y and the flags kept.
;             TTYPOS and LPTPOS are the columns: at the width (LINLEN, 80)
;             the console wraps itself (OODOS's CRT does, as the PC's screen
;             does). LPT1 is GIOLPT.ASM's LPTSOT: a printable character at
;             the width goes after a CR LF (CRIFEL); only printable
;             characters move its column, a CR to 0, a BS back (UPDPOS: a
;             TAB doesn't); a CR is followed by an LF, and an LF straight
;             after a CR is dropped (LPOUT1). $FF, which GW-BASIC sends
;             after a message to mark the line "not typed", counts a column
;             and isn't sent (the PC shows it as a blank). A disk file's
;             byte (7c) goes into RUNBUF for P4, its column in FILPOS; a
;             device's file's (FILDVC) goes to P4 at once (DEVSOT)
;   CRDO CRDONZ CRFIN  CR LF; CR LF unless at the margin; A = 0 (CRDONZ:
;                      the console's or LPT1's; no file's comes here yet)
;   FINLPT FINPRT      LPT1 to its margin; output back to the console, a
;                      file's run sent and a half-opened FDB freed first
;   ISFLIO             Z clear when output isn't the console
;   PINLIN INLIN       a line into BUF by function 10, BUF-1 returned in
;   QINLIN SINLIN      TXTPTR, as GW-BASIC's buffer: the characters, then a
;                      zero; a typed line's trailing spaces dropped. Keys
;                      queued by POLKEY, and a line ERREDT put in BUF
;                      (PRELOD), are given to function 10 as typed first.
;                      A ^C in the line is GW-BASIC's break: the line is
;                      dropped, as POLKEY's ^C (function 10 takes a ^C as a
;                      character, with bit 3 of the console mode, so it acts
;                      when the line is ended)
;   SCNSEM             INPUT's ";": no new line after its line
;   POLKEY CHKINT      the keys typed while BASIC runs: function 11 says one
;                      waits, function 6 reads it. ^C breaks (ITSCTC, as
;                      GIOKYB.ASM's); ^S waits for another key; the others
;                      go in the keyboard queue for INKEY$ and the next
;                      line. CHKINT, NEWSTT's, looks once in POLN
;                      statements, so a statement doesn't pay a BDOS call
;   CHSNS INKEY        INKEY$: a key from the queue, or the null string
;   SYSTEM SYSTME      the console mode put back, the keys typed ahead
;                      drained (X2), and the warm boot
;   FARMISS            a far call made before the loader patched it: can't
;                      happen once loaded, so it says so and ends
;@@

; ISFLIO (BIMISC.ASM 922): Z clear when PTRFIL is a file (or LPT1). A is
; used (the 8086 keeps BX, its text pointer, and uses AL's flags alone: a
; PLA here would set Z by A).
ISFLIO:         LDA     PTRFIL
                ORA     PTRFIL+1
                RTS

.segment "CODEB"

;@@ 816/synchb.s
; SYNCHR for bank B (stage GW1: hw/future/gwbasic2.md, section 1): res/bimisc.s's, assembled in bank B, since
; SYNCHR reads the byte after its caller's JSR, which a bank B stub to bank A's (tools/gw816.py) would hide.
; CHRGTR and SNERR are bank A's, by their stubs.
;@@

SYNCHB:         PLA
                STA     SYNPTR
                PLA
                STA     SYNPTR+1
                INCW    SYNPTR         ; the inline byte
                PHK
                PLA
                STA     SYNPTRB
                LDA     (TXTPTR)
                CMP     [SYNPTR]
                BNE     SYNERR2
                LDA     SYNPTR+1
                PHA
                LDA     SYNPTR
                PHA
                JMP     A_CHRGTR

SYNERR2:        JMP     A_SNERR

.data

SWPTMP:         .res    8              ; SWAP's first value (GWDATA.ASM's SWPTMP)
KTARM:          .res    1              ; 7f: T_ON if a key's trap was on at the last KTSET
