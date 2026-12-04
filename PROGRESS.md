# Axis 开发进度

## 项目目标

让使用者在同一张 macOS 看板上对照长期主轴、T 型能力与阶段目标，安排每天的学习和实践，并通过完成记录回看行动。

## 当前进度

2026-12-04 · **v2.1.0（多窗口独立看板 + 按页主题隔离）已正式发布上线**（`https://github.com/huasan-labs/Axis` + `huasan-labs/homebrew-tap`）。12/12 XCTest 通过，App 体积 **1.5 MB**，已安装至 `/Applications/Axis.app` 运行，`.build` 缓存已清理。下一阶段可为 `README.md` / `README.en.md` 补充实机截图或规划 `v2.2.0`。

## 关键技术决策

| 决策 | 原因与实现位置 |
| --- | --- |
| 单个本地 Markdown 作为业务数据源 | 便于用现有编辑器和 SwiftBar 共同维护。读写集中在 `Sources/AxisCore/Board.swift`，保存前核对版本，再加锁并原子替换。 |
| Swift + AppKit 管窗口，WKWebView 管展示 | 全局快捷键、非激活式浮窗和登录启动在 `Sources/Axis/main.swift`；离线界面在 `Sources/Axis/Web/`。 |
| 个人数据与源码分离 | 应用通过系统选择器连接实际文件；仓库只用 `Example.md` 演示业务数据。接续记录使用通用示例，避免写入私人目标或路径。 |

## 已完成事项

- **看板与任务**：完整／极简模式、T 型能力图、阶段进度、可编辑的任务分类、任务编辑与排序、按日期查看 Log 和撤销归档均已实现。
- **数据验收**：已在真实窗口走通新增、改名、完成和撤销。外部编辑可自动刷新；编辑期间遇到版本冲突会保留磁盘原文和输入草稿。重启后已读回选中的文件。
- **桌面验收**：Release 构建和签名校验通过。已验证切换置顶、其他应用全屏时浮窗可见，以及重复注册全局快捷键时能检测冲突。
- **输入源快捷键**：本机现有组合与系统「下一个输入源」重合，可从「看板 → 全局快捷键」改选。用户确认豆包 Shift 可用，系统拼音切换方式属误认。
- **双屏位置**：定位到切换模式时恢复了另一模式的完整历史坐标。已改为单份窗口位置与分模式尺寸，切换以当前屏幕左上锚点为准；已用真实 NSPanel 在本机两台显示器上分别验证往返切换、左上角与底部边界。
- **外观**：两套中性灰与系统蓝配色已应用到窗口内容、控件和每日闭环。默认跟随系统，保留手动深浅选择；已用 WKWebView 加载打包资源，四种系统／手动外观组合的背景和图片加载检查均通过。
- **项目接续**：根目录已建立进度文档，接手与逐步更新规则见 [AGENTS.md](AGENTS.md)。

## 待解决问题及下一步

| 待验证项 | 操作与通过条件 |
| --- | --- |
| 界面自定义与历史归档（建议，待定） | 闭环步骤已可编辑。剩余候选为区块显隐、自定义顺序，以及按月存放较早的完成记录。待确定范围后实施。 |
| 全局快捷键的物理按键操作 | 让另一应用获得焦点，连续两次按 Control + Option + Space，确认 Axis 隐藏后再次显示。此前仅验证了系统注册与冲突检测。 |
| 登录启动与每日首次展示 | 在用户方便注销时启用两项设置，重新登录，确认 Axis 自动启动并展示；当天退出并再次启动，确认窗口保持隐藏且仍可手动唤起。 |

每完成一项验收，立即把实际结果移入「已完成事项」。若未通过，在本表保留复现条件和下一步排查动作。

## 看板编辑与结构映射迭代

- **映射与迁移**：正文从「长期主轴」开始，各区块与看板同序。保留现有 frontmatter 和 SwiftBar 的「中长期方向」「今日待办」标题；迁移前后用 Axis 和 SwiftBar 解析器对照，既有字段、方向、任务、状态和记录一致。
- **直接编辑**：区块表单写回 Markdown，沿用版本检查。WKWebView 测试使用独立副本，验证了修改阶段目标、新增分类和任务后的磁盘内容。分类改名、删除保护、撤销、外部修改冲突均有 XCTest 覆盖。
- **语言与用户内容**：英文／中文切换保存在本机偏好。已用安装版验证英文菜单、默认分类译名、中文用户内容及原样保存；切回中文后正式文件哈希与切换前一致。

## 区块双击编辑

