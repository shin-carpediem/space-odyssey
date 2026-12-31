class_name Fauna
# プレイヤーの周囲だけに生き物を出現させ、離れたら片づける。
const MAX := 56
var list: Array[Creature] = []
var planet: Planet
var wait := 0.0              # 次の出現まで

func clear() -> void:
	for c in list:
		if is_instance_valid(c): c.free()
	list.clear()
	planet = null

func _spawn(p: Planet, me: Vector3) -> void:
	var up := me.normalized()
	var t := up.cross(Vector3(.3, .7, .64)).normalized().rotated(up, randf() * TAU)
	var at := (up + t * randf_range(28, 150) / p.R).normalized()
	var kinds := Species.of(p.body.theme); var eco := p.ecotope(at)   # まず場所を決め、そこのエコトープに暮らす種から選ぶ。合う種がいない星では、どの種でも
	if kinds.is_empty(): return   # 生き物のいない星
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

# at から r 以内の生き物が驚いて逃げる。safe(向き) が真になる所にいるものは、逃げなくてよい
func scatter(at: Vector3, r: float, safe := Callable()) -> void:
	for c in list:
		if c.pos.distance_to(at) < r and not (safe and safe.call(c.pos.normalized())): c.panic(at)

func tick(p: Planet, me: Vector3, dt: float, loud: bool) -> void:
	if planet != p:
		clear(); planet = p
	wait -= dt
	if wait < 0 and list.size() < (MAX / 3 if Controls.light else MAX):
		wait = .08
		_spawn(p, me)
	for c in list.duplicate():
		if c.pos.distance_to(me) > 260: c.queue_free(); list.erase(c)
		else: c.roam(p, me, dt, loud)

# 手の届く生き物
func in_reach(me: Vector3) -> Creature:
	for c in list:
		if c.pos.distance_to(me) < c.reach(): return c
	return null
