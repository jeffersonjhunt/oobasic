; IBMRES.ASM @@HEADER@@ pieces: p2/ibmres.s, p8/home.s, res/ibmres.s, res/tables.s

.include "OOBASIC.INC"

.export ALPTAB, CRUNCX, EVALX, FUNDSP, LINRES, LISTX, NEWSTX, RESLST, SPCTAB, STMDSP
.import ADVERR, ASC, ATN, AUTO, BEEP, BLOAD, BSAVE, CALLS, CALLSL, CHAIN, CHDIR, CHR, CHRGTR, CIRCLE, CLEAR
.import CLOSE, CLS, COLOR, COMS, CONT, COS, DATA, DATES, DEF, DEFDBL, DEFINT, DEFREA, DEFSTR, DELETE, DIM
.import DRAW, EDIT, ELSES, ENDST, ERASE, ERDEVP, ERRORS, EXP, FCERR, FIELD, FILES, FILFUN, FIXER, FOR, FRCDBL
.import FRCINT, FRCSNG, FRE, FUNDXP, F_SPOS, GET, GOSUB, GOTO, HPENST, IFS, INPUT, JOYF, KEY, KILL, LABBCK
.import LCOPY, LEFT, LEN, LET, LINE, LIST, LLIST, LOADS, LOCATE, LOG, LPOS, LPRINT, LSET, MAKUPL, MERGES, MID
.import MKDIR, NAME, NEXT, NOTRFN, NOTSPK, ONGOTO, OPEN, OPTION, PAINT, PARCHK, PEEK, PLAYS, POKE, PRESET
.import PRINT, PSET, PUT, RANDOM, READ, REM, RENCRN, RESEQ, RESET, RESTORE, RESUME, RETURN, RIGHT, RMDIR, RND
.import RSET, RUN, SAVES, SCRATH, SCREEN, SGN, SIN, SNERR, SOUND, SPACE, SPOPA, SPUSH, SPUSHA, SQR, STOP, STR
.import STRH, STRO, SWAP, SYSTEM, TAN, TIMERS, TIMES, TOFF, TON, TSTANM, VABS, VAL, VIEW, VINT, WEND, WHILE
.import WIDTH, WINDOW, WRITE

; Q "WORD", TOKEN: a statement's or an operator's.
.macro Q w, t
        .repeat .strlen(w) - 2, i
                .byte   .strat(w, i + 1)
        .endrepeat
                .byte   .strat(w, .strlen(w) - 1) | $80
                .byte   t
.endmacro

; QF "WORD", TOKEN: a function's.
.macro QF w, t
        .repeat .strlen(w) - 2, i
                .byte   .strat(w, i + 1)
        .endrepeat
                .byte   .strat(w, .strlen(w) - 1) | $80
                .byte   t - 128
.endmacro

.code

