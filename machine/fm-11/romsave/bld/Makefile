# ROM savers for the FM-11 (targets: dos ipl6809 flex nitros9 test clean)

R        := $(abspath $(dir $(lastword $(MAKEFILE_LIST)))/..)
S        := $(R)/src
BIN      := $(R)/bin
B        := $(R)/build

RETROROOT ?= $(abspath $(R)/../../..)
RETROWSL  ?= $(HOME)/proj/$(notdir $(RETROROOT))
FLEX     ?= $(RETROWSL)/09/flex
NITROS9  ?= $(RETROWSL)/09/NitrOS9

FLEXDSK  := $(FLEX)/tools/flexdsk
FLEXBIN  := $(FLEX)/tools/flexbin
AS63SRC  ?= $(firstword $(wildcard $(RETROROOT)/thirdparty/as63/src $(HOME)/proj/as63/src))
AS63     := $(B)/tools/as63

.PHONY: all dos ipl6809 flex nitros9 test tools clean
all: dos ipl6809 flex nitros9

tools: $(B)/tools/mkromdisk $(B)/tools/mkprobe86 $(B)/tools/mkromdisk6809
$(B)/tools/%: $(S)/dos/%.c
	@mkdir -p $(B)/tools
	cc -O2 -o $@ $<
$(B)/tools/mkromdisk6809: $(S)/ipl6809/mkromdisk6809.c
	@mkdir -p $(B)/tools
	cc -O2 -o $@ $<

dos: $(BIN)/dos/SAVESUB.COM $(BIN)/dos/SAVEBIOS.COM $(BIN)/dos/RS232T.COM $(BIN)/dos/romdisk.2hd $(BIN)/dos/romdisk.d77
$(BIN)/dos/%.COM: $(S)/dos/%.ASM
	@mkdir -p $(BIN)/dos
	nasm -f bin -o $@ $<
$(B)/dos/romdisk.bin: $(S)/dos/romdisk.asm
	@mkdir -p $(B)/dos
	nasm -f bin -DSUB_LBA=21 -DBIOS_LBA=101 -o $@ $<
$(BIN)/dos/romdisk.2hd: $(B)/dos/romdisk.bin $(B)/tools/mkromdisk
	@mkdir -p $(BIN)/dos
	$(B)/tools/mkromdisk build $@ $<
$(BIN)/dos/romdisk.d77: $(BIN)/dos/romdisk.2hd $(B)/tools/mkromdisk
	$(B)/tools/mkromdisk d77 $< $@

$(AS63): $(wildcard $(AS63SRC)/*.c $(AS63SRC)/*.h)
	@mkdir -p $(B)/tools
	cc -DNDEBUG -O2 -o $@ $(filter %.c,$^)

ipl6809: $(BIN)/ipl6809/romdisk6809.2hd $(BIN)/ipl6809/romdisk6809.d77 $(BIN)/ipl6809/rs232test.2hd $(BIN)/ipl6809/rs232test.d77
$(B)/ipl6809/romdisk6809.bin: $(S)/ipl6809/romdisk6809.asm $(S)/ipl6809/stage1.inc $(S)/ipl6809/sub.inc $(AS63)
	@mkdir -p $(B)/ipl6809
	$(AS63) -8 -i=$(S)/ipl6809 -d=SUB_LBA=21 -d=BOOT_LBA=101 -l=$(B)/ipl6809/romdisk6809.lst -o=$@ $<
$(BIN)/ipl6809/romdisk6809.2hd: $(B)/ipl6809/romdisk6809.bin $(B)/tools/mkromdisk6809
	@mkdir -p $(BIN)/ipl6809
	$(B)/tools/mkromdisk6809 build $@ $<
$(BIN)/ipl6809/romdisk6809.d77: $(BIN)/ipl6809/romdisk6809.2hd $(B)/tools/mkromdisk6809
	$(B)/tools/mkromdisk6809 d77 $< $@

$(B)/ipl6809/rs232test.bin: $(S)/ipl6809/rs232test.asm $(S)/ipl6809/stage1.inc $(S)/ipl6809/sub.inc $(AS63)
	@mkdir -p $(B)/ipl6809
	$(AS63) -8 -i=$(S)/ipl6809 -l=$(B)/ipl6809/rs232test.lst -o=$@ $<
$(BIN)/ipl6809/rs232test.2hd: $(B)/ipl6809/rs232test.bin $(B)/tools/mkromdisk6809
	@mkdir -p $(BIN)/ipl6809
	$(B)/tools/mkromdisk6809 build $@ $<
$(BIN)/ipl6809/rs232test.d77: $(BIN)/ipl6809/rs232test.2hd $(B)/tools/mkromdisk6809
	$(B)/tools/mkromdisk6809 d77 $< $@

test: $(B)/tools/test_dos $(BIN)/dos/SAVESUB.COM $(BIN)/dos/SAVEBIOS.COM
	$(B)/tools/test_dos $(BIN)/dos $(SUBROM)
$(B)/tools/test_dos: $(S)/dos/test_dos.c
	@mkdir -p $(B)/tools
	cc -O2 -o $@ $< -lunicorn

$(FLEXDSK) $(FLEXBIN):
	$(MAKE) -C $(FLEX)/tools $(notdir $@)

flex: $(BIN)/SAVEROM.CMD $(BIN)/flex-fm11-saverom.2d
$(B)/flex/SAVEROM.BIN: $(S)/flex/SAVEROM.TXT $(AS63)
	@mkdir -p $(B)/flex
	$(AS63) -8 -x=flex -l=$(B)/flex/SAVEROM.lst -o=$@ $< >/dev/null
$(BIN)/SAVEROM.CMD: $(B)/flex/SAVEROM.BIN
	@mkdir -p $(BIN)
	cp $< $@
$(BIN)/flex-fm11-saverom.2d: $(BIN)/SAVEROM.CMD $(FLEX)/FM11/build/flex-fm11.2d $(FLEXDSK)
	cp $(FLEX)/FM11/build/flex-fm11.2d $@
	$(FLEXDSK) put $@ $(BIN)/SAVEROM.CMD > /dev/null

nitros9: $(BIN)/saverom
$(BIN)/saverom: $(S)/nitros9/saverom.asm $(AS63)
	@mkdir -p $(BIN) $(B)/nitros9
	$(AS63) -9 -x=os9 -i=$(NITROS9)/defs -d=fm11=1 -d=NOS9VER=0 -d=NOS9MAJ=0 -d=NOS9MIN=0 \
	  -i=$(NITROS9)/level1/fm11 -i=$(NITROS9)/level1/modules/kernel -i=$(NITROS9)/level1/fm11/modules \
	  -i=$(NITROS9)/level1/modules -l=$(B)/nitros9/saverom.lst -o=$@ $< >/dev/null

clean:
	rm -rf $(B) $(BIN)
