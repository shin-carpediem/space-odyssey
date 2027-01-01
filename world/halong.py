"""ハロン湾の奇岩の形を彫る。浜の側の根もとに、歩いて入れる洞窟が一つあり、奥は光の街 (world/lumen.gd) へ続く。十六本の、切り立った石灰岩の柱。雨の溝が縦に下り、棚と頂に木が茂る。
  uv run --with numpy --with scipy --with scikit-image --with fast-simplification python world/halong.py
  world/halong.bin   閉じた一つの立体 (world/wonders.gd の _karst が読む)
座標は遺産の節のもの (m)。y=0 が海面。"""
import zlib
from pathlib import Path
import numpy as np
import fast_simplification
from scipy.ndimage import gaussian_filter, grey_closing, grey_opening, map_coordinates
from skimage.measure import marching_cubes

LOW, HIGH, HALF, FACES = -32, 84, 86, 44000   # 升目は 1 m / 残す三角形の数
# 柱 [x, z, 太さ, 高さ]。遺産を 24 か所に決めた時の、式で作った形と同じ
PILLARS = [(35.4, 41.4, 19.2, 38.4), (15.1, -24.4, 21.0, 34.9), (-6.8, -60.6, 21.5, 34.7), (42.1, -9.2, 16.4, 72.0), (-6.7, 1.9, 17.7, 74.2), (-18.8, 18.9, 16.1, 50.1), (2.2, -40.6, 18.4, 71.9), (46.4, -31.6, 15.1, 43.3),
    (-5.9, 30.1, 21.0, 39.8), (21.5, -50.5, 16.5, 46.3), (-23.3, -50.7, 21.9, 44.0), (4.2, 34.5, 16.1, 31.0), (-25.4, 31.0, 14.4, 33.2), (53.3, -12.7, 17.2, 52.9), (41.5, 32.3, 20.4, 50.4), (-33.0, 14.6, 13.8, 46.7)]
# 洞窟の道。入口から奥へ [x, y, z, 半径]。wonders.gd の HALONG に合わせる
WAY = np.array([(-41, 3.6, 47, 7.0), (-33, 3.0, 38, 5.0), (-24, 2.7, 29, 3.3), (-17, 2.5, 17, 3.1), (-7, 2.4, 9, 3.0), (-3, 2.3, -4, 3.1), (4, 2.3, -14, 3.3), (12, 2.3, -30, 3.3)], float)

axis = np.arange(-HALF, HALF + .1); ys = np.arange(LOW, HIGH + .1); X, Z, Y = np.meshgrid(axis, axis, ys, indexing="ij"); rng = np.random.default_rng(4); flat = X.shape[:2]
def noise(shape, size): f = gaussian_filter(rng.normal(size=shape), size / 3.2, mode="wrap"); return f / f.std()   # 波の長さが size (m) ほどのむら (標準偏差 1)
def gully(size): return ((1 - np.minimum(abs(noise(flat, size)) * 1.6, 1)) ** 2)[:, :, None]   # 縦に通る溝の底で 1

solid = np.full(X.shape, -50.0)
for x, z, w, h in PILLARS:
    k = np.clip(Y / h, 0, 1.3); solid = np.maximum(solid, w * (.95 - .25 * k) * np.sign(1 - k) * abs(1 - k ** 2.7) ** .5 - np.hypot(X - x, Z - z))   # 根もとから切り立ち、頂は丸い
solid += 1.3 * noise(flat, 14)[:, :, None] - 2.3 * gully(7) - gully(3.5) + .7 * noise(X.shape, 5) + np.interp(ys, np.arange(LOW, HIGH + 4, 3.1), rng.uniform(-.7, .7, len(np.arange(LOW, HIGH + 4, 3.1))))   # 溝、こぶ、水平の層
solid = grey_closing(solid, (3, 3, 1))   # 体の入らない細いすき間は、ふさぐ
solid = np.maximum(solid, np.maximum.accumulate(solid[:, :, ::-1], 2)[:, :, ::-1])   # 壁に張り出しを作らない。あると、手をかけて下りる人が落ちる (tests/climb.gd)
# 頂と棚の木々。こんもりした丸い樹冠を、平らな所へ埋めこむ。輪郭にも、木の形のでこぼこが出る
land = np.where((solid > 0).any(2), ys[(len(ys) - 1) - np.argmax(solid[:, :, ::-1] > 0, 2)], LOW); peak = np.max([np.where(np.hypot(X[:, :, 0] - x, Z[:, :, 0] - z) < w, h, 1) for x, z, w, h in PILLARS], 0)
soft_ = gaussian_filter(land, 1.2); gx, gz = np.gradient(soft_); flatness = 1 / np.sqrt(1 + gx ** 2 + gz ** 2) + .25 * (land / peak - .55); trees = np.zeros(X.shape, bool); taken = []
for i, j in rng.permutation(np.argwhere((flatness > .47) & (land > 9))):
    r = rng.uniform(1.5, 2.9)
    if any((i - a) ** 2 + (j - b) ** 2 < (.72 * (r + q)) ** 2 for a, b, q in taken): continue
    taken.append((i, j, r)); I, J = slice(max(i - 4, 0), i + 5), slice(max(j - 4, 0), j + 5); ball = r - np.sqrt((X[I, J] - axis[i]) ** 2 + (Z[I, J] - axis[j]) ** 2 + ((Y[I, J] - land[i, j] - r * .45) * .8) ** 2); ball[land[I, J] < land[i, j] - 3.5] = -50   # 崖の縁より外へは出さない
    solid[I, J] = np.maximum(solid[I, J], ball); trees[I, J] |= ball > -.9
