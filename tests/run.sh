#!/bin/sh
# 全テストを並列に実行する。セーブデータは一時フォルダに隔離し、本物には触れない。
# 使い方: tests/run.sh [スイート名 ...]。2/6 のように渡すと、一覧を時間がそろうように 6 つに分けた 2 番目だけ (GitHub が使う)
#         changed なら走らせず、main から変えたスイートの名前だけを出す (GitHub が、枝に送った時に先に走らせる)
#         TEST_LOGS にフォルダを渡すと、落ちたスイートのログ全体をそこに残す
cd "$(dirname "$0")/.." || exit 1
# スイートの一覧はここだけ。数字は GitHub での秒数で、組に分けるときの目安。新しいスイートは名前だけでもよい (40 秒とみなす)
all="aloft:150 enter_sky:140 indoors_sky:80 gear_stairs:40 close:140 close_caves:110 pointer:34 grotto:100 grotto_wall_a:110 grotto_wall_b:120 hoops:34 cave:10 denizen:13 breather:82 umbra:121 works:21 power:100 volley:60 fall:40 marvel:65 marvel_turn:40 marvel_hall:72 ward:72 intro:70 intro_cave:60 intro_aloft:60 intro_break:60 foot:49 save:68 assault_ward:57 sound:120 still:120 still_ruin:80 still_far:160 assault:137 climb:86 climb_odd:129 climb_wedge:131 underfoot:58 foes:66 peel:90 peel_walk:200 peel_hit:300 manner:80 cairn:30 ground:111 magic:44 spells:38 haven_near:35 fly:54 ride:160 ride_town:136 ride_down:55 pad:30 haven_wide:34 haven_else:29 haven_walk:31 spawn:96 manner_show:30 save_towns:12 haven:28 trench:39 show:22 reborn:48 worlds:2 calm:88 towns:26 haven_crag:28 world:55 road:200 whorl:3 haven_rim:23 haven_city:16 save_moved:40 save_lost:49 threads:22 typed:8 lumen:32 pelts:3 data:3 eye:110 eye_far:120 marvel_broken:229 breaks:13 wounds:173 splits:37 beasts_hunt:84 beasts:89 haunts:10 rocks:32 prewarm:18 manner_ward:28 travel:186 indoors:190 indoors_ice:190 indoors_far:160 indoors_city:120 enter:149 enter_ice:133 enter_void:113 enter_city:118 enter_far:113 enter_far_a:105 enter_far_b:134 reach:150 reach_far:130 reach_city:46 creep:100 creep_ice:100 onfoot:155 onfoot_ice:90 onfoot_gears:95 onfoot_city:73 onfoot_saved:90 onfoot_field:150 evade:90 evade_deep:60 names:30 intro_caves:90"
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
