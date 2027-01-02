"""くぼ地の黒い太陽 (life/basin_sun.gd) の、手と腕の形を彫る。
  uv run --with numpy --with scipy --with scikit-image --with fast-simplification python life/sun_hand.py
  godot --headless --path . -s life/sun_bake.gd
  life/sun_hand.res   手。手首が原点、指の先が +Y、手のひらが -Z。長さはおよそ 1
  life/sun_arm.res    まっすぐな腕。y は付け根 0 から手首 1、太さはおよそ 1 (曲げるのも伸ばすのも sun_arm.gdshader)
  shaders/sun_digits.gdshaderinc   指の付け根と節の所。シェーダーが、ここで指を曲げる
指は 6 本。4 本は長さも付く高さもふぞろいで、節は 4 つか 5 つ。残る 2 本は、手の両わきの違う高さから向かい合う。手のひらは一枚の肉でなく、筋の束のすき間が抜けている。"""
from pathlib import Path
import numpy as np
import fast_simplification
from scipy.ndimage import gaussian_filter, map_coordinates
from skimage.measure import marching_cubes

HERE = Path(__file__).parent; OUT = HERE.parent / "build/sun"; rng = np.random.default_rng(11); STEP = .0062; FACES = 5200
# 指: 付け根, 向き, 節の長さ, 付け根の太さ, 先の太さ
DIGITS = [((-.150, .330, .00), (-.36, 1, .05), (.150, .125, .085, .070), .045, .016),
          ((-.060, .400, .01), (-.07, 1, .07), (.190, .100, .120, .080, .060), .049, .014),
          (( .050, .385, .01), ( .13, 1, .05), (.120, .145, .075, .060), .053, .018),
          (( .135, .300, .00), ( .50, 1, .02), (.170, .080, .110, .070, .050), .041, .012),
          ((-.120, .130, -.03), (-1, .42, -.25), (.130, .110, .075), .051, .016),
          (( .105, .060, -.02), (1, .12, -.30), (.100, .090, .120, .060), .044, .013)]
unit = lambda v: np.array(v, float) / np.linalg.norm(v)
low, high = np.array([-.62, -.13, -.22]), np.array([.66, 1.0, .20]); shape = np.ceil((high - low) / STEP).astype(int)
G = np.stack(np.meshgrid(*[low[i] + STEP * np.arange(shape[i]) for i in range(3)], indexing="ij"), -1).astype(np.float32)
def noise(size): f = gaussian_filter(rng.normal(size=shape).astype(np.float32), size / STEP / 3.2); return f / f.std()
def bone(a, b, ra, rb, p=None):   # 両端の太さの違う棒までの隔たり
    p = G if p is None else p; a, b = np.array(a, float), np.array(b, float); d = b - a; t = np.clip(((p - a) @ d) / (d @ d), 0, 1); return np.linalg.norm(p - a - t[..., None] * d, axis=-1) - (ra + (rb - ra) * t)
def melt(a, b, k): h = np.clip(.5 + .5 * (b - a) / k, 0, 1); return b + (a - b) * h - k * h * (1 - h)   # なめらかにつなぐ

solid = np.full(shape, 9., np.float32); wrist = [(-.045, .02), (.0, -.03), (.048, .015), (.012, .045), (-.02, -.012), (.03, -.02)]
for i, (root, way, parts, fat, thin) in enumerate(DIGITS):
    root, way = np.array(root), unit(way); total = sum(parts); at = 0.; q = (wrist[i][0], -.13, wrist[i][1])
    mid = (np.array(q) + root) / 2 + (0, .02, .035 if i < 4 else -.01)   # 手首から付け根への筋。甲の側へ張る
    cord = melt(bone(q, mid, .050, .034), bone(mid, root, .034, fat * .92), .02); one = cord
    for j, l in enumerate(parts):
        a, b = root + way * at, root + way * (at + l); ra = fat + (thin - fat) * at / total; rb = fat + (thin - fat) * (at + l) / total
        one = melt(one, bone(a, b, ra * .90, rb * .86), .022)   # 骨の細い所
        one = melt(one, np.linalg.norm((G - a) * (1, .8, .86), axis=-1) - ra * (1.13 if j else 1.06), .026)   # 張り出す節
        back = np.array([0, 0, 1.]) - way * way[2]; one = melt(one, bone(a + back * ra * .75, b + back * rb * .55, ra * .30, rb * .24), .008)   # 甲の側の筋
        at += l
    solid = melt(solid, one, .020)
