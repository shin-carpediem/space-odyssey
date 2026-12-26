class_name Interiors
# 建物の内部。世界観ごとの色(ST)と家具(item)を、部屋の壁沿いと中央に並べる。
# 座標は部屋ローカル: 床 y=0、入口は +z 側、エレベーターは -z 側。
# [床, 壁, 天井, 木部/枠, 差し色, 照明色, 丸部屋, 窓, 壁沿いの家具, 中央(民家), 中央(大広間), 台詞]
const ST := {
	"earth": [Color(.5, .36, .24), Color(.88, .86, .8), Color(.95, .95, .93), Color(.4, .27, .17), Color(.2, .4, .7), Color(1, .9, .75), false, true, ["bed", "shelf", "sofa", "screen", "plant", "desk"], "table", "fountain", ["いらっしゃい。靴はそのままでいいよ。", "ニュース見た?また新しい星が見つかったって。"]],
	"future": [Color(.8, .84, .88), Color(.93, .95, .98), Color(.97, .98, 1), Color(.65, .72, .8), Color(.2, .8, 1), Color(.8, .93, 1), true, true, ["capsule", "console", "plant", "sofa", "screen"], "holo", "holo", ["室温も重力も、お好みに調整できますよ。", "このホログラムは今この瞬間の銀河です。"]],
	"cyber": [Color(.08, .08, .11), Color(.13, .11, .19), Color(.07, .07, .1), Color(.2, .2, .26), Color(1, .1, .65), Color(.85, .35, 1), false, false, ["server", "neon", "sofa", "console", "bar", "server"], "holo", "holo", ["扉を閉めろ。監視ドローンに見つかる。", "合成ラーメンならあるぜ。味は保証しない。"]],
	"ancient": [Color(.74, .68, .56), Color(.85, .8, .69), Color(.7, .63, .5), Color(.8, .74, .6), Color(.65, .25, .15), Color(1, .8, .5), false, false, ["column", "statue", "torch", "jar", "column", "jar"], "altar", "altar", ["ここは祈りの間。声は星まで届きます。", "火を絶やしたことは、千年のあいだ一度もありません。"]],
	"egypt": [Color(.7, .54, .32), Color(.8, .62, .38), Color(.6, .45, .27), Color(.55, .38, .2), Color(.1, .3, .65), Color(1, .68, .32), false, false, ["torch", "jar", "statue", "jar", "column", "shelf"], "sarcophagus", "sarcophagus", ["しっ……王が眠っておられる。", "壁の絵は、空から来た舟を描いたものだ。"]],
	"wafu": [Color(.68, .66, .4), Color(.93, .9, .82), Color(.45, .31, .19), Color(.33, .21, .12), Color(.75, .15, .12), Color(1, .82, .55), false, true, ["shoji", "bonsai", "shoji", "chestdrawer", "lantern", "shoji"], "kotatsu", "zen", ["お上がりやす。お茶が入りましたえ。", "この掛け軸は、星渡りのお方が残さはったもの。"]],
	"medieval": [Color(.36, .25, .16), Color(.72, .65, .52), Color(.3, .2, .12), Color(.3, .19, .11), Color(.6, .12, .12), Color(1, .72, .4), false, true, ["bed", "barrel", "shelf", "hearth", "barrel", "armor"], "table", "throne", ["旅の方、暖炉のそばへどうぞ。", "その服……もしや異国の騎士様ですか?"]],
	"steam": [Color(.27, .19, .13), Color(.42, .24, .17), Color(.22, .17, .14), Color(.75, .52, .22), Color(.8, .55, .22), Color(1, .75, .42), false, true, ["boiler", "gears", "desk", "shelf", "boiler", "console"], "table", "engine", ["そのバルブに触るな!街じゅうの湯が止まる!", "この機関は祖父の代から一度も止まっとらん。"]],
	"ruins": [Color(.29, .28, .25), Color(.4, .39, .35), Color(.3, .29, .27), Color(.35, .22, .14), Color(.25, .4, .15), Color(.95, .8, .55), false, true, ["rubble", "shelf", "rubble", "barrel", "bed", "plant"], "campfire", "bigtree", ["雨風がしのげる。それで十分さ。", "この本だけは燃やせなかった。星の本なんだ。"]],
	"candy": [Color(.93, .75, .5), Color(1, .75, .84), Color(1, .96, .88), Color(.4, .2, .11), Color(.92, .15, .25), Color(1, .9, .85), true, true, ["lolli", "cake", "cookie", "lolli", "cake", "sofa"], "table", "bigcake", ["壁はなめてもいいけど、柱はだめだよ!", "オーブンはぼくらのゆりかごなの。"]],
	"machine": [Color(.17, .18, .2), Color(.3, .32, .35), Color(.15, .16, .18), Color(.42, .45, .5), Color(1, .45, .1), Color(1, .75, .5), false, false, ["server", "gears", "capsule", "server", "console", "boiler"], "core", "core", ["充電所ヘ ヨウコソ。電圧ハ イカガデスカ。", "コノ部屋ノ 塵ハ 0粒デス。誇リデス。"]],
	"crystal": [Color(.4, .42, .65), Color(.55, .52, .85), Color(.35, .32, .6), Color(.7, .75, 1), Color(.95, .5, .9), Color(.75, .7, 1), true, false, ["crystal", "crystal", "jar", "crystal", "console"], "core", "core", ["耳をすませて。この部屋は、もう三千年歌っています。", "わたしたちは眠るとき、壁に溶けるのです。"]],
	"fungus": [Color(.4, .3, .2), Color(.9, .83, .68), Color(.7, .3, .24), Color(.38, .25, .15), Color(.8, .2, .15), Color(1, .85, .5), true, true, ["mush", "bed", "shelf", "mush", "jar", "barrel"], "mushtable", "bigmush", ["この家もね、まだ育ってるんだよ。", "きのこのスープ、飲んでいく?"]],
	"primeval": [Color(.42, .32, .2), Color(.58, .45, .26), Color(.5, .38, .2), Color(.35, .23, .13), Color(.6, .25, .12), Color(1, .62, .3), true, false, ["fur", "bones", "jar", "fur", "spears", "bones"], "campfire", "campfire", ["ニク、ヤケタ。オマエモ クエ。", "カベノ エ、オレ カイタ。ソラノ フネ。"]],
	"colony": [Color(.5, .52, .55), Color(.88, .9, .92), Color(.8, .82, .85), Color(.3, .32, .36), Color(.95, .45, .1), Color(.92, .96, 1), true, true, ["hydro", "capsule", "console", "hydro", "server", "barrel"], "table", "holo", ["エアロックよし。ヘルメットを取っても大丈夫だよ。", "この野菜、月の砂で育てたんだ。"]]}

