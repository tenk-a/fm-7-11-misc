# nitrosix9 for the FM-11, Level 2, a 2HD disk: run by bld/Makefile
SCF = scf scfm11k term_fm11 nil.dr nil.dd
include $(NITROS9DIR)/recipes/fm11/l2_2hd_dw/makefile

$(MODDIR)/dwset: $(NITROS9DIR)/level2/fm7av/cmds/dwset.asm | $(MODDIR)
	$(AS) $(AFLAGS) $< $(ASOUT)$@

$(MODDIR)/nil.dr: nzdrv.asm | $(MODDIR)
	$(AS) $(AFLAGS) -DNIL=1 $(ASOUT)$@ $<
$(MODDIR)/nil.dd: nzdesc.asm | $(MODDIR)
	$(AS) $(AFLAGS) -DNIL=1 $(ASOUT)$@ $<

# for the hard disk (src/fm11/install): the IPL, the kernel and the OS9Boot with /DD = /W0
NX9HDF = hd/ipl.hd hd/kernel.hd hd/os9boot.hd $(NX9TOP)/src/fm11/install
hd/ipl.hd: $(L1PD)/boot/ipl_hd.asm
	mkdir -p hd
	lwasm --format=raw -DL2=1 -o hd/ipl.bin $<
	dd if=hd/ipl.bin of=$@ bs=512 conv=sync 2>/dev/null
hd/kernel.hd: $(MODDIR)/$(REL) $(MODDIR)/boot_fm11d $(MODDIR)/krn
	mkdir -p hd
	dd if=$(MODDIR)/boot_fm11d of=hd/boot.pad bs=512 conv=sync 2>/dev/null
	$(MERGE) $(MODDIR)/$(REL) hd/boot.pad $(MODDIR)/krn > $@
NX9HDMODS = $(addprefix $(MODDIR)/,$(subst ddd0_fm11,ddw0_fm11,$(BOOTMODS)))
hd/os9boot.hd: $(NX9HDMODS)
	mkdir -p hd
	$(MERGE) $(NX9HDMODS) > $@

NX9MACH = nx11
NX9MACHNAME = the Fujitsu FM-11, 2HD
NX9FORMAT = $(FORMAT)
NX9EXTRA = ensuretm setime hdboot fminfo
NX9DIC = TKKDIC.DIC
NX9KKDIC = KKDIC.DIC
NX9HD = format /w0 l     the hard disk (it erases it), then\n/dd/HD/install   copies this system there: boot from it\n\n
NX9DW = RS-232C ch 0, the speed of the DIP switches (19200 bps)
NX9MACHJA = 富士通 FM-11 (2HD)
NX9HDJA = format /w0 l     ハードディスクを初期化する (中身は消える)\n/dd/HD/install   このシステムをそこへ写す: そこから起動できる\n\n
NX9DWJA = RS-232C ch 0、速さは DIP スイッチ (19200 bps)
NX9D77FLAGS = --name "FM-11 FDD"
include $(NX9TOP)/bld/disk.mak

$(NX9RAW): ipl.bin kernelfile $(NX9FS) $(FM11TOOLS)/mkdisk
	$(FM11TOOLS)/mkdisk $@ ipl.bin $(KERNELFILE) --fs $(NX9FS) $(MKDISKFLAGS)
