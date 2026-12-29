import Combine
import Foundation

@MainActor
final class NoteStore: ObservableObject {
    static let maxNoteCount = 12

    @Published var notes: [StickyNote] = []
    @Published var settings: AppSettings = AppSettings()
    @Published var activeNoteID: UUID? = nil
    @Published var currentSpaceID: UInt64 = SpaceTracker.currentActiveSpaceID()

    var canCreateMoreNotes: Bool {
        notes.count < Self.maxNoteCount
    }

    var visibleNotes: [StickyNote] {
        let existingSpaces = SpaceTracker.allExistingSpaceIDs()
        return notes.filter { note in
            isNoteVisible(note, inSpace: currentSpaceID, existingSpaces: existingSpaces)
        }
    }

    func isNoteVisibleInCurrentSpace(_ note: StickyNote) -> Bool {
        isNoteVisible(note, inSpace: currentSpaceID, existingSpaces: SpaceTracker.allExistingSpaceIDs())
    }

    private func isNoteVisible(_ note: StickyNote, inSpace spaceID: UInt64, existingSpaces: Set<UInt64>) -> Bool {
        switch note.visibility {
        case .everywhere:
            return true
        case .currentSpace:
            guard let bound = note.boundSpaceID, bound != 0 else { return true }
            if !existingSpaces.isEmpty && !existingSpaces.contains(bound) {
                // Bound space was closed by user; keep note reachable so it's never lost
                return true
            }
            return bound == spaceID
        }
    }

    func refreshActiveSpace() {
        let latest = SpaceTracker.currentActiveSpaceID()
        if latest != 0 && latest != currentSpaceID {
            currentSpaceID = latest
        }
    }

    private let baseDirectory: URL
    private let notesFileURL: URL
    private let settingsFileURL: URL
    private var saveWorkItem: DispatchWorkItem?
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    init(baseDirectory: URL? = nil) {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let dir = baseDirectory ?? appSupport.appendingPathComponent("SideStickies", isDirectory: true)
        self.baseDirectory = dir
        self.notesFileURL = dir.appendingPathComponent("notes.json")
        self.settingsFileURL = dir.appendingPathComponent("settings.json")

        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        enc.dateEncodingStrategy = .iso8601
        self.encoder = enc

        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .iso8601
        self.decoder = dec

        loadFromDisk()
    }

    var activeNote: StickyNote? {
        guard let activeNoteID else { return nil }
        return notes.first(where: { $0.id == activeNoteID })
    }

    func effectiveFontName(for note: StickyNote) -> String? {
        note.fontName ?? settings.defaultFontName
    }

    func effectiveFontSize(for note: StickyNote) -> Double {
        note.fontSize ?? settings.defaultFontSize
    }

    // MARK: - CRUD

    @discardableResult
    func createNote(color: NoteColor? = nil) -> StickyNote? {
        guard canCreateMoreNotes else { return nil }
        let nextColor: NoteColor
        if let color {
            nextColor = color
        } else {
            let excludedColor = activeNote?.color ?? notes.last?.color
            let candidates = NoteColor.allCases.filter { $0 != excludedColor }
            nextColor = candidates.randomElement() ?? .yellow
        }
        let note = StickyNote(
            title: L10n(settings.language).defaultNoteTitle,
            content: "",
            color: nextColor,
            style: .classic,
            visibility: .everywhere,
            sortOrder: notes.count
        )
        notes.append(note)
        normalizeSortOrder()
        scheduleSave()
        return note
    }

    func updateTitle(id: UUID, title: String) {
        guard let idx = notes.firstIndex(where: { $0.id == id }) else { return }
        guard notes[idx].title != title else { return }
        notes[idx].title = title
        notes[idx].updatedAt = Date()
        scheduleSave()
    }

    func updateContent(id: UUID, content: String) {
        guard let idx = notes.firstIndex(where: { $0.id == id }) else { return }
        guard notes[idx].content != content else { return }
        notes[idx].content = content
        notes[idx].updatedAt = Date()
        scheduleSave()
    }

    func updateColor(id: UUID, color: NoteColor) {
        guard let idx = notes.firstIndex(where: { $0.id == id }) else { return }
        notes[idx].color = color
        notes[idx].updatedAt = Date()
        scheduleSave()
    }

