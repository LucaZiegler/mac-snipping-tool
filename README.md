<p align="center">
  <img src="docs/images/icon.png" width="128" alt="Snipping Tool for Mac icon">
</p>

<h1 align="center">Snipping Tool for Mac</h1>

<p align="center">
  The Windows 11 Snipping Tool, rebuilt natively for macOS.<br>
  Press a shortcut, drag a rectangle, paste. That's it.
</p>

<p align="center">
  <a href="https://github.com/LucaZiegler/mac-snipping-tool/releases/latest"><img src="https://img.shields.io/github/v/release/LucaZiegler/mac-snipping-tool?style=flat-square" alt="Latest release"></a>
  <a href="https://github.com/LucaZiegler/mac-snipping-tool/actions/workflows/ci.yml"><img src="https://img.shields.io/github/actions/workflow/status/LucaZiegler/mac-snipping-tool/ci.yml?branch=main&style=flat-square&label=build" alt="Build status"></a>
  <img src="https://img.shields.io/badge/macOS-14%2B-blue?style=flat-square" alt="macOS 14+">
  <img src="https://img.shields.io/badge/Swift-5.10%2B-orange?style=flat-square" alt="Swift 5.10+">
  <a href="LICENSE"><img src="https://img.shields.io/github/license/LucaZiegler/mac-snipping-tool?style=flat-square" alt="MIT license"></a>
</p>

<p align="center">
  <b>English</b> · <a href="README.de.md">Deutsch</a>
</p>

<p align="center">
  <img src="docs/images/editor-light.png" alt="Snipping Tool for Mac: editor with pen, highlighter, arrow and text annotations">
</p>

## Why?

macOS screenshots (`⌘⇧4`, `⌘⇧5`) save files to your desktop, show a tiny floating thumbnail and make you hold <kbd>Control</kbd> if you want the clipboard instead. If you come from Windows, you are used to something simpler: **snip, and it is already in the clipboard**, with a small editor one click away.

This app brings that workflow to the Mac, with the look and layout of the Windows 11 Snipping Tool, as a small native Swift app with no dependencies.

## Features

- **Global shortcut**: <kbd>⌃ Control</kbd> <kbd>⇧ Shift</kbd> <kbd>S</kbd> by default (configurable, works with no window open)
- **Four snip modes**: rectangle, window, full screen and freeform, on a frozen, dimmed screen like on Windows
- **Straight to the clipboard** after every snip (PNG + TIFF), and focus goes back to the app you came from so you can paste right away
- **Automatic save** of the original to `~/Pictures/Screenshots` (can be turned off, folder can be changed)
- **Notification** in the lower right corner with a preview; click it to open the editor
- **Editor** with ballpoint pen and highlighter (Windows Ink palette), eraser, shapes (rectangle, ellipse, line, arrow), text, ruler, crop, undo/redo and zoom
- **Text actions** (on-device OCR via Apple Vision): copy all or selected text, quick-redact email addresses and phone numbers
- **Text extractor**: select any area on screen and its text goes to the clipboard
- **Delay timer** (3, 5 or 10 seconds), snip outline, multiple windows, light/dark/system theme
- **Menu bar item** and **launch at login**, so the shortcut is always available
- Save as PNG or JPEG, share, print, open existing images

<table>
  <tr>
    <td><img src="docs/images/overlay-toolbar.png" alt="Snip mode toolbar"></td>
    <td><img src="docs/images/toast.png" alt="Screenshot copied notification" width="320"></td>
  </tr>
  <tr>
    <td><img src="docs/images/landing.png" alt="Main window"></td>
    <td><img src="docs/images/pen-flyout.png" alt="Pen color and size flyout" width="240"></td>
  </tr>
</table>

