class_name Fauna
# 生き物。種は世界観(または地形タイプ)ごとの表で決まり、プレイヤーの周囲だけに出現する。
# [名前, 体型, 体色, 差し色, 大きさ, 性格(0臆病 1のんびり 2人なつこい), 図鑑の説明]
const TABLE := {
	"earth": [["シカ", "deer", "9a6a3c", "efe2cc", 1.0, 0, "物音に敏感。群れで森のへりを歩く。"], ["ノウサギ", "hopper", "a88d6c", "f2ebe0", .45, 0, "危険を感じると跳ねて逃げる。"], ["ゾウ", "elephant", "7f7d7a", "f3eee0", 2.1, 1, "陸でいちばん大きな動物。家族の絆が強い。"], ["キリン", "giraffe", "d9a552", "7a4a22", 1.9, 1, "長い首で高い木の葉を食べる。"],
		["イヌ", "quad", "c98f4f", "fff4e0", .6, 2, "人類最古の友だち。宇宙船にも興味津々。"], ["カモメ", "bird", "f4f4f4", "8c949c", .5, 1, "海風に乗ってどこまでも飛ぶ。"], ["イルカ", "dolphin", "6d8598", "dfe8ee", 1.2, 2, "波間を跳ねて遊ぶのが好き。"], ["クジラ", "whale", "3c4c5c", "c9d4da", 5.0, 1, "深い海で、何百キロも届く歌をうたう。"]],
	"future": [["ホログリフォン", "bird", "bdefff", "4fd0ff", 1.3, 1, "光子の羽をもつ、保護区生まれの人工種。"], ["クリーンキャット", "quad", "f0f4f8", "4fd0ff", .55, 2, "毛づくろいの代わりに自己洗浄する猫。"], ["浮遊クラゲ", "jelly", "bfe8ff", "5fd8ff", 1.0, 1, "街の空気をきれいにしている。"]],
	"cyber": [["ネオンドブネズミ", "hopper", "2a2438", "ff2aa8", .4, 0, "ケーブルをかじって光るようになった。"], ["電脳ガラス", "bird", "17171f", "20e8ff", .7, 0, "目に映ったものを記録しているという噂。"], ["六脚サイバークラブ", "crab", "34304a", "ff2aa8", .9, 1, "廃棄部品で殻を作る。"]],
	"ancient": [["金角の聖鹿", "deer", "f3ead6", "f0b73a", 1.2, 1, "神殿の使いとされ、狩る者はいない。"], ["石背ガメ", "turtle", "8f8a72", "5e7a4c", 1.1, 1, "背中の苔は数百年もの。"], ["オリーブバト", "bird", "d6dcc6", "7d8f56", .4, 0, "祭りの日にいっせいに放たれる。"]],
	"egypt": [["砂漠ラクダ", "camel", "c79a5a", "8a6234", 1.5, 1, "こぶに十日分の水をたくわえる。"], ["黄金スカラベ", "crab", "d9a326", "2a63b0", .6, 1, "太陽を転がす虫として崇められている。"], ["スナネコ", "quad", "e2c088", "a07a44", .5, 2, "砂の下のねずみを耳で探す。"], ["ハヤブサ", "bird", "6d5135", "f0dcae", .6, 0, "王の魂を空へ運ぶとされる。"]],
	"wafu": [["霊狐", "quad", "f7f3ea", "d8402c", .75, 2, "鳥居を守る白いきつね。油揚げに弱い。"], ["タンチョウ", "crane", "fafafa", "c8281e", 1.0, 1, "雪の日に舞を見せる。"], ["ニシキゴイ", "fish", "f6f0e6", "e2512a", .7, 1, "滝をのぼると竜になるという。"], ["桜チョウ", "bird", "ffb3cb", "ff7fa6", .3, 1, "花びらと見分けがつかない。"]],
	"medieval": [["駿馬", "deer", "6f4527", "2d1a10", 1.3, 1, "騎士たちの相棒。風のように走る。", "horse"], ["ヒツジ", "sheep", "f3efe4", "3a3230", .8, 1, "毛がふくらみすぎて、たまに転がる。"], ["ニワトリ", "crane", "f6efe2", "cf2a20", .45, 0, "城の誰よりも早起き。"], ["子竜", "bird", "8f2a22", "e2b04a", 1.2, 2, "まだ火は吹けず、煙だけ出る。"]],
	"steam": [["真鍮ヤモリ", "turtle", "b9823a", "4a3322", .6, 1, "配管のぬくもりが大好き。"], ["ススウサギ", "hopper", "3a3431", "d08a3a", .5, 0, "煙突のすすで真っ黒。洗うと白い。"], ["歯車バト", "bird", "8f8378", "d9a54a", .5, 1, "体内時計が本物の時計。"]],
	"ruins": [["三つ目シカ", "deer", "6b6350", "b7d058", 1.1, 0, "人のいない街で静かに増えた。"], ["野良イヌ", "quad", "5a5046", "a08c70", .7, 2, "帰らない主人を、今も待っている。"], ["鉄喰いガニ", "crab", "8a4a2c", "3c3a36", 1.0, 1, "さびた車をゆっくり食べて土に還す。"]],
	"candy": [["わたあめヒツジ", "sheep", "ffd3e6", "8a4f34", .9, 2, "雨にぬれると小さくなってしまう。"], ["グミベア", "quad", "ff5570", "ffd34a", .8, 2, "弾力がある。かむと怒る。"], ["チョコイルカ", "dolphin", "5a3220", "fff0d8", 1.1, 2, "チョコの海で育つ。暑い日は苦手。"], ["キャンディバード", "bird", "7fe3d0", "ff7fb0", .5, 1, "鳴き声はミントの香り。"]],
	"machine": [["掃除機アルマジロ", "turtle", "8a9099", "ff8a20", .7, 1, "塵を求めて歩きつづける。"], ["溶接グモ", "crab", "4a4f58", "ff8a20", 1.1, 0, "壊れた仲間を見つけると直す。"], ["ドローンバード", "bird", "b8bec6", "ff6a10", .7, 1, "羽ばたく必要はないが、気分で羽ばたく。"], ["四足運搬機", "quad", "6f757e", "ffb040", 1.4, 2, "荷物がないと、少しさびしそう。"]],
	"crystal": [["晶角獣", "deer", "a8a4ff", "ff9af0", 1.2, 0, "角が共鳴して歌をうたう。"], ["光クラゲ", "jelly", "c9a8ff", "8ff0ff", 1.3, 1, "星の光をたべて、夜に吐き出す。"], ["プリズムガニ", "crab", "8fe0ff", "ff9af0", .7, 1, "殻を通った光は虹になる。"]],
	"fungus": [["カサウサギ", "hopper", "e9dcc0", "d0382a", .55, 2, "頭のきのこは仲良くなるとくれる。"], ["胞子クラゲ", "jelly", "b8ffd0", "58e0a0", .8, 1, "ふわふわ漂って森を広げる。"], ["コケガメ", "turtle", "5d8a4a", "a8c86a", 1.3, 1, "背中が小さな森になっている。"]],
	"primeval": [["トリケラトプス", "elephant", "7a7a48", "e8dcb8", 1.6, 1, "三本角の草食恐竜。子どもを輪になって守る。", "tri"], ["コンピー", "crane", "6f9a3c", "d8c860", .6, 2, "小さくて好奇心のかたまり。"], ["首長ドリ", "bird", "8a5a3a", "e0b070", 1.4, 0, "翼を広げると小屋より大きい。"], ["古代魚", "fish", "4a6a5a", "c8b060", 1.4, 1, "何億年も姿が変わっていない。"]],
	"colony": [["月ウサギ", "hopper", "f4f4f6", "ffb8c8", .6, 2, "本当にいた。餅はつかない。"], ["クレーターガニ", "crab", "a8a6a2", "5a5a60", .8, 0, "岩のふりをして何日も動かない。"]],
	"terra": [["草原ラマ", "deer", "c9b48a", "6a4f36", 1.1, 0, "見慣れない生き物には首をかしげる。"], ["マルミミ", "hopper", "8fae7a", "e8f0c8", .5, 2, "耳で体温を調節する。"], ["アオツバメ", "bird", "3f6fc0", "e8eef8", .4, 0, "大陸をひとっ飛びで渡る。"], ["ヒレナガ", "fish", "4f8fb0", "f0d060", .9, 1, "長いひれは求愛のしるし。"]],
	"desert": [["ソリコブ", "camel", "b07a48", "6a3f24", 1.5, 1, "砂丘を腹ですべって下りる。"], ["スナモグリガニ", "crab", "d8a868", "8a4f2c", .7, 0, "振動を感じると砂にもぐる。"], ["ネツドリ", "bird", "c85a34", "f0c060", .8, 1, "上昇気流だけで一生飛びつづける。"]],
	"ice": [["ユキゾウ", "elephant", "dfe8f0", "9ab0c8", 1.7, 1, "長い毛の下は、とても温かい。"], ["コオリペンギン", "crane", "2a3444", "f4f8fc", .6, 2, "一列に並ばないと落ち着かない。"], ["オーロラフィッシュ", "fish", "7fe0d8", "b89aff", 1.0, 1, "氷の下で群れがゆらめく。"]],
	"lava": [["ヨウガンガメ", "turtle", "3a2a26", "ff6a1a", 1.6, 1, "甲羅の割れ目から熱を逃がす。"], ["ヒノコドリ", "bird", "e0481a", "ffd040", .7, 0, "火口の熱で卵をあたためる。"], ["スミハネ", "hopper", "2a2424", "ff8a30", .6, 0, "跳ねるたびに火花が散る。"]],
	"barren": [["イワコロガシ", "crab", "8a8682", "4a4846", .9, 1, "小石を並べて巣を飾る。"], ["ホシミミ", "hopper", "b8b4c0", "8fd0ff", .55, 2, "大きな耳で星の電波を聴く。"]],
	"exotic": [["ニジイロジカ", "deer", "e08ad0", "80f0d0", 1.1, 0, "見る角度で色が変わる。"], ["ユメクラゲ", "jelly", "ffc0f0", "a0a0ff", 1.2, 1, "近くで眠ると、海の夢を見る。"], ["タマゴリュウ", "turtle", "70c8b0", "ffe070", .9, 2, "殻を脱ぐのがもったいない。"], ["ソラウオ", "fish", "a080f0", "ffd070", .9, 1, "ときどき海から空へ出てしまう。"]]}
