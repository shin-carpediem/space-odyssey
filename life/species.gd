class_name Species
# 生き物の種。世界観(または地形タイプ)ごとの表で決まる。
# [名前, 体型, 体色, 差し色, 大きさ, 性格, ひとこと, (体型の変種)]
const TABLE := {
	"earth": [["シカ", "deer", "9a6a3c", "efe2cc", 1.0, 0, "物音に敏感。群れで森のへりを歩く。"], ["ノウサギ", "hopper", "a88d6c", "f2ebe0", .45, 0, "危険を感じると跳ねて逃げる。"], ["ゾウ", "elephant", "7f7d7a", "f3eee0", 2.1, 1, "陸でいちばん大きな動物。家族の絆が強い。"],
		["キリン", "giraffe", "d9a552", "7a4a22", 1.9, 1, "長い首で高い木の葉を食べる。"], ["イヌ", "quad", "c98f4f", "fff4e0", .6, 2, "人類最古の友だち。宇宙船にも興味津々。"], ["カモメ", "bird", "f4f4f4", "8c949c", .5, 1, "海風に乗ってどこまでも飛ぶ。"],
		["イルカ", "dolphin", "6d8598", "dfe8ee", 1.2, 2, "波間を跳ねて遊ぶのが好き。"], ["クジラ", "whale", "3c4c5c", "c9d4da", 5.0, 1, "深い海で、何百キロも届く歌をうたう。"], ["ヒツジ", "sheep", "f2eee6", "3a3432", .8, 1, "丘の斜面で一日じゅう草をはむ。"],
		["ツル", "crane", "f6f6f4", "c8281e", 1.0, 0, "湿地に立ち、ゆっくりと首をのばす。"], ["リクガメ", "turtle", "6f7a4a", "c9b98a", .8, 1, "百年生きる。急ぐ理由がない。"], ["ウマ", "deer", "7a4a2a", "1e1410", 1.3, 1, "草原を風のように駆ける。たてがみが誇り。", "horse"],
		["ラクダ", "camel", "c8a060", "8a6a3a", 1.5, 1, "砂漠の舟。まつ毛が長い。"], ["クマ", "quad", "5a3d28", "c8a070", 1.3, 1, "川で魚を待つ。冬は穴で眠る。", "bear"]],
	"future": [["ホログリフォン", "bird", "bdefff", "4fd0ff", 1.3, 1, "光子の羽をもつ、保護区生まれの人工種。"], ["クリーンキャット", "quad", "f0f4f8", "4fd0ff", .55, 2, "毛づくろいの代わりに自己洗浄する猫。"], ["浮遊クラゲ", "jelly", "bfe8ff", "5fd8ff", 1.0, 1, "街の空気をきれいにしている。"],
		["エアホッパー", "hopper", "cfe8ff", "4fd0ff", .5, 2, "反重力の脚で、ビルの谷間を跳ねまわる。"], ["ネオンフィッシュ", "fish", "9fe8ff", "ff7ad0", .7, 1, "運河を光の帯にして泳ぐ。"]],
	"cyber": [["ネオンドブネズミ", "hopper", "2a2438", "ff2aa8", .4, 0, "ケーブルをかじって光るようになった。"], ["電脳ガラス", "bird", "17171f", "20e8ff", .7, 0, "目に映ったものを記録しているという噂。"], ["六脚サイバークラブ", "crab", "34304a", "ff2aa8", .9, 1, "廃棄部品で殻を作る。"],
		["ホロネコ", "quad", "20203a", "20e8ff", .5, 2, "半分は映像。なでると少しだけ手がすり抜ける。"], ["データクラゲ", "jelly", "301848", "ff2aa8", .9, 1, "街の電波を食べて、ゆっくり明滅する。"]],
	"ancient": [["金角の聖鹿", "deer", "f3ead6", "f0b73a", 1.2, 1, "神殿の使いとされ、狩る者はいない。"], ["石背ガメ", "turtle", "8f8a72", "5e7a4c", 1.1, 1, "背中の苔は数百年もの。"], ["オリーブバト", "bird", "d6dcc6", "7d8f56", .4, 0, "祭りの日にいっせいに放たれる。"],
		["神殿ネコ", "quad", "d8c8a8", "8a6a3a", .5, 2, "柱の影で昼寝をするのが仕事。"], ["白ヒツジ", "sheep", "f5f0e2", "6a5a48", .8, 1, "丘の神殿まで、列になって登っていく。"]],
	"wafu": [["霊狐", "quad", "f7f3ea", "d8402c", .75, 2, "鳥居を守る白いきつね。油揚げに弱い。"], ["タンチョウ", "crane", "fafafa", "c8281e", 1.0, 1, "雪の日に舞を見せる。"], ["ニシキゴイ", "fish", "f6f0e6", "e2512a", .7, 1, "滝をのぼると竜になるという。"],
		["桜チョウ", "bird", "ffb3cb", "ff7fa6", .3, 1, "花びらと見分けがつかない。"], ["奈良ジカ", "deer", "b8824a", "f4ead8", 1.0, 2, "せんべいをねだって、おじぎをする。"]],
	"steam": [["真鍮ヤモリ", "turtle", "b9823a", "4a3322", .6, 1, "配管のぬくもりが大好き。", "lizard"], ["ススウサギ", "hopper", "3a3431", "d08a3a", .5, 0, "煙突のすすで真っ黒。洗うと白い。"], ["歯車バト", "bird", "8f8378", "d9a54a", .5, 1, "体内時計が本物の時計。"],
		["蒸気ネコ", "quad", "4a4038", "d08a3a", .5, 2, "ボイラーの上がお気に入りの寝床。"], ["ブリキガニ", "crab", "9a7a48", "5a4030", .8, 1, "関節に油をさすと、機嫌よく横歩きする。"]],
	"candy": [["わたあめヒツジ", "sheep", "ffd3e6", "8a4f34", .9, 2, "雨にぬれると小さくなってしまう。"], ["グミベア", "quad", "ff5570", "ffd34a", .8, 2, "弾力がある。かむと怒る。", "bear"], ["チョコイルカ", "dolphin", "5a3220", "fff0d8", 1.1, 2, "チョコの海で育つ。暑い日は苦手。"],
		["キャンディバード", "bird", "7fe3d0", "ff7fb0", .5, 1, "鳴き声はミントの香り。"], ["マシュマロウサギ", "hopper", "fff4f8", "ffb0d0", .5, 2, "焚き火に近づくと、ふくらむ。"]],
	"machine": [["掃除機アルマジロ", "turtle", "8a9099", "ff8a20", .7, 1, "塵を求めて歩きつづける。"], ["溶接グモ", "crab", "4a4f58", "ff8a20", 1.1, 0, "壊れた仲間を見つけると直す。", "spider"], ["ドローンバード", "bird", "b8bec6", "ff6a10", .7, 1, "羽ばたく必要はないが、気分で羽ばたく。"],
		["四足運搬機", "quad", "6f757e", "ffb040", 1.4, 2, "荷物がないと、少しさびしそう。"], ["歯車ガニ", "crab", "7a7068", "ffb040", .8, 1, "かみ合う相手を探して、横に歩きつづける。"]],
	"crystal": [["晶角獣", "deer", "a8a4ff", "ff9af0", 1.2, 0, "角が共鳴して歌をうたう。"], ["光クラゲ", "jelly", "c9a8ff", "8ff0ff", 1.3, 1, "星の光をたべて、夜に吐き出す。"], ["プリズムガニ", "crab", "8fe0ff", "ff9af0", .7, 1, "殻を通った光は虹になる。"],
		["宝石ウサギ", "hopper", "c8f0ff", "ff9af0", .5, 2, "跳ねるたびに、澄んだ音が鳴る。"], ["結晶ドリ", "bird", "d0c8ff", "8ff0ff", .6, 1, "羽ばたきが、光の粉をまく。"]],
	"colony": [["月ウサギ", "hopper", "f4f4f6", "ffb8c8", .6, 2, "本当にいた。餅はつかない。"], ["クレーターガニ", "crab", "a8a6a2", "5a5a60", .8, 0, "岩のふりをして何日も動かない。"], ["ドームネコ", "quad", "e8e8ec", "8ab0ff", .5, 2, "低重力で、天井まで跳ぶ。"],
		["荷運びガメ", "turtle", "b0b0b4", "ffcc50", .9, 1, "基地の資材を、文句も言わずに運ぶ。"], ["観測ドリ", "crane", "e0e0e4", "8ab0ff", .8, 1, "アンテナの向きを、首で指して教える。"]],
	"terra": [["草原ラマ", "deer", "c9b48a", "6a4f36", 1.1, 0, "見慣れない生き物には首をかしげる。"], ["マルミミ", "hopper", "8fae7a", "e8f0c8", .5, 2, "耳で体温を調節する。"], ["アオツバメ", "bird", "3f6fc0", "e8eef8", .4, 0, "大陸をひとっ飛びで渡る。"],
		["ヒレナガ", "fish", "4f8fb0", "f0d060", .9, 1, "長いひれは求愛のしるし。"], ["ワタヒツジ", "sheep", "e8e4d8", "5a5048", .8, 1, "風が吹くと、綿毛が少し飛んでいく。"]],
	"desert": [["ソリコブ", "camel", "b07a48", "6a3f24", 1.5, 1, "砂丘を腹ですべって下りる。"], ["スナモグリガニ", "crab", "d8a868", "8a4f2c", .7, 0, "振動を感じると砂にもぐる。"], ["ネツドリ", "bird", "c85a34", "f0c060", .8, 1, "上昇気流だけで一生飛びつづける。"],
		["スナトビ", "hopper", "d8b078", "8a6038", .5, 0, "熱い砂に触れる時間を、跳ねて減らす。"], ["イワガメ", "turtle", "a08860", "6a5038", 1.0, 1, "岩かげで昼をやりすごし、夜に歩く。"]],
	"ice": [["ユキゾウ", "elephant", "dfe8f0", "9ab0c8", 1.7, 1, "長い毛の下は、とても温かい。", "mammoth"], ["コオリペンギン", "crane", "2a3444", "f4f8fc", .6, 2, "一列に並ばないと落ち着かない。", "penguin"], ["オーロラフィッシュ", "fish", "7fe0d8", "b89aff", 1.0, 1, "氷の下で群れがゆらめく。"],
		["ユキウサギ", "hopper", "f8fafc", "c8d8e8", .5, 0, "雪原では、影だけが跳ねて見える。"], ["シロギツネ", "quad", "f4f6f8", "a8b8c8", .6, 2, "雪の下の物音へ、頭から飛びこむ。"]],
	"lava": [["ヨウガンガメ", "turtle", "3a2a26", "ff6a1a", 1.6, 1, "甲羅の割れ目から熱を逃がす。"], ["ヒノコドリ", "bird", "e0481a", "ffd040", .7, 0, "火口の熱で卵をあたためる。"], ["スミハネ", "hopper", "2a2424", "ff8a30", .6, 0, "跳ねるたびに火花が散る。"],
		["マグマガニ", "crab", "4a2a22", "ff5a10", .9, 1, "溶岩のふちで、甲羅をあたためる。"], ["ヒヅメ", "deer", "3a2a26", "ff7a20", 1.1, 0, "蹄の跡が、しばらく赤く光る。"]],
	"barren": [["イワコロガシ", "crab", "8a8682", "4a4846", .9, 1, "小石を並べて巣を飾る。"], ["ホシミミ", "hopper", "b8b4c0", "8fd0ff", .55, 2, "大きな耳で星の電波を聴く。"], ["イシガメ", "turtle", "7a7672", "b0aca8", .9, 1, "動かなければ、岩と見分けがつかない。"],
		["ホシクラゲ", "jelly", "c8d0e8", "8fd0ff", .9, 1, "薄い大気を、星明かりだけで漂う。"], ["イワジカ", "deer", "8a8680", "c8c4c0", 1, 0, "岩かげの苔だけで生きている。"]],
	"exotic": [["ニジイロジカ", "deer", "e08ad0", "80f0d0", 1.1, 0, "見る角度で色が変わる。"], ["ユメクラゲ", "jelly", "ffc0f0", "a0a0ff", 1.2, 1, "近くで眠ると、海の夢を見る。"], ["タマゴリュウ", "turtle", "70c8b0", "ffe070", .9, 2, "殻を脱ぐのがもったいない。"],
		["ソラウオ", "fish", "a080f0", "ffd070", .9, 1, "ときどき海から空へ出てしまう。"], ["ハナウサギ", "hopper", "ffb0e0", "80f0d0", .5, 2, "耳の先に、小さな花が咲く。"]]}
