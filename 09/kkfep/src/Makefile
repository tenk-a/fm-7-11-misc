# kkfep: make [all|clean]  (Linux / WSL; output: ../bin, work: ../build; ../doc/build.md)
KKDIC   := ../../../tools/kkdic
KKBIN   := $(KKDIC)/bin
BIN     := ../bin
BLD     := ../build
AS      := $(BLD)/as63

RETROROOT ?= $(abspath $(CURDIR)/../../..)
RETROWSL ?= $(HOME)/proj/$(notdir $(RETROROOT))
NOS9    ?= $(firstword $(wildcard $(RETROWSL)/09/NitrOS9/defs/..) $(RETROROOT)/09/NitrOS9)
AS63SRC ?= $(firstword $(wildcard $(RETROROOT)/thirdparty/as63/src) $(HOME)/proj/as63/src)
LWASM   := lwasm --no-warn=ifp1 --format=os9 --pragma=pcaspcr,nosymbolcase,condundefzero,dollarnotlocal,noforwardrefmax \
           --includedir=$(NOS9)/level2/fm11 --includedir=$(NOS9)/defs

all: $(BIN)/kkfep $(BIN)/tkkfep

$(AS): $(wildcard $(AS63SRC)/*.c $(AS63SRC)/*.h)
	@mkdir -p $(BLD)
	cc -DNDEBUG -O2 -o $@ $(filter %.c,$^)

$(KKBIN)/kkgen: FORCE
	$(MAKE) -C $(KKDIC)/src all

$(BLD)/kktab.inc: $(KKBIN)/kkgen
	@mkdir -p $(BLD)
	$(KKBIN)/kkgen -6809 > $@

$(BIN)/kkeng.bin: kkeng.asm kkdat.inc $(BLD)/kktab.inc | $(AS)
	@mkdir -p $(BIN)
	$(AS) -8 -i$(BLD) -l=$(BLD)/kkeng.lst -o=$@ kkeng.asm > $(BLD)/kkeng.log || (cat $(BLD)/kkeng.log; rm -f $@; false)

$(BIN)/kkfep: kkfep.asm kkdat.inc $(BIN)/kkeng.bin
	$(LWASM) --includedir=$(BIN) --list=$(BLD)/kkfep.lst -o $@ kkfep.asm

$(BLD)/tkktab.inc: $(KKBIN)/kkgen
	@mkdir -p $(BLD)
	$(KKBIN)/kkgen -tkk > $@

$(BIN)/tkk.bin: tkk.asm tkkdat.inc $(BLD)/tkktab.inc | $(AS)
	@mkdir -p $(BIN)
	$(AS) -8 -i$(BLD) -l=$(BLD)/tkk.lst -o=$@ tkk.asm > $(BLD)/tkk.log || (cat $(BLD)/tkk.log; rm -f $@; false)

$(BIN)/tkkfep: tkkfep.asm tkkdat.inc $(BIN)/tkk.bin
	$(LWASM) --includedir=$(BIN) --list=$(BLD)/tkkfep.lst -o $@ tkkfep.asm

-include test.mak

clean:
	rm -rf $(BIN) $(BLD)
.PHONY: all clean FORCE
