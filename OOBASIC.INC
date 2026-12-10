; Derived from Microsoft GW-BASIC (1983).
; Copyright (c) Microsoft Corporation. MIT licence, see LICENSE.
;
; OOBASIC.INC: what every module shares: the zero page, the tokens, the macros. The names are
; Microsoft's (GWDATA.ASM, GWRAM.ASM, OEM.H, IBMRES.ASM, BINTRP.H); the macros and the 65816's part are this project's
; own.
;
; The program runs on the OO-2's 65816 in native mode, A, X and Y 8 bits but where a routine says. D is the direct page
; ("zero page" in the comments, this file's equates). DBR is the workspace's bank: the interpreter's RAM at its foot,
; from $0100, so no RAM address has a high byte of 0, which PTRFIL and the like keep for "none"; BASIC's program,
; variables and strings above it ("the TPA"). The code and its tables are in two banks of their own (FARCALL.ASM), and
; some RAM in another, reached by long addresses (the segment FARRAM).
;
; In the comments throughout, "the 8086" or "the source" is Microsoft's; a number after a Microsoft file's name is a line
; there; "OO-2:" or "(OO-2)" marks where this differs from it; "the manual" is IBM's BASIC 3.0 manual.
;
; The 8086 source keeps the 8080's register pairs (HL in BX, DE in DX, BC in
; CX). Here they are zero page pseudo-registers in the 8086's byte order, so
; a translated line reads like its original:
;
;   RDL RDH RBL RBH   DX and BX. For single precision they are one MBF
;                     number in memory order (the 8086's BX:DX, the 8080's
;                     B,C,D,E): RDL the low mantissa byte, RBL the sign and
;                     high mantissa, RBH the exponent. For integers DX is the
;                     left operand and BX the right.
;   RAL RAH           AX. RAH is the rounding ("overflow") byte below the
;                     mantissa in the single precision routines.
;   RCL RCH           CX: counts; in the formula evaluator CH is the
;                     precedence just popped.
;
; BX is also the 8086 interpreter's text pointer. Here that is TXTPTR, which
; the math package never touches, so the 8086's PUSH BX / POP BX around math
; calls has no counterpart.
;
; Pointers. The 8086 passes addresses of numbers in BX, DI and SI, and they
; may point at the FAC. A 16-bit pointer can't reach zero page here
; (it is in bank 0, the RAM isn't), so here a number in zero page is named
; by its zero page address in X, and one in memory by PTR (or PTR2), used as
; (PTR),Y.
;
; The FAC, ARG and their neighbours are laid out as in the 8086's data
; segment, because the double precision code walks across them: DFACL is the
; low half of a double, FACLO the low byte of a single, FACM1 the sign and
; high mantissa ($FAC-1), FACEXP the exponent ($FAC) and FACSGN the unpacked
; sign ($FAC+1).
;
; Two stacks. The 8086 keeps BASIC's temporaries (the formula evaluator's
; operands and operators) on the CPU stack beside return addresses. Here the
; return addresses stay on the 6502's stack and the data go on the BASIC
; stack at SSP (SPUSH and SPOP in BIMISC.ASM), which grows down through the
; TPA, so a deep formula costs page 1 only its return addresses.

.setcpu "65816"                        ; OODOS's build (below): 8-bit A, X and Y throughout
.a8
.i8

; --- Pseudo-registers ($00-$0F) ---------------------------------------------
RDL             = $00
RDH             = $01
RBL             = $02
RBH             = $03
RAL             = $04
RAH             = $05
RCL             = $06
RCH             = $07
RSI             = $08                  ; SI, 2 bytes
RDI             = $0A                  ; DI, 2 bytes
RBP             = $0C                  ; BP, 2 bytes
PTR             = $F0                  ; In the page's top 16 bytes (below), its bank byte after it

; --- Math scratch and state ($10-$1F) ---------------------------------------
T0              = $10                  ; T0-T7: one routine's work bytes
T1              = $11
T2              = $12
T3              = $13
T4              = $14
T5              = $15
T6              = $16
T7              = $17
FSUBF           = $18                  ; $FADDS: bit 7 set to subtract the mantissas
FLGOV           = $19                  ; $FLGOV: 0 print overflow, 1 once more, 2 not
FLGOVC          = FLGOV                ; FLGOVC: the same byte in the 8086 (GWDATA.ASM labels both)
VALTYP          = $1B                  ; 2 integer, 3 string, 4 single, 8 double
FMTCX           = $1C                  ; $FMTCX: CL commas, CH digits to the point
FMTAL           = $1E                  ; $FMTAL: PRINT USING's format flags
FMTAH           = $1F

; --- The FAC and its neighbours ($20-$58) -----------------------------------
FACX            = $20                  ; $DFACL-8..$DFACL-1: the double product's low half
DFACL           = $28                  ; $DFACL: a double's low 4 bytes
FACLO           = $2C                  ; $FACLO
FACM1           = $2E                  ; $FAC-1: sign and high mantissa
FACEXP          = $2F                  ; $FAC: exponent
FACSGN          = $30                  ; $FAC+1: the sign while unpacked
ARGX            = $31                  ; $ARGLO-1: ARG's overflow byte
ARGLO           = $32                  ; $ARGLO, 8 bytes
ARGM1           = $38                  ; $ARG-1
ARGEXP          = $39                  ; $ARG
DBUFF           = $3A                  ; $DBUFF, 9 bytes: the multiplier's copy
ZLO             = $43                  ; $ZLO, 8 bytes: $SIGD's Z
Z1LO            = $4B                  ; $Z1LO, 8 bytes: $SIGD's Z1
FBPTR           = $53                  ; into FBUFF: the 8086's BX in the output code
DPADR           = $55                  ; $DPADR: where FOTED put the "."
FOEXP           = $57                  ; $FOTNV's decimal exponent (the 8086's DI)
SPN             = $58                  ; SPUSH and SPOP's byte count