;@@ p2/ibmres.s
; IBMRES.ASM's reserved words, in block P2: the tables CRUNCH searches and
; LIST walks, and the code for the extended words ($FE statements, $FD
; functions), CRUNCX and LISTX. The tables are the project's own text, made
; with Q and QF below in IBMRES.ASM's order, which matters: the first word
; that matches is taken (DEFSTR before DEF, INPUT before INP).
;
; A word is in its first letter's table (ALPTAB), without that letter: its
; other characters, the last with bit 7 set, then its token; QF's is a
; function's, less 128 (CRUNCH puts $FF before it, and sets bit 7). Each
; table ends with a zero; SPCTAB, the special characters, follows the last
; (LIST's walk goes on into it, the letter after Z its "first letter").
; "GO TO" and "SPC(" and "TAB(" are words as they are.
;@@

; CRUNX (IBMRES.ASM 741): CRUNCH's NOTRES, the word not in RESLST: tried in
; RESLSX, from its first letter (KSRC is past it). A match is $FE and the
; statement's token, or $FD and the function's, through RENCRN; none is a
; name (NOTRFN).
CRUNCX:         LDA     KSRC
                STA     TXTPTR
                LDA     KSRC+1
                STA     TXTPTR+1
                DECW    TXTPTR
                JSR     MAKUPL
                SEC
                SBC     #'A'
                ASL     A
                TAX
                LDA     CS ALPTAX,X
                STA     KRP
                LDA     CS ALPTAX+1,X
                STA     KRP+1
                INCW    TXTPTR
TRYAGX:         LDA     TXTPTR
                STA     KSRC
                LDA     TXTPTR+1
                STA     KSRC+1
LOPPSX:         JSR     MAKUPL
                STA     KCH
                LDA     CPTR(KRP)
                AND     #$7F
                BNE     :+
                JMP     NOTRFN         ; the end of this letter's words
:               INCW    TXTPTR
                CMP     KCH
                BNE     LOPSKX
                LDA     CPTR(KRP)
                INCW    KRP
                ORA     #0
                BPL     LOPPSX         ; more of the word
                JSR     MAKUPL         ; a letter or digit after it: a name
                CMP     #'.'
                BNE     :+
                JMP     NOTRFN
:               JSR     TSTANM
                BCS     :+
                JMP     NOTRFN
:               LDA     CPTR(KRP)          ; the token
                BMI     @st
                ORA     #$80          ; a function: $FD
                PHA
                LDA     #$FD
                JMP     RENCRN
@st:            PHA                    ; a statement: $FE
                LDA     #$FE
                JMP     RENCRN

LOPSKX:         LDA     KSRC           ; the next word
                STA     TXTPTR
                LDA     KSRC+1
                STA     TXTPTR+1
@sk:            LDA     CPTR(KRP)
                INCW    KRP
                ORA     #0
                BPL     @sk
                INCW    KRP            ; past the token
                BRA     TRYAGX

; LISTX (IBMRES.ASM 805): BUFLIN's hook, A the token just passed and TXTPTR
; at the byte after it. $FD: a function, that byte less bit 7; $FE: a
; statement, that byte. C set for one of them, with the token to find in
; KTRM and RESLSX less one in A/X, for BUFLIN to walk (the 8086 walks it
; here, with its own copy of BUFLIN's code); otherwise C clear, A kept.
LISTX:          CMP     #$FD
                BEQ     NEWFUN
                CMP     #$FE
                BEQ     @st
                CLC
                RTS
@st:            LDA     (TXTPTR)
                BRA     BUFCON

NEWFUN:         LDA     (TXTPTR)
                AND     #$7F
BUFCON:         STA     KTRM
                LDA     #<(RESLSX-1)
                LDX     #>(RESLSX-1)
                SEC
                RTS

;@@ res/ibmres.s
; IBMRES.ASM's resident part, translated: the extended statements' and
; functions' dispatch (the $FE and $FD tokens). The reserved word tables and
; CRUNCH's and LIST's code for the extended words are P2's (p2/ibmres.s).
;
;   NEWSTX    a statement token past LOCATE: $FE and an extended statement
;             (STMDSX, in the home block; SYSTEM is 7a's), or $FF and PEN or STRIG as a
;             statement (7e's); anything else back to GONE2's caller, for
;             MID$ = (ISMID) or Syntax error. 7f: PEN and STRIG as
;             statements are the home block's HPENST
;   EVALX     a formula's $FE DATE$, TIME$, PLAY(n) or TIMER (7f), ERDEV,
;             ERDEV$ or (7e4) PMAP (the home block's ERDEVP), or $FD and a
;             function (EVALNF: CVI to MKD$, P4's, by one far call; KTN to
;             KLEN, Kanji's, dropped)
;@@

; NEWSTX (IBMRES.ASM 901): A = the token less $81, TXTPTR at the token.
NEWSTX:         CMP     #$FE - $81     ; an extended statement?
                BEQ     GONE4X
                CMP     #$FF - $81     ; a function?
                BNE     GIIRET
                INCW    TXTPTR
                LDA     (TXTPTR)
                CMP     #PEN_FN        ; PEN as a statement?
                BEQ     PENV
                CMP     #STRIG_FN      ; STRIG as a statement?
                BEQ     PENV
                DECW    TXTPTR
                LDA     #$FF - $81
GIIRET:         RTS                    ; MID$ or Syntax error

; PENV, STRIGV (7f): NEWSTX's return dropped, as GONE4 drops it; the home
; block's HPENST (TXTPTR at the function's byte) returns to NEWSTT.
PENV:           PLA
                PLA
                JSR     HPENST
                RTS

; GONE4: NEWSTX's return dropped, the statement started as GONE2 starts
; one: its address (less one) pushed for CHRGTR's RTS. The 8086 checks the
; token only from below; a token past CALLS can't come from CRUNCH, but
; Syntax error is checked for here too, rather than a wild jump.
GONE4X:         PLA
                PLA
                INCW    TXTPTR
                LDA     (TXTPTR)
                SEC
                SBC     #FILES_XS
                BCC     SNERRS
                CMP     #NUMSTX
                BCS     SNERRS
                ASL     A
                TAX
                LDA     CS STMDSX+1,X
                PHA
                LDA     CS STMDSX,X
                PHA
                JMP     CHRGTR

SNERRS:         JMP     SNERR

; EVALX (IBMRES.ASM 961): EVAL's hook. $FE then DATE$ or TIME$ (DATEF,
; TIMEF), PLAY(n) or TIMER (OO-1, 7f: the source has neither), ERDEV or
; ERDEV$ (OO-1: read-only variables), PMAP (OO-1, 7e4: the source's table
; has no PMAP function): each the home block's ERDEVP, the $FE functions'
; dispatcher (the space plan's answer 10), its value and EVAL's return; or
; $FD and a function (EVALNF); anything else back, A as it was.
EVALX:          CMP     #$FE
                BEQ     EVALNS
                CMP     #$FD
                BEQ     EVALNF
                RTS

EVALNS:         LDY     #1
                LDA     (TXTPTR),Y
                CMP     #DATES_XS      ; 7f: DATE$, TIME$, PLAY(n), TIMER
                BEQ     :+
                CMP     #TIMES_XS
                BEQ     :+
                CMP     #PLAY_XS
                BEQ     :+
                CMP     #TIMER_XS
                BEQ     :+
                CMP     #PMAP_XS       ; OO-1, 7e4: PMAP, the home block's
                BEQ     :+
                CMP     #ERDEV_XS      ; OO-1: ERDEV and ERDEV$, the home
                BEQ     :+             ; block's (the IBM manual's p. 91: read-
                CMP     #ERDEVS_XS     ; only variables)
                BNE     EVALN0
:               PLA                    ; the hook's return dropped
                PLA
                JSR     ERDEVP
                RTS

EVALN0:         LDA     #$FE
                RTS

; EVALNF: the hook's return dropped (POP CX); the function's place in FUNDSX
; (2 x (its token - $81)) kept, its argument in parentheses (PARCHK); then,
; as ISFUN calls a function (res/gweval.s), the text pointer kept for
; LABBCK, which the function returns to, and FLGOVC 1. OO-1: FUNDSX and the
; functions are P4's (p4/dskcom.s): one far call, X the place. A token past
; MKD$'s (Kanji's, dropped, which CRUNCH never makes) is Syntax error.
EVALNF:         PLA
                PLA
                INCW    TXTPTR
                LDA     (TXTPTR)
                SEC
                SBC     #$81
                CMP     #MKDS_XF - $81 + 1
                BCS     SNERRS
                ASL     A
                JSR     SPUSHA         ; PUSH CX
                JSR     CHRGTR
                JSR     PARCHK
                JSR     SPOPA
                PHA
                LDX     #TXTPTR        ; XTHL: the text pointer kept
                LDA     #2
                JSR     SPUSH
                PLX
                PUSHRET LABBCK
                LDA     #1
                STA     FLGOVC
                JSR     FUNDXP         ; JMP FUNDSX[SI]
                RTS

.rodata

; ALPTAB (IBMRES.ASM 298): each letter's table.
ALPTAB:         .addr   ATAB, BTAB, CTAB, DTAB, ETAB, FTAB, GTAB, HTAB, ITAB
                .addr   JTAB, KTAB, LTAB, MTAB, NTAB, OTAB, PTAB, QTAB, RTAB
                .addr   STAB, TTAB, UTAB, VTAB, WTAB, XTAB, YTAB, ZTAB

; RESLST (IBMRES.ASM 327)
RESLST:
ATAB:
                Q       "AUTO", AUTO_TK
                Q       "AND", AND_TK
                QF      "ABS", ABS_FN
                QF      "ATN", ATN_FN
                QF      "ASC", ASC_FN
                .byte   0
BTAB:
                Q       "BSAVE", BSAVE_TK
                Q       "BLOAD", BLOAD_TK
                Q       "BEEP", BEEP_TK
                .byte   0
CTAB:
                Q       "COLOR", COLOR_TK
                Q       "CLOSE", CLOSE_TK
                Q       "CONT", CONT_TK
                Q       "CLEAR", CLEAR_TK
                Q       "CSRLIN", CSRLIN_TK
                QF      "CINT", CINT_FN
                QF      "CSNG", CSNG_FN
                QF      "CDBL", CDBL_FN
                QF      "COS", COS_FN
                QF      "CHR$", CHRS_FN
                Q       "CALL", CALL_TK
                Q       "CLS", CLS_TK
                .byte   0
DTAB:
                Q       "DELETE", DELETE_TK
                Q       "DATA", DATA_TK
                Q       "DIM", DIM_TK
                Q       "DEFSTR", DEFSTR_TK
                Q       "DEFINT", DEFINT_TK
                Q       "DEFSNG", DEFSNG_TK
                Q       "DEFDBL", DEFDBL_TK
                Q       "DEF", DEF_TK
                .byte   0
ETAB:
                Q       "ELSE", ELSE_TK
                Q       "END", END_TK
                Q       "ERASE", ERASE_TK
                Q       "EDIT", EDIT_TK
                Q       "ERROR", ERROR_TK
                Q       "ERL", ERL_TK
                Q       "ERR", ERR_TK
                QF      "EXP", EXP_FN
                QF      "EOF", EOF_FN
                Q       "EQV", EQV_TK
                .byte   0
FTAB:
                Q       "FOR", FOR_TK
                Q       "FN", FN_TK
                QF      "FRE", FRE_FN
                QF      "FIX", FIX_FN
                .byte   0
GTAB:
                Q       "GOTO", GOTO_TK
                Q       "GO TO", GOTO_TK
                Q       "GOSUB", GOSUB_TK
                .byte   0
HTAB:
                QF      "HEX$", HEXS_FN
                .byte   0
ITAB:
                Q       "INPUT", INPUT_TK
                Q       "IF", IF_TK
                Q       "INSTR", INSTR_TK
                QF      "INT", INT_FN
                QF      "INP", INP_FN
                Q       "IMP", IMP_TK
                Q       "INKEY$", INKEYS_TK
                .byte   0
JTAB:
                .byte   0
KTAB:
                Q       "KEY", KEY_TK
                .byte   0
LTAB:
                Q       "LOCATE", LOCATE_TK
                Q       "LPRINT", LPRINT_TK
                Q       "LLIST", LLIST_TK
                QF      "LPOS", LPOS_FN
                Q       "LET", LET_TK
                Q       "LINE", LINE_TK
                Q       "LOAD", LOAD_TK
                Q       "LIST", LIST_TK
                QF      "LOG", LOG_FN
                QF      "LOC", LOC_FN
                QF      "LEN", LEN_FN
                QF      "LEFT$", LEFTS_FN
                QF      "LOF", LOF_FN
                .byte   0
MTAB:
                Q       "MOTOR", MOTOR_TK
                Q       "MERGE", MERGE_TK
                Q       "MOD", MOD_TK
                QF      "MID$", MIDS_FN
                .byte   0
NTAB:
                Q       "NEXT", NEXT_TK
                Q       "NEW", NEW_TK
                Q       "NOT", NOT_TK
                .byte   0
OTAB:
                Q       "OPEN", OPEN_TK
                Q       "OUT", OUT_TK
                Q       "ON", ON_TK
                Q       "OR", OR_TK
                QF      "OCT$", OCTS_FN
                Q       "OPTION", OPTION_TK
                Q       "OFF", OFF_TK
                .byte   0
PTAB:
                Q       "PRINT", PRINT_TK
                Q       "POKE", POKE_TK
                QF      "POS", POS_FN
                QF      "PEEK", PEEK_FN
                Q       "PSET", PSET_TK
                Q       "PRESET", PRESET_TK
                Q       "POINT", POINT_TK
                QF      "PEN", PEN_FN
                .byte   0
QTAB:
                .byte   0
RTAB:
                Q       "RUN", RUN_TK
                Q       "RETURN", RETURN_TK
                Q       "READ", READ_TK
                Q       "RESTORE", RESTORE_TK
                Q       "REM", REM_TK
                Q       "RESUME", RESUME_TK
                QF      "RIGHT$", RIGHTS_FN
                QF      "RND", RND_FN
                Q       "RENUM", RENUM_TK
                Q       "RANDOMIZE", RANDOMIZE_TK
                .byte   0
STAB:
                Q       "SCREEN", SCREEN_TK
                Q       "STOP", STOP_TK
                Q       "SWAP", SWAP_TK
                Q       "SAVE", SAVE_TK
                Q       "SPC(", SPC_TK
                Q       "STEP", STEP_TK
                QF      "SGN", SGN_FN
                QF      "SQR", SQR_FN
                QF      "SIN", SIN_FN
                QF      "STR$", STRS_FN
                Q       "STRING$", STRINGS_TK
                QF      "SPACE$", SPACES_FN
                Q       "SOUND", SOUND_TK
                QF      "STICK", STICK_FN
                QF      "STRIG", STRIG_FN
                .byte   0
TTAB:
                Q       "THEN", THEN_TK
                Q       "TRON", TRON_TK
                Q       "TROFF", TROFF_TK
                Q       "TAB(", TAB_TK
                Q       "TO", TO_TK
                QF      "TAN", TAN_FN
                .byte   0
UTAB:
                Q       "USING", USING_TK
                Q       "USR", USR_TK
                .byte   0
VTAB:
                QF      "VAL", VAL_FN
                Q       "VARPTR", VARPTR_TK
                .byte   0
WTAB:
                Q       "WIDTH", WIDTH_TK
                Q       "WAIT", WAIT_TK
                Q       "WHILE", WHILE_TK
                Q       "WEND", WEND_TK
                Q       "WRITE", WRITE_TK
                .byte   0
XTAB:
                Q       "XOR", XOR_TK
                .byte   0
YTAB:
                .byte   0
ZTAB:
                .byte   0

; SPCTAB (IBMRES.ASM 520): each a character with bit 7 set, then its token.
SPCTAB:         .byte   '+' | $80, PLUSTK
                .byte   '-' | $80, MINUTK
                .byte   '*' | $80, MULTK
                .byte   '/' | $80, DIVTK
                .byte   '^' | $80, EXPTK
                .byte   $5C | $80, IDIVTK ; \
                .byte   $27 | $80, SNGQTK ; '
                .byte   '>' | $80, GREATK
                .byte   '=' | $80, EQULTK
                .byte   '<' | $80, LESSTK
                .byte   0

; LINRES (GWMAIN.ASM 1189): the words a line number may follow, so a
; number after them is crunched as one (LINCON), not as a constant.
LINRES:         .byte   RESTORE_TK, AUTO_TK, RENUM_TK, DELETE_TK, EDIT_TK
                .byte   RESUME_TK, ERL_TK, ELSE_TK, RUN_TK, LIST_TK, LLIST_TK
                .byte   GOTO_TK, RETURN_TK, THEN_TK, GOSUB_TK, 0

; ALPTAX (IBMRES.ASM 621) and RESLSX (651): the extended words. OO-1
; (DIRWRD, the owner's, 2026-11-14, a recorded deviation as 7f's TIMER is):
; CHDIR, MKDIR and RMDIR are added, each at its letter's end, crunched to
; STMDSX's tokens ($FE $97-$99, IBMRES.ASM's R CHDIR and the rest), which
; the 1983 table has no words for (so it crunched them as names); their
; statements are OODOS's directory hook (p4/oem.s DIRHK). VIEWRD (7e4, the
; owner's answer 10 of 2026-11-20): VIEW, WINDOW and PMAP added the same way
; ($FE $9C-$9E, IBMRES.ASM's R VIEW, R WINDOW, R PMAP), reserved as in the
; IBM BASIC 3.0 manual; PALETTE isn't (dropped: the IBM spec's G13). TIMWRD
; (7f, the owner's answer 16): TIMER added the same way ($FE $94, IBMRES.ASM's
; R TIMER), the manual's function and TIMER ON/OFF/STOP (P7's), which the 1983
; table had no word for (G6).
ALPTAX:         .addr   ATABX, BTABX, CTABX, DTABX, ETABX, FTABX, GTABX, HTABX
                .addr   ITABX, JTABX, KTABX, LTABX, MTABX, NTABX, OTABX, PTABX
                .addr   QTABX, RTABX, STABX, TTABX, UTABX, VTABX, WTABX, XTABX
                .addr   YTABX, ZTABX
RESLSX:

ATABX:
                .byte   0
BTABX:
                .byte   0
CTABX:
                Q       "CHAIN", CHAIN_XS
                QF      "CVI", CVI_XF
                QF      "CVS", CVS_XF
                QF      "CVD", CVD_XF
                Q       "COMMON", COMMON_XS
                Q       "COM", COM_XS
                Q       "CIRCLE", CIRCLE_XS
                Q       "CALLS", CALLS_XS
                Q       "CHDIR", CHDIR_XS ; OO-1: not in the 1983 table (DIRWRD, below)
                .byte   0
DTABX:
                Q       "DATE$", DATES_XS
                Q       "DRAW", DRAW_XS
                .byte   0
ETABX:
                Q       "ERDEV$", ERDEVS_XS ; OO-1: the IBM manual's (p. 91), not in the 1983 table
                Q       "ERDEV", ERDEV_XS ; OO-1: the same
                .byte   0
FTABX:
                Q       "FIELD", FIELD_XS
                Q       "FILES", FILES_XS
                .byte   0
GTABX:
                Q       "GET", GET_XS
                .byte   0
HTABX:
                .byte   0
ITABX:
                Q       "IOCTL", IOCTL_XS
                .byte   0
JTABX:
                .byte   0
KTABX:
                Q       "KILL", KILL_XS
                .byte   0
LTABX:
                Q       "LSET", LSET_XS
                Q       "LCOPY", LCOPY_XS
                .byte   0
MTABX:
                QF      "MKI$", MKIS_XF
                QF      "MKS$", MKSS_XF
                QF      "MKD$", MKDS_XF
                Q       "MKDIR", MKDIR_XS ; OO-1: DIRWRD
                .byte   0
NTABX:
                Q       "NAME", NAME_XS
                .byte   0
OTABX:
                .byte   0
PTABX:
                Q       "PUT", PUT_XS
                Q       "PAINT", PAINT_XS
                Q       "PLAY", PLAY_XS
                Q       "PMAP", PMAP_XS ; OO-1 (7e4): VIEWRD, below
                .byte   0
QTABX:
                .byte   0
RTABX:
                Q       "RSET", RSET_XS
                Q       "RESET", RESET_XS
                Q       "RMDIR", RMDIR_XS ; OO-1: DIRWRD
                .byte   0
STABX:
                Q       "SYSTEM", SYSTEM_XS
                .byte   0
TTABX:
                Q       "TIME$", TIMES_XS
                Q       "TIMER", TIMER_XS ; OO-1 (7f, the owner's answer 16): TIMWRD, below
                .byte   0
UTABX:
                .byte   0
VTABX:
                Q       "VIEW", VIEW_XS ; OO-1 (7e4): VIEWRD, below
                .byte   0
WTABX:
                Q       "WINDOW", WINDOW_XS ; OO-1 (7e4): VIEWRD, below
                .byte   0
XTABX:
                .byte   0
YTABX:
                .byte   0
ZTABX:
                .byte   0

;@@ p8/home.s
; The home block, P8 (hw/oodos.md, "The plan, phase 7": 7c's home block):
; its entries, and IBMRES.ASM's statement table.
;
; The home block holds code that no banked block calls: the statements the
; resident NEWSTT dispatches and the main loop. Start-up far calls it once
; (res/home.s) and never returns to the caller, so W3 holds it whenever the
; statement loop runs, and FARCALL puts it back after each far call. Code
; the blocks call stays resident. The build keeps the rule: a block links
; with the resident core's exports alone, and only the resident core and
; this block see the home block's entries (homent.inc, tools/gwgen.py).
;
; Resident code that ends in the main loop, from wherever W3 is (an error,
; a ^C, P2's FINI), first sets the 6502's stack back to its base, HOMSTK,
; below the outermost far call, then far calls one of these:
;
;   HREADY   READY: TOPS, STKINI's stack top, is the S it finds, the same
;            at every entry (the base less the far call's frame)
;   HGONE4   GONE4 (resident), ON ERROR's routine started from its line
;   HFINI    FINI: the program changed, its variables cleared, then MAIN
;
; STMDSP is at a fixed address, HOMTAB (gwbasic.inc), right after the
; header (home.cfg), so the resident GONE2 reads it there, in W3; STMDSX,
; the extended statements', follows it, for the resident GONE4.
;@@

; STMDSP: the statements END ($81) to LOCATE ($CA), each address less one
; for GONE2's RTS, in IBMRES.ASM's order. ADVERR (Advanced Feature): a
; later sub-phase's; SNERR: IBMRES.ASM's padding.
.define SD(addr) .addr addr-1        ; (.addr: CPU816 takes the address in its bank, 1.x the same .word)
STMDSP:         SD      ENDST          ; END
                SD      FOR            ; FOR
                SD      NEXT           ; NEXT
                SD      DATA           ; DATA
                SD      INPUT          ; INPUT
                SD      DIM            ; DIM
                SD      READ           ; READ
                SD      LET            ; LET
                SD      GOTO           ; GOTO
                SD      RUN            ; RUN
                SD      IFS            ; IF
                SD      RESTORE        ; RESTORE
                SD      GOSUB          ; GOSUB
                SD      RETURN         ; RETURN
                SD      REM            ; REM
                SD      STOP           ; STOP
                SD      PRINT          ; PRINT
                SD      CLEAR          ; CLEAR
                SD      LIST           ; LIST
                SD      SCRATH         ; NEW
                SD      ONGOTO         ; ON
                SD      FCERR          ; WAIT: refused, Illegal function call (7g, question 13)
                SD      DEF            ; DEF
                SD      POKE           ; POKE (p8/far3.s)
                SD      CONT           ; CONT
                SD      SNERR          ; (padding)
                SD      SNERR          ; (padding)
                SD      FCERR          ; OUT: refused, Illegal function call (7g, question 13)
                SD      LPRINT         ; LPRINT
                SD      LLIST          ; LLIST
                SD      SNERR          ; (padding)
                SD      WIDTH          ; WIDTH (p8/far6.s: 7d1's, in screen mode)
                SD      ELSES          ; ELSE
                SD      TON            ; TRON
                SD      TOFF           ; TROFF
                SD      SWAP           ; SWAP
                SD      ERASE          ; ERASE
                SD      EDIT           ; EDIT
                SD      ERRORS         ; ERROR
                SD      RESUME         ; RESUME
                SD      DELETE         ; DELETE
                SD      AUTO           ; AUTO
                SD      RESEQ          ; RENUM
                SD      DEFSTR         ; DEFSTR
                SD      DEFINT         ; DEFINT
                SD      DEFREA         ; DEFSNG
                SD      DEFDBL         ; DEFDBL
                SD      LINE           ; LINE (LINE INPUT, and 7e1's graphics LINE: p8/gwmain.s)
                SD      WHILE          ; WHILE
                SD      WEND           ; WEND
                SD      CALLS          ; CALL (p8/call.s, 7g: CALL86.ASM's CALLS)
                SD      SNERR          ; (padding)
                SD      SNERR          ; (padding)
                SD      SNERR          ; (padding)
                SD      WRITE          ; WRITE
                SD      OPTION         ; OPTION
                SD      RANDOM         ; RANDOMIZE
                SD      OPEN           ; OPEN
                SD      CLOSE          ; CLOSE
                SD      LOADS          ; LOAD
                SD      MERGES         ; MERGE
                SD      SAVES          ; SAVE
                SD      COLOR          ; COLOR (p8/far6.s)
                SD      CLS            ; CLS (p8/far6.s)
                SD      ADVERR         ; MOTOR
.assert MOTOR_TK + 1 = BSAVE_TK, error, "STMDSP: COLOR CLS MOTOR before BSAVE"
                SD      BSAVE          ; BSAVE (p8/far4.s)
                SD      BLOAD          ; BLOAD (p8/far4.s)
                SD      SOUND          ; SOUND (p8/sound.s, 7f)
                SD      BEEP           ; BEEP (p8/sound.s, 7f)
                SD      PSET           ; PSET (p8/far5.s: 7e1's, in screen mode)
                SD      PRESET         ; PRESET (p8/far5.s)
                SD      SCREEN         ; SCREEN (p8/far6.s; modes but 0 7e's)
                SD      KEY            ; KEY (p8/far6.s; KEY(n) 7f's)
                SD      LOCATE         ; LOCATE (p8/far6.s)
.assert LOCATE_TK - BLOAD_TK = 7, error, "STMDSP: SOUND .. LOCATE after BLOAD"
.assert * - STMDSP = 2 * NUMCMD, error, "STMDSP: one entry a statement"

; STMDSX (IBMRES.ASM 553): the extended statements, $FE $81 (FILES) to
; $FE $A1 (CALLS), each address less one, right after STMDSP, so the
; resident GONE4 (res/ibmres.s) reads it in W3 at HOMTAB + 2 * NUMCMD.
; SYSTEM is resident (res/oem.s); 7c's statements are stubs in this block.
STMDSX:         SD      FILES          ; FILES
                SD      FIELD          ; FIELD
                SD      SYSTEM         ; SYSTEM
                SD      NAME           ; NAME
                SD      LSET           ; LSET
                SD      RSET           ; RSET
                SD      KILL           ; KILL
                SD      PUT            ; PUT (a file's; the graphics PUT is 7e's)
                SD      GET            ; GET
                SD      RESET          ; RESET
                SD      DATA           ; COMMON (FIVEO.ASM's COMMON: JMP DATA)
                SD      CHAIN          ; CHAIN (p8/far4.s)
.assert DATES_XS = CHAIN_XS + 1 && PAINT_XS = CHAIN_XS + 3, error, "STMDSX: DATE$ TIME$ after CHAIN"
                SD      DATES          ; DATE$ = (p8/sound.s, 7f)
                SD      TIMES          ; TIME$ = (p8/sound.s, 7f)
                SD      PAINT          ; PAINT (p8/far5.s, 7e2)
                SD      COMS           ; COM (p8/far3.s)
                SD      CIRCLE         ; CIRCLE (p8/far5.s, 7e2)
                SD      DRAW           ; DRAW (p8/far5.s, 7e2)
.assert PLAY_XS = DRAW_XS + 1 && ERDEV_XS = DRAW_XS + 3, error, "STMDSX: PLAY TIMER after DRAW"
                SD      PLAYS          ; PLAY (p8/sound.s, 7f)
                SD      TIMERS         ; TIMER ON, OFF, STOP (p8/sound.s, 7f)
                SD      SNERR          ; ERDEV: OO-1, a read-only variable (the IBM manual's p. 91)
                SD      ADVERR         ; IOCTL: the source's, Advanced Feature
                SD      CHDIR          ; CHDIR
                SD      MKDIR          ; MKDIR
                SD      RMDIR          ; RMDIR
.assert VIEW_XS - RMDIR_XS = 3, error, "STMDSX: SHELL ENVIRON before VIEW"
                SD      ADVERR         ; SHELL (7g's question)
                SD      ADVERR         ; ENVIRON (7g's question)
                SD      VIEW           ; VIEW (p8/far5.s, 7e4)
                SD      WINDOW         ; WINDOW (p8/far5.s, 7e4)
                SD      SNERR          ; PMAP: OO-1 (7e4), a function only (ERDEVP's)
                SD      SNERR          ; PALETTE: the source's (GWSTS.ASM PALETE: JMP SNERR; dropped, the IBM spec's G13)
.assert * - STMDSX = 2 * (LCOPY_XS - FILES_XS), error, "STMDSX: PALETTE before LCOPY"
                SD      LCOPY          ; LCOPY (p8/far3.s)
                SD      CALLSL         ; CALLS (p8/call.s, 7g: CALL86.ASM's CALLSL)
.assert * - STMDSX = 2 * NUMSTX, error, "STMDSX: one entry an extended statement"
; HSUM (7g): the poll's sum at HPOLL's last (above), right after STMDSX, so
; the resident NEWSTT reads it in W3 (gwbasic.inc's HOMSUM).

;@@ res/tables.s
; The dispatch tables: GWDATA.ASM's operator tables (segment GWDATA) and
; IBMRES.ASM's statement and function tables (segment IBMRES). Entries not
; translated yet point at res/todo.s's NOTSPK, Illegal function call, or
; at res/todo_i1.s's ADVERR, Advanced Feature, if a later sub-phase's.
;@@

; FUNDSP: the functions LEFT$ ($FF $81) to LOF ($FF $A4).
FUNDSP:
                .addr   LEFT, RIGHT, MID ; LEFT$ RIGHT$ MID$
                .addr   SGN, VINT, VABS
                .addr   SQR, RND, SIN, LOG, EXP, COS, TAN, ATN
                .addr   FRE, NOTSPK, F_SPOS ; FRE INP POS (res/oem.s: 7d1's, in screen mode)
                .addr   LEN, STR, VAL, ASC, CHR ; LEN STR$ VAL ASC CHR$
                .addr   PEEK, SPACE  ; PEEK (P1's: res/bistrs.s) SPACE$
                .addr   STRO, STRH ; OCT$ HEX$
                .addr   LPOS           ; LPOS (P4's: res/far4.s)
                .addr   FRCINT, FRCSNG, FRCDBL, FIXER
.repeat 3
                .addr   JOYF           ; PEN STICK STRIG (7f: P7's, res/far4.s)
.endrepeat
                .addr   FILFUN, FILFUN, FILFUN ; EOF LOC LOF (P4's: res/far4.s)