const MOVE := {"bird": "fly", "jelly": "float", "fish": "swim", "dolphin": "swim", "whale": "swim", "hopper": "hop"}
const MAX := 34
# 騎乗時の座面の高さ(大きさ1のとき)
const SEAT := {"deer": 1.25, "quad": .93, "sheep": 1.25, "camel": 1.5, "giraffe": 1.6, "elephant": 1.69, "hopper": .84, "crane": 1.16, "turtle": .86, "crab": .79, "bird": .16, "jelly": .44, "fish": .29, "dolphin": .29, "whale": .29}
const AIR := ["fly", "float"]

var list: Array = []        # {sp, key, root, limbs, pos: 惑星ローカル, fwd, spd, ...}
var planet: Planet
var models := {}
var wait := 0.0

static func total() -> int:
	var n := 0
	for k in TABLE: n += TABLE[k].size()
	return n

static func table_key(d: Dictionary) -> String:
	return d.theme if d.theme != "" else d.type

func clear() -> void:
	for c in list:
		if is_instance_valid(c.root): c.root.free()
	list.clear()
	planet = null

# --- 体の組み立て(正面は -Z、足元が y=0、大きさ1で体高およそ1.5m) ---
static func _e(rx: float, ry: float, rz: float, x: float, y: float, z: float, m: Material) -> Array:
	return [Planet.ball(1, 2, 14), Transform3D(Basis.from_scale(Vector3(rx, ry, rz)), Vector3(x, y, z)), m]
