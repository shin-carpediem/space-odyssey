"""キリマンジャロの山腹に、洞窟を彫る。lava_bake.gd が呼ぶ。
  uv run --with numpy --with scipy --with scikit-image python world/cellar.py <山の網> <彫った網を書く所>
座標は遺産の節のもの (m)。山は、下の開いた一枚の面。洞窟の内側の面を作り、入口の縁で山の面と縫い合わせる。
内側の頂点は、UV.y が負で、入口から何 m 奥か (-100 分の 1)。描き方 (lava.gdshader) は、これで中を見分ける"""
import sys
import numpy as np
from scipy.interpolate import LinearNDInterpolator
from scipy.ndimage import gaussian_filter, map_coordinates, spline_filter
from skimage.measure import marching_cubes

WAY = [(-104, 0, 14.6, 2.7), (-93, .5, 14.0, 2.6), (-84, 4, 13.1, 2.5), (-76, 3.5, 12.4, 2.7), (-69, 0, 12.0, 3.4), (-62, -2, 11.7, 4.5)]   # 道 [x, z, 床の高さ, 半幅] (world/lava.gd の CELLAR と合わせる)
HALL = (-54, -2, 11.6); SIZE = (15, 11.5, 14)   # 部屋のまん中と床、半分の広さと高さ
STEP = .8; LOW = np.array([-112, 8, -22.0]); HIGH = np.array([-34, 28, 18.0])
rng = np.random.default_rng(6)

raw = open(sys.argv[1], "rb").read(); n, m = np.frombuffer(raw, np.int32, 2); at = 8
def take(k, kind=np.float32):
    global at; q = np.frombuffer(raw, kind, k, at); at += 4 * k; return q
v = take(n * 3).reshape(-1, 3).astype(float); normal = take(n * 3).reshape(-1, 3).astype(float); rest = take(n * 8).reshape(-1, 8).astype(float)   # rest: 色 4、UV 2、UV2 2
f = take(m, np.int32).reshape(-1, 3).copy()

axes = [np.arange(LOW[k], HIGH[k] + .01, STEP) for k in range(3)]; X, Y, Z = np.meshgrid(*axes, indexing="ij")
def soft(size, shape=X.shape): q = gaussian_filter(rng.normal(size=shape), size / STEP / 3.2); return q / q.std()
def hollow():   # 空洞の内なら正
    best = np.full(X.shape, -99.0); ground = np.full(X.shape, 99.0); near = np.full(X.shape, 1e9)
    for a, b in zip(WAY, WAY[1:]):
        a, b = np.array(a, float), np.array(b, float); d = b[:2] - a[:2]; t = np.clip(((X - a[0]) * d[0] + (Z - a[1]) * d[1]) / (d @ d), 0, 1); w = a[3] + t * (b[3] - a[3]); base = a[2] + t * (b[2] - a[2])
        far = np.hypot(X - a[0] - t * d[0], Z - a[1] - t * d[1]); ground = np.where(far < near, base, ground); near = np.minimum(near, far)
        best = np.maximum(best, w - np.sqrt(far ** 2 + ((Y - base - 2.2) * .72) ** 2))
    dx, dz = (X - HALL[0]) / SIZE[0], (Z - HALL[1]) / SIZE[2]; up = (Y - HALL[2] - 3) / (SIZE[1] - 3); r = (np.abs(dx) ** 2.3 + np.abs(dz) ** 2.3 + np.abs(up) ** 2.3) ** (1 / 2.3); side = np.hypot(dx, dz)
    best = np.maximum(best, (1 - r) * 10); best = best + (.5 * soft(8) + .32 * soft(3.2) + .16 * soft(1.7)) * np.clip((Y - ground - .3) / 2, 0, 1) + (.75 * soft(3.0) + .55 * soft(1.8)) * np.clip((-90 - X) / 4, 0, 1) * np.clip((Y - ground - .5) / 1.5, 0, 1)   # 入口のふちは、不ぞろいに欠けさせる
    ground = np.where(side < 1.15, np.minimum(ground, HALL[2] + 1.4 * np.clip(side - .6, 0, 1)), ground)   # 部屋の縁へ向かって、床が上がる
    return np.minimum(best, Y - ground - (.14 * soft(5, (X.shape[0], X.shape[2])))[:, None, :])
cave = gaussian_filter(hollow(), .5); fine = spline_filter(cave, order=3)
def inside(p, order=1): return map_coordinates(fine if order == 3 else cave, ((p - LOW) / STEP).T, order=order, prefilter=False, mode="nearest") * 1.0

