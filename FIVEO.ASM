; FIVEO.ASM @@HEADER@@ pieces: p3/fiveo.s, p4/fiveo.s, p4/gio86.s, p8/chain.s, p8/far4.s(own), p8/fiveo.s, res/fiveo.s

.include "OOBASIC.INC"

.export CHAIN, CHNRET, HLRUN, LOADS, SAVFRE, SKPNAM, WEND, WHILE, WRITE
.import BLTUC, CHNENT, CHRGTR, CMPFBP, CRDO, DATA, DEL, DEPTR, DSCTMP, EDTMAI, ERROR, ERSFIN, EVAL, FCERR
.import FILGET, FINPRT, FNDLIN, FORADV, FORSSP, FOUT, FRMEVL, FRQINT, GARBA2, GETYP, LDFLG, LINKER, LOADP
.import LOADP2, MAIN, NEWSTT, NOARYS, NXTLIN, OKGETM, OMERR, OPTVAL, OUTDO, PRGFLI, PTRGTN, PTRGTR, READY
.import RESTORE, RUNC, SCNLIN, SCRTCH, SNERR, STRCPY, STRLIT, STRPRT, SUBFLG, SYNCHR, TOPS, USERR, VSIGN
.import WNDSCN

ERRWE           = 30                   ; WEND without WHILE
FORSIZ          = 20
WHLSIZ          = 8

.code

;@@ p4/fiveo.s
; What block P4 keeps of FIVEO.ASM's CHAIN (hw/oodos.md, "The plan, phase 7":
; 7c; F3's M4 moved CHAIN itself, CHAINP to CHNRET, to the home block's
; p8/chain.s, which reaches these by far calls):
;
;   CHNSTP          step 6's way on (FIVEO.ASM's NTMDLT): BX, the old FRETOP,
;                   kept in SAVFRE; then X 0, CHAIN MERGE's (OKGETM), or X 1,
;                   CHNENT; X back as it came, for the stub
;   SAVFGT          step 7's (CHNRET's): BX SAVFRE
;   CHAINR, CHNRTR  CHAINP's and CHNRET's jump table slots, retired (an
;                   RTS), so P4's later entries keep their places
;
; SAVFRE stays in P4's RAM because XFRSTR (p4/gio86.s) moves it with the
; string space when a FIELD buffer is taken or given back, as the source's
; does. PRGFLI, CHNSTP and SAVFGT are P4's last entries (p4/scnedt.s).
;@@

CHNSTP:         LDA     RBL            ; SAVFRE: the old FRETOP
                STA     SAVFRE
                LDA     RBH
                STA     SAVFRE+1
                CPX     #0             ; MERGE?
                BNE     :+
                JSR     OKGETM
                LDX     #0
                RTS
:               JSR     CHNENT
                LDX     #1
                RTS

SAVFGT:         LDA     SAVFRE
                STA     RBL
                LDA     SAVFRE+1
                STA     RBH
                RTS

