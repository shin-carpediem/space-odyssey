"""地球の山に、水が刻んだ谷と尾根を作る。山の並び (world/planet.gd の _plain_height) の上に雨を流し、削れた深さだけを書き出す。
  uv run --with numpy --with scipy --with numba python -I world/ridges.py
  world/ridges.bin   削れた深さの地図 (緯度経度。world/planet.gd の cut が読む)
頂のまわり・海辺・平野・街・遺構・あけておく所・自然遺産の地面は削らない (頂のまわりだけは、浅くなら削る)。谷は外へ下るように刻み、水の抜けなくなった所は埋め戻すので、出口のない穴は増えない。
_plain_height か、街・遺構・あけておく所・自然遺産の場所が変わったら、作り直す。"""
import heapq, json, subprocess, sys, tempfile, zlib
from pathlib import Path
import numpy as np
from numba import njit
from scipy.ndimage import map_coordinates
from scipy.spatial import cKDTree

ROOT = Path(__file__).parent.parent; sys.path.insert(0, str(ROOT / "world")); import earth
R = earth.R
W, H = 4096, 2048      # 地図の升。赤道で 6.1m
TILE = 16              # 升をこの大きさの札に分け、削れた札だけを持つ
UNIT = 1 / 16          # 深さの刻み (m)
FOOT = 34.0            # この高さより下は平野。削らない
NEAR, FADE = 170, 130  # 元は海だった新しい陸の山は、道筋と場所からこの近さ (m) だけを削る。表を大きくしないため。遠くの山は、なだらかなまま / 削る所から削らない所への移り
STEP = 5.5             # 水を流す点の間隔 (m)
SOFT, ROUNDS, TALUS, SHOULDER, HEAD = .35, 40, 1.15, 7.0, 20   # 一回に削れる強さ / 回数 / 谷の壁の、いちばん急な傾き / 頂のまわり (およそ70m) で削ってよい深さ (m) / 谷が始まるのに要る広さ (点の数)
UNEVEN = .25           # 壁の急さのむら (割合)
ROUGH = 7.0            # 斜面のでこぼこの深さ (m)

# ゲームの中の、削る前の高さと、削ってはいけない所を聞く
ASK = """extends SceneTree
func _init(): go()
func go():
	await process_frame
	var p := Planet.new(); p.setup(Galaxy.earth(), 1)
	var keep := []
	for c in p.cities: keep.append([c.center.x, c.center.y, c.center.z, c.radius + 180])
	for n in p.ruins: keep.append([n.position.x, n.position.y, n.position.z, 130])
	for n in p.spared: keep.append([n.origin.x, n.origin.y, n.origin.z, 12])
	for n in p.wonders: keep.append([n.position.x, n.position.y, n.position.z, n.get_meta("r") + 8])
	FileAccess.open("%(dir)s/keep.json", FileAccess.WRITE).store_string(JSON.stringify(keep, "", true, true))
	var q := FileAccess.get_file_as_bytes("%(dir)s/ask.bin").to_float32_array(); var n := q.size() / 3; var out := PackedFloat32Array(); out.resize(n)
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(func(b):
		for i in range(b * 4096, mini((b + 1) * 4096, n)): var d := Vector3(q[i * 3], q[i * 3 + 1], q[i * 3 + 2]).normalized(); out[i] = p._plain_height(d) - (p._untrod(d) if %(wild)s else 0.0), n / 4096 + 1))
	FileAccess.open("%(dir)s/told.bin", FileAccess.WRITE).store_buffer(out.to_byte_array()); quit()
"""
def ask(d, wild=False):   # wild: 街の建たない敷地が、ならさずに野山へ戻ったあとの高さ
    with tempfile.TemporaryDirectory() as t:
        Path(t, "ask.gd").write_text(ASK % {"dir": t, "wild": str(wild).lower()}); d.astype("<f4").tofile(Path(t, "ask.bin"))
        subprocess.run(["godot", "--headless", "--path", str(ROOT), "-s", t + "/ask.gd"], check=True, capture_output=True)
        return np.fromfile(Path(t, "told.bin"), "<f4").astype(float), np.array(json.loads(Path(t, "keep.json").read_text()))