def split(v, extra, f, pick):   # pick(辺の両端) が真の辺を、まん中で割る
    e = np.sort(np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]]), 1); e, at = np.unique(e, axis=0, return_inverse=True); at = at.reshape(3, -1).T; yes = pick(v[e[:, 0]], v[e[:, 1]]); new = np.full(len(e), -1); new[yes] = len(v) + np.arange(yes.sum())
    v = np.concatenate([v, v[e[yes]].mean(1)]); extra = np.concatenate([extra, extra[e[yes]].mean(1)]); cuts = new[at]; many = (cuts >= 0).sum(1); out = [f[many == 0]]
    for t, q in zip(f[many > 0], cuts[many > 0]):
        k = (q >= 0).sum()
        if k == 3: out.append([[t[0], q[0], q[2]], [q[0], t[1], q[1]], [q[2], q[1], t[2]], list(q)]); continue
        i = int(np.argmax(q >= 0)) if k == 1 else (int(np.argmax(q < 0)) + 1) % 3; t = np.roll(t, -i); q = np.roll(q, -i)
        out.append([[t[0], q[0], t[2]], [q[0], t[1], t[2]]] if k == 1 else [[q[0], t[1], q[1]], [t[0], q[0], q[1]], [t[0], q[1], t[2]]])
    return v, extra, np.concatenate([np.asarray(q).reshape(-1, 3) for q in out]).astype(int)
def cut(v, extra, f, h):   # h が 0 の線で切り、h > 0 の側を捨てる。残りと、切り口の辺を返す
    h = np.where(np.abs(h) < .02, .02, h); up = h[f] > 0; mixed = up.any(1) & ~up.all(1); lone = up[mixed].sum(1) == 1; g = f[mixed]; which = np.where(lone, up[mixed].argmax(1), (~up[mixed]).argmax(1)); g = np.stack([g[np.arange(len(g)), (which + k) % 3] for k in range(3)], 1)
    pairs = np.sort(np.concatenate([g[:, [0, 1]], g[:, [0, 2]]]), 1); pairs, at = np.unique(pairs, axis=0, return_inverse=True); at = at.reshape(-1) + len(v); p, q = at[:len(g)], at[len(g):]; k = (h[pairs[:, 0]] / (h[pairs[:, 0]] - h[pairs[:, 1]]))[:, None]
    v = np.concatenate([v, v[pairs[:, 0]] * (1 - k) + v[pairs[:, 1]] * k]); extra = np.concatenate([extra, extra[pairs[:, 0]] * (1 - k) + extra[pairs[:, 1]] * k])
    keep = [f[~up.any(1)], np.stack([p, g[:, 1], g[:, 2]], 1)[lone], np.stack([p, g[:, 2], q], 1)[lone], np.stack([g[:, 0], p, q], 1)[~lone]]
    rim = np.concatenate([np.stack([p, q], 1)[lone], np.stack([q, p], 1)[~lone]]); return v, extra, np.concatenate(keep), rim
def loop(rim):   # 切り口の辺を、いちばん長い一周につなぐ
    to = dict(map(tuple, rim)); best = []
    while to:
        a, b = to.popitem(); ring = [a]
        while b in to: ring.append(b); b = to.pop(b)
        if len(ring) > len(best): best = ring
    return np.array(best)

# 山: 入口のまわりを細かく割り、空洞にかかる所を抜く
extra = np.concatenate([normal, rest], 1); mouth = np.array([-97, 16.5, 0.0])
for size in (3, 1.6, .9): v, extra, f = split(v, extra, f, lambda a, b: (np.linalg.norm((a + b) / 2 - mouth, axis=1) < 9 + size * 2) & (np.linalg.norm(a - b, axis=1) > size))
lump = map_coordinates(.42 * soft(4) + .30 * soft(2.2), ((v - LOW) / STEP).T, order=1, mode="nearest"); close = np.clip((10.5 - np.linalg.norm(v - mouth, axis=1)) / 5, 0, 1); hit = close > 0   # 口のまわりの山肌に、冷えた溶岩のこぶを付ける
v = v + extra[:, :3] * (close * (lump + .35))[:, None]; turn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]); flat = np.zeros_like(v)
for k in range(3): np.add.at(flat, f[:, k], turn)
flat *= np.sign((flat * extra[:, :3]).sum(1, keepdims=True)); extra[hit, :3] = flat[hit] / np.maximum(np.linalg.norm(flat[hit], axis=1, keepdims=True), 1e-9)
near = np.linalg.norm(v[:, [0, 2]] - mouth[[0, 2]], axis=1) < 60; high = LinearNDInterpolator(v[near][:, [0, 2]], v[near][:, 1], fill_value=99)
hole = np.where((v[:, 0] < -86) & (np.linalg.norm(v - mouth, axis=1) < 14), inside(v), -1.0); v, extra, f, rim = cut(v, extra, f, hole); outer = loop(rim)
# 洞窟の面: 山の面より外に出た所を捨てる
w, g, _, _ = marching_cubes(cave.astype(np.float32), 0.0, spacing=(STEP,) * 3); w = w + LOW; mid = w[g]; turn = np.cross(mid[:, 1] - mid[:, 0], mid[:, 2] - mid[:, 0]); c = mid.mean(1); e = .3
def slope(p, order=1): return np.stack([inside(p + d, 3) - inside(p - d, 3) for d in np.eye(3) * e], 1) / (2 * e)
if ((turn * slope(c)).sum(1) > 0).mean() > .5: g = g[:, ::-1]   # 表 (空洞の側) は時計回り
w, _, g, rim = cut(w, np.zeros((len(w), 1)), g, w[:, 1] - high(w[:, [0, 2]])); inner = loop(rim)
used = np.zeros(len(w), bool); part = np.arange(len(w))   # 離れた泡は捨てる
while True:
    low = part.copy(); np.minimum.at(low, g[:, 0], part[g[:, 1]]); np.minimum.at(low, g[:, 1], part[g[:, 2]]); np.minimum.at(low, g[:, 2], part[g[:, 0]])
    if (low == part).all(): break
    part = low
