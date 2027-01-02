"""渦巻きの大陸の地面 (world/earth.bin)。設計図は world/whorl.gd の const で、数はあちらにだけ書く。ここは、そこへ入り江、半島、小島、こぶの丘、巨体の足跡を足して、高さの表にする。
  uv run --with numpy --with scipy python -B world/whorl.py
  world/earth.bin   360×180 の升が三枚 (寒さ 0〜1、湿り気の足し引き -1〜1、尾根と谷 -1〜1) のあとに、1280×640 の升の、高さ (m、半精度)、[踏み固められた所 (0〜1)、岩と枯れ木の多さか水 (marks)] の組、道筋までの隔たり (m) を縮めたもの。どれも緯度経度で並ぶ (world/planet.gd)
変えたら world/ridges.py (山の谷) も動かす。"""
import json, re, zlib
from pathlib import Path
import numpy as np
from scipy.interpolate import PchipInterpolator
from scipy.ndimage import map_coordinates
from scipy.spatial import cKDTree

ROOT = Path(__file__).parent.parent; _text = re.sub(r"#[^\n]*", "", (ROOT / "world/whorl.gd").read_text())
globals().update({k: json.loads(v) for k, v in re.findall(r"^const (\w+) := (.+?)\s*(?=^const|^static)", _text, re.S | re.M)})
W, H = 1280, 640; TAU = 2 * np.pi; WIDE = (PITCH - STRAIT) / 2

def way(la, lo): a, o = np.radians(la), np.radians(lo); return np.stack([np.cos(a) * np.cos(o), np.sin(a) * np.ones_like(o), -np.cos(a) * np.sin(o)], -1)   # planet.gd の latlon
def grid(w, h): return way(90 - (np.arange(h)[:, None] + .5) * 180 / h, (np.arange(w)[None] + .5) * 360 / w - 180)
def unit(x): return x / np.linalg.norm(x, axis=-1, keepdims=True)
def smooth(a, b, x): x = np.clip((x - a) / (b - a), 0, 1); return x * x * (3 - 2 * x)
_o = way(*np.float64(HEART)); _n = unit(np.array([0, 1, 0]) - _o * _o[1]); _e = np.cross(_n, _o)
def pos(r, a): a = (np.asarray(a, float) - NORTH) * TAU; th = np.asarray(r, float) / R; return _o * np.cos(th)[..., None] + (_n * np.cos(a)[..., None] + _e * np.sin(a)[..., None]) * np.sin(th)[..., None]   # whorl.gd の dir
def polar(p): return R * np.arccos(np.clip(p @ _o, -1, 1)), np.mod(np.arctan2(p @ _e, p @ _n) / TAU + NORTH, 1)
def mid(t): return PITCH * t
def half(t): return WIDE * (TAIL[0] + (1 - TAIL[0]) * np.clip((TURNS - t) * TAU * mid(t) / TAIL[1], 0, 1))
def at(t, v=0): return pos(mid(np.asarray(t, float)) + v, t)
def far(p, c): return R * np.arccos(np.clip(p @ c, -1, 1))

# 球の上で、どこも同じ大きさのむら。-1〜1 くらい
_waves = {}
def noise(p, size, seed, octaves=4):
    if (size, seed, octaves) not in _waves:
        r = np.random.default_rng(seed); out = []
        for k in range(octaves): w = r.normal(size=(20, 3)); w *= (TAU * R / (size / 2 ** k) * r.uniform(.7, 1.3, 20) / np.linalg.norm(w, axis=1))[:, None]; out.append((w, r.random(20) * TAU, .55 ** k))
        _waves[size, seed, octaves] = out
    p = p @ np.stack([_n, _e, _o]).T; return sum(a * np.sin(p @ w.T + f).sum(-1) / 10 ** .5 for w, f, a in _waves[size, seed, octaves]) / 2.2

SPOT = {k: at(*q) for k, q in PLACES.items()}; WET = ("ハロン湾", "グレートバリアリーフ")   # 海に立つ物
def stand(k):   # whorl.gd の stand。自然遺産の [x, 上, z]
    t, v = PLACES[k]; d = SPOT[k]; to = at(t, v - np.sign(v) * 60); to = unit(to - d * (d @ to)); f = unit(np.array(FACE.get(k, [0, 1]), float)); x = to * f[0] - np.cross(to, d) * f[1]; return x, d, np.cross(x, d)