def grid(w, h, y=0, n=None):   # 緯度経度の升の中心の向き (y 段めから n 段)。planet.gd の _land と同じ向き
    la = np.radians(90 - (np.arange(y, y + (n or h)) + .5) * 180 / h)[:, None]; lo = np.radians((np.arange(w) + .5) * 360 / w - 180)[None]
    return np.stack([np.cos(la) * np.cos(lo), np.sin(la) * np.ones_like(lo), -np.cos(la) * np.sin(lo)], -1)

def smooth(a, b, x): x = np.clip((x - a) / (b - a), 0, 1); return x * x * (3 - 2 * x)

# 低い所から順に水面を上げていき、どの点から出た水も必ず外へ抜ける道筋 (to) と、低い順の並び (order) を作る
@njit
def drain(h, fixed, near, far, steep=True):
    n = len(h); fill = np.full(n, np.inf); to = np.full(n, -1, np.int64); order = np.empty(n, np.int64); q = [(0.0, 0)]; q.pop(); m = 0
    for i in range(n):
        if fixed[i]: fill[i] = h[i]; heapq.heappush(q, (h[i], i))
    done = np.zeros(n, np.bool_)
    while q:
        f, i = heapq.heappop(q)
        if done[i]: continue
        done[i] = True; order[m] = i; m += 1
        for j in near[i]:
            if j >= 0 and not done[j]:
                v = max(h[j], f)
                if v < fill[j]: fill[j] = v; to[j] = i; heapq.heappush(q, (v, j))
    for i in range(n if steep else 0):   # くぼみの外では、いちばん急に下る方へ流す
        if fixed[i] or not done[i] or fill[i] > h[i]: continue
        best = 0.0
        for k in range(near.shape[1]):
            j = near[i, k]
            if j >= 0 and fill[j] < fill[i] and (fill[i] - fill[j]) / far[i, k] > best: best = (fill[i] - fill[j]) / far[i, k]; to[i] = j
    return to, order[:m], fill

# 高い所から順に水を抜いていき、別の山とつながる鞍部からどれだけ高いか (頂の際立ち) を点ごとに出す
@njit
def stand(h, near):
    n = len(h); up = np.full(n, -1, np.int64); top = np.zeros(n)
    for i in np.argsort(-h):
        up[i] = i; best = i; top[i] = 0
        for j in near[i]:
            if j < 0 or up[j] < 0: continue
            while up[j] != j: up[j] = up[up[j]]; j = up[j]
            if j == best: continue
            if h[j] > h[best]: top[best] = h[best] - h[i]; up[best] = j; best = j
            else: top[j] = h[j] - h[i]; up[j] = best
    for i in range(n):
        if up[i] == i: top[i] = h[i]
    return top

@njit
def carve(h, fixed, low, soft, to, order, xyz, talus):
    area = np.ones(len(h))
    for i in order[::-1]:
        if to[i] >= 0: area[to[i]] += area[i]
    for i in order:
        j = to[i]
        if fixed[i] or j < 0 or h[i] <= h[j]: continue
        d = np.sqrt(((xyz[i] - xyz[j]) ** 2).sum()); f = soft[i] * max(area[i] - HEAD, 0) ** .5 / d
        v = min((h[i] + f * h[j]) / (1 + f), h[j] + d * talus[i])   # 流れの多い谷ほど深く掘れ、急になりすぎた壁は崩れる
        h[i] = min(h[i], max(v, low[i], h[j]))
    return area

def links(tree, xyz): far, near = tree.query(xyz, 9, distance_upper_bound=STEP * 2.5, workers=-1); return far[:, 1:], np.where(near == len(xyz), -1, near)[:, 1:]

# 削ってよい度合い。0 以下は削らない、1 以上はふつうに削る
def worth(p): return np.maximum((NEAR - cKDTree(earth.LINE * R).query(p * R, workers=-1)[0]) / FADE, (at(earth.real(), p) - .6) / .2)

def at(img, d): return map_coordinates(img, [(90 - np.degrees(np.arcsin(d[:, 1]))) / 180 * img.shape[0] - .5, (np.degrees(np.arctan2(-d[:, 2], d[:, 0])) + 180) / 360 * img.shape[1] - .5], order=1, mode="grid-wrap")

