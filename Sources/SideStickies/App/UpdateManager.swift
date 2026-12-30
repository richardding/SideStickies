import AppKit
import CryptoKit
import Foundation

@MainActor
final class UpdateManager: ObservableObject {
    enum Status: Equatable {
        case idle
        case checking
        case downloading
    }

    @Published private(set) var status: Status = .idle

    private let store: NoteStore
    private let coordinator: WindowCoordinator

    private static let repoOwner = "richardding"
    private static let repoName = "SideStickies"
    private nonisolated static let expectedBundleID = "com.richardding.SideStickies"
    private static let latestReleaseAPIURL = URL(string: "https://api.github.com/repos/\(repoOwner)/\(repoName)/releases/latest")!
    private static let latestReleaseWebURL = URL(string: "https://github.com/\(repoOwner)/\(repoName)/releases/latest")!
    private static let releasesPageURL = URL(string: "https://github.com/\(repoOwner)/\(repoName)/releases")!

    init(store: NoteStore, coordinator: WindowCoordinator) {
        self.store = store
        self.coordinator = coordinator
    }

    var currentVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.0.0"
    }

    func checkForUpdates() {
        guard status == .idle else { return }
        status = .checking
        coordinator.blurCardIfExpanded(deactivateApp: false)

        Task { [weak self] in
            guard let self else { return }
            await self.performCheck()
        }
    }

    // MARK: - Check Flow

    private func performCheck() async {
        let l10n = L10n(store.settings.language)
        do {
            let release = try await fetchLatestRelease()
            status = .idle

            let latestVersion = Self.normalizedVersion(release.tagName)
            let localVersion = Self.normalizedVersion(currentVersion)

            if Self.compareVersions(latestVersion, localVersion) > 0 {
                presentUpdateAvailableAlert(release: release, latestVersion: latestVersion, localVersion: localVersion)
            } else {
                presentUpToDateAlert(version: localVersion, l10n: l10n)
            }
        } catch {
            status = .idle
            presentErrorAlert(
                title: l10n.updateCheckFailedTitle,
                message: error.localizedDescription,
                fallbackURL: Self.releasesPageURL,
                l10n: l10n
            )
        }
    }

    private func fetchLatestRelease() async throws -> GitHubRelease {
        var request = URLRequest(url: Self.latestReleaseAPIURL)
        request.timeoutInterval = 15
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("SideStickies/\(currentVersion)", forHTTPHeaderField: "User-Agent")

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw UpdateError.invalidResponse
        }
        if (200...299).contains(http.statusCode) {
            return try JSONDecoder().decode(GitHubRelease.self, from: data)
        }
        // Fallback to github.com/releases/latest when shared proxy/NAT IPs hit api.github.com's 60/hr rate limit
        if http.statusCode == 403 || http.statusCode == 429 {
            return try await fetchLatestReleaseViaWebFallback()
        }
        throw UpdateError.httpStatus(http.statusCode)
    }

    private func fetchLatestReleaseViaWebFallback() async throws -> GitHubRelease {
        var request = URLRequest(url: Self.latestReleaseWebURL)
        request.timeoutInterval = 15
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("SideStickies/\(currentVersion)", forHTTPHeaderField: "User-Agent")

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            let code = (response as? HTTPURLResponse)?.statusCode ?? 0
            throw code > 0 ? UpdateError.httpStatus(code) : UpdateError.invalidResponse
        }

        let resolvedTag: String?
        if let decoded = try? JSONDecoder().decode(WebLatestRelease.self, from: data),
           !decoded.tagName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            resolvedTag = decoded.tagName
        } else if let finalURL = response.url,
                  let tag = Self.extractTagFromReleaseURL(finalURL) {
            resolvedTag = tag
        } else {
            resolvedTag = nil
        }

        guard let tagName = resolvedTag else {
            throw UpdateError.invalidResponse
        }

        let version = Self.normalizedVersion(tagName)
        let htmlUrl = "https://github.com/\(Self.repoOwner)/\(Self.repoName)/releases/tag/\(tagName)"

        #if arch(arm64)
        let zipName = "SideStickies-\(version)-arm64.zip"
        let downloadUrl = "https://github.com/\(Self.repoOwner)/\(Self.repoName)/releases/download/\(tagName)/\(zipName)"
        let assets = [
            GitHubRelease.Asset(
                name: zipName,
                browserDownloadUrl: downloadUrl,
                size: 0,
                digest: nil
            )
        ]
        #else
        let assets: [GitHubRelease.Asset] = []
        #endif

        return GitHubRelease(
            tagName: tagName,
            htmlUrl: htmlUrl,
            body: nil,
            assets: assets
        )
    }

    private static func extractTagFromReleaseURL(_ url: URL) -> String? {
        let components = url.pathComponents
        guard let tagIndex = components.firstIndex(of: "tag"),
              tagIndex + 1 < components.count else {
            return nil
        }
        let candidate = components[tagIndex + 1]
        return candidate.isEmpty ? nil : candidate
    }

    // MARK: - Alerts

    private func activateForAlert() {
        coordinator.blurCardIfExpanded(deactivateApp: false)
        NSApp.activate(ignoringOtherApps: true)
    }

    private func presentUpToDateAlert(version: String, l10n: L10n) {
        activateForAlert()
        let alert = NSAlert()
        alert.alertStyle = .informational
        alert.messageText = l10n.upToDateTitle
        alert.informativeText = l10n.upToDateMessage(version: version)
        alert.addButton(withTitle: l10n.okButton)
        alert.window.level = .floating
        alert.runModal()
    }

    private func presentUpdateAvailableAlert(release: GitHubRelease, latestVersion: String, localVersion: String) {
        let l10n = L10n(store.settings.language)
        let releaseURL = Self.validatedGitHubURL(release.htmlUrl) ?? Self.releasesPageURL
        let matchingAsset = selectBestAsset(from: release.assets)
        let canInAppInstall = (matchingAsset != nil) && (Bundle.main.bundleURL.pathExtension == "app")

        activateForAlert()
        let alert = NSAlert()
        alert.alertStyle = .informational
        alert.messageText = l10n.updateAvailableTitle(version: latestVersion)

        let notes = Self.condensedReleaseNotes(release.body, fallback: l10n.noReleaseNotes)
        alert.informativeText = l10n.updateAvailableMessage(current: localVersion, latest: latestVersion, notes: notes)

        if canInAppInstall, let asset = matchingAsset {
            alert.addButton(withTitle: l10n.updateAndRelaunchButton)
            alert.addButton(withTitle: l10n.openReleasePageButton)
            alert.addButton(withTitle: l10n.laterButton)
            alert.window.level = .floating

            let response = alert.runModal()
            if response == .alertFirstButtonReturn {
                startInAppUpdate(asset: asset, releaseURL: releaseURL)
            } else if response == .alertSecondButtonReturn {
                NSWorkspace.shared.open(releaseURL)
            }
        } else {
            alert.addButton(withTitle: l10n.openReleasePageButton)
            alert.addButton(withTitle: l10n.laterButton)
            alert.window.level = .floating

            if alert.runModal() == .alertFirstButtonReturn {
                NSWorkspace.shared.open(releaseURL)
            }
        }
    }

    private func presentErrorAlert(title: String, message: String, fallbackURL: URL, l10n: L10n) {
        activateForAlert()
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = title
        alert.informativeText = message
        alert.addButton(withTitle: l10n.openReleasePageButton)
        alert.addButton(withTitle: l10n.okButton)
        alert.window.level = .floating

        if alert.runModal() == .alertFirstButtonReturn {
            NSWorkspace.shared.open(fallbackURL)
        }
    }

    // MARK: - Download, Verify & Atomic Self-Replace

    private func startInAppUpdate(asset: GitHubRelease.Asset, releaseURL: URL) {
        guard status == .idle else { return }
        let l10n = L10n(store.settings.language)
        let currentAppURL = Bundle.main.bundleURL

        guard Self.isBundleWritable(currentAppURL) else {
            presentErrorAlert(
                title: l10n.updatePermissionTitle,
                message: l10n.updatePermissionMessage(path: currentAppURL.path),
                fallbackURL: releaseURL,
                l10n: l10n
            )
            return
        }

        guard let downloadURL = Self.validatedDownloadURL(asset.browserDownloadUrl) else {
            presentErrorAlert(
                title: l10n.updateInstallFailedTitle,
                message: UpdateError.untrustedDownloadURL.localizedDescription,
                fallbackURL: releaseURL,
                l10n: l10n
            )
            return
        }

        status = .downloading
        Task { [weak self] in
            guard let self else { return }
            await self.performDownloadAndInstall(
                downloadURL: downloadURL,
                expectedDigest: asset.digest,
                targetAppURL: currentAppURL,
                releaseURL: releaseURL
            )
        }
    }

    private func performDownloadAndInstall(
        downloadURL: URL,
        expectedDigest: String?,
        targetAppURL: URL,
        releaseURL: URL
    ) async {
        let l10n = L10n(store.settings.language)
        let tempRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("SideStickiesUpdate-\(UUID().uuidString)", isDirectory: true)

        do {
            try FileManager.default.createDirectory(at: tempRoot, withIntermediateDirectories: true)

            var request = URLRequest(url: downloadURL)
            request.timeoutInterval = 120
            request.setValue("SideStickies/\(currentVersion)", forHTTPHeaderField: "User-Agent")

            let (downloadedTempURL, response) = try await URLSession.shared.download(for: request)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
                throw UpdateError.downloadFailed
            }

            let zipURL = tempRoot.appendingPathComponent("update.zip")
            try FileManager.default.moveItem(at: downloadedTempURL, to: zipURL)

            let resolvedExpectedHex: String?
            if let expectedDigest, expectedDigest.lowercased().hasPrefix("sha256:") {
                resolvedExpectedHex = String(expectedDigest.dropFirst("sha256:".count)).lowercased()
            } else {
                resolvedExpectedHex = await fetchCompanionSHA256(for: downloadURL)
            }

            if let expectedHex = resolvedExpectedHex {
                let actualHex = try await Task.detached(priority: .userInitiated) {
                    try Self.sha256Hex(of: zipURL)
                }.value
                guard actualHex == expectedHex else {
                    throw UpdateError.checksumMismatch
                }
            }

            let extractDir = tempRoot.appendingPathComponent("extracted", isDirectory: true)
            try FileManager.default.createDirectory(at: extractDir, withIntermediateDirectories: true)

            let stagedAppURL = try await Task.detached(priority: .userInitiated) {
                try Self.extractAndValidateApp(zipURL: zipURL, extractDir: extractDir)
            }.value

            // Flush all notes and settings before handing off to the swap script
            store.saveImmediately()
            try Self.launchSwapAndRelaunchHelper(
                targetAppURL: targetAppURL,
                stagedAppURL: stagedAppURL,
                tempRootURL: tempRoot
            )

            status = .idle
            NSApp.terminate(nil)
        } catch {
            try? FileManager.default.removeItem(at: tempRoot)
            status = .idle
            presentErrorAlert(
                title: l10n.updateInstallFailedTitle,
                message: error.localizedDescription,
                fallbackURL: releaseURL,
                l10n: l10n
            )
        }
    }

    // MARK: - Helpers

    private func selectBestAsset(from assets: [GitHubRelease.Asset]) -> GitHubRelease.Asset? {
        #if arch(arm64)
        let archToken = "arm64"
        #else
        let archToken = "x86_64"
        #endif

        let zipAssets = assets.filter { $0.name.lowercased().hasSuffix(".zip") }
        if let exact = zipAssets.first(where: { $0.name.lowercased().contains(archToken) }) {
            return exact
        }
        return zipAssets.first(where: { $0.name.lowercased().contains("universal") })
            ?? zipAssets.first(where: { $0.name.lowercased().contains("sidestickies") })
    }

    private func fetchCompanionSHA256(for zipDownloadURL: URL) async -> String? {
        guard let shaURL = Self.validatedDownloadURL(zipDownloadURL.absoluteString + ".sha256") else {
            return nil
        }
        var request = URLRequest(url: shaURL)
        request.timeoutInterval = 10
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.setValue("SideStickies/\(currentVersion)", forHTTPHeaderField: "User-Agent")

        guard let (data, response) = try? await URLSession.shared.data(for: request),
              let http = response as? HTTPURLResponse,
              (200...299).contains(http.statusCode),
              let text = String(data: data, encoding: .utf8) else {
            return nil
        }

        let token = text
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .split(whereSeparator: { $0.isWhitespace })
            .first
            .map(String.init)?
            .lowercased()

        guard let token,
              token.count == 64,
              token.allSatisfy({ ("0"..."9").contains($0) || ("a"..."f").contains($0) }) else {
            return nil
        }
        return token
    }

    private nonisolated static func sha256Hex(of fileURL: URL) throws -> String {
        let handle = try FileHandle(forReadingFrom: fileURL)
        defer { try? handle.close() }

        var hasher = SHA256()
        while autoreleasepool(invoking: {
            let chunk = handle.readData(ofLength: 65_536)
            if chunk.isEmpty { return false }
            hasher.update(data: chunk)
            return true
        }) {}

        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }

    private nonisolated static func extractAndValidateApp(zipURL: URL, extractDir: URL) throws -> URL {
        try runProcess(
            executable: "/usr/bin/ditto",
            arguments: ["-xk", zipURL.path, extractDir.path]
        )

        guard let appURL = findAppBundle(in: extractDir) else {
            throw UpdateError.invalidArchive
        }

        let plistURL = appURL.appendingPathComponent("Contents/Info.plist")
        guard let plistData = try? Data(contentsOf: plistURL),
              let plist = try? PropertyListSerialization.propertyList(from: plistData, format: nil) as? [String: Any],
              let bundleID = plist["CFBundleIdentifier"] as? String,
              bundleID == expectedBundleID else {
            throw UpdateError.invalidAppBundle
        }

        let executableURL = appURL.appendingPathComponent("Contents/MacOS/SideStickies")
        guard FileManager.default.isExecutableFile(atPath: executableURL.path) else {
            throw UpdateError.invalidAppBundle
        }

        // Remove quarantine flags so ad-hoc signed updates relaunch smoothly
        _ = try? runProcess(executable: "/usr/bin/xattr", arguments: ["-cr", appURL.path])
        return appURL
    }

    private nonisolated static func findAppBundle(in directory: URL) -> URL? {
        let fm = FileManager.default
        let direct = directory.appendingPathComponent("SideStickies.app")
        if fm.fileExists(atPath: direct.path) {
            return direct
        }
        guard let items = try? fm.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil) else {
            return nil
        }
        if let topLevelApp = items.first(where: { $0.pathExtension == "app" }) {
            return topLevelApp
        }
        for item in items {
            let nested = item.appendingPathComponent("SideStickies.app")
            if fm.fileExists(atPath: nested.path) {
                return nested
            }
        }
        return nil
    }

    private nonisolated static func runProcess(executable: String, arguments: [String]) throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try process.run()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else {
            throw UpdateError.processFailed(executable, process.terminationStatus)
        }
    }

    private nonisolated static func launchSwapAndRelaunchHelper(
        targetAppURL: URL,
        stagedAppURL: URL,
        tempRootURL: URL
    ) throws {
        let script = """
        pid="$1"
        target_app="$2"
        staged_app="$3"
        tmp_root="$4"
        backup_app="${target_app}.bak.$$"

        i=0
        while kill -0 "$pid" 2>/dev/null && [ "$i" -lt 150 ]; do
            sleep 0.1
            i=$((i + 1))
        done

        if mv "$target_app" "$backup_app"; then
            if mv "$staged_app" "$target_app"; then
                rm -rf "$backup_app"
                rm -rf "$tmp_root"
                open "$target_app"
            else
                mv "$backup_app" "$target_app"
                rm -rf "$tmp_root"
                open "$target_app"
            fi
        else
            rm -rf "$tmp_root"
        fi
        """

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/sh")
        process.arguments = [
            "-c",
            script,
            "sidestickies-updater",
            String(ProcessInfo.processInfo.processIdentifier),
            targetAppURL.path,
            stagedAppURL.path,
            tempRootURL.path
        ]
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try process.run()
    }

    private static func isBundleWritable(_ bundleURL: URL) -> Bool {
        let fm = FileManager.default
        let parentPath = bundleURL.deletingLastPathComponent().path
        return fm.isWritableFile(atPath: parentPath) && fm.isWritableFile(atPath: bundleURL.path)
    }

    private static func validatedGitHubURL(_ raw: String) -> URL? {
        guard let url = URL(string: raw),
              url.scheme?.lowercased() == "https",
              url.host?.lowercased() == "github.com" else {
            return nil
        }
        return url
    }

    private static func validatedDownloadURL(_ raw: String) -> URL? {
        guard let url = URL(string: raw),
              url.scheme?.lowercased() == "https",
              let host = url.host?.lowercased(),
              host == "github.com" || host.hasSuffix(".githubusercontent.com") else {
            return nil
        }
        return url
    }

    static func normalizedVersion(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.hasPrefix("v") || trimmed.hasPrefix("V") {
            return String(trimmed.dropFirst())
        }
        return trimmed
    }

    static func compareVersions(_ lhs: String, _ rhs: String) -> Int {
        let lhsCore = lhs.split(separator: "-", maxSplits: 1).first.map(String.init) ?? lhs
        let rhsCore = rhs.split(separator: "-", maxSplits: 1).first.map(String.init) ?? rhs
        let lhsParts = lhsCore.split(separator: ".").map { Int($0) ?? 0 }
        let rhsParts = rhsCore.split(separator: ".").map { Int($0) ?? 0 }
        let count = max(lhsParts.count, rhsParts.count)
        for i in 0..<count {
            let a = i < lhsParts.count ? lhsParts[i] : 0
            let b = i < rhsParts.count ? rhsParts[i] : 0
            if a != b { return a < b ? -1 : 1 }
        }
        return 0
    }

    private static func condensedReleaseNotes(_ body: String?, fallback: String) -> String {
        let trimmed = (body ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return fallback }
        if trimmed.count <= 420 { return trimmed }
        return String(trimmed.prefix(420)) + "…"
    }
}