; --- The interpreter ($60-$8F) ----------------------------------------------
TXTPTR          = $60                  ; the text pointer (the 8086's BX)
TEMP2           = $62
TEMP3           = $64
TEMP            = $66
CONTXT          = $68                  ; the text after an embedded constant
CONSAV          = $6A                  ; the constant's token
CONTYP          = $6B                  ; its VALTYP
CONLO           = $6C                  ; its value, 8 bytes
OPRTYP          = $74                  ; the operator APPLOP applies
CURLIN          = $75                  ; the current line number
SAVTXT          = $77                  ; the text pointer at the statement's start
TXTTAB          = $79                  ; the program's first line
SSP             = $7B                  ; the BASIC stack's pointer (it grows down)
SAVSTK          = $7D                  ; S, then SSP, at the statement's start
ONGSBF          = $80                  ; an ON event is waiting
TRCFLG          = $81                  ; TRON
PTRFLG          = $82                  ; line numbers in the text have become pointers
ERRFLG          = $83                  ; the last error's number
ERRLIN          = $84                  ; its line
ONELIN          = $86                  ; ON ERROR's line
STKLOW          = $88                  ; how low the BASIC stack may grow
SYNPTR          = $F3                  ; SYNCHR's return address and its bank (below)
PTR2            = $8C                  ; a second pointer into memory

; --- The rest of the math ($90-$9F) -----------------------------------------------
FINDI           = $90                  ; $FIN: the 8086's DI, digits past the point (XTON: N)
FINCX           = $92                  ; its CX: $FFFF before a point, 0 after
FINSI           = $94                  ; its SI: the exponent's sign, 0 or $FF
FINDX           = $95                  ; its DX: the exponent typed
FINNEG          = $97                  ; the number's sign: $FF for a "-"
FINDIG          = $98                  ; the digit $FIDIG adds
PX              = $99                  ; $POLY's x, 4 bytes
PCP             = $F9                  ; $POLY's coefficient pointer and its bank (below)
PCN             = $C4                  ; KRP's OODOS 1.x place, so GXP has $9D-$9F (below)

; --- Variables and strings ($A0-$BF): BIPTRG.ASM's and BISTRS.ASM's ----------
;
; The workspace, from TXTTAB up: the program, the simple variables (VARTAB), the arrays (ARYTAB) to STREND, free
; space, then the strings down from MEMSIZ, the lowest at FRETOP+1. The pointers the search and the string space
; use most are here; the rest (MEMSIZ, TEMPST, DSCTMP, NAMBUF, DEFTBL) are fixed RAM (BIPTRG.ASM, BISTRS.ASM).
VARTAB          = $A0                  ; the simple variables
ARYTAB          = $A2                  ; the arrays
STREND          = $A4                  ; the first byte past them
FRETOP          = $A6                  ; the top of free space: strings above it
TEMPPT          = $A8                  ; the first free string temporary
ARYTA2          = $AA                  ; where the simple search stops
VPTR            = $AC                  ; the symbol table search (the 8086's SI)
DIMFLG          = $AE                  ; DIM's: bit 7 set when DIM called PTRGET
NDIM            = $AF                  ; an array's subscripts so far (the 8086's D)
ATEMP3          = $B0                  ; NOTFDD's TEMP3: the new array's dimension count
NCNT            = $B2                  ; NOTFDD's dimensions to go
GSLEN           = $B3                  ; GETSPA's length
GSDONE          = $B4                  ; GETSPA's: nonzero once it has collected
GCMAX           = $B5                  ; the garbage collector's highest string so far
GCVAR           = $B7                  ; and the place past its descriptor, or 0
TEMP8           = $B9                  ; the end of the string array being collected
S1              = $BB                  ; a string routine's descriptor (or pointer)
S2              = $BD                  ; and a second
SLEN            = $BF                  ; and a length

; --- Program entry, listing and the console ($C0-$D5) -------------------------------
;
; CRUNCH and BUFLIN keep in zero page what the 8086 keeps in DX, CX and on its stack while they
; call CHRGTR, LINGET and $FIN, which use the pseudo-registers; the console's column and device are here because
; every character out tests them.
KDP             = $C0                  ; CRUNCH's and BUFLIN's deposit pointer (the 8086's DX; CX)
KCNT            = $C2                  ; the bytes left there (CX; BUFLIN's DH); CRUNCH: then the count
KRP             = $F6                  ; The reserved word table's pointer and its bank (below)
KSRC            = $C6                  ; the text pointer saved while a word is tried
DONUM           = $C8                  ; CRUNCH: 0 a number, 1 a line number, $FF in a name
DORES           = $C9                  ; CRUNCH: crunching stopped (DATA); BUFLIN: quote, DATA, REM
TEMPA           = $CA                  ; BUFLIN: what went last, for its spaces
KCH             = $CB                  ; a character kept (the 8086's CL, DL)
KTRM            = $CC                  ; CRUNCH: a string's terminator; BUFLIN: the token sought
KLEAD           = $CD                  ; BUFLIN: the reserved word's first letter
PTRFIL          = $CE                  ; output: 0 the console, $FFFF LPT1 (GIO86.ASM's file pointer)
TTYPOS          = $D0                  ; the console's column
LPTPOS          = $D1                  ; LPT1's
LSTMAX          = $D2                  ; SCNLIN: the range's last line (the 8086 keeps it on its stack)
LSTLIN          = $D4                  ; LIST: the line being listed
BUFLEN          = 255                  ; OEM.H: a line's characters (BUF)
KBFLEN          = BUFLEN + BUFLEN / 4  ; GWMAIN.ASM: the crunch buffer (KBUF), somewhat larger

; --- The statements ($D8-$DF) -------------------------------------------------------
;
; FNDFOR and FNDWND walk the BASIC stack's FOR, GOSUB and WHILE entries (GWMAIN.ASM) with FORPTR, as the 8086
; walks its own stack with BX.
FORPTR          = $D8                  ; an entry on the BASIC stack

; --- OPTION BASE ($1A) ---------------------------------------------------------------------------
;
; OPTION BASE's flag, which CLEARC resets (GWDATA.ASM's OPTFLG).
OPTFLG          = $1A                  ; nonzero once OPTION BASE has set a base

; --- DEF FN ($E2-$E5) ------------------------------------------------------------------------
;
; DEF FN's state, which PTRGET and GARBA2 test on their every pass (GWDATA.ASM's; the rest, PARM1 and the counts,
; is fixed RAM: BISTRS.ASM).
TEMP9           = $E2                  ; GARBA2: the parameter block being walked (a pointer)
NOFUNS          = $E4                  ; zero if no user function is being evaluated
PRMFLG          = $E5                  ; PTRGET: PARM1 still to search before the variables
PRMSIZ          = 100                  ; GWDATA.ASM: the bytes for a function's parameters (PARM1, PARM2)

; --- AUTO ($E6-$EA) ------------------------------------------------------------------------
;
; AUTO's state (GWDATA.ASM's), which MAIN, SCRTCH and CNTCCN test or clear, EDENT2 sets and AUTO and MAIN part
; read.
AUTFLG          = $E6                  ; AUTO on: nonzero; in MAIN, "*" or " " as offered
AUTLIN          = $E7                  ; the line AUTO offers next
AUTINC          = $E9                  ; AUTO's increment

; --- PRINT USING ($59-$5E) ------------------------------------------------------------------------
;
; PRINT USING's scan of its format (BIPRTU.ASM's BX, CH, CL, DL and DH), kept across FRMEVL, LEFT$
; and PUFOUT: only PRINUS uses them.
USP             = $59                  ; BX: the next character of the format
USCH            = $5B                  ; CH: the format's characters left
USCL            = $5C                  ; CL: places after the point, the point counted; a string's width
USDL            = $5D                  ; DL: places before the point (BGSTRF: the count kept)
USDH            = $5E                  ; DH: the field's flags (PUFOUT's A)