> [!NOTE]
> The interface is currently in **German**, using the same wording as the German version of Windows. An English localization is on the [roadmap](#roadmap); contributions are welcome.

## Install

### Download

1. Download `Snipping-Tool.zip` from the [latest release](https://github.com/LucaZiegler/mac-snipping-tool/releases/latest).
2. Unzip it and move **Snipping Tool.app** to `/Applications`.
3. Open it. The release builds are not notarized by Apple (see [FAQ](#faq)), so the first launch needs one extra step:
   - **System Settings › Privacy & Security**, scroll down, click **Open Anyway**, or
   - run `xattr -dr com.apple.quarantine "/Applications/Snipping Tool.app"` once.

### Build from source

Requires macOS 14 or later and Xcode 15.3+ (or the Swift 5.10+ command line tools).

```bash
git clone https://github.com/LucaZiegler/mac-snipping-tool.git
cd mac-snipping-tool
./build.sh            # builds "build/Snipping Tool.app"
./build.sh install    # same, then copies it to /Applications
```

## First launch

macOS asks for **Screen & System Audio Recording** permission the first time you snip. Allow it under **System Settings › Privacy & Security › Screen & System Audio Recording**, then restart the app.

## Usage

| Action | Shortcut |
| --- | --- |
| New snip (from anywhere) | <kbd>⌃</kbd> <kbd>⇧</kbd> <kbd>S</kbd> (configurable) |
| New snip (in the app) | <kbd>⌘</kbd> <kbd>N</kbd> |
| Text extractor | <kbd>⌘</kbd> <kbd>⇧</kbd> <kbd>T</kbd> |
| Cancel a snip | <kbd>Esc</kbd> or right-click |
| Copy | <kbd>⌘</kbd> <kbd>C</kbd> |
| Save as | <kbd>⌘</kbd> <kbd>S</kbd> |
| Undo / redo | <kbd>⌘</kbd> <kbd>Z</kbd> / <kbd>⌘</kbd> <kbd>⇧</kbd> <kbd>Z</kbd> or <kbd>⌘</kbd> <kbd>Y</kbd> |
| Zoom in / out / 100 % / fit | <kbd>⌘</kbd> <kbd>+</kbd> / <kbd>⌘</kbd> <kbd>−</kbd> / <kbd>⌘</kbd> <kbd>0</kbd> / <kbd>⌘</kbd> <kbd>9</kbd> |
| Apply / cancel crop | <kbd>Return</kbd> / <kbd>Esc</kbd> |
| Straight line, square, 45° | hold <kbd>⇧</kbd> while drawing |
| Rotate the ruler | scroll over it |

Click a selected pen, highlighter, eraser, shape or text tool again to open its options.

## Settings

<img src="docs/images/settings.png" alt="Settings page" width="600">

| Setting | Default |
| --- | --- |
| Automatically copy changes | On |
| Automatically save original screenshots | On, `~/Pictures/Screenshots` |
| Ask to save edited screenshots | On |
| Multiple windows | Off |
| Snip outline (color, thickness) | Off |
| Shortcut | <kbd>⌃</kbd> <kbd>⇧</kbd> <kbd>S</kbd> |
| Launch at login | Off |
| App theme | System |

## FAQ

<details>
<summary><b>Can I use <kbd>⌘⇧4</kbd> or <kbd>⌘⇧S</kbd> as the shortcut?</b></summary>

Yes, pick it in Settings. <kbd>⌘⇧4</kbd> and <kbd>⌘⇧5</kbd> belong to macOS: turn them off first under **System Settings › Keyboard › Keyboard Shortcuts › Screenshots**. <kbd>⌘⇧S</kbd> is "Save As" in most apps, which is why it is not the default.
</details>

<details>
<summary><b>Why does macOS keep asking about screen recording?</b></summary>

macOS 15 and later re-confirm screen recording access for apps from time to time. Also, builds signed without a developer certificate (like `./build.sh` by default) get a new identity with every build, so macOS asks again after each rebuild. Set `SIGN_ID` to a certificate name to keep the permission: `SIGN_ID="Apple Development: …" ./build.sh`.
</details>

<details>
<summary><b>Why isn't the app notarized?</b></summary>

Notarization requires a paid Apple Developer account. Until then, release builds are ad-hoc signed and you need the one-time "Open Anyway" step above. You can always build it yourself from source.
</details>

<details>
<summary><b>Does it send anything over the network?</b></summary>

No. Screenshots, OCR (Apple Vision) and settings stay on your Mac. The app makes no network requests.
</details>

<details>
<summary><b>The shortcut does nothing.</b></summary>

The app has to be running (look for the scissors in the menu bar). Turn on **Launch at login** so it is always there. If another app already uses the shortcut, Settings shows a warning: choose a different one.
</details>

## Roadmap

- [ ] Screen recording (video)
- [ ] English localization (and others)
- [ ] Scrolling screenshots
- [ ] Color picker
- [ ] Homebrew cask
- [ ] Signed and notarized releases

Ideas and bug reports: [open an issue](https://github.com/LucaZiegler/mac-snipping-tool/issues/new/choose).

## Contributing

Pull requests are welcome. See [CONTRIBUTING.md](CONTRIBUTING.md) for how to build, the project structure and the conventions.

## Disclaimer

This is an independent open-source project. It is **not affiliated with, endorsed by or sponsored by Microsoft**. "Windows" and "Snipping Tool" are trademarks of Microsoft Corporation. The app contains no Microsoft code, icons, fonts or other assets: the UI is drawn with SwiftUI and SF Symbols.

## License

[MIT](LICENSE)
