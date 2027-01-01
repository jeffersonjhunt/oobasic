# The gate on the fleet's Actions runner: the runbook

This repository can run its gate as a job on the fleet's Actions runner: `sh tools/check.sh` on a fresh clone of
the dispatched commit, in the builder image this folder's Dockerfile describes, under the build host's gate lock.
The files were written by the sdlc skill's `forge.py gate init`; the workflow and its test are at gate scaffold 4.

**`AGENTS.md` names a run here as this repository's gate of record** (oobasic issue 49). There is no fallback gate:
the same command at a desk is a quick check, not the gate. "Moving the gate of record", below, is how that was done
and how it is undone.

Addresses and names are not written here: they are "the registry" and "the build host", and the fleet's
environment sheet has the values.

## What is here

| File | What |
|---|---|
| `tools/builder/Dockerfile` | the builder image: what the gate's command and the workflow's own steps need, nothing else. Its head says which step needs what |
| `.gitea/workflows/gate.yaml` | the workflow: on request only, two jobs, no `uses:`. The scaffold's text; not edited by hand |
| `test/test_gate.py` | holds the workflow to the scaffold's text, and the Dockerfile and this page to naming nothing private. `tools/check.sh` runs it first, every time. The workflow's second line names it: if it moves, that line moves with it |

- **`image`** runs in the fleet's tools image, with the build host's Docker socket (root on that host: the only
  place the workflow asks for it). It makes a tag from the Dockerfile's SHA-256, logs in to the registry with the
  push login and asks for `ci/oobasic-builder:<tag>` by pulling it. Only when the registry has none, it builds
  the image from the Dockerfile alone, on the registry's copy of its base, under the build host's gate lock, and
  pushes it.
- **`gate`** runs in that image, with no socket and no volume: nothing is kept from one run to the next. A fresh
  clone of exactly the dispatched commit; the wait for the build host's gate lock in the lock's own queue (30
  minutes at most); the command; and the mark `gate` on the commit, only for the default command (with or
  without args, below) and only when it ran to its end. Its container carries the six `gate.*` labels, which say on
  a build host whose job it is.

**Whoever can push a branch here and dispatch a run decides what the two jobs do on that branch:** the workflow
is read at the dispatched ref. In the `image` job that is the build host's Docker socket and the registry's push
login. A mark on a branch that changes the workflow or its test is read together with that change.

## The six settings

Two variables and four secrets, read by the workflow by name. **Four are the organization's, set once by an
owner; two are this repository's** (the owner, 2026-12-28):

| Setting | Kind | Set where | What it holds |
|---|---|---|---|
| `CI_REGISTRY` | variable | the organization, once | the registry as docker names it: host and port, no scheme, no path, no slash at the end |
| `CI_TOOLS_IMAGE` | variable | the organization, once | the full reference of the image the `image` job runs in, best with its digest |
| `CI_PULL_USER` | secret | the organization, once | the name of the registry account that may only pull from the project `ci` |
| `CI_PULL_TOKEN` | secret | the organization, once | that account's secret |
| `CI_PUSH_USER` | secret | **this repository** | the name of the registry account that may pull and push in `ci` |
| `CI_PUSH_TOKEN` | secret | **this repository** | that account's secret |

- **Why the push pair is not the organization's.** An organization's secret goes to every job of every
  repository of that owner, so whoever can push a workflow file to any of them can read it. An image's tag is
  only its Dockerfile's hash: whoever holds a push login could write a tag first, and a later gate would run in
  that image. So the push pair is set only on a repository that builds a builder image, as this one does.
- **A builder image's tag can be replaced.** In `ci`, a repository named `*-builder`, as this one's is, is the
  replaceable and pruned kind: a tag can be pushed again, and old tags are pruned. Only the hand-pushed images
  there (the tools image, a base) are written once. So a tag says which Dockerfile, not who pushed the image.
