; GWDATA.ASM @@HEADER@@ pieces: p2/gwdata.s, res/bimisc.s, res/biptrg.s, res/bistrs.s, res/far4.s(own), res/gweval.s, res/gwmain.s, res/home.s(own), res/math1.s, res/mathfar.s, res/oem.s(partly), res/tables.s, res/todo.s(own)

.include "OOBASIC.INC"

.ifdef TEST
.export ERRHOOK
.endif
.export BRKTXT, BSTACK, BSTOP, BUF, BUFMIN, CODE8, COMARM, DATLIN, DATPTR, DBLDSP, DEFTBL, DOT, DSCTMP, DSEGZ
.export ENDFOR, ENDPRG, ERRTAB, ERRTXT, FBUFF, FILDVC, FILOPN, FILWID, FLGSCN, FORCNT, FORFLG, FORVAR, FRCTBL
.export FREFDB, FUNACT, FVALSV, F_EDPG, GFLG, HOMSTK, INITFG, INTDSP, INTXT, KBUF, KYBQ, KYBQIN, KYBQOUT
.export LINLEN, LPCRF, LSTCHR, MAXREC, MEMSIZ, NAMBUF, NAMCNT, NUMCON, NXTLIN, OLDLIN, OLDTXT, ONE, ONEFLG
.export ONTOK, OPTAB, OPTVAL, PARM1, POLC8, POLCNT, PRELOD, PRMLEN, PRMLN2, PRMSTK, RBUF, REDDY, RELBIT
.export RNDCOP, RNDX, RTNTXT, RUNBUF, RXCNT, SAVSEG, SCNERR, SCRMOD, SEMFLG, SNGDSP, STRTAB, SUBFLG, TEMPST
.export TIMCNT, TIMN, TIMON, TIMREQ, TOPMEM, TOPS, TXBUF, TXLEN
.import CHKSTR, DADD, DCOMP, DDIV, DMULT, DSUB, FADDS, FCOMP, FDIVS, FMULS, FRCDBL, FRCINT, FRCSNG, FSUBS
.import IADD, ICOMP, IMULT, INTDIV, ISUB

STKSIZ          = 512                  ; the BASIC stack (hw/oodos.md, "The plan, phase 7")
NAMLEN          = 40                   ; OEM.H: the longest name
NUMTMP          = 10                   ; OEM.H: the string temporaries
FSUB            = FSUBS
FDIV            = FDIVS
FMULT           = FMULS
POLN            = 16                   ; CHKINT: statements between looks at the keys
CONWID          = 80                   ; the console's and LPT1's width

.rodata

;@@ p2/gwdata.s
; GWDATA.ASM's messages, in block P2: the error table ERRPRT walks (each
; message to its zero, in their numbers' order; a "?" is a number with no
; message: Unprintable error), and " in " and "Break". The disk errors, 50
; to 74, follow the others (1 to 30) directly. OO-1: the texts are the IBM
; BASIC Reference 3.0's, Appendix A's (the IBM spec's fix-up, the owner's
; G15: 13 of them in its sentence case, where the 1983 table has "Out of
; DATA", "Duplicate Definition", "FIELD overflow", "Disk write protected"
; ...); the numbers are the source's. 75 and 76, which the 1983 table ends
; before, are the manual's too, for the directory hook (p4/oem.s).
;@@

