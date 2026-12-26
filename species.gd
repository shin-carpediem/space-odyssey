class_name Species
# 生き物の種。世界観(または地形タイプ)ごとの表で決まる。
# [名前, 体型, 体色, 差し色, 大きさ, 性格, 図鑑の説明, (体型の変種)]
const TABLE := {
	"earth": [["シカ", "deer", "9a6a3c", "efe2cc", 1.0, 0, "物音に敏感。群れで森のへりを歩く。"], ["ノウサギ", "hopper", "a88d6c", "f2ebe0", .45, 0, "危険を感じると跳ねて逃げる。"], ["ゾウ", "elephant", "7f7d7a", "f3eee0", 2.1, 1, "陸でいちばん大きな動物。家族の絆が強い。"], ["キリン", "giraffe", "d9a552", "7a4a22", 1.9, 1, "長い首で高い木の葉を食べる。"],
		["イヌ", "quad", "c98f4f", "fff4e0", .6, 2, "人類最古の友だち。宇宙船にも興味津々。"], ["カモメ", "bird", "f4f4f4", "8c949c", .5, 1, "海風に乗ってどこまでも飛ぶ。"], ["イルカ", "dolphin", "6d8598", "dfe8ee", 1.2, 2, "波間を跳ねて遊ぶのが好き。"], ["クジラ", "whale", "3c4c5c", "c9d4da", 5.0, 1, "深い海で、何百キロも届く歌をうたう。"],
		["キツネ", "quad", "d2691e", "fff5e6", .55, 0, "夕暮れの草むらで、ねずみを狙って跳ぶ。"], ["ヒツジ", "sheep", "f2eee6", "3a3432", .8, 1, "丘の斜面で一日じゅう草をはむ。"], ["ツル", "crane", "f6f6f4", "c8281e", 1.0, 0, "湿地に立ち、ゆっくりと首をのばす。"], ["リクガメ", "turtle", "6f7a4a", "c9b98a", .8, 1, "百年生きる。急ぐ理由がない。"]],
	"future": [["ホログリフォン", "bird", "bdefff", "4fd0ff", 1.3, 1, "光子の羽をもつ、保護区生まれの人工種。"], ["クリーンキャット", "quad", "f0f4f8", "4fd0ff", .55, 2, "毛づくろいの代わりに自己洗浄する猫。"], ["浮遊クラゲ", "jelly", "bfe8ff", "5fd8ff", 1.0, 1, "街の空気をきれいにしている。"],
		["ガイドドッグ", "quad", "dfe6ee", "ff9a3a", .7, 2, "道に迷った旅人を、黙って案内してくれる。"], ["エアホッパー", "hopper", "cfe8ff", "4fd0ff", .5, 2, "反重力の脚で、ビルの谷間を跳ねまわる。"], ["ネオンフィッシュ", "fish", "9fe8ff", "ff7ad0", .7, 1, "運河を光の帯にして泳ぐ。"]],
	"cyber": [["ネオンドブネズミ", "hopper", "2a2438", "ff2aa8", .4, 0, "ケーブルをかじって光るようになった。"], ["電脳ガラス", "bird", "17171f", "20e8ff", .7, 0, "目に映ったものを記録しているという噂。"], ["六脚サイバークラブ", "crab", "34304a", "ff2aa8", .9, 1, "廃棄部品で殻を作る。"],
		["ホロネコ", "quad", "20203a", "20e8ff", .5, 2, "半分は映像。なでると少しだけ手がすり抜ける。"], ["データクラゲ", "jelly", "301848", "ff2aa8", .9, 1, "街の電波を食べて、ゆっくり明滅する。"]],
	"ancient": [["金角の聖鹿", "deer", "f3ead6", "f0b73a", 1.2, 1, "神殿の使いとされ、狩る者はいない。"], ["石背ガメ", "turtle", "8f8a72", "5e7a4c", 1.1, 1, "背中の苔は数百年もの。"], ["オリーブバト", "bird", "d6dcc6", "7d8f56", .4, 0, "祭りの日にいっせいに放たれる。"],
		["神殿ネコ", "quad", "d8c8a8", "8a6a3a", .5, 2, "柱の影で昼寝をするのが仕事。"], ["白ヒツジ", "sheep", "f5f0e2", "6a5a48", .8, 1, "丘の神殿まで、列になって登っていく。"]],
	"egypt": [["砂漠ラクダ", "camel", "c79a5a", "8a6234", 1.5, 1, "こぶに十日分の水をたくわえる。"], ["黄金スカラベ", "crab", "d9a326", "2a63b0", .6, 1, "太陽を転がす虫として崇められている。"], ["スナネコ", "quad", "e2c088", "a07a44", .5, 2, "砂の下のねずみを耳で探す。"], ["ハヤブサ", "bird", "6d5135", "f0dcae", .6, 0, "王の魂を空へ運ぶとされる。"],
		["聖なるトキ", "crane", "f8f4ea", "1a1a1a", .8, 1, "知恵の神の使い。川べりで物思いにふける。"], ["ナイルパーチ", "fish", "7a8a6a", "d8c070", .8, 1, "大河の主。王の食卓にものぼらない。"]],
	"wafu": [["霊狐", "quad", "f7f3ea", "d8402c", .75, 2, "鳥居を守る白いきつね。油揚げに弱い。"], ["タンチョウ", "crane", "fafafa", "c8281e", 1.0, 1, "雪の日に舞を見せる。"], ["ニシキゴイ", "fish", "f6f0e6", "e2512a", .7, 1, "滝をのぼると竜になるという。"], ["桜チョウ", "bird", "ffb3cb", "ff7fa6", .3, 1, "花びらと見分けがつかない。"],
		["タヌキ", "quad", "6a5a48", "2a2420", .55, 2, "月夜に腹つづみを打つ。"], ["奈良ジカ", "deer", "b8824a", "f4ead8", 1.0, 2, "せんべいをねだって、おじぎをする。"], ["雪ウサギ", "hopper", "fafafa", "ffb8c8", .45, 0, "南天の実のような赤い目。"]],
	"medieval": [["駿馬", "deer", "6f4527", "2d1a10", 1.3, 1, "騎士たちの相棒。風のように走る。", "horse"], ["ヒツジ", "sheep", "f3efe4", "3a3230", .8, 1, "毛がふくらみすぎて、たまに転がる。"], ["ニワトリ", "crane", "f6efe2", "cf2a20", .45, 0, "城の誰よりも早起き。"], ["子竜", "bird", "8f2a22", "e2b04a", 1.2, 2, "まだ火は吹けず、煙だけ出る。"],
		["猟犬", "quad", "8a6a4a", "f0e0c8", .7, 2, "城の門番より先に、客に気づく。"], ["森ウサギ", "hopper", "9a8468", "f2ebe0", .45, 0, "畑のにんじんを、夜のうちに数本だけ。"], ["牡鹿", "deer", "7a5230", "e8dcc0", 1.2, 0, "王の森の主。角は一年ごとに生えかわる。"]],
	"steam": [["真鍮ヤモリ", "turtle", "b9823a", "4a3322", .6, 1, "配管のぬくもりが大好き。"], ["ススウサギ", "hopper", "3a3431", "d08a3a", .5, 0, "煙突のすすで真っ黒。洗うと白い。"], ["歯車バト", "bird", "8f8378", "d9a54a", .5, 1, "体内時計が本物の時計。"],
		["蒸気ネコ", "quad", "4a4038", "d08a3a", .5, 2, "ボイラーの上がお気に入りの寝床。"], ["ブリキガニ", "crab", "9a7a48", "5a4030", .8, 1, "関節に油をさすと、機嫌よく横歩きする。"]],
	"ruins": [["三つ目シカ", "deer", "6b6350", "b7d058", 1.1, 0, "人のいない街で静かに増えた。"], ["野良イヌ", "quad", "5a5046", "a08c70", .7, 2, "帰らない主人を、今も待っている。"], ["鉄喰いガニ", "crab", "8a4a2c", "3c3a36", 1.0, 1, "さびた車をゆっくり食べて土に還す。"],
		["灰カラス", "bird", "2a2a2e", "8a8a90", .6, 0, "崩れた塔のてっぺんで、街を見張っている。"], ["ツタガメ", "turtle", "5a6a48", "8aa060", 1.2, 1, "甲羅に、かつての街路樹が根づいた。"], ["瓦礫ウサギ", "hopper", "8a8078", "c8c0b0", .5, 0, "コンクリートの隙間に巣をつくる。"]],
	"candy": [["わたあめヒツジ", "sheep", "ffd3e6", "8a4f34", .9, 2, "雨にぬれると小さくなってしまう。"], ["グミベア", "quad", "ff5570", "ffd34a", .8, 2, "弾力がある。かむと怒る。"], ["チョコイルカ", "dolphin", "5a3220", "fff0d8", 1.1, 2, "チョコの海で育つ。暑い日は苦手。"], ["キャンディバード", "bird", "7fe3d0", "ff7fb0", .5, 1, "鳴き声はミントの香り。"],
		["マシュマロウサギ", "hopper", "fff4f8", "ffb0d0", .5, 2, "焚き火に近づくと、ふくらむ。"], ["プリンガメ", "turtle", "f0c060", "7a4a20", .9, 1, "歩くたびに、甲羅がぷるんと揺れる。"], ["ゼリークラゲ", "jelly", "b0f0c0", "ff90c0", .9, 1, "日なたでは透きとおり、日かげでは固まる。"]],
	"machine": [["掃除機アルマジロ", "turtle", "8a9099", "ff8a20", .7, 1, "塵を求めて歩きつづける。"], ["溶接グモ", "crab", "4a4f58", "ff8a20", 1.1, 0, "壊れた仲間を見つけると直す。"], ["ドローンバード", "bird", "b8bec6", "ff6a10", .7, 1, "羽ばたく必要はないが、気分で羽ばたく。"], ["四足運搬機", "quad", "6f757e", "ffb040", 1.4, 2, "荷物がないと、少しさびしそう。"],
		["歯車ガニ", "crab", "7a7068", "ffb040", .8, 1, "かみ合う相手を探して、横に歩きつづける。"], ["バネウサギ", "hopper", "9aa0a8", "ff8a20", .5, 2, "一度はずむと、なかなか止まれない。"]],
	"crystal": [["晶角獣", "deer", "a8a4ff", "ff9af0", 1.2, 0, "角が共鳴して歌をうたう。"], ["光クラゲ", "jelly", "c9a8ff", "8ff0ff", 1.3, 1, "星の光をたべて、夜に吐き出す。"], ["プリズムガニ", "crab", "8fe0ff", "ff9af0", .7, 1, "殻を通った光は虹になる。"],
		["宝石ウサギ", "hopper", "c8f0ff", "ff9af0", .5, 2, "跳ねるたびに、澄んだ音が鳴る。"], ["結晶ドリ", "bird", "d0c8ff", "8ff0ff", .6, 1, "羽ばたきが、光の粉をまく。"], ["水晶ガメ", "turtle", "9ad8f0", "c9a8ff", 1.1, 1, "甲羅の中に、小さな虹を飼っている。"]],
	"fungus": [["カサウサギ", "hopper", "e9dcc0", "d0382a", .55, 2, "頭のきのこは仲良くなるとくれる。"], ["胞子クラゲ", "jelly", "b8ffd0", "58e0a0", .8, 1, "ふわふわ漂って森を広げる。"], ["コケガメ", "turtle", "5d8a4a", "a8c86a", 1.3, 1, "背中が小さな森になっている。"],
		["胞子ジカ", "deer", "c8b890", "d0382a", 1.0, 1, "角に生えたきのこは、季節ごとに色が変わる。"], ["キノコガニ", "crab", "d8c8a0", "b03a2a", .7, 1, "傘をかぶって、雨の日だけ出歩く。"], ["ホタルドリ", "bird", "6a7a4a", "d8ff80", .4, 1, "夜の森で、道しるべのように光る。"]],
	"primeval": [["トリケラトプス", "elephant", "7a7a48", "e8dcb8", 1.6, 1, "三本角の草食恐竜。子どもを輪になって守る。", "tri"], ["コンピー", "crane", "6f9a3c", "d8c860", .6, 2, "小さくて好奇心のかたまり。"], ["首長ドリ", "bird", "8a5a3a", "e0b070", 1.4, 0, "翼を広げると小屋より大きい。"], ["古代魚", "fish", "4a6a5a", "c8b060", 1.4, 1, "何億年も姿が変わっていない。"],
		["ブロントサウルス", "giraffe", "6a7a5a", "c8c090", 2.4, 1, "木のてっぺんの葉を、雲のような高さで食べる。"], ["ヨロイ竜", "turtle", "7a6a4a", "c8b070", 1.5, 1, "背中の鎧は、どんな牙も通さない。"], ["ラプトル", "crane", "8a5a3a", "e0c070", 1.0, 0, "群れで走る。目が合うと首をかしげる。"]],
	"colony": [["月ウサギ", "hopper", "f4f4f6", "ffb8c8", .6, 2, "本当にいた。餅はつかない。"], ["クレーターガニ", "crab", "a8a6a2", "5a5a60", .8, 0, "岩のふりをして何日も動かない。"],
		["ドームネコ", "quad", "e8e8ec", "8ab0ff", .5, 2, "低重力で、天井まで跳ぶ。"], ["荷運びガメ", "turtle", "b0b0b4", "ffcc50", .9, 1, "基地の資材を、文句も言わずに運ぶ。"]],
	"terra": [["草原ラマ", "deer", "c9b48a", "6a4f36", 1.1, 0, "見慣れない生き物には首をかしげる。"], ["マルミミ", "hopper", "8fae7a", "e8f0c8", .5, 2, "耳で体温を調節する。"], ["アオツバメ", "bird", "3f6fc0", "e8eef8", .4, 0, "大陸をひとっ飛びで渡る。"], ["ヒレナガ", "fish", "4f8fb0", "f0d060", .9, 1, "長いひれは求愛のしるし。"],
		["モリジカ", "deer", "8a6a48", "e8dcc0", 1.0, 0, "木もれ日の模様を背中にまとう。"], ["ワタヒツジ", "sheep", "e8e4d8", "5a5048", .8, 1, "風が吹くと、綿毛が少し飛んでいく。"], ["ナガアシドリ", "crane", "d8d0c0", "c06040", .9, 0, "浅瀬を、音もなく歩く。"], ["オオクジラ", "whale", "4a5a6a", "c8d0d8", 4.5, 1, "名もない海の、いちばん古い住人。"]],
	"desert": [["ソリコブ", "camel", "b07a48", "6a3f24", 1.5, 1, "砂丘を腹ですべって下りる。"], ["スナモグリガニ", "crab", "d8a868", "8a4f2c", .7, 0, "振動を感じると砂にもぐる。"], ["ネツドリ", "bird", "c85a34", "f0c060", .8, 1, "上昇気流だけで一生飛びつづける。"],
		["スナトビ", "hopper", "d8b078", "8a6038", .5, 0, "熱い砂に触れる時間を、跳ねて減らす。"], ["イワガメ", "turtle", "a08860", "6a5038", 1.0, 1, "岩かげで昼をやりすごし、夜に歩く。"]],
	"ice": [["ユキゾウ", "elephant", "dfe8f0", "9ab0c8", 1.7, 1, "長い毛の下は、とても温かい。"], ["コオリペンギン", "crane", "2a3444", "f4f8fc", .6, 2, "一列に並ばないと落ち着かない。"], ["オーロラフィッシュ", "fish", "7fe0d8", "b89aff", 1.0, 1, "氷の下で群れがゆらめく。"],
		["ユキウサギ", "hopper", "f8fafc", "c8d8e8", .5, 0, "雪原では、影だけが跳ねて見える。"], ["シロギツネ", "quad", "f4f6f8", "a8b8c8", .6, 2, "雪の下の物音へ、頭から飛びこむ。"], ["コオリクジラ", "whale", "b8d0e0", "f0f8ff", 4.0, 1, "氷山のあいだを、ゆっくりと回遊する。"]],
	"lava": [["ヨウガンガメ", "turtle", "3a2a26", "ff6a1a", 1.6, 1, "甲羅の割れ目から熱を逃がす。"], ["ヒノコドリ", "bird", "e0481a", "ffd040", .7, 0, "火口の熱で卵をあたためる。"], ["スミハネ", "hopper", "2a2424", "ff8a30", .6, 0, "跳ねるたびに火花が散る。"],
		["マグマガニ", "crab", "4a2a22", "ff5a10", .9, 1, "溶岩のふちで、甲羅をあたためる。"], ["ヒトカゲ", "turtle", "5a2a1a", "ffa030", .8, 2, "しっぽの先が、いつも小さく燃えている。"]],
	"barren": [["イワコロガシ", "crab", "8a8682", "4a4846", .9, 1, "小石を並べて巣を飾る。"], ["ホシミミ", "hopper", "b8b4c0", "8fd0ff", .55, 2, "大きな耳で星の電波を聴く。"],
		["イシガメ", "turtle", "7a7672", "b0aca8", .9, 1, "動かなければ、岩と見分けがつかない。"], ["ホシクラゲ", "jelly", "c8d0e8", "8fd0ff", .9, 1, "薄い大気を、星明かりだけで漂う。"]],
	"exotic": [["ニジイロジカ", "deer", "e08ad0", "80f0d0", 1.1, 0, "見る角度で色が変わる。"], ["ユメクラゲ", "jelly", "ffc0f0", "a0a0ff", 1.2, 1, "近くで眠ると、海の夢を見る。"], ["タマゴリュウ", "turtle", "70c8b0", "ffe070", .9, 2, "殻を脱ぐのがもったいない。"], ["ソラウオ", "fish", "a080f0", "ffd070", .9, 1, "ときどき海から空へ出てしまう。"],
		["ハナウサギ", "hopper", "ffb0e0", "80f0d0", .5, 2, "耳の先に、小さな花が咲く。"], ["ニジドリ", "bird", "80e0ff", "ff90d0", .6, 1, "飛んだあとに、淡い虹が残る。"], ["ユメヒツジ", "sheep", "e0c8ff", "8080d0", .8, 2, "数えているうちに、こちらが眠くなる。"]]}
