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
- **Testing** is under its own heading, below.

## How work is run

- This repository follows the rules across the OOCS repositories in the oocs repository's `AGENTS.md`, and the
  **sdlc skill** (code-monkeys, 1.14.0 or later) with these settings:

  <!-- sdlc:begin -->
  tracker: gitea
  release.model: train
  roles.coordinator: claude-coord
  roles.builder: claude-builder
  skill.min_version: 1.14.0
  setup.roles: coordinated
  setup.hub: oocs
  setup.model: none
  setup.accepted: 2026-12-25
  <!-- sdlc:end -->

  `setup.hub: oocs`: what OOCS is, how its work reaches the owner and what it uses of the machine are in the
  oocs repository's `AGENTS.md`, and are not repeated here.

- **Work is tracked on the OOCS project board in Gitea:** each piece of work is an issue in the repository whose
  code it changes, a long design is a page in the oocs wiki, and the owner's decisions are quoted on the issue.
  `main` is protected: the owner merges pull requests.
- **This repository keeps what belongs with the code:** the code and its tests, the README and CHANGELOG, the
  guides and references, the specs and frozen interfaces, and this file.
- New issues use the templates in `.gitea/ISSUE_TEMPLATE/`.
- **The designs that left the tree** (2026-12-13), which the code's comments still cite by section, are on the
  GitHub mirror at the last commit that had them: [docs/basic-ide.md](https://github.com/jeffersonjhunt/oobasic/blob/a7a02532a908b2e610ba6e0638a73d294c2d1a44/docs/basic-ide.md),
  [docs/basic-ide-2.8.md](https://github.com/jeffersonjhunt/oobasic/blob/7147dde800498453bd9087fbb72cc81f0ac6b750/docs/basic-ide-2.8.md) and
  [docs/native-files.md](https://github.com/jeffersonjhunt/oobasic/blob/d2783b543a751e73c2109b1519f1b59bed12007f/docs/native-files.md); oodos's `hw/future/` plans the tests cite
  (`gwbasic2.md`, `undo.md`, `dflat.md`), at [oodos's last commit that had them](https://github.com/jeffersonjhunt/oodos/tree/95825e29242bea3655b0fb0892f8e4cfeeef03b0/hw/future).

## Testing: in proportion to the change

- While building, only what the change touches.
- **The gate, once, at a branch's end:** `sh tools/check.sh`, which runs `make test816` and `make test-oo2`
  ([test/README.md](test/README.md)) with oodos, oocc and the emulator found for them, each at its pin. It takes
  the tests' names: `test816`, `test-oo2`, or a suite of test-oo2's (`ob_console`, `ob_screen`, `ob_gfx`, `ob_dev`,
  `ob_ooap`, `ob_ide`); none is everything; a name it does not know is refused and nothing runs. Name what the
  branch's changes touch; nothing for a change to words.
- **The gate of record is a run on the fleet's Actions runner** (oobasic issue 49): that command on a fresh clone
  of the pushed commit, in this repository's own builder image ([tools/builder/](tools/builder/README.md): its
  Dockerfile is where a tool the gate needs goes), on a build host. **The job does not work out what changed;
  whoever starts the run names what it tests** (the owner, 2026-12-28). On the pushed commit, with the sdlc
  skill's `forge.py`:

      forge.py gate start oobasic --ref BRANCH --sha "$(git rev-parse HEAD)" --args "NAME..."    # prints the run
      forge.py gate wait oobasic RUN --limit 1500     # 0 passed, 1 ended and did not pass, 4 still going: wait again

  `--args` is what follows `sh tools/check.sh` in the job; with no `--args`, everything runs. **No `--args`, the
  whole gate, for:** a move of any pin (`OODOS_PIN`, `tools/ooe-6502.pin`); a change to the gate's own files
  (`tools/check.sh`, the Makefile, the workflow, `tools/builder/Dockerfile`, `test/oo2/tests.cmake`); and a change
  to the interpreter's `*.ASM`, which every suite runs. When unsure, no `--args`. The mark `gate` on the commit,
  with the names in it, and the run's page are the record. A run can wait many minutes for the build
  host's lock before it starts.
  - **Everything the gate has runs in a job.** A job has no Docker, and oodos's test rig makes its CP/M images in
    a container at a desk: in a job, the builder image sets `OODOS_CPMTOOLS=here`, and the rig makes them with the
    image's cpmtools.
  - **Not run in a job, and no part of the gate:** what is run by hand and uses Docker, `tools/oracle.sh`
    (PC-BASIC's output for a test program, when one changes) and `make oracle322` (GW-BASIC 3.22, from a disk
    image you have); and `make ooap-data`. They stay at a desk.
  - **If the runner is out of reach, tell the owner.** There is no fallback gate. The same command at a desk
    (which needs Docker, or cpmtools with `OODOS_CPMTOOLS=here` and `CPMTOOLS_SRC`, oodos's
    `tools/toolchain/build.sh`) is a quick check, not the gate.
  - **A gate shares its build host with one other job** (gate scaffold 4). oobasic has no timed run today (its
    cycle counts are the emulator's, not wall time); one that measures wall time asks for a quiet host:
    `--quiet-host` on the run, or `/gate/gate-quiet` around the step (`tools/builder/README.md`).
- **The pins.** oodos is at the Makefile's `OODOS_PIN`, and oocc, oofs and ooap at the commits that oodos names.
  The emulator, ooe-6502, is at the commit on the first line of `tools/ooe-6502.pin`: to move it, put a commit of
  ooe-6502's `main` there and run the gate, everything, in the same pull request.
- No test that only records a size or a count.
- **What the gate takes today:** 9 minutes, the median of its 5 recent passing runs in the gate logs on 2026-12-25
  (7 to 14, lock waits included). Reported, not pinned.
