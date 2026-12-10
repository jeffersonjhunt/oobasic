; Partly derived from Microsoft GW-BASIC (1983).
; Copyright (c) Microsoft Corporation. MIT licence, see LICENSE.
;
; GIODSK.ASM: disk files, and the statements that work on the disk. Microsoft's GIODSK.ASM, translated from the
; 8086 to the 65816, but for what is this project's own: the paths and folders (PSYS to NLEN), the big buffers (FBFLSH,
; FBNONE, FBUFAT, FLHELD, TWICE), the block moves (BLKOUT, DSKBOT, PIECE, ADVN), CLOCUP, DRAIN, DSKERR, DSKREL, ERDVGT,
; FDBUF, RNDSHT, SYSCHK, WRTERR and the changes marked OO-2.

.include "OOBASIC.INC"
.include "os.inc"
.smart

.export BLKOUT, CMPFBP, DIR816, DSKDSP, DSKERR, DSKREL, ERDVGT, ERDVLN, ERDVOL, FILES, FLHELD, KILL, LDADR, NAME, NHI
.export PATHCP, PBAS, PDECOD, PEXT, PROCHK, PRODIR, PROSAV, RESET, SYSTEM, SYSTME
.import BINPSV, B_SNDINI, CHRGTR, CLSALL, CLSALP, CRDO, DERBFM, DERBRN, DERDFL, DERFAE, DERFAO, DERFNF, DERFOV
.import DERIFN, DERRAD, ERROR, FCERR, FDBTAB, FIB, FILMOD, FLUSHR, FOUT, FRCDBL, FREFDB, FRESTR, FRMEVL, FSCHD
.import FSCLOS, FSCWD, FSCWDA, FSDEL, FSINFO, FSMKD, FSNEXT, FSOPEN, FSPOS, FSREAD, FSRENM, FSROOM, FSSEEK, FSSTAT
.import FSTRUN, FSWRIT, GETDAT, GTMPRT, IDEFIL, INIFDB, IOADR, IOCNT, IODONE, IOPOS, LINLEN, MAXREC, OUTDO, PATHA
.import PATHB, POLKEY, SCCPTR, STROUT, SYNCHR, VOLINF, WSBUF

ASCCTZ          = 26                   ; ^Z, a text file's end
ERRDWP          = 70                   ; GWDATA.ASM's: Disk write protected
ERRFAO          = 55                   ; File already open
ERRDFL          = 61                   ; Disk full
ERRTMF          = 67                   ; Too many files
ERRDNR          = 71                   ; Disk not Ready
ERRDME          = 72                   ; Disk media error
ERRPAE          = 75                   ; Path/File access error (OO-2: GWSTS.ASM's)
ERRPNF          = 76                   ; Path not found
ERRFAX          = 58                   ; File already exists
ERRNMX          = 64                   ; Bad file name
PGFLAG          = 1                    ; DSKRND's function: on, PUT; off, GET
RELFLG          = 2                    ; on, a record given; off, the next
DIRFLG          = 4                    ; PGSUB1's: on, write; off, read
FBUFL           = 2048                 ; OO-2: a file's big buffer's bytes
N1              = 11
N2              = 13
LOFV            = RNDPRD               ; OO-2: TOFAC's size in bytes (RNDMUL isn't called between)

.code

