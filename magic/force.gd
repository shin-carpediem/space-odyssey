class_name Force
# 一つの技の力が、大地と、その上のものへ届く、ただ一つの出口。壊す・えぐる・追い散らす・火を放つのは、みなここを通す。

var p: Planet

func _init(planet: Planet) -> void: p = planet

# at から r 以内の、まだ壊れていないもの
func targets(at: Vector3, r: float) -> Array: return p.things_near(at, r).filter(func(f): return not p.scars.has(f.id))

func dig(at: Vector3, r: float, depth: float) -> void: p.dig(at, r, depth)
func wreck(at: Vector3, r: float) -> void: p.wreck(at, r)

# 逃げるべき所を告げる。戻り値を calm に渡すと、取り消す
func warn(up: Vector3, r: float) -> Array:
	var zone := [up, r]; p.falling.append(zone); return zone
func calm(zone: Array) -> void: p.falling.erase(zone)
func scatter(fauna: Fauna, at: Vector3, r: float) -> void: fauna.scatter(at, r)

func fire(at: Vector3, size: float, sec: float, wait := 0.0) -> void: Fx.fire(p, at, size, sec, wait)

# 力が当たって止まる面。dir は星の中心からの向き
func floor_at(dir: Vector3) -> Vector3: return dir * (p.R + p.ground(dir))
