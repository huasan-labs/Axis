---
name: axis-board
description: >-
  Convert existing Markdown notes, chat transcripts, project plans, or raw ideas
  into clean, glanceable Axis v2.x floating desktop boards (*.md), or create and
  slim down Axis boards from scratch. Automatically maps content semantics and
  headings to Axis visual components (# eyebrow, > Hero quote, ## **highlight
  card**, mermaid loops, t-chart, [x/y] progress bars, key-value ledgers, and
  <details> drawers) with narrow-window density control. Trigger whenever the
  user asks to convert a file to Axis format, create or polish an Axis board,
  turn notes into a desktop floating dashboard ("转成 axis 格式", "做成 axis 看板",
  "整理成桌面浮窗看板", "给 axis 建个看板", "瘦身/优化看板", "axis-board"),
  even if they only ask to make a note glanceable on desktop. Do NOT use for
  editing Axis app Swift/JS source code.
---

# Axis Board Designer (`axis-board`)

Turn any note, plan, or topic into a high-signal Markdown board designed for **Axis v2.x** — a narrow (350–420px) macOS floating window that stays readable in 3 seconds.

Axis renders purely from standard Markdown syntax with zero hardcoded section names. Your job is not just to reformat syntax, but to act as an **information architect**: decide which visual component fits each piece of meaning, keep the top screen uncluttered, and protect the user's original data.

---

## 1. Choose the Right Mode & Protect Source Data

Identify which workflow the user wants:

| Scenario | Behavior | File Safety Rule |
| :--- | :--- | :--- |
| **Convert an existing board** (e.g. `Dashboard.md`, old Axis v1 file, short checklist) | Rewrite directly in place into Axis v2.x syntax. | Always preserve YAML frontmatter, `#tags`, and existing `## 完成记录` history. |
| **Convert a long note / article / reference doc** (> ~60 lines or prose-heavy) | Distill into a narrow-window board. | **Do not overwrite the original long note** unless the user explicitly says "直接改原文件 / 原地覆盖". Default to saving a sibling file `<Name>-Board.md` (or ask if unclear). |
| **Create from scratch** (topic, goal, project, reading plan) | Generate a clean, ready-to-use `.md` board. | Keep it compact; remind the user they can open it in a new window with `⌘N` and assign a distinct theme color. |
| **Slim down / audit an existing board** | Compress verbose bullets, move low-frequency blocks into `<details>`, enforce single-card focus. | Never delete tasks or completed logs silently. |

---

## 2. Semantic → Visual Component Routing

Judge by **meaning and heading intent**, not literal keywords. Choose the component that makes the information scannable fastest in a narrow window:

| Content Intent / Heading Signal | Axis Markdown Syntax | Why & Parser Constraints |
| :--- | :--- | :--- |
| **Theme / Context Label** (e.g. 长期主轴, 当前项目, 今日金句) | `# 简短眉标` | Renders as a small accent eyebrow. Keep ≤ 12 chars. |
| **Core Thesis / North Star / Motto** | `> 一句话核心宣言` | Renders as large Hero display text; stays visible in Compact mode when placed above the main card. Keep to 1–2 short lines. |
| **Primary Focus / Actionable Tasks** (今日待办, 本周行动, 核心清单) | `## **标题**` + optional `### 分类` + `- [ ] 任务` | Bold H2 triggers the **elevated highlight card** with accent spine and top priority in Compact mode. If it contains `- [ ]`, Axis activates checkboxes, progress bar, History tab, and 7-day auto-archiving. |
| **Cycle / Loop / Flywheel / Workflow / Steps** (闭环, 循环, 飞轮, 流程, 链路) | ```` ```mermaid ```` (`flowchart LR` or `TD`) | Axis includes a zero-dependency SVG renderer for node chains (`A --> B --> C`). Closing the chain (`C --> A`) draws a dashed return arc underneath. **Constraint**: 3–5 short nodes (2–6 chars each); use `-->` chains only — do not use `subgraph`, `sequenceDiagram`, `pie`, or edge labels (`--\|label\|-->`). |
| **T-Shaped Skills / Breadth + Depth + Focus** (T 型能力, 能力模型, 优势与突破口) | ```` ```t-chart ```` | 3 lines: `知识广度：...` / `长期手艺：...` / `当前突破口：...`. Renders as a borderless geometric T-diagram. |
| **Milestones / OKRs / Reading or Project Progress** (阶段目标, 里程碑, 进度) | `- 事项描述 [2/5]` or `- 事项描述 [65%]` | Trailing `[done/total]` or `[xx%]` auto-renders a slim progress bar with tabular badge. |
| **Structured Attributes / Dimensions / Rules** (六个维度, 项目参数, 原则对照) | `- 键：值` (≥ 2 consecutive lines) | Auto-aligns into a two-column property ledger. **Constraint**: key before `：` / `:` must be 1–18 chars and line must not contain `://`. |
| **Key Takeaways / Directions / Scratchpad** | `- 要点内容` | Renders with accent `→` prefix. Supports `**bold**`, `*italic*`, `` `code` ``, and `#tag` pills. |
| **Low-Frequency Reference / Background / Frameworks** | `<details><summary>标题</summary>...</details>` | Collapses into a clean single-line drawer (hidden in Compact mode). Can nest `t-chart`, `mermaid`, ledgers, or lists inside. Always leave a blank line after `</summary>` and before `</details>`. |
| **Completed History** | `## 完成记录` | Leave at the bottom if the board has tasks. Format: `- [x] YYYY-MM-DD HH:mm · 分类 · 内容` (Axis also auto-archives `- [x]` tasks on next read). |

