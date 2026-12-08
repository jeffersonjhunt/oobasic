; DSKCOM.ASM @@HEADER@@ pieces: p3/dskcom.s, p4/dskcom.s, p4/gio86.s, p8/far4.s(own), res/far4.s(own)

.include "OOBASIC.INC"

.export CHNENT, DLINE, FIELD, FILFUN, FILIND, FIXINP, FIXINPP, FUNDXP, LOADP, LOADP2, LRUN, LSET, MERGES
.export OKGETM, PRGFIN, PRGFLI, RSET, SAVES
.import BAKCHR, BINSAV, BUF, CHKSTR, CHRGTR, CLSFIL, DERBFM, DERFNO, DERFOV, DERRPE, DOCNVF, EDTMAI, FCERR
.import FILFNP, FILINP, FILSCN, FILSET, FIN, FINDBL, FINPRT, FRESTR, FRMEQL, FRMEVL, FSTLOD, GETBYT, GETDAT
.import GETSPA, GETYP, GTBYTC, GTMPRT, HLRUN, HOMSTK, INCHR, INCHRI, INDSKC, INPCOM, LINKER, LIST, PDECOD
.import PRGFIL, PROSAV, PTRGET, PUTNEW, RUNFLG, SCDASC, SETPTR, SNERR, STRINI, STRLT2, SYNCHR, VMOVE, VMOVFM

.code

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

MERGES:         JSR     MERGEP
                JMP     EDTMAI         ; POP CX, JMP MAIN

SAVES:          JSR     SAVEP          ; C set: ",A", TXTPTR at the "A"
                BCS     :+
                RTS
:               JSR     CHRGTR         ; past the "A" (DSKCOM.ASM 531)
                JMP     LIST           ; the LIST code lists to file 0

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

FIXINP:         LDX     #0
FILFUN:         JSR     FILFNP
                RTS

;@@ p3/dskcom.s
; DSKCOM.ASM's LSET and RSET, translated, in block P3 (hw/oodos.md, "The plan,
; phase 7": 7c; moved from P4, the file layer, by the IBM spec's fix-up, the
; owner's answer 2, for P4's room: they use nothing of P4's, only the
; resident core's string routines, so each is one far call from its home
; block stub, as before):
;
;   LSET RSET     LSET, RSET v$ = s$: s$ into v$'s room, left or right
;                   (BLKFIL, MAKDSC)
;   CVI CVS CVD     the functions from FUNDSX (FUNDXP, from the resident
;   MKI MKS MKD     EVALNF): a string's bytes as a number, and a number's
;                   as a string (MKI$, MKS$, MKD$); moved from P4 too, by
;                   the fix-up's review round 1 (the owner's second move):
;                   the resident core's routines only, one far call as before
;@@

; MKI MKS MKD: MKI$, MKS$, MKD$: the FAC made an integer, a single or a
; double (DOCNVF: Overflow, Type mismatch), and its 2, 4 or 8 bytes a new
; string's (STRINI; VMOVMF, here VMOVE to PTR), its result (FINBCK).
MKI:            LDA     #2
                BRA     MKX

MKS:            LDA     #4
                BRA     MKX

