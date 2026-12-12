CC ?= cc
CFLAGS ?= -O2

../bin/imgtod77: ../src/imgtod77.c
	mkdir -p ../bin
	$(CC) $(CFLAGS) -o $@ ../src/imgtod77.c

clean:
	rm -f ../bin/imgtod77
