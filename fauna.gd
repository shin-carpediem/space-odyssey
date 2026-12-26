class_name Fauna
# プレイヤーの周囲だけに生き物を出現させ、離れたら片づける。
const MAX := 34
var list: Array[Creature] = []
var planet: Planet
var wait := 0.0              # 次の出現まで

func clear() -> void:
	for c in list:
		if is_instance_valid(c): c.free()
	list.clear()
	planet = null

func _spawn(p: Planet, me: Vector3) -> void:
	var kinds := Species.of(p.body.habitat())
	var sp: Species = kinds[randi() % kinds.size()]
	if list.filter(func(c): return c.species == sp).size() > MAX / 3: return
	var up := me.normalized()
	var t := up.cross(Vector3(.3, .7, .64)).normalized().rotated(up, randf() * TAU)
	var at := (up + t * randf_range(28, 150) / p.R).normalized()
	for n in 1 if sp.size > 3 else randi_range(1, 4):
		var dir: Vector3 = (at + Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1)) * (3 + 2 * sp.size) / p.R).normalized()
		if not sp.lives_at(p, dir): continue
		# 小動物は見つけやすいよう少し大きめ
		var c := Creature.new(sp, dir * p.R, t, (sp.size if sp.size > 1 else pow(sp.size, .6)) * randf_range(.85, 1.15))
		c.phase = randf() * TAU
		c.cruise = randf_range(9, 30) if sp.move == "fly" else randf_range(2.5, 9)
		p.add_child(c); list.append(c)

# 魔法で呼ぶ。そこで暮らせる種がいなければ null
func summon(p: Planet, dir: Vector3, face: Vector3) -> Creature:
	if planet != p: clear(); planet = p
	var able := Species.of(p.body.habitat()).filter(func(s): return s.size < 3 and s.lives_at(p, dir))
	if able.is_empty(): return null
	var sp: Species = able[randi() % able.size()]
	var c := Creature.new(sp, dir * (p.R + p.ground(dir) + (2.0 if sp.flies() else 0.0)), face.slide(dir).normalized(), maxf(sp.size, .6))
	c.cruise = 6; c.placed = true; c.follow = 60
	p.add_child(c); list.append(c)
	return c

# at から r 以内の生き物が驚いて逃げる
func scatter(at: Vector3, r: float) -> void:
	for c in list:
		if not c.rider and c.pos.distance_to(at) < r: c.panic(at)

func tick(p: Planet, me: Vector3, dt: float, loud: bool) -> void:
	if planet != p:
		clear(); planet = p
	wait -= dt
	if wait < 0 and list.size() < MAX:
		wait = .12
		_spawn(p, me)
	for c in list.duplicate():
		if c.rider: continue
		if c.pos.distance_to(me) > 260: c.queue_free(); list.erase(c)
		else: c.roam(p, me, dt, loud)

# 視線の先にいる、まだ図鑑にない生き物
func unknown_in_sight(eye: Vector3, look: Vector3, book: Dictionary) -> Creature:
	return _in_sight(eye, look, 1, func(c): return not book.has(c.species.id))

# 視線の先にいる、呼び寄せられる生き物(図鑑に載っている空・海の種)
func callable_in_sight(eye: Vector3, look: Vector3, book: Dictionary) -> Creature:
	return _in_sight(eye, look, 2, func(c): return book.has(c.species.id) and not c.species.move in ["walk", "hop"] and c.follow <= 0)

func _in_sight(eye: Vector3, look: Vector3, far: float, wanted: Callable) -> Creature:
	var best: Creature; var bs := .985
	for c in list:
		var to := c.crown() - eye
		if to.length() > (45.0 + c.sc * 10) * far or not wanted.call(c): continue
		var s := to.normalized().dot(look) + minf(.05, c.sc * .5 / to.length())
		if s > bs: bs = s; best = c
	return best

# 手の届く生き物
func in_reach(me: Vector3) -> Creature:
	for c in list:
		if c.pos.distance_to(me) < c.reach(): return c
	return null
