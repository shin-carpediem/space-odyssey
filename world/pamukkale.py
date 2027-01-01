# パムッカレの丘の中の空洞を、一枚の面に焼く。結果は world/pamukkale.bin (world/pamukkale.gd が読む)
# 使い方: uv run -q --no-project --with numpy --with pyfqmr python world/pamukkale.py
# 座標は遺産の節。x が東、y が上。丘の外の形は world/pamukkale.gd の LEVEL と同じ式。入口のまわりだけは、外の面もここで作る
import numpy as np, struct, zlib, os, re
H = 1.0                                           # 升の幅 (m)
LO = np.array([-41., -26.6, -61.]); HI = np.array([71., 29., 50.])
HALL = np.array([12., -2., 14.]); FLOOR = -20.
WAY = np.array([                                  # 通路の床の道筋: x, y, z, 半幅, 高さ
	[72, .5, -9, 2.4, 9], [66, 1.0, -9.5, 1.9, 8.5], [61, 2.2, -10, 1.6, 7.5], [56, 1.7, -13, 2.0, 5.2], [47, .9, -21, 2.6, 5.3], [34, .3, -29, 3.0, 5.5], [22, 0, -27.5, 2.7, 5.3], [10, 0, -25, 2.7, 5.2],
	[-4, -.3, -25.5, 2.8, 5.3], [-17, -.7, -23.5, 2.8, 5.5], [-28, -1.2, -15, 2.9, 5.7], [-33.5, -1.7, -4, 3.0, 5.9], [-34, -2.2, 7, 3.0, 6.0], [-29, -2.8, 14.5, 3.0, 6.5], [-21, -3.2, 15.5, 3.6, 8]])
PASS = np.array([[10, -20, -6, 2.8, 5.5], [10, -20, -14, 2.8, 5.5], [8, -20, -21, 2.3, 4.6], [4, -20, -28, 2.6, 5.0], [2, -20, -34, 3.5, 6]])   # 大空間から、モンスターの広間へ
BEND = np.array([[20, -20, -3, 2.8, 5.5], [19.8, -20, -11, 2.5, 5.2], [18.3, -20, -15, 2.5, 5], [15, -20, -18, 2.5, 5], [11.5, -20, -20, 2.4, 4.8], [7.5, -20, -22, 2.3, 4.6]])   # 大歯車の東の床から、下の小さな歯車の裏を回って、PASS へ
MOUTH = (-28., 0.)                                # 入口のまわりで、外の面もここで作る範囲: z の両端。上は、四段めの壁の裾 RISE まで
STEPS = ((22., -14.), (32., -8.))                 # 街の載る段の、縁の x と高さ。works.gd の HOMES と同じ
RISE = (15., 37.5 + 15 / 8)                        # その裾の円: 中心の x と半径

def lattice(n, seed): return np.random.default_rng(seed).random((n, n, n), dtype=np.float32) * 2 - 1
_L = lattice(32, 7)
def noise(x, y, z):
	i = [np.floor(q).astype(np.int32) for q in (x, y, z)]; f = [(q - a).astype(np.float32) for q, a in zip((x, y, z), i)]; f = [q * q * (3 - 2 * q) for q in f]; o = 0
	for a in (0, 1):
		for b in (0, 1):
			for c in (0, 1): o = o + _L[(i[0] + a) & 31, (i[1] + b) & 31, (i[2] + c) & 31] * (f[0] if a else 1 - f[0]) * (f[1] if b else 1 - f[1]) * (f[2] if c else 1 - f[2])
	return o
def step(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def smin(a, b, k): h = np.clip(.5 + .5 * (b - a) / k, 0, 1); return b + (a - b) * h - k * h * (1 - h)

def outer(x, z):                                  # 丘の外の面の高さ
	o = np.minimum(-6, -6 - (np.hypot(x, z) - 62) * 2)
	for i in range(7): o = np.maximum(o, np.minimum(5. * i, 5. * i - (np.hypot(x - 5. * i, z) - (60 - 7.5 * i)) * 8 / 3))
	return o
def curve(p, n=14):                               # 点を通るなめらかな道
	q = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]]); t = np.linspace(0, 1, n, endpoint=False)[:, None]; o = []
	for i in range(1, len(q) - 2): a, b, c, d = q[i - 1:i + 3]; o.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t ** 2 + (3 * b - a - 3 * c + d) * t ** 3))
	return np.vstack(o + [p[-1:]])