private struct WebLatestRelease: Decodable {
    let tagName: String

    enum CodingKeys: String, CodingKey {
        case tagName = "tag_name"
    }
}

private struct GitHubRelease: Decodable {
    struct Asset: Decodable {
        let name: String
        let browserDownloadUrl: String
        let size: Int
        let digest: String?

        enum CodingKeys: String, CodingKey {
            case name
            case browserDownloadUrl = "browser_download_url"
            case size
            case digest
        }
    }

    let tagName: String
    let htmlUrl: String
    let body: String?
    let assets: [Asset]

    enum CodingKeys: String, CodingKey {
        case tagName = "tag_name"
        case htmlUrl = "html_url"
        case body
        case assets
    }
}

private enum UpdateError: LocalizedError {
    case invalidResponse
    case httpStatus(Int)
    case untrustedDownloadURL
    case downloadFailed
    case checksumMismatch
    case invalidArchive
    case invalidAppBundle
    case processFailed(String, Int32)

    var errorDescription: String? {
        switch self {
        case .invalidResponse:
            return "Invalid response received from GitHub."
        case .httpStatus(let code):
            return "GitHub returned HTTP status \(code)."
        case .untrustedDownloadURL:
            return "Release download URL is not from a trusted GitHub host."
        case .downloadFailed:
            return "Failed to download the update archive."
        case .checksumMismatch:
            return "Downloaded update failed SHA-256 integrity verification."
        case .invalidArchive:
            return "The downloaded archive does not contain SideStickies.app."
        case .invalidAppBundle:
            return "The extracted application bundle is invalid."
        case .processFailed(let tool, let status):
            return "\(tool) exited with status \(status)."
        }
    }
}
