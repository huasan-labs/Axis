> 🌐 **English version**: [README.en.md](./README.en.md)

<p align="center">
  <img src="Assets/AppIcon.png" width="96" height="96" alt="Axis App Icon" />
</p>

<h1 align="center">主轴 · Axis</h1>

<p align="center">
  <strong>把长期方向与今日行动钉在同一张本地 Markdown 看板上的 macOS 浮窗工具</strong>
</p>

<p align="center">
  <a href="https://github.com/huasan-labs/Axis/releases"><img src="https://img.shields.io/github/v/release/huasan-labs/Axis?style=flat-square&color=C84B1F" alt="Release" /></a>
  <img src="https://img.shields.io/badge/macOS-13%2B-14110E?style=flat-square&logo=apple&logoColor=white" alt="macOS 13+" />
  <img src="https://img.shields.io/badge/Swift-5.9%2B-F05138?style=flat-square&logo=swift&logoColor=white" alt="Swift 5.9+" />
  <img src="https://img.shields.io/badge/Dependencies-0-186A45?style=flat-square" alt="Zero Dependencies" />
  <img src="https://img.shields.io/badge/Obsidian-Compatible-7C3AED?style=flat-square" alt="Obsidian Compatible" />
</p>

---

## 核心价值

- **多窗口独立看板 + 按页主题隔离（v2.1）**：按 **`⌘N`**（或直接把 `.md` 文件拖到 Dock）即可同时挂出任意多个独立浮窗看板。每个窗口各自记忆位置、尺寸、置顶、极简模式与**独立配色主题**——用不同颜色一眼区分不同项目/分类；全局快捷键一键全显隐，状态栏与顶部「窗口」菜单支持单独显隐指定窗口。
- **纯 Markdown 语法驱动，零写死板块（v2.0）**：空文件就是空白画布，你写什么语法就渲染什么组件——既能搭「长期主轴 + 今日待办 + T 型能力图 + Mermaid 闭环」，也能随时改成极简金句板、读书摘录或临时灵感便签。
- **8 套精选高对比主题 + JSON 导入（按窗口隔离）**：4 套高醒目浅色（默认 `Warm Paper`）+ 4 套暗黑抗淹没主题（默认 `Signal Amber`、`Obsidian Paper` 等），在暗黑桌面多窗口环境里依然一秒锁定；每页可单独配色，并支持导入 JSON 覆盖任意 CSS Token。
- **单文件本地 Markdown 双向绑定（File-over-App）**：无云端账号、无业务数据库，所有内容直接读写你自己的本地 Markdown（如 Obsidian `Dashboard.md`）。外部修改保存后约 1 秒自动刷新，双击任意区块无损写回，原样保留 YAML Frontmatter。
- **冷热分离按月自动归档**：主文件只保留最近 7 天热记录，保持长期清爽不臃肿；更早的完成记录自动按月归档到同级 `Archive/YYYY-MM.md`（支持自定义归档目录），看板内无缝按日期回看。
- **专为 AI Agent 友好设计**：不仅方便人看，更方便你的 AI Agent（Codex / Claude Code / AGY / WorkBuddy）直接读写。App 内置独立协议 `AXIS-FORMAT.md`（不与知识库已有 `AGENTS.md` 冲突）与源码 DIY 指南 `AGENTS.md`，并在菜单和设置中提供**「一键复制 AI Agent 协作提示词」**（自动带上当前文件路径与完整格式规范），粘贴即可让 Agent 帮你建看板、加待办、做复盘。
- **原生 macOS 轻量体验**：纯 Swift + AppKit + 系统自带 WKWebView，内置零依赖 Mermaid SVG 渲染器，成品仍仅 **1.5 MB**。支持全局快捷键（含自定义录制）、顶部状态栏常驻、隐藏 Dock 图标、多窗口完整／极简双模式独立尺寸记忆与中英文即时切换。

---

## Markdown 语法 → 渲染组件对照表

100% 标准 Markdown 语法，在 Obsidian 与 GitHub 中同样清爽可读：

