#!/bin/sh
cd "$(dirname "$0")" || exit 1
/opt/homebrew/bin/godot --headless --path . --import > /dev/null 2>&1   # 素材の取り込み。2回目からは一瞬
exec /opt/homebrew/bin/godot --path .
