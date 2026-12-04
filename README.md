<p align="center">
  <img src="Assets/AppIcon.png" width="96" height="96" alt="Axis App Icon" />
</p>

<h1 align="center">主轴 · Axis</h1>

<p align="center">
  <strong>把长期方向与今日行动钉在同一张本地 Markdown 看板上</strong><br />
  面向 macOS 的轻量原生浮窗工具 · 无云端账号 · 零第三方依赖 · 原生兼容 Obsidian
</p>

---

## 为什么做 Axis

每天打开电脑，很容易被碎片待办和临时消息淹没，忘了自己真正要打磨的长期手艺。

**Axis** 把你的「长期主轴、中长期方向、今日待办、T 型能力图、阶段目标与完成归档」压缩在一张随时可呼出的 macOS 浮窗里，所有数据都直接读写**同一份本地 Markdown 文件**：

- **三段式信息层级**：顶部无框长期主轴锚定方向 → 中部唯一实体主卡「今日待办」承接行动 → 底部无框单行折叠区按需展开参考。
- **双展示模式**：完整看板校准战略与执行；极简模式只留当前突破口、阶段目标与今日待办。
- **8 套精选高对比主题 + 自定义 JSON 导入**：4 套高醒目浅色 + 4 套暗黑抗淹没主题，在暗黑桌面多窗口环境里依然一眼锁定，同时支持通过 JSON 覆盖任意 CSS Token。
- **数据完全归你所有**：没有数据库、没有网络请求，用 Obsidian、VS Code 或任意文本编辑器都能同步维护。

---

## 快速开始

### 方式一：Homebrew 一行安装（推荐，macOS 13+ Apple Silicon）

```sh
brew install --cask --no-quarantine huasan-labs/tap/axis
```

升级与卸载：

```sh
brew upgrade --cask --no-quarantine huasan-labs/tap/axis
brew uninstall --cask axis
```

> 注：当前版本使用本机 ad-hoc 签名（未经过 Apple 付费公证），`--no-quarantine` 参数可避免 macOS Gatekeeper 拦截。

### 方式二：从源码本地构建

需要 **macOS 13+** 与 **Swift 5.9+**（Xcode Command Line Tools），无任何第三方依赖：

```sh
swift test            # 运行核心解析与写回回归测试
./scripts/build.sh    # 编译 Release、打包资源与图标并完成本机签名
open build/Axis.app   # 启动 Axis
```

日常使用可将 `build/Axis.app` 拖入「应用程序」文件夹固定启动。

### 首次使用引导与文件位置

首次打开 Axis 时会弹出使用引导，清晰展示当前数据与归档位置：

1. **默认看板文件**：首次启动会自动复制 [Example.md](Example.md) 到 `~/Library/Application Support/Axis/Board.md`。
2. **连接已有文件（如 Obsidian `Dashboard.md`）**：在引导弹窗点击「选择已有 Markdown…」，或随时按 **`⌘O`** 切换到你的本地 UTF-8 Markdown 文件。
3. **冷热分离按月归档**：勾选完成的待办会先写入主文件的 `## 完成记录`（保留**最近 7 天**热记录，支持随时编辑或撤销）；超过 7 天的旧记录会自动按月归档到**主文件同级目录的 `Archive/YYYY-MM.md`**（天然兼容 Obsidian 与云同步，也可通过 **看板 → 选择归档目录…** 自定义位置），Axis 的「完成记录」视图会自动合并读取热记录与按月冷归档。

> 随时可通过顶部菜单栏 **看板 → 数据位置与使用引导…** 重新查看当前文件路径与说明。

---

## 主题系统（8 套精选 + JSON 导入）

可通过 macOS 菜单栏 **主题（Theme）** 或窗口标题栏右上角的 **主题** 快捷按钮切换，选择自动持久化到本地偏好：

| 分组 | 主题名称 | 风格定位 |
| :--- | :--- | :--- |
| **高醒目浅色（4 套）** | **Warm Paper** *(默认浅色)* | 暖米宣纸底 + 赤陶橙强调，低眩光长时阅读 |
| | **Sage Mist** | 青松晨雾浅绿底 + 深松墨绿强调 |
| | **Latte Cream** | 暖拿铁羊皮纸底 + 焦糖琥珀强调 |
| | **Studio Slate** | 淡石板灰外框 + 纯白实体主卡与赤陶书脊 |
| **高醒目暗黑（4 套）** | **Signal Amber** *(默认暗黑)* | 1.5px 信号橙外框 + 3px 顶部发光信号条，暗黑桌面一秒锁定 |
| | **Forest Pine** | 深林松绿底 + 荧光青柠点缀，靠色相差自然浮出暗黑窗口 |
| | **Espresso Gold** | 暖咖烘焙底 + 琥珀微光，冷灰代码窗里的暖台灯 |
| | **Obsidian Paper** | 暗黑外框 + 低眩光暖宣纸主卡，实体便利贴般强视觉焦点 |