- **A repository's value overrides the organization's** of the same name. So a value set here by mistake hides
  the shared one: set only the push pair here.
- The agents' accounts are refused in both places: setting them is the owner's, or an agent's through the
  secrets procedure on the owner's word. Look before asking: when another project of the organization already
  gates on the runner, the four shared ones are there, and only the push pair is to set.
- `GITEA_TOKEN` is not one to set: the forge gives each job its own.

**The tools image** is the fleet's, not this repository's. It needs `sh` with `sha256sum`, `cut`, `mktemp`, `tr`,
`head`, `date`, `sed`; `git` with HTTPS; the `docker` command able to `login`, `pull`, `build` and `push` through
the host's socket (a build plugin in a system-wide plugin folder: the steps set `DOCKER_CONFIG` to a folder of
their own); `flock` with `-w`; and a user that may use the socket. It must be on every build host or pullable
with the pull login.

## This project's tools go in this project's Dockerfile

**A tool the gate's command needs is added to `tools/builder/Dockerfile`, by a pull request here.** Nothing is added to
the fleet's gate tool, to its image or to a build host for one project's needs, and such a need is not filed
against the fleet's repository: it is met in this file (the owner, 2026-12-28). No credential goes into the gate's
container.

**The base comes from the registry's own copy.** The Dockerfile's `ARG BASE=` line holds the public reference by
digest; the workflow's build gives `<the registry>/ci/<that text>` as `BASE`. There is no fall-back to Docker
Hub: when the base is not in `ci`, the build fails with the registry's words (`not found`). A base gets into `ci`
by the forge repository's `mirror-image.sh --base <the text after ARG BASE=>`, run by the CI coordinator: ask
for it, by that text, before the first run and before a pull request that moves the base to a new digest.

## The first run

1. **The Dockerfile holds what the command needs.** Add the packages, and try the command in the image on your
   own machine if you can build it there (the file builds as it is, from the public base).
2. **The base is in the registry's `ci`** (above), the four shared settings are the organization's, and the
   push pair is on this repository.
3. **The files are on a branch and pushed.** A run reads the workflow from the dispatched ref, so the first
   run can be on the branch of the pull request that adds these files: the workflow need not be on the default
   branch to be dispatched through the API, which is what `forge.py gate start` uses. (Read in Gitea's source;
   and seen on this forge with a workflow that differed between a branch and the default branch, the forge
   repository's Actions run 30. Only the web page's list of workflows to start by hand comes from the default
   branch.)
4. **Start it,** with the sdlc skill's `forge.py`, from a worktree at the commit to run:

       forge.py gate start oobasic --ref <branch> --sha "$(git rev-parse HEAD)"    # prints the run
       forge.py gate wait oobasic <run> --limit 1500        # 0 passed, 1 ended and did not pass, 4 still going
       forge.py gate show oobasic <run> --tail 80           # the run, its jobs and steps, the log's lines

   - The first run finds no image: the `image` job's log says `the registry gave no ci/oobasic-builder:<tag>`,
     waits for the build host's lock, builds and pushes. A build fetches the base from the registry's `ci` and
     the packages from Debian's snapshot archive; a host that does not reach the archive fails the build.
   - Then the `gate` job: `gate: <sha> checked out`, the command's output, `gate: exit <n>`, and in the last
     step `commit status '<state>' posted`.
   - A run can wait many minutes before its command starts: for a free runner, and then for the host's lock
     while a step has the host quiet ("A quiet host for a timed step", below). When the wait for the lock runs
     out, nothing was run and there is no mark: start it again.
5. **Start it once more on the same commit:** `the registry has ci/oobasic-builder:<tag> ... nothing is built`,
   and the `build` step is skipped. Any later change to the Dockerfile, a comment too, makes a new tag and one
   build.
6. `forge.py gate start ... --cmd '<another command>'` is a try: it runs, and posts no mark.

## The command in a job

