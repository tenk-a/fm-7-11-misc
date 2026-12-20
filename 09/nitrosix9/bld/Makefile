# nitrosix9: make [all|progs|trees|testdisks]  (Linux / WSL; doc/build.md)

TOP := $(abspath $(dir $(abspath $(lastword $(MAKEFILE_LIST))))/..)
RETROROOT ?= $(abspath $(TOP)/../..)
RETROWSL ?= $(HOME)/proj/$(notdir $(RETROROOT))
NITROS9 ?= $(RETROWSL)/09/NitrOS9
NITROS9REV ?= HEAD
NITROS9PROG ?= $(abspath $(TOP)/../nitros9prog)
KKFEP ?= $(abspath $(TOP)/../kkfep)
KKDIC ?= $(RETROROOT)/tools/kkdic/bin
DICS := $(KKDIC)/TKKDIC.DIC $(KKDIC)/TKKD128.DIC $(KKDIC)/KKDIC.DIC $(KKDIC)/KKD128.DIC
D77IMG ?= $(RETROROOT)/tools/d77img/bin/d77img
AS63 ?= as63
BUILD ?= $(TOP)/build
BIN ?= $(TOP)/bin

export RETROROOT RETROWSL
unexport NITROS9DIR

ifeq ($(wildcard $(NITROS9)/defs/os9.d),)
$(error NitrOS-9 not found in $(NITROS9): set NITROS9)
endif

SRC := $(TOP)/src
UT := $(NITROS9PROG)/unixtools
UTBIN := $(BUILD)/unixtools
REV := $(if $(wildcard $(NITROS9)/.git),$(shell git -C $(NITROS9) rev-parse --short $(NITROS9REV)),copy)
BRANCH := $(if $(filter copy,$(REV)),,$(shell git -C $(NITROS9) branch --show-current))
NX := $(BUILD)/nitros9-$(REV)
OBJ := $(BUILD)/obj-$(REV)
DIR_nx11 := fm11
DIR_nx20 := fm7av
DIR_nxs1 := mbs1
DISKS := nx11 nx20 nxs1

include $(UT)/bld/cmds.mk
UTFILES := $(addprefix $(UTBIN)/,$(UTCMDS) $(notdir $(wildcard $(UT)/src/scripts/*))) \
	$(wildcard $(UT)/src/man/*)
AS9 = $(AS63) -8 -x=os9 -y -i$(NX)/defs -i$(UT)/src/cmds -l=$@.lst -o=$@ $< >$@.log 2>&1 || { cat $@.log; exit 1; }

.DELETE_ON_ERROR:
.PHONY: all progs trees testdisks images testimages

all: progs
	$(MAKE) images
trees: progs
	$(MAKE) $(foreach d,$(DISKS),$(BUILD)/$(d)mix.tree)
testdisks: progs
	$(MAKE) testimages
progs: $(NX)/ready $(KKFEP)/bin/tkkfep $(KKFEP)/bin/kkfep $(DICS) $(D77IMG)
	$(MAKE) -C $(UT)/bld NITROS9=$(NX) AS63=$(AS63) BIN=$(UTBIN) BUILD=$(BUILD)/unixtools-obj

$(KKFEP)/bin/tkkfep: $(wildcard $(KKFEP)/src/tkk*) | $(NX)/ready
	$(MAKE) -C $(KKFEP)/src NOS9=$(NX) ../bin/tkkfep
$(KKFEP)/bin/kkfep: $(wildcard $(KKFEP)/src/kk*) | $(NX)/ready
	$(MAKE) -C $(KKFEP)/src NOS9=$(NX) ../bin/kkfep

$(DICS):
	$(MAKE) -C $(KKDIC)/../src ../bin/$(notdir $@)

$(D77IMG):
	$(MAKE) -C $(RETROROOT)/tools/d77img/bld

images: $(foreach d,$(DISKS),$(BIN)/$(d)mix.d77)
testimages: $(foreach d,$(DISKS),$(BUILD)/$(d)test.d77)

$(NX)/ready:
	mkdir -p $(BUILD)
ifeq ($(REV),copy)
	cp -r $(NITROS9) $(NX)
else
	git clone -q --shared --no-checkout $(NITROS9) $(NX)
	git -C $(NX) checkout -q -B $(or $(BRANCH),nitrosix9) $(REV)
endif
	touch $@

$(OBJ)/sysgo: $(SRC)/sysgo/sysgo.asm $(UT)/src/cmds/unixtools.inc $(NX)/ready
	@mkdir -p $(OBJ)
	$(AS9)

DISKSRC := $(filter-out $(SRC)/sysgo/%,$(wildcard $(SRC)/*/*))

DISKVARS = NITROS9DIR=$(NX) NX9TOP=$(TOP) NX9OBJ=$(OBJ) NX9UT=$(UT) NX9UTBIN=$(UTBIN) \
	KKFEP=$(KKFEP) KKDIC=$(KKDIC) D77IMG=$(D77IMG)

# $(1): the disk (nx11), $(2): mix or test, $(3): the folder of the disk tree, $(4): the image
define diskrule
$(BUILD)/$(1)$(2).tree: $(UTFILES) $(OBJ)/sysgo $(DISKSRC) $(TOP)/bld/$(1).mak $(TOP)/bld/disk.mak \
		$(if $(filter test,$(2)),$(wildcard $(TOP)/tests/disk/*) | $(BUILD)/$(1)mix.tree)
	mkdir -p $(NX)/recipes/$(DIR_$(1))/$(1)
	for t in libs nx9tree; do $(MAKE) -C $(NX)/recipes/$(DIR_$(1))/$(1) -f $(TOP)/bld/$(1).mak \
		$(DISKVARS) \
		NX9TREE=$(3) TEST=$(if $(filter test,$(2)),1,0) $$$$t || exit 1; done
	touch $$@
$(4): $(BUILD)/$(1)$(2).tree $(if $(filter test,$(2)),| $(BIN)/$(1)mix.d77)
	mkdir -p $$(dir $$@)
	$(MAKE) -C $(NX)/recipes/$(DIR_$(1))/$(1) -f $(TOP)/bld/$(1).mak \
		$(DISKVARS) \
		NX9TREE=$(3) TEST=$(if $(filter test,$(2)),1,0) nx9
	cp -p $(NX)/recipes/$(DIR_$(1))/$(1)/$(1)$(2).d77 $$@
endef
$(foreach d,$(DISKS),$(eval $(call diskrule,$(d),mix,$(BIN)/$(d)mix,$(BIN)/$(d)mix.d77)))
$(foreach d,$(DISKS),$(eval $(call diskrule,$(d),test,$(BUILD)/$(d)test,$(BUILD)/$(d)test.d77)))
