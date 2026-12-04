#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
swift build -c release --product Axis
bin="$(swift build -c release --show-bin-path)"
bundle="build/Axis.app/Contents"
mkdir -p "$bundle/MacOS" "$bundle/Resources/Web"
install -m 755 "$bin/Axis" "$bundle/MacOS/Axis"
cp Sources/Axis/Web/* "$bundle/Resources/Web/"
cp Example.md "$bundle/Resources/"
cp AXIS-FORMAT.md "$bundle/Resources/"
cp AGENTS.md "$bundle/Resources/"
cp Assets/AppIcon.icns "$bundle/Resources/"
cp Info.plist "$bundle/"
codesign --force --sign - "build/Axis.app"
codesign --verify --strict "build/Axis.app"