### 导入自定义主题（`Import Theme…`）

在主题菜单点击 **导入主题…** 选择一个 `.json` 文件即可覆盖任意 CSS 变量：

```json
{
  "name": "My Theme",
  "mode": "dark",
  "tokens": {
    "--win-bg": "#141418",
    "--card-bg": "#1D1D24",
    "--accent": "#FF783D"
  }
}
```

---

## 日常使用与快捷键

- **全局呼出 / 隐藏**：默认 **`⌃ ⌥ Space`**，可在「看板 → 全局快捷键」选择预设或点击 **自定义…**（也可直接点击窗口右下角快捷键胶囊）录制任意自定义组合键。
- **菜单栏常驻模式**：勾选「看板 → 仅在菜单栏显示（隐藏 Dock 图标）」后，Axis 会从 Dock 隐藏并在系统菜单栏显示极简 T 型图标——左键一键显隐窗口，右键打开完整菜单。
- **窗口置顶与记忆**：置顶状态独立于完整／极简模式；两种模式共用窗口锚点、分别记忆尺寸，支持多显示器与全屏辅助显示。
- **直接内联编辑**：双击任意区块（或键盘聚焦后按 **`F2`**）即可编辑对应 Markdown 段落；悬停停留可看到圆角微悬浮提示。
- **任务与分类管理**：支持自定义分类，勾选即归档并带划掉动效；空分类自动收拢为底部紧凑胶囊，点击可直接管理分类。
- **外部同步与安全写回**：按 **`⌘E`** 或点底栏文件名可打开外部文本编辑；在 Obsidian 修改保存后约 1 秒自动刷新。写回前采用版本哈希校验、文件协调、文件锁与原子替换，冲突时保留磁盘新内容与当前草稿。
- **中英文界面**：点顶栏 **`EN / 中文`** 切换应用界面与菜单语言，用户输入内容原样保存。

---

## Markdown 文件结构

所有业务数据存放在同一份 Markdown 中，支持保留 YAML Frontmatter 与普通笔记段落：

| Markdown 区块 | Axis 用途 |
| :--- | :--- |
| `## 长期主轴` | 顶部大标题（字段：`主轴标题`） |
| `## 中长期方向` | 主轴下的方向列表，兼容 SwiftBar |
| `## 今日待办` | 每个三级标题（`###`）对应一个任务分类；默认 `learn` / `build` / `publish` 分别显示为学习 / 构建 / 发布 |
| `## 完成记录` | 带时间戳的完成归档，如 `- [x] 2026-01-01 09:30 · learn · 阅读笔记` |
| `## T 型能力图` | 底部折叠区「T 型能力图」（知识广度、纵向能力） |
| `## 六个维度` | 底部折叠区「六个维度」；其中「当前重点补齐的能力」同步作为 T 图突破口与极简模式标题 |
| `## 阶段目标` | 底部单行阶段目标与进度（如 `1/3`），未设定时显示 `+ 设定阶段目标` |
| `## 每日闭环` | 底部折叠区「每日闭环」步骤列表 |

---

## AI Agent 协作与 DIY 定制

- **让外部 Agent（如 Obsidian Vault 助理）读写你的看板**：请阅读 [AXIS-FORMAT.md](AXIS-FORMAT.md)。只需在你自己知识库的 `AGENTS.md` / `CLAUDE.md` 中引用它即可，**不会与已有 `AGENTS.md` 冲突**。
- **下载源码后 DIY 魔改 Axis**：请阅读 [AGENTS.md](AGENTS.md) 中的「DIY & Customization Guide」，内含主题、布局、Markdown 协议与窗口行为的修改定位速查表。

---

## 项目结构

- `Sources/AxisCore/` — Markdown 解析、区块写回、版本校验与原子文件存储。
- `Sources/Axis/` — AppKit 非激活浮窗、全局快捷键、原生菜单与 `WKWebView` 桥接。
- `Sources/Axis/Web/` — 离线 HTML、8 套主题 Token（`themes.css`）、布局样式与交互脚本。
- `Assets/` — macOS 原生应用图标（`AppIcon.icns` / `AppIcon.png`）。
- `Tests/AxisCoreTests/` — 核心解析、归档、撤销与冲突保护的 XCTest 回归测试。
