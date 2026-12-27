extends "res://tests/magic.gd"
# 撮影用の土台。tests/shot/run.sh から呼ぶ。画像は build/shot/ に <撮影名>_<名前>.png で残る
func frames(n: int) -> void:   # 窓が前面にないと開く一時停止を、閉じ続ける
	for i in n:
		if g and g.hud and g.hud.menu.visible: g.hud.menu.close()
		await process_frame

func shot(n: String) -> void:
	await frames(2); root.get_texture().get_image().save_png("%s_%s.png" % [OS.get_environment("SHOT_OUT"), n])

# 地球の草原に降り、船が写り込まない所まで離れて立つ。生き物と敵は勝手には出ない
func start() -> void:
	await boot()
	m = g.magic; earth = planet("地球"); spot = meadow(earth, Planet.latlon(50, 60))
	await land(earth, spot)
	g.fauna.wait = 1e9; g.monsters.wait = 1e9; g.hud.help = false
	await stand(here() + here().cross(Vector3.UP).normalized() * 80); await secs(1)

# 目の前 far m に敵を一体出し、歪みから出きるのを待って、体の中ほどを見る。襲ってはこない
func pose(k: String, far: float) -> Monsters.Foe:
	g.monsters.clear(); var d := (here() + g.walker.facing * far).normalized()
	var f := g.monsters.spawn(earth, k, d * (earth.R + earth.ground(d)), -g.walker.facing); f.slam = 1e9; f.held = 1e9   # bite を大きくすると姿が前へ飛んで写らない
	await secs(Monsters.EMERGE + .9); await look(f.pos + f.pos.normalized() * f.big() * f.tall * .5)
	return f
