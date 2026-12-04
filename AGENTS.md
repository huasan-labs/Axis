# Repository Guidelines

## Session Handoff

Every agent must read [PROGRESS.md](PROGRESS.md) before starting work. Check its current status and next step against the working tree. Immediately after each completed development step, update the relevant entries with what changed, how it was verified, and what remains. Before handing off, reconcile the document with the code and leave a concrete next action.

## Project Structure

Axis is a macOS dashboard that connects long-term goals to daily learning and practice. The selected Markdown file is the sole source of business data.

- `Sources/AxisCore/Board.swift` parses and updates Markdown, checks revisions, and coordinates disk writes. Put file-format changes here.
- `Sources/Axis/main.swift` owns the AppKit panel, global shortcuts, file refresh, and the WKWebView message bridge.
- `Sources/Axis/Web/` contains the offline HTML, CSS, JavaScript, and SVG. When changing a bridge message, update both its JavaScript sender and Swift handler.
- `Tests/AxisCoreTests/` holds XCTest cases. `Example.md` supplies generic starter data for new installations.

## Build, Test, and Run

Use macOS 13+ and Swift 5.9+ with Xcode Command Line Tools. From the repository root, run:

```sh
swift test             # Run the core regression suite
./scripts/build.sh     # Build the release app, copy assets, sign, and verify
open build/Axis.app    # Launch the packaged dashboard
```

Rebuild the bundle after editing web assets. The app loads its interface from its own Resources directory.

## Coding Style

Use four spaces in Swift and two in JavaScript. Use UpperCamelCase for Swift types and lowerCamelCase for functions, properties, and JavaScript identifiers. Follow the surrounding file’s formatting. The repository has no configured formatter or linter.

## Testing and Data Safety

Name XCTest methods for the behavior they exercise, such as `testVersionedDiskWrite`. For Markdown changes, cover legacy headings, preservation of unrelated text, and rejection of stale writes. Use temporary files for disk tests.

For UI changes, select a disposable copy of `Example.md` with ⌘O. Exercise the changed control, inspect the resulting Markdown, and reopen the app to verify persistence. Keep personal paths, goals, logs, and screenshots containing private data out of commits.

## Commits and Pull Requests

Use a short imperative subject, following the initial commit, “Build local Markdown Axis dashboard for macOS.” In pull requests, describe the user-visible change and how you verified it. Link a related issue when available. For visual changes, include a screenshot using example data.
