# Working on OOBASIC

Read [README.md](README.md) and [NOTICE.md](NOTICE.md) first.

- **Keep the attributions.** A file derived from Microsoft's source keeps its "Derived from Microsoft GW-BASIC" lines
  and Microsoft's copyright; a new file made from one gets them. Never remove `LICENSE` or `NOTICE.md`.
- **No other third-party text or code:** nothing copied or closely paraphrased from the IBM or Microsoft manuals,
  and nothing from PC-BASIC or a GW-BASIC disk.
- **Where code goes:** a routine of Microsoft's in the file Microsoft has it in; the OO-2's own in the `OEM` files. No
  new folders. A comment marked "OO-2" says where ours differs from Microsoft's. Keep comments about the code, not
  about how it came to be.
- **The 65816:** [OOBASIC.INC](OOBASIC.INC)'s start says how the registers, zero page and banks are used,
  [FARCALL.ASM](FARCALL.ASM) how one code bank calls the other. `tools/native.py`, which `make` runs, catches the usual
  mistakes.
- **What it should do:** Microsoft's source, and IBM's BASIC 3.0 manual where it speaks. Where the source and PC-BASIC
  differ, the source wins, with one exception, by the owner's decision of 2026-12-10: CRUNCH keeps the character after
  GO SUB and GO  TO (the source passes over it, so GO SUB10 was GOSUB 0), as released GW-BASIC does, as PC-BASIC
  models it. Dropping a typed character helps nobody. GWMAIN.ASM's GPUTRS is marked OO-2. And the start-up switches
  start with `-`, never `/` (`-S:n`, not the source's `/S:n`), by OODOS's rule that `/` starts a path (the owner,
  2026-12-10; OODOS 2.7 removed its `/` switches). GWINIT.ASM's ISSWT and SCANSW are marked OO-2. And a line put in
  (typed, or read from a text file by LOAD, MERGE or RUN) numbered past the program's last goes at its end without
  FNDLIN's search from the first line, which made loading a text file take time growing with the square of its lines
  (the owner's third exception to the source, 2026-12-11): the program built is byte for byte the source's.
  GWMAIN.ASM's FNDEND is marked OO-2.
- **OODOS takes OOBASIC at a pin,** `OOBASIC_PIN` in oodos's `test/oo2/CMakeLists.txt`: a change reaches its card when
  the pin moves there.
- **The OO-1's version is finished,** at the tag `oobasic-1.0`. Its tag never moves.
- **Testing, in proportion to the change:** while building, only what the change touches; the whole test once, at a
  branch's end (`make test816` and `make test-oo2`: [test/README.md](test/README.md)); nothing for a change to words. No test that only records a size or a count.

## Where work is tracked

- **Plans, designs, decisions and the backlog live in Gitea, not in this repository.** Each piece of work is an
  issue in the repository whose code it changes, on the OOCS project board, with its scope, who it's assigned to,
  what it waits on (its dependencies) and its milestone. A long design is a page in the oocs wiki, linked from its
  issue. The owner's decisions are recorded in the issue, quoted, with the date. Finished plans are listed in the
  wiki's archive index; git history keeps them.
- **This repository keeps what belongs with the code:** the code and its tests, the README and CHANGELOG, the
  guides and references, the specs and frozen interfaces, and this file.
- **A branch names its issue** (`feat/123-short-name`), and its pull request says `Closes #123`. `main` is
  protected: the owner merges pull requests, as merge commits, and is the only one who pushes to it.
- New issues use the templates in `.gitea/ISSUE_TEMPLATE/`.
