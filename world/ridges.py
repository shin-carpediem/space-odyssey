"""地球の山に、水が刻んだ谷と尾根を作る。山の並び (world/planet.gd の _plain_height) の上に雨を流し、削れた深さだけを書き出す。
  uv run --with numpy --with scipy --with numba python -I world/ridges.py
  world/ridges.bin   削れた深さの地図 (緯度経度。world/planet.gd の cut が読む)
頂のまわり・海辺・平野・街・遺構・あけておく所・自然遺産の地面は削らない (頂のまわりだけは、浅くなら削る)。谷は外へ下るように刻み、水の抜けなくなった所は埋め戻すので、出口のない穴は増えない。
_plain_height か、街・遺構・あけておく所・自然遺産の場所が変わったら、作り直す。"""
import heapq, json, subprocess, tempfile, zlib
from pathlib import Path
import numpy as np
from numba import njit
from scipy.ndimage import map_coordinates
from scipy.spatial import cKDTree

ROOT = Path(__file__).parent.parent
R = 4000.0
W, H = 4096, 2048      # 地図の升。赤道で 6.1m
TILE = 16              # 升をこの大きさの札に分け、削れた札だけを持つ
UNIT = 1 / 16          # 深さの刻み (m)
FOOT = 34.0            # この高さより下は平野。削らない
STEP = 5.5             # 水を流す点の間隔 (m)
SOFT, ROUNDS, TALUS, SHOULDER, HEAD = .35, 40, 1.15, 7.0, 20   # 一回に削れる強さ / 回数 / 谷の壁の、いちばん急な傾き / 頂のまわり (およそ70m) で削ってよい深さ (m) / 谷が始まるのに要る広さ (点の数)
UNEVEN = .25           # 壁の急さのむら (割合)
ROUGH = 7.0            # 斜面のでこぼこの深さ (m)

# ゲームの中の、削る前の高さと、削ってはいけない所を聞く
ASK = """extends SceneTree
func _init(): go()
func go():
	await process_frame
	var p := Planet.new(); p.setup(Galaxy.bodies(Galaxy.START, "x")[2], 1)
	var keep := []
	for c in p.cities: keep.append([c.center.x, c.center.y, c.center.z, c.radius + 180])
	for n in p.ruins: keep.append([n.position.x, n.position.y, n.position.z, 130])
	for n in p.spared: keep.append([n.origin.x, n.origin.y, n.origin.z, 12])
	for n in p.wonders: keep.append([n.position.x, n.position.y, n.position.z, n.get_meta("r") + 8])
	FileAccess.open("%(dir)s/keep.json", FileAccess.WRITE).store_string(JSON.stringify(keep, "", true, true))
	var q := FileAccess.get_file_as_bytes("%(dir)s/ask.bin").to_float32_array(); var n := q.size() / 3; var out := PackedFloat32Array(); out.resize(n)
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(func(b):
		for i in range(b * 4096, mini((b + 1) * 4096, n)): out[i] = p._plain_height(Vector3(q[i * 3], q[i * 3 + 1], q[i * 3 + 2]).normalized()), n / 4096 + 1))
	FileAccess.open("%(dir)s/told.bin", FileAccess.WRITE).store_buffer(out.to_byte_array()); quit()
"""
def ask(d):
    with tempfile.TemporaryDirectory() as t:
        Path(t, "ask.gd").write_text(ASK % {"dir": t}); d.astype("<f4").tofile(Path(t, "ask.bin"))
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

def gather():
    # 山にかかる所へ、間隔のそろった点をばらまく (升目に並べると、谷が縦横にそろってしまう)
    gw = grid(1440, 720); rough, keep = ask(gw.reshape(-1, 3)); rough = rough.reshape(720, 1440)
    n = int(4 * np.pi * R * R / STEP ** 2); i = np.arange(n) + .5; y = 1 - 2 * i / n; a = i * 2.399963229728653; r = np.sqrt(1 - y * y)
    p = np.stack([r * np.cos(a), y, r * np.sin(a)], 1) + np.random.default_rng(7).normal(0, STEP * .22 / R, (n, 3)); p /= np.linalg.norm(p, axis=1)[:, None]
    def at(img, d): return map_coordinates(img, [(90 - np.degrees(np.arcsin(d[:, 1]))) / 180 * img.shape[0] - .5, (np.degrees(np.arctan2(-d[:, 2], d[:, 0])) + 180) / 360 * img.shape[1] - .5], order=1, mode="grid-wrap")
    p = p[at(rough, p) > FOOT - 16]; h0, _ = ask(p); p = p[h0 > FOOT - 8]; h0 = h0[h0 > FOOT - 8]; xyz = p * R; tree = cKDTree(xyz); print("点", len(p))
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
    free = np.full(len(xyz), 1e9)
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
    img[j, i] = np.round(v / UNIT) * UNIT; return img

# 札の表 (経度 256 × 緯度 128、無い所は -1) のあとに、札ごとの深さ。札は隣の升を一つずつ重ねて持ち、継ぎ目をまたがずに読める
def pack(img):
    wide = np.pad(np.pad(img, ((0, 0), (1, 1)), "wrap"), ((1, 1), (0, 0)), "edge"); at = np.full((H // TILE, W // TILE), -1, "<i4"); tiles = []
    for y in range(H // TILE):
        for x in range(W // TILE):
            q = wide[y * TILE:(y + 1) * TILE + 2, x * TILE:(x + 1) * TILE + 2]
            if q.any(): at[y, x] = len(tiles) * q.size; tiles.append(q)
    raw = at.tobytes() + np.array(tiles, "<f2").tobytes(); (ROOT / "world/ridges.bin").write_bytes(zlib.compress(raw, 9)); print("札", len(tiles), "書き出し", (ROOT / "world/ridges.bin").stat().st_size)

if __name__ == "__main__":
    xyz, h0, peak, ph, keep = gather(); cut, _ = erode(xyz, h0, peak, ph, keep); pack(paint(xyz, h0, cut, peak, keep))
