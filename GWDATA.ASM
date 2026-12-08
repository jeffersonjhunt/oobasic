; Derived from Microsoft GW-BASIC (1983).
; Copyright (c) Microsoft Corporation. MIT licence, see LICENSE.
;
; GWDATA.ASM: the interpreter's RAM, the error messages and the evaluator's tables. Microsoft's GWDATA.ASM,
; translated from the 8086 to the 65816.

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

STKSIZ          = 512                  ; the BASIC stack
NAMLEN          = 40                   ; OEM.H: the longest name
NUMTMP          = 10                   ; OEM.H: the string temporaries
FSUB            = FSUBS
FDIV            = FDIVS
FMULT           = FMULS
POLN            = 16                   ; CHKINT: statements between looks at the keys
CONWID          = 80                   ; the console's and LPT1's width

.rodata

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
                .byte   "Path/file access error", 0     ; 75 OO-2: not in the 1983 table
                .byte   "Path not found", 0             ; 76 OO-2: not in the 1983 table

INTXT:          .byte   " in ", 0
BRKTXT:         .byte   "Break", 0

; GWDATA.ASM 1543
REDDY:          .byte   "Ok", $FF, 13, 10, 0
ONE:            .byte   0, 0, 0, $81   ; FOR's step, 1.0 (the 8086's CX $8100, DX 0)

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

KYBQ:           .res    KYBQLN         ; the keyboard queue (in LOWRAM, for  EVPOLL)
KYBQIN:         .res    1
KYBQOUT:        .res    1
; which screen GW-BASIC has (of 2026-11-18), chosen once at start-up by GXSTRT: bit 7 its own text layer (the
; video card answered GX_INIT and CON:'s output has the CRT), else 0 console mode, exactly as it was. In LOWRAM,
; since the graphics writes it.
SCRMOD:         .byte   0
; The graphics' state that more than one file reads: bit 0 a graphics mode (GMODE), bit 7 a WINDOW on, bit 6
; WINDOW SCREEN (WINSET; GMODE and GRPRST end them). SCAN1 and CIRCLE test it.
GFLG:           .byte   0
; COMARM (OOBASIC.INC): the COM files open and their counts to take afresh, for NEWSTT's poll.
COMARM:         .byte   0
; OUTDO's run for the screen (TXRUN takes it), and its length.
TXBUF:          .res    128            
TXLEN:          .byte   0

; GWDATA.ASM's, and the BASIC stack (fixed RAM)
TOPMEM:         .res    2              ; the BASIC stack's top (SSP when it is empty)
TOPS:           .res    1              ; the 6502's S at start-up, when its stack is empty
DATPTR:         .res    2              ; READ's place in the DATA
BSTACK:         .res    STKSIZ         ; the BASIC stack, down from BSTOP to STKLOW
BSTOP:

; GWDATA.ASM's
NAMCNT:         .res    1              ; the characters past the second
NAMBUF:         .res    NAMLEN-2       ; and they
DEFTBL:         .res    26             ; each letter's VALTYP (DEFINT and the rest)
OPTVAL:         .res    1              ; OPTION BASE
SUBFLG:         .res    1              ; 0: arrays allowed; 1 ERASE's; more: none

; GWDATA.ASM's. DSEGZ, the null string, lies below TEMPST and DSCTMP, as GWDATA.ASM 833 has it: a descriptor
; below DSCTMP is no parameter's, so FN's NOCPRS (GWEVAL.ASM) leaves an undefined string's empty result (FINZER,
; INKEY$'s NULRT: DSEGZ) uncopied, taking no temporary.
DSEGZ:          .byte   0, 0, 0        ; the null string (an undefined A$)
MEMSIZ:         .res    2              ; the string space's top byte
                .res    1              ; (FRETMS reads below TEMPST when there are none)
TEMPST:         .res    3 * NUMTMP     ; the temporaries
DSCTMP:         .res    3              ; a result's descriptor: just past them

; DEF FN's parameters (GWDATA.ASM 1310). PRMSTK, PRMLEN and PARM1 in this order: FNDOER pushes and pops them as
; one block. PRMLN2, FUNACT, PRMSTK and PRMLEN together: STKERR zeroes them in one loop. PARM2, where FNDOER
; builds the next PARM1, is the statements' own (GWEVAL.ASM).
PRMLN2:         .res    2              ; the bytes in PARM2 so far
FUNACT:         .res    2              ; the functions being evaluated
PRMSTK:         .res    2              ; the last parameter block on the BASIC stack, or 0
PRMLEN:         .res    2              ; the bytes in PARM1
PARM1:          .res    PRMSIZ         ; the active function's parameters, as simple variables
.assert PARM1 > DSCTMP, error, "PARM1 must be past DSCTMP"
.assert DSEGZ < TEMPST, error, "DSEGZ must be below the temporaries (U1)"
.assert PRMLEN = PRMLN2 + 6 && PARM1 = PRMLEN + 2, error, "STKERR and FNDOER take these as one block"

MAXREC:         .addr   DATPSC         ; /S: (OO-2: WASS)

FLGSCN:         .byte   0              ; GWDATA.ASM's: INPUT is scanning (I2's)
; GWDATA.ASM's SAVSEG: DEF SEG's segment, for PEEK, POKE, USR, BLOAD and BSAVE (GWEVAL.ASM DEFNC2, OEMGFX.ASM
; DSBYTE). The editor's start-up sets it to 0, the port's DS (ITSA86.ASM's); RUN leaves it (the manual's p. 62),
; and the CLEAR statement sets it back to 0 (p. 33; GCLERC), where the source's CLEAR leaves it.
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