def near(p, some): return np.min([far(p, c) for c in some], 0)
# 谷: 巨体が引きずった跡。見どころの前を、よろめきながら通る
_t = np.array([q[0] for q in PLACES.values()])[::-1]; _v = np.array([np.clip(v - np.sign(v) * (0 if k in TOWNS else PASS), -930, 930) for k, (_, v) in PLACES.items()])[::-1]
_t = np.r_[.17, .25, .36, _t]; _v = np.r_[0, 0, 0, _v]   # 最後の見どころから、尾根の鞍部を越えて、くぼ地の底へ
_line = PchipInterpolator(_t, _v); _q = np.linspace(_t[0], _t[-1], 9000); _sway = np.sin(np.pi * (np.interp(_q, _t, np.arange(len(_t))) % 1))
VALLEY = at(_q, _line(_q) + _sway * 95 * noise(at(_q, _line(_q)), 900, 41, 2)); RUN = np.r_[0, np.cumsum(R * np.linalg.norm(np.diff(VALLEY, axis=0), axis=1))]; _tree = cKDTree(VALLEY * R)   # 中心の側から
def off(p): return _tree.query(np.reshape(p, (-1, 3)) * R, workers=-1)[0].reshape(np.shape(p)[:-1])   # 谷からの遠さ

# 近道: [場所の並び (外の腕の岸から、内の腕の岸まで。前後に FAR ずつ、陸へ入る), 種類]
FAR = .9   # 岸から先、陸の中へ入る長さ (内海の幅に対する割合)。高い所へは、この長さで登る
def _link(t, kind):
    a, b = at(t, -half(t)), at(t - 1, half(t - 1)); u = np.linspace(-FAR, 1 + FAR, 120); c = unit(a * (1 - u[:, None]) + b * u[:, None]); side = unit(np.cross(a, b)); return unit(c + side * ((34 * np.sin(u * 4.4 + t * 9) + 14 * np.sin(u * 11 + t * 31)) / R)[:, None]), kind
LINKS = [_link(*q) for q in BRIDGES]; ROAD = np.concatenate([VALLEY] + [c for c, _ in LINKS])   # 歩く道筋の全部

def shape(p):   # 岸までの残り (m。海で負)、巻き
    keep = np.min([np.clip((far(p, q) - (300 if k in TOWNS else 150)) / 200, 0, 1) for k, q in SPOT.items()], 0); r, a = polar(p); wob = 210 * noise(p, 2300, 3, 2) + 95 * noise(p, 900, 4, 2)
    d = DISC + 90 * noise(p, 800, 6, 3) - r; best = np.zeros_like(r); small = 70 * noise(p, 520, 5, 3) * np.clip(keep + .25, 0, 1); gap = STRAIT / 2 + np.clip(55 * noise(p, 1000, 7, 2), -65, 12)
    for k in range(4):   # 外の海に向く岸は、大きく出入りする。尾は、内海の側の岸をそろえたまま細くなる
        t = a + k; c = np.minimum(t, TURNS); h = half(c); v = r + wob * keep - (mid(c) - (WIDE - h)); out = (t > TURNS - 1.02) & (v > 0); big = np.where(out, 300 * noise(p, 1500, 8, 2) + 150 * noise(p, 600, 9, 3), 0) * keep
        e = np.where(h >= WIDE - 1, PITCH / 2 - gap, h + 60 * noise(p, 900, 12, 2)) + big + small * np.where(out, 1, .4) - np.hypot(v, (t - c) * TAU * R * np.sin(np.clip(r / R, 0, np.pi))); best = np.where(e > d, c, best); d = np.maximum(d, e)
    for c, wide, _ in BAYS: d = np.minimum(d, far(p, c) - wide * (1 + .16 * noise(p, 260, 23, 2)))
    for c, e, w in CAPES: u = np.clip(((p - c) @ (e - c)) / ((e - c) @ (e - c)), 0, 1)[..., None]; d = np.maximum(d, w * (1.15 - .55 * u[..., 0]) * (1 + .35 * noise(p, 230, 24, 2)) - R * np.linalg.norm(p - c - (e - c) * u, axis=-1))
    for c, wide, _ in ISLES: d = np.maximum(d, wide * (1 + .3 * noise(p, 200, 13, 2)) - far(p, c))
    for k in WET: d = np.minimum(d, far(p, SPOT[k]) - 105 * (1 + .1 * noise(p, 200, 25, 2)))
    return d, best
