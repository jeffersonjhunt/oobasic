# GW-BASIC for OODOS 2.x on the OO-2. Needs cc65 (ca65, ld65, od65) and Python 3.
#
#   make                                      # BUILD/GWBASIC.816, and its checks
#   make test816 EMU=<ooe-6502>/components    # the arithmetic and the test programs, on the emulator's 65816
BUILD      ?= build
PYTHON      = python3 -I
AFLAGS      = -g -I . -I $(BUILD) -I oodos/include
BLOCKS      = p1 p2 p3 p4 p5 p6 p7 p8
RES_SRC     = $(sort $(wildcard res/*.s))
INCS        = gwbasic.inc oodos/include/oodos.inc oodos/include/biosfn.inc $(BUILD)/entries.inc $(BUILD)/homent.inc $(sort $(wildcard p5/*.inc p6/*.inc))
EMU        ?= ../ooe-6502/components
CHECK      ?=

# A link that warns fails.
LD65 = @echo ld65 $(1); ld65 $(1) 2>$(2).ld; s=$$?; cat $(2).ld >&2; [ $$s = 0 ] && [ ! -s $(2).ld ]

all: gw816

$(BUILD):
	mkdir -p $@

$(BUILD)/entries.inc: $(sort $(wildcard p[1-8]/*.s)) tools/gwgen.py | $(BUILD)
	$(PYTHON) tools/gwgen.py $(BUILD) $(BLOCKS)
$(BUILD)/homent.inc: $(BUILD)/entries.inc

# --- OODOS 2.x's GW-BASIC (hw/future/gwbasic2.md; stage GW1) ------------------------------------------------------
#
# The same sources assembled with -D CPU816 (gwbasic.inc, "OODOS 2.x: the 65816 build") into $(B8): code bank A
# (the resident core, P1-P4, P8, 816/start.s, 816/bdos.s, 816/dos.s, 816/scrram.s, 816/main.s and 816/devram.s)
# and code bank B (P5-P7, 816/binit.s, 816/synchb.s, 816/scr.s, 816/gfx.s, 816/snd.s and 816/sio.s; GW5 dropped P7's
# OOLIB modules, mu.s and physof.s, for 816/snd.s on the sound group), each one link (816a.cfg,
# 816b.cfg), the far calls across by thunks (tools/gw816.py); GWBASIC.816 is the two (GW2, below). `make` builds
# them and runs
# their gates, beside 1.x's: tools/native.py (the native-mode check, on each bank and on the bank linked a page
# higher), the size gate (gw816.py size: at least GW816_MIN free for BASIC, the owner's floor of 60,000,
# no warning line), and the translation ledger against the two links' labels.
#
#   make test816 EMU=<ooe-6502>/components   # T1: BUILD/816/flat, check.py and programs.py on test/run816.cpp,
#                                            # ooe-6502's 65816 core
B8         = $(BUILD)/816
AFLAGS816  = $(AFLAGS)
GW816_MIN ?= 60000
BASEA       = 0x020000
BASEB       = 0x030000
BASEF       = 0x040000
SHIFTA      = 0x020100
SHIFTB      = 0x030100
A816_SRC    = $(RES_SRC) $(sort $(wildcard p1/*.s p2/*.s p3/*.s p4/*.s p8/*.s)) 816/start.s 816/bdos.s 816/dos.s 816/scrram.s 816/main.s \
              816/devram.s
B816_SRC    = $(sort $(wildcard p5/*.s p6/*.s p7/*.s)) 816/binit.s 816/synchb.s 816/scr.s 816/gfx.s 816/snd.s 816/sio.s
A816_OBJ    = $(A816_SRC:%.s=$(B8)/%.o)
B816_OBJ    = $(B816_SRC:%.s=$(B8)/%.o)
B816_LIB    =
INCS816     = $(INCS) $(BUILD)/os2.inc

# OODOS 2.x's names (oodos2/include/os.inc) for the 2.x OEM layer (816/), less the one 1.x's oodos.inc has too.
$(BUILD)/os2.inc: oodos/include/os.inc | $(BUILD)
	grep -v '^IN_FLUSH ' $< > $@

$(B8)/res/%.o: res/%.s $(INCS816)
	@mkdir -p $(dir $@)
	ca65 $(AFLAGS816) $< -o $@
$(B8)/816/%.o: 816/%.s $(INCS816)
	@mkdir -p $(dir $@)
	ca65 $(AFLAGS816) $< -o $@
define BLK816
$(B8)/$(1)/%.o: $(1)/%.s $(INCS816)
	@mkdir -p $$(dir $$@)
	ca65 $$(AFLAGS816) -D BLOCK_$(1) $(if $(filter p8,$(1)),,-D NOHOME) $$< -o $$@
endef
$(foreach b,$(BLOCKS),$(eval $(call BLK816,$(b))))
$(B8)/lib/%.o: oodos/lib/%.s $(sort $(wildcard oodos/lib/*.inc)) oodos/include/oodos.inc oodos/include/biosfn.inc oodos/include/oolib.inc
	@mkdir -p $(dir $@)
	ca65 $(AFLAGS816) -I oodos/lib $< -o $@

# A pair of links (LINKS816: the directory, bank A's objects, bank B's, WSTOP, TPATOP): bank A's and B's, and each
# a page higher for native.py (gwa1, gwb1). The thunks first: bank B's table from bank A's imports (tb), bank A's
# from bank B's imports and a first link of bank A (ta), then bank B's stubs from bank A's link (asym). Bank B's
# RAM follows bank A's (WSB, from bank A's map).
LINK816 = $(call LD65,-C $(1) -D WSTOP=$(4) -D TPATOP=$(5) $(6) $(2) -o $(3) -m $(3:.bin=.map) -Ln $(3:.bin=.lbl),$(3))
define LINKS816
$(1)/gen/tbsym.s $(1)/gen/thunkb.s: $(2) tools/gw816.py
	@mkdir -p $(1)/gen
	$$(PYTHON) tools/gw816.py tb --bbase $$(BASEB) --a $(2) -o $(1)/gen
$(1)/a0.bin: $(2) $(1)/gen/tbsym.o 816a.cfg
	$$(call LINK816,816a.cfg,$(2) $(1)/gen/tbsym.o,$$@,$(4),$(5),-D BASEA=$$(BASEA) -D BASEF=$$(BASEF))
$(1)/gen/thunka.s: $(1)/a0.bin $(3) tools/gw816.py
	$$(PYTHON) tools/gw816.py ta --map $(1)/a0.map --lbl $(1)/a0.lbl --a $(2) --b $(3) -o $(1)/gen
$(1)/gwa.bin $(1)/gwa1.bin: $(1)/%.bin: $(2) $(1)/gen/tbsym.o $(1)/gen/thunka.o 816a.cfg
	$$(call LINK816,816a.cfg,$(2) $(1)/gen/tbsym.o $(1)/gen/thunka.o,$$@,$(4),$(5),-D BASEA=$$(if $$(filter gwa1,$$*),$$(SHIFTA),$$(BASEA)) -D BASEF=$$(BASEF))
$(1)/gen/asym.s: $(1)/gwa.bin $(1)/gen/thunka.o $(3) tools/gw816.py
	$$(PYTHON) tools/gw816.py asym --map $(1)/gwa.map --lbl $(1)/gwa.lbl --a $(2) $(1)/gen/thunka.o --b $(3) -o $(1)/gen
$(1)/gwb.bin $(1)/gwb1.bin: $(1)/%.bin: $(1)/gen/thunkb.o $(3) $(1)/gen/asym.o $(1)/gwa.bin 816b.cfg
	$$(call LINK816,816b.cfg,$(1)/gen/thunkb.o $(3) $(1)/gen/asym.o,$$@,$(4),$(5),-D BASEB=$$(if $$(filter gwb1,$$*),$$(SHIFTB),$$(BASEB)) -D WSB=$$$$($$(PYTHON) tools/gw816.py wsend --map $(1)/gwa.map))
$(1)/gen/%.o: $(1)/gen/%.s
	ca65 $$(AFLAGS816) $$< -o $$@
endef
$(eval $(call LINKS816,$(B8),$(A816_OBJ),$(B816_OBJ) $(B816_LIB),0x10000,0xFFFF))

$(B8)/native.ok: $(B8)/gwa.bin $(B8)/gwa1.bin $(B8)/gwb.bin $(B8)/gwb1.bin tools/native.py
	$(PYTHON) tools/native.py --bank A=$(B8)/gwa.bin,$(B8)/gwa.map,$(B8)/gwa.lbl,$(B8)/gwa1.bin \
	    --bank B=$(B8)/gwb.bin,$(B8)/gwb.map,$(B8)/gwb.lbl,$(B8)/gwb1.bin > $@.out || { cat $@.out; exit 1; }
	@grep "^native.py" $@.out; mv $@.out $@
$(B8)/size.ok: $(B8)/gwa.bin $(B8)/gwb.bin tools/gw816.py
	$(PYTHON) tools/gw816.py size --map $(B8)/gwa.map --map $(B8)/gwb.map --min $(GW816_MIN) --free $(B8)/free.txt
	@touch $@
gw816: $(B8)/native.ok $(B8)/size.ok $(BUILD)/GWBASIC.816

# GWBASIC.816 (stage GW2): the two code banks as the format's two code segments, each on a bank's start, and the OEM
# layer's far RAM (816a.cfg's FAR) a bss segment, made by
# tools/mk816.py, which links them as it needs them (at its bases, a page and a bank higher) by this Makefile again:
# GWLINK the link's directory, BASEA, BASEB and BASEF its bases, the whole chain above (LINKS816) for it. The workspace is
# MEM_ALLOC's (816/main.s). GW816_STACK: the stack's bytes (the plan's section 2, "Bank 0"), from the depth measured
# (test/oo2's test_oo2_gwbasic.cpp, T2 and the full workspace: 54 bytes at most, GW2): GW-BASIC keeps S in its top
# page (TXSS; GETSTK's Out of memory below $40 of it), and OS_CALL's entry and an interrupt push below a deep S, so two
# pages, its own and one under it.
GW816_STACK ?= 512
ifdef GWLINK
$(eval $(call LINKS816,$(GWLINK),$(A816_OBJ),$(B816_OBJ) $(B816_LIB),0x10000,0xFFFF))
endif
$(BUILD)/GWBASIC.816: $(A816_OBJ) $(B816_OBJ) $(B816_LIB) 816a.cfg 816b.cfg tools/gw816.py oodos/tools/mk816.py Makefile
	$(PYTHON) oodos/tools/mk816.py -o $@ --seg a=code,align=bank --seg b=code,align=bank --seg f=bss,bss=__FARRAM_SIZE__ \
	    --link '$(MAKE) -s --no-print-directory -C $(CURDIR) BUILD=$(abspath $(BUILD)) GWLINK={dir} BASEA={a} BASEB={b} BASEF={f} {dir}/gwb.bin' \
	    --file '{dir}/gw{seg}.bin' --syms '{dir}/gwa.lbl' --entry GW2GO --dbr a --stack $(GW816_STACK) --dp 256

# The test image: the whole program assembled with -D TEST, the test harness first in bank A, the workspace's top
# left to the test's data (test/run816.cpp).
F8          = $(B8)/flat
FA816_SRC   = test/harness.s $(A816_SRC)
FB816_SRC   = $(B816_SRC)
FA816_OBJ   = $(FA816_SRC:%.s=$(F8)/%.o)
FB816_OBJ   = $(FB816_SRC:%.s=$(F8)/%.o)
$(F8)/%.o: %.s $(INCS816)
	@mkdir -p $(dir $@)
	ca65 $(AFLAGS816) -D TEST -D BLOCK_$(firstword $(subst /, ,$<)) $< -o $@
$(eval $(call LINKS816,$(F8),$(FA816_OBJ),$(FB816_OBJ),0xC000,0xCBF0))
$(F8)/flat.bin: $(F8)/gwa.bin $(F8)/gwb.bin tools/gw816.py
	$(PYTHON) tools/gw816.py join --a $(F8)/gwa.bin --b $(F8)/gwb.bin -o $@
	cat $(F8)/gwa.map $(F8)/gwb.map > $(F8)/flat.map
	cat $(F8)/gwa.lbl $(F8)/gwb.lbl > $(F8)/flat.lbl
$(BUILD)/run816: test/run816.cpp | $(BUILD)
	$(CXX) -std=c++20 -O2 -Wall -Wextra -Wpedantic -Wshadow -Wconversion -Werror \
	    -I$(EMU)/cpu65816/include -I$(EMU)/bus/include test/run816.cpp $(EMU)/cpu65816/cpu65816.cpp -o $@

test816: $(F8)/flat.bin $(BUILD)/run816
	$(PYTHON) test/check.py --runner $(BUILD)/run816 --image $(F8)/flat.bin $(CHECK)
	$(PYTHON) test/programs.py --runner $(BUILD)/run816 --image $(F8)/flat.bin

# --- GW-BASIC 3.22's oracle (hw/future/gwbasic2.md, T4; stage GW1b) ------------------------------------------------
#
# By hand, never a gate: the disk image is the owner's, outside the repositories, its path given by GW322_IMAGE
# (unset: skipped). GW322_SHA256 is the sha256 the image must have, taken before and after the run.
#   make oracle322 GW322_IMAGE=<the image>   # BUILD/oracle322/report.txt
GW322_SHA256 ?= 4cf39e357c6e4e3aec22fc308071a9ad1236081c2b3b39fe558301ae59c84860
oracle322:
	GW322_SHA256=$(GW322_SHA256) sh test/oracle322/run322.sh $(BUILD)/oracle322 $(NAMES)

.PHONY: all gw816 test816 oracle322
