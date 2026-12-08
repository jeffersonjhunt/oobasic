; Partly derived from Microsoft GW-BASIC (1983).
; Copyright (c) Microsoft Corporation. MIT licence, see LICENSE.
;
; GIODSK.ASM: disk files, and the statements that work on the disk. Microsoft's GIODSK.ASM, translated from the
; 8086 to the 65816, but for what is this project's own: DRAIN and the changes marked OO-2.

.include "OOBASIC.INC"

.export BUFPHY, BXFER, CMPFBP, DIRBUF, DSKDSP, ERDVGT, FILES, KILL, LDBLK, NAME, NHI, P73, PDECOD, PHYERR
.export PROCHK, PRODIR, PROSAV, RESET, SYSTEM, SYSTME, WRITES
.import BINPSV, B_SNDINI, CHRGTR, CLSALL, CLSALP, CRDO, DERBFM, DERBRN, DERDFL, DERFAO, DERFNF, DERFOV, DERIFN
.import DERIOE, DERTMF, DEVBOT, ERD2, ERD816, ERROR, FCBREL, FCERR, FDBTAB, FILMOD, FILNAM, FLS816, FLUSHR
.import FOUT, FRCDBL, FREEB, FREESH, FREFDB, FRESTR, FRMEVL, GETDAT, GTMPRT, INIFDB, KILONE, KILW, MAXREC
.import PATHAB, PATHCP, PFOUND, PSYS, PWILD, RENAM, SCCPTR, STROUT, SYNCHR

