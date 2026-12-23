# SideStickies — 产品与技术规格说明书（SPEC）

> **定位**：一款轻量、完全离线的 macOS 原生屏幕即时贴工具。常驻 Menu Bar 并在屏幕右边缘以彩色丝带（Ribbon）停靠，点击丝带即可呼出便签卡片，随时记录灵感与待办事项。

---

## 1. 项目概览

| 维度 | 设定 |
|---|---|
| **项目名称** | `SideStickies` |
| **运行平台** | macOS（Apple Silicon 原生，目标系统 macOS 14+，本机 macOS 27.3 / Swift 6.4.4） |
| **技术栈** | Swift + SwiftUI + AppKit（`NSStatusItem`、`NSPanel`、`NSTextView`），采用 **SwiftPM** 构建并附 `.app` 打包脚本（**无需安装完整 Xcode**） |
| **运行形态** | 纯本地、完全离线、零外部依赖/API、Menu Bar 常驻（不占 Dock 图标，`LSUIElement = true`） |
| **数据存储** | 本地 JSON 文件（`~/Library/Application Support/SideStickies/`），实时防抖原子写入 |
| **参考视觉** | P0 交互与卡片样式见 `docs/references/p0-edge-ribbon-note.png`；P1 多皮肤风格见 `docs/references/p1-note-styles.png` |

---

## 2. 需求范围（MVP 边界）

### P0 — 必做（MVP 第一版）
1. **Menu Bar 常驻与配置选单**
   - 启动后在顶部菜单栏显示图标，不在 Dock 出现。
   - 点击 Menu Bar 图标弹出配置/管理菜单：新建便签、切换显示/隐藏边缘丝带、字体与字号设置、开机启动开关（可选）、退出应用。
2. **屏幕右边缘丝带停靠（Edge Ribbons）**
   - 每张便签在屏幕最右边缘展示一条圆角彩色小丝带（颜色与便签主题色一致），纵向排列。
   - **始终悬浮在所有窗口之上**（包括跨桌面空间与全屏应用上方可见），不会被其他窗口遮挡。
   - 鼠标悬停时丝带轻微探出并显示便签标题提示（可选）；点击某条丝带，平滑滑出对应的便签卡片。
   - 支持右键丝带：上下移动/调整停靠垂直位置、新建便签、删除该便签（预留后续左右边缘切换扩展点）。
3. **浮动便签卡片（参考 `p0-edge-ribbon-note.png`）**
   - **始终悬浮在所有窗口之上**：展开后的便签卡片浮于其他应用窗口最前端（切换去操作其他 App 时不会被盖住，方便边看边记），仅在主动点击收起或按 `Esc` 时缩回右边缘。
   - 大圆角浮动卡片（无系统丑陋标题栏，带柔和阴影）：
     - **顶部栏**：可编辑标题（默认粗体显示）+ 右上角收起按钮 `>`。
     - **正文编辑区**：
       - 原生流畅支持**中英文输入法（IME 组合输入不丢字、光标正常）**；
       - **Checklist 待办支持**：行首输入 `[] `（或快捷键）自动转为交互式复选框 `☐`，点击复选框切换完成态 `☑`（带删除线/弱化样式）；回车自动延续下一条待办，空待办回车退出列表；
       - **即时自动保存**（输入即保存，带短防抖，无需手动 `⌘S`）。
     - **底部工具栏**（细分隔线下方）：
       - 左侧：**颜色选择圆点**（切换便签配色，如经典暖黄、雾白、薄荷绿、浅蓝、柔粉、淡紫，同步更新右边缘丝带颜色）；
       - 颜色点旁：**显示范围胶囊**（`Everywhere` 全桌面空间可见 / 仅当前桌面空间）；
       - 右侧：**上次编辑相对时间**（如 `Just now` / `Edited 4h ago`）+ **删除按钮**（带二次确认或撤销，避免误删）。
   - **快捷操作**：
     - `Esc`：立即收起当前展开的便签回右边缘；
     - 全局快捷键 `⌃⌥N`：在任意 App 中快速新建并展开一张便签。
4. **字体自定义（P0 核心要求）**
   - 支持切换**系统已安装字体**（兼容中文字体如 PingFang SC / 霞鹜文楷等，以及英文字体）与**字号调整**。
   - 支持在 Menu Bar 设置中设定全局默认字体，也支持单张便签覆盖（或先全局生效，数据模型预留单张覆盖字段）。
