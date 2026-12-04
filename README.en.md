> 🌐 **中文版**: [README.md](./README.md)

<p align="center">
  <img src="Assets/AppIcon.png" width="96" height="96" alt="Axis App Icon" />
</p>

<h1 align="center">Axis</h1>

<p align="center">
  <strong>A native macOS floating dashboard that pins your long-term North Star and daily actions to one local Markdown file</strong>
</p>

<p align="center">
  <a href="https://github.com/huasan-labs/Axis/releases"><img src="https://img.shields.io/github/v/release/huasan-labs/Axis?style=flat-square&color=C84B1F" alt="Release" /></a>
  <img src="https://img.shields.io/badge/macOS-13%2B-14110E?style=flat-square&logo=apple&logoColor=white" alt="macOS 13+" />
  <img src="https://img.shields.io/badge/Swift-5.9%2B-F05138?style=flat-square&logo=swift&logoColor=white" alt="Swift 5.9+" />
  <img src="https://img.shields.io/badge/Dependencies-0-186A45?style=flat-square" alt="Zero Dependencies" />
  <img src="https://img.shields.io/badge/Obsidian-Compatible-7C3AED?style=flat-square" alt="Obsidian Compatible" />
</p>

---

## Why Axis

- **Multi-window boards with per-window theme isolation (v2.1)**: Press **`⌘N`** (or drag `.md` files onto the Dock icon) to open any number of independent floating boards side by side. Each window remembers its own position, Full/Compact size, pin state, archive folder, and **independent color theme** so you can color-code boards at a glance. Toggle all windows at once with your global shortcut, or toggle individual windows from the menu bar.
- **Pure Markdown syntax-driven engine, zero hardcoded sections (v2.0)**: An empty Markdown file is a blank canvas. Every visual component is driven strictly by standard Markdown syntax—build a North Star + Daily Actions + T-Chart + Mermaid Loop dashboard, or strip it down into a minimalist quote/scratchpad window.
- **8 curated high-contrast themes + JSON import (isolated per window)**: 4 crisp light themes (default `Warm Paper`) + 4 anti-submersion dark themes (`Signal Amber`, `Forest Pine`, `Espresso Gold`, `Obsidian Paper`) designed to stay unmistakably visible against dark macOS desktops—independently configurable per board, plus custom JSON token overrides.
- **Two-way binding to a single local Markdown file (File-over-App)**: Zero cloud accounts, zero proprietary databases. Point Axis to your Obsidian `Dashboard.md` (or any UTF-8 Markdown file); external edits auto-refresh in ~1 second, and double-clicking any block edits its exact Markdown lines losslessly while preserving YAML frontmatter.
- **Automatic monthly archiving**: Keeps only the recent 7 days of completed items in your main board so it stays lean forever; older logs automatically roll into `Archive/YYYY-MM.md` alongside your board (or a custom archive folder) and remain seamlessly browsable by date inside Axis.
- **Built to be AI-Agent-Friendly**: Designed for both humans and AI agents (Codex, Claude Code, AGY, WorkBuddy). `Axis.app` bundles an independent `AXIS-FORMAT.md` schema (zero collision with your Vault's `AGENTS.md`) plus a source DIY guide (`AGENTS.md`), and includes a one-click **Copy AI Agent Prompt** action that bundles your exact board path + format spec ready to paste into any agent.
- **Lightweight native macOS craft**: Built with pure Swift & AppKit + system `WKWebView`, including a zero-dependency built-in Mermaid SVG renderer (~**1.5 MB** app bundle). Features custom global shortcut recording, always-on menu bar icon, optional Dock hiding, per-window Full/Compact sizing & theme memory, and instant EN/中文 UI switching.

---

## Markdown Syntax → Visual Component Mapping

100% standard Markdown that stays clean and readable in Obsidian and GitHub:

| Markdown Syntax | Axis Component | Typical Use |
| :--- | :--- | :--- |
| `# Title` | Accent-colored eyebrow label | Top section label (e.g. `# North Star` / `# Daily Motto`) |
| `> Quote` | Bold large Hero display text | Core North Star statement / quote |
| `## **Title**` | **Elevated Highlight Entity Card** (accent spine; prioritized in Compact mode) | Recommended for `## **Daily Actions**` (containing `- [ ]` activates progress bar, History tab & monthly archiving), or any focal card |
| `- List item` | Accent `→` bullet list (supports `**bold**`, `` `code` ``, `#tag` pills) | Long-term directions / scratchpad notes |
| `- Key: Value` | Left-right aligned property ledger (2+ consecutive lines) | Six dimensions / project metadata |
| `- Text [2/4]` or `[65%]` | Auto-parsed slim progress bar with tabular ratio | Milestones / reading progress |
| ```` ```t-chart ```` | Borderless architectural T-shaped skills diagram | Breadth / Depth / Focus breakdown |
| ```` ```mermaid ```` | Built-in zero-dependency SVG flowchart / loop diagram | Daily loop / workflows (`flowchart LR / TD`) |
| `<details><summary>` | Single-line collapsible reference row (nestable) | Low-frequency reference sections |

---

## Quick Start

### Option 1: Install via Homebrew (Recommended, macOS 13+)

```sh
brew install --cask --no-quarantine huasan-labs/tap/axis
```

Upgrade & uninstall:

```sh
brew upgrade --cask --no-quarantine huasan-labs/tap/axis
brew uninstall --cask axis
```

> Note: Builds currently use local ad-hoc signing; `--no-quarantine` prevents macOS Gatekeeper from blocking first launch. If Homebrew prompts to trust the third-party tap, run `brew trust huasan-labs/tap`.

### Option 2: Build from Source

Requires **macOS 13+** and **Swift 5.9+** (Xcode Command Line Tools), with zero external dependencies:

```sh
git clone https://github.com/huasan-labs/Axis.git
cd Axis
swift test            # Run the 12-test core regression suite
./scripts/build.sh    # Build Release, bundle assets & icon, and ad-hoc sign
open build/Axis.app   # Launch Axis
```

### First Launch & File Locations

An onboarding dialog appears on first launch showing your exact file paths (reopen anytime via **Board → File Locations & Setup Guide…**):

- **Main board file**: Defaults to `~/Library/Application Support/Axis/Board.md`; press **`⌘O`** anytime to link your own Obsidian `Dashboard.md`.
- **Monthly archive folder**: Defaults to `Archive/YYYY-MM.md` next to your board file (customizable via **Board → Choose Archive Folder…**).

---

## Theme System (8 Curated + Custom JSON)

Switch themes from the macOS **Theme** menu or the quick-picker in each window header — **persisted independently per window** so different boards can carry distinct color cues:

| Group | Theme | Character |
| :--- | :--- | :--- |
| **High-Contrast Light** | **Warm Paper** *(Default Light)* | Warm rice-paper canvas + terracotta accent for low-glare reading |
| | **Sage Mist** | Soft pine-mist canvas + deep forest green accent |
| | **Latte Cream** | Warm parchment canvas + roasted amber accent |
| | **Studio Slate** | Cool slate frame + crisp white hero card with terracotta spine |
| **High-Vis Dark** | **Signal Amber** *(Default Dark)* | 1.5px signal-orange border + 3px top luminous edge for instant visibility |
| | **Forest Pine** | Deep pine canvas + lime accent that separates naturally from grey apps |
| | **Espresso Gold** | Warm dark roast canvas + amber top glow |
| | **Obsidian Paper** | Dark outer frame + low-glare warm rice-paper sticky hero card |

Use **Import Theme…** to load any `.json` file overriding CSS tokens from [themes.css](Sources/Axis/Web/themes.css).

---

## Everyday Workflow & Shortcuts

- **Multi-window control**: Press **`⌘N`** (or right-click → *New Board Window…*) to open additional `.md` boards; **`⌘W`** closes the active window (or hides it if it's the last one). Right-click the menu bar icon or open the **Window** menu to toggle individual boards.
- **Toggle anywhere**: Default **`⌃ ⌥ Space`** toggles all active windows at once (restoring the exact visible set), or record your own under **Board → Show / Hide Shortcut → Custom…** or **Settings (`⌘,`)**.
- **Always-on menu bar icon & Dock toggle**: The T-axis icon stays in your macOS menu bar at all times (left-click to toggle, right-click for menu); optionally hide the Dock icon in **Settings (`⌘,`)**.
- **Inline editing & context menu**: Double-click any section (or focus and press **`F2`**) to edit; **right-click** anywhere to edit the current block, open the source Markdown (**`⌘E`**), hide the board, or open **Settings (`⌘,`)**; drag the bottom-right 45° grip to resize with persistent window memory.
- **Zero-friction AI Agent integration, Companion Skill & DIY**:
  - `AXIS-FORMAT.md` and `AGENTS.md` are bundled right inside `Axis.app`. Click **Copy AI Prompt** in the Board menu or **Settings (`⌘,`)** to copy your exact board path + Markdown schema for ChatGPT, Gemini, Codex, Claude Code, or AGY.
  - **Official Companion Skill ([skills/axis-board](skills/axis-board/SKILL.md))**: Copy into `~/.agents/skills/axis-board/` (or `~/.claude/skills/axis-board/`) so your AI agent can automatically map any note's semantics to `mermaid` loops, `t-chart`, progress bars, and `<details>` drawers on command.
  - Forking and customizing Axis source code → see [AGENTS.md](AGENTS.md).

---

## Design Principles

1. **Markdown is the sole source of truth**: Axis is a high-signal two-way renderer; your data stays plain text and portable forever.
2. **Restraint & clarity**: One solid action card on screen, keeping focus locked on today's work while long-term context stays one glance away.
3. **Safe writes first**: Every write checks file revision hashes, uses file coordination/locks and atomic replacement, and preserves both disk changes and drafts on conflict.

---

## Changelog (Actively Maintained)

Full details in [CHANGELOG.md](CHANGELOG.md) and [Releases](https://github.com/huasan-labs/Axis/releases):

| Version | Date | Highlights |
| :--- | :--- | :--- |
| **v2.1.0** | 2026-12-04 | **Multi-window boards & per-window themes**: Open multiple `.md` boards via `⌘N` or Dock drag-and-drop; independent position/size/pin/compact/theme memory per window; global toggle-all + menu bar per-window toggle |
| **v2.0.0** | 2026-12-04 | **Pure Markdown syntax-driven engine**: Zero hardcoded sections, `#`/`>`/`## **highlight cards**`/property ledgers/progress bars/`t-chart`/built-in zero-dep `mermaid` SVG & `<details>`, lossless line-range editing |
| **v0.1.3** | 2026-12-04 | Auto-dismiss toast notifications, Dock-mode activation fallback, and AI-agent-friendly documentation |
| **v0.1.2** | 2026-12-04 | Native menu bar activation fix, bundled `AXIS-FORMAT.md` & `AGENTS.md`, one-click **Copy AI Prompt** |
| **v0.1.1** | 2026-12-04 | Always-on menu bar icon, persistent window resize memory, 45° resize grip, unified Settings (`⌘,`) & context menu |
| **v0.1.0** | 2026-12-04 | Initial public release: 8 high-contrast themes, monthly cold/hot archiving, custom global shortcut & Homebrew Cask |

---

## Feedback & Platform Requests

Found a bug, have a feature idea, or **need a Windows version? Please open an [Issue](https://github.com/huasan-labs/Axis/issues) to let me know.**

---

## Support & Connect

### Reach huasan

| Platform | Handle |
| :--- | :--- |
| 💬 WeChat | `huasanai` |
| 🐦 X | [@huasan01](https://x.com/huasan01) |
| 🎬 Douyin | [@画伞](https://v.douyin.com/zHu4VUhztes/) |
