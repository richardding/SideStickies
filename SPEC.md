# SideStickies — Product & Technical Specification (SPEC)

> **Positioning**: A lightweight, completely offline native macOS sticky notes utility. It lives in the Menu Bar and docks color-coded ribbons along the right edge of the screen—click any ribbon to slide out its note card and capture ideas or to-dos anytime.

---

## 1. Project Overview

| Dimension | Specification |
|---|---|
| **Project Name** | `SideStickies` |
| **Platform** | macOS (Apple Silicon native, macOS 14+ deployment target, built with Swift 6 / Command Line Tools) |
| **Tech Stack** | Swift + SwiftUI + AppKit (`NSStatusItem`, `NSPanel`, `NSTextView`), built via **SwiftPM** with a `.app` bundling script (**no full Xcode installation required**) |
| **Runtime Model** | Local-first, zero third-party dependencies, zero background network traffic (only contacts GitHub Releases on manual **Check for Updates…**), Menu Bar resident (no Dock icon, `LSUIElement = true`) |
| **Data Storage** | Local JSON files (`~/Library/Application Support/SideStickies/`) with debounced atomic writes |
| **Visual References** | P0 interaction & card design: `docs/references/p0-edge-ribbon-note.png`; P1 paper skins: `docs/references/p1-note-styles.png` |

---

## 2. Scope (MVP Boundaries)

### P0 — Must-Have (MVP v1)
1. **Menu Bar Resident App & Settings Menu**
   - Shows an icon in the top Menu Bar on launch without appearing in the Dock.
   - Clicking the Menu Bar icon opens a management/configuration menu: New Note, Notes list submenu, Font & Font Size selection, Card Opacity, Ribbon Position, Show/Hide Edge Ribbons, Language switcher (`English` / `中文`), Check for Updates, and Quit.
