; The OEM layer's part in block P4 (the project's own; hw/oodos.md, "The
; plan, phase 7": 7c, and the owner's decision of 2026-11-13): the directory
; hook. (COM's OEM routines, the devices step's, are P7's since 7g: p7/com.s,
; the plan's M7.) OODOS has no directories, so CHDIR, MKDIR and RMDIR (GWSTS.ASM's,
; Advanced Feature in the 1983 source, which has no word for them) all come
; here, and a later OODOS directory call replaces only this routine:
;
;   DIRHK   X 0 CHDIR, 1 MKDIR, 2 RMDIR; the path a string formula (a number
;           is Type mismatch, as NAMFIL's names are). CHDIR to "\", "." or ""
;           (the root, the only directory) is done; any other CHDIR and any
;           RMDIR are Path not found (76); MKDIR is Path/File access error
;           (75), as GW-BASIC gives them under MS-DOS.
;
; Their stubs are in the home block (p8/far4.s), as STMDSX's statements' are.
; DIRHK returns by RTS, or ends in an error.

.include "gwbasic.inc"