def gather():
    # 山にかかる所へ、間隔のそろった点をばらまく (升目に並べると、谷が縦横にそろってしまう)
    gw = grid(1440, 720); rough, keep = ask(gw.reshape(-1, 3)); rough = rough.reshape(720, 1440)
    n = int(4 * np.pi * R * R / STEP ** 2); i = np.arange(n) + .5; y = 1 - 2 * i / n; a = i * 2.399963229728653; r = np.sqrt(1 - y * y)
    p = np.stack([r * np.cos(a), y, r * np.sin(a)], 1) + np.random.default_rng(7).normal(0, STEP * .22 / R, (n, 3)); p /= np.linalg.norm(p, axis=1)[:, None]
    p = p[at(rough, p) > FOOT - 16]; p = p[worth(p) > -.5]; h0, _ = ask(p); p = p[h0 > FOOT - 8]; h0 = h0[h0 > FOOT - 8]; xyz = p * R; tree = cKDTree(xyz); print("点", len(p))
    # 頂: まわり 90m でいちばん高いか、鞍部から 12m より高く立つ所。正しい頂は点と点の間にあるので、見込みのある所を細かく聞き直してから選ぶ
    ring = h0[tree.query(xyz, 7, workers=-1)[1]]; tops = np.flatnonzero((h0 > FOOT + 20) & (h0 >= ring.max(1)) & (np.ptp(ring, 1) > .02)); tops = tops[[h0[q].max() <= h0[k] + 4 for k, q in zip(tops, tree.query_ball_point(xyz[tops], 28, workers=-1))]]
    u = np.cross(p[tops], [.3, .8, .5]); u /= np.linalg.norm(u, axis=1)[:, None]; v = np.cross(p[tops], u); e = np.arange(-5, 6) * 1.2 / R
    fine = p[tops][:, None] + (u[:, None, None] * e[None, :, None, None] + v[:, None, None] * e[None, None, :, None]).reshape(len(tops), -1, 3); fine /= np.linalg.norm(fine, axis=2)[..., None]
    fh = ask(fine.reshape(-1, 3))[0].reshape(len(tops), -1); k = fh.argmax(1); peak = fine[np.arange(len(tops)), k] * R; ph = fh.max(1)
    high = stand(h0, links(tree, xyz)[1]); within = cKDTree(peak).query_ball_point(peak, 90); bold = np.array([high[q].max() for q in tree.query_ball_point(peak, 9)])
    top = [ph[q].max() <= ph[k] or (bold[k] > 12 and ph[near_by].max() <= ph[k]) for k, (q, near_by) in enumerate(zip(within, cKDTree(peak).query_ball_point(peak, 30)))]; peak = peak[top]; ph = ph[top]; print("頂", len(ph))
    return p * R, h0, peak, ph, keep

