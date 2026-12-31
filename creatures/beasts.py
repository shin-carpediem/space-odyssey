"""鉱脈蛇 (lode) と泥甲獣 (loam) の体を作る。 uv run --with numpy --with scipy --with scikit-image --with fast-simplification python creatures/beasts.py creatures [lode] [loam]
書き出しと陰の焼き込みは make.py と同じ。割れた鉱石と乾いた泥の板は、平らな面だけでできた角ばった塊 (Slabs) なので、溶け合わせずに一枚ずつ置く。
頂点の色の意味は、体ごとの肌 (shaders/ore.gdshader, shaders/mud.gdshader) が決める。"""
import sys
import numpy as np
from scipy.spatial import HalfspaceIntersection
from make import ACCENT, DARK, SKIN, Body, X, Y, Z, build

def unit(v): return np.asarray(v, float) / np.linalg.norm(v)
def turn(axis, a):   # 軸まわりの回転
    x, y, z = unit(axis); c, s = np.cos(a), np.sin(a); k = np.array([[0, -z, y], [z, 0, -x], [-y, x, 0]]); return np.eye(3) + s * k + (1 - c) * k @ k

def rock(rng, faces=11, bevel=.05, flat=()):
    """半径 1 ほどの、割れた石。面ごとの頂点の並びを返す。flat: 必ず入れる面 [向き, 中心からの隔たり]"""
    d = [unit(q) for q, _ in flat]; r = [q for _, q in flat]
    for i in range(faces):   # 向きを球にまんべんなく散らし、少しずつ乱す
        y = 1 - 2 * (i + .5) / faces; a = i * 2.39996 + rng.random() * .5; s = np.sqrt(1 - y * y); q = unit(np.array((np.cos(a) * s, y, np.sin(a) * s)) + rng.normal(0, .16, 3))
        if all(q @ e < .86 for e in d): d.append(q); r.append(rng.uniform(.8, 1.0))
    def cut(d, r):
        h = HalfspaceIntersection(np.c_[np.array(d), -np.array(r)], np.zeros(3)); out = []
        pts = h.intersections
        for n, q in zip(d, r):
            on = pts[np.abs(pts @ n - q) < 1e-6]
            if len(on) < 3: continue
            on = np.unique(on.round(7), axis=0); u = unit(np.cross(n, (.3, .8, .5))); w = np.cross(n, u); c = on.mean(0); out.append(on[np.argsort(np.arctan2((on - c) @ w, (on - c) @ u))])
        return out
    faces_ = cut(d, r)
    if bevel:   # 角を細く落とす。日を受けて、縁が光る
        n0 = [unit(np.cross(f[1] - f[0], f[2] - f[0])) for f in faces_]; n0 = [n if n @ f.mean(0) > 0 else -n for n, f in zip(n0, faces_)]
        for i in range(len(faces_)):
            for j in range(i):
                both = [p for p in faces_[i] if np.min(np.linalg.norm(faces_[j] - p, axis=1)) < 1e-5]
                if len(both) >= 2 and n0[i] @ n0[j] < .8: m = unit(n0[i] + n0[j]); d.append(m); r.append(both[0] @ m - bevel)
        faces_ = cut(d, r)
    return faces_