def scatter(n, test, lo, hi, seed):   # [場所, 大きさ, 0.5〜1 の数]
    r = np.random.default_rng(seed); out = []
    while len(out) < n:
        c = unit(r.normal(size=3) @ np.stack([_n, _e, _o]))
        if test(c) and all(far(c, q[0]) > (q[1] + hi) * 1.3 for q in out): out.append((c, r.uniform(lo, hi), r.uniform(.5, 1)))
    return out
BAYS = []; CAPES = []; ISLES = []; _ends = [c[k] for c, _ in LINKS for k in (38, 81)]; _plain = [at(*q) for q in PLAINS]
def _shore(c): return shape(c[None])[0][0]
def _outer(c): r, a = polar(c); t = np.arange(4) + a; t = t[t <= TURNS]; return r > (mid(t[-1]) if len(t) else 9e9)   # 外の海に向く側か
def _free(c, wide): return off(c) > wide + 130 and min(far(c, q) - (260 if k in TOWNS else 180) for k, q in SPOT.items()) > wide and near(c, _plain) > wide + 390 and near(c, _ends) > wide + 200
def _tip(c, k): x = unit(np.cross(c, [.3, .5, .8])); return max((c * np.cos(q) + (x * np.cos(w) + np.cross(c, x) * np.sin(w)) * np.sin(q) for q in [(220 + 600 * (k - .5)) / R] for w in np.arange(0, TAU, .3)), key=lambda e: -_shore(e) + 60 * noise(e[None], 500, 31, 2)[0])
_b = scatter(11, lambda c: _outer(c) and -60 < _shore(c) < 70 and _free(c, 250), 150, 290, 8) + scatter(9, lambda c: polar(c)[0] < 3700 and not _outer(c) and -20 < _shore(c) < 60 and _free(c, 70), 45, 75, 9); BAYS = _b
_c = scatter(9, lambda c: _outer(c) and 10 < _shore(c) < 70 and min(far(c, q[0]) - q[1] for q in BAYS) > 120, 70, 120, 10); CAPES = [(c, _tip(c, k), w) for c, w, k in _c]
ISLES = scatter(13, lambda c: polar(c)[0] > 4200 and -430 < _shore(c) < -170, 35, 110, 5)
KNOBS = scatter(46, lambda c: far(c, _o) > 860 and off(c) > 230 and near(c, list(SPOT.values())) > 430 and near(c, _plain) > 520 and _shore(c) > 170, 80, 170, 6)   # こぶの丘
# 歩く道筋: 谷の道と、近道の口から谷の道までをまっすぐ結んだもの
def _even(c, step=6.): u = np.r_[0, np.cumsum(R * np.linalg.norm(np.diff(c, axis=0), axis=1))]; s = np.arange(0, u[-1], step); return unit(np.stack([np.interp(s, u, c[:, k]) for k in range(3)], 1))
def _join(c): a, b = (VALLEY[_tree.query(q * R)[1]] for q in (c[0], c[-1])); return _even(np.concatenate([a[None], c, b[None]]))
ROUTES = [_even(VALLEY[::-1])] + [_join(c) for c, _ in LINKS]; _all = cKDTree(np.concatenate(ROUTES) * R)
# 巨体の跡: 道筋に沿って 560 m (走って 45 秒) ごとに、左右かわるがわる。[場所, 半径, 深さ, 道と反対の向き]。道の側は開いていて中が見え、向こう側にめくれた土が立つ
def _steps():
    r = np.random.default_rng(11); out = []; seen = []
    for c in ROUTES:
        for i, s in enumerate(range(50, len(c) - 20, 93)):
            size = r.uniform(42, 58); done = False
            for shift in sorted(range(-44, 45, 4), key=abs):
                k = s + shift
                if done or not 0 < k < len(c) - 1: continue
                for side in ((1, -1) if i % 2 else (-1, 1)):
                    o = unit(np.cross(c[k], c[k + 1] - c[k])) * side; q = unit(c[k] + o * (size + 22) / R)
                    if min(far(q, v) - (230 if n in TOWNS else 150) for n, v in SPOT.items()) < size * 1.3 or far(q, _o) < RIM[0] + 90 or _shore(q) < size + 30 or _all.query(q * R)[0] < size + 8 or near(q, _plain) < 200 or any(far(q, w[0]) < 260 for w in out): continue   # くぼ地の底は、走る邪魔になる物を置かず、空けておく
                    out.append((q, size, r.uniform(8, 12), o)); done = True; break
    return out
