class_name Fragile
# 壊せるもの1つ。実体は MultiMesh の1要素で、壊れたら見えない大きさに縮める。
enum { TREE, ROCK, LAMP, BUILDING }
var id: String
var kind: int
var xf: Transform3D          # 惑星ローカル
var size := 0.0              # 足元の半径
var top := 8.0               # 高さ
var index: int
var slots: Array             # 同じものを描く MultiMesh(近景・遠景)
var building: City.Building  # 当たり判定があれば

func _init(what: int, name: String, at: Transform3D, meshes: Array, i: int) -> void:
	kind = what; id = name; xf = at; slots = meshes; index = i

func mesh() -> Mesh: return slots[0].mesh
func pos() -> Vector3: return xf.origin
func draw(on: bool) -> void:
	for m in slots: m.set_instance_transform(index, xf if on else xf.scaled_local(Vector3.ONE * 1e-4))
