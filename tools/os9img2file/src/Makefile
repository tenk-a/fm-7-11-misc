# os9img2file: make [all|win|clean]   (the source is Shift-JIS; gcc/clang/MSVC read it as is)
# output: ../bin, work: ../build (the source includes "../common/zipmem.h" and sjisname.h, staged under build/inc)
CC     ?= cc
WINCC  ?= x86_64-w64-mingw32-gcc
COMMON := ../../common/src/zipmem.h ../../common/src/sjisname.h
INC    := ../build/inc
all: ../bin/os9img2file
../bin/os9img2file: os9img2file.c $(COMMON)
	@mkdir -p ../bin $(INC)/os9 $(INC)/common
	cp $(COMMON) $(INC)/common/
	$(CC) -std=gnu99 -O2 -w -I$(INC)/os9 -o $@ os9img2file.c
win: ../bin/os9img2file.exe
../bin/os9img2file.exe: os9img2file.c $(COMMON)
	@mkdir -p ../bin $(INC)/os9 $(INC)/common
	cp $(COMMON) $(INC)/common/
	$(WINCC) -std=gnu99 -O2 -w -I$(INC)/os9 -o $@ os9img2file.c
clean:
	rm -rf ../bin ../build
.PHONY: all win clean
