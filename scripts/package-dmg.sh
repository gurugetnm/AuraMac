#!/bin/zsh
# SPDX-License-Identifier: GPL-3.0-or-later
set -eu
cd "$(dirname "$0")/.."
zsh scripts/build-app.sh
auramac_stage=$(mktemp -d)
trap 'rm -rf "$auramac_stage"' EXIT
ditto dist/AuraMac.app "$auramac_stage/AuraMac.app"
ln -s /Applications "$auramac_stage/Applications"
cp LICENSE THIRD_PARTY_NOTICES.md "$auramac_stage/"
# Include the exact working source and build scripts, not merely the last Git commit.
tar -czf "$auramac_stage/AuraMac-0.2.0-Source.tar.gz" \
    Package.swift Sources Tests scripts docs README.md AGENTS.md CLAUDE.md HANDOVER.md DEVELOPMENT.md LICENSE THIRD_PARTY_NOTICES.md .gitignore
cat > "$auramac_stage/Read Me.txt" <<'README'
AuraMac 0.2.0 — Apple Silicon, macOS 14.2 or later
Drag AuraMac to Applications, then open it.

This local development build is ad-hoc signed, not notarized.
No root access, audio drivers or security changes are needed.

System audio capture starts only when you enable Audio Sync.
Audio is processed locally and never recorded or uploaded.
Only the wired ASUS ROG Strix Impact P303 0B05:1847 FF01:01 is supported.

The exact source, build scripts and GPL licence are included.
README
hdiutil create -volname "AuraMac" -srcfolder "$auramac_stage" -ov -format UDZO dist/AuraMac-0.2.0-arm64.dmg
hdiutil verify dist/AuraMac-0.2.0-arm64.dmg
