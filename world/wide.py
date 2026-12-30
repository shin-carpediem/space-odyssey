"""地球のほかの星に残る街の、広い道の網を作る。中心・中間・外れで道の形と役目が違い、外れは野へほどけていく。
  uv run --with numpy --with pillow python -I world/wide.py
地形の起伏は world/wide_ground.gd が書き出した world/wide_ground.bin から読む。
街の平面座標 (x 東, z 南, m) で、次の二つを書き出す。すべてこのスクリプトが式で描く形で、実在の町のデータは使わない。
  world/wide.png   道の地図 (街ごとに TILE 画素角を横に並べる。描くのは shaders/terrain.gdshader。画素の中身は world/streets.py と同じ)
  world/wide.json  街ごとの広さ、道の網 (交差点と区間)、空き地 [x, z, 半径, 道を向く角度, 区]、街灯・並木・扉の場所、草木を置かない升
区: 0 中心の高い街 / 1 にぎわう中ほど / 2 家並み / 3 仕事場 (工場・港・倉) / 4 外れの野に点々と / 5 広場と庭"""
import base64, json, math
from pathlib import Path
import numpy as np
from PIL import Image

TILE, PLAZA, OUT = 512, 58.0, Path(__file__).parent
SQ, RISE, LANE = 5.0, 3.6, 2.8   # 道の半分の幅: 大通り / ふつう / 細い道

class Town:
    def __init__(s, radius, seed, ground): s.R, s.rng, s.seg, s.ground = radius, np.random.default_rng(seed), [], ground
    def line(s, p, q, w, where=None, step=9.0):
        """まっすぐな道。where(x, z) が偽の所は描かない"""
        p, q = np.array(p, float), np.array(q, float); n = max(1, int(np.hypot(*(q - p)) / step)); s.path([p + (q - p) * i / n for i in range(n + 1)], w, where)
    def path(s, pts, w, where=None):
        for a, b in zip(pts, pts[1:]):
            m = (np.array(a) + np.array(b)) / 2; r = np.hypot(*m)
            if r > PLAZA - 1 and max(np.hypot(*a), np.hypot(*b)) < s.R - 14 and (where is None or where(*m)): s.seg.append((tuple(a), tuple(b), w))
    def ring(s, r, w, a0=0.0, a1=math.tau, c=(0, 0), where=None):
        n = max(10, int(abs(a1 - a0) * r / 11)); s.path([(c[0] + math.cos(a0 + (a1 - a0) * i / n) * r, c[1] + math.sin(a0 + (a1 - a0) * i / n) * r) for i in range(n + 1)], w, where)
    def spoke(s, a, r0, r1, w, bend=0.0, where=None):
        """中心から外へ向かう道。bend で、外へ行くほど曲がる"""
        n = int((r1 - r0) / 11); s.path([(math.cos(a + bend * (i / n) ** 2) * (r0 + (r1 - r0) * i / n), math.sin(a + bend * (i / n) ** 2) * (r0 + (r1 - r0) * i / n)) for i in range(n + 1)], w, where)
    def grid(s, turn, du, dv, w, where, gap=0.0, c=(0, 0)):
        """du × dv の街区。gap の割合だけ、通りが抜けて街区がつながる"""
        ca, sa = math.cos(turn), math.sin(turn); at = lambda u, v: (c[0] + u * ca - v * sa, c[1] + u * sa + v * ca); L = s.R
        for d, e, flip in ((du, dv, 0), (dv, du, 1)):
            for i in range(-int(L / d) - 1, int(L / d) + 2):
                for j in range(-int(L / e) - 1, int(L / e) + 2):
                    if s.rng.random() < gap: continue
                    p, q = (i * d, j * e), (i * d, (j + 1) * e)
                    s.line(at(*(p[::-1] if flip else p)), at(*(q[::-1] if flip else q)), w, where)
    def wander(s, a, r0, r1, w, sway=.45):
        """外れの野へ、曲がりながら細っていく道。丘にぶつかる前に、なだらかな方へ向きを変える"""
        p = np.array((math.cos(a) * r0, math.sin(a) * r0)); h = a; pts = [p]
        while np.hypot(*p) < r1 and len(pts) < 90:
            h += s.rng.normal(0, .13); h = math.atan2(p[1], p[0]) + np.clip((h - math.atan2(p[1], p[0]) + math.pi) % math.tau - math.pi, -sway * 2, sway * 2); way = [h + q for q in (0, .25, -.25, .5, -.5, .8, -.8, 1.1, -1.1)]
            way = [q for q in way if s.ground.ok([p + g * np.array((math.cos(q), math.sin(q))) for g in (6, 11, 17)], .42).all()]
            if not way: break
            h = way[0]; p = p + 11 * np.array((math.cos(h), math.sin(h))); pts.append(p)
        s.path(pts, w); return pts

