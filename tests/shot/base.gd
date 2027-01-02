class_name ShotStage extends "res://tests/magic.gd"
# 撮影用の土台。確認用に書き出したWeb版では、ゲームの代わりにこれが動く (project.godot の main_loop_type.shot)。
# アドレスの ?scene=撮影名 で tests/shot/撮影名.gd を選び、その run(この土台) を呼ぶ。画像は build/shot/ に <撮影名>_<名前>.png で残る
func run() -> void:
	await frames(2)
	if current_scene: current_scene.free(); await frames(2)   # 勝手に始まった本編を片づける。二つ動くと、太陽も HUD も二重になる
	await load("res://tests/shot/%s.gd" % arg("scene")).new().run(self)


func frames(n: int) -> void:   # マウスを捕まえられないと開く一時停止を、閉じ続ける
	for i in n:
		if g and g.hud and g.hud.menu.visible: g.hud.menu.close()
		await process_frame

# 撮影ごとの指定。 ARGS='KIND=石番兵&FAR=4' tests/shot/run.sh one のように渡す
func arg(k: String, fallback := "") -> String:
	var v = JavaScriptBridge.eval("new URLSearchParams(location.search).get('%s')" % k)
	return str(v) if v != null else fallback

func shot(n: String) -> void:
	await frames(2); print("SHOT:" + n)   # ブラウザの外から撮ってもらい、撮れたと知らされるまで待つ
	var from := Time.get_ticks_msec()
	while Time.get_ticks_msec() - from < 120000:   # コマの数で待つと、混んだ時に写真が遅れ、次の場面が写る
		if JavaScriptBridge.eval("window.__shot === '%s'" % n): return
		await process_frame

# 地球の草原に降り、鳥が写り込まない所まで離れて立つ。生き物と敵は勝手には出ない
func start() -> void:
	await boot()
	m = g.magic; earth = planet("地球"); spot = meadow(earth, Planet.latlon(50, 60))
	await land(earth, spot)
	g.fauna.wait = 1e9; g.monsters.wait = 1e9; g.hud.help = false
	await stand(here() + here().cross(Vector3.UP).normalized() * 80); await secs(1)

# 目の前 far m に敵を一体出し、歪みから出きるのを待って、体の中ほどを見る。その場から動かない
func pose(k: String, far: float) -> Monsters.Foe:
	g.monsters.clear(); var d := (here() + g.walker.facing * far).normalized()
	var f := g.monsters.spawn(earth, k, d * (earth.R + earth.ground(d)), -g.walker.facing); f.held = 1e9
	await secs(Monsters.EMERGE + .9); await look(f.pos + f.pos.normalized() * f.big() * f.tall * .5)
	return f
