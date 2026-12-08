; OEMSND.ASM @@HEADER@@ pieces: 816/devram.s(own), 816/snd.s(own), p7/sound.s

.include "OOBASIC.INC"
.include "os.inc"

.export BEATS, BEEPP, BELLP, BLKNEW, DOSND, DRVON, FLUSH, GPSTAT, GWCNT, ISB, MMODE, MSCALE, MSN, MSNOW
.export NOTE1L, NOTEHZ, NOTELN, NOTEU, OCTAVE, OSVB, PLYST, SIOB, SIOCB, SIOMSH, SIOMSL, SIOOPN, SIOPM, SIOPND
.export SIORB, SIORCN, SIORDT, SIOSB, SIOWDN, SIOWT0, SIOWT1, SNDINI, SNDRST, SOUNDP, TH0, TIMNXT, YLD
.import A_BDOS, A_CHKINT, A_CHRGTR, A_FCERR, A_FMULS, A_FRCSNG, A_FRMEVL, A_GETIN2, A_OSX, A_SNERR, COMRST
.import OSA, OSF, OSR, OSY, PLYN, SYNCHB, TIMOFP, TIMON

PE_STATE        = 3                    ; OOLIB's (include/oolib.inc), as P7 tests them
PE_REFUSED      = 4
PE_FULL         = 5

.segment "CODEB"

;@@ 816/snd.s
; GW-BASIC's sound under OODOS 2.x (stage GW5: hw/future/gwbasic2.md, section 3, "Sound: SOUND, PLAY, BEEP, ON PLAY";
; the owner's answer 10). The project's own.
;
; P7's SOUND, PLAY, BEEP and ON PLAY (p7/sound.s, p7/play.s, p7/event.s) are 1.x's: they build their own note blocks
; for the sound card's music sequencer, one voice, the tone generator. On the OO-1 OOLIB's music (lib/mu.s, on
; function 82) took them to the card; here the same calls, with mu.s's registers and returns, are made on 2.x's
; sound group (group $11), so P7 is unchanged. The OO-2's card keeps revision 3's note block and its music
; commands; what 2.x adds is holding the card, and handles where revision 3 had slots.
;
;   SNHOLD    the card held: SND_OPEN, once. GW-BASIC holds it from its first SOUND, PLAY or BEEP until it ends
;             (SYSTEM: OODOS gives it back), the owner's answer 10, so music plays on after END, for CONT. C set,
;             and nothing held, if it is refused (no card: E_NODEV; another program holds it: E_BUSY)
;   MU_INIT   music begun (SNHOLD); PE_STATE if begun already, PE_REFUSED if the card can't be held
;   MU_QUIT   music stopped (MUSIC_STOP) and every block freed; begun no longer (the card still held)
;   MU_STOP   the same, music still begun (SOUND x,0, the break)
;   MU_BLOCK  A/X a block (+0-1 a note block's address in the workspace's bank, +2-3 its length): the blocks done
;             freed first (RECLAIM); the block loaded (SND_LOAD's SOP_MUSIC_LOAD: OODOS's handle) and queued behind
;             what plays (SOP_MUSIC_PLAY, flags 1); its handle kept, oldest first (HQ), until it is done. PE_FULL
;             with 32 objects (E_FULL) or the card's queue full (E_BUSY); PE_REFUSED for anything else
;   MU_COUNT  A the notes waiting on voice 0 (MUSIC_STATUS's +2-3, held at 255), X music's state (0 stopped, 1
;             playing, 2 paused); A = X = 0 if the card can't be asked
;   MU_THRESH A n: SOP_MUSIC_THRESH, a MUSIC_COUNT event as the notes waiting fall from n to n - 1 (0 off)
;   BEEP816   P7's BELLP (BEEP, and ^G on the screen): the card's tone generator, SOP_BEEP, 800 Hz for 250 ms at
;             the card's own volume, as 1.x's function 82 SN_BEEP; the card held first (BEEP is a first sound too).
;             If it can't be held, OODOS's own bell (a BEL to the console: the card's 880 Hz, whoever holds it)
;   SLEEP1    TM_SLEEP for 1 ms: P7's waits for room (WAITQ, FLUSH) between their looks at the card's count
;   GPSTAT    IN_STATUS into ISB (816/devram.s): the game port's buttons now (ISB_GAME) and its four paddles
;             (ISB_PADDLES), STICK's and STRIG's (P7's event.s; the plan's "STICK and STRIG"); 0s if refused
;
; Each MU_ returns as mu.s's: carry clear and A 0, or carry set and A an error (PE_). A, X and Y used.
;
; The handles. MUSIC_PLAY can free a block at its end (flags bit 1), but OODOS isn't told, so the handle would stay
; GW-BASIC's, and OODOS lends 32 at once. So a block's handle is kept until MUSIC_STATUS says the block is done:
; the card's blocks live are the one playing and those queued behind it (+0 not stopped, +1 the queue), the newest
; of those loaded; the older ones are freed (SND_FREE) before each load. ROOM's rule (32 notes, each block one note
; at least) keeps the blocks live at 32 or fewer.
;@@

; --- holding the card -----------------------------------------------------------------------------------------------

SNHOLD:         LDA     f:SNH
                BNE     @ok
                STZ     OSA            ; SND_OPEN, A 0
                STZ     OSA+1
                OSV     SND_OPEN
                BCS     @x
                LDA     #1
                STA     f:SNH
                LDA     #0
                STA     f:HQN
                STA     f:SNON
@ok:            CLC
@x:             RTS

; --- MU_INIT, MU_QUIT, MU_STOP --------------------------------------------------------------------------------------

MU_INIT:        LDA     f:SNON
                BEQ     :+
                LDA     #PE_STATE
                SEC
                RTS
:               JSR     SNHOLD
                BCC     :+
                LDA     #PE_REFUSED
                RTS
:               LDA     #1
                STA     f:SNON
OK:             LDA     #0
                CLC
                RTS

MU_QUIT:        JSR     BEGUN
                BCS     QX
                LDA     #0
                STA     f:SNON
                BRA     MSTOP

MU_STOP:        JSR     BEGUN
                BCS     QX
; MSTOP: MUSIC_STOP (every queued block dropped), then every block's handle freed.
MSTOP:          LDA     #<SOP_MUSIC_STOP
                LDX     #0
                JSR     SNCMD
@f:             LDA     f:HQN
                BEQ     OK
                JSR     POPFREE
                BRA     @f

QX:             RTS

; BEGUN: C clear if music is begun; else C set and A PE_STATE.
BEGUN:          LDA     f:SNON
                BEQ     :+
                CLC
                RTS
:               LDA     #PE_STATE
                SEC
                RTS

; --- MU_BLOCK -------------------------------------------------------------------------------------------------------

MU_BLOCK:       STA     MUP            ; (gwbasic.inc's MUP: the block's pointer)
                STX     MUP+1
                JSR     BEGUN
                BCS     QX
                JSR     RECLAIM
                LDA     #SNL_SIZE      ; SND_LOAD: SOP_MUSIC_LOAD, its 6 arguments (OODOS fills in the handle and
                STA     f:SNLB + SNL_LEN ;   the length), the block's bytes in the workspace's bank
                LDA     #0
                STA     f:SNLB + SNL_LEN + 1
                STA     f:SNLB + SNL_OP + 1
                STA     f:SNLB + SNL_ARGLEN + 1
                STA     f:SNLB + SNL_ARGS + 3
                STA     f:SNLB + SNL_DATA + 3
                STA     f:SNLB + SNL_LENGTH + 2
                STA     f:SNLB + SNL_LENGTH + 3
                LDX     #5
