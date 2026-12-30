<p align="center">
  <img src="docs/app-icon.png" width="112" height="112" alt="SideStickies Icon" />
</p>

<h1 align="center">SideStickies</h1>

<p align="center">
  A lightweight, fully offline native macOS screen-edge sticky notes app (Swift + SwiftUI + AppKit)
</p>

---

## Features

- **Right-Edge Ribbon Docking**: Slim, concave-filleted color ribbons docked along the right edge of your screen (one per note, up to 12 notes) that stay out of your way. Click any ribbon to smoothly slide out its note card, top-aligned with the corresponding ribbon.
- **Always on Top & Non-Activating**: Built with non-activating floating `NSPanel` windows so ribbons and note cards float above regular and full-screen apps without stealing foreground focus or interfering with macOS Space switching.
- **Per-Space Visibility Isolation**: Toggle each note individually between **`All Spaces`** and **`This Space`**. Notes bound to a specific desktop Space—along with their ribbons—only appear in that Space.
- **Multilingual Input & Checklists**: Native `NSTextView` editor with smooth CJK IME support (macOS Pinyin / Rime). Type `[] ` (or `【】 `) at the start of a line to insert a clickable checkbox `☐ `, complete with strikethrough toggling and auto-continuation on Enter.
- **Flexible Customization**:
  - 7 soft pastel note colors; creating a new note randomly picks a color different from the current note;
  - Native Menu Bar dropdown: manage notes via a submenu, pick any installed system font and size, adjust card background opacity (60%–100%), adjust ribbon vertical position, switch UI language (`English` / `中文`), and check for updates;
  - Menu Bar icon automatically dims when no notes are visible in the current Space.
- **Global Shortcut & Privacy-First**: Press `⌃⌥N` from any app to create a new note (powered by Carbon HotKey—no Accessibility permission required). Changes are atomically saved locally to `~/Library/Application Support/SideStickies/` with zero background network requests (the app only contacts GitHub Releases when you manually click **Check for Updates…**).
- **One-Click In-App Updates**: Click **Check for Updates…** in the Menu Bar to check GitHub Releases, download the latest archive with integrity verification, replace the app bundle atomically, and relaunch automatically (falling back to opening the Release page if the app location isn't writable).

## Shortcuts & Interactions

| Action | Shortcut / Interaction |
|---|---|
| Create a new note from anywhere | `⌃⌥N` (or click the bottom `+` ribbon / Menu Bar) |
| Expand / collapse a note | Click its edge ribbon, click `>` in the top-right corner, or press `Esc` |
| Create a checklist item | Type `[] ` or `【】 ` at the start of a line; click `☐` to toggle |
| Reorder or reposition ribbons | Right-click a ribbon, or use Menu Bar → `Ribbon Position` |
| Blur the note (keep floating) | Click anywhere on the desktop, on a ribbon, or on the Menu Bar icon |

## Installation & Usage

### Option 1: Download a Release (Apple Silicon)
Download the latest `SideStickies-*-arm64.zip` (e.g., `SideStickies-0.2.1-arm64.zip`) from [Releases](https://github.com/richardding/SideStickies/releases), unzip it, drag `SideStickies.app` into `/Applications`, and launch it.

> If macOS shows an "Unidentified Developer" warning on first launch (the app is locally ad-hoc signed), run once:
> ```bash
> xattr -cr /Applications/SideStickies.app
> ```
> Or go to **System Settings → Privacy & Security** and click **Open Anyway**.

### Option 2: Build from Source (No Xcode Required)
Requires macOS 14+ and Apple Command Line Tools (Swift 6):

```bash
git clone https://github.com/richardding/SideStickies.git
cd SideStickies
./scripts/build-app.sh release
open dist/SideStickies.app
```

## Documentation & Roadmap
See [SPEC.md](SPEC.md) for the full product specification and P1 visual theme roadmap.

## License
[MIT](LICENSE)
