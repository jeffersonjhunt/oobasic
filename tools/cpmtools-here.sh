#!/bin/sh
# What oodos's cpmtools container does, without Docker: for a gate job on the fleet's Actions runner, which has none
# (tools/builder/README.md). oodos's test rig, which `make test-oo2` builds on, makes its CP/M images by its
# tools/toolchain/build.sh, which calls `docker` three ways. tools/check.sh puts this on PATH under that name where
# there is no Docker, and never where there is one:
#
#   docker image inspect oodos-cpmtools:dev     is fsck.cpm made yet?
#   docker build -q -t oodos-cpmtools:dev CTX   fsck.cpm from Debian's cpmtools source (CPMTOOLS_SRC, default
#                                               /usr/src/cpmtools: the builder image's) with CTX's
#                                               cpmtools-fsck-stamps.patch, oodos's own at its pin, into this
#                                               file's folder, which is first on PATH
#   docker run ... oodos-cpmtools:dev sh -c CMD CMD run here, with a new folder for its /work; the tar on stdin and
#                                               the tar on stdout are build.sh's
#
# cpmtools and mtools are the machine's (the builder image's), where oodos's container has Debian's too. Anything
# else asked of it is refused: it is not Docker.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
for last; do :; done
case "${1:-} ${2:-}" in
"image inspect")
    [ -x "$here/fsck.cpm" ]
    ;;
"build -q")
    src=${CPMTOOLS_SRC:-/usr/src/cpmtools}
    [ -f "$src/fsck.cpm.c" ] || { echo "cpmtools-here.sh: no cpmtools source at $src (set CPMTOOLS_SRC)" >&2; exit 1; }
    w=$(mktemp -d)
    trap 'rm -rf "$w"' EXIT
    cp -R "$src/." "$w"
    (cd "$w" && patch -s -p1 < "$last/cpmtools-fsck-stamps.patch" && ./configure > configure.log 2>&1 \
        && make fsck.cpm > make.log 2>&1) || { tail -20 "$w/configure.log" "$w/make.log" >&2; exit 1; }
    install -m 755 "$w/fsck.cpm" "$here/fsck.cpm"
    ;;
"run --rm")
    w=$(mktemp -d)
    trap 'rm -rf "$w"' EXIT
    sh -c "$(printf '%s' "$last" | sed "s#/work#$w#g")"
    ;;
*)
    echo "cpmtools-here.sh: this stands in for oodos's cpmtools container only, not for Docker: $*" >&2
    exit 125
    ;;
esac
