"""動物の部品。頭・脚・足先・耳・目を、骨格の寸法から組み立てる。右側 (+x) だけ作れば、tool.py が左へ写す"""
import numpy as np
from tool import *

class Head:
    """頭の座標で部品を置く。at: 後頭 (y, z)。down: 鼻先の下がり (度)。L: 後頭から鼻先まで。点は (横 x, 前へ s, 上へ v) で、どれも L に対する割合"""
    def __init__(s, b, at, down, L, parent="neck", bone="head", hinge=None):
        a = np.radians(down); s.b, s.at, s.L = b, V(0, *at), L; s.X, s.F, s.U = V(1, 0, 0), V(0, -np.sin(a), -np.cos(a)), V(0, np.cos(a), -np.sin(a)); s.m = np.stack([s.X, s.U, s.F], 1); s.name = bone
        b.bone(bone, parent, hinge or s.at)
    def pt(s, x, f, v): return s.at + s.L * (s.X * x + s.F * f + s.U * v)
    def way(s, x, f, v): return unit(s.X * x + s.F * f + s.U * v)
    def loc(s, p): q = (p - s.at) / s.L; return q @ s.X, q @ s.F, q @ s.U
    def skull(s, rows, tag="head", k=.02, cap=.7):   # rows: [s, 上, 下, 半分の幅]。鼻先から後ろへ毛が流れる
        rows = sorted(rows, key=lambda r: -r[0]); s.b.tube([(*s.pt(0, f, (t + d) / 2), w * s.L, (t - d) / 2 * s.L) for f, t, d, w in rows], s.name, tag, k, cap=cap)
    def lump(s, c, r, tag="head", k=.05, cut=False, yaw=0, tilt=0, roll=0):   # r: (横, 上下, 前後)
        s.b.ball(s.name, s.pt(*c), V(*r) * s.L, tag, k * s.L, cut, s.m @ turn(tilt, yaw, roll), s.X * 0 - s.F)
    def rod(s, pts, tag="head", k=.03, cut=False, bone=None): s.b.tube([(*s.pt(*p[:3]), p[3] * s.L, (p[4] if len(p) > 4 else p[3]) * s.L) for p in pts], bone or s.name, tag, k * s.L, cut)
    def eye(s, c, r, out, slant=0.0, open=.62, lid=1.32, long=1.06):
        """目玉と、まぶた。out: 見る向き (横, 前, 上)。open: 開き。まぶたは目玉を包む厚みで、葉の形に切り開く"""
        c, r, z = s.pt(*c), r * s.L, s.way(*out); x = unit(s.F - (s.F @ z) * z); y = np.cross(z, x); y = y * np.sign(y @ s.U); t = np.radians(slant); x, y = x * np.cos(t) + y * np.sin(t), y * np.cos(t) - x * np.sin(t); m = np.stack([x, y, z], 1)
        s.b.ball(s.name, c - z * r * .1, (r * lid * 1.12, r * lid, r * lid), "lid", r * .7, rot=m, way=-s.F)
        s.b.ball(s.name, c + z * r * 1.0 - y * r * .06, (r * long, r * open, r * 1.5), "rim", r * .1, True, m); s.b.ball(s.name, c, r * 1.05, "rim", r * .05, True)
        s.b.eyes.append((c, r, s.name, z, y))
    def ear(s, base, tip, wide, face, bow=.0, thick=.022, deep=.45, bone="ear_R", rise=(.42, .92, 1.0, .72, .16), tag="ear"):
        """木の葉の形の耳。face: 耳の口の向き。根もとは筒、中ほどがいちばん広く、先は細い"""
        a, b, f = s.pt(*base), s.pt(*tip), s.way(*face); s.b.bone(bone, s.name, a); t = unit(b - a); f = unit(f - (f @ t) * t); side = np.cross(t, f); w = wide * s.L; far = np.linalg.norm(b - a)
        us = (0, .22, .5, .78, 1); c = [a + (b - a) * u + f * bow * far * np.sin(np.pi * u) for u in us]
        s.b.tube([(*c[i], w * rise[i], max(w * rise[i] * deep, thick * s.L)) for i in range(5)], bone, tag, .02 * s.L * 2, side=side, cap=.5)
        s.b.tube([(*(c[i] + f * (w * rise[i] * deep * .75)), w * rise[i] * .80, w * rise[i] * deep * .95) for i in range(5)][0:], bone, "earin", .006, True, side=side, cap=.3)

