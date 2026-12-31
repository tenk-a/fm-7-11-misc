# dskcnv: make = the host, make win = the Windows exe (mingw-w64)
CXX ?= g++
CXXFLAGS ?= -O2
WINCXX ?= x86_64-w64-mingw32-g++
WINRES ?= x86_64-w64-mingw32-windres
SRC = main.cpp disk.cpp image.cpp inflate.cpp fs.cpp fs_fat.cpp fs_os9.cpp fs_flex.cpp fs_basic.cpp util.cpp
DEP = $(SRC) disk.h fs.h util.h
BIN = ../bin
FLAGS = -std=c++11 -Wall -Wextra

all: $(BIN)/dskcnv $(BIN)/dskcnv.ini
win: $(BIN)/dskcnv.exe $(BIN)/dskcnv.ini

$(BIN)/dskcnv.ini: dskcnv.ini
	mkdir -p $(BIN)
	cp -p dskcnv.ini $@

$(BIN)/dskcnv: $(DEP)
	mkdir -p $(BIN)
	$(CXX) $(CXXFLAGS) $(FLAGS) -o $@ $(SRC)

$(BIN)/dskcnv.exe: $(DEP) dskcnv.rc dskcnv.manifest
	mkdir -p $(BIN)
	mkdir -p ../build
	$(WINRES) -O coff -o ../build/dskcnv_res.o dskcnv.rc
	$(WINCXX) $(CXXFLAGS) $(FLAGS) -static -o $@ $(SRC) ../build/dskcnv_res.o

test: all
	mkdir -p ../build
	for m in dos human basic; do $(CC) -O1 -w -o ../build/mk$$m tests/mk$$m.c -lz || exit 1; done
	../build/mkdos ../build/dos
	../build/mkhuman ../build/dos/h68
	../build/mkbasic ../build/basic
	sh tests/dos.sh $(abspath $(BIN)/dskcnv)
	sh tests/basic.sh $(abspath $(BIN)/dskcnv)
	sh tests/new.sh $(abspath $(BIN)/dskcnv)

clean:
	rm -rf $(BIN) ../build
