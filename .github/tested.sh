#!/bin/bash
# 枝で全テストに通ったのと同じコミットなら、main の公開の前のテストを省く (web.yml が使う)。迷う時は走らせる
# 使い方: .github/tested.sh <SHA>  記録を GitHub に尋ねて決める (読むだけ)。落ちた時は、呼ぶ側が全部を走らせる
#         .github/tested.sh try    作った記録で、決め方を確かめる
set -eo pipefail
# judge SHA 記録: 記録は、GitHub の答えをつないだもの。はじめに実行の一覧、そのあとに実行ごとの job の一覧
# 省くのは、同じコミットの実行がどれも、やり直しなしで、(1)〜(8) がちょうどそろってすべて成功の時だけ。(0) は見ない
judge() {
	jq -rs --arg sha "$1" '
		.[0].workflow_runs as $runs | [.[1:][].jobs[]] as $jobs
		| def passed: .id as $id | .head_sha == $sha and .run_attempt == 1 and
			([$jobs[] | select(.run_id == $id and .name != "tests (0)") | [.name, .conclusion]] | sort)
			== [range(1; 9) | ["tests (\(.))", "success"]];
		if $runs == [] then "全部のテストを走らせる: 同じコミットの、枝のテストの記録がない (\($sha))"
		elif all($runs[]; passed) then "テストを省く: 同じコミットが、枝で全テストに通っている (\($sha)) \($runs[0].html_url)"
		else "全部のテストを走らせる: 枝のテストに、初めの回で (1)〜(8) がすべて成功とはいえない記録がある (\($sha)) "
			+ ([$runs[] | select(passed | not) | "\(.html_url) (\(.conclusion // .status)、\(.run_attempt) 回目)"] | join(" "))
		end' <<<"$2"
}
if [ "$1" = try ]; then
	# run 番号 何回目 SHA 状態 / jobs 番号 (0)〜(8) の結果 (null は途中、- は job がない)
	run() { echo "{\"id\":$1,\"run_attempt\":$2,\"head_sha\":\"$3\",\"status\":\"$4\",\"conclusion\":null,\"html_url\":\"run/$1\"}"; }
	jobs() { id=$1; shift; n=0; list=; for c in "$@"; do [ "$c" = - ] || list="$list,{\"run_id\":$id,\"name\":\"tests ($n)\",\"conclusion\":$c}"; n=$((n + 1)); done; echo "{\"jobs\":[${list#,}]}"; }
	see() { got=$(judge abc "$3" 2>&1) || got="落ちた: $got"; case $got in "$2"*) echo "OK $1: $got";; *) echo "NG $1: $got"; bad=1;; esac; }
	bad=0 s='"success"' f='"failure"' c='"cancelled"'
	all=$(jobs 1 $s $s $s $s $s $s $s $s $s) one="{\"workflow_runs\":[$(run 1 1 abc completed)]}"
	two="{\"workflow_runs\":[$(run 1 1 abc completed),$(run 2 1 abc completed)]}"
	see 成功 テストを省く "$one$all"
	see "(0) だけ失敗" テストを省く "$one$(jobs 1 $f $s $s $s $s $s $s $s $s)"
	see "二つの実行がどちらも成功" テストを省く "$two$all$(jobs 2 - $s $s $s $s $s $s $s $s)"
	see 失敗 全部 "$one$(jobs 1 $s $s $s $f $s $s $s $s $s)"
	see 途中 全部 "{\"workflow_runs\":[$(run 1 1 abc in_progress)]}$(jobs 1 $s $s $s $s null $s $s $s $s)"
	see 取り消し 全部 "$one$(jobs 1 $s $s $s $s $s $s $s $s $c)"
	see 記録なし 全部 '{"workflow_runs":[]}'
	see "(8) が欠けている" 全部 "$one$(jobs 1 $s $s $s $s $s $s $s $s -)"
	see "(9) がある" 全部 "$one$(jobs 1 $s $s $s $s $s $s $s $s $s $s)"
	see やり直して成功 全部 "{\"workflow_runs\":[$(run 1 2 abc completed)]}$all"
	see 別のコミット 全部 "{\"workflow_runs\":[$(run 1 1 def completed)]}$all"
	see "もう一つの実行が失敗" 全部 "$two$all$(jobs 2 $s $s $f $s $s $s $s $s $s)"
	see "答えが誤りの知らせ" 落ちた '{"message":"Not Found"}'
	see "答えが空" 落ちた ''
	see "答えが JSON でない" 落ちた '<html>'
	exit $bad
fi
api=repos/$GITHUB_REPOSITORY/actions
got=$(gh api "$api/workflows/tests.yml/runs?head_sha=$1&event=push&per_page=100")
for id in $(jq '.workflow_runs[].id' <<<"$got"); do got+=$(gh api "$api/runs/$id/attempts/1/jobs?per_page=100"); done
line=$(judge "$1" "$got")
echo "$line" | tee -a "${GITHUB_STEP_SUMMARY:-/dev/null}"
case $line in テストを省く*) echo tested=true >> "${GITHUB_OUTPUT:-/dev/null}";; esac