def tube(x, y, z, path):                          # 縦長の断面の管。負が中
	best = np.full(x.shape, 1e3, np.float32)
	for a, b in zip(path[:-1], path[1:]):
		d = b - a; L = d[0] ** 2 + d[2] ** 2; t = np.clip(((x - a[0]) * d[0] + (z - a[2]) * d[2]) / L, 0, 1); w = a[3] + d[3] * t; h = a[4] + d[4] * t; fl = a[1] + d[1] * t
		side = np.hypot(x - a[0] - d[0] * t, z - a[2] - d[2] * t); up = (y - fl - h * .38) / (h * .62); e = np.maximum((np.sqrt((side / w) ** 2 + up ** 2) - 1) * w, fl - y); best = np.minimum(best, e)
	return best
def lean(a): return np.clip((np.pi - .24 - a) / (np.pi - 1.24), 0, 1)   # せり出しから下りる坂の進み。大空間のまん中から見た角 a が、西 (せり出しの端) で 0、南東の床で 1
def hall_floor(x, z):                             # 大空間の床: 平らな底、街の載る二つの段、せり出しから下りる坂、大歯車のみぞ
	dx, dz = x - HALL[0], z - HALL[2]; r = np.hypot(dx, dz); o = np.full(x.shape, FLOOR, np.float32); soft = noise(x * .3, 0 * x, z * .3) * .5
	easy = .35 + 5.8 * np.exp(-((z - 27) / 2.6) ** 2); low = FLOOR   # 段の壁。南寄りの一か所だけ、歩いて上がれる坂
	for edge, top in STEPS: t = step(easy, -easy, edge + .008 * (z - 14) ** 2 - x + soft); o = np.where(t > 0, np.maximum(o, low + (top - low) * t), o); low = top
	a = np.arctan2(dz, dx); k = lean(a)
	o = np.maximum(o, np.where(a > .6, FLOOR + (-3.2 - FLOOR) * (1 - k) * step(25.4, 26.4, r + soft), FLOOR))
	o = np.maximum(o, FLOOR + (-3.2 - FLOOR) * step(7.4, 6.4, np.hypot(x + 20, z - 15) + soft))   # せり出し
	return np.where(np.abs(x - 14) < 2.7, np.minimum(o, -1 - np.sqrt(np.maximum(22.4 ** 2 - (z - 14) ** 2, 0))), o)   # みぞは歯車に沿って丸く、落ちても端から歩いて上がれる

def cavity(x, y, z):
	q_ = np.sqrt(((x - HALL[0]) / 33) ** 2 + ((y - HALL[1]) / 25) ** 2 + ((z - HALL[2]) / 33) ** 2); fl = hall_floor(x, z)
	rough = noise(x * .11, y * .05, z * .11) * 2.6 + noise(x * .29, y * .10, z * .29) * 1.1 + noise(x * .7, y * .22, z * .7) * .35   # 縦に流れた石灰の壁
	dx, dz = x - HALL[0], z - HALL[2]; a = np.arctan2(dz, dx); k = lean(a); w = 3.0 * step(.7, 1.0, a) * step(3.05, 2.8, a) + 1e-3   # せり出しから下りる坂の上。壁がかぶさって足場が消えないよう、坂の幅だけ奥へくりぬく
	q = (np.sqrt(((np.hypot(dx, dz) - 28.6) / w) ** 2 + ((y - 1.5 - FLOOR - (-3.2 - FLOOR) * (1 - k)) / 5) ** 2) - 1) * w + rough * .15
	hall = np.maximum(np.minimum((q_ - 1) * 27 + rough, q), fl - y)
	q = np.sqrt(((x - 2) / 16) ** 2 + ((y + 14) / 12.5) ** 2 + ((z + 39) / 15.5) ** 2); den = np.maximum((q - 1) * 14 + rough * .5, FLOOR - y)
	way = tube(x, y, z, curve(WAY)); room = np.maximum(np.sqrt(((x - 34) / 6.5) ** 2 + ((y - 2) / 5) ** 2 + ((z + 29) / 6) ** 2) * 5.5 - 5.5, .3 - y); under = np.minimum(tube(x, y, z, curve(PASS, 8)), tube(x, y, z, curve(BEND, 8)))
	wob = rough * .22 * step(0, 3, y - np.interp(x, [0, 1], [0, 0]) + 30)
	c = np.minimum(np.minimum(hall, den), np.minimum(np.minimum(way, room) + wob * .8, under + wob * .6))
	keep = np.where(x > 58, -1e3, np.where((x > 43) & (z > MOUTH[0]) & (z < MOUTH[1]), rock(x, y, z) + 1.5, y - (outer(x, z) - 4.2) + noise(x * .2, 0 * y, z * .2))); return np.maximum(c, keep)