:               STA     f:SNARG,X
                DEX
                BPL     :-
                LDA     #<SOP_MUSIC_LOAD
                STA     f:SNLB + SNL_OP
                LDA     #6
                STA     f:SNLB + SNL_ARGLEN
                LDA     #<SNARG
                STA     f:SNLB + SNL_ARGS
                LDA     #>SNARG
                STA     f:SNLB + SNL_ARGS + 1
                LDA     #^SNARG
                STA     f:SNLB + SNL_ARGS + 2
                LDA     (MUP)          ; the block's address
                STA     f:SNLB + SNL_DATA
                LDY     #1
                LDA     (MUP),Y
                STA     f:SNLB + SNL_DATA + 1
                PHB                    ;   in the workspace's bank
                PLA
                STA     f:SNLB + SNL_DATA + 2
                INY                    ; its length
                LDA     (MUP),Y
                STA     f:SNLB + SNL_LENGTH
                INY
                LDA     (MUP),Y
                STA     f:SNLB + SNL_LENGTH + 1
                OSB     SND_LOAD, SNLB
                BCC     :+
                CMP     #<E_FULL       ; 32 objects: room comes as blocks end
                BEQ     FULL
                BRA     REFUSED
:               LDA     OSR            ; the handle
                STA     f:SNARG
                LDA     OSR+1
                STA     f:SNARG+1
                LDA     #1             ; queued behind what plays (and played at once if nothing does)
                STA     f:SNARG+2
                LDA     #<SOP_MUSIC_PLAY
                LDX     #3
                JSR     SNCMD
                BCC     MBKEPT
                PHA                    ; refused: the block freed
                LDA     f:SNARG
                STA     OSA
                LDA     f:SNARG+1
                STA     OSA+1
                OSV     SND_FREE
                PLA
                CMP     #<E_BUSY       ; the card's queue full
                BEQ     FULL
REFUSED:        LDA     #PE_REFUSED
                SEC
                RTS

FULL:           LDA     #PE_FULL
                SEC
                RTS

MBKEPT:          LDA     f:HQN          ; its handle, the newest
                ASL     A
                TAX
                LDA     f:SNARG
                STA     f:HQ,X
                LDA     f:SNARG+1
                STA     f:HQ+1,X
                LDA     f:HQN
                INC     A
                STA     f:HQN
                JMP     OK

; RECLAIM: the blocks the card is done with freed: MUSIC_STATUS's live blocks (the one playing, if not stopped, and
; those queued) are the newest loaded; the rest, from the oldest, freed. Nothing freed if the card can't be asked.
RECLAIM:        JSR     MSTAT
                BCS     @x
                LDA     f:SNST         ; the state: 0 stopped
                BEQ     :+
                LDA     #1
:               CLC
                ADC     f:SNST + 1     ;   and the blocks queued
                STA     f:SNLIVE
@f:             LDA     f:SNLIVE
                CMP     f:HQN
                BCS     @x             ; as many kept as are live, or fewer
                JSR     POPFREE
                BRA     @f
@x:             RTS

