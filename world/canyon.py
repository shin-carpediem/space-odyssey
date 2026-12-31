"""グランドキャニオンの形を彫る。水平に積もった十の地層を、曲がった谷と三本の枝谷が刻む。層ごとに段の幅、壁の傾き、崩れ方が違う。
  uv run --with numpy --with scipy --with scikit-image --with fast-simplification python world/canyon.py
  world/canyon.bin   閉じた一つの立体 (world/wonders.gd の _canyon が読む)
座標は遺産の節のもの (m)。y=0 が据えた所の地面。中の詰まり具合を升目で作り、その表面を網にして、平らな所の三角形を減らす。"""
import zlib
from pathlib import Path
import numpy as np
import fast_simplification
from scipy.spatial import ConvexHull
from scipy.ndimage import binary_dilation, binary_opening, gaussian_filter, map_coordinates
from skimage.measure import marching_cubes

STEP, HALF, LOW, HIGH = 1.25, 128.0, -34.0, 86.0
IN = .62                       # 谷の側の段の幅の倍率。外の崖は、もっと切り立つ
FACES = 26000                  # 残す三角形の数
# 地層を下から: [底, 頂, 手前の棚の幅, 壁が奥へ退く幅, 縦の溝の深さ, 色]
BEDS = [[-40, 11, 0, 6, 2.8, (.35, .27, .21)], [11, 16, 1, .5, 1.0, (.50, .33, .22)], [16, 27, 9, 11, 1.8, (.50, .42, .32)], [27, 45, 1.2, 1.6, 2.6, (.60, .29, .18)], [45, 49.5, 4.5, .9, 1.4, (.56, .26, .16)], [49.5, 54, 2.6, .8, 1.3, (.64, .33, .21)],
    [54, 59, 3.4, 1.0, 1.4, (.54, .25, .15)], [59, 64.5, 1.0, 7, 1.4, (.47, .20, .12)], [64.5, 73, .6, .9, 2.2, (.74, .60, .43)], [73, 79, 2.6, 1.2, 1.2, (.66, .56, .43)]]
SAND = (.60, .47, .33)
MAIN = [(-135, -20), (-88, -6), (-52, 15), (-16, 11), (14, -12), (50, -9), (86, 12), (135, 22)]
ARMS = [[(-20, 12), (-34, 42), (-22, 66), (-28, 84)], [(46, -9), (60, -40), (44, -62), (50, -80)], [(-84, -5), (-66, -34), (-72, -56)]]   # 枝谷。奥ほど狭まって、行き止まる
TOWERS = [((14, 27), 27, 7), ((-46, -20), 21, 5), ((88, -18), 19, 4)]   # 谷に残った岩山 [中心, 半径, 何番目の層まで]
# 据えた所の元の地面の高さ (x, z を 100 m で割った四次式。誤差は 2.6 m まで)。谷の床は、どこでもこれより高くする。立つ面は、高い方が勝つ
TERMS = [(i, j) for i in range(5) for j in range(5 - i)]
FIT = [-1.43, 1.2, -3.14, -.01, .43, -7.3, 6.0, .63, -.97, -11.28, 1.28, 3.29, .21, -2.23, 2.73]

axis = np.arange(-HALF, HALF + .1, STEP); ys = np.arange(LOW, HIGH + .1, STEP); X, Z = np.meshgrid(axis, axis, indexing="ij"); N = len(axis)
rng = np.random.default_rng(12)
def noise(size, octaves=2):   # 波の長さが size (m) ほどのむら (標準偏差 1)
    out = 0
    for k in range(octaves): f = gaussian_filter(rng.normal(size=(N, N)), size / 2 ** k / STEP / 3.2, mode="wrap"); out = out + f / f.std() * .5 ** k
    return out / np.std(out)
def ridge(size): return 1 - np.minimum(np.abs(noise(size, 1)) * 1.6, 1)   # 細い溝で 1
def along(path):   # 折れ線までの隔たりと、始まりからの割合
    best = np.full((N, N), 1e9); part = np.zeros((N, N)); long = [np.hypot(b[0] - a[0], b[1] - a[1]) for a, b in zip(path, path[1:])]; done = 0
    for (a, b), l in zip(zip(path, path[1:]), long):
        t = np.clip(((X - a[0]) * (b[0] - a[0]) + (Z - a[1]) * (b[1] - a[1])) / l ** 2, 0, 1); d = np.hypot(X - a[0] - t * (b[0] - a[0]), Z - a[1] - t * (b[1] - a[1])); near = d < best
        best = np.where(near, d, best); part = np.where(near, (done + t * l) / sum(long), part); done += l
    return best, part