def rock(x, y, z):                                # 入口のまわりの、外の面。湯の華が流れて固まったこぶが、割れ目を挟む
	s = (y - outer(x, z)) * .42
	for i in range(3): s = smin(s, np.hypot(np.hypot(x - 5 * i, z) - (58.5 - 7.5 * i), y - 5 * i - .1) - 1.5, .5)
	for a, b, c, r, h in ((60.2, 1.5, -13.6, 2.9, 2.5), (60.6, 1.0, -6.6, 2.7, 2.1), (57.5, 4.5, -11, 3.6, 1.7), (54, 6, -14.5, 4.5, 1.2), (61.5, .2, -16.6, 2.0, 1.3), (61.6, .4, -3.4, 2.1, 1.0)): s = smin(s, (np.sqrt(((x - a) / r) ** 2 + ((y - b) / (r * h)) ** 2 + ((z - c) / r) ** 2) - 1) * r, 1.4)
	edge = step(0, 3, np.minimum(np.minimum(z - MOUTH[0], MOUTH[1] - z), np.hypot(x - RISE[0], z) - RISE[1]))   # 範囲の端では、計算で作る面に合わせる
	return s + (noise(x * .5, y * .2, z * .5) * .45 + noise(x * 1.3, y * .4, z * 1.3) * .16) * edge

def field(x, y, z):                               # 岩の中が負
	c = -cavity(x, y, z); near = (x > 42) & (z > MOUTH[0] - 2) & (z < MOUTH[1] + 2) & (y > -6)
	return np.where(near, np.maximum(c, rock(x, y, z)), c)

def nets(f, lo, h):                               # 符号の変わる升ごとに点を一つ置き、面で結ぶ
	s = f < 0; n = np.array(f.shape); c = np.zeros(n - 1, np.int8); cut = np.zeros(n - 1, bool)
	P = np.zeros((*(n - 1), 3), np.float32); W = np.zeros(n - 1, np.float32)
	for ax in range(3):
		o = [i for i in range(3) if i != ax]
		for u in (0, 1):
			for v in (0, 1):
				a = [slice(0, -1)] * 3; a[o[0]] = slice(u, n[o[0]] - 1 + u); a[o[1]] = slice(v, n[o[1]] - 1 + v); b = list(a); b[ax] = slice(1, None)
				fa, fb = f[tuple(a)], f[tuple(b)]; m = (fa < 0) != (fb < 0); t = np.where(m, fa / np.where(m, fa - fb, 1), 0); W += m; P[..., ax] += t * m; P[..., o[0]] += u * m; P[..., o[1]] += v * m
	on = W > 0; ids = np.full(n - 1, -1, np.int64); ids[on] = np.arange(on.sum()); I = np.argwhere(on); V = lo + h * (I + P[on] / W[on][:, None]); Q = []
	for ax in range(3):
		o = [i for i in range(3) if i != ax]; a = [slice(None)] * 3; a[ax] = slice(0, -1); b = [slice(None)] * 3; b[ax] = slice(1, None); m = s[tuple(a)] != s[tuple(b)]
		for q in o: k = [slice(None)] * 3; k[q] = [0, -1]; m[tuple(k)] = False
		E = np.argwhere(m); flip = s[tuple(a)][tuple(E.T)]
		def at(u, v): k = E.copy(); k[:, o[0]] -= u; k[:, o[1]] -= v; return ids[tuple(k.T)]
		q = np.stack([at(0, 0), at(1, 0), at(1, 1), at(0, 1)], 1); back = flip if ax != 1 else ~flip; q[back] = q[back][:, ::-1]; Q.append(q)
	return V, np.vstack(Q)

