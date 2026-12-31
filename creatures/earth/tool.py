"""地球の動物を彫る道具。animals.py から使う (numpy scipy scikit-image fast-simplification xatlas pillow が必要)。
骨格に沿った断面をつないで右半身を彫り、左へ写す。毛並み・模様・しわは、体の上を流れる向きに沿って一枚の絵 (体型.png) に焼く。
絵の濃淡 (アルファ) は細かな凹凸。頂点の色は R=毛の長さ G=ぬれ・つや。接線は毛の流れる向き。遠くで使う軽い体 (far) は、頂点の色だけで描く。
顔のまわりは、空間を引き伸ばしてから彫る。目・鼻・口もとに、体より細かな形と絵が集まる。
正面は -Z、足元が y=0。骨の名前と動きは creatures/moves.json のまま。"""
import hashlib, json, pickle, struct
from pathlib import Path
import numpy as np
import fast_simplification, xatlas
from PIL import Image
from scipy.ndimage import distance_transform_edt, map_coordinates
from scipy.spatial import cKDTree
from skimage import measure

OUT = Path(__file__).parent
V = lambda *a: np.array(a, float)
unit = lambda v: v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)
mix = lambda a, b, t: a + (b - a) * t
def smooth(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def rgb(h): return (np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)]) / 255) ** 2.2   # 絵の色は光の量で混ぜる
def lay(c, col, t): return c + (np.asarray(col) - c) * np.clip(np.asarray(t), 0, 1)[:, None]   # c の上に色 col を t だけ重ねる

def spline(rows, n=6):
    """点の並びを、なめらかな曲線にする。どの列 (位置・太さ・骨の割合) も同じようにつなぐ"""
    r = np.array(rows, float); e = np.concatenate([[2 * r[0] - r[1]], r, [2 * r[-1] - r[-2]]]); out = []
    for i in range(1, len(e) - 2):
        for t in np.arange(n) / n:
            a, b, c, d = e[i - 1], e[i], e[i + 1], e[i + 2]
            out.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return np.array(out + [r[-1]])

def left(name): return name[:-1] + "L" if name.endswith("R") else name

def turn(rx=0, ry=0, rz=0):
    a, b, c = np.radians([rx, ry, rz]); X = V([1, 0, 0], [0, np.cos(a), -np.sin(a)], [0, np.sin(a), np.cos(a)])
    Y = V([np.cos(b), 0, np.sin(b)], [0, 1, 0], [-np.sin(b), 0, np.cos(b)]); Z = V([np.cos(c), -np.sin(c), 0], [np.sin(c), np.cos(c), 0], [0, 0, 1]); return Y @ X @ Z

class Tube:   # 楕円の断面をつないだ管。rows: [x, y, z, 横の半径, 縦の半径]。bones: 段ごとの骨
    def __init__(s, rows, bones, side=(1, 0, 0), cap=.8, flat=False):   # flat: 縁まで厚みのある、平たい断面 (薄い耳やひれ)
        names = sorted(set(bones)); w = np.array([[float(b == n) for n in names] for b in bones]); q = spline(np.hstack([np.array(rows, float), w]))
        s.names, s.c, s.r, s.w = names, q[:, :3], np.maximum(q[:, 3:5], 1e-3), np.clip(q[:, 5:], 0, 1); s.side = unit(V(*side)); s.cap, s.flat = cap, flat
        lo, hi = (s.c - s.r.max(1)[:, None]).min(0), (s.c + s.r.max(1)[:, None]).max(0); s.mid, s.big = (lo + hi) / 2, np.linalg.norm(hi - lo) / 2
        t = np.gradient(s.c, axis=0); s.t = unit(t)
    def near(s, p):   # いちばん近い中心線の所の値を取り出す関数を返す
        k = cKDTree(s.c).query(p)[1]; n = len(s.c) - 1; best = np.full(len(p), 1e9); at = np.zeros(len(p))
        for i in (np.maximum(k - 1, 0), np.minimum(k, n - 1)):   # 近い点をはさむ二つの区間
            a = s.c[i]; ab = s.c[i + 1] - a; q = p - a; t = np.clip(np.einsum("ij,ij->i", q, ab) / np.maximum(np.einsum("ij,ij->i", ab, ab), 1e-12), 0, 1); q -= t[:, None] * ab; d = np.einsum("ij,ij->i", q, q); m = d < best; best[m] = d[m]; at[m] = (i + t)[m]
        i = np.minimum(at.astype(int), n - 1); f = (at - i)[:, None]; return lambda x: x[i] * (1 - f) + x[i + 1] * f
    def dist(s, p):
        g = s.near(p); t = unit(g(s.t)); d = p - g(s.c); r = g(s.r); a = unit(s.side - (t @ s.side)[:, None] * t); b = np.cross(t, a)
        if s.flat: h = np.minimum(r[:, 1], r[:, 0]); return np.sqrt(np.maximum(np.abs((d * a).sum(1)) - r[:, 0] + h, 0) ** 2 + (d * b).sum(1) ** 2 + (d * t).sum(1) ** 2) - h
        return ell(np.stack([(d * a).sum(1), (d * b).sum(1), (d * t).sum(1)], 1), np.stack([r[:, 0], r[:, 1], r.min(1) * s.cap], 1))
    def flow(s, p): return s.near(p)(s.t)
    def edge(s, u, deg):   # 並びの u (0〜1) の所の、上から横へ deg 度まわった肌の [点, 向き]
        i = min(u * (len(s.c) - 1), len(s.c) - 1.001); j, f = int(i), i - int(i); g = lambda x: x[j] * (1 - f) + x[j + 1] * f; t = unit(g(s.t)); a = unit(s.side - (t @ s.side) * t); b = np.cross(t, a); b = b if b[1] >= 0 else -b; r = g(s.r); w = np.radians(deg); n = a * np.sin(w) / r[0] + b * np.cos(w) / r[1]
        return g(s.c) + a * np.sin(w) * r[0] + b * np.cos(w) * r[1], unit(n)
    def bones(s, p): return s.names, s.near(p)(s.w)