static func _item(n: String, m: Dictionary, r: RandomNumberGenerator) -> Array:
	# 戻り値 [部品, 当たり半径]。正面は +z
	var t := Themes
	match n:
		"table": return [[t.B(2.4, .12, 1.4, 0, .8, 0, m.tr)] + [-1, 1].map(func(s): return t.B(.14, .8, 1.1, s * 1, 0, 0, m.tr)) + [-1, 1].map(func(s): return t.B(.55, .5, .55, s * .6, 0, 1.25, m.ac)) + [t.C(.12, .08, .25, .4, .92, 0, m.li), t.S(.16, .3, -.4, .92, .1, m.ac)], 1.5]
		"bed": return [[t.B(1.5, .4, 2.2, 0, 0, .3, m.tr), t.B(1.4, .25, 2, 0, .4, .35, m.wh), t.B(1.42, .12, 1.3, 0, .6, .7, m.ac), t.B(.9, .16, .4, 0, .64, -.45, m.wh), t.B(1.6, 1.1, .12, 0, 0, -.85, m.tr)], 1.2]
		"shelf":
			var o := [t.B(1.8, 2.2, .1, 0, 0, -.35, m.tr), t.B(.08, 2.2, .5, -.9, 0, -.15, m.tr), t.B(.08, 2.2, .5, .9, 0, -.15, m.tr)]
			for y in 4:
				o.append(t.B(1.8, .06, .5, 0, .1 + y * .65, -.15, m.tr))
				for i in 7:
					if y < 3 and r.randf() < .8: o.append(t.B(.14, r.randf_range(.3, .5), .32, -.7 + i * .22, .16 + y * .65, -.12, [m.ac, m.wh, m.tr, m.dk][r.randi() % 4]))
			return [o, .9]
		"sofa": return [[t.B(2.2, .45, .95, 0, 0, 0, m.ac), t.B(2.2, .9, .25, 0, 0, -.45, m.ac), t.B(.25, .65, .95, -1.1, 0, 0, m.ac), t.B(.25, .65, .95, 1.1, 0, 0, m.ac)], 1.1]
		"screen": return [[t.B(2, .5, .5, 0, 0, -.2, m.tr), t.B(1.9, 1.1, .08, 0, .65, -.2, m.dk), t.B(1.75, .95, .02, 0, .72, -.14, m.sc)], .9]
		"plant": return [[t.C(.3, .22, .5, 0, 0, 0, m.tr), t.S(.5, 1.1, 0, .5, 0, m.gr), t.S(.35, .8, .2, 1.1, .1, m.gr)], .5]
		"desk": return [[t.B(1.8, .08, .8, 0, .75, 0, m.tr), t.B(.5, .75, .7, -.6, 0, 0, m.tr), t.B(.08, .75, .7, .85, 0, 0, m.tr), t.B(.6, .4, .05, .1, .95, -.2, m.sc), t.C(.03, .1, .4, .7, .83, -.1, m.li), t.B(.5, .5, .5, .1, 0, .75, m.ac)], .9]
		"fountain": return [[t.C(3, 3.2, .7, 0, 0, 0, m.wh, 24), t.C(2.7, 2.7, .1, 0, .65, 0, m.bl, 24), t.C(.3, .5, 2.2, 0, .5, 0, m.wh), t.C(1.3, .3, .4, 0, 2.6, 0, m.wh, 18), t.S(.5, 1, 0, 3, 0, m.bl)], 3.3]
		"capsule": return [[t.C(.65, .75, .4, 0, 0, 0, m.tr, 16), t.C(.6, .6, 1.8, 0, .4, 0, m.gl, 16), t.C(.65, .65, .25, 0, 2.2, 0, m.tr, 16), t.C(.5, .5, .06, 0, .4, 0, m.ae, 16)], .8]
		"console": return [[t.B(1.8, .8, .7, 0, 0, 0, m.tr), t.B(1.7, .06, .6, 0, .82, .05, m.dk, Vector3(.25, 0, 0)), t.B(1.7, .8, .06, 0, 1.05, -.25, m.sc), t.B(.1, .05, .1, -.5, .93, .1, m.ae), t.B(.1, .05, .1, -.2, .93, .1, m.li), t.B(.1, .05, .1, .3, .93, .1, m.ae)], .95]
		"holo": return [[t.C(1.1, 1.3, .5, 0, 0, 0, m.tr, 24), t.C(1, 1, .04, 0, .5, 0, m.ae, 24), t.S(.75, 1.5, 0, 1.1, 0, m.gl, 20), t.S(.3, .6, 0, 1.55, 0, m.ae), t.ring(1.1, .025, 0, 1.85, 0, m.ae, Vector3(.4, 0, .2)), t.ring(1.35, .02, 0, 1.85, 0, m.ae, Vector3(-.3, 0, .4))], 1.5]
		"server":
			var o := [t.B(1.1, 2.3, .8, 0, 0, 0, m.dk)]
			for i in 9: o.append(t.B(.9, .04, .02, 0, .25 + i * .22, .41, m.ae if r.randf() < .6 else m.li))
			return [o, .8]
		"neon": return [[t.B(1.6, 1, .06, 0, 1.3, -.35, m.dk), t.ring(.35, .04, -.3, 1.8, -.28, m.ae, Vector3(PI / 2, 0, 0)), t.B(.6, .07, .05, .4, 1.95, -.28, m.li), t.B(.6, .07, .05, .4, 1.6, -.28, m.ae), t.B(1.4, .5, .5, 0, 0, -.1, m.tr)], .8]
		"bar": return [[t.B(2.2, 1.05, .6, 0, 0, .1, m.tr), t.B(2.3, .06, .75, 0, 1.05, .1, m.ae)] + range(5).map(func(i): return t.C(.05, .08, .35, -.8 + i * .4, 1.11, 0, m.gl if i % 2 else m.li)) + [-1, 1].map(func(s): return t.C(.2, .2, .65, s * .6, 0, .9, m.dk)), 1.15]
		"column": return [[t.B(1, .3, 1, 0, 0, 0, m.tr), t.C(.36, .42, m.h - .6, 0, .3, 0, m.tr, 14), t.B(1, .3, 1, 0, m.h - .3, 0, m.tr)], .6]
		"statue": return [[t.B(.9, .7, .9, 0, 0, 0, m.tr), t.C(.18, .35, 1, 0, .7, 0, m.au), t.S(.2, .42, 0, 1.68, 0, m.au), t.C(.06, .06, .8, .3, .95, 0, m.au, 8, Vector3(0, 0, .3)), t.C(.06, .06, .8, -.3, .95, 0, m.au, 8, Vector3(0, 0, -.3))], .7]
		"torch": return [[t.C(.05, .08, 1.5, 0, 0, 0, m.dk), t.C(.22, .08, .22, 0, 1.5, 0, m.au), t.C(0, .16, .5, 0, 1.68, 0, m.fi)], .35]
		"jar": return [[t.S(.35, .7, 0, 0, 0, m.ac), t.C(.18, .14, .2, 0, .62, 0, m.ac), t.S(.25, .5, .6, 0, .2, m.tr), t.C(.13, .1, .15, .6, .45, .2, m.tr)], .7]
		"altar": return [[t.B(3, .3, 2.2, 0, 0, 0, m.tr), t.B(2, .9, 1.1, 0, .3, 0, m.wh), t.B(2.2, .12, 1.3, 0, 1.2, 0, m.au), t.S(.28, .56, 0, 1.4, 0, m.li)] + [-1, 1].map(func(s): return t.C(0, .1, .35, s * .8, 1.32, 0, m.fi)), 1.75]
		"sarcophagus": return [[t.B(2, .35, 3.4, 0, 0, 0, m.tr), t.B(1.3, .8, 2.7, 0, .35, 0, m.au), t.B(1.1, .2, 2.3, 0, 1.15, 0, m.ac), t.S(.35, .4, 0, 1.2, -.9, m.au), t.B(1.32, .08, .2, 0, .8, .4, m.ac), t.B(1.32, .08, .2, 0, .8, 1, m.ac)], 1.9]
		"shoji":
			var o := [t.B(2.2, 2.3, .04, 0, 0, -.4, m.pa)]
			for i in 5: o.append(t.B(.05, 2.3, .07, -1.08 + i * .54, 0, -.38, m.tr))
			for i in 5: o.append(t.B(2.2, .05, .07, 0, i * .56, -.38, m.tr))
			return [o, .35]
		"bonsai": return [[t.B(1.1, .5, .5, 0, 0, 0, m.tr), t.B(.6, .15, .35, 0, .5, 0, m.dk), t.C(.04, .08, .5, 0, .62, 0, m.tr, 7, Vector3(0, 0, .3)), t.S(.3, .25, -.1, 1, 0, m.gr), t.S(.2, .18, .2, .85, 0, m.gr), t.B(.7, 1.3, .03, 0, 1.3, -.42, m.wh), t.S(.14, .28, 0, 1.9, -.4, m.ac)], .65]
		"chestdrawer": return [[t.B(1.3, 1.3, .6, 0, 0, 0, m.tr)] + range(4).map(func(i): return t.B(1.2, .25, .03, 0, .08 + i * .31, .31, m.dk)) + range(4).map(func(i): return t.B(.2, .04, .04, 0, .19 + i * .31, .34, m.au)), .75]
		"lantern": return [[t.B(.4, .06, .4, 0, 0, 0, m.tr), t.B(.34, .9, .34, 0, .06, 0, m.li), t.B(.42, .06, .42, 0, .96, 0, m.tr)], .35]
		"kotatsu": return [[t.B(1.9, .1, 1.9, 0, .42, 0, m.tr), t.B(2.3, .3, 2.3, 0, .1, 0, m.ac), t.C(.07, .05, .12, .4, .52, .2, m.wh), t.C(.07, .05, .12, -.4, .52, -.2, m.wh), t.S(.1, .18, 0, .52, .1, m.li)] + range(4).map(func(i): return t.B(.7, .1, .7, [1.6, -1.6, 0, 0][i], 0, [0, 0, 1.6, -1.6][i], m.ac)), 1.7]
		"zen": return [[t.B(6, .15, 6, 0, 0, 0, m.wh), t.S(1, 1.4, -1.4, -.3, .8, m.dk), t.S(.6, 1, 1.3, -.2, -1, m.dk), t.C(.12, .25, 2, 1.2, 0, 1.3, m.tr), t.S(1.3, 1.6, 1.2, 1.7, 1.3, m.gr)] + range(4).map(func(i): return t.ring(1.4 + i * .3, .03, -1.4, .16, .8, m.pa)), 4.3]
		"barrel": return [[t.C(.38, .38, .9, 0, 0, 0, m.tr), t.C(.4, .4, .06, 0, .2, 0, m.dk), t.C(.4, .4, .06, 0, .65, 0, m.dk), t.B(.7, .6, .6, .8, 0, 0, m.tr), t.B(.72, .05, .62, .8, .28, 0, m.dk)], .8]
		"hearth": return [[t.B(2, 1.4, .7, 0, 0, -.1, m.st), t.B(1.2, .85, .1, 0, .1, .22, m.dk), t.C(0, .3, .6, 0, .12, .3, m.fi), t.B(2.3, .15, .9, 0, 1.4, -.05, m.tr), t.B(1.1, m.h - 1.5, .5, 0, 1.5, -.2, m.st)], 1.1]
		"armor": return [[t.B(.7, .2, .7, 0, 0, 0, m.tr), t.C(.09, .09, .8, .13, .2, 0, m.me), t.C(.09, .09, .8, -.13, .2, 0, m.me), t.C(.3, .2, .7, 0, .95, 0, m.me), t.S(.17, .36, 0, 1.68, 0, m.me), t.C(0, .05, .2, 0, 2, 0, m.ac), t.B(.06, 1.8, .03, .45, .2, .1, m.me)], .55]
		"throne": return [[t.B(5, .3, 4, 0, 0, 0, m.st), t.B(4, .3, 3, 0, .3, -.3, m.st), t.B(1.4, .6, 1.2, 0, .6, -.6, m.au), t.B(1.4, 2.6, .25, 0, .6, -1.2, m.au), t.B(1, 1.8, .06, 0, 1.1, -1.05, m.ac), t.B(.2, 1, 1.2, .7, .6, -.6, m.au), t.B(.2, 1, 1.2, -.7, .6, -.6, m.au), t.C(0, .3, .7, 0, 3.2, -1.2, m.au)], 3.3]
		"boiler": return [[t.C(.6, .6, 1.8, 0, .2, 0, m.tr, 16), t.S(.6, .7, 0, 1.65, 0, m.tr), t.C(.12, .12, maxf(.5, m.h - 2.1), 0, 2.1, 0, m.dk), t.C(.2, .2, .06, 0, 1.2, .62, m.wh, 16, Vector3(PI / 2, 0, 0)), t.B(.5, .3, .06, 0, .45, .6, m.fi), t.C(.07, .07, 1.2, .75, .3, 0, m.tr)], .85]
		"gears":
			var o := [t.B(2, 2.2, .1, 0, 0, -.4, m.dk)]
			for g in [[.6, -.3, 1.4], [.38, .55, .8], [.28, .6, 1.7]]:
				o.append(t.ring(g[0], g[0] * .18, g[1], g[2], -.25, m.tr, Vector3(PI / 2, 0, 0)))
				for i in 8: o.append(t.B(.12, .16, .14, g[1] + cos(i * PI / 4) * g[0] * 1.2, g[2] + sin(i * PI / 4) * g[0] * 1.2 - .08, -.25, m.tr, Vector3(0, 0, i * PI / 4 - PI / 2)))
			return [o, .5]
		"engine": return [[t.B(5, .4, 3, 0, 0, 0, m.dk), t.C(1, 1, 3.6, -.3, .3, 0, m.tr, 20, Vector3(0, 0, PI / 2)), t.ring(1.7, .16, 0, 2, 1.5, m.tr, Vector3(PI / 2, 0, 0)), t.B(3.3, .14, .14, 0, 1.93, 1.5, m.tr), t.B(.14, 3.3, .14, 0, .35, 1.5, m.tr), t.C(.35, .35, 3.2, 1.7, 1.5, 0, m.dk), t.C(.3, .3, .1, -.8, 2.2, 1.05, m.wh, 16, Vector3(PI / 2, 0, 0))], 3.2]
		"rubble": return [[t.B(1.2, .5, .8, 0, 0, 0, m.st, Vector3(.2, .4, .1)), t.B(.7, .4, .6, .7, 0, .3, m.st, Vector3(.1, 1.2, .3)), t.B(.5, .8, .4, -.6, 0, -.1, m.st, Vector3(.3, .2, .4)), t.C(.03, .03, 1.4, .2, .2, 0, m.tr, 6, Vector3(.4, 0, .5)), t.S(.3, .4, -.2, .4, .2, m.gr)], .95]
		"campfire": return [[t.C(0, .4, .9, 0, .05, 0, m.fi, 8), t.C(0, .22, .6, .2, .05, .1, m.li, 7)] + range(3).map(func(i): return t.B(1.2, .16, .16, 0, .04, 0, m.tr, Vector3(0, i * 1.05, 0))) + range(8).map(func(i): return t.S(.18, .28, cos(i * PI / 4) * .8, -.04, sin(i * PI / 4) * .8, m.st)), 1.05]
		"bigtree": return [[t.C(.5, 1, 6, 0, 0, 0, m.tr), t.S(2.8, 3.4, 0, 4.6, 0, m.gr), t.S(1.8, 2.4, 1.7, 4, .8, m.gr), t.S(1.7, 2.2, -1.5, 4.2, -.9, m.gr), t.B(3.4, .3, 3.4, 0, -.1, 0, m.gr)], 1.9]
		"lolli": return [[t.C(.05, .05, 1.6, 0, 0, 0, m.wh), t.C(.5, .5, .14, 0, 1.4, 0, m.ac, 20, Vector3(PI / 2, 0, 0)), t.ring(.28, .06, 0, 1.47, .08, m.wh, Vector3(PI / 2, 0, 0))], .4]
		"cake", "bigcake":
			var k := 1.0 if n == "cake" else 3.2
			var o := []
			for i in 3: o.append_array([t.C((.7 - i * .2) * k, (.7 - i * .2) * k, .35 * k, 0, i * .42 * k, 0, m.tr if i % 2 == 0 else m.ac, 24), t.C((.72 - i * .2) * k, (.72 - i * .2) * k, .08 * k, 0, (i * .42 + .35) * k, 0, m.wh, 24)])
			return [o + [t.S(.14 * k, .28 * k, 0, 1.25 * k, 0, m.ac)], .75 * k]
		"cookie": return [[t.C(.8, .8, .2, 0, 0, -.35, m.tr, 20, Vector3(PI / 2 - .15, 0, 0))].map(func(p): return [p[0], Transform3D(p[1].basis, Vector3(0, .85, -.3)), p[2]]) + range(6).map(func(i): return t.S(.09, .16, cos(i * 1.05) * .5, .78 + sin(i * 1.05) * .5, -.17, m.dk)), .7]
		"core": return [[t.C(1.2, 1.5, .5, 0, 0, 0, m.tr, 8), t.C(0, .5, 1.1, 0, 1.9, 0, m.ae, 6), t.C(.5, 0, 1.1, 0, .8, 0, m.ae, 6), t.ring(1, .06, 0, 1.9, 0, m.tr, Vector3(.3, 0, 0)), t.ring(1.25, .05, 0, 1.9, 0, m.tr, Vector3(0, 0, .6))], 1.6]
		"crystal": return [range(5).map(func(i): return t.C(0, .28, 1.9 - i * .25, sin(i * 1.7) * .3 * minf(i, 1.5), -.05, cos(i * 1.7) * .3 * minf(i, 1.5), m.ae if i % 2 else m.li, 6, Vector3(cos(i * 1.7) * .25 * minf(i, 1), 0, -sin(i * 1.7) * .25 * minf(i, 1)))), .75]
		"mush", "mushtable", "bigmush":
			var k: float = {"mush": 1.0, "mushtable": 1.5, "bigmush": 4.0}[n]
			return [[t.C(.14 * k, .22 * k, .7 * k, 0, 0, 0, m.wh, 12), t.S(.55 * k, .55 * k, 0, .5 * k, 0, m.ac, 18)] + range(5).map(func(i): return t.S(.07 * k, .06 * k, cos(i * 1.26) * .33 * k, .93 * k, sin(i * 1.26) * .33 * k, m.li, 8)) + ([] if n != "mushtable" else range(4).map(func(i): return t.S(.35, .45, cos(i * PI / 2) * 1.4, 0, sin(i * PI / 2) * 1.4, m.ac))), {"mush": .6, "mushtable": 1.7, "bigmush": 2.3}[n]]
		"fur": return [[t.S(1, .2, 0, -.05, 0, m.ac, 14), t.S(.35, .3, 0, 0, -.8, m.tr), t.S(.25, .3, .5, .05, .2, m.wh)], .5]
		"bones": return [range(4).map(func(i): return t.C(.05, .05, 1.1, 0, .05 + i * .08, 0, m.wh, 7, Vector3(PI / 2, i * .8, 0))) + [t.S(.32, .5, 0, .35, 0, m.wh), t.S(.08, .12, .12, .55, .27, m.dk), t.S(.08, .12, -.12, .55, .27, m.dk)], .65]
		"spears": return [range(4).map(func(i): return t.C(.025, .025, 2.2, -.45 + i * .3, 0, -.2, m.tr, 6, Vector3(-.15, 0, 0))) + range(4).map(func(i): return t.C(0, .07, .3, -.45 + i * .3, 2.17, -.37, m.st, 5, Vector3(-.15, 0, 0))), .6]
		"hydro": return [[t.B(2, .5, .7, 0, 0, 0, m.tr), t.B(1.9, .06, .6, 0, .5, 0, m.dk), t.B(2, .05, .7, 0, 1.7, 0, m.tr), t.B(1.8, .03, .4, 0, 1.66, 0, m.li), t.B(.05, 1.2, .05, -.95, .5, -.3, m.tr), t.B(.05, 1.2, .05, .95, .5, -.3, m.tr)] + range(6).map(func(i): return t.S(.17, .4, -.75 + i * .3, .52, 0, m.gr, 7)), 1.05]
	push_error("未定義の家具: " + n)
	return [[], 0.0]

