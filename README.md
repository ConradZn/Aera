<p align="center">
  <img src="assets/icon-1024.png?v=1.6.1" width="128" height="128" alt="Aera Icon" />
</p>

<h1 align="center">Aera</h1>

<p align="center">
  <strong>Zero-delay Double-Tap-to-Drag for macOS &amp; OpenCore.</strong><br />
  Just like Windows Precision Touchpad — 0 ms release delay, no accidental clicks, native Swift.
</p>

<p align="center">
  <a href="https://conradzn.github.io/Aera/">🌐 Website &amp; Live Sandbox</a> ·
  <a href="https://github.com/ConradZn/Aera/releases/latest">⬇️ Download</a> ·
  <a href="#-in-action">🎬 In Action</a> ·
  <a href="#-why-aera">✨ Why Aera?</a> ·
  <a href="#-installation">📦 Install</a>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-13%20%E2%80%93%2026%20Tahoe-27272A?style=flat-square&logo=apple&logoColor=white" alt="macOS 13-26 Tahoe" />
  <img src="https://img.shields.io/badge/Swift-Zero%20Dependencies-3F3F46?style=flat-square&logo=swift&logoColor=white" alt="Swift Zero Dependencies" />
  <img src="https://img.shields.io/badge/Languages-EN%20%C2%B7%20CS%20%C2%B7%20SK%20%C2%B7%20DE%20%C2%B7%20ES%20%C2%B7%20IT-7D2FF1?style=flat-square" alt="6 Languages" />
  <img src="https://img.shields.io/badge/Identity-PrismUI-A758FF?style=flat-square" alt="PrismUI Identity" />
  <img src="https://img.shields.io/badge/License-MIT-39D98A?style=flat-square" alt="MIT License" />
</p>

---

## 🎬 In Action

<p align="center">
  <img src="docs/media/aera-comparison.gif" width="860" alt="Built-in macOS ~500 ms sticky delay vs Aera 0 ms instant release" />
  <br />
  <sub><strong>Built-in macOS (~500 ms sticky release) vs. Aera (0 ms instant drop)</strong> — try the interactive sandbox live on the <a href="https://conradzn.github.io/Aera/#test">Aera Website</a>.</sub>
</p>

<table>
  <tr>
    <td align="center" valign="middle" width="58%">
      <img src="docs/media/aera-timeline.gif" width="100%" alt="Aera 0 ms video timeline scrubbing animation" /><br />
      <sub><strong>Video Timeline Scrubbing (0 ms snap)</strong> — Scrub YouTube, QuickTime, and video editors to the exact second without post-lift overshoot.</sub>
    </td>
    <td align="center" valign="middle" width="42%">
      <img src="docs/media/aera-popover.png" width="320" alt="Aera Menu Bar Popover (English UI)" /><br />
      <sub><strong>Native Menu Bar Panel (<code>A✦</code>)</strong> — Live finger counter, Windows Mode, OpenCore Precision Cursor tuning, and 6 languages.</sub>
    </td>
  </tr>
</table>

---

## ✨ Why Aera?

macOS's built-in *Dragging without drag lock* holds the mouse button for ~500 ms after you lift your finger, making windows, text selections, video scrubbers, and files feel sticky.

**Aera** reads raw capacitive trackpad frames directly and releases the mouse button the exact millisecond your finger leaves the surface (**0 ms delay**):

- **0 ms release delay** — instant drop on finger lift for windows, files, text selection, and video timelines
- **Windows Precision Mode** — buffers Tap 1 during the double-tap window so dragging links, buttons, or sliders never triggers an accidental click (while keeping double-click, triple-click, and tap-then-type flawless)
- **Apple Trackpads + OpenCore / non-Apple touchpads** — dual engine supporting `MultitouchSupport` (MacBook, Magic Trackpad, `VoodooI2C`, `VoodooPS2`, `VoodooRMI`, `VoodooSMBus` via `VoodooInput`) plus an `IOHIDManager` Digitizer backend for generic USB & Bluetooth Precision touchpads
- **Windows Precision Cursor Feel (Experimental · OpenCore)** — optional linear/Windows-style acceleration curve tuning directly from the popover
- **6 Built-In Languages** — English (`EN`), Czech (`CS`), Slovak (`SK`), German (`DE`), Spanish (`ES`), and Italian (`IT`)
- **Tiny & native** — pure Swift menu bar app (< 500 KB), no Electron, sleep/disconnect watchdog so the mouse button never gets stuck

---

## 📦 Installation

1. Download **`Aera.dmg`** from [Releases](https://github.com/ConradZn/Aera/releases/latest) and drag **Aera.app** to **Applications**.
2. Open **Aera** and grant **Accessibility** permission in *System Settings → Privacy & Security → Accessibility*.
3. Make sure macOS built-in *Accessibility → Pointer Control → Trackpad Options → Use trackpad for dragging* is turned **OFF** and *Tap to click* is **ON**.

## 🛠️ Build from Source

```bash
chmod +x build_app.sh
./build_app.sh
open build/Aera.app
```

---

## ✦ PrismUI — ConradZn Identity

**Aera** is crafted with **PrismUI** — ConradZn's signature visual identity for native macOS utilities (minimalist dark surfaces, monochrome dark & brushed silver chrome icons with the `✦` mark, clean native navigation, and zero-dependency Swift craftsmanship).

Part of the **PrismUI macOS Suite**:
- **[Aera](https://github.com/ConradZn/Aera)** — Zero-delay double-tap-to-drag for macOS & OpenCore touchpads
- **[LenSMC](https://github.com/ConradZn/LenSMC)** — `LenSMC.kext` & Lenovo companion app with 65+ model detection and localized HUD
- **[Glyph](https://github.com/ConradZn/Glyph)** — Native macOS icon customizer (SIP-safe & full SSV System Mode)

## License

[MIT](LICENSE)

---

<p align="center">
  <a href="https://buymeacoffee.com/ieu8wenfjg"><img src="https://img.shields.io/badge/Buy%20Me%20a%20Coffee-Support%20ConradZn-D4D4D8?style=for-the-badge&logo=buy-me-a-coffee&logoColor=09090B" alt="Buy Me a Coffee" /></a>
</p>

<p align="center">
  Built with <strong>PrismUI</strong> (ConradZn Identity) · Developed by <a href="https://github.com/ConradZn">ConradZn</a>
</p>