enum { TIMID, CALM, FRIENDLY }   # 性格: 臆病 / のんびり / 人なつこい
# 体型ごとの動き方。書いていないものは walk
const MOVE := {"bird": "fly", "jelly": "float", "fish": "swim", "dolphin": "swim", "whale": "swim", "hopper": "hop"}
# 騎乗時の座面の高さ(大きさ1のとき)
const SEAT := {"deer": 1.25, "quad": .93, "sheep": 1.25, "camel": 1.5, "giraffe": 1.6, "elephant": 1.69, "hopper": .84, "crane": 1.16, "turtle": .86, "crab": .79, "bird": .16, "jelly": .44, "fish": .29, "dolphin": .29, "whale": .29,
	"bear": 1.03, "mammoth": 1.85, "penguin": .9, "lizard": .58, "spider": .9}

# 肌の描き方(shaders/fur.gdshader の coat)。書いていないものは短い毛
const COAT := {"giraffe": 1, "fish": 2, "sheep": 3, "elephant": 4, "turtle": 4, "crab": 4, "dolphin": 5, "whale": 5, "crane": 6, "bird": 6,
	"mammoth": 3}
static var _moves := {}     # 体型 -> 骨の動かし方
static var _known := {}      # 生息地 -> Array[Species]
var home: String; var name: String; var plan: String; var variant := ""
var skin: String; var accent: String
var size: float; var temper: int; var note: String
var move: String             # walk / hop / fly / float / swim
var id: String               # 種を見分ける鍵
var _mats := []             # [肌, 目]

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
func seat() -> float: return SEAT.get(model(), SEAT[plan])

