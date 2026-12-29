import Foundation

enum AppLanguage: String, Codable, CaseIterable, Identifiable {
    case english = "en"
    case chinese = "zh"

    var id: String { rawValue }

    /// Native display name shown in the language selector so users can always recognize their language.
    var menuTitle: String {
        switch self {
        case .english: return "English"
        case .chinese: return "中文"
        }
    }
}

struct L10n {
    let language: AppLanguage

    init(_ language: AppLanguage) {
        self.language = language
    }

    private func pick(_ en: String, _ zh: String) -> String {
        language == .english ? en : zh
    }

    // MARK: - Menu Bar

    var statusTooltip: String {
        pick("SideStickies — Edge Sticky Notes", "SideStickies — 屏幕即时贴")
    }

    var newNote: String {
        pick("New Note", "新建便签")
    }

    func newNoteLimitReached(_ maxCount: Int) -> String {
        pick("New Note (Limit of \(maxCount) reached)", "新建便签（已达上限 \(maxCount) 个）")
    }

    func notesList(count: Int, maxCount: Int) -> String {
        pick("Notes (\(count)/\(maxCount))", "便签列表 (\(count)/\(maxCount))")
    }

    var noNotes: String {
        pick("No Notes", "暂无便签")
    }

    var untitledNote: String {
        pick("Untitled Note", "未命名便签")
    }

    func noteInSpace(title: String, index: Int) -> String {
        pick("\(title) (Space \(index))", "\(title)（桌面 \(index)）")
    }

    func noteInOtherSpace(title: String) -> String {
        pick("\(title) (Other Space)", "\(title)（其他桌面）")
    }

    var systemDefaultFontShort: String {
        pick("System Default", "系统默认")
    }

    var systemDefaultFontMenu: String {
        pick("System Default (SF / PingFang)", "系统默认 (SF / 苹方)")
    }

    func fontMenuTitle(_ current: String) -> String {
        pick("Font: \(current)", "字体：\(current)")
    }

    var searchAllFonts: String {
        pick("Search All Fonts…", "搜索全部字体…")
    }

    func fontSizeMenuTitle(_ pt: Int) -> String {
        pick("Font Size: \(pt) pt", "字号：\(pt) pt")
    }

    func opacityMenuTitle(_ pct: Int) -> String {
        pick("Opacity: \(pct)%", "透明度：\(pct)%")
    }

    var opacityOpaque: String {
        pick("100% (Opaque)", "100%（不透明）")
    }

    var ribbonPositionMenuTitle: String {
        pick("Ribbon Position", "丝带位置")
    }

    var ribbonPosTop: String { pick("Top", "靠上") }
    var ribbonPosUpperDefault: String { pick("Upper (Default)", "偏上（默认）") }
    var ribbonPosCenter: String { pick("Center", "居中") }
    var ribbonPosLower: String { pick("Lower", "偏下") }
    var ribbonPosBottom: String { pick("Bottom", "靠下") }

    var nudgeUp: String { pick("Move Up Slightly", "向上微调") }
    var nudgeDown: String { pick("Move Down Slightly", "向下微调") }

    var showEdgeRibbons: String {
        pick("Show Edge Ribbons", "显示右边缘丝带")
    }

    var languageMenuTitle: String {
        pick("Language: \(language.menuTitle)", "语言：\(language.menuTitle)")
    }

    var quitApp: String {
        pick("Quit SideStickies", "退出 SideStickies")
    }

    // MARK: - Updates

    var checkForUpdates: String {
        pick("Check for Updates…", "检查更新…")
    }

    var checkingForUpdates: String {
        pick("Checking for Updates…", "正在检查更新…")
    }

    var downloadingUpdate: String {
        pick("Downloading Update…", "正在下载更新…")
    }

    var upToDateTitle: String {
        pick("You're Up to Date", "已是最新版本")
    }

    func upToDateMessage(version: String) -> String {
        pick(
            "SideStickies v\(version) is currently the newest version available.",
            "当前运行的 SideStickies v\(version) 已是最新版本。"
        )
    }

    func updateAvailableTitle(version: String) -> String {
        pick("Update Available: v\(version)", "发现新版本：v\(version)")
    }