def arc(x, z): return math.atan2(z, x)
def turn_to(a, b): return abs((a - b + math.pi) % math.tau - math.pi)   # 二つの向きの開き

# --- 街ごとの形 --- 戻り値: その場所の区
def future(t):   # 庭園都市: ゆるく渦を巻く大通りと、輪の道。外れは丸い庭を連ねた枝
    for i in range(6): t.spoke(i * math.tau / 6, PLAZA, t.R * .62, SQ, .55)
    for i in range(12): t.spoke((i + .5) * math.tau / 12, 128, t.R * .60, LANE, .55)
    for f, w in ((128, RISE), (205, LANE), (285, SQ), (t.R * .60, RISE)): t.ring(f, w)
    pods = []
    for i in range(6):
        a = i * math.tau / 6 + .55; c = t.R * .60 + 78; t.spoke(a, t.R * .60, c - 46, RISE); o = (math.cos(a) * c, math.sin(a) * c); t.ring(46, LANE, c=o); pods.append(o)
        t.wander(a + .52, t.R * .60, t.R * .97, LANE); t.spoke(a, c + 46, c + 82, LANE); o2 = (math.cos(a) * (c + 109), math.sin(a) * (c + 109)); t.ring(27, LANE, c=o2); pods.append(o2)
    def zone(x, z):
        r = math.hypot(x, z); a = arc(x, z)
        if any(math.hypot(x - o[0], z - o[1]) < q for o, q in zip(pods, (40, 21) * 6)): return 5
        if r < 128: return 0
        if r < 285: return 5 if turn_to(a, 2.2) < .32 and r > 205 else 1
        if r < t.R * .60: return 3 if turn_to(a, -.6) < .5 else 2
        return 4
    return zone

def steam(t):   # 工場の街: 斜めの大通りが広場を貫き、操車場の平行な線、煤けた長屋の列、外れは丘へ登る小道
    for a in (.35, .35 + math.pi, -1.05, -1.05 + math.pi): t.spoke(a, PLAZA, t.R * .8, SQ)
    old = lambda x, z: math.hypot(x, z) < 190; t.grid(.35, 48, 62, LANE, old, .18); t.ring(190, RISE)
    yard = lambda x, z: math.hypot(x, z) > 190 and 90 < x * math.cos(.35) + z * math.sin(.35) < 420 and -45 < -x * math.sin(.35) + z * math.cos(.35) < 260
    t.grid(.35, 150, 44, RISE, yard)
    row = lambda x, z: 190 < math.hypot(x, z) < t.R * .66 and x * math.cos(.35) + z * math.sin(.35) < 60
    t.grid(-1.05 + math.pi / 2, 118, 36, LANE, row, .06); t.ring(t.R * .66, RISE)
    for f in (246, 300, 350): t.ring(f, LANE, -1.05, .30)   # 丘の手: 弓なりの道に、庭のある家
    for i in range(5): t.spoke(-.95 + i * .28, 190, t.R * .66, LANE, .12)
    for i in range(14): t.wander(i * math.tau / 14 + .2, t.R * .66, t.R * .97, LANE, .8)
    def zone(x, z):
        r = math.hypot(x, z)
        if yard(x, z): return 3
        if r < 120: return 0
        if r < 190: return 1
        return 2 if r < t.R * .66 else 4
    return zone

