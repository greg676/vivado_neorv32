# Host-side checks. Does not flash, does not touch NeoRV32.
CC ?= gcc
CFLAGS ?= -O2 -Wall -Wextra -std=c11

.PHONY: all test clean

all: test

tests/test_unpack: tests/test_unpack.c
	$(CC) $(CFLAGS) -o $@ tests/test_unpack.c

test: tests/test_unpack
	./tests/test_unpack
	sh tests/test_scan_strings.sh

clean:
	rm -f tests/test_unpack
