class_name Loft
# 飛べる高さの決まり。乗り物でも生き物でも、向きと速さを渡せば同じように使える。
# 見えない壁はない。上がれる速さが、残りの高さに合わせてしだいに小さくなり、前へ進んだまま、ひとりでに水平になる
const TOP := 1100.0          # 海面からの高さ (m)。雲は 456 m。ここからは、雲の上に、丸い大地と、うっすらと星が見える
const EASE := .7             # 1秒に、残りの高さのどれだけまで上がれるか
const SINK := 80.0           # 上に出すぎていたら、いちばん速くてこの速さで下がる

# あとどれだけ昇れるか (m)。もう上にいれば負
static func room(p: Planet, pos: Vector3) -> float: return p.R + TOP - pos.distance_to(p.position)

# 速さのうち、上がりすぎる分だけを抑える
static func hold(vel: Vector3, up: Vector3, left: float) -> Vector3: return vel - up * maxf(0, vel.dot(up) - maxf(left * EASE, -SINK))

# 上がれる分より鼻先が上を向いていたら、ゆっくり水平へ戻す。真上を向いていても、来た向きへ起きなおる
static func level(way: Basis, up: Vector3, left: float, speed: float, dt: float) -> Basis:
	var over := asin(clampf(-way.z.dot(up), -1, 1)) - asin(clampf(left * EASE / maxf(speed, 1), 0, 1))
	return way if over <= 0 else (Basis(way.x, -over * (1 - exp(-4 * dt))) * way).orthonormalized()