def colony(t):   # 基地: まん中の拠点から管のようにまっすぐ伸びる道と、その先の五つの丸い集落
    t.ring(118, RISE); t.ring(175, LANE); hubs = []
    for i in range(5):
        a = i * math.tau / 5 + .3; far = t.R * (.68 if i % 2 else .58); o = (math.cos(a) * far, math.sin(a) * far); t.spoke(a, PLAZA, far - 62, SQ); t.ring(62, RISE, c=o); t.ring(98, LANE, c=o, a0=a - 2.0, a1=a + 2.0); hubs.append(o)
        for k in range(3): b = a - 1 + k; t.line((o[0] + math.cos(b) * 62, o[1] + math.sin(b) * 62), (o[0] + math.cos(b) * 150, o[1] + math.sin(b) * 150), LANE)
    for i in range(10): t.spoke(i * math.tau / 10 + .3, PLAZA, 175, LANE)
    def zone(x, z):
        r = math.hypot(x, z); d = [math.hypot(x - o[0], z - o[1]) for o in hubs]; k = int(np.argmin(d))
        if r < 118: return 0
        if r < 190: return 1
        if d[k] < 56: return 5 if d[k] < 22 else 1
        return (3 if k in (0, 3) else 2) if d[k] < 125 else 4
    return zone

def ancient(t):   # 都: 広い参道が一本貫き、その両脇に方形の区画。片側に半円の劇場の丘。外れは畑の畦のような道
    ax = .5; ca, sa = math.cos(ax), math.sin(ax); uv = lambda x, z: (x * ca + z * sa, -x * sa + z * ca)
    for a in (ax, ax + math.pi): t.spoke(a, PLAZA, t.R * .92, SQ)
    for a in (ax + math.pi / 2, ax - math.pi / 2): t.spoke(a, PLAZA, t.R * .5, RISE)
    core = lambda x, z: abs(uv(x, z)[0]) < 235 and abs(uv(x, z)[1]) < 140; t.grid(ax, 78, 70, LANE, core)
    for v in (-140, 140): t.line((-235 * ca - v * -sa * -1, -235 * sa + v * ca), (235 * ca - v * sa, 235 * sa + v * ca), RISE)
    fan = (-sa * 235, ca * 235)
    for r in (45, 82, 120): t.ring(r, LANE, ax, ax + math.pi, fan)
    for i in range(6): b = ax + (i + .5) * math.pi / 6; t.line((fan[0] + math.cos(b) * 45, fan[1] + math.sin(b) * 45), (fan[0] + math.cos(b) * 170, fan[1] + math.sin(b) * 170), LANE)
    low = lambda x, z: uv(x, z)[1] < -140 and math.hypot(x, z) < t.R * .68; t.grid(ax + .12, 62, 50, LANE, low, .28); t.ring(t.R * .70, RISE)
    t.grid(ax, 66, 47, LANE, lambda x, z: abs(uv(x, z)[0]) > 234 and abs(uv(x, z)[1]) < 142 and math.hypot(x, z) < t.R * .70, .12)
    for i in range(8): t.wander(i * math.tau / 8 + .9, t.R * .70, t.R * .97, LANE)
    def zone(x, z):
        u, v = uv(x, z); r = math.hypot(x, z); f = math.hypot(x - fan[0], z - fan[1])
        if f < 42 or abs(v) < 26 and 110 < abs(u) < 235: return 5
        if r < 125: return 0
        if core(x, z): return 1
        if r > t.R * .70: return 4
        return 3 if v > 140 and f > 125 else 2
    return zone