solid = melt(solid, bone((-.10, .25, -.005), (.10, .21, -.005), .030, .026), .03)   # 付け根をつなぐ、細い骨
solid += .0032 * noise(.045) + .0016 * noise(.016); chip = noise(.07); solid += .010 * np.clip(chip - 1.35, 0, 1)   # 面のでこぼこと、欠けた所
solid = np.maximum(solid, -.118 - G[..., 1])   # 手首の端。腕の中に隠れる
v, f, _, _ = marching_cubes(solid, 0., spacing=(STEP,) * 3); v, f = fast_simplification.simplify(v.astype(np.float32), f.astype(np.int32), 1 - FACES / len(f)); v = v + low
fine = gaussian_filter(solid, .8); look = lambda p, g=fine: map_coordinates(g, ((p - low) / STEP).T, order=1, mode="nearest")
n = np.stack([look(v + e) - look(v - e) for e in np.eye(3) * STEP * 1.5], 1); n /= np.linalg.norm(n, axis=1)[:, None] + 1e-9
wide = gaussian_filter(solid, 5.); rise = np.clip(look(v, wide) / .010 * .5 + .5, 0, 1)   # まわりより出ているほど 1。骨がのぞく所
gap = []; far = []
for root, way, parts, fat, _ in DIGITS: root, way = np.array(root), unit(way); gap.append(bone(root, root + way * sum(parts), fat, .012, v)); far.append((v - root) @ way)
pick = np.argmin(gap, 0); along = np.array(far)[pick, np.arange(len(v))]
def write(name, v, n, f, extra): OUT.mkdir(parents=True, exist_ok=True); (OUT / name).write_bytes(np.array([len(v), f.size], np.int32).tobytes() + v.astype(np.float32).tobytes() + n.astype(np.float32).tobytes() + extra.astype(np.float32).tobytes() + f.astype(np.int32).tobytes()); print(name, "頂点", len(v), "三角形", len(f))
write("sun_hand.bin", v, n, f[:, ::-1], np.stack([pick, along, rise, np.zeros(len(v))], 1))

most = max(len(d[2]) for d in DIGITS); vec = lambda p: "vec3(%.4f,%.4f,%.4f)" % tuple(p); text = ["// life/sun_hand.py が書く。手で直さない", "const int DIGITS=%d, KNOTS=%d;" % (len(DIGITS), most)]
text += ["const vec3 ROOT[DIGITS]=vec3[](%s);" % ",".join(vec(d[0]) for d in DIGITS), "const vec3 WAY[DIGITS]=vec3[](%s);" % ",".join(vec(unit(d[1])) for d in DIGITS)]
def hinge(d, i): w = unit(d[1]); into = np.array([0, 0, -1.]) if i < 4 else unit((0, .55, -1)); return unit(np.cross(w, into))   # この軸のまわりに、手のひらの側へ曲がる
text += ["const vec3 HINGE[DIGITS]=vec3[](%s);" % ",".join(vec(hinge(d, i)) for i, d in enumerate(DIGITS))]
text += ["const float KNOT[DIGITS*KNOTS]=float[](%s);" % ",".join("%.4f" % x for d in DIGITS for x in (list(np.cumsum((0,) + d[2][:-1])) + [9.] * most)[:most])]
(HERE.parent / "shaders/sun_digits.gdshaderinc").write_text("\n".join(text) + "\n")

# 腕: よじれながら走る筋の束。束ごとに太さも、よじれの速さも違い、途中で骨の節がふくれる
RINGS, SIDES = 150, 18; t = np.linspace(0, 1, RINGS + 1); a = np.arange(SIDES + 1) * 2 * np.pi / SIDES; T, A = np.meshgrid(t, a, indexing="ij"); reach = np.zeros_like(T)
for k, (size, off, turn, start) in enumerate([(.62, .42, 1.3, 0), (.50, .55, 2.1, 1.1), (.56, .46, .7, 2.4), (.40, .66, 2.9, 3.3), (.48, .55, 1.6, 4.3), (.30, .78, -1.2, 5.3)]):
    phi = start + turn * 2 * np.pi * T + .7 * np.sin(5 * T * (1 + .3 * k) + k); off = off * (1 + .16 * np.sin(9 * T + 2 * k)); g = A - phi; c = off * np.cos(g); s = off * np.sin(g); reach = np.maximum(reach, c + np.sqrt(np.maximum(size ** 2 - s ** 2, 0)) * (np.abs(s) < size))
reach = np.maximum(reach, .55); rough = gaussian_filter(rng.normal(size=(RINGS + 1, SIDES)), (1.1, .8), mode=("nearest", "wrap")); rough /= rough.std(); reach *= 1 + .055 * np.concatenate([rough, rough[:, :1]], 1)
knob = sum(h * np.exp(-((T - c) / w) ** 2) for c, w, h in [(.17, .018, .20), (.33, .03, .30), (.52, .014, .22), (.61, .025, .34), (.80, .016, .26), (.90, .02, .18)]); reach *= 1 + knob
P = np.stack([reach * np.cos(A), T, reach * np.sin(A)], -1); d_a = np.gradient(reach, a, axis=1); d_t = np.gradient(reach, t, axis=0) / 24   # 長さは太さのおよそ 24 倍
N = np.stack([reach * np.cos(A) + d_a * np.sin(A), -reach * d_t, reach * np.sin(A) - d_a * np.cos(A)], -1); N[:, -1] = N[:, 0]; N /= np.linalg.norm(N, axis=-1)[..., None]
smooth = gaussian_filter(reach[:, :-1], (4, 3), mode=("nearest", "wrap")); R = np.clip((reach[:, :-1] - smooth) / .2 * .5 + .5, 0, 1); R = np.concatenate([R, R[:, :1]], 1)
i = (np.arange(RINGS)[:, None] * (SIDES + 1) + np.arange(SIDES)).ravel(); f = np.concatenate([np.stack([i, i + 1, i + SIDES + 1], 1), np.stack([i + 1, i + SIDES + 2, i + SIDES + 1], 1)])
write("sun_arm.bin", P.reshape(-1, 3), N.reshape(-1, 3), f, np.stack([T.ravel(), A.ravel(), R.ravel(), np.zeros(T.size)], 1))
