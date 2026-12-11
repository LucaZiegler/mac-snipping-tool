# Contributing

Thanks for helping! Bug reports, ideas and pull requests are all welcome.

## Before you start

- **Bugs and ideas**: [open an issue](https://github.com/LucaZiegler/mac-snipping-tool/issues/new/choose) first, so we can agree on the approach before you put time into code.
- **Small fixes** (typos, obvious bugs) can go straight to a pull request.

## Build and run

Requirements: macOS 14+, Xcode 15.3+ or the Swift 5.10+ command line tools. There are no third-party dependencies.

```bash
swift build                                   # debug build
./build.sh                                    # release app bundle in build/
open "build/Snipping Tool.app"
```

You can also open `Package.swift` in Xcode.

To refresh the README images from the real views (no screen-recording permission needed):

```bash
swift build -c release
.build/release/SnippingTool --render-screenshots "$PWD/docs/images"
```

## Project structure

| File | What it does |
| --- | --- |
| `AppDelegate.swift` | App start, menu bar item, main menu, shortcut snips |
| `SnipOverlay.swift` | Frozen-screen overlay, snip modes, overlay toolbar |
| `ScreenCapture.swift` | ScreenCaptureKit capture, window list, permission prompt |
| `MainWindow.swift` | Window with the custom title bar, window sizing |
| `MainView.swift` | Toolbar, landing page, text actions bar, flyout contents |
| `FlyoutPresenter.swift` | Flyouts as popup windows that can extend past the main window |
| `CanvasView.swift` | Editor canvas: drawing, eraser, crop, ruler, text tool |
| `EditorModel.swift` | Editor state, undo/redo, save, share, print, zoom |
| `Annotations.swift` | Annotation types, drawing, hit testing, rendering |
| `TextScan.swift` | OCR (Vision), quick redaction, text extractor |
| `SettingsView.swift` / `Settings.swift` | Settings page and stored preferences |
| `Theme.swift` | Windows 11 colors and controls (buttons, toggle, slider, menus) |
| `Toast.swift` | "Screenshot copied" notification |
| `HotKey.swift` | Global shortcut through the Carbon hot-key API |

## Guidelines

- **Look and feel**: the goal is the Windows 11 Snipping Tool. Match its layout, wording and behavior; for colors use the values in `Palette` (`Theme.swift`).
- **No Microsoft assets**: do not add icons, fonts, images or code taken from Windows or the Snipping Tool package. Use SF Symbols or draw it yourself.
- **UI text** is German for now and follows the German Windows wording. If you add strings, keep them easy to localize later.
- **Code style**: Swift API Design Guidelines, 4 spaces, no force unwraps outside of setup code. Keep the app dependency-free.
- **Privacy**: no network requests, no analytics.
- Keep pull requests focused on one change, describe what you tested and add a screenshot for UI changes.
- Add a line to `CHANGELOG.md` under **Unreleased**.

## Releases

Maintainers tag `vX.Y.Z` on `main`. The release workflow builds the app and attaches `Snipping-Tool.zip` to a GitHub release.