| Markdown 语法 | Axis 渲染效果 | 典型用途 |
| :--- | :--- | :--- |
| `# 标题` | 主题色小号眉标 | 顶部标签（如 `# 长期主轴` / `# 今日金句`） |
| `> 引用内容` | 醒目大号 Hero 主字 | 核心主轴宣言 / 每日金句 |
| `## **标题**` | **高亮实体主卡**（带左侧强调书脊；极简模式优先显示） | 推荐用于 `## **今日待办**`（内含 `- [ ]` 自动激活进度条、完成记录 Tab 与按月归档），也可用于任意重点卡片 |
| `- 列表项` | 强调色 `→` 前缀要点（支持 `**粗体**`、`` `代码` ``、`#标签`） | 中长期方向 / 临时笔记 / 灵感 |
| `- 键：值` | 左右对齐属性表（连续 2 条及以上触发） | 六个维度 / 项目参数 |
| `- 文本 [2/4]` 或 `[65%]` | 自动解析比例/百分比的细进度条 | 阶段目标 / 读书进度 / 里程碑 |
| ```` ```t-chart ```` | 去框化几何 T 型能力图 | T 型能力图（3 行：广度 / 深度 / 突破口） |
| ```` ```mermaid ```` | 内置原生 SVG 流程图 / 闭环图 | 每日闭环 / 工作流（支持 `flowchart LR / TD`） |
| `<details><summary>` | 单行可折叠参考区（可嵌套任意上述语法） | 收纳低频参考区块 |

---

## 快速开始

### 方式一：Homebrew 一行安装（推荐，macOS 13+）

```sh
brew install --cask --no-quarantine huasan-labs/tap/axis
```

升级与卸载：

```sh
brew upgrade --cask --no-quarantine huasan-labs/tap/axis
brew uninstall --cask axis
```

> 注：当前版本使用本机 ad-hoc 签名，`--no-quarantine` 参数可避免 macOS Gatekeeper 拦截。首次添加第三方 Tap 若提示信任，按终端指引执行 `brew trust huasan-labs/tap` 即可。

### 方式二：从源码本地构建

需要 **macOS 13+** 与 **Swift 5.9+**（Xcode Command Line Tools），零第三方依赖：

```sh
git clone https://github.com/huasan-labs/Axis.git
cd Axis
swift test            # 运行 12 项核心回归测试
./scripts/build.sh    # 编译 Release、打包图标与资源并完成签名
open build/Axis.app   # 启动 Axis
```

### 首次启动与数据位置

首次打开会弹出使用引导，明确展示数据与归档位置（随时可在菜单栏 **看板 → 数据位置与使用引导…** 重看）：

- **主看板文件**：默认位于 `~/Library/Application Support/Axis/Board.md`，按 **`⌘O`** 可直接连接你的 Obsidian `Dashboard.md`。
- **按月归档目录**：默认自动建在主文件同级的 `Archive/YYYY-MM.md`（也可在 **看板 → 选择归档目录…** 自定义）。

---

## 主题系统（8 套精选 + JSON 自定义）

通过菜单栏 **主题（Theme）** 或窗口右上角快捷按钮切换，**按窗口独立持久化、互相隔离**（不同看板可配不同颜色快速定位分类）：

| 分组 | 主题名称 | 视觉定位 |
| :--- | :--- | :--- |
| **高醒目浅色** | **Warm Paper** *(默认浅色)* | 暖米宣纸底 + 赤陶橙强调，低眩光长时阅读 |
| | **Sage Mist** | 青松晨雾浅绿底 + 深松墨绿强调 |
| | **Latte Cream** | 暖拿铁羊皮纸底 + 焦糖琥珀强调 |
| | **Studio Slate** | 淡石板灰外框 + 纯白实体主卡与赤陶书脊 |
| **高醒目暗黑** | **Signal Amber** *(默认暗黑)* | 1.5px 信号橙外框 + 3px 顶部发光信号条，暗黑桌面防淹没 |
| | **Forest Pine** | 深林松绿底 + 荧光青柠点缀，靠色相差自然浮出 |
| | **Espresso Gold** | 暖咖烘焙底 + 琥珀微光，代码窗里的暖台灯 |
| | **Obsidian Paper** | 暗黑外框 + 暖宣纸便利贴主卡，强局部视觉焦点 |

支持通过 **导入主题…** 加载 `.json` 文件覆盖任意 CSS Token（见 [themes.css](Sources/Axis/Web/themes.css)）。

---

## 常用交互与快捷键

