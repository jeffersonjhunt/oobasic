; OODOS.ASM: the calls to OODOS. The interpreter was written to a CP/M-like BDOS (its numbers are in
; OOBASIC.INC); BDOS and DOSFN answer those calls with OODOS's own. This project's own code; none of it is
; Microsoft's.

.include "OOBASIC.INC"
.include "os.inc"
.smart

.export DIR816, ERDVLN, ERDVNM, ERDVOL, FIB, FIDENT, FLS816, FREEB, FREESH, FSCLOS, FSDEL, FSINFO, FSOPEN, FSPOS
.export FSREAD, FSROOM, FSSEEK, FSTRUN, FSWRIT, IDENT, IOADR, IOCNT, IODONE, IOPOS, KILONE, KILW, OSA, OSF, OSR, OSX, OSY
.export PATHAB, PATHCP, PBAS, PEXT, PFOUND, PSYS, PWILD, RENAM, TOCONS, VFREE, VIDX, WSBUF, YIELD, YLDINI
.import CRDO, DERFAE, DERFNF, DERIFN, DERRAD, DSKERR, ERROR, LINLEN, OSVB, OUTDO, POLKEY, SCRMOD, TXLEN, YLD

BP              = $FE                  ; function 10's pointer: the page's last 2 bytes, no one else's
DAY2000         = 8036                 ; 2000-01-01, OODOS 1.x's day count (1978-01-01 day 1)
ERRPAE          = 75                   ; Path/File access error
ERRPNF          = 76                   ; Path not found

.macro  OSC     fn                     ; OS_CALL, A's low byte its argument; A its result's low byte
        LDX     #<fn
        LDY     #>fn
        JSR     OSCALL
.endmacro

.code

; OSX: OS_CALL for the 8-bit code (START.ASM's start-up, and here): the function OSF, A OSA, Y OSY (a pointer's
; bank, or 0); back with A, X and Y 8 bits, OSR and OSR+2 the call's A and X, A OSR's low byte, C the call's
; (set: OSR the error). OSCWS sets OSY to the workspace's bank (DBR's) first: a block or a buffer in it.

BDOS:        PHP
                CLD
                CPY     #C_WRITE
                BEQ     @out
                CPY     #C_RAWIO
                BEQ     @raw
                CPY     #C_STAT
                BEQ     @stat
                CPY     #L_WRITE
                BEQ     @zero          ; no printer: what is sent is dropped
                CPY     #C_MODE
                BEQ     @zero
                CPY     #F_DMAOFF
                BEQ     @dma
                CPY     #C_READSTR
                BEQ     @line
                CPY     #P_TERMCPM
                BEQ     @exit
                CPY     #T_GET
                BEQ     @tget
                CPY     #T_SET
                BEQ     @tset
                CPY     #O_FRAME
                BEQ     @frame
                LDA     #$FF           ; a function it hasn't
                TAX
@dos:           PLP
                RTS
@tget:          JSR     TGET
                PLP
                RTS
@tset:          JSR     TSET
                BRA     @zero
@frame:         JSR     FRAME
                PLP
                RTS
@out:           OSC     CON_OUT
@zero:          LDA     #0
                TAX
                PLP
                RTS
@raw:           CMP     #$FD           ; $FD-$FF: a key, if one is waiting; else A out
                BCC     @out
                OSC     CON_STATUS
                CMP     #0
                BEQ     @zero
                OSC     CON_IN
                LDX     #0
                PLP
                RTS
@stat:          OSC     CON_STATUS
                LDX     #0
                PLP
                RTS
@dma:           STA     DMA
                STX     DMA+1
                BRA     @zero
@exit:          LDA     #0
                OSC     OS_EXIT        ; never returns
