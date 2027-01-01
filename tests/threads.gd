extends "res://tests/base.gd"
# 地形は裏の糸で、何枚も同時に作る。GDScript は、型の決まらない演算を初めて実行した時に、計算の関数の番地を命令へ書き込む。
# 二本の糸の「初めて」が重なると、書きかけの番地へ飛んでゲームごと落ちる。裏の糸が通る関数では、演算の両側の型を決めておく。
# 木や草を並べる関数の写しをたくさん作り、いっせいに走らせる。読み直すと「初めて」に戻るので、何度か繰り返す。
# 重なるのは一瞬なので、型の決まらない演算が戻っても、落ちるのはまれ。決まっているかは typed.gd が調べる

const COPIES := 1000
const SECS := 6.0

func run() -> void:
	title = "裏の糸"
	var code := FileAccess.get_file_as_string("res://world/planet.gd"); var from := code.find("func _scatter("); var body := code.substr(from, code.find("\nfunc ", from) - from)
	var loop := "for i in n * ("; check(body.count(loop) == 1, "並べる数を減らせる"); body = body.replace(loop, "for i in mini(n, 3) * (")   # 「初めて」は、はじめの数本で済む
	body = "\n".join(Array(body.split("\n")).filter(func(l: String): return not "Flora.wild(" in l and not "Gem.ledges(" in l))   # ほかのファイルの関数は、写しても「初めて」に戻らない
	check(from > 0 and body.length() > 2000, "木や草を並べる関数が見つかる")
	var s := GDScript.new(); s.source_code = 'extends "res://world/planet.gd"\n' + "\n".join(range(COPIES).map(func(i): return body.replace("func _scatter(", "func copy_%d(" % i)))
	check(s.reload() == OK, "写しを読める")
	var p: Planet = s.new(); root.add_child(p); p.setup(Galaxy.bodies()[2], 1)
	var spots := []   # [地形の番号, 左下, 一辺]
	for i in p.doors.size(): var k := key(p.doors[i].position.normalized(), p.max_depth - i % 2 * 2); var step := 2.0 / (1 << k.y); spots.append([k, -1.0 + k.z * step, -1.0 + k.w * step, step])
	var work := func() -> Array:   # この中の演算も裏の糸で走るので、型を決めておく
		var got := []
		for i: int in COPIES: var out := {}; p.callv("copy_%d" % i, (spots[i % spots.size()] as Array) + [out]); got.append(hash(out))
		return got
	var rounds := 0; var odd := 0; var till := Time.get_ticks_msec() + SECS * 1000
	while Time.get_ticks_msec() < till:
		if rounds > 0 and s.reload(true) != OK: check(false, "写しを読み直せる"); break
		var crew := range(clampi(OS.get_processor_count(), 2, 8 if rounds % 2 else 4)).map(func(_q): var t := Thread.new(); t.start(work); return t)   # WorkerThreadPool は、同時に走らせる数を絞る
		var got := crew.map(func(t): return t.wait_to_finish())
		if got.any(func(h): return h.size() != COPIES or h != got[0]): odd += 1
		rounds += 1
	print("%d 回" % rounds); check(rounds > 1 and odd == 0, "何本の糸で同時に作っても、同じ木と草になる (%d 回のうち %d 回違う)" % [rounds, odd])
	p.free()
	twice()

# 向き d を含む、深さ depth の地形の番号
static func key(d: Vector3, depth: int) -> Vector4i:
	var a := d.abs(); var f := (0 if d.x > 0 else 1) if a.x >= maxf(a.y, a.z) else (2 if d.y > 0 else 3) if a.y >= a.z else (4 if d.z > 0 else 5)
	var n: Vector3 = Planet.AXES[f]; var u := Vector3(n.y, n.z, n.x); var m := 1 << depth; var o := d / d.dot(n)
	return Vector4i(f, depth, clampi(int((atan(o.dot(u)) / (PI / 4) + 1) / 2 * m), 0, m - 1), clampi(int((atan(o.dot(n.cross(u))) / (PI / 4) + 1) / 2 * m), 0, m - 1))

# 始まりの地面を頼んだすぐ後に、別の場所の分も頼む。裏の糸が前の分を取り出している途中でも、仕事の列は鍵をかけて足し、どの区画も一度だけ作る
# 同じ区画が二度できると、planet.gd の update_lod が、もう受け取った仕事の番号を引いてエラーになる
func twice() -> void:
	title = "地面を続けて頼む"; var p := Planet.new(); p.setup(Galaxy.bodies()[2], 1); root.add_child(p)
	var ready := Semaphore.new(); var size: Array[int] = [0, 0]; var t := Thread.new()
	t.start(func() -> void: p.mutex.lock(); size[0] = p._ahead.size(); ready.post(); OS.delay_msec(300); size[1] = p._ahead.size(); p.mutex.unlock())
	ready.wait(); p.prepare_ground(Vector3.UP * (p.R + 900)); t.wait_to_finish(); eq(size[1], size[0], "ほかの糸が鍵を持つ間は、列に足さない")
	p.prepare_ground(Vector3.RIGHT * (p.R + 900)); for id in p._crew: WorkerThreadPool.wait_for_task_completion(id)
	var made := {}; for d in p.done: made[d[0]] = made.get(d[0], 0) + 1
	check(made.size() == p.pending.size() and made.size() > 50 and made.values().max() == 1, "どの区画も、一度だけ作る (%d 区画、多くて %d 度)" % [made.size(), made.values().max()]); p._crew.clear(); p.free()
