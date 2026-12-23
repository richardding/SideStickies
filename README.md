<p align="center">
  <img src="docs/app-icon.png" width="112" height="112" alt="SideStickies Icon" />
</p>

<h1 align="center">SideStickies</h1>

<p align="center">
  轻量、完全离线的 macOS 原生屏幕边缘即时贴（Swift + SwiftUI + AppKit）
</p>

---

## 特性亮点

- **屏幕右边缘丝带停靠**：纤细的贴边反圆角彩色丝带（每张便签一条，最多 12 张），几乎不遮挡屏幕；点击丝带平滑滑出对应便签，卡片顶部自动与所属丝带齐平。
- **始终悬浮置顶 & 不抢前台焦点**：基于无激活浮动 `NSPanel`，丝带与便签始终悬浮在所有普通窗口与全屏应用之上，不干扰系统桌面（Space）切换。
- **按桌面空间（Space）隔离**：支持为每张便签单独切换 **`所有桌面`** / **`此桌面`**；设为「此桌面」的便签及对应丝带仅在绑定桌面可见。
- **中英文输入 & 待办清单**：原生 `NSTextView` 编辑器，流畅兼容中文输入法（系统拼音 / Rime）；行首输入 `[] `（或 `【】 `）自动转为可点击复选框 `☐ `，支持勾选删除线与回车续行。
- **丰富的个性化设置**：
  - 7 种柔和便签色板，新建便签自动从当前便签以外的 6 种颜色中随机挑选；
  - Menu Bar 原生下拉菜单：次级菜单管理便签列表、切换任意系统已安装中英文字体与字号、调节背景透明度（60%–100%）、调整丝带位置；
  - 无便签时 Menu Bar 图标自动变淡提示。
- **全局快捷键 & 完全离线**：`⌃⌥N` 在任意 App 中新建便签（基于 Carbon HotKey，无需「辅助功能」权限）；输入即自动原子保存到本地 `~/Library/Application Support/SideStickies/`，零网络请求。

## 快捷键一览

| 操作 | 快捷键 / 交互 |
|---|---|
| 任意界面新建便签 | `⌃⌥N`（或点击边缘底部 `+` / 菜单栏） |
| 展开 / 收起便签 | 点击对应边缘丝带、点卡片右上角 `>` 或按 `Esc` |
| 创建待办复选框 | 行首输入 `[] ` 或 `【】 `，点击 `☐` 勾选 |
| 调整丝带顺序与位置 | 右键丝带，或通过 Menu Bar → `丝带位置` |
| 让便签失焦（保持悬浮） | 点击桌面其他区域、丝带或 Menu Bar 图标 |

## 安装与使用

### 方式一：直接下载 Release（Apple Silicon）
前往 [Releases](https://github.com/richardding/SideStickies/releases) 下载 `SideStickies-0.1.0-arm64.zip`，解压后将 `SideStickies.app` 拖入 `/Applications` 并打开。

> 首次打开如遇 macOS 提示「无法验证开发者」（应用采用本地 ad-hoc 签名），可执行一次：
> ```bash
> xattr -cr /Applications/SideStickies.app
> ```
> 或在「系统设置 → 隐私与安全性」中点击「仍要打开」。

### 方式二：从源码编译（无需安装 Xcode）
仅需 macOS 14+ 与 Apple Command Line Tools（Swift 6）：

```bash
git clone https://github.com/richardding/SideStickies.git
cd SideStickies
./scripts/build-app.sh release
open dist/SideStickies.app
```

## 文档与规划
完整产品规格与 P1 样式皮肤扩展规划见 [SPEC.md](SPEC.md)。

## License
[MIT](LICENSE)