def erode(xyz, h0, peak, ph, keep):
    tree = cKDTree(xyz)
    far, near = links(tree, xyz)
    # 削ってよい深さ: 頂のまわりは元の肩や段を残し、谷はその下から始まる。街や遺構のまわりはなだらかにつなぐ
    low = np.full(len(xyz), -1e9); dice = np.random.default_rng(3)
    chief = np.array([hh >= ph[q].max() for hh, q in zip(ph, cKDTree(peak).query_ball_point(peak, 260))])   # 山なみの主な頂。脇の小さな頂では、守る所を狭くして、尾根と谷を残す
    for c, hh, main, q in zip(peak, ph, chief, tree.query_ball_point(peak, 200, workers=-1)):   # 谷の始まる所は向きごとに違い、左右はそろわない
        d = xyz[q] - c; u = np.cross(c, [.3, .8, .5]); u /= np.linalg.norm(u); far_c = np.linalg.norm(d, axis=1); az = np.arctan2(d @ np.cross(c / R, u), d @ u); turn, sway = dice.random(2) * 6.28
        head = (66 + 14 * np.sin(az + turn) + 8 * np.sin(2 * az + sway)) * (.4 + .6 * smooth(50, 130, hh)) * (1 if main else .5)   # 低い丘ほど狭く
        low[q] = np.maximum(low[q], h0[q] - np.where(far_c < head + 70, SHOULDER * smooth(6, head, far_c) + 60 * smooth(head - 10, head + 70, far_c), 1e9))
    # 稜線: 頂から頂へ、鞍部を越えていちばん高い所をたどる道は、少したわむだけで切れずに残る
    seat = tree.query(peak)[1]; to, _, _ = drain(-h0, stand(h0, near) == h0, near, far, False)   # 山のかたまりごとに、いちばん高い頂へ向かう道 (上下を逆にした drain)
    crest = np.zeros(len(xyz), bool); crest[seat] = True
    for k in seat:
        while to[k] >= 0 and h0[k] > FOOT and not crest[to[k]]: k = to[k]; crest[k] = True
    crest = np.flatnonzero(crest); from_top = cKDTree(peak).query(xyz[crest])[0]; line = h0[crest] - np.minimum(from_top * .3, 9 + 7 * np.sin(xyz[crest] @ np.array([.05, .043, .047])))
    d, k = cKDTree(xyz[crest]).query(xyz, 8, distance_upper_bound=90, workers=-1); low = np.maximum(low, np.where(k < len(crest), np.append(line, 0)[k] - 1.6 * d, -1e9).max(1))
    free = worth(xyz / R); free[free >= 1] = 1e9
    for x, yy, z, rr in keep: c = np.array([x, yy, z]); c = c / np.linalg.norm(c) * R; q = tree.query_ball_point(c, rr + 170); free[q] = np.minimum(free[q], (np.linalg.norm(xyz[q] - c, axis=1) - rr - 20) / (60 if rr < 20 else 150))
    low = np.maximum(low, h0 - np.where(free > 1, 1e9, 70 * smooth(0, 1, free)))
    fixed = (h0 < FOOT) | (free <= 0)
    wave = dice.normal(size=(40, 3)); wave *= (6.283 / dice.uniform(22, 70, 40) / np.linalg.norm(wave, axis=1))[:, None]; rough = np.zeros(len(xyz))
    for k in wave: rough += np.sin(xyz @ k + dice.random() * 6.283)
    h = np.where(fixed, h0, np.maximum(np.minimum(h0, low), h0 - ROUGH * np.abs(rough / 40 ** .5) * smooth(FOOT + 6, 110, h0)))   # 崩れやすさのむら。斜面が一枚の板にならず、細い沢と岩の出っぱりができる
    wall = np.zeros(len(xyz)); wave = dice.normal(size=(12, 3)); wave *= (6.283 / dice.uniform(110, 260, 12) / np.linalg.norm(wave, axis=1))[:, None]   # 壁の急さも、所によって違う
    for k in wave: wall += np.sin(xyz @ k + dice.random() * 6.283)
    wall = TALUS * (1 + UNEVEN * np.clip(wall / 6 ** .5, -1.5, 1.5)); hard = SOFT * smooth(FOOT, FOOT + 22, h0)
    keep_on = ~fixed; keep_on[near[~fixed][near[~fixed] >= 0]] = True; at = np.cumsum(keep_on) - 1; near = np.where((near >= 0) & keep_on[near], at[near], -1)[keep_on]; far = far[keep_on]; whole = h; h, fixed, low, hard, wall, xyz = [np.ascontiguousarray(q[keep_on]) for q in (h, fixed, low, hard, wall, xyz)]   # 平野の中ほどの点は、流れに関わらないので外す
    for n in range(ROUNDS):
        if n % 2 == 0: to, order, _ = drain(h, fixed, near, far)
        area = carve(h, fixed, low, hard, to, order, xyz, wall)
    whole[keep_on] = h; return h0 - whole, area