def machine(t):   # 基板: 直角と45度だけの道。太い母線から細い線が枝分かれし、外れでは線が途切れて端子だけが残る
    for a in range(4): t.spoke(a * math.pi / 2, PLAZA, t.R * .9, SQ)
    t.grid(0, 58, 58, LANE, lambda x, z: max(abs(x), abs(z)) < 150)
    sq = lambda d, w: [t.line(p, q, w) for p, q in zip([(d, -d * .4), (d * .4, -d), (-d * .4, -d), (-d, -d * .4), (-d, d * .4), (-d * .4, d), (d * .4, d), (d, d * .4)], [(d * .4, -d), (-d * .4, -d), (-d, -d * .4), (-d, d * .4), (-d * .4, d), (d * .4, d), (d, d * .4), (d, -d * .4)])]
    sq(210, RISE); sq(320, SQ)
    for sx in (-1, 1):
        for sz in (-1, 1):
            for i in range(5):
                x, z = 210 - i * 22, 90 + i * 24; run = 120 + 40 * ((i * 3) % 4)
                t.line((sx * x, sz * z), (sx * (x + 60), sz * (z + 60)), LANE); t.line((sx * (x + 60), sz * (z + 60)), (sx * (x + 60 + run * .8), sz * (z + 60)), LANE)
                t.line((sx * (x + 60), sz * (z + 60)), (sx * (x + 60), sz * (z + 60 + run)), LANE)
    def zone(x, z):
        m = max(abs(x), abs(z)); r = math.hypot(x, z)
        if m < 90: return 0
        if m < 150: return 1
        if r < 235: return 5 if x > 0 and z < 0 and m < 200 else 1
        if r < t.R * .72: return 3 if x * z > 0 else 2
        return 4
    return zone

def cyber(t):   # 密な街: 狭い升目を斜めの大通りが切り裂き、水路のような環が囲む。外れへ行くほど升目が欠けて、暗い空き地が広がる
    for a in (.6, .6 + math.pi, 2.0, 2.0 + math.pi): t.spoke(a, PLAZA, t.R * .85, SQ)
    t.grid(0, 40, 52, LANE, lambda x, z: math.hypot(x, z) < 165, .06); t.ring(165, SQ)
    t.grid(.6, 66, 46, LANE, lambda x, z: 165 < math.hypot(x, z) < t.R * .62, .16); t.ring(t.R * .62, RISE)
    t.grid(2.0, 92, 74, LANE, lambda x, z: t.R * .62 < math.hypot(x, z) < t.R * .93, .52)
    def zone(x, z):
        r = math.hypot(x, z); a = arc(x, z)
        if r < 165: return 0
        if r < t.R * .62: return 3 if turn_to(a, 1.3) < .55 else (5 if turn_to(a, -1.6) < .16 else 1 if r < t.R * .42 else 2)
        return 4
    return zone

def hamlet(t):   # 二つめの小さな街: 広場をひと回りして、三本の道が野へ伸びる
    t.ring(112, RISE); t.ring(170, LANE, .4, 4.6)
    for i in range(7): t.spoke(i * math.tau / 7, PLAZA, 112, LANE)
    for i in range(3): t.spoke(i * math.tau / 3 + .5, PLAZA, 175, SQ); t.wander(i * math.tau / 3 + .5, 175, t.R * .97, RISE)
    for i in range(4): t.wander(i * math.tau / 4 + 1.1, 112, t.R * .9, LANE)
    def zone(x, z):
        r = math.hypot(x, z)
        return 0 if r < 84 else 1 if r < 118 else 2 if r < 185 else 4
    return zone

# 街 (星の文明 # 街の番号) -> [半径, 形]
TOWNS = {"future#0": (600, future), "future#1": (300, hamlet), "steam#0": (600, steam), "colony#0": (500, colony), "ancient#0": (560, ancient), "machine#0": (520, machine), "cyber#0": (540, cyber), "cyber#1": (300, hamlet)}

