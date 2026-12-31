class_name Pelt
# 地球の動物の見た目。体と絵は creatures/earth/animals.py が作る。ほかの星の生き物とモンスターは、今までどおり species.gd と monsters.gd の肌で描く。
# 三つの体を、カメラまでの距離で入れかえる: 近く (毛の層つき)・中ほど (同じ体だけ)・遠く (軽い体)。毛は消える手前で体に重なるまで短くなるので、切りかわりは見えない
const FAR := 20.0            # 大きさ1の動物が、軽い体にかわる距離 (m)
# fur: 毛の長さ (大きさ1での m。0 なら層なし) / comb: 寝かせ方 / fine: 毛の細かさ / near: 毛の見える距離 (m) / n: 層の数 / step: 足の振れ幅の割合 (足が地面を滑って見えないよう、進む速さに合わせる。省くと1) / iris, pupil: 目の色とひとみの形 / ほかは shaders/pelt.gdshaderinc
const LOOK := {
	"deer": {"fur": .016, "comb": 1.3, "fine": 20.0, "near": 5.6, "n": 7, "sheen": .30, "iris": "2e190d", "pupil": Vector2(.52, .27)},
	"hopper": {"fur": .026, "comb": 1.1, "fine": 15.0, "near": 4.8, "n": 8, "sheen": .15, "iris": "54340f", "pupil": Vector2(.48, .50)},
	"elephant": {"step": .56, "relief": .010, "rough": .9, "sheen": .0, "iris": "3a2413", "pupil": Vector2(.26, .26)},
	"giraffe": {"step": .52, "fur": .013, "comb": 1.4, "fine": 22.0, "near": 7.2, "n": 6, "sheen": .28, "iris": "26150c", "pupil": Vector2(.54, .30)},
	"quad": {"fur": .034, "comb": 1.0, "fine": 14.0, "near": 5.6, "n": 9, "sheen": .22, "iris": "3d1f0c", "pupil": Vector2(.34, .34)},
	"bird": {"relief": .002, "rough": .8, "sheen": .06, "iris": "e6d58e", "pupil": Vector2(.36, .36)},
	"dolphin": {"relief": .0, "rough": .55, "sheen": .0, "iris": "150d08", "pupil": Vector2(.42, .26)},
	"whale": {"relief": .004, "rough": .62, "sheen": .0, "iris": "150d08", "pupil": Vector2(.42, .24)},
	"sheep": {"fur": .034, "comb": .25, "fine": 13.0, "near": 6.4, "n": 8, "sheen": .04, "wool": 1.0, "iris": "43341f", "pupil": Vector2(.60, .26)},
	"crane": {"relief": .002, "rough": .8, "sheen": .06, "iris": "4a2a14", "pupil": Vector2(.42, .42)},
	"turtle": {"relief": .008, "rough": .7, "sheen": .0, "iris": "2c1c10", "pupil": Vector2(.40, .40)},
	"horse": {"step": .82, "fur": .009, "comb": 1.6, "fine": 22.0, "near": 5.6, "n": 5, "sheen": .55, "iris": "2b170c", "pupil": Vector2(.54, .26)},
	"camel": {"step": .68, "fur": .045, "comb": 1.0, "fine": 18.0, "near": 7.2, "n": 9, "sheen": .12, "iris": "3a2210", "pupil": Vector2(.50, .26)},
	"bear": {"fur": .050, "comb": .85, "fine": 17.0, "near": 7.2, "n": 11, "sheen": .26, "iris": "2a170b", "pupil": Vector2(.30, .30)},
}
static var _skins := {}      # 体型 -> [毛つきの体, 体だけ, 目, 遠く]

static func sculpt(sp: Species) -> Node3D: return dress(sp.model(), LOOK[sp.model()], sp.size)
# 体型 m に、見た目 k の肌を着せる。size は、実際に置く大きさ
static func dress(m: String, k: Dictionary, size: float) -> Node3D:
	var n: Node3D = load("res://creatures/earth/%s.glb" % m).instantiate()
	var near: MeshInstance3D = n.find_child("near", true, false); var far: MeshInstance3D = n.find_child("far", true, false); var mats := _skin(m, k)
	var edge := FAR * maxf(size, .7); var shell: float = k.near + size if k.get("fur", 0.0) > 0 else 0.0
	for i in near.mesh.get_surface_count(): near.set_surface_override_material(i, mats[1 if i == 0 else 2])
	far.set_surface_override_material(0, mats[3]); far.visibility_range_begin = edge; near.visibility_range_end = edge
	var shade: MeshInstance3D = far.duplicate(); far.get_parent().add_child(shade); shade.name = "shade"; shade.visibility_range_begin = 0; shade.visibility_range_end = edge   # 近くの体の影も、軽い体が落とす
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY; near.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if shell > 0:
		var furry: MeshInstance3D = near.duplicate(); near.get_parent().add_child(furry); furry.name = "furry"; furry.set_surface_override_material(0, mats[0])
		furry.visibility_range_end = shell; near.visibility_range_begin = shell
	return n

# 初めて動物が現れたり、毛の見える近さに来たりする瞬間に止まらないよう、体と絵は裏で読んでおき、描き方も支度する (Fx.glimpse)
static func warm(cam: Node3D) -> void:
	for m in LOOK: for f in [".glb", ".png", "_far.png"]: ResourceLoader.load_threaded_request("res://creatures/earth/" + m + f)
	var root := Fx.glimpse(cam, true)
	for sh in ["pelt", "pelt_shell", "pelt_far", "eyeball", "feather"]:
		var n := Fx.part(root, Fx._keep("quad", func(): return QuadMesh.new()), sh, Color.WHITE); n.scale = Vector3.ONE * 1e-5
		if sh == "pelt_far": n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON   # 影はこれが落とす

static func moves(m: String) -> Dictionary:
	var out := Species.moves_of(m).duplicate(true)
	for b: String in out: if b.begins_with("leg_") or b.begins_with("shin_"): out[b][2] *= LOOK[m].get("step", 1.0)
	return out

static func _skin(m: String, k: Dictionary) -> Array:
	if _skins.has(m): return _skins[m]
	var img: Texture2D = load("res://creatures/earth/%s.png" % m); var same := {"pelt": img}
	for q in ["relief", "rough", "sheen", "wool"]: if k.has(q): same[q] = k[q]
	var furry := Shape.shader("pelt", same); var last := furry
	for i in int(k.get("n", 0)):
		var s := Shape.shader("pelt_shell", same.merged({"strand": load("res://creatures/earth/strand.png"), "at": (i + 1.0) / k.n, "fur": k.fur, "comb": k.comb, "fine": k.fine, "ends": k.near}))
		s.render_priority = i - 40; last.next_pass = s; last = s   # 内側の層から順に重ねる
	_skins[m] = [furry, Shape.shader(k.get("skin", "pelt"), same), Shape.shader("eyeball", {"iris": Color(k.iris), "pupil": k.pupil}), Shape.shader("pelt_far", {"pelt": load("res://creatures/earth/%s_far.png" % m), "sheen": k.get("sheen", .25)})]
	return _skins[m]