5. **本地持久化**
   - 便签内容、标题、颜色、停靠顺序、字体设置全部落盘本地，重启应用后完整恢复。
   - 首次启动自动创建一张内置使用提示的欢迎便签（展示丝带点击、`[] ` 待办、`⌃⌥N`、`Esc` 用法）。

### P1 — 后续迭代
1. **便签样式 / 皮肤系统（参考 `p1-note-styles.png`）**
   - 抽象 `NoteStyle` 渲染层，在纯色便签基础上扩展多种纸张与视觉样式：
     - 经典纯色（Classic Solid，P0 默认）
     - 横线笔记本（Lined Paper）
     - 渐变卡片（Soft Gradient + 顶部装饰点）
     - 活页纸 / 纸胶带（Ring Binder / Washi Tape）
     - 装饰插画/贴纸角标风格（可扩展自定义主题包）
2. **体验增强（按需）**
   - 左右边缘停靠切换、多显示器跟随或指定屏幕；
   - 单张便签置顶图钉（点击外部不自动收起 vs 自动收起切换）；
   - 便签搜索 / 历史回收站。

### 明确不做（Out of Scope）
- 导出为 Markdown
- 账号体系、云端同步（iCloud / 自建后端）
- 富文本排版（图片嵌入、表格、复杂 RTF 样式）
- 跨平台（Windows / Linux / iOS）

---

## 3. 核心交互流程

```text
[启动 App]
   ├── 驻留顶部 Menu Bar（显示图标）
   └── 屏幕右边缘浮现各便签对应的彩色丝带（置顶、跨桌面可见）

[点击 Menu Bar 图标]
   └── 打开轻量设置/管理菜单（新建便签、字体/字号、显示控制、退出）

[点击屏幕右边缘某条丝带]
   └── 对应便签卡片从右侧平滑展开并自动聚焦输入
        ├── 输入中英文 / 输入 "[] " 生成待办复选框 / 点击勾选
        ├── 底部换色、切换 Everywhere、查看编辑时间、删除
        └── 点右上角 ">" 或按 "Esc" → 平滑收起回右边缘丝带

[任意 App 下按 ⌃⌥N]
   └── 新建一张便签并立刻展开聚焦，输入即保存
```

---

## 4. 技术架构设计

### 4.1 窗口与系统集成（AppKit + SwiftUI 混合架构）
SwiftUI 负责卡片内部 UI 与设置菜单，AppKit 负责系统级窗口行为与精细输入体验：

| 模块 | 实现选型 | 关键考量 |
|---|---|---|
| **Menu Bar 入口** | `NSStatusItem` + `NSPopover` / `NSMenu` | 比纯 SwiftUI `MenuBarExtra` 更可控，方便组合设置项与自定义字体选择器 |
| **右边缘丝带窗口** | 无边框透明 `NSPanel`（`.nonactivatingPanel`、`level = .floating`、`collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]`） | 停靠在 `NSScreen.main?.visibleFrame.maxX`，始终悬浮在所有窗口（含全屏应用）之上，不抢占当前 App 焦点，悬停/点击响应灵敏 |
| **便签编辑面板** | 无边框圆角 `NSPanel`（`level = .floating`、`isFloatingPanel = true`、`hidesOnDeactivate = false`、`.fullScreenAuxiliary`） | 始终悬浮于所有窗口最前端，切换到其他 App 时不自动隐藏/不被遮挡；点击丝带时可成为 key window 接收键盘输入与中文 IME；支持 `Esc` 收起与平滑滑入/滑出动画 |
| **正文编辑器** | 基于 AppKit `NSTextView`（`NSViewRepresentable`）或结构化块编辑器 | 优先确保**中文输入法（Rime / 苹果拼音）候选框定位与组合态 100% 稳定**，同时支持行内可点击复选框与任意字体切换 |
| **全局快捷键 `⌃⌥N`** | Carbon `RegisterEventHotKey` | **无需请求系统「辅助功能（Accessibility）」权限**即可稳定响应全局热键，用户体验极佳 |
| **样式扩展层（预留 P1）** | `NoteStyle` 协议 / 背景与装饰视图插槽 | P0 实现 `classic` 样式，P1 直接新增 `lined` / `gradient` / `binder` / `tape` 等样式无需重写编辑器 |

