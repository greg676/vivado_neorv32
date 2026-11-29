#!/bin/sh
# Combined SIGROKDECODE_DIR must keep UART/I2C/SPI/Parallel and prepend overlay.
set -eu
ROOT=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
WRAP="$ROOT/pulseview-pvla"
HELPER="$ROOT/pvla-decoder-path.sh"

if grep -q 'export SIGROKDECODE_DIR="$HERE/overlay/decoders"' "$WRAP"; then
	echo "FAIL: SIGROKDECODE_DIR must not be overlay/decoders alone" >&2
	exit 1
fi
exec_line=$(grep -E '^exec pulseview' "$WRAP")
if [ "$exec_line" != 'exec pulseview -c "$@"' ]; then
	echo "FAIL: pulseview-pvla must exec pulseview -c (no last-session restore, no -s)" >&2
	echo "got: $exec_line" >&2
	exit 1
fi
if grep -E '(^|[[:space:]])-s[[:space:]]|pvla-parallel\.pvs' "$WRAP" | grep -v '^#'; then
	echo "FAIL: pulseview-pvla must not pass -s or auto-apply a .pvs" >&2
	exit 1
fi
grep -q 'pvla-decoder-path.sh' "$WRAP"
grep -q '/usr/share/libsigrokdecode/decoders' "$HELPER"
grep -q 'uart' "$HELPER"
grep -q 'i2c' "$HELPER"
grep -q 'spi' "$HELPER"
grep -q 'parallel' "$HELPER"

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/sys/uart" "$tmp/sys/i2c" "$tmp/sys/spi" "$tmp/sys/parallel" \
	"$tmp/overlay/decoders/pvla_counter"
HERE=$tmp
export HERE
export PVLA_SYS_DECODERS="$tmp/sys"
export XDG_CACHE_HOME="$tmp/cache"
unset SIGROKDECODE_DIR
# shellcheck source=../pvla-decoder-path.sh
. "$HELPER"
pvla_export_decoder_dir
test -n "${SIGROKDECODE_DIR:-}"
test -L "$SIGROKDECODE_DIR/uart"
test -L "$SIGROKDECODE_DIR/i2c"
test -L "$SIGROKDECODE_DIR/spi"
test -L "$SIGROKDECODE_DIR/parallel"
test -L "$SIGROKDECODE_DIR/pvla_counter"
echo "PASS decoder path: overlay prepended, stock UART/I2C/SPI/Parallel kept"