class Slabs(Body):
    """角ばった塊を並べた体。塊は骨に固く付き、面どうしは頂点を分けて角を立てる"""
    def __init__(self): super().__init__(); self.v = []; self.n = []; self.f = []; self.b = []; self.t = []; self.count = 0
    def slab(self, bone, faces, at, size, basis=np.eye(3), tint=(0, 0, 0), out=None, top=1.27):   # out: 外の向き。内を向いて見えない面は置かない。背より高く突き出る角は、平らに削る
        m = basis @ np.diag(np.broadcast_to(size, 3)); at = np.asarray(at, float)
        for q in faces:
            p = q @ m.T + at; p[:, 1] = np.minimum(p[:, 1], top); n = np.cross(p[1] - p[0], p[2] - p[0])
            if np.linalg.norm(n) < 1e-9: continue
            n = unit(n)
            if n @ (p.mean(0) - at) < 0: n = -n; p = p[::-1]
            if out is not None and n @ out < -.8: continue
            self.v.append(p); self.n.append(np.tile(n, (len(p), 1))); self.b += [bone] * len(p); self.t.append(np.tile(np.asarray(tint, float), (len(p), 1)))
            self.f += [(self.count, self.count + i, self.count + i + 1) for i in range(1, len(p) - 1)]; self.count += len(p)
    def mesh(self):
        names = list(self.bones); v = np.concatenate(self.v); W = np.zeros((len(v), len(names))); W[np.arange(len(v)), [names.index(b) for b in self.b]] = 1
        return v, np.concatenate(self.n), np.array(self.f), W, np.concatenate(self.t)

N, PITCH, PETALS = 26, .80, 10   # 節の数と間隔、頭の板の数 (life/lode.gd と同じ)
def lode():
    """鉱脈蛇。割れた鉱石の板が、前から後ろへ重なってつながる。頭は斜めに割れた断面。正面は -Z、体は +Z へまっすぐ伸びる。
    色: ACCENT 磨かれた度合い / DARK 結晶 (1) と、頭の割れ口 (.5)"""
    b = Slabs(); rng = np.random.default_rng(41); H = .62
    P = lambda polish=0.0, kind=0.0: (0, polish, kind)
    for i in range(N):
        s = b.bone("seg%02d" % i, "root", (0, H, i * PITCH)); k = i / (N - 1); loose = np.clip((k - .74) / .26, 0, 1); w = (1.0 - .22 * k) * (1 - .45 * loose) * (.94 if i == 0 else 1); z = i * PITCH
        back = .34 if i == 0 else 0   # 頭の節だけは、板を後ろへ引く。口の結晶にかぶらないように
        b.slab(s, rock(rng, 7, 0), (0, H, z + .1 + back), (.36 * w, .30 * w, .56 - back * .5), tint=P())   # 節をつなぐ芯
        plates = 7; vein = i * .33 + .9   # 結晶の筋は、体を巻きながら頭から尾へ続く
        for j in range(plates):
            if loose > .3 and rng.random() < loose * .45: continue   # 尾は、ばらけた欠片になっていく
            a = TAU * j / plates + (i % 2) * TAU / plates / 2 + rng.normal(0, .07); out = np.array((np.cos(a), np.sin(a), 0)); up = max(out[1], 0)
            r = np.array((.52, .42)) * w * (1 + rng.uniform(-.05, .10) + loose * rng.uniform(0, .5)); at = np.array((out[0] * r[0], H + out[1] * r[1], z + back * .8 + rng.uniform(-.06, .06)))
            basis = np.stack([np.cross(out, Z), out, np.array(Z, float)], 1); basis = turn(basis[:, 0], -rng.uniform(.12, .22)) @ basis   # 後ろの縁が浮いて、次の節にかぶさる
            basis = turn(out, rng.normal(0, .12)) @ basis
            b.slab(s, rock(rng, 8, .05, [((0, 1, 0), .62)]), at, (.34 * w, .19 * w * (1 + .35 * up), .62 * (1 - .3 * loose) - back * .5), basis, P(np.clip(.25 + 1.1 * out[1] + rng.normal(0, .15), 0, 1)), out)
        for q in range(3 if i else 0):   # 結晶は寝かせて埋める。突き出さない。頭の節では、口の縁へ出てしまうので置かない
            a = vein + (q - 1) * .11; out = np.array((np.cos(a), np.sin(a), 0)); at = np.array((out[0] * .60 * w, H + out[1] * .50 * w, z + (q - 1) * PITCH / 3)); basis = turn(out, rng.normal(0, .35)) @ np.stack([np.cross(out, Z), out, np.array(Z, float)], 1)
            b.slab(s, prism(rng), at, (.085 * w, .10 * w, .23 * w), basis, P(.8, 1), out)
        for q in range(3):   # 継ぎ目に挟まった土と石
            a = rng.uniform(0, TAU); at = (np.cos(a) * .47 * w, H + np.sin(a) * .39 * w, z + PITCH * .52 + rng.uniform(-.05, .05)); b.slab(s, rock(rng, 6, 0), at, rng.uniform(.06, .13, 3) * w, tint=(0, 0, .25), out=np.array((np.cos(a), np.sin(a), 0)))
    head(b, rng, H); return b