STEPS = _steps()

# 跡の古さ: 道筋に沿って、新しい物、水のたまった物、草木の生えた古い物、縁の崩れた物。形は変えず、表だけで描き分ける。水は、底が平らでまわりに囲まれ、道から底の見える跡にだけ置き (くぼ地の縁の、灰色の地には置かない)、残りは順に割り当てる
_turn = np.arange(24) * TAU / 24
def _ages(h):
    out = []; k = 0
    for i, (c, wide, _, o) in enumerate(STEPS):
        s = np.arange(0, 1.45 * wide + 23, 3.); line = unit(c - o * ((wide + 22 - s) / R)[:, None]); y = pick(h, line) - s * s / (2 * R); u = unit(np.cross(c, [.3, .8, .5])); v = np.cross(c, u); ring = lambda x: pick(h, unit(c + (u * np.cos(_turn)[:, None] + v * np.sin(_turn)[:, None]) * x * wide / R)) - _lows[i]; level = max(np.abs(ring(x)).max() for x in (.2, .4, .55)) < .8 and ring(1.15).min() > .8 and polar(c)[0] > RIM[0] + 240; tilt = (y[1:] - y[0] - 2) / s[1:]   # 道に立つ目から、跡の底の奥まで
        if level and tilt[-1] >= tilt[:-1].max() - .01 and (not out or out[-1] != 1): out.append(1)
        else: out.append((0, 2, 3)[k % 3]); k += 1
    return out
def marks(g, h):   # [踏み固められた黒さ, 脇に置く物。0〜.5 は岩の多さ、.5 より上は水]
    trod = np.zeros(g.shape[:2]); more = np.zeros_like(trod); rough = noise(g, 34, 71, 3); r = polar(g)[0]; road = _all.query(g.reshape(-1, 3) * R, distance_upper_bound=90, workers=-1)[0].reshape(r.shape)
    n = 0
    for kind, (c, wide, _, o) in zip(_ages(h), STEPS):
        q, side, door = _print(g, c, wide, o); x = q / (1 + .24 * side + .2 * door); low = _lows[n]; n += 1
        trod = np.maximum(trod, .42 * smooth(1.1, .7, x + .2 * rough) if kind == 2 else smooth(1.1, .92, x + .3 * rough * (kind == 3)))
        if kind == 1: more = np.maximum(more, smooth(1.1, 1, x) * smooth(.9, .2, np.abs(h - low)))   # 水は、底の平らな所だけ。壁には登らない
        if kind == 3: more = np.maximum(more, .5 * smooth(.62, .85, x) * smooth(1.5, 1.2, x))
    ash = smooth(RIM[0] + 20, RIM[0] + 80, r) * smooth(1700, 1350, r) * smooth(8, 14, road) * smooth(75, 45, road)   # くぼ地の縁の手前の、灰色の地の道の脇
    return np.maximum(trod, smooth(RIM[0] + 20, RIM[0] - 20, r)), np.maximum(more, .3 * ash)

_peg = np.array([[*at(*PLACES[k]), h] for k, h in HIGH.items()] + [[*at(t, v), h] for t, v, h in RELIEF]); REACH = 330.0   # 高さの杭と、その効く広さ (m)
def relief(p, road):   # 杭のあいだをなめらかにつなぎ、道から離れた所には、所々に崖のある棚を作る。中心は、尾根に囲まれたくぼ地
    f = p.reshape(-1, 3); w = -((1 - f @ _peg[:, :3].T) * 2 * R * R) / REACH ** 2; w = np.exp(w - w.max(1, keepdims=True)); h = ((w @ _peg[:, 3]) / w.sum(1)).reshape(road.shape); away = smooth(110, 320, road)
    h = h + 26 * noise(p, 1000, 61, 3) * away; k = h / 30; shelf = (np.floor(k) + smooth(.38, .62, k % 1)) * 30; h = h + (shelf - h) * smooth(.1, .5, noise(p, 1200, 62, 2)) * smooth(130, 260, road)
    r, a = polar(p); rim = RIM[1] + (LIP[1] - RIM[1]) * (.5 + .5 * np.cos((a - LIP[0]) * TAU)) ** 2.5 + 16 * noise(p, 500, 63, 3); rim = rim + (SADDLE - rim) * np.exp(-(road / 220) ** 4); out = smooth(RIM[0], 1340, r + 60 * noise(p, 600, 64, 2) * away); return np.where(r < RIM[0], FLOOR + (rim - FLOOR) * (.2 * smooth(CALM, RIM[0], r) + .8 * np.clip((r - CALM) / (RIM[0] - CALM), 0, 1)), rim + (h - rim) * out)