class Ground:   # 街の下の野の起伏 (world/wide_ground.gd が書き出す)。道はなだらかな所だけを通り、家は、もう少し急な所まで段を組んで建つ
    CELLS = 160
    def __init__(s, i, span):
        n = s.CELLS; s.k = span / n; a = np.frombuffer((OUT / "wide_ground.bin").read_bytes(), "<i2", n * n, i * n * n * 2).reshape(n, n).astype(float) / 10; s.a = np.where(a < -3000, np.nan, a)
    def at(s, P):   # 起伏。水の上や、遺構と野の扉の前は nan
        q = np.clip(np.atleast_2d(P) / s.k + s.CELLS / 2 - .5, 0, s.CELLS - 1.001); i = q.astype(int); u, v = (q - i).T; x, z = i.T
        return (s.a[z, x] * (1 - u) + s.a[z, x + 1] * u) * (1 - v) + (s.a[z + 1, x] * (1 - u) + s.a[z + 1, x + 1] * u) * v
    def ok(s, P, tilt):   # どちらを向いた坂も tilt より緩いか (Town.open と同じ測り方)
        P = np.atleast_2d(P); a = s.at(P); return np.all([np.abs(s.at(P + d) - a) < tilt * 6 for d in ((6, 0), (-6, 0), (0, 6), (0, -6))], 0)

def tidy(pos, edges, ground, R):
    """行き止まりの短い枝を落とす。戻り値の三つめは、残った行き止まりに建てる物の [中心 x, z, 半径, 向き]。物を置けない行き止まりは、置ける所まで道を縮める"""
    edges = list(edges); ends = []
    for left in range(400):
        deg = np.bincount(np.array([e[:2] for e in edges]).ravel(), minlength=len(pos)); A = pos[[e[0] for e in edges]]; D = pos[[e[1] for e in edges]] - A; H = np.array([e[2] for e in edges]); drop = set(); ends = []
        for j, (a, b, w) in enumerate(edges):
            if deg[a] != 1 and deg[b] != 1: continue
            if deg[b] != 1: a, b = b, a
            run, k, at = np.hypot(*(pos[b] - pos[a])), j, a   # 分かれ道までの長さ
            while run < 30 and deg[at] == 2:
                k = next(i for i, e in enumerate(edges) if i != k and at in e[:2]); at = edges[k][0] + edges[k][1] - at; run += np.hypot(*(pos[edges[k][0]] - pos[edges[k][1]]))
            d = (pos[b] - pos[a]) / np.hypot(*(pos[b] - pos[a])); put = None
            for r in (10, 8, 6):
                c = pos[b] + d * (r + 1.5); t = np.clip(((c - A) * D).sum(1) / (D * D).sum(1), 0, 1); gap = np.hypot(*(A + t[:, None] * D - c).T) - H; gap[j] = 99   # ほかの道をふさがない
                rim = c + r * np.array([(math.cos(q), math.sin(q)) for q in np.arange(8) * math.pi / 4]) * .8
                if np.hypot(*c) < R - 14 and ground.ok(np.vstack([c, rim]), .6).all() and gap.min() > r + 1 and min((math.hypot(c[0] - e[0], c[1] - e[1]) - r - e[2] for e in ends), default=9) > 1: put = (c[0], c[1], r, math.atan2(-d[0], -d[1])); break
            if run < 30 or put is None: drop.add(j)
            else: ends.append(put)
        if not drop: break
        edges = [e for j, e in enumerate(edges) if j not in drop]
    used = sorted({k for e in edges for k in e[:2]}); new = {k: i for i, k in enumerate(used)}
    return pos[used], [(new[a], new[b], w) for a, b, w in edges], ends