# 点の上の深さを升に移す。高い所の尾根は鋭いまま、低い所の谷はならして広い底にする
def paint(xyz, h0, cut, peak, keep):
    tree = cKDTree(xyz); img = np.zeros((H, W)); on = np.zeros((H, W), bool); deep = cKDTree(xyz[cut > .05])
    for y in range(0, H, 64):
        g = grid(W, H, y, 64) * R; on[y:y + 64] = np.isfinite(deep.query(g, distance_upper_bound=STEP * 1.5, workers=-1)[0])
    j, i = np.nonzero(on); g = np.concatenate([(grid(W, H, y, 64) * R)[on[y:y + 64]] for y in range(0, H, 64)])
    d, k = tree.query(g, 14, workers=-1); s = (3.0 + 5.0 * smooth(130, 45, (h0 - cut)[k[:, 0]]))[:, None]; w = np.exp(-d * d / (2 * s * s)); v = (w * cut[k]).sum(1) / w.sum(1)
    v = np.minimum(v, np.maximum(h0[k].min(1) - FOOT - 2, 0))   # ふもとの高さより下へは掘らない
    img[j, i] = v; la, lo = (90 - np.degrees(np.arcsin(peak[:, 1] / R))) / 180 * H - .5, (np.degrees(np.arctan2(-peak[:, 2], peak[:, 0])) + 180) / 360 * W - .5
    for a in (-1, 0, 1):
        for b in (-1, 0, 1): img[np.clip(np.round(la).astype(int) + a, 0, H - 1), (np.round(lo).astype(int) + b) % W] = 0
    v = img[j, i]   # 頂と、守る所のまわりは、升のあいだをならしても 0 のまま
    for x, yy, z, rr in keep: c = np.array([x, yy, z]); v[np.linalg.norm(g - c / np.linalg.norm(c) * R, axis=1) < rr + 14] = 0
    # 升に移すと細い谷底がふさがり、頂のまわりを浅く残した所では水が抜けない。元より深くなったくぼみは、元の深さまで埋め戻す
    at = np.full((H, W), -1); at[j, i] = np.arange(len(j)); near = np.stack([np.where((j + a >= 0) & (j + a < H), at[np.clip(j + a, 0, H - 1), (i + b) % W], -1) for a in (-1, 0, 1) for b in (-1, 0, 1) if a or b], 1)
    was = ask(g / R)[0]; edge = (near < 0).any(1) | (was < FOOT)
    for _ in range(2): now = was - v; full, pool = [drain(q, edge, near, near, False)[2] - q for q in (now, was)]; v = np.maximum(v - np.maximum(full - pool, 0), 0)
    v = np.minimum(v, np.maximum(ask(g / R, True)[0] - 30, 0))   # 野山へ戻った敷地の、平野になる所は削らない
    img[j, i] = np.round(v / UNIT) * UNIT; return img

# 道の途中の見せ場。二つの場所のあいだで、出発から u (m。負なら先の場所から戻って)、左へ v (m) の所の地面を、削るか盛る
SCENES = {("富士山", "武陵源"): [("湖", 640, 95, 75), ("尾根", 810, 0, 24)], ("東京", "遺構1"): [("谷", 620, 0, 0), ("裾野", -5, 0, 560), ("尾根", 970, 0, 24), ("峰", 800, -150, 96)],
    ("キリマンジャロ", "ナミブ砂海"): [("尾根", 830, 0, 30), ("谷", 590, 0, 0), ("荒れ地", 1180, 0, 230), ("切れ目", 1065, 0, 25), ("切れ目", 1260, 0, 21)], ("デナリ", "遺構1"): [("吹きだまり", 430, 0, 190), ("割れ目", 800, 0, 150), ("岩尾根", -640, 0, 30)]}
