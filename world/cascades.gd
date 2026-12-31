class_name Cascades
# 名のある滝ごとの形の数字。それぞれの数字の意味は cascade.gd の初めに書いてある。ここにない滝は、cascade.gd の初めの値のまま
static func named(who: String) -> Cascade:
	var c := Cascade.new()
	match who:
		"エンジェルフォール":   # 切り立った卓状の岩山の縁から、細い一筋がとても高く落ち、途中で霧にほどける
			c.lip = 172; c.skirt = Vector2(64, 30); c.rim = [172, 177, 190, 203, 204, 196, 188, 182, 180, 180, 180, 180, 180]; c.heart.y = -150; c.span = 170; c.chutes = [Vector2(.01, .027)]; c.flank = Vector2(.6, 1.95); c.table = Vector2(110, 250); c.stream = Vector3(300, 90, 6); c.wind = 20; c.turn = 2.09; c.river = Vector2(10, 5); c.mist = 1
			c.land = {"top": 5.0, "swell": 9.0, "back": 0.0, "side": 0.0, "stair": 7.0}; c.pool.y = 52; c.girth = Vector2(23, 1); c.deep = 5; c.splash = 9
			c.rocks = [Vector3(-19, 5.5, 34), Vector3(17, 4.2, 31), Vector3(25, 3.0, 47), Vector3(-26, 3.6, 50), Vector3(-9, 2.6, 27), Vector3(20, 2.4, 66)]
		"ナイアガラの滝":   # 低く平らな台地が、馬のひづめの形にえぐれ、その縁いっぱいから厚い水が落ちる
			c.lip = 25; c.rim = [108, 145, 171, 168, 156, 146, 138, 132, 130, 130, 130, 130, 130]; c.heart.y = -110; c.chutes = [Vector2(0, .424)]; c.span = 140; c.river = Vector2(34, 74)
			c.land = {"top": 1.6, "swell": 1.6, "back": 1.5, "side": 0.0, "stair": 1.0}; c.sink = 12; c.turn = .73; c.flank = Vector2(.62, 1.3); c.table = Vector2(20, 100); c.stream = Vector3(260, -70, 3); c.pool.y = 50; c.girth = Vector2(36, 1.34)
			c.rocks = [Vector3(-60, 3.2, 52), Vector3(61, 4.0, 50), Vector3(55, 2.4, 61), Vector3(-54, 2.0, 63), Vector3(-9, 1.8, 13), Vector3(12, 2.2, 12)]
		"プリトヴィツェ":   # 緑に覆われた低い崖が段になり、段ごとに湖をためて、堰のあちこちから細い水が落ち、下の湖へ続く
			c.lip = 38; c.steps = [Vector3(33, 13, .2), Vector3(23.5, 21, -.2), Vector3(17, 15, .15)]; c.spans = [Vector2(-2, .4), Vector2(-2, 2), Vector2(-.06, 2)]; c.lakes = true; c.green = .8; c.shrubs = 170; c.turn = PI
			c.rim = [118, 119, 126, 138, 142, 138, 134, 130, 128, 126, 125, 125, 125]; c.heart.y = -100; c.span = 125; c.river = Vector2(14, 60); c.splash = 1
			c.chutes = [Vector2(-.47, .02), Vector2(-.27, .075), Vector2(.02, .022), Vector2(.14, .014), Vector2(.52, .07)]   # 太い滝が、段ごとに違う所から落ちる。いちばん大きいのは、左の途切れた段の所で、湖から滝つぼまで一度に落ちる
			c.spills = [[Vector2(-.56, .045), Vector2(-.36, .015), Vector2(-.06, .055), Vector2(.21, .018)], [Vector2(-.5, .013), Vector2(-.22, .095), Vector2(.1, .025), Vector2(.33, .05), Vector2(.64, .014)], [Vector2(.18, .07), Vector2(.36, .015), Vector2(.53, .032)]]
			c.land = {"top": 2.0, "swell": 3.0, "back": 3.0, "side": 0.0, "stair": 1.5}; c.flank = Vector2(.72, 1.4); c.table = Vector2(40, 190); c.stream = Vector3(260, 60, 1); c.pool.y = 50; c.girth = Vector2(31, 1.35); c.deep = 5
			c.rocks = [Vector3(-39, 2.6, 36), Vector3(41, 3.0, 40), Vector3(-30, 1.8, 29), Vector3(28, 2.0, 31)]
		"グトルフォス":   # 雪の野を来た幅の広い川が、斜めに削がれた段で受けられ、向きを変えて、野にえぐれた峡谷へもう一度落ちる
			c.lip = 34; c.sink = 12; c.steps = [Vector3(19, 24, .75)]; c.taper = true; c.wane = Vector3(-52, -125, 25); c.rim = [112, 116, 138, 160, 162, 152, 144, 138, 134, 132, 130, 130, 130]; c.heart.y = -100; c.span = 135; c.chutes = [Vector2(-.02, .29)]; c.river = Vector2(16, 36); c.splash = 10
			c.land = {"top": 2.4, "swell": 3.0, "back": 3.0, "side": 0.0, "stair": 2.0}; c.flank = Vector2(.62, 1.35); c.table = Vector2(40, 190); c.stream = Vector3(280, 80, 1); c.pool.y = 48; c.girth = Vector2(31, 1.1); c.deep = 6
			c.rocks = [Vector3(-34, 4.4, 36), Vector3(36, 3.6, 40), Vector3(-39, 2.6, 48), Vector3(29, 2.4, 27), Vector3(41, 2.2, 54), Vector3(-22, 2.2, 24)]
		"イグアスの滝":   # 横に長い崖に、岩と緑で分かれた幾筋もの流れが並び、段で受けられて二度落ちる
			c.lip = 47; c.steps = [Vector3(21, 15, 0)]; c.rim = [122, 127, 137, 148, 146, 140, 134, 130, 128, 126, 125, 125, 125]; c.heart.y = -100; c.span = 130; c.river = Vector2(40, 88); c.splash = 1.5; c.shrubs = 100; c.green = .6
			c.chutes = [Vector2(-.56, .046), Vector2(-.43, .055), Vector2(-.277, .031), Vector2(-.178, .041), Vector2(-.012, .084), Vector2(.141, .026), Vector2(.232, .041), Vector2(.367, .064), Vector2(.53, .045)]
			c.land = {"top": 2.0, "swell": 3.0, "back": 3.0, "side": 0.0, "stair": 3.0}; c.flank = Vector2(.72, 1.4); c.table = Vector2(40, 170); c.stream.z = 4; c.girth = Vector2(33, 1.4)
			c.rocks = [Vector3(-44, 4.6, 41), Vector3(47, 5.4, 44), Vector3(-29, 3.0, 37), Vector3(19, 3.4, 34), Vector3(33, 2.4, 40), Vector3(-9, 2.2, 32), Vector3(-55, 2.8, 57)]
	return c
