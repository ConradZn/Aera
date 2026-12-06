<p align="center">
  <img src="assets/icon-1024.png?v=1.6.1" width="128" height="128" alt="Aera Icon" />
</p>

<h1 align="center">Aera</h1>

<p align="center">
  <strong>Zero-delay Double-Tap-to-Drag for macOS &amp; OpenCore.</strong><br />
  Just like Windows Precision Touchpad — 0 ms release delay, no accidental clicks, native Swift.
</p>

<p align="center">
  <a href="https://conradzn.github.io/Aera/">Website</a> ·
  <a href="https://github.com/ConradZn/Aera/releases/latest">Download</a> ·
  <a href="https://github.com/ConradZn/Aera/issues">Issues</a>
</p>

---

## Why Aera?

macOS's built-in *Dragging without drag lock* holds the mouse button for ~500 ms after you lift your finger, making windows, selections, and files feel sticky.

**Aera** reads raw capacitive trackpad frames directly and releases the mouse button the exact millisecond your finger leaves the surface (**0 ms delay**):

- **0 ms release delay** — instant drop on finger lift
- **Windows Precision Mode** — buffers Tap 1 during the double-tap window so dragging links, buttons, or sliders never triggers an accidental click (while keeping double-click, triple-click, and tap-then-type flawless)
- **Apple Trackpads + OpenCore / non-Apple touchpads** — dual engine supporting `MultitouchSupport` (MacBook, Magic Trackpad, `VoodooI2C`, `VoodooPS2`, `VoodooRMI`, `VoodooSMBus` via `VoodooInput`) plus an `IOHIDManager` Digitizer backend for generic USB & Bluetooth Precision touchpads
- **Tiny & native** — pure Swift menu bar app (< 500 KB), no Electron, sleep/disconnect watchdog so the mouse button never gets stuck

## Installation

1. Download **`Aera.dmg`** from [Releases](https://github.com/ConradZn/Aera/releases/latest) and drag **Aera.app** to **Applications**.
2. Open **Aera** and grant **Accessibility** permission in *System Settings → Privacy & Security → Accessibility*.
3. Make sure macOS built-in *Accessibility → Pointer Control → Trackpad Options → Use trackpad for dragging* is turned **OFF** and *Tap to click* is **ON**.

## Build from Source

```bash
chmod +x build_app.sh
./build_app.sh
open build/Aera.app
```

## ✦ PrismUI — ConradZn Identity

**Aera** is crafted with **PrismUI** — ConradZn's signature visual identity for native macOS utilities (obsidian surfaces, Tahoe Liquid Glass violet icons with the `✦` mark, floating glass navigation, and zero-dependency Swift craftsmanship).

Part of the **PrismUI macOS Suite**:
- **[Aera](https://github.com/ConradZn/Aera)** — Zero-delay double-tap-to-drag for macOS & OpenCore touchpads
- **[LenSMC](https://github.com/ConradZn/LenSMC)** — `LenSMC.kext` & Lenovo companion app with 65+ model detection and localized HUD
- **[Glyph](https://github.com/ConradZn/Glyph)** — Native macOS icon customizer (SIP-safe & full SSV System Mode)

## License

[MIT](LICENSE)

---

<p align="center">
  <a href="https://buymeacoffee.com/ieu8wenfjg"><img src="https://img.shields.io/badge/Buy%20Me%20a%20Coffee-Support%20ConradZn-9E3CE8?style=for-the-badge&logo=buy-me-a-coffee&logoColor=white" alt="Buy Me a Coffee" /></a>
</p>

<p align="center">
  Built with <strong>PrismUI</strong> (ConradZn Identity) · Developed by <a href="https://github.com/ConradZn">ConradZn</a>
</p>