def leg(b, name, rows, knee, tag="leg", k=.045, parent="root"):
    """rows: 付け根から足首まで [x, y, z, 横の半径, 前後の半径]。knee 番目の段で曲がる"""
    up = b.bone("leg_" + name, parent, rows[0][:3]); low = b.bone("shin_" + name, up, rows[knee][:3]); b.tube(rows, [up] * knee + [low] * (len(rows) - knee), tag, k); return low

def hoof(b, bone, x, z, w, l, h, cloven=True):
    """ひづめ。前へ傾いた、底の平らな筒。二つに割れるものは二本並べ、後ろに小さな副蹄を付ける"""
    for dx, ww in (((-.52, .5), (.52, .5)) if cloven else ((0, 1),)):
        b.tube([(x + dx * w * .9, h, z + l * .22, ww * w * .86, l * .66), (x + dx * w, h * .5, z + l * .05, ww * w * .96, l * .84), (x + dx * w * 1.04, .004, z - l * .08, ww * w, l)], bone, "hoof", .004, cap=.12)
    if cloven:
        for dx in (-.6, .6): b.ball(bone, (x + dx * w, h * 1.75, z + l * 1.05), (w * .28, h * .3, w * .3), "hoof", .008)

def paw(b, bone, x, z, w, l, h, claw=.0, toes=4, fur="leg"):
    """肉球のある足。指を扇に並べ、先に爪を付ける"""
    b.ball(bone, (x, h * .62, z + l * .1), (w * .92, h * .72, l * .8), fur, .03, way=(0, -.3, -1))
    for i in range(toes):
        u = (i - (toes - 1) / 2) / ((toes - 1) / 2); tx, tz = x + u * w * .74, z - l * (.78 - .22 * u * u); r = w * (1.18 / toes)
        b.ball(bone, (tx, h * .40, tz), (r, h * .42, l * .34), fur, .012, way=(0, -.3, -1))
        if claw: b.tube([(tx + u * r * .1, h * .46, tz - l * .22, r * .34, r * .40), (tx + u * r * .15, h * .34, tz - l * .22 - claw * .6, r * .24, r * .30), (tx + u * r * .2, h * .08, tz - l * .22 - claw, r * .07, r * .08)], bone, "claw", .003)

# ---------------------------------------------------------------- 塗り
def coat(q, c, fine=.17, lock=.12, cell=.0030, long=.045, wide=.012, seed=0.0):
    """色 c に、毛の一本ずつの濃淡と、束ごとの濃淡を重ねる。[色, 凹凸]"""
    cell = max(cell, q.texel * 1.25); a = q.strands(cell, long, seed) if q.texel else np.zeros(len(q.p)); b = q.strands(wide, long * 2.2, seed + 3, 12) if q.texel else np.zeros(len(q.p))
    m = np.exp(np.clip(a, -2.5, 2.5) * fine + np.clip(b, -2.5, 2.5) * lock)[:, None]; return c * m, .5 + .11 * np.clip(a, -2.5, 2.5) + .08 * np.clip(b, -2.5, 2.5)
def mottle(q, c, k=.16, cell=.16, seed=0.0): return c * (1 + k * 2 * (fbm(q.p, cell, seed) - .5))[:, None]   # 体の広い色むら
def shaded(q, c, k=.75): return c * (1 - k * np.clip(q.ao * 1.25 - .06, 0, 1))[:, None]   # 奥まった所の陰
def out(c, high, fur, gloss): return {"col": c, "high": high, "fur": np.broadcast_to(np.asarray(fur, float), (len(c),)), "gloss": np.broadcast_to(np.asarray(gloss, float), (len(c),))}

