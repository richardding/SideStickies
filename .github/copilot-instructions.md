# Copilot Code Review Guidelines (SideStickies)

SideStickies is a pure native macOS utility built with Swift 6, SwiftUI, AppKit, and SwiftPM—completely offline with zero third-party dependencies. Please reply in **English**, prioritize findings by impact, and focus on substantive bugs or regressions rather than stylistic nitpicks.

## Key Review Areas

1. **Main Thread & Concurrency**
   - UI components, `NoteStore`, and `WindowCoordinator` must be accessed on `@MainActor`.
   - Check closures in `Timer`, `DispatchQueue`, `NotificationCenter`, Combine sinks, and `NSEvent` monitors for retain cycles (`[weak self]`) and proper observer/monitor cleanup.
2. **Window Behavior (`NSPanel`)**
   - Both sticky note and edge ribbon panels must remain **non-activating** (`.nonactivatingPanel`) and floating above standard windows. Never call `NSApp.activate(ignoringOtherApps:)` when opening or focusing a sticky card, as doing so breaks macOS Space switching on the first attempt.
   - Whenever `collectionBehavior` is modified, verify that both `All Spaces` (`.everywhere`) and `This Space` (`.currentSpace`) scopes still behave accurately.
3. **CJK IME Compatibility**
   - While `NSTextView` has active `markedText` (IME composition), never overwrite its text, reset selection ranges, or trigger restyling that interrupts composition.
4. **Data Persistence**
   - Reads and writes for `notes.json` and `settings.json` must remain **atomic** and **backward-compatible**: newly added fields must provide sensible defaults so older JSON files continue to decode cleanly.
   - The maximum note limit (`NoteStore.maxNoteCount` = 12) must not be bypassed.
5. **Private APIs & OS Compatibility**
   - `SpaceTracker` resolves private SkyLight symbols via `dlsym` and must gracefully handle `nil` symbols without crashing.
   - The deployment target is macOS 14+; do not introduce newer OS APIs without proper availability checks.
6. **Privacy & Network Restrictions**
   - This app is strictly **local-first with zero background network traffic**: never add telemetry, analytics, third-party SDKs, or automatic background polling. The only permitted network call is the user-initiated `UpdateManager` request to GitHub Releases (`api.github.com` / `github.com`), which must validate HTTPS hosts and avoid shell injection when swapping the app bundle.

## Code Style & Localization

- Prefer SwiftUI for views; drop down to AppKit only when system-level window behavior or IME stability requires it.
- Keep SwiftUI views small and composable to avoid compiler type-checking timeouts.
- Route all user-facing copy through `L10n` / `AppLanguage` (defaulting to English, with Chinese selectable from the Menu Bar `Language` submenu).
- Never commit build artifacts such as `dist/` or `.build/`.

## Out-of-Scope Comments

- Do not suggest adding third-party dependencies or external frameworks.
- Do not ask for unit tests for small SwiftUI views (the project currently does not include a test target).