# どのエコトープに暮らすか (体つきごと)。載っていない体は、陸ならどこにでもいる
const NICHE := {"deer": [Planet.Eco.GRASS, Planet.Eco.EDGE, Planet.Eco.FOREST], "quad": [Planet.Eco.EDGE, Planet.Eco.FOREST, Planet.Eco.GRASS, Planet.Eco.SNOW], "bear": [Planet.Eco.FOREST, Planet.Eco.EDGE, Planet.Eco.SNOW],
	"hopper": [Planet.Eco.GRASS, Planet.Eco.EDGE], "crane": [Planet.Eco.WETLAND, Planet.Eco.SHORE, Planet.Eco.GRASS], "turtle": [Planet.Eco.WETLAND, Planet.Eco.SHORE],
	"sheep": [Planet.Eco.ALPINE, Planet.Eco.GRASS], "camel": [Planet.Eco.DRY], "lizard": [Planet.Eco.DRY, Planet.Eco.SHORE], "spider": [Planet.Eco.FOREST, Planet.Eco.EDGE], "crab": [Planet.Eco.SHORE],
	"penguin": [Planet.Eco.SNOW, Planet.Eco.SHORE], "mammoth": [Planet.Eco.SNOW, Planet.Eco.ALPINE, Planet.Eco.GRASS],
	"horse": [Planet.Eco.GRASS, Planet.Eco.EDGE], "giraffe": [Planet.Eco.GRASS, Planet.Eco.EDGE, Planet.Eco.DRY], "elephant": [Planet.Eco.GRASS, Planet.Eco.EDGE, Planet.Eco.DRY]}