static func _bone(a: Vector3, b: Vector3, r0: float, r1: float, m: Material) -> Array:
	var y := (b - a).normalized()
	var x := y.cross(Vector3(.2, .3, .93)).normalized()
	return [Planet.cyl(r1, r0, a.distance_to(b), 9), Transform3D(Basis(x, y, x.cross(y)), (a + b) / 2), m]

static func model(sp: Array, glow: bool) -> Dictionary:
	var a := Themes.mat(Color(sp[2]), .35 if glow else 0.0, 0, .9, 5); var b := Themes.mat(Color(sp[3]), 1.2 if glow else 0.0, 0, .9, 5)
	var eye := Themes.mat(Color(.03, .03, .04), 0, 0, .2)
	var body := []; var limbs := []
	# limbs: [部品, 付け根, 回転軸, 位相, 振れ幅]
	var leg := func(x: float, y: float, z: float, r: float, ph: float, m: Material) -> void:
		limbs.append([[_bone(Vector3.ZERO, Vector3(0, -y, 0), r, r * .7, m), _e(r, r * .5, r * 1.4, 0, -y + r * .4, -r * .4, b)], Vector3(x, y, z), Vector3.RIGHT, ph, .55])
	var face := func(y: float, z: float, r: float) -> void:
		for s in [-1, 1]: body.append(_e(r * .16, r * .2, r * .16, s * r * .72, y + r * .25, z - r * .62, eye))
	var four := func(w: float, h: float, l: float, r: float, m: Material) -> void:
		for s in [-1, 1]:
			leg.call(s * w, h, -l, r, 0.0 if s > 0 else PI, m); leg.call(s * w, h, l, r, PI if s > 0 else 0.0, m)
	match sp[1]:
		"deer":
			four.call(.2, .8, .42, .07, a)
			body.append_array([_e(.28, .3, .68, 0, .98, 0, a), _e(.2, .2, .5, 0, .85, 0, b), _bone(Vector3(0, 1.1, -.5), Vector3(0, 1.62, -.82), .15, .1, a), _e(.13, .14, .25, 0, 1.68, -.95, a), _bone(Vector3(0, 1.1, .62), Vector3(0, .95 if sp.size() < 8 else .6, .8), .07, .04, b)])
			face.call(1.7, -.92, .15)
			for s in [-1, 1]:
				body.append(_bone(Vector3(s * .08, 1.76, -.82), Vector3(s * .16, 1.92, -.78), .04, .02, a))
				if sp.size() < 8: body.append_array([_bone(Vector3(s * .06, 1.8, -.85), Vector3(s * .28, 2.2, -.75), .03, .02, b), _bone(Vector3(s * .17, 2, -.8), Vector3(s * .16, 2.25, -.98), .02, .01, b), _bone(Vector3(s * .28, 2.2, -.75), Vector3(s * .22, 2.42, -.85), .02, .01, b)])
			if sp.size() > 7: body.append(_bone(Vector3(0, 1.25, -.45), Vector3(0, 1.8, -.76), .1, .06, b))
		"quad":
			four.call(.22, .5, .38, .09, a)
			body.append_array([_e(.27, .27, .6, 0, .68, 0, a), _e(.2, .18, .4, 0, .58, -.12, b), _e(.24, .23, .25, 0, .98, -.62, a), _e(.11, .09, .15, 0, .92, -.86, b), _e(.04, .03, .03, 0, .95, -1, eye)])
			face.call(1.0, -.62, .25)
			for s in [-1, 1]: body.append(_bone(Vector3(s * .14, 1.13, -.58), Vector3(s * .19, 1.38, -.55), .08, .01, a))
			limbs.append([[_bone(Vector3.ZERO, Vector3(0, .3, .4), .07, .1, a), _e(.1, .1, .14, 0, .34, .45, b)], Vector3(0, .8, .52), Vector3.UP, 0.0, .6])
		"sheep":
			four.call(.2, .45, .32, .07, b)
			body.append(_e(.5, .46, .62, 0, .82, 0, a))
			for i in 9: body.append(_e(.24, .22, .24, cos(i * 2.4) * .36, .9 + sin(i * 1.7) * .22, -.45 + i * .11, a))
			body.append_array([_e(.17, .2, .24, 0, 1.02, -.7, b), _e(.2, .13, .16, 0, 1.2, -.62, a)])
			face.call(1.05, -.75, .2)
		"camel":
			four.call(.24, 1, .5, .09, a)
			body.append_array([_e(.36, .36, .78, 0, 1.2, 0, a), _e(.22, .3, .22, 0, 1.55, -.25, b), _e(.22, .3, .22, 0, 1.55, .3, b), _bone(Vector3(0, 1.2, -.65), Vector3(0, 1.2, -1.05), .16, .13, a), _bone(Vector3(0, 1.15, -1.05), Vector3(0, 1.75, -1.2), .13, .1, a), _e(.14, .14, .27, 0, 1.8, -1.35, a), _bone(Vector3(0, 1.3, .72), Vector3(0, .8, .85), .04, .03, b)])
			face.call(1.83, -1.3, .16)
		"giraffe":
			four.call(.2, 1.1, .36, .07, a)
			body.append_array([_e(.29, .32, .58, 0, 1.3, 0, a), _bone(Vector3(0, 1.4, -.4), Vector3(0, 2.75, -.95), .18, .09, a), _e(.12, .13, .27, 0, 2.8, -1.08, a), _bone(Vector3(0, 1.4, .52), Vector3(0, .85, .62), .03, .05, b)])
			for i in 12: body.append(_e(.09, .09, .06, (.24 if i % 2 else -.24), 1.2 + (i % 3) * .13, -.4 + i * .07, b))
			for i in 5: body.append(_e(.13 - i * .01, .08, .08, 0, 1.65 + i * .23, -.48 - i * .095, b))
			for s in [-1, 1]: body.append(_bone(Vector3(s * .06, 2.9, -.98), Vector3(s * .07, 3.08, -.95), .02, .035, b))
			face.call(2.82, -1.05, .15)
		"elephant":
			four.call(.36, .75, .48, .17, a)
			body.append_array([_e(.58, .56, .85, 0, 1.15, 0, a), _e(.36, .38, .36, 0, 1.4, -.95, a), _bone(Vector3(0, 1.3, .8), Vector3(0, .8, .95), .05, .03, a)])
			if sp.size() > 7:  # 角竜
				body.append_array([_e(.62, .55, .1, 0, 1.6, -.75, b), _bone(Vector3(0, 1.35, -1.25), Vector3(0, 1.6, -1.45), .08, .01, b), _bone(Vector3(0, 1.2, -1.1), Vector3(0, 1.1, -1.4), .2, .1, a)])
				for s in [-1, 1]: body.append(_bone(Vector3(s * .2, 1.65, -1.1), Vector3(s * .28, 2.0, -1.65), .07, .01, b))
			else:
				limbs.append([[_bone(Vector3.ZERO, Vector3(0, -.5, -.22), .14, .1, a), _bone(Vector3(0, -.5, -.22), Vector3(0, -.95, -.15), .1, .06, a)], Vector3(0, 1.35, -1.22), Vector3.RIGHT, 0.0, .25])
				for s in [-1, 1]:
					limbs.append([[_e(.34, .4, .05, s * .3, -.05, 0, a)], Vector3(s * .3, 1.45, -.85), Vector3.UP, 0.0, .3])
					body.append(_bone(Vector3(s * .18, 1.2, -1.2), Vector3(s * .22, 1.05, -1.6), .05, .015, b))
			face.call(1.42, -.98, .36)
		"hopper":
			for s in [-1, 1]:
				limbs.append([[_e(.13, .2, .24, 0, 0, 0, a), _e(.09, .06, .3, s * .02, -.27, -.1, b)], Vector3(s * .24, .33, .2), Vector3.RIGHT, 0.0, .5])
				body.append_array([_bone(Vector3(s * .1, 1.1, -.32), Vector3(s * .17, 1.75, -.2), .09, .05, a), _bone(Vector3(s * .1, 1.15, -.36), Vector3(s * .165, 1.65, -.25), .05, .03, b), _bone(Vector3(s * .13, .4, -.3), Vector3(s * .13, .02, -.38), .06, .05, a)])
			body.append_array([_e(.32, .36, .44, 0, .5, .05, a), _e(.25, .25, .27, 0, .95, -.35, a), _e(.12, .12, .12, 0, .5, .52, b), _e(.05, .04, .04, 0, .95, -.62, b)])
			face.call(.98, -.37, .26)
		"crane":
			for s in [-1, 1]: leg.call(s * .13, .7, 0.0, .04, 0.0 if s > 0 else PI, b)
			body.append_array([_e(.25, .28, .45, 0, .9, 0, a), _bone(Vector3(0, 1, -.3), Vector3(0, 1.5, -.42), .1, .07, a), _e(.13, .13, .16, 0, 1.58, -.46, a), _bone(Vector3(0, 1.57, -.58), Vector3(0, 1.53, -.85), .05, .01, b), _e(.09, .06, .11, 0, 1.71, -.45, b), _bone(Vector3(0, .95, .38), Vector3(0, .85, .7), .12, .04, a)])
			for s in [-1, 1]: body.append(_e(.05, .2, .36, s * .25, .93, .05, b))
			face.call(1.58, -.44, .15)
		"bird":
			body.append_array([_e(.18, .17, .45, 0, 0, 0, a), _e(.14, .14, .16, 0, .1, -.45, a), _bone(Vector3(0, .08, -.58), Vector3(0, .04, -.8), .05, .01, b), _e(.16, .03, .25, 0, 0, .55, b)])
			for s in [-1, 1]:
				limbs.append([[_e(.55, .03, .22, s * .5, 0, 0, a), _e(.38, .025, .13, s * 1.12, 0, .07, b)], Vector3(s * .1, .06, -.05), Vector3.BACK * s, 0.0, .75])
			face.call(.1, -.45, .14)
		"jelly":
			var g := Themes.glass(Color(Color(sp[2]), .5)); g.emission_energy_multiplier = .8
			body.append_array([_e(.6, .45, .6, 0, 0, 0, g), _e(.3, .22, .3, 0, .02, 0, Themes.mat(Color(sp[3]), 1.6))])
			var ten := Themes.mat(Color(sp[3]), .9)
			for i in 6:
				var q := i * TAU / 6
				limbs.append([[_bone(Vector3.ZERO, Vector3(0, -.8, 0), .04, .025, ten), _bone(Vector3(0, -.8, 0), Vector3(.08, -1.4, 0), .025, .005, ten)], Vector3(cos(q) * .34, -.2, sin(q) * .34), Vector3(-sin(q), 0, cos(q)), q, .3])
		"crab":
			body.append_array([_e(.55, .26, .42, 0, .48, 0, a), _e(.4, .16, .3, 0, .64, .02, b)])
			for s in [-1, 1]:
				body.append_array([_bone(Vector3(s * .14, .6, -.32), Vector3(s * .17, .85, -.4), .03, .03, a), _e(.07, .08, .07, s * .17, .88, -.4, eye), _bone(Vector3(s * .42, .48, -.25), Vector3(s * .55, .42, -.6), .07, .07, a), _e(.13, .1, .2, s * .5, .42, -.76, b)])
				for i in 3: limbs.append([[_bone(Vector3.ZERO, Vector3(s * .4, .14, 0), .05, .04, a), _bone(Vector3(s * .4, .14, 0), Vector3(s * .56, -.42, 0), .04, .015, b)], Vector3(s * .42, .43, -.12 + i * .18), Vector3.UP, i * 2.0 + (0.0 if s > 0 else PI), .35])
		"turtle":
			four.call(.38, .28, .36, .12, b)
			body.append_array([_e(.55, .42, .68, 0, .45, 0, a), _e(.6, .1, .74, 0, .36, 0, b), _bone(Vector3(0, .42, -.6), Vector3(0, .6, -.85), .12, .1, b), _e(.17, .16, .21, 0, .65, -.92, b), _bone(Vector3(0, .35, .65), Vector3(0, .22, .95), .08, .01, b)])
			for i in 7: body.append(_e(.13, .06, .14, sin(i * TAU / 6) * .3 if i else 0.0, .78 if i else .86, cos(i * TAU / 6) * .36 if i else 0.0, b))
			face.call(.67, -.92, .19)
		"fish", "dolphin", "whale":
			body.append_array([_e(.24, .3, .75, 0, 0, 0, a), _e(.2, .2, .62, 0, -.12, -.04, b), _bone(Vector3(0, .22, .05), Vector3(0, .52, .28), .13, .02, a)])
			if sp[1] == "dolphin": body.append(_bone(Vector3(0, -.02, -.65), Vector3(0, -.05, -.98), .1, .05, a))
			var up: bool = sp[1] == "fish"
			limbs.append([[_e(.1, .13, .3, 0, 0, .1, a), _e(.03 if up else .42, .36 if up else .03, .16, 0, 0, .42, b if up else a)], Vector3(0, 0, .6), Vector3.UP if up else Vector3.RIGHT, 0.0, .5])
			for s in [-1, 1]: body.append(_e(.26, .03, .11, s * .34, -.1, -.2, a))
			face.call(0.0, -.48, .27)
	var out := {"body": Planet.merge(body), "limbs": []}
	for l in limbs: out.limbs.append([Planet.merge(l[0]), l[1], l[2], l[3], l[4]])
	return out

