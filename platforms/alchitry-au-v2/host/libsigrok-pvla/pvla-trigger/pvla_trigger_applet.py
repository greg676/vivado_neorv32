#!/usr/bin/env python3
"""Undocked PVLA sequential trigger applet.

Prefer the rebuilt PulseView 0.4.2 toolbar button (C++ dialog). This
script is the same recipe, runnable beside PulseView without a rebuild.
"""
from __future__ import annotations

import argparse
import json
import os
import sys

from pvla_trigger_recipe import (
    BLOCKED_DRIVERS,
    DRIVER_PVLA,
    default_recipe,
    load,
    recipe_path,
    save,
    validate,
)


def refuse_driver(driver: str) -> None:
    if driver in BLOCKED_DRIVERS:
        raise SystemExit(
            f"error: {driver} keeps the stock USB backend; "
            "no PVLA sequential trigger applet"
        )
    if driver != DRIVER_PVLA:
        raise SystemExit(
            f"error: sequential trigger applet is pvla-only, not {driver!r}"
        )


def self_test(driver: str) -> int:
    refuse_driver(driver)
    rec = validate(default_recipe(), driver=driver)
    assert rec["driver"] == "pvla"
    assert rec["stages"][0]["role"] == "lock"
    assert rec["fpga"]["sequencer"] is False
    assert rec["fpga"]["out_cmd"] is False
    path = os.environ.get("PVLA_TRIGGER_RECIPE") or recipe_path()
    saved = save(rec, path=path, driver=driver)
    back = load(path=saved, driver=driver)
    assert back["stabilize_n"] == 4
    print(f"PASS pvla trigger recipe {saved}")
    return 0