HOMSTK:         .res    1              ; S just before start-up's call
ONTOK:          .res    1

CODE8:          .res    8

; GWDATA.ASM 841: the last random number (its low 3 bytes the seed), and the
; copy RUN starts again from.
RNDCOP:         .byte   $52, $C7, $4F, $80
RNDX:           .byte   $52, $C7, $4F, $80

; OUTDO's run for PTRFIL's file (above); FILOPN, the files open, which the file code counts (INIFDB, FFREE), so
; CLSALL makes no call with none (GIO86.ASM); FREFDB (GWDATA.ASM's), the FDB an OPEN is making, for FINPRT to
; free if an error comes first (the file code sets and clears it).
RUNBUF:         .res    RUNSIZ
FILOPN:         .byte   0
FREFDB:         .addr   0
; devices (SETPTR sets them with PTRFIL, for a file): FILWID the file's width (F_WID: 255 a disk's; PTRWDC),
; FILDVC bit 7 if it is a device's (OUTDO, above).
FILWID:         .byte   255
FILDVC:         .byte   0
; STRTAB (GWRAM.ASM's): the ten soft keys' texts, 16 bytes each, a 0 after each (at most 15 kept, KEY's), with
; the PC's defaults (fixed RAM). The screen reads and writes it (KEY, the key line, KEYEV's expansion).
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
LINLEN:         .byte   CONWID          ; the console's width (WIDTH, the statement, is)
                .byte   CONWID          ; LPT1's
LPCRF:          .byte   0              ; LPOUT1: bit 7, the last byte to LST: a CR
LSTCHR:         .byte   0              ; GWDATA.ASM's: the last byte to the screen (OUTDO's, SCNOL1's)
F_EDPG:         .res    1              ; PINLIN: bit 7 a program line
SEMFLG:         .res    1              ; INPUT;
PRELOD:         .res    1              ; BUF holds a line to edit (ERREDT)
POLCNT:         .byte   POLN           ; CHKINT's count
TIMN:           .res    3              ; ON TIMER(n)'s n (TIMSET)
TIMCNT:         .res    3              ;   TIMHK's seconds left
TIMREQ:         .res    1              ;   nonzero: TIMHK asks for ON TIMER's trap (GOTRP takes it)
TIMON:          .res    1              ;   nonzero while TIMHK is the tick hook (TIMONP, TIMOFP)
POLC8:          .byte   8              ;  TRPOLL's count to its next device poll (OEMCOM.ASM DEVPOL)
RXCNT:          .byte   0, 0           ;   COM1's and COM2's bytes received, mod 256 (OODOS 1.x's EV_RXCNT, EV_RXCNT2)

; (USR and FN went: GWMAIN.ASM; GOTRP: BIMISC.ASM.)

; $FOUT's output and PRINT USING's: FBUFFR's 43 (GWDATA.ASM), and 4 more (OO-2): the widest field PRINUS allows,
; two places before the point with a comma and 22 after it and a trailing sign, of a double just under 10^16,
; has $PUF write to FBUFF+46 before $PUFXE gives it its "%". The 8086 writes past its FBUFFR there too, into
; TSTACK's bytes, which hold nothing then; here the workspace follows (the program's first line).
FBUFF:          .res    47
