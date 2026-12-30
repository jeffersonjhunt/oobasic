#!/bin/sh
# OOBASIC's check, the gate: the tests on this working tree, with what they need found for them. Exit 0 only if
# everything named passed.
#
# Usage: sh tools/check.sh [NAME...]
#   NAME...  what to run, by the tests' own names:
#              test816    `make test816`: the arithmetic and the test programs, on the emulator's 65816
#              test-oo2   `make test-oo2`: every suite under OODOS on the emulated OO-2
#              ob_console, ob_screen, ob_gfx, ob_dev, ob_ooap, ob_ide
#                         one of test-oo2's suites (test/README.md), in place of them all
#            None: everything, test816 and test-oo2. A name that is none of these is refused, and nothing is run.
#            test/test_gate.py, the runner's files held to their scaffold, is run every time: under a second.
#
# It needs no history and no other checkout, so it runs the same at a desk and in a job on the fleet's Actions
# runner, whose clone is one commit (tools/builder/README.md): there, whoever starts the run names what it tests.
#
# What it finds, each at a pin, cloned once per pin under $OOBASIC_CACHE (default ~/.cache/oobasic) from the
# repository of that name beside this one's: origin's address with the last part replaced, and where there is no
# origin (a job's clone has no remote) the job's own server and owner, GITHUB_SERVER_URL and GITHUB_REPOSITORY,
# which the runner gives every step.
#   oodos     at the Makefile's OODOS_PIN: its test rig, and its tools/toolchain/oocc.sh
#   oocc      at that oodos's OOCC_PIN: built by oocc.sh, which caches it under ~/.cache/oodos
#   ooe-6502  at tools/ooe-6502.pin's commit: its 65816 for test816; its test API, built once per pin, for test-oo2
#   oofs, ooap  at that oodos's pins, for its rig (test-oo2 only)
#
# Docker: oodos's rig makes its CP/M images by cpmtools in a container of its own, or, where OODOS_CPMTOOLS=here, with
# the machine's cpmtools (its tools/toolchain/build.sh). The builder image sets that: a job has no Docker.
#
# The caller's ONLY and OODOS_PIN are not taken: what runs is what is named here, at the Makefile's pin.
set -eu
unset ONLY OODOS_PIN
ROOT=$(cd "$(dirname "$0")/.." && pwd)
cd "$ROOT"

SUITES=$(sed -n -e 's/^ob_test(\([a-z0-9]*\).*/ob_\1/p' -e 's/^oo2_progtest(\(ob_[a-z0-9]*\) .*/\1/p' test/oo2/tests.cmake)
want816=0
wantoo2=0
only=
for n in "$@"; do
    case " test816 test-oo2 $(echo $SUITES) " in
    *" $n "*) ;;
    *) echo "tools/check.sh: no such test: $n (test816, test-oo2, or a suite of test-oo2's: $(echo $SUITES))" >&2
       exit 2 ;;
    esac
    case "$n" in
    test816) want816=1 ;;
    test-oo2) wantoo2=all ;;
    *) only="$only|$n"
       [ $wantoo2 = all ] || wantoo2=some ;;
    esac