# 床と壁の質感 [床, 壁](番号は surface.gdshader の kind)
const FINISH := {"earth": [1, 10], "wafu": [1, 10], "medieval": [3, 3], "steam": [1, 1], "ancient": [3, 10], "egypt": [3, 3], "future": [4, 4], "cyber": [4, 4], "machine": [4, 4], "colony": [4, 4], "ruins": [3, 10]}
static func palette(theme: String, h: float) -> Dictionary:
	var t := Themes
	var s: Array = ST[theme]
	var emit: Color = s[5]; var acc: Color = s[4]
	return {"h": h, "tr": t.mat(s[3]), "ac": t.mat(s[4], 0, 0, .85, 5), "wh": t.mat(Color(.93, .92, .88)), "dk": t.mat(Color(.1, .1, .12)), "st": t.mat(Color(.45, .44, .42)), "gr": t.mat(Color(.2, .45, .18)), "bl": t.mat(Color(.3, .6, .8), .2, 0, .1),
		"au": t.mat(Color(.95, .7, .25), .1, .7, .3), "me": t.mat(Color(.6, .62, .66), 0, .8, .3), "li": t.mat(emit, 1.5), "ae": t.mat(acc, 1.6), "fi": t.mat(Color(1, .45, .1), 3), "sc": t.mat(Color(.25, .55, .75), .8), "pa": t.mat(Color(1, .95, .82), .35), "gl": t.glass(Color(acc.r, acc.g, acc.b, .25))}
