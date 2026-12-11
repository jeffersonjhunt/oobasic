; OODOS.ASM: the calls to OODOS, each a routine the interpreter's 8-bit code can call: the console, the clock and the
; files. This project's own code; none of it is Microsoft's.

.include "OOBASIC.INC"
.include "os.inc"
.smart

.export FIB, FSCHD, FSCLOS, FSCWD, FSCWDA, FSDEL, FSINFO, FSMKD, FSNEXT, FSOPEN, FSPOS, FSREAD, FSRENM, FSROOM
.export FSSEEK, FSSTAT, FSTRUN, FSWRIT, IOADR, IOCNT, IODONE, IOPOS, MSGET, OSA, OSF, OSR, OSX, OSY, PATHA, PATHB
.export CLKGET, TOCONS, CLKSET, VOLINF, WSBUF, YIELD, YLDINI
.export IDEADR, IDEFIL, IDENL, IDEON, IDERDY, IDEWHY
.import OSVB, SCRMOD, TXLEN, YLD
.import B_EVP816, CLSALL, ERRMSG, ERRTXT, EVWAIT, KYBGET, KYBQIN, KYBQOUT, OLDLIN, OLDTXT, SYSTME, TXSYNC

BP              = $FE                  ; CONRDL's and the clock's pointer: the page's last 2 bytes, no one else's
DAY2000         = 8036                 ; 2000-01-01, OODOS 1.x's day count (1978-01-01 day 1)

.macro  OSC     fn                     ; OS_CALL, A's low byte its argument; A its result's low byte
        LDX     #<fn
        LDY     #>fn
        JSR     OSCALL
.endmacro

.code

; The console, for the 8-bit code; the flags are kept, A, X and Y used:
;
;   CONOUT  A shown                              CONST   A not 0 if a key is waiting
;   CONKEY  A the key waiting, or 0 if none      CONRDL  a line typed, into the buffer at A (low) and X
;   LPTOUT  A to the printer: there is none, so nothing
;   OSEXIT  the program's end, its exit code XCODE (0 but under the IDE's hook, below): never returns
;
; CONRDL's buffer: its size, then the count (filled in), then the characters, of which those there already, to a 0, are
; taken as if typed, when the first key is. They are echoed; Backspace, DEL, ^U and ^X rub out; CR ends it, and ^C, which
; is kept.

CONOUT:         PHP
                CLD
                OSC     CON_OUT
                PLP
                RTS

CONST:          PHP
                CLD
                OSC     CON_STATUS
                PLP
                RTS

CONKEY:         PHP
                CLD
                OSC     CON_STATUS
                CMP     #0
                BEQ     :+
                OSC     CON_IN
:               PLP
LPTOUT:         RTS

OSEXIT:         LDA     f:XCODE
                OSC     OS_EXIT

CONRDL:         PHP
                CLD
                STA     LNP
                STX     LNP+1
                STZ     LNN
                OSC     CON_IN
                PHA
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
@end:           OSC     CON_OUT        ; the CR
@end0:
                LDA     LNP
                STA     BP
                LDA     LNP+1
                STA     BP+1
                LDY     #1
                LDA     LNN
                STA     (BP),Y
                PLP
                RTS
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

; OSX: OS_CALL for the 8-bit code (START.ASM's start-up, and here): the function OSF, A OSA, Y OSY (a pointer's
; bank, or 0); back with A, X and Y 8 bits, OSR and OSR+2 the call's A and X, A OSR's low byte, C the call's
; (set: OSR the error). OSCWS sets OSY to the workspace's bank (DBR's) first: a block or a buffer in it.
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