ERRTAB:         .byte   0
                .byte   "NEXT without FOR", 0           ; 1
                .byte   "Syntax error", 0               ; 2
                .byte   "RETURN without GOSUB", 0       ; 3
                .byte   "Out of data", 0                ; 4
                .byte   "Illegal function call", 0      ; 5
                .byte   "Overflow", 0                   ; 6
                .byte   "Out of memory", 0              ; 7
                .byte   "Undefined line number", 0      ; 8
                .byte   "Subscript out of range", 0     ; 9
                .byte   "Duplicate definition", 0       ; 10
                .byte   "Division by zero", 0           ; 11
                .byte   "Illegal direct", 0             ; 12
                .byte   "Type mismatch", 0              ; 13
                .byte   "Out of string space", 0        ; 14
                .byte   "String too long", 0            ; 15
                .byte   "String formula too complex", 0 ; 16
                .byte   "Can't continue", 0             ; 17
                .byte   "Undefined user function", 0    ; 18
                .byte   "No RESUME", 0                  ; 19
                .byte   "RESUME without error", 0       ; 20
                .byte   "Unprintable error", 0          ; 21
                .byte   "Missing operand", 0            ; 22
                .byte   "Line buffer overflow", 0       ; 23
                .byte   "Device timeout", 0             ; 24
                .byte   "Device fault", 0               ; 25
                .byte   "FOR without NEXT", 0           ; 26
                .byte   "Out of paper", 0               ; 27
                .byte   "?", 0                          ; 28
                .byte   "WHILE without WEND", 0         ; 29
                .byte   "WEND without WHILE", 0         ; 30
                .byte   "Field overflow", 0             ; 50
                .byte   "Internal error", 0             ; 51
                .byte   "Bad file number", 0            ; 52
                .byte   "File not found", 0             ; 53
                .byte   "Bad file mode", 0              ; 54
                .byte   "File already open", 0          ; 55
                .byte   "?", 0                          ; 56
                .byte   "Device I/O error", 0           ; 57
                .byte   "File already exists", 0        ; 58
                .byte   "?", 0                          ; 59
                .byte   "?", 0                          ; 60
                .byte   "Disk full", 0                  ; 61
                .byte   "Input past end", 0             ; 62
                .byte   "Bad record number", 0          ; 63
                .byte   "Bad file name", 0              ; 64
                .byte   "?", 0                          ; 65
                .byte   "Direct statement in file", 0   ; 66
                .byte   "Too many files", 0             ; 67
                .byte   "Device unavailable", 0         ; 68
                .byte   "Communication buffer overflow", 0 ; 69
                .byte   "Disk write protect", 0         ; 70
                .byte   "Disk not ready", 0             ; 71
                .byte   "Disk media error", 0           ; 72
                .byte   "Advanced feature", 0           ; 73
                .byte   "Rename across disks", 0        ; 74
                .byte   "Path/file access error", 0     ; 75 OO-1: not in the 1983 table
                .byte   "Path not found", 0             ; 76 OO-1: not in the 1983 table

INTXT:          .byte   " in ", 0
BRKTXT:         .byte   "Break", 0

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

; GWDATA.ASM 1543
REDDY:          .byte   "Ok", $FF, 13, 10, 0
ONE:            .byte   0, 0, 0, $81   ; FOR's step, 1.0 (the 8086's CX $8100, DX 0)

;@@ res/tables.s
; The dispatch tables: GWDATA.ASM's operator tables (segment GWDATA) and
; IBMRES.ASM's statement and function tables (segment IBMRES). Entries not
; translated yet point at res/todo.s's NOTSPK, Illegal function call, or
; at res/todo_i1.s's ADVERR, Advanced Feature, if a later sub-phase's.
;@@

; OPTAB: the precedences of + - * / ^ AND OR XOR EQV IMP MOD \.
OPTAB:          .byte   121, 121, 124, 124, 127, 80, 70, 60, 50, 40, 122, 123
; RELBIT: > = < as the bits DOCMP tests (the 8086 computes them: CMP, RCL).
RELBIT:         .byte   1, 2, 4

; FRCTBL: forcing to a VALTYP, at 2 * (VALTYP AND 7).
FRCTBL:         .addr   FRCDBL, 0, FRCINT, CHKSTR, FRCSNG

; The operator routines once APPLOP has matched the types: + - * / compare.
DBLDSP:         .addr   DADD, DSUB, DMULT, DDIV, DCOMP
SNGDSP:         .addr   FADDS, FSUB, FMULT, FDIV, FCOMP
INTDSP:         .addr   IADD, ISUB, IMULT, INTDIV, ICOMP

; NUMCON: the fake text CHRGTR leaves TXTPTR at after an embedded constant,
; to re-scan it (CONCON) and then return to the real text (CONCN2). DATA
; and REM step back one before CHRGTR, so the byte before it is read too: in
; the 8086 it is a RET ("a kludge to make CHRGET work"), $C3, which reads as
; a harmless token. A zero there would end the line.

.data

                .byte   $C3
NUMCON:         .byte   CONCON, CONCN2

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