def waves(x, size, seed): r = np.random.default_rng(seed); w = r.normal(size=(14, 3)); w *= (6.283 / size * r.uniform(.6, 1.5, 14) / np.linalg.norm(w, axis=1))[:, None]; return np.sin(x @ w.T + r.random(14) * 6.283).sum(1) / 7 ** .5
def shape(kind, size, u, v, x, h, no):   # u, v: 見せ場の中心から、行く先へ、左へ (m)。h: いまの高さ
    if kind in ("尾根", "岩尾根"):   # 道を横切る尾根。道の通る所だけ少し低い鞍部。岩尾根は向こう側が切り立ち、岩がのぞく
        c = u - 24 * waves(x, 420, no) * smooth(20, 150, abs(v)) - .0006 * v * v; end = smooth(330, 170, abs(v)); top = size * (1 + .22 * waves(x, 150, no + 50)) * (1 - .4 * np.exp(-(v / 60) ** 2)); steep = kind == "岩尾根"
        lift = top * np.exp(-np.abs(c / np.where(c < 0, 62, 62 - 24 * steep * smooth(30, 60, abs(v)))) ** (1.5 if steep else 1.9)) * end; return h + lift + (steep * 3.2 * np.abs(waves(x, 26, no + 9)) * smooth(.25, .8, lift / size) * smooth(12, 30, abs(v)))
    if kind == "峰":   # 遠くから目を引く、とがった岩の峰
        r = np.hypot(u, v) * (1 + .13 * waves(x, 90, no)); return h + size * np.clip(1 - r / 105, 0, 1) ** 1.35 * (1 + .1 * waves(x, 30, no + 3))
    if kind == "裾野":   # 遺構の丘のまわりを低くひらき、遠くから塔が見えるようにする
        r = np.hypot(u, v) * (1 + .08 * waves(x, 200, no)); return np.minimum(h, 24 - 10 * smooth(155, 270, r) + 1.5 * waves(x, 120, no + 1) + .4 * np.maximum(r - size, 0))
    if kind == "切れ目":   # 尾根の先の丘を、道の幅だけ低くして、行く先を正面に見せる
        return h + (np.minimum(h, size + .5 * np.maximum(np.abs(v - 14 * waves(x, 260, no)) - 55, 0)) - h) * smooth(230, 130, np.abs(u))
    if kind == "谷":   # 道を横切る小川の谷。道の通る所だけ、石の浅瀬が水の上に出る
        c = np.abs(u - 26 * waves(x, 380, no)); run = smooth(300, 190, abs(v)); bank = -1.6 + 3.2 * smooth(4, 11, c) + .30 * np.maximum(c - 11, 0) + 1.2 * np.maximum(c - 60, 0); ford = 1.35 * smooth(16, 8, np.abs(v - 5 * waves(x, 60, no + 4))) * (c < 12); bank = np.where(ford > 0, np.maximum(bank, ford), bank)
        return h + (np.minimum(h, bank) - h) * run
    if kind == "湖":   # 道の脇の湖。岸は入り江と岬でゆがむ
        r = np.hypot(u, v) / size * (1 + .2 * waves(x, 120, no) + .08 * waves(x, 45, no + 1)); return np.minimum(h, -4 + 5.5 * smooth(.55, 1, r) + .26 * size * np.maximum(r - 1, 0) + 1e3 * (r > 3))
    if kind == "荒れ地":   # 割れて段のついた岩場
        on = smooth(1, .6, np.hypot(u / size, v / 170)); k = 9 * smooth(-.2, 1.6, waves(x, 85, no)); step = np.floor(k / 3) * 3 + 3 * smooth(.55, .95, k / 3 % 1); return h + on * (step + 1.2 * np.abs(waves(x, 22, no + 2)) - 1) * smooth(8, 26, np.abs(v - 14 * waves(x, 200, no + 5)))
    if kind == "吹きだまり":   # 風下の切り立った、雪の波
        on = smooth(1, .6, np.hypot(u / size, v / 220)); c = ((u + .35 * v + 16 * waves(x, 170, no)) / 78) % 1; return h + on * 11 * (.75 + .3 * waves(x, 130, no + 1)) * np.where(c < .72, c / .72, (1 - c) / .28) ** 1.3
    if kind == "割れ目":   # 氷の割れ目。左右から互いちがいに口を開け、あいだを縫って歩く
        for k in range(5):
            side = 1 if k % 2 else -1; c = np.abs(u - (k - 2) * 58 - 9 * waves(x, 120, no + k)); w = side * v; on = smooth(-26, 4, w) * smooth(150, 90, w); h = h - 15 * on * smooth(11, 6, c) + 2.6 * on * np.exp(-((c - 15) / 5) ** 2)
        return np.maximum(h, 2)