MKD:            LDA     #8
MKX:            PHA
                JSR     DOCNVF
                PLA
                JSR     STRINI         ; DX: its room (DSCPTR's)
                LDA     RDL
                STA     PTR
                LDA     RDH
                STA     PTR+1
                JSR     VMOVE
                JMP     PUTNEW         ; FINBCK (res/bistrs.s: PUTNEW, as LABBCK pops the text pointer)

; CVI CVS CVD: the string's first 2, 4 or 8 bytes are the value, an
; integer, a single or a double, as MKI$ and the rest make them (its bytes
; as they are in memory: the 8086's, an integer's low byte first, MBF's
; singles and doubles); a shorter string is Illegal function call. AL is
; one less than the bytes, then VALTYP.
CVI:            LDA     #1
                BRA     CVX

CVS:            LDA     #3
                BRA     CVX

CVD:            LDA     #7
CVX:            PHA
                JSR     FRESTR         ; BX: the string's descriptor
                PLA
                CMP     (RBL)          ; longer than AL?
                BCC     :+
                JMP     FCERR
:               INC     A
                STA     VALTYP
                LDY     #1             ; its bytes
                LDA     (RBL),Y
                STA     PTR
                INY
                LDA     (RBL),Y
                STA     PTR+1
                JMP     VMOVFM         ; to the FAC

;@@ p4/dskcom.s
; DSKCOM.ASM's reading of sequential files, translated, in block P4, the file
; layer (hw/oodos.md, "The plan, phase 7": 7c):
;
;   FILIND          INPUT #'s value (P1's SCNVAL, for a file): an item read
;                   into BUF and made the value, as INPUT makes one typed
;   DLINE           LINE INPUT #f, v$: a line read into v$
;   INPDOR          the item's reading (the two's), STRCHR a byte kept
;   FIXINPP         INPUT$(n[, [#]f]): n bytes from the file, or typed
;   LOADP LOADP2    LOAD name[,R] and RUN name[,R] (LRUN3 to NOTRN1; then
;                   NOTINI to BINLOD, MAINGO): the home block's stubs go on
;                   (p8/far4.s), as the far call rule needs; CHAIN's way in,
;                   CHNENT, is LOADP's ",R" (p4/fiveo.s CHAINP)
;   MERGEP          MERGE name (MERGE, OKGETM, OKGET2)
;   SAVEP           SAVE name[,A|,P] (SAVE, GOODSV, ENDOFS)
;   FIELD          FIELD [#]n, w AS v$, ...: strings in a random file's FIELD
;                   buffer
;   (LSET, RSET   LSET and RSET: P3's since the IBM spec's fix-up, p3/dskcom.s)
;   (CVI to MKD$, FUNDXP: P3's since the fix-up's review round 1, p3/dskcom.s)
;
; (DSKCOM.ASM's LOAD is LOADP here: the resident LOAD is GW-BASIC's loader,
; res/loader.s, whose name the tests read.)
;
; A whole item comes back to P1 in one far call (V1: the device interface
; takes runs): its bytes go into BUF here, then STRLT2 (resident) or $FIN
; (P1's, a far call back) makes the value, as the 8086's QUIT2B does. The
; 8086 keeps the data pointer (BUFMIN's comma, for INPUT #; the text, for
; LINE INPUT #) on its stack round the item; here it is INPTXT, and BX, the
; place in BUF, is RBL/RBH; DH and DL, the item's two terminators, RDH and
; RDL; CH, the room left, RCH.
;@@

; --- FILIND, DLINE (DSKCOM.ASM 120) -------------------------------------------------------

; FILIND: the variable's value from PTRFIL's file. A number ends at a space
; or a comma (DX: CON1, DH "," DL " "), a string at a comma (both ","): back
; to P1's DOASIG, which assigns it.
FILIND:         LDA     #' '
                STA     RDL
                LDA     #','
                STA     RDH
                JSR     GETYP
                BNE     INPDOR         ; a number
                LDA     RDH            ; a string: both terminators ","
                STA     RDL
                BRA     INPDOR

; INPDOR (145): an item from PTRFIL's file. Leading spaces are skipped
; (LINE INPUT's kept). A quoted item (a string's, DL ",") runs to its quote,
; CRs, LFs and commas in it kept. Else it runs to a terminator, a CR (its LF
; eaten), or the file's end; an LF is kept in a string read by LINE INPUT,
; and ends a number or an unquoted string (OO-1: the IBM manual's pp.
; 133-134; the source drops it and goes on, LPISLF's 5/14/82 fix); a zero
; byte is never kept. 255 bytes end it at once. After a quote or a
; space, the spaces after it and one comma, or a CR and its LF, are skipped
; (a byte that isn't is backed up). Then the item, in BUF to a zero, made
; the value: $FIN's for a number (DL " "), else a literal (STRLT2: CH DH, DH
; 0), and TXTPTR back where it was.
INPDOR:         LDA     TXTPTR         ; PUSH BX: the data pointer
                STA     INPTXT
                LDA     TXTPTR+1
                STA     INPTXT+1
NOTNWT:         JSR     INCHR
                LDX     RDH            ; not LINE INPUT's (DH 0)
                BEQ     NOTSPC
                CMP     #' '           ; spaces first skipped (OO-1, review round
                BEQ     NOTNWT         ; 1, F1: and CRs and LFs, the IBM manual's
                CMP     #13            ; pp. 133-134)
                BEQ     NOTNWT
                CMP     #10
                BEQ     NOTNWT
NOTSPC:         CMP     #'"'
                BNE     NOTQTE
                LDX     RDL            ; a quote begins a string's item
                CPX     #','
                BNE     NOTQTE
                STA     RDH            ; terminators: the quote alone
                STA     RDL
                JSR     INDSKC         ; past it
                BCS     QUITSI
NOTQTE:         LDX     #<BUF          ; BX: the item's bytes
                STX     RBL
                LDX     #>BUF
                STX     RBH
                LDX     #255           ; CH: room for 255
                STX     RCH
LOPCRS:         LDX     RDH            ; quoted: CR and LF kept (the 8086 keeps
                CPX     #'"'           ; the byte in CL round the test)
                BEQ     NOTQTL
                CMP     #13            ; a CR ends it (its LF eaten)
                BEQ     ICASLF
                CMP     #10
                BNE     NOTQTL
LPISLF:         LDX     RDL            ; an LF: it ends INPUT #'s item (OO-1, the
                BNE     NOSKCR         ; IBM manual's pp. 133-134); LINE INPUT's keeps it
                JSR     STRCHR
                JSR     INDSKC
                BCS     QUITSI
                CMP     #10            ; (5/14/82: LFs one after another)
                BEQ     LPISLF         ; (a CR after them kept, as the source's)
NOTQTL:         CMP     #0             ; a zero: never kept (STRLT2's end)
                BEQ     LPCRGT
                CMP     RDH
                BEQ     QUITSI
                CMP     RDL
                BEQ     QUITSI
                JSR     STRCHR
LPCRGT:         JSR     INDSKC
                BCC     LOPCRS
QUITSI:         CMP     #'"'           ; after a quote: spaces, then a comma
                BEQ     MORSPC         ; or a CR LF, skipped
                CMP     #' '           ; after a space too
                BNE     NOSKCR
MORSPC:         JSR     INDSKC
                BCS     NOSKCR
                CMP     #' '
                BEQ     MORSPC
                CMP     #','
                BEQ     NOSKCR
                CMP     #13
                BNE     BAKUPT
ICASLF:         JSR     INDSKC
                BCS     NOSKCR
                CMP     #10
                BEQ     NOSKCR
BAKUPT:         JSR     BAKCHR         ; not part of it: backed up
NOSKCR:
QUIT2B:         LDA     #0             ; the item's end
                STA     (RBL)
                LDA     #<(BUF-1)      ; the item at BUF
                STA     TXTPTR
                LDA     #>(BUF-1)
                STA     TXTPTR+1
                LDA     RDL            ; a number?
                CMP     #' '
                BEQ     NUMIMK
                LDA     RDH            ; CH: DH ("," drops trailing spaces)
                STA     RCH
                STZ     RDH
                JSR     STRLT2
                BRA     INPDRX

NUMIMK:         JSR     GETYP          ; the variable's type: C set for a double
                PHP
                JSR     CHRGTR         ; the first byte
                PLP
                BCS     :+
                JSR     FIN            ; single or integer
                BRA     INPDRX
:               JSR     FINDBL         ; double
INPDRX:         LDA     INPTXT         ; POP BX: the data pointer back
                STA     TXTPTR
                LDA     INPTXT+1
                STA     TXTPTR+1
                RTS

; STRCHR (277): A kept in BUF at BX, unless it is zero. The 255th ends the
; item (the caller's return dropped: QUIT2B).
STRCHR:         CMP     #0
                BNE     :+
                RTS
:               STA     (RBL)
                INCW    RBL
                DEC     RCH
                BEQ     :+
                RTS
:               PLA
                PLA
                BRA     QUIT2B

; DLINE (133): LINE INPUT #f, v$: the file (FILINP, past its comma), the
; string variable, and the line, to a CR (DX 0: no terminator else), into
; it as LET puts it (LETCON); then the console again (FINPRT).
DLINE:          JSR     FILINP
                JSR     PTRGET
                JSR     CHKSTR
                LDA     PTR            ; PUSH DX: the variable
                STA     DLVAR
                LDA     PTR+1
                STA     DLVAR+1
                STZ     RDH
                STZ     RDL
                JSR     INPDOR
                LDA     DLVAR          ; LETCON: the assignment
                STA     PTR
                LDA     DLVAR+1
                STA     PTR+1
                LDA     #VT_STR
                JSR     INPCOM
                JMP     FINPRT

; PRGFLI (290): file 0 opened for input.
PRGFLI:         LDA     #MD_SQI
                JMP     PRGFIL

; --- SAVE (DSKCOM.ASM 477) ----------------------------------------------------------------

; SAVEP: the name skipped (FRMEVL, its string freed); then the end, or ",A"
; or ",P" and the end (GOODSV); file 0 opened for output (PRGFL2: the old
; file gone, a new one made) by the name, then TXTPTR at the end, or at the
; "A" or "P" (ENDOFS). ",P": PROSAV; ",A": the file text (SCDASC), and C
; set back: the stub skips the "A" and goes to LIST, which lists to file 0;
; else BINSAV. Both of those close file 0 and return C clear. SVNAM and
; SVEND are the 8086's stack.
SAVEP:          LDA     TXTPTR         ; the name's place, for the rescan
                STA     SVNAM
                LDA     TXTPTR+1
                STA     SVNAM+1
                JSR     FRMEVL
                JSR     FRESTR
                DECW    TXTPTR
                JSR     CHRGTR
                BNE     :+
                LDX     #0             ; no option
                BRA     ENDOFS
:               JSR     SYNCHR
                .byte   ','
                CMP     #'A'
                BEQ     GOODSV
                CMP     #'P'
                BEQ     GOODSV
SVSN:           JMP     SNERR

GOODSV:         PHA                    ; "A" or "P"
                LDA     TXTPTR
                STA     SVEND
                LDA     TXTPTR+1
                STA     SVEND+1
                JSR     CHRGTR
                BNE     SVSN
                LDA     SVEND          ; at the "A" or "P"
                STA     TXTPTR
                LDA     SVEND+1
                STA     TXTPTR+1
                PLX
ENDOFS:         STX     SVOPT
                LDA     TXTPTR
                STA     SVEND
                LDA     TXTPTR+1
                STA     SVEND+1
                LDA     SVNAM
                STA     TXTPTR
                LDA     SVNAM+1
                STA     TXTPTR+1
                LDA     #MD_SQO        ; PRGFL2
                JSR     PRGFIL
                LDA     SVEND
                STA     TXTPTR
                LDA     SVEND+1
                STA     TXTPTR+1
                LDA     SVOPT
                CMP     #'P'
                BNE     :+
                JSR     PROSAV
                CLC
                RTS
:               CMP     #'A'
                BNE     :+
                JSR     SCDASC
                SEC
                RTS
:               JSR     BINSAV
                CLC
                RTS

LRUN:           LDX     HOMSTK
                TXSS
                JSR     HLRUN          ; never returns

; --- LOAD, RUN name (DSKCOM.ASM 290) -----------------------------------------------------

; LOADP: LRUN3's first part, X its flag (0 LOAD: the files closed, not run;
; 1 RUN: closed, run; the 8086's stack): file 0 opened for input (PRGFLI);
; ",R" makes the flag $81 (CHNENT's 201O: the files left open, run), and
; nothing else may follow. NOTRN1: RUNFLG the flag, NLONLY the flag or 1
; (file 0 not closed; with $81, none). Then the stub's SCRTCH. CHNENT
; (DSKCOM.ASM 332): CHAIN's way in, file 0 already open (p4/fiveo.s), the
; ",R" case's flag; then CHAIN's stub's SCRTCH, as LOAD's.
LOADP:          STX     RUNFLG
                JSR     PRGFLI
                DECW    TXTPTR
                JSR     CHRGTR
                BEQ     NOTRN1         ; NOTRNL: the flag as it was
                JSR     SYNCHR
                .byte   ','
                JSR     SYNCHR
                .byte   'R'
                BEQ     :+
                JMP     SNERR          ; that must be the end
:

CHNENT:         LDA     #$81
                STA     RUNFLG
NOTRN1:         LDA     RUNFLG
                ORA     #1
                STA     NLONLY
                RTS

; LOADP2: from NOTINI on, after the stub's SCRTCH: the first byte. None: X
; 0, MAIN (which meets the end at once). 254: a protected program (PROFLG);
; then, as 255, BINLOD. Else MAINGO: the byte backed up, the file text
; (SCDASC), X 0: MAIN reads its lines as typed (DSKCHP).
; BINLOD (381): the program to TXTTAB (FSTLOD), VARTAB at its end, decoded
; if protected (PROLOD, PDECOD), the links made (LINKER, P2's), VARTAB past
; the end's zero link; X 1, A RUNFLG: the stub's RUNC, FINPRT and READY or
; NEWSTT, or for a CHAIN (CHNFLG) CHNRET (the stub's). OO-1 (W2): the end
; is found by the links, as LINKER finds it, among the bytes read: twelve
; zeros put after them (in the 86 bytes FSTLOD leaves below FRETOP: no
; string is there after SCRTCH) end any line and the chain there, however a
; constant runs on; if the chain's end isn't below them, the program didn't
; fit: X 2, the stub's OUTLOD (SCRTCH, Out of memory). The 8086 says so
; from the read alone.
LOADP2:         JSR     INDSKC
                BCS     LDMAIN
                CMP     #254
                BNE     NTPROL
                STA     PROFLG
                BRA     BINLOD

NTPROL:         INC     A              ; 255: binary
                BEQ     BINLOD
MAINGO:         DEC     A
                JSR     BAKCHR
                JSR     SCDASC
LDMAIN:         LDX     #0
                RTS

BINLOD:         LDA     TXTTAB
                STA     RBL
                LDA     TXTTAB+1
                STA     RBH
                JSR     FSTLOD
                LDA     RBL
                STA     VARTAB
                LDA     RBH
                STA     VARTAB+1
                LDA     PROFLG
                BEQ     :+
                JSR     PDECOD         ; PROLOD
:               LDA     #0             ; OO-1: the guard
                LDY     #11
@g:             STA     (RBL),Y
                DEY
                BPL     @g
                JSR     LINKER         ; TXTPTR at the end's zero link
                LDA     TXTPTR
                CMP     RBL
                LDA     TXTPTR+1
                SBC     RBH
                BCC     :+
                LDX     #2             ; not below them: OUTLOD
                RTS
:               CLC
                LDA     TXTPTR
                ADC     #2
                STA     VARTAB
                LDA     TXTPTR+1
                ADC     #0
                STA     VARTAB+1
                LDA     RUNFLG
                LDX     #1
                RTS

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

; PRGFIN (DSKCOM.ASM 422): output to the console (FINPRT, which closes file
; 0 unless a load is under way), file 0 closed (CLSFIL), TXTPTR from TEMP.
PRGFIN:         JSR     FINPRT
                LDA     #0
                JSR     CLSFIL
                JMP     GTMPRT

; --- MERGE (DSKCOM.ASM 432) ---------------------------------------------------------------

; MERGEP: the name, which must end the statement (else file 0 closed,
; PRGFIN, and Syntax error); file 0 opened for input; OKGETM: not run, file
; 0 not closed (NLONLY 1); OKGET2: the first byte. A tokenised file (255)
; or a protected one (254) is Bad file mode; else it is backed up and the
; file made text (MAINGO). The stub drops NEWSTT's return and goes to MAIN,
; which reads the lines as typed, into the program as it is.
MERGEP:         JSR     PRGFLI
                DECW    TXTPTR
                JSR     CHRGTR
                BEQ     OKGETM
                JSR     PRGFIN
                JMP     SNERR

OKGETM:         STZ     RUNFLG
                LDA     #1
                STA     NLONLY
OKGET2:         JSR     INDSKC
                BCS     @x
                INC     A
                BEQ     @bfm
                INC     A
                BEQ     @bfm
                DEC     A
                DEC     A              ; MAINGO's
                JSR     BAKCHR
                JMP     SCDASC
@bfm:           JMP     DERBFM
@x:             RTS

; --- FIELD (DSKCOM.ASM 541) ---------------------------------------------------------------

; FIELD: FIELD [#]n, w AS v$[, w AS v$ ...]. The file must be open
; (DERFNO) and random (Bad file mode). Each clause makes v$ (a string
; variable or element: Type mismatch if not) w bytes (0-255) of the FIELD
; buffer, the next after the last clause's; their total past the record's
; size (FD_SIZ, TEMPA) is FIELD overflow. FLDTOT is TEMPB, the total; FLDDX
; the 8086's DX, the place in the buffer; FLDWID its CL, the width.
FIELD:         JSR     FILSCN         ; FDBP; A the mode, Z not open
                BNE     :+
                JMP     DERFNO
:               CMP     #MD_RND        ; SUB AL,MD_RND
                BEQ     :+
                JMP     DERBFM
:               LDY     #FD_SIZ        ; TEMPA: the most
                LDA     (FDBP),Y
                STA     FLDMAX
                INY
                LDA     (FDBP),Y
                STA     FLDMAX+1
                STZ     FLDTOT         ; TEMPB: none yet
                STZ     FLDTOT+1
                JSR     GETDAT         ; DX: the FIELD buffer (FD_DAT)
                STA     FLDDX
                STX     FLDDX+1
LOPFLD:         LDA     (TXTPTR)       ; more "AS"s? a comma starts one
                CMP     #','
                BEQ     :+
                RTS                    ; back to NEWSTT
:               JSR     GTBYTC         ; the width
                STA     FLDWID
                JSR     SYNCHR
                .byte   'A'
                JSR     SYNCHR
                .byte   'S'
                JSR     PTRGET         ; PTR: the descriptor
                JSR     CHKSTR         ; FRCSTR
                CLC                    ; the total, in range?
                LDA     FLDTOT
                ADC     FLDWID
                STA     FLDTOT
                BCC     :+
                INC     FLDTOT+1
:               LDA     FLDMAX
                CMP     FLDTOT
                LDA     FLDMAX+1
                SBC     FLDTOT+1
                BCS     :+
                JMP     DERFOV
:               LDA     FLDWID         ; the length, then the place
                STA     (PTR)
                LDY     #1
                LDA     FLDDX
                STA     (PTR),Y
                INY
                LDA     FLDDX+1
                STA     (PTR),Y
                CLC                    ; the next's place
                LDA     FLDDX
                ADC     FLDWID
                STA     FLDDX
                BCC     LOPFLD
                INC     FLDDX+1
                BRA     LOPFLD

; --- LSET, RSET (DSKCOM.ASM 621) ----------------------------------------------------------

; LSET, RSET: LSET v$ = s$, RSET v$ = s$. s$'s bytes go into v$'s, as many
; as v$ has room for, the rest of it spaces: after them (LSET) or before
; (RSET). A null v$ is left as it is. v$'s bytes are changed where they
; are: a FIELD buffer (below TXTTAB in the 8080's map; here above MEMSIZ, as
; the 8086's) or the string space; but a v$ whose bytes are a literal in the
; program gets a copy of its length first (GETSPA), and if that could
; collect the strings, a temporary for s$ is made first (MAKDSC), if s$ was
; one: the flags FRESTR leaves (the 8086's PUSHF, "zero if was temp"; they
; are zero only for a null temporary at FRETOP, so MAKDSC almost never makes
; it). LRFLG bit 7 is the 8086's carry, LSET; LRVAR v$'s descriptor, LREXP
; s$'s, LRP FRESTR's flags; LRCL v$'s length (CL), LRCH s$'s (CH), then
; the bytes to copy and CL the spaces; DX (RDL) the place in v$.
RSET:          CLC
                BRA     LSETA

LSET:          SEC
LSETA:          ROR     LRFLG          ; PUSHF
                JSR     PTRGET
                JSR     CHKSTR         ; a string variable
                LDA     PTR            ; PUSH DX
                STA     LRVAR
                LDA     PTR+1
                STA     LRVAR+1
                JSR     FRMEQL         ; "=" and s$
                JSR     FRESTR         ; a string, its temporary freed: BX
                PHP
                PLA
                STA     LRP
                LDA     RBL
                STA     LREXP
                LDA     RBH
                STA     LREXP+1
                LDA     (RBL)          ; CH: s$'s length
                STA     LRCH
                LDA     LRVAR          ; CL: v$'s
                STA     RBL
                LDA     LRVAR+1
                STA     RBH
                LDA     (RBL)
                STA     LRCL
                BNE     :+
                RTS                    ; RETCUR: null, not changed
:               LDY     #1             ; DX: its bytes
                LDA     (RBL),Y
                STA     RDL
                INY
                LDA     (RBL),Y
                STA     RDH
                LDA     TXTTAB         ; at or below TXTTAB: a buffer
                CMP     RDL
                LDA     TXTTAB+1
                SBC     RDH
                BCS     OLDSTR
                LDA     VARTAB         ; above VARTAB: the strings'
                CMP     RDL
                LDA     VARTAB+1
                SBC     RDH
                BCC     OLDSTR
                CLC                    ; a literal: a copy. Would GETSPA collect?
                LDA     STREND
                ADC     LRCL
                STA     RBL
                LDA     STREND+1
                ADC     #0
                STA     RBH
                LDA     FRETOP
                CMP     RBL
                LDA     FRETOP+1
                SBC     RBH
                JCC     MAKDSC
MADESC:         LDA     LRCL           ; room for v$'s length
                JSR     GETSPA
                LDA     RDL            ; PUSH DX round it
                PHA
                LDA     RDH
                PHA
                JSR     FRESTR         ; s$'s temporary freed, if any
                PLA
                STA     RDH
                PLA
                STA     RDL
                LDA     LRVAR          ; v$ at the copy
                STA     RBL
                LDA     LRVAR+1
                STA     RBH
                LDY     #1
                LDA     RDL
                STA     (RBL),Y
                INY
                LDA     RDH
                STA     (RBL),Y
OLDSTR:         LDA     LRVAR          ; DX: v$'s bytes
                STA     RBL
                LDA     LRVAR+1
                STA     RBH
                LDY     #1
                LDA     (RBL),Y
                STA     RDL
                INY
                LDA     (RBL),Y
                STA     RDH
                LDA     LREXP          ; PTR2: s$'s
                STA     RBL
                LDA     LREXP+1
                STA     RBH
                LDY     #1
                LDA     (RBL),Y
                STA     PTR2
                INY
                LDA     (RBL),Y
                STA     PTR2+1
                LDA     LRCL           ; room for all of s$?
                CMP     LRCH
                BCS     FILDOK
                STA     LRCH           ; no: as many as there is
FILDOK:         SEC                    ; CL: the spaces
                SBC     LRCH
                STA     LRCL
                BIT     LRFLG
                BMI     :+
                JSR     BLKFIL         ; RSET: before
:               LDY     #0             ; COPLOP: CH bytes
@c:             CPY     LRCH
                BEQ     LRSTDN
                LDA     (PTR2),Y
                STA     (RDL),Y
                INY
                BRA     @c

LRSTDN:         TYA                    ; DX past them
                CLC
                ADC     RDL
                STA     RDL
                BCC     :+
                INC     RDH
:               BIT     LRFLG
                BPL     :+
                JSR     BLKFIL         ; LSET: after
:               RTS

; BLKFIL: CL spaces at DX, DX past them.
BLKFIL:         LDY     #0
@b:             CPY     LRCL
                BEQ     @x
                LDA     #' '
                STA     (RDL),Y
                INY
                BRA     @b
@x:             TYA
                CLC
                ADC     RDL
                STA     RDL
                BCC     :+
                INC     RDH
:               RTS

; MAKDSC: GETSPA may collect: if s$ was a temporary (LRP's Z), a temporary
; is made for it (STRINI of its length, PUTNEW) before MADESC goes on.
MAKDSC:         LDA     LRP
                AND     #$02           ; the Z flag
                BEQ     MAKDS1         ; not a temporary
                LDA     LRCH
                JSR     STRINI
                JSR     PUTNEW
MAKDS1:         JMP     MADESC

; --- CVI, CVS, CVD, MKI$, MKS$, MKD$ (DSKCOM.ASM 79) ----------------------------------------

; FUNDXP (the project's own): EVALNF's dispatch (res/ibmres.s), X the
; function's place in FUNDSX (2 x (its token - $81)), the argument in the
; FAC; back to EVALNF's LABBCK.
FUNDXP:         JMP     (.loword(FUNDSX),X)

; --- FIXINP (DSKCOM.ASM 777) --------------------------------------------------------------

; INPUT$(n[, [#]f]), from EVAL at INPUT: n bytes (1-255: 0 is Illegal
; function call) from file f, which mustn't be for output (Input past end;
; not open: DERFNO), at its end Input past end; or, with no file, n keys
; typed, not echoed (INCHRI), every byte as it comes. PTRFIL is kept round
; it (PRINT #2, INPUT$(3, #1) prints to file 2): FIXPTR, the 8086's stack.
; FIXTTY: nonzero reads keys; FIXCNT, CL, the count left; PTR2 the place.
FIXINPP:        JSR     CHRGTR
                JSR     SYNCHR
                .byte   '$'
                JSR     SYNCHR
                .byte   '('
                LDA     PTRFIL         ; PTRFIL kept, then 0
                STA     FIXPTR
                LDA     PTRFIL+1
                STA     FIXPTR+1
                LDA     #0
                TAX
                JSR     SETPTR
                JSR     GETBYT         ; the count
                STA     FIXCNT
                LDA     #$FF           ; the keyboard
                STA     FIXTTY
                LDA     (TXTPTR)
                CMP     #','
                BNE     REDTTY
                JSR     CHRGTR
                JSR     FILSCN
                BNE     :+
                JMP     DERFNO
:               CMP     #MD_SQO        ; for output: Input past end (OO-1, the
                BNE     :+             ; IBM manual's A-11; the source's Bad file mode)
                JMP     DERRPE
:               JSR     FILSET
                STZ     FIXTTY         ; a file
REDTTY:         JSR     SYNCHR
                .byte   ')'
                LDA     FIXCNT
                BNE     :+
                JMP     FCERR
:               JSR     STRINI         ; room for them: DX
                LDA     RDL
                STA     PTR2
                LDA     RDH
                STA     PTR2+1
FIXLOP:         LDA     FIXTTY
                BEQ     DSKCHR
                JSR     INCHRI
PUTCHR:         STA     (PTR2)
                INCW    PTR2
                DEC     FIXCNT
                BNE     FIXLOP
                LDA     FIXPTR         ; PTRFIL back (SAVKEY, the second byte of
                LDX     FIXPTR+1       ; a two-byte key, is 7d's)
                JSR     SETPTR
                JMP     PUTNEW

DSKCHR:         JSR     INDSKC
                BCC     PUTCHR
                JMP     DERRPE

.rodata

; FUNDSX (IBMRES.ASM 598): the $FD functions, CVI to MKD$ (OO-1: KTN, JIS,
; KPOS and KLEN, Kanji's, are dropped).
FUNDSX:         .addr   CVI, CVS, CVD, MKI, MKS, MKD

.data

LRFLG:          .res    1              ; LSET (bit 7) or RSET
LRVAR:          .res    2              ; LSET's and RSET's v$ (its descriptor)
LREXP:          .res    2              ; and s$
LRP:            .res    1              ; and FRESTR's flags
LRCL:           .res    1              ; v$'s length (CL), then the spaces
LRCH:           .res    1              ; s$'s (CH), then the bytes to copy

FLDMAX:         .res    2              ; FIELD's TEMPA: the record's size
FLDTOT:         .res    2              ; and TEMPB: the widths so far
FLDDX:          .res    2              ; and its DX: the place in the buffer
FLDWID:         .res    1              ; and its CL: a clause's width
INPTXT:         .res    2              ; INPDOR's data pointer
DLVAR:          .res    2              ; DLINE's variable
FIXPTR:         .res    2              ; INPUT$'s PTRFIL, kept
FIXCNT:         .res    1
FIXTTY:         .res    1
SVNAM:          .res    2              ; SAVEP's name's place, its end's, and its option
SVEND:          .res    2
SVOPT:          .res    1
