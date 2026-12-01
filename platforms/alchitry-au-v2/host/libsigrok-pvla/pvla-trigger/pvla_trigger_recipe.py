#!/usr/bin/env python3
"""PVLA sequential trigger recipe (host sidecar / popup).

FPGA sequencer, FT601 OUT, and 4 KiB headers are not programmed from here.
fx2lafw and sipeed-slogic-analyzer must not use this applet.
"""
from __future__ import annotations

import json
import os
from copy import deepcopy
from typing import Any

EDGES = ("rising", "falling", "either", "level")
STABILIZE_N = (1, 2, 4, 8)
DRIVER_PVLA = "pvla"
BLOCKED_DRIVERS = ("fx2lafw", "sipeed-slogic-analyzer")


def default_recipe() -> dict[str, Any]:
    stages = []
    for i in range(8):
        stages.append(
            {
                "index": i,
                "role": "lock" if i == 0 else "qualify",
                "enabled": i == 0,
                "channel": 0,
                "edge": "rising" if i == 0 else "level",
                "mask": 1,
                "value": 1,
                "min_width": 0,
                "max_width": 0,
                "timeout": 0,
                "next_on_match": i + 1 if i < 7 else 7,
                "next_on_timeout": 0,
                "reset_to": 0,
            }
        )
    return {
        "version": 1,
        "driver": DRIVER_PVLA,
        "stabilize_n": 4,
        "capture_ratio": 50,
        "lock": {"channel": 0, "edge": "rising"},
        "stages": stages,
        "fpga": {
            "sequencer": False,
            "out_cmd": False,
            "headers": False,
            "note": "Host recipe only until SRAM sequencer + FT601 OUT.",
        },
    }


def recipe_path(home: str | None = None) -> str:
    base = home if home is not None else os.environ.get("HOME", ".")
    xdg = os.environ.get("XDG_DATA_HOME", os.path.join(base, ".local", "share"))
    return os.path.join(xdg, "pulseview", "pvla-trigger-recipe.json")


def validate(recipe: dict[str, Any], driver: str = DRIVER_PVLA) -> dict[str, Any]:
    if driver in BLOCKED_DRIVERS:
        raise ValueError(
            f"{driver} keeps the stock USB backend; PVLA trigger applet is pvla-only"
        )
    if driver != DRIVER_PVLA:
        raise ValueError(f"sequential trigger applet is pvla-only, not {driver!r}")
    out = default_recipe()
    if not isinstance(recipe, dict):
        return out
    if recipe.get("driver") not in (None, DRIVER_PVLA):
        raise ValueError("recipe driver must be pvla")
    stab = int(recipe.get("stabilize_n", 4))
    if stab not in STABILIZE_N:
        raise ValueError("stabilize_n must be 1, 2, 4, or 8")
    ratio = int(recipe.get("capture_ratio", 50))
    if ratio < 0 or ratio > 100:
        raise ValueError("capture_ratio must be 0–100")
    lock = recipe.get("lock") or {}
    ch = int(lock.get("channel", 0))
    if ch < 0 or ch > 7:
        raise ValueError("lock channel must be 0–7")
    edge = str(lock.get("edge", "rising"))
    if edge not in EDGES:
        raise ValueError("lock edge invalid")
    out["stabilize_n"] = stab
    out["capture_ratio"] = ratio
    out["lock"] = {"channel": ch, "edge": edge}
    stages_in = recipe.get("stages") or []
    for i, src in enumerate(stages_in):
        if i >= 8 or not isinstance(src, dict):
            continue
        dst = out["stages"][i]
        dst["enabled"] = bool(src.get("enabled", i == 0))
        dst["channel"] = int(src.get("channel", 0))
        dst["edge"] = str(src.get("edge", dst["edge"]))
        if dst["edge"] not in EDGES:
            dst["edge"] = "level"
        for key in ("mask", "value", "min_width", "max_width", "timeout",
                    "next_on_match", "next_on_timeout", "reset_to"):
            if key in src:
                dst[key] = int(src[key])
        if i == 0:
            dst["enabled"] = True
            dst["role"] = "lock"
            dst["channel"] = ch
            dst["edge"] = edge
    out["stages"][0]["channel"] = ch
    out["stages"][0]["edge"] = edge
    out["fpga"] = default_recipe()["fpga"]
    return out


def load(path: str | None = None, driver: str = DRIVER_PVLA) -> dict[str, Any]:
    p = path or recipe_path()
    if not os.path.isfile(p):
        return validate(default_recipe(), driver=driver)
    with open(p, encoding="utf-8") as f:
        data = json.load(f)
    return validate(data, driver=driver)


def save(recipe: dict[str, Any], path: str | None = None, driver: str = DRIVER_PVLA) -> str:
    out = validate(recipe, driver=driver)
    p = path or recipe_path()
    os.makedirs(os.path.dirname(p), exist_ok=True)
    tmp = p + ".tmp"
    with open(tmp, "w", encoding="utf-8") as f:
        json.dump(out, f, indent=2)
        f.write("\n")
    os.replace(tmp, p)
    return p
