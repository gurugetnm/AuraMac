#!/bin/zsh
# SPDX-License-Identifier: GPL-3.0-or-later
set -eu
cd "$(dirname "$0")/.."
auramac_check_dir=$(mktemp -d)
trap 'rm -rf "$auramac_check_dir"' EXIT
swiftc -target arm64-apple-macosx14.2 -whole-module-optimization -parse-as-library -emit-module -emit-object \
    -module-name AuraCore Sources/AuraCore/*.swift \
    -emit-module-path "$auramac_check_dir/AuraCore.swiftmodule" -o "$auramac_check_dir/AuraCore.o"
swiftc -target arm64-apple-macosx14.2 -I "$auramac_check_dir" "$auramac_check_dir/AuraCore.o" \
    Tests/AuraCoreTests/ProductRegressionChecks.swift scripts/check-core.swift -o "$auramac_check_dir/check-core"
"$auramac_check_dir/check-core"