def land(x, z): x, z = x / 100, z / 100; return sum(c * x ** i * z ** j for (i, j), c in zip(TERMS, FIT))


R, A = np.hypot(X, Z), np.arctan2(Z, X); warp = 5 * noise(60) + 2.2 * noise(20)
mains, _ = along(MAIN); gap = mains - 6.5 - 2.5 * np.clip(noise(45), -1, 1) + warp   # 谷の床の縁から、壁へ向かう隔たり
for path, slim in zip(ARMS, (.42, .5, .5)):
    d, t = along(path); gap = np.minimum(gap, (d - 2.2 + .35 * warp) / slim + 30 * t ** 3)
rim = 107 + 4 * noise(70) + 3.5 * noise(28) + 1.5 * noise(12) - R   # 外の縁までの隔たり
floor = np.maximum(land(X, Z) + 3.0, -19) + .35 * noise(9) + .9 * np.clip((mains - 3) / 5, 0, 1)
wide = np.exp(.45 * noise(75))   # 壁ぜんたいの、段の広さ
Y = ys[None, None, :]; solid = np.minimum(floor[:, :, None] - Y, (rim[:, :, None] + .7 * np.maximum(11 - Y, 0)) * .8)   # 谷の床
inner = outer = 0.0; lids = []
scars = [(rng.uniform(-85, 85), rng.uniform(-70, 70), rng.uniform(9, 17), rng.integers(3, 9), rng.uniform(5, 11)) for _ in range(26)]   # 崩れた所 [x, z, 半径, 崩れ始める層, 奥行き]
for i, (low, top, shelf, run, groove, _) in enumerate(BEDS):
    vary = np.clip(wide * np.exp(.6 * noise(38)), .25, 2.3); inner = inner + shelf * vary * IN; outer = outer + shelf * vary * .6
    rough = groove * np.exp(.5 * noise(50)) * (1.7 * ridge(15) ** 2 + .9 * ridge(6) ** 2) + .45 * noise(6)   # 雨の削った縦の溝
    bite = sum((q[4] * np.clip(1.25 - np.hypot(X - q[0], Z - q[1]) / q[2], 0, 1) for q in scars if i >= q[3]), np.zeros((N, N)))
    beds = np.interp(ys, np.arange(LOW, HIGH + 3, 2.1), rng.uniform(-.55, .55, len(np.arange(LOW, HIGH + 3, 2.1))))   # 薄い層ごとの、わずかな出入り
    k = np.clip((Y - low) / (top - low), 0, 1); lean = 1 / np.hypot(1, run / (top - low)) if i else 1.0
    wall = np.minimum((gap - inner - rough - bite)[:, :, None] - run * IN * k, (rim - outer - rough * 1.1 - bite * .7)[:, :, None] - run * .4 * k) + beds
    if i == 0: wall = np.minimum((rim - rough * .6)[:, :, None] + .7 * np.maximum(11 - Y, 0), (gap - inner - rough)[:, :, None] - run * IN * k + beds)
    for (cx, cz), r, most in TOWERS:
        if i <= most: wall = np.maximum(wall, (r - np.hypot(X - cx, Z - cz) + warp * .5 - inner * .55 - rough * .7)[:, :, None] - run * .55 * k + beds)
    lids.append((1.0 if i < 9 else 1.6) * noise(30) * .45); lid = top + lids[i][:, :, None] - Y
    solid = np.maximum(solid, np.minimum(lid, wall * lean)); inner = inner + run * IN; outer = outer + run * .4
disk = np.hypot(*np.mgrid[-3:4, -3:4]) < 2.9
for k in range(len(ys)):   # 層の端に残った、指のように細い岩は落とす
    full = solid[:, :, k] > 0; solid[:, :, k][full & ~binary_dilation(binary_opening(full, disk), disk)] = -1
def ground_at(x, z):   # いまの形の、いちばん上の面
    c = np.nonzero(solid[int(round((x + HALF) / STEP)), int(round((z + HALF) / STEP))] > 0)[0]; return ys[c[-1]] if len(c) else LOW