; --- The event traps ($EC-$ED) -------------------------------------------------------
;
; OO-2: the 8086 tests ONGSBF at NEWSTT, which its interrupts' sources raise through EVTRP. The OO-2's sources
; are polled, never raised in an interrupt, so NEWSTT tests TRPON alone, and only while it is nonzero polls the
; sources and then ONGSBF (GWMAIN.ASM TRPOLL). BIMISC.ASM keeps TRPON as the traps' T_ON bits change
; (BIMISC.ASM ONTRP, OFFTRP, INITRP).
TRPON           = $EC                  ; OO-2: nonzero while any event trap is on (T_ON)

; (ON COM(n)): COMARM, a byte of RAM (GWDATA.ASM), which NEWSTT's poll tests with
; TRPTST: bits 0-1 COM1 and COM2 open (COMOPN sets them, COMCLS clears them), bits 2-3 their counts to be taken
; afresh, not trapped (the file code at OPEN, the statements as COM(n) goes from OFF to ON), bit 7 "look" with
; either (so the poll calls HPOLL at once, which clears 2-3 and 7).
CA_OPEN         = $01                  ; COM1's; COM2's the next bit up
CA_FRESH        = $04                  ; COM1's; COM2's the next bit up
CA_LOOK         = $80

; --- the file layer ($DA-$DD) ------------------------------------------------------------------
;
; Each file's FDB and its 128-byte buffer are GIO86.ASM's (FDBTAB). PTRFIL (above) is the FDB's address: its high
; byte is neither 0, the console, nor $FF, LPT1. OUTDO sends a file's bytes as a run (RUNBUF, GWDATA.ASM), handed over
; when it is full and at FINPRT, and keeps the file's column as DSKSOT keeps F_POS, for PTRGPS.
FDBP            = $DA                  ; The file code: an FDB (the 8086's SI in the file code)
FILPOS          = $DC                  ; PTRFIL's file's column: F_POS, as OUTDO's run moves it
RUNLEN          = $DD                  ; the bytes in RUNBUF not yet sent to PTRFIL's file
RUNSIZ          = 32                   ; RUNBUF's size (GIOKYB.ASM)

; --- LOAD, SAVE and MERGE ($DE, $DF, $EB) -----------------------------------------------------
;
; What is tested of a program being loaded or saved (GWDATA.ASM's NLONLY and PROFLG), and (OO-2) whether file 0, LOAD's,
; SAVE's and MERGE's own, is open, so FINPRT closes it only when it is.
NLONLY          = $DE                  ; bit 7: no file closed (LOAD ,R); bit 0: not file 0 (a load under way)
PROFLG          = $DF                  ; nonzero: the program is protected (a SAVE ,P loaded)
F0OPN           = $EB                  ; OO-2: nonzero while file 0 is open (GIO86.ASM FALLOC, FFREE; $EE until
                                       ;   which wanted $EE-$EF whole for GXT)
LBOERN          = 23                   ; GWDATA.ASM's Line buffer overflow
ERRFDR          = 66                   ; and Direct statement in file
; --- The graphics and the sound ($9D-$9F, $E0-$E1, $EE-$EF, $5F) --------------------------------
;
; GXQ and MUP share a word: the graphics and the sound never call each other.
GXP             = $9D                  ; The graphics cursor's byte in the aperture, a long pointer
                                       ;   ([GXP]: its bank byte at $9F, PCP's and PCN's OODOS 1.x places; OOBASIC.INC's GXA)
GXQ             = $E0                  ; a second: DSADR's segment
GXT             = $EE                  ; gxmem's scratch (GX_BLOCK's bit)

MUP             = GXQ                  ; mu.s's block pointer (MU_BLOCK's; APPEND)

; BASIC's background music buffer (the manual's p. 253): 32 notes, the one sounding with them; ON PLAY(n)'s n 1-32.
MUQMAX          = 32