TAU = 2 * np.pi
def prism(rng):   # 六角の結晶。両端は斜めに欠けて平たい
    d = [((np.cos(a), np.sin(a), 0), rng.uniform(.8, 1)) for a in np.arange(6) * TAU / 6]; return rock(rng, 0, 0, d + [((.3, .2, 1), 1.0), ((-.2, .3, -1), 1.0)])

def head(b, rng, H):
    """五枚の鉱石の板が、等しい間隔で口を囲み、その間を、ほぼ同じ長さの五枚が内側から埋める。縁は、割れた鉄板のように角ばって不ぞろい。閉じていれば一つの塊で、開くと前へ向いた深い口になり、奥の結晶の光がもれる。どの向きにも同じだけ立つので、一枚や二枚だけが耳や角のように立っては見えない。目はない"""
    for i in range(PETALS):
        a = TAU * (i + .25) / PETALS; out = np.array((np.cos(a), np.sin(a), 0)); big = i % 2 == 0; r = .48 if big else .43; hinge = np.array((out[0] * r, H + out[1] * (r - .04), -.14)); tip = np.array((out[0] * .06, H + out[1] * .06, -1.04 if big else -1.0)); s = b.bone("jaw%d" % i, "seg00", hinge)
        z = unit(tip - hinge); y = unit(out - z * (out @ z)); basis = np.stack([np.cross(y, z), y, z], 1); size = np.linalg.norm(tip - hinge) / 2; wide = (1.38 if big else 1.32) + rng.uniform(-.04, .04); lean = (-1 if i % 4 < 2 else 1) * rng.uniform(.14, .30); chip = rng.uniform(.80, .98); basis = turn(z, rng.uniform(-.09, .09)) @ basis   # 先は一直線に斜めに割れ、隣と段になる。隣と深く重ねて、縁に切れ込みを作らない。切れ込みがあると、横からは耳に見える
        b.slab(s, rock(rng, 0, .03, [((0, 0, -1), 1.22), ((0, 1, 0), .70), ((0, -1, 0), .62), ((1, 0, 0), .84), ((-1, 0, 0), .84), ((lean, 0, 1), rng.uniform(.80, .93)), ((np.sign(lean) * .9, 0, .8), chip), ((-np.sign(lean) * .9, 0, .8), 1.08)]), (hinge + tip) / 2 + y * .02, (.52 * wide, .17, size * 1.04), basis, (0, .6, .5), top=1.2)
        if big: b.slab(s, rock(rng, 8, .05, [((0, 1, 0), .62)]), hinge * .7 + tip * .3 + y * .11, (.34 * wide, .11, size * .55), turn(y, rng.normal(0, .15)) @ basis, (0, .8, 0), y, 1.2)   # 外に重なる、もう一枚の鱗
    b.slab("seg00", rock(rng, 0, 0, [((np.cos(a), np.sin(a), 0), .95) for a in np.arange(8) * TAU / 8] + [((0, 0, 1), 1), ((0, 0, -1), 1)]), (0, H, .20), (.50, .44, .13), tint=(0, 0, 0))   # のどの底。板の付け根の隙間から、向こうの景色が透けないように
    for i in range(14):   # のどの奥に詰まった結晶。板の付け根より前へは出ない
        a = i * 2.39996; r = .24 * np.sqrt(i / 14); core = 1 - r / .24; d = unit((np.cos(a) * r * 1.1, np.sin(a) * r * 1.1, -1)); at = np.array((np.cos(a) * r, H + np.sin(a) * r * .9, .10 - .03 * core)); u = unit(np.cross(d, X)); b.slab("seg00", prism(rng), at, (.07, .065, rng.uniform(.08, .12) + .04 * core), np.stack([u, np.cross(d, u), d], 1), (0, .8, 1))