def heap(x, z, y, slope, size): return np.where(np.hypot(X - x, Z - z)[:, :, None] < size, (y - Y - slope * np.hypot(X - x, Z - z)[:, :, None]) * .75, -9)
for x, z, r, bed, deep in scars:   # 崩れた岩は、下の棚に円すいに積もる
    for _ in range(2):
        a = rng.uniform(0, 7); px, pz = x + np.cos(a) * r, z + np.sin(a) * r
        if np.hypot(px, pz) < 84 and ground_at(px, pz) < 46 and mains[int((px + HALF) / STEP), int((pz + HALF) / STEP)] > 8: solid = np.maximum(solid, heap(px, pz, ground_at(px, pz) + rng.uniform(1.5, 4.5), rng.uniform(.6, .85), 9))
for k in range(len(ys) - 2, -1, -1): up = solid[:, :, k + 1]; solid[:, :, k] = np.maximum(solid[:, :, k], np.where(up > -2, up + .1, up))   # 張り出しをなくす。崖は、どこも手をかけて登れる
solid = gaussian_filter(np.clip(solid, -3, 3), .45); solid = np.minimum(solid, (HALF - 4 - np.maximum(np.abs(X), np.abs(Z)))[:, :, None]); solid[:, :, 0] = -1; solid[:, :, -1] = -1; solid[[0, -1]] = -1; solid[:, [0, -1]] = -1

v, f, _, _ = marching_cubes(solid.astype(np.float32), 0.0, spacing=(STEP,) * 3)
v = v[:, [0, 2, 1]] + (-HALF, LOW, -HALF)   # 升は x, z, y の順
v, f = fast_simplification.simplify(v.astype(np.float32), f.astype(np.int32), target_count=FACES, agg=5)
a, b, c = v[f[:, 0]], v[f[:, 1]], v[f[:, 2]]; n = np.cross(b - a, c - a); size = np.linalg.norm(n, axis=1)
f = f[size > 1e-5]; n = n[size > 1e-5]; volume = (np.cross(v[f[:, 0]], v[f[:, 1]]) * v[f[:, 2]]).sum()
if volume < 0: n = -n
else: f = f[:, ::-1]   # 表は時計回り
def cut(v, f, h):   # 高さの式 h が 0 の線で、三角形を切り分ける。層の色の境が、まっすぐ通る
    up = h[f] > 0; mixed = up.any(1) & ~up.all(1); lone = up[mixed].sum(1) == 1; g = f[mixed]; which = np.where(lone, up[mixed].argmax(1), (~up[mixed]).argmax(1)); g = np.stack([g[np.arange(len(g)), (which + k) % 3] for k in range(3)], 1)
    pairs = np.sort(np.concatenate([g[:, [0, 1]], g[:, [0, 2]]]), 1); pairs, at = np.unique(pairs, axis=0, return_inverse=True); at = at.reshape(-1) + len(v); p, q = at[:len(g)], at[len(g):]
    k = (h[pairs[:, 0]] / (h[pairs[:, 0]] - h[pairs[:, 1]]))[:, None]
    return np.concatenate([v, v[pairs[:, 0]] * (1 - k) + v[pairs[:, 1]] * k]), np.concatenate([f[~mixed], np.stack([g[:, 0], p, q], 1), np.stack([p, g[:, 1], g[:, 2]], 1), np.stack([p, g[:, 2], q], 1)])
def spread(field, p): return map_coordinates(field, [(p[:, 0] + HALF) / STEP, (p[:, 2] + HALF) / STEP], order=1)
for i in range(len(BEDS) - 1):
    h = v[:, 1] - BEDS[i][1] - spread(lids[i], v) + .5; h[np.abs(h) < .12] = .12; v, f = cut(v, f, h)
