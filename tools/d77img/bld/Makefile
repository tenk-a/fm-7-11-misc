CC ?= cc
CFLAGS ?= -O2

../bin/d77img: ../src/d77img.c
	mkdir -p ../bin
	$(CC) $(CFLAGS) -o $@ ../src/d77img.c

clean:
	rm -f ../bin/d77img
