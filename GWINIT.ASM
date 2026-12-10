; Derived from Microsoft GW-BASIC (1983).
; Copyright (c) Microsoft Corporation. MIT licence, see LICENSE.
;
; GWINIT.ASM: start-up: the command line, memory and the sign-on. Microsoft's GWINIT.ASM, translated from the
; 8086 to the 65816.

.include "OOBASIC.INC"

.export CMDERR, GWINIT
.import BSTACK, BSTOP, BUF, BUFMIN, B_SCNIPL, B_SCRSTR, B_SKEYOP, CHRGTR, CMDTL, CRDO, ERROR, GIOINP, INITFG
.import IDEADR, IDEON, KBUF, LINGET, LINPRT, MAKUPL, MAXREC, MEMSIZ, OCTCNS, SAVSEG, SCRMOD, SNERR, SYNCHR, SYSTME
.import TEMPST, TOCONS, TOPMEM, TXLEN

CMDT            = CMDTL                ; (the command line, START.ASM's copy; T1's harness has no start-up)

.code

;   TOPMEM STKLOW the BASIC stack, BSTOP down to BSTACK
;
; "Bytes free" is MEMSIZ - TXTTAB - 2, as ITSA86.ASM's: FRE(0) with no
; program.

GWINIT:
                STZ     TTYPOS
                STZ     LPTPOS
                STZ     PTRFIL
                STZ     PTRFIL+1
; GIOINI's (GIO86.ASM 2052): no load under way (NLONLY 0); OO-2: no file 0 open (F0OPN), OODOS doesn't clear a
; program's zero page. Then its DOALDV, each device's start (GIOINP: LPT1:'s width, COM1:'s DCB, SCRN:'s width,
; the keyboard's queue).
                STZ     NLONLY
                STZ     F0OPN
                JSR     GIOINP
; DEF SEG's segment 0, the port's DS (ITSA86.ASM's SAVSEG; RUN leaves it, the CLEAR statement sets it back:
; GCLERC), and the graphics' start-up (GXSTRT): OOLIB's GX_INIT with no event area, then GX_BANK8 (B7's
; question 5).
                STZ     SAVSEG
                STZ     SAVSEG+1
                JSL     B_SCRSTR         ; console's mode, SCRMOD 0. T1's harness has neither)
