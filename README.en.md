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

- **Three-tier visual hierarchy**: Borderless North Star & long-term directions at the top → one elevated solid **Daily Actions** hero card in the middle → borderless single-line collapsible reference rows (T-shaped skills, six dimensions, milestone, daily loop) at the bottom.
- **8 curated high-contrast themes + JSON import**: 4 crisp light themes (default `Warm Paper`) + 4 anti-submersion dark themes (`Signal Amber`, `Forest Pine`, `Espresso Gold`, `Obsidian Paper`) designed to stay unmistakably visible against dark macOS desktops, plus custom JSON token overrides.
- **Two-way binding to a single local Markdown file**: Zero cloud accounts, zero proprietary databases. Point Axis to your Obsidian `Dashboard.md` (or any UTF-8 Markdown file); external edits auto-refresh in ~1 second while preserving YAML frontmatter and unrelated sections intact.
- **Automatic monthly archiving**: Keeps only the recent 7 days of completed items in your main board so it stays lean forever; older logs automatically roll into `Archive/YYYY-MM.md` alongside your board (or a custom archive folder) and remain seamlessly browsable by date inside Axis.
- **Built to be AI-Agent-Friendly**: Designed for both humans and AI agents (Codex, Claude Code, AGY, WorkBuddy). `Axis.app` bundles an independent `AXIS-FORMAT.md` schema (zero collision with your Vault's `AGENTS.md`) plus a source DIY guide (`AGENTS.md`), and includes a one-click **Copy AI Agent Prompt** action that bundles your exact board path + format spec ready to paste into any agent.
- **Lightweight native macOS craft**: Built with pure Swift & AppKit (~**1.4 MB** app bundle, zero third-party dependencies). Features custom global shortcut recording, always-on menu bar icon, optional Dock hiding, independent window sizing for Full/Compact modes, and instant EN/中文 UI switching.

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
swift test            # Run the 10-test core regression suite
./scripts/build.sh    # Build Release, bundle assets & icon, and ad-hoc sign
open build/Axis.app   # Launch Axis
```

### First Launch & File Locations

An onboarding dialog appears on first launch showing your exact file paths (reopen anytime via **Board → File Locations & Setup Guide…**):

- **Main board file**: Defaults to `~/Library/Application Support/Axis/Board.md`; press **`⌘O`** anytime to link your own Obsidian `Dashboard.md`.
- **Monthly archive folder**: Defaults to `Archive/YYYY-MM.md` next to your board file (customizable via **Board → Choose Archive Folder…**).

---

## Theme System (8 Curated + Custom JSON)

Switch themes from the macOS **Theme** menu or the quick-picker in the window header:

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

- **Toggle anywhere**: Default **`⌃ ⌥ Space`**, or record your own under **Board → Global Shortcut → Custom…** or **Settings (`⌘,`)**.
- **Always-on menu bar icon & Dock toggle**: The T-axis icon stays in your macOS menu bar at all times (left-click to toggle, right-click for menu); optionally hide the Dock icon in **Settings (`⌘,`)**.
- **Inline editing & context menu**: Double-click any section (or focus and press **`F2`**) to edit; **right-click** anywhere to edit the current block, open the source Markdown (**`⌘E`**), hide the board, or open **Settings (`⌘,`)**; drag the bottom-right 45° grip to resize with persistent window memory.
- **Zero-friction AI Agent integration & DIY**:
  - `AXIS-FORMAT.md` and `AGENTS.md` are bundled right inside `Axis.app`. Click **Copy AI Agent Prompt** in the Board menu or **Settings (`⌘,`)** to copy your exact board path + Markdown schema for Codex, Claude Code, AGY, or WorkBuddy (never collides with your Vault's `AGENTS.md`).
  - Forking and customizing Axis source code → see [AGENTS.md](AGENTS.md).

---

## Design Principles

1. **Markdown is the sole source of truth**: Axis is a high-signal two-way renderer; your data stays plain text and portable forever.
2. **Restraint & clarity**: One solid action card on screen, keeping focus locked on today's work while long-term context stays one glance away.
3. **Safe writes first**: Every write checks file revision hashes, uses file coordination/locks and atomic replacement, and preserves both disk changes and drafts on conflict.

v0.1.0 is the first public release. Track [Releases](https://github.com/huasan-labs/Axis/releases) for updates.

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
