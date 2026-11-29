#!/bin/sh
# Fail closed if PulseView Scan labels drift.
set -eu
ROOT=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
API="$ROOT/overlay/src/hardware/pvla/api.c"
PROTO_C="$ROOT/overlay/src/hardware/pvla/protocol.c"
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
grep -q 'SR_CONF_BUFFERSIZE' "$API"
grep -q 'PVLA_PRETRIG_BRAM_DEFAULT	16' "$PROTO_H"
grep -q 'PVLA_PRETRIG_BRAM_MIN		4' "$PROTO_H"
grep -q 'PVLA_PRETRIG_BRAM_MAX		40' "$PROTO_H"
grep -q '4096' "$PROTO_H"
# FT_OPEN_BY_INDEX is 0x10; 1 is OPEN_BY_SERIAL_NUMBER.
grep -q '0x00000010' "$PROTO_C"
if grep -E -q 'PVLA_FT_OPEN_BY_INDEX[[:space:]]+1([^0-9x]|$)' "$PROTO_C"; then
	echo "FAIL: PVLA_FT_OPEN_BY_INDEX must be 0x00000010, not 1" >&2
	exit 1
fi
grep -q 'PVLA_D3XX_CHUNK_MIN' "$PROTO_H"
grep -q '256u \* 1024u' "$PROTO_H"
grep -q 'FT_SetTransferParams' "$PROTO_C"
echo "PASS scan strings: PVLA Alchitry Au V2 Ft+ (pvla)"
