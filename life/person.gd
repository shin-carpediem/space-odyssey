class_name Person
# 街や建物の住人。この世界に人はいない。その土地で暮らす、歩く生き物たちが話し相手になる。
var node := Node3D.new()
var body: Creature
var line := 0                # 次に話す台詞
var _off := randf() * 10

func _init(theme: String, pick := randi()) -> void:
	var kinds := Species.of(theme).filter(func(s): return s.move in ["walk", "hop"])
	var sp: Species = kinds[posmod(pick, kinds.size())]
	body = Creature.new(sp, Vector3.ZERO, Vector3.FORWARD, clampf(sp.size, .7, 1.3))
	body.scale = Vector3.ONE * body.sc; node.add_child(body)

func speak(lines: Array) -> String:
	line += 1
	return lines[(line - 1) % lines.size()]

# 手足を動かす。go は歩く勢い(0 で立ち止まる)、pace は足の運びの速さ
func move(t: float, go: float, pace := 1.0) -> void:
	body.phase = (t + _off) * 7 * pace; body.sway(go)

# 空を見上げる。move のあとに呼ぶ
func look_up(k: float) -> void: body.crane(k)
