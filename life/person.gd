class_name Person
# 街や建物の住人。この世界に人はいない。その土地で暮らす、歩く生き物たちが話し相手になる。
var node := Node3D.new()
var species: Species
var sc: float                # 体の大きさ
var body: Creature           # 街が見えている間だけある。骨で動く体は、一つごとに頂点の写しを持ち (0.5 MB 前後)、すべての街の分を持つと 700 MB を超えて、スマホのページが落ちる
var long := .7; var broad := .3   # 体の長さの半分と、幅の半分
var line := 0                # 次に話す台詞
var _off := randf() * 10

func _init(theme: String, pick := randi()) -> void:
	var kinds := Species.of(theme).filter(func(s): return s.move in ["walk", "hop"])
	species = kinds[posmod(pick, kinds.size())]; sc = clampf(species.size, .7, 1.3)

func wake() -> void:
	body = Creature.new(species, Vector3.ZERO, Vector3.FORWARD, sc)
	body.scale = Vector3.ONE * sc; node.add_child(body)
	for mi: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		var at := mi.transform; var up := mi.get_parent() as Node3D
		while up != node: at = up.transform * at; up = up.get_parent() as Node3D
		var box := (at * mi.get_aabb()).abs(); broad = maxf(box.end.x, .25); long = maxf(maxf(-box.position.z, box.end.z), broad)
func rest() -> void: body.free(); body = null

func speak(lines: Array) -> String:
	line += 1
	return lines[(line - 1) % lines.size()]

# 手足を動かす。go は歩く勢い(0 で立ち止まる)、pace は足の運びの速さ
func move(t: float, go: float, pace := 1.0) -> void:
	if body: body.phase = (t + _off) * 7 * pace; body.sway(go)

# 空を見上げる。move のあとに呼ぶ
func look_up(k: float) -> void: if body: body.crane(k)