# 街角に置く用に家具の部品だけを取り出す
static func furniture(n: String, theme: String, r: RandomNumberGenerator) -> Array:
	return _item(n, palette(theme, 3.6), r)[0].map(func(p): return [p[0], Transform3D(Basis.from_scale(Vector3.ONE * 1.5)) * p[1], p[2]])

static func build(theme: String, big: bool, tall: bool, view: bool, sd: int, loot: bool) -> Dictionary:
	var s: Array = ST[theme]
	var r := RandomNumberGenerator.new()
	r.seed = sd
	var w := 24.0 if big else r.randf_range(9.5, 13)
	var d := 30.0 if big else r.randf_range(9.5, 13)
	var h := 9.0 if big else 3.6
	if view: w = 13.0; d = 13.0; h = 4.0
	var rnd: bool = s[6]
	if rnd: d = w
	var t := Themes
	var emit: Color = s[5]
	var m := palette(theme, h)
	var fin: Array = FINISH.get(theme, [0, 10])
	var fl := t.mat(s[0], 0, 0, .7, fin[0]); var wa := t.mat(s[1], 0, 0, .85, fin[1]); var ce := t.mat(s[2], 0, 0, .85, 10)
	Themes.two_sided(wa)
	var parts := []; var solids := []; var slots := []
	var put := func(it: Array, x: float, z: float, yaw: float) -> void:
		var pl := Transform3D(Basis(Vector3.UP, yaw), Vector3(x, 0, z))
		for p in it[0]: parts.append([p[0], pl * p[1], p[2]])
		if it[1] > 0: solids.append([x, z, it[1]])
	if rnd:
		parts.append_array([t.C(w / 2 + .2, w / 2 + .2, .2, 0, -.2, 0, fl, 40), t.C(w / 2 + .2, w / 2 + .2, .2, 0, h, 0, ce, 40)])
		if not view:
			var c := t.C(w / 2, w / 2, h, 0, 0, 0, wa, 40)
			c[0].cap_top = false; c[0].cap_bottom = false
			parts.append(c)
		parts.append(t.ring(w / 2 - .03, .08, 0, .06, 0, m.tr))
		var n := int(w * PI / 2.9)
		for i in n:
			var a := PI / 2 + (i + .5) * TAU / n
			slots.append([cos(a) * (w / 2 - 1.15), sin(a) * (w / 2 - 1.15), atan2(-cos(a), -sin(a))])
	else:
		parts.append_array([t.B(w + .4, .2, d + .4, 0, -.2, 0, fl), t.B(w + .4, .2, d + .4, 0, h, 0, ce)])
		for q in [-1, 1]:
			if not view: parts.append_array([t.B(.2, h, d, q * (w / 2 + .1), 0, 0, wa), t.B(w, h, .2, 0, 0, q * (d / 2 + .1), wa)])
			parts.append_array([t.B(.06, .2, d, q * (w / 2 - .03), 0, 0, m.tr), t.B(w, .2, .06, 0, 0, q * (d / 2 - .03), m.tr)])
			for i in int(d / 2.9): slots.append([q * (w / 2 - 1.1), (i + .5) * d / int(d / 2.9) - d / 2, -q * PI / 2])
			for i in int(w / 2.9): slots.append([(i + .5) * w / int(w / 2.9) - w / 2, q * (d / 2 - 1.1), 0.0 if q < 0 else PI])
		for i in 3 if not view else 0: parts.append(t.B(w, .25, .3, 0, h - .25, (i - 1) * d / 3, m.tr))
	var door := Vector3(0, 0, d / 2 - .3)
	var lift := Vector3(0, 0, -d / 2 + .3)
	parts.append_array([t.B(1.7, 2.6, .12, 0, 0, d / 2 - .1, m.tr), t.B(1.3, 2.3, .06, 0, 0, d / 2 - .18, m.dk), t.B(1.3, .06, .08, 0, 2.35, d / 2 - .2, m.li)])
	if tall or view: parts.append_array([t.B(1.9, 2.8, .12, 0, 0, -d / 2 + .1, m.me), t.B(.72, 2.4, .06, -.38, 0, -d / 2 + .18, m.dk), t.B(.72, 2.4, .06, .38, 0, -d / 2 + .18, m.dk), t.B(.5, .15, .05, 0, 2.5, -d / 2 + .2, m.ae)])
	slots = slots.filter(func(q): return Vector2(q[0], q[1] - door.z).length() > 2.6 and (Vector2(q[0], q[1] - lift.z).length() > 2.6 or not (tall or view)))
	var chest = null
	if view:
		# 展望室: 壁の代わりに柱と手すり。外は本物の街
		var n := 16
		for i in n:
			var a := (i + .5) * TAU / n
			var e := Vector2(cos(a), sin(a)) * (w / 2) if rnd else Vector2(clampf(cos(a) * w, -w / 2, w / 2), clampf(sin(a) * d, -d / 2, d / 2))
			parts.append(t.B(.14, h, .14, e.x, 0, e.y, m.tr))
		if rnd: parts.append(t.ring(w / 2 - .05, .05, 0, 1.05, 0, m.tr))
		else:
			for q in [-1, 1]: parts.append_array([t.B(.1, .1, d, q * w / 2, 1, 0, m.tr), t.B(w, .1, .1, 0, 1, q * d / 2, m.tr)])
		for q in [-1, 1]: put.call([[t.B(.7, .45, 2.4, 0, 0, 0, m.ac)], 1.2], q * 2.6, 0.0, 0.0)
	else:
		var names: Array = s[8]
		var off := r.randi()
		for i in slots.size():
			var q: Array = slots[i]
			if chest == null and loot and i == slots.size() / 2:
				chest = Vector3(q[0], 0, q[1])
				put.call([[], .6], q[0], q[1], q[2])
				continue
			if r.randf() < .22: continue
			put.call(_item(names[(off + i) % names.size()], m, r), q[0], q[1], q[2])
			if s[7] and i % 2 == 0 and not rnd:  # 光の差す窓
				var pl := Transform3D(Basis(Vector3.UP, q[2]), Vector3(q[0], 0, q[1]))
				for p in [t.B(1.5, 1, .05, 0, 2.35, -1.06, m.sc if theme == "future" else m.pa), t.B(1.65, .08, .1, 0, 2.3, -1.04, m.tr), t.B(1.65, .08, .1, 0, 3.32, -1.04, m.tr), t.B(.06, 1, .08, 0, 2.35, -1.03, m.tr)]: parts.append([p[0], pl * p[1], p[2]])
		put.call(_item(s[10] if big else s[9], m, r), 0.0, -2.0 if big else 0.0, 0.0)
		if big:
			for q in [-1, 1]:
				for i in 4: put.call(_item("column", m, r), q * 6.0, -9.0 + i * 6, 0.0)
			parts.append(t.B(3, .03, d - 6, 0, 0, 2, m.ac))
	for i in 4 if big else 1:
		var lx := 0.0 if not big else (-5.0 if i % 2 else 5.0)
		var lz := 0.0 if not big else (-7.0 if i < 2 else 7.0)
		if not view: parts.append_array([t.C(.03, .03, .5, lx, h - .5, lz, m.tr), t.S(.24, .4, lx, h - .85, lz, m.li)])
	var root := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = Planet.merge(parts); root.add_child(mi)
	for i in 4 if big else 1:
		var o := OmniLight3D.new()
		o.position = Vector3(0 if not big else (-5 if i % 2 else 5), h - 1.1, 0 if not big else (-7 if i < 2 else 7))
		o.light_color = emit; o.omni_range = 20 if big else 13; o.light_energy = 2.4 if not view else .8
		o.shadow_enabled = i == 0 and not view
		root.add_child(o)
	var out := {"root": root, "w": w, "d": d, "h": h, "round": rnd, "solids": solids, "people": [], "door": door, "lift": lift if tall or view else null, "chest": chest, "chest_node": null, "view": view, "lines": s[11]}
	if chest != null:
		var cn := MeshInstance3D.new()
		cn.mesh = Planet.merge([t.B(.9, .45, .6, 0, 0, 0, m.tr), t.C(.3, .3, .9, 0, 0, 0, m.tr, 14, Vector3(0, 0, PI / 2)), t.B(.95, .06, .65, 0, .42, 0, m.au), t.B(.16, .2, .06, 0, .32, .32, m.au), t.B(.08, .5, .64, -.4, 0, 0, m.au), t.B(.08, .5, .64, .4, 0, 0, m.au)])
		cn.position = chest
		cn.rotation.y = atan2(-chest.x, -chest.z)
		root.add_child(cn); out.chest_node = cn
	# 住人: 家具と重ならない場所に立つ
	var pm := Themes.person(theme)
	for i in 4 if big else r.randi_range(1, 2):
		for k in 60:
			var p := Vector3(r.randf_range(-w / 2 + 1.5, w / 2 - 1.5), 0, r.randf_range(-d / 2 + 1.5, d / 2 - 2.8))
			if not free_at(out, p, .5) or p.distance_to(door) < 3 or p.distance_to(lift) < 2: continue
			var n := MeshInstance3D.new()
			n.mesh = pm; n.position = p; n.rotation.y = r.randf() * TAU
			root.add_child(n)
			out.people.append({"n": n, "line": r.randi()})
			break
	return out

static func free_at(o: Dictionary, p: Vector3, rad: float) -> bool:
	return clamp_pos(o, p, rad).distance_to(p) < .01

# 壁と家具から押し戻す
static func clamp_pos(o: Dictionary, p: Vector3, rad: float) -> Vector3:
	for s in o.solids:
		var v := Vector2(p.x - s[0], p.z - s[1])
		var r: float = s[2] + rad
		if v.length() < r:
			v = (v.normalized() if v.length() > .01 else Vector2.RIGHT) * r
			p.x = s[0] + v.x; p.z = s[1] + v.y
	if o.round:
		var v := Vector2(p.x, p.z).limit_length(o.w / 2 - rad)
		p.x = v.x; p.z = v.y
	else:
		p.x = clampf(p.x, -o.w / 2 + rad, o.w / 2 - rad); p.z = clampf(p.z, -o.d / 2 + rad, o.d / 2 - rad)
	return p