- **多窗口管理**：按 **`⌘N`**（或右键「新建看板窗口…」）打开新 `.md` 看板，**`⌘W`** 关闭当前窗口（仅剩最后一个时自动退化为隐藏）；状态栏右键与顶部「窗口」菜单支持点击单个文件名单独显隐。
- **全局呼出 / 隐藏**：默认 **`⌃ ⌥ Space`**，一键全显隐所有活跃窗口（精准恢复隐藏前可见集合），可在「看板 → 显示 / 隐藏快捷键 → 自定义…」或偏好设置（**`⌘,`**）中录制任意组合。
- **状态栏常驻与 Dock 切换**：系统顶部状态栏始终常驻 T 型图标（左键显隐窗口，右键完整菜单）；在「偏好设置 (`⌘,`)」中可勾选隐藏 Dock 图标。
- **内联编辑与右键菜单**：双击任意区块（或聚焦后按 **`F2`**）直接编辑；窗口任意位置**右键**可快速编辑当前区块、打开源文件（**`⌘E`**）、隐藏看板或打开偏好设置（**`⌘,`**）；右下角 45° 斜线提示可自由缩放并自动记忆窗口尺寸。
- **AI Agent 零门槛协作、配套 Skill 与 DIY 定制**：
  - 安装包已内置 `AXIS-FORMAT.md` 与 `AGENTS.md`，在菜单栏或偏好设置（**`⌘,`**）点击 **「复制 AI 生成提示词」**，即可一键复制当前文件路径与完整格式规范，直接粘贴给 ChatGPT / Gemini / Codex / Claude Code / AGY 维护你的看板。
  - **官方配套 Skill（[skills/axis-board](skills/axis-board/SKILL.md)）**：复制到 `~/.agents/skills/axis-board/`（或 `~/.claude/skills/axis-board/`）后，直接对 AI 说「把这个文档转成 Axis 看板」即可按语义自动匹配 `mermaid` 闭环、`t-chart`、进度条与 `<details>` 折叠，无需每次手动描述格式。
  - 下载源码后 DIY 魔改主题、布局或区块 → 阅读 [AGENTS.md](AGENTS.md)。

---

## 设计原则

1. **Markdown 是唯一事实源**：App 只是高信噪比的双向渲染器，数据永远开放可迁移。
2. **克制与高对比**：整屏只保留「今日待办」一张实体主卡，把注意力留给当下真正重要的行动。
3. **写回安全优先**：每次落盘均执行版本哈希校验、文件锁与原子替换，冲突时保留磁盘新内容与输入草稿。

---

## 更新日志（持续高频迭代）

完整记录见 [CHANGELOG.md](CHANGELOG.md) 与 [Releases](https://github.com/huasan-labs/Axis/releases)：

| 版本 | 日期 | 核心更新 |
| :--- | :--- | :--- |
| **v2.1.0** | 2026-12-04 | **多窗口独立看板 + 按页主题隔离**：支持 `⌘N` / 拖拽同时打开多个 `.md` 独立浮窗，每个窗口各自记忆位置/尺寸/置顶/极简与独立主题颜色；全局一键全显隐 + 状态栏单窗口精准显隐 |
| **v2.0.0** | 2026-12-04 | **纯 Markdown 语法驱动引擎**：零写死板块，支持 `#`/`>`/`## **高亮卡**`/属性表/进度条/`t-chart`/内置零依赖 `mermaid` SVG 与 `<details>` 折叠，双击无损编辑原行 |
| **v0.1.3** | 2026-12-04 | 复制提示自动消失、Dock 模式窗口激活兜底，强化 AI Agent 友好说明 |
| **v0.1.2** | 2026-12-04 | 修复原生菜单栏显示，安装包内置 `AXIS-FORMAT.md` / `AGENTS.md`，新增「一键复制 AI 生成提示词」 |
| **v0.1.1** | 2026-12-04 | 状态栏图标常驻、窗口尺寸位置记忆、右下角 45° 缩放指示、统一偏好设置弹窗（`⌘,`）与上下文右键菜单 |
| **v0.1.0** | 2026-12-04 | 首个公开版本：8 套高对比主题、按月冷热归档、自定义全局快捷键与 Homebrew Cask 一行安装 |

---

## 反馈与跨平台需求

遇到问题、有功能建议，或**如果你需要 Windows 版本，欢迎提 [Issue](https://github.com/huasan-labs/Axis/issues) 告诉我**。

---

## 支持与交流

### 联系画伞

| 平台 | 账号 |
| :--- | :--- |
| 💬 微信 | `huasanai` |
| 🐦 X | [@huasan01](https://x.com/huasan01) |
| 🎬 抖音 | [@画伞](https://v.douyin.com/zHu4VUhztes/) |
