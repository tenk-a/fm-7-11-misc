# nitrosix9 for the FM77AV20 and later, Level 2, a 2DD disk: run by bld/Makefile
BOOTMEDIA = 2dd
TESTCMDS =
KANJI = 1
override SCF = scf.mn scfm7k.dr term_fm7k.dd sc8251.dr t1_fm7.dd scfm7prt.dr p_fm7.dd nil.dr nil.dd $(DWV)
include $(NITROS9DIR)/recipes/fm7av/l2dw_2dd/makefile
include $(NITROS9DIR)/recipes/fm7av/kanji.mak.inc

libs: defsfile
defsfile: $(NITROS9DIR)/recipes/fm7av/ni20base/defsfile
	cp $< $@

NX9MACH = nx20
NX9MACHNAME = the Fujitsu FM77AV20/AV40/AV40EX/AV40SX, 2DD
NX9FORMAT = -t$(VOLCYLS) -ds -st16 -sz16 -i1
NX9EXTRA = fminfo
NX9DIC = TKKD128.DIC
NX9KKDIC = KKD128.DIC
NX9DW = the RS-232C at $$FD06, 9600 bps
NX9MACHJA = 富士通 FM77AV20/AV40/AV40EX/AV40SX (2DD)
NX9DWJA = $$FD06 の RS-232C、9600 bps
NX9D77FLAGS = --name NITROSIX9 --interleave $(INTERLEAVE)
include $(NX9TOP)/bld/disk.mak

$(NX9RAW): ipl.bin kernelfile $(NX9FS) $(MKDISK)
	$(MKDISK) $@ ipl.bin $(KERNELFILE) --fs $(NX9FS) --cyls $(CYLS) --l2
