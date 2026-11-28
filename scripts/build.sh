#!/bin/zsh
set -eu
cd "$(dirname "$0")/.."
swift build -c release --triple arm64-apple-macosx14.2 --product auramac-cli
auramac_bin_dir=$(swift build -c release --triple arm64-apple-macosx14.2 --show-bin-path)
mkdir -p dist
cp "$auramac_bin_dir/auramac-cli" dist/auramac-cli