# ---------------------------------------------------------------- 泥甲獣
class Crust(Body):
    """なめらかな地肌に、ひび割れた泥の板をかぶせた体。板は一枚ずつ別で、色の DARK に、剝がれる順番 (0〜1) を持つ"""
    def __init__(self, h, k): super().__init__(h, k); self.digs = []   # くぼみ [中心, 半径]
    def field(self, p):
        d = super().field(p)
        for c, r in self.digs: d = np.maximum(d, r - np.linalg.norm(p - c, axis=1))
        return d
    def mesh(self):
        v, n, f, W, tint = super().mesh(); tint[:, 1] *= .45; names = list(self.bones); rng = np.random.default_rng(52)
        ok = np.flatnonzero((n[:, 1] > -.30) & (v[:, 2] > -1.18) & (v[:, 1] > .74) & (W[:, [names.index(q) for q in ("root",)]].sum(1) > .6 * W.sum(1)))
        seeds = []; gap = .27   # 板の中心。どれも gap 以上離す
        for i in rng.permutation(ok):
            if all(np.linalg.norm(v[i] - q) > gap for q, _ in seeds): seeds.append((v[i], n[i]))
        at = np.array([q for q, _ in seeds]); ids = rng.permutation(len(seeds)) / len(seeds); V, NN, F, T = [v], [n], [f], [tint]; base = len(v)
        for i, (c, m) in enumerate(seeds):
            u = unit(np.cross(m, (.31, .2, .93))); w = np.cross(m, u); poly = [np.array((np.cos(a), np.sin(a))) * .34 for a in np.arange(8) * TAU / 8]
            for q in at[np.argsort(np.linalg.norm(at - c, axis=1))[1:12]]:   # 隣との真ん中で切る。間に細いひびを残す
                d = np.array(((q - c) @ u, (q - c) @ w)); l = np.linalg.norm(d); d /= max(l, 1e-9); lim = l / 2 - .012; out = []
                for a, b_ in zip(poly, poly[1:] + poly[:1]):
                    da, db = a @ d - lim, b_ @ d - lim
                    if da <= 0: out.append(a)
                    if da * db < 0: out.append(a + (b_ - a) * da / (da - db))
                poly = out
            poly = np.array(poly); poly = poly[np.linalg.norm(poly - np.roll(poly, 1, 0), axis=1) > .03]
            if len(poly) < 4: continue
            thick = rng.uniform(.035, .06); curl = rng.uniform(.02, .055); lean = rng.normal(0, .02, 2)
            def lay(p, up):   # 平らな点を地肌の上へ落とし、up だけ浮かせる
                q = c + p[:, [0]] * u + p[:, [1]] * w; e = .01
                for _ in range(3): g = np.stack([self.field(q + np.eye(3)[k] * e) - self.field(q - np.eye(3)[k] * e) for k in range(3)], 1) / (2 * e); q = q - g * (self.field(q) / np.maximum((g * g).sum(1), .2))[:, None]
                return q + m * (up + p @ lean)[:, None]
            k = len(poly); rim = lay(poly, thick + curl); mid = lay(poly * .62, np.full(k, thick)); mid0 = lay(np.zeros((1, 2)), thick); foot = lay(poly * .93, np.full(k, -.02))
            top = np.concatenate([mid0, mid, rim]); tf = [(0, 1 + j, 1 + (j + 1) % k) for j in range(k)]
            for j in range(k): a, b_ = 1 + j, 1 + (j + 1) % k; tf += [(a, a + k, b_ + k), (a, b_ + k, b_)]
            side = np.concatenate([np.stack([rim[j], foot[j], foot[(j + 1) % k], rim[(j + 1) % k]]) for j in range(k)]); sf = [t for j in range(k) for t in ((4 * j, 4 * j + 1, 4 * j + 2), (4 * j, 4 * j + 2, 4 * j + 3))]
            for vv, ff, s in ((top, tf, 0), (side, sf, 1)):
                ff = np.array(ff); x = np.cross(vv[ff[:, 1]] - vv[ff[:, 0]], vv[ff[:, 2]] - vv[ff[:, 0]]); o = (vv[ff].mean(1) - (c - m * .1 if s else c - m)); flip = (x * o).sum() < 0
                if flip: ff = ff[:, ::-1]; x = -x
                nn = np.zeros_like(vv); [np.add.at(nn, ff[:, q], x) for q in range(3)]; nn /= np.maximum(np.linalg.norm(nn, axis=1, keepdims=True), 1e-9)
                V.append(vv); NN.append(nn); F.append(ff + base); T.append(np.tile((0, 1, ids[i] * .98 + .01), (len(vv), 1))); base += len(vv)
        V = np.concatenate(V); w2 = np.zeros((len(V) - len(v), len(names))); w2[:, 0] = 1
        print("板", len(seeds)); return V, np.concatenate(NN), np.concatenate(F), np.concatenate([W, w2]), np.concatenate(T)

