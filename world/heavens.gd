class_name Heavens extends Node3D
# 空・太陽・星・霧。カメラの位置から、日の向きと大気の濃さを決める。夜はなく、どこでも日中
# ブラウザ用の描画方式は光を画面の色のまま足し合わせるので、強さを換算する(shaders/screen.gdshaderinc と対)
var sun := DirectionalLight3D.new()
var env := Environment.new()
var _sky := Shape.shader("sky")
# 地表の空気に舞うもの。星の種類ごとに [色, 上向きの加速, 風の速さ, 粒の大きさ]: 綿毛と葉、光の胞子、雪、砂
const AIR := {"terra": [Color(.9, .95, .6, .75), -.15, 1.6, .05], "exotic": [Color(.6, .95, 1, .9), .25, .7, .06], "ice": [Color(1, 1, 1, .9), -1.6, 2.5, .06], "desert": [Color(.85, .7, .45, .6), -.1, 8.0, .04]}
var air := CPUParticles3D.new()
const NOOK := 2.2            # 隅の陰 (SSAO) の強さ
const HAZE_H := 220.0       # 靄の濃さが 1/e になる高さ
static var weather := true   # 雨を降らせるか (テストでは切る)
var _bolt := 0.0             # 稲光の残り
var dread := 0.0             # 巨神が近くにいる気配 0〜1。空が暗み、雷が鳴る
var gale := 0.0              # 砂嵐・吹雪の強さ 0〜1
var snow := 0.0              # そのうち、地球の吹雪の強さ 0〜1
var _blizzard := Blizzard.new()
var bright := 0.0            # 空の明るさ 0〜1。大気の底が1、宇宙と洞窟の奥は0
var rain := 0.0              # 雨の強さ 0〜1。ふだんは 0 (shower)

func _init() -> void: sun.directional_shadow_max_distance = 350   # スマホでは main.gd の _fit_scale が縮める
func _ready() -> void:
	sun.shadow_enabled = true
	add_child(sun)
	var sky := Sky.new()
	sky.sky_material = _sky
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.glow_enabled = true
	env.glow_intensity = .5; env.glow_bloom = .04; env.glow_hdr_threshold = 1.1
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.ssao_enabled = true
	env.ssao_radius = 1.6; env.ssao_intensity = NOOK
	env.adjustment_enabled = true; env.adjustment_saturation = .9; env.adjustment_contrast = 1.07   # 少しだけ彩度を抑えて、写真のような落ち着きに
	sun.light_angular_distance = .6   # 影のふちが遠いほどぼける
	env.fog_enabled = true
	env.fog_sky_affect = 0
	env.fog_density = 0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var am := StandardMaterial3D.new(); am.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; am.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	am.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; am.vertex_color_use_as_albedo = true; am.billboard_keep_scale = true; am.albedo_texture = Fx._spark()
	var quad := QuadMesh.new(); quad.material = am
	air.mesh = quad; air.amount = 90; air.lifetime = 7; air.local_coords = false; air.emitting = false
	air.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX; air.emission_box_extents = Vector3(22, 9, 22); air.spread = 25
	air.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(air)
	add_child(_blizzard)
	_sky.set_shader_parameter("moon", MOON.normalized())

# 隅の陰を k 倍に。陰は透ける光の上にも掛かるので、光の矢を放つ間だけ、草の陰が矢に粒になって出ないよう消す (magic/volley.gd)
func shade(k: float) -> void: env.ssao_intensity = NOOK * k

const MOON := Vector3(-.26, .89, .37)       # 青空にうっすら見える月の向き (sky.gdshader)
var crypt := 0.0   # 神殿のまわりの薄暗さ 0〜1。main が毎コマ入れる
var shelter := 0.0   # 石室の奥にいる度合い 0〜1。同上。中の暗さは石の側 (shaders/crypt.gdshaderinc) が作るので、ここでは外の景色を変えない
# どこに立っても日中にする。太陽は空に止まっていて、その土地から見た高さが LOW〜HIGH を外れる所でだけ、遅れずについてくる。だから歩く間、影は動かない。
# 扉や地図で遠くへ移ったら (leap) MID に置き直す。幅のまん中なので、着いた街を歩き回るあいだも動かない。up: 立つ所の上向き、to: いまの太陽の向き
const LOW := .574; const MID := .743; const HIGH := .883   # 高さの正弦。35°、48°、62°
static func daylit(up: Vector3, to: Vector3, leap := false) -> Vector3:
	var e := up.dot(to); if not leap and e >= LOW and e <= HIGH: return to
	var flat := to - up * e; if flat.length() < .01: flat = up.cross(Vector3(.3, .8, .52))
	var high := MID if leap else clampf(e, LOW, HIGH)
	return up * high + flat.normalized() * sqrt(1 - high * high)
