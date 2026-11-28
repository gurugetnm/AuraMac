#!/bin/zsh
# SPDX-License-Identifier: GPL-3.0-or-later
set -eu
cd "$(dirname "$0")/.."
auramac_check_dir=$(mktemp -d)
trap 'rm -rf "$auramac_check_dir"' EXIT
# Isolated lock so the check never contends with, or delays, a running AuraMac app.
mkdir -p "$auramac_check_dir/home"
export HOME="$auramac_check_dir/home" CFFIXED_USER_HOME="$auramac_check_dir/home"
swiftc -target arm64-apple-macosx14.2 -parse-as-library -emit-module -emit-object \
    -module-name AuraCore Sources/AuraCore/Lighting.swift \
    -emit-module-path "$auramac_check_dir/AuraCore.swiftmodule" -o "$auramac_check_dir/AuraCore.o"
swiftc -target arm64-apple-macosx14.2 -I "$auramac_check_dir" \
    "$auramac_check_dir/AuraCore.o" \
    Sources/AuraHID/OutputGate.swift scripts/check-output-gate.swift \
    -o "$auramac_check_dir/check-output-gate"
"$auramac_check_dir/check-output-gate"
