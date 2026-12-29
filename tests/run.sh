#!/bin/sh
# 全テストを並列に実行する。セーブデータは一時フォルダに隔離し、本物には触れない。
# 使い方: tests/run.sh [スイート名 ...]。TEST_LOGS にフォルダを渡すと、落ちたスイートのログ全体をそこに残す
cd "$(dirname "$0")/.." || exit 1
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
godot --headless --path . --import > "$tmp/import" 2>&1
grep -E "SCRIPT ERROR|Parse Error" "$tmp/import"
[ $# -eq 0 ] && set -- data world fly foot magic ground pad save show towns ward sound worlds foes spells spawn trench calm calm_star assault assault_ward manner manner_show manner_star
# GDScript の実行時エラー、裏の糸から節に尋ねたエラー、消えた物の関数を演出が呼んだエラー (運が悪いとゲームごと落ちる) は終了コードに出ないので、ログからも拾う
bad="SCRIPT ERROR|can only be accessed from either the main thread|lambda with an invalid instance"
one() {
	mkdir -p "$tmp/$1.home"
	# 構文エラーなどで止まったまま終わらないことがあるので、時間切れを設ける
	HOME="$tmp/$1.home" SO_TEST_HOME="$tmp/$1.home" perl -e 'alarm 300; exec @ARGV' \
		godot --headless --fixed-fps 60 --path . -s "tests/$1.gd" > "$tmp/$1.log" 2>&1
	code=$?
	if [ $code -ne 0 ] || grep -qE "$bad" "$tmp/$1.log"; then
		echo "--- 失敗: $1 (終了コード $code)"; grep -E -A4 "^NG|$bad" "$tmp/$1.log" | grep -vE "Multimesh|multimesh" | head -60
		[ $code -gt 1 ] && tail -60 "$tmp/$1.log"   # 異常終了と時間切れは、NG の行が出ないので、終わりぎわを見せる
		[ -n "$TEST_LOGS" ] && mkdir -p "$TEST_LOGS" && cp "$tmp/$1.log" "$TEST_LOGS/"
		touch "$tmp/failed"
	else
		grep -E "^OK" "$tmp/$1.log"
	fi
}
printf '%s\n' "$@" > "$tmp/list"
n=0
while read -r s; do
	one "$s" &
	n=$((n + 1)); [ $((n % 4)) -eq 0 ] && wait
done < "$tmp/list"
wait
[ ! -e "$tmp/failed" ]