KYBQ:           .res    KYBQLN         ; the keyboard queue (hw/oodos.md: in LOWRAM, for 7d's EVPOLL)
KYBQIN:         .res    1
KYBQOUT:        .res    1
; 7d1: which screen GW-BASIC has (hw/oodos.md, 7d1; the owner's answer 2 of
; 2026-11-18), chosen once at start-up by P5's GXSTRT: bit 7 its own text
; layer (the video card answered GX_INIT and CON:'s output has the CRT),
; else 0, 7a's console mode, exactly as it was. In LOWRAM, since P5 writes it.
SCRMOD:         .byte   0
; 7e4: the graphics' state that more than one block reads (hw/oodos.md,
; 7e4): bit 0 a graphics mode (P5's GMODE), bit 7 a WINDOW on, bit 6 WINDOW
; SCREEN (P1's WINSET; P5's GMODE and GRPRST end them). P5's SCAN1, P1's
; window and P3's CIRCLE test it, so no block reads another's RAM. In LOWRAM,
; since P5 writes it.
GFLG:           .byte   0
; 7g: COMARM (gwbasic.inc): the COM files open and their counts to take
; afresh, for NEWSTT's poll; P3, P4 and P8 write it, P7 reads it.
COMARM:         .byte   0
; 7d1's: the event area (layout 2, 256 bytes: 16 slots), which P5's GXSTRT
; opens in screen mode (FT_OPEN, then GX_INIT with it); OUTDO's run for the
; screen (TXBUF, TXLEN: P6's TXRUN takes it); EVPOLL's repeat. Left out of
; the flat image, which never has the screen. (CPU816: none; GW5 dropped the
; X1RAM it had, the plan's section 2: 2.x's events come by the input group.)
TXBUF:          .res    128            ; (GW3: 2.x's screen mode's too; GW5: no event area, nothing reads one)
TXLEN:          .byte   0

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

; GWDATA.ASM's, and the BASIC stack (hw/oodos.md, "The plan, phase 7": fixed RAM)
TOPMEM:         .res    2              ; the BASIC stack's top (SSP when it is empty)
TOPS:           .res    1              ; the 6502's S at start-up, when its stack is empty
DATPTR:         .res    2              ; READ's place in the DATA
BSTACK:         .res    STKSIZ         ; the BASIC stack, down from BSTOP to STKLOW
BSTOP:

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

; GWDATA.ASM's
NAMCNT:         .res    1              ; the characters past the second
NAMBUF:         .res    NAMLEN-2       ; and they
DEFTBL:         .res    26             ; each letter's VALTYP (DEFINT and the rest)
OPTVAL:         .res    1              ; OPTION BASE
SUBFLG:         .res    1              ; 0: arrays allowed; 1 ERASE's; more: none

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

; GWDATA.ASM's. DSEGZ, the null string, lies below TEMPST and DSCTMP, as
; GWDATA.ASM 833 has it: a descriptor below DSCTMP is no parameter's, so FN's
; NOCPRS (p3/gweval.s) leaves an undefined string's empty result (FINZER,
; INKEY$'s NULRT: DSEGZ) uncopied, taking no temporary (review U1).
DSEGZ:          .byte   0, 0, 0        ; the null string (an undefined A$)
MEMSIZ:         .res    2              ; the string space's top byte
                .res    1              ; (FRETMS reads below TEMPST when there are none)
TEMPST:         .res    3 * NUMTMP     ; the temporaries
DSCTMP:         .res    3              ; a result's descriptor: just past them

; DEF FN's parameters (GWDATA.ASM 1310, 7b step b). PRMSTK, PRMLEN and PARM1
; in this order: FNDOER pushes and pops them as one block. PRMLN2, FUNACT,
; PRMSTK and PRMLEN together: STKERR zeroes them in one loop. PARM2, where
; FNDOER builds the next PARM1, is P3's own (p3/gweval.s).
PRMLN2:         .res    2              ; the bytes in PARM2 so far
FUNACT:         .res    2              ; the functions being evaluated
PRMSTK:         .res    2              ; the last parameter block on the BASIC stack, or 0
PRMLEN:         .res    2              ; the bytes in PARM1
PARM1:          .res    PRMSIZ         ; the active function's parameters, as simple variables
.assert PARM1 > DSCTMP, error, "PARM1 must be past DSCTMP"
.assert DSEGZ < TEMPST, error, "DSEGZ must be below the temporaries (U1)"
.assert PRMLEN = PRMLN2 + 6 && PARM1 = PRMLEN + 2, error, "STKERR and FNDOER take these as one block"

;@@ res/far4.s
; P4's resident stubs (the project's own): what resident code calls of the
; file layer, block P4 (hw/oodos.md, "The plan, phase 7": 7c), each a far
; call to its banked routine and back to its caller. FARCALL keeps A, X, Y
; and the flags both ways. P4's statements' stubs (OPEN, CLOSE, RESET) are
; in the home block, p8/far4.s, since only its STMDSP and STMDSX name them.
;
;   CLSALL    every file closed (p4/gio86.s CLSALP), for END, CLEARC (RUN,
;             NEW, CLEAR) and SYSTEM; A kept. OO-1: with no file open
;             (FILOPN, res/oem.s) there is nothing to close, and no far call
;   FILFUN    EOF(n), LOC(n), LOF(n) from FUNDSP (res/tables.s), the
;             function in X as FINGO has it (p4/gio86.s FILFNP)
;   FIXINP    INPUT$(n[, [#]f]) from EVAL (res/gweval.s): FILFUN with X 0
;             (p4/dskcom.s FIXINPP)
;   JOYF      7f: PEN(n), STICK(n), STRIG(n) from FUNDSP (res/tables.s): P7's
;             JOYFP, X the function as FINGO has it (here beside FILFUN, its
;             like: one far call for three)
;   LPOS      LPOS(n) from FUNDSP (res/tables.s): GIOLPT.ASM's, P4's
;             (p4/giolpt.s LPOS), beside LPT1:'s file
;   LRUN      RUN "file" (DSKCOM.ASM's LRUN), from the resident RUN, and a
;             program named on the command line (INITSA): S set back to
;             HOMSTK, as res/home.s's GOREADY does, then the home block's
;             HLRUN (p8/far4.s), LOAD's way with its flag 1, which never
;             returns: it ends in the main loop or an error (its SCRTCH
;             resets the stack). TXTPTR is at the file's name.
;
; None but LRUN ever jumps into the statement loop: each returns through its
; stub, or ends in an error.
;
; And one variable P4 reads (OO-1):
;
;   MAXREC    /S:, the most a random file's LEN may be: GW-BASIC's own
;             default, 128, or /S:n's n, 1 to 32,767 (OO-1, F3: the owner's
;             answer 2; W4's 1,024 gone, as records are moved a 128-byte
;             record at a time through the FDB's buffer). Resident, so
;             start-up (P2's WASS) sets it from the command line.
;@@

MAXREC:         .addr   DATPSC         ; /S: (OO-1, F3: P2's WASS)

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

FLGSCN:         .byte   0              ; GWDATA.ASM's: INPUT is scanning (I2's)
; GWDATA.ASM's SAVSEG (7c's tail): DEF SEG's segment, for PEEK, POKE, USR,
; BLOAD and BSAVE (p3/gweval.s DEFNC2, p5/seed.s DSBYTE). P2's start-up
; sets it to 0, the port's DS (ITSA86.ASM's); RUN leaves it (the manual's
; p. 62), and the CLEAR statement sets it back to 0 (7g's G6, F2: p. 33;
; P3's GCLERC), where the source's CLEAR leaves it.
SAVSEG:         .res    2

; GWDATA.ASM's
FORVAR:         .res    2              ; FOR's loop variable (the 8086's TEMP)
FVALSV:         .res    4              ; FOR's start, for NEXTS
ENDFOR:         .res    2              ; the FOR (WHILE) statement's end
NXTLIN:         .res    2              ; NXTSCN's line
FORFLG:         .res    1              ; FOR: VALTYP-3, minus for an integer loop
FORCNT:         .res    1              ; NXTSCN's count of FORs (the 8086's CH)
SCNERR:         .res    1              ; and its error (CL)
RTNTXT:         .res    2              ; RETURN's text (the 8086's TEMP)
DATLIN:         .res    2              ; the line of the DATA READ is in
ENDPRG:         .res    5              ; the fake end of a program SAVTXT points at in direct mode
DOT:            .res    2              ; the current line, for LIST . and EDIT
OLDLIN:         .res    2              ; CONT's line
OLDTXT:         .res    2              ; and text; 0: nothing to continue
ERRTXT:         .res    2              ; RESUME's: the erring statement's text (SAVTXT)
ONEFLG:         .res    1              ; in ON ERROR's routine: nonzero (NTMDCN decrements it)
INITFG:         .res    1              ; start-up done: errors are BASIC's
.ifdef TEST
ERRHOOK:        .res    2              ; the flat harness's error entry, or 0 (test/harness.s)
.endif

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

HOMSTK:         .res    1              ; S just before start-up's far call
ONTOK:          .res    1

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

CODE8:          .res    8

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

; GWDATA.ASM 841: the last random number (its low 3 bytes the seed), and the
; copy RUN starts again from.
RNDCOP:         .byte   $52, $C7, $4F, $80
RNDX:           .byte   $52, $C7, $4F, $80

; 7c's: OUTDO's run for PTRFIL's file (above); FILOPN, the files open,
; which P4 counts (INIFDB, FFREE), so CLSALL makes no far call with none
; (res/far4.s); FREFDB (GWDATA.ASM's), the FDB an OPEN is making, for
; FINPRT to free if an error comes first (P4 sets and clears it).
RUNBUF:         .res    RUNSIZ
FILOPN:         .byte   0
FREFDB:         .addr   0
; 7c's devices (P4's SETPTR sets them with PTRFIL, for a file): FILWID the
; file's width (F_WID: 255 a disk's; P1's PTRWDC), FILDVC bit 7 if it is a
; device's (OUTDO, above).
FILWID:         .byte   255
FILDVC:         .byte   0
; STRTAB (GWRAM.ASM's): the ten soft keys' texts, 16 bytes each, a 0 after
; each (at most 15 kept, KEY's), with the PC's defaults (7d2, the owner's
; answers 3 and 8: resident fixed RAM). P6 reads and writes it (KEY, the key
; line, KEYEV's expansion).
.macro  SOFTK   text
        .local  @k
@k:             .byte   text, 0
                .res    16 - (* - @k)
.endmacro
STRTAB:         SOFTK   "LIST"
                SOFTK   {"RUN", 13}
                SOFTK   {"LOAD", '"'}
                SOFTK   {"SAVE", '"'}
                SOFTK   {"CONT", 13}
                SOFTK   {",", '"', "LPT1:", '"', 13}
                SOFTK   {"TRON", 13}
                SOFTK   {"TROFF", 13}
                SOFTK   "KEY "
                SOFTK   {"SCREEN 0,0,0", 13}
.assert * - STRTAB = 160, error, "STRTAB: 10 keys of 16"
; GWDATA.ASM's buffers: function 10 reads into BUF-2, its size and length
; over the byte before BUF; BUFMIN, a comma for INPUT and READ; BUF, a line
; typed (direct statements run from KBUF, which CRUNCH fills); KBUF-1 a
; colon, as GW-BASIC's.
RBUF:           .byte   BUFLEN
BUFMIN:         .byte   ','
BUF:            .res    BUFLEN + 1 + 2
ENDBUF:         .byte   0
                .byte   ':'
KBUF:           .res    KBFLEN
LINLEN:         .byte   CONWID          ; the console's width (WIDTH, the statement, is 7d's)
                .byte   CONWID          ; LPT1's
LPCRF:          .byte   0              ; LPOUT1: bit 7, the last byte to LST: a CR
LSTCHR:         .byte   0              ; GWDATA.ASM's: the last byte to the screen (OUTDO's, SCNOL1's)
F_EDPG:         .res    1              ; PINLIN: bit 7 a program line
SEMFLG:         .res    1              ; INPUT;
PRELOD:         .res    1              ; BUF holds a line to edit (ERREDT)
POLCNT:         .byte   POLN           ; CHKINT's count
TIMN:           .res    3              ; 7f: ON TIMER(n)'s n (P7's TIMSET)
TIMCNT:         .res    3              ;   TIMHK's seconds left
TIMREQ:         .res    1              ;   nonzero: TIMHK asks for ON TIMER's trap (P3's GOTRP takes it)
TIMON:          .res    1              ;   nonzero while TIMHK is the tick hook (P7's TIMONP, TIMOFP)
POLC8:          .byte   8              ; (GW5) TRPOLL's count to its next device poll (816/sio.s's DEVPOL)
RXCNT:          .byte   0, 0           ;   COM1's and COM2's bytes received, mod 256 (1.x's EV_RXCNT, EV_RXCNT2)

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

; $FOUT's output and PRINT USING's (7b step d): FBUFFR's 43 (GWDATA.ASM), and
; 4 more (OO-1:): the widest field PRINUS allows, two places before the point
; with a comma and 22 after it and a trailing sign, of a double just under
; 10^16, has $PUF write to FBUFF+46 before $PUFXE gives it its "%". The 8086
; writes past its FBUFFR there too, into TSTACK's bytes, which hold nothing
; then; here the workspace follows (the program's first line).
FBUFF:          .res    47