def _bare(p):   # 跡を付ける前の高さ
    road = off(p); h = relief(p, road); calm = np.minimum(np.clip((near(p, _plain) - 330) / 150, .12, 1), np.clip((polar(p)[0] - CALM) / 200, .12, 1))
    h = h + (9 * noise(p, 650, 21, 4) + 2 * noise(p, 170, 22, 2)) * calm - 7 * np.clip(1 - road / 75, 0, 1) ** .7 * smooth(CALM, 900, polar(p)[0])
    for c, wide, k in KNOBS: h = h + (20 + 28 * k) * smooth(0, 1, 1 - far(p, c) / wide) * wide / 130
    return h
_lows = []   # 跡の底の高さ: 道の高さより低く、平ら。上り坂の側では斜面に切りこみ、どこでも道から中が見える
def _print(p, c, wide, o): x = far(p, c) / wide; c = (p @ o) * R / (np.maximum(x, .1) * wide); return x, smooth(.25, .9, c), smooth(.1, -.7, c)   # [真ん中からの割合, 道と反対の側か, 道の側か]
def height(p):
    d, t = shape(p); h = _bare(p)
    if not _lows: c = np.array([q[0] for q in STEPS]); _lows.extend(np.minimum(_bare(c), _bare(unit(c - np.array([q[3] * (q[1] + 22) for q in STEPS]) / R))) - .3 * np.array([q[2] for q in STEPS]))
    for (c, wide, deep, o), low in zip(STEPS, _lows): x, side, door = _print(p, c, wide, o); h = h + (low - h) * smooth(1.08 + .34 * door, .66 + .3 * door, x) + 12 * np.exp(-((x - 1.25) / .28) ** 2) * side
    for k, q in SPOT.items():   # 自然遺産と遺構の足もとは、平ら。街は planet.gd がならす
        if k not in TOWNS and k not in WET: s = smooth(260, 150, far(p, q)); h = h + (HIGH[k] - h) * s
    h = np.where(d > 0, np.minimum(np.maximum(h, 3.5), 1 + d * (.42 + .25 * np.clip(noise(p, 700, 17, 2), -1, 1) + 2 * smooth(1400, 1200, polar(p)[0]))), np.maximum(d * .15, -26))
    for c, kind in LINKS:   # 近道: 橋は低くなだらかな陸のひも、岩は倒れた巨岩の、でこぼこした背
        l, k = cKDTree(c * R).query(p.reshape(-1, 3) * R, distance_upper_bound=120, workers=-1); l = l.reshape(d.shape); u = np.minimum(k.reshape(d.shape), 119) / 119 * (1 + 2 * FAR) - FAR; stone = kind == "岩"
        top = (13 + 4 * np.sin(u * 15) if stone else 6.5 + 1.5 * np.sin(u * 7)) + .33 * np.maximum(np.abs(u - .5) - .5, 0) * STRAIT; half_ = (16 if stone else 24) + 6 * noise(p, 160, 18, 2); edge = np.clip((half_ + (14 if stone else 26) - l) / (14 if stone else 26), 0, 1)
        h = np.where(l < 110, np.where(h < top, np.maximum(h, top * edge - 14 * (1 - edge)), h + (top - h) * smooth(95, 30, l) * smooth(-FAR, .4 - FAR, u) * smooth(1 + FAR, .6 + FAR, u)), h)
    return h, d, t

