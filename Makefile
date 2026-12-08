# OOBASIC for OODOS 2.x on the OO-2. Needs cc65 2.19 (ca65, ld65) and Python 3.
#
#   make                                      # BUILD/OOBASIC.816, and the check that it is native-mode code
#   make test816 EMU=<ooe-6502>/components    # the arithmetic and the test programs, on the emulator's 65816
#   make test-oo2 OODOS=<oodos> OOE_6502_BUILD=<an ooe-6502 build>    # the whole program, under OODOS on the emulated OO-2
BUILD      ?= build
EMU        ?= ../ooe-6502/components
PYTHON      = python3 -I
SRC         = $(sort $(wildcard *.ASM))
HDR         = OOBASIC.INC tools/oodos/os.inc
CA65        = ca65 -g -I . -I tools/oodos

# The objects: each source's, and MACLNG.ASM's second copy, PLAY's (it says why).
OBJ         = $(SRC:%.ASM=$(BUILD)/%.o) $(BUILD)/MACLNGB.o
TOBJ        = $(SRC:%.ASM=$(BUILD)/test/%.o) $(BUILD)/test/MACLNGB.o $(BUILD)/test/harness.o

# A link: code bank A's base, code bank B's, the far RAM's, the workspace's end and its last byte. It writes NAME.a and
# NAME.b, the two code banks. A link that warns fails.
LINK        = ld65 -C OOBASIC.CFG -D BASEA=$(1) -D BASEB=$(2) -D BASEF=$(3) -D WSTOP=$(4) -D WSLAST=$(5)
QUIET       = 2>$@.ld; s=$$?; cat $@.ld >&2; [ $$s = 0 ] && [ ! -s $@.ld ]

all: $(BUILD)/OOBASIC.816

$(BUILD)/%.o: %.ASM $(HDR)
	@mkdir -p $(@D)
	$(CA65) $< -o $@
$(BUILD)/OEMSCN.o $(BUILD)/test/OEMSCN.o: VGA8X16.BIN
$(BUILD)/MACLNGB.o $(BUILD)/test/MACLNGB.o: MACLNG.ASM $(HDR)
	@mkdir -p $(@D)
	$(CA65) -D BANKB $< -o $@

# OOBASIC.816. mk816.py links it at seven sets of bases to find what OODOS must relocate. --stack: BASIC keeps S in its
# top page, and OODOS's calls and interrupts push below a deep S, so two pages.
$(BUILD)/OOBASIC.816: $(OBJ) OOBASIC.CFG tools/oodos/mk816.py $(BUILD)/native.ok
	$(PYTHON) tools/oodos/mk816.py -o $@ --seg a=code,align=bank --seg b=code,align=bank --seg f=bss,bss=__FARRAM_SIZE__ \
	    --link '$(call LINK,{a},{b},{f},0x10000,0xFFFF) $(OBJ) -o {dir}/oobasic -Ln {dir}/oobasic.lbl' \
	    --file '{dir}/oobasic.{seg}' --syms '{dir}/oobasic.lbl' --entry START --dbr a --stack 512 --dp 256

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
$(BUILD)/run816: test/run816.cpp
	@mkdir -p $(@D)
	$(CXX) -std=c++20 -O2 -Wall -Wextra -Wpedantic -Wshadow -Wconversion -Werror \
	    -I$(EMU)/cpu65816/include -I$(EMU)/bus/include $< $(EMU)/cpu65816/cpu65816.cpp -o $@
RUN         = --runner $(BUILD)/run816 --image $(BUILD)/test/oobasic
test816: $(BUILD)/test/oobasic.a $(BUILD)/run816
	$(PYTHON) test/check.py $(RUN) $(CHECK)
	$(PYTHON) test/programs.py $(RUN)
	$(PYTHON) test/test_ooap.py $(RUN)

# The tests under OODOS (test/oo2), on oodos's test rig: oodos at OODOS_PIN, the commit they are tested with, by git
# archive from OODOS, a checkout, whatever is checked out there. JOBS run at once; ONLY is ctest's -R, for some of them.
OODOS      ?= ../oodos
OODOS_PIN  ?= 8029a99b0b9814687c6a024a46f9597677a0aab5
JOBS       ?= $(shell echo $$((($$(nproc) + 1) / 2)))
ONLY       ?= ^ob_
OODOS_SRC   = $(abspath $(BUILD))/oodos-$(OODOS_PIN)
$(OODOS_SRC)/README.md:
	mkdir -p $(@D)
	git -c safe.directory='*' -C $(OODOS) archive --format=tar $(OODOS_PIN) | tar xf - -C $(@D)
test-oo2: $(OODOS_SRC)/README.md
	@test -n "$(OOE_6502_BUILD)" || { echo "test-oo2: OOE_6502_BUILD names no ooe-6502 build (test/README.md)" >&2; exit 1; }
	cmake -S $(OODOS_SRC)/test/oo2 -B $(OODOS_SRC)-build -Dooe-6502_DIR=$(OOE_6502_BUILD) -DOOBASIC_SRC=$(CURDIR) \
	    -DOODOS_OUTSIDE=$(CURDIR)/test/oo2/tests.cmake
	cmake --build $(OODOS_SRC)-build -j $(JOBS) --target ob_tests
	ctest --test-dir $(OODOS_SRC)-build -j $(JOBS) --no-tests=error --output-on-failure -R '$(ONLY)'

# By hand: answers to the OO-AP's test vectors, for its repository (test/README.md). OOAP: a checkout of it; OUT: a folder.
ooap-data: $(BUILD)/test/oobasic.a $(BUILD)/run816
	$(PYTHON) test/ooap_data.py $(RUN) --ooap $(OOAP) --out $(OUT)
	$(PYTHON) test/ooap_data.py --compare $(OUT) --ooap $(OOAP)

# By hand: the test programs on GW-BASIC 3.22 itself, from a disk image you have (test/oracle322/README.md).
GW322_SHA256 ?= 4cf39e357c6e4e3aec22fc308071a9ad1236081c2b3b39fe558301ae59c84860
oracle322:
	GW322_SHA256=$(GW322_SHA256) sh test/oracle322/run322.sh $(BUILD)/oracle322 $(NAMES)

.PHONY: all test816 test-oo2 ooap-data oracle322