# --- 出現 ---
func _spawn(p: Planet, me: Vector3) -> void:
	var key := table_key(p.d)
	var i: int = randi() % TABLE[key].size()
	var sp: Array = TABLE[key][i]
	var move: String = MOVE.get(sp[1], "walk")
	if list.filter(func(c): return c.i == i).size() > MAX / 3: return
	var up := me.normalized()
	var t := up.cross(Vector3(.3, .7, .64)).normalized().rotated(up, randf() * TAU)
	var at := (up + t * randf_range(28, 150) / p.R).normalized()
	for n in 1 if sp[4] > 3 else randi_range(1, 4):
		var dir: Vector3 = (at + Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1)) * (3 + 2 * sp[4]) / p.R).normalized()
		if not _ok(p, dir, move, sp[4]): continue
		if not models.has(sp[0]): models[sp[0]] = model(sp, key in ["crystal", "cyber", "machine"])
		var m: Dictionary = models[sp[0]]
		var root := Node3D.new()
		var mi := MeshInstance3D.new()
		mi.mesh = m.body; root.add_child(mi)
		var limbs := []
		for l in m.limbs:
			var ln := MeshInstance3D.new()
			ln.mesh = l[0]; ln.position = l[1]; root.add_child(ln)
			limbs.append(ln)
		p.add_child(root)
		var sc: float = (sp[4] if sp[4] > 1 else pow(sp[4], .6)) * randf_range(.85, 1.15)  # 小動物は見つけやすいよう少し大きめ
		list.append({"i": i, "sp": sp, "id": key + ":" + sp[0], "move": move, "root": root, "limbs": limbs, "model": m, "sc": sc, "pos": dir * p.R, "fwd": t, "want": t, "spd": 0.0, "goal": 0.0,
			"t": 0.0, "ph": randf() * TAU, "alt": randf_range(9, 30) if move == "fly" else randf_range(2.5, 9), "follow": 0.0})

