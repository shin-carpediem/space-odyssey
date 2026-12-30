class_name Heap extends MultiMeshInstance3D
# 同じ形で動くものの置き場。いくつあっても、材質ごとに一度で描く。一つずつ描くと、影も合わせて描く回数が二百回ほど増える
const NONE := Transform3D(Basis(Vector3.RIGHT * 1e-4, Vector3.UP * 1e-4, Vector3.BACK * 1e-4), Vector3.ZERO)
var spare: Array             # 空いている番号
func _init(m: Mesh, most: int) -> void:
	spare = range(most); var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = m; mm.instance_count = most; multimesh = mm
	for i in most: mm.set_instance_transform(i, NONE)
	_fit()
# 番号を一つ借りる。box は、返すまでに動き回る範囲
func take(box: AABB) -> int:
	custom_aabb = custom_aabb.merge(box) if visible else box; var i: int = spare.min(); spare.erase(i); _fit(); return i
func put(i: int, xf: Transform3D) -> void: multimesh.set_instance_transform(i, xf)
func give(i: int) -> void: put(i, NONE); spare.append(i); _fit()
func used() -> int: return multimesh.instance_count - spare.size()
func _fit() -> void:         # 使っている番号までだけを描く
	var top := multimesh.instance_count
	while top > 0 and (top - 1) in spare: top -= 1
	multimesh.visible_instance_count = top; visible = top > 0
