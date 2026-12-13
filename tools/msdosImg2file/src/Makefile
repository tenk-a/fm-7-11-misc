# msdosImg2file: make [all|win|test|clean]   (output: ../bin, work: ../build)
CC       ?= cc
CFLAGS   ?= -std=c99 -Wall -Wextra -O2
WINCC    ?= x86_64-w64-mingw32-gcc
COMMON   := ../../common/src
BIN      := ../bin/msdosImg2file
FX       := ../build/fx

all: $(BIN)
$(BIN): msdosImg2file.c $(COMMON)/zipmem.h $(COMMON)/sjisname.h
	@mkdir -p ../bin
	$(CC) $(CFLAGS) -I$(COMMON) -o $@ $<

win: ../bin/msdosImg2file.exe
../bin/msdosImg2file.exe: msdosImg2file.c $(COMMON)/zipmem.h $(COMMON)/sjisname.h
	@mkdir -p ../bin
	$(WINCC) $(CFLAGS) -I$(COMMON) -o $@ $<

MKFX     := ../build/mkfixtures
H68FX    := ../build/mkh68fx

test: $(BIN) $(MKFX) $(H68FX)
	$(MKFX) $(FX)
	$(H68FX) $(FX)/h68
	sh tests/run.sh $(abspath $(BIN))

$(MKFX): tests/mkfixtures.c
	@mkdir -p ../build
	$(CC) $(CFLAGS) -o $@ $< -lz

$(H68FX): tests/mkh68fx.c
	@mkdir -p ../build
	$(CC) $(CFLAGS) -o $@ $<

clean:
	rm -rf ../bin ../build
.PHONY: all win test clean
