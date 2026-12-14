# BASIC.APP, the OOBASIC IDE (docs/basic-ide.md): basic.c on oodos's D-Flat, built by oocc. OODOS_SRC is an oodos tree
# (the top Makefile's `make ide` gives the one at its OODOS_PIN); D-Flat and os.lib are built from it into OUT, nothing
# of it copied here. oocc is the one oodos's tools/toolchain/oocc.sh gives, unless OOCC names another build (an empty
# OOCC names none).
#
#   make OODOS_SRC=<oodos> OUT=<dir> [OOCC=<oocc's build>] [OSLIB=<os.lib>]   # OUT/BASIC.APP/, OUT/BASIC.map
#
# The bundle: COMMAND.816 (the program), BASIC.HLP (its help, from help.txt), LICENSE.TXT (oobasic's LICENSE) and DFLAT.TXT (D-Flat's NOTICE, then oodos's
# LICENSE, which the NOTICE names). The IDE writes RUN.BAS into it for each run.
#
# basic.c's code goes in CODE, beside the port's and fileopen.c's; renum.c's, its RENUM, and utils.c's, its Utilities,
# Upcase and Statistics, in CODE6, a bank of their own (called only through renum.h and utils.h: the large model's
# calls reach it there); D-Flat's own is in CODE2-CODE5 (D-Flat's Makefile). Its warnings fail the build, but pointer-sign's, which D-Flat's menu macros make.

OUT    ?= build
ifeq ($(strip $(OOCC)),)
OOCC   := $(shell sh $(OODOS_SRC)/tools/toolchain/oocc.sh)
endif
DFDIR   = $(OODOS_SRC)/oodos2/dflat
LIBOUT  = $(abspath $(OUT))/dflat
OSLIB  ?= $(LIBOUT)/os.lib
DFLAT   = $(LIBOUT)/dflat.lib
APP     = $(OUT)/BASIC.APP
CL65    = $(OOCC)/bin/cl65
CFLAGS  = -t oodos -O -DOODOS2 -I $(DFDIR) -I $(DFDIR)/port -I $(OODOS_SRC)/oodos2/include -W -pointer-sign

all: $(APP)/COMMAND.816 $(APP)/BASIC.HLP $(APP)/LICENSE.TXT $(APP)/DFLAT.TXT

check-src:
	@test -f "$(DFDIR)/dflat.h" || { echo "OODOS_SRC names no oodos tree with D-Flat (oodos2/dflat)" >&2; exit 1; }
	@test -x "$(CL65)" || { echo "no oocc: OOCC names no built oocc, and OODOS_SRC's tools/toolchain/oocc.sh gave" \
	    "none (it builds oocc from OOCC_REPO, default ~/workspace/oocc: set OOCC_REPO, or OOCC to a built oocc)" >&2; exit 1; }

# D-Flat's library (and os.lib, unless OSLIB names one), by its own Makefile, which knows when they are up to date.
$(DFLAT): check-src FORCE
	$(MAKE) -s -C $(DFDIR) OOCC=$(OOCC) OUT=$(LIBOUT) OSLIB=$(abspath $(OSLIB)) $(DFLAT) \
	    $(if $(filter $(LIBOUT)/os.lib,$(abspath $(OSLIB))),$(LIBOUT)/os.lib)

OBJS    = $(OUT)/basic.o $(OUT)/renum.o $(OUT)/utils.o

CODE_renum = --code-name CODE6
CODE_utils = --code-name CODE6

$(OUT)/%.o: %.c renum.h utils.h $(DFLAT)
	@mkdir -p $(OUT)
	$(CL65) $(CFLAGS) $(CODE_$*) -c -o $@ $< 2> $@.warn || { cat $@.warn; exit 1; }
	@if [ -s $@.warn ]; then cat $@.warn; rm -f $@; exit 1; fi

$(APP)/COMMAND.816: $(OBJS) $(DFLAT)
	@mkdir -p $(APP)
	$(CL65) -t oodos -m $(OUT)/BASIC.map -o $@ $(OBJS) $(DFLAT) $(abspath $(OSLIB))

# The help: help.txt checked and completed by help.py (against OOBASIC's own word and error tables and basic.c's
# menus and utils.c's dialog) into BASIC.TXT, which D-Flat's mkhelp.py, the pin's, makes into BASIC.HLP: its {} links
# made D-Flat's, its [=] words kept for HELP, the book named BASIC and starting at its contents. Made again when
# mkhelp.py changes too (a new pin's).
$(OUT)/BASIC.TXT: help.txt help.py ../IBMRES.ASM ../GWDATA.ASM basic.c utils.c
	@mkdir -p $(OUT)
	python3 -I help.py help.txt ../IBMRES.ASM ../GWDATA.ASM basic.c utils.c $@

$(APP)/BASIC.HLP: $(OUT)/BASIC.TXT $(DFDIR)/mkhelp.py | check-src
	@mkdir -p $(APP)
	python3 -I $(DFDIR)/mkhelp.py --book BASIC --start BASIC $< $@

$(APP)/LICENSE.TXT: ../LICENSE
	@mkdir -p $(APP)
	cp ../LICENSE $@

$(APP)/DFLAT.TXT: check-src
	@mkdir -p $(APP)
	{ cat $(DFDIR)/NOTICE; printf '\n\nThe LICENSE the NOTICE names (oodos'"'"'s)\n======================================\n\n'; \
	  cat $(OODOS_SRC)/LICENSE; } > $@.new && mv $@.new $@

FORCE:

.PHONY: all check-src FORCE