def mid_of(V, T): return V[T].mean(1)
class Look:                                       # 升の値から、早く読む
	def __init__(s, f): s.f = f; s.n = np.array(f.shape) - 1
	def __call__(s, q):                           # 岩の中が負
		g = np.clip((q - LO) / H, 0, s.n - 1e-3); i = g.astype(int); t = g - i; o = 0
		for a in (0, 1):
			for b in (0, 1):
				for c in (0, 1): o = o + s.f[i[..., 0] + a, i[..., 1] + b, i[..., 2] + c] * (t[..., 0] if a else 1 - t[..., 0]) * (t[..., 1] if b else 1 - t[..., 1]) * (t[..., 2] if c else 1 - t[..., 2])
		return o
	def seen(s, a, b, soft=.7, steps=40):         # a から b が見通せる度合い 0〜1
		o = np.ones(len(a))
		for k in np.linspace(.04, .97, steps): o = np.minimum(o, np.clip(s(a + (b - a) * k) / soft + 1, 0, 1))
		return o
	def wall(s, at, way, far=60.):                # at から way へ進んで、岩に当たる所
		q = np.array(at, float); w = np.array(way, float); w /= np.linalg.norm(w)
		for _ in range(int(far / .1)):
			if s(q[None])[0] < 0: break
			q = q + w * .1
		e = .4 * np.eye(3); n = np.array([s((q + d)[None])[0] - s((q - d)[None])[0] for d in e]); return q, n / np.linalg.norm(n)

def lamps():                                      # shaders/works.gdshaderinc の並びを読む
	t = open(os.path.join(os.path.dirname(__file__), '../shaders/works.gdshaderinc')).read(); v = lambda name: np.array([[float(x) for x in g.split(',')] for g in re.findall(r'vec[34]\(([^)]*)\)', re.search(name + r'\[12\]=\{(.*?)\};', t).group(1))])
	return v('LAMP'), v('GLOW'), int(re.search(r'SUN=(\d+)', t).group(1))
def lanterns(look):                               # 通路の壁の、小さな灯り [場所, 壁の向き]。岩と管にだけ焼き付ける
	o = []; path = curve(WAY, 6); far = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(path[:, :3], axis=0), axis=1))])
	for k, at in enumerate(np.arange(31, far[-1] - 3, 10.5)): i = int(np.argmin(abs(far - at))); d = path[i + 1, :3] - path[i - 1, :3]; w = np.array([-d[2], 0, d[0]]) * (1 if k % 2 else -1); o.append(look.wall(path[i, :3] + [0, 2.3, 0], w, 12.))
	for x, y, z, w in ((5, -17.6, -26, (-1, 0, .4)), (9.5, -17.6, -17, (1, 0, .2)), (-1, -16, -33, (-1, 0, -.4)), (5.5, -16, -33, (1, 0, -.4))): o.append(look.wall(np.array([x, y, z], float), w, 12.))
	return o
WARM = np.array([1., .62, .30])
def glow_at(V, N, look, lights):                  # 小さな灯りが、点に届く明るさ
	o = np.zeros(len(V))
	for q, n in lights:
		l = q + n * .45; d = l - V; d2 = (d ** 2).sum(1); k = 5.5 / (d2 + 1.6) * (1 if N is None else np.maximum((d * N).sum(1) / np.sqrt(d2 + .01), 0) * .8 + .2); on = k > .004
		if N is not None: k[on] *= .05 + .95 * look.seen(V[on] + N[on] * .35, np.broadcast_to(l, (on.sum(), 3)), .4)
		o += np.where(on, k, 0)
	return o
