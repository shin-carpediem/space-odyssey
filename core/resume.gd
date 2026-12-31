class_name Resume
# ページが読み込み直されても、いた所から続ける。スマホのブラウザは、メモリが足りないとページを黙って止め、開き直す。
# 控えは sessionStorage に置く。書いた時にもう残っていて、画面が止まらず、開き直した同じタブだけに残る。だから、新しく開いた時は、いつもどおり街から始まる。旅の記録 (progress.gd) とは別
const EVERY := 4000          # 控えを取る間隔 (ミリ秒)。本物の時計で数える。遊びの時計は、コマが遅いと遅れる
const SOON := 180000          # 開いてからこの時間 (ミリ秒) のうちに、また止められたら「続けて」と数える
var _next := 0
var _until := 0               # ここまでに止められたら、続けて。0 なら、もう過ぎた
var home := false             # 続けて3回止められた。いた所そのものが重いので、東京の外から始める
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

# 続けて止められた回数で決める。2回からは軽い設定。3回からは、控えも使わない
func heed(fell: int, text: String) -> Dictionary:
	Controls.light = fell >= 2; home = fell >= 3
	if home: return {}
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

# いまの場所、向き、船、時刻。乗り降りやワープの途中なら {}
static func pack(g: Game) -> Dictionary:
	if not g.mode in [Game.Mode.WALK, Game.Mode.FLY] or g.near == null: return {}
	var s := g.ship; var w := g.walker; var o := g.near.position
	return {"sys": g.progress.sys_id, "p": g.planets.find(g.near), "walk": g.on_foot(), "clock": g.clock, "spell": g.magic.current.name,
		"at": _list(w.pos - o), "face": _list(w.facing), "pitch": w.pitch, "ship": _list(s.position - o), "nose": _list(-s.basis.z), "top": _list(s.basis.y), "pit": s.cockpit}

# その星系にもう居て、控えの場所へ置く。控えが使えなければ false
static func return_to(g: Game, d: Dictionary) -> bool:
	var i := int(d.get("p", -1)); var walk: bool = d.get("walk", false) == true
	var at := _spot(d, "at"); var face := _spot(d, "face"); var berth := _spot(d, "ship"); var nose := _spot(d, "nose"); var top := _spot(d, "top")
	if i < 0 or i >= g.planets.size() or not (at.is_finite() and face.is_finite() and berth.is_finite() and nose.is_finite() and top.is_finite()): return false
	var p: Planet = g.planets[i]; var s := g.ship; var w := g.walker
	if walk and not p.landable or nose.cross(top).length() < .1: return false
	var kin := g.magic.spells.filter(func(q): return q.name == d.get("spell"))
	if not kin.is_empty(): g.magic.current = kin[0]
	g.clock = float(d.get("clock", 0.0)); g.near = p
	s.idle(); s.position = p.position + berth; s.basis = Basis.looking_at(nose, top); s.cam_rot = s.quaternion; s.cockpit = d.get("pit", true) == true
	if walk:
		var up := at.normalized(); s.show_outside(); w.place(p.position + up * maxf(at.length(), p.R + p.deck(up, at.length())), face); w.pitch = float(d.get("pitch", 0.0))
		g.cam.fov = 75; g.mode = Game.Mode.WALK; g.settle_ship(); p.prepare_ground(w.eye(p).origin - p.position)
	else:
		g.mode = Game.Mode.FLY
		if p.landable: p.prepare_ground(berth)
	g.shift_origin(w.pos if walk else s.position); return true
