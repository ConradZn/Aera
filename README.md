<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/icon-macos-dark.png?v=15" /><img src="assets/icon-macos-light.png?v=15" width="128" height="128" alt="Aera Icon" /></picture>
</p>

<h1 align="center">Aera</h1>

<p align="center">
  <strong>Zero-delay double-tap-to-drag for macOS and OpenCore.</strong><br />
  Instant 0 ms release on finger lift — Windows Precision Touchpad behavior in a lightweight Swift menu bar app.
</p>

<p align="center">
  <a href="https://conradzn.github.io/Aera/">Website &amp; Live Sandbox</a> ·
  <a href="https://github.com/ConradZn/Aera/releases/latest">Download</a> ·
  <a href="#in-action">In Action</a> ·
  <a href="#highlights">Highlights</a> ·
  <a href="#installation">Install</a>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-13%E2%80%9326%20Tahoe-18181B?style=flat-square&logo=apple&logoColor=white" alt="macOS 13–26 Tahoe" />
  <img src="https://img.shields.io/badge/Swift-Standalone-27272A?style=flat-square&logo=swift&logoColor=white" alt="Swift Standalone" />
  <img src="https://img.shields.io/badge/Languages-EN%20%C2%B7%20CS%20%C2%B7%20SK%20%C2%B7%20DE%20%C2%B7%20ES%20%C2%B7%20IT-3F3F46?style=flat-square" alt="6 Languages" />
  <img src="https://img.shields.io/badge/License-MIT-27272A?style=flat-square" alt="MIT License" />
</p>

---

## In Action

<p align="center">
  <img src="docs/media/aera-comparison.gif?v=21" width="860" alt="Built-in macOS ~500 ms sticky delay vs Aera 0 ms instant release" />
  <br />
  <sub><strong>macOS default (~500 ms hold) vs. Aera (0 ms drop)</strong> — test it live in the <a href="https://conradzn.github.io/Aera/#test">interactive sandbox</a>.</sub>
</p>

<table>
  <tr>
    <td align="center" valign="middle" width="58%">
      <img src="docs/media/aera-timeline.gif?v=21" width="860" alt="Aera 0 ms video timeline scrubbing animation" /><br />
      <sub><strong>Timeline Scrubbing</strong> — Stop on the exact frame in YouTube, QuickTime, or video editors with no overshoot.</sub>
    </td>
    <td align="center" valign="middle" width="42%">
      <img src="docs/media/aera-popover.png?v=21" width="320" alt="Aera Menu Bar Popover" /><br />
      <sub><strong>Menu Bar Panel</strong> — Live touch counter, Windows Mode, OpenCore cursor tuning, and language switcher.</sub>
    </td>
  </tr>
</table>

---

## Highlights

macOS's built-in *Dragging without drag lock* holds the mouse button for ~500 ms after lift-off, making window moves, text selection, and timeline scrubbing feel sticky.

Aera reads raw capacitive trackpad frames directly and releases the button the millisecond your finger leaves the surface:

- **0 ms release** — Immediate drop on lift for windows, files, text selection, and sliders.
- **Windows Precision Mode** — Buffers the first tap inside the double-tap window so dragging over links or buttons never fires accidental clicks, while preserving double-click, triple-click, and tap-then-type.
- **Apple & OpenCore hardware** — Combines `MultitouchSupport` (MacBook, Magic Trackpad, `VoodooI2C`, `VoodooPS2`, `VoodooRMI`, `VoodooSMBus` via `VoodooInput`) with an `IOHIDManager` Digitizer backend for USB and Bluetooth touchpads.
- **Precision cursor curve (Experimental · OpenCore)** — Optional linear acceleration curve directly in the popover.
- **Lightweight** — Pure Swift (< 500 KB), no Electron, includes a sleep/disconnect watchdog so drag state never sticks.
- **16 languages** — `EN`, `CS`, `SK`, `DE`, `FR`, `ES`, `IT`, `PL`, `PT`, `NL`, `SV`, `TR`, `UK`, `JA`, `KO`, `ZH` (auto-detected from macOS language or region).

---

## Installation

1. Download **`Aera.dmg`** from [Releases](https://github.com/ConradZn/Aera/releases/latest) and move **Aera.app** to `/Applications`.
2. Launch **Aera** and grant permission in *System Settings → Privacy & Security → Accessibility*.
3. In *Accessibility → Pointer Control → Trackpad Options*, turn **Use trackpad for dragging** **OFF** and keep **Tap to click** **ON**.

## Build from Source

```bash
chmod +x build_app.sh
./build_app.sh
open build/Aera.app
```

---

## License

[MIT](LICENSE)

<p align="center">
  <a href="https://buymeacoffee.com/ieu8wenfjg"><picture><source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/ConradZn/ConradZn/main/assets/bmc-readme-banner-dark.png?v=15" /><img src="https://raw.githubusercontent.com/ConradZn/ConradZn/main/assets/bmc-readme-banner-light.png?v=15" width="760" alt="Support ConradZn on Buy Me a Coffee" /></picture></a>
</p>

<p align="center">
  <a href="https://github.com/ConradZn">ConradZn</a> · MIT License
</p>
