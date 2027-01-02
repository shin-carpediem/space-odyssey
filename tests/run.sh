#!/bin/sh
# 全テストを並列に実行する。セーブデータは一時フォルダに隔離し、本物には触れない。
# 使い方: tests/run.sh [スイート名 ...]。2/8 のように渡すと、一覧を時間がそろうように 8 つに分けた 2 番目だけ (GitHub が使う)
#         changed なら走らせず、main から変えたスイートの名前だけを出す (GitHub が、枝に送った時に先に走らせる)
#         TEST_LOGS にフォルダを渡すと、落ちたスイートのログ全体をそこに残す
cd "$(dirname "$0")/.." || exit 1
# スイートの一覧はここだけ。数字は GitHub での秒数で、組に分けるときの目安。新しいスイートは名前だけでもよい (40 秒とみなす)
all="aloft:56 enter_sky:25 indoors_sky:86 gear_stairs:85 close:87 close_caves:82 pointer:36 grotto:214 hoops:41 cave:10 denizen:12 breather:93 umbra:149 works:23 power:80 volley:54 fall:42 marvel:81 marvel_turn:60 marvel_hall:99 ward:32 intro:46 intro_break:27 foot:45 save:100 assault_ward:63 sound:147 still:130 still_ruin:50 still_far:184 assault:121 climb:95 climb_odd:79 climb_wedge:224 underfoot:79 foes:73 peel:42 peel_walk:201 peel_hit:129 manner:78 cairn:31 ground:85 magic:34 spells:34 haven_near:31 fly:50 ride:169 ride_town:136 ride_down:61 pad:33 haven_wide:29 haven_else:22 haven_walk:25 spawn:69 manner_show:19 save_towns:13 haven:21 trench:29 show:20 reborn:45 worlds:2 calm:83 towns:26 haven_crag:20 world:51 road:61 whorl:2 haven_rim:17 haven_city:14 save_moved:37 save_lost:42 threads:20 typed:8 lumen:34 pelts:3 data:3 eye:65 eye_far:91 marvel_broken:100 marvel_broken_hall:285 breaks:18 wounds:180 splits:43 beasts_hunt:86 beasts:99 haunts:11 rocks:34 prewarm:20 manner_ward:26 travel:160 indoors:179 indoors_ice:155 indoors_far:212 indoors_city:180 enter:71 enter_ice:79 enter_void:38 enter_city:56 enter_far:49 enter_far_a:52 enter_far_b:68 reach:123 reach_far:115 reach_city:70 creep:282 creep_ice:183 onfoot:93 onfoot_ice:55 onfoot_gears:79 onfoot_city:46 onfoot_saved:68 onfoot_field:92 evade:73 evade_deep:43 names:15"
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