; On its own screen (SCRMOD, SCRSTR's choice): SCNIPL, the screen cleared, the cursor home, the layer shown, before
; the banner.
                BIT     SCRMOD
                BPL     NOSCRN
                JSL     B_SCNIPL
NOSCRN:
; CPMVR1's (GWINIT.ASM 158): no CHAIN, no MERGE under way.
                STZ     CHNFLG
                STZ     MRGFLG
; INIT's own (GWINIT.ASM 65): KBUF-1 a colon, so a direct line can be run
; again; BUFMIN a comma; no error yet; the string temporaries free.
                LDA     #':'
                STA     KBUF-1
                LDA     #','
                STA     BUFMIN
                STZ     ERRFLG
                STZ     MSWFLG         ; no /M: yet (GWINIT.ASM 107)
; OO-2: AUTO's increment 0 until an AUTO sets one, as GW-BASIC's data segment starts (so AUTO n, first is
; Illegal function call, as PC-BASIC gives it too); OODOS doesn't clear a program's zero page. (AUTFLG starts
; clear by INITSA's NODSKS.)
                STZ     AUTINC
                STZ     AUTINC+1
                LDA     #<TEMPST
                STA     TEMPPT
                LDA     #>TEMPST
                STA     TEMPPT+1
; The memory map.
                CLC                    ; TXTTAB
                LDA     WSEND
                ADC     #1
                STA     TXTTAB
                LDA     WSEND+1
                ADC     #0
                STA     TXTTAB+1
                TPALO           ; the TPA's top
                STA     PTR
                TPAHI
                STA     PTR+1
                DECW    PTR
                LDA     #0             ; a zero at the top, for VAL
                STA     (PTR)
                DECW    PTR
                LDA     PTR            ; MEMSIZ, FRETOP
                STA     MEMSIZ
                STA     FRETOP
                LDA     PTR+1
                STA     MEMSIZ+1
                STA     FRETOP+1
                LDA     TXTTAB         ; room for a program at all?
                CMP     MEMSIZ
                LDA     TXTTAB+1
                SBC     MEMSIZ+1
                BCC     :+
                LDA     #7             ; OMERRR: Out of memory (and CMDERR)
                JMP     ERRORJ
:               LDA     #<BSTOP        ; the BASIC stack
                STA     TOPMEM
                LDA     #>BSTOP
                STA     TOPMEM+1
                LDA     #<BSTACK
                STA     STKLOW
                LDA     #>BSTACK
                STA     STKLOW+1
; TBFLP to NXTBYT (GWINIT.ASM 196): the command line's file name, if there is one, to BUF with a quote before
; it, for INITSA's LRUN to take as a formula (the 8086's TEMP8 then BUF); else BUF a zero. The tail (OO-2:
; BP_DMA's, its length first, as CP/M's TBUFF) is moved down over its length and ended by a zero; leading spaces
; skipped (CHRGTR); the name runs to the end or a switch, where the switches start (SCANSW). PTR2 is TEMP8. ((a):
; "/" separates folders too, and the shell's Tab types it): only a "-" or "/", a character and a ":" start the
; switches (ISSWT); the name's trailing spaces are dropped (Tab ends a file's name with one); and a name given in
; quotes has them already.
                LDX     CMDT           ; CH: the count
                LDY     #0
                CPX     #0
                BEQ     ENDCMD
TBFLP:          LDA     CMDT+1,Y
                STA     CMDT,Y
                INY
                DEX
                BNE     TBFLP
ENDCMD:         LDA     #0             ; the terminator, for CHRGTR
                STA     CMDT,Y
                TYA                    ; TEMP8 at it: no name
                CLC
                ADC     #<CMDT
                STA     PTR2
                LDA     #>CMDT
                ADC     #0
                STA     PTR2+1
                LDA     #<(CMDT-1)
                STA     TXTPTR
                LDA     #>(CMDT-1)
                STA     TXTPTR+1
                JSR     CHRGTR         ; leading spaces passed over
                CMP     #0
                JEQ     DONCMD
                JSR     ISSWT
                JEQ     FNDSLH
                LDX     TXTPTR         ; (a quote there already: TEMP8 at it)
                STX     PTR2
                LDX     TXTPTR+1
                STX     PTR2+1
                CMP     #'"'
                BEQ     NXSLH
                DECW    TXTPTR         ; a quote before the name
                PHA
                LDA     #'"'
                STA     (TXTPTR)
                LDA     TXTPTR
                STA     PTR2
                LDA     TXTPTR+1
                STA     PTR2+1
                PLA
                INCW    TXTPTR
ISSLH:
                JSR     ISSWT
                BEQ     FNDSW
NXSLH:          JSR     CHRGTR
                CMP     #0
                BNE     ISSLH
                JSR     TRIMSP
                JMP     DONCMD

; ISSWT: A (TXTPTR)'s character: Z set if a switch is there; else Z clear, A kept. OO-2: a switch is a "-", a
; character and a ":", the "-" at a word's start (the line's first character, or after a space), since OODOS's
; switches start with "-" and a name may hold one ("MY-GAME.BAS", a volume "A-B:"). Or, as before, a "/", a
; character and a ":" anywhere: OODOS 2.x's deprecated form, removed in 2.7's time. Neither is ever a path's, as no
; name holds a ":" after a "/"; so "/GAMES/X.BAS" and "-X.BAS" are names.
ISSWT:          CMP     #'/'
                BEQ     @sw
                CMP     #'-'
                BNE     @x
                LDA     TXTPTR+1       ; the line's first character?
                CMP     #>CMDT
                BNE     @pv
                LDA     TXTPTR
                CMP     #<CMDT
                BEQ     @sw
