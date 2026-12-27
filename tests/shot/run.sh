#!/bin/sh
# ゲームを窓つきで動かして画面を撮り、一枚に並べる。セーブデータは一時フォルダに隔離する。
# 使い方: tests/shot/run.sh 撮影名 [秒数]   (tests/shot/撮影名.gd を動かす。結果は build/shot/撮影名.jpg)
# 同時に二つは動かさない。「着陸できる」で落ちるのは時々ある揺らぎなので、もう一度動かす。
cd "$(dirname "$0")/../.." || exit 1
out="$PWD/build/shot"; mkdir -p "$out"; rm -f "$out/$1"_*.png "$out/$1.jpg"
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
HOME="$tmp" SO_TEST_HOME="$tmp" SHOT_OUT="$out/$1" perl -e 'alarm shift; exec @ARGV' "${2:-120}" \
	godot --path . --fixed-fps 60 --resolution "${RES:-1280x720}" -s "tests/shot/$1.gd" 2>&1 | grep -E "SCRIPT ERROR|Parse Error|^NG" | head -8
uv run -q --with pillow python tests/shot/sheet.py "$out/$1"
