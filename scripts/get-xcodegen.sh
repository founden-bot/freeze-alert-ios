#!/bin/bash
# XcodeGen's own ready-made release, on the path of the steps after this one. Homebrew builds it from source on an Intel Mac, which takes seven minutes.
set -euo pipefail
D="${RUNNER_TEMP:-/tmp}/xcodegen-dl"; mkdir -p "$D"
curl -fsSL --retry 3 -o "$D/xcodegen.zip" https://github.com/yonaskolb/XcodeGen/releases/latest/download/xcodegen.zip
unzip -qo "$D/xcodegen.zip" -d "$D"
echo "$D/xcodegen/bin" >> "$GITHUB_PATH"
"$D/xcodegen/bin/xcodegen" --version