enum { TIMID, CALM, FRIENDLY }   # 性格: 臆病 / のんびり / 人なつこい
# 体型ごとの動き方。書いていないものは walk
const MOVE := {"bird": "fly", "jelly": "float", "fish": "swim", "dolphin": "swim", "whale": "swim", "hopper": "hop"}
# 騎乗時の座面の高さ(大きさ1のとき)
const SEAT := {"deer": 1.25, "quad": .93, "sheep": 1.25, "camel": 1.5, "giraffe": 1.6, "elephant": 1.69, "hopper": .84, "crane": 1.16, "turtle": .86, "crab": .79, "bird": .16, "jelly": .44, "fish": .29, "dolphin": .29, "whale": .29}

class Limb:                  # 付け根を中心に振れる手足や翼
	var mesh: Mesh
	var joint: Vector3; var axis: Vector3
	var phase: float; var swing: float

static var _known := {}      # 生息地 -> Array[Species]
var home: String; var name: String; var plan: String; var variant := ""
var skin: String; var accent: String
var size: float; var temper: int; var note: String
var move: String             # walk / hop / fly / float / swim
var id: String               # 図鑑とセーブデータの鍵
var body: ArrayMesh          # sculpt() で作る
var limbs: Array[Limb] = []

func _init(habitat: String, row: Array) -> void:
	home = habitat; name = row[0]; plan = row[1]; skin = row[2]; accent = row[3]
	size = row[4]; temper = row[5]; note = row[6]
	if row.size() > 7: variant = row[7]
	move = MOVE.get(plan, "walk"); id = home + ":" + name

