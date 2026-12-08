; FARCALL.ASM: the calls between the two code banks. This project's own code; none of it is Microsoft's.
;
; The program is two banks of code, A (the segments CODE and RODATA) and B (CODEB and RODATAB: the graphics, the
; screen, the sound and the clock). A call within a bank is a JSR. Across:
;
;   from bank A     JSL B_NAME     B_NAME, in bank B, is JSR NAME, RTL
;   from bank B     JSR A_NAME     A_NAME, in bank B, is a JSL to a JSR NAME, RTL in bank A, then RTS
;
; so a routine always ends in RTS, A_NAME can be jumped to or put in a table as a routine of bank B's own can, and
; every register and flag goes through both ways. A new call across needs its line here; the assembler can't tell that
; a plain JSR is to the other bank, so tools/native.py checks it.

.include "OOBASIC.INC"

.macro  CALLA   name
        .import name
        .export .ident(.concat("A_", .string(name)))
        .local  far
        .code
far:            JSR     name
                RTL
        .segment "CODEB"
.ident(.concat("A_", .string(name))):
                JSL     far
                RTS
.endmacro

.macro  CALLB   name
        .import name
        .export .ident(.concat("B_", .string(name)))
        .segment "CODEB"
.ident(.concat("B_", .string(name))):
                JSR     name
                RTL
.endmacro

; Bank A's routines that bank B calls.
                CALLA   ADVERR
                CALLA   CHKINT
                CALLA   CHRGT2
                CALLA   CHRGTR
                CALLA   CHSNS
                CALLA   CIRCA
                CALLA   CLKGET
                CALLA   CLKSET
                CALLA   CONINT
                CALLA   ERROR
                CALLA   EVTRP
                CALLA   FCERR
                CALLA   FDIVS
                CALLA   FMULS
                CALLA   FRCINT
                CALLA   FRCSNG
                CALLA   FREFAC
                CALLA   FRESTR
                CALLA   FRMEVL
                CALLA   GARBA2
                CALLA   GETBCD
                CALLA   GETBYT
                CALLA   GETIN2
                CALLA   GETSTK
                CALLA   GPUTA
                CALLA   INTFR2
                CALLA   ISLET2
                CALLA   LPTOUT
                CALLA   MAKINT
                CALLA   MSGET
                CALLA   OMERR
                CALLA   OSX
                CALLA   OVERR
                CALLA   PARCHK
                CALLA   PENTST
                CALLA   PKQUE
                CALLA   POLKEY
                CALLA   PTRGET
                CALLA   PUTNEW
                CALLA   QINT
                CALLA   RETVAR
                CALLA   SNERR
                CALLA   STRINI
                CALLA   TIMHK
                CALLA   TSTCEV
                CALLA   VCOLOR
                CALLA   WINRSC
                CALLA   WINXY
                CALLA   WPNT

; Bank B's routines that bank A calls.
                CALLB   BEEPP
                CALLB   CIRCC
                CALLB   CIRCP
                CALLB   CLSP
                CALLB   COLORP
                CALLB   CSRLNP
                CALLB   DATESP
                CALLB   DEVPOL
                CALLB   DRWOP
                CALLB   DSBYTE
                CALLB   DSINFO
                CALLB   DSP816
                CALLB   DSR816
                CALLB   EDTBRK
                CALLB   EVP816
                CALLB   G8BACK
                CALLB   GLINEP
                CALLB   GPUTG
                CALLB   GRPRST
                CALLB   GVIEW
                CALLB   GVWGET
                CALLB   GWWIDP
                CALLB   INICOM
                CALLB   JOYFP
                CALLB   KEYDP
                CALLB   KEYSP
                CALLB   KTSET
                CALLB   LCPYP
                CALLB   LOCATP
                CALLB   LOCLIM
                CALLB   ONSETP
                CALLB   PAINTP
                CALLB   PLAYP
                CALLB   PLONP
                CALLB   POINTP
                CALLB   PRSETP
                CALLB   PSETP
                CALLB   RECCOM
                CALLB   SCINLN
                CALLB   SCNIPL
                CALLB   SCRNFP
                CALLB   SCRNP
                CALLB   SCRSTR
                CALLB   SKEYOP
                CALLB   SNDCOM
                CALLB   SNDINI
                CALLB   SNDRST
                CALLB   SOUNDP
                CALLB   STACOM
                CALLB   SWIDP
                CALLB   TIMESP
                CALLB   TIMOFP
                CALLB   TIMONP
                CALLB   TRMCOM
                CALLB   TXRUN
                CALLB   XFUNP
