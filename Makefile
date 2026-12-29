# OOBASIC for OODOS 2.x on the OO-2. Needs oocc 1.0.0 (its ca65 and ld65) and Python 3. OOCC, which `make` and
# `make test816` need (set in the environment, or given to make), is oocc's directory, built: oodos's
# tools/toolchain/oocc.sh prints it. `make test-oo2` and `make ide` take oocc at oodos's pin, as oodos's tests do, if
# OOCC isn't set. `sh tools/check.sh` runs the tests with all of this found for it: oodos, oocc and the emulator, each
# at its pin, from the repositories beside this one's.
#
#   make                                      # BUILD/OOBASIC.816, and the check that it is native-mode code
#   make test816 EMU=<ooe-6502>/components    # the arithmetic and the test programs, on the emulator's 65816
#   make test-oo2 OODOS=<oodos> OOE_6502_BUILD=<an ooe-6502 build>    # the whole program, under OODOS on the emulated OO-2
#   make ide OODOS=<oodos>                    # BUILD/ide/BASIC.APP, the IDE (ide/), on D-Flat from oodos at OODOS_PIN
BUILD      ?= build
PYTHON      = python3 -I
SRC         = $(sort $(wildcard *.ASM))
HDR         = OOBASIC.INC tools/oodos/os.inc
# oocc's tools share cc65's names, so they are called by full path.
CA65        = $(OOCC)/bin/ca65 -g -I . -I tools/oodos
LD65        = $(OOCC)/bin/ld65
# OOCC goes down to the commands below only when it names something: an empty one would stand for none, and `make ide`
# would take a cl65 from PATH (cc65's, which has no OODOS) instead of the pin's oocc, which ide/ finds when none is given.
ifneq ($(strip $(OOCC)),)
export OOCC
else
unexport OOCC
endif

# The objects: each source's, and MACLNG.ASM's second copy, PLAY's (it says why).
OBJ         = $(SRC:%.ASM=$(BUILD)/%.o) $(BUILD)/MACLNGB.o
TOBJ        = $(SRC:%.ASM=$(BUILD)/test/%.o) $(BUILD)/test/MACLNGB.o $(BUILD)/test/harness.o

# A link: code bank A's base, code bank B's, the far RAM's, the workspace's end and its last byte. It writes NAME.a and
# NAME.b, the two code banks. A link that warns fails.
LINK        = $(LD65) -C OOBASIC.CFG -D BASEA=$(1) -D BASEB=$(2) -D BASEF=$(3) -D WSTOP=$(4) -D WSLAST=$(5)
QUIET       = 2>$@.ld; s=$$?; cat $@.ld >&2; [ $$s = 0 ] && [ ! -s $@.ld ]

all: $(BUILD)/OOBASIC.816

# Which oocc: with another, or over cc65's objects, everything is assembled again.
$(BUILD)/oocc.txt: FORCE
	@test -n "$(strip $(OOCC))" -a -x "$(OOCC)/bin/ld65" || \
	    { echo "OOCC names no built oocc: export OOCC=\$$(sh <oodos>/tools/toolchain/oocc.sh) (README.md, Building)" >&2; exit 1; }
	@mkdir -p $(@D)
	@echo '$(abspath $(OOCC))' | cmp -s - $@ || echo '$(abspath $(OOCC))' > $@
$(OBJ) $(TOBJ): $(BUILD)/oocc.txt

$(BUILD)/%.o: %.ASM $(HDR)
	@mkdir -p $(@D)
	$(CA65) $< -o $@
$(BUILD)/MACLNGB.o $(BUILD)/test/MACLNGB.o: MACLNG.ASM $(HDR)
	@mkdir -p $(@D)
	$(CA65) -D BANKB $< -o $@

# OOBASIC.816 (O816.CFG). ramimg.bin, the RAM's initial values, is the end of bank B (DATA's load copy) in oobasic.a's
# link, below. O816.CFG's link has the code in other banks: if DATA's bytes differ there, they hold a bank, which OODOS
# would have to relocate and can't, so it fails.
$(BUILD)/ramimg.o: $(BUILD)/oobasic.a
	n=$$(sed -n 's/^al \([0-9A-F]*\) \.__DATA_SIZE__$$/\1/p' $(BUILD)/oobasic.lbl) && test -n "$$n" && \
	    tail -c $$((0x$$n)) $(BUILD)/oobasic.b > $(BUILD)/ramimg.bin
	printf '.segment "RAMIMG"\n.incbin "ramimg.bin"\n' > $(BUILD)/ramimg.s
	$(CA65) $(BUILD)/ramimg.s -o $@
$(BUILD)/OOBASIC.816: $(OBJ) $(BUILD)/ramimg.o O816.CFG $(BUILD)/native.ok
	$(LD65) -C O816.CFG $(OBJ) $(BUILD)/ramimg.o -o $(BUILD)/link.816 -m $(BUILD)/link.map -Ln $(BUILD)/link.lbl $(QUIET)
	cmp $(BUILD)/link.816.ws $(BUILD)/ramimg.bin
	mv $(BUILD)/link.816 $@

# The native-mode check (tools/native.py), on the link and on two with one code bank a page higher.
$(BUILD)/oobasic.a:  BASES = 0x020000,0x030000
$(BUILD)/shifta.a:   BASES = 0x020100,0x030000
$(BUILD)/shiftb.a:   BASES = 0x020000,0x030100
comma       = ,
$(BUILD)/oobasic.a $(BUILD)/shifta.a $(BUILD)/shiftb.a: $(OBJ) OOBASIC.CFG
	$(call LINK,$(firstword $(subst $(comma), ,$(BASES))),$(lastword $(subst $(comma), ,$(BASES))),0x040000,0x10000,0xFFFF) \
	    $(OBJ) -o $(basename $@) -m $(basename $@).map -Ln $(basename $@).lbl $(QUIET)
