# nitrosix9 for the MB-S1 with the OS-9 card, Level 2, a 2HD disk: run by bld/Makefile
LEVEL = 2
MEDIA = 2HD
RECIPE = nxs1
RBF = rbf rbmbs1 rbmbs1b ddd0_mbs1 d0_mbs1 d1_mbs1 d2_mbs1 d3_mbs1 rbdw dwio_mbs1 x0_dw x1_dw
DWV = scdwv n_dwv n1_dwv n2_dwv n3_dwv n4_dwv n5_dwv n6_dwv
BOOTMODS_EXTRA = nil.dr nil.dd $(DWV)
include $(NITROS9DIR)/recipes/mbs1/mbs1l2.mak
DW1 = $(NITROS9DIR)/level1/modules
DW2 = $(NITROS9DIR)/level2/fm7av

$(MODDIR)/nil.dr: nzdrv.asm | $(MODDIR)
	$(AS) $(AFLAGS) -DNIL=1 $(ASOUT)$@ $<
$(MODDIR)/nil.dd: nzdesc.asm | $(MODDIR)
	$(AS) $(AFLAGS) -DNIL=1 $(ASOUT)$@ $<
$(MODDIR)/rbdw: $(DW1)/rbdw.asm | $(MODDIR)
	$(AS) $(AFLAGS) $< $(ASOUT)$@ -DDWCTL=1 -DDWSYNC=1 -DDWPLAIN=1
$(MODDIR)/x0_dw: $(DW1)/dwdesc.asm | $(MODDIR)
	$(AS) $(AFLAGS) $< $(ASOUT)$@ -DDNum=0
$(MODDIR)/x1_dw: $(DW1)/dwdesc.asm | $(MODDIR)
	$(AS) $(AFLAGS) $< $(ASOUT)$@ -DDNum=1
$(MODDIR)/scdwv: $(DW2)/modules/scdwvfm.asm | $(MODDIR)
	$(AS) $(AFLAGS) $< $(ASOUT)$@
$(MODDIR)/n_dwv: $(DW1)/scdwvdesc.asm | $(MODDIR)
	$(AS) $(AFLAGS) $< $(ASOUT)$@ -DAddr=255
$(MODDIR)/n%_dwv: $(DW1)/scdwvdesc.asm | $(MODDIR)
	$(AS) $(AFLAGS) $< $(ASOUT)$@ -DAddr=$*
$(MODDIR)/dwset $(MODDIR)/dwtime: $(MODDIR)/%: $(DW2)/cmds/%.asm | $(MODDIR)
	$(AS) $(AFLAGS) $< $(ASOUT)$@
inetd.conf: $(L1D)/sys/inetd.conf
	sed -e 's/%TELNET_PORT%/6809/' -e '/%HTTPD_PORT%/d' $< > $@

NX9MACH = nxs1
NX9MACHNAME = the Hitachi MB-S1 with the OS-9 card, 2HD
NX9FORMAT = $(FORMAT)
NX9EXTRA = ensuretm setime fminfo
NX9DW = the built-in RS-232C, the speed of the DIP switches
NX9D77FLAGS = --name NITROSIX9
NX9HD = iniz r0          makes /R0, a RAM disk of the free memory\n
NX9MACHJA = 日立 MB-S1 と OS-9 カード (2HD)
NX9HDJA = iniz r0          空きメモリで RAM ディスク /R0 を作る\n
NX9DWJA = 内蔵の RS-232C、速さは DIP スイッチ
include $(NX9TOP)/bld/disk.mak

# the boot cylinder: the IPL (byte 2 = the sectors of the kernel), the kernel; then the volume
$(NX9RAW): ipl.bin kernelfile $(NX9FS)
	n=$$(( ($$(stat -c %s kernelfile) + 255) / 256 )); \
	test $$n -le $(MAXKERN) && test $$(stat -c %s ipl.bin) -le 512 && \
	dd if=/dev/zero of=$@ bs=256 count=$(BOOTSECS) 2>/dev/null && \
	dd if=ipl.bin of=$@ conv=notrunc 2>/dev/null && \
	printf "$$(printf '\\%03o' $$n)" | dd of=$@ bs=1 seek=2 conv=notrunc 2>/dev/null && \
	dd if=kernelfile of=$@ bs=256 seek=2 conv=notrunc 2>/dev/null && \
	cat $(NX9FS) >> $@