static func _ok(p: Planet, dir: Vector3, move: String, size: float) -> bool:
	var h := p.height(dir)
	match move:
		"swim": return p.sea > -1e8 and p.d.type != "lava" and h < p.sea - 2.5 - size * 1.5
		"fly", "float": return not p.in_city(dir, 200)
	return h > p.sea + 1.2 and not p.in_city(dir, Planet.CITY_R + 5)

# --- 行動 --- me はプレイヤー(惑星ローカル)、loud は走行や宇宙船など驚かせる動き
func tick(p: Planet, me: Vector3, dt: float, loud: bool) -> void:
	if planet != p:
		clear(); planet = p
	wait -= dt
	if wait < 0 and list.size() < MAX:
		wait = .12
		_spawn(p, me)
	for c in list.duplicate():
		if c.has("ridden"): continue
		var dist: float = c.pos.distance_to(me)
		if dist > 260:
			c.root.queue_free(); list.erase(c); continue
		_move(p, c, me, dist, dt, loud)

func _move(p: Planet, c: Dictionary, me: Vector3, dist: float, dt: float, loud: bool) -> void:
	var up: Vector3 = c.pos.normalized()
	var to: Vector3 = (me - c.pos).slide(up)
	var temper: int = c.sp[5]
	var base: float = {"walk": 1.6, "hop": 2.4, "fly": 8.0, "float": .8, "swim": 3.5}[c.move] * sqrt(c.sc) + .4
	c.t -= dt; c.follow = maxf(0, c.follow - dt)
	if c.move in ["walk", "hop"] and c.follow <= 0 and ((temper == 0 and dist < 7) or (loud and temper < 2 and dist < 26)):
		c.want = -to.normalized() if to.length() > .1 else c.fwd
		c.goal = base * 4; c.t = 1.5   # 逃げる
	elif c.follow > 0 or (temper == 2 and dist < 16 and c.move != "fly"):
		if to.length() > .1: c.want = to.normalized()
		c.goal = base * (3.0 if dist > 9 else 1.2) if dist > 2.2 + c.sc * 1.3 else 0.0
	elif c.t < 0:
		c.t = randf_range(2, 7)
		c.want = c.fwd.rotated(up, randfn(0, 1) * 1.1)
		c.goal = base if c.move in ["fly", "swim", "float"] or randf() < .6 else 0.0
	c.spd = lerpf(c.spd, c.goal, 1 - exp(-3 * dt))
	var f: Vector3 = (c.fwd + c.want * dt * 3.5).slide(up)
	c.fwd = f.normalized() if f.length() > .05 else c.fwd.rotated(up, .3).slide(up).normalized()
	var dir: Vector3 = (c.pos + c.fwd * c.spd * dt).normalized()
	var called: bool = c.follow > 0 and c.move in AIR   # 呼ばれた鳥は街の上にも来る
	if not called and not _ok(p, (c.pos + c.fwd * (c.spd * dt + 1 + c.sc)).normalized(), c.move, c.sp[4]):  # 水辺・街・岸で引き返す
		c.want = c.fwd.rotated(up, 2.2); c.t = 1.5
		c.fwd = c.fwd.rotated(up, 2.5 * dt); c.spd *= .5
		dir = up
	c.ph += dt * (2.0 + c.spd * (2.6 / sqrt(c.sc)) if c.move != "fly" else 7.0 / sqrt(c.sc))
	var r := p.R; var lift := 0.0
	match c.move:
		"walk": r += p.height(dir)
		"hop": r += p.height(dir); lift = _hop(c)
		"fly", "float": r = lerpf(c.pos.length(), p.R + p.ground(dir) + (_low(c) + .3 if called and to.length() < 30 else c.alt + sin(c.ph * .2) * .6), 1 - exp(-1.5 * dt)) if c.t > -9 and c.has("up") else p.R + p.ground(dir) + c.alt
		"swim": r += p.sea + (sin(c.ph * .22) * 1.8 - .7 if c.sp[1] == "dolphin" else -.35 * c.sc + sin(c.ph * .1) * .3)
	c.up = true
	_pose(c, dir, r, lift, clampf(c.spd / base, .12, 1.3))