g = g[part[g[:, 0]] == part[inner[0]]]
print("入口の縁: 山", len(outer), "洞窟", len(inner), "のこりの隔たり", np.max([np.min(np.linalg.norm(w[inner] - v[o], axis=1)) for o in outer]).round(2))
def deep(p):
    done = 0.0; best = np.full(len(p), 1e9); out = np.zeros(len(p)); path = [np.array(q[:2], float) for q in WAY] + [np.array(HALL[:2], float)]
    for a, b in zip(path, path[1:]): d = b - a; l = np.linalg.norm(d); t = np.clip((p[:, [0, 2]] - a) @ d / l ** 2, 0, 1); far = np.linalg.norm(p[:, [0, 2]] - a - t[:, None] * d, axis=1); hit = far < best; best = np.where(hit, far, best); out = np.where(hit, done + t * l, out); done += l
    return np.maximum(out - 7, .5)
nw = slope(w); nw /= np.maximum(np.linalg.norm(nw, axis=1, keepdims=True), 1e-6); tone = .9 + .2 * soft(6)
shade = map_coordinates(tone, ((w - LOW) / STEP).T, order=1, mode="nearest")[:, None]; add = np.concatenate([nw, np.array([[.20, .18, .17]]) * shade, np.zeros((len(w), 1)), np.full((len(w), 1), -20.0), -deep(w)[:, None] / 100, np.full((len(w), 1), 9.0), np.zeros((len(w), 1))], 1)
base = len(v); inner = inner + base; v = np.concatenate([v, w]); extra = np.concatenate([extra, add]); f = np.concatenate([f, g + base])
# 二つの縁を縫い合わせる
if np.cross(v[outer] - v[outer].mean(0), np.roll(v[outer], -1, 0) - v[outer].mean(0)).sum(0) @ np.cross(v[inner] - v[inner].mean(0), np.roll(v[inner], -1, 0) - v[inner].mean(0)).sum(0) < 0: inner = inner[::-1]
inner = np.roll(inner, -int(np.argmin(np.linalg.norm(v[inner] - v[outer[0]], axis=1)))); i = j = 0; seam = []; A, B = len(outer), len(inner)
while i < A or j < B:
    a, a1, b, b1 = outer[i % A], outer[(i + 1) % A], inner[j % B], inner[(j + 1) % B]
    if j >= B or i < A and np.linalg.norm(v[a1] - v[b]) <= np.linalg.norm(v[b1] - v[a]): seam.append((a, a1, b)); i += 1
    else: seam.append((a, b1, b)); j += 1
seam = np.array(seam); out = np.array([-1.0, .6, 0]); q = v[seam]; 
edges = set(map(tuple, f[:, [0, 1]])) | set(map(tuple, f[:, [1, 2]])) | set(map(tuple, f[:, [2, 0]]))
if any((a, a1) in edges for a, a1 in zip(outer, np.roll(outer, -1))): seam = seam[:, ::-1]   # 隣の面と、向きをそろえる
f = np.concatenate([f[:-len(g)], seam, f[-len(g):]]); f = f[(f[:, 0] != f[:, 1]) & (f[:, 1] != f[:, 2]) & (f[:, 2] != f[:, 0])]
e = np.sort(np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]]), 1); e, many = np.unique(e, axis=0, return_counts=True); odd = e[many != 2]; mid = v[odd].mean(1); print("山のすそのほかの、閉じていない辺", (np.hypot(mid[:, 0], mid[:, 2]) < 140).sum())
used = np.unique(f); to = np.full(len(v), -1); to[used] = np.arange(len(used)); v, extra, f = v[used], extra[used], to[f]
extra[:, :3] /= np.maximum(np.linalg.norm(extra[:, :3], axis=1, keepdims=True), 1e-6); print("頂点", len(v), "三角形", len(f), "うち洞窟", len(g))
open(sys.argv[2], "wb").write(np.array([len(v), f.size], np.int32).tobytes() + v.astype(np.float32).tobytes() + extra[:, :3].astype(np.float32).tobytes() + extra[:, 3:].astype(np.float32).tobytes() + f.astype(np.int32).tobytes())