@pv:            DECW    TXTPTR         ; else the one before it: a space?
                LDA     (TXTPTR)
                PHA
                INCW    TXTPTR
                PLA
                CMP     #' '
                BNE     @n
@sw:            LDY     #1
                LDA     (TXTPTR),Y
                BEQ     @n             ; (the line's end: no switch)
                INY
                LDA     (TXTPTR),Y
                CMP     #':'
                BEQ     @x
@n:             LDA     (TXTPTR)       ; the "-" or "/" again (Z clear)
@x:             RTS

; TRIMSP: the spaces before TXTPTR made zeros (the name's quote stops it).
TRIMSP:         LDA     TXTPTR
                PHA
                LDA     TXTPTR+1
                PHA
@l:             DECW    TXTPTR
                LDA     (TXTPTR)
                CMP     #' '
                BNE     @x
                LDA     #0
                STA     (TXTPTR)
                BRA     @l
@x:             PLA
                STA     TXTPTR+1
                PLA
                STA     TXTPTR
                RTS

FNDSW:          JSR     TRIMSP
FNDSLH:         LDA     (TXTPTR)       ; OO-2: the "/" or "-", for WASI
                STA     f:SWCH1
                LDA     #0             ; the name ends at the "/"
                STA     (TXTPTR)
; SCANSW (GWINIT.ASM 237): the switches, each "/" and a letter, a colon and a number (GETVAL); OO-2: "-" for the
; "/" (OODOS's form; "/" is deprecated, removed in OODOS 2.7's time), the two mixed as one likes. /M: is the
; memory's top (MSWSIZ, MSWFLG set); /F: is read and ignored, as the 8086's ("dynamic number of files": OO-2,
; the files are 3). /S: (OO-2-11-21, which narrows that decision to /F) is the most a random file's LEN may be,
; MAXREC, 1 to 32,767, as the IBM manual's OPEN has it (p. 221), 128 if it isn't given; 0 or past 32,767 is the
; command line's error (the source's WASS reads it and ignores it: "GIO has dynamic record size"). /C: is read
; and ignored (OO-2: COM1's buffer isn't sized, so CSWFLG and CSWSIZ aren't kept). Any other letter, or a switch
; not followed by "/", "-" or the end, is Syntax error, which before start-up is done is CMDERR's "Error detected
; in command line". OO-2: -I: (WASI) is the IDE's.
SCANSW:         JSR     CHRGTR         ; the letter after the "/"
SCANS1:         JSR     MAKUPL
                CMP     #'S'
                BEQ     WASS
                CMP     #'C'
                BEQ     WASC
                CMP     #'F'
                BEQ     WASF
                CMP     #'I'
                JEQ     WASI
                CMP     #'M'
                BEQ     :+
                JMP     SNERR
:               JSR     GETVAL         ; DX: the top asked for
                LDA     RDL
                STA     MSWSIZ
                LDA     RDH
                STA     MSWSIZ+1
                LDA     #$FF
                STA     MSWFLG
FOK:            DECW    TXTPTR         ; that character again
                JSR     CHRGTR
                BEQ     DONCMD         ; the end
                CMP     #'-'           ; OO-2: the next switch's "-"
                BEQ     :+
                JSR     SYNCHR         ; or its "/"
                .byte   '/'
                BRA     SCANS1
:               JSR     CHRGTR
                BRA     SCANS1

WASS:           JSR     GETVAL         ; OO-2: MAXREC, 1 to 32,767
                LDA     RDH
                BMI     @e
                ORA     RDL
                BEQ     @e
                LDA     RDL
                STA     MAXREC
                LDA     RDH
                STA     MAXREC+1
                BRA     FOK
@e:             JMP     SNERR          ; (CMDERR's, before start-up is done)

WASC:                                  ; OO-2: /C: read, not kept
WASF:           JSR     GETVAL
                BRA     FOK

GOMERR:         LDA     #7             ; ITSA86.ASM 207 (OMERR): Out of memory
                JMP     ERROR

; DONCMD (GWINIT.ASM 280): MAPCLC's check of /M:, then the name to BUF. OO-2: /M:'s n is CLEAR's n (BIMISC.ASM
; CLEARP), the workspace's top: VAL's zero at n - 1, MEMSIZ and FRETOP n - 2; above n is left alone. MAPCLC's
; check: n no more than the TPA's top (the base page's BDOS address, the 8086's maximum), else Out of memory.
; And MAPINI's (ITSA86.ASM 160): n less 32 above TXTTAB (OO-2: the BASIC stack is fixed RAM, not taken from
; below n), else Out of memory; the 8086 makes that check after the heading, as a BASIC error that leaves the
; memory as it was: OO-2, here with MAPCLC's, so a /M: too small is the command line's error too. Either is,
; before start-up is done, CMDERR's.
DONCMD:         LDA     MSWFLG
                BEQ     NOMOPT
                TPALO           ; MAXREQ: the most there is >= n?
                CMP     MSWSIZ
                TPAHI
                SBC     MSWSIZ+1
                BCC     GOMERR
                SEC                    ; n - 32 (none: Out of memory)
                LDA     MSWSIZ
                SBC     #32
                STA     RBL
                LDA     MSWSIZ+1
                SBC     #0
                STA     RBH
                BCC     GOMERR
                LDA     TXTTAB         ; above TXTTAB? (JBE GOMERR)
                CMP     RBL
                LDA     TXTTAB+1
                SBC     RBH
                BCS     GOMERR
                LDA     MSWSIZ         ; the new top: VAL's zero, then MEMSIZ
                STA     PTR
                LDA     MSWSIZ+1
                STA     PTR+1
                DECW    PTR
                LDA     #0
                STA     (PTR)
                DECW    PTR
                LDA     PTR
                STA     MEMSIZ
                STA     FRETOP
                LDA     PTR+1
                STA     MEMSIZ+1
                STA     FRETOP+1
NOMOPT:         LDY     #0             ; NXTBYT: to BUF, to its zero
NXTBYT:         LDA     (PTR2),Y
                STA     BUF,Y
                INY
                CMP     #0
                BNE     NXTBYT
; The heading: GETHED's (the OEM's) line, then HEDING (GWRAM.ASM 36), with
; Microsoft's copyright as GW-BASIC has it and its date's field, blank. Not
; with a program named on the command line (GWINIT.ASM 400: PRNTND, and
; FREFLG set, so no bytes free either).
                LDA     BUF
                BNE     PRNTND
                LDA     #<OEMHED
                STA     PTR
                LDA     #>OEMHED
                STA     PTR+1
                JSR     STROUTC
                LDA     #<HEDING
                STA     PTR
                LDA     #>HEDING
                STA     PTR+1
                JSR     STROUTC
