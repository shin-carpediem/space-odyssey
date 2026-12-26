class_name Person
# 街や建物にいる住人
var node := MeshInstance3D.new()
var line := 0                # 次に話す台詞

func _init(mesh: Mesh) -> void: node.mesh = mesh

func speak(lines: Array) -> String:
	line += 1
	return lines[(line - 1) % lines.size()]