已将完整／极简看板的编辑入口移到内容区块。双击待办标题管理分类、分类标题定位到该分类、任务或历史行编辑对应事项。沿用版本检查。已用实际安装窗口双击阶段目标和今日待办验证对应表单；打包资源在 WKWebView 中完成了编辑保存、分类与任务操作，并检查复选框事件不会打开编辑器。归档记录编辑保留时间且仍可撤销，已加入 XCTest。

## T 型能力图突破口编辑

图中「当前突破口」引用六个维度的「当前重点补齐的能力」。已补齐 T 图编辑表单第三项，并为突破口节点增加直接双击定位；安装版表单已读回「当前突破口」的实际值。新增回归测试验证了已有字段原位写回、缺失字段补入六个维度，以及不产生重复字段。

## 8 套高对比主题精简、微悬浮提示、App Icon、首次引导与 README

- **主题精简与高对比拉升**（`Sources/Axis/Web/themes.css`、`board.js`、`main.swift`）：收拢为 **8 套精选主题**（4 套高醒目浅色：`Warm Paper`、`Sage Mist`、`Latte Cream`、`Studio Slate` + 4 套高醒目暗黑：`Signal Amber`、`Forest Pine`、`Espresso Gold`、`Obsidian Paper`）并保留 `Import Theme…` JSON 导入；大幅提高暗色主题字色亮度与浅色主题字色深度，解决文字不清问题。
- **去除右上角编辑遮挡 + 圆角微悬浮气泡**（`Sources/Axis/Web/style.css`、`board.js`、`index.html`）：移除遮挡正文的 `.edit-hint` 角落按钮与原生方框 tooltip，改为悬停 420ms 后出现的圆角微悬浮提示气泡（`#hoverTip`）。
- **App Icon 与打包集成**（`Assets/AppIcon.icns`、`Assets/AppIcon.png`、`Info.plist`、`scripts/build.sh`）：设计并生成黑曜石圆角底 + 象牙白 T 型主轴 + 信号橙核心交点的 macOS 原生多分辨率 `.icns` 图标，写入 `CFBundleIconFile` 并随 Release 脚本自动打包签名。
- **首次使用引导**（`Sources/Axis/Web/index.html`、`board.js`、`language.js`、`main.swift`）：新增 `#onboarding` 首次引导弹窗，清晰展示当前 `Dashboard.md / Board.md` 路径与 `## 完成记录` 归档机制，支持一键选择已有 Markdown 文件，并在「看板」菜单保留随时重开入口。
- **文档更新**（`README.md`）：重写新版 `README.md`（含图标展示、三段式架构、8 套主题说明、首次引导与 Markdown 结构），按用户要求暂不执行 `git push`。
- **验证**：`node --check` 校验通过，`swift test` 9/9 通过，`./scripts/build.sh` 构建签名并打包 `AppIcon.icns` 通过，已重启 `build/Axis.app` 验收。

## 菜单栏模式、自定义快捷键、5 秒提示与 Agent 协议文档

- **提示自动收起**（`Sources/Axis/Web/board.js`）：圆角微悬浮编辑提示气泡显示 5 秒后自动隐藏。
- **菜单栏常驻模式**（`Sources/Axis/main.swift`）：新增「仅在菜单栏显示（隐藏 Dock 图标）」设置（`hideDock` 持久化），切换至 `.accessory` 模式并在系统菜单栏展示极简模板 T 型图标（左键显隐窗口，右键弹出完整功能菜单）。
- **自定义全局快捷键**（`Sources/Axis/main.swift`、`index.html`、`style.css`、`board.js`、`language.js`）：在「全局快捷键」菜单与底栏快捷键胶囊增加「自定义…」录制弹窗，支持捕获含修饰键的组合并校验冲突后持久化。
- **Agent 协议与 DIY 指引**（`AXIS-FORMAT.md`、`AGENTS.md`、`README.md`）：新增独立 `AXIS-FORMAT.md` 避免与外部知识库 `AGENTS.md` 冲突，并在仓库 `AGENTS.md` 补充 DIY 定制速查表。
- **验证**：`node --check` 校验通过，`swift test` 9/9 通过，`./scripts/build.sh` 打包签名通过，已重启 `build/Axis.app`。

## 冷热分离按月归档（保留 7 天 + `Archive/YYYY-MM.md`）

