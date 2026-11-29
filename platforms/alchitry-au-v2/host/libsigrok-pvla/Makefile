# Host-side checks. Does not flash, does not touch NeoRV32.
CC ?= gcc
CFLAGS ?= -O2 -Wall -Wextra -std=c11

.PHONY: all test clean

all: test

tests/test_unpack: tests/test_unpack.c
	$(CC) $(CFLAGS) -o $@ tests/test_unpack.c

tests/test_d3xx_conf: tests/test_d3xx_conf.c
	$(CC) $(CFLAGS) -o $@ tests/test_d3xx_conf.c

test: tests/test_unpack tests/test_d3xx_conf
	./tests/test_unpack
	./tests/test_d3xx_conf
	sh tests/test_scan_strings.sh

clean:
	rm -f tests/test_unpack tests/test_d3xx_conf