; FILES (OO-2: the IBM manual's pp. 102-103): FLS816 lists the folder's name, then its entries in the shell's Tab list's
; columns, and the volume's free bytes follow, FREEB's blocks, 24 bits, times 2 to FREESH (" n Bytes free"), printed as a
; double; none after a listing that ends in an error. A null name is Bad file name.
FILES:          PHP
                JSR     FLHELD
                PLP
                BEQ     @all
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
;   DSKOPN          a disk file opened: its FDB, its handle; OUTPUT made anew, INPUT found and its first 128 bytes
;                   read, APPEND opened at its end (or made); File already open (CHKFOP) for an OUTPUT or APPEND of
;                   a file open already
;   DSKCLS          closed: an output file's ^Z and last bytes first. DSKREL: the handle closed, as the FDB is freed
;   DSKSIN DSKINP   a byte in: ^Z or the file's end is the end
;   SINP50 FOVCHK   a random file's byte in, from its FIELD buffer
;   DSKSOT FILOU4   a byte out, the buffer written when it is full (a random file's into its FIELD buffer)
;   DSKRND          GET and PUT: a random file's record, between its FIELD buffer and the file
;   CMPFBC CMPFBP   WRITE #'s padding of a random file's record (WRTFIN)
;   READS WRITES    the FDB's buffer read or written ($READS, $WRITS)
;   FBFLSH FLHELD   the big buffers written
;   DSKERR          an OODOS error made GW-BASIC's
;   RESET           RESET: every file closed
;   KILL NAME       KILL, NAME: a file deleted, renamed
;   DFSTLD          LOAD's and BLOAD's bytes, straight to memory
;   DSKBOT BLKOUT   SAVE's and BSAVE's, straight from it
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

; DSKLOF: the file's size in bytes, a double in the FAC: OODOS's length (FS_INFO); of an output file, that is the bytes
; written, not those in its buffer. An append file's counts them: where the buffer goes (the handle's position), and
; F_ORCT.
DSKLOF:         JSR     FBFLSH
                LDY     #F_MODE
                LDA     (FDBP),Y
                CMP     #MD_SQO
                BNE     @len
                LDY     #F_APP
                LDA     (FDBP),Y
                BNE     @app
@len:           JSR     FSINFO
                BCS     ERLOF
                LDX     #3
@c:             LDA     f:FIB + FIB_LENGTH,X
                STA     LOFV,X
                DEX
                BPL     @c
                BRA     TOFAC
@app:           JSR     FSPOS
                BCS     ERLOF
                LDY     #F_ORCT
                LDA     (FDBP),Y
                CLC
                ADC     f:IOPOS
                STA     LOFV
                LDX     #1
@a:             LDA     f:IOPOS,X
                ADC     #0
                STA     LOFV,X
                INX
                TXA                    ; (C kept)
                EOR     #4
                BNE     @a
                BRA     TOFAC

ERLOF:          JMP     DSKERR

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

; ERDVGT (OO-2, an entry: ERDEVP, the IBM manual's ERDEV): RBL the last disk error's code, OODOS's; 0 before any.
ERDVGT:         LDA     ERDCOD
                STA     RBL
                RTS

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

; DSKOPN: file OPNNUM opened on a disk (A, FILDEV), FILMOD its mode, PATHA its path, CX a random file's length (0 the
; default, 128, or /S:'s if smaller: OO-2; past MAXREC, OO-2: Illegal function call), which is its FIELD buffer's
; (INIFDB's FALLOC). The FDB (INIFDB: every mode, width 255, column 0) is FREFDB's until the file is open, so an error
; first frees it (FINPRT), and closes the handle if it has one. OUTPUT: not open already (CHKFOP) and not a folder, the
; old one deleted, a new one made. INPUT, APPEND, random: opened; if it isn't there, APPEND and random make it, INPUT is
; File not found. Then: random, its fields zero; APPEND, at the end (APPFIN); INPUT, its first 128 bytes read. FDBP
; returns at the FDB.
DSKOPN:         STA     ODEV           ; the device, till INIFDB
                JSR     FLHELD         ; OO-2: what other files have waiting written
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
                LDY     #F_DSK         ; the disk's own fields zero: no handle yet
                LDA     #0
@z:             STA     (FDBP),Y
                INY
                CPY     #F_DSK + F_DSKL
                BNE     @z
                LDY     #FD_SIZ
                LDA     OLEN
                STA     (FDBP),Y
                INY
                LDA     OLEN+1
                STA     (FDBP),Y
                JSR     SYSCHK
                LDA     FILMOD
                CMP     #MD_APP
                BNE     NTOAPP
                JSR     CHKFOP
NTOAPP:         CMP     #MD_SQO
                BNE     OPNFIL
                JSR     CHKFOP
                LDX     PFOUND         ; OO-2: a folder (SYSCHK's PSYS): FS_DELETE would take an empty one
                CPX     #2
                BNE     :+
                LDA     #E_ISDIR
                BRA     ER_OPN
:               JSR     FSDEL
                BCC     MAKFIL
                CMP     #E_NOTFOUND
                BNE     ER_OPN
MAKFIL:         LDA     #FSO_READ | FSO_WRITE | FSO_CREATE | FSO_TRUNC
                JSR     FSOPEN
                BCC     OPNSET
                CMP     #E_NOTFOUND    ; a folder on the way isn't there
                BNE     ER_OPN
                LDA     #E_NOTDIR
ER_OPN:         JMP     DSKERR

OPNFIL:         LDA     #FSO_READ | FSO_WRITE
                JSR     FSOPEN
                BCC     OPNSET
                CMP     #E_WPROT       ; read-only: opened to read alone
                BNE     @no
                LDA     #FSO_READ
                JSR     FSOPEN
                BCC     OPNSET
@no:            CMP     #E_NOTFOUND
                BNE     ER_OPN
                LDA     FILMOD
                CMP     #MD_APP        ; APPEND: made (the 8086's AL = MD_SQO
                BEQ     MAKFIL         ; here goes nowhere: FILMOD stays APPEND)
NTAPNF:         CMP     #MD_RND
                BEQ     MAKFIL
                JMP     DERFNF

; SYSCHK (the project's own): a system file (FSF_SYSTEM: PSYS) isn't there for OPEN (and LOAD, SAVE, CHAIN,
; MERGE), as MS-DOS's FCB open passes over one and FILES, KILL and NAME do here: INPUT is File not found; OUTPUT, APPEND
; and random, which would delete or change it, Path/File access error. IDENT is the file's identity, for CHKFOP.
SYSCHK:         JSR     PSYS
                BCC     SYSCX
                LDA     FILMOD
                CMP     #MD_SQI
                BNE     :+
                JMP     DERFNF
:               LDA     #ERRPAE
                JMP     ERROR

SYSCX:          RTS

; OPNSET: open, A its handle: that, the length and the file's identity (FIDENT) to the FDB. F_CLOC (F_CLOCH too: OO-2),
; F_ORCT, F_BREM zero.
OPNSET:         LDY     #F_HND
                STA     (FDBP),Y
                JSR     VFREE          ; its volume
                LDA     VIDX
                BCC     :+
                LDA     #0
:               LDY     #F_VOL
                STA     (FDBP),Y
                JSR     FSINFO
                BCS     ER_OPN
                JSR     FIDENT
                LDY     #F_ID
                LDX     #0
@i:             LDA     IDENT,X
                STA     (FDBP),Y
                INY
                INX
                CPX     #IDLEN
                BNE     @i
                LDY     #F_OLEN
                LDX     #0
@l:             LDA     f:FIB + FIB_LENGTH,X
                STA     (FDBP),Y
                INY
                INX
                CPX     #4
                BNE     @l
                JSR     TWICE
                LDA     #0
                LDY     #F_CLOCH
                STA     (FDBP),Y
                LDY     #F_CLOC
@z:             STA     (FDBP),Y
                INY
                CPY     #F_CLOC + 4
                BNE     @z
                LDA     FILMOD
                CMP     #MD_RND
                BEQ     RNDFIN
                CMP     #MD_APP
                BEQ     APPFIN
                CMP     #MD_SQI
                BNE     OPNFIN
                JSR     READS          ; the first 128 bytes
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

; APPFIN: APPEND at the file's end: an empty file is OUTPUT's. Else the file's last 128 bytes (or the part of them it has:
; APPLIM) are read and counted to the first ^Z, or their end, and the handle set back to their start: the file is an
; output file with that many in its buffer. With all 128 of them, it is at their end, the buffer empty.
APPFIN:         LDY     #F_APP         ; OO-2: an append file, for LOF and the close
                LDA     #1
                STA     (FDBP),Y
                LDY     #F_OLEN        ; IOPOS: the length less 1, to a multiple of 128
                LDX     #0
                STZ     APPCNT
@l:             LDA     (FDBP),Y
                STA     f:IOPOS,X
                ORA     APPCNT
                STA     APPCNT
                INY
                INX
                CPX     #4
                BNE     @l
                LDA     APPCNT
                BNE     NTZRF1
                LDY     #F_MODE
                LDA     #MD_SQO
                STA     (FDBP),Y
                BRA     OPNFIN

NTZRF1:         REP     #$20
                LDA     f:IOPOS
                SEC
                SBC     #1
                TAX                    ; (its low byte)
                AND     #$10000 - DATPSC
                STA     f:IOPOS
                LDA     f:IOPOS + 2
                SBC     #0
                STA     f:IOPOS + 2
                SEP     #$20
                TXA
                AND     #DATPSC - 1
                INC     A
                STA     APPLIM
                JSR     FSSEEK
                BCS     ER_APP
NOMTRC:         JSR     READS
                STZ     APPCNT         ; DX: the bytes before the end
REDEOF:         LDA     APPCNT
                CMP     APPLIM
                BEQ     SETSQM
                JSR     DSKINP
                CMP     #ASCCTZ
                BEQ     SETSQO
                INC     APPCNT
                BRA     REDEOF

ER_APP:         JMP     DSKERR

SETSQM:         CMP     #DATPSC        ; all 128: past them
                BNE     SETSQO
                STZ     APPCNT
                REP     #$20
                LDA     f:IOPOS
                CLC
                ADC     #DATPSC
                STA     f:IOPOS
                LDA     f:IOPOS + 2
                ADC     #0
                STA     f:IOPOS + 2
                SEP     #$20
SETSQO:         JSR     FSSEEK
                BCS     ER_APP
                JSR     FBNONE
                LDY     #F_MODE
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

; --- DSKCLS (GIODSK.ASM 330) --------------------------------------------------------------

; DSKCLS: an output file's ^Z put after its last byte, and its buffer written; an append file's old end cut off, if it is
; past the new one. The handle is closed as the FDB is freed (DSKREL, FFREE's, GIO86.ASM), so an error here closes it
; too.
DSKCLS:         LDY     #F_MODE
                LDA     (FDBP),Y
                CMP     #MD_SQO
                BNE     NOFORC
                LDA     #ASCCTZ
                JSR     FILOU4
                JSR     WRITES
                JSR     FBFLSH
                LDY     #F_APP
                LDA     (FDBP),Y
                BEQ     NOFORC
                JSR     FSPOS
                BCS     ER_CLS
                JSR     FSINFO
                BCS     ER_CLS
                REP     #$20           ; the position below the length?
                LDA     f:IOPOS
                CMP     f:FIB + FIB_LENGTH
                LDA     f:IOPOS + 2
                SBC     f:FIB + FIB_LENGTH + 2
                SEP     #$20
                BCS     NOFORC
                JSR     FSTRUN
                BCS     ER_CLS
NOFORC:         RTS

ER_CLS:         JMP     DSKERR

; DSKREL (the project's own): FDBP's handle closed, if it has one: FFREE's, for a disk's FDB or any other.
DSKREL:         LDY     #F_DEV
                LDA     (FDBP),Y
                BMI     @x
                LDY     #F_HND
                LDA     (FDBP),Y
                BEQ     @x
                PHA
                LDA     #0
                STA     (FDBP),Y
                PLA
                JMP     FSCLOS
@x:             RTS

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
;   3. its first byte, current x FD_SIZ: RNDMUL (DX x LEN) and MULHI (NHI x 65,536 x LEN), past 32 bits Bad record
;      number; then its last byte, that + LEN - 1, must be within 32 MB, else Bad record number;
;   4. only then FD_LOG and FD_LOGH the record (LOC's), and FD_OPS 0.
; Then the record is read or written whole, at its place in the file, straight between the file and its FIELD buffer.
; F_ORCT is as the source's, which moved it 128 bytes at a time through the FDB's buffer: 0 after a PUT, or a GET whose
; last piece was past the file's end, so EOF says so and INPUT # is Input past end; else 128.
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
                BRA     RANDM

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
RAND4:          LDY     #FD_LOG        ; step 4: the record LOC's, the next's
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
                LDX     #3             ; to the record's first byte
@p:             LDA     RNDPRD,X
                STA     f:IOPOS,X
                DEX
                BPL     @p
                JSR     FSSEEK
                BCS     ER_RND
                JSR     GETDAT         ; its bytes, the FIELD buffer
                JSR     WSBUF
                LDY     #FD_SIZ
                LDA     (FDBP),Y
                STA     f:IOCNT
                INY
                LDA     (FDBP),Y
                STA     f:IOCNT + 1
                LDY     #F_BREM
                LDA     #DATPSC
                STA     (FDBP),Y
                DEY                    ; F_ORCT: 0 for a PUT, 128 for a GET
                LDA     RNDAL
                LSR     A              ; (PGFLAG)
                BCC     FIVDRD
                LDA     #0
                STA     (FDBP),Y
                JSR     FSWRIT
                BCS     ER_WRT
                RTS

ER_WRT:         JMP     WRTERR

ER_RND:         JMP     DSKERR

FIVDRD:         LDA     #DATPSC
                STA     (FDBP),Y
                JSR     FSREAD
                BCS     ER_RND
                LDA     f:IODONE
                CMP     f:IOCNT
                BNE     RNDSHT
                LDA     f:IODONE + 1
                CMP     f:IOCNT + 1
                BNE     RNDSHT
                RTS

; RNDSHT (the project's own): a GET past the file's end: zeros for the bytes the file hasn't, but ^Zs to the next
; multiple of 128 after its end, if it is as long as when it was opened. (OO-2: what the 128-byte records of the
; project's first file system gave.) F_ORCT and F_BREM 0 if the last multiple of 128 in the record is at the end or past
; it.
RNDSHT:         JSR     FSINFO         ; the length now
                BCS     ER_RND
                REP     #$30
                LDA     f:IOADR        ; PTR: the first byte wanting; CX: how many
                CLC
                ADC     f:IODONE
                STA     PTR
                LDA     f:IOCNT
                SEC
                SBC     f:IODONE
                STA     RCL
                LDA     f:IOPOS        ; BX:DX: its place in the file
                CLC
                ADC     f:IODONE
                STA     RDL
                LDA     f:IOPOS + 2
                ADC     #0
                STA     RBL
                LDY     #F_OLEN        ; the length the same as at the open, not a multiple of 128,
                LDA     (FDBP),Y
                CMP     f:FIB + FIB_LENGTH
                BNE     @zeros
                INY
                INY
                LDA     (FDBP),Y
                CMP     f:FIB + FIB_LENGTH + 2
                BNE     @zeros
                LDA     f:FIB + FIB_LENGTH
                AND     #DATPSC - 1
                BEQ     @zeros
                LDA     f:FIB + FIB_LENGTH
                EOR     RDL            ; and the byte wanting in the same 128
                AND     #$10000 - DATPSC
                BNE     @zeros
                LDA     f:FIB + FIB_LENGTH + 2
                CMP     RBL
                BNE     @zeros
                LDA     RDL            ; X: ^Zs, to the next multiple
                AND     #DATPSC - 1
                EOR     #DATPSC - 1
                INC     A
                CMP     RCL
                BCC     :+
                LDA     RCL
:               TAX
                LDY     #0
                SEP     #$20
                LDA     #ASCCTZ
@ctz:           STA     (PTR),Y
                INY
                DEX
                BNE     @ctz
                BRA     @rest
@zeros:         LDY     #0
                SEP     #$20
@rest:          LDA     #0
@z:             CPY     RCL
                BCS     @eof
                STA     (PTR),Y
                INY
                BRA     @z
@eof:           REP     #$20           ; the record's last byte, to a multiple of 128
                LDA     f:IOCNT
                DEC     A
                CLC
                ADC     f:IOPOS
                AND     #$10000 - DATPSC
                STA     RDL
                LDA     f:IOPOS + 2
                ADC     #0
                STA     RBL
                LDA     RDL
                CMP     f:FIB + FIB_LENGTH
                LDA     RBL
                SBC     f:FIB + FIB_LENGTH + 2
                SEP     #$30
                BCC     @x
                LDY     #F_ORCT
                LDA     #0
                STA     (FDBP),Y
                INY
                STA     (FDBP),Y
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

; --- READS, WRITES (GIODSK.ASM 599) --------------------------------------------------------

; READS ($READS): the file's next 128 bytes into the buffer, F_CLOC one on (CLOCUP). F_ORCT and F_BREM 128, or 0 at the
; end: Z set then. OO-2: the last of them, where there are fewer, are followed by ^Zs. And they are from the file's big
; buffer, FBUFL bytes in the far RAM, which one read of OODOS's fills; not if it has been open twice, when another file
; may be writing it.
READS:          JSR     CLOCUP
                LDY     #F_TWO
                LDA     (FDBP),Y
                BEQ     @big
                JSR     FDBUF
                JSR     FSREAD
                BCC     :+
                JMP     ER_RDS
:               BRA     @got
@big:           REP     #$30
                LDY     #F_BPL
                LDA     (FDBP),Y
                LDY     #F_BCNT
                CMP     (FDBP),Y
                BCC     @have
                LDA     #0             ; none left: the next
                STA     (FDBP),Y
                LDY     #F_BPL
                STA     (FDBP),Y
                JSR     FBUFAT
                REP     #$30           ; (FBUFAT's: said)
                LDA     #FBUFL
                STA     f:IOCNT
                JSR     FSREAD
                BCS     ER_RDS
                REP     #$30
                LDA     f:IODONE
                LDY     #F_BCNT
                STA     (FDBP),Y
@have:          REP     #$30           ; (16 bits already: said)
                LDY     #F_BPL
                LDA     (FDBP),Y
                PHA
                JSR     FBUFAT         ; X: the next there
                REP     #$30           ; (FBUFAT's: said)
                LDY     #F_BCNT        ; IODONE: those left, 128 at most
                LDA     (FDBP),Y
                SEC
                SBC     1,S
                CMP     #DATPSC
                BCC     :+
                LDA     #DATPSC
:               STA     f:IODONE
                CLC
                ADC     1,S
                LDY     #F_BPL
                STA     (FDBP),Y
                PLA
                LDY     #DATOFS
                SEP     #$20
@c:             TYA
                SEC
                SBC     #DATOFS
                CMP     f:IODONE
                BCS     @end
                LDA     f:FBUFS,X
                STA     (FDBP),Y
                INX
                INY
                BRA     @c
@end:           SEP     #$30
@got:           LDA     f:IODONE       ; none: the end
                BEQ     READ1
                CLC
                ADC     #DATOFS
                TAY
                LDA     #ASCCTZ
@z:             CPY     #DATOFS + DATPSC
                BCS     @x
                STA     (FDBP),Y
                INY
                BRA     @z
@x:             LDA     #DATPSC
READ1:          LDY     #F_ORCT
                STA     (FDBP),Y
                INY                    ; F_BREM
                STA     (FDBP),Y
                CMP     #0
                RTS

ER_RDS:         JMP     DSKERR

; WRITES ($WRITS): the buffer's bytes (F_ORCT; OO-2: the source's whole 128) written, F_ORCT 0, F_CLOC one on. A kept. OO-2:
; that is, put in the file's big buffer, which is written when it is full, and at the times FBFLSH and FLHELD say; but
; straight to the file if it has been open twice, or its volume is nearly full, so Disk full is the statement's whose
; bytes don't fit.
; WRTERR: OODOS's error A from a write: the volume full is Disk full, the file made input so CLOSE doesn't try again.
WRITES:         PHA
                LDY     #F_TWO
                LDA     (FDBP),Y
                BNE     @now
                LDY     #F_BCNT        ; some there: there was room
                LDA     (FDBP),Y
                INY
                ORA     (FDBP),Y
                BNE     @big
                LDY     #F_VOL
                LDA     (FDBP),Y
                JSR     FSROOM
                BCC     @big
@now:           JSR     FDBUF
                LDY     #F_ORCT
                LDA     (FDBP),Y
                STA     f:IOCNT
                LDA     #0
                STA     (FDBP),Y
                JSR     FSWRIT
                BCC     :+
                JMP     WRTERR
:
@x:             JSR     CLOCUP
                PLA
                RTS

@big:           REP     #$30
                LDY     #F_BCNT
                LDA     (FDBP),Y
                PHA
                JSR     FBUFAT         ; X: the place there
                REP     #$30           ; (FBUFAT's: said)
                LDY     #F_ORCT
                LDA     (FDBP),Y
                AND     #$00FF
                PHA
                CLC
                ADC     3,S
                LDY     #F_BCNT
                STA     (FDBP),Y
                LDY     #DATOFS
                SEP     #$20
@c:             TYA
                SEC
                SBC     #DATOFS
                CMP     1,S
                BCS     @end
                LDA     (FDBP),Y
                STA     f:FBUFS,X
                INX
                INY
                BRA     @c
@end:           REP     #$20
                PLA
                PLA
                SEP     #$30
                LDY     #F_ORCT
                LDA     #0
                STA     (FDBP),Y
                INC     A
                STA     FBHELD
                REP     #$30           ; full?
                LDY     #F_BCNT
                LDA     (FDBP),Y
                CMP     #FBUFL - DATPSC + 1
                SEP     #$30
                BCC     @x
                JSR     FBFLSH
                BRA     @x

; FBFLSH (the project's own): an output file's (FDBP's) big buffer written.
FBFLSH:         LDY     #F_MODE
                LDA     (FDBP),Y
                CMP     #MD_SQO
                BNE     @x
                REP     #$30
                LDY     #F_BCNT
                LDA     (FDBP),Y
                BEQ     @x
                STA     f:IOCNT
                LDA     #0             ; (none first, so an error doesn't come twice)
                STA     (FDBP),Y
                JSR     FBUFAT
                SEP     #$30
                JSR     FSWRIT
                BCS     WRTERR
@x:             SEP     #$30
                RTS

; FLHELD (the project's own): every file's, if any has any waiting: before a file is opened or the files listed, and
; before Ok, or a line or a key waited for (GWMAIN.ASM READY, SCNEDT.ASM INLIN, GIOKYB.ASM INCHRI). FDBP is kept.
FLHELD:         LDA     FBHELD
                BEQ     @x
                LDA     FDBP
                PHA
                LDA     FDBP+1
                PHA
                LDX     #2 * NMFILE
@f:             LDA     CS FDBTAB,X
                STA     FDBP
                LDA     CS FDBTAB+1,X
                STA     FDBP+1
                LDY     #F_DEV
                LDA     (FDBP),Y
                BMI     @n
                LDY     #F_HND         ; (a free one has none)
                LDA     (FDBP),Y
                BEQ     @n
                PHX
                JSR     FBFLSH
                PLX
@n:             DEX
                DEX
                BPL     @f
                STZ     FBHELD
                PLA
                STA     FDBP+1
                PLA
                STA     FDBP
@x:             RTS

; FBUFAT (the project's own): byte A of FDBP's big buffer: X its place in FBUFS, IOADR its address. Every register 16
; bits; Y kept.
FBUFAT:         REP     #$30
                PHA
                LDA     (FDBP)         ; F_NUM, 0-3
                AND     #$00FF
                XBA                    ; x 2,048
                ASL     A
                ASL     A
                ASL     A
                CLC
                ADC     1,S
                PLX
                TAX
                CLC
                ADC     #.loword(FBUFS)
                STA     f:IOADR
                SEP     #$20
                LDA     #^FBUFS
                STA     f:IOADR + 2
                REP     #$20
                RTS

; FBNONE (the project's own): FDBP's big buffer empty.
FBNONE:         SEP     #$30           ; (8 bits already: said)
                LDA     #0
                LDX     #4
                LDY     #F_BCNT
@z:             STA     (FDBP),Y
                INY
                DEX
                BNE     @z
                RTS

WRTERR:         CMP     #E_NOSPACE
                BNE     DSKERR
                LDY     #F_MODE
                LDA     #MD_SQI
                STA     (FDBP),Y
                JMP     DERDFL

; FDBUF (the project's own): IOADR the FDB's buffer, IOCNT 128.
FDBUF:          LDA     #DATPSC
                STA     f:IOCNT
                LDA     #0
                STA     f:IOCNT + 1
                CLC
                LDA     FDBP
                ADC     #DATOFS
                PHA
                LDA     FDBP+1
                ADC     #0
                TAX
                PLA
                JMP     WSBUF

; CLOCUP (the project's own): F_CLOC one on, its carry into F_CLOCH (OO-2: 24 bits, so LOC counts a file's 128s past
; 32,767, where the source's 16 bits went negative).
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

; DSKERR (GIO86.ASM 2165's name; the project's own): OODOS's error A made GW-BASIC's, by ERRTAB, and kept for ERDEV and
; ERDEV$ (ERDVNM). What isn't there is File not found, which is no device's error: ERDEV is left.
DSKERR:         CMP     #E_NOTFOUND
                BNE     :+
                JMP     DERFNF
:               STA     ERDCOD
                JSR     ERDVNM
                LDX     ERDCOD
                CPX     #ERRTBN
                BCC     :+
                LDX     #0
:               LDA     CS ERRTAB,X
                JMP     ERROR

; --- CHKFOP (GIODSK.ASM 714) --------------------------------------------------------------

; CHKFOP: File already open if an FDB has the file IDENT says (PSYS) open. A kept. OO-2: the file's own
; identity, where the 8086 compares its drive and name; and the table's FDBs in use (F_MODE not 0), a disk's (F_DEV not
; negative) with a handle (so not the one being opened), where the 8086 walks its chain; PTR is the 8086's DI.
CHKFOP:         PHA
                STZ     CHKN
                JSR     CHKNFL
                BCS     CHKFLX
                JMP     DERFAO

CHKFLX:         PLA
                RTS

; CHKNFL: the next FDB from CHKN on: C clear and PTR it, or C set if there is none.
CHKNFL:         LDA     CHKN
                CMP     #NMFILE + 1
                BCS     CHKNFX
                INC     CHKN
                ASL     A
                TAX
                LDA     CS FDBTAB,X
                STA     PTR
                LDA     CS FDBTAB+1,X
                STA     PTR+1
                LDY     #F_MODE
                LDA     (PTR),Y
                BEQ     CHKNFL         ; (free: no FDB in the chain)
                LDY     #F_DEV
                LDA     (PTR),Y
                BMI     CHKNFL
                LDY     #F_HND
                LDA     (PTR),Y
                BEQ     CHKNFL
                LDY     #F_ID
                LDX     #0
CMPLOP:         LDA     (PTR),Y
                CMP     IDENT,X
                BNE     CHKNFL
                INY
                INX
                CPX     #IDLEN
                BNE     CMPLOP
                CLC
CHKNFX:         RTS

; TWICE (the project's own): FDBP's file, just opened: if it is another's too, neither has a big buffer from now on, so
; each sees what the other writes: the other's, if it has read ahead, goes back to the byte its buffer ends at. (FLHELD
; has written what any has waiting.)
TWICE:          STZ     CHKN
@f:             JSR     CHKNFL
                BCS     @x
                LDA     PTR            ; (its own)
                CMP     FDBP
                BNE     @two
                LDA     PTR+1
                CMP     FDBP+1
                BEQ     @f
@two:           LDY     #F_TWO
                LDA     #1
                STA     (FDBP),Y
                STA     (PTR),Y
                LDY     #F_MODE
                LDA     (PTR),Y
                CMP     #MD_SQI
                BNE     @f
                LDA     FDBP           ; FDBP the other's
                PHA
                LDA     FDBP+1
                PHA
                LDA     PTR
                STA     FDBP
                LDA     PTR+1
                STA     FDBP+1
                JSR     FSPOS
                BCS     @n
                REP     #$30           ; back by those not used
                LDY     #F_BPL
                LDA     (FDBP),Y
                LDY     #F_BCNT
                SEC
                SBC     (FDBP),Y       ; (0 or negative)
                BEQ     @n
                CLC
                ADC     f:IOPOS
                STA     f:IOPOS
                LDA     f:IOPOS + 2
                BCS     :+
                DEC     A
:               STA     f:IOPOS + 2
                SEP     #$30
                JSR     FSSEEK
@n:             JSR     FBNONE
                PLA
                STA     FDBP+1
                PLA
                STA     FDBP
                BRA     @f
@x:             RTS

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

; DFSTLD: CX bytes at most from PTRFIL's file (file 0, its first bytes read) to the 24-bit address LDADR, which moves on
; past them, as BX does, and CX goes down; C set if the file ended first. As the 8086's one random block read: the
; handle set to the next byte (the buffer, its first 128, has F_BREM left), and the file read straight to its place. OO-2:
; a file that ends first is followed by ^Zs to a multiple of 128 of its bytes, if CX has room, but not in the video
; card's memory (bank $F0 on: BLOAD to the screen page, whose own bytes are kept).
DFSTLD:         LDA     PTRFIL
                STA     FDBP
                LDA     PTRFIL+1
                STA     FDBP+1
                SEC
                LDA     #DATPSC
                LDY     #F_BREM
                SBC     (FDBP),Y
                STA     f:IOPOS
                LDA     #0
                STA     f:IOPOS + 1
                STA     f:IOPOS + 2
                STA     f:IOPOS + 3
                JSR     FBNONE
                JSR     FSSEEK
                BCS     ER_LD
@p:             JSR     PIECE
                BEQ     @all
                JSR     FSREAD
                BCS     ER_LD
                JSR     ADVN
                LDA     f:IODONE
                CMP     f:IOCNT
                BNE     @end
                LDA     f:IODONE + 1
                CMP     f:IOCNT + 1
                BEQ     @p
@end:           LDA     LDADR+2        ; the file ended
                CMP     #$F0
                BCS     @eof
                JSR     FSPOS
                BCS     ER_LD
                LDA     f:IOPOS        ; ^Zs: to the next multiple of 128
                AND     #DATPSC - 1
                BEQ     @eof
                EOR     #DATPSC - 1
                INC     A
                LDX     RCH            ; CX at most
                BNE     :+
                CMP     RCL
                BCC     :+
                LDA     RCL
                BEQ     @eof
:               STA     f:IODONE
                TAX
                LDA     #0
                STA     f:IODONE + 1
                LDA     LDADR          ; T0-T2: the place
                STA     T0
                LDA     LDADR+1
                STA     T1
                LDA     LDADR+2
                STA     T2
                LDY     #0
                LDA     #ASCCTZ
@z:             STA     [T0],Y
                INY
                DEX
                BNE     @z
                JSR     ADVN
@eof:           SEC
                RTS

@all:           CLC
                RTS

ER_LD:          JMP     DSKERR

; DSKBOT (OO-2: where the source's disk has DEVBOT, a byte at a time): CX bytes from BX to FDBP's file. BLKOUT: from
; LDADR (BSAVE's): the buffer's bytes written first, then these straight from their place.
DSKBOT:         LDA     RBL
                STA     LDADR
                LDA     RBH
                STA     LDADR+1
                PHB
                PLA
                STA     LDADR+2
BLKOUT:         LDY     #F_ORCT
                LDA     (FDBP),Y
                BEQ     :+
                JSR     WRITES
:               JSR     FBFLSH
@p:             JSR     PIECE
                BEQ     @x
                JSR     FSWRIT
                BCC     :+
                JMP     WRTERR
:               JSR     ADVN
                BRA     @p
@x:             RTS

; PIECE (the project's own): IOADR LDADR, IOCNT the CX bytes there, or those to the bank's end if they are fewer; Z set if
; CX is 0. ADVN: LDADR and BX on by IODONE, CX less.
PIECE:          LDA     LDADR+2
                STA     f:IOADR + 2
                REP     #$20
                LDA     LDADR
                STA     f:IOADR
                EOR     #$FFFF
                INC     A
                BEQ     @all           ; (a whole bank)
                CMP     RCL
                BCC     @n
@all:           LDA     RCL
@n:             STA     f:IOCNT
                LDA     RCL
                SEP     #$20
                RTS

ADVN:           REP     #$20
                LDA     RBL
                CLC
                ADC     f:IODONE
                STA     RBL
                LDA     RCL
                SEC
                SBC     f:IODONE
                STA     RCL
                LDA     LDADR
                CLC
                ADC     f:IODONE
                STA     LDADR
                SEP     #$20
                BCC     :+
                INC     LDADR+2
:               RTS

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

; KILL, NAME: the names paths (PATHCP). KILL with "*" or "?" deletes each file of the folder that matches
; (KILW); without, the one file, found (not a folder, not a system file: File not found) and not open (CHKFOP). NAME: the
; old name so, then the new; FS_RENAME (RENAM) gives File already exists and Rename across disks.
KILL:          JSR     NAMFIL
                LDA     #1
                JSR     PATHCP
                BCS     NA_NM8
                LDA     PWILD
                BEQ     :+
                JMP     KILW
:               JSR     OLDCHK
                JSR     FSDEL
                BCS     :+
                RTS
:               JMP     DSKERR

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

; OLDCHK: PATHA a file that is there (PSYS), not a system file, and not open (CHKFOP).
OLDCHK:         JSR     PSYS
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

; --- RESET (GIODSK.ASM 1179) --------------------------------------------------------------

; RESET (nothing may follow it): every file closed. (OO-2: OODOS has no disks to reset.)
RESET:         BNE     RESETX
                JSR     CLSALP
RESETX:         RTS

; --- SYSTEM (GIODSK.ASM 1200) -------------------------------------------------------------

; SYSTEM (nothing may follow it): back to OODOS, every file closed first
; (CLSALL). GWTERM, the OEM's part: the console mode as it was, and what was
; typed ahead drained, so the CCP doesn't get it (CONKEY). (GIOTRM, the devices' end,
; has nothing to do: the disk is the only device.) OO-2: under the IDE (-I:), its
; block says the program ended (OODOS.ASM IDEFIL).
SYSTEM:         BEQ     :+
                RTS
:               JSR     CLSALL
                JSR     IDEFIL
SYSTME:         JSL     B_SNDINI         ; the sound card given back
                JSR     DRAIN
                EXIT

DRAIN:          JSR     CONKEY
                CMP     #0
                BNE     DRAIN
                RTS

; --- Paths and folders (the project's own) ---------------------------------------------------------------------------------------------

; PSYS: PATHA's entry: PFOUND 0 none, 1 a file, 2 a folder; IDENT its identity (none there, zeros); and C set if it is a
; system file (FSF_SYSTEM), which OPEN, LOAD and the rest don't see.
PSYS:           STZ     PFOUND
                JSR     FSSTAT
                BCC     @f
                LDX     #IDLEN - 1
@z:             STZ     IDENT,X
                DEX
                BPL     @z
                CLC
                RTS
@f:             LDA     f:FIB + FIB_KIND
                CMP     #FSK_FOLDER
                BNE     :+
                INC     PFOUND
:               INC     PFOUND
                JSR     FIDENT
                LDA     f:FIB + FIB_FLAGS
                AND     #FSF_SYSTEM
                CMP     #1             ; C: a system file
                RTS

; FIDENT: IDENT the identity of the entry FIB describes, on PATHA's volume: its ID there, and the volume's name hashed
; (VHASH).
FIDENT:         JSR     VHASH
                REP     #$30           ; (VHASH's: said)
                STA     IDENT + 4
                LDA     f:FIB + FIB_ID
                STA     IDENT
                LDA     f:FIB + FIB_ID + 2
                STA     IDENT + 2
                SEP     #$30
                RTS

; VHASH: A (16 bits) PATHA's volume's name hashed, h x 31 + c, its letters upper case: the name before PATHA's ":"
; (one before any "/"), or with none the current volume's (PROC_CWD, to PATHB); 1 is ORed in (never 0), and 1 is
; the answer with no current volume. 16 bits.
VHASH:          REP     #$30
                LDX     #0
@c:             LDA     f:PATHA,X      ; a ":" before the first "/"?
                AND     #$00FF
                BEQ     @cwd
                CMP     #'/'
                BEQ     @cwd
                CMP     #':'
                BEQ     @a
                INX
                BRA     @c
@a:             STX     VHEND
                LDX     #0
                BRA     @h0
@cwd:           JSR     FSCWD
                REP     #$30
                LDA     #1
                BCS     @x             ; (none: 1)
                LDX     #0
@d:             LDA     f:PATHB,X      ; its ":"
                AND     #$00FF
                BEQ     @e
                CMP     #':'
                BEQ     @e
                INX
                BRA     @d
@e:             TXA
                CLC
                ADC     #.loword(PATHB) - .loword(PATHA)
                STA     VHEND
                LDX     #.loword(PATHB) - .loword(PATHA)
@h0:            STZ     VHSUM
@h:             CPX     VHEND
                BEQ     @hx
                LDA     f:PATHA,X      ; (PATHB follows PATHA: X past 255 reads it)
                AND     #$007F
                CMP     #'a'
                BCC     :+
                CMP     #'z' + 1
                BCS     :+
                AND     #$005F
:               STA     VHCH
                LDA     VHSUM          ; x 31: x 32 - x 1
                ASL     A
                ASL     A
                ASL     A
                ASL     A
                ASL     A
                SEC
                SBC     VHSUM
                CLC
                ADC     VHCH
                STA     VHSUM
                INX
                BRA     @h
@hx:            LDA     VHSUM
                ORA     #1             ; (never 0)
@x:             RTS

; PATHCP: the name at PTR2, RCL bytes (8 bits), to PATHA, 0-ended, as OODOS writes a path: "\" made "/". A bit 0
; set: "*" and "?" taken (KILL's, FILES's), else Bad file name; so is a control character, or no name. PEXT 1 if
; the last part (after the last "/" or ":") has a ".", PWILD 1 if a "*" or "?" is in it, PLAST its start, PLEN
; the length. C set: refused. 8 bits back.
PATHCP:         SEP     #$30
                STA     PCFL
                STZ     PEXT
                STZ     PWILD
                STZ     PLAST
                LDA     RCL
                BEQ     @bad
                LDY     #0
                TYX
@l:             CPY     RCL
                BEQ     @end
                LDA     (PTR2),Y
                CMP     #' '
                BCC     @bad
                CMP     #$5C           ; "\"
                BNE     :+
                LDA     #'/'
:               CMP     #'/'
                BEQ     @sep
                CMP     #':'
                BNE     @ch
@sep:           STZ     PEXT
                STZ     PWILD
                PHA
                TXA
                INC     A
                STA     PLAST
                PLA
                BRA     @st
@ch:            CMP     #'.'
                BNE     :+
                PHA
                LDA     #1
                STA     PEXT
                PLA
:               CMP     #'*'
                BEQ     @w
                CMP     #'?'
                BNE     @st
@w:             PHA
                LDA     PCFL
                LSR     A
                PLA
                BCC     @bad
                PHA
                LDA     #1
                STA     PWILD
                PLA
@st:            STA     f:PATHA,X
                INX
                INY
                BRA     @l
@end:           CPX     PLAST          ; a last name ended by "." (not "." or
                BEQ     @z             ; ".."): the "." dropped, as MS-DOS
                LDA     f:PATHA-1,X    ; takes "NAME." for "NAME"
                CMP     #'.'
                BNE     @z
                TXA
                SEC
                SBC     PLAST
                CMP     #2
                BCC     @z             ; (".")
                LDA     f:PATHA-2,X
                CMP     #'.'
                BEQ     @z             ; ("..", or "x..": kept)
                DEX
@z:             LDA     #0
                STA     f:PATHA,X
                STX     PLEN
                CLC
                RTS
@bad:           SEC
                RTS

; PBAS: ".BAS" on PATHA's end (NAMBAS's, a name with no type): past 250 characters, Bad file name's C.
PBAS:           SEP     #$30
                LDX     PLEN
                CPX     #250
                BCS     @x
                LDA     #'.'
                STA     f:PATHA,X
                LDA     #'B'
                STA     f:PATHA+1,X
                LDA     #'A'
                STA     f:PATHA+2,X
                LDA     #'S'
                STA     f:PATHA+3,X
                LDA     #0
                STA     f:PATHA+4,X
                TXA
                CLC
                ADC     #4
                STA     PLEN
                LDA     #1
                STA     PEXT
                CLC
@x:             RTS

; --- FILES, KILL, NAME, CHDIR, MKDIR, RMDIR -------------------------------------------------

; ERDVNM (the IBM manual's ERDEV$): DSKERR's, a disk error's volume: its name and its ":" to ERDVOL, ERDVLN long:
; PATHA's, the name before its ":" (one before any "/"), else the current volume's (PROC_CWD, to PATHA: GW-BASIC's error
; follows, nothing reads it again); none, 0 long. (A file's read or write names no path: PATHA is the last name GW-BASIC
; made a path.)
ERDVNM:         JSR     ERDVS
                BCC     @x
                JSR     FSCWDA
                BCS     @n
                JSR     ERDVS
                BCC     @x
@n:             LDA     #0
                STA     f:ERDVLN
@x:             RTS

; ERDVS: PATHA's volume, to its ":", into ERDVOL, ERDVLN its length; C set if none.
ERDVS:          LDX     #0
@c:             LDA     f:PATHA,X
                BEQ     @no
                CMP     #'/'
                BEQ     @no
                STA     f:ERDVOL,X
                INX
                CMP     #':'
                BEQ     @y
                CPX     #FS_VOLNAME_MAX + 1
                BCC     @c
@no:            SEC
                RTS
@y:             TXA
                STA     f:ERDVLN
                CLC
                RTS

; PATHAB: PATHA to PATHB (NAME's old name), 256 bytes. 8 bits back.
PATHAB:         REP     #$30
                LDX     #254
:               LDA     f:PATHA,X
                STA     f:PATHB,X
                DEX
                DEX
                BPL     :-
                SEP     #$30
                RTS

; RENAM: NAME's rename, PATHB to PATHA: the new name taken, File already exists; two volumes, Rename across disks.
RENAM:          JSR     FSRENM
                BCC     @x
                CMP     #E_EXISTS
                BNE     :+
                JMP     DERFAE
:               CMP     #E_BADARG
                BEQ     :+
                JMP     DSKERR
:               JMP     DERRAD
@x:             RTS

; DIR816: CHDIR (X 0), MKDIR (1), RMDIR (2) of the name at PTR2, RCL bytes, as the manual's (GWSTS.ASM DIRHK):
; FS_CHDIR, FS_MKDIR, FS_DELETE of a folder. CHDIR "" changes nothing (OODOS 1.x's). A folder that isn't there, or a
; file where one is needed, is Path not found (76); MKDIR of a name that is there, RMDIR of a folder with
; entries or open, or a volume that has no folders (a CP/M volume's), is Path/File access error (75); the rest
; as DSKERR's.
DIR816:         SEP     #$30
                STX     DIRX
                CPX     #0
                BNE     :+
                LDA     RCL
                BEQ     @x
:               LDA     #0
                JSR     PATHCP
                BCC     :+
                JMP     DERIFN
:               LDX     DIRX
                BEQ     @cd
                DEX
                BEQ     @md
                JSR     FSSTAT         ; RMDIR: a folder's
                BCS     @e
                LDA     f:FIB + FIB_KIND
                CMP     #FSK_FOLDER
                BEQ     :+
                LDA     #E_NOTDIR
                BRA     @e
:               JSR     FSDEL
                BRA     @c
@md:            JSR     FSMKD
                BRA     @c
@cd:            JSR     FSCHD
@c:             BCC     @x
@e:             CMP     #E_NOTFOUND
                BEQ     @pnf
                CMP     #E_NOTDIR
                BEQ     @pnf
                CMP     #E_EXISTS
                BEQ     @pae
                CMP     #E_NOTEMPTY
                BEQ     @pae
                CMP     #E_BUSY
                BEQ     @pae
                CMP     #E_UNSUPP
                BEQ     @pae
                CMP     #E_BADARG
                BEQ     @pae
                JMP     DSKERR
@pnf:           LDA     #ERRPNF
                JMP     ERROR
@pae:           LDA     #ERRPAE
                JMP     ERROR
@x:             RTS

; SPLIT: PATHA's last name (from PLAST) to PATHC, the pattern, and PATHA cut to its folder: "." for none, a "/"
; ending it dropped (but a volume's root's, "/" or "x:/"); FOLEN the folder's length in PATHA as given, where
; NAMEAT puts a name. 8 bits back.
SPLIT:          SEP     #$30
                LDX     PLAST
                LDY     #0
:               LDA     f:PATHA,X
                PHX
                TYX
                STA     f:PATHC,X
                PLX
                INX
                INY
                CMP     #0
                BNE     :-
                LDX     PLAST
                STX     FOLEN
                STZ     FOSEP
                BNE     :+
                LDA     #'.'           ; none: the current folder
                STA     f:PATHA
                LDA     #0
                STA     f:PATHA + 1
                RTS
:               LDA     f:PATHA - 1,X
                CMP     #'/'
                BNE     @cut
                CPX     #2
                BCC     @cut           ; "/": the root
                LDA     f:PATHA - 2,X
                CMP     #':'
                BEQ     @cut           ; "x:/"
                CMP     #'/'
                BEQ     @cut
                DEX                    ; "a/": the "/" dropped (NAMEAT puts it
                LDA     #'/'           ; back)
                STA     FOSEP
@cut:           LDA     #0
                STA     f:PATHA,X
                RTS

; NAMEAT: the entry FIB names put after SPLIT's folder in PATHA, a path to it. 8 bits back.
NAMEAT:         SEP     #$30
                LDX     FOLEN
                LDA     FOSEP
                BEQ     :+
                STA     f:PATHA - 1,X
:               LDY     #0
@n:             PHX
                TYX
                LDA     f:FIB + FIB_NAME,X
                PLX
                STA     f:PATHA,X
                CMP     #0
                BEQ     @x
                INX
                BEQ     @x             ; (past 255: cut; FS_ calls refuse it)
                INY
                BRA     @n
@x:             RTS

; MATCH: C set if FIB's name matches PATHC's pattern: "*" any characters, "?" any one, the rest alike but for case;
; an empty pattern matches every name, and as MS-DOS's ".*" matches a name's end ("*.*", "NAME.*"). 8 bits.
MATCH:          SEP     #$30
                LDA     f:PATHC
                BNE     :+
                SEC
                RTS
:               STZ     MN
                STZ     MP
                LDA     #$FF
                STA     MSP
@l:             LDX     MN
                LDA     f:FIB + FIB_NAME,X
                BEQ     @end
                JSR     UPPER
                STA     MCH
                LDX     MP
                LDA     f:PATHC,X
                CMP     #'*'
                BNE     @q
                STX     MSP            ; a "*": its place kept, and the name's
                INC     MP
                LDA     MN
                STA     MSN
                BRA     @l
@q:             CMP     #'?'
                BEQ     @one
                JSR     UPPER
                CMP     MCH
                BEQ     @one
                LDA     MSP            ; no match: back to the last "*", one more
                CMP     #$FF           ; of the name its
                BEQ     @no
                INC     A
                STA     MP
                INC     MSN
                LDA     MSN
                STA     MN
                BRA     @l
@one:           INC     MP
                INC     MN
                BRA     @l
@end:           LDX     MP             ; the name's end: "*"s and ".*"s left
@e:             LDA     f:PATHC,X
                BEQ     @yes
                CMP     #'*'
                BEQ     @s
                CMP     #'.'
                BNE     @no
                LDA     f:PATHC + 1,X
                CMP     #'*'
                BNE     @no
                INX
@s:             INX
                BRA     @e
@yes:           SEC
                RTS
@no:            CLC
                RTS

UPPER:          CMP     #'a'
                BCC     :+
                CMP     #'z' + 1
                BCS     :+
                AND     #$DF
:               RTS

; OPDIR: PATHA's folder opened (FS_OPEN to read) to DIRH; a folder that isn't there, or a file, Path not found.
; RDDIR: its next entry to FIB, C set at the end (the handle closed); hidden and system ones passed over. 8 bits back.
OPDIR:          LDA     #FSO_READ
                JSR     FSOPEN
                BCS     @e
                STA     DIRH
                RTS
@e:             CMP     #E_NOTFOUND
                BEQ     :+
                CMP     #E_NOTDIR
                BEQ     :+
                JMP     DSKERR
:               LDA     #ERRPNF
                JMP     ERROR

RDDIR:          LDA     DIRH
                JSR     FSNEXT
                BCS     @end
                LDA     f:FIB + FIB_FLAGS
                AND     #FSF_HIDDEN | FSF_SYSTEM
                BNE     RDDIR
                CLC
                RTS
@end:           PHA
                JSR     CLDIR
                PLA
                CMP     #E_NOTFOUND    ; (the end; another error raised)
                BEQ     :+
                JMP     DSKERR
:               SEC
                RTS

; CLDIR: DIRH closed. 8 bits back.
CLDIR:          LDA     DIRH
                JMP     FSCLOS

; KILW: KILL with "*" or "?": each file of the folder whose name matches deleted; none, File not found. One open
; (GW-BASIC's own handle on it) is File already open (FS_DELETE's E_BUSY), the folder closed first.
KILW:           JSR     SPLIT
                JSR     OPDIR
                STZ     FMCNT
@n:             JSR     RDDIR
                BCS     @x
                LDA     f:FIB + FIB_KIND
                CMP     #FSK_FILE
                BNE     @n
                JSR     MATCH
                BCC     @n
                JSR     NAMEAT
                JSR     FSDEL
                BCS     @e
                INC     FMCNT
                BRA     @n
@e:             PHA
                JSR     CLDIR
                PLA
                JMP     DSKERR
@x:             LDA     FMCNT
                BNE     :+
                JMP     DERFNF
:               RTS

; FLS816: FILES's list: A 0 every entry of the current folder, else the name at PTR2, RCL bytes: a
; folder (all its entries), or a pattern in one ("*" and "?", MATCH). The folder's name on a line first (the
; current one's as PROC_CWD gives it), then the entries that match in the shell's Tab list's columns ((a)): as
; wide as the longest name and two, as many as fit the width (LINLEN), each folder's name with a "/" after it;
; none, File not found. Then the volume's free space for FILES: FREEB its blocks (24 bits) and FREESH their
; size's power of 2; C set, no free space line (the volume not found).
FLS816:         SEP     #$30
                CMP     #0
                BNE     @name
                STZ     PLEN
                STZ     PLAST
                STZ     PWILD
                LDA     #0
                STA     f:PATHA
                BRA     @sp
@name:          LDA     #1
                JSR     PATHCP
                BCC     :+
                JMP     DERIFN
:               LDA     PWILD          ; a folder, named whole?
                BNE     @sp
                LDA     PLEN
                CMP     PLAST
                BEQ     @sp            ; ("x/", "x:": SPLIT's)
                JSR     FSSTAT
                BCS     @sp
                LDA     f:FIB + FIB_KIND
                CMP     #FSK_FOLDER
                BNE     @sp
                LDA     #0             ; all of it
                STA     f:PATHC
                BRA     @hd
@sp:            JSR     SPLIT
@hd:            LDA     f:PATHA        ; the heading: the folder, or the
                CMP     #'.'           ; current one's
                BNE     @h1
                LDA     f:PATHA + 1
                BNE     @h1
                JSR     FSCWD
                BCS     @h3
                LDX     #0
@h0:            LDA     f:PATHB,X
                BEQ     @h3
                JSR     OUTDO
                INX
                BRA     @h0
@h1:            LDX     #0
@h2:            LDA     f:PATHA,X
                BEQ     @h3
                JSR     OUTDO
                INX
                BRA     @h2
@h3:            JSR     CRDO
                JSR     OPDIR          ; pass 1: the widest
                STZ     FWID
                STZ     FMCNT
@w:             JSR     RDDIR
                BCS     @w2
                JSR     MATCH
                BCC     @w
                INC     FMCNT
                JSR     NLEN
                CMP     FWID
                BCC     @w
                STA     FWID
                BRA     @w
@w2:            LDA     FMCNT
                BNE     :+
                JMP     DERFNF
:               LDA     FWID           ; the column: the widest and 2
                CLC
                ADC     #2
                BCC     :+
                LDA     #255
:               STA     FWID
                LDX     #0             ; the columns: LINLEN / it, at least 1
                LDA     LINLEN
@cl:            CMP     FWID
                BCC     @c2
                SBC     FWID
                INX
                BRA     @cl
@c2:            TXA
                BNE     :+
                INC     A
:               STA     FCOLS
                JSR     OPDIR          ; pass 2: the names
                STZ     FCOL
@p:             JSR     RDDIR
                BCS     @pe
                JSR     MATCH
                BCC     @p
                JSR     POLKEY         ; ^C, ^S between the names
                LDA     FCOL           ; the last one's padding first
                BEQ     @p2
@pad:           LDA     FPAD
                BEQ     @p2
                DEC     FPAD
                LDA     #' '
                JSR     OUTDO
                BRA     @pad
@p2:            JSR     NLEN
                STA     FPAD
                LDA     FWID
                SEC
                SBC     FPAD
                STA     FPAD
                LDX     #0
@pc:            LDA     f:FIB + FIB_NAME,X
                BEQ     @pd
                PHX
                JSR     OUTDO
                PLX
                INX
                BNE     @pc
@pd:            LDA     f:FIB + FIB_KIND
                CMP     #FSK_FOLDER
                BNE     :+
                LDA     #'/'
                JSR     OUTDO
:               INC     FCOL
                LDA     FCOL
                CMP     FCOLS
                BCC     @p
                JSR     CRDO
                STZ     FCOL
                BRA     @p
@pe:            LDA     FCOL
                BEQ     VFREE
                JSR     CRDO
                ; (on to VFREE)

; VFREE: the free space of PATHA's volume (FS_VOLINFO's, the one of its name: PATHA's "name:" or PROC_CWD's) to
; FREEB and FREESH, its number, from 1, to VIDX; C set if none. 8 bits back.
VFREE:          SEP     #$30
                LDX     #0             ; PATHA's ":" before any "/"
@c:             LDA     f:PATHA,X
                BEQ     @cwd
                CMP     #'/'
                BEQ     @cwd
                CMP     #':'
                BEQ     @a
                STA     f:PATHC,X      ; (the pattern isn't needed now)
                INX
                BRA     @c
@a:             LDA     #0
                STA     f:PATHC,X
                BRA     @v
@cwd:           JSR     FSCWD
                BCC     :+
                RTS
:               LDX     #$FF
:               INX
                LDA     f:PATHB,X
                STA     f:PATHC,X
                BEQ     @v
                CMP     #':'
                BNE     :-
                LDA     #0
                STA     f:PATHC,X
@v:             STZ     VIDX           ; each mounted volume's name
@vn:            LDA     VIDX
                JSR     VOLINF
                BCC     :+
                RTS                    ; (past the last: none)
:               INC     VIDX
                LDX     #0
@cmp:           LDA     f:FIB + VIB_NAME,X
                JSR     UPPER
                STA     MCH
                LDA     f:PATHC,X
                JSR     UPPER
                CMP     MCH
                BNE     @vn
                CMP     #0
                BEQ     @got
                INX
                BRA     @cmp
@got:           LDX     #3             ; the blocks
:               LDA     f:FIB + VIB_FREE,X
                STA     FREEB,X
                DEX
                BPL     :-
                STZ     FREESH         ; the block's size's power of 2
                LDX     #3
:               LDA     f:FIB + VIB_BLKSIZE,X
                STA     MN16,X
                DEX
                BPL     :-
@sh:            LSR     MN16 + 3
                ROR     MN16 + 2
                ROR     MN16 + 1
                ROR     MN16
                LDA     MN16
                ORA     MN16 + 1
                ORA     MN16 + 2
                ORA     MN16 + 3
                BEQ     @fit
                INC     FREESH
                BRA     @sh
@fit:
                LDA     FREEB + 3      ; 24 bits: the rest shifted off
                BEQ     @x
                LSR     FREEB + 3
                ROR     FREEB + 2
                ROR     FREEB + 1
                ROR     FREEB
                INC     FREESH
                BRA     @fit
@x:             CLC
                RTS

; NLEN: A FIB's name's length, and 1 for a folder's "/" (255 at most). 8 bits.
NLEN:           SEP     #$30
                LDX     #0
:               LDA     f:FIB + FIB_NAME,X
                BEQ     :+
                INX
                BNE     :-
                DEX
:               LDA     f:FIB + FIB_KIND
                CMP     #FSK_FOLDER
                BNE     :+
                CPX     #255
                BEQ     :+
                INX
:               TXA
                RTS

.rodata

; ERRTAB: GW-BASIC's error for each of OODOS's, by its code; the first entry's if it is past them.
ERRTAB:         .byte   ERRPAE, ERRPAE, ERRPAE, ERRPAE ; -, E_NOFUNC, E_BADARG, E_NOMEM
                .byte   0, ERRTMF, ERRFAO, ERRDME ; E_NOTFOUND (DSKERR's own), E_FULL, E_BUSY, E_BREAK
                .byte   ERRDME, ERRDME, ERRDNR, ERRDWP ; E_FAULT, E_IO, E_NOMEDIA, E_WPROT
                .byte   ERRDNR, ERRFAX, ERRPAE, ERRPNF ; E_CHANGED, E_EXISTS, E_NOTEMPTY, E_NOTDIR
                .byte   ERRPAE, ERRNMX, ERRDFL, ERRDNR ; E_ISDIR, E_BADNAME, E_NOSPACE, E_BADFS
                .byte   ERRDME, ERRPAE, ERRPAE, ERRPAE ; E_DAMAGED, E_NOTIME, E_BADPROG, E_UNSUPP
                .byte   ERRDNR, ERRPAE ; E_NODEV, E_APERTURE
ERRTBN          = * - ERRTAB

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
                .addr   DSKBOT         ; G_BOT (OO-2)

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
APPLIM:         .res    1              ;  and the bytes there are to count, 1-128
CHKN:           .res    1              ; CHKFOP's number
ERDCOD:         .res    1              ; OO-2: the last disk error's code, OODOS's, for ERDEV
FBHELD:         .res    1              ; OO-2: nonzero: an output file has bytes in its big buffer
LDADR:          .res    3              ; DFSTLD's and BLKOUT's place in memory, 24 bits
PRCL:           .res    1              ; PENCOD's and PDECOD's CL and CH
PRCH:           .res    1
FLDSAV:         .res    2              ; FLDGET's and FLDPUT's PTR, kept
RNDAL:          .res    1              ; DSKRND's function (the 8086's AL)
RNDPRD:         .res    4              ; RNDMUL's product (the 8086's DX:AX)
NHI:            .res    1              ; OO-2: a record number's top byte (RECNUM, DSKRND)
MHA:            .res    3              ; MULHI's LEN, shifted
RNDREC:         .res    3              ; DSKRND's record, till it is checked

PCFL:           .res    1              ; PATHCP's: bit 0 wild cards taken
PEXT:           .res    1              ; PATHA's last part has a "."
PWILD:          .res    1              ;   a "*" or "?"
PLAST:          .res    1              ;   its start
PLEN:           .res    1              ; PATHA's length
VHEND:          .res    2              ; VHASH's: the name's end
VHSUM:          .res    2              ;   the sum
VHCH:           .res    2              ;   a character
IDENT:          .res    IDLEN          ; PSYS's and FIDENT's: a file's identity
PFOUND:         .res    1              ; PSYS's: 0 none, 1 a file, 2 a folder
DIRX:           .res    1              ; DIR816's statement
DIRH:           .res    1              ; OPDIR's handle
FOLEN:          .res    1              ; SPLIT's: the folder's length,
FOSEP:          .res    1              ;   the "/" it dropped
MN:             .res    1              ; MATCH's: the name's place,
MP:             .res    1              ;   the pattern's,
MSP:            .res    1              ;   the last "*"'s ($FF none),
MSN:            .res    1              ;   the name's place then
MCH:            .res    1              ;   a character
FMCNT:          .res    1              ; KILW's and FLS816's matches
FWID:           .res    1              ; FLS816's column,
FCOLS:          .res    1              ;   the columns,
FCOL:           .res    1              ;   this one,
FPAD:           .res    1              ;   the padding after the last name
VIDX:           .res    1              ; VFREE's volume, from 1
MN16:           .res    4              ;   the block's size
FREEB:          .res    4              ; the free blocks (24 bits, then 0)
FREESH:         .res    1              ;   their size's power of 2

.segment "FARRAM"

ERDVLN:         .res    1              ;   ERDEV$'s length,
ERDVOL:         .res    FS_VOLNAME_MAX + 1 ;   and its name and ":"
PATHC:          .res    256            ; KILL's and FILES's pattern

FBUFS:          .res    FBUFL * (NMFILE + 1) ; each file's big buffer, by its number

.assert FBUFL = 2048, error, "FBUFAT multiplies by it"