# その所だけの高低。尾根で正、谷で負。まわり 400 m の陸の平らな高さと比べる。くぼ地の縁へ近づくほど、草木のない岩になる
def pick(h, q): return map_coordinates(h, [(90 - np.degrees(np.arcsin(np.clip(q[..., 1], -1, 1)))) / 180 * H - .5, (np.degrees(np.arctan2(-q[..., 2], q[..., 0])) + 180) / 360 * W - .5], order=1, mode="grid-wrap")
def lay(p, h):
    img = lambda q: pick(h, q); u = unit(np.cross(p, [.3, .8, .5])); v = np.cross(p, u); own = img(p); sum_ = np.maximum(own, 0); n = (own > 0) * 1.
    for r in (90, 180, 290, 400):
        for a in np.arange(12) * TAU / 12 + r: q = img(unit(p + (u * np.cos(a) + v * np.sin(a)) * r / R)); sum_ = sum_ + np.maximum(q, 0); n = n + (q > 0)
    return np.maximum(np.clip((own - sum_ / np.maximum(n, 1)) / 20, -1, 1) * smooth(200, 420, near(p, [SPOT[k] for k in TOWNS])), smooth(1600, 1080, polar(p)[0]))
# 道筋の、尾根の頂: 前後 250 m より 9 m 以上高い所。そこから左右 30 m ずつ、先の 230 m まで、木と岩をどけて、次の谷を見せる
def crests(h):
    out = []
    for c in ROUTES:
        y = map_coordinates(h, [(90 - np.degrees(np.arcsin(c[:, 1]))) / 180 * H - .5, (np.degrees(np.arctan2(-c[:, 2], c[:, 0])) + 180) / 360 * W - .5], order=1, mode="grid-wrap")
        for i in range(20, len(c) - 20):
            a, b = y[max(i - 42, 0):i], y[i + 1:i + 43]
            if y[i] >= max(a.max(), b.max()) and y[i] - max(a.min(), b.min()) > 9 and polar(c[i])[0] > RIM[0] + 200: out.append((c[max(i - 38, 0):i + 39], i, y[i], c[i]))
    return out

def climate(p):   # [寒さ, 湿り気]。場所と場所のあいだは、なめらかに移る。移る所は、むらで入り組む
    d, t = shape(p); r = polar(p)[0]; t = t + 110 * noise(p, 700, 51, 3) / (TAU * np.maximum(r, 1200)); c = np.array(CLIMATE); cold, wet = (np.interp(t, c[:, 0], c[:, k]) for k in (1, 2)); return np.stack([cold + (np.minimum(cold, .7) - cold) * smooth(1500, 1250, r), wet])   # くぼ地の縁には、雪を置かない
def dry(p, c): w = smooth(480, 320, near(p, _plain)); return np.stack([c[0], c[1] + (np.clip(c[1], -.3, 0) - c[1]) * w])   # 広い野は、森にも砂にもしない

if __name__ == "__main__":
    g = grid(W, H); h, d, t = height(g); area = np.linalg.norm(np.cross(g, [0, 1, 0]), axis=-1); cold, wet = dry(grid(360, 180), climate(grid(360, 180)))
    print("海 %.1f%%  高さ %.0f〜%.0f m" % ((area * (h < 0)).sum() / area.sum() * 100, h.min(), h.max()))
    byte = lambda x: np.clip(np.round(x), 0, 255).astype("u1").tobytes(); tops = crests(h); lie = lay(grid(360, 180), h)
    trod, more = marks(g, h)
    gap = np.minimum(_all.query(g.reshape(-1, 3) * R, distance_upper_bound=40, workers=-1)[0], np.maximum(cKDTree(np.concatenate([q[0] for q in tops]) * R).query(g.reshape(-1, 3) * R, distance_upper_bound=70, workers=-1)[0] - 30, 0))
    raw = zlib.compress((np.round(h * 16) / 16).astype("<f2").tobytes() + byte(np.stack([trod, more], -1) * 255) + byte(np.minimum(gap, 40) * 6), 9); (ROOT / "world/earth.bin").write_bytes(byte(cold * 255) + byte(np.maximum(128 + wet * 127, 1)) + byte(128 + lie * 127) + raw); print("書き出し", 194400 + len(raw))
    print("跡 %d  尾根の頂 %s" % (len(STEPS), [(round(q[1] * 6), round(q[2])) for q in tops]))
    for c in ROUTES: s = np.sort([far(c, q[0]).argmin() * 6 for q in STEPS if far(c, q[0]).min() < q[1] + 60]); print("  道筋 %d m、跡の間 %s" % (len(c) * 6, np.diff(s).tolist()))
