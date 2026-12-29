class_name Gate extends Node3D
# 空中に水平に開く陣と、その真下へ落ちる光と影。中心から外へ描かれ、CORE の内側から物を押し出し、縁からほどけて消える。
# 使う側は、開き具合を show_at で毎コマ伝えるだけ。陣の面より上に残る物は、使う側が cut で切って隠す (shaders/meteor.gdshader)
const CORE := .68   # 陣の半径のうち、物が抜ける所の割合 (crag.gdshaderinc と同じ)
var disc: MeshInstance3D; var glow: MeshInstance3D

# to の中の点 at に、up を上にして、半径 r で置く。drop は光と影を落とす地面の高さ (at から下へ何 m か)
static func make(to: Node3D, at: Vector3, up: Vector3, r: float, drop: float, col: Color) -> Gate:
	var n := Gate.new(); n.transform = Transform3D(Fx.toward(up), at); to.add_child(n)
	n.disc = Fx.part(n, Fx._keep("plane", func(): var p := PlaneMesh.new(); p.size = Vector2(2, 2); return p), "gate", col); n.disc.scale = Vector3.ONE * r
	n.glow = Fx.part(n, Fx._keep("cube", func(): var b := BoxMesh.new(); b.size = Vector3.ONE * 2; return b), "gatecast", col)
	n.glow.scale = Vector3(r, drop * .6, r); n.glow.position.y = -drop   # 陣の面までは届かせない
	return n

# open 開き、hot 中心の焼け、gone ほどけ、close 落ちる物の近さ。どれも 0..1
func show_at(open: float, hot: float, gone: float, close := 0.0) -> void:
	for n in [disc, glow]: Fx.put(n, "open", open); Fx.put(n, "hot", hot); Fx.put(n, "gone", gone)
	Fx.put(glow, "close", close); disc.visible = gone < 1

# 初めて開く瞬間に描き方の支度で止まらないよう、見えない大きさで描き続けておく (core/main.gd の見えない灯りと同じ)
static func warm(cam: Node3D) -> void: make(cam, Vector3(0, 0, -2), Vector3.UP, 1e-5, 1e-5, Color.WHITE)