- **核心归档引擎**（`Sources/AxisCore/Board.swift`、`Tests/AxisCoreTests/BoardTests.swift`）：新增 `ArchiveStore`，自动将早于最近 7 天的完成记录先原子写入同级 `Archive/YYYY-MM.md`（幂等去重），确认落盘后再从主看板 `## 完成记录` 移除；支持统一加载历史冷归档。新增回归测试 `testMonthlyArchiveMovesOldLogsAndKeepsRecentSevenDays`。
- **归档目录自定义与合并展示**（`Sources/Axis/main.swift`、`index.html`、`board.js`、`style.css`、`language.js`）：默认使用主文件同级 `Archive/`，支持在「看板 → 选择归档目录…」与首次引导弹窗自定义目录并持久化；「完成记录」视图无缝合并近 7 天热记录与按月冷归档（冷归档显示「已归档」徽章）。
- **验证**：`node --check` 校验通过，`swift test` 10/10 通过，`./scripts/build.sh` 打包签名通过，已重启 `build/Axis.app` 并完成本地 Git 提交（未 push）。

## 交互降噪：移除悬浮气泡与底栏、新增上下文右键菜单

- **零干扰悬浮与右键菜单**（`Sources/Axis/Web/index.html`、`style.css`、`board.js`、`language.js`）：彻底移除跟随鼠标弹出遮挡视线的 `#hoverTip` 气泡及底部 `<footer>` 状态栏，释放底部垂直空间；新增与当前主题融合的自定义上下文右键菜单（支持快速编辑当前区块/任务/分类、在文本编辑器打开 Markdown、选择文件/归档目录、自定义全局快捷键与重开使用引导）。
- **验证**：`node --check` 校验通过，`swift test` 10/10 通过，`./scripts/build.sh` 构建签名并覆盖安装到 `/Applications/Axis.app` 启动运行，已清理 `.build` 缓存。

## 原生 macOS 细节打磨：状态栏常驻、尺寸记忆、右下角缩放提示与统一设置弹窗

- **右下角 45° 缩放斜线**（`Sources/Axis/Web/index.html`、`style.css`）：新增 3 条 45° 极细斜线（`pointer-events: none`），视觉提示右下角可拖拽调整窗口尺寸。
- **窗口尺寸记忆**（`Sources/Axis/main.swift`）：`Dashboard` 接入 `NSWindowDelegate`，在 `windowDidResize`、`windowDidMove` 与隐藏前持久化窗口坐标及对应模式尺寸，隐藏再打开与重启均保留用户拖拽大小。
- **状态栏图标常驻**（`Sources/Axis/main.swift`）：`ensureStatusItem()` 启动即常驻系统菜单栏（左键显隐、右键菜单），不再仅在隐藏 Dock 时出现。
- **左上角 `Axis` 菜单与统一设置弹窗**（`Sources/Axis/main.swift`、`index.html`、`style.css`、`board.js`、`language.js`）：补齐「关于 Axis」「设置… (`⌘,`)」「隐藏 Axis (`⌘H`)」；新增 `#appSettings` 偏好设置弹窗集中管理文件、归档目录、快捷键与系统开关；右键菜单同步加入「隐藏看板」与「偏好设置…」。
- **更新日志**：新增 [CHANGELOG.md](CHANGELOG.md) 并纳入 Git 跟踪。
- **验证**：`node --check` 与 `swift test`（10/10）全部通过，`./scripts/build.sh` 重新打包签名并覆盖安装到 `/Applications/Axis.app` 运行，`.build` 缓存已清理。

## 公开发布 `v0.1.1` 与 Homebrew Tap 上线

- **开源仓库与双语文档**：在 `huasan-labs` 组织下创建公开仓库 `https://github.com/huasan-labs/Axis`，完成隐私脱敏核查、10 个 GitHub Topics 配置，以及按 `push-github` 规范重写的中英双语 [README.md](README.md) / [README.en.md](README.en.md)（含 Windows 版 Issue 入口，不含收款码）。
- **Release 与 Homebrew Cask**：发布 `v0.1.1` Release（`Axis-0.1.1.zip` 1.0 MB，验证 `HTTP/2 200`），同步创建并更新 `https://github.com/huasan-labs/homebrew-tap` 的 `Casks/axis.rb`；用户可直接通过 `brew install --cask --no-quarantine huasan-labs/tap/axis` 安装。
- **下一步接续动作**：
  1. 开发 **v2.1.0 多窗口支持**：将 `main.swift` 的单窗口逻辑抽离为独立的 `BoardWindowController`，支持 `⌘N` 同时打开多个 `.md` 独立浮窗（各自记忆位置/尺寸/置顶/极简模式；显示/隐藏快捷键一键全显隐，同时状态栏与窗口右键支持单独显隐指定窗口；重启自动恢复）。
  2. 为 `README.md` / `README.en.md` 补充 v2.0.0 实机截图。

## v2.0.0 纯语法驱动自由 Markdown 渲染引擎

