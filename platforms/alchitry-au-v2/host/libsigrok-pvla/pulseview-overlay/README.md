# PulseView 0.4.2 PVLA toolbar + trigger popup

Jetson PulseView **0.4.2** leaves three main-window tool buttons blank: the icons are SVG resources or `QIcon::fromTheme` names that Yaru/Adwaita resolve to empty symbolic glyphs (the PNG fallback is then ignored).

| Toolbar button | Stock 0.4.2 icon | What it actually does |
|---|---|---|
| **Add protocol decoder** | `add-decoder.svg` | Stock decoder selector (UART / I2C / SPI / Parallel / `pvla_counter`). Unchanged. |
| **Sequential trigger (PVLA)** | *(none in stock)* | New. Opens the undocked sequential trigger applet. **Hidden unless Connect driver is `pvla`.** |
| **Configure Channels** | `channels.svg` | Enable/disable traces. Not a trigger. |
| **Show Cursors** | `show-cursors.svg` | Time cursors (`c`). Often the “what does this do?” blank. |

This overlay installs **24×24 PNG** assets and **tooltips**, and a PVLA-only undocked trigger window. Zoom in/out/fit also use bundled PNGs (those three look blank on a file session when `fromTheme("zoom-in")` wins).

`fx2lafw` and `sipeed-slogic-analyzer` keep stock USB backends. The trigger button is not shown for them. Stock Add decoder stays; nothing auto-adds Parallel.

FPGA sequencer, FT601 OUT, 4 KiB headers, and Run continuous are **not** in this cut. The popup saves `~/.local/share/pulseview/pvla-trigger-recipe.json`.