func suits(eco: int) -> bool:
	if move == "swim": return eco == Planet.Eco.WATER
	if flies(): return true
	return eco != Planet.Eco.WATER and (NICHE.get(model(), NICHE.get(plan, [eco])) as Array).has(eco)

# 野生でいられる場所か
func lives_at(p: Planet, dir: Vector3) -> bool:
	if p.danger(dir) != Vector3.ZERO: return false   # 隕石の落ちる所と、えぐれた跡には寄りつかない
	if p.ruin_near(dir * p.R, 150): return false   # 神殿のまわりには、鳥も獣も寄りつかない。静まりかえっている
	if flies(): return not p.in_city(dir, -50)
	var h := p.height(dir)
	if move == "swim": return p.body.has_sea() and p.body.type != "lava" and h < p.sea - 2.5 - size * 1.5
	return h > p.sea + 1.2 and not p.in_city(dir, 5)

# --- 体の組み立て(正面は -Z、足元が y=0、大きさ1で体高およそ1.5m) ---
# 骨つきの体を1体ぶん作る。形は creatures/make.py が彫ったもの、肌は shaders/fur.gdshader が描く
func sculpt() -> Node3D:
	if _mats.is_empty():
		if plan == "jelly":
			var g := Themes.glass(Color(Color(skin), .55)); g.emission_energy_multiplier = .8
			_mats = [g, Themes.mat(Color(accent), 1.6)]
		else:
			_mats = [Shape.shader("fur", {"skin": Color(skin), "accent": Color(accent), "coat": COAT.get(model(), COAT.get(plan, 0)), "glow": .35 if home in ["crystal", "cyber", "machine"] else 0.0, "seed": float(id.hash() % 97)}), Themes.mat(Color(.02, .02, .025), 0, 0, .12)]
	var n: Node3D = load("res://creatures/%s.glb" % model()).instantiate()
	var mi: MeshInstance3D = n.find_children("*", "MeshInstance3D", true, false)[0]
	for i in mi.mesh.get_surface_count(): mi.set_surface_override_material(i, _mats[i])
	return n

# 骨の動かし方: 骨の名前 -> [回転軸, 位相, 振れ幅, 型(0 歩くと往復 / 1 ひざ。片側にだけ曲がる / 2 止まっていても揺れる)]
func moves() -> Dictionary: return moves_of(model())
static func moves_of(m: String) -> Dictionary:
	if _moves.is_empty(): _moves = JSON.parse_string(FileAccess.get_file_as_string("res://creatures/moves.json"))
	return _moves[m]
func model() -> String: return variant if variant != "" else plan