- **零写死板块，空文件即空白画布**（`Sources/AxisCore/Board.swift`、`Sources/Axis/Web/markdown-view.js`、`index.html`、`board.js`）：彻底移除写死的「长期主轴 / 六个维度 / T 型能力图 / 每日闭环」固定壳子；`Board` 透出 `bodyMarkdown` / `bodyStartLine` 并新增无损行区间编辑 `replaceLines` 与 `appendBody`，新增回归测试 `testReplaceLinesAndAppendBodyPreserveFrontmatter`。
- **语法 → 组件映射**：`#` 一级标题渲染 Hero 大标题、`>` 金句引语块、`- ` 要点列表（支持 `**粗体**` / `` `代码` `` / `#标签` 胶囊）、`- 键：值` 左右属性表、`- 文本 [2/4]` 或 `[65%]` 进度条、```` ```t-chart ```` 去框化 T 型能力图、```` ```mermaid ```` 内置零依赖原生 SVG 流程图/闭环图、`<details><summary>` 单行折叠参考区，以及高优先级的实体「待办主卡」（在极简模式中与顶部 `#` / `>` 一同聚焦展示）。
- **验证**：`node --check`（3 个 JS 文件）通过，`swift test` 11/11 通过，`./scripts/build.sh` 打包签名通过（App 体积仍为 1.4 MB），已覆盖安装并启动 `/Applications/Axis.app` 待用户检查效果（暂未 push）。

## v2.1.0 多窗口支持（同时打开任意多个独立 Markdown 看板）

- **会话模型与无损迁移**（`Sources/AxisCore/WindowSession.swift`、`Tests/AxisCoreTests/BoardTests.swift`）：新增 `WindowRecord` 与 `WindowSession`，将多窗口清单（路径、Security-Scoped Bookmark、归档目录、置顶、极简模式、独立主题 `themeId`、独立显隐状态、独立窗口 frame key）持久化至 `UserDefaults`；首次升级自动将 v2.0.0 单窗口配置与 `AxisPanel` 坐标无损迁移为首个主窗口，并按标准化路径去重防止重复打开同一 `.md` 文件。新增回归测试 `testWindowSessionMigrationAndPersistence`。
- **多窗口架构抽离与独立主题隔离**（`Sources/Axis/BoardWindowController.swift`、`Sources/Axis/PanelLayout.swift`、`Sources/Axis/main.swift`）：
  - 将原单窗口 `NSPanel + WKWebView + Store + FileStamp` 抽离为独立的 `BoardWindowController`，支持按 `⌘N` 或菜单/右键「新建看板窗口…」同时打开任意多个 `.md` 独立浮窗（新窗口自动相对当前窗口错位展开，各自记忆坐标/尺寸/置顶/极简模式/主题颜色/归档目录；支持 Finder/Dock 拖入 `.md` 直接以新窗口打开）。
  - **窗口主题互相隔离**：每个窗口在顶栏或菜单栏切换主题时仅作用于当前窗口并独立持久化（不同页面可配不同配色快速区分），互不影响；导入自定义 JSON 主题同样仅应用到当前窗口。
  - **显隐与关闭策略**：全局快捷键与状态栏左键一键全显隐（并记忆隐藏前可见的窗口集合，再次呼出时精准恢复）；状态栏右键菜单与顶部「窗口」菜单列出所有已打开看板并支持点击单独显隐某一个窗口；关闭（`⌘W` / 红灯 / 右键「关闭此看板窗口」）在多窗口时移除该窗口并清理 `WKScriptMessageHandler` 防泄漏，仅剩最后一个窗口时退化为隐藏以保持菜单栏常驻。
- **Web 右键菜单适配**（`Sources/Axis/Web/board.js`、`Sources/Axis/Web/language.js`）：新增「新建看板窗口… (`⌘N`)」，多窗口时自动切换为「隐藏此窗口」并显示「关闭此看板窗口 (`⌘W`)」。
- **验证与发布**：`node --check`（3 个 JS 文件）通过，`swift test` 12/12 通过，`./scripts/build.sh` 打包签名通过（1.5 MB），已清理旧副本 `~/Applications/Axis.app` 并覆盖安装至 `/Applications/Axis.app` 实机验收通过；已完成 `v2.1.0` Release 发布、Homebrew Tap Cask 更新及中英双语 `README` / `CHANGELOG.md` 同步。
- **下一步接续动作**：
  1. 为 `README.md` / `README.en.md` 补充 v2.1.0 多窗口彩色看板实机截图。
  2. **配套 Skill 同步约定**：本机 `~/.agents/skills/axis-board/SKILL.md` 已软链接指向仓库 `skills/axis-board/SKILL.md`（单点事实源）；后续迭代 `axis-board` Skill 后，记得在 Axis 仓库提交并推送更新。
