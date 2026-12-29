class_name Fauna
# プレイヤーの周囲だけに生き物を出現させ、離れたら片づける。
const MAX := 56
var list: Array[Creature] = []
var planet: Planet
var wait := 0.0              # 次の出現まで

# 人を乗せている一体だけは残す
func clear() -> void:
	for c in list:
		if is_instance_valid(c) and not c.rider: c.free()
	list.assign(list.filter(func(c): return is_instance_valid(c)))
	planet = null

func _spawn(p: Planet, me: Vector3) -> void:
	var up := me.normalized()
	var t := up.cross(Vector3(.3, .7, .64)).normalized().rotated(up, randf() * TAU)
	var at := (up + t * randf_range(28, 150) / p.R).normalized()
	var kinds := Species.of(p.body.habitat()); var eco := p.ecotope(at)   # まず場所を決め、そこのエコトープに暮らす種から選ぶ。合う種がいない星では、どの種でも
	var fit := kinds.filter(func(s): return s.suits(eco))
	if fit.any(func(s): return not s.flies()) and randf() < .92: kinds = fit   # たまに、はぐれ者が迷いこむ。地を行く種が合わない土地 (荒れ地や雪原しかない星) は、鳥だけにせず、どの種でも
	var sp: Species = kinds[randi() % kinds.size()]
	if list.filter(func(c): return c.species == sp).size() > MAX / 3: return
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
		wait = .08
		_spawn(p, me)
	for c in list.duplicate():
		if c.rider: continue
		if c.pos.distance_to(me) > 260: c.queue_free(); list.erase(c)
		else: c.roam(p, me, dt, loud)

# 視線の先にいる、呼び寄せられる生き物(空・海の種)
func callable_in_sight(eye: Vector3, look: Vector3) -> Creature:
	return _in_sight(eye, look, 2, func(c): return not c.species.move in ["walk", "hop"] and c.follow <= 0)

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
