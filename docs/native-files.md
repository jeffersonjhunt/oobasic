# Files by OODOS's own calls: the plan

The interpreter's file code was written for the OO-1's CP/M-like system. It fills in an FCB, sets a record number in
it, and asks for 128 bytes by a function number. `OODOS.ASM` turns each of those into OODOS 2.x's calls on handles.
This change takes that middle layer out.

## The calls, and what each becomes

| Today | Becomes |
|---|---|
| F_OPEN, F_MAKE on an FCB; the name on the side | `FS_OPEN` of the path; the handle in the FDB, Microsoft's block for each file |
| F_READRAND: `FS_SEEK`, then `FS_READ` of 128 bytes | sequential: `FS_READ` at the handle's own position, 2 KB at a time. GET: one `FS_SEEK` to the record's byte, one `FS_READ` of the whole record |
| F_WRITERAND, likewise | sequential: `FS_WRITE`, 2 KB at a time. PUT: one seek, one write of the record |
| O_DMA's load and copy, O_PHYSADDR: LOAD, BLOAD, BSAVE | `FS_READ` or `FS_WRITE` straight to or from memory. SAVE the same |
| F_SIZE, and the count of the last record's bytes | `FS_INFO`'s length |
| F_ATTRIB at a close: the length trimmed | nothing: only the file's own bytes are written. APPEND: `FS_TRUNCATE` if the old end was past the new |
| F_CLOSE, and the handle hidden in the FCB | `FS_CLOSE`, as the FDB is freed |
| F_DELETE; DRV_GET, DRV_SET, DRV_ALLRESET; F_DMAOFF; F_ERRMODE; F_SFIRST | `FS_DELETE`; the rest did nothing and go |
| the two tables that make an OODOS error CP/M's and then GW-BASIC's | one table |

No OODOS call is missing, and nothing a BASIC program sees has to change.

## What stays

GIODSK's dispatch table and Microsoft's routine names; the FDB, each field at its place; the 128-byte buffer in it
(Microsoft's own, which LOC counts by, and VARPTR(#n) reaches). The 36 bytes of the FCB hold the handle, the file's
identity (for File already open) and the place in the 2 KB buffer.

## Memory

The 2 KB buffers, one a file, are in the far RAM, so BASIC loses nothing to them. The workspace gets smaller: the floor
of 60,000 bytes free stays, and the figure goes up a little.

## The risky spots

- **An output file's 2 KB wait in memory**, where 128 bytes did. A write costs OODOS about 0.16 s whatever its size, so
  this is most of the gain. To keep it out of sight, they are written before the program opens a file or lists them, asks
  LOF, or waits for a line or (INPUT$) a key, and at the prompt. On a volume nearly full, or a file open twice, nothing
  waits: each 128 bytes go at once, so Disk full comes where it does today.
- **The end of a file.** A text file's last part buffer is still filled with ^Zs, so EOF, LOC and GET past the end say
  what they say today.
- **APPEND** starts in the last 128 bytes, at a ^Z if there is one.
- **An error part way:** the handle must be closed whenever the FDB is freed, or OODOS keeps the file busy.
- **BLOAD and BSAVE of a screen page** reach the video card's memory directly.

## The steps

1. GIODSK on handles; 2. the 2 KB pieces; 3. the statements (FILES, KILL, the paths) out of `OODOS.ASM` to
Microsoft's files; 4. the console's and clock's numbers, if it stays simple.