A job's clone is one commit in a new repository: no remote, no other ref, no history; and the job is root, with no
Docker and no login of its own for the command.

- **The names** are the tests' own: `test816`, `test-oo2`, or a suite of test-oo2's (`ob_console`, `ob_screen`,
  `ob_gfx`, `ob_dev`, `ob_ooap`, `ob_ide`). None is everything. A name `tools/check.sh` does not know fails the
  run before anything is built.
- **The sibling repositories** (oodos, oocc, oofs, ooap and ooe-6502, each at a pin: `AGENTS.md` says which) are
  the same owner's on the job's own server: `tools/check.sh` takes the address from `GITHUB_SERVER_URL` and
  `GITHUB_REPOSITORY`, which the runner gives every step, when the clone has no `origin`. No address is written in
  this repository. They are read with no login, which works from inside the network; if that ever stops, the
  fetch fails and says so.
- **The server's certificate** is trusted through the build host's CA bundle, which the runner gives every job's
  container read-only at the usual path. Nothing turns verification off.
- **Nothing from outside the network** but the image's own packages, at its build.
- **No Docker:** oodos's test rig makes its CP/M images in a cpmtools container of its own at a desk (its
  `tools/toolchain/build.sh`). The image sets `OODOS_CPMTOOLS=here` and `CPMTOOLS_SRC`, so in a job the rig runs
  the same script with the image's cpmtools and mtools, and makes `fsck.cpm` from the image's copy of Debian's
  source with the patch the pinned oodos carries, as oodos's own builder image does.
- **Nothing is kept between runs:** oocc and ooe-6502's test API are built in every run (test816 needs oocc
  alone).

## Naming what a run tests

**Whoever starts a run picks what it tests, as at a desk, and passes it:**

    forge.py gate start oobasic --ref <branch> --sha "$(git rev-parse HEAD)" --args '<words>'

- The words are put after the default command: the job runs `sh tools/check.sh <words>`. It is still a gate
  run: it marks the commit, and the mark's description ends in `, args: <words>` (cut to 140 characters in
  all), so a reader sees what was run. `gate show` and `gate wait` give the words as `args`.
- With no `--args` the command decides by itself: normally, everything.
- **The job cannot work out "what changed", and need not.** Its clone is one commit: no history, no
  `origin/main`, no other branch. Work that out in your worktree, where the history is, and pass the result.
- The words are letters, digits, `. _ - / , = : +` and spaces. Anything else is refused, by `gate start` before
  the dispatch and again by the job (a run can be started from the web page): nothing runs, and there is no
  mark. `--args` with `--cmd` is refused the same way: a command of its own holds its own words.
- **A job runs as root, in a clone that is nothing but that commit.** A test that leans on what surrounds a
  desk's clone (a remote, `origin/main`, another worktree, a user that is not root) fails there: make it
  stand on the commit alone, or have the command step down from root.

## A quiet host for a timed step

**An ordinary gate shares its build host with one other job** (gate scaffold 4): its command holds the host's
gate lock shared, and so does a second job's, where the host's runner takes two jobs at a time. So **a timed
step must ask for a quiet host.** A benchmark or a profile that ran beside another job gives a number that
looks like any other and means nothing.

- **The whole run:** `--quiet-host`, the workflow's input `quiet`:

      forge.py gate start oobasic --ref <branch> --sha "$(git rev-parse HEAD)" --cmd '<the bench>' --quiet-host

  The command holds the lock exclusive: it waits until no job holds it (30 minutes at most), and no other job
  starts on that host until it has ended. With the default command it is still the gate and marks the commit.
  **A quiet host is not the whole host:** the quiet run's own job is capped like any other (below).
