class_name Heap extends MultiMeshInstance3D
# 同じ形で動くものの置き場。いくつあっても、材質ごとに一度で描く。一つずつ描くと、影も合わせて描く回数が二百回ほど増える
const NONE := Transform3D(Basis(Vector3.RIGHT * 1e-4, Vector3.UP * 1e-4, Vector3.BACK * 1e-4), Vector3.ZERO)
var _taken := PackedByteArray(); var _top := 0   # 番号ごとに使っているか / 使っている番号の、いちばん後ろの次
func _init(m: Mesh, most: int) -> void:
	_taken.resize(most); var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = m; mm.instance_count = most; multimesh = mm
	for i in most: mm.set_instance_transform(i, NONE)
	_fit()
# 番号を一つ借りる。box は、返すまでに動き回る範囲
func take(box: AABB) -> int:
	custom_aabb = custom_aabb.merge(box) if visible else box; var i := _taken.find(0); _taken[i] = 1; _top = maxi(_top, i + 1); _fit(); return i
func put(i: int, xf: Transform3D) -> void: multimesh.set_instance_transform(i, xf)
func give(i: int) -> void:
	put(i, NONE); _taken[i] = 0
	while _top > 0 and _taken[_top - 1] == 0: _top -= 1
	_fit()
func used() -> int: return _taken.count(1)
func _fit() -> void: multimesh.visible_instance_count = _top; visible = _top > 0   # 使っている番号までだけを描く
