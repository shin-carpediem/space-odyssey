extends "res://tests/intro.gd"
# 登場の場面の途中で、一時停止、地図、移動、攻めがあっても壊れないか
func parts() -> void: await breaks(); await hits()

func breaks() -> void:
	title = "途中で一時停止"; await enter(); await secs(1.5); var was := g.walker.eye(p).translated(-p.position); g.hud.menu.open(); await frames(20); var t := i.t; await frames(20); check(i.on and i.t == t, "場面も止まる"); g.hud.menu.close(); await frames(5); check(i.on and i.t > t and not g.hud.book.visible, "閉じると、続きから"); await until(func() -> bool: return not i.on, 9); await frames(2); check(g.hud.book.visible, "終われば、ふつうの画面"); same(eye(), was, "一時停止の後")
	title = "途中でタブを隠す"; await enter(); await secs(1.5); was = g.walker.eye(p).translated(-p.position); g.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT); await frames(20); t = i.t; check(g.hud.menu.visible, "一時停止になる"); await frames(20); check(i.on and i.t == t, "隠れている間は進まない")
	g.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN); g.hud.menu.close(); check(await until(func() -> bool: return not i.on, 9), "戻って閉じれば、止まったままにならず、終わる"); await frames(2); check(g.hud.book.visible, "ふつうの画面に戻る"); same(eye(), was, "タブを戻した後")
	title = "途中で地図"; await enter(); await secs(1.5); was = g.walker.eye(p).translated(-p.position); g.hud.atlas.open(); await frames(5); g.hud.atlas.close(); await frames(3); check(i.on, "閉じると、続きから"); await secs(.6); await tap(KEY_Q); await secs(1.2); check(not i.on and g.hud.book.visible, "飛ばすと、ふつうの画面に戻る"); same(eye(), was, "地図の後")
	title = "途中で移る"; await enter(); await secs(1.5); g.travel.go(p, Travel.ruin(p, n)); await frames(3); check(not i.on and (ward() == null or ward().visible), "場面は残らない"); await until(func() -> bool: return g.on_foot() and g.hud.veil == 0, 20); check(eye().origin.distance_to(g.walker.eye(p).origin - p.position) < .06 and g.hud.book.visible, "着いた所から見ている")
	g.monsters._known.clear(); g.monsters.clear(); g.monsters.facing = null; g.walker.facing = (at(44) - (g.walker.pos - p.position)).normalized(); press(KEY_W, true); await until(func() -> bool: return g.walker.pos.distance_to(p.position + at(44)) < 2, 9); g.walker.facing = -n.basis.z; check(await until(func() -> bool: return i.on, 9), "移って着いた所から、歩いて出会っても流れる"); press(KEY_W, false); await secs(.6); await tap(KEY_Q); await secs(1.2)
	title = "すぐ出る"; await enter(); await secs(.6); await tap(KEY_Q); await secs(1); g.walker.facing = n.basis.z; press(KEY_W, true); await secs(3); press(KEY_W, false); check(not i.on and p.gloom_at(g.cam.position - p.position) == 0, "外へ出られる")

func hits() -> void:
	title = "攻め"; await enter(); await secs(1); var w := ward(); var hp := w.hp; g.monsters._hit(w, 1e6, 500); Assault.toss(g, n.basis.x, 1.0); await frames(3)
	check(w.hp == hp and w.stage == 0, "場面の間は、前に放った技も効かない"); check(g.walker.vel.length() < .01, "人も飛ばされない"); await tap(KEY_Q); await secs(1.2); Assault.toss(g, n.basis.x, 1.0); check(g.walker.vel.length() < .01, "終わってすぐも"); await secs(1.6); Assault.toss(g, n.basis.x, .2); check(g.walker.vel.length() > 5, "その後は、いつもどおり")