done
if [ $# -eq 0 ]; then
    want816=1
    wantoo2=all
fi

echo "=== the runner's files (test/test_gate.py)"
python3 -I test/test_gate.py

# sibling NAME: where its repository is
sibling() {
    if o=$(git remote get-url origin 2>/dev/null); then
        echo "$o" | sed "s#/oobasic\(\.git\)*\$#/$1.git#"
    elif [ -n "${GITHUB_SERVER_URL:-}" ] && [ -n "${GITHUB_REPOSITORY:-}" ]; then
        echo "$GITHUB_SERVER_URL/${GITHUB_REPOSITORY%/*}/$1.git"
    else
        echo "tools/check.sh: no remote origin and no GITHUB_SERVER_URL and GITHUB_REPOSITORY (a job's):" \
             "nowhere to clone $1 from" >&2
        return 1
    fi
}
# fetched NAME PIN: its repository checked out at PIN, once per pin (and again if what is there is at another
# commit); prints the folder
CACHE=${OOBASIC_CACHE:-$HOME/.cache/oobasic}
fetched() {
    d=$CACHE/$1-$2
    if [ ! -f "$d/.fetched" ] || [ "$(git -C "$d" rev-parse HEAD 2>/dev/null)" != "$2" ]; then
        url=$(sibling "$1")
        rm -rf "$d"
        mkdir -p "$CACHE"
        echo "tools/check.sh: $1 $2 from $url" >&2
        git clone -q --no-checkout "$url" "$d" >&2
        git -C "$d" checkout -q "$2" >&2
        touch "$d/.fetched"
    fi
    echo "$d"
}
pin() { # pin FILE's first word, a whole commit id
    p=$(sed -n '1s/^\([0-9a-f]\{40\}\).*/\1/p' "$1")
    [ -n "$p" ] || { echo "tools/check.sh: no commit on $1's first line" >&2; return 1; }
    echo "$p"
}

OODOS_PIN=$(sed -n 's/^OODOS_PIN *?= *\([0-9a-f]\{40\}\)$/\1/p' Makefile)
[ -n "$OODOS_PIN" ] || { echo "tools/check.sh: no OODOS_PIN in the Makefile" >&2; exit 1; }
OODOS=$(fetched oodos "$OODOS_PIN")
OOCC_PIN=$(sed -n 's/^set(OOCC_PIN \([0-9a-f]\{40\}\))$/\1/p' "$OODOS/test/oo2/CMakeLists.txt")
OOFS_PIN=$(sed -n 's/^set(OOFS_PIN \([0-9a-f]\{40\}\))$/\1/p' "$OODOS/test/oo2/CMakeLists.txt")
[ -n "$OOCC_PIN" ] && [ -n "$OOFS_PIN" ] || { echo "tools/check.sh: no OOCC_PIN or OOFS_PIN in oodos $OODOS_PIN" >&2; exit 1; }
OOCC_REPO=$(fetched oocc "$OOCC_PIN")
export OOCC_REPO
echo "=== oocc $OOCC_PIN, oodos's pin (its tools/toolchain/oocc.sh: built once per pin)"
OOCC=$(sh "$OODOS/tools/toolchain/oocc.sh")
export OOCC
EMU=$(fetched ooe-6502 "$(pin tools/ooe-6502.pin)")

if [ $want816 = 1 ]; then
    echo "=== test816"
    s=$(date +%s)
    make test816 EMU="$EMU/components"
    echo "=== test816 passed: $(($(date +%s) - s)) s"
fi

if [ $wantoo2 != 0 ]; then
    OOFS_REPO=$(fetched oofs "$OOFS_PIN")
    OOAP_REPO=$(fetched ooap "$(pin "$OODOS/oodos2/ooap.pin")")
    export OOFS_REPO OOAP_REPO
    if [ ! -f "$EMU/.built" ]; then
        # a gate job has 12 cores while nproc says the host's 24: at most 12 workers
        jobs=$(nproc 2>/dev/null || echo 2); [ "$jobs" -gt 12 ] && jobs=12
        echo "=== ooe-6502's test API ($(pin tools/ooe-6502.pin))"
        cmake -S "$EMU" -B "$EMU/build" -DCMAKE_BUILD_TYPE=Release -DEMU_BUILD_TESTS=ON -DEMU_SANITIZE=OFF \
              -DEMU_COVERAGE=OFF > "$EMU/build.log" 2>&1 \
            && cmake --build "$EMU/build" --target emu_test_api -j"$jobs" >> "$EMU/build.log" 2>&1 \
            || { tail -30 "$EMU/build.log" >&2; exit 1; }
        touch "$EMU/.built"
    fi
    s=$(date +%s)
    if [ $wantoo2 = all ]; then
        echo "=== test-oo2"
        make test-oo2 OODOS="$OODOS" OODOS_PIN="$OODOS_PIN" OOE_6502_BUILD="$EMU/build"
    else
        echo "=== test-oo2: ${only#|}"
        make test-oo2 OODOS="$OODOS" OODOS_PIN="$OODOS_PIN" OOE_6502_BUILD="$EMU/build" ONLY="^(${only#|})"
    fi
    echo "=== test-oo2 passed: $(($(date +%s) - s)) s"
fi
echo "=== tools/check.sh: passed (${*:-everything})"
