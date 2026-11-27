<p align="center">
  <img src="assets/icon-1024.png" width="128" height="128" alt="SnapDrag Icon" />
</p>

<h1 align="center">SnapDrag</h1>

<p align="center">
  <strong>Zero-delay Double-Tap-to-Drag for macOS &amp; OpenCore.</strong><br />
  Just like Windows Precision Touchpad — 0 ms release delay, no accidental clicks, native Swift.
</p>

<p align="center">
  <a href="https://conradzn.github.io/SnapDrag/">Website</a> ·
  <a href="https://github.com/ConradZn/SnapDrag/releases/latest">Download</a> ·
  <a href="https://github.com/ConradZn/SnapDrag/issues">Issues</a>
</p>

---

## Why SnapDrag?

macOS's built-in *Dragging without drag lock* holds the mouse button for ~500 ms after you lift your finger, making windows, selections, and files feel sticky.

**SnapDrag** reads raw capacitive trackpad frames directly and releases the mouse button the exact millisecond your finger leaves the surface (**0 ms delay**):

- **0 ms release delay** — instant drop on finger lift
- **Windows Precision Mode** — buffers Tap 1 during the double-tap window so dragging links, buttons, or sliders never triggers an accidental click (while keeping double-click, triple-click, and tap-then-type flawless)
- **Apple Trackpads + OpenCore / non-Apple touchpads** — dual engine supporting `MultitouchSupport` (MacBook, Magic Trackpad, `VoodooI2C`, `VoodooPS2`, `VoodooRMI`, `VoodooSMBus` via `VoodooInput`) plus an `IOHIDManager` Digitizer backend for generic USB & Bluetooth Precision touchpads
- **Tiny & native** — pure Swift menu bar app (< 500 KB), no Electron, sleep/disconnect watchdog so the mouse button never gets stuck

## Installation

1. Download **`SnapDrag.dmg`** from [Releases](https://github.com/ConradZn/SnapDrag/releases/latest) and drag **SnapDrag.app** to **Applications**.
2. Open **SnapDrag** and grant **Accessibility** permission in *System Settings → Privacy & Security → Accessibility*.
3. Make sure macOS built-in *Accessibility → Pointer Control → Trackpad Options → Use trackpad for dragging* is turned **OFF** and *Tap to click* is **ON**.

## Build from Source

```bash
chmod +x build_app.sh
./build_app.sh
open build/SnapDrag.app
```

## License

[MIT](LICENSE)
