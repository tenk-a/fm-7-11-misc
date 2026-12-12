CC ?= cc
all: ../bin/mkdwdisk
../bin/mkdwdisk: mkdwdisk.c
	@mkdir -p ../bin
	$(CC) -std=c99 -O2 -Wall -o $@ mkdwdisk.c
clean:
	rm -f ../bin/mkdwdisk
