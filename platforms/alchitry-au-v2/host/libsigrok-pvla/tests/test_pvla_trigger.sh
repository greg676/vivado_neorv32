#!/bin/sh
# Recipe model: pvla-only, no FPGA OUT, blocked stock USB drivers.
set -eu
ROOT=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
export PYTHONPATH="$ROOT/pvla-trigger${PYTHONPATH:+:$PYTHONPATH}"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export HOME="$tmp"
export XDG_DATA_HOME="$tmp/share"
export PVLA_TRIGGER_RECIPE="$tmp/recipe.json"

python3 "$ROOT/pvla-trigger/pvla_trigger_applet.py" --self-test --driver pvla
python3 "$ROOT/pvla-trigger/pvla_trigger_applet.py" --print-recipe --driver pvla | grep -q '"driver": "pvla"'
python3 "$ROOT/pvla-trigger/pvla_trigger_applet.py" --print-recipe --driver pvla | grep -q '"sequencer": false'

if python3 "$ROOT/pvla-trigger/pvla_trigger_applet.py" --self-test --driver fx2lafw; then
	echo "FAIL: fx2lafw must not get the trigger applet" >&2
	exit 1
fi
if python3 "$ROOT/pvla-trigger/pvla_trigger_applet.py" --self-test --driver sipeed-slogic-analyzer; then
	echo "FAIL: sipeed-slogic-analyzer must not get the trigger applet" >&2
	exit 1
fi

python3 - << PY
from pvla_trigger_recipe import default_recipe, validate, save, load, BLOCKED_DRIVERS
rec = default_recipe()
assert rec["stages"][0]["role"] == "lock"
assert rec["fpga"]["out_cmd"] is False
p = "$tmp/r.json"
save(rec, path=p, driver="pvla")
back = load(path=p, driver="pvla")
assert back["capture_ratio"] == 50
for d in BLOCKED_DRIVERS:
    try:
        validate(rec, driver=d)
    except ValueError:
        continue
    raise SystemExit(f"FAIL: {d} must be refused")
print("PASS recipe model")
PY
echo "PASS pvla trigger applet (pvla-only)"
