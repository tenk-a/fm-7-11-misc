# basicImg2file: make [all|win|test|clean]   (output: ../bin, work: ../build)
CC       ?= cc
CFLAGS   ?= -std=c99 -Wall -Wextra -O2
WINCC    ?= x86_64-w64-mingw32-gcc
COMMON   := ../../common/src
BIN      := ../bin/basicImg2file
FX       := ../build/fx
MKFX     := ../build/mkfixtures

all: $(BIN)
$(BIN): basicImg2file.c $(COMMON)/zipmem.h $(COMMON)/sjisname.h
	@mkdir -p ../bin
	$(CC) $(CFLAGS) -I$(COMMON) -o $@ $<

win: $(BIN).exe
$(BIN).exe: basicImg2file.c $(COMMON)/zipmem.h $(COMMON)/sjisname.h
	@mkdir -p ../bin
	$(WINCC) $(CFLAGS) -I$(COMMON) -o $@ $<

test: $(BIN) $(MKFX)
	$(MKFX) $(FX)
	sh tests/run.sh $(abspath $(BIN))

$(MKFX): tests/mkfixtures.c
	@mkdir -p ../build
	$(CC) $(CFLAGS) -o $@ $<

clean:
	rm -rf ../bin ../build
.PHONY: all win test clean
