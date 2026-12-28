extends RefCounted
# 技の一覧の見た目。選ぶ技を変えながら撮る。 tests/shot/run.sh hud
func run(t: ShotStage) -> void:
	await t.start()
	for i in [0, 5, 7, 9]: t.g.magic.current = t.g.magic.spells[i]; await t.secs(.3); await t.shot("%d" % i)