def loam():
    """泥甲獣。低く幅の広い胴、まっすぐ下りる柱のような六本の脚、水平に平たい石の鋤の頭。上へは何も立たない
    色: ACCENT 乾いた泥の板 (1) と、まとわりついた濡れた泥 (.45 まで) / DARK 板なら剝がれる順番、地肌なら鋤の磨かれた石"""
    b = Crust(.032, .10)
    b.ball("root", (0, .82, .12), (.80, .48, 1.22)); b.ball("root", (0, .90, -.52), (.78, .46, .72)); b.ball("root", (0, .80, .92), (.70, .44, .62)); b.ball("root", (0, .62, 1.52), (.34, .20, .40))
    for i, z in enumerate((-.78, .12, .98)):
        for s, side in ((-1, "L"), (1, "R")):   # 三つの対が、順に一歩ずつ。いつも四本以上が地に着いている
            ph = i * TAU / 3 + (0 if s < 0 else np.pi); hip = (s * .56, .72, z); knee = (s * .60, .36, z - .03); foot = (s * .60, .24, z)
            up = b.bone("leg_%s%d" % (side, i), "root", hip, (X, ph, .34, 0)); low = b.bone("shin_%s%d" % (side, i), up, knee, (X, ph + 1.2, -.42, 1))
            b.rod(up, hip, knee, .27, .235); b.rod(low, knee, foot, .225, .23); b.ball(low, (s * .60, .12, z - .03), (.27, .12, .30))
            for t in (-1, 0, 1): b.ball(low, (s * .60 + t * .15, .07, z - .28), (.085, .07, .11), DARK, .03)   # 丸い爪
    h = b.bone("head", "root", (0, .74, -1.10), (X, .6, .03, 2)); b.ball(h, (0, .72, -1.18), (.52, .34, .42))
    def spade(p):   # 背からそのまま地面へ下りていく、平たい鋤。前へ薄く、幅は肩ほど。縁は石を砕いて欠けている
        x = p[:, 0]; z = np.clip((p[:, 2] + 2.12) / 1.0, 0, 1); wide = .86 - .20 * z ** 1.4 + .03 * np.sin(p[:, 2] * 11) + .014 * np.tanh(3 * np.sin(p[:, 1] * 42 + p[:, 2] * 3)); thick = .03 + .26 * z; y = .19 + .44 * z ** .85 + .025 * np.sin(x * 5 + p[:, 2] * 4) * np.sin(p[:, 2] * 7 + 1) - .030 * np.clip(.5 + .5 * np.sin(x * 31 + 1.2 * np.sin(p[:, 2] * 3) + 2 * np.sin(x * 4)), 0, 1) ** 4 * np.clip((-1.25 - p[:, 2]) * 4, 0, 1)
        front = -2.12 + .20 * (np.abs(x) / .86) ** 2.4 + .075 * np.abs(((x * 2.3 + .31) % 1) * 2 - 1) + .05 * np.abs(((x * 5.1 + .77) % 1) * 2 - 1)
        q = np.stack([np.abs(p[:, 0]) - wide, np.abs(p[:, 1] - y) - thick, np.maximum(front - p[:, 2], p[:, 2] + 1.22)], 1) + .03; return (np.linalg.norm(np.maximum(q, 0), axis=1) + np.minimum(q.max(1), 0) - .03) * .8
    b.form(h, (0, .48, -1.65), (.95, .50, .58), spade, DARK, .09)
    rng = np.random.default_rng(7); mud = lambda bone, a, c, ra, rb, k=.06: (b.rod(bone, a, c, ra, rb, ACCENT, k), b.ball(bone, c, rb * 1.25, ACCENT, .03))   # 濡れた泥の、垂れる一筋
    b.ball(h, (0, .80, -1.14), (.62, .24, .34), k=.10)   # 肉厚の首。鋤の付け根から背まで、すき間なくつなぐ
    for s in (-1, 1):   # 鋤の後ろの角と前足の付け根の間を、厚い首の肉と、積もって垂れた泥で埋める
        b.ball(h, (s * .50, .56, -1.08), (.27, .34, .26), k=.10); b.ball(h, (s * .60, .52, -1.16), (.17, .30, .20), ACCENT, .07); mud(h, (s * .64, .46, -1.12), (s * .62, .20, -1.12), .13, .07)
    for x in np.linspace(-.60, .60, 9): b.ball(h, (x, .90 - .30 * x * x + rng.normal(0, .015), -1.20 + rng.normal(0, .03)), (.13, .10 + rng.uniform(0, .04), .15), ACCENT, .07)   # 首に積もった泥
    for x in (-.60, -.29, -.18, -.06, .07, .17, .29, .60): z = -1.34 - rng.uniform(0, .06); far = rng.uniform(.10, .34); mud(h, (x, .80 - .1 * abs(x), z), (x * 1.05, .74 - far * .62, z - far), .075, .04)   # 鋤の上へ流れ落ちる
    for s in (-1, 1):
        for z in np.arange(-.98, 1.42, .115): x = s * (.76 - .10 * max(0, abs(z - .15) - .8)) + rng.normal(0, .015); mud("root", (x, .66, z), (x * 1.02, .60 - rng.uniform(.06, .32) ** 1.0, z + rng.normal(0, .02)), rng.uniform(.06, .095), rng.uniform(.022, .042))   # 脇腹の下の縁から垂れる
        for i, z in enumerate((-.78, .12, .98)):
            leg = "leg_%s%d" % ("L" if s < 0 else "R", i)
            for q in range(7): a = TAU * q / 7 + rng.normal(0, .2); d = np.array((np.cos(a), 0, np.sin(a))); mud(leg, np.array((s * .585, .60, z)) + d * .235, np.array((s * .60, .44 - rng.uniform(0, .16), z - .02)) + d * .235, .07, .035)   # 脚の付け根から
            for q in range(6): a = TAU * q / 6 + rng.normal(0, .3); b.ball("shin_%s%d" % ("L" if s < 0 else "R", i), (s * .60 + np.cos(a) * .23, .10 + rng.uniform(0, .07), z - .02 + np.sin(a) * .24), (.09, .06, .09), ACCENT, .05)   # 足もとにこびりつく
        b.ball(h, (s * .44, .895, -1.31), (.15, .060, .13), ACCENT, .04); b.digs.append(((s * .44, .800, -1.415), .080)); b.eye((s * .44, .800, -1.352), .022, h)   # 目は、泥のひさしの下のくぼみの奥
    return b

PLANS = {"lode": lode, "loam": loam}
if __name__ == "__main__": build(sys.argv[2:], PLANS)