static func of(habitat: String) -> Array:
	if not _known.has(habitat): _known[habitat] = TABLE[habitat].map(func(row): return Species.new(habitat, row))
	return _known[habitat]

static func total() -> int:
	var n := 0
	for k in TABLE: n += TABLE[k].size()
	return n

func flies() -> bool: return move in ["fly", "float"]
func seat() -> float: return SEAT[plan]

# 野生でいられる場所か
func lives_at(p: Planet, dir: Vector3) -> bool:
	if flies(): return not p.in_city(dir, 200)
	var h := p.height(dir)
	if move == "swim": return p.body.has_sea() and p.body.type != "lava" and h < p.sea - 2.5 - size * 1.5
	return h > p.sea + 1.2 and not p.in_city(dir, City.RADIUS + 5)

# --- 体の組み立て(正面は -Z、足元が y=0、大きさ1で体高およそ1.5m) ---
func sculpt() -> void:
	if body: return
	var glow := home in ["crystal", "cyber", "machine"]
	var a := Themes.mat(Color(skin), .35 if glow else 0.0, 0, .9, 5); var b := Themes.mat(Color(accent), 1.2 if glow else 0.0, 0, .9, 5)
	var eye := Themes.mat(Color(.03, .03, .04), 0, 0, .2)
	var parts := []; var joints := []
	# joints: [部品, 付け根, 回転軸, 位相, 振れ幅]
	var leg := func(x: float, y: float, z: float, r: float, ph: float, m: Material) -> void:
		joints.append([[Shape.bone(Vector3.ZERO, Vector3(0, -y, 0), r, r * .7, m), Shape.blob(r, r * .5, r * 1.4, 0, -y + r * .4, -r * .4, b)], Vector3(x, y, z), Vector3.RIGHT, ph, .55])
	var face := func(y: float, z: float, r: float) -> void:
		for s in [-1, 1]: parts.append(Shape.blob(r * .16, r * .2, r * .16, s * r * .72, y + r * .25, z - r * .62, eye))
	var four := func(w: float, h: float, l: float, r: float, m: Material) -> void:
		for s in [-1, 1]:
			leg.call(s * w, h, -l, r, 0.0 if s > 0 else PI, m); leg.call(s * w, h, l, r, PI if s > 0 else 0.0, m)
	match plan:
		"deer":
			four.call(.2, .8, .42, .07, a)
			parts.append_array([Shape.blob(.28, .3, .68, 0, .98, 0, a), Shape.blob(.2, .2, .5, 0, .85, 0, b), Shape.bone(Vector3(0, 1.1, -.5), Vector3(0, 1.62, -.82), .15, .1, a), Shape.blob(.13, .14, .25, 0, 1.68, -.95, a), Shape.bone(Vector3(0, 1.1, .62), Vector3(0, .95 if variant == "" else .6, .8), .07, .04, b)])
			face.call(1.7, -.92, .15)
			for s in [-1, 1]:
				parts.append(Shape.bone(Vector3(s * .08, 1.76, -.82), Vector3(s * .16, 1.92, -.78), .04, .02, a))
				if variant == "": parts.append_array([Shape.bone(Vector3(s * .06, 1.8, -.85), Vector3(s * .28, 2.2, -.75), .03, .02, b), Shape.bone(Vector3(s * .17, 2, -.8), Vector3(s * .16, 2.25, -.98), .02, .01, b), Shape.bone(Vector3(s * .28, 2.2, -.75), Vector3(s * .22, 2.42, -.85), .02, .01, b)])
			if variant != "": parts.append(Shape.bone(Vector3(0, 1.25, -.45), Vector3(0, 1.8, -.76), .1, .06, b))
		"quad":
			four.call(.22, .5, .38, .09, a)
			parts.append_array([Shape.blob(.27, .27, .6, 0, .68, 0, a), Shape.blob(.2, .18, .4, 0, .58, -.12, b), Shape.blob(.24, .23, .25, 0, .98, -.62, a), Shape.blob(.11, .09, .15, 0, .92, -.86, b), Shape.blob(.04, .03, .03, 0, .95, -1, eye)])
			face.call(1.0, -.62, .25)
			for s in [-1, 1]: parts.append(Shape.bone(Vector3(s * .14, 1.13, -.58), Vector3(s * .19, 1.38, -.55), .08, .01, a))
			joints.append([[Shape.bone(Vector3.ZERO, Vector3(0, .3, .4), .07, .1, a), Shape.blob(.1, .1, .14, 0, .34, .45, b)], Vector3(0, .8, .52), Vector3.UP, 0.0, .6])
		"sheep":
			four.call(.2, .45, .32, .07, b)
			parts.append(Shape.blob(.5, .46, .62, 0, .82, 0, a))
			for i in 9: parts.append(Shape.blob(.24, .22, .24, cos(i * 2.4) * .36, .9 + sin(i * 1.7) * .22, -.45 + i * .11, a))
			parts.append_array([Shape.blob(.17, .2, .24, 0, 1.02, -.7, b), Shape.blob(.2, .13, .16, 0, 1.2, -.62, a)])
			face.call(1.05, -.75, .2)
		"camel":
			four.call(.24, 1, .5, .09, a)
			parts.append_array([Shape.blob(.36, .36, .78, 0, 1.2, 0, a), Shape.blob(.22, .3, .22, 0, 1.55, -.25, b), Shape.blob(.22, .3, .22, 0, 1.55, .3, b), Shape.bone(Vector3(0, 1.2, -.65), Vector3(0, 1.2, -1.05), .16, .13, a), Shape.bone(Vector3(0, 1.15, -1.05), Vector3(0, 1.75, -1.2), .13, .1, a), Shape.blob(.14, .14, .27, 0, 1.8, -1.35, a), Shape.bone(Vector3(0, 1.3, .72), Vector3(0, .8, .85), .04, .03, b)])
			face.call(1.83, -1.3, .16)
		"giraffe":
			four.call(.2, 1.1, .36, .07, a)
			parts.append_array([Shape.blob(.29, .32, .58, 0, 1.3, 0, a), Shape.bone(Vector3(0, 1.4, -.4), Vector3(0, 2.75, -.95), .18, .09, a), Shape.blob(.12, .13, .27, 0, 2.8, -1.08, a), Shape.bone(Vector3(0, 1.4, .52), Vector3(0, .85, .62), .03, .05, b)])
			for i in 12: parts.append(Shape.blob(.09, .09, .06, (.24 if i % 2 else -.24), 1.2 + (i % 3) * .13, -.4 + i * .07, b))
			for i in 5: parts.append(Shape.blob(.13 - i * .01, .08, .08, 0, 1.65 + i * .23, -.48 - i * .095, b))
			for s in [-1, 1]: parts.append(Shape.bone(Vector3(s * .06, 2.9, -.98), Vector3(s * .07, 3.08, -.95), .02, .035, b))
			face.call(2.82, -1.05, .15)
		"elephant":
			four.call(.36, .75, .48, .17, a)
			parts.append_array([Shape.blob(.58, .56, .85, 0, 1.15, 0, a), Shape.blob(.36, .38, .36, 0, 1.4, -.95, a), Shape.bone(Vector3(0, 1.3, .8), Vector3(0, .8, .95), .05, .03, a)])
			if variant != "":  # 角竜
				parts.append_array([Shape.blob(.62, .55, .1, 0, 1.6, -.75, b), Shape.bone(Vector3(0, 1.35, -1.25), Vector3(0, 1.6, -1.45), .08, .01, b), Shape.bone(Vector3(0, 1.2, -1.1), Vector3(0, 1.1, -1.4), .2, .1, a)])
				for s in [-1, 1]: parts.append(Shape.bone(Vector3(s * .2, 1.65, -1.1), Vector3(s * .28, 2.0, -1.65), .07, .01, b))
			else:
				joints.append([[Shape.bone(Vector3.ZERO, Vector3(0, -.5, -.22), .14, .1, a), Shape.bone(Vector3(0, -.5, -.22), Vector3(0, -.95, -.15), .1, .06, a)], Vector3(0, 1.35, -1.22), Vector3.RIGHT, 0.0, .25])
				for s in [-1, 1]:
					joints.append([[Shape.blob(.34, .4, .05, s * .3, -.05, 0, a)], Vector3(s * .3, 1.45, -.85), Vector3.UP, 0.0, .3])
					parts.append(Shape.bone(Vector3(s * .18, 1.2, -1.2), Vector3(s * .22, 1.05, -1.6), .05, .015, b))
			face.call(1.42, -.98, .36)
		"hopper":
			for s in [-1, 1]:
				joints.append([[Shape.blob(.13, .2, .24, 0, 0, 0, a), Shape.blob(.09, .06, .3, s * .02, -.27, -.1, b)], Vector3(s * .24, .33, .2), Vector3.RIGHT, 0.0, .5])
				parts.append_array([Shape.bone(Vector3(s * .1, 1.1, -.32), Vector3(s * .17, 1.75, -.2), .09, .05, a), Shape.bone(Vector3(s * .1, 1.15, -.36), Vector3(s * .165, 1.65, -.25), .05, .03, b), Shape.bone(Vector3(s * .13, .4, -.3), Vector3(s * .13, .02, -.38), .06, .05, a)])
			parts.append_array([Shape.blob(.32, .36, .44, 0, .5, .05, a), Shape.blob(.25, .25, .27, 0, .95, -.35, a), Shape.blob(.12, .12, .12, 0, .5, .52, b), Shape.blob(.05, .04, .04, 0, .95, -.62, b)])
			face.call(.98, -.37, .26)
		"crane":
			for s in [-1, 1]: leg.call(s * .13, .7, 0.0, .04, 0.0 if s > 0 else PI, b)
			parts.append_array([Shape.blob(.25, .28, .45, 0, .9, 0, a), Shape.bone(Vector3(0, 1, -.3), Vector3(0, 1.5, -.42), .1, .07, a), Shape.blob(.13, .13, .16, 0, 1.58, -.46, a), Shape.bone(Vector3(0, 1.57, -.58), Vector3(0, 1.53, -.85), .05, .01, b), Shape.blob(.09, .06, .11, 0, 1.71, -.45, b), Shape.bone(Vector3(0, .95, .38), Vector3(0, .85, .7), .12, .04, a)])
			for s in [-1, 1]: parts.append(Shape.blob(.05, .2, .36, s * .25, .93, .05, b))
			face.call(1.58, -.44, .15)
		"bird":
			parts.append_array([Shape.blob(.18, .17, .45, 0, 0, 0, a), Shape.blob(.14, .14, .16, 0, .1, -.45, a), Shape.bone(Vector3(0, .08, -.58), Vector3(0, .04, -.8), .05, .01, b), Shape.blob(.16, .03, .25, 0, 0, .55, b)])
			for s in [-1, 1]:
				joints.append([[Shape.blob(.55, .03, .22, s * .5, 0, 0, a), Shape.blob(.38, .025, .13, s * 1.12, 0, .07, b)], Vector3(s * .1, .06, -.05), Vector3.BACK * s, 0.0, .75])
			face.call(.1, -.45, .14)
		"jelly":
			var g := Themes.glass(Color(Color(skin), .5)); g.emission_energy_multiplier = .8
			parts.append_array([Shape.blob(.6, .45, .6, 0, 0, 0, g), Shape.blob(.3, .22, .3, 0, .02, 0, Themes.mat(Color(accent), 1.6))])
			var ten := Themes.mat(Color(accent), .9)
			for i in 6:
				var q := i * TAU / 6
				joints.append([[Shape.bone(Vector3.ZERO, Vector3(0, -.8, 0), .04, .025, ten), Shape.bone(Vector3(0, -.8, 0), Vector3(.08, -1.4, 0), .025, .005, ten)], Vector3(cos(q) * .34, -.2, sin(q) * .34), Vector3(-sin(q), 0, cos(q)), q, .3])
		"crab":
			parts.append_array([Shape.blob(.55, .26, .42, 0, .48, 0, a), Shape.blob(.4, .16, .3, 0, .64, .02, b)])
			for s in [-1, 1]:
				parts.append_array([Shape.bone(Vector3(s * .14, .6, -.32), Vector3(s * .17, .85, -.4), .03, .03, a), Shape.blob(.07, .08, .07, s * .17, .88, -.4, eye), Shape.bone(Vector3(s * .42, .48, -.25), Vector3(s * .55, .42, -.6), .07, .07, a), Shape.blob(.13, .1, .2, s * .5, .42, -.76, b)])
				for i in 3: joints.append([[Shape.bone(Vector3.ZERO, Vector3(s * .4, .14, 0), .05, .04, a), Shape.bone(Vector3(s * .4, .14, 0), Vector3(s * .56, -.42, 0), .04, .015, b)], Vector3(s * .42, .43, -.12 + i * .18), Vector3.UP, i * 2.0 + (0.0 if s > 0 else PI), .35])
		"turtle":
			four.call(.38, .28, .36, .12, b)
			parts.append_array([Shape.blob(.55, .42, .68, 0, .45, 0, a), Shape.blob(.6, .1, .74, 0, .36, 0, b), Shape.bone(Vector3(0, .42, -.6), Vector3(0, .6, -.85), .12, .1, b), Shape.blob(.17, .16, .21, 0, .65, -.92, b), Shape.bone(Vector3(0, .35, .65), Vector3(0, .22, .95), .08, .01, b)])
			for i in 7: parts.append(Shape.blob(.13, .06, .14, sin(i * TAU / 6) * .3 if i else 0.0, .78 if i else .86, cos(i * TAU / 6) * .36 if i else 0.0, b))
			face.call(.67, -.92, .19)
		"fish", "dolphin", "whale":
			parts.append_array([Shape.blob(.24, .3, .75, 0, 0, 0, a), Shape.blob(.2, .2, .62, 0, -.12, -.04, b), Shape.bone(Vector3(0, .22, .05), Vector3(0, .52, .28), .13, .02, a)])
			if plan == "dolphin": parts.append(Shape.bone(Vector3(0, -.02, -.65), Vector3(0, -.05, -.98), .1, .05, a))
			var up: bool = plan == "fish"
			joints.append([[Shape.blob(.1, .13, .3, 0, 0, .1, a), Shape.blob(.03 if up else .42, .36 if up else .03, .16, 0, 0, .42, b if up else a)], Vector3(0, 0, .6), Vector3.UP if up else Vector3.RIGHT, 0.0, .5])
			for s in [-1, 1]: parts.append(Shape.blob(.26, .03, .11, s * .34, -.1, -.2, a))
			face.call(0.0, -.48, .27)
	body = Shape.merge(parts)
	for l in joints:
		var o := Limb.new()
		o.mesh = Shape.merge(l[0]); o.joint = l[1]; o.axis = l[2]; o.phase = l[3]; o.swing = l[4]
		limbs.append(o)