def knit(seg):
    """線分の集まりを、交わる所で切って一つの網にする: 交差点 (x, z) と区間 (a, b, 半分の幅)。ほかとつながらない切れ端は捨てる"""
    P = np.array([s[0] for s in seg]); D = np.array([s[1] for s in seg]) - P; cuts = [[0.0, 1.0] for _ in seg]
    for i in range(len(seg)):
        w = P - P[i]; den = D[i, 0] * D[:, 1] - D[i, 1] * D[:, 0]; ok = np.abs(den) > 1e-6; d = np.where(ok, den, 1)
        u = (w[:, 0] * D[:, 1] - w[:, 1] * D[:, 0]) / d; v = (w[:, 0] * D[i, 1] - w[:, 1] * D[i, 0]) / d
        cuts[i] += [float(np.clip(x, 0, 1)) for x in u[ok & (u > -.02) & (u < 1.02) & (v > -.02) & (v < 1.02)]]
    pos, edges, box = [], {}, {}
    def node(p):   # 2.5m 以内の点は一つにまとめる
        x, z = float(p[0]), float(p[1]); i, j = int(x // 2.5), int(z // 2.5)
        for a in (0, -1, 1):
            for b in (0, -1, 1):
                for k in box.get((i + a, j + b), ()):
                    if math.hypot(pos[k][0] - x, pos[k][1] - z) < 2.5: return k
        box.setdefault((i, j), []).append(len(pos)); pos.append((x, z)); return len(pos) - 1
    for i, s in enumerate(seg):
        c = sorted(cuts[i])
        for a, b in zip(c, c[1:]):
            if (b - a) * np.hypot(*D[i]) < 1.0: continue
            q = tuple(sorted((node(P[i] + D[i] * a), node(P[i] + D[i] * b))))
            if q[0] != q[1]: edges[q] = max(edges.get(q, 0), s[2])
    root = list(range(len(pos)))
    def top(k):
        while root[k] != k: root[k] = root[root[k]]; k = root[k]
        return k
    for a, b in edges: root[top(a)] = top(b)
    size = np.bincount([top(k) for k in range(len(pos))], minlength=len(pos)); keep = [k for k in range(len(pos)) if top(k) == size.argmax()]; new = {k: i for i, k in enumerate(keep)}
    return np.array([pos[k] for k in keep]), [(new[a], new[b], w) for (a, b), w in sorted(edges.items()) if a in new]

def near(P, A, D, H):
    """点 P から、いちばん近い道について [縁までの距離 (道の中は負), 中心線のいちばん近い点への向きと距離, その区間の番号]"""
    L2 = (D * D).sum(1); best = np.full(len(P), 1e9); mid = np.zeros((len(P), 2)); idx = np.zeros(len(P), int); cell = np.floor(P / 40).astype(int); key = cell[:, 0] * 1000 + cell[:, 1]; order = np.argsort(key, kind="stable")
    for own in np.split(order, np.flatnonzero(np.diff(key[order])) + 1):   # 40m の升ごとに、いちばん近い道になりうる区間だけを調べる
        o = (cell[own[0]] + .5) * 40; t = np.clip(((o - A) * D).sum(1) / L2, 0, 1); far = np.hypot(*(A + t[:, None] * D - o).T) - H; c = np.flatnonzero(far < far.min() + 62)
        p = P[own][:, None, :] - A[None, c]; t = np.clip((p * D[None, c]).sum(2) / L2[None, c], 0, 1); v = t[..., None] * D[None, c] - p; e = np.linalg.norm(v, axis=2) - H[None, c]; k = e.argmin(1); q = np.arange(len(k))
        best[own] = e[q, k]; mid[own] = v[q, k]; idx[own] = c[k]
    return best, mid, idx

# 区ごとの空き地: [いちばん大きい半径, いちばん小さい半径, 隣とのすき間, 埋める割合, 道からの遠さの上限]
ROOM = {0: (15, 7, 1.5, .95, 40), 1: (12, 5, 1.2, .92, 26), 2: (7.5, 4.6, .6, .95, 13), 3: (18, 9, 3, .85, 45), 4: (9, 5, 16, .42, 24), 5: (12, 9, 30, .5, 60)}

def bake(i, name, radius, shape):
    span = radius * 2 + 40; ground = Ground(i, span); t = Town(radius, i + 11, ground); t.ring(PLAZA, RISE); zone = shape(t); rng = t.rng
    mids = np.array([(np.array(a) + np.array(b)) / 2 for a, b, _w in t.seg]); fit = ground.ok(mids, .45) & ground.ok([q[0] for q in t.seg], .45) & ground.ok([q[1] for q in t.seg], .45)
    pos, edges, ends = tidy(*knit([q for q, on in zip(t.seg, fit) if on]), ground, radius)   # 道は、なだらかな所だけに残る。だから街の形は、丘を避けて谷に沿う
    A = pos[[e[0] for e in edges]]; D = pos[[e[1] for e in edges]] - A; H = np.array([e[2] for e in edges]); ang = np.arctan2(D[:, 1], D[:, 0])
    c = (np.arange(TILE) + .5) / TILE * span - span / 2; gx, gz = np.meshgrid(c, c); G = np.stack([gx.ravel(), gz.ravel()], 1); e, m, k = near(G, A, D, H)
    deg = np.bincount(np.array([q[:2] for q in edges]).ravel(), minlength=len(pos)); J = pos[deg >= 3]; jd = np.full(len(G), 1e9)
    for q in J:   # 32m より遠くは使わないので、交差点のまわりの画素だけ
        a, b = [max(0, int((v - 33 + span / 2) / span * TILE)) for v in q]; w = int(66 / span * TILE) + 2; own = (np.arange(b, min(TILE, b + w))[:, None] * TILE + np.arange(a, min(TILE, a + w))[None]).ravel(); jd[own] = np.minimum(jd[own], np.hypot(G[own, 0] - q[0], G[own, 1] - q[1]))
    px = np.stack([m[:, 0] / 32 + .5, m[:, 1] / 32 + .5, jd / 32], 1); code = np.searchsorted([3.2, 4.3], H[k]) * 64 + np.floor((ang[k] % math.pi) / math.pi * 64).astype(int) % 64
    tile = np.dstack([(np.clip(px, 0, 1) * 255 + .5).astype("u1").reshape(TILE, TILE, 3), code.astype("u1").reshape(TILE, TILE)])
    yaw = lambda j: math.atan2(-D[j, 1], D[j, 0])   # 建物の辺を、道の向きにそろえる回転
    c = np.arange(-110, 110.1, 1.5); gx, gz = np.meshgrid(c, c); W = np.stack([gx.ravel(), gz.ravel()], 1); e, m, k = near(W, A, D, H); ok = (np.abs(e - 1.0) < .35) & (np.hypot(W[:, 0], W[:, 1]) > PLAZA + 8); gates = []
    for q in ends: ok &= np.hypot(W[:, 0] - q[0], W[:, 1] - q[1]) > q[2] + 9   # 扉の前は、行き止まりの家でふさがない
    for sx, sz in ((-1, -1), (1, -1), (-1, 1), (1, 1)): j = np.where(ok, np.hypot(W[:, 0] - sx * 62, W[:, 1] - sz * 40), 1e9).argmin(); gates.append((W[j, 0], W[j, 1], yaw(k[j]))); ok &= np.hypot(*(W - W[j]).T) > 25   # 二つの扉を同じ所に置かない
    # 空き地: 区ごとの大きさの円を、道ばたから詰める
    c = np.arange(-radius, radius + .1, 4.0); gx, gz = np.meshgrid(c, c); P = np.stack([gx.ravel(), gz.ravel()], 1) + rng.uniform(-1.4, 1.4, (gx.size, 2)); rr = np.hypot(P[:, 0], P[:, 1]); P = P[(rr < radius - 14) & (rr > PLAZA + 9)]
    e, m, k = near(P, A, D, H); Z = np.array([zone(*p) for p in P]); rule = np.array([ROOM[z] for z in range(6)])[Z]; room = np.minimum(e - 1.8, rule[:, 0]); flat_ = ground.ok(P, .58)
    lots = [(g[0], g[1], 3.0, 0.0, 0) for g in gates] + [(*q, 5 if q[2] > 7 and j % 2 else 4) for j, q in enumerate(ends)]; L = np.zeros((9000, 3)); n = len(lots); L[:n] = [q[:3] for q in lots]   # 道の行き止まりには、家か、ひとつきりの大きな物が立つ
    for j in np.argsort(-(room - .25 * np.maximum(e - room, 0) + rng.uniform(0, 1.5, len(P)))):
        if not flat_[j] or room[j] < rule[j, 1] or e[j] - room[j] > rule[j, 4]: continue
        r = min(room[j], (np.hypot(L[:n, 0] - P[j, 0], L[:n, 1] - P[j, 1]) - L[:n, 2] - rule[j, 2]).min())
        if r >= rule[j, 1]: L[n] = P[j, 0], P[j, 1], r; n += 1; lots.append((P[j, 0], P[j, 1], r, math.atan2(m[j, 0], m[j, 1]), int(Z[j]) if rng.random() < rule[j, 3] else -1))
    lots = [q for q in lots[4:] if q[4] >= 0]; lots.sort(key=lambda q: math.hypot(q[0], q[1]))
    n = math.ceil(span / 8); c = (np.arange(n) + .5 - n / 2) * 8; gx, gz = np.meshgrid(c, c); Q = np.stack([gx.ravel(), gz.ravel()], 1); full = near(Q, A, D, H)[0] < 4   # 野の草木を置かない升: 道と家と、中心の広場
    for q in lots: full |= np.hypot(Q[:, 0] - q[0], Q[:, 1] - q[1]) < q[2] + 4
    full |= np.hypot(Q[:, 0], Q[:, 1]) < radius * .45
    lamps, trees = [], []
    for j in range(len(edges)):
        L = np.hypot(*D[j]); nrm = np.array((-D[j, 1], D[j, 0])) / L; out_ = np.hypot(*(A[j] + D[j] / 2)) / radius
        for out, step, off in ((lamps, 38.0 + 40 * max(0, out_ - .6), .8), (trees, 20.0, 1.2)):
            for _ in range(int(L / step + rng.random())): side = 1 if rng.random() < .5 else -1; out.append(tuple(A[j] + D[j] * rng.random() + nrm * side * (H[j] + off)) + (math.atan2(nrm[0] * side, nrm[1] * side),))
    def clear(items):
        Q = np.array(items); e, m, k = near(Q[:, :2], A, D, H); r = np.hypot(Q[:, 0], Q[:, 1])
        return [q for q, d, c in zip(items, e, r) if d > .5 and PLAZA + 4 < c < radius - 14 and all(math.hypot(q[0] - g[0], q[1] - g[1]) > 3 for g in gates)]
    flat = lambda rows, n: [round(float(v), 2 if c >= n else 1) for row in rows for c, v in enumerate(row)]
    n = [sum(q[4] == z for q in lots) for z in range(6)]; print(name, "半径", radius, "交差点", len(J), "区間", len(edges), "道", int(np.hypot(D[:, 0], D[:, 1]).sum()), "m 空き地", len(lots), "区ごと", n, "街灯", len(lamps), "行き止まり", len(ends)); assert min(n[0], n[1], n[2], n[4]) > 8
    return tile, {"tile": i, "span": span, "radius": radius, "cells": math.ceil(span / 8), "full": base64.b64encode(np.packbits(full, bitorder="little").tobytes()).decode(), "n": flat(pos, 9), "e": [v for a, b, h in edges for v in (a, b, h)], "lots": flat(lots, 3), "lamps": flat(clear(lamps), 2), "trees": flat([q[:2] for q in clear(trees)], 9), "gates": flat(gates, 2)}

if __name__ == "__main__":
    made = [bake(i, name, *TOWNS[name]) for i, name in enumerate(TOWNS)]
    Image.fromarray(np.hstack([m[0] for m in made]), "RGBA").save(OUT / "wide.png", optimize=True)
    (OUT / "wide.json").write_text(json.dumps({name: m[1] for name, m in zip(TOWNS, made)}, ensure_ascii=False, separators=(",", ":")))
