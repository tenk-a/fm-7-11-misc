# FM-11 (8088) stage 0, BIOS shim and DOS programs shared by the MS-DOS 4.0 and EDR-DOS ports.  WSL: nasm, g++ (as63 for gen09 and test/asm/*.s09)
NASM    ?= nasm
AS09    ?= as63
export PATH := $(HOME)/bin:$(PATH)
CXX     ?= g++
VRAMTOP ?= 640
CFG     ?= 2
MKFM    := cmds/mkfm11dos
SHIMSRC := src/fmbios.asm src/fmvram.asm src/fmems.asm src/fmkj.asm src/fmkjeng.inc src/fmxteng.inc src/fmstreng.inc \
           src/fmcon.asm src/fmmed.asm src/fmhdd.asm src/fmhdinit.asm src/fmkey.asm src/fmcp437.inc
DOSPROG := $(addprefix bin/dos/,FMDW.SYS FMANSI.SYS DWTIME.COM FM11MODE.COM FMNLS.SYS FMGX.COM FMHD.SYS FMHDFMT.STB)
TESTS   := $(basename $(notdir $(wildcard test/asm/*.asm)))
UFLAGS   = -DUNIFIED -DDEFCFG=$(CFG) -DVRAMTOP=$(VRAMTOP)

WCXX    ?= x86_64-w64-mingw32-g++
.PHONY: all u u512 u256 shim progs tools win cp437 gen09 clean
.DEFAULT_GOAL := all
all: u $(if $(filter 1,$(FM711MISC_EXPERIMENTAL)),u512 u256) progs tools $(MKFM)
u:    ; $(MAKE) shim NAME=unified CONFLAGS="$(UFLAGS) -DSEC1024"
u512: ; $(MAKE) shim NAME=unified-512 CONFLAGS="$(UFLAGS) -DSEC512"
u256: ; $(MAKE) shim NAME=unified-256 CONFLAGS="$(UFLAGS)"
progs: $(DOSPROG) bin/boot/edrboot.bin $(MKFM)
tools: $(addprefix bin/test/,$(addsuffix .COM,$(TESTS)))

ifdef NAME
shim: bin/$(NAME)/fmboot.bin bin/$(NAME)/fmbios.bin \
      $(if $(findstring UNIFIED,$(CONFLAGS)),bin/$(NAME)/fmboot2d.bin bin/$(NAME)/fmboothd.bin)
build/$(NAME)/flags: FORCE
	@mkdir -p build/$(NAME)
	@echo '$(CONFLAGS)' | cmp -s - $@ || echo '$(CONFLAGS)' > $@
build/$(NAME)/fmboot.bin: src/fmboot.asm build/$(NAME)/flags
	$(NASM) -f bin $(CONFLAGS) -o $@ $<
build/$(NAME)/fmboot2d.bin: src/fmboot.asm build/$(NAME)/flags
	$(NASM) -f bin $(CONFLAGS) -DBOOT2D -o $@ $<
build/$(NAME)/fmboothd.bin: src/fmboothd.asm build/$(NAME)/flags
	$(NASM) -f bin $(CONFLAGS) -o $@ $<
build/$(NAME)/fmbios.bin: $(SHIMSRC) build/$(NAME)/flags
	$(NASM) -f bin $(CONFLAGS) -o $@ $<
bin/$(NAME)/%.bin: build/$(NAME)/%.bin
	@mkdir -p bin/$(NAME)
	cp $< $@
else
shim: ; @echo "make shim NAME=dir CONFLAGS='...'  (or make u / u512 / u256)"; false
endif
.PHONY: FORCE

bin/dos/FMDW.SYS: src/fmdwsys.asm
	@mkdir -p bin/dos
	$(NASM) -f bin -o $@ $<
bin/dos/FMANSI.SYS: src/fmansi.asm
	@mkdir -p bin/dos
	$(NASM) -f bin -o $@ $<
bin/dos/DWTIME.COM: src/dwtime.asm
	@mkdir -p bin/dos
	$(NASM) -f bin -o $@ $<
bin/dos/FM11MODE.COM: src/fm11mode.asm
	@mkdir -p bin/dos
	$(NASM) -f bin -o $@ $<
bin/dos/FMNLS.SYS: src/fmnls.asm
	@mkdir -p bin/dos
	$(NASM) -f bin -o $@ $<
bin/dos/FMGX.COM: src/fmgx.asm src/fmgxeng.inc thirdparty/vgafont16/vgafont16.inc thirdparty/shinonome16/shnm16.inc
	@mkdir -p bin/dos
	$(NASM) -f bin -o $@ $<
bin/dos/FMHD.SYS: src/fmhdsys.asm src/fmmdc.inc
	@mkdir -p bin/dos
	$(NASM) -f bin -o $@ $<
bin/dos/FMHDFMT.STB: src/fmhdfmt.asm src/fmmdc.inc
	@mkdir -p bin/dos
	$(NASM) -f bin -o $@ $<
bin/boot/edrboot.bin: src/edrboot.asm
	@mkdir -p bin/boot
	$(NASM) -f bin -o $@ $<

$(MKFM): tools/mkfm11dos.cpp
	@mkdir -p cmds
	$(CXX) -O2 -std=c++17 -Wall -o $@ $<

win: $(MKFM).exe
$(MKFM).exe: tools/mkfm11dos.cpp
	@mkdir -p cmds
	$(WCXX) -O2 -std=c++17 -Wall -static -o $@ $<

bin/test/%.COM: test/asm/%.asm
	@mkdir -p bin/test build/test
	@if [ -f test/asm/$*.s09 ]; then $(AS09) -8 -o=build/test/$*.bin test/asm/$*.s09 >/dev/null; fi
	$(NASM) -f bin -I build/test/ -I test/asm/ -o $@ $<
bin/test/fmc.COM bin/test/FMC.COM: test/asm/fmc.asm
	@mkdir -p bin/test build/test
	iconv -f UTF-8 -t CP932 $< > build/test/fmc.sjis.asm
	$(NASM) -f bin -o $@ build/test/fmc.sjis.asm

cp437:
	@mkdir -p build
	$(CXX) -O2 -Wall -o build/gen_cp437 tools/gen_cp437.cpp
	build/gen_cp437 src/fmcp437.inc
gen09: ; mkdir -p build/work && sh tools/gen09.sh

clean:
	$(RM) -r build bin $(MKFM) $(MKFM).exe