var _up := Vector3.ZERO
func lead(star: Node3D, p: Planet, eye: Vector3) -> void:   # 太陽の置き場所は、毎コマここだけで決める。光も空も影も、みなその向きを読む
	var up := (eye - p.position).normalized(); var at := star.position - p.position; var far := at.length(); var to := at / far
	var day := daylit(up, to, up.distance_to(_up) > .05); _up = up
	if day != to: star.position = p.position + day * far

# eye: カメラの位置、light: 恒星の位置 。戻り値は、灯りが要る暗さか
func update(eye: Vector3, near: Planet, alt: float, light: Vector3, star_col: Color, planets: Array[Planet]) -> bool:
	var a := 0.0                 # 大気の濃さ
	var col := Color.BLACK
	var up := Vector3.UP
	if near and near.landable and near.body.atmo != Color.BLACK:
		up = (eye - near.position).normalized()
		a = clampf(1.25 - (eye.distance_to(near.position) - near.R) / (near.R * .4), 0, 1)   # 高さ 0.1R までは空がそのまま、0.5R で宇宙
		a = a * a * (3 - 2 * a)
		col = near.body.atmo
	var sdir := (light - eye).normalized()
	sun.look_at_from_position(Vector3.ZERO, -sdir, Vector3.UP if absf(sdir.y) < .95 else Vector3.RIGHT)
	var earth := near != null and near.body.map
	var deep := up.dot(-near.body.pos.normalized()) if near else 1.0; RenderingServer.global_shader_parameter_set("deep_sun", deep)   # 洞窟と石室の中だけは、場所ごとに決まった日の高さを読む。外が日中でも、中の暗さは変わらない
	var dim := shelter * smoothstep(-.12, -.3, deep) if earth else 0.0; var day := 1 - dim   # 夜はない。日の届かない洞窟と石室の奥だけ、暗さに慣れた目の、色の沈んだ見え方になる
	bright = a * day; Fx.day = bright
	var apart := near != null and near.lumen != null and near.lumen.inside()   # 光の街の中。外の天気も、綿毛も、星も届かない
	var kind: String = near.body.type if near and near.landable and alt < 80 and not apart else ""
	var cold := frost(near, up) if near and near.landable else 0.0
	if kind == "terra" and near.body.map and (absf(up.y) > .86 or cold > .5): kind = "ice"   # 地球の極地と氷河のあたりには、綿毛でなく雪が舞う
	var storm := smoothstep(.72, .86, .5 + .5 * sin(Time.get_ticks_msec() * .00002 + up.dot(Vector3(13, 7, 5)) * 9)) if weather and near and near.landable and a > .9 else 0.0
	var wet_sky: bool = near != null and near.body.type in ["terra", "exotic"]   # 雨が降る星
	var pour := shower(near, eye - near.position, get_process_delta_time()) if weather and wet_sky and near.landable else 0.0
	rain = lerpf(rain, pour * (1 - cold) if a > .9 else 0.0, .01); gale = lerpf(gale, storm * (1.0 if near and near.body.type == "desert" else cold), .01)   # 金星とトリトンでは砂嵐、地球の凍てつく土地では、雨の代わりに吹雪が吹く
	if apart: rain = 0.0; gale = 0.0
	snow = 0.0 if near and near.body.type == "desert" else gale
	air.visible = not apart; air.emitting = AIR.has(kind) and not (kind == "ice" and snow > .25)   # 吹雪の粒は Blizzard が描く
	if air.emitting:
		var c: Array = AIR[kind]
		var wet := rain > .25
		if wet: c = [Color(.82, .9, 1, .6), -45.0, 2.0, .3]   # 雨は縦に長い筋
		var wild := gale > .25 and not wet
		if wild: c = [c[0], c[1], c[2] * 9, c[3] * 1.6]   # 砂や雪が横なぐりに飛ぶ
		var n := 500 if wet else (400 if wild else 90)
		if air.amount != n: air.amount = n; (air.mesh as QuadMesh).size = Vector2(.08, 2.6) if wet else Vector2.ONE; air.lifetime = 1.1 if wet else (1.6 if wild else 7.0)   # 数を変えると粒が出直すので、変わるときだけ
		var wind := up.cross(Vector3(.3, .8, .52)).normalized()
		air.position = eye + up * 5 - wind * c[2] * 2; air.color = c[0]; air.gravity = up * c[1]; air.direction = wind
		air.initial_velocity_min = c[2] * .5; air.initial_velocity_max = c[2] * 1.4; air.scale_amount_min = c[3]; air.scale_amount_max = c[3] * 2.6
		var open := near.open_air(air.position - near.position); var out: Transform3D = open[0]; air.emission_box_extents.z = open[1]; air.basis = out.basis; air.direction = out.basis.inverse() * wind; air.position = near.position + out.origin   # 石室の屋根の下には、雨も綿毛も降らせない
	sun.light_energy = 1.15
	sun.light_color = star_col.lerp(Color.WHITE, .5)
	for k in [["atmo", a], ["atmo_col", Shape.v3(col)], ["up", up], ["sun", sdir], ["style", Themes.LOOK.get(near.body.theme, 0) if a > 0 else 0]]:
		_sky.set_shader_parameter(k[0], k[1])
	var haze := col * .75 * day   # shaders/air.gdshaderinc の地平の色に合わせる
	haze.a = 1
	var dens := a * (.00045 if near and near.body.clouds > .1 else .0003)
	if near and near.landable: var up_h := maxf(eye.distance_to(near.position) - near.R - maxf(near.sea, 0), 1.0) / HAZE_H; dens *= (1 - exp(-up_h)) / up_h   # 靄は低い所ほど濃い。見下ろす道のりの大半は澄んだ空気なので、上空からは地面の色が抜けて見える
	env.fog_light_color = haze; env.fog_density = dens
	env.ambient_light_color = Color(.35, .4, .55).lerp(col.lerp(Color.WHITE, .7), a * day)
	if earth: env.ambient_light_color = env.ambient_light_color.lerp(Color(.37, .45, .60), dim); env.adjustment_saturation = lerpf(.9, .62, dim)   # 暗い所では色が見分けにくい
	else: env.adjustment_saturation = .9
	RenderingServer.global_shader_parameter_set("sky_vivid", .9 / env.adjustment_saturation)   # 彩度を落とすのは地面だけ。空の色は残す
	env.ambient_light_energy = lerpf(lerpf(.12, .5, a), .55, a * day)
	var gloom := maxf(rain, dread)   # 雨雲か、巨神の気配で空が暗む
	_sky.set_shader_parameter("overcast", maxf(gloom, gale * (.8 if snow == 0 else 1.1)) * .9); RenderingServer.global_shader_parameter_set("wetness", rain)
	if gloom > .01:   # 雨雲の下: 日が陰り、遠くが白く煙る
		sun.light_energy *= 1 - .65 * gloom; dens *= 1 + 10 * rain + 2 * dread; haze = haze.lerp(Color(.5, .55, .6) * day, .7 * gloom); haze.a = 1
		env.fog_light_color = haze; env.fog_density = dens; env.ambient_light_energy *= 1 - .25 * gloom
		if gloom > .7 and randf() < .004:   # 遠くに雷が落ち、一瞬あたりが白む
			var le := eye - near.position; var side := up.cross(Vector3(.3, .8, .52)).normalized().rotated(up, randf() * TAU) * randf_range(150, 500)
			Fx.bolt(near, le + side + up * 320, (le + side).normalized() * (near.R + near.ground((le + side).normalized())), 5, Color(.8, .85, 1), .5, 5); _bolt = 1.0
	_bolt = maxf(0, _bolt - .08); env.ambient_light_energy += _bolt * 1.5
	var gust := smoothstep(.1, .7, snow) * smoothstep(160, 60, alt) * (1 - maxf(crypt, shelter))
	if near: _blizzard.blow(gust, eye - near.position, alt, up.cross(Vector3(.3, .8, .52)).normalized(), bright, get_process_delta_time())
	else: _blizzard.visible = false
	if gale > .01:   # 砂嵐・吹雪: 日が陰り、すぐ先も霞む
		var sand := snow == 0; var veil := Color(.58, .46, .3) if sand else Color(.085, .10, .125)   # 吹雪は、雪雲の空へ溶ける色。靄の色は、画面ではこれよりずっと明るく出る
		sun.light_energy *= 1 - .5 * gale; dens *= 1 + (14 if sand else 18) * gale; haze = haze.lerp(veil * day, (.8 if sand else 1.0) * gale); haze.a = 1
		env.fog_light_color = haze; env.fog_density = dens
	sun.light_energy *= 1 - crypt * .97; env.ambient_light_energy *= 1 - crypt * .9
	var lit := a * day   # 晴れた昼は日なたと日かげの差をはっきり付ける
	sun.light_energy *= lerpf(.55, .64, lit); env.ambient_light_energy = pow(env.ambient_light_energy, .4545) * lerpf(.88, .62, lit)   # 軽い描画(Compatibility)に合わせた明るさ
	RenderingServer.global_shader_parameter_set("air_col", Shape.v3(col)); RenderingServer.global_shader_parameter_set("air_sun", sdir); RenderingServer.global_shader_parameter_set("earthly", 1.0 if earth else 0.0)
	RenderingServer.global_shader_parameter_set("haze_col", Shape.v3(haze))
	RenderingServer.global_shader_parameter_set("sky_up", up); RenderingServer.global_shader_parameter_set("sky_col", Shape.v3(env.ambient_light_color * env.ambient_light_energy))   # 鋼に映り込む空
	RenderingServer.global_shader_parameter_set("haze_density", dens)
	RenderingServer.global_shader_parameter_set("atmo_amount", a)
	env.fog_light_color = Color(pow(haze.r, .2066), pow(haze.g, .2066), pow(haze.b, .2066))   # 木や岩にかかる標準の霧も、地面の霧 (haze) と同じ色に。軽い描画では色が一度余計に暗く直されるので、その分を戻しておく
	for p in planets:
		if p.atmo_mat: p.atmo_mat.set_shader_parameter("fade", 1.0 - (a if p == near else a * .6))
	return shelter > (.02 if deep < -.12 else .4)   # 日の届かない所では、入ってすぐ灯りが要る