static func _hop(c: Dictionary) -> float: return absf(sin(c.ph * .5)) * .7 * c.sc * clampf(absf(c.spd), 0, 1)
static func _low(c: Dictionary) -> float: return c.sc * (1.5 if c.move == "float" else .45)   # 地面すれすれの高さ

func _pose(c: Dictionary, dir: Vector3, r: float, lift: float, go: float) -> void:
	c.pos = dir * r
	var fwd: Vector3 = c.fwd.slide(dir).normalized()
	var b := Basis.looking_at(fwd, dir)
	if c.sp[1] == "dolphin": b = b * Basis(Vector3.RIGHT, cos(c.ph * .22) * .5)
	b = b * Basis(Vector3.RIGHT, c.get("tilt", 0.0))
	c.root.transform = Transform3D(b.scaled_local(Vector3.ONE * c.sc), dir * (r + lift))
	if c.move == "fly": go = 1.0
	for i in c.limbs.size():
		var l: Array = c.model.limbs[i]
		c.limbs[i].basis = Basis(l[2], sin(c.ph + l[3]) * l[4] * go)

# 視線の先にいる未登録の生き物。call なら呼び寄せられる登録済みの空・海の生き物
func looked_at(me: Vector3, look: Vector3, book: Dictionary, call := false) -> Dictionary:
	var best := {}; var bs := .985
	for c in list:
		var to: Vector3 = c.pos + c.pos.normalized() * c.sc * .7 - me
		var need: float = 45.0 + c.sc * 10
		if call:
			if not book.has(c.id) or c.move in ["walk", "hop"] or c.follow > 0 or to.length() > need * 2: continue
		elif book.has(c.id) or to.length() > need: continue
		var s: float = to.normalized().dot(look) + minf(.05, c.sc * .5 / to.length())
		if s > bs: bs = s; best = c
	return best