2. **Right-Edge Docked Ribbons (Edge Ribbons)**
   - Each note displays a slim rounded colored ribbon along the right edge of the screen (matching the note's theme color), stacked vertically.
   - **Always floats above all windows** (including across desktop Spaces and over full-screen apps) without getting obscured.
   - Hovering expands the ribbon slightly and shows the note title tooltip; clicking smoothly slides out the corresponding note card.
   - Right-click context menu on ribbons: expand/collapse, reorder up/down, nudge vertical docking position, create a new note, or delete the note (keeping future left/right edge docking extensible).
3. **Floating Sticky Note Card (see `p0-edge-ribbon-note.png`)**
   - **Always floats above all windows**: expanded cards stay on top while interacting with other apps (making side-by-side note taking effortless) and only retract when explicitly collapsed or on `Esc`.
   - Borderless rounded floating card with soft shadow:
     - **Header Bar**: Editable bold title + generous top-right collapse button `>`.
     - **Body Editor**:
       - Smooth native **English and CJK IME support** (no dropped characters or broken cursor during composition);
       - **Checklist Support**: typing `[] ` (or `【】 `) at line start converts into an interactive checkbox `☐`; clicking toggles completion `☑` (strikethrough + muted color); pressing Enter continues the list, and pressing Enter on an empty checkbox exits the list;
       - **Instant Auto-Save** (debounced atomic saves while typing—no manual `⌘S` needed).
     - **Footer Bar** (below subtle divider):
       - Left: **Color Swatch Dot** (switches note color across the pastel palette and updates the edge ribbon in sync);
       - Next to color dot: **Visibility Scope Pill** (`All Spaces` across all desktop Spaces / `This Space` bound to the current desktop Space);
       - Right: **Last-Edited Timestamp** (`yyyy-MM-dd HH:mm`) + **Delete Button** (with inline confirmation to prevent accidental deletion).
   - **Quick Actions**:
     - `Esc`: Immediately collapse the currently open note back to the right edge;
     - Global shortcut `⌃⌥N`: Create and open a new note from any app.
4. **Font Customization (Core P0 Requirement)**
   - Supports choosing **any installed system font** (both Latin and CJK fonts such as SF Pro, PingFang SC, etc.) and adjusting **font size**.
   - Global default font and size configured from the Menu Bar, with per-note override fields reserved in the data model.
5. **Local Persistence & Localization**
   - Note content, titles, colors, sort order, visibility scope, font settings, and UI language are persisted locally and fully restored on relaunch.
   - First launch automatically creates a welcome note demonstrating ribbon clicks, `[] ` checklists, `⌃⌥N`, and `Esc`.
   - Default UI language is **English**, with instant runtime switching between **English** and **中文** via the Menu Bar dropdown.

### P1 — Future Iterations
1. **Note Styles / Skin System (see `p1-note-styles.png`)**
   - Abstract `NoteStyle` rendering layer to expand beyond solid colors:
     - Classic Solid (P0 default)
     - Lined Paper
     - Soft Gradient (with top accent dots)
     - Ring Binder / Washi Tape
     - Decorative sticker/illustration corner themes (extensible theme packs)
2. **Quality-of-Life Enhancements (As Needed)**
   - Left/right screen-edge docking toggle, multi-display pinning or follow-cursor options;
   - Per-note auto-collapse vs. stay-pinned toggle;
   - Note search and trash/undo history.

### Explicitly Out of Scope
- Markdown export
- User accounts or cloud sync (iCloud / custom backend)
- Rich text formatting (embedded images, tables, complex RTF)
- Cross-platform support (Windows / Linux / iOS)

---

## 3. Core Interaction Flow

```text
[Launch App]
   ├── Resides in the Menu Bar (custom vector template icon)
   └── Color-coded ribbons dock along the right screen edge (always on top)

[Click Menu Bar Icon]
   └── Opens native dropdown menu (New Note, Notes list, Font/Size, Opacity, Position, Language, Quit)

[Click an Edge Ribbon]
   └── Corresponding sticky note card slides out smoothly from the right edge and focuses for input
        ├── Type English/CJK text / type "[] " for checklists / click boxes to check off
        ├── Change color, toggle All Spaces / This Space, view edited time, or delete in the footer
        └── Click top-right ">" or press "Esc" → smoothly collapses back to the edge ribbon

[Press ⌃⌥N in Any App]
   └── Creates and opens a new note immediately; edits auto-save locally
```

---

## 4. Technical Architecture

### 4.1 Windowing & System Integration (AppKit + SwiftUI Hybrid)
SwiftUI drives the internal card and popover UI, while AppKit handles system-level window behavior and low-level text input:

| Module | Implementation | Key Considerations |
|---|---|---|
| **Menu Bar Entry** | `NSStatusItem` + `NSMenu` + `NSPopover` | More predictable than SwiftUI `MenuBarExtra`; combines native menus with a searchable font picker popover |
| **Edge Ribbon Panel** | Borderless transparent `NSPanel` (`.nonactivatingPanel`, floating level, `collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]`) | Anchored to `screen.frame.maxX`, floats over regular and full-screen windows without stealing focus |
| **Sticky Card Panel** | Borderless rounded `NSPanel` (`.nonactivatingPanel`, `isFloatingPanel = true`, `hidesOnDeactivate = false`, `.fullScreenAuxiliary`) | Stays floating above all windows without calling `NSApp.activate(ignoringOtherApps:)` so macOS Space switching works on the first attempt; handles editing shortcuts via `performKeyEquivalent` |
| **Body Editor** | AppKit `NSTextView` (`NSViewRepresentable`) | Ensures 100% reliable CJK IME candidate positioning and `markedText` composition alongside clickable checkboxes and arbitrary font families |
| **Global Shortcut `⌃⌥N`** | Carbon `RegisterEventHotKey` | Works reliably without requesting macOS Accessibility permission |
| **Style Extension Layer (P1)** | `NoteBackgroundView` + `NoteStyleID` | P0 implements `.classic`; P1 adds `.lined` / `.gradient` / `.binder` / `.tape` without touching the editor |

### 4.2 Data Model & Local Storage
Storage directory: `~/Library/Application Support/SideStickies/`
- `notes.json`: Array of sticky notes (written atomically to prevent data loss on crash)
- `settings.json`: Global preferences (default font family, font size, ribbon vertical anchor ratio, card opacity, ribbons visibility, global hotkey flag, UI language)

Core data model (overview):
```swift
struct StickyNote: Codable, Identifiable {
    var id: UUID
    var title: String
    var content: String              // Supports "☐ " / "☑ " checklist lines
    var color: NoteColor             // Pastel palette (yellow/white/mint/sky/blush/lavender/peach)
    var style: NoteStyleID           // P0 default .classic; P1 paper skins
    var visibility: VisibilityScope  // .everywhere | .currentSpace
    var boundSpaceID: UInt64?        // Bound macOS Space ID when .currentSpace
    var fontName: String?            // nil inherits global default font
    var fontSize: Double?            // nil inherits global default size
    var sortOrder: Int               // Vertical ribbon order along screen edge
    var createdAt: Date
    var updatedAt: Date
}
```

### 4.3 Project Structure (SwiftPM)
```text
SideStickies/
├── Package.swift                  # macOS 14+ executable target (no Xcode required)
├── SPEC.md                        # This specification document
├── docs/
│   └── references/
│       ├── p0-edge-ribbon-note.png
│       └── p1-note-styles.png
├── scripts/
│   ├── build-app.sh               # swift build + SideStickies.app bundler (Info.plist + icon)
│   └── generate-icon.swift        # Generates AppIcon.icns
└── Sources/SideStickies/
    ├── App/                       # AppDelegate, MenuBarController, HotKeyManager, SpaceTracker, UpdateManager
    ├── Models/                    # StickyNote, AppSettings, NoteColor, Localization
    ├── Storage/                   # NoteStore (debounced atomic JSON persistence)
    ├── Windows/                   # EdgeRibbonPanel, StickyCardPanel, WindowCoordinator
    └── Views/                     # RibbonStripView, StickyCardView, ChecklistTextView, SettingsPopoverView
```

---

## 5. Phased Development Plan

- **Milestone 1 (Skeleton + Ribbon Expand/Collapse)**: Initialize `Package.swift` and `build-app.sh`; implement Menu Bar icon, right-edge colored ribbons, smooth note card slide-out/collapse, and `Esc` dismissal.
- **Milestone 2 (Core Editing + Persistence)**: Implement title editing, IME-safe body editor with `[] ` checklist checkboxes, debounced atomic saving, timestamps, synced color switching, creation, and deletion.
- **Milestone 3 (Fonts + Global HotKey + Polish)**: Add system font/size picker, `⌃⌥N` global hotkey, ribbon context menu sorting/positioning, per-Space visibility isolation, language switching, and welcome note.
- **Milestone 4 (P1 Note Themes)**: Implement lined paper, soft gradient, ring binder, and washi tape styles per `p1-note-styles.png`.

---

## 6. P0 Acceptance Criteria

- [x] `scripts/build-app.sh` builds `SideStickies.app`, launches cleanly with no Dock icon, and resides in the Menu Bar.
- [x] Right screen edge displays color-coded ribbons; clicking smoothly opens the note card, and clicking `>` or pressing `Esc` collapses it.
- [x] Both ribbons and expanded note cards stay floating above other windows (including full-screen apps) without disrupting Space switching.
- [x] English and CJK IMEs (Rime / macOS Pinyin) type smoothly without dropped characters or broken composition.
- [x] Typing `[] ` or `【】 ` creates interactive checklist checkboxes that toggle on click.
- [x] System font, font size, opacity, ribbon position, and UI language (`English` / `中文`) can be configured from the Menu Bar, take effect immediately, and persist across restarts.
- [x] Footer supports color switching (synced with ribbon color), `All Spaces` / `This Space` toggle, last-edited timestamp, and confirmed deletion.
- [x] Pressing `⌃⌥N` in any app creates and opens a new note immediately.
- [x] Quitting and relaunching `SideStickies.app` restores all notes, ordering, colors, and settings intact.