# 雨の番。ふだんは晴れで、ときどき一度だけ降る。場所ごとの波で決めると、少し歩くだけで次の雨に入るので、遊ぶ人に付いた時計で数える。戻り値は、雨の強さ 0〜1
const SHOWER := 111.0           # 一度の雨の長さ (秒)
const CLEAR := Vector2(300, 1700)   # 雨と雨のあいだ (秒)。湿った土地ほど早く過ぎる
const ROAM := 1500.0            # これだけ移れば、別の空。降っていた雨は抜け、着いてすぐには降らない
const ARRIVED := 60.0           # 着いてから、少なくとも降らない秒数
var _dry := randf_range(CLEAR.x, CLEAR.y); var _pour := -1.0; var _sky_at := Vector3.ZERO; var _eye := Vector3.ZERO   # 次の雨まで / 降り出してからの秒 (降っていなければ -1) / この空に入った所 / 前のコマの目
var _damp := 1.0                # 時計の進む速さ。1 なら、全体の 1 割ほどが雨
func shower(p: Planet, at: Vector3, dt: float) -> float:
	var leap := at.distance_to(_eye) > 300; _eye = at
	if leap: rain = 0   # 扉や地図で移った先では、前の土地の雨を引きずらない
	if leap or at.distance_to(_sky_at) > ROAM:
		_sky_at = at; if _pour >= 0: _pour = -1; _dry = randf_range(CLEAR.x, CLEAR.y)
		_dry = maxf(_dry, ARRIVED)
		var up := at.normalized(); _damp = clampf(1 + 2 * p.moisture(up, p.lowness(p.natural_height(up))), .3, 1.9)
	if _pour < 0:
		_dry -= dt * (_damp if _dry > ARRIVED else 1.0)
		if _dry <= 0: _pour = 0; _sky_at = at
		return 0.0
	_pour += dt
	if _pour > SHOWER: _pour = -1; _dry = randf_range(CLEAR.x, CLEAR.y); return 0.0
	return smoothstep(.72, .86, .5 + .5 * cos((_pour - SHOWER / 2) * .02))

# 地球の、凍てつく土地の度合い 0〜1。極地と、名のある氷河のまわり。ときどきの吹雪は、ここだけに出る。どの街にもかからない広さ
static func frost(p: Planet, up: Vector3) -> float:
	if not p.body.map: return 0.0
	var most := smoothstep(.91, .96, absf(up.y))   # 北緯・南緯 65° から
	for at in p.glaciers: most = maxf(most, smoothstep(1100, 650, at.distance_to(up * at.length())))
	return most

# 吹雪の描き方を、始めに支度しておく (Fx.glimpse)
func warm(cam: Node3D) -> void: _blizzard.warm(Fx.glimpse(cam))