    func toggleVisibility(id: UUID) {
        guard let idx = notes.firstIndex(where: { $0.id == id }) else { return }
        let next = notes[idx].visibility.toggled
        notes[idx].visibility = next
        if next == .currentSpace {
            refreshActiveSpace()
            notes[idx].boundSpaceID = currentSpaceID
        } else {
            notes[idx].boundSpaceID = nil
        }
        notes[idx].updatedAt = Date()
        scheduleSave()
    }

    func deleteNote(id: UUID) {
        notes.removeAll(where: { $0.id == id })
        if activeNoteID == id {
            activeNoteID = nil
        }
        normalizeSortOrder()
        saveImmediately()
    }

    func moveNote(id: UUID, delta: Int) {
        guard let idx = notes.firstIndex(where: { $0.id == id }) else { return }
        let target = max(0, min(notes.count - 1, idx + delta))
        guard target != idx else { return }
        let item = notes.remove(at: idx)
        notes.insert(item, at: target)
        normalizeSortOrder()
        scheduleSave()
    }

    // MARK: - Settings

    func setDefaultFont(family: String?) {
        let normalized = (family == FontCatalog.systemDefaultID || family?.isEmpty == true) ? nil : family
        settings.defaultFontName = normalized
        scheduleSave()
    }

    func setDefaultFontSize(_ size: Double) {
        settings.defaultFontSize = max(11, min(26, (size * 2).rounded() / 2))
        scheduleSave()
    }

    func nudgeRibbonPosition(deltaRatio: Double) {
        settings.ribbonVerticalRatio = max(0.05, min(0.75, settings.ribbonVerticalRatio + deltaRatio))
        scheduleSave()
    }

    func setRibbonVerticalRatio(_ ratio: Double) {
        settings.ribbonVerticalRatio = max(0.05, min(0.75, ratio))
        scheduleSave()
    }

    func setRibbonsVisible(_ visible: Bool) {
        settings.ribbonsVisible = visible
        scheduleSave()
    }

    func setCardOpacity(_ opacity: Double) {
        settings.cardOpacity = max(0.50, min(1.0, opacity))
        scheduleSave()
    }

    func setLanguage(_ language: AppLanguage) {
        guard settings.language != language else { return }
        settings.language = language
        scheduleSave()
    }

    // MARK: - Persistence

    private func normalizeSortOrder() {
        for i in notes.indices {
            notes[i].sortOrder = i
        }
    }

    private func loadFromDisk() {
        ensureDirectoryExists()
        if let data = try? Data(contentsOf: settingsFileURL),
           let decoded = try? decoder.decode(AppSettings.self, from: data) {
            self.settings = decoded
        }

        if FileManager.default.fileExists(atPath: notesFileURL.path),
           let data = try? Data(contentsOf: notesFileURL),
           let decoded = try? decoder.decode([StickyNote].self, from: data) {
            var loaded = decoded.sorted(by: { $0.sortOrder < $1.sortOrder })
            let spaceNow = SpaceTracker.currentActiveSpaceID()
            for i in loaded.indices where loaded[i].visibility == .currentSpace && loaded[i].boundSpaceID == nil {
                loaded[i].boundSpaceID = spaceNow
            }
            self.notes = loaded
        } else {
            self.notes = [StickyNote.welcomeNote(language: settings.language)]
            saveImmediately()
        }
    }

    func scheduleSave() {
        saveWorkItem?.cancel()
        let item = DispatchWorkItem { [weak self] in
            self?.saveImmediately()
        }
        saveWorkItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25, execute: item)
    }

    func saveImmediately() {
        saveWorkItem?.cancel()
        saveWorkItem = nil
        ensureDirectoryExists()
        if let notesData = try? encoder.encode(notes) {
            try? notesData.write(to: notesFileURL, options: .atomic)
        }
        if let settingsData = try? encoder.encode(settings) {
            try? settingsData.write(to: settingsFileURL, options: .atomic)
        }
    }

    private func ensureDirectoryExists() {
        try? FileManager.default.createDirectory(at: baseDirectory, withIntermediateDirectories: true)
    }
}
