; START.ASM: OOBASIC's start on the OO-2. This project's own code; none of it is Microsoft's.
;
; START is OOBASIC.816's entry. OODOS starts it in native mode, A, X and Y 16 bits, X and Y the command line (its
; address and bank, 0-ended), D the direct page, S the stack's top. In order:
;
;   1. The direct page zeroed (OODOS doesn't), the command line's address kept on the stack;
;   2. a bank of memory from OODOS, the workspace: the data bank from then on. None: it says so and ends, its exit
;      code E_NOMEM;
;   3. RAMINI (below): the interpreter's RAM, at the workspace's foot;
;   4. The command line to CMDTL, its count then at most CMDMAX characters, for GWINIT;
;   5. YLDINI: whether INKEY$ may yield (OODOS.ASM); APINI: the OO-AP, the math card, if there is one to hold
;      (OEMAP.ASM); S at its page's top; then GWINIT and INITSA, which never return.

.include "OOBASIC.INC"
.include "os.inc"

.export START, RAMINI, CMDTL
.import APINI, FDB0, GWINIT, INITSA, YLDINI
.import __DATA_RUN__, __DATA_SIZE__

CMDMAX          = 126                  ; the command line's characters kept
CMDTL           = FDB0 + NMFILE * FDBLEN + DATOFS ; (file 3's buffer, 128 bytes, free till it is opened)

.ifndef TEST                           ; BASIC's free memory (FRE(0) with no program) has a floor
.assert TPATOP - 5 - (__DATA_RUN__ + __DATA_SIZE__) >= 60000, lderror, "under 60,000 bytes free for BASIC"
.endif

.code

START:          REP     #$30           ; (16 bits already: said, for tools/native.py's reading)
                .a16
                .i16
                PHY                    ; the command line's bank
                PHX                    ;   and address
                LDX     #0             ; 1. The direct page zeroed
@dp:            STZ     $00,X
                INX
                INX
                CPX     #$0100
                BCC     @dp
                LDA     #MAB_SIZE      ; 2. The workspace's bank
                STA     T0 + MAB_LEN
                LDA     #MAF_BANK
                STA     T0 + MAB_FLAGS
                LDA     #MEM_BANK
                STA     T0 + MAB_PAGES
                TDC
                CLC
                ADC     #T0
                LDY     #0
                LDX     #MEM_ALLOC
                JSL     OS_CALL
                BCC     @ws
                SEP     #$20
                .a8
                PHK
                PLA
                REP     #$20
                .a16
                AND     #$00FF
                TAY
                LDA     #.loword(NOMEM)
                LDX     #CON_WRITE
                JSL     OS_CALL
                LDA     #E_NOMEM
                LDX     #OS_EXIT
                JSL     OS_CALL        ; (never returns)
@ws:            TXA                    ; the bank, the data bank's
                STZ     T0
                STZ     T0+2
                STZ     T0+4
                STZ     T0+6
                SEP     #$30
                .a8
                .i8
                PHA
                PLB
                JSR     RAMINI         ; 3.
                REP     #$30           ; 4. The command line to CMDTL
                .a16
                .i16
                PLA
                STA     T0
                PLA
                STA     T0+2
                SEP     #$20
                .a8
                LDY     #0
@cl:            LDA     [T0],Y
                BEQ     @ce
                STA     CMDTL+1,Y
                INY
                CPY     #CMDMAX
                BCC     @cl
@ce:            TYA
                STA     CMDTL
                STZ     T0
                STZ     T0+1
                STZ     T0+2
                SEP     #$30
                .i8
                JSR     YLDINI         ; whether INKEY$ may yield
                JSR     APINI          ; the OO-AP
                LDX     #$FF           ; 5. BASIC's start
                TXSS
                JSR     GWINIT
                JMP     INITSA

; RAMINI: called with DBR the workspace's bank and D the direct page. Sets STKHI from S (TXSS keeps S in that page)
; and the long pointers' bank bytes (bank A, where every table read through them is); copies the RAM's initial values
; into the workspace from code bank B (RAMIMG, below), and keeps the RAM's end in WSEND.
RAMINI:         REP     #$20           ; S's high byte
                .a16
                TSC
                SEP     #$20
                .a8
                XBA
                STA     STKHI
                PHK                    ; bank A
                PLA
                STA     PTRB
                STA     KRPB
                STA     PCPB
                STA     RBPB
                REP     #$10
                .i16
                LDX     #0             ; DATA, from the code bank's copy
@c:             CPX     #__DATA_SIZE__
                BCS     @d
                LDA     f:RAMIMG,X
                STA     __DATA_RUN__,X
                INX
                BRA     @c
@d:             LDX     #__DATA_RUN__ + __DATA_SIZE__
                STX     WSEND
                SEP     #$10
                .i8
                RTS

.rodata
NOMEM:          .byte   "OOBASIC: not enough memory for its workspace (a bank of 64 KB)", 13, 10, 0

.segment "RAMIMG"                      ; the RAM's initial values: DATA's load copy, which OOBASIC.CFG puts here, or in
RAMIMG:                                ;   OOBASIC.816 its bytes (O816.CFG). Nothing else goes in this segment

.data
WSEND:          .res    2              ; the first byte past the interpreter's RAM: TXTTAB less 1
