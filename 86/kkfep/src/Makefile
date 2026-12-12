# kkfep: make [all|test|clean]  (WSL: nasm, cc; output: ../bin, work: ../build)
NASM    ?= nasm
KKDIC   := ../../../tools/kkdic
KKBIN   := $(KKDIC)/bin
BIN     := ../bin
BLD     := ../build
ENG     := kkeng.asm kkload.asm $(BLD)/kktab.inc

DICS    := KKDIC.DIC KKD128.DIC KKD96.DIC KKD64.DIC KKD32.DIC KKDMAX.DIC

all: $(BIN)/KKFEP.SYS $(BIN)/KKFEP.COM $(BIN)/KKFEP98.SYS $(BIN)/KKFEP98.COM $(BIN)/KKTEST.COM \
     $(BIN)/KKFEP.TXT $(addprefix $(BIN)/,$(DICS))

$(BIN)/KKFEP.TXT: ../LICENSE
	@mkdir -p $(BIN)
	sed 's/$$/\r/' $< > $@

$(KKBIN)/kkgen $(KKBIN)/kkref $(addprefix $(KKBIN)/,$(DICS)): FORCE
	$(MAKE) -C $(KKDIC)/src all dic

$(BLD)/kktab.inc: $(KKBIN)/kkgen
	@mkdir -p $(BLD)
	$(KKBIN)/kkgen > $@

$(BIN)/KKFEP.SYS: kkfep.asm kkdisk.asm $(ENG)
	@mkdir -p $(BIN)
	$(NASM) -f bin -I$(BLD)/ -o $@ kkfep.asm

$(BIN)/KKFEP.COM: kkfep.asm kkdisk.asm $(ENG)
	@mkdir -p $(BIN)
	$(NASM) -f bin -DCOM -I$(BLD)/ -o $@ kkfep.asm

$(BIN)/KKFEP98.SYS: kkfep.asm $(ENG)
	@mkdir -p $(BIN)
	$(NASM) -f bin -DPC98 -I$(BLD)/ -o $@ kkfep.asm

$(BIN)/KKFEP98.COM: kkfep.asm $(ENG)
	@mkdir -p $(BIN)
	$(NASM) -f bin -DPC98 -DCOM -I$(BLD)/ -o $@ kkfep.asm

$(BIN)/KKTEST.COM: kktest.asm $(ENG)
	@mkdir -p $(BIN)
	$(NASM) -f bin -I$(BLD)/ -o $@ kktest.asm

$(BIN)/KKDIC.DIC: $(KKBIN)/KKDIC.DIC
	@mkdir -p $(BIN)
	cp $< $@
	cp $(KKBIN)/KKDIC.TXT $(BIN)/KKDIC.TXT

$(BIN)/KKDMAX.DIC: $(KKBIN)/KKDMAX.DIC
	@mkdir -p $(BIN)
	cp $< $@
	cp $(KKBIN)/KKDMAX.TXT $(BIN)/KKDMAX.TXT

$(BIN)/KKD%.DIC: $(KKBIN)/KKD%.DIC
	@mkdir -p $(BIN)
	cp $< $@

test: all
	sh tests/run.sh

clean:
	rm -rf $(BIN) $(BLD)
.PHONY: all test clean FORCE