# ハロン湾の浜。実在の海岸線の頃に、奇岩を囲んでいた地面の高さ (m)。奇岩の節の x、z を 30 m ごとに、-240 から 240 まで。洞窟の口 (-41, 47) の前だけ、水の上に出す
SHORE = np.array([q.split() for q in """-23 -19 -16 -12 -9 -5 -2 6 19 45 88 130 157 165 194 195 181
-23 -23 -18 -15 -12 -9 -5 -1 0 7 35 75 122 164 194 199 188
-22 -21 -17 -17 -14 -11 -10 -6 -5 0 8 31 66 117 158 172 165
-23 -20 -18 -17 -13 -12 -11 -10 -9 -5 -3 8 36 83 121 150 152
-21 -17 -16 -12 -12 -11 -13 -12 -11 -11 -3 1 21 52 90 121 140
-21 -16 -13 -11 -10 -10 -12 -12 -12 -11 -4 0 16 50 79 106 131
-19 -15 -11 -9 -8 -9 -9 -12 -13 -11 -6 3 20 41 66 92 124
-18 -16 -11 -8 -6 -5 -7 -9 -10 -6 -2 7 20 34 50 86 115
-17 -15 -9 -5 -4 -4 -5 -5 -6 -3 0 13 25 27 43 65 85
-17 -14 -10 -6 -4 -1 -2 -4 -4 0 7 18 30 33 42 63 73
-17 -15 -10 -5 -4 0 0 1 2 7 16 24 38 41 50 63 67
-16 -13 -9 -4 2 3 8 8 12 15 24 31 42 52 54 63 66
-13 -7 -5 0 6 11 18 24 26 26 32 36 41 54 63 68 69
-10 -6 -2 4 14 25 35 43 39 37 39 42 47 57 67 61 59
-4 0 7 16 28 37 48 48 48 43 41 45 54 60 61 60 58
5 11 22 35 42 50 49 54 48 43 40 44 54 57 57 57 52
29 40 47 54 58 60 59 58 51 44 36 39 48 51 46 44 42""".splitlines()], float).clip(-30, 60); MOUTH, BEACH = (-41, 47), (-52, 92)
# キリマンジャロの西の斜面。実在の海岸線の頃に山腹を囲んでいた地面の、山の足もとから測った高さ (0.5 m きざみ)。山の節の x を -240 から 80 まで、z を -240 から 240 まで 20 m ごとに。洞窟の口 (-97, 0) の前を、山と同じ並びに保つ
SLOPE = np.array([q.split() for q in """56 30 3 -8 -14 -26 -37 -40 -39 -42 -46 -45 -45 -48 -47 -47 -45
60 36 6 -5 -15 -28 -35 -39 -41 -44 -43 -45 -47 -46 -45 -48 -47
60 32 8 -5 -18 -25 -35 -40 -43 -45 -42 -44 -45 -46 -47 -47 -46
62 37 11 -5 -18 -23 -29 -37 -40 -36 -38 -45 -48 -47 -46 -47 -48
64 42 13 -4 -15 -19 -27 -28 -19 -21 -27 -37 -45 -47 -44 -48 -48
64 45 16 -1 -11 -18 -10 2 4 -6 -21 -33 -44 -47 -47 -45 -46
75 51 19 1 -6 1 17 27 19 0 -19 -35 -45 -44 -45 -46 -45
86 59 28 5 4 23 41 37 19 0 -18 -33 -41 -43 -44 -46 -47
101 72 34 7 19 42 49 38 20 1 -16 -33 -39 -42 -44 -45 -48
116 82 42 19 33 53 49 36 20 1 -18 -29 -38 -45 -46 -46 -46
113 90 54 27 43 56 48 35 21 3 -16 -32 -40 -42 -41 -43 -46
117 99 73 41 48 55 47 34 19 3 -15 -28 -37 -41 -43 -43 -46
124 110 87 61 52 54 46 34 19 2 -16 -25 -31 -36 -39 -42 -39
142 127 108 72 58 55 45 33 20 2 -10 -20 -28 -35 -38 -36 -36
159 150 131 95 68 59 49 35 24 7 -8 -16 -20 -26 -32 -33 -35
173 178 156 122 86 68 62 45 25 10 -1 -11 -14 -17 -22 -25 -32
186 182 183 158 123 94 81 67 42 19 7 -2 -8 -11 -16 -18 -20
199 198 188 180 167 142 109 85 67 41 22 7 4 -1 -4 -6 -12
211 209 199 194 210 181 142 110 95 75 46 29 20 9 5 2 -4
204 204 203 211 218 207 170 146 130 110 88 68 44 30 22 15 7
209 217 214 224 229 203 190 175 156 145 132 110 88 65 49 36 23
230 233 235 242 227 200 195 187 165 156 159 135 116 99 78 58 42
234 235 236 237 234 211 188 179 176 171 162 148 120 99 84 69 51
218 231 227 231 229 209 196 173 167 156 160 160 137 111 95 77 58
218 216 214 227 229 215 197 171 150 139 152 140 116 100 91 79 63""".splitlines()], float) / 2
def shore(img):   # 場所の節の向きで、まわりの地面を表の高さにする
    for k, turn, reach, full in (("ハロン湾", 33, 270, 150), ("キリマンジャロ", 1, 230, 165)):   # turn は SITES での番号。向きは wonders.gd の build と同じ
        o = earth.AT[k]; x = earth.unit(np.cross(o, [.3, .8, .5])); a = turn * 1.7; x = x * np.cos(a) + np.cross(o, x) * np.sin(a); z = np.cross(x, o)
        la, lo = np.degrees(np.arcsin(o[1])), np.degrees(np.arctan2(-o[2], o[0])); mid = int((90 - la) / 180 * H); g = grid(W, H, mid - 56, 112); y, i = np.nonzero(R * np.arccos(np.clip(g @ o, -1, 1)) < reach + 15); d = g[y, i]; y += mid - 56; u, v = R * d @ x, R * d @ z; h0 = ask(d)[0]; h = h0 - img[y, i]; r = np.hypot(u, v)
        if k == "ハロン湾": new = map_coordinates(SHORE, [(v + 240) / 30, (u + 240) / 30], order=3, mode="nearest"); p, q = np.array(MOUTH), np.array(BEACH) - MOUTH; c = np.stack([u, v], 1) - p; t = np.clip(c @ q / (q @ q), 0, 1); new = np.maximum(new, 1.9 - .22 * np.maximum(np.linalg.norm(c - t[:, None] * q, axis=1) - 9, 0))
        else: base = max(h[r.argmin()], 0); new = base + np.maximum(map_coordinates(SLOPE, [(v + 240) / 20, (u + 240) / 20], order=1, mode="nearest"), -np.minimum(r / 20, 5))   # 海だった側は、山の足もとの高さの陸
        img[y, i] = np.round((h0 - (h + (new - h) * smooth(reach, full, r))) / UNIT) * UNIT; print(k, "地面を写す", len(d))
    return img
