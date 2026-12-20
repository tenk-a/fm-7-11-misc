# unixtools: make [all]  (Linux / WSL; doc/build.md)

TOP := $(abspath $(dir $(abspath $(lastword $(MAKEFILE_LIST))))/..)
RETROROOT ?= $(abspath $(TOP)/../../..)
RETROWSL ?= $(HOME)/proj/$(notdir $(RETROROOT))
NITROS9 ?= $(RETROWSL)/09/NitrOS9
AS63 ?= as63
BUILD ?= $(TOP)/build
BIN ?= $(TOP)/bin

ifeq ($(wildcard $(NITROS9)/defs/os9.d),)
$(error NitrOS-9 not found in $(NITROS9): set NITROS9)
endif

SRC := $(TOP)/src
include $(TOP)/bld/cmds.mk
SCRIPTS := $(notdir $(wildcard $(SRC)/scripts/*))
COMMON := $(SRC)/cmds/unixtools.inc $(wildcard $(SRC)/cmds/lib/*.asm)
AS9 = $(AS63) -8 -x=os9 -y -i$(NITROS9)/defs -i$(SRC)/cmds -l=$(BUILD)/$(@F).lst -o=$@ $< \
	>$(BUILD)/$(@F).log 2>&1 || { cat $(BUILD)/$(@F).log; exit 1; }

.DELETE_ON_ERROR:
.PHONY: all

all: $(addprefix $(BIN)/,$(UTCMDS) $(SCRIPTS))

define cmdrule
$(BIN)/$(1): $(SRC)/cmds/$(1)/$(1).asm $(wildcard $(SRC)/cmds/$(1)/*.asm) $(COMMON)
	@mkdir -p $(BIN) $(BUILD)
	$$(AS9)
endef
$(foreach c,$(UTCMDS),$(eval $(call cmdrule,$(c))))

$(BIN)/whoami: $(SRC)/cmds/id/id.asm

$(BIN)/%: $(SRC)/scripts/%
	@mkdir -p $(BIN)
	cp $< $@