    func updateAvailableMessage(current: String, latest: String, notes: String) -> String {
        pick(
            "Current version: v\(current) → Latest: v\(latest)\n\n\(notes)",
            "当前版本：v\(current) → 最新版本：v\(latest)\n\n\(notes)"
        )
    }

    var noReleaseNotes: String {
        pick("A new version of SideStickies is ready to install.", "新版本 SideStickies 已发布，可以立即更新。")
    }

    var updateAndRelaunchButton: String {
        pick("Update & Relaunch", "下载并更新")
    }

    var openReleasePageButton: String {
        pick("Open Release Page", "打开发布页")
    }

    var laterButton: String {
        pick("Later", "稍后")
    }

    var okButton: String {
        pick("OK", "好")
    }

    var updateCheckFailedTitle: String {
        pick("Update Check Failed", "检查更新失败")
    }

    var updateInstallFailedTitle: String {
        pick("Update Installation Failed", "更新安装失败")
    }

    var updatePermissionTitle: String {
        pick("Cannot Replace App Automatically", "无法自动替换应用")
    }

    func updatePermissionMessage(path: String) -> String {
        pick(
            "SideStickies does not have write permission for:\n\(path)\n\nYou can open the GitHub release page to download and install the update manually.",
            "当前账户没有写入以下路径的权限：\n\(path)\n\n你可以打开 GitHub 发布页手动下载并覆盖安装。"
        )
    }

    // MARK: - Font Picker Popover

    var chooseFontTitle: String {
        pick("Choose Font", "选择字体")
    }

    var searchFontsPlaceholder: String {
        pick("Search installed fonts…", "搜索系统已安装的中/英文字体…")
    }

    // MARK: - Ribbon Context Menu & Tooltips

    var collapseNote: String { pick("Collapse Note", "收起便签") }
    var openNote: String { pick("Open Note", "打开便签") }
    var moveUp: String { pick("Move Up", "上移一位") }
    var moveDown: String { pick("Move Down", "下移一位") }
    var nudgeAllUp: String { pick("Shift Ribbons Up", "整体向上挪动") }
    var nudgeAllDown: String { pick("Shift Ribbons Down", "整体向下挪动") }
    var newNoteWithShortcut: String { pick("New Note (⌃⌥N)", "新建便签 (⌃⌥N)") }

    func noteLimitReached(_ maxCount: Int) -> String {
        pick("Limit reached (max \(maxCount) notes)", "已达上限（最多 \(maxCount) 个便签）")
    }

    var deleteThisNote: String { pick("Delete Note", "删除此便签") }

    // MARK: - Sticky Card

    var titlePlaceholder: String { pick("Title", "标题") }
    var collapseNoteHelp: String { pick("Collapse note (Esc)", "收起便签 (Esc)") }
    var changeColorHelp: String { pick("Change note color", "切换便签颜色") }
    var toggleVisibilityHelp: String { pick("Toggle visibility across Spaces", "切换跨桌面空间可见范围") }
    var confirmDelete: String { pick("Confirm", "确认删除") }
    var deleteNoteHelp: String { pick("Delete note", "删除此便签") }

    // MARK: - Defaults & Welcome Note

    var defaultNoteTitle: String {
        pick("New Note", "新便签")
    }

    var welcomeTitle: String {
        pick("Sticky Notes", "欢迎使用便签")
    }

    var welcomeContent: String {
        pick(
            """
            ☐ Click a ribbon on the edge to open a note
            ☐ Type [] to start a checklist, click a box to tick it
            ☐ ⌃⌥N makes a new note from anywhere
            ☐ Right-click the ribbons to move them
            ☐ Esc puts the note away

            Supports instant English & Chinese input with automatic local saving.
            """,
            """
            ☐ 点击屏幕右边缘丝带展开或收起便签
            ☐ 行首输入 [] 或 【】 自动生成待办复选框，点击勾选
            ☐ 任意界面按 ⌃⌥N 快速新建便签
            ☐ 右键点击丝带可调整顺序与上下位置
            ☐ 按 Esc 快速收起当前便签

            支持中英文即时输入，自动实时本地保存。
            """
        )
    }
}
