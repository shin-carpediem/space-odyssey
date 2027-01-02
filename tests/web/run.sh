#!/bin/sh
# Web版を書き出し、本物のブラウザで動かして確かめる。画像は build/shot/web.jpg に並ぶ。
# 使い方: tests/web/run.sh          手もとで書き出したものを調べる
#         tests/web/run.sh <URL>    公開中のものを調べる
# Chrome と node が要る。初回だけ build/webtest に playwright-core を入れる (ブラウザ本体は落とさない)。
cd "$(dirname "$0")/../.." || exit 1
out="$PWD/build/shot"; mkdir -p "$out" build/webtest; rm -f "$out"/web_*.png "$out/web.jpg"
[ -d build/webtest/node_modules/playwright-core ] || npm install --silent --no-audit --no-fund --prefix build/webtest playwright-core@1 || exit 1
if [ -z "$1" ]; then
	mkdir -p build/web
	godot --headless --path . --import > /dev/null 2>&1
	godot --headless --path . --export-release Web 2>&1 | grep -E "SCRIPT ERROR|Parse Error|ERROR: .*export" && exit 1
	[ -s build/web/cover/cover.js ] || { echo "NG 書き出しに読み込みの画面がない (addons/first)"; exit 1; }
	[ -s build/web/first.gz ] || { echo "NG 書き出しに first.gz がない (addons/first)"; exit 1; }
fi
cp tests/web/check.mjs tests/web/lean.mjs tests/web/first.mjs tests/web/cover.mjs build/webtest/   # node_modules の隣に置いて読ませる
node build/webtest/cover.mjs; cover=$?   # 読み込みの画面だけを、ゲームなしで
node build/webtest/check.mjs "${1:-$PWD/build/web}" "$out/web"; code=$((cover + $?))
uv run -q --with pillow python tests/shot/sheet.py "$out/web"
exit $code
