# Copilot 代码审查指引（SideStickies）

SideStickies 是一个纯原生 macOS 小工具：Swift 6 + SwiftUI + AppKit，使用 SwiftPM 构建，完全离线，无第三方依赖。审查时请使用**中文**回复，并按重要程度排序，只指出真正有价值的问题，避免纯风格吹毛求疵。

## 重点关注

1. **主线程与并发**
   - UI 与 `NoteStore`、`WindowCoordinator` 等类型应在 `@MainActor` 上访问。
   - 注意 `Timer`、`NotificationCenter`、`NSEvent` 监听闭包里对 `self` 的强引用循环（应使用 `[weak self]`）以及事件监听器是否被正确移除。
2. **窗口行为（NSPanel）**
   - 便签与丝带窗口必须保持 **非激活（nonactivating）**、悬浮置顶（`.floating` 以上层级），不得调用 `NSApp.activate(ignoringOtherApps:)` 抢占前台，否则会破坏桌面（Space）切换。
   - 改动 `collectionBehavior` 时，需确认「所有桌面 / 此桌面」两种范围仍然正确。
3. **中文输入法（IME）**
   - 在 `NSTextView` 处于 marked text（组合输入）时，不得覆盖文本、不得重设选区、不得触发会打断输入的重新样式化。
4. **数据持久化**
   - `notes.json` / `settings.json` 的读写必须保持**原子写入**和向后兼容：新增字段要有默认值，旧文件仍能解码。
   - 便签数量上限 `NoteStore.maxNoteCount`（12）不能被绕过。
5. **私有 API 与系统兼容性**
   - `SpaceTracker` 通过 `dlsym` 调用 SkyLight 私有符号，必须对符号缺失做 `nil` 兜底，不能崩溃。
   - 目标系统为 macOS 14+，不要引入更高版本才有的 API 而不做可用性判断。
6. **隐私与离线**
   - 本应用承诺**完全离线**：不得新增任何网络请求、遥测或第三方 SDK。

## 代码风格

- 优先使用 SwiftUI；只有在需要系统级窗口行为或输入法兼容时才使用 AppKit。
- 视图保持小而可组合，避免超长表达式导致编译器类型推断超时。
- 用户可见文案使用中文（现有菜单、按钮均为中文）。
- 不要提交 `dist/`、`.build/` 等构建产物。

## 不需要提出的意见

- 不要建议引入第三方依赖或额外框架。
- 不要要求为每个小视图补单元测试（目前项目没有测试 target）。