def try_qt_gui(recipe: dict, path: str) -> bool:
    try:
        from PyQt5.QtWidgets import (
            QApplication,
            QComboBox,
            QGridLayout,
            QHBoxLayout,
            QLabel,
            QPushButton,
            QSpinBox,
            QTableWidget,
            QTableWidgetItem,
            QVBoxLayout,
            QWidget,
        )
        from PyQt5.QtCore import Qt
    except ImportError:
        return False

    app = QApplication.instance() or QApplication(sys.argv)
    win = QWidget()
    win.setWindowTitle("PVLA sequential trigger")
    win.setWindowFlags(
        win.windowFlags() | Qt.Tool | Qt.WindowStaysOnTopHint | Qt.WindowCloseButtonHint
    )
    win.resize(780, 420)

    lock_ch = QComboBox()
    lock_ch.addItems([f"D{i}" for i in range(8)])
    lock_ch.setCurrentIndex(int(recipe["lock"]["channel"]))
    lock_edge = QComboBox()
    lock_edge.addItems(["rising", "falling", "either"])
    lock_edge.setCurrentText(recipe["lock"]["edge"])
    stab = QComboBox()
    stab.addItems(["1", "2", "4", "8"])
    stab.setCurrentText(str(recipe["stabilize_n"]))
    ratio = QSpinBox()
    ratio.setRange(0, 100)
    ratio.setValue(int(recipe["capture_ratio"]))
    ratio.setSuffix(" %")

    table = QTableWidget(8, 8)
    table.setHorizontalHeaderLabels(
        ["En", "Ch", "Edge", "Mask", "Value", "Min w", "Max w", "Timeout"]
    )
    for i, st in enumerate(recipe["stages"]):
        en = QTableWidgetItem()
        en.setFlags(Qt.ItemIsUserCheckable | Qt.ItemIsEnabled)
        en.setCheckState(Qt.Checked if st["enabled"] else Qt.Unchecked)
        if i == 0:
            en.setFlags(Qt.ItemIsEnabled)
            en.setCheckState(Qt.Checked)
        table.setItem(i, 0, en)
        table.setItem(i, 1, QTableWidgetItem(f"D{st['channel']}"))
        table.setItem(i, 2, QTableWidgetItem(st["edge"]))
        table.setItem(i, 3, QTableWidgetItem(str(st["mask"])))
        table.setItem(i, 4, QTableWidgetItem(str(st["value"])))
        table.setItem(i, 5, QTableWidgetItem(str(st["min_width"])))
        table.setItem(i, 6, QTableWidgetItem(str(st["max_width"])))
        table.setItem(i, 7, QTableWidgetItem(str(st["timeout"])))

    note = QLabel(
        "Host recipe only. FPGA sequencer / FT601 OUT / 4 KiB headers are not "
        "in this SRAM. Run / Stop stay on PulseView. Not for fx2lafw or SLogic."
    )
    note.setWordWrap(True)
    path_lbl = QLabel(path)

    def on_save() -> None:
        rec = default_recipe()
        rec["stabilize_n"] = int(stab.currentText())
        rec["capture_ratio"] = int(ratio.value())
        rec["lock"] = {
            "channel": int(lock_ch.currentIndex()),
            "edge": lock_edge.currentText(),
        }
        rec["stages"][0]["channel"] = rec["lock"]["channel"]
        rec["stages"][0]["edge"] = rec["lock"]["edge"]
        for i in range(8):
            rec["stages"][i]["enabled"] = (
                table.item(i, 0) is not None
                and table.item(i, 0).checkState() == Qt.Checked
            )
            ch = table.item(i, 1).text() if table.item(i, 1) else "D0"
            rec["stages"][i]["channel"] = int(ch.replace("D", "") or 0)
            rec["stages"][i]["edge"] = (
                table.item(i, 2).text() if table.item(i, 2) else "level"
            )
            rec["stages"][i]["mask"] = int(table.item(i, 3).text() if table.item(i, 3) else 1)
            rec["stages"][i]["value"] = int(table.item(i, 4).text() if table.item(i, 4) else 1)
            rec["stages"][i]["min_width"] = int(table.item(i, 5).text() if table.item(i, 5) else 0)
            rec["stages"][i]["max_width"] = int(table.item(i, 6).text() if table.item(i, 6) else 0)
            rec["stages"][i]["timeout"] = int(table.item(i, 7).text() if table.item(i, 7) else 0)
        rec["stages"][0]["enabled"] = True
        rec["stages"][0]["channel"] = rec["lock"]["channel"]
        rec["stages"][0]["edge"] = rec["lock"]["edge"]
        save(rec, path=path, driver=DRIVER_PVLA)
        path_lbl.setText(f"Saved {path}")

    save_btn = QPushButton("Save recipe")
    close_btn = QPushButton("Close")
    save_btn.clicked.connect(on_save)
    close_btn.clicked.connect(win.close)

    grid = QGridLayout()
    grid.addWidget(QLabel("Lock channel (stage 0)"), 0, 0)
    grid.addWidget(lock_ch, 0, 1)
    grid.addWidget(QLabel("Lock edge"), 0, 2)
    grid.addWidget(lock_edge, 0, 3)
    grid.addWidget(QLabel("Stabilize N"), 1, 0)
    grid.addWidget(stab, 1, 1)
    grid.addWidget(QLabel("Capture ratio"), 1, 2)
    grid.addWidget(ratio, 1, 3)

    btns = QHBoxLayout()
    btns.addStretch()
    btns.addWidget(save_btn)
    btns.addWidget(close_btn)

    root = QVBoxLayout(win)
    root.addLayout(grid)
    root.addWidget(QLabel("Stages 1–7 qualify after the lock edge"))
    root.addWidget(table)
    root.addWidget(note)
    root.addWidget(path_lbl)
    root.addLayout(btns)
    win.show()
    return app.exec_() == 0


def main(argv: list[str] | None = None) -> int:
    p = argparse.ArgumentParser(description="PVLA sequential trigger applet")
    p.add_argument("--driver", default=DRIVER_PVLA)
    p.add_argument("--undock", action="store_true")
    p.add_argument("--self-test", action="store_true")
    p.add_argument("--print-recipe", action="store_true")
    p.add_argument("--recipe", default=os.environ.get("PVLA_TRIGGER_RECIPE"))
    args = p.parse_args(argv)
    refuse_driver(args.driver)
    if args.self_test:
        return self_test(args.driver)
    rec = load(path=args.recipe, driver=args.driver)
    if args.print_recipe:
        json.dump(rec, sys.stdout, indent=2)
        sys.stdout.write("\n")
        return 0
    path = args.recipe or recipe_path()
    if try_qt_gui(rec, path):
        return 0
    print(
        "PVLA sequential trigger (no PyQt5 here). Recipe:\n"
        f"  {path}\n"
        "Rebuild PulseView 0.4.2 with pulseview-overlay for the undocked Qt popup.\n"
        "Run with --self-test to round-trip the JSON.",
        file=sys.stderr,
    )
    json.dump(rec, sys.stdout, indent=2)
    sys.stdout.write("\n")
    return 0


if __name__ == "__main__":
    sys.exit(main())
