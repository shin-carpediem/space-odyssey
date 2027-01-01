#!/bin/sh
# 全テストを並列に実行する。セーブデータは一時フォルダに隔離し、本物には触れない。
# 使い方: tests/run.sh [スイート名 ...]。2/3 のように渡すと、一覧を時間がそろうように 3 つに分けた 2 番目だけ (GitHub が使う)
#         changed なら走らせず、main から変えたスイートの名前だけを出す (GitHub が、枝に送った時に先に走らせる)
#         TEST_LOGS にフォルダを渡すと、落ちたスイートのログ全体をそこに残す
cd "$(dirname "$0")/.." || exit 1
# スイートの一覧はここだけ。数字は GitHub での秒数で、3 つに分けるときの目安。新しいスイートは名前だけでもよい (40 秒とみなす)
all="zz_p1:100 zz_p2:100 zz_p3:100 zz_p4:100 zz_p5:100 zz_p6:100 zz_p7:100 zz_p8:100 zz_p9:100 zz_p10:100 zz_p11:100 zz_p12:100 zz_p13:100 zz_p14:100 zz_p15:100 zz_p16:100 zz_p17:100 zz_p18:100 zz_p19:100 zz_p20:100 zz_p21:100 zz_p22:100 zz_p23:100 zz_p24:100 zz_p25:100 zz_p26:100 zz_p27:100 zz_p28:100 zz_p29:100 zz_p30:100 zz_p31:100 zz_p32:100 zz_p33:100 zz_p34:100 zz_p35:100 zz_p36:100 zz_p37:100 zz_p38:100 zz_p39:100 zz_p40:100"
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
		touch "$tmp/$1.ok"; grep ^POWER "$tmp/$1.log"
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