def bake(V, N, look, lights):                             # 点ごとに 6 バイト: 灯りの色 3 つ、空の明るさ、大歯車の後ろの灯り、機械に置き換わる度合い
	L, C, sun = lamps(); at = V + N * .45; lit = np.zeros((len(V), 3)); back = np.zeros(len(V))
	for i, (l, c) in enumerate(zip(L, C)):
		d = l[:3] - V; d2 = (d ** 2).sum(1); k = l[3] / (d2 + 6) * (np.maximum((d * N).sum(1) / np.sqrt(d2 + .01), 0) * .85 + .15); on = k > .004; k[on] *= .06 + .94 * look.seen(at[on], np.broadcast_to(l[:3], (on.sum(), 3))); k[~on] = 0
		if i == sun: back = k
		else: lit += k[:, None] * c
	lit += glow_at(V, N, look, lights)[:, None] * WARM
	rng = np.random.default_rng(3); open_ = np.zeros(len(V)); way = rng.normal(size=(14, 3)); way /= np.linalg.norm(way, axis=1)[:, None]
	for w in way: u = w * np.sign((N * w).sum(1))[:, None]; open_ += look.seen(at, at + u * 5, .5, 8) / len(way)   # くぼみの暗さ
	lit *= (.35 + .65 * open_)[:, None]; back *= .35 + .65 * open_
	gate = np.array([62., 5., -10.]); d = gate - V; r = np.sqrt((d ** 2).sum(1)); sky = np.clip(14 / (r ** 2 + 14), 0, 1) * (.25 + .75 * look.seen(at, np.broadcast_to(gate, V.shape))); sky = np.where(V[:, 0] > 58, np.maximum(sky, .8), sky)
	along = curve(WAY, 6); t = np.arange(len(along)) / len(along); near = t[np.argmin(((V[:, None, ::2] - along[None, :, :3:2]) ** 2).sum(2), 1)] if len(V) < 1e5 else 0
	big = noise(V[:, 0] * .07, V[:, 1] * .07, V[:, 2] * .07) * .30; deep = np.where(np.hypot(V[:, 0] - 12, V[:, 2] - 14) < 35.5, .56 + big + .10 * step(5, 35, V[:, 0]), np.where(V[:, 1] < -5, .68 + big, np.clip((near - .27) * 1.5, 0, .62)))
	deep = deep * step(.75, .45, N[:, 1])         # 床は岩のまま
	enc = lambda q: np.round(np.clip(np.sqrt(q / 4), 0, 1) * 255).astype('u1'); return np.concatenate([enc(lit), np.round(np.clip(sky, 0, 1) * 255).astype('u1')[:, None], enc(back)[:, None], np.round(np.clip(deep, 0, 1) * 255).astype('u1')[:, None]], 1)