class Ball:
    def __init__(s, c, r, bone, rot=None, way=(0, -.5, 1)):
        s.c, s.r = V(*c), V(*(r if np.ndim(r) else (r, r, r))); s.m = np.eye(3) if rot is None else rot; s.mid, s.big = s.c, s.r.max(); s.bone, s.way = bone, V(*way)
    def dist(s, p): return ell((p - s.c) @ s.m, s.r[None])
    def flow(s, p): return np.tile(s.way, (len(p), 1))
    def bones(s, p): return [s.bone], np.ones((len(p), 1))

def ell(q, r):   # 楕円体までの近さ
    a = np.linalg.norm(q / r, axis=1); b = np.linalg.norm(q / r ** 2, axis=1); return np.where(a < 1e-4, -np.broadcast_to(r, q.shape).min(1), a * (a - 1) / np.maximum(b, 1e-9))

TABLE = np.random.default_rng(5).random((64, 64, 64)).astype("f4")
def noise(p, cell, seed=0.0):   # なめらかな乱れ 0〜1
    return map_coordinates(TABLE, (p / cell + seed * 7.31 + 11).T, order=1, mode="grid-wrap")
def fbm(p, cell, seed=0.0, n=4): return sum(noise(p, cell / 2 ** i, seed + i) * .5 ** i for i in range(n)) / sum(.5 ** i for i in range(n))
def cells(p, cell, seed=0, jit=.8):
    """ひび割れの模様: [境までの近さ (cell に対する割合), 中心までの近さ, 固有の数]"""
    q = p / cell; i0 = np.floor(q).astype(int); f1 = np.full(len(p), 9.0); f2 = f1.copy(); who = np.zeros(len(p))
    for dx in (-1, 0, 1):
        for dy in (-1, 0, 1):
            for dz in (-1, 0, 1):
                g = i0 + (dx, dy, dz); k = (g + seed * 13) % 64; j = np.stack([TABLE[k[:, 0], k[:, 1], k[:, 2]], TABLE[k[:, 1], k[:, 2], k[:, 0]], TABLE[k[:, 2], k[:, 0], (k[:, 1] + 9) % 64]], 1)
                d = np.linalg.norm(g + .5 + (j - .5) * jit - q, axis=1); m = d < f1; f2 = np.where(m, f1, np.minimum(f2, d)); f1 = np.where(m, d, f1); who = np.where(m, j[:, 0], who)
    return f2 - f1, f1, who

class Skin:   # 塗る点の並び。p 位置、n 面の向き、flow 毛の流れ、ao 奥まり、tag(名) その部品らしさ
    def __init__(s, p, n, flow, ao, tags, names, texel): s.p, s.n, s.flow, s.ao, s.tags, s.names, s.texel = p, n, flow, ao, tags, names, texel; s.x, s.y, s.z = p.T
    def tag(s, *names): return sum((s.tags[:, s.names.index(n)] for n in names if n in s.names), np.zeros(len(s.p)))
    def strands(s, cell, length, seed=0.0, n=20):   # 流れに沿って引き伸ばした乱れ。平均 0 で、毛の一本ずつの濃淡になる
        o = sum(noise(s.p + s.flow * (t * length), cell, seed) for t in np.linspace(-.5, .5, n)) / n; return (o - .5) / max(o.std(), 1e-6)