; POPFREE: the oldest handle taken off HQ and freed (SND_FREE: 0 if the card had freed it already).
POPFREE:        LDA     f:HQ
                STA     OSA
                LDA     f:HQ+1
                STA     OSA+1
                LDX     #0             ; the rest down one
:               LDA     f:HQ+2,X
                STA     f:HQ,X
                INX
                CPX     #2 * 31
                BCC     :-
                LDA     f:HQN
                DEC     A
                STA     f:HQN
                OSV     SND_FREE
                RTS

; --- MU_COUNT, MU_THRESH --------------------------------------------------------------------------------------------

MU_COUNT:       JSR     MSTAT
                BCC     :+
                LDA     #0
                TAX
                RTS
:               LDA     f:SNST + 3     ; voice 0's notes waiting, held at 255
                BEQ     :+
                LDA     #$FF
                BRA     @n
:               LDA     f:SNST + 2
@n:             PHA
                LDA     f:SNST         ; the state
                TAX
                PLA
                CLC
                RTS

MU_THRESH:      TAX
                JSR     BEGUN
                BCS     @x
                TXA
                STA     f:SNARG
                LDA     #<SOP_MUSIC_THRESH
                LDX     #1
                JSR     SNCMD
                BCC     :+
                JMP     REFUSED
:               JMP     OK
@x:             RTS

; MSTAT: MUSIC_STATUS into SNST (24 bytes). C the call's.
MSTAT:          LDA     #<SOP_MUSIC_STATUS
                LDX     #0
                LDY     #SNR_MSTATUS
                JMP     SNCMDR

; --- BEEP816, SLEEP1 ------------------------------------------------------------------------------------------------

BEEP816:        JSR     SNHOLD
                BCS     @bell
                LDA     #<800
                STA     f:SNARG
                LDA     #>800
                STA     f:SNARG+1
                LDA     #<250
                STA     f:SNARG+2
                LDA     #>250
                STA     f:SNARG+3
                LDA     #0             ; the card's own volume
                STA     f:SNARG+4
                LDA     #<SOP_BEEP
                LDX     #5
                JMP     SNCMD
@bell:          LDA     #7             ; OODOS's bell
                STA     OSA
                STZ     OSA+1
                OSV     CON_OUT
                RTS

SLEEP1:         LDA     #1
                STA     OSA
                STZ     OSA+1
                OSV     TM_SLEEP
                RTS

GPSTAT:         LDA     #0
                LDX     #ISB_SIZE - 1
:               STA     f:ISB,X
                DEX
                BPL     :-
                LDA     #ISB_SIZE
                STA     f:ISB + ISB_LEN
                OSB     IN_STATUS, ISB
                BCC     :+
                LDA     #0             ; (refused: nothing pressed, the paddles 0)
                STA     f:ISB + ISB_GAME
                STA     f:ISB + ISB_PADDLES
                STA     f:ISB + ISB_PADDLES + 1
                STA     f:ISB + ISB_PADDLES + 2
                STA     f:ISB + ISB_PADDLES + 3
:               RTS

; --- SNCMD ----------------------------------------------------------------------------------------------------------

; SNCMD: SND_CMD's command A, its X bytes of arguments at SNARG, no reply. SNCMDR: Y bytes of reply into SNST. C set
; and A the error's low byte if refused.
SNCMD:          LDY     #0
SNCMDR:         PHA
                LDA     #SNC_SIZE
                STA     f:SNCB + SNC_LEN
                PLA
                STA     f:SNCB + SNC_OP
                TXA
                STA     f:SNCB + SNC_ARGLEN
                TYA
                STA     f:SNCB + SNC_RESLEN
                LDA     #0
                STA     f:SNCB + SNC_LEN + 1
                STA     f:SNCB + SNC_OP + 1
                STA     f:SNCB + SNC_ARGLEN + 1
                STA     f:SNCB + SNC_RESLEN + 1
                STA     f:SNCB + SNC_ARGS + 3
                STA     f:SNCB + SNC_RES + 3
                LDA     #<SNARG
                STA     f:SNCB + SNC_ARGS
                LDA     #>SNARG
                STA     f:SNCB + SNC_ARGS + 1
                LDA     #^SNARG
                STA     f:SNCB + SNC_ARGS + 2
                LDA     #0             ; no reply: RES 0
                CPY     #0
                BEQ     :+
                LDA     #<SNST
:               STA     f:SNCB + SNC_RES
                LDA     #0
                CPY     #0
                BEQ     :+
                LDA     #>SNST
:               STA     f:SNCB + SNC_RES + 1
                LDA     #0
                CPY     #0
                BEQ     :+
                LDA     #^SNST
:               STA     f:SNCB + SNC_RES + 2
                OSB     SND_CMD, SNCB
                RTS