# 手の届く生き物
func reach(me: Vector3) -> Dictionary:
	for c in list:
		if c.pos.distance_to(me) < 2.8 + c.sc * 1.4: return c
	return {}

# --- 騎乗 ---
func mount(c: Dictionary) -> Node3D:
	c.ridden = true
	c.sc = maxf(c.sc, {"fly": 2.0, "swim": 1.6}.get(c.move, 1.0))   # 小さな生き物は人を乗せられる大きさになる
	c.vy = 0.0; c.land = c.move not in AIR
	var n := MeshInstance3D.new()
	n.mesh = Themes.person("colony", 1)
	n.scale = Vector3.ONE / c.sc
	n.position.y = SEAT[c.sp[1]] - .9 / c.sc
	if c.move == "swim": n.position.z = -.3   # 背びれの前
	c.root.add_child(n)
	return n

static func _rideable(p: Planet, dir: Vector3, c: Dictionary) -> bool:
	if c.move in AIR: return true
	var h := p.height(dir)
	if c.move == "swim": return h < p.sea - 1 - c.sc * .5
	return h > p.sea + (.3 if p.d.type == "lava" else -.8 * minf(c.sc, 2))

# gas: 前後の入力(-1..1)。空の生き物は pitch の向きに昇り降りする
func ride(p: Planet, c: Dictionary, face: Vector3, pitch: float, gas: float, boost: bool, jump: bool, dt: float) -> void:
	var up: Vector3 = c.pos.normalized()
	var air: bool = c.move in AIR
	var base: float = {"walk": 9.0, "hop": 10.0, "fly": 20.0, "float": 9.0, "swim": 15.0}[c.move] * clampf(sqrt(c.sc), .9, 1.7)
	c.spd = lerpf(c.spd, base * (gas if gas > 0 else gas * .4) * (1.9 if boost else 1.0), 1 - exp(-2.5 * dt))
	var f: Vector3 = c.fwd.slide(up).normalized()
	c.fwd = f.rotated(up, f.signed_angle_to(face.slide(up), up) * (1 - exp(-5 * dt)))
	var dir: Vector3 = (c.pos + c.fwd * c.spd * (cos(pitch) if air else 1.0) * dt).normalized()
	if not _rideable(p, dir, c) and _rideable(p, up, c): dir = up; c.spd *= .5   # 深い水・岸で止まる
	var r: float = c.pos.length()
	var low: float = p.R + (p.ground(dir) + _low(c) if air else (p.sea - .2 * c.sc if c.move == "swim" else maxf(p.height(dir), p.sea - 2)))
	if air:
		c.vy = lerpf(c.vy, c.spd * sin(pitch) + (9.0 if jump else 0.0), 1 - exp(-4 * dt))
		r = clampf(r + c.vy * dt, low, low + 700)
		c.land = r - low < 5
	else:
		c.vy -= 15 * dt
		r += c.vy * dt
		if r <= low or (c.land and r - low < .9):
			r = low; c.land = true; c.vy = 0.0
			if jump: c.vy = 8.5; c.land = false; r += .01
		else: c.land = false
	c.tilt = lerpf(c.get("tilt", 0.0), pitch * .6 * clampf(c.spd / base, 0, 1) if air else clampf(c.vy * .05, -.5, .5), 1 - exp(-5 * dt))
	var safe := p.push_out(dir * r, .6 + .4 * c.sc)
	if safe != dir * r: c.spd *= .9; dir = safe.normalized(); r = safe.length()
	c.ph += dt * (2.0 + absf(c.spd) * (1.5 / sqrt(c.sc)) if c.move != "fly" else 7.0 / sqrt(c.sc))
	_pose(c, dir, r, _hop(c) if c.move == "hop" and c.land else 0.0, clampf(absf(c.spd) / base, .12, 1.3))