h = v[:, 1] - spread(floor, v) - .5; h[np.abs(h) < .1] = .1; v, f = cut(v, f, h)   # 谷の床の砂と、岩の境
a, b, c = v[f[:, 0]], v[f[:, 1]], v[f[:, 2]]; n = np.cross(c - a, b - a); f = f[np.linalg.norm(n, axis=1) > 1e-6]
whole = len(f); tone = []   # ここから後ろは、落ちた大岩。角ばった閉じた塊を、谷の床と下の棚に半分埋める
while len(f) < whole + 46 * 40:
    x, z = rng.uniform(-100, 100, 2); y = ground_at(x, z); near = gap[int((x + HALF) / STEP), int((z + HALF) / STEP)]
    if np.hypot(x, z) > 98 or y > 26 or mains[int((x + HALF) / STEP), int((z + HALF) / STEP)] < 2.5 or near > 0 and rng.random() > .2 or max(abs(ground_at(x + i, z + j) - y) for i, j in ((3, 0), (-3, 0), (0, 3), (0, -3))) > 2: continue
    s = np.exp(rng.uniform(-.5, 1.1)) * np.array([rng.uniform(.8, 1.3), rng.uniform(.6, 1), rng.uniform(.8, 1.3)]); p = rng.normal(size=(22, 3)); p = np.sign(p) * np.abs(p) ** .6; p *= s / np.abs(p).max(1, keepdims=True) * rng.uniform(.82, 1, (22, 1)); a = rng.uniform(0, 3)
    p = p @ np.array([[np.cos(a), .15, np.sin(a)], [-.15, 1, 0], [-np.sin(a), 0, np.cos(a)]]) + (x, y + s[1] * .3, z); hull = ConvexHull(p); g = hull.simplices.copy()
    turn = (np.cross(p[g[:, 2]] - p[g[:, 0]], p[g[:, 1]] - p[g[:, 0]]) * hull.equations[:, :3]).sum(1) < 0; g[turn] = g[turn][:, ::-1]; tone += [rng.choice([1, 3, 3, 5, 8])] * len(g); f = np.concatenate([f, g + len(v)]); v = np.concatenate([v, p])
a, b, c = v[f[:, 0]], v[f[:, 1]], v[f[:, 2]]; n = np.cross(c - a, b - a)
edge = np.sort(np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]]), 1); _, many = np.unique(edge, axis=0, return_counts=True); print("閉じていない辺", (many % 2).sum(), "/", len(many))

unit = n / np.linalg.norm(n, axis=1, keepdims=True); key = f.reshape(-1); owner = np.repeat(np.arange(len(f)), 3); order = np.argsort(key, kind="stable"); first = np.searchsorted(key[order], np.arange(len(v) + 1))   # 折れの鋭い所は、向きを分ける
soft = np.zeros((len(key), 3))
for p in range(len(v)):
    c = order[first[p]:first[p + 1]]; m = owner[c]; near = unit[m] @ unit[m].T > .62; soft[c] = near @ n[m]
soft /= np.maximum(np.linalg.norm(soft, axis=1, keepdims=True), 1e-9)
mid = v[f].mean(1); bed = sum((mid[:, 1] > BEDS[i][1] + spread(lids[i], mid) - .5).astype(int) for i in range(len(BEDS) - 1)); col = np.array([q[5] for q in BEDS])   # 色。棚には、上の層の砂がかぶる
bed[whole:] = tone   # 大岩は、上の層から落ちてきた物
up = np.clip((soft[:, 1:2] - .6) / .35, 0, 1); paint = col[bed][owner] * (1 - .55 * up) + (col[np.minimum(bed + 1, len(BEDS) - 1)][owner] * .5 + np.array(SAND) * .5) * .55 * up
sand = (mid[:, 1] < spread(floor, mid) + .5) & (np.arange(len(f)) < whole); paint[sand[owner]] = SAND; paint[owner >= whole] *= .8; paint = np.round(paint, 2)
rows = np.concatenate([v[key], np.round(soft, 2), paint], 1).astype(np.float32); rows, at = np.unique(rows, axis=0, return_inverse=True)
print("三角形", len(f), "頂点", len(rows), "高さ", v[:, 1].min(), v[:, 1].max(), "広さ", np.hypot(v[:, 0], v[:, 2]).max())
rgba = np.concatenate([rows[:, 6:], np.zeros((len(rows), 1), np.float32)], 1)
out = b"".join([np.array([len(rows), at.size], np.int32).tobytes(), rows[:, :3].tobytes(), rows[:, 3:6].tobytes(), rgba.astype(np.float32).tobytes(), at.reshape(-1).astype(np.int32).tobytes()])
Path(__file__).with_name("canyon.bin").write_bytes(zlib.compress(out, 9)); print("ファイル", len(zlib.compress(out, 9)))