$(BUILD)/native.ok: $(BUILD)/oobasic.a $(BUILD)/shifta.a $(BUILD)/shiftb.a tools/native.py
	$(PYTHON) tools/native.py $(BUILD)/oobasic $(BUILD)/shifta $(BUILD)/shiftb
	@touch $@

# The tests (test/README.md): the whole program with the test harness first, the top of the workspace left to the
# tests' data.
$(BUILD)/test/%.o: %.ASM $(HDR)
	@mkdir -p $(@D)
	$(CA65) -D TEST $< -o $@
$(BUILD)/test/harness.o: test/harness.s $(HDR)
	@mkdir -p $(@D)
	$(CA65) $< -o $@
$(BUILD)/test/oobasic.a: $(TOBJ) OOBASIC.CFG
	$(call LINK,0x020000,0x030000,0x040000,0xC000,0xCBF0) $(TOBJ) -o $(basename $@) \
	    -m $(basename $@).map -Ln $(basename $@).lbl $(QUIET)
# run816 is the emulator's 65816 at tools/ooe-6502.pin: a move of the pin makes it again.
$(BUILD)/run816: test/run816.cpp tools/ooe-6502.pin
	@test -f "$(EMU)/cpu65816/cpu65816.cpp" || \
	    { echo "EMU names no ooe-6502 components: EMU=<ooe-6502>/components, or sh tools/check.sh test816" >&2; exit 1; }
	@mkdir -p $(@D)
	$(CXX) -std=c++20 -O2 -Wall -Wextra -Wpedantic -Wshadow -Wconversion -Werror \
	    -I$(EMU)/cpu65816/include -I$(EMU)/bus/include $< $(EMU)/cpu65816/cpu65816.cpp -o $@
RUN         = --runner $(BUILD)/run816 --image $(BUILD)/test/oobasic
test816: $(BUILD)/test/oobasic.a $(BUILD)/run816
	$(PYTHON) test/check.py $(RUN) $(CHECK)
	$(PYTHON) test/programs.py $(RUN)
	$(PYTHON) test/entry.py $(RUN)
	$(PYTHON) test/test_ooap.py $(RUN)

# The tests under OODOS (test/oo2), on oodos's test rig: oodos at OODOS_PIN, the commit they are tested with, by git
# archive from OODOS, a checkout, whatever is checked out there. JOBS run at once; ONLY is ctest's -R, for some of them.
OODOS_PIN  ?= e39b9b592a96bb59eeade421ac226af774e844d3
JOBS       ?= $(shell echo $$((($$(nproc) + 1) / 2)))
ONLY       ?= ^ob_
OODOS_SRC   = $(abspath $(BUILD))/oodos-$(OODOS_PIN)
$(OODOS_SRC)/README.md:
	@test -n "$(OODOS)" || { echo "OODOS names no oodos repository: OODOS=<oodos>, or sh tools/check.sh" >&2; exit 1; }
	mkdir -p $(@D)
	git -c safe.directory='*' -C $(OODOS) archive --format=tar $(OODOS_PIN) | tar xf - -C $(@D)
test-oo2: $(OODOS_SRC)/README.md
	@test -n "$(OOE_6502_BUILD)" || { echo "test-oo2: OOE_6502_BUILD names no ooe-6502 build (test/README.md)" >&2; exit 1; }
	cmake -S $(OODOS_SRC)/test/oo2 -B $(OODOS_SRC)-build -Dooe-6502_DIR=$(OOE_6502_BUILD) -DOOBASIC_SRC=$(CURDIR) \
	    -DOODOS_OUTSIDE=$(CURDIR)/test/oo2/tests.cmake
	cmake --build $(OODOS_SRC)-build -j $(JOBS) --target ob_tests
	ctest --test-dir $(OODOS_SRC)-build -j $(JOBS) --no-tests=error --output-on-failure -R '$(ONLY)'

# The IDE, BASIC.APP (docs/basic-ide.md): ide/'s Makefile, given oodos's tree at OODOS_PIN (the tests' own) for
# D-Flat and os.lib.
ide: $(OODOS_SRC)/README.md
	$(MAKE) -C ide OODOS_SRC=$(OODOS_SRC) OUT=$(abspath $(BUILD))/ide

# By hand: answers to the OO-AP's test vectors, for its repository (test/README.md). OOAP: a checkout of it; OUT: a folder.
ooap-data: $(BUILD)/test/oobasic.a $(BUILD)/run816
	$(PYTHON) test/ooap_data.py $(RUN) --ooap $(OOAP) --out $(OUT)
	$(PYTHON) test/ooap_data.py --compare $(OUT) --ooap $(OOAP)

# By hand: the test programs on GW-BASIC 3.22 itself, from a disk image you have (test/oracle322/README.md).
GW322_SHA256 ?= 4cf39e357c6e4e3aec22fc308071a9ad1236081c2b3b39fe558301ae59c84860
oracle322:
	GW322_SHA256=$(GW322_SHA256) sh test/oracle322/run322.sh $(BUILD)/oracle322 $(NAMES)

FORCE:

.PHONY: all FORCE test816 test-oo2 ide ooap-data oracle322