;@@ p7/sound.s
; Block P7 (hw/oodos.md, "The plan, phase 7": 7f, sound, input and events;
; the space plan's answer 8: the eighth block, allocated at 7f). It links
; OOLIB's music (../lib/mu.s and physof.s: the Makefile's LIB_p7), its zero
; page word MUP gwbasic.inc's alias of GXQ, exported here. This file holds
; GWSTS.ASM's SOUND, BEEP and the sound reset, and the OEM's DONOTE on sound
; card revision 3's music sequencer: one voice, the card's tone generator,
; as the PC's one speaker (branch C of the sound device's build):
;
;   SNDINI    CLEARC's (P3's INITRP far calls it: RUN, NEW, CLEAR) and
;             SYSTEM's: PLAY's state to its defaults, then music quit (MU_QUIT,
;             released) if it was started (the owner's answer 5: each program
;             starts with the card's music free)
;   SNDRST    the break's (the resident ITSCTC) and SOUND x,0's: music stopped
;             and its queue emptied (MU_STOP), if it was started (SOUND x,0
;             with nothing sounding starts nothing)
;   SOUNDP    SOUND x,y (the home block's stub, screen mode: the owner's
;             answer 4), TXTPTR at x
;   BEEPP     BEEP, and ^G's bell (P6's CBEEP): function 82's SN_BEEP, 800
;             Hz for 250 ms on the card's tone generator, no claim, in both
;             modes (the owner's answer 3: the OEM's); BELLP the bell alone,
;             for P6's CBEEP (^G in screen mode), which prints
;   DONOTE    the OEM's (GWSTS.ASM's EXTRN): a note (a frequency, or a rest)
;             NOTEL us long, gated NOTEG us, into the statement's block: music
;             started first (MU_INIT, at a run's first note), MF's or MB's room
;             before it (ROOM, WAITQ); SOUND's block sent at once, PLAY's at
;             the statement's end or as BASIC's 32 notes need room (FLUSH)
;   MSNOW     the millisecond counter, 32 bits: EVAREA's EV_MS read until two
;             reads agree (screen mode), else function 80's FT_COUNT
;
; CPU816 (GW5, hw/future/gwbasic2.md, "Sound"): mu.s's calls are 816/snd.s's, on
; OODOS 2.x's sound group, the card held from the first sound; BELLP its
; SOP_BEEP; the waits for room sleep a millisecond between looks (TM_SLEEP);
; MSNOW TM_MS's in both modes (816/bdos.s's FRAME): there is no event area.
;
; And the resident core's and the home block's hand-offs (7f's U1; their code
; is p7/event.s's):
;
;   EVP7      EVPOLL's: an event that isn't a key's, Y its slot's offset in
;             the queue (EVAREA + EV_QUEUE + Y): EK_SOUND SNDEV's (ON
;             PLAY(n)); EK_CTL STREV's (U6); the rest dropped
;   TRPPOL    retired (an RTS, p7/event.s)
;   JOYFP     PEN(n), STICK(n), STRIG(n) from FUNDSP (the resident JOYF)
;   XFUNP     the home block's ERDEVP: PLAY(n) (p7/play.s PLAYN); DATE$,
;             TIME$, TIMER (p7/time.s), A the token
;   PLONP     PLAY ON's (p7/event.s): no remembered trap with the buffer empty
;
; The far call rule: each returns by RTS, or ends in an error.
;@@

; --- SNDINI, SNDRST (GWSTS.ASM 822, 840) -----------------------------------------------------

