#!/bin/sh
# Fail closed if PulseView Scan labels drift.
set -eu
ROOT=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
API="$ROOT/overlay/src/hardware/pvla/api.c"
PROTO_H="$ROOT/overlay/src/hardware/pvla/protocol.h"

grep -q '.name = "pvla"' "$API"
grep -q '.longname = "PVLA Alchitry Au V2 Ft+"' "$API"
grep -q '#define PVLA_VENDOR			"PVLA"' "$PROTO_H"
grep -q '#define PVLA_MODEL			"Alchitry Au V2 Ft+"' "$PROTO_H"
grep -q '0x601f' "$PROTO_H"
grep -q '0x0403' "$PROTO_H"
# Must not claim the Au/Pt FT2232 JTAG bridge.
if grep -q '0x6010' "$PROTO_H"; then
	echo "FAIL: driver matches 0403:6010 (FT2232 JTAG)" >&2
	exit 1
fi
grep -q '"D0"' "$API"
grep -q 'SR_CONF_LOGIC_ANALYZER' "$API"
grep -q '4096' "$PROTO_H"
echo "PASS scan strings: PVLA Alchitry Au V2 Ft+ (pvla)"
