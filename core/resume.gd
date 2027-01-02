class_name Resume
# ページが読み込み直されても、いた所から続ける。スマホのブラウザは、メモリが足りないとページを黙って止め、開き直す。
# 控えは sessionStorage に置く。書いた時にもう残っていて、画面が止まらず、開き直した同じタブだけに残る。だから、新しく開いた時は、いつもどおり街から始まる。旅の記録 (progress.gd) とは別
const EVERY := 4000          # 控えを取る間隔 (ミリ秒)。本物の時計で数える。遊びの時計は、コマが遅いと遅れる
const LAND := 3              # 地面を変えたら上げる。違う地面での控えは使わず、東京の外から始める。水の中や岩の中に出さないため
const SOON := 180000          # 開いてからこの時間 (ミリ秒) のうちに、また止められたら「続けて」と数える
var _next := 0
var _until := 0               # ここまでに止められたら、続けて。0 なら、もう過ぎた
var _g: Game
var _hidden: JavaScriptObject

# 前の続きを読む。なければ {}
func open(g: Game) -> Dictionary:
	if not OS.has_feature("web") or not g.progress.save_enabled: return {}
	_g = g; _until = Time.get_ticks_msec() + SOON
	# on: 遊んでいる途中か。隠れるか、閉じるか、自分で開き直せば 0 になる。1 のまま始まったら、前は途中で止められた。fell はその続いた回数
	var was = JavaScriptBridge.eval("(()=>{try{const s=sessionStorage;s.fell=s.on==='1'?+(s.fell||0)+1:0;s.on='1';addEventListener('pagehide',()=>{s.on='0'});return s.fell+'|'+(s.here||'')}catch(e){return ''}})()")
	_hidden = JavaScriptBridge.create_callback(func(_a): _turn()); JavaScriptBridge.get_interface("document").addEventListener("visibilitychange", _hidden)
	if not was is String or not was.contains("|"): return {}
	return heed(int(was.get_slice("|", 0)), was.substr(was.find("|") + 1))

# 続けて止められた回数で決める。2回からは軽い設定。3回からは、いた所そのものが重いとみて、控えを使わず東京の外から
func heed(fell: int, text: String) -> Dictionary:
	Controls.light = fell >= 2
	if fell >= 3: return {}
	var j = JSON.parse_string(text) if text != "" else null; return j if j is Dictionary else {}

func close() -> void: if _hidden: JavaScriptBridge.get_interface("document").removeEventListener("visibilitychange", _hidden)

func _turn() -> void:   # 隠れる時は、その場で控えを取る。隠れている間に止められたのは、数えない
	var away: bool = JavaScriptBridge.eval("document.hidden") == 1
	if away: _write()
	JavaScriptBridge.eval("try{sessionStorage.on='%d'}catch(e){}" % int(not away))

func tick() -> void:
	if _g == null: return
	var now := Time.get_ticks_msec()
	if _until > 0 and now > _until: _until = 0; JavaScriptBridge.eval("try{sessionStorage.fell='0'}catch(e){}")
	if now > _next: _next = now + EVERY; _write()

func _write() -> void:
	var d := pack(_g); if d.is_empty(): return
	JavaScriptBridge.eval("try{sessionStorage.here=%s}catch(e){}" % JSON.stringify(JSON.stringify(d)))

static func _list(v: Vector3) -> Array: return [v.x, v.y, v.z]
static func _spot(d: Dictionary, k: String) -> Vector3:   # 読めなければ INF
	var a: Array = d[k] if d.get(k) is Array else []; return Vector3(float(a[0]), float(a[1]), float(a[2])) if a.size() == 3 else Vector3.INF

# いまの場所、向き、時刻。乗り降りの途中なら {}
static func pack(g: Game) -> Dictionary:
	if not g.mode in [Game.Mode.WALK, Game.Mode.FLY] or g.near == null: return {}
	var w := g.walker; var o := g.near.position; var foot := g.on_foot()
	var name_ := g.magic.outer.name if g.magic.nook else g.magic.current.name   # 中だけの技は控えず、外で選んでいた技を残す
	if g.near.lumen and g.near.lumen.inside(): var c := g.near.lumen.well; return {"land": LAND, "walk": true, "clock": g.clock, "spell": name_, "at": _list(c.mouth + c.out * 9), "face": _list(-c.out), "pitch": 0.0}   # 別世界の中からは、洞窟の前へ
	if g.near.aloft and g.near.aloft.inside(): var a := g.near.aloft; return {"land": LAND, "walk": true, "clock": g.clock, "spell": name_, "at": _list(a.outside()), "face": _list(-a.well.out), "pitch": 0.0}   # 別世界の中からは、裂け目の前へ
	return {"land": LAND, "walk": foot, "clock": g.clock, "spell": name_, "at": _list((w.pos if foot else g.bird.position) - o), "face": _list(w.facing if foot else -g.bird.basis.z), "pitch": w.pitch}

# 控えの場所へ置く。飛んでいたなら、鳥の背から。控えが使えないか、宇宙が開いていた頃の、よその星や宇宙の控えなら false
static func return_to(g: Game, d: Dictionary) -> bool:
	if int(d.get("land", 0)) != LAND: return false
	var walk: bool = d.get("walk", false) == true; var old: bool = not walk and d.has("ship")   # 鳥に替わる前の控えは、飛んでいた所を別の名で持つ
	var at := _spot(d, "ship" if old else "at"); var face := _spot(d, "nose" if old else "face")
	if d.get("sys", 1) != 1 or d.get("p", Galaxy.EARTH) != Galaxy.EARTH or not (at.is_finite() and face.is_finite()) or at.length() < 1: return false
	var p: Planet = g.planets[0]; var w := g.walker; var up := at.normalized()
	if not walk and at.length() > p.R + Loft.TOP + 50 or face.length() < .1: return false
	var kin := g.magic.spells.filter(func(q): return q.name == d.get("spell"))
	if not kin.is_empty(): g.magic.outer = kin[0]; g.magic.current = kin[0]
	g.clock = float(d.get("clock", 0.0)); g.near = p
	if walk:
		w.place(p.position + up * (p.R + p.deck(up, at.length())), face); w.pitch = float(d.get("pitch", 0.0))
		g.cam.fov = 75; g.mode = Game.Mode.WALK; p.prepare_ground(w.eye(p).origin - p.position)
	else:
		g.bird.ride(); g.bird.position = p.position + at; g.bird.basis = Basis.looking_at(face, up if absf(face.normalized().dot(up)) < .99 else up.cross(Vector3(.3, .8, .5))); g.bird.speed = 60
		g.mode = Game.Mode.FLY; p.prepare_ground(at)
	g.shift_origin(w.pos if walk else g.bird.position); return true