- **One step inside a command:** `/gate/gate-quiet CMD [ARG...]`, a script the runner mounts into every job.
  **On a runner from before the shared lock, `/gate/gate-quiet` is not there** and the command fails with
  `not found` (`--quiet-host` works on such a runner: the step holds the lock exclusive, and says so):

      /gate/gate-quiet make bench

  It gives up the job's shared hold, takes the lock exclusive, runs CMD, takes the shared hold back, and exits
  with CMD's status. What it says goes to stderr, each line starting `gate-quiet:`.
  - **Outside a gate job it refuses** (exit 2) and runs nothing: it never runs CMD without the lock. A command
    that also runs at a desk tests for `/gate/gate-quiet` first.
  - **Steps side by side in one job take turns** (`make -j`, a test runner's workers): the second waits for
    the first, and each has the host for the whole of its CMD.
  - Each wait is 30 minutes at most and comes out of the command's own time. A host that does not get quiet
    in that time: CMD is not run, exit 2.
- **Every job is capped at 12 cores and 14 GB**, a quiet one too, on a runner that has the shared lock (one
  from before it sets no cap). `nproc` in a job still says 24: a build that sizes itself by `nproc` starts 24
  workers for 12 cores' time, so give it at most 12 (`make -j12`).

## Moving the gate of record

A project's gate is what its instructions file says it is. Moving it here is the owner's decision, and one pull
request:

1. **One run here, on the pull request's final commit** (the default command, no `--cmd`), and it passes: the
   commit has the mark `gate`. A step that fails here and passes under the earlier gate is the finding: which
   step, in which image.
2. **The instructions file names the runner as the gate of record,** with how a run is started and followed
   (`forge.py gate start` and `gate wait`, and their exit codes), and that the mark `gate` on the commit is the
   record. There is no fallback: when the runner is out of reach, the gate waits for it, and the owner is
   told. Say there, too, what stays off the runner: a gate that needs a device or the screen, an Apple build.
   A measurement is a run with `--cmd`, which leaves no mark; a timed one adds `--quiet-host`.
3. **Both in the same pull request,** with the run quoted. The owner's merge is the decision.
   For this repository the move was accepted on one such run (oobasic issue 49); its number and commit are on
   the issue.

**The way back** is the same line changed back to the earlier gate, by a pull request. The workflow can stay: its
runs are tries again.

## Keeping it level with the scaffold

`forge.py gate init --check`, in this repository, compares the workflow and its test with the installed sdlc
skill's scaffold and changes nothing: current (exit 0), behind (exit 1: a newer scaffold is installed), or
hand-edited (exit 3: the text differs from this version's, or one of this project's own values is one `gate init`
would not write). The workflow's steps are the forge repository's and
are changed there first; a change arrives here as a new scaffold version, by a pull request that replaces the
workflow and the test. The Dockerfile and this page are the project's own from the first day.

**Moving to a newer scaffold** (`behind`): `gate init` never overwrites, so the two files are written in an
empty scratch repository and copied over. `--check` prints the `gate init` line with this repository's values:

    d=$(mktemp -d) && git init -q "$d" && (cd "$d" && <that line>)
    cp "$d/.gitea/workflows/gate.yaml" .gitea/workflows/gate.yaml && cp "$d/test/test_gate.py" test/test_gate.py
    git diff test/test_gate.py      # put the lines of "this project's own" back, then: forge.py gate init --check

One pull request, gated as any other. This page stays as it is: bring it level by hand where the new version
changed what it says (the scaffold's change log says what is new).

## Undoing it

1. the instructions file's gate line goes back to the earlier gate (the owner's decision);
2. cancel any run (`forge.py gate cancel oobasic <run>`);
3. remove the workflow by a pull request. That takes it off the web page's list; a branch that still has the
   file can still be dispatched through the API (the workflow is read from the dispatched ref) until the branch
   is gone or the push pair is;
4. the owner deletes this repository's push pair. The four shared settings are the organization's and stay;
5. the owner deletes the repository `ci/oobasic-builder` in the registry; on each build host, `docker image rm`
   of its tags. Nothing else of this workflow is on a host.