---

## 3. Narrow-Window Aesthetic Discipline

A floating desktop board fails when it turns into a wall of text. Apply these four rules before writing the file:

1. **One Hero Card Rule**: Use `## **加粗标题**` for **at most 1–2** focal blocks (default: 1, usually the active task card). If every section is bolded, nothing stands out.
2. **3-Second First Screen**: Place `#` eyebrow → `>` Hero statement → 2–3 tight bullets → `## **Main Card**` at the top. Push anything you don't act on daily (frameworks, dimensions, loops, background notes) into `<details>` drawers below.
3. **Ruthless Line Compression**: Rewrite prose paragraphs into crisp single-line bullets (aim for ≤ 24 Chinese chars or ≤ 12 English words per line). Keep original meaning and `#tags`; cut filler.
4. **Clean Task Hygiene**:
   - Keep each `- [ ]` task on a single line (no multi-line indented task bodies).
   - If the source has categories (`### learn`, `### build`, `### publish`, or custom domains) plus ungrouped tasks, sort ungrouped tasks into the matching category when obvious so the board avoids a stray "Uncategorized" block.

---

## 4. Transformation Example

**Before (messy raw note):**
```markdown
---
tags: [project]
---
我这个月的核心目标是把个人英语输出系统搭起来。
原则上每天都要坚持：先输入一段地道表达，然后马上开口复述，再发一条动态拿反馈，最后整理进生词本，形成一个正循环。
目前的进度是 30 天打卡已经完成了 12 天，核心书单 4 本读完了 1 本。
这周要做：整理高频连接词、录一条 2 分钟口播、修一下录音脚本。
背景信息：目标受众是程序员，工具用 Obsidian + Axis，每天固定早上 8 点执行。
```

**After (Axis v2.x board):**
```markdown
---
tags: [project]
---

# 英语输出系统

> 把输入变成每天可见的真实表达

## **本周行动**
### 输入
- [ ] 整理高频连接词
### 输出
- [ ] 录一条 2 分钟口播
### 工具
- [ ] 修复录音脚本

## 阶段进度
- 30 天连续打卡 [12/30]
- 核心书单精读 [1/4]

<details>
<summary>学习正循环</summary>

```mermaid
flowchart LR
  地道输入 --> 开口复述 --> 公开反馈 --> 生词沉淀 --> 地道输入
```

</details>

<details>
<summary>项目设定</summary>

- 目标受众：程序员
- 核心工具：Obsidian + Axis
- 固定节奏：每天 08:00

</details>

## 完成记录
```

---

## 5. Final Verification Checklist

Before finishing, verify the output against these quick checks:
- [ ] Original YAML frontmatter and `## 完成记录` (if any) are preserved intact.
- [ ] Every cycle/process section uses `mermaid` (`flowchart LR`/`TD`, 3–5 short nodes, `-->` only).
- [ ] Every quantifiable goal uses `[x/y]` or `[xx%]` progress bar syntax.
- [ ] Low-frequency reference blocks are tucked inside `<details><summary>...</summary> ... </details>` with blank lines around inner Markdown.
- [ ] Only the primary action/focus section uses `## **加粗标题**`.
- [ ] If creating a new board or multi-window workflow, briefly tell the user the saved file path so they can open it in Axis via `⌘N` or `⌘O`.
