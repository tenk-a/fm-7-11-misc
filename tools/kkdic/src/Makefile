# kkdic: make [all|dic|test|clean]   (output: ../bin, work: ../build)
CC      ?= cc
CFLAGS  ?= -std=c99 -Wall -Wextra -O2
PUBDIC  ?= ../thirdparty/canna/dic/ideo/pubdic
DICMAX  ?= 300000
BIN     := ../bin
COMMON  := kkdic.h kktab.c kkcode.c

all: $(BIN)/mkkkdic $(BIN)/kkref $(BIN)/tkkref $(BIN)/kkgen

$(BIN)/kkgen: kkgen.c tkk.c tkk.h kkeng.c kkeng.h $(COMMON)
	@mkdir -p $(BIN)
	$(CC) $(CFLAGS) -o $@ kkgen.c tkk.c kkeng.c kktab.c kkcode.c

$(BIN)/tkkref: kkref.c tkk.c tkk.h kkeng.h $(COMMON)
	@mkdir -p $(BIN)
	$(CC) $(CFLAGS) -DTKK -o $@ kkref.c tkk.c kktab.c kkcode.c

$(BIN)/mkkkdic: mkkkdic.c $(COMMON)
	@mkdir -p $(BIN)
	$(CC) $(CFLAGS) -o $@ mkkkdic.c kktab.c kkcode.c

$(BIN)/kkref: kkref.c kkeng.c kkeng.h $(COMMON)
	@mkdir -p $(BIN)
	$(CC) $(CFLAGS) -o $@ kkref.c kkeng.c kktab.c kkcode.c

dic: $(BIN)/KKDIC.DIC $(BIN)/KKD128.DIC $(BIN)/KKD96.DIC $(BIN)/KKD64.DIC $(BIN)/KKD32.DIC $(BIN)/KKDMAX.DIC \
     $(BIN)/TKKDIC.DIC $(BIN)/TKKD128.DIC $(BIN)/TKKD64.DIC $(BIN)/TKKD32.DIC $(BIN)/TKKDMAX.DIC
../build/kkadd.p: ../dic/kkadd.txt
	@mkdir -p ../build
	tr -d '\r' < $< | iconv -f UTF-8 -t EUC-JP > $@
DICSRC  := $(BIN)/mkkkdic $(wildcard $(PUBDIC)/*.p) ../build/kkadd.p Makefile
DICIN   := $(PUBDIC)/*.p ../build/kkadd.p
$(BIN)/KKDIC.DIC: $(DICSRC)
	$(BIN)/mkkkdic -m $(DICMAX) -o $@ $(DICIN)
	iconv -f EUC-JP -t CP932 $(PUBDIC)/COPYRIGHT | sed 's/$$/\r/' > $(BIN)/KKDIC.TXT
$(BIN)/KKD128.DIC: $(DICSRC)
	$(BIN)/mkkkdic -m 131072 -o $@ $(DICIN)
$(BIN)/KKD96.DIC: $(DICSRC)
	$(BIN)/mkkkdic -m 99328 -o $@ $(DICIN)
$(BIN)/KKD64.DIC: $(DICSRC)
	$(BIN)/mkkkdic -m 65536 -o $@ $(DICIN)
$(BIN)/KKD32.DIC: $(DICSRC)
	$(BIN)/mkkkdic -m 32768 -o $@ $(DICIN)
$(BIN)/KKDMAX.DIC: $(DICSRC)
	$(BIN)/mkkkdic -o $@ $(DICIN)
	iconv -f EUC-JP -t CP932 $(PUBDIC)/COPYRIGHT | sed 's/$$/\r/' > $(BIN)/KKDMAX.TXT
$(BIN)/TKKDIC.DIC: $(DICSRC)
	$(BIN)/mkkkdic -t -m $(DICMAX) -o $@ $(DICIN)
	iconv -f EUC-JP -t CP932 $(PUBDIC)/COPYRIGHT | sed 's/$$/\r/' > $(BIN)/TKKDIC.TXT
$(BIN)/TKKD128.DIC: $(DICSRC)
	$(BIN)/mkkkdic -t -m 131072 -o $@ $(DICIN)
$(BIN)/TKKD64.DIC: $(DICSRC)
	$(BIN)/mkkkdic -t -m 65536 -o $@ $(DICIN)
$(BIN)/TKKD32.DIC: $(DICSRC)
	$(BIN)/mkkkdic -t -m 32768 -o $@ $(DICIN)
$(BIN)/TKKDMAX.DIC: $(DICSRC)
	$(BIN)/mkkkdic -t -o $@ $(DICIN)

test: all dic
	sh tests/run.sh $(abspath $(BIN))

clean:
	rm -rf $(BIN) ../build
.PHONY: all dic test clean