ASCCTZ          = 26                   ; ^Z, a text file's end
ERRDWP          = 70                   ; GWDATA.ASM's: Disk write protected
ERRDNR          = 71                   ; Disk not Ready
ERRDME          = 72                   ; Disk media error
ERRPAE          = 75                   ; Path/File access error (OO-2: GWSTS.ASM's)
ERRFAX          = 58                   ; File already exists
ERRNMX          = 64                   ; Bad file name
PGFLAG          = 1                    ; DSKRND's function: on, PUT; off, GET
RELFLG          = 2                    ; on, a record given; off, the next
DIRFLG          = 4                    ; PGSUB1's: on, write; off, read
N1              = 11
N2              = 13
LOFV            = RNDPRD               ; OO-2: DSKSZ's and TOFAC's size in bytes (RNDMUL isn't

.code

; FILES (OO-2, the IBM spec's fix-up: the IBM manual's pp. 102-103): the directory's name on a line before the
; names, here the drive's root ("A:\": OODOS has no directories), and the drive's free bytes on a line after
; them (" n Bytes free": function 46's records x 128, printed as a double); FILESP lists the names as the source
; does, and is unchanged. The drive is the name's "d:" or the current one (function 25), A-P only. No heading
; for a name that isn't a string, is null, or names another drive (FILESQ's Type mismatch, Bad file name), nor
; the free bytes when the listing ends in an error. The name is evaluated once, here, and FILESQ lists from its
; descriptor (F10). FILES (OODOS, (a)): OODOS.ASM FLS816 lists (the folder's name, its entries in the shell's
; Tab list's columns), and the volume's free bytes follow as OODOS 1.x's: FREEB's blocks, 24 bits, times 2 to FREESH
; (" n Bytes free"). A null name is Bad file name.
FILES:          BEQ     @all
                JSR     FRMEVL
                JSR     FRESTR
                LDA     (RBL)
                BNE     :+
                JMP     DERIFN
:               STA     RCL
                LDY     #1
                LDA     (RBL),Y
                STA     PTR2
                INY
                LDA     (RBL),Y
                STA     PTR2+1
                LDA     #1
                BRA     @l
@all:           LDA     #0
@l:             JSR     FLS816
                BCC     :+
                RTS
:               LDA     FREEB
                STA     FACLO
                LDA     FREEB+1
                STA     FACLO+1
                LDA     FREEB+2
                STA     FACM1
                LDA     #VT_SNG
                STA     VALTYP
                STZ     FACEXP
                LDA     FACLO
                ORA     FACLO+1
                ORA     FACM1
                BEQ     @dbl
                LDA     #$80 + 24
                CLC
                ADC     FREESH
                STA     FACEXP
@n:             BIT     FACM1
                BMI     @sgn
                DEC     FACEXP
                ASL     FACLO
                ROL     FACLO+1
                ROL     FACM1
                BRA     @n
@sgn:           LDA     FACM1
                AND     #$7F
                STA     FACM1
@dbl:           JSR     FRCDBL
                JSR     FOUT
                LDA     FBPTR
                STA     PTR
                LDA     FBPTR+1
                STA     PTR+1
                JSR     STROUT
                LDA     #<FLSBYT
                STA     PTR
                LDA     #>FLSBYT
                STA     PTR+1
                JSR     STROUTC        ; (a string in code: bank A's)
                JMP     CRDO

;   DSKDSP          the disk's functions, by GIO86U's G_* (SIDSP's table)
;   DSKEOF DSKLOC   EOF, LOC and LOF of a disk file
;   DSKLOF
;   DSKGPS DSKGWD   its column, its width (255), the comma width (nothing)
;   DSKSCW DSKGCW
;   DSKOPN          a disk file opened: its FDB, its FCB; OUTPUT made anew,
;                   INPUT found and its first record read, APPEND opened at
;                   its end (or made); File already open (CHKFOP) for an
;                   OUTPUT or APPEND of a file open already
;   DSKCLS          closed: an output file's ^Z and last record first
;   DSKSIN DSKINP   a byte in: ^Z or the last record's end is the end
;   SINP50 FOVCHK   a random file's byte in, from its FIELD buffer
;   DSKSOT FILOU4   a byte out, a record written when the buffer is full (a
;                   random file's into its FIELD buffer)
;   DSKRND          GET and PUT: a random file's record, through the 128-byte
;   GETSUB PUTSUB   records it spans, each read (and written) in the buffer
;   CMPFBC CMPFBP   WRITE #'s padding of a random file's record (WRTFIN)
;   READS WRITES    a record read or written ($READS, $WRITS), at the
;                   random record CP/M's R0-R2 holds, which ACCFIL moves on
;   RESET          RESET: every file closed, the drives reset
;   KILL NAME     KILL, NAME: a file deleted, renamed (the BDOS's 19, 23)
;   NAMFIL FILFCB   their names: a string, made an FCB by function 152
;   DFSTLD          a LOAD's and a BLOAD's block input, to a physical
;                   address: whole records straight there by function 83's
;                   DM_LOAD (W2), the rest from the buffer by DM_COPY
;   BUFPHY BXFER    the buffer's physical address; a piece
;   P73             between it and LDBLK+8-10, by DM_COPY; function 73
;   PROSAV          SAVE ,P: the program saved encoded (PENCOD), then decoded
;   PENCOD PDECOD   (PDECOD, which LOAD's PROLOD is)

; --- DSKEOF, DSKLOC, DSKLOF (GIODSK.ASM 49) ----------------------------------------------

; DSKEOF: BX -1 at the file's end, else 0: Bad file mode for an output file.
; The end: F_ORCT 0, or the next byte a ^Z (the buffer refilled first if
; it is used up). A random file is never at its end.
DSKEOF:         LDY     #F_MODE
                LDA     (FDBP),Y
                CMP     #MD_SQO
                BEQ     ER_BFM
ORNCHK:         LDY     #F_ORCT
                LDA     (FDBP),Y
                BEQ     WASEOF
                LDY     #F_MODE
                LDA     (FDBP),Y
                CMP     #MD_RND
                BEQ     NOTEOF
                LDY     #F_BREM
                LDA     (FDBP),Y
                BNE     CHKCTZ
                JSR     READS
                BRA     ORNCHK

CHKCTZ:         EOR     #$FF           ; DATPSC - F_BREM: the next byte's place
                SEC
                ADC     #DATOFS + DATPSC
                TAY
                LDA     (FDBP),Y
                CMP     #ASCCTZ
                BNE     NOTEOF
WASEOF:         LDA     #$FF
                STA     RBL
                STA     RBH
                RTS

NOTEOF:         STZ     RBL
                STZ     RBH
                RTS

ER_BFM:         JMP     DERBFM

; DSKLOC: BX the records read or written (F_CLOC), or a random file's last record (FD_LOG). OO-2: each is 24
; bits (F_CLOCH, FD_LOGH their top bytes: a random file's record to 16,777,215, a sequential file's 128-byte
; records to 262,144), and LOC is an integer through 32,767, as the source's, and past it the FAC's exact double
; (TOFAC, as LOF's): VALTYP double tells LOC so (CONINT made the file number's an integer).
DSKLOC:         LDY     #F_MODE
                LDA     (FDBP),Y
                CMP     #MD_RND
                BNE     @s
                LDY     #FD_LOGH
                LDA     (FDBP),Y
                LDY     #FD_LOG
                BRA     LOC1
@s:             LDY     #F_CLOCH
                LDA     (FDBP),Y
                LDY     #F_CLOC
LOC1:           STA     LOFV+2         ; the top byte
                LDA     (FDBP),Y
                STA     RBL
                STA     LOFV
                INY
                LDA     (FDBP),Y
                STA     RBH
                STA     LOFV+1
                LDA     LOFV+2         ; past 32,767: a double
                BNE     @d
                BIT     RBH
                BMI     @d
                RTS
@d:             STZ     LOFV+3
                JMP     TOFAC

; DSKLOF: the file's size in bytes, a double in the FAC. OO-2 (the IBM spec's fix-up: the IBM manual's p. 175,
; the bytes, not records x 128): CP/M's size is in records (function 35), and its last record's bytes are the
; byte count OODOS keeps (CP/M 3's, S1: DSKCLS sets it, OPNFIL's open with CR $FF reads it into LOFCNT). An
; input file's size is the records less the last one's unused bytes (DSKSZ); a random file's the larger of that,
; as it was at the first PUT or LOF, and the furthest byte a PUT has written since (LOFINI, LOFPUT: LMX); an
; output file's still the records x 128 (its last record is GW-BASIC's buffer until the close); an append file's
; (F7) the bytes on the disk to the record its buffer goes to and those in the buffer, R0-R2 x 128 + F_ORCT.
; Function 35 reads the directory, where MS-DOS's FCB_FS is the open FCB's: so the file is closed first
; (function 16), which puts the extent being written in the directory and, on OODOS, leaves it open.
DSKLOF:         LDY     #F_CLOSE
                JSR     FCBDOS
                JSR     FNUMX
                LDY     #F_MODE
                LDA     (FDBP),Y
                CMP     #MD_RND
                BNE     @s
                JSR     LOFINI
                JSR     LMXY           ; LMX to LOFV
@c:             LDA     LMX - 4,Y
                STA     LOFV,X
                DEY
                DEX
                BPL     @c
                BRA     TOFAC
@s:             LDA     LOFCNT,X       ; an append file (bit 7, APPFIN's):
                BPL     @d             ; the bytes on the disk to
                JSR     DSKSZA         ; the record its buffer goes to, R0-R2 x
                LDY     #F_ORCT        ; 128, and those in the buffer (F_ORCT)        ; (0-127: LOFV's bits 0-6 are 0)
                LDA     (FDBP),Y
                ORA     LOFV
                STA     LOFV
                BRA     TOFAC
@d:             JSR     DSKSZ          ; (an output file's count is 0)
                ; (on into TOFAC)

; TOFAC (OO-2): LOFV, 4 bytes, the FAC's double (exact: 53 bits).
TOFAC:          LDA     #VT_DBL
                STA     VALTYP
                STZ     DFACL
                STZ     DFACL+1
                STZ     DFACL+2
                LDA     LOFV
                STA     DFACL+3
                LDA     LOFV+1
                STA     FACLO
                LDA     LOFV+2
                STA     FACLO+1
                LDA     LOFV+3
                STA     FACM1
                STZ     FACEXP         ; 0: zero
                ORA     FACLO
                ORA     FACLO+1
                ORA     DFACL+3
                BEQ     @x
                LDA     #$80 + 32
                STA     FACEXP
@n:             BIT     FACM1          ; normalised: the top bit set
                BMI     @s
                DEC     FACEXP
                ASL     DFACL+3
                ROL     FACLO
                ROL     FACLO+1
                ROL     FACM1
                BRA     @n
@s:             LDA     FACM1          ; positive: the top bit is the sign's
                AND     #$7F
                STA     FACM1
@x:             RTS

; DSKSZ (OO-2): LOFV the file's size in bytes on the disk: function 35's records (R0-R2 kept round it) x 128,
; less the last record's unused bytes if the open gave its byte count (LOFCNT,X, 1-127). X the file's number,
; kept.
DSKSZA:         LDA     #0             ; (OO-2: an append file's, R0-R2 as
                .byte   $2C            ; they are, no function 35, no count)
DSKSZ:          LDA     #F_SIZE
                PHA
                LDY     #FCB_RN + 2
@k:             LDA     (FDBP),Y
                STA     LOFRN - FCB_RN,Y
                DEY
                CPY     #FCB_RN
                BCS     @k
                PLA
                BEQ     @n
                TAY
                PHX
                JSR     FCBDOS
                PLX
@n:
                LDY     #FCB_RN        ; the records, 24 bits, to LOFV+1
@r:             LDA     (FDBP),Y
                STA     LOFV + 1 - FCB_RN,Y
                LDA     LOFRN - FCB_RN,Y
                STA     (FDBP),Y       ; (R0-R2 back)
                INY
                CPY     #FCB_RN + 3
                BNE     @r
                STZ     LOFV
                LDA     LOFCNT,X       ; a count, and a record: the records less
                AND     #$7F           ; one, x 128, and the count
                BEQ     @s
                LDY     LOFV+1
                BNE     @d
                LDY     LOFV+2
                BNE     @m
                LDY     LOFV+3
                BEQ     @s             ; (no records)
                DEC     LOFV+3
@m:             DEC     LOFV+2
@d:             DEC     LOFV+1
                ASL     A              ; the count, x 2 (x 256 then halved:
                STA     LOFV           ; x 128)
@s:             LSR     LOFV+3
                ROR     LOFV+2
                ROR     LOFV+1
                ROR     LOFV
                RTS

; ERDVGT (OO-2, an entry: ERDEVP, the IBM manual's ERDEV): RBL the code of the last physical error OODOS gave
; (appendix A's 1-9), 0 if none.
ERDVGT:
                LDA     ERDCOD         ; (the OODOS error's code, OODOS.ASM ERD816, 0 before any)
                BEQ     :+
                LDA     f:ERD2
:
                STA     RBL
                RTS

; LMXY (OO-2): Y the file's LMX's last byte, past LMX - 4 (X x 4 + 3: files 1-3), X 3: the copies'.
LMXY:           TXA
                ASL     A
                ASL     A
                ORA     #3
                TAY
                LDX     #3
                RTS

; FNUMX (OO-2): X the file's number, F_NUM (0-3: LOFCNT's, LMX's index).
FNUMX:          LDY     #F_NUM
                LDA     (FDBP),Y
                TAX
                RTS

; LOFINI (OO-2): a random file's size kept from its first PUT or LOF on (LMX, LOFCNT,X's bit 7 set): the disk's
; (DSKSZ), as the open found it. X kept.
LOFINI:         LDA     LOFCNT,X
                BMI     @x
                JSR     DSKSZ
                LDA     LOFCNT,X
                ORA     #$80
                STA     LOFCNT,X
                PHX
                JSR     LMXY           ; LOFV to LMX
@c:             LDA     LOFV,X
                STA     LMX - 4,Y
                DEY
                DEX
                BPL     @c
                PLX
@x:             RTS

; LOFPUT (OO-2): a PUT's end, record x LEN (FD_LOG x FD_SIZ, FD_LOGH its record's top byte since F3: MULHI),
; kept in LMX if it is past what LMX has (LOFINI first). DSKRND has checked it is within 32 MB. RBL, RBH, RDL,
; RDH, NHI used.
LOFPUT:         JSR     FNUMX
                JSR     LOFINI
                LDY     #FD_SIZ
                LDA     (FDBP),Y
                STA     RBL
                INY
                LDA     (FDBP),Y
                STA     RBH
                LDY     #FD_LOG
                LDA     (FDBP),Y
                STA     RDL
                INY
                LDA     (FDBP),Y
                STA     RDH
                LDY     #FD_LOGH       ; (the record's top byte)
                LDA     (FDBP),Y
                STA     NHI
                PHX
                JSR     RNDMUL
                JSR     MULHI
                PLX
                TXA                    ; Y: LMX's first byte
                ASL     A
                ASL     A
                TAY
                LDA     LMX - 4,Y      ; LMX less the end: a borrow, past it
                CMP     RNDPRD
                LDA     LMX - 3,Y
                SBC     RNDPRD+1
                LDA     LMX - 2,Y
                SBC     RNDPRD+2
                LDA     LMX - 1,Y
                SBC     RNDPRD+3
                BCS     @x
                JSR     LMXY           ; the end to LMX
@c:             LDA     RNDPRD,X
                STA     LMX - 4,Y
                DEY
                DEX
                BPL     @c
@x:             RTS

; MULHI (OO-2): RNDPRD + NHI x 65,536 x BX (LEN): NHI's bits from the lowest, BX shifted left a place a bit
; (MHA, 3 bytes), each set bit's MHA added to RNDPRD's high word, till no bit is left (one pass for NHI 1, eight
; at most); C set if the sum passes 32 bits. NHI used; X and Y kept.
MULHI:          CLC
                LDA     NHI
                BEQ     @x
                LDA     RBL
                STA     MHA
                LDA     RBH
                STA     MHA+1
                STZ     MHA+2
@l:             LSR     NHI
                BCC     @s
                CLC
                LDA     RNDPRD+2
                ADC     MHA
                STA     RNDPRD+2
                LDA     RNDPRD+3
                ADC     MHA+1
                STA     RNDPRD+3
                BCS     @x             ; past 32 bits
                LDA     MHA+2
                BNE     @o             ; (MHA past 16 bits: so is the sum)
@s:             LDA     NHI            ; (C clear here)
                BEQ     @x
                ASL     MHA
                ROL     MHA+1
                ROL     MHA+2
                BRA     @l
@o:             SEC
@x:             RTS

; DSKGPS: A the column. DSKGWD: A the width, 255 for a disk file. DSKSCW,
; DSKGCW: a disk file's comma width, nothing to set or get.
DSKGPS:         LDY     #F_POS
                LDA     (FDBP),Y
                RTS

DSKGWD:         LDA     #255
DSKSCW:
DSKGCW:         RTS

; --- DSKOPN (GIODSK.ASM 184) --------------------------------------------------------------

; DSKOPN: file OPNNUM opened on disk A (FILDEV: 0 the current drive, 1 A), FILMOD its mode, FILNAM its name, CX
; a random file's length (0 the default, a record, or /S:'s if smaller: OO-2; past MAXREC, OO-2: Illegal
; function call), which is its FIELD buffer's (INIFDB's FALLOC). The FDB (INIFDB: every mode, width 255, column
; 0) is FREFDB's until the file is open, so an error first frees it (FINPRT). Its FCB gets the drive, name and
; type, the rest zero. OUTPUT: no other file open of that name (CHKFOP), the old one deleted, a new one made
; (Too many files if the directory is full). INPUT, APPEND, random: opened; if it isn't there, APPEND and random
; make it, INPUT is File not found. Then: random, its buffer and fields zero; APPEND, at the end (APPFIN);
; INPUT, its first record read. FDBP returns at the FDB.
DSKOPN:         STA     ODEV           ; the device, till INIFDB
                LDA     FILMOD
                CMP     #MD_RND
                BNE     DSKOP2         ; not random
                LDA     RCL            ; a length asked for?
                ORA     RCH
                BNE     DSKOP1
                LDA     #DATPSC        ; else a record's bytes (OO-2:
                LDX     MAXREC+1       ; or /S:'s, if
                BNE     @d             ; smaller)
                CMP     MAXREC
                BCC     @d
                LDA     MAXREC
@d:             STA     RCL
DSKOP1:         LDA     MAXREC         ; OO-2: more than /S: is Illegal
                CMP     RCL            ; function call
                LDA     MAXREC+1
                SBC     RCH
                BCS     DSKOP2
                JMP     FCERR

DSKOP2:         LDA     RCL            ; PUSH CX: the length asked for
                STA     OLEN
                LDA     RCH
                STA     OLEN+1
                LDA     #255           ; DL: the width
                STA     RDL
                STZ     RDH            ; DH: the column
                LDX     #$FF           ; every mode is a disk's
                LDA     ODEV
                JSR     INIFDB
                LDA     FDBP
                STA     FREFDB
                LDA     FDBP+1
                STA     FREFDB+1
                LDY     #FCB_DV        ; the drive, the name and the type
                LDX     #0
@n:             LDA     FILNAM,X
                STA     (FDBP),Y
                INY
                INX
                CPX     #12
                BNE     @n
                LDA     #0             ; EX, S1, S2, RC (OO-2: MS-DOS's EX alone)
@x:             STA     (FDBP),Y
                INY
                CPY     #FCB_EX + 4
                BNE     @x
                LDY     #FCB_NR        ; CR and R0-R2
@r:             STA     (FDBP),Y
                INY
                CPY     #FCB_RN + 3
                BNE     @r
                LDY     #FD_SIZ
                LDA     OLEN
                STA     (FDBP),Y
                INY
                LDA     OLEN+1
                STA     (FDBP),Y
                JSR     SYSCHK
                JSR     SETBUF
                LDA     FILMOD
                CMP     #MD_APP
                BNE     NTOAPP
                JSR     CHKFOP
NTOAPP:         CMP     #MD_SQO
                BNE     OPNFIL
                JSR     CHKFOP
                LDY     #F_DELETE
                JSR     FCBDOS
MAKFIL:         LDY     #FCB_NR        ; OO-2: no count (CR 0, not open's $FF)
                LDA     #0
                STA     (FDBP),Y
                LDY     #F_MAKE
                JSR     FCBDOS
                INC     A              ; $FF: the directory is full
                BNE     OPNSET
                JMP     DERTMF

OPNFIL:         LDY     #FCB_NR        ; OO-2: CR $FF, the last record's byte
                LDA     #$FF           ; count back in it (OODOS 0.6), for
                STA     (FDBP),Y       ; OPNSET's LOFCNT (33 and 34 set CR)
                LDY     #F_OPEN
                JSR     FCBDOS
                INC     A
                BNE     OPNSET
                LDA     FILMOD
                CMP     #MD_APP        ; APPEND: made (the 8086's AL = MD_SQO
                BEQ     MAKFIL         ; here goes nowhere: FILMOD stays APPEND)
NTAPNF:         CMP     #MD_RND
                BNE     ER_FNF
                BRA     MAKFIL

ER_FNF:         JMP     DERFNF

; SYSCHK (the project's own): a SYS file of FILNAM's name isn't there for OPEN (and LOAD, SAVE, CHAIN,
; MERGE), as MS-DOS's FCB open passes over a system file and FILES, KILL and NAME do here: INPUT is File not
; found; OUTPUT, APPEND and random, which would delete it or make a second entry of its name, Path/File access
; error. A search (17, to DIRBUF; SETBUF's DMA address is set after it) for the name, in error mode $FF, so a
; physical error says nothing here: the open, the delete or the make that follows meets it as before, its
; function named.
SYSCHK:
; OODOS: FS_INFO of PATHA (OODOS.ASM PSYS), the file's identity to the FCB's name bytes for CHKFOP; its system
; flag (FSF_SYSTEM) as OODOS 1.x's SYS attribute.
                JSR     PSYS
                BCC     SYSCX
                LDA     FILMOD
                CMP     #MD_SQI
                BNE     :+
                JMP     DERFNF
:               LDA     #ERRPAE
                JMP     ERROR

SYSCX:          RTS

; OPNSET: open. (FCB_RC's 128: OO-2, CP/M's records are 128 bytes.) OO-2: the drive filled in, as MS-DOS's open
; does. F_CLOC (F_CLOCH too: OO-2), F_ORCT, F_BREM zero.
OPNSET:         LDY     #FCB_DV
                LDA     (FDBP),Y
                BNE     @drv
                LDY     #DRV_GET
                JSR     BDOS
                INC     A
                LDY     #FCB_DV
                STA     (FDBP),Y
@drv:           LDA     #0
                LDY     #F_CLOCH
                STA     (FDBP),Y
                LDY     #F_CLOC
@z:             STA     (FDBP),Y
                INY
                CPY     #F_CLOC + 4
                BNE     @z
                JSR     FNUMX          ; OO-2: LOF's: the count the open gave
                LDY     #FCB_NR        ; in CR, the size not yet kept (LOFINI)
                LDA     (FDBP),Y
                AND     #$7F           ; (128: a full record, 0)
                STA     LOFCNT,X
                LDA     FILMOD
                CMP     #MD_RND
                BEQ     RNDFIN
                CMP     #MD_APP
                BEQ     APPFIN
                CMP     #MD_SQI
                BNE     OPNFIN
                JSR     READS          ; the first record
OPNFIN:         STZ     FREFDB         ; open: FINPRT leaves it
                STZ     FREFDB+1
                RTS

; RNDFIN: FD_LOGH to the FDB's end zero (the FIELD buffer isn't: the 8086's
; count stops at FD_DAT, so it holds what the string space left there).
RNDFIN:         LDA     #0
                LDY     #FD_LOGH
@z:             STA     (FDBP),Y
                INY
                CPY     #FDBLEN
                BNE     @z
                BRA     OPNFIN

; APPFIN: APPEND at the file's end: an empty file is OUTPUT's. Else the last record read, the place set back to
; it, its bytes counted to the first ^Z (or its end: then the place on past it, the count 0), and the file is an
; output file with that many in its buffer. OO-2: the size is CP/M's records (function 35's R0-R2), a whole
; number, so the last is the size less one (the 8086's BAKURN for a size that is a multiple of 128). OO-2:
; OODOS keeps the last record's byte count (the open's, OPNSET's LOFCNT: 1-127, or 0 for all 128), so with no ^Z
; before it the place is set at that count, not past the record: APPEND writes after the bytes the file holds (a
; file another program wrote, or a random file).
APPFIN:         JSR     FNUMX
                LDA     LOFCNT,X       ;  the open's count kept first
                STA     APPLIM
                LDA     #$80           ; OO-2: an append file, for LOF
                STA     LOFCNT,X       ; (no count: DSKSZA's)
                LDY     #F_SIZE
                JSR     FCBDOS
                LDY     #FCB_RN
                LDA     (FDBP),Y
                INY
                ORA     (FDBP),Y
                INY
                ORA     (FDBP),Y
                BNE     NTZRF1
                LDY     #F_MODE
                LDA     #MD_SQO
                STA     (FDBP),Y
                BRA     OPNFIN

NTZRF1:         JSR     BAKURN         ; (a whole record: OO-2)
NOMTRC:         JSR     READS
                JSR     BAKURN
                STZ     APPCNT         ; DX: the bytes before the end
REDEOF:         LDA     APPLIM         ;  the file's count reached: its end
                BEQ     :+
                CMP     APPCNT
                BEQ     SETSQO
:               JSR     DSKINP
                BCS     SETSQM
                CMP     #ASCCTZ
                BEQ     SETSQO
                INC     APPCNT
                BRA     REDEOF

SETSQM:         STZ     APPCNT         ; the record's end: past it
                JSR     BAKURN
SETSQO:         LDY     #F_MODE
                LDA     #MD_SQO
                STA     (FDBP),Y
                LDY     #F_CLOC
                LDA     #0
                STA     (FDBP),Y
                INY
                STA     (FDBP),Y
                INY                    ; F_ORCT: the bytes in the buffer
                LDA     APPCNT
                STA     (FDBP),Y
                LDY     #F_POS
                LDA     #0
                STA     (FDBP),Y
                JMP     OPNFIN

; BAKURN: the random record back one.
BAKURN:         LDY     #FCB_RN
                LDA     (FDBP),Y
                SEC
                SBC     #1
                STA     (FDBP),Y
                INY
                LDA     (FDBP),Y
                SBC     #0
                STA     (FDBP),Y
                BCS     BAKRET
                INY
                LDA     (FDBP),Y
                DEC     A
                STA     (FDBP),Y
BAKRET:         RTS

; --- DSKCLS (GIODSK.ASM 330) --------------------------------------------------------------

; DSKCLS: an output file's ^Z put after its last byte, and its record written; then the file closed. OO-2: the
; last record's byte count kept with the file (function 30, f6': CP/M 3's, which OPNFIL's open gives back, for
; LOF): an output file's, the bytes in its last record with the ^Z; a random file's, its size's (LMX) last
; record's, once a PUT or a LOF has kept it.
DSKCLS:         STZ     CLSCNT
                LDY     #F_MODE
                LDA     (FDBP),Y
                CMP     #MD_RND
                BNE     @o
                JSR     FNUMX
                LDA     LOFCNT,X
                BPL     NOFORC
                TXA                    ; (X kept: the file's)
                ASL     A
                ASL     A
                TAY
                LDA     LMX - 4,Y      ; its low byte
                EOR     LOFCNT,X       ; (F2: kept only if it
                AND     #DATPSC - 1    ; changed, a PUT past the size at open: a
                BEQ     NOFORC         ; file only read, on a read-only drive too,
                EOR     LOFCNT,X       ; closes as before; bit 7 @k's)
                BRA     @k
@o:             CMP     #MD_SQO
                BNE     NOFORC
                LDA     #ASCCTZ
                JSR     FILOU4
                LDY     #F_ORCT
                LDA     (FDBP),Y
                BEQ     @k
                PHA
                JSR     WRITES
                PLA
@k:             ORA     #$80
                STA     CLSCNT
NOFORC:         JSR     SETBUF
                LDY     #F_CLOSE
                JSR     FCBDOS
                LDA     CLSCNT
                BPL     @x
                AND     #$7F
                LDY     #FCB_NR        ; CR the count, f6' set for function 30
                STA     (FDBP),Y
                LDY     #FCB_FN + 5
                LDA     (FDBP),Y
                ORA     #$80
                STA     (FDBP),Y
                LDY     #F_ATTRIB      ; (the FDB is freed next: f6' left)
                JSR     FCBDOS
@x:             JMP     FCBREL         ; OODOS: the handle closed (OODOS.ASM)

; --- DSKSIN, DSKINP (GIODSK.ASM 351) ------------------------------------------------------

; DSKSIN: the next byte in A, C set at the end: a ^Z is the end of a text
; file (not of a binary one).
DSKSIN:         JSR     DSKINP
                BCS     DSYEOF
                CMP     #ASCCTZ
                BNE     DSNEOF
                PHA
                LDY     #F_CODE
                LDA     (FDBP),Y
                CMP     #FC_BIN
                PLA
                BCS     DSNEOF         ; (FC_BIN, the highest: binary)
DSYEOF:         SEC
                RTS

DSNEOF:         CLC
                RTS

; DSKINP: the next byte of the file in A, C set at its end (a ^Z then). An
; output file has none (Input past end, INCHR's); the buffer's next, or the
; next record read into it first.
DSKINP:         LDY     #F_MODE
                LDA     (FDBP),Y
                CMP     #MD_RND
                BNE     SINP1
                JMP     SINP50         ; a random file's, from its FIELD buffer

SINP1:          LDY     #F_MODE
                LDA     (FDBP),Y
                CMP     #MD_SQO
                BEQ     FILLS1
                LDY     #F_BREM
                LDA     (FDBP),Y
                BEQ     FILLSQ
                DEC     A              ; one less left
                STA     (FDBP),Y
                INC     A
                EOR     #$FF           ; BX = F_ORCT - F_BREM
                SEC
                LDY     #F_ORCT
                ADC     (FDBP),Y
                CLC
                ADC     #DATOFS
                TAY
                LDA     (FDBP),Y
                CLC
                RTS

FILLSQ:         LDY     #F_ORCT
                LDA     (FDBP),Y
                BEQ     FILLS1
                JSR     READS
                BNE     SINP1
FILLS1:         LDA     #ASCCTZ
                SEC
                RTS

; SINP50 (GIODSK.ASM 403): a random file's next byte, its FIELD buffer's at
; FD_OPS (FOVCHK: FIELD overflow past its end), C clear. FOVCHK (410): the
; place one on, unless it is at FD_SIZ already: FIELD overflow.
SINP50:         JSR     FOVCHK
                JSR     FLDGET
                CLC
                RTS

FOVCHK:         LDY     #FD_OPS        ; BX: the place
                LDA     (FDBP),Y
                LDY     #FD_SIZ
                CMP     (FDBP),Y
                BNE     @on
                LDY     #FD_OPS + 1
                LDA     (FDBP),Y
                LDY     #FD_SIZ + 1
                CMP     (FDBP),Y
                BEQ     ER_FOV
@on:            LDY     #FD_OPS        ; one on
                LDA     (FDBP),Y
                CLC
                ADC     #1
                STA     (FDBP),Y
                INY
                LDA     (FDBP),Y
                ADC     #0
                STA     (FDBP),Y
                RTS

ER_FOV:         JMP     DERFOV

; FLDGET, FLDPUT (the project's own): the byte at FD_DAT - 1 + FD_OPS (the
; 8086's FD_DAT-1[BX+SI], FOVCHK's place) read to A, or written from A.
; FD_DAT is the FIELD buffer, in the TPA (GETDAT); PTR is kept, as the 8086
; keeps BX (OUTDO's caller may be walking a string by it). X and Y used.
FLDPUT:         PHA
                JSR     FLDSET
                PLA
                STA     (PTR)
                BRA     FLDRST

FLDGET:         JSR     FLDSET
                LDA     (PTR)
FLDRST:         PHA
                LDA     FLDSAV
                STA     PTR
                LDA     FLDSAV+1
                STA     PTR+1
                PLA
                RTS

FLDSET:         LDA     PTR
                STA     FLDSAV
                LDA     PTR+1
                STA     FLDSAV+1
                JSR     GETDAT
                CLC
                LDY     #FD_OPS
                ADC     (FDBP),Y
                STA     PTR
                TXA
                INY
                ADC     (FDBP),Y
                STA     PTR+1
                DECW    PTR
                RTS

; --- DSKSOT (GIODSK.ASM 422) --------------------------------------------------------------

; DSKSOT: A out. An input file takes none (an echo, Extra ignored: dropped);
; a random file's goes into its FIELD buffer, at FD_OPS (FOVCHK: FIELD
; overflow past its end), and its column moves. FILOU4: into the buffer, the
; record written first if it is full; then the column: a CR to 0, a
; printable byte on one. A kept (X and Y used: the 8086 keeps them all).
DSKSOT:         PHA
                LDY     #F_MODE
                LDA     (FDBP),Y
                CMP     #MD_SQI
                BEQ     FILOUX
                CMP     #MD_RND
                BNE     FILOU5
                JSR     FOVCHK         ; serial output to a random file
                PLA
                JSR     FLDPUT
                BRA     SOUTPS

FILOU4:         PHA
FILOU5:         LDY     #F_ORCT
                LDA     (FDBP),Y
                CMP     #DATPSC
                BNE     SOUT2
                JSR     WRITES
SOUT2:          LDY     #F_ORCT
                LDA     (FDBP),Y
                INC     A
                STA     (FDBP),Y
                CLC
                ADC     #DATOFS - 1
                TAY
                PLA
                STA     (FDBP),Y
SOUTPS:         LDY     #F_POS
                CMP     #13
                BNE     SOUT3
                PHA
                LDA     #0
                STA     (FDBP),Y
                PLA
                RTS

SOUT3:          CMP     #' '
                BCC     FILOX1
                PHA
                LDA     (FDBP),Y
                INC     A
                STA     (FDBP),Y
FILOUX:         PLA
FILOX1:         RTS

; --- DSKRND, GETSUB, PUTSUB (GIODSK.ASM 462) ---------------------------------------------

; DSKRND: GET or PUT, A the function (0 GET the next record, 1 PUT it, 2 GET record DX, from 1, 3 PUT it: NHI
; its top byte, RECNUM's), FDBP the file's FDB; RNDAL is the 8086's AL. OO-2: records are the IBM manual's 1 to
; 16,777,215 (pp. 113, 279, A-4: the source's JLE refuses past 32,767), 24 bits, FD_LOGH the top byte of FD_LOG.
; In one pass, every refusal before anything is stored, so a refused record leaves LOC and the next record as
; they were:
;   1. The record: the one given (0 is Bad record number), or the next,
;      FD_LOG + 1 with its carry into FD_LOGH (past 16,777,215: Bad record
;      number); kept in RNDREC;
;   2. The current, record - 1 (DX and NHI, NHI's borrow with it);
;   3. its first byte, current x FD_SIZ: DX the 128-byte record, BX the place
;      in it. LEN 128: the current itself, its 128-byte record past 262,143 Bad record number. Else RNDMUL (DX x
;      LEN) and MULHI (NHI x 65,536 x LEN), past 32 bits Bad record number; then its last byte, that + LEN - 1,
;      must be within CP/M 3's 32 MB (18 bits of 128-byte records, R2 its top ones), else Bad record number;
;      then doubled and split (/ 128), as the source's;
;   4. only then FD_LOG and FD_LOGH the record (LOC's), FD_OPS 0, and a PUT's
;      end kept for LOF (LOFPUT).
; Then the record is moved a 128-byte record at a time, CX bytes each (what
; is left of it, or of the record), between its FIELD buffer (LBUFF) and the
; FDB's buffer (PBUFF): GET reads each (GETSUB) and copies; PUT reads one it
; only partly fills, copies into it, and writes it (PUTSUB). RECRD is the
; 128-byte record, DX the bytes left, BX the place.
ER_BRN:         JMP     DERBRN         ; Bad record number

DSKRND:         STA     RNDAL
                AND     #RELFLG
                BNE     RAND1
                LDY     #FD_LOG        ; DX, NHI: the next, FD_LOG + 1
                SEC
                LDA     (FDBP),Y
                ADC     #0
                STA     RDL
                INY
                LDA     (FDBP),Y
                ADC     #0
                STA     RDH
                LDY     #FD_LOGH
                LDA     (FDBP),Y
                ADC     #0
                STA     NHI
                BCS     ER_BRN         ; OO-2: past 16,777,215
                BRA     RAND2

RAND1:          LDA     RDL            ; 0: Bad record number
                ORA     RDH
                ORA     NHI
                BEQ     ER_BRN
RAND2:          LDA     RDL            ; RNDREC: the record, stored at step 4
                STA     RNDREC
                LDA     RDH
                STA     RNDREC+1
                LDA     NHI
                STA     RNDREC+2
                LDA     RDL            ; DX, NHI: the current, from 0
                BNE     :+
                LDA     RDH
                BNE     @h
                DEC     NHI
@h:             DEC     RDH
:               DEC     RDL
                LDY     #FD_SIZ        ; BX: the record's length
                LDA     (FDBP),Y
                STA     RBL
                INY
                LDA     (FDBP),Y
                STA     RBH
                BNE     RANDM          ; logical = physical?
                LDA     RBL
                CMP     #DATPSC
                BNE     RANDM
RAND3:          STZ     RBL            ; BX: the place 0
                LDA     NHI            ; OO-2: past 128-byte record 262,143
                CMP     #4
                BCS     ER_BRN
                STA     RECRD+2
                BRA     RAND4

ER_BRM:         JMP     DERBRN         ; (Bad record number, in reach)

RANDM:          JSR     RNDMUL         ; the byte's place (OO-2: 32 bits)
                JSR     MULHI
                BCS     ER_BRM
                SEC                    ; OO-2: its last byte, + LEN - 1, within
                LDA     RBL            ; 32 MB (2^25)
                SBC     #1
                STA     RCL
                LDA     RBH
                SBC     #0
                STA     RCH
                CLC
                LDA     RNDPRD
                ADC     RCL
                LDA     RNDPRD+1
                ADC     RCH
                LDA     RNDPRD+2
                ADC     #0
                LDA     RNDPRD+3
                ADC     #0
                BCS     ER_BRM
                CMP     #2
                BCS     ER_BRM
                ASL     RNDPRD         ; x 2 (for / 128)
                ROL     RNDPRD+1
                ROL     RNDPRD+2
                ROL     RNDPRD+3
                LDA     RNDPRD+3       ; OO-2: the 128-byte record's top bits
                STA     RECRD+2        ; (CP/M 3's R2, 0-3)
                LDA     RNDPRD+2       ; DX: the 128-byte record
                STA     RDH
                LDA     RNDPRD+1
                STA     RDL
                LDA     RNDPRD         ; BX: the place in it
                LSR     A
                STA     RBL
                STZ     RBH
RAND4:          LDA     RDL            ; RECRD: the record
                STA     RECRD
                LDA     RDH
                STA     RECRD+1
                LDY     #FD_LOG        ; step 4: the record LOC's, the next's
                LDA     RNDREC
                STA     (FDBP),Y
                INY
                LDA     RNDREC+1
                STA     (FDBP),Y
                LDY     #FD_LOGH
                LDA     RNDREC+2
                STA     (FDBP),Y
                LDY     #FD_OPS        ; the output place 0
                LDA     #0
                STA     (FDBP),Y
                INY
                STA     (FDBP),Y
                LDA     RNDAL          ; OO-2: a PUT's end kept for LOF (LOFPUT)
                AND     #PGFLAG
                BEQ     :+
                LDA     RBL
                PHA
                JSR     LOFPUT
                PLA
                STA     RBL
                STZ     RBH
:               JSR     GETDAT         ; LBUFF: the FIELD buffer
                STA     LBUFF
                STX     LBUFF+1
                LDY     #FD_SIZ        ; DX: the bytes to move, its length
                LDA     (FDBP),Y
                STA     RDL
                INY
                LDA     (FDBP),Y
                STA     RDH
NXTOPD:         CLC                    ; PBUFF: the FDB's buffer + BX
                LDA     FDBP
                ADC     #DATOFS
                STA     PBUFF
                LDA     FDBP+1
                ADC     #0
                STA     PBUFF+1
                CLC
                LDA     PBUFF
                ADC     RBL
                STA     PBUFF
                BCC     :+
                INC     PBUFF+1
:               SEC                    ; CX: the bytes left in it
                LDA     #DATPSC
                SBC     RBL
                STA     RCL
                STZ     RCH
                LDA     RDH            ; the smaller of that and DX
                BNE     DATMOF
                LDA     RCL
                CMP     RDL
                BCC     DATMOF
                LDA     RDL
                STA     RCL
DATMOF:         LDA     RNDAL
                AND     #PGFLAG
                BEQ     FIVDRD         ; GET
                LDA     RCL            ; a whole record: no need to read it
                CMP     #DATPSC
                BCS     NOFVRD
                JSR     GETSUB
NOFVRD:         LDA     LBUFF          ; the FIELD buffer's bytes into it
                STA     PTR
                LDA     LBUFF+1
                STA     PTR+1
                LDA     PBUFF
                STA     PTR2
                LDA     PBUFF+1
                STA     PTR2+1
                JSR     RNDCPY
                JSR     PUTSUB         ; written
                BRA     NXFVBF

FIVDRD:         JSR     GETSUB         ; read, and its bytes to the FIELD buffer
                LDA     PBUFF
                STA     PTR
                LDA     PBUFF+1
                STA     PTR+1
                LDA     LBUFF
                STA     PTR2
                LDA     LBUFF+1
                STA     PTR2+1
                JSR     RNDCPY
NXFVBF:         INC     RECRD          ; the next record (OO-2: 18 bits)
                BNE     :+
                INC     RECRD+1
                BNE     :+
                INC     RECRD+2
:
                CLC                    ; LBUFF on, DX less, by CX
                LDA     LBUFF
                ADC     RCL
                STA     LBUFF
                BCC     :+
                INC     LBUFF+1
:               SEC
                LDA     RDL
                SBC     RCL
                STA     RDL
                LDA     RDH
                SBC     #0
                STA     RDH
                STZ     RBL            ; from its start
                ORA     RDL
                JNE     NXTOPD         ; more to move
                RTS

; RNDCPY (the project's own: the 8086's REP MOVSW and MOVSB): CX (at most
; 128) bytes from PTR to PTR2.
RNDCPY:         LDY     #0
@c:             CPY     RCL
                BEQ     @x
                LDA     (PTR),Y
                STA     (PTR2),Y
                INY
                BRA     @c
@x:             RTS

; RNDMUL (the project's own: the 8086's MUL): RNDPRD (4 bytes) = BX x DX,
; unsigned, by shifts and adds.
RNDMUL:         STZ     RNDPRD+2
                STZ     RNDPRD+3
                LDA     RDL
                STA     RNDPRD
                LDA     RDH
                STA     RNDPRD+1
                LDX     #16
@l:             LDA     RNDPRD         ; the multiplier's low bit
                LSR     A
                BCC     @s
                CLC
                LDA     RNDPRD+2
                ADC     RBL
                STA     RNDPRD+2
                LDA     RNDPRD+3
                ADC     RBH
                STA     RNDPRD+3
@s:             ROR     RNDPRD+3
                ROR     RNDPRD+2
                ROR     RNDPRD+1
                ROR     RNDPRD
                DEX
                BNE     @l
                RTS

; PUTSUB: record RECRD written from the buffer; GETSUB: read into it (PGSUB1). A read is always made: the
; source's test of FD_PHY, the record the buffer holds, which nothing set after RNDFIN zeroed it, took 128-byte
; record 65,535 alone for the buffer's and skipped its read (OO-2: the test dropped, FD_PHY now FD_LOGH). F_CLOC
; the record (READS and WRITES step it), F_ORCT and F_BREM 128 (READS sets them by its read), CP/M's R0-R1 the
; record and R2 its top bits (OO-2: 18 in all); then WRITES, or READS: a record past the file's end comes back
; zeros, F_ORCT 0 (X1). RNDAL's DIRFLG is set or cleared, as the 8086's AL.
PUTSUB:         LDA     RNDAL
                ORA     #DIRFLG
                BRA     PGSUB1

GETSUB:         LDA     RNDAL
                AND     #$FF - DIRFLG
PGSUB1:         STA     RNDAL
NTREDS:         LDY     #F_CLOC        ; CURLOC: the record
                LDA     RECRD
                STA     (FDBP),Y
                INY
                LDA     RECRD+1
                STA     (FDBP),Y
                LDY     #F_CLOCH       ; (OO-2: its top bits)
                LDA     RECRD+2
                STA     (FDBP),Y
                LDA     #DATPSC
                LDY     #F_ORCT
                STA     (FDBP),Y
                INY                    ; F_BREM
                STA     (FDBP),Y
                LDY     #FCB_RN        ; the random record
                LDA     RECRD
                STA     (FDBP),Y
                INY
                LDA     RECRD+1
                STA     (FDBP),Y
                INY
                LDA     RECRD+2        ; OO-2: R2 the record's top bits
                STA     (FDBP),Y
                LDA     RNDAL
                AND     #DIRFLG
                BEQ     GET1
                JMP     WRITES

GET1:           JMP     READS

; --- READS, WRITES, SETBUF, ACCFIL (GIODSK.ASM 599) ---------------------------------------

; READS ($READS): the next record into the buffer (zeroed first), F_CLOC
; one on (CLOCUP). F_ORCT and F_BREM 128, or 0 at the end (any code but 0):
; Z set then.
READS:          JSR     CLOCUP
                LDA     #0
                LDY     #DATOFS
@z:             STA     (FDBP),Y
                INY
                CPY     #DATOFS + DATPSC
                BNE     @z
                JSR     SETBUF
                LDY     #F_READRAND
                JSR     ACCFIL
                TAX
                LDA     #0             ; the end: none
                CPX     #0
                BNE     READ1
                LDA     #DATPSC
READ1:          LDY     #F_ORCT
                STA     (FDBP),Y
                INY                    ; F_BREM
                STA     (FDBP),Y
                CMP     #0
                RTS

; WRITES ($WRITS): the buffer written as the next record, F_ORCT 0, F_CLOC
; one on. ACCFIL's 1 is Device I/O Error; 2 Disk full (the file made input,
; so CLOSE doesn't try again); $FF Too many files. A kept.
WRITES:         PHA
                LDY     #F_ORCT
                LDA     #0
                STA     (FDBP),Y
                JSR     SETBUF
                LDY     #F_WRITERAND
                JSR     ACCFIL
                CMP     #255
                BEQ     ER_TMF
                DEC     A
                BEQ     ER_IOE
                DEC     A
                BNE     WRITE1
                LDY     #F_MODE
                LDA     #MD_SQI
                STA     (FDBP),Y
                JMP     DERDFL

WRITE1:         JSR     CLOCUP
                PLA
                RTS

; CLOCUP (the project's own): F_CLOC one on, its carry into F_CLOCH (OO-2: 24 bits, so LOC counts a file's
; 128-byte records to CP/M 3's 262,144, where the source's 16 bits went negative past 32,767).
CLOCUP:         LDY     #F_CLOC
                LDA     (FDBP),Y
                INC     A
                STA     (FDBP),Y
                BNE     @x
                INY
                LDA     (FDBP),Y
                INC     A
                STA     (FDBP),Y
                BNE     @x
                LDY     #F_CLOCH
                LDA     (FDBP),Y
                INC     A
                STA     (FDBP),Y
@x:             RTS

ER_TMF:         JMP     DERTMF

ER_IOE:         JMP     DERIOE

; ACCFIL: function Y (33 or 34) on the FCB, its random record one on. 34's
; codes mapped: 0 none; 5 Too many files (the directory full); 3 (the
; extent not closed) 1; any other 2 (the disk full). 33's: 3 is 0 (MS-DOS's
; part record; CP/M's 3 is CP/M 2's extent, mapped so too). A the code.
ACCFIL:         STY     ACCFN
                JSR     FCBDOS
                PHA
                LDY     #FCB_RN
                LDA     (FDBP),Y
                INC     A
                STA     (FDBP),Y
                BNE     ACCFL1
                INY
                LDA     (FDBP),Y
                INC     A
                STA     (FDBP),Y
                BNE     ACCFL1
                INY                    ; R2
                LDA     (FDBP),Y
                INC     A
                STA     (FDBP),Y
ACCFL1:         PLA
                LDY     ACCFN
                CPY     #F_WRITERAND
                BNE     ACCFL2
                CMP     #0
                BEQ     ACCRET
                CMP     #5
                BEQ     ER_TMF
                CMP     #3
                BNE     @full
                LDA     #1
                RTS
@full:          LDA     #2
                RTS

ACCFL2:         CMP     #3
                BNE     ACCRET
                LDA     #0
ACCRET:         RTS

; SETBUF: the DMA address the buffer's,.
SETBUF:         CLC
                LDA     FDBP
                ADC     #DATOFS
                PHA
                LDA     FDBP+1
                ADC     #0
                TAX
                PLA
                LDY     #F_DMAOFF
                JMP     BDOS

; FCBDOS (the project's own): function Y on FDBP's FCB (the 8086's LEA DX,
; F_FCB[SI] and CALLOS). A the result.
FCBDOS:         CLC
                LDA     FDBP
                ADC     #F_FCB
                PHA
                LDA     FDBP+1
                ADC     #0
                TAX
                PLA
                JMP     PBDOS

; PBDOS (the project's own, the OEM's): JSR BDOS, then a physical error made GW-BASIC's. OO-2: GWINIT sets error
; mode $FE (function 45), so the BDOS says a physical error (its two lines) and returns A = $FF with X its code,
; where the default mode would end GW-BASIC. A result code's $FF has X 0 (or X $FF: a block refused) and comes
; back as it is. The codes are made errors as the 8086's DSKERR makes MS-DOS's critical errors (GIO86.ASM 2165):
; Read Only, its write protect, Disk write protected (70); Invalid Drive (a drive with no image), its drive not
; ready, Disk not Ready (71); Disk I/O, and the codes OODOS doesn't give, its others, Disk media error (72).
; MS-DOS raises no critical error for the rest but answers the FCB call; here: File R/O and Password Error,
; access refused, Path/File access error (75); File Exists, File already exists (58); ? in Filename, Bad file
; name (64). A and X are kept; the flags aren't (A is tested after it, as after JSR BDOS).
PBDOS:          JSR     BDOS
                CMP     #$FF
                BNE     PBDOSR
                CPX     #PHYEND - PHYTAB + 1
                BCS     PBDOSR         ; X past 9: not a physical error
                CPX     #0
                BEQ     PBDOSR         ; X 0: a result code's $FF
PHYERR:
                JSR     ERD816         ; (the OODOS error's code and the volume's name, OODOS.ASM's)
                STX     ERDCOD         ; OO-2: ERDEV's (ERDEVP, by ERDVGT)
                LDA     CS PHYTAB - 1,X ; (PHYERR, OEMCOM.ASM RAISE)
                JMP     ERROR

PBDOSR:         RTS

; --- CHKFOP (GIODSK.ASM 714) --------------------------------------------------------------

; CHKFOP: File already open if another FDB has this one's drive, name and type (upper case alike); its drive 0
; made the current one first. A kept. OO-2: the table's FDBs in use (F_MODE not 0) and a disk's (F_DEV not
; negative), where the 8086 walks its chain; PTR is the 8086's DI; the bytes compared without CP/M's attribute
; bits.
CHKFOP:         PHA
                LDY     #FCB_DV
                LDA     (FDBP),Y
                BNE     NTCRDV
                LDY     #DRV_GET
                JSR     BDOS
                INC     A
                LDY     #FCB_DV
                STA     (FDBP),Y
NTCRDV:         STZ     CHKN
CHKNFL:         LDA     CHKN
                CMP     #NMFILE + 1
                BCS     CHKFLX
                ASL     A
                TAX
                LDA     CS FDBTAB,X
                STA     PTR
                LDA     CS FDBTAB+1,X
                STA     PTR+1
                LDY     #F_MODE
                LDA     (PTR),Y
                BEQ     IGNTFL         ; (free: no FDB in the chain)
                LDY     #F_DEV         ; OO-2: a device's FDB (LPT1:, COM1:...)
                LDA     (PTR),Y        ; may keep a closed file's FCB from
                BMI     IGNTFL         ; before; the 8086's has none (W2)
                LDA     PTR
                CMP     FDBP
                BNE     :+
                LDA     PTR+1
                CMP     FDBP+1
                BEQ     IGNTFL         ; itself
:               LDY     #F_FCB
CMPLOP:         LDA     (FDBP),Y       ; OO-2: CP/M's attribute bits (the
                AND     #$7F           ; high bits F_OPEN leaves in the name
                JSR     MAKUPC         ; and type) off, as CP/M matches names
                STA     T0
                LDA     (PTR),Y
                AND     #$7F
                JSR     MAKUPC
                CMP     T0
                BNE     IGNTFL         ; NTSAME
                INY
                CPY     #F_FCB + 12
                BNE     CMPLOP
                JMP     DERFAO

IGNTFL:         INC     CHKN
                BRA     CHKNFL

CHKFLX:         PLA
                RTS

MAKUPC:         CMP     #'a'
                BCC     NOTLC
                CMP     #'z' + 1
                BCS     NOTLC
                AND     #$FF - ' '
NOTLC:          RTS

; --- CMPFBC (GIODSK.ASM 823) -------------------------------------------------------------

; CMPFBP (the project's own, WRTFIN's part, FIVEO.ASM 769): OUTDO's run to PTRFIL's file first (FLUSHR: FD_OPS
; then counts what WRITE # sent). Then, as WRTFIN tests it: not a file (the console, or LPT1: OO-2, the 8086
; reads F_DEV wherever PTRFIL is), not a disk's (F_DEV negative), or not random: C clear. Else CMPFBC: BX its
; record's size (GETFSZ: FD_SIZ), DX its place (GETFPS: FD_OPS); then BX less DX less 2 (CRLFSQ, the CR and LF
; still to come), C set if that isn't negative (the 8086's carry from its ADD): the spaces that pad the record.
CMPFBP:         JSR     FLUSHR
                LDA     PTRFIL+1       ; an FDB in RAM?
                CMP     #FDB_HI
                BCC     NTRNDW
                CMP     #$FF
                BEQ     NTRNDW
                STA     FDBP+1
                LDA     PTRFIL
                STA     FDBP
                LDY     #F_DEV         ; a disk's
                LDA     (FDBP),Y
                BMI     NTRNDW
                LDY     #F_MODE        ; random
                LDA     (FDBP),Y
                CMP     #MD_RND
                BNE     NTRNDW
                JSR     CMPFBC
                SEC                    ; BX - DX - 2
                LDA     RBL
                SBC     RDL
                STA     RBL
                LDA     RBH
                SBC     RDH
                STA     RBH
                SEC
                LDA     RBL
                SBC     #2
                STA     RBL
                LDA     RBH
                SBC     #0
                STA     RBH
                RTS                    ; C: not negative

NTRNDW:         CLC
                RTS

; --- DFSTLD (GIODSK.ASM 783) --------------------------------------------------------------

; DFSTLD: CX bytes at most from PTRFIL's file (file 0, its first bytes read) to the physical address at
; LDBLK+8-10 (FSTLOD gives its BX's, by function 73; BLOAD its run's, DSRUN), which moves on past them, as BX
; does; C set if the file ended first. OO-2 (W2): the 8086 reads the bytes from the second on by one random
; block read of 1-byte records; CP/M's records are 128 bytes, so:
;   1. The bytes the buffer has left of the first record, as many as CX
;      takes (BUFCPY: by DM_COPY from the buffer's physical address);
;   2. whole records by function 83's DM_LOAD, from the next (R0-R2),
;      straight to their place, as many as fit in CX whole;
;   3. if CX has room for part of one more, that record read into the
;      buffer (READS), and only the bytes CX takes copied (BUFCPY).
; So nothing is written at or past the start + CX, however the file ends.
; A DM_LOAD that fails is Device I/O error.
DFSTLD:         LDA     PTRFIL
                STA     FDBP
                LDA     PTRFIL+1
                STA     FDBP+1
                JSR     BUFPHY
                JSR     BUFCPY
                LDA     RCL            ; the whole records: CX / 128
                ASL     A
                LDA     RCH
                ROL     A
                STA     LDBLK+6
                LDA     #0
                ROL     A
                STA     LDBLK+7
                ORA     LDBLK+6
                BEQ     DFSTL3
                LDA     #DM_LOAD
                STA     LDBLK
                CLC                    ; the FCB
                LDA     FDBP
                ADC     #F_FCB
                STA     LDBLK+1
                LDA     FDBP+1
                ADC     #0
                STA     LDBLK+2
                LDY     #FCB_RN        ; the first, the next record
                LDX     #0
@rn:            LDA     (FDBP),Y
                STA     LDBLK+3,X
                INY
                INX
                CPX     #3
                BNE     @rn
                LDA     #<LDBLK
                LDX     #>LDBLK
                LDY     #O_DMA
                JSR     PBDOS
                STA     LDRES          ; 0 all, 1 the file ended first
                CMP     #2
                BCS     DFSTER
                LDY     #FCB_RN        ; the next record: the first + those loaded
                CLC
                LDA     LDBLK+3
                ADC     LDBLK+6
                STA     (FDBP),Y
                INY
                LDA     LDBLK+4
                ADC     LDBLK+7
                STA     (FDBP),Y
                INY
                LDA     LDBLK+5
                ADC     #0
                STA     (FDBP),Y
                LDA     LDBLK+6        ; on by 128 x those loaded
                LSR     LDBLK+7
                ROR     A
                STA     T1             ; (x 128: the high byte, and the low's bit 7)
                LDA     #0
                ROR     A
                STA     T0
                JSR     ADVN
                LDA     LDRES
                BNE     DFSTEF         ; the file ended
DFSTL3:         LDA     RCL            ; room for part of one more?
                ORA     RCH
                BEQ     DFSTNE
                JSR     READS
                BEQ     DFSTEF         ; none: the end
                JSR     BUFCPY
DFSTNE:         CLC
                RTS

DFSTEF:         SEC
                RTS

DFSTER:         JMP     DERIOE

; BUFCPY (the project's own): the bytes left in FDBP's buffer (F_BREM), as
; many as CX takes, to LDBLK+8-10 by DM_COPY (BXFER): it, BX and CX on, and
; F_BREM less.
BUFCPY:         LDY     #F_BREM
                LDA     (FDBP),Y
                BEQ     @x
                STA     T0             ; T0: F_BREM, or CX if less
                STZ     T1
                LDA     RCH
                BNE     @n
                LDA     RCL
                BEQ     @x             ; CX 0
                CMP     T0
                BCS     @n
                STA     T0
@n:             LDA     (FDBP),Y       ; F_ORCT - F_BREM: the next byte's place
                EOR     #$FF
                SEC
                LDY     #F_ORCT
                ADC     (FDBP),Y
                PHA
                LDY     #F_BREM        ; F_BREM less
                LDA     (FDBP),Y
                SEC
                SBC     T0
                STA     (FDBP),Y
                PLA
                LDX     #0             ; from the buffer
                JMP     BXFER
@x:             RTS

; BUFPHY: BBUF, FDBP's buffer's physical address (function 73,).
BUFPHY:         CLC
                LDA     FDBP
                ADC     #DATOFS
                PHA
                LDA     FDBP+1
                ADC     #0
                TAX
                PLA
                LDY     #BBUF - LDBLK - 8
; P73: the CPU address A/X's physical address (function 73's paragraph x
; 16 + offset), at LDBLK+8-10 + Y. A refusal is Device I/O error (there is
; none for the workspace or this block).
P73:            STA     LDPHY
                STX     LDPHY+1
                PHY
                LDA     #<LDPHY
                LDX     #>LDPHY
                LDY     #O_PHYSADDR
                JSR     BDOS
                PLY
                CMP     #0
                BNE     DFSTER
                LDA     LDPHY+2        ; the paragraph x 16
                STA     T0
                LDA     LDPHY+3
                STA     T1
                STZ     T2
                LDX     #4
@x16:           ASL     T0
                ROL     T1
                ROL     T2
                DEX
                BNE     @x16
                LDA     T0             ; + the offset (0-15)
                ORA     LDPHY
                STA     LDBLK+8,Y
                LDA     T1
                STA     LDBLK+9,Y
                LDA     T2
                STA     LDBLK+10,Y
                RTS

; BXFER: T0 bytes (1-128) by function 83's DM_COPY between the buffer's byte A (BBUF + A) and LDBLK+8-10: X 0
; from the buffer (DFSTLD's), 3 to it (BSAVE's): the buffer's address goes to BDM+1+X. Then ADVN.
BXFER:          CLC
                ADC     BBUF
                STA     BDM+1,X
                LDA     BBUF+1
                ADC     #0
                STA     BDM+2,X
                LDA     BBUF+2
                ADC     #0
                STA     BDM+3,X
                TXA                    ; the other side: LDBLK+8-10
                EOR     #3
                TAX
                LDY     #0
@d:             LDA     LDBLK+8,Y
                STA     BDM+1,X
                INX
                INY
                CPY     #3
                BNE     @d
@go:            LDA     T0
                STA     BDM+7
                STZ     BDM+8
                LDA     #DM_COPY
                STA     BDM
                LDA     #<BDM
                LDX     #>BDM
                LDY     #O_DMA
                JSR     BDOS
; ADVN: LDBLK+8-10 and BX on by T1:T0, CX less.
ADVN:           CLC
                LDA     LDBLK+8
                ADC     T0
                STA     LDBLK+8
                LDA     LDBLK+9
                ADC     T1
                STA     LDBLK+9
                BCC     :+
                INC     LDBLK+10
:               CLC
                LDA     RBL
                ADC     T0
                STA     RBL
                LDA     RBH
                ADC     T1
                STA     RBH
                SEC
                LDA     RCL
                SBC     T0
                STA     RCL
                LDA     RCH
                SBC     T1
                STA     RCH
                RTS

; --- PROSAV, PENCOD, PDECOD (GIODSK.ASM 814) ----------------------------------------------

; PROSAV: SAVE name,P: past the "P", TEMP there; the line pointers back to numbers (SCCPTR), the
; program encoded (PENCOD), saved with 254 first (BINPSV, which closes file 0), decoded again (PDECOD); TXTPTR
; from TEMP.
PROSAV:         JSR     CHRGTR
                LDA     TXTPTR
                STA     TEMP
                LDA     TXTPTR+1
                STA     TEMP+1
                JSR     SCCPTR
                JSR     PENCOD
                LDA     #254
                JSR     BINPSV
                JSR     PDECOD
                JMP     GTMPRT

; PENCOD: each byte of the text, TXTTAB to VARTAB, less CH, XORed with
; PRKEY1's byte CL and PRKEY2's byte CH, plus CL; CL counts 11 down to 1 and
; again (N1), CH 13 down to 1 (N2), each byte. PDECOD (PROLOD) undoes it:
; less CL, XOR CH's, XOR CL's, plus CH. PTR is the 8086's DX.
PENCOD:         JSR     PRINIT
ENCDBL:         JSR     PREND
                BEQ     PRRET
                LDA     (PTR)
                SEC
                SBC     PRCH
                LDX     PRCL
                EOR     CS PRKEY1-1,X
                LDX     PRCH
                EOR     CS PRKEY2-1,X
                CLC
                ADC     PRCL
                STA     (PTR)
                JSR     PRNEXT
                BRA     ENCDBL

PDECOD:         JSR     PRINIT
DECDBL:         JSR     PREND
                BEQ     PRRET
                LDA     (PTR)
                SEC
                SBC     PRCL
                LDX     PRCH
                EOR     CS PRKEY2-1,X
                LDX     PRCL
                EOR     CS PRKEY1-1,X
                CLC
                ADC     PRCH
                STA     (PTR)
                JSR     PRNEXT
                BRA     DECDBL

PRRET:          RTS

; (The 8086's loop's parts, the project's own: both counters set, PTR at
; TXTTAB; Z set at VARTAB; PTR on and the counters down, each back to its
; start at 0.)
PRINIT:         LDA     #N1
                STA     PRCL
                LDA     #N2
                STA     PRCH
                LDA     TXTTAB
                STA     PTR
                LDA     TXTTAB+1
                STA     PTR+1
                RTS

PREND:          LDA     PTR
                CMP     VARTAB
                BNE     :+
                LDA     PTR+1
                CMP     VARTAB+1
:               RTS

; CMPFBC: BX FD_SIZ (GETFSZ), DX FD_OPS (GETFPS), FDBP's.
CMPFBC:         LDY     #FD_OPS        ; GETFPS
                LDA     (FDBP),Y
                STA     RDL
                INY
                LDA     (FDBP),Y
                STA     RDH
                LDY     #FD_SIZ        ; GETFSZ
                LDA     (FDBP),Y
                STA     RBL
                INY
                LDA     (FDBP),Y
                STA     RBH
                RTS

PRNEXT:         INCW    PTR
                DEC     PRCL
                BNE     :+
                LDA     #N1
                STA     PRCL
:               DEC     PRCH
                BNE     :+
                LDA     #N2
                STA     PRCH
:               RTS

; PRODIR (GIODSK.ASM 915): a direct line (CURLIN $FFFF) of a protected program (PROFLG) is Illegal function call
; (PROCHK's, inline here: the editor has its own). The flags kept; A used.
PRODIR:         PHP
                LDA     CURLIN
                AND     CURLIN+1
                INC     A
                BNE     :+
                LDA     PROFLG
                BNE     @fc
:               PLP
                RTS
@fc:            JMP     FCERR

; --- PROCHK (GIODSK.ASM 922) --------------------------------------------------------------

; PROCHK: Illegal function call if the program is protected (PROFLG: a SAVE
; ,P loaded), so it can't be listed, edited or changed. The flags kept, as
; the 8086's PUSHF keeps them; A used.
PROCHK:         PHP
                LDA     PROFLG
                BNE     :+
                PLP
                RTS
:               JMP     FCERR

; --- FILES, KILL, NAME (GIODSK.ASM 931) --------------------------------------------------

; FILESP: FILES [name] (GIODSK.ASM 949): the names in the directory that match the name, or with none every file
; of the current drive ("*.*"), with "d:" alone every file of that drive ("d:*.*"); "*" and "?" are wild cards.
; Each is printed as the 8086 prints MS-DOS's: its 8 characters, "." (a blank if the type is blank) and its 3,
; then a blank, or a new line when the next would end past the width; File not found if none matches. The
; directory's records come to DIRBUF (the 8086's FILNA2, its DTA), the DMA address (OO-2: CP/M's search gives a
; 128-byte record, the entry at DIRBUF + 32 A, its name and type at +1, the attributes in their bit 7, which is
; taken off). OO-2: PTRWID and PTRGPS are the math's; FILES's output is the console's (a statement starts with
; PTRFIL 0), so its width and column are theirs, LINLEN and TTYPOS. Z from CHRGTR: nothing follows. KILL, NAME
; (OODOS, (a)): the names paths (OODOS.ASM PATHCP). KILL with "*" or "?" deletes each file of the folder that
; matches (KILW); without, the one file, found (not a folder, not a system file: File not found) and not open
; (CHKFOP). NAME: the old name so, then the new; FS_RENAME (RENAM) gives File already exists and Rename across
; disks.
KILL:          JSR     NAMFIL
                LDA     #1
                JSR     PATHCP
                BCS     NA_NM8
                LDA     PWILD
                BEQ     :+
                JMP     KILW
:               JSR     OLDCHK
                JMP     KILONE

NAME:          JSR     NAMFIL
                LDA     #0
                JSR     PATHCP
                BCS     NA_NM8
                JSR     OLDCHK
                JSR     PATHAB
                JSR     SYNCHR         ; "AS"
                .byte   'A'
                JSR     SYNCHR
                .byte   'S'
                JSR     NAMFIL
                LDA     #0
                JSR     PATHCP
                BCS     NA_NM8
                JMP     RENAM

NA_NM8:         JMP     DERIFN

; OLDCHK: PATHA a file that is there (PSYS, FILNAM for its FCB), not a
; system file, and not open (CHKFOP).
OLDCHK:         JSR     FCBFDB
                LDA     #1
                STA     FILNAM
                JSR     PSYS
                BCS     :+
                LDA     PFOUND
                CMP     #1
                BNE     :+
                JMP     CHKFOP
:               JMP     DERFNF

; NAMFIL (GIODSK.ASM 1106): a file name for NAME, KILL or FILES, a string
; formula (Type mismatch if not), its temporary freed: PTR2 its text, RCL
; its length (the 8086's SI and CX); a null one is Bad file name. TXTPTR
; past it.
NAMFIL:         JSR     FRMEVL
                JSR     FRESTR         ; BX: the descriptor
NAMFL2:         LDA     (RBL)
                BEQ     ER_NMF         ; JCXZ ER_NMF
                STA     RCL
                LDY     #1
                LDA     (RBL),Y
                STA     PTR2
                INY
                LDA     (RBL),Y
                STA     PTR2+1
                RTS

ER_NMF:         JMP     DERIFN         ; DERNMF, "Bad file name"

; FCBFDB, FDBP at FILNAM less F_FCB, so CHKFOP takes FILNAM for an FDB's FCB.
FCBFDB:         LDA     #<(FILNAM - F_FCB)
                STA     FDBP
                LDA     #>(FILNAM - F_FCB)
                STA     FDBP+1
                RTS

; --- RESET (GIODSK.ASM 1179) --------------------------------------------------------------

; RESET (nothing may follow it): every file closed, the disks reset
; (function 13), the current drive as it was (25, then 14).
RESET:         BNE     RESETX
                JSR     CLSALP
                LDY     #DRV_GET
                JSR     BDOS
                PHA
                LDY     #DRV_ALLRESET
                JSR     PBDOS
                PLA
                LDY     #DRV_SET
                JSR     BDOS
RESETX:         RTS

; --- SYSTEM (GIODSK.ASM 1200) -------------------------------------------------------------

; SYSTEM (nothing may follow it): back to OODOS, every file closed first
; (CLSALL). GWTERM, the OEM's part: the console mode as it was, and what was
; typed ahead drained, so the CCP doesn't get it (X2: while function 11 says
; a key waits, function 6 reads and drops it). (GIOTRM, the devices' end,
; has nothing to do: the disk is the only device.)
SYSTEM:         BEQ     :+
                RTS
:               JSR     CLSALL
SYSTME:         JSL     B_SNDINI         ; the sound card given back
                JSR     DRAIN
                EXIT

DRAIN:          LDY     #C_STAT
                JSR     BDOS
                CMP     #0
                BEQ     @x
                LDA     #$FF
                LDY     #C_RAWIO
                JSR     BDOS
                BRA     DRAIN
@x:             RTS

.rodata

; PHYTAB: the error for each physical error's code, 1-9 (PBDOS).
PHYTAB:         .byte   ERRDME, ERRDWP, ERRPAE, ERRDNR ; Disk I/O, Read Only, File R/O, Invalid Drive
                .byte   ERRDME, ERRDME, ERRPAE ; (5, 6), Password Error
                .byte   ERRFAX, ERRNMX ; File Exists, ? in Filename
                .byte   55, 67, 76, 61 ; OODOS's (OODOS.ASM EMAP): File already open, Too many
                                       ; files, Path not found, Disk full
PHYEND:
; DSKDSP (GIODSK.ASM 49): the disk's functions, by G_*.
DSKDSP:         .addr   DSKEOF         ; G_EOF
                .addr   DSKLOC         ; G_LOC
                .addr   DSKLOF         ; G_LOF
                .addr   DSKCLS         ; G_CLS
                .addr   FCERR          ; G_SWD: a disk's width can't be set
                .addr   DSKRND         ; G_RND
                .addr   DSKOPN         ; G_OPN
                .addr   DSKSIN         ; G_SIN
                .addr   DSKSOT         ; G_SOT
                .addr   DSKGPS         ; G_GPS
                .addr   DSKGWD         ; G_GWD
                .addr   DSKSCW         ; G_SCW
                .addr   DSKGCW         ; G_GCW
                .addr   DFSTLD         ; G_BIN
                .addr   DEVBOT         ; G_BOT

; PRKEY1, PRKEY2: PENCOD's and PDECOD's keys, the bytes the 8086 takes of
; MATH1.ASM's $EXPCN (+1 to +11) and $LOGP (+1 to +13), so a protected
; program is encoded as GW-BASIC encodes it.
PRKEY1:         .byte   $7C, $88, $59, $74, $E0, $97, $26, $77, $C4, $1D, $1E
PRKEY2:         .byte   $9A, $F7, $19, $83, $24, $63, $43, $83, $75, $CD, $8D, $84, $A9

FLSBYT:         .byte   " Bytes free", 0 ; FILES's (OO-2)

.data

ODEV:           .res    1              ; DSKOPN's device (the 8086's AL, kept till INIFDB)
OLEN:           .res    2              ; and the length asked for (its stack)
APPCNT:         .res    1              ; APPFIN's count (DX)
APPLIM:         .res    1              ;  and the last record's bytes as OODOS counts them (0: 128)
ACCFN:          .res    1              ; ACCFIL's function (the 8086's AH)
CHKN:           .res    1              ; CHKFOP's number
LOFRN:          .res    3              ; DSKLOF's R0-R2, kept
LOFCNT:         .res    4              ; OO-2: each file's last record's byte count, from its open
                                       ;   (0-127), bit 7 set once LMX is kept
LMX:            .res    12             ;   files 1-3's size in bytes, 4 each, low byte first
CLSCNT:         .res    1              ;   DSKCLS: bit 7, a count to keep, in bits 0-6
ERDCOD:         .res    1              ; OO-2: the last physical error's code, for ERDEV
LDBLK:          .res    11             ; DFSTLD's DM_LOAD block
LDPHY:          .res    4              ; and function 73's
LDRES:          .res    1              ; DM_LOAD's A
BBUF:           .res    3              ; BUFPHY: FDBP's buffer's physical address
BDM:            .res    9              ; BXFER's DM_COPY block
PRCL:           .res    1              ; PENCOD's and PDECOD's CL and CH
PRCH:           .res    1
DIRBUF:         .res    128            ; OO-2: the search's directory record (FILNA2 the 8086's DTA)
FLDSAV:         .res    2              ; FLDGET's and FLDPUT's PTR, kept
RNDAL:          .res    1              ; DSKRND's function (the 8086's AL)
RNDPRD:         .res    4              ; RNDMUL's product (the 8086's DX:AX)
                                       ;   called between)
NHI:            .res    1              ; OO-2: a record number's top byte (RECNUM, DSKRND, LOFPUT)
MHA:            .res    3              ; MULHI's LEN, shifted
RNDREC:         .res    3              ; DSKRND's record, till it is checked
RECRD:          .res    3              ; GWDATA.ASM's: the 128-byte record (OO-2: 18 bits)
LBUFF:          .res    2              ; and the place in the FIELD buffer
PBUFF:          .res    2              ; and in the FDB's buffer
