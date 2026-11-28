#!/bin/zsh
set -eu
cd "$(dirname "$0")/.."
swift test --triple arm64-apple-macosx14.0
