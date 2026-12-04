<p align="center">
  <img src="assets/icon.png" width="88" alt="TXTReader 图标">
</p>

<h1 align="center">TXTReader · 阅读器</h1>

<p align="center">
  简洁、专注的 macOS 原生 TXT 阅读器<br>
  SwiftUI + AppKit · 零第三方依赖 · 浅色 / 深色 / 沉浸阅读
</p>

<p align="center">
  <a href="#-构建与运行"><img src="https://img.shields.io/badge/platform-macOS%2014%2B-black?logo=apple&logoColor=white" alt="macOS 14+"></a>
  <img src="https://img.shields.io/badge/Swift-5.10-F05138?logo=swift&logoColor=white" alt="Swift 5.10">
  <img src="https://img.shields.io/badge/dependencies-0-brightgreen" alt="dependencies 0">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue" alt="MIT License"></a>
</p>

---

![TXTReader 浅色模式](assets/screenshots/light.png)

**TXTReader** 是一款为纯文本阅读设计的 macOS 原生应用：打开 `.txt` 即读，界面只有一个目录、一页文字和一个翻页条。它没有 Electron，没有 Node，没有任何第三方依赖——只是一个约 1MB 的原生二进制。

## 📸 截图

| 深色模式 | 阅读设置 |
|:-:|:-:|
| ![深色模式](assets/screenshots/dark.png) | ![阅读设置](assets/screenshots/settings.png) |
| **沉浸阅读**（隐藏全部 UI，鼠标移到顶部唤出工具条） | **阅读记忆**（以文件为单位记录进度） |
| ![沉浸阅读](assets/screenshots/immersive.png) | ![阅读记忆](assets/screenshots/history.png) |
| **全部系统字体**（可搜索、即选即预览） | |
| ![字体选择器](assets/screenshots/fonts.png) | |

## ✨ 功能

**阅读**
- 📖 打开即读：拖拽 txt 进窗口 / `⌘O` / Finder 双击（`右键 → 打开方式`）
- 🈶 编码自动识别：UTF-8（含 BOM）、UTF-16、GB18030 / GBK、Big5
- 🧠 智能章节识别：`第一章 xxx`、`序章`、`楔子`、`Chapter 1`、`1、标题` 等常见格式；无标题长文自动按段落切分为虚拟分节
- 📄 精确分页：基于 `NSLayoutManager` 真实排版分页，中英文混排、首行缩进、断段都与显示一致；窗口大小 / 字体 / 字号 / 行距变化时**自动重排并锚定阅读位置**，进度不漂移

**主题与排版**
- 🌗 浅色 / 深色 / 跟随系统；切换主题时**背景色与文字颜色同步切换**，且两套主题各自记住自己的配色
- 🎨 阅读设置：8 种背景预设（含深色底）+ 自定义取色、10 种常用文字色（纯黑、深紫、纯白等）+ 自定义取色、字号 12–36、行距 1.2–3.0
- 🔤 字体：**全部系统字体**可选，支持搜索，按字体本身样式预览，即选即生效
- 👻 整页透明度 30%–100%，可透出桌面壁纸

**辅助**
- 🕘 阅读记忆：以 **txt 文件**为单位记录每本书读到的章节、页码和时间，点击即切换 / 回跳
- 🔍 全文搜索（`⌘F`）：命中高亮，点击结果跳转对应章节页码
- 💾 全部设置与阅读进度持久化，重启后原样恢复
- 🪟 窗口任意缩放（最小 400×300），窄窗口下工具栏自适应收起

## ⌨️ 快捷键

| 快捷键 | 功能 |
|---|---|
| `←` `→` `↑` `↓` `Space` `PageUp` `PageDown` | 翻页（←↑ 上一页，其余下一页） |
| `⌘O` | 打开文件 |
| `⌘T` / `⌘F` | 目录 / 搜索 |
| `⌘[` / `⌘]` | 上一页 / 下一页 |
| `⌘⇧I` | 沉浸阅读 |
| `Esc` | 退出沉浸模式 |

> 鼠标：点击正文**左侧空白**上一页，**右侧空白**下一页；底部 ‹ › 按钮；沉浸模式下鼠标移到屏幕顶部唤出工具条。

## 📥 下载安装

从 [**Releases**](https://github.com/weiched/txtreader/releases) 下载最新 DMG，打开后将「阅读器」拖入「应用程序」即可。

| 支持平台 | |
|---|---|
| 系统版本 | **macOS 14 (Sonoma) 及以上** |
| 芯片架构 | **Apple Silicon (M 系列) 与 Intel**（通用二进制，单文件通用） |

> 💡 应用为 ad-hoc 签名（未经过 Apple 公证），首次打开若被 Gatekeeper 拦截：**右键点击 App → 「打开」**，或在「系统设置 → 隐私与安全性」中点「仍要打开」。

## 📦 构建与运行

要求：macOS 14+，Xcode 15 / Swift 5.10 工具链（`xcode-select --install` 即可，无需完整 Xcode 工程）。

```bash
git clone https://github.com/weiched/txtreader.git
cd txtreader

swift test              # 运行单元测试（章节解析 / 分页 / 编码识别）
swift build -c release  # 编译

# 打包成可双击的 App（release 构建 + 图标 + Info.plist + ad-hoc 签名）
./scripts/make_app.sh
open build/TXTReader.app
```

也可以直接运行二进制并打开文件：

```bash
.build/release/TXTReader 某本书.txt
```

## 🗂 项目结构

```
Sources/TXTReader/
  ReaderApp.swift      # App 入口、菜单命令、启动参数、窗口快照（调试）
  RootView.swift       # 主布局：阅读区、点击空白翻页、沉浸模式、拖放
  HeaderBar.swift      # 顶部工具栏（自适应窄窗口）
  SidebarView.swift    # 目录 / 搜索 / 阅读记忆侧栏
  SettingsPanel.swift  # 阅读设置弹窗 + 字体选择器
  SettingsStore.swift  # 设置持久化、按主题配色
  ThemeManager.swift   # 系统外观跟踪
  BookState.swift      # 书籍状态：加载、分页、翻页、搜索、阅读记忆
  ChapterParser.swift  # 智能章节标题识别
  Paginator.swift      # NSLayoutManager 精确分页
  TxtLoader.swift      # 文件读取与编码识别
  PageTextView.swift   # NSTextView 封装 + 透明窗口配置
  Components.swift     # 通用小组件
scripts/
  make_app.sh          # 打包 .app
  make_icon.swift      # 生成应用图标
示例小说.txt            # 12 章示例文本，打开即可体验
```

## 🧩 技术要点

- **分页**：用 `NSLayoutManager` 逐容器排版切页，与最终渲染（NSTextView + 相同排版参数）完全一致，避免估算行数导致的错页
- **进度锚定**：重排前记录当前页首字符位置，重排后跳转到包含它的页面，窗口缩放不打断阅读
- **按主题配色**：背景 / 文字色以主题为单位各存一套（hex），切换主题时同步切换
- **编码探测**：BOM → UTF-8 严格校验 → GB18030 → Big5 → UTF-16 逐级回退
- **章节识别**：多条整行匹配的正则按出现次数与置信度取并集，整行匹配避免误伤正文中的「第 X 章」

## 🤝 贡献

欢迎 Issue 与 PR！提交前请运行 `swift test` 确保测试通过。

## 📄 License

[MIT](LICENSE)