class Body:
    def __init__(s, focus, zoom=2.4, reach=.3, h=.009, tris=5200, far=700, res=1024):
        s.focus, s.zoom, s.reach, s.h, s.tris, s.far, s.res = V(0, *focus), zoom, reach, h, tris, far, res
        s.bone_at = {"root": (None, V(0, 0, 0))}; s.parts = []; s.eyes = []; s.blades = []; s.swatch = {}; s.name = ""; s.ripple = None; s.skip, s.thick = 4, 3.0; s.soft = 0.0
        r = np.linspace(0, 8, 4000); g = 1 + (zoom - 1) * (1 - smooth(reach * .5, reach * 1.6, r)); s._r = r; s._g = np.concatenate([[0], np.cumsum((g[1:] + g[:-1]) / 2 * np.diff(r))])
    def warp(s, p): d = p - s.focus; r = np.linalg.norm(d, axis=1); return s.focus + d * (np.interp(r, s._r, s._g) / np.maximum(r, 1e-9))[:, None]
    def unwarp(s, p): d = p - s.focus; r = np.linalg.norm(d, axis=1); return s.focus + d * (np.interp(r, s._g, s._r) / np.maximum(r, 1e-9))[:, None]

    def bone(s, name, parent, at):   # 名が R で終わる骨は、左の分も作る
        s.bone_at[name] = (parent, V(*at))
        if name.endswith("R"): s.bone_at[left(name)] = (left(parent), V(*at) * V(-1, 1, 1))
        return name
    def add(s, shape, tag="body", k=.03, cut=False): s.parts.append((shape, tag, k, cut)); return shape
    def tube(s, rows, bones, tag="body", k=.03, cut=False, side=(1, 0, 0), cap=.8, flat=False): return s.add(Tube(rows, [bones] * len(rows) if isinstance(bones, str) else bones, side, cap, flat), tag, k, cut)
    def ball(s, bone, c, r, tag="body", k=.03, cut=False, rot=None, way=(0, -.5, 1)): return s.add(Ball(c, r, bone, rot, way), tag, k, cut)
    def torso(s, rows, k=.03, tag="body"): return s.tube([(0, (t + b) / 2, z, w, (t - b) / 2) for z, t, b, w in rows], "root", tag, k, cap=.5)   # rows: [z, 背の高さ, 腹の高さ, 半分の幅]

    def field(s, p, m=.12):
        d = np.full(len(p), .3)
        for sh, _, k, cut in s.parts:
            i = np.flatnonzero(((p - sh.mid) ** 2).sum(1) < (sh.big + m) ** 2)
            if not len(i): continue
            q = sh.dist(p[i]); e = d[i]
            if cut: h = np.clip(.5 - .5 * (e + q) / k, 0, 1); d[i] = e * (1 - h) - q * h + k * h * (1 - h)
            else: h = np.clip(.5 + .5 * (e - q) / k, 0, 1); d[i] = e * (1 - h) + q * h - k * h * (1 - h)
        return d if s.ripple is None else d + s.ripple(p, d)
    def normal(s, p, e=.0025): return unit(np.stack([s.field(p + np.eye(3)[i] * e) - s.field(p - np.eye(3)[i] * e) for i in range(3)], 1))

    def carve(s):   # 右半身の、間引く前の細かな面
        lo = np.min([q[0].mid - q[0].big for q in s.parts if not q[3]], 0); hi = np.max([q[0].mid + q[0].big for q in s.parts if not q[3]], 0)
        c = np.stack(np.meshgrid(*[np.linspace(a, z, 12) for a, z in zip(lo, hi)], indexing="ij"), -1).reshape(-1, 3); c = s.warp(c); lo, hi = c.min(0) - .02, c.max(0) + .02; lo[0] = 0; B = 8; h = s.h
        nb = np.ceil((hi - lo) / (h * B)).astype(int) + 1; vol = np.empty(nb * B, "f4"); bi = np.stack(np.meshgrid(*map(np.arange, nb), indexing="ij"), -1).reshape(-1, 3)
        mid = lo + (bi * B + B / 2) * h; rest = s.unwarp(mid); d = s.field(rest, .3); rad = B * h * .9 + .05
        vol = np.repeat(np.repeat(np.repeat(d.reshape(nb).astype("f4"), B, 0), B, 1), B, 2)
        o = np.stack(np.meshgrid(*[np.arange(B)] * 3, indexing="ij"), -1).reshape(-1, 3)
        for part in np.array_split(bi[np.abs(d) < rad], max(1, (np.abs(d) < rad).sum() // 1500)):
            i = (part[:, None] * B + o[None]).reshape(-1, 3); vol[i[:, 0], i[:, 1], i[:, 2]] = s.field(s.unwarp(lo + i * h))
        v, f, _, _ = measure.marching_cubes(vol, 0, spacing=(h,) * 3); v = v + lo; v[v[:, 0] < 1e-6, 0] = 0; w = v
        import scipy.sparse as sp; from scipy.sparse.csgraph import connected_components   # 離れた小さなかけらを捨てる
        n, lab = connected_components(sp.coo_matrix((np.ones(len(f) * 2), (np.r_[f[:, 0], f[:, 1]], np.r_[f[:, 1], f[:, 2]])), shape=(len(v),) * 2)); big = np.bincount(lab)
        keep = big[lab] > 60; f = f[keep[f[:, 0]]]; return w, f

    def weights(s, p):   # 点ごとの骨の重み
        names = list(s.bone_at); W = np.zeros((len(p), len(names)))
        for sh, _, _, cut in s.parts:
            if cut: continue
            i = np.flatnonzero(((p - sh.mid) ** 2).sum(1) < (sh.big + .15) ** 2)
            if not len(i): continue
            w = np.exp(-np.abs(sh.dist(p[i])) / .022); bn, bw = sh.bones(p[i])
            for j, b in enumerate(bn): W[i, names.index(b)] += w * bw[:, j]
        W += 1e-7 * (np.arange(len(names)) == 0); return W / W.sum(1, keepdims=True)

    def survey(s, p):   # 細かな面の点ごとに、向き・流れ・奥まり・部品らしさを調べておく
        n = s.normal(p); n[p[:, 0] < 1e-6, 0] = 0; n = unit(n); names = sorted({q[1] for q in s.parts}); T = np.zeros((len(p), len(names))); F = np.zeros((len(p), 3))
        for sh, tag, _, cut in s.parts:
            i = np.flatnonzero(((p - sh.mid) ** 2).sum(1) < (sh.big + .1) ** 2)
            if not len(i): continue
            d = np.abs(sh.dist(p[i])); T[i, names.index(tag)] += np.exp(-d / .004)
            if not cut: F[i] += np.exp(-d / .02)[:, None] * sh.flow(p[i])
        T /= T.sum(1, keepdims=True) + 1e-9; F[p[:, 0] < 1e-6, 0] = 0
        ao = np.zeros(len(p))
        for r, w in ((.012, .22), (.03, .26), (.07, .28), (.15, .24)): ao += w * np.clip(1 - (s.field(p + n * r, .2) + .0) / r, 0, 1)
        return Skin(p, n, tangent(F, n), ao, T, names, 0)

def snug(b, span, hug=True):   # span の番の羽 (二点だけの短いもの) を、彫った面に沿わせる。根もとは肌に差し、先は面から元の浮き分だけ離す。曲げても離れないよう、骨の割合も肌と同じにする。hug でなければ、先は肌を離れてまっすぐ伸びる
    own = [b.blades[i] for i in span]; a = np.array([q[1][0] for q in own]); e = np.array([q[1][-1] for q in own]); L = np.linalg.norm(e - a, axis=1)
    def land(p):
        for _ in range(5): n = b.normal(p); p = p - n * b.field(p)[:, None]
        return p, b.normal(p)
    p, n = land(a); d = e - a; W = b.weights(p); p[:, 0] = np.maximum(p[:, 0], 0)
    if hug: d = unit(d - n * (d * n).sum(1, keepdims=True)); t, m = land(p + d * L[:, None]); sag = np.maximum(((land((p + t) / 2)[0] - (p + t) / 2) * n).sum(1, keepdims=True), 0); p, t = p + n * sag, t + m * sag   # 丸い肌では、羽のまん中が沈まない高さまで浮かす
    else: t, m = p + d, n
    for i, (j, q) in enumerate(zip(span, own)): b.blades[j] = (W[i], [p[i] - n[i] * .003, t[i] + m[i] * (.0025 + .05 * L[i])], q[2], n[i], *q[4:])

def tangent(f, n): f = f - (f * n).sum(1, keepdims=True) * n; return unit(np.where(np.linalg.norm(f, axis=1, keepdims=True) < 1e-4, np.cross(n, V(1, .3, .2)), f))

def pick(sk, tree, p, n, texel, k=4):   # 細かな面で調べたことを、点 p へ写す
    d, i = tree.query(p, k=k, workers=2); w = 1 / (d + 1e-5); w /= w.sum(1, keepdims=True); g = lambda a: (a[i] * w.reshape(w.shape + (1,) * (a.ndim - 1))).sum(1)
    n = unit(g(sk.n)) if n is None else n; return Skin(p, n, tangent(g(sk.flow), n), g(sk.ao), g(sk.tags), sk.names, texel)

def cover(uv, f, size):   # 絵の升ごとに、どの三角のどこか
    who = np.full((size, size), -1); bar = np.zeros((size, size, 3)); q = uv * size - .5
    for t, (a, b, c) in enumerate(q[f]):
        x0, y0 = np.floor(np.minimum(np.minimum(a, b), c)).astype(int); x1, y1 = np.ceil(np.maximum(np.maximum(a, b), c)).astype(int); x0, y0 = max(x0, 0), max(y0, 0)
        X, Y = np.meshgrid(np.arange(x0, min(x1, size - 1) + 1), np.arange(y0, min(y1, size - 1) + 1)); den = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
        if abs(den) < 1e-12 or not X.size: continue
        u = ((b[1] - c[1]) * (X - c[0]) + (c[0] - b[0]) * (Y - c[1])) / den; v = ((c[1] - a[1]) * (X - c[0]) + (a[0] - c[0]) * (Y - c[1])) / den; w = 1 - u - v; m = (u > -.35) & (v > -.35) & (w > -.35)
        better = m & ((who[Y, X] < 0) | (np.minimum(np.minimum(u, v), w) > bar[Y, X].min(-1))); who[Y[better], X[better]] = t; bar[Y[better], X[better]] = np.stack([u, v, w], -1)[better]
    return who, bar

FAR_RES = 256   # 遠くの体の絵の大きさ
SW = 96   # 毛の束・羽の見本を置く帯の高さ (升)。絵のいちばん下に並べる

def kept(name, body, paint):
    """彫った面。塗りだけを変えたときは彫り直さず、build/earth にしまったものを使う"""
    src = "".join(Path(p).read_text() for p in (__file__, Path(__file__).with_name("parts.py")))[:-1]; here = Path(paint.__code__.co_filename).read_text(); own = here[here.index(f"def {name}("):]; own = own[:own.index("def paint(")]
    box = OUT.parents[1] / "build" / "earth"; box.mkdir(parents=True, exist_ok=True); at = box / f"{name}-{hashlib.md5((src[:src.index('def build(')] + own).encode()).hexdigest()}.pickle"
    if at.exists(): return pickle.loads(at.read_bytes())
    w, f = body.carve(); hi = body.unwarp(w); hi[w[:, 0] == 0, 0] = 0; out = (w, f, hi, body.survey(hi[np.unique(f)]))
    for old in box.glob(f"{name}-*.pickle"): old.unlink()
    at.write_bytes(pickle.dumps(out)); return out

def build(name, body, paint):
    """彫って、塗って、体型.glb と 体型.png を書く。paint(Skin) は {col, fur, gloss, high} を返す"""
    w, f, hi, sk = kept(name, body, paint); tree = cKDTree(sk.p)
    def thin(count):
        v, t = fast_simplification.simplify(w.astype("f4"), f.astype("i4"), target_count=count); v = v.astype(float); edge = v[:, 0] < 2e-4; v[edge, 0] = 0; r = body.unwarp(v); r[edge, 0] = 0
        t = t[(t[:, 0] != t[:, 1]) & (t[:, 1] != t[:, 2]) & (t[:, 0] != t[:, 2])]; s = pick(sk, tree, r, None, 0); s.n[edge, 0] = 0; s.n = unit(s.n); s.flow[edge, 0] = 0; s.flow = tangent(s.flow, s.n)
        if (np.cross(r[t[:, 1]] - r[t[:, 0]], r[t[:, 2]] - r[t[:, 0]]) * s.n[t[:, 0]]).sum() < 0: t = t[:, ::-1]
        return v, r, t, s
    v, r, t, s = thin(body.tris); size = body.res; roof = 1 - (SW + 6) / size if body.swatch else 1.0
    co = xatlas.ChartOptions(); co.max_cost = 6; co.normal_seam_weight = 1; po = xatlas.PackOptions(); po.padding = 5; po.bilinear = True; po.texels_per_unit = .75 * size / np.sqrt(np.linalg.norm(np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]), axis=1).sum() / 2)
    for _ in range(2):   # 一度並べて大きさを測り、一枚に収まる細かさで並べ直す。残りは縮めて合わせる
        at = xatlas.Atlas(); at.add_mesh(v.astype("f4"), t.astype("u4"), s.n.astype("f4")); at.generate(co, po); vm, t2, uv = at[0]; uv = uv * V(at.width, at.height); fit = size / max(uv[:, 0].max() + 2, (uv[:, 1].max() + 2) / roof); po.texels_per_unit *= fit * .99
    uv = uv * min(fit, 1) / size; t2 = t2.astype(int); r2 = r[vm]; n2 = s.n[vm]
    who, bar = cover(uv, t2, size); on = who >= 0; tri = t2[who[on]]; b = np.clip(bar[on], 0, 1)[:, :, None]; b /= b.sum(1, keepdims=True); p = (r2[tri] * b).sum(1); n = unit((n2[tri] * b).sum(1))
    area = np.linalg.norm(np.cross(r2[t2[:, 1]] - r2[t2[:, 0]], r2[t2[:, 2]] - r2[t2[:, 0]]), axis=1).sum() / 2; texel = np.sqrt(area / max(on.sum(), 1))
    q = pick(sk, tree, p, n, texel); o = paint(q); img = np.zeros((size, size, 3)); img[on] = np.clip(o["col"] * (1 + .5 * (o["high"] - .5))[:, None], 0, 1) ** (1 / 2.2)   # 高さは色の濃淡に混ぜる。別に持つと、ダウンロードが倍になる
    near = distance_transform_edt(~on, return_distances=False, return_indices=True); img = img[near[0], near[1]]
    for i, (key, (fn, x0, x1, *_)) in enumerate(body.swatch.items()):   # 見本: u は幅の向き (-1〜1)、v は根もとから先へ (0〜1)
        a, c = int(x0 * size), int(x1 * size); U, W = np.meshgrid(np.linspace(-1, 1, SW), np.linspace(0, 1, c - a), indexing="ij"); col = fn(U.ravel(), W.ravel()).reshape(SW, c - a, 3); img[size - SW:, a:c, :3] = np.clip(col, 0, 1) ** (1 / 2.2)
    Image.fromarray((img * 255 + .5).astype("u1")).save(OUT / f"{name}.png")
    o = paint(pick(sk, tree, r2, n2, 0)); col = np.stack([np.clip(o["fur"], 0, 1), np.clip(o["gloss"], 0, 1), np.zeros(len(r2)), np.ones(len(r2))], 1); names = list(body.bone_at)
    fl = s.flow[vm]; near_mesh = join(names, half(names, r2, n2, tangent(fl, n2), uv, col, body.weights(r2), t2), blades(body, names, size))
    eyes = eyeballs(body, names); body_far = far(body, names, thin, sk, tree, paint)
    write(name, body, near_mesh, eyes, body_far); print(name, "近く", len(near_mesh["p"]), "点", len(near_mesh["f"]), "面 / 遠く", len(body_far["p"]), "点 / 絵", (OUT / f"{name}.png").stat().st_size // 1024, "KB / 一升 %.1f mm" % (texel * 1000), "/ 背丈 %.2f 長さ %.2f" % (r2[:, 1].max(), np.ptp(r2[:, 2])), flush=True)

def flip(names): return [names.index(left(n) if n.endswith("R") else n[:-1] + "R" if n.endswith("L") else n) for n in names]
def half(names, p, n, t, uv, col, W, f):   # 右半身を左へ写し、つなぎ目の点は共有する
    m = V(-1, 1, 1); L = np.zeros_like(W); L[:, flip(names)] = W; seam = p[:, 0] == 0; W[seam] = (W[seam] + L[seam]) / 2; idx = np.where(seam, np.arange(len(p)), 0); idx[~seam] = len(p) + np.arange((~seam).sum()); k = ~seam
    return dict(p=np.r_[p, p[k] * m], n=np.r_[n, n[k] * m], t=np.r_[t, t[k] * m], uv=np.r_[uv, uv[k]], col=np.r_[col, col[k]], W=np.r_[W, L[k]], f=np.r_[f, idx[f][:, ::-1]])
def join(names, a, b):
    if b is None: return a
    f = b["f"] + len(a["p"]); o = {k: np.r_[a[k], b[k]] for k in a if k != "f"}; o["f"] = np.r_[a["f"], f]; return o

def blades(body, names, size):
    """たてがみ・尾の房・まつげ・長い羽。細長い葉の形を一枚ずつ置く。右側だけ決めて左へ写す"""
    if not body.blades: return None
    out = dict(p=[], n=[], t=[], uv=[], col=[], W=[], f=[]); base = 0
    for bone, pts, wide, face, key, both, taper, gloss in body.blades:
        c = spline(pts, 2) if len(pts) > 2 else np.array(pts, float); m = len(c); T = unit(np.gradient(c, axis=0)); S = unit(np.cross(T, unit(V(*face)))); N = unit(np.cross(S, T)); u = np.linspace(0, 1, m); w = wide * taper(u); x0, x1, *split = body.swatch[key][1:]
        for sg in ((1, -1) if both else (1,)):
            k = V(sg, 1, 1); p = np.r_[c - S * w[:, None], c + S * w[:, None]] * k; uvv = np.stack([np.tile(x0 + (x1 - x0) * (.02 + .96 * u), 2), np.repeat([1 - (SW - 3) / size, 1 - 3 / size], m)], 1); W = np.zeros((2 * m, len(names))); bn = [] if isinstance(bone, np.ndarray) else [bone] * m if isinstance(bone, str) else bone(u)
            if isinstance(bone, np.ndarray): W[:, np.arange(len(names)) if sg > 0 else flip(names)] = bone   # 骨の割合を、そのまま渡された
            for j, b in enumerate(list(bn) * 2): b = b if sg > 0 else left(b); W[j, names.index(b)] = 1
            i = np.arange(m - 1); tri = np.r_[np.stack([i, i + 1, i + m], 1), np.stack([i + 1, i + m + 1, i + m], 1)]; tri = tri if sg > 0 else tri[:, ::-1]
            tilt = np.r_[-S, S] * body.soft; tone = 1 - body.soft * (len(out["p"]) * .618 % 1)   # soft: 面を左右へ丸め、A に一枚ごとの明るさを入れる
            for key2, val in (("p", p), ("n", unit(np.r_[N, N] + tilt) * k), ("t", np.r_[T, T] * k), ("uv", uvv), ("col", np.c_[np.tile(u * float(split[0] if split else 0), 2), np.tile([gloss, 1, tone], (2 * m, 1))]), ("W", W), ("f", tri + base)): out[key2].append(val)   # 色の B=1 は、薄い葉 (両面を描き、裏も照らす)。R は根もとから先までの位置で、毛束を先へ向かって細い毛に割る
            base += 2 * m
    return {k: np.concatenate(v) for k, v in out.items()}

def eyeballs(body, names):
    """目玉。UV は、見つめる向きを中心にした円の座標 (横, 縦)。UV2 は前後"""
    if not body.eyes: return None
    a = np.linspace(0, np.pi * .62, 9)[:, None]; b = np.linspace(0, 2 * np.pi, 17)[None]; q = np.stack([np.sin(a) * np.cos(b), np.sin(a) * np.sin(b), np.cos(a) * np.ones_like(b)], -1).reshape(-1, 3); i = (np.arange(8)[:, None] * 17 + np.arange(16)[None]).ravel()
    f = np.r_[np.stack([i, i + 17, i + 1], 1), np.stack([i + 1, i + 17, i + 18], 1)]; o = []
    for c, r, bone, out, up in body.eyes:
        z = unit(V(*out)); x = unit(np.cross(V(*up), z)); y = np.cross(z, x)
        for sg in (1, -1):
            k = V(sg, 1, 1); W = np.zeros((len(q), len(names))); W[:, names.index(bone)] = 1; n = (q @ np.stack([x, y, z])) * k; bulge = 1 + .10 * np.exp(-((1 - q[:, 2]) / .12) ** 2)   # 角膜はわずかに出る
            ff = f if sg > 0 else f[:, ::-1]; g = dict(p=V(*c) * k + n * (r * bulge)[:, None], n=n, t=tangent(np.tile(V(0, 1, 0), (len(n), 1)), n), uv=q[:, :2] * .5 + .5, col=np.ones((len(q), 4)), W=W, f=ff)
            if (np.cross(g["p"][ff[:, 1]] - g["p"][ff[:, 0]], g["p"][ff[:, 2]] - g["p"][ff[:, 0]]) * n[ff[:, 0]]).sum() < 0: g["f"] = ff[:, ::-1]
            o.append(g)
    a = o[0]
    for b in o[1:]: a = join(names, a, b)
    return a

def far(body, names, thin, sk, tree, paint):
    """軽い体。模様が消えないよう、小さな絵 (体型_far.png) を別に焼く。点の色の A=1 は、絵を使わず点の色で描く房と羽"""
    v, r, t, s = thin(body.far); size = FAR_RES; co = xatlas.ChartOptions(); co.max_cost = 8; po = xatlas.PackOptions(); po.padding = 2; po.bilinear = True; po.texels_per_unit = .7 * size / np.sqrt(np.linalg.norm(np.cross(r[t[:, 1]] - r[t[:, 0]], r[t[:, 2]] - r[t[:, 0]]), axis=1).sum() / 2)
    for _ in range(2): at = xatlas.Atlas(); at.add_mesh(r.astype("f4"), t.astype("u4"), s.n.astype("f4")); at.generate(co, po); vm, t2, uv = at[0]; uv = uv * V(at.width, at.height); fit = size / (uv.max() + 2); po.texels_per_unit *= fit * .99
    uv = uv * min(fit, 1) / size; t2 = t2.astype(int); r, n, fl = r[vm], s.n[vm], s.flow[vm]
    who, bar = cover(uv, t2, size); on = who >= 0; tri = t2[who[on]]; b = np.clip(bar[on], 0, 1)[:, :, None]; b /= b.sum(1, keepdims=True); p = (r[tri] * b).sum(1); texel = 1.0 / po.texels_per_unit
    p = sk.p[tree.query(p)[1]]; q = pick(sk, tree, p, None, texel); c = np.clip(paint(q)["col"], 0, 1); img = np.zeros((size, size, 3)); img[on] = c ** (1 / 2.2); near = distance_transform_edt(~on, return_distances=False, return_indices=True); Image.fromarray((img[near[0], near[1]] * 255 + .5).astype("u1")).save(OUT / f"{body.name}_far.png")
    g = half(names, r, n, fl, uv, np.tile([1.0, 1, 1, 0], (len(r), 1)), body.weights(r), t2)
    B = blades(body, names, body.res)
    if B:   # 房と羽は、四枚に一枚を四倍の幅にして残す
        img = np.asarray(Image.open(OUT / f"{body.name}.png")).astype(float) / 255 if (OUT / f"{body.name}.png").exists() else None; keep = body.blades; body.blades = [(b[0], [b[1][0], b[1][len(b[1]) // 2], b[1][-1]] if len(b[1]) > 2 else b[1], b[2] * body.thick, *b[3:]) for b in keep[::body.skip]]; B = blades(body, names, body.res); body.blades = keep
        px = np.clip((B["uv"] * body.res).astype(int), 0, body.res - 1); B["col"] = np.c_[(img[body.res - SW + 6:body.res - 6, px[:, 0], :3] ** 2.2).mean(0) ** (1 / 2.2), np.ones(len(px))]; g = join(names, g, B)
    return g

def write(name, body, near, eyes, low):
    names = list(body.bone_at); blob, views, acc = bytearray(), [], []
    def push(a, kind, comp, target=None, box=False, norm=False):
        while len(blob) % 4: blob.append(0)
        views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": a.nbytes, **({"target": target} if target else {})}); blob.extend(a.tobytes())
        acc.append({"bufferView": len(views) - 1, "componentType": comp, "count": len(a), "type": kind, **({"normalized": True} if norm else {}), **({"min": a.min(0).tolist(), "max": a.max(0).tolist()} if box else {})}); return len(acc) - 1
    def prim(g):
        top = np.argsort(-g["W"], 1)[:, :4]; w = np.take_along_axis(g["W"], top, 1); w /= w.sum(1, keepdims=True); top[w == 0] = 0; F = lambda a: a.astype("f4")
        return {"attributes": {"POSITION": push(F(g["p"]), "VEC3", 5126, 34962, True), "NORMAL": push(F(g["n"]), "VEC3", 5126, 34962), "TANGENT": push(F(np.c_[g["t"], np.ones(len(g["t"]))]), "VEC4", 5126, 34962), "TEXCOORD_0": push(F(g["uv"]), "VEC2", 5126, 34962),
            "COLOR_0": push((np.clip(g["col"], 0, 1) * 255 + .5).astype("u1"), "VEC4", 5121, 34962, norm=True), "JOINTS_0": push(top.astype("u1"), "VEC4", 5121, 34962), "WEIGHTS_0": push(F(w), "VEC4", 5126, 34962)}, "indices": push(g["f"].astype("u4").ravel(), "SCALAR", 5125, 34963)}
    meshes = [{"name": "near", "primitives": [prim(near)] + ([prim(eyes)] if eyes else [])}, {"name": "far", "primitives": [prim(low)]}]
    par = {b: body.bone_at[b][0] for b in names}; at = {b: body.bone_at[b][1] for b in names}
    nodes = [{"name": b, "translation": (at[b] - (at[par[b]] if par[b] else 0)).tolist(), **({"children": k} if (k := [names.index(c) for c in names if par[c] == b]) else {})} for b in names]
    ibm = np.tile(np.eye(4, dtype="f4"), (len(names), 1, 1)); ibm[:, 3, :3] = -np.array([at[b] for b in names]); inv = push(ibm.reshape(-1, 16), "MAT4", 5126)
    nodes += [{"name": m["name"], "mesh": i, "skin": 0} for i, m in enumerate(meshes)]
    while len(blob) % 4: blob.append(0)
    g = {"asset": {"version": "2.0"}, "scene": 0, "scenes": [{"nodes": [0, len(names), len(names) + 1]}], "nodes": nodes, "meshes": meshes, "skins": [{"joints": list(range(len(names))), "inverseBindMatrices": inv, "skeleton": 0}], "accessors": acc, "bufferViews": views, "buffers": [{"byteLength": len(blob)}]}
    j = json.dumps(g, separators=(",", ":")).encode(); j += b" " * (-len(j) % 4); (OUT / f"{name}.glb").write_bytes(struct.pack("<4sII", b"glTF", 2, 28 + len(j) + len(blob)) + struct.pack("<I4s", len(j), b"JSON") + j + struct.pack("<I4s", len(blob), b"BIN\0") + blob)