solid = np.maximum(solid, np.maximum.accumulate(solid[:, :, ::-1], 2)[:, :, ::-1] - .15)
def way(q):   # 道からの近さ (中なら正) と、入口からの奥行き
    best = np.full(q.shape[:-1], -99.0); deep = np.zeros(q.shape[:-1]); done = 0.0
    for a, b in zip(WAY, WAY[1:]):
        d = b[:3] - a[:3]; far = np.linalg.norm(d); t = np.clip((q - a[:3]) @ d / far ** 2, 0, 1); near = a[3] + t * (b[3] - a[3]) - np.linalg.norm((q - a[:3] - t[..., None] * d) * (1, .85, 1), axis=-1); m = near > best
        best = np.where(m, near, best); deep = np.where(m, done + t * far, deep); done += far
    return best, deep
cave, far = way(np.stack([X, Y, Z], -1)); solid = np.maximum(solid, np.where(far > 14, cave + 3.5, -50))   # 柱のすき間を通る所も、岩で包む
cave = cave + .45 * noise(flat, 7)[:, :, None] + .35 * noise(X.shape, 3); cave = np.minimum(cave, Y - .75 - .18 * noise(flat, 6)[:, :, None]); solid = np.minimum(solid, -cave)
lip = np.clip((cave + 9) / 3, 0, 1) * np.clip((16 - Y) / 3, 0, 1); calm = np.clip(solid, -4, 4); solid = solid * (1 - lip) + np.minimum(calm, gaussian_filter(grey_opening(calm, (4, 4, 4)), .8)) * lip   # 洞窟の縁は、薄く残ると紙のように裂けて見えるので、厚みのない所を落として丸める
solid = np.minimum(solid, HALF - 3 - np.maximum(abs(X), abs(Z))); solid[:, :, [0, -1]] = -1

v, f, _, _ = marching_cubes(gaussian_filter(np.clip(solid, -3, 3), .5).astype(np.float32), 0.0); v = v[:, [0, 2, 1]] + (-HALF, LOW, -HALF)   # 升は x, z, y の順
v, f = fast_simplification.simplify(v.astype(np.float32), f.astype(np.int32), target_count=FACES, agg=5)
a, b, c = v[f[:, 0]], v[f[:, 1]], v[f[:, 2]]; n = np.cross(b - a, c - a)
if (np.cross(a, b) * c).sum() < 0: n = -n
else: f = f[:, ::-1]   # 表は時計回り
edge = np.sort(np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]]), 1); _, many = np.unique(edge, axis=0, return_counts=True)
soft = np.zeros_like(v)
for i in range(3): np.add.at(soft, f[:, i], n)
soft /= np.maximum(np.linalg.norm(soft, axis=1, keepdims=True), 1e-9)

def spread(size): return map_coordinates(noise(flat, size), [v[:, 0] + HALF, v[:, 2] + HALF], order=1)
top = np.max([np.where(np.hypot(v[:, 0] - x, v[:, 2] - z) < w, h, 1) for x, z, w, h in PILLARS], 0)
leaf = np.clip((soft[:, 1] - .30 + .18 * spread(9) + .5 * (v[:, 1] / top - .55)) * 5, 0, 1); leaf = np.maximum(leaf, np.clip(map_coordinates(trees.astype(float), [v[:, 0] + HALF, v[:, 2] + HALF, v[:, 1] - LOW], order=1) * 1.6, 0, 1)) * (v[:, 1] > 7)   # 木の茂る度合い。平らな棚と、頂に近い所
stone = np.array([.46, .44, .40]) * (1 + .16 * spread(5))[:, None] * np.where(v[:, 1] < 2.6, .42, 1)[:, None]   # 潮の届く所は黒い
paint = np.clip(stone * (1 - leaf)[:, None] + np.array([.115, .165, .085]) * (1 + .3 * spread(3))[:, None] * leaf[:, None], 0, 1)
near, deep = way(v); deep = np.where((near > -2.2) & (v[:, 1] < 12), deep, 0)   # 洞窟の面の、入口からの奥行き
tone = .5 + leaf / 2 - np.minimum(deep, 64) / 128   # 一つの数に、木の茂り (0.5 より上) と奥行き (0.5 より下) を入れる
out = zlib.compress(b"".join([np.array([len(v), f.size], np.int32).tobytes(), np.round(v, 2).astype(np.float32).tobytes(), np.round(soft, 2).astype(np.float32).tobytes(), np.round(np.concatenate([paint, tone[:, None]], 1), 3).astype(np.float32).tobytes(), f.astype(np.int32).tobytes()]), 9)
Path(__file__).with_name("halong.bin").write_bytes(out); print("頂点", len(v), "三角形", len(f), "閉じていない辺", (many % 2).sum(), "高さ", v[:, 1].max(), "ファイル", len(out) // 1024, "KB 奥行き", deep.max())