;@@ p8/far4.s
; P4's statements' stubs, in the home block (the project's own; 7c's file
; layer, hw/oodos.md, "The plan, phase 7"). Each statement of block P4 that
; STMDSP or STMDSX names (p8/home.s) is reached through a stub here, a far
; call to its banked routine and back to NEWSTT, as p8/far3.s's are. FARCALL
; keeps A and the flags both ways, so the banked routine starts with
; CHRGTR's character and flags, as the statement would.
;
;   OPEN      OPEN mode, [#]n, name[, len] and OPEN name [FOR mode] AS [#]n
;             [LEN = len] (p4/gio86.s OPEN)
;   CLOSE     CLOSE [[#]n[, [#]n ...]] (p4/gio86.s CLOSE)
;   RESET     RESET (p4/giodsk.s RESET)
;   LOADS     LOAD name[,R] (DSKCOM.ASM's LOAD and LRUN3, p4/dskcom.s LOADP
;             and LOADP2)
;   HLRUN     RUN name[,R] and a program named on the command line, from
;             the resident LRUN (res/far4.s): a home block entry, S set back
;             to HOMSTK first, as for HREADY; LOAD with its flag 1
;   MERGES    MERGE name (DSKCOM.ASM's MERGE, p4/dskcom.s MERGEP)
;   SAVES     SAVE name[,A|,P] (DSKCOM.ASM's SAVE, p4/dskcom.s SAVEP)
;   FILES     FILES [name] (p4/giodsk.s FILESP)
;   KILL      KILL name (p4/giodsk.s KILL)
;   NAME      NAME old AS new (p4/giodsk.s NAME)
;   CHDIR     CHDIR, MKDIR, RMDIR path: the directory hook, X which of the
;   MKDIR     three (p4/oem.s DIRHK; OO-1: words the 1983 table hasn't,
;   RMDIR     p2/ibmres.s)
;   FIELD     FIELD [#]n, w AS v$, ... (p4/dskcom.s FIELD)
;   LSET      LSET, RSET v$ = s$ (p4/dskcom.s LSET, RSET)
;   RSET
;   PUT       PUT, GET [#]n[, record] (p4/gwsts.s PUTP, GETP); a graphics
;   GET       PUT or GET, P5's GPUTG (7e3)
;   BSAVE     BSAVE name, offset, length and BLOAD name[, offset] (7c's
;   BLOAD     tail): BPARMS here, then p4/gio86.s BSAVEP and BLOADP
;   CHAIN     CHAIN [MERGE] name[, [line][, ALL][, DELETE range]]
;             (FIVEO.ASM's CHAIN, p8/chain.s CHAINP, by JSR since F3's M4;
;             its end, CHNRET, from LDBIN here and from MAIN, p8/gwmain.s)
;
; LOAD, RUN name and MERGE end in the main loop, as the 8086's do: from the
; home block, never from P4. P4 opens file 0 and reads it, and returns what
; comes next: SCRTCH (which resets both stacks) between LOADP and LOADP2,
; then MAIN (a text file: its lines are read as typed, p8/gwmain.s MAIN),
; RUNC and READY or NEWSTT (a tokenised one, BINLOD's end), or SCRTCH and
; Out of memory (OUTLOD). MERGE's MAIN drops NEWSTT's return first, as
; its POP CX does (EDTMAI). SAVE returns, or (",A") goes to LIST, which
; lists to file 0; READY then closes it (FINPRT). CHAIN too: CHAINP (the
; home block's p8/chain.s since F3's M4, its file opened and its load begun
; by P4) does its steps 1-5 and returns which way step 6 goes, CHAIN MERGE's
; MAIN (OKGETM's: NEWSTT's return dropped first, as MERGE's) or CHNENT's
; SCRTCH and file read, LOAD's (CHNSCR); at the load's end CHNRET moves the
; variables back and sets TXTPTR, and NEWSTT runs the program from here (the 8086's
; JMP NEWSTT in CHNRET). None leaves a far call's frame behind: each far
; call has returned before the stub goes on.
;@@

; HLRUN: TOPS, STKINI's stack top, as HREADY sets it (LRUN set S back to
; HOMSTK), then LRUN2's flag 1: the files closed, the program run.
HLRUN:          TSX
                STX     TOPS
                LDX     #1
                BRA     LRUN3

; LOAD: the flag 0, the files closed, not run. LRUN3 (DSKCOM.ASM 300): the
; name and ",R" (P4, which opens file 0 and sets RUNFLG and NLONLY:
; NOTRN1's), then SCRTCH (NOTRN1's: the program, the variables and the
; files gone, but what NLONLY keeps), the ^C fix (NOTINI: start-up's line,
; 65534, made direct), and the file read (P4's LOADP2, X what comes next).
LOADS:          LDX     #0
LRUN3:          JSR     LOADP
CHNSCR:         JSR     SCRTCH         ; (CHAIN's CHNENT comes here)
                LDA     CURLIN+1       ; 65534?
                INC     A
                BNE     NOTINI
                LDA     CURLIN
                CMP     #<65534
                BNE     NOTINI
                INC     CURLIN         ; direct
NOTINI:         JSR     LOADP2         ; X: 0 MAIN, 1 loaded (A RUNFLG), 2 too big
                CPX     #1
                BEQ     LDBIN
                BCS     OUTLOD
                JMP     MAIN

OUTLOD:         JSR     SCRTCH         ; DSKCOM.ASM 426
                JMP     OMERR

; BINLOD's end (DSKCOM.ASM 396): the variables cleared, every file may be
; closed again, file 0 closed (FINPRT), then READY, or NEWSTT for RUN or ,R.
LDBIN:          STA     LDFLG          ; (not on the stack: RUNC's STKINI resets it)
                JSR     RUNC
                LDA     CHNFLG         ; a CHAIN (DSKCOM.ASM 401): CHNRET
                BEQ     :+
                JSR     CHNRET
                JMP     NEWSTT
:               STZ     NLONLY
                JSR     FINPRT
                LDA     LDFLG
                BNE     :+
                JMP     READY
:               JMP     NEWSTT

; CHAIN: CHAINP (p8/chain.s), X what comes next: 0 CHAIN MERGE's MAIN (OKGETM; the
; 8086's CHAIN leaves NEWSTT's return, which MAIN never takes: dropped here,
; as MERGE's), else CHNENT's way, LOAD's from its SCRTCH on.
CHAIN:          JSR     CHAINP
                CPX     #0
                BNE     CHNSCR
                JMP     EDTMAI

;@@ p8/fiveo.s
; FIVEO.ASM's WHILE and WEND, translated, in the home block, P8 (hw/oodos.md, "The plan,
; phase 7"). (FIVEO.ASM's CALL, CHAIN, COMMON and WRITE are later
; sub-phases'.)
;
;   WHILE    its WEND found (WNDSCN), any entry of this same WHILE dropped
;            with everything above it, the entry made, the formula tried
;   WEND     the WHILE's entry found, its formula tried again
;   FNDWND   the WHILE entry whose WEND is at DX, past any FOR
;
; The entry is on the BASIC stack (p8/gwmain.s has its layout). The 8086
; pushes it a word at a time and the token last, only if the formula is
; true; here its room is taken at once and the token written last. Both
; leave SAVSTK as the 8086 does, and NEWSTT's return on the 6502's stack.
;@@

; WHILE (FIVEO.ASM 59): TXTPTR at the formula.
WHILE:          LDA     TXTPTR         ; ENDFOR: the formula's text
                STA     WHLTXT
                LDA     TXTPTR+1
                STA     WHLTXT+1
                JSR     WNDSCN         ; to the WEND, or WHILE without WEND
                JSR     CHRGTR         ; the text after it
                LDA     TXTPTR
                STA     RDL
                LDA     TXTPTR+1
                STA     RDH
                JSR     FNDWND         ; this WHILE's entry already?
                BCC     WNOTOL
                LDA     #WHLSIZ        ; it and everything above it go
                JSR     FORADV
                JSR     FORSSP
WNOTOL:         SEC                    ; the entry: CURLIN, the formula, the WEND
                LDA     SSP
                SBC     #WHLSIZ
                STA     SSP
                STA     FORPTR
                LDA     SSP+1
                SBC     #0
                STA     SSP+1
                STA     FORPTR+1
                LDY     #6
                LDA     CURLIN
                STA     (FORPTR),Y
                INY
                LDA     CURLIN+1
                STA     (FORPTR),Y
                LDY     #4
                LDA     WHLTXT
                STA     (FORPTR),Y
                INY
                LDA     WHLTXT+1
                STA     (FORPTR),Y
                LDY     #2
                LDA     RDL
                STA     (FORPTR),Y
                INY
                LDA     RDH
                STA     (FORPTR),Y
                LDA     WHLTXT         ; the formula
                STA     TXTPTR
                LDA     WHLTXT+1
                STA     TXTPTR+1
                BRA     FNWEND

; WEND (FIVEO.ASM 84): nothing may follow it. The entry whose WEND this is,
; or WEND without WHILE; NXTLIN keeps WEND's line, CURLIN the WHILE's.
WEND:           BEQ     :+
                JMP     SNERR
:               LDA     TXTPTR
                STA     RDL
                LDA     TXTPTR+1
                STA     RDH
                JSR     FNDWND
                BCS     :+
                LDA     #ERRWE
                JMP     ERROR
:               LDA     FORPTR         ; SSP at it; SAVSTK past its token, as
                STA     SSP            ; the 8086 leaves it
                LDA     FORPTR+1
                STA     SSP+1
                CLC
                LDA     FORPTR
                ADC     #2
                STA     SAVSTK+1
                LDA     FORPTR+1
                ADC     #0
                STA     SAVSTK+2
                LDA     CURLIN
                STA     NXTLIN
                LDA     CURLIN+1
                STA     NXTLIN+1
                LDY     #6             ; the WHILE's line, for errors
                LDA     (FORPTR),Y
                STA     CURLIN
                INY
                LDA     (FORPTR),Y
                STA     CURLIN+1
                LDY     #4             ; and its formula
                LDA     (FORPTR),Y
                STA     TXTPTR
                INY
                LDA     (FORPTR),Y
                STA     TXTPTR+1
; FNWEND: true, the token put in (the entry whole) and on after the formula;
; false, the entry dropped and on after the WEND, in its line.
FNWEND:         JSR     FRMEVL
                JSR     VSIGN
                BEQ     FLSWHL
                LDY     #1
                LDA     #WHILE_TK
                STA     (FORPTR),Y
                RTS                    ; NEWSTT

FLSWHL:         LDA     NXTLIN
                STA     CURLIN
                LDA     NXTLIN+1
                STA     CURLIN+1
                LDY     #2
                LDA     (FORPTR),Y
                STA     TXTPTR
                INY
                LDA     (FORPTR),Y
                STA     TXTPTR+1
                CLC
                LDA     FORPTR
                ADC     #WHLSIZ
                STA     SSP
                LDA     FORPTR+1
                ADC     #0
                STA     SSP+1
                RTS                    ; NEWSTT

; FNDWND (FIVEO.ASM 131): C set and FORPTR at the WHILE entry whose WEND
; text is DX, past any FOR entries; C clear at anything else.
FNDWND:         LDA     SSP
                STA     FORPTR
                LDA     SSP+1
                STA     FORPTR+1
FNDWN2:         LDY     #1
                LDA     (FORPTR),Y
                CMP     #FOR_TK
                BNE     FNDWN3
                LDA     #FORSIZ
FNDWNX:         JSR     FORADV
                BRA     FNDWN2

FNDWN3:         CMP     #WHILE_TK
                BEQ     :+
                CLC
                RTS
:               INY                    ; the same WEND?
                LDA     (FORPTR),Y
                CMP     RDL
                BNE     @no
                INY
                LDA     (FORPTR),Y
                CMP     RDH
                BNE     @no
                SEC
                RTS
@no:            LDA     #WHLSIZ
                BRA     FNDWNX

;@@ p8/chain.s
; FIVEO.ASM's CHAIN, translated, in the home block, P8 (hw/oodos.md, "The
; plan, phase 7": 7c; moved whole from P4 at F3's M4), beside its stubs
; (p8/far4.s CHAIN and LDBIN, p8/gwmain.s MAIN's LDREOF), which call it by
; JSR. The load it ends in is P4's (p4/dskcom.s LOADP2 and OKGETM), reached
; by far calls to P4's entries PRGFLI, CHNSTP and SAVFGT (p4/fiveo.s):
;
;   CHAINP          CHAIN [MERGE] name[, [line][, ALL][, DELETE range]]: the
;                   source's steps 1-5 and its way to step 6 (FIVEO.ASM 216:
;                   CHAIN to NTMDLT): the arguments, file 0 opened; the
;                   COMMON statements' variables marked (NTCHAL to CHKCST);
;                   the rest squeezed out (CLPFIN to DNCMDS, CLPAKP; OO-1, 7g:
;                   with ALL and no MERGE, DEF FN's alone, CLPALL); string
;                   literals copied to the string space (DNCMDA to CAYSTR);
;                   the variables moved up below the strings (DNCCLS), FRETOP
;                   under them; MERGE's DELETE; CHNFLG set; then X 0, MERGE
;                   (P4's CHNSTP: OKGETM; the stub's MAIN reads the file's
;                   lines), or X 1, CHNENT (CHNSTP's too; the stub's SCRTCH
;                   and LOADP2, as LOAD's)
;   CBAKBL          a variable's name marked COMMON (its second byte's bit 7)
;   VARDLS          a variable taken out, the rest moved down
;   CDVARS          a string variable's text copied to the string space if it
;                   is in the program
;   CHNRET          step 7, at the new program's load's end (the binary
;                   load's, the stub's LDBIN; the text one's, INCHR's LDREOF,
;                   by the home block's MAIN): the variables moved back down
;                   after it, OPTION BASE as it was, file 0 closed, DATA from
;                   the start, TXTPTR where the program starts (or the line
;                   given: Undefined line number if it isn't there); the
;                   stub's JMP NEWSTT runs it
;   CMNSRC          (the project's own) NOARYS's search as for PTRGTN
;   SKPNAM          FIVEO.ASM's, a copy of p4/gio86.s's (XFRSTR's there):
;                   CDVARS's and the COMMON scan's, a variable at a time, so
;                   a JSR here rather than a far call
;
; FIVEO.ASM's COMMON is DATA (p8/home.s's STMDSX names it).
;
; SAVFRE, FRETOP before the variables moved up, stays in P4's RAM, since
; P4's XFRSTR moves it with the string space (p4/gio86.s), as the source's
; does: CHNTOP keeps it here from DNCCLS to step 6 (P2's DEL and LINKER run
; between), CHNSTP stores it in P4 and CHNRET fetches it back (SAVFGT).
;
; The far call rule: CHAINP and CHNRET return by RTS, or end in an error;
; the home block's stubs go on to MAIN, SCRTCH and NEWSTT, as the 8086's
; JMP OKGETM, JMP CHNENT and JMP NEWSTT do. What the 8086 keeps on its stack
; here is in this block's RAM: CMNTXT (the text pointer round a COMMON
; variable's searches), CHNCUR (CURLIN while the COMMONs are scanned), CMVAR
; (a variable's start while it is squeezed, an array's elements' start),
; CMTYP (an array's VALTYP), CMDSC (a descriptor copied to). The ALL flag is
; on the 6502's stack, as the 8086's PUSHF. BX, CX and DX are RBL/RBH,
; RCL/RCH and RDL/RDH, as elsewhere.
;@@

; --- CHAIN (FIVEO.ASM 216) ----------------------------------------------------------------

; CHAINP: step 1, the arguments. No MERGE, no DELETE; OPTION BASE kept
; (TOPTFG, TOPTVL: CLEARC resets it, CHNRET puts it back). MERGE first sets
; MRGFLG; then the name: file 0 opened for input (PRGFLI). No line (0) unless
; one is given; after it, ALL (letters, not a word), DELETE, or both, ALL
; first. DELETE's range (SCNLIN, P2's: the first line in CX, the last number
; in LSTMAX) is checked as DELETE checks it, its line pointers back to
; numbers (DEPTR) first: the last line must be there, and after the first,
; else Illegal function call; CMSPTR its first line, CMEPTR the line after
; it. The text after the range isn't looked at (the 8086's BX is lost to
; FNDLIN there). With ALL, the COMMON scan and the squeeze are passed over
; (DNCMDA).
CHAINP:         STZ     MRGFLG         ; no MERGE
                STZ     MDLFLG         ; nor MERGE's DELETE
                STZ     CHALL          ; (7g) nor ALL's squeeze
                LDA     OPTFLG         ; OPTION BASE saved
                STA     TOPTFG
                LDA     OPTVAL
                STA     TOPTVL
                LDA     (TXTPTR)       ; MERGE?
                CMP     #MERGE_TK
                BNE     NTCHNM
                STA     MRGFLG
                INCW    TXTPTR
NTCHNM:         DECW    TXTPTR         ; the name, again
                JSR     CHRGTR
                JSR     PRGFLI         ; evaluated, and file 0 opened (P4's)
                STZ     CHNLIN         ; no CHAIN line
                STZ     CHNLIN+1
                DECW    TXTPTR
                JSR     CHRGTR
                BNE     :+
                JMP     NTCHAL         ; nothing more
:               JSR     SYNCHR
                .byte   ','
                CMP     #','           ; no line (",,ALL")
                BEQ     NTLINF
                JSR     FRMEVL         ; the line
                JSR     FRQINT         ; BX: it, an integer
                LDA     RBL
                STA     CHNLIN
                LDA     RBH
                STA     CHNLIN+1
                DECW    TXTPTR
                JSR     CHRGTR
                JEQ     NTCHAL         ; no ALL: the COMMONs
NTLINF:         JSR     SYNCHR
                .byte   ','
                CMP     #DELETE_TK
                BEQ     CHMWDL         ; DELETE (Z set: no ALL)
                JSR     SYNCHR
                .byte   'A'
                JSR     SYNCHR
                .byte   'L'
                JSR     SYNCHR
                .byte   'L'
                BNE     :+
                LDA     MRGFLG         ; ALL alone: step 4 (MERGE's), or
                BNE     @a             ; (OO-1, 7g's G6) the squeeze with
                DEC     CHALL          ; every variable kept but DEF FN's
                JMP     CLPALL
@a:             JMP     DNCMDA
:               JSR     SYNCHR
                .byte   ','
                CMP     #DELETE_TK     ; then DELETE
                BEQ     :+
                JMP     SNERR
:               ORA     #0             ; Z clear: ALL
CHMWDL:         PHP                    ; the ALL flag
                STA     MDLFLG         ; MERGE with DELETE
                JSR     CHRGTR
                JSR     SCNLIN         ; RCL: the first line; LSTMAX the last
                LDA     RCH            ; (PUSH CX round DEPTR)
                PHA
                LDA     RCL
                PHA
                JSR     DEPTR          ; line pointers back to numbers
                PLA
                STA     RCL
                STA     CMSPTR         ; the first line
                PLA
                STA     RCH
                STA     CMSPTR+1
                LDA     LSTMAX         ; DX: the last line's number
                STA     RDL
                LDA     LSTMAX+1
                STA     RDH
                JSR     FNDLIN         ; it must be there (C set)
                BCC     FCERRG
                LDA     PTR2           ; the line after it
                STA     CMEPTR
                LDA     PTR2+1
                STA     CMEPTR+1
                LDA     CMSPTR         ; the first before it
                CMP     PTR2
                LDA     CMSPTR+1
                SBC     PTR2+1
                BCC     :+
FCERRG:         JMP     FCERR
:               PLP                    ; ALL?
                BEQ     NTCHAL
                JMP     DNCMDA

; NTCHAL: step 2, the COMMONs. CURLIN kept (CHNCUR) while each line's number
; is put there, for an error's message. Each statement of each line: a
; COMMON ($FE COMMON_XS) is read, any other skipped (DATA). In a COMMON,
; each name: an array (SUBFLG 1: ERSFIN's search, with no subscripts) or,
; failing that, one already COMMON (its second byte's bit 7 set: ERSFIN
; again), if a "(" follows; else a simple variable (PTRGTN), or one already
; COMMON (NOARYS, as for PTRGTN: CMNSRC). One found is marked COMMON
; (CBAKBL); one not there, or an array not there, is passed over. An
; array's "(" may hold a number (the compiler's dimension count, evaluated
; and dropped: Illegal function call if a string) before its ")"; a comma
; goes on to the next name.
NTCHAL:         LDA     CURLIN         ; PUSH CURLIN
                STA     CHNCUR
                LDA     CURLIN+1
                STA     CHNCUR+1
                LDA     TXTTAB         ; from the program's start
                STA     TXTPTR
                LDA     TXTTAB+1
                STA     TXTPTR+1
                DECW    TXTPTR
CLPSC1:         INCW    TXTPTR         ; the next line's link
CLPSCN:         LDA     (TXTPTR)
                INCW    TXTPTR
                ORA     (TXTPTR)       ; the program's end?
                BNE     :+
                JMP     CLPFIN
:               INCW    TXTPTR
                LDA     (TXTPTR)       ; its number, CURLIN for errors
                STA     CURLIN
                LDY     #1
                LDA     (TXTPTR),Y
                STA     CURLIN+1
                INCW    TXTPTR
CSTSCN:         JSR     CHRGTR         ; a statement's first byte
AFTCOM:         CMP     #0
                BEQ     CLPSC1         ; the line's end
                CMP     #':'
                BEQ     CSTSCN
                CMP     #$FE           ; COMMON is an extended statement
                BNE     NOCOMM
                INCW    TXTPTR
                LDA     (TXTPTR)
                CMP     #COMMON_XS
                BEQ     DOCOMM
                DECW    TXTPTR
NOCOMM:         JSR     CHRGTR         ; not one: skipped
                JSR     DATA
                DECW    TXTPTR         ; its terminator, again
                BRA     CSTSCN

DOCOMM:         JSR     CHRGTR         ; past COMMON
                BEQ     AFTCOM
NXTCOM:         LDA     TXTPTR         ; PUSH BX: the name's start
                STA     CMNTXT
                LDA     TXTPTR+1
                STA     CMNTXT+1
                LDA     #1             ; an array, by ERASE's search
                STA     SUBFLG
                JSR     PTRGTN
                BEQ     FNDAAY         ; found
                LDA     RCH            ; one already COMMON?
                ORA     #$80
                STA     RCH
                JSR     ERSFIN
                STZ     SUBFLG         ; (the flags kept)
                BNE     NTFN2T         ; no
                LDA     (TXTPTR)       ; it is, if "(" follows
                CMP     #'('
                BNE     SCNSMP
                BRA     COMADY         ; already COMMON

NTFN2T:         LDA     (TXTPTR)
                CMP     #'('           ; an array not there: passed over
                BEQ     SKPCOM
SCNSMP:         LDA     CMNTXT         ; the name again: a simple variable
                STA     TXTPTR
                LDA     CMNTXT+1
                STA     TXTPTR+1
                JSR     PTRGTN         ; PTR 0: not there
                LDA     PTR
                ORA     PTR+1
                BNE     COMFNS
                LDA     RCH            ; one already COMMON?
                ORA     #$80
                STA     RCH
                JSR     CMNSRC
COMPT2:         LDA     PTR
                ORA     PTR+1
                BEQ     SKPCOM         ; not there: passed over
COMFNS:         LDA     PTR            ; CX: at its value
                STA     RCL
                LDA     PTR+1
                STA     RCH
                JSR     CBAKBL         ; marked
                BRA     BCKUCM

; FNDAAY: an array found (BX at its dimension count, the 8086's CX). If no
; "(" follows, a simple variable is sought instead. BAKCOM: back past the
; size to the name, which is marked. BCKUCM: the text pointer (after the
; name: TXTPTR, kept); SKPCOM: what follows it. ")" or a number and ")"
; (COMADY); ","; or the statement's end.
FNDAAY:         STZ     SUBFLG
                LDA     (TXTPTR)       ; really an array?
                CMP     #'('
                BNE     SCNSMP
BAKCOM:         SEC                    ; CX: the size's first byte
                LDA     RBL
                SBC     #2
                STA     RCL
                LDA     RBH
                SBC     #0
                STA     RCH
                JSR     CBAKBL
BCKUCM:
SKPCOM:         DECW    TXTPTR         ; the terminator, again
                JSR     CHRGTR
                BNE     :+
                JMP     AFTCOM         ; the COMMON's end
:               CMP     #'('
                BNE     CHKCST
COMADY:         LDA     TXTPTR         ; PUSH BX: at the "("
                STA     CMNTXT
                LDA     TXTPTR+1
                STA     CMNTXT+1
                JSR     CHRGTR
                CMP     #')'
                BEQ     COMRPN         ; "()"
                LDA     CMNTXT         ; POP BX
                STA     TXTPTR
                LDA     CMNTXT+1
                STA     TXTPTR+1
                JSR     EVAL           ; a dimension count (the compiler's)
                JSR     GETYP
                BNE     COMRP1
                JMP     FCERR          ; not a string

COMRPN:                                ; (POP DX: dropped)
COMRP1:         JSR     SYNCHR
                .byte   ')'
                BNE     CHKCST
                JMP     AFTCOM

CHKCST:         JSR     SYNCHR
                .byte   ','
                JMP     NXTCOM

; CBAKBL (FIVEO.ASM 383): CX at a variable's value (or an array's size, +2):
; back over the name's extra characters (bit 7 set) to its count, and the
; second character before it marked COMMON (bit 7). LPBKNC its loop.
CBAKBL:         DECW    RCL            ; the name's last byte
LPBKNC:         LDA     (RCL)
                PHA
                DECW    RCL
                PLA
                BMI     LPBKNC         ; an extra character
                LDA     (RCL)          ; CX: the second character
                ORA     #$80
                STA     (RCL)
                RTS

; CMNSRC (the project's own): the 8086 pushes PTRGTR's address and jumps
; to NOARYS, so the search returns as PTRGTN's does: PTR 0, nothing made,
; if the variable isn't there (SMKVAR's test of its caller).
CMNSRC:         PUSHRET PTRGTR
                JMP     NOARYS

; --- Step 3: the rest squeezed out (FIVEO.ASM 438) ----------------------------------------

; CLPFIN: CURLIN back. Each simple variable, VARTAB to ARYTAB: its COMMON
; bit cleared; kept if it was set, else taken out (VARDLS), ARYTAB down by
; its size. Then each array to STREND (DNCMDS, CLPAKP), the same.
;
; OO-1 (7g's G6; the manual's p. 22, note 3: without MERGE, CHAIN doesn't
; keep DEF FN's functions): CHAIN ... ALL without MERGE comes in at CLPALL
; with CHALL set, and each simple variable is kept but a function's (its
; name's first byte's bit 7, GETFNM's), whose text is the old program's; the
; arrays all kept, as before. The source passes ALL's functions on, pointing
; into the text the new program has replaced.
CLPFIN:         LDA     CHNCUR         ; POP BX: CURLIN
                STA     CURLIN
                LDA     CHNCUR+1
                STA     CURLIN+1
CLPALL:         LDA     ARYTAB         ; DX: the simple variables' end
                STA     RDL
                LDA     ARYTAB+1
                STA     RDH
                LDA     VARTAB         ; BX: their start
                STA     RBL
                LDA     VARTAB+1
                STA     RBH
CLPSLP:         LDA     RBL            ; done?
                CMP     RDL
                BNE     :+
                LDA     RBH
                CMP     RDH
                BNE     :+
                BIT     CHALL          ; (7g) ALL: every array kept
                BMI     @all
                JMP     DNCMDS
@all:           JMP     DNCMDA
:               LDA     RBL            ; PUSH BX: where it is
                STA     CMVAR
                LDA     RBH
                STA     CMVAR+1
                LDY     #2             ; the COMMON bit
                LDA     (RBL),Y
                PHP
                AND     #$7F
                STA     (RBL),Y
                INY                    ; past it: the name's rest, VALTYP bytes
                LDA     (RBL),Y
                SEC
                ADC     #3
                CLC
                ADC     (RBL)
                CLC
                ADC     RBL
                STA     RBL
                BCC     :+
                INC     RBH
:               PLP
                BMI     CLPSLP         ; COMMON: kept
                LDA     CMVAR          ; CX: where it starts
                STA     RCL
                LDA     CMVAR+1
                STA     RCH
                BIT     CHALL          ; (7g) ALL: kept, but a function
                BPL     :+
                LDY     #1
                LDA     (RCL),Y
                BPL     CLPSLP
:               JSR     VARDLS
                CLC                    ; ARYTAB by DX (negative)
                LDA     ARYTAB
                ADC     RDL
                STA     ARYTAB
                STA     RDL
                LDA     ARYTAB+1
                ADC     RDH
                STA     ARYTAB+1
                STA     RDH
                LDA     CMVAR          ; POP BX: the next is here now
                STA     RBL
                LDA     CMVAR+1
                STA     RBH
                BRA     CLPSLP

; VARDLS (470): the variable from CX to BX taken out: the bytes from BX (DX)
; to STREND (BX) moved down to CX (DLSVLP: STREND's own byte too, as the
; 8086's). DX returns the new place less the old (negative), STREND and BX
; the new STREND.
VARDLS:         LDA     RBL            ; DX: the variable's end
                STA     RDL
                LDA     RBH
                STA     RDH
VARDL1:
DLSVLP:         LDA     (RDL)
                STA     (RCL)
                LDA     RDL            ; STREND's byte moved?
                CMP     STREND
                BNE     :+
                LDA     RDH
                CMP     STREND+1
                BEQ     @d
:               INCW    RDL
                INCW    RCL
                BRA     DLSVLP
@d:             SEC                    ; DX: the new STREND less the old
                LDA     RCL
                SBC     STREND
                STA     RDL
                LDA     RCH
                SBC     STREND+1
                STA     RDH
                LDA     RCL            ; CX: the new STREND
                STA     STREND
                STA     RBL
                LDA     RCH
                STA     STREND+1
                STA     RBH
                RTS

; DNCMDS, CLPAKP: the arrays, to STREND: an array's size is past its name.
DNCMDS:         LDA     STREND         ; DX: the search's end
                STA     RDL
                LDA     STREND+1
                STA     RDH
CLPAKP:         LDA     RBL            ; done?
                CMP     RDL
                BNE     :+
                LDA     RBH
                CMP     RDH
                BEQ     DNCMDA
:               LDA     RBL            ; PUSH BX
                STA     CMVAR
                LDA     RBH
                STA     CMVAR+1
                LDY     #2             ; the COMMON bit
                LDA     (RBL),Y
                PHP
                AND     #$7F
                STA     (RBL),Y
                INY                    ; the size, past the name
                LDA     (RBL),Y
                CLC
                ADC     #4
                TAY
                LDA     (RBL),Y        ; CX: the size
                STA     RCL
                INY
                LDA     (RBL),Y
                STA     RCH
                INY                    ; BX: past the size, then past the array
                TYA
                CLC
                ADC     RBL
                STA     RBL
                BCC     :+
                INC     RBH
:               CLC
                LDA     RBL
                ADC     RCL
                STA     RBL
                LDA     RBH
                ADC     RCH
                STA     RBH
                PLP
                BMI     CLPAKP         ; COMMON: kept
                LDA     CMVAR          ; CX: its start
                STA     RCL
                LDA     CMVAR+1
                STA     RCH
                JSR     VARDLS
                LDA     RBL            ; DX: the new STREND
                STA     RDL
                LDA     RBH
                STA     RDH
                LDA     CMVAR          ; POP BX
                STA     RBL
                LDA     CMVAR+1
                STA     RBH
                BRA     CLPAKP

; --- Step 4: literals copied to the string space (FIVEO.ASM 526) -----------------------------

; DNCMDA: each string variable (CSVAR) and each string array's element
; (CAYVAR, CAYSTR) whose text is in the program is given a copy in the
; string space (CDVARS), as the program is about to go.
DNCMDA:         LDA     VARTAB         ; the simple strings
                STA     RBL
                LDA     VARTAB+1
                STA     RBH
CSVAR:          LDA     RBL            ; to ARYTAB
                CMP     ARYTAB
                BNE     :+
                LDA     RBH
                CMP     ARYTAB+1
                BEQ     CAYVAR
:               JSR     SKPNAM2        ; A: VALTYP; Z a string
                BNE     CSKPVA
                JSR     CDVARS         ; (past the descriptor)
                LDA     #0
CSKPVA:         CLC                    ; past its value
                ADC     RBL
                STA     RBL
                BCC     CSVAR
                INC     RBH
                BRA     CSVAR

CAYVA2:
CAYVAR:         LDA     RBL            ; the arrays, to STREND
                CMP     STREND
                BNE     :+
                LDA     RBH
                CMP     STREND+1
                BNE     :+
                JMP     DNCCLS
:               JSR     SKPNAM2        ; BX at its size
                STA     CMTYP          ; PUSH AX: VALTYP
                LDA     (RBL)          ; CX: the size
                STA     RCL
                LDY     #1
                LDA     (RBL),Y
                STA     RCH
                CLC                    ; BX past it, at the dimension count
                LDA     RBL
                ADC     #2
                STA     RBL
                STA     CMVAR          ; PUSH BX
                LDA     RBH
                ADC     #0
                STA     RBH
                STA     CMVAR+1
                CLC                    ; past the array
                LDA     RBL
                ADC     RCL
                STA     RBL
                LDA     RBH
                ADC     RCH
                STA     RBH
                LDA     CMTYP          ; a string array?
                CMP     #VT_STR
                BNE     CAYVA2         ; no: the next
                LDA     RBL            ; TEMP3: its end
                STA     TEMP3
                LDA     RBH
                STA     TEMP3+1
                LDA     CMVAR          ; POP BX: its start
                STA     RBL
                LDA     CMVAR+1
                STA     RBH
                LDA     (RBL)          ; past the dimensions: 2 each, and the count
                STA     T0
                STZ     T1
                ASL     T0
                ROL     T1
                SEC
                LDA     RBL
                ADC     T0
                STA     RBL
                LDA     RBH
                ADC     T1
                STA     RBH
CAYSTR:         LDA     RBL            ; the array's end?
                CMP     TEMP3
                BNE     :+
                LDA     RBH
                CMP     TEMP3+1
                BEQ     CAYVAR
:               JSR     CDVARS
                BRA     CAYSTR

; CDVARS (567): BX at a string's descriptor, BX past it. A null string, or
; one in the string space (above VARTAB), or below the program (TXTTAB and
; under: none here; the 8080's disk buffers), is left; one in the program is
; copied (STRCPY) and the descriptor made the copy's (MOVE1's 3 bytes).
CDVARS:         LDA     (RBL)          ; the length
                STA     T2
                LDY     #1             ; DX: the data
                LDA     (RBL),Y
                STA     RDL
                INY
                LDA     (RBL),Y
                STA     RDH
                CLC
                LDA     RBL
                ADC     #3
                STA     RBL
                BCC     :+
                INC     RBH
:               LDA     T2
                BNE     :+
                RTS                    ; null
:               LDA     VARTAB         ; in the string space?
                CMP     RDL
                LDA     VARTAB+1
                SBC     RDH
                BCS     :+
                RTS
:               LDA     TXTTAB         ; below the program?
                CMP     RDL
                LDA     TXTTAB+1
                SBC     RDH
                BCC     :+
                RTS
:               LDA     RBL            ; PUSH BX: where we are
                PHA
                LDA     RBH
                PHA
                SEC                    ; the descriptor
                LDA     RBL
                SBC     #3
                STA     RBL
                STA     CMDSC
                LDA     RBH
                SBC     #0
                STA     RBH
                STA     CMDSC+1
                JSR     STRCPY         ; DSCTMP: the copy
                LDA     CMDSC          ; MOVE1: DSCTMP to the descriptor
                STA     PTR
                LDA     CMDSC+1
                STA     PTR+1
                LDY     #2
@m:             LDA     DSCTMP,Y
                STA     (PTR),Y
                DEY
                BPL     @m
                PLA                    ; POP BX
                STA     RBH
                PLA
                STA     RBL
                RTS

; --- Step 5: the variables moved up (FIVEO.ASM 600) -----------------------------------------

; DNCCLS: the strings collected (GARBA2), then the variables, VARTAB to
; STREND, moved up to end at FRETOP (BLTUC), and FRETOP put below them;
; TEMP9 the simple variables' length and CHNTOP the old FRETOP (SAVFRE's,
; for CHNRET).
; MERGE's DELETE (MDLFLG) takes its lines out (DEL, P2's, which sets
; VARTAB, ARYTAB and STREND at the program's new end, as the 8086's two
; MOVs after it do: "in case we get error in CHAIN"), and the lines are
; linked again (LINKER). NTMDLT: step 6, CHNFLG set; then P4's CHNSTP, BX
; the old FRETOP (SAVFRE): MERGE's way (OKGETM: its first byte read, the
; file made text; X 0) or CHNENT's (X 1), X back as it went.
DNCCLS:         JSR     GARBA2
                LDA     STREND         ; CX: the last byte
                STA     RCL
                LDA     STREND+1
                STA     RCH
                LDA     VARTAB         ; DX: the first
                STA     RDL
                LDA     VARTAB+1
                STA     RDH
                SEC                    ; TEMP9: the simple variables' length
                LDA     ARYTAB
                SBC     VARTAB
                STA     TEMP9
                LDA     ARYTAB+1
                SBC     VARTAB+1
                STA     TEMP9+1
                LDA     FRETOP         ; BX: where the last goes; SAVFRE's
                STA     RBL
                STA     CHNTOP
                LDA     FRETOP+1
                STA     RBH
                STA     CHNTOP+1
                JSR     BLTUC          ; CX: where the first went
                SEC                    ; FRETOP below it
                LDA     RCL
                SBC     #1
                STA     FRETOP
                LDA     RCH
                SBC     #0
                STA     FRETOP+1
                LDA     MDLFLG         ; MERGE with DELETE?
                BEQ     NTMDLT
                LDA     CMSPTR         ; CX: the first line; BX: the one after
                STA     RCL
                LDA     CMSPTR+1
                STA     RCH
                LDA     CMEPTR
                STA     RBL
                LDA     CMEPTR+1
                STA     RBH
                JSR     DEL            ; (ARYTAB and STREND: DEL's)
                JSR     LINKER
NTMDLT:         LDA     #1             ; the CHAIN flag
                STA     CHNFLG
                LDA     CHNTOP         ; BX: SAVFRE's
                STA     RBL
                LDA     CHNTOP+1
                STA     RBH
                LDX     #0             ; MERGE? X 0, else 1
                LDA     MRGFLG
                BNE     :+
                INX
:               JSR     CHNSTP         ; SAVFRE, then OKGETM or CHNENT (P4's)
                RTS

; SKPNAM (FIVEO.ASM 701; p4/gio86.s's, copied): BX at a variable: A its
; VALTYP, BX past its name (the 8086's IADAHL: the type, two letters, the
; count of the rest, the rest), Z set if it is a string.
SKPNAM2:        LDA     (RBL)
                PHA
                LDY     #3
                LDA     (RBL),Y
                CLC
                ADC     #4
                ADC     RBL
                STA     RBL
                BCC     :+
                INC     RBH
:               PLA
                CMP     #VT_STR
                RTS

; --- Step 7: the variables moved back (FIVEO.ASM 639) ---------------------------------------

; CHNRET: OPTION BASE as it was; no CHAIN, no MERGE now. The variables, from
; FRETOP + 1 to SAVFRE (MVBKVR: its own byte too, as the 8086's), moved
; down to VARTAB, after the new program: ARYTAB at VARTAB + TEMP9, STREND at
; the last byte, FRETOP SAVFRE again (P4's SAVFGT: its value, which P4's
; XFRSTR may have moved). Every file may be closed (NLONLY 0):
; file 0 closed and output to the console (FINPRT); DATA from the start;
; then TXTPTR at TXTTAB - 1, or before CHNLIN's line if one was given: it
; must be there (Undefined line number). The stub goes on at NEWSTT.
CHNRET:         LDA     TOPTVL         ; OPTION BASE back
                STA     OPTVAL
                LDA     TOPTFG
                STA     OPTFLG
                STZ     CHNFLG
                STZ     MRGFLG
                LDA     VARTAB         ; CX: VARTAB
                STA     RCL
                CLC
                ADC     TEMP9          ; ARYTAB: past the simple variables
                STA     ARYTAB
                LDA     VARTAB+1
                STA     RCH
                ADC     TEMP9+1
                STA     ARYTAB+1
                CLC                    ; DX: FRETOP + 1
                LDA     FRETOP
                ADC     #1
                STA     RDL
                LDA     FRETOP+1
                ADC     #0
                STA     RDH
                JSR     SAVFGT         ; BX: the last, SAVFRE (P4's); FRETOP again
                LDA     RBL
                STA     FRETOP
                LDA     RBH
                STA     FRETOP+1
MVBKVR:         LDA     (RDL)
                STA     (RCL)
                LDA     RDL            ; done?
                CMP     RBL
                BNE     :+
                LDA     RDH
                CMP     RBH
                BEQ     @d
:               INCW    RDL
                INCW    RCL
                BRA     MVBKVR
@d:             LDA     RCL            ; STREND: the last byte
                STA     STREND
                LDA     RCH
                STA     STREND+1
                STZ     NLONLY         ; every file may be closed
                JSR     FINPRT         ; file 0 closed, PTRFIL 0
                LDA     #0             ; RESTORE
                JSR     RESTORE
                LDA     TXTTAB         ; BX: before the program
                STA     TXTPTR
                LDA     TXTTAB+1
                STA     TXTPTR+1
                DECW    TXTPTR
                LDA     CHNLIN         ; line 0: from the start
                ORA     CHNLIN+1
                BEQ     @go
                LDA     CHNLIN
                STA     RDL
                LDA     CHNLIN+1
                STA     RDH
                JSR     FNDLIN
                BCS     :+
                JMP     USERR          ; not there
:               LDA     RCL            ; before its line
                STA     TXTPTR
                LDA     RCH
                STA     TXTPTR+1
                DECW    TXTPTR
@go:            RTS

;@@ p4/gio86.s
; GIO86.ASM's file statements, functions and file data blocks, translated, in
; block P4, the file layer (hw/oodos.md, "The plan, phase 7": 7c):
;
;   OPEN           OPEN mode, [#]n, name[, len] and OPEN name [FOR mode] AS
;                   [#]n [LEN = len] (PORLEN, PNRLEN, PRLENC: the length)
;   CLOSE          CLOSE [[#]n[, [#]n ...]]: the files named, or all
;   EOF LOC LOF     the functions, from FILFNP (the resident FILFUN's)
;   POFNUM PRFNUM   [#]n, #n, n: a file number (GETNZB)
;   FILINP FILGET   PRINT #, WRITE #, INPUT #'s file: PTRFIL at its FDB
;   FILSET FILSCN   (FILSCN: the number, its FDB and its mode)
;   GETPTR          VARPTR(#n)'s: file n's FDB (its F_MODE's address)
;   OPNFIL          a file opened (its device's open: DSKOPN, p4/giodsk.s, ...)
;   CLSALP CLSFIL   every file closed, or one
;   INCHR INCHRE    the next byte from PTRFIL's file (INCHR: Input past end at
;   INDSKC INCHSI   its end; the others C set), BAKCHR to back one up
;   NAMSCN PARDEV   a file's name, drive and type to FILNAM
;   INIFDB FDBPTR   an FDB made, or found by its number; FFREE frees one
;   FALLOC XFRSTR   and a random file's FIELD buffer taken from the string
;   UPDSTD SKPNAM   space, or given back, the strings moved (FIVEO.ASM's
;                   SKPNAM)
;   DPUTG           GET and PUT [#]n[, record] of a random file (GWSTS.ASM's
;                   PUT and GET, p4/gwsts.s, come here)
;   PTRDSP SIDSP    the device's function for an FDB (DVPTR's: the disk's
;   TBLDSP CDEVID   DSKDSP, LPTDSP, ...); DEVBIN a device's block input
;   DEVBIN          (LOAD's); CRIFEL UPDPOS, the devices' output's column
;   CRIFEL UPDPOS   and width rules; GIOINP (GIOINI's DOALDV) their start
;   GIOINP
;   PRGFIL NAMBAS   file 0 opened for LOAD, SAVE and MERGE, ".BAS" the type
;   NULOPN          if it has none (7c's LOAD step); NULOPM in a mode (LIST's
;   NULOPM          file, p2/gwlist.s)
;   SCDASC SCDBIN   PTRFIL's file made text, or binary
;   FSTLOD INPBLK   a tokenised program read (the disk's DFSTLD)
;   BSAVEP BLOADP   BSAVE and BLOAD (7c's tail), once the home block has
;   OUT16 INP16     parsed them (BPARMS: p8/far4.s), their header's words
;   BINSAV BINPSV   and one written (OUTBLK: the disk's DEVBOT, each byte
;   OUTBLK DEVBOT   out)
;
; and the project's own (the OO-1's, beside them):
;
;   FILFNP          FILFUN's dispatch (res/far4.s): EOF, LOC, LOF, INPUT$
;   FLUSHP FLUSHR   OUTDO's run (RUNBUF, res/oem.s) to PTRFIL's file, the 8086's
;                   OUTDO and PTRDSP for each byte
;   FINPRP          FINPRT's part (res/oem.s): the run sent, FREFDB's FDB freed
;   SETPTR          PTRFIL set, the run for the old one sent first, and a
;                   file's column (FILPOS, the device's), width (FILWID)
;                   and kind (FILDVC) for the resident core
;   DEVSOT          OUTDO's byte for a device's file (res/oem.s)
;   INCHRI          the console's next key, unechoed (GIOKYB.ASM's: the OEM's)
;   GETDAT          a random file's FIELD buffer's address (FDDAT)
;   PRGFIN          DSKCOM.ASM's: output to the console, file 0 closed, TXTPTR
;                   from TEMP (here for INCHR's NOTCHN, the first to need it)
;
; The FDBs are a table in this block's RAM (FDBTAB), one for each file number
; 0 to NMFILE: OO-1 (V1, route (c)), where the 8086 allocates them in the
; string space as a chain (FALLOC, FFREE, XFRSTR). So a file's FCB and
; record buffer are reached only while P4 is in W3, and the BDOS reads and
; writes a record straight into the buffer at its address here, through the
; W3 block its entry saved. FDBP is the 8086's SI; the pseudo-registers its
; other registers, as elsewhere. The 8086's file numbers may be any of
; 1-255 (its FDBs only take memory); here a number past NMFILE is Bad file
; number, as GW-BASIC's own /F: makes it later (OO-1). A file's device is a
; disk, or one of GIOTBL.ASM's table (p4/giotbl.s: KYBD, SCRN, CONS, LPT1-3,
; COM1-2, the 7c devices step's), each with its functions (SIDSP, TBLDSP); a
; device's file's bytes go to P4 one at a time (DEVSOT), not as runs.
;
; A random file's FIELD buffer (the 8086's FD_DAT, the FDB's last field) is
; in the TPA, as the plan has it (the string functions read a FIELDed string
; there): FALLOC takes it from the top of the string space when the file is
; opened, as the 8086's FALLOC takes the whole FDB, and FFREE gives it back,
; moving the strings (XFRSTR). So it costs no byte until a random file is
; open, and then its LEN. Its address is FDDAT's, by the file's number
; (OO-1: the FDB's own size is kept).
;
; The far call rule: every routine here returns by RTS, or ends in an error
; or a tail call to resident code that returns (FINPRT, MAKINT, PUTNEW).
;@@

; SKPNAM (FIVEO.ASM 701): BX at a variable: A its VALTYP, BX past its name
; (the 8086's IADAHL: the type, two letters, the count of the rest, the
; rest), Z set if it is a string. (CHAIN's COMMON scan has its own copy in
; the home block, p8/chain.s, since F3's M4.)
SKPNAM:         LDA     (RBL)
                PHA
                LDY     #3
                LDA     (RBL),Y
                CLC
                ADC     #4
                ADC     RBL
                STA     RBL
                BCC     :+
                INC     RBH
:               PLA
                CMP     #VT_STR
                RTS

;@@ p3/fiveo.s
; FIVEO.ASM's WRITE, in block P3 (hw/oodos.md, "The plan, phase 7"),
; reached by its resident stub (res/far3.s):
;
;   WRITE    WRITE [list]: the values with commas between them, strings in
;             quotes, numbers as $FOUT gives them without the positive sign's
;             space; then the line's end
;
; WRITE # is a file's (7c): P4's FILGET sets PTRFIL to it, for output, a
; far call made only for a "#" (its first test is here), and OUTDO sends
; the output there. WRTFIN pads a random file's record (P4's CMPFBP). The 8086 keeps the text pointer on
; its stack round $FOUT and STRLIT (which reads at the text pointer); here
; the 6502's stack, as P1's PRINT does.
;@@

; --- WRITE (FIVEO.ASM 723) ---------------------------------------------------------------

WRITE:         CMP     #'#'           ; FILGET's own first test
                BNE     WRTCHR
                LDX     #MD_SQO
                STX     RCL
                JSR     FILGET
; WRTCHR (FIVEO.ASM 728)
WRTCHR:         DECW    TXTPTR
                JSR     CHRGTR
                JEQ     WRTFIN         ; WRITE alone: the line's end
; WRTMLP (FIVEO.ASM 731): a value.
WRTMLP:         JSR     FRMEVL
                LDA     TXTPTR+1       ; the text pointer kept
                PHA
                LDA     TXTPTR
                PHA
                JSR     GETYP
                BEQ     WRTSTR         ; a string
                JSR     FOUT           ; a number: $FOUT's text at FBPTR
                LDA     FBPTR          ; STRLIT reads at TXTPTR
                STA     TXTPTR
                LDA     FBPTR+1
                STA     TXTPTR+1
                JSR     STRLIT         ; the FAC at its descriptor
                LDY     #1             ; DX: the text
                LDA     (FACLO),Y
                STA     RDL
                INY
                LDA     (FACLO),Y
                STA     RDH
                LDA     (RDL)          ; a positive number's space?
                CMP     #' '
                BNE     WRTNEG
                INCW    RDL            ; past it, the length one less
                LDY     #2
                LDA     RDH
                STA     (FACLO),Y
                DEY
                LDA     RDL
                STA     (FACLO),Y
                LDA     (FACLO)
                DEC     A
                STA     (FACLO)
; WRTNEG (FIVEO.ASM 748)
WRTNEG:         JSR     STRPRT
; NXTWRV (FIVEO.ASM 749): a comma or ";" and the next, or the end.
NXTWRV:         PLA
                STA     TXTPTR
                PLA
                STA     TXTPTR+1
                DECW    TXTPTR
                JSR     CHRGTR
                BEQ     WRTFIN
                CMP     #';'
                BEQ     WASEMI
                JSR     SYNCHR
                .byte   ','
                DECW    TXTPTR         ; for the CHRGTR next
; WASEMI (FIVEO.ASM 759): a comma out, whichever it was.
WASEMI:         JSR     CHRGTR
                LDA     #','
                JSR     OUTDO
                BRA     WRTMLP

; WRTSTR (FIVEO.ASM 763): a string, in quotes.
WRTSTR:         LDA     #'"'
                JSR     OUTDO
                JSR     STRPRT
                LDA     #'"'
                JSR     OUTDO
                BRA     NXTWRV

; WRTFIN (FIVEO.ASM 769): a random file's record padded with spaces to two
; bytes from its end, then CR LF and the console again. The test of PTRFIL's
; file (a disk's, random) and CMPFBC are P4's (CMPFBP, a far call, which
; sends OUTDO's run first): C set, BX the spaces. The 8086 counts BX down
; to 0 after each: with none (two bytes left) it goes round 65536 times, so
; the record overflows (FIELD overflow), as in the source.
WRTFIN:         JSR     CMPFBP
                BCC     NTRNDW
NXTWSP:         LDA     #' '
                JSR     OUTDO
                DECW    RBL
                LDA     RBL
                ORA     RBH
                BNE     NXTWSP
NTRNDW:         JSR     CRDO
                JMP     FINPRT

.data

;@@ res/fiveo.s
; FIVEO.ASM's variables for the home block's WHILE and WEND (p8/fiveo.s): resident, as
; the home block reaches fixed RAM at any time (hw/oodos.md, "The plan, phase 7": 7c's home block).
;@@

WHLTXT:         .res    2              ; WHILE's formula (the 8086's ENDFOR)

SAVFRE:         .res    2              ; FRETOP before CHAIN moved the variables up

; GWDATA.ASM's
TOPTVL:         .res    1              ; OPTION BASE's value and flag, kept over the CHAIN
TOPTFG:         .res    1
MDLFLG:         .res    1              ; nonzero: CHAIN MERGE with DELETE
CHALL:          .res    1              ; (7g) $FF: CHAIN ... ALL without MERGE, the squeeze keeping all but DEF FN's
CHNLIN:         .res    2              ; CHAIN's line, 0 if none
CMSPTR:         .res    2              ; DELETE's first line
CMEPTR:         .res    2              ; and the line after its last
CHNTOP:         .res    2              ; FRETOP before the variables moved up, till SAVFRE has it
; What the 8086 keeps on its stack
CHNCUR:         .res    2              ; CURLIN while the COMMONs are scanned
CMNTXT:         .res    2              ; a COMMON variable's text pointer
CMVAR:          .res    2              ; a variable's start; an array's elements'
CMTYP:          .res    1              ; an array's VALTYP
CMDSC:          .res    2              ; the descriptor a copy goes to