; MAPINI's message (ITSA86.ASM 189): the bytes free.
                SEC
                LDA     MEMSIZ
                SBC     TXTTAB
                STA     RBL
                LDA     MEMSIZ+1
                SBC     TXTTAB+1
                STA     RBH
                SEC
                LDA     RBL
                SBC     #2
                STA     RBL
                BCS     :+
                DEC     RBH
:               JSR     LINPRT
                LDA     #<WORDS
                STA     PTR
                LDA     #>WORDS
                STA     PTR+1
                JSR     STROUTC
                JSR     CRDO
; PRNTND (GWINIT.ASM 416): the key line on (SKEYON) in screen mode, unless a program is named (KEYSW off then,
; the source's); console mode has none.
PRNTND:         BIT     SCRMOD
                BPL     KEYSOF
                LDA     BUF
                BNE     KEYSOF
                JSL     B_SKEYOP
KEYSOF:         LDA     #$FF           ; errors are BASIC's from now on
                STA     INITFG
                RTS

; GETVAL (GWINIT.ASM 272): the letter passed, a colon, then CNSGET's number
; in DX.
GETVAL:         JSR     CHRGTR
                JSR     SYNCHR
                .byte   ':'
; CNSGET (GWEVAL.ASM 804): "&" is OCTCNS's &H or &O, anything else LINGET's
; line number (0 to 65529). TXTPTR returns at the character after it.
CNSGET:         CMP     #'&'
                BEQ     :+
                JMP     LINGET
:               JMP     OCTCNS

ERRORJ:         JMP     ERROR

; WASI (OO-2): -I:address, given by the IDE (docs/basic-ide.md, section 2): its block's address, 1 to 6 hex digits,
; to IDEADR, and IDEON set (OODOS.ASM IDEFIL). The "-" form only: "/I:" is Syntax error.
WASI:           DECW    TXTPTR         ; the character before the letter
                LDA     (TXTPTR)
                PHA
                INCW    TXTPTR
                PLA
                BNE     :+
                LDA     f:SWCH1        ; (the first switch's: FNDSLH made it the name's end)
:               CMP     #'-'
                BNE     @e
                JSR     CHRGTR
                JSR     SYNCHR
                .byte   ':'
                STZ     RDL            ; RDL, RDH and RBL: the address
                STZ     RDH
                STZ     RBL
                LDX     #0             ; X: the digits
@d:             JSR     MAKUPL         ; the character at TXTPTR
                SEC
                SBC     #'0'
                CMP     #10
                BCC     @v
                SBC     #'A' - '0' - 10 ; (C set)
                CMP     #10
                BCC     @n
                CMP     #16
                BCS     @n
@v:             CPX     #6
                BCS     @e
                LDY     #4
@s:             ASL     RDL
                ROL     RDH
                ROL     RBL
                DEY
                BNE     @s
                ORA     RDL
                STA     RDL
                INX
                INCW    TXTPTR
                BRA     @d
@n:             CPX     #0             ; none: Syntax error
                BEQ     @e
                LDA     RDL
                STA     f:IDEADR
                LDA     RDH
                STA     f:IDEADR+1
                LDA     RBL
                STA     f:IDEADR+2
                LDA     #1
                STA     f:IDEON
                JMP     FOK
@e:             JMP     SNERR

; CMDERR (GWINIT.ASM 445): an error before start-up was done: the heading, the command line blamed, and back to
; OODOS. to the console even in screen mode (the warm boot shows it again; TXBUF would never be run), so SCRMOD
; is clear while it prints, and put back for SYSTME's drains. The display is given back first (OODOS.ASM
; TOCONS).
CMDERR:         LDA     SCRMOD
                PHA
                JSR     TOCONS
                STZ     SCRMOD
                STZ     TXLEN
                LDA     #<HEDING
                STA     PTR
                LDA     #>HEDING
                STA     PTR+1
                JSR     STROUTC
                LDA     #<CERMSG
                STA     PTR
                LDA     #>CERMSG
                STA     PTR+1
                JSR     STROUTC
                PLA
                STA     SCRMOD
                JMP     SYSTME

.rodata

OEMHED:         .byte   "OOBASIC for the OO-2, derived from GW-BASIC", 0 ; GETHED's
HEDING:         .byte   13, 10, "(C) Copyright Microsoft 1982"
                .byte   "         ", 13, 10, 0           ; $DATE: blank
CERMSG:         .byte   13, 10, "Error detected in command line", 13, 10, 0
WORDS:          .byte   " Bytes free", 0

.data

MSWSIZ:         .res    2              ; GWRAM.ASM's: /M:'s value
MSWFLG:         .res    1              ; and whether there was one

.segment "FARRAM"

SWCH1:          .res    1              ; OO-2: the first switch's "/" or "-" (WASI's)
