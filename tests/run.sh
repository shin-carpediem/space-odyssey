#!/bin/sh
# 全テストを並列に実行する。セーブデータは一時フォルダに隔離し、本物には触れない。
# 使い方: tests/run.sh [スイート名 ...]。2/3 のように渡すと、一覧を時間がそろうように 3 つに分けた 2 番目だけ (GitHub が使う)
#         changed なら走らせず、main から変えたスイートの名前だけを出す (GitHub が、枝に送った時に先に走らせる)
#         TEST_LOGS にフォルダを渡すと、落ちたスイートのログ全体をそこに残す
cd "$(dirname "$0")/.." || exit 1
# スイートの一覧はここだけ。数字は GitHub での秒数で、3 つに分けるときの目安。新しいスイートは名前だけでもよい (40 秒とみなす)
all="pointer:60 close:80 close_caves:80 grotto:40 hoops:40 cave:40 denizen:30 breather:90 umbra:120 works:60 power:150 marvel:61 marvel_turn:34 marvel_hall:90 ward:191 foot:180 save:198 assault_ward:192 sound:86 assault:301 climb:332 underfoot:60 foes:190 manner:169 ground:143 magic:84 spells:88 haven_near:55 fly:134 ride:60 ride_town:60 ride_down:60 pad:53 haven_wide:52 haven_else:52 haven_walk:44 spawn:47 manner_show:103 save_towns:28 haven:47 trench:71 show:34 reborn:75 worlds:3 calm:175 towns:69 haven_crag:36 world:35 haven_rim:31 haven_city:26 save_lost:15 threads:16 typed:6 lumen:50 pelts:1 data:2 marvel_broken:256 breaks:14 wounds:103 splits:53 beasts_hunt:327 beasts:162 haunts:29 rocks:300 prewarm:25 manner_ward:80 indoors:240 indoors_far:130 enter:180 enter_far:180 enter_city:110 travel:90 reach:60 reach_far:60 reach_city:50"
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
changed)
	# 一覧にある名前しか出さないので、base.gd のような土台、tests/shot/、消したスイート、おかしな名前のファイルは入らない
	files=$(git diff --name-only --no-renames --diff-filter=d origin/main... -- tests) || exit 1
	names | grep -Fx "$(printf '%s\n' "$files" | sed -n 's#^tests/\(.*\)\.gd$#\1#p')"; exit 0;;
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
	HOME="$tmp/$1.home" SO_TEST_HOME="$tmp/$1.home" perl -e 'alarm 600; exec @ARGV' \
		godot --headless --fixed-fps 60 --path . -s "tests/$1.gd" > "$tmp/$1.log" 2>&1
	code=$?
	if [ $code -ne 0 ] || grep -qE "$bad" "$tmp/$1.log"; then
		echo "--- 失敗: $1 (終了コード $code)"; grep -E -A4 "^NG|$bad" "$tmp/$1.log" | grep -vE "Multimesh|multimesh" | head -60
		[ $code -gt 1 ] && tail -60 "$tmp/$1.log"   # 異常終了と時間切れは、NG の行が出ないので、終わりぎわを見せる
		[ -n "$TEST_LOGS" ] && mkdir -p "$TEST_LOGS" && cp "$tmp/$1.log" "$TEST_LOGS/"
	else
		touch "$tmp/$1.ok"
		echo "$(grep -E "^OK" "$tmp/$1.log") ($(($(date +%s) - from)) 秒)"
	fi
}
# 札は 4 枚。1 本始めるたびに 1 枚取り、終わったら戻すので、同時に動くのは 4 本まで。1 本終わるたびに次が始まる
mkfifo "$tmp/free"; exec 3<> "$tmp/free"; printf '\n\n\n\n' >&3
for s in "$@"; do read -r _ <&3; { one "$s"; echo >&3; } & done
wait
# 通った印がそろって初めて合格。何かの都合で走らなかったスイートも、ここで落ちる
left=; for s in "$@"; do [ -e "$tmp/$s.ok" ] || left="$left $s"; done
[ -z "$left" ] || { echo "通っていない:$left"; exit 1; }
