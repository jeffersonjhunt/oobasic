; The OEM layer's COM routines, the project's own (GIOCOM.ASM's EXTRNs
; INICOM, SNDCOM, RECCOM, STACOM, TRMCOM: the 1983 source has none), in
; block P7 (7g's plan, M7: moved whole from P4, whose room couldn't hold
; G1's). The translated device stays in P4 (p4/giocom.s), beside the file
; layer whose RAM its OPEN parses, and far calls these (FJSR). P7 can't
; read P4's RAM, so what a routine needs of the DCB comes in the zero page:
;
;   X               the unit (CMDEV: 0 COM1)
;   RDL-RDI+1       ($00-$0B) for INICOM: the DCB's CMBAUD to CMFLG, in its
;                   order (p4/giocom.s copies them; DCB, below)
;   A               SNDCOM's byte
;
; Each returns as the routines it replaces did (below), by RTS (the far call
; rule), or ends in an error.
;
; 7g's G1b and G1c: the port is the program's while the file is open (the
; manual's pp. 226-231 and Appendix C; 7g's plan, question 3, the owner's
; "as recommended"), on function 85 (OODOS 0.23's TL16C552A): its line, and
; its data through its ring (255 bytes, filled by OODOS's interrupt), no
; longer AUX:'s functions 3, 4 and 7.
;
;   INICOM  the DCB's options to the port's line. The speed one of the
;           PC's (75 to 9,600) or the OO-1 line's own, 19,200, as its
;           divisor of 115,200 (DIVS); else A $FF, Bad file name. Data
;           bits 5-8 (4, which the parse takes, Illegal function call),
;           stop bits 1 or 2 (1.5 with 5 data bits only, the chip's; with
;           6-8 Illegal function call: 7g's review r1, R10), the parity
;           N, O, E, and M and S as stick parity (PARTAB). RS: flow
;           control off and RTS held low; else flow RTS/CTS while CS's
;           time isn't 0, off with CS0, RTS up. A port not fitted
;           (SR_INFO) is Device unavailable; so is a port whose device
;           (COM1's TTY, COM2's TTY2: review A3) is all CON:'s input or
;           output has (the console would be left with no device). Before
;           anything is set, the port's line as it is (SR_GETLINE) and
;           whether its device is in CON:'s input and output vectors (SCB
;           $22, $24) are kept (SAVED) until TRMCOM puts them back:
;           kept once only, so an OPEN tried again never keeps what an
;           earlier one set (7g's review r1, R3). Then the line
;           (SR_SETLINE), the ring emptied (SR_FLUSH: what came before
;           the OPEN dropped, the lost count 0, RTS up: R12), DTR and RTS
;           (SR_MODEM), and the port's device out of CON:'s input and output while
;           the file is open (the console's reads and the keys' drain
;           would take the line's bytes). Then the watched lines waited
;           for (WAITLN: CTS by CS, DSR by DS, DCD by CD, each its ms): one
;           still down, the line and CON: put back (TRMCOM: R3) and Device
;           timeout (the manual's C-9, item 1). A 0
;   SNDCOM  A out (below): A 0, or 3 (Device timeout, CKCMER's)
;   RECCOM  C set and A the byte if one waits; else C clear; or an error
;   STACOM  DX the bytes waiting, CX the room left (the manual's LOC, LOF)
;   TRMCOM  the channel's end (CLOSE, and CLSALL's): the line and CON:'s
;           vectors put back as INICOM kept them (DTR and RTS up, as the
;           warm boot leaves them). A 0

.include "gwbasic.inc"

; (CPU816, GW5: OODOS 2.x's serial group in their place, 816/sio.s's, with the same registers and returns.)