; --- The IDE's hook (docs/basic-ide.md, section 2) -------------------------------------------------------------------
;
; OOBASIC run with -I:address (GWINIT.ASM) is run by the IDE, which gives the address of a block of its own, IDEBLK
; bytes, for the result. It zeroes the block before each run, so a block without "OB" is a run that never ended
; here: Pause ended OOBASIC, or it was one without the hook.
;
;   0  2  "OB"                                 5  2  the line: ERL, or where ^C or STOP stopped; $FFFF none
;   2  1  the block's version, IDEVER          7  2  the statement in that line, 1 for the first; 0 none
;   3  1  how it ended (IW_, OOBASIC.INC)      9 41  the message as OOBASIC says it, 0-ended ("Type mismatch",
;   4  1  the error's number (ERR), or 0               "Break"); none at an end
;                                             50 14  zeros
;
; The statement: in the line as stored, the ":"s outside strings before it, plus 1 (CRUNCH stores ELSE with a ":"
; before it, so ELSE starts a statement too).
;
;   IDERDY  READY's (GWMAIN.ASM), where it would say "Ok": with the hook, the block filled, "Press any key to return
;           to the IDE", a key waited for, then the end as SYSTEM's, files closed (never back). Without it, back.
;   IDEFIL  the block filled from IDEWHY, which is also the exit code (XCODE); SYSTEM's (GIODSK.ASM). Without the
;           hook nothing. A, X and Y used, and the pseudo-registers: only on the way out.
;   IDENL   the program named on the command line not loaded (GWMAIN.ASM ERRFIN): IDEFIL, IW_NOLOAD.
IDEBLK          = 64
IDEVER          = 1
IDEMSZ          = 41

IDERDY:         LDA     f:IDEON
                BNE     :+
                RTS
:               JSR     IDEFIL
                JSR     IDEDRN         ; the keys typed before dropped, before the prompt can show
                LDA     #<IDEPRS
                STA     PTR
                LDA     #>IDEPRS
                STA     PTR+1
                JSR     STROUTC
                JSR     IDEKEY
                JSR     CLSALL
                JMP     SYSTME

IDENL:          LDA     #IW_NOLOAD
                STA     f:IDEWHY
IDEFIL:         LDA     f:IDEON
                BNE     :+
                RTS
:               LDA     f:IDEADR       ; [T0]: the block
                STA     T0
                LDA     f:IDEADR+1
                STA     T1
                LDA     f:IDEADR+2
                STA     T2
                LDY     #IDEBLK - 1
                LDA     #0
@z:             STA     [T0],Y
                DEY
                BPL     @z
                LDY     #0
                LDA     #'O'
                STA     [T0],Y
                INY
                LDA     #'B'
                STA     [T0],Y
                INY
                LDA     #IDEVER
                STA     [T0],Y
                INY
                LDA     f:IDEWHY
                STA     f:XCODE
                STA     [T0],Y
                LDX     #$FF           ; RB the line, none; RC the statement, none
                STX     RBL
                STX     RBH
                STZ     RCL
                STZ     RCH
                CMP     #IW_ERROR
                BEQ     @err
                CMP     #IW_NOLOAD
                BEQ     @msg
                CMP     #IW_END
                BNE     @brk
                LDA     #<IDENIL       ; an end: no message
                STA     PTR
                LDA     #>IDENIL
                STA     PTR+1
                BRA     @put

@brk:           LDX     OLDTXT         ; ^C or STOP: CONT's line and text (BIMISC.ASM ENDCON)
                STX     T3
                LDX     OLDTXT+1
                STX     T4
                CMP     #IW_STOP       ; (STOP's is past it, at the ":" or zero after: the byte before)
                BNE     @ln
                DECW    T3
@ln:            LDA     OLDLIN
                STA     RBL
                LDA     OLDLIN+1
                STA     RBH
                JSR     IDESTN
                LDA     #<IDEBRK
                STA     PTR
                LDA     #>IDEBRK
                STA     PTR+1
                BRA     @put

@err:           LDA     ERRTXT         ; the statement (RESUME's), and ERL
                STA     T3
                LDA     ERRTXT+1
                STA     T4
                LDA     ERRLIN
                STA     RBL
                LDA     ERRLIN+1
                STA     RBH
                JSR     IDESTN
@msg:           LDY     #4             ; ERR, and its message
                LDA     ERRFLG
                STA     [T0],Y
                JSR     ERRMSG
@put:           LDY     #5
                LDA     RBL
                STA     [T0],Y
                INY
                LDA     RBH
                STA     [T0],Y
                INY
                LDA     RCL
                STA     [T0],Y
                INY
                LDA     RCH
                STA     [T0],Y
                CLC                    ; the message, from PTR (bank A's)
                LDA     T0
                ADC     #9
                STA     T0
                LDA     T1
                ADC     #0
                STA     T1
                LDA     T2
                ADC     #0
                STA     T2
                LDY     #0
@m:             LDA     CPTR(PTR),Y
                BEQ     @x
                STA     [T0],Y
                INY
                CPY     #IDEMSZ - 1
                BCC     @m
@x:             RTS

; IDESTN: RC the statement number (IDERDY's) of the text at T3 in line RB; 0 if the line isn't in the program. A
; statement's text, as NEWSTT keeps it (SAVTXT), starts at the ":" before it, or for a line's first, before the line's
; text (the zero ending the line before it, or the line's own number, GOTO's): so the ":"s in the line up to T3 and at
; it. T5 the line, T7 bit 7 in a string. A, X and Y used; back with them 8 bits.
IDESTN:         STZ     RCL
                STZ     RCH
                REP     #$30
                .a16
                .i16
                LDA     TXTTAB
@l:             STA     T5             ; a line: its link, then its number
                LDA     (T5)
                BEQ     @x             ; the program's end: not there
                LDY     #2
                LDA     (T5),Y
                CMP     RBL
                BEQ     @f
                LDA     (T5)
                BRA     @l
@f:             INC     RCL            ; its first statement
                LDA     T5
                CLC
                ADC     #4
                CMP     T3
                BEQ     :+
                BCS     @x             ; T3 before its text
:               LDY     #4
                SEP     #$20
                .a8
                STZ     T7
@c:             REP     #$20           ; the next byte past T3: done
                .a16
                TYA
                CLC
                ADC     T5
                CMP     T3
                BEQ     :+
                BCS     @x
:               SEP     #$20
                .a8
                LDA     (T5),Y
                BEQ     @x             ; the line's end
                INY
                CMP     #'"'
                BNE     @q
                LDA     T7
                EOR     #$80
                STA     T7
                BRA     @c
@q:             BIT     T7
                BMI     @c             ; in a string
                CMP     #':'
                BNE     @t
                INC     RCL            ; (a line has fewer than 256)
                BRA     @c
@t:             CMP     #REM_TK        ; (' is ":REM'": the rest a remark)
                BEQ     @x
                CMP     #$FD           ; $FD, $FE and $FF take the next byte
                BCS     @1
                CMP     #' '
                BCS     @c
                CMP     #OCTCON        ; the embedded constants' bytes (OOBASIC.INC)
                BCC     @c
                CMP     #IN2CON
                BCC     @2             ; &O, &H, a line's pointer or number
                BEQ     @1
                CMP     #INTCON
                BCC     @c             ; 0 to 9
                BEQ     @2
                CMP     #SNGCON
                BEQ     @4
                CMP     #DBLCON
                BNE     @c
                INY
                INY
                INY
                INY
@4:             INY
                INY
@2:             INY
@1:             INY
                BRA     @c
@x:             SEP     #$30
                .a8
                .i8
                RTS

; IDEDRN: the keys typed before the prompt dropped, IDERDY's, before it says "Press any key": on its own screen the
; events waiting read (EVP816: the keys to the queue) and the queue emptied; in the console's mode the keys waiting
; read. Done before the prompt, not after it, so a key pressed once the prompt shows always counts: emptied after it,
; a key pressed as it appeared could be dropped, and the run never came back to the IDE. A, X and Y used.
IDEDRN:         BIT     SCRMOD
                BPL     @con
                JSL     B_EVP816
                STZ     KYBQIN
                STZ     KYBQOUT
                RTS
@con:           JSR     CONKEY
                CMP     #0
                BNE     @con
                RTS

; IDEKEY: a key waited for, any (^C one too), IDEDRN's having dropped those typed before. On its own screen what was
; said put on the screen, then EVP816's sleeping wait, a key's press; in the console's mode CON_IN's. A, X and Y used.
IDEKEY:         BIT     SCRMOD
                BPL     @con
                JSR     TXSYNC         ; what was said, on the screen
@s:             LDA     #1
                STA     f:EVWAIT
                JSL     B_EVP816
                ASL     A
                BCS     @x             ; ^C
                JSR     KYBGET
                BCS     @s
@x:             RTS
@con:           OSC     CON_IN
                RTS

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

; CLKGET: the date and time into the 4 bytes at A/X: the day count (1978-01-01 day 1), the hour and the minute (BCD); A the
; second (BCD), X 0; no clock, X $FF.
CLKGET:         STA     BP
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

; CLKSET: the date and time set from the 4 bytes at A/X, as CLKGET's; the second 0. A day before 2000's, or past 2199's, is
; refused by OS_TIME_SET and nothing set (DATE$ takes 2000-2099 alone).
CLKSET:         STA     BP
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

; MSGET: OSR the milliseconds since the machine started, 32 bits.
MSGET:          LDA     #<TM_MS
                STA     OSF
                LDA     #>TM_MS
                STA     OSF+1
                JMP     OSX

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
;   FSDEL   PATHA deleted    FSRENM  PATHB renamed PATHA    FSMKD   the folder PATHA made    FSCHD  PATHA the current one
;   FSNEXT  the folder handle A's next entry's description to FIB
;   FSCWD   the current volume and folder to PATHB, 0-ended        FSCWDA  to PATHA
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

FSMKD:          REP     #$30
                LDX     #FS_MKDIR
                BRA     FSPATH

FSCHD:          REP     #$30
                LDX     #FS_CHDIR
                BRA     FSPATH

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

FSNEXT:         REP     #$30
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
                LDX     #FS_READDIR
                JMP     FSBLK

FSRENM:         REP     #$30
                LDA     #RNB_SIZE
                STA     f:RNB + RNB_LEN
                LDA     #0
                STA     f:RNB + 2
                LDA     #.loword(PATHB)
                STA     f:RNB + RNB_FROM
                LDA     #.loword(PATHA)
                STA     f:RNB + RNB_TO
                LDA     #^PATHA
                STA     f:RNB + RNB_FROM + 2
                STA     f:RNB + RNB_TO + 2
                LDA     #.loword(RNB)
                LDX     #FS_RENAME
                JMP     FSBLK

FSCWDA:         REP     #$30
                LDA     #.loword(PATHA)
                BRA     FSCW

FSCWD:          REP     #$30
                LDA     #.loword(PATHB)
FSCW:           STA     f:CWB + CWB_BUF
                LDA     #^PATHB
                STA     f:CWB + CWB_BUF + 2
                LDA     #CWB_SIZE
                STA     f:CWB + CWB_LEN
                LDA     #256
                STA     f:CWB + CWB_CAP
                LDA     #.loword(CWB)
                LDX     #PROC_CWD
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

.assert ^RWB = ^OPB && ^RWB = ^FIB && ^RWB = ^PATHA && ^RWB = ^PATHB && ^RWB = ^CWB, lderror, "the far RAM is one bank"

.rodata

MDAYS:          .byte   31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31
IDEPRS:         .byte   "Press any key to return to the IDE"
IDENIL:         .byte   0              ; (IDEPRS's end too)
IDEBRK:         .byte   "Break", 0

.data

LNP:            .res    2              ; CONRDL's: the buffer
LNN:            .res    1              ;   its characters so far
OSF:            .res    2              ; OSX's function (and OSCALL's),
OSA:            .res    2              ;   its A,
OSY:            .res    2              ;   its Y,
OSR:            .res    4              ;   and its result: A, then X
TMB:            .res    TMB_SIZE       ; CLKGET's and CLKSET's date
DAYS:           .res    2              ;   the day count

.segment "FARRAM"

IDEADR:         .res    3              ; -I:'s address, the IDE's block
IDEON:          .res    1              ;   nonzero with -I:
IDEWHY:         .res    1              ; how the run is ending (IW_, OOBASIC.INC)
XCODE:          .res    1              ; OSEXIT's exit code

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
TRNB:           .res    TRB_SIZE
CWB:            .res    CWB_SIZE
RNB:            .res    RNB_SIZE
