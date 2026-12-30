#!/bin/sh
# 全テストを並列に実行する。セーブデータは一時フォルダに隔離し、本物には触れない。
# 使い方: tests/run.sh [スイート名 ...]。2/3 のように渡すと、一覧を時間がそろうように 3 つに分けた 2 番目だけ (GitHub が使う)
#         TEST_LOGS にフォルダを渡すと、落ちたスイートのログ全体をそこに残す
cd "$(dirname "$0")/.." || exit 1
# スイートの一覧はここだけ。数字は GitHub での秒数で、3 つに分けるときの目安。新しいスイートは名前だけでもよい (40 秒とみなす)
all="foes:114 save:84 sound:79 ground:74 spells:74 ward:70 worlds:64 fly:62 foot:60 magic:46 show:31 pad:27 world:17 towns:8 threads:15 typed:3 pelts:5 data:1 spawn:35 trench:20 calm:40 calm_star:130 assault:105 assault_ward:90 manner:60 manner_show:40 manner_star:60 save_towns:60 haven:60 haven_rim:60 haven_near:60 haven_walk:60 haven_city:60 haven_else:60 haven_wide:60 reborn:60 climb:130 haven_crag:40 breaks:4 wounds:60 splits:60"
names() { printf '%s\n' $all | cut -d: -f1; }
# part k n: 長いものから順に、そのとき合計がいちばん短い組へ入れ、k 番目の組の名前を出す
part() { printf '%s\n' $all | awk -F: '{print ($2 ? $2 : 40), $1}' | sort -k1,1nr -k2 | awk -v k="$1" -v n="$2" '{m = 1; for (i = 2; i <= n; i++) if (t[i] < t[m]) m = i; t[m] += $1; if (m == k) print $2}'; }
case $1 in
*/*)
	k=${1%/*}; n=${1#*/}
	[ "$k" -ge 1 ] && [ "$k" -le "$n" ] || { echo "分け方がおかしい: $1"; exit 1; }
	# どの組にも入らないスイートや、二つの組に入るスイートがあれば、何も走らせずに落とす
	[ "$(i=1; while [ $i -le "$n" ]; do part $i "$n"; i=$((i + 1)); done | sort)" = "$(names | sort -u)" ] || { echo "分けたものを合わせても、一覧と同じにならない"; exit 1; }
	set -- $(part "$k" "$n"); [ $# -gt 0 ] || { echo "$k/$n に入るスイートがない"; exit 1; }
	echo "$k/$n: $*";;
'') set -- $(names);;
esac
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
godot --headless --path . --import > "$tmp/import" 2>&1
grep -E "SCRIPT ERROR|Parse Error" "$tmp/import"
# GDScript の実行時エラー、裏の糸から節に尋ねたエラー、消えた物の関数を演出が呼んだエラー (運が悪いとゲームごと落ちる) は終了コードに出ないので、ログからも拾う
bad="SCRIPT ERROR|can only be accessed from either the main thread|lambda with an invalid instance"
one() {
	mkdir -p "$tmp/$1.home"; from=$(date +%s)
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
		echo "$(grep -E "^OK" "$tmp/$1.log") ($(($(date +%s) - from)) 秒)"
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