### 4.2 数据模型与本地存储
存储路径：`~/Library/Application Support/SideStickies/`
- `notes.json`：便签数组（采用临时文件 + 原子替换写入，防止崩溃丢数据）
- `settings.json`：全局偏好（默认字体名、字号、丝带停靠边缘与垂直偏移、快捷键开关等）

核心数据结构（示意）：
```swift
struct StickyNote: Codable, Identifiable {
    var id: UUID
    var title: String
    var content: String              // 支持 "☐ " / "☑ " 或结构化行序列化
    var color: NoteColor             // 预设色板（黄/白/绿/蓝/粉/紫）
    var style: NoteStyleID           // P0 默认 .classic，P1 扩展纸张皮肤
    var visibility: VisibilityScope  // .everywhere | .currentSpace
    var fontName: String?            // nil 时继承全局字体
    var fontSize: Double?            // nil 时继承全局字号
    var sortOrder: Int               // 对应右边缘丝带上下顺序
    var createdAt: Date
    var updatedAt: Date
}
```

### 4.3 工程目录结构（SwiftPM）
```text
SideStickies/
├── Package.swift                  # macOS 14+ 可执行 target（无需 Xcode）
├── SPEC.md                        # 本规格文档
├── docs/
│   └── references/
│       ├── p0-edge-ribbon-note.png
│       └── p1-note-styles.png
├── scripts/
│   └── build-app.sh               # swift build + 组装 SideStickies.app（含 Info.plist 与图标）
└── Sources/SideStickies/
    ├── App/                       # AppDelegate、MenuBarController、HotKeyManager
    ├── Models/                    # StickyNote、AppSettings、NoteColor、NoteStyle
    ├── Storage/                   # NoteStore（防抖原子持久化）
    ├── Windows/                   # EdgeRibbonPanel、StickyCardPanel、WindowCoordinator
    └── Views/                     # RibbonStripView、StickyCardView、ChecklistEditorView、SettingsPopoverView
```

---

## 5. 分阶段开发计划

- **Milestone 1（骨架 + 丝带呼出）**：初始化 `Package.swift` 与 `build-app.sh`，跑通 Menu Bar 图标 + 屏幕右边缘多条彩色丝带 + 点击丝带滑出/收起浮动便签窗口 + `Esc` 收起。
- **Milestone 2（核心编辑 + 持久化）**：实现标题编辑、中英文输入法友好的正文与 `[] ` Checklist 复选框、输入防抖自动保存、相对时间显示、颜色切换（联动丝带色）、新建与删除。
- **Milestone 3（字体 + 快捷键 + 打磨）**：接入系统字体/字号选择、全局快捷键 `⌃⌥N`、右键丝带排序/移动、`Everywhere` 桌面空间切换、首次启动欢迎便签。
- **Milestone 4（P1 样式主题）**：对照 `p1-note-styles.png` 增加横线纸、渐变、活页/胶带等可切换便签样式。

---

## 6. P0 验收标准

- [ ] 通过 `scripts/build-app.sh` 编译出 `SideStickies.app` 并能直接双击/命令行启动，不占 Dock，驻留 Menu Bar。
- [ ] 屏幕右边缘显示多条对应颜色的圆角丝带，点击可平滑呼出对应便签，点 `>` 或按 `Esc` 收回。
- [ ] 无论丝带还是展开后的便签卡片，均**始终悬浮在所有窗口之上**（切到其他 App 或全屏窗口时不被遮挡、不自动消失）。
- [ ] 中英文输入法（含 Rime / 系统拼音）打字流畅无卡顿、无吞字。
- [ ] 输入 `[] ` 可创建待办复选框并支持点击勾选。
- [ ] 可在 Menu Bar 配置中更换字体与字号并实时生效，且重启后保持。
- [ ] 底部工具栏可换色（丝带颜色同步变）、切换 `Everywhere`、显示上次编辑时间、删除便签。
- [ ] 在其他 App 中按 `⌃⌥N` 能立刻新建并展开便签。
- [ ] 退出并重启 `SideStickies.app`，全部便签内容、顺序、颜色与字体配置完整保留。