; SNDINI: BEATS 120, MSCALE 3 (MN), MMODE 0 (MF), NOTELN and NOTE1L 4,
; OCTAVE 4; then the sound off (SNDRST's) and, OO-1, music quit.
SNDINI:         JSR     COMRST         ; 7g: an OPEN ^C broke off, put back (R3)
                LDA     #120
                STA     BEATS
                LDA     #3
                STA     MSCALE
                STZ     MMODE
                LDA     #4
                STA     NOTELN
                STA     NOTE1L
                STA     OCTAVE
                STZ     DRVON
                STZ     SNDUSE         ; (the owner's answer 20)
                STZ     GWC            ; (OO-1, sound card revision 3: the count, the block, the threshold)
                STZ     PLYST
                JSR     BLKNEW
                LDA     #$FF
                STA     THNOW
                LDA     TIMON          ; (7f: SYSTEM's too: ON TIMER's hook off)
                BEQ     :+
                JSR     TIMOFP
:               JMP     MU_QUIT        ; (MU_STOP's work with it; PE_STATE if not

                                       ;   started, nothing done)
; SNDRST: DONOTE's AL 255, the background music off and the queue emptied:
; MU_STOP, if music was started (SOUND x,0 with nothing sounding starts
; nothing).
SNDRST:         STZ     GWC            ; (OO-1: nothing waits now, the block dropped)
                JSR     BLKNEW
                LDA     #0             ; (PE_STATE if not started: nothing done)
                JMP     MU_STOP

; --- BEEP, SOUND (GWSTS.ASM 856, 877) --------------------------------------------------------

; BEEPS: 800 Hz for 1/4 s (OO-1: function 82's SN_BEEP, the OEM's, the
; owner's answer 3), then POLKEY's look at the keys (CHKINT).
BEEPP:          JSR     BELLP
                JMP     A_CHKINT

BELLP:          LDA     #1             ; sound used this run (answer 20)
                STA     SNDUSE
                JMP     BEEP816        ; (GW5: the sound group's SOP_BEEP, 816/snd.s)

; SOUNDS: SOUND x,y. x an integer, at least 37 (Illegal function call
; below), y the duration in clock ticks (18.2 a second), a single: 0 the
; sound stopped (SNDRST). OO-1 (the manual's p. 323: .0015 to 65,535; the
; owner's answer 19 and branch C's answer 5): below .0015, past 65,535 and
; negative are Illegal function call, where the source checks only 65,536
; and would queue a negative's integer. A frequency past 20,000 Hz (32,767,
; the manual's silence, among them) is a rest (branch C's answer 2: past the
; tone generator's range). Then y x 54,925 us (the PC's tick, the sound
; device's spec), rounded to the us, as one entry, legato: DONOTE.
SOUNDP:         PHA                    ; sound used this run (the owner's answer 20)
                LDA     #1
                STA     SNDUSE
                STZ     PLYST          ; (OO-1: SOUND's note a block of its own, sent at once)
                JSR     BLKNEW
                PLA
                JSR     A_GETIN2       ; DX: the frequency
                LDA     RDH            ; (review round 1, C5: negative, past the
                BMI     SNDFCE         ; manual's 32,767, Illegal function call too)
                BNE     :+
                LDA     RDL
                CMP     #37
                BCS     :+
SNDFCE:         JMP     A_FCERR        ; at least 37 Hz
:               LDA     RDH
                PHA
                LDA     RDL
                PHA
                JSR     SYNCHB
                .byte   ','
                JSR     A_FRMEVL       ; the duration
                JSR     EOSP7          ; the statement's end
                JSR     A_FRCSNG
                LDA     FACEXP
                BNE     SOUNL4
                PLA                    ; 0: the sound off
                PLA
                JMP     SNDRST

SOUNL4:         BIT     FACM1          ; OO-1: negative
                BMI     SNDFCE
                LDX     #0             ; below .0015
                JSR     CMPF
                BCC     SNDFCE
                LDX     #4             ; past 65,535
                JSR     CMPF
                BEQ     :+
                BCS     SNDFCE
:               STZ     RDL            ; BXDX: 54,925, a single (0.D68D00 x 2^16)
                LDA     #$8D
                STA     RDH
                LDA     #$56
                STA     RBL
                LDA     #$90
                STA     RBH
                JSR     A_FMULS        ; y x 54,925: the us
                JSR     USINT          ; NOTEL
                LDX     #3             ; the gate the whole (the source's SOUND: legato)
:               LDA     NOTEL,X
                STA     NOTEG,X
                DEX
                BPL     :-
                PLA                    ; CX: the frequency
                STA     NOTEHZ
                PLA
                STA     NOTEHZ+1
                CMP     #>20000        ; past 20,000 Hz: a rest
                BCC     SNDGO
                BNE     :+
                LDA     NOTEHZ
                CMP     #<20000 + 1
                BCC     SNDGO
:               STZ     NOTEHZ
                STZ     NOTEHZ+1
; SNDGO: DONOTE; its error (no sound card) is Illegal function call, as the
; source's; then POLKEY's look at the keys. SOUND's and DOSND's.
SNDGO:          JSR     DONOTE
                BCS     SNDFCE
                JMP     A_CHKINT

; CMPF: the FAC (positive) against DLIM's single at X (its exponent, then its
; mantissa from the top: so for two positive singles, as their values): C
; set if the FAC is as great or greater, Z if the same.
CMPF:           LDA     FACEXP
                CMP     CS DLIM,X
                BNE     @x
                LDA     FACM1
                CMP     CS DLIM+1,X
                BNE     @x
                LDA     FACLO+1
                CMP     CS DLIM+2,X
                BNE     @x
                LDA     FACLO
                CMP     CS DLIM+3,X
@x:             RTS

; USINT: the FAC (positive, under 2^32) to NOTEL, a whole number, rounded:
; its 24-bit mantissa (the hidden 1 back) shifted by FACEXP - $98, the last
; bit shifted out rounding (exact to the us under 2^24 us, 16.7 s; within a
; single's 256 us at an hour).
USINT:          LDA     FACLO
                STA     NOTEL
                LDA     FACLO+1
                STA     NOTEL+1
                LDA     FACM1
                ORA     #$80
                STA     NOTEL+2
                STZ     NOTEL+3
                SEC
                LDA     FACEXP
                SBC     #$98
                BEQ     @x
                BCC     @r
                TAX                    ; up: x 2^(FACEXP - $98)
@l:             ASL     NOTEL
                ROL     NOTEL+1
                ROL     NOTEL+2
                ROL     NOTEL+3
                DEX
                BNE     @l
@x:             RTS
@r:             EOR     #$FF           ; down: / 2^($98 - FACEXP)
                INC     A
                TAX
@s:             LSR     NOTEL+2
                ROR     NOTEL+1
                ROR     NOTEL
                DEX
                BNE     @s
                BCC     @x             ; the last bit out rounds
                INC     NOTEL
                BNE     @x
                INC     NOTEL+1
                BNE     @x
                INC     NOTEL+2
                RTS

; DOSND: PLAY's note, NOTEU its length in the source's 2.5 ms units (PPAUS2's),
; A the gate's scale (MSCALE's meaning: 1 all, 2 3/4, 3 7/8): the gate's
; units by it (at least 1), then each x 2,500 us, exactly (branch C's answer
; 4: the source's timing, not rounded to the ms), and SNDGO.
DOSND:          STA     NOTESC
                LDA     NOTEU
                STA     T0
                LDA     NOTEU+1
                STA     T1
                LDX     #3             ; the gate: all, 3/4 (x 3, / 4), 7/8 (x 7, / 8)
                CPX     NOTESC
                BEQ     @mn
                LDA     NOTESC
                CMP     #2
                BEQ     @ms
                LDA     T0             ; legato: the whole note
                LDX     T1
                BRA     @g
@ms:            LDA     #3
                LDX     #2
                BRA     @mul
@mn:            LDA     #7
@mul:           STA     T6             ; T2-T4 = units x A, then >> X
                STX     T7
                STZ     T2
                STZ     T3
                STZ     T4
@m:             CLC
                LDA     T2
                ADC     T0
                STA     T2
                LDA     T3
                ADC     T1
                STA     T3
                BCC     :+
                INC     T4
:               DEC     T6
                BNE     @m
@sh:            LSR     T4
                ROR     T3
                ROR     T2
                DEC     T7
                BNE     @sh
                LDA     T2
                LDX     T3
                BNE     @g
                CMP     #0
                BNE     @g
                INC     A              ; at least 1
@g:             STA     T6             ; T6-T7: the gate's units
                STX     T7
                LDX     #0             ; NOTEL: the length's us
                JSR     U2500
                LDA     T6
                STA     T0
                LDA     T7
                STA     T1
                LDX     #4             ; NOTEG: the gate's
                JSR     U2500
                JMP     SNDGO

; U2500: T0-T1 (2.5 ms units) x 2,500 to NOTEL + X, 4 bytes (us); T0-T5 used.
U2500:          STZ     T2
                STZ     T3
                STZ     NOTEL,X
                STZ     NOTEL+1,X
                STZ     NOTEL+2,X
                STZ     NOTEL+3,X
                LDA     #<2500
                STA     T4
                LDA     #>2500
                STA     T5
@b:             LSR     T5             ; each bit of 2,500, from the bottom
                ROR     T4
                BCC     @n
                CLC
                LDA     NOTEL,X
                ADC     T0
                STA     NOTEL,X
                LDA     NOTEL+1,X
                ADC     T1
                STA     NOTEL+1,X
                LDA     NOTEL+2,X
                ADC     T2
                STA     NOTEL+2,X
                LDA     NOTEL+3,X
                ADC     T3
                STA     NOTEL+3,X
@n:             ASL     T0
                ROL     T1
                ROL     T2
                ROL     T3
                LDA     T4
                ORA     T5
                BNE     @b
                RTS

; EOSP7: the statement must end at TXTPTR, else Syntax error (GWSTS.ASM's
; EOSCHK, P3's: here too, not worth a far call).
EOSP7:          DECW    TXTPTR
                JSR     A_CHRGTR
                BEQ     :+
                JMP     A_SNERR
:               RTS

; --- DONOTE: the OEM's note on the card's music sequencer ----------------------------------

; NOTEHZ the frequency (0 a rest), NOTEL its length and NOTEG its gate in us
; (32 bits: one entry, however long), MMODE MF (0) or MB (1). Music started
; if it isn't (MU_INIT: C set back if refused: no card, or music another
; program's); then room under BASIC's rule (ROOM: MF one note deep, the
; owner's answer 6; MB 32 notes), the entry into the statement's block
; (APPEND), and for SOUND (PLYST 0) the block sent at once (FLUSH). C clear
; back, or set (refused).
DONOTE:         LDA     DRVON          ; started already this run
                BNE     @on
                LDA     #0             ; (MU_INIT's clock: nothing on the card depends on it)
                JSR     MU_INIT
                BCC     @on
                CMP     #PE_STATE      ; started already
                BEQ     @on
                SEC
                RTS
@on:            LDA     #1             ; (PLAY(n)'s: played this run)
                STA     DRVON
                STA     SNDUSE
                LDA     MMODE          ; MF: nothing waiting first; MB: room (32 notes)
                BEQ     :+
                LDA     #MUQMAX - 1
:               STA     WLIM
                JSR     ROOM
                JSR     APPEND
                LDA     PLYST          ; PLAY's: in the block until the statement's end
                BNE     @ok
                JMP     FLUSH          ; SOUND's: at once
@ok:            CLC
                RTS

; ROOM (OO-1, sound card revision 3): room for one more note under BASIC's
; rule, WLIM waiting at most (MF's 0, MB's 31: 32 notes): the notes the card
; has (GWC, an upper bound: it only falls on its own, so it is asked again
; here, GWCNT, when it says there is none) and those in the statement's block
; (BLKN). With none, the block sent (FLUSH) and WAITQ. Carry clear, or set
; (the card refused).
ROOM:           JSR     FITS
                BCS     @ok
                JSR     GWCNT
                STA     GWC
                JSR     FITS
                BCS     @ok
                LDA     BLKN
                BEQ     @w
                JSR     FLUSH
                BCS     @x
@w:             JSR     WAITQ
@ok:            CLC
@x:             RTS

; FITS: carry set if GWC + BLKN is WLIM or less.
FITS:           CLC
                LDA     GWC
                ADC     BLKN
                STA     T4
                LDA     WLIM
                CMP     T4
                RTS

; WAITQ (OO-1; the owner's answer 7 to branch C's plan): until the card's
; notes (GWCNT: its waiting, and the one sounding) are WLIM or fewer, the card
; asked again after each look at the keys and the events (CHKINT, screen
; mode's EVPOLL): its count is exact, so an event lost to a full queue can't
; hang the wait. GWC the count found.
WAITQ:          JSR     GWCNT
                STA     GWC
                LDA     WLIM
                CMP     GWC
                BCS     @x
                JSR     SLEEP1         ; (GW5: a millisecond's sleep between looks, TM_SLEEP: 816/snd.s)
                JSR     A_CHKINT
                BRA     WAITQ
@x:             RTS

; GWCNT: A = the card's notes: voice 0's waiting, and 1 more while music
; plays or is paused (the one sounding: the owner's answer 1 to branch C's
; plan). PLAY(n)'s, ROOM's and WAITQ's; GWC left.
GWCNT:          LDA     #0
                JSR     MU_COUNT
                CPX     #0
                BEQ     :+
                CMP     #$FF
                BEQ     :+
                INC     A
:               RTS

; TH0: the threshold as ON PLAY(n) wants it in MB (n - 1: a MUSIC_COUNT as the
; card's waiting falls from n - 1 to n - 2, PLAY(n)'s count from n to n - 1;
; n = 1 is MUSIC_DONE's), else none; SETTH: A's, if not set already. ON
; PLAY's alone (FLUSH's after a block and ONSETP's), so each MUSIC_COUNT is
; ON PLAY(n)'s fall (SNDEV). Music started (DRVON) first.
TH0:            LDA     #0
                LDX     MMODE
                BEQ     SETTH
                LDX     PLYN
                CPX     #2
                BCC     SETTH
                DEX
                TXA
SETTH:          CMP     THNOW
                BEQ     @x
                STA     THNOW
                JMP     MU_THRESH
@x:             RTS

; BLKNEW: the statement's block empty.
BLKNEW:         STZ     BLKN
                LDA     #<(BLK + 16)
                STA     BLKP
                LDA     #>(BLK + 16)
                STA     BLKP+1
                RTS

; APPEND: the note (NOTEHZ, NOTEL, NOTEG) as the block's next entry: a
; frequency (Hz x 16, the length and the gate in us), or a rest (its length).
APPEND:         LDA     BLKP
                STA     MUP
                LDA     BLKP+1
                STA     MUP+1
                LDY     #0
                LDA     NOTEHZ
                ORA     NOTEHZ+1
                BNE     @f
                LDA     #$20           ; a rest
                STA     (MUP),Y
                INY
                LDX     #0             ; its length
                JSR     PUT4
                BRA     @n
@f:             LDA     #$10           ; a frequency
                STA     (MUP),Y
                INY
                LDA     NOTEHZ         ; x 16, 24 bits
                STA     T0
                LDA     NOTEHZ+1
                STA     T1
                STZ     T2
                LDX     #4
:               ASL     T0
                ROL     T1
                ROL     T2
                DEX
                BNE     :-
:               LDA     T0,X
                STA     (MUP),Y
                INY
                INX
                CPX     #3
                BNE     :-
                LDX     #0             ; the length, then the gate
                JSR     PUT4
                JSR     PUT4
@n:             TYA                    ; on past it
                CLC
                ADC     BLKP
                STA     BLKP
                BCC     :+
                INC     BLKP+1
:               INC     BLKN
                RTS

; PUT4: NOTEL + X's 4 bytes to (MUP),Y on; X and Y on past them.
PUT4:           LDA     NOTEL,X
                STA     (MUP),Y
                INY
                INX
                TXA
                AND     #3
                BNE     PUT4
                RTS

; FLUSH: the statement's block, if it holds a note, to the card (MU_BLOCK,
; queued behind what plays; with the card's 32 blocks in use, again after
; CHKINT); GWC moved on, the block empty, the threshold ON PLAY's. Carry set
; if the card refused it.
FLUSH:          LDA     BLKN
                BNE     :+
                CLC
                RTS
:               LDX     #15            ; the header (one voice, BLKN entries) and voice 0's instrument
:               LDA     CS BLKHDR,X
                STA     BLK,X
                DEX
                BPL     :-
                LDA     BLKN
                STA     BLK+4
                LDA     #<BLK
                STA     MUB
                LDA     #>BLK
                STA     MUB+1
                SEC
                LDA     BLKP
                SBC     #<BLK
                STA     MUB+2
                LDA     BLKP+1
                SBC     #>BLK
                STA     MUB+3
@try:           LDA     #<MUB
                LDX     #>MUB
                JSR     MU_BLOCK
                BCC     @sent
                CMP     #PE_FULL
                SEC
                BNE     @x
                JSR     SLEEP1         ; (GW5: as WAITQ)
                JSR     A_CHKINT
                BRA     @try
@sent:          CLC
                LDA     GWC
                ADC     BLKN
                STA     GWC
                JSR     BLKNEW
                JSR     TH0
                CLC
@x:             RTS

; --- MSNOW ---------------------------------------------------------------------------------

; MSNOW: MSN the millisecond counter (32 bits). Screen mode: EVAREA's
; EV_MS, read until two reads agree (the Programmer's Guide, chapter 8: the
; interrupt may write it between two bytes); console mode, which opens no
; event area: function 80's FT_COUNT, its block's +1-4.
MSNOW:
@con:           LDA     #<FTCB
                LDX     #>FTCB
                LDY     #O_FRAME
                JSR     A_BDOS
                LDX     #3
:               LDA     FTCB+1,X
                STA     MSN,X
                DEX
                BPL     :-
                RTS

.segment "RODATAB"

BLKHDR:         .byte   1, $01, 0, 0, 0, 0, 0, 0 ; a note block: version 1, voice 0, the entries (+4)
                .byte   2, 0, 0, 0, 0, 0, 128, 128 ; voice 0: the tone generator, at the beep's volume (branch C's answer 3)
; DLIM: SOUND's durations as singles (CMPF's order: the exponent, then the
; mantissa from its top): .0015 (one step below the single nearest it, $C49BA6,
; so .0015 as read is in range), and 65,535.
DLIM:           .byte   $77, $44, $9B, $A5
                .byte   $90, $7F, $FF, $00

.data

; GWSTS.ASM's PLAY state (GWRAM.ASM's BEATS ... MMODE), SNDINI's defaults;
; OO-1: in DATA with them, as the overlay loads it, since CLEARC calls SNDINI
; only once a run has used sound (the owner's answer 20).
BEATS:          .byte   120            ; T: quarter notes a minute
MSCALE:         .byte   3              ; 1 ML, 2 MS, 3 MN
MMODE:          .byte   0              ; 0 MF, 1 MB
NOTELN:         .byte   4              ; L: the length
NOTE1L:         .byte   4              ; this note's
OCTAVE:         .byte   4              ; O

; FTCB: function 80's FT_COUNT block (console mode's ms). OO-1 (7g): the
; block form fills +1-8 (the ms, then the frames), so 9 bytes: 7f's 5 let
; the frames run over the 4 bytes after it (since 7g p7/com.s's, its port).
FTCB:           .byte   FT_COUNT, 0, 0, 0, 0, 0, 0, 0, 0

; DONOTE's
NOTEHZ:         .res    2              ; the frequency (CX)
NOTEU:          .res    2              ; PLAY's length, 2.5 ms units (DX)
NOTESC:         .res    1              ; the gate's scale
NOTEL:          .res    4              ; the entry's length, us
NOTEG:          .res    4              ; and its gate, us (NOTEL + 4: U2500's, PUT4's)
WLIM:           .res    1              ; ROOM's and WAITQ's: the notes waiting at most
GWC:            .res    1              ; the card's notes, waiting and sounding, as last seen (OO-1)
THNOW:          .res    1              ; MU_THRESH as last set ($FF: not known)
PLYST:          .res    1              ; 1: in a PLAY statement (DONOTE's notes go into the block)
BLKN:           .res    1              ; the block's notes
BLKP:           .res    2              ; where its next entry goes
MUB:            .res    4              ; MU_BLOCK's block
BLK:            .res    16 + MUQMAX * 12 ; PLAY's statement's block: header, instrument, 32 entries
DRVON:          .res    1              ; 1 once this run has started music (MU_INIT; SNDINI clears it)
MSN:            .res    4              ; MSNOW's

.segment "FARRAM"

;@@ 816/devram.s
; GW-BASIC's devices under OODOS 2.x, their far RAM (stage GW5: hw/future/gwbasic2.md, section 3, "Sound", "STICK
; and STRIG", "COM1:, COM2:, LPT1:", "CALL, CALLS, USR"; section 5). The project's own.
;
; The 2.x OEM layer's RAM for the sound card, the game port, COM2 and ON TIMER (816/snd.s, 816/sio.s, P7's time.s
; and event.s under CPU816: bank B's), and for INKEY$'s yield (816/bdos.s: bank A's), out of the
; workspace as 816/scrram.s's is (816a.cfg's FARRAM), so FRE loses none of it; each reached by a long address.
;@@

; the sound card (816/snd.s)
SNH:            .res    1              ; nonzero: GW-BASIC holds the card (SND_OPEN; OODOS closes it at the end)
SNON:           .res    1              ; nonzero: music begun this run (MU_INIT's), till MU_QUIT
HQ:             .res    2 * 32         ; the note blocks loaded, oldest first: their handles
HQN:            .res    1              ;   how many
SNLB:           .res    26             ; SND_LOAD's block (SNL_SIZE)
SNCB:           .res    16             ; SND_CMD's (SNC_SIZE)
SNARG:          .res    8              ;   the arguments, SND_LOAD's and SND_CMD's
SNST:           .res    24             ;   MUSIC_STATUS's reply (SNR_MSTATUS)
SNLIVE:         .res    1              ;   the blocks the card still has (RECLAIM's)
; the game port (P7's event.s)
ISB:            .res    20             ; IN_STATUS's block (ISB_SIZE)
; ON TIMER (P7's time.s)
TIMNXT:         .res    4              ; TM_MS's count at which the next second of ON TIMER's is counted
; INKEY$ (816/bdos.s)
YLD:            .res    1              ; nonzero: group $04 has PROC_YIELD (interface 2 or later)
OSVB:           .res    24             ; OS_VERSION's block: as far as group $04's version
; COM2 (816/sio.s)
SIOCB:            .res    12             ; SIO_CONFIG's block (SCB_SIZE)
SIORB:            .res    14             ; SIO_READ's and SIO_WRITE's (SRB_SIZE)
SIOSB:            .res    10             ; SIO_STATUS's (SSB_SIZE)
SIOB:           .res    1              ;   the byte read or written
SIOOPN:           .res    1              ; nonzero: COM2 taken (SIO_OPEN)
SIOPM:          .res    1              ; the watched lines (LBIT's)
SIOMSL:            .res    3              ;   each line's ms
SIOMSH:            .res    3
SIOPND:           .res    1              ; the errors kept for the next read (P_*)
SIORCN:           .res    1              ; the bytes to read before the next status
SIORDT:          .res    1              ; the bytes read, modulo 256 (DEVPOL's)
SIOWT0:            .res    3              ; WAITLN's start (MSNOW's ms, low 24 bits)
SIOWT1:            .res    2              ;   and the ms since
SIOWDN:          .res    1              ;   the lines down
