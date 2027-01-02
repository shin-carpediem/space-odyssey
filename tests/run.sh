#!/bin/sh
# 全テストを並列に実行する。セーブデータは一時フォルダに隔離し、本物には触れない。
# 使い方: tests/run.sh [スイート名 ...]。2/8 のように渡すと、一覧を時間がそろうように 8 つに分けた 2 番目だけ (GitHub が使う)
#         changed なら走らせず、main から変えたスイートの名前だけを出す (GitHub が、枝に送った時に先に走らせる)
#         TEST_LOGS にフォルダを渡すと、落ちたスイートのログ全体をそこに残す
cd "$(dirname "$0")/.." || exit 1
# スイートの一覧はここだけ。数字は GitHub での秒数で、組に分けるときの目安。新しいスイートは名前だけでもよい (40 秒とみなす)
all="aloft:51 enter_sky:24 indoors_sky:78 gear_stairs:78 close:75 close_caves:70 pointer:33 grotto:30 grotto_wall_a:95 grotto_wall_b:108 hoops:39 cave:10 denizen:11 breather:88 umbra:153 works:20 power:78 volley:51 fall:36 marvel:75 marvel_turn:61 marvel_hall:91 ward:31 intro:40 intro_break:25 foot:42 save:87 assault_ward:60 sound:129 still:122 still_ruin:46 still_far:160 assault:112 climb:92 climb_odd:69 climb_wedge:191 underfoot:67 foes:65 peel:37 peel_walk:175 peel_hit:115 manner:65 cairn:27 ground:81 magic:32 spells:31 haven_near:29 fly:45 ride:152 ride_town:111 ride_down:56 pad:29 haven_wide:29 haven_else:21 haven_walk:23 spawn:58 manner_show:17 save_towns:12 haven:18 trench:27 show:18 reborn:42 worlds:2 calm:73 towns:23 haven_crag:17 world:47 road:44 whorl:2 haven_rim:17 haven_city:12 save_moved:34 save_lost:34 threads:19 typed:9 lumen:33 pelts:3 data:3 eye:59 eye_far:83 marvel_broken:97 marvel_broken_hall:285 breaks:16 wounds:162 splits:40 beasts_hunt:80 beasts:84 haunts:10 rocks:31 prewarm:15 manner_ward:24 travel:122 indoors:166 indoors_ice:139 indoors_far:206 indoors_city:174 enter:69 enter_ice:78 enter_void:37 enter_city:53 enter_far:44 enter_far_a:51 enter_far_b:64 reach:116 reach_far:105 reach_city:65 creep:274 creep_ice:163 onfoot:92 onfoot_ice:54 onfoot_gears:72 onfoot_city:45 onfoot_saved:65 onfoot_field:82 evade:64 evade_deep:42 names:14 intro_cave:60 intro_aloft:60 intro_caves:90"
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