; Nonzero once this run has used sound, so INITRP calls SNDINI at CLEARC only then; SNDINI clears it.
SNDUSE          = $5F

; --- CHAIN ($D6, $D7) -------------------------------------------------------------------------
;
; A CHAIN under way (GWDATA.ASM's CHNFLG and MRGFLG, set by CHAINP, FIVEO.ASM): REASON collects no strings while
; it is, CLEARC leaves FRETOP (the variables kept lie just above it), and for CHAIN MERGE the DEF types and the
; files; line entry leaves FRETOP (LEVFRE); the end of file 0's load goes to CHNRET; ERROR and
; start-up clear both.
CHNFLG          = $D6                  ; nonzero: a CHAIN is under way
MRGFLG          = $D7                  ; nonzero: a CHAIN MERGE

; The file modes (MSDOSU's F_MODE) and F_CODE, F_FLGS.
MD_SQI          = 1                    ; sequential input
MD_SQO          = 2                    ; sequential output
MD_RND          = 4                    ; random
MD_APP          = 8                    ; append
FC_ASC          = 0                    ; an ASCII file
FC_BIN          = 1                    ; a binary one (BSAVE, a tokenised SAVE)
FL_BKC          = $80                  ; F_BAKC holds the next input byte
NMFILE          = 3                    ; OO-2: the files a program may open (1-3), and file 0 (the file code's table)
KYBQLN          = 32                   ; the keyboard queue's size, a power of 2 (GWDATA.ASM KYBQ)

; Devices as files (GIOTBL.ASM's numbers): F_DEV and FILDEV of a device are negative, its place in
; DEVTBL; a disk's are 0-16.
NDEV            = 8                    ; $_NDEV: the devices that aren't disks
DEVKYB          = $FF                  ; $_KYBD: the keyboard (input)
DEVSCN          = $FE                  ; $_SCRN: the screen (output)
DEVCON          = $FD                  ; $_CONS: the console, raw (output)
DEVLP1          = $FC                  ; $_LPT1 (LPT2 $FB, LPT3 $FA: no driver, OO-2)
DEVCM1          = $F9                  ; $_COM1 (COM2 $F8: no driver, OO-2)

; The FDB (MSDOSU's file data block, its fields in their order): OO-2, where MS-DOS's FCB is, 36 bytes for a disk file's
; handle and the like, and no F_NEXT (the FDBs are a fixed table, not a chain in the string space), nor the unused
; F_NULn. The random files' fields follow the buffer; their FIELD buffers are in the string space, so FD_DAT isn't here:
; GIO86.ASM FDDAT holds each one's address, by the file's number. (A program finds an FDB by VARPTR(#n): so the places
; don't change.)
F_NUM           = 0                    ; the file number, 0-3
F_MODE          = 1                    ; the mode (MD_*); 0: the FDB is free
F_DSK           = 2                    ; a disk file's own, F_DSKL bytes (some spare):
F_HND           = F_DSK + 0            ;   OODOS's handle, 0 none
F_APP           = F_DSK + 1            ;   nonzero: opened for APPEND
F_ID            = F_DSK + 2            ;   the file's identity (IDLEN bytes: GIODSK.ASM FIDENT)
F_OLEN          = F_DSK + 8            ;   its length when it was opened, 4 bytes
F_BCNT          = F_DSK + 12           ;   the bytes in its big buffer (GIODSK.ASM FBUFS), 2 bytes:
                                       ;     an input file's read ahead, an output file's not yet written
F_BPL           = F_DSK + 14           ;   an input file's next one there, 2 bytes
F_TWO           = F_DSK + 16           ;   nonzero: it has been open twice, so the big buffer isn't used
F_VOL           = F_DSK + 17           ;   its volume's number, from 1 (OODOS.ASM FSROOM); 0 not known
F_DSKL          = 36
IDLEN           = 6
F_CLOC          = 38                   ; sequential: records read or written; random: the last + 1
                                       ;   (OO-2: its top byte F_CLOCH, past the random fields)
F_ORCT          = 40                   ; the bytes in the buffer (input: when read; output: so far)
F_BREM          = 41                   ; the bytes left to read in it
F_CODE          = 42                   ; FC_ASC or FC_BIN
F_BAKC          = 43                   ; the byte backed up (FL_BKC)
F_DEV           = 44                   ; the device: 0-n a disk
F_WID           = 45                   ; the width
F_FLGS          = 46                   ; FL_BKC
F_POS           = 47                   ; the column
FDBSIZ          = 48                   ; the device-independent part's size
DATOFS          = 48                   ; the buffer, 128 bytes (DATPSC)
FD_SIZ          = DATOFS + 128         ; random: the record's length
FD_LOGH         = FD_SIZ + 2           ; OO-2: the logical record's top byte (the source's FD_PHY,
                                       ;   the physical record in the buffer, which nothing set; its
                                       ;   second byte unused)
FD_LOG          = FD_LOGH + 2          ; the logical record (its low 16 bits)
FD_OPS          = FD_LOG + 2           ; the place in the record
F_CLOCH         = FD_OPS + 2           ; OO-2: F_CLOC's top byte, 24 bits
FDBLEN          = F_CLOCH + 1          ; an FDB's bytes (185)
DATPSC          = 128                  ; the buffer's bytes

; The disk device's functions (GIO86U's G_*: DSKDSP's entries, GIODSK.ASM).
G_EOF           = 0
G_LOC           = 2
G_LOF           = 4
G_CLS           = 6
G_SWD           = 8
G_RND           = 10
G_OPN           = 12
G_SIN           = 14
G_SOT           = 16
G_GPS           = 18
G_GWD           = 20
G_SCW           = 22
G_GCW           = 24
G_BIN           = 26
G_BOT           = 28

; The traps' flags (BIMISC.ASM; the routines shift them: don't change) and TRPTBL's events (OEM.H, GWSTS.ASM): 3
; bytes each, the flag and the GOSUB line's pointer (its link), in event id order: the pen, the 20 keys (the
; manual's 14 and KEY 15-20's, contiguous), the 2 COM ports, the 4 triggers, and (OO-2: the source has neither)
; PLAY and TIMER.
T_ON            = 1                    ; the trap is on
T_STOP          = 2                    ; stopped: a request is remembered, not taken
T_REQ           = 4                    ; requested: the event has happened
NMKEYT          = 20                   ; OEM.H's 14 function key traps; KEY 15-20 too
NMCOMT          = 2                    ; the COM ports
NMPENT          = 1                    ; the light pens
NMSTRT          = 4                    ; the joystick triggers
NMPLYT          = 1                    ; PLAY's
NMTIMT          = 1                    ; TIMER's
NUMTRP          = NMKEYT + NMCOMT + NMPENT + NMSTRT + NMPLYT + NMTIMT
PENOFF          = 0                    ; GWSTS.ASM: each class's first event id
KEYOFF          = PENOFF + NMPENT
COMOFF          = KEYOFF + NMKEYT
STROFF          = COMOFF + NMCOMT
PLYOFF          = STROFF + NMSTRT
TIMOFF          = PLYOFF + NMPLYT
.assert NUMTRP <= 32, error, "TRPTST's operation holds an event id in 5 bits"
NMKEYF          = 10                   ; GWSTS.ASM: the soft keys (KEY n,"text"), 1-10
NMKEYD          = 6                    ; KEY 15-20, the keys a program defines

; --- Value types ------------------------------------------------------------
VT_INT          = 2
VT_STR          = 3
VT_SNG          = 4
VT_DBL          = 8

; --- Embedded constants in program text (GWMAIN.ASM) -----------------------
OCTCON          = 11                   ; &O constant, 2 bytes
HEXCON          = 12                   ; &H constant, 2 bytes
PTRCON          = 13                   ; a line pointer, 2 bytes
LINCON          = 14                   ; a line number, 2 bytes
IN2CON          = 15                   ; an integer 11-255, 1 byte
CONCN2          = 16                   ; scan past the constant (NUMCON+1)
ONECON          = 17                   ; 17-26: the integers 0-9
INTCON          = 28                   ; an integer, 2 bytes
SNGCON          = 29                   ; a single, 4 bytes
CONCON          = 30                   ; re-scan the constant (NUMCON)
DBLCON          = 31                   ; a double, 8 bytes

; --- Tokens (IBMRES.ASM) ----------------------------------------------------
;
; Every reserved word's token, in IBMRES.ASM's order (its R, R2 and T macros
; count them; a DUMMY takes a number and has no word). NAME_TK a statement or
; another one-byte token; NAME_FN the byte after $FF of a function; NAME_XS
; the byte after $FE of an extended statement; NAME_XF the byte after $FD of
; an extended function. A "$" in a name is an S here: STRINGS_TK is STRING$.
END_TK          = $81
FOR_TK          = $82
NEXT_TK         = $83
DATA_TK         = $84
INPUT_TK        = $85
DIM_TK          = $86
READ_TK         = $87
LET_TK          = $88
GOTO_TK         = $89
RUN_TK          = $8A
IF_TK           = $8B
RESTORE_TK      = $8C
GOSUB_TK        = $8D
RETURN_TK       = $8E
REM_TK          = $8F
STOP_TK         = $90
PRINT_TK        = $91
CLEAR_TK        = $92
LIST_TK         = $93
NEW_TK          = $94
ON_TK           = $95
WAIT_TK         = $96
DEF_TK          = $97
POKE_TK         = $98
CONT_TK         = $99
OUT_TK          = $9C
LPRINT_TK       = $9D
LLIST_TK        = $9E
WIDTH_TK        = $A0
ELSE_TK         = $A1
TRON_TK         = $A2
TROFF_TK        = $A3
SWAP_TK         = $A4
ERASE_TK        = $A5
EDIT_TK         = $A6
ERROR_TK        = $A7
RESUME_TK       = $A8
DELETE_TK       = $A9
AUTO_TK         = $AA
RENUM_TK        = $AB
DEFSTR_TK       = $AC
DEFINT_TK       = $AD
DEFSNG_TK       = $AE
DEFDBL_TK       = $AF
LINE_TK         = $B0
WHILE_TK        = $B1
WEND_TK         = $B2
CALL_TK         = $B3
WRITE_TK        = $B7
OPTION_TK       = $B8
RANDOMIZE_TK    = $B9
OPEN_TK         = $BA
CLOSE_TK        = $BB
LOAD_TK         = $BC
MERGE_TK        = $BD
SAVE_TK         = $BE
COLOR_TK        = $BF
CLS_TK          = $C0
MOTOR_TK        = $C1
BSAVE_TK        = $C2
BLOAD_TK        = $C3
SOUND_TK        = $C4
BEEP_TK         = $C5
PSET_TK         = $C6
PRESET_TK       = $C7
SCREEN_TK       = $C8
KEY_TK          = $C9
LOCATE_TK       = $CA
TO_TK           = $CC
THEN_TK         = $CD
TAB_TK          = $CE
STEP_TK         = $CF
USR_TK          = $D0
FN_TK           = $D1
SPC_TK          = $D2
NOT_TK          = $D3
ERL_TK          = $D4
ERR_TK          = $D5
STRINGS_TK      = $D6
USING_TK        = $D7
INSTR_TK        = $D8
VARPTR_TK       = $DA
CSRLIN_TK       = $DB
POINT_TK        = $DC
OFF_TK          = $DD
INKEYS_TK       = $DE
GREATK          = $E6                  ; the operators: > = < + - * / ^
EQULTK          = $E7
LESSTK          = $E8
PLUSTK          = $E9
MINUTK          = $EA
MULTK           = $EB
DIVTK           = $EC
EXPTK           = $ED
AND_TK          = $EE
OR_TK           = $EF
XOR_TK          = $F0
EQV_TK          = $F1
IMP_TK          = $F2
MOD_TK          = $F3
IDIVTK          = $F4                  ; \
SNGQTK          = $D9                  ; ' (a DUMMY: REM's other form)
LEFTS_FN        = $81
RIGHTS_FN       = $82
MIDS_FN         = $83
SGN_FN          = $84
INT_FN          = $85
ABS_FN          = $86
SQR_FN          = $87
RND_FN          = $88
SIN_FN          = $89
LOG_FN          = $8A
EXP_FN          = $8B
COS_FN          = $8C
TAN_FN          = $8D
ATN_FN          = $8E
FRE_FN          = $8F
INP_FN          = $90
POS_FN          = $91
LEN_FN          = $92
STRS_FN         = $93
VAL_FN          = $94
ASC_FN          = $95
CHRS_FN         = $96
PEEK_FN         = $97
SPACES_FN       = $98
OCTS_FN         = $99
HEXS_FN         = $9A
LPOS_FN         = $9B
CINT_FN         = $9C
CSNG_FN         = $9D
CDBL_FN         = $9E
PEN_FN          = $A0
STICK_FN        = $A1
STRIG_FN        = $A2
EOF_FN          = $A3
LOC_FN          = $A4
LOF_FN          = $A5
FIX_FN          = $9F                  ; (IBMRES.ASM: R2 DUMMY,FIXER)
FILES_XS        = $81
FIELD_XS        = $82
SYSTEM_XS       = $83
NAME_XS         = $84
LSET_XS         = $85
RSET_XS         = $86
KILL_XS         = $87
PUT_XS          = $88
GET_XS          = $89
RESET_XS        = $8A
COMMON_XS       = $8B
CHAIN_XS        = $8C
DATES_XS        = $8D
TIMES_XS        = $8E
PAINT_XS        = $8F
COM_XS          = $90
CIRCLE_XS       = $91
DRAW_XS         = $92
PLAY_XS         = $93
TIMER_XS        = $94
ERDEV_XS        = $95
IOCTL_XS        = $96
CHDIR_XS        = $97
MKDIR_XS        = $98
RMDIR_XS        = $99
SHELL_XS        = $9A
ENVIRON_XS      = $9B
VIEW_XS         = $9C
WINDOW_XS       = $9D
PMAP_XS         = $9E
PALETTE_XS      = $9F
LCOPY_XS        = $A0
CALLS_XS        = $A1
ERDEVS_XS       = $A2                  ; OO-2: ERDEV$, a token past the statements (a formula's only)
CVI_XF          = $81
CVS_XF          = $82
CVD_XF          = $83
MKIS_XF         = $84
MKSS_XF         = $85
MKDS_XF         = $86
KTN_XF          = $87
JIS_XF          = $88
KPOS_XF         = $89
KLEN_XF         = $8A
NUMCMD          = LOCATE_TK - END_TK + 1 ; the statements END-LOCATE
NUMSTX          = CALLS_XS - FILES_XS + 1 ; the extended statements FILES-CALLS
LSTOPK          = IDIVTK + 1 - PLUSTK  ; + - * / ^ AND OR XOR EQV IMP MOD \
NMREL           = LESSTK - GREATK + 1
OPCNT           = 4                    ; the compare's place in the dispatch tables
ONEFUN          = LEFTS_FN             ; functions follow $FF: LEFT$ is $FF $81
MIDTK           = MIDS_FN
NUMGFN          = 6                    ; LEFT$ RIGHT$ MID$, times 2
RNDFN           = RND_FN - ONEFUN
BOTCON          = 2 * (SQR_FN - ONEFUN) ; SQR...
TOPCON          = 2 * (ATN_FN - ONEFUN) + 2 ; ...ATN: these take a single
DATCO           = DATA_TK - ':'        ; $DATCO and $REMCO, CRUNCH's
REMCO           = REM_TK - ':'

FDB_HI          = $01                  ; the lowest high byte of an FDB's address in PTRFIL

; --- 16-bit helpers ---------------------------------------------------------
.macro  INCW    addr
                INC     addr
                BNE     :+
                INC     addr+1
:
.endmacro

.macro  DECW    addr
                LDA     addr
                BNE     :+
                DEC     addr+1
:               DEC     addr
.endmacro

; Push the address of a routine for RTS to go to: the 8086's PUSH of a
; return address, MOV CX,OFFSET RETAOP / PUSH CX.
.macro  PUSHRET target
                LDA     #>(target-1)
                PHA
                LDA     #<(target-1)
                PHA
.endmacro

; Long branches: a branch past +-127 bytes, as a short one round a JMP.
.macro  JNE     t
                BEQ     :+
                JMP     t
:
.endmacro
.macro  JEQ     t
                BNE     :+
                JMP     t
:
.endmacro
.macro  JCS     t
                BCC     :+
                JMP     t
:
.endmacro
.macro  JCC     t
                BCS     :+
                JMP     t
:
.endmacro

; --- The 65816 --------------------------------------------------------------------------------
;
;   CS        LDA CS TABLE,X: a table in code read by its address (the 8086's CS: override): a long address.
;   CPTR(p)   LDA CPTR(KRP),Y: through a pointer that only ever points into code (the reserved words, POLY's
;             coefficients, FOUT's powers): [p], its bank byte after it, set at start-up (START.ASM) to bank A, where
;             every such table is.
;   JMPI v    JMP (v) through a vector in RAM: native mode would read it from bank 0; here from the workspace, every
;             register and flag kept.
;   TABY o,t  o t,Y (o LDA, CMP, AND, ORA, EOR, ADC or SBC) on a table in code: the 65816 has no long,Y, so through X,
;             every register and flag kept but N and Z, which are o's.
;   LDYX t    LDY t,X on a table in code (through A: A, X and C kept).
;   LDXY t    LDX t,Y on a table in code (through A: A, Y and C kept).
;   BCSX t    BCS t, where t is out of its reach.
;   STROUTC   (a routine, BISTRS.ASM's) STROUT on a string in bank A's code, PTR at it.
;   PTRCODE   after PTR is set at a constant in code (a single or a double) for a routine that takes RAM too (MOVAC,
;             COMPM, PUCMP): copies its 8 bytes to RAM (PTRC8, MATH1.ASM) and points PTR there, every register and flag
;             kept.
;   EXIT      the program's end.
;   TPALO     LDA the low byte of the workspace's last address, TPATOP (TPAHI its high byte).
;   TXSS      TXS, S's high byte STKHI's, set at start-up: S stays in its page (TSX gives its low byte). A is kept; N and
;             Z are A's after.
;
; The direct page's top 16 bytes: the pointers read long, each with its bank byte, and the stack.
PTRB            = PTR + 2              ; $F2: PTR's bank (bank A), for CPTR(PTR)
SYNPTRB         = SYNPTR + 2           ; $F5: SYNCHR's return's bank, PHK's
KRPB            = KRP + 2              ; $F8: bank A
PCPB            = PCP + 2              ; $FB: bank A
STKHI           = $FC                  ; S's high byte, for TXSS
STKTMP          = $FD                  ; TXSS's A, TABY's X: a macro's byte, held across nothing
RBPB            = RBP + 2              ; $0E: FOUT's powers' bank, bank A
.define CS      f:
.define CPTR(p) [p]
.global CONKEY, CONRDL, CONOUT, CONST, LPTOUT, OSEXIT ; OODOS.ASM
.global TPATOP                         ; the workspace's last byte (OOBASIC.CFG)
.global STROUTC, PTRC8
.macro  PTRCODE
        JSR     PTRC8
.endmacro
.global WSEND                          ; the workspace's RAM's end (START.ASM): TXTTAB less 1
.macro  EXIT
        JMP     OSEXIT
.endmacro
.macro  TPALO
        LDA     #<TPATOP
.endmacro
.macro  TPAHI
        LDA     #>TPATOP
.endmacro

.macro  JMPI    vec
        PEA     $0000                  ; the target's place
        PHP
        REP     #$20
        .a16
        PHA
        LDA     vec                    ; the vector, from the workspace
        DEC     A
        STA     4,S
        PLA
        PLP
        .a8
        RTS
.endmacro

.macro  TABY    o, t
        STX     STKTMP
        TYX
        o       f:t,X
        PHP
        LDX     STKTMP
        PLP
.endmacro
.macro  LDYX    t
        XBA
        LDA     f:t,X
        TAY
        XBA
.endmacro
.macro  LDXY    t
        XBA
        TYX
        LDA     f:t,X
        TAX
        XBA
.endmacro

.macro  BCSX    t
        BCC     :+
        BRL     t
:
.endmacro

.macro  TXSS
        STA     STKTMP
        TXA
        XBA
        LDA     STKHI
        XBA
        REP     #$10
        .i16
        TAX
        TXS
        SEP     #$10
        .i8
        LDA     STKTMP
.endmacro

; --- The video card's copies (OEMSCN.ASM VDO's numbers) ---
DM_VWRITE       = 7
DM_VREAD        = 8
DM_VCOPY        = 10
CB_FIRE         = $10

; --- The graphics (OEMGFX.ASM, GENGRP.ASM, ADVGRP.ASM) ----------------------------------------
;
; The modes (GMODEV): 0 text (SCREEN 0); 1 SCREEN 1, 320 x 200 in 4 colours, a frame of 8 x 8 4-bit tiles on
; layer 0 (tile n = column + 40 x row, 1,000 tiles and a blank one, 1,000, for the rest of the 64 x 32 map),
; each pixel shown 2 x 2; 2 SCREEN 2, 640 x 200 in 2, layer 0 mono 640 x 480, graphics row y on rows 2y and 2y +
; 1, each pixel shown 1 x 2. Both 400 lines, centred by VSCROLL; GW-BASIC's text over them on layer 1. SCREEN
; 10-12 and SCREEN 13 are the OO-2's (OEMGFX.ASM's tables).

GM_TEXT         = 0                    ; GMODEV: SCREEN 0
GM_TILE         = 1                    ;   SCREEN 1: the tile frame
GM_MONO         = 2                    ;   SCREEN 2: the doubled mono rows
GM_M10          = 3                    ;   the OO-2's: SCREEN 10, bitmap 256
GM_M11          = 4                    ;   SCREEN 11, bitmap 512
GM_M13          = 6                    ;   the OO-2's: SCREEN 13, bitmap 640
TILES           = 1000                 ; SCREEN 1: the frame's tiles, then the blank one
CSIZE           = 7                    ; C kept by FETCHC: CSAV, its 4 bytes then GXP's 3 (its bank byte too)
; GXA: the graphics cursor's byte, as an operand (LDA GXA, STA GXA,Y): GXP is a long pointer to it in the aperture, where
; the video card's memory is mapped.
.define GXA () [GXP]
G_CPU           = $4000                ; a bank's first address, as the bank arithmetic has it
G_BANK          = $4000                ; and its size

; --- The screen (SCNDRV.ASM, SCNEDT.ASM, OEMSCN.ASM) ------------------------------------------
;
; OUTDO prints from anywhere, so the screen's variables are RAM, never zero page.
;
; The 8086's registers, where SCNDRV.ASM keeps its state in them, are bytes of RAM of the same names: xAL xAH
; (AX), xBL xBH, xCL xCH, xDL xDH (DL the line, DH the column, both from 1, as the source's). A routine's
; results are in them and in C (the 8086's CF) and Z (ZF) as the source gives them; A, X and Y are the routine's
; own unless it says.

NMLINE          = 30                   ; OEM.H's lines: the most rows (WIDTH n,30)
TRMLNF          = 10                   ; SCNDRV.ASM's terminators
TRMEOL          = $7F
TRMWRP          = 0
TRMNWP          = 1
TRMNUL          = $80
CHRBKW          = 2                    ; SCNDRV.ASM's control characters
CHRCLE          = 5
CHRFDW          = 6
CHRBAK          = 8
CHRLNF          = 10
CHRHOM          = 11
CHRERA          = 12
CHRRET          = 13
CHRAPP          = 14
CHRINS          = 18
CHRLDL          = 21
CHRADV          = 28
CHRREG          = 29
CHRUP           = 30
CHRDWN          = 31
CHRDEL          = 127
CHREDT          = 1

; --- The IDE's hook (OODOS.ASM IDEFIL; docs/basic-ide.md, section 2) ---------------------------
; How a run under -I: ended: its block's byte 3, and its exit code. OODOS.ASM's IDEWHY holds it, set where it is
; known (GWMAIN.ASM NOTRAP and BRKMSG, BIMISC.ASM STOP, GWMAIN.ASM ERRFIN); IW_END if none was.
IW_END          = 0                    ; the program's end, END or SYSTEM
IW_ERROR        = 1                    ; an error ON ERROR didn't trap
IW_BREAK        = 2                    ; ^C
IW_STOP         = 3                    ; STOP
IW_NOLOAD       = 4                    ; the program named on the command line not loaded

; --- Macros several files use -----------------------------------------------------------------

; OSB fn, blk: OS_CALL fn, A a block in the far RAM, Y its bank (OSX: C and OSR the call's). 8 bits.
.macro  OSB     fn, blk
                LDA     #<fn
                STA     OSF
                LDA     #>fn
                STA     OSF+1
                LDA     #<blk
                STA     OSA
                LDA     #>blk
                STA     OSA+1
                LDA     #^blk
                STA     OSY
                STZ     OSY+1
                JSR     A_OSX
.endmacro

; OSV fn: OS_CALL fn, A OSA (the caller's), Y 0. 8 bits.
.macro  OSV     fn
                LDA     #<fn
                STA     OSF
                LDA     #>fn
                STA     OSF+1
                STZ     OSY
                STZ     OSY+1
                JSR     A_OSX
.endmacro

; BXDX = a single constant: LDBX lo, mid, sign|high, exponent.
.macro  LDBX    b0, b1, b2, b3
                LDA     #b0
                STA     RDL
                LDA     #b1
                STA     RDH
                LDA     #b2
                STA     RBL
                LDA     #b3
                STA     RBH
.endmacro

; PUSHB, POPF: BXDX onto the BASIC stack; the top of it into the FAC.
.macro  PUSHB
                LDX     #RDL
                LDA     #4
                JSR     SPUSH
.endmacro

.macro  POPF
                LDX     #FACLO
                LDA     #4
                JSR     SPOP
.endmacro

.macro  MOVW    dst, src
                LDA     src
                STA     dst
                LDA     src + 1
                STA     dst + 1
.endmacro

.macro  PSHW    zp
                LDA     zp + 1
                PHA
                LDA     zp
                PHA
.endmacro

.macro  PULW    zp
                PLA
                STA     zp
                PLA
                STA     zp + 1
.endmacro