def dress(img, keep):
    for no, (kind, a, b, u, v, size) in enumerate([(s[0], *k, *s[1:]) for k, some in SCENES.items() for s in some]):
        o, ahead = earth.along(a, b, u, v), earth.spot(b); t = earth.unit(ahead - o * (o @ ahead)); la, lo = np.degrees(np.arcsin(o[1])), np.degrees(np.arctan2(-o[2], o[0])); reach = 420 if kind != "裾野" else size + 190; rows = int(reach / 6) + 14; j = np.arange(max(int((90 - la) / 180 * H) - rows, 0), min(int((90 - la) / 180 * H) + rows, H)); g = grid(W, H, j[0], len(j)); far = R * np.arccos(np.clip(g @ o, -1, 1))
        y, i = np.nonzero(far < reach); d = g[y, i]; y += j[0]; x = d * R; h0 = ask(d)[0]; h = h0 - img[y, i]; new = shape(kind, size, R * np.arcsin(d @ t), R * np.arcsin(d @ np.cross(o, t)), x, h, no * 7 + 1)
        free = np.ones(len(d))
        for *c, rr in keep: c = np.array(c); free = np.minimum(free, smooth(rr + 15, rr + 70, np.linalg.norm(x - c / np.linalg.norm(c) * R, axis=1)))
        img[y, i] = np.round((h0 - (h + (new - h) * free * smooth(reach - 5, reach - 80, far[y - j[0], i]))) / UNIT) * UNIT; print(kind, a, b, "高さ %.0f〜%.0f → %.0f〜%.0f" % (h.min(), h.max(), (h0 - img[y, i]).min(), (h0 - img[y, i]).max()))
    return img

# 新しい陸と、道筋から遠い山では、深さの刻みを粗くして、表を小さくする
def coarse(img):
    road = cKDTree(earth.LINE * R); y, x = np.nonzero(img); d = np.concatenate([grid(W, H, k, 64)[y[on] - k, x[on]] for k in range(0, H, 64) for on in [(y >= k) & (y < k + 64)]]); new = (at(earth.real(), d) < .6) | (road.query(d * R, workers=-1)[0] > 500); img[y[new], x[new]] = np.round(img[y[new], x[new]] * 6) / 6; return img
# 札の表 (経度 256 × 緯度 128、無い所は -1) のあとに、札ごとの深さ。札は隣の升を一つずつ重ねて持ち、継ぎ目をまたがずに読める
def pack(img):
    img = coarse(img)
    wide = np.pad(np.pad(img, ((0, 0), (1, 1)), "wrap"), ((1, 1), (0, 0)), "edge"); at = np.full((H // TILE, W // TILE), -1, "<i4"); tiles = []
    for y in range(H // TILE):
        for x in range(W // TILE):
            q = wide[y * TILE:(y + 1) * TILE + 2, x * TILE:(x + 1) * TILE + 2]
            if q.any(): at[y, x] = len(tiles) * q.size; tiles.append(q)
    raw = at.tobytes() + np.array(tiles, "<f2").tobytes(); (ROOT / "world/ridges.bin").write_bytes(zlib.compress(raw, 9)); print("札", len(tiles), "書き出し", (ROOT / "world/ridges.bin").stat().st_size)

if __name__ == "__main__":
    xyz, h0, peak, ph, keep = gather(); cut, _ = erode(xyz, h0, peak, ph, keep); pack(shore(dress(paint(xyz, h0, cut, peak, keep), keep)))
