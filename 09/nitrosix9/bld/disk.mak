# the file system of a nitrosix9 disk: included by the machine files nx*.mak
# nx9tree: the files of the disk in the folder $(NX9TREE); nx9: the image made from that folder
include $(NX9UT)/bld/cmds.mk

NX9SRC = $(NX9TOP)/src
NX9NAME = $(NX9MACH)$(if $(filter 1,$(TEST)),test,mix)
NX9FS = $(NX9NAME).fs
NX9RAW = $(NX9NAME).raw
DSKCNV ?= $(RETROROOT)/tools/dskcnv/bin/dskcnv

# the NitrOS-9 commands left out: a unix tool or sh does the same
OS9GONE = attr copy del deldir dir dirsort display dsave dump free help list \
	makdir merge procs prompt pxd rename setime tmode
OS9CMDS = $(filter-out $(UTCMDS) $(OS9GONE),$(STDCMDS) mmap smap pmap dmem) $(NX9EXTRA) \
	dwtime dwset dw telnet inetd $(if $(filter 1,$(TEST)),display)
# NX9DIC / NX9KKDIC: the dictionaries of tkkfep / kkfep, none = a machine without them
NX9BINS = $(if $(NX9DIC),$(KKFEP)/bin/tkkfep $(KKFEP)/bin/kkfep)
UTFILES = $(addprefix $(NX9UTBIN)/,$(UTCMDS) $(notdir $(wildcard $(NX9UT)/src/scripts/*)))
NX9DIRS = bin etc home home/user lib $(if $(NX9HDF),hd) sys tmp usr usr/bin usr/share usr/share/man var
NX9ETC = $(wildcard $(NX9SRC)/etc/*)
NX9MAN = $(wildcard $(NX9UT)/src/man/*) errors
NX9TESTS = $(wildcard $(NX9TOP)/tests/disk/*)
# /sys: read by the NitrOS-9 commands, the lines end with CR
NX9ERRMSG = $(L1D)/sys/errmsg
NX9SYS = $(NX9ERRMSG) inetd.conf $(if $(NX9DIC),$(KKFEP)/LICENSE $(KKDIC)/TKKDIC.TXT $(KKDIC)/KKDIC.TXT)
# the files run from the disk; the others are text
NX9SP := $() $()
NX9EXECPAT = bin/* etc/* hd/install sysgo tmp/test/*

.PHONY: nx9 nx9tree FORCE
nx9: $(NX9NAME).d77
nx9tree: $(UTFILES) $(NX9OBJ)/sysgo $(addprefix $(MODDIR)/,$(OS9CMDS) shellplus) \
		$(NX9ETC) $(NX9MAN) README README.en LICENSE $(NX9SYS) $(if $(NX9DIC),$(KKDIC)/$(NX9DIC) $(KKDIC)/$(NX9KKDIC)) $(NX9BINS) $(NX9HDF) $(if $(filter 1,$(TEST)),$(NX9TESTS))
	rm -rf $(NX9TREE)
	mkdir -p $(addprefix $(NX9TREE)/,$(NX9DIRS))
	cp $(addprefix $(MODDIR)/,$(OS9CMDS)) $(UTFILES) $(NX9BINS) $(NX9TREE)/bin
	cp $(MODDIR)/shellplus $(NX9TREE)/bin/shell
	cp $(NX9OBJ)/sysgo $(NX9TREE)/sysgo
	cp $(NX9MAN) $(NX9TREE)/usr/share/man
	cp $(NX9ETC) $(NX9TREE)/etc
	for f in $(NX9SYS); do tr -d '\r' < $$f | tr '\n' '\r' > \
		$(NX9TREE)/sys/$$(basename $$f | tr A-Z a-z | sed 's/^license$$/kkfep.txt/') || exit 1; done
	$(if $(NX9DIC),cp $(KKDIC)/$(NX9DIC) $(NX9TREE)/sys/tkkdic.dic)
	$(if $(NX9DIC),cp $(KKDIC)/$(NX9KKDIC) $(NX9TREE)/sys/kkdic.dic)
	cp README README.en LICENSE $(NX9TREE)
	$(if $(NX9HDF),cp $(NX9HDF) $(NX9TREE)/hd)
ifeq ($(TEST),1)
	mkdir -p $(NX9TREE)/tmp/test
	cp $(NX9TESTS) $(NX9TREE)/tmp/test
endif

errors: $(NX9ERRMSG)
	{ echo 'errors - the error numbers of the messages "name: ...: error NNN"'; echo; \
	tr -d '\r' < $< | grep -E '^[0-9]+ ' | sed 's/^/  /'; } > $@

NX9KK = $(if $(NX9DIC),-e 's|^@KK@||',-e '/^@KK@/d')
# README: Japanese, Shift-JIS on the disk; README.en: English
README: $(NX9SRC)/disk/README FORCE
	sed -e 's|@NAME@|$(NX9MACH)mix|g' -e 's|@MACHINE@|$(NX9MACHJA)|g' \
		-e 's|@DW@|$(NX9DWJA)|g' -e 's|^@HD@|$(NX9HDJA)|' \
		$(NX9KK) $< | iconv -f UTF-8 -t CP932 > $@

README.en: $(NX9SRC)/disk/README.en FORCE
	sed -e 's|@NAME@|$(NX9MACH)mix|g' -e 's|@MACHINE@|$(NX9MACHNAME)|g' \
		-e 's|@DW@|$(NX9DW)|g' -e 's|^@HD@|$(NX9HD)|' \
		$(NX9KK) $< > $@

LICENSE: $(NX9SRC)/disk/LICENSE FORCE
	sed $(NX9KK) $< > $@

# the image: the boot file, then every folder and file of $(NX9TREE) as it is
$(NX9FS): bootfile FORCE
	rm -f $@
	os9 format -e -q $(NX9FORMAT) $@ -n"nitrosix9 Level $(LEVEL)"
	$(OS9GEN) $@ -b=bootfile
	cd $(NX9TREE) && for d in $$(find . -mindepth 1 -type d | sed 's|^\./||' | sort); do \
		$(MAKDIR) $(CURDIR)/$@,$$d || exit 1; done
	cd $(NX9TREE) && for f in $$(find . -type f | sed 's|^\./||' | sort); do \
		$(OS9COPY) $$f $(CURDIR)/$@,$$f || exit 1; \
		case $$f in $(subst $(NX9SP),|,$(NX9EXECPAT))) $(OS9ATTR_EXEC) $(CURDIR)/$@,$$f ;; \
		*) $(OS9ATTR_TEXT) $(CURDIR)/$@,$$f ;; esac || exit 1; done

$(NX9NAME).d77: $(NX9RAW) $(DSKCNV)
	$(DSKCNV) conv -q $(NX9D77FLAGS) $< $@