def hair(root, tip, edge=.45, lines=9, seed=0):   # 毛の束の見本。縦に走る毛筋、暗い根もと、明るい先
    a, b = rgb(root), rgb(tip); r = np.random.default_rng(seed); ph = r.uniform(0, 6.28, 6)
    def f(u, v):
        s = sum(np.sin(u * lines * (1 + i * .73) + ph[i] + np.sin(v * 3 + i) * .6) for i in range(6)) / 6; return mix(a, b, smooth(.05, .9, v)[:, None]) * (1 + edge * s)[:, None] * (.6 + .4 * smooth(0, .2, v))[:, None]
    return f

def lashes(b, h, c, r, out, n=9, size=1.0, key="lash"):
    """上まぶたの、前から後ろへ並ぶまつげ。c, r, out は目玉と同じ"""
    c, r, z = h.pt(*c), r * h.L, h.way(*out); x = unit(h.F - (h.F @ z) * z); y = np.cross(z, x); y = y * np.sign(y @ h.U)
    for u in np.linspace(-.9, .9, n): a = c + z * r * (.95 - .3 * u * u) + y * r * (.82 - .30 * u * u) + x * r * u * .95; b.blades.append((h.name, [a, a + (z * .8 + y * .12 + x * u * .3) * r * .42 * size, a + (z * 1.2 + y * .60 + x * u * .6) * r * .72 * size], r * .055, x, key, True, lambda t: 1 - .8 * t, .4))

def mane(b, tube, key, n, span, reach, wide=.012, lift=.012, seed=0, bones=("head", "neck"), sway=.05, both=True):
    """管の上の縁から、横へかぶさって垂れる毛束。span: 管のどこからどこまで。reach: 横へどこまで垂れるか (度の幅)"""
    r = np.random.default_rng(seed)
    for u in np.linspace(*span, n):
        u = np.clip(u + r.normal(0, .01), 0, 1); e = r.uniform(*reach); d = r.uniform(.2, 1) * sway; at = [tube.edge(np.clip(u + d * w * w, 0, 1), a) for w, a in ((0, r.uniform(0, 6)), (.25, e * .28), (.6, e * .62), (1, e))]; hop = lift * r.uniform(.5, 1.5)
        b.blades.append((bones[0] if u < .12 else bones[1], [at[0][0] - at[0][1] * .008, at[1][0] + at[1][1] * hop * 1.2, at[2][0] + at[2][1] * hop, at[3][0] + at[3][1] * hop * .7], wide * r.uniform(.7, 1.3), at[2][1], key, both, LOCK, .12))
LOCK = lambda u: np.sin(np.pi * np.clip(u * .80 + .20, 0, 1)) ** .6   # 毛束の幅: 根もとは太く、先は尖る

def brush(b, bone, root, tip, key, n, wide, spread, seed=0, curve=(0, 0, .05), gloss=.12):
    """尾の房。root と tip のあいだの線に沿って生え、先へ流れて垂れる毛束"""
    r = np.random.default_rng(seed); root, tip = np.array(root, float), np.array(tip, float)
    for i in range(n):
        w = i / n; a = root[0] + (root[1] - root[0]) * w * r.uniform(.6, 1) + r.normal(0, .3, 3) * spread * .3; e = tip + r.normal(0, 1, 3) * spread * V(1, .8, 1); m = (a + e) / 2 + V(*curve) + r.normal(0, .3, 3) * spread
        a[0], m[0], e[0] = abs(a[0]), abs(m[0]), abs(e[0]); face = V(r.normal(.6, .4), 0, r.normal(.6, .5)); b.blades.append((bone, [a, m, e], wide * r.uniform(.7, 1.3), face, key, True, LOCK, gloss))

def sockets(q, c, wet, mouth="1d1310", nose="120d0b", lid="1e1611", line=None):
    """鼻先・鼻の穴・目のふち・口の線を塗る。wet: 鼻の、毛のない所。[色, ぬれ, 毛のない所]"""
    w = np.maximum(wet, np.maximum(q.tag("nostril"), q.tag("rim"))); c = lay(c, rgb(nose), np.maximum(wet, q.tag("nostril") * .9)); c = lay(c, rgb("0d0908"), q.tag("rim")); m = q.tag("mouth"); c = lay(c, rgb(mouth), m * .85)
    if line is not None: c = lay(c, rgb(lid), line)
    return c, w, np.clip(w + m, 0, 1)
