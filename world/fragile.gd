class_name Fragile
# 壊せるもの1つ。実体は MultiMesh の1要素で、壊れたら見えない大きさに縮める。
enum { TREE, ROCK, LAMP, BUILDING }
var id: String
var kind: int
var at: Transform3D          # 惑星ローカル。地面がえぐれる前の場所で、描く側はこれを使う (上げ下げは dent.gdshaderinc)
var land: Planet             # 地面と一緒に上げ下げする木と岩だけが持つ
var xf: Transform3D:         # いま立っている場所
	get: return at if not is_instance_valid(land) or land.craters.is_empty() else Transform3D(at.basis, at.origin + at.origin.normalized() * land.dip(at.origin.normalized(), land.craters, at.origin.length() - land.R))
var size := 0.0              # 足元の半径
var top := 8.0               # 高さ
var index: int
var slots: Array             # 同じものを描く MultiMesh(近景・遠景)
var building: City.Building  # 当たり判定があれば

func _init(what: int, name: String, where: Transform3D, meshes: Array, i: int) -> void:
	kind = what; id = name; at = where; slots = meshes; index = i

func mesh() -> Mesh: return slots[0].mesh
func pos() -> Vector3: return xf.origin
var shown := true
func grow(k: float) -> void:   # 育つ途中の大きさで描く
	shown = true
	for m in slots: m.set_instance_transform(index, at.scaled_local(Vector3.ONE * k))
func draw(on: bool) -> void:
	if on == shown: return
	shown = on
	for m in slots: m.set_instance_transform(index, at if on else at.scaled_local(Vector3.ONE * 1e-4))