def fittings(look, lights):                               # 壁に埋もれた歯車 [場所, 壁の向き, 半径, 歯の数, 一回りの秒 (0 は止まったまま), 沈み] と、壁を伝う管 (太さ, 材質, 点の並び。点は lay を見る)
	gears = []; pipes = []; mid = np.array([12., 0, 14.])
	for a, y, r, turn, sink in ((178, 9, 4.6, 0, .3), (205, 1, 3.0, 38, -.5), (222, 8, 6.0, 0, .5), (236, -5, 2.4, 30, -.5), (252, 6, 3.4, 43, -.4), (285, 5, 5.2, 0, .4), (312, 3, 3.0, -38, -.5), (338, 6, 4.4, 55, -.4), (28, 5, 3.8, 0, .3), (60, 4, 5.6, -70, -.4), (84, -4, 2.8, 35, -.5), (112, 7, 6.4, 0, .6), (138, 0, 3.6, -45, -.4), (160, 10, 2.6, 33, -.4), (268, -13, 3.4, 0, .4), (128, -13, 2.2, 27, -.5), (300, 12, 3.6, 0, .3)):
		w = np.array([np.cos(np.radians(a)), 0, np.sin(np.radians(a))]); q, n = look.wall(mid + [0, y, 0], w); n[1] *= .3; n /= np.linalg.norm(n); gears.append([*q, *n, r, round(r * 4), turn, sink])
	for a, y, r, turn, sink in ((250, -13, 3.0, 0, .4), (300, -11, 4.2, 53, -.4), (200, -9, 2.2, -28, -.4), (340, -14, 2.0, 0, .3)):
		w = np.array([np.cos(np.radians(a)), 0, np.sin(np.radians(a))]); q, n = look.wall(np.array([2., y, -39]), w); gears.append([*q, *n, r, round(r * 4), turn, sink])
	path = curve(WAY, 6)
	for i, side, up, r, turn in ((40, 1, 1.9, .55, 0), (50, -1, 2.2, .8, 13), (58, 1, 1.7, .9, -15), (63, -1, 1.6, .65, 0), (67, 1, 2.3, 1.1, 18), (73, -1, 2.0, 1.2, -20), (77, 1, 1.8, 1.0, 16)):   # 通路の壁の、小さな歯車
		d = path[i + 1, :3] - path[i - 1, :3]; q, n = look.wall(path[i, :3] + [0, up, 0], np.array([-d[2], 0, d[0]]) * side, 12.); n[1] = 0; n /= np.linalg.norm(n); gears.append([*q, *n, r, max(round(r * 14), 9), turn, .05 if turn == 0 else -.14])
	def lay(froms, w, mat):                       # 岩から出て、壁の起伏をなぞり、岩へ入る。点ごとに [場所, 壁への向き, 壁までのすき間, 小さな灯りの明るさ]
		hit = [look.wall(a, d) for a, d in froms]; q = np.array([h[0] for h in hit]); n = np.array([h[1] for h in hit]); p = q + n * w * 1.6
		for _ in range(4): p[1:-1] = (p[:-2] + 2 * p[1:-1] + p[2:]) / 4; n[1:-1] = (n[:-2] + 2 * n[1:-1] + n[2:]) / 4
		n /= np.linalg.norm(n, axis=1)[:, None]
		for _ in range(20): p += n * .08 * (look(p - n * w) < w * .3)[:, None]
		gap = np.zeros(len(p))
		for _ in range(40): gap += .05 * (look(p - n * gap[:, None]) > 0)
		p = np.vstack([p[0] - n[0] * (gap[0] + .4 + w), p, p[-1] - n[-1] * (gap[-1] + .4 + w)]); n = np.vstack([n[:1], n, n[-1:]]); gap = np.concatenate([[0], gap, [0]]); pipes.append((w, mat, np.column_stack([p, -n, gap, glow_at(p, None, look, lights)])))
	def hug(mid, y, a0, a1, w, mat):
		m = max(int(abs(a1 - a0) / 2), 6); lay([(np.array([mid[0], y, mid[2]]), [np.cos(np.radians(a)), 0, np.sin(np.radians(a))]) for a in np.linspace(a0, a1, m + 1)], w, mat)
	for q in ((11, 176, 268, .5, 0), (9.6, 190, 262, .28, 1), (2.6, 196, 300, .36, 2), (-7, 214, 262, .6, 0), (-8.4, 210, 258, .22, 1), (7.5, 282, 400, .5, 0), (6.2, 300, 385, .24, 2), (13, 30, 150, .42, 1), (3, 66, 152, .62, 0), (1.4, 78, 146, .26, 2), (-14, 262, 290, .3, 0), (-15.5, 100, 150, .34, 2)): hug(mid, *q)
	for q in ((-9, 150, 262, .4, 0), (-10.2, 160, 250, .2, 1), (-7, 286, 390, .34, 2)): hug(np.array([2., 0, -39.]), *q)
	for a, b, side, up, w, mat in ((30, 50, 1, 2.9, .07, 0), (38, 62, -1, 3.0, .12, 1), (46, 82, 1, 3.1, .17, 0), (52, 82, 1, 2.7, .07, 2), (54, 82, -1, 3.2, .20, 2), (60, 82, -1, 1.0, .14, 0), (66, 82, 1, .8, .22, 1), (42, 52, -1, .7, .08, 0)):
		o = []
		for k in np.arange(a, b, .5): j = int(k); t = k - j; c = path[j, :3] * (1 - t) + path[j + 1, :3] * t; d = path[min(j + 2, len(path) - 1), :3] - path[max(j - 1, 0), :3]; o.append((c + [0, up, 0], np.array([-d[2], 0, d[0]]) * side))
		lay(o, w, mat)
	return gears, pipes

def coarse(V, T):                                 # 足場の当たりだけに使う、粗い中の面。見える面とのずれは 1cm ほど、いちばん大きい所で 8cm。見える面のままだと、当たりだけで 10MB を超える
	import pyfqmr
	u, k = np.unique(np.round(V, 2), axis=0, return_inverse=True); T = k.reshape(-1)[T]; T = T[(T[:, 0] != T[:, 1]) & (T[:, 1] != T[:, 2]) & (T[:, 0] != T[:, 2])]
	q = pyfqmr.Simplify(); q.setMesh(u.astype(float), T); q.simplify_mesh(target_count=18000, aggressiveness=6, max_iterations=400, preserve_border=True, verbose=False); v, t, _ = q.getMesh()
	return struct.pack('<II', len(v), t.size) + np.round(v, 2).astype('<f4').tobytes() + t.astype('<i4').tobytes()