@line:          STA     LNP            ; the buffer: A/X, or the DMA buffer with what it holds first
                STX     LNP+1
                ORA     LNP+1
                STZ     LNN
                BNE     @next
                LDA     DMA
                STA     LNP
                LDA     DMA+1
                STA     LNP+1
                OSC     CON_IN         ; the first key before them, as run6502's function 10, which shows
                PHA                    ;   them only when a line is typed (T1's: console has its own)
@pre:           LDA     LNP            ; the characters already there, as if typed
                STA     BP
                LDA     LNP+1
                STA     BP+1
                LDA     LNN
                CMP     (BP)
                BCS     @key
                CLC
                ADC     #2
                TAY
                LDA     (BP),Y
                BEQ     @key
                OSC     CON_OUT
                INC     LNN
                BRA     @pre
@key:           PLA                    ; the first key
                BRA     @got
@next:          OSC     CON_IN
@got:
                CMP     #13
                BEQ     @end
                CMP     #8
                BEQ     @bs
                CMP     #127
                BEQ     @bs
                CMP     #$15           ; ^U
                BEQ     @kill
                CMP     #$18           ; ^X
                BEQ     @kill
                CMP     #3             ; ^C: kept, and the line ends (INLIN's break)
                BNE     @keep
                JSR     @put
                BRA     @end0
@keep:          JSR     @put
                BRA     @next
@kill:          LDA     LNN            ; the whole line rubbed out
                BEQ     @next
                JSR     @rub
                BRA     @kill
@bs:            LDA     LNN
                BEQ     @next
                JSR     @rub
                BRA     @next
@end:           OSC     CON_OUT        ; the CR, as function 10 echoes it
@end0:
                LDA     LNP
                STA     BP
                LDA     LNP+1
                STA     BP+1
                LDY     #1
                LDA     LNN
                STA     (BP),Y
                BRL     @zero
@put:           PHA                    ; A into the line, shown (^C not: INLIN says it); full: dropped
                LDA     LNP
                STA     BP
                LDA     LNP+1
                STA     BP+1
                LDA     LNN
                CMP     (BP)
                PLA
                BCS     @pd
                PHA
                LDA     LNN
                CLC
                ADC     #2
                TAY
                PLA
                STA     (BP),Y
                INC     LNN
                CMP     #3
                BEQ     @pd
                OSC     CON_OUT
@pd:            RTS
@rub:           DEC     LNN            ; the last character rubbed out
                LDA     #8
                OSC     CON_OUT
                LDA     #' '
                OSC     CON_OUT
                LDA     #8
                OSC     CON_OUT
                RTS

; OSCALL: OS_CALL's function X (low) and Y (high), A's low byte its argument (D1's convention: 16-bit registers);
; back with 8-bit registers, A the result's low byte.
OSCALL:         STX     OSF
                STY     OSF+1
                REP     #$30
                .a16
                .i16
                AND     #$00FF
                LDX     OSF
                JSL     OS_CALL
                SEP     #$30
                .a8
                .i8
                RTS

; OSX and OSCWS, as above.
OSCWS:          PHB
                PLA
                STA     OSY
                STZ     OSY+1
OSX:            REP     #$30
                .a16
                .i16
                LDX     OSF
                LDY     OSY
                LDA     OSA
                JSL     OS_CALL
                STA     OSR
                STX     OSR+2
                SEP     #$30
                .a8
                .i8
                LDA     OSR            ; (C kept: the call's)
                RTS

; TOCONS: GW-BASIC is about to say why it ends before it has started (CMDERR; ERRFIN, the program named on the
; command line not loaded): the console is COM1 alone while a program has the display, so on its own screen the
; display is given back (VID_CLOSE) and the output is the console's from here. A, X and Y used.
TOCONS:         BIT     SCRMOD
                BPL     @x
                STZ     SCRMOD
                STZ     TXLEN
                LDA     #<VID_CLOSE
                STA     OSF
                LDA     #>VID_CLOSE
                STA     OSF+1
                STZ     OSA
                STZ     OSA+1
                STZ     OSY
                STZ     OSY+1
                JMP     OSX
@x:             RTS

; YLDINI (START.ASM's start-up): YLD nonzero if group $04's interface is 2 or later (PROC_YIELD's): OS_VERSION
; into OSVB, as far as group $04's word. YIELD: INKEY$ with nothing waiting (GIOKYB.ASM): the rest of the slice
; given away by PROC_YIELD, where there is one. A, X and Y used.
YLDINI:         LDA     #0
                STA     f:YLD
                LDA     #OSV_GROUPS + 2 * 5
                STA     f:OSVB + OSV_LEN
                LDA     #0
                STA     f:OSVB + OSV_LEN + 1
                STZ     OSF
                STZ     OSF+1
                LDA     #<OSVB
                STA     OSA
                LDA     #>OSVB
                STA     OSA+1
                LDA     #^OSVB
                STA     OSY
                STZ     OSY+1
                JSR     OSX
                BCS     @x
                LDA     f:OSVB + OSV_LEN       ; the table as far as group $04
                CMP     #OSV_GROUPS + 2 * 5
                BCC     @x
                LDA     f:OSVB + OSV_NGROUPS   ; (the groups it has, 5 at least)
                CMP     #5
                LDA     f:OSVB + OSV_NGROUPS + 1
                SBC     #0
                BCC     @x
                LDA     f:OSVB + OSV_GROUPS + 2 * 4 ; group $04's version: 2 or later
                CMP     #2
                LDA     f:OSVB + OSV_GROUPS + 2 * 4 + 1
                SBC     #0
                BCC     @x
                LDA     #1
                STA     f:YLD
@x:             RTS

YIELD:          LDA     f:YLD
                BEQ     @x
                LDA     #<PROC_YIELD
                STA     OSF
                LDA     #>PROC_YIELD
                STA     OSF+1
                STZ     OSA
                STZ     OSA+1
                STZ     OSY
                STZ     OSY+1
                JSR     OSX
@x:             RTS

; OSTMB: OS_TIME_GET or OS_TIME_SET (A the operation's low byte) on TMB.
OSTMB:          STA     OSF
                STZ     OSF+1
                LDA     #<TMB_SIZE
                STA     TMB + TMB_LEN
                STZ     TMB + TMB_LEN + 1
                LDA     #<TMB
                STA     OSA
                LDA     #>TMB
                STA     OSA+1
                JMP     OSCWS

; TGET: T_GET (105) into the 4 bytes at A/X: the day count (1978-01-01 day 1), the hour and the minute (BCD); A the
; second (BCD), X 0; no clock, X $FF.
TGET:           STA     BP
                STX     BP+1
                LDA     #<OS_TIME_GET
                JSR     OSTMB
                BCC     @ok
                LDA     #0
                LDX     #$FF
                RTS
@ok:            REP     #$30
                .a16
                .i16
                LDA     #DAY2000       ; the years from 2000
                STA     DAYS
                LDX     #2000
@y:             CPX     TMB + TMB_YEAR
                BCS     @m
                TXA
                JSR     YLEN
                CLC
                ADC     DAYS
                STA     DAYS
                INX
                BRA     @y
@m:             SEP     #$30           ; the months before this one
                .a8
                .i8
                LDX     #1
@ml:            CPX     TMB + TMB_MONTH
                BCS     @d
                JSR     MLEN
                CLC
                ADC     DAYS
                STA     DAYS
                BCC     :+
                INC     DAYS+1
:               INX
                BRA     @ml
@d:             LDA     TMB + TMB_DAY  ; and the day's, less 1
                DEC     A
                CLC
                ADC     DAYS
                LDY     #0
                STA     (BP),Y
                LDA     DAYS+1
                ADC     #0
                INY
                STA     (BP),Y
                LDA     TMB + TMB_HOUR
                JSR     BINBCD
                INY
                STA     (BP),Y
                LDA     TMB + TMB_MINUTE
                JSR     BINBCD
                INY
                STA     (BP),Y
                LDA     TMB + TMB_SECOND
                JSR     BINBCD
                LDX     #0
                RTS

; TSET: T_SET (104) from the 4 bytes at A/X, as T_GET's; the second 0. A day before 2000's, or past 2199's, is
; refused by OS_TIME_SET and nothing set (DATE$ takes 2000-2099 alone).
TSET:           STA     BP
                STX     BP+1
                LDY     #3
                LDA     (BP),Y
                JSR     BCDBIN
                STA     TMB + TMB_MINUTE
                DEY
                LDA     (BP),Y
                JSR     BCDBIN
                STA     TMB + TMB_HOUR
                STZ     TMB + TMB_SECOND
                REP     #$30
                .a16
                .i16
                LDA     (BP)           ; the days from 2000-01-01
                SEC
                SBC     #DAY2000
                BCC     @x
                STA     DAYS
                LDX     #2000
@y:             TXA
                JSR     YLEN
                STA     TMB            ; (the block's length, set again by OSTMB)
                LDA     DAYS
                CMP     TMB
                BCC     @m
                SBC     TMB
                STA     DAYS
                INX
                BRA     @y
@m:             STX     TMB + TMB_YEAR
                SEP     #$30
                .a8
                .i8
                LDX     #1
@ml:            JSR     MLEN
                STA     TMB
                LDA     DAYS+1         ; DAYS < its days?
                BNE     @next
                LDA     DAYS
                CMP     TMB
                BCC     @d
@next:          LDA     DAYS
                SEC
                SBC     TMB
                STA     DAYS
                BCS     :+
                DEC     DAYS+1
:               INX
                BRA     @ml
@d:             STX     TMB + TMB_MONTH
                INC     A
                STA     TMB + TMB_DAY
                LDA     #<OS_TIME_SET
                JMP     OSTMB
@x:             SEP     #$30
                .a8
                .i8
                RTS

; MLEN: A the days of month X (1-12) of the year TMB + TMB_YEAR. Y kept.
MLEN:           LDA     f:MDAYS-1,X    ; (a table in the code bank)
                CPX     #2
                BNE     :+
                LDA     TMB + TMB_YEAR
                AND     #3
                BNE     @f
                LDA     #29
                RTS
@f:             LDA     #28
:               RTS

; BINBCD: A (0-99) as BCD. BCDBIN: A (BCD) as binary. X kept.
BINBCD:         PHX
                LDX     #0
:               CMP     #10
                BCC     :+
                SBC     #10
                INX
                BRA     :-
:               STA     OSR+3          ; (scratch: OSR's last byte)
                TXA
                ASL     A
                ASL     A
                ASL     A
                ASL     A
                ORA     OSR+3
                PLX
                RTS

BCDBIN:         PHA
                AND     #$0F
                STA     OSR+3
                PLA
                LSR     A
                LSR     A
                LSR     A
                LSR     A
                STA     OSR+2          ; tens x 10: x 8 + x 2
                ASL     A
                ASL     A
                ASL     A
                ADC     OSR+2
                ADC     OSR+2
                ADC     OSR+3
                RTS

; FRAME: O_FRAME (80), the block at A/X: FT_COUNT's ms (+1-4) from TM_MS; the frames (+5-8) 0. Others A = X = $FF.
FRAME:          STA     BP
                STX     BP+1
                LDA     (BP)
                CMP     #FT_COUNT
                BEQ     :+
                LDA     #$FF
                TAX
                RTS
:               LDA     #<TM_MS
                STA     OSF
                LDA     #>TM_MS
                STA     OSF+1
                JSR     OSX
                LDY     #1
:               LDA     OSR-1,Y
                STA     (BP),Y
                INY
                CPY     #5
                BCC     :-
                LDA     #0
:               STA     (BP),Y
                INY
                CPY     #9
                BCC     :-
                LDA     #0
                TAX
                RTS

; YLEN: A (16 bits) the days of year A (16 bits): 366 each fourth year, as the DS3231 counts them (2000-2199).
YLEN:           REP     #$20           ; (16 bits already: said, for tools/native.py's reading)
                .a16
                AND     #3
                BEQ     :+
                LDA     #365
                RTS
:               LDA     #366
                RTS
                .a8

; --- Files -------------------------------------------------------------------------------------------------------
;
; OODOS's file calls, for the 8-bit code. C clear: done; C set: not, A OODOS's error (E_). A path is PATHA, 0-ended; an
; open file is FDBP's, by its handle (F_HND). A, X and Y are used.
;
;   FSOPEN  PATHA opened, A the modes (FSO_): A the handle         FSCLOS  handle A closed
;   FSREAD  IOCNT bytes from the file to IOADR (24 bits): IODONE how many. FSWRIT: from there to the file
;   FSSEEK  its position IOPOS, from its start                     FSPOS   IOPOS its position
;   FSTRUN  its length IOPOS
;   FSINFO  its description to FIB, as far as its length           FSSTAT  PATHA's, to its name
;   FSDEL   PATHA deleted
;   FSROOM  C clear if the volume A (VFREE's VIDX) has 32 free blocks or more; else, or A 0, C set. FIB used
;   WSBUF   IOADR the workspace's address A (low) and X

FSOPEN:         SEP     #$30           ; (8 bits already: said)
                STA     f:OPB + OPB_MODE
                LDA     #0
                STA     f:OPB + OPB_MODE + 1
                REP     #$30
                LDA     #OPB_SIZE
                STA     f:OPB + OPB_LEN
                LDA     #.loword(PATHA)
                STA     f:OPB + OPB_PATH
                LDA     #^PATHA
                STA     f:OPB + OPB_PATH + 2
                LDA     #.loword(OPB)
                LDX     #FS_OPEN
                BRA     FSBLK

FSCLOS:         REP     #$30
                AND     #$00FF
                LDX     #FS_CLOSE
                BRA     FSGO

FSDEL:          REP     #$30
                LDX     #FS_DELETE
FSPATH:         LDA     #.loword(PATHA)
                BRA     FSBLK

FSREAD:         REP     #$30
                LDX     #FS_READ
                BRA     FSRW

FSWRIT:         REP     #$30
                LDX     #FS_WRITE
FSRW:           JSR     FSHND
                STA     f:RWB + RWB_HANDLE
                LDA     #RWB_SIZE
                STA     f:RWB + RWB_LEN
                LDA     f:RWB + RWB_BUF + 2
                AND     #$00FF
                STA     f:RWB + RWB_BUF + 2
                LDA     #0
                STA     f:RWB + RWB_DONE
                LDA     #.loword(RWB)
; FSBLK: OODOS's function X, its block (or path) in the far RAM at A, every register 16 bits. FSGO: its argument A.
FSBLK:          LDY     #^RWB
FSGO:           JSL     OS_CALL
                SEP     #$30
                RTS

; FSHND: A FDBP's handle, 16 bits; X kept.
FSHND:          REP     #$30
                LDY     #F_HND
                LDA     (FDBP),Y
                AND     #$00FF
                RTS

FSPOS:          REP     #$30
                LDA     #0
                STA     f:IOPOS
                STA     f:IOPOS + 2
                LDA     #FSS_CUR
                BRA     FSSK

FSSEEK:         REP     #$30
                LDA     #FSS_SET
FSSK:           STA     f:SKB + SKB_WHENCE
                JSR     FSHND
                REP     #$30           ; (FSHND's: said)
                STA     f:SKB + SKB_HANDLE
                LDA     #SKB_SIZE
                STA     f:SKB + SKB_LEN
                LDA     #.loword(SKB)
                LDY     #^SKB
                LDX     #FS_SEEK
                JSL     OS_CALL
                BCS     @x
                STA     f:IOPOS
                TXA
                STA     f:IOPOS + 2
@x:             SEP     #$30
                RTS

FSTRUN:         JSR     FSHND
                REP     #$30           ; (FSHND's: said)
                STA     f:TRNB + TRB_HANDLE
                LDA     #TRB_SIZE
                STA     f:TRNB + TRB_LEN
                LDA     f:IOPOS
                STA     f:TRNB + TRB_LENGTH
                LDA     f:IOPOS + 2
                STA     f:TRNB + TRB_LENGTH + 2
                LDA     #.loword(TRNB)
                LDX     #FS_TRUNCATE
                JMP     FSBLK

FSINFO:         JSR     FSHND
                REP     #$30           ; (FSHND's: said)
                STA     f:FIB + FIB_HANDLE
                LDA     #0
                STA     f:FIB + FIB_PATH
                STA     f:FIB + FIB_PATH + 2
                LDA     #FIB_LENGTH + 4
                BRA     FSINF

FSSTAT:         REP     #$30
                LDA     #.loword(PATHA)
                STA     f:FIB + FIB_PATH
                LDA     #^PATHA
                STA     f:FIB + FIB_PATH + 2
                LDA     #0
                STA     f:FIB + FIB_HANDLE
                LDA     #FIB_SIZE
FSINF:          STA     f:FIB + FIB_LEN
                LDA     #0
                STA     f:FIB + FIB_WHICH
                STA     f:FIB + FIB_WHICH + 2
                LDA     #.loword(FIB)
                LDX     #FS_INFO
                JMP     FSBLK

FSROOM:         SEP     #$30           ; (8 bits already: said)
                CMP     #0
                BEQ     @no
                DEC     A
                JSR     VOLINF
                BCS     @x
                LDA     f:FIB + VIB_FREE
                AND     #256 - 32
                ORA     f:FIB + VIB_FREE + 1
                ORA     f:FIB + VIB_FREE + 2
                ORA     f:FIB + VIB_FREE + 3
                BEQ     @no
                CLC
@x:             RTS
@no:            SEC
                RTS

; VOLINF: FIB the mounted volume A's description, from 0 (VIB_); C set if there are not that many.
VOLINF:         REP     #$30
                AND     #$00FF
                STA     f:FIB + VIB_INDEX
                LDA     #VIB_SIZE
                STA     f:FIB + VIB_LEN
                LDA     #.loword(FIB)
                LDX     #FS_VOLINFO
                JMP     FSBLK

WSBUF:          SEP     #$30           ; (8 bits already: said)
                STA     f:IOADR
                TXA
                STA     f:IOADR + 1
                PHB
                PLA
                STA     f:IOADR + 2
                RTS

.assert ^RWB = ^OPB && ^RWB = ^FIB && ^RWB = ^PATHA, lderror, "the far RAM is one bank"

; --- Paths and folders ---------------------------------------------------------------------------------------------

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
@cwd:           LDA     #CWB_SIZE
                STA     f:CWB + CWB_LEN
                LDA     #256
                STA     f:CWB + CWB_CAP
                LDA     #.loword(PATHB)
                STA     f:CWB + CWB_BUF
                LDA     #^PATHB
                STA     f:CWB + CWB_BUF + 2
                LDA     #.loword(CWB)
                LDY     #^CWB
                LDX     #PROC_CWD
                JSL     OS_CALL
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

; --- The statements' own: FILES, KILL, NAME, CHDIR, MKDIR, RMDIR -------------------------------------------------

; ERDVNM (the IBM manual's ERDEV$): DSKERR's, a disk error's volume: its name and its ":" to ERDVOL, ERDVLN long:
; PATHA's, the name before its ":" (one before any "/"), else the current volume's (PROC_CWD, to PATHA: GW-BASIC's error
; follows, nothing reads it again); none, 0 long. (A file's read or write names no path: PATHA is the last name GW-BASIC
; made a path.)
ERDVNM:         JSR     ERDVS
                BCC     @x
                REP     #$30
                LDA     #CWB_SIZE
                STA     f:CWB + CWB_LEN
                LDA     #256
                STA     f:CWB + CWB_CAP
                LDA     #.loword(PATHA)
                STA     f:CWB + CWB_BUF
                LDA     #^PATHA
                STA     f:CWB + CWB_BUF + 2
                LDA     #.loword(CWB)
                LDY     #^CWB
                LDX     #PROC_CWD
                JSL     OS_CALL
                SEP     #$30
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

; RAISE: the OODOS error in A as GW-BASIC's (GIODSK.ASM DSKERR). Never returns.
RAISE:          JMP     DSKERR

; KILONE: KILL of one file, PATHA (KILL has found it and checked it isn't open).
KILONE:         JSR     FSDEL
                BCS     RAISE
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
RENAM:          REP     #$30
                LDA     #RNB_SIZE
                STA     f:RNB + RNB_LEN
                LDA     #0
                STA     f:RNB + 2
                LDA     #.loword(PATHB)
                STA     f:RNB + RNB_FROM
                LDA     #^PATHB
                STA     f:RNB + RNB_FROM + 2
                LDA     #.loword(PATHA)
                STA     f:RNB + RNB_TO
                LDA     #^PATHA
                STA     f:RNB + RNB_TO + 2
                LDA     #.loword(RNB)
                LDY     #^RNB
                LDX     #FS_RENAME
                JSL     OS_CALL
                SEP     #$30
                BCC     @x
                CMP     #E_EXISTS
                BNE     :+
                JMP     DERFAE
:               CMP     #E_BADARG
                BNE     RAISE
                JMP     DERRAD
@x:             RTS

; DIR816: CHDIR (X 0), MKDIR (1), RMDIR (2) of the name at PTR2, RCL bytes, as the manual's (GWSTS.ASM DIRHK):
; FS_CHDIR, FS_MKDIR, FS_DELETE of a folder. CHDIR "" changes nothing (OODOS 1.x's). A folder that isn't there, or a
; file where one is needed, is Path not found (76); MKDIR of a name that is there, RMDIR of a folder with
; entries or open, or a volume that has no folders (a CP/M volume's), is Path/File access error (75); the rest
; as PBDOS's.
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
:               REP     #$30
                LDX     #FS_DELETE
                BRA     @c
@md:            REP     #$30
                LDX     #FS_MKDIR
                BRA     @c
@cd:            REP     #$30
                LDX     #FS_CHDIR
@c:             LDA     #.loword(PATHA)
                LDY     #^PATHA
                JSL     OS_CALL
                BCC     @x
@e:             SEP     #$30
                CMP     #E_NOTFOUND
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
                JMP     RAISE
@pnf:           LDA     #ERRPNF
                JMP     ERROR
@pae:           LDA     #ERRPAE
                JMP     ERROR
@x:             SEP     #$30
                RTS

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
                JMP     RAISE
:               LDA     #ERRPNF
                JMP     ERROR

RDDIR:          REP     #$30
                LDA     DIRH
                AND     #$00FF
                STA     f:FIB + FIB_HANDLE
                LDA     #0
                STA     f:FIB + FIB_PATH
                STA     f:FIB + FIB_PATH + 2
                STA     f:FIB + FIB_WHICH
                STA     f:FIB + FIB_WHICH + 2
                LDA     #FIB_SIZE
                STA     f:FIB + FIB_LEN
                LDA     #.loword(FIB)
                LDY     #^FIB
                LDX     #FS_READDIR
                JSL     OS_CALL
                BCS     @end
                LDA     f:FIB + FIB_FLAGS
                AND     #FSF_HIDDEN | FSF_SYSTEM
                BNE     RDDIR
                SEP     #$30
                CLC
                RTS
@end:           PHA
                JSR     CLDIR
                REP     #$30
                PLA
                SEP     #$30
                CMP     #E_NOTFOUND    ; (the end; another error raised)
                BEQ     :+
                JMP     RAISE
:               SEC
                RTS

; CLDIR: DIRH closed. 8 bits back.
CLDIR:          REP     #$30
                LDA     DIRH
                AND     #$00FF
                LDX     #FS_CLOSE
                JSL     OS_CALL
                SEP     #$30
                RTS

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
                JMP     RAISE
@x:             LDA     FMCNT
                BNE     :+
                JMP     DERFNF
:               RTS

; FLS816: FILES (GIODSK.ASM's): A 0 every entry of the current folder, else the name at PTR2, RCL bytes: a
; folder (all its entries), or a pattern in one ("*" and "?", MATCH). The folder's name on a line first (the
; current one's as PROC_CWD gives it), then the entries that match in the shell's Tab list's columns ((a)): as
; wide as the longest name and two, as many as fit the width (LINLEN), each folder's name with a "/" after it;
; none, File not found. Then the volume's free space for far4.s: FREEB its blocks (24 bits) and FREESH their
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
                JSR     CWD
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
@cwd:           JSR     CWD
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

; CWD: the current volume and folder (PROC_CWD) to PATHB, 0-ended; C set if none. 8 bits back.
CWD:            REP     #$30
                LDA     #CWB_SIZE
                STA     f:CWB + CWB_LEN
                LDA     #256
                STA     f:CWB + CWB_CAP
                LDA     #.loword(PATHB)
                STA     f:CWB + CWB_BUF
                LDA     #^PATHB
                STA     f:CWB + CWB_BUF + 2
                LDA     #.loword(CWB)
                LDY     #^CWB
                LDX     #PROC_CWD
                JSL     OS_CALL
                SEP     #$30
                RTS

.rodata

MDAYS:          .byte   31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31

.data

DMA:            .res    2              ; F_DMAOFF's: function 10's buffer when A = X = 0
LNP:            .res    2              ; function 10: the buffer
LNN:            .res    1              ;   its characters so far
OSF:            .res    2              ; OSX's function (and OSCALL's),
OSA:            .res    2              ;   its A,
OSY:            .res    2              ;   its Y,
OSR:            .res    4              ;   and its result: A, then X
TMB:            .res    TMB_SIZE       ; T_GET's and T_SET's date
DAYS:           .res    2              ;   the day count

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
FMCNT:           .res    1              ; KILW's and FLS816's matches
FWID:           .res    1              ; FLS816's column,
FCOLS:          .res    1              ;   the columns,
FCOL:           .res    1              ;   this one,
FPAD:           .res    1              ;   the padding after the last name
VIDX:           .res    1              ; VFREE's volume, from 1
MN16:           .res    4              ;   the block's size
FREEB:          .res    4              ; the free blocks (24 bits, then 0)
FREESH:         .res    1              ;   their size's power of 2

.segment "FARRAM"

                .res    2              ; (PATHCP reads PATHA-2 and -1: in the segment)
PATHA:          .res    256            ; the name NAMSCN found, as a path, 0-ended
PATHB:          .res    256            ; a second (NAME's new name; PROC_CWD's)
FIB:            .res    FIB_SIZE       ; FS_INFO's and FS_READDIR's
OPB:            .res    OPB_SIZE
RWB:            .res    RWB_SIZE       ; FSREAD's and FSWRIT's:
IOADR           = RWB + RWB_BUF        ;   where the bytes are, 3 bytes
IOCNT           = RWB + RWB_COUNT      ;   how many, 2
IODONE          = RWB + RWB_DONE       ;   how many were moved, 2
SKB:            .res    SKB_SIZE
IOPOS           = SKB + SKB_OFFSET     ; FSSEEK's, FSPOS's and FSTRUN's: a position, 4 bytes
TRNB:            .res    TRB_SIZE
CWB:            .res    CWB_SIZE
ERDVLN:         .res    1              ;   ERDEV$'s length,
ERDVOL:         .res    FS_VOLNAME_MAX + 1 ;   and its name and ":"
RNB:            .res    RNB_SIZE
PATHC:          .res    256            ; KILL's and FILES's pattern
