#!/bin/sh
# Web版の中で撮影スクリプトを動かし、本物のブラウザ (Chrome) の画面を撮って、一枚に並べる。
# 使い方: tests/shot/run.sh 撮影名 [秒数]   (tests/shot/撮影名.gd を動かす。結果は build/shot/撮影名.jpg)
#         ARGS='KIND=石番兵' tests/shot/run.sh one   撮影への指定    PHONE=1 tests/shot/run.sh …   スマホ横持ちの画面で
# 同時に二つは動かさない。「着陸できる」で落ちるのは時々ある揺らぎなので、もう一度動かす。
cd "$(dirname "$0")/../.." || exit 1
out="$PWD/build/shot"; mkdir -p "$out" build/webtest build/webshot; rm -f "$out/$1"_*.png "$out/$1.jpg"
[ -d build/webtest/node_modules/playwright-core ] || npm install --silent --no-audit --no-fund --prefix build/webtest playwright-core@1 || exit 1
godot --headless --path . --import > /dev/null 2>&1
godot --headless --path . --export-release "Web 確認用" 2>&1 | grep -E "SCRIPT ERROR|Parse Error" && exit 1
cp tests/web/check.mjs build/webtest/check.mjs
node build/webtest/check.mjs "$PWD/build/webshot" "$out/$1" "$1" "${2:-180}"; code=$?
uv run -q --with pillow python tests/shot/sheet.py "$out/$1"
exit $code