if __name__ == '__main__':
	ax = [np.arange(LO[i], HI[i] + H, H, dtype=np.float32) for i in range(3)]; f = np.concatenate([field(*np.meshgrid(ax[0][i:i + 24], ax[1], ax[2], indexing='ij')).astype(np.float32) for i in range(0, len(ax[0]), 24)])
	V, Q = nets(f, LO, H); mid = V[Q].mean(1)
	# 入口のまわりで、外の面を作る範囲の外と、地面の下に隠れる分を捨てる
	def over(v): return np.maximum(np.maximum(MOUTH[0] - v[:, 2], v[:, 2] - MOUTH[1]), RISE[1] - np.hypot(v[:, 0] - RISE[0], v[:, 2]))   # 正なら範囲の外
	skin = (mid[:, 0] > 42) & (rock(*mid.T) > -.6) & (cavity(*mid.T) > -.6 * (rock(*mid.T) < .3)); keep = ~(skin & (over(mid) > 0)); edge = np.intersect1d(Q[skin & keep], Q[skin & ~keep])
	z = np.where(np.abs(V[edge, 2] - MOUTH[0]) < 1.2, MOUTH[0], np.where(np.abs(V[edge, 2] - MOUTH[1]) < 1.2, MOUTH[1], V[edge, 2])); far = np.hypot(V[edge, 0] - RISE[0], z); near = np.abs(far - RISE[1]) < 1.2; V[edge, 2] = z
	V[edge, 0] = np.where(near, RISE[0] + np.sqrt(np.maximum(RISE[1] ** 2 - z ** 2, 0)), V[edge, 0])   # 境目の点を、境の線にそろえる
	keep &= (mid[:, 0] < 70); Q = Q[keep]; T = np.vstack([Q[:, [0, 1, 2]], Q[:, [0, 2, 3]]])
	# つながっていない泡を捨てる
	par = np.arange(len(V))
	while True:
		m = par[T].min(1); new = par.copy(); np.minimum.at(new, T.ravel(), np.repeat(m, 3)); new = new[new]
		if (new == par).all(): break
		par = new
	lab, cnt = np.unique(par[T[:, 0]], return_counts=True); T = T[np.isin(par[T[:, 0]], lab[cnt > 400])]; print('まとまり', sorted(cnt)[::-1][:6])
	use = np.unique(T); new = np.full(len(V), -1); new[use] = np.arange(len(use)); V = V[use]; T = new[T]
	e = .15; g = np.stack([field(*(V + d).T) - field(*(V - d).T) for d in np.eye(3) * e], 1); N = g / np.maximum(np.linalg.norm(g, axis=1, keepdims=True), 1e-6)   # 岩から空へ
	face = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]]); good = (face * N[T[:, 0]]).sum(1); print('点', len(V), '面', len(T), '表が時計回り', round(float((good < 0).mean()), 3))
	assert len(V) < 65536
	look = Look(f); lights = lanterns(look); glow = bake(V, N, look, lights); O = 1 * ((cavity(*mid_of(V, T).T) > -.6 * (rock(*mid_of(V, T).T) < .3)) & (mid_of(V, T)[:, 0] > 42) & (rock(*mid_of(V, T).T) > -.6))   # 1 なら、入口のまわりの外の面
	gears, pipes = fittings(look, lights)
	raw = struct.pack('<III', len(gears), len(pipes), len(lights)); glow = glow / 255.
	for side in (1, 0):                           # 入口のまわりの外の面、中の面。読む側が一度で写せる並びにする
		t = T[O == side]; use = np.unique(t); new = np.zeros(len(V), int); new[use] = np.arange(len(use)); raw += struct.pack('<II', len(use), len(t) * 3)
		for a in (np.round(V[use], 2), np.round(N[use] * 127) / 127, glow[use, :4], glow[use, 4:]): raw += a.astype('<f4').tobytes()
		raw += new[t].astype('<i4').tobytes()
	raw += np.array(gears, '<f4').tobytes() + b''.join(struct.pack('<Iff', len(q), w, m) + np.array(q, '<f4').tobytes() for w, m, q in pipes) + np.array([[*q, *n] for q, n in lights], '<f4').tobytes() + coarse(V, T[O == 0])
	p = os.path.join(os.path.dirname(__file__), 'pamukkale.bin'); open(p, 'wb').write(zlib.compress(raw, 9)); print('大きさ', len(raw), os.path.getsize(p), '壁の歯車', len(gears), '管', len(pipes))
