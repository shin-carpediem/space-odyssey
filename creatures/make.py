"""生き物の体を彫る。 python make.py <出力先> [体型...]   (numpy scikit-image が必要)
丸みのある部品(球と丸い棒)をなめらかに溶け合わせて一体の形にし、骨と重みを付けて 体型.glb に書き出す。
骨の動かし方は moves.json にまとめる。動物も敵も同じ作り(敵は目の面が光る)。色は付けず、頂点の色に「差し色の所」「黒い所」だけを記す(塗るのは shaders/fur.gdshader)。
正面は -Z、足元が y=0、大きさ1で背丈およそ1.5m。"""
import json, struct, sys
from pathlib import Path
import numpy as np
from skimage import measure

OUT = Path(sys.argv[1])
X, Y, Z = (1, 0, 0), (0, 1, 0), (0, 0, 1)
SKIN, ACCENT, DARK = 0, 1, 2
# 動きの型: 0 歩くと往復する, 1 片側にだけ曲がる(ひざ), 2 止まっていても揺れる

class Body:
    def __init__(self, h=.03, k=.05):
        self.h, self.k = h, k; self.bones = {"root": (None, (0, 0, 0))}; self.parts = []; self.eyes = []; self.moves = {}

    def bone(self, name, parent, at, move=None):
        self.bones[name] = (parent, at)
        if move: self.moves[name] = move
        return name

    def ball(self, bone, c, r, tint=SKIN, k=None):
        self.parts.append(("ball", np.array(c, float), np.array(r if np.ndim(r) else (r, r, r), float), bone, tint, k))

    def box(self, bone, c, e, tint=SKIN, k=None, round=.04):   # 角ばった岩塊
        self.parts.append(("box", np.array(c, float), np.array(e, float), bone, tint, k, round))

    def rod(self, bone, a, b, ra, rb=None, tint=SKIN, k=None):
        self.parts.append(("rod", (np.array(a, float), np.array(b, float)), (ra, ra if rb is None else rb), bone, tint, k))

    def chain(self, bone, pts, radii, tint=SKIN):
        for i in range(len(pts) - 1): self.rod(bone, pts[i], pts[i + 1], radii[i], radii[i + 1], tint)

    def eye(self, c, r, bone="head"): self.eyes.append((np.array(c, float), r, bone))

    def dist(self, part, p):
        kind, a, r = part[:3]
        if kind == "ball": return (np.linalg.norm((p - a) / r, axis=1) - 1) * r.min()
        if kind == "box": q = np.abs(p - a) - r; return np.linalg.norm(np.maximum(q, 0), axis=1) + np.minimum(q.max(1), 0) - part[6]
        ab = a[1] - a[0]; t = np.clip(((p - a[0]) @ ab) / (ab @ ab), 0, 1)
        return np.linalg.norm(p - a[0] - t[:, None] * ab, axis=1) - (r[0] + (r[1] - r[0]) * t)

    def field(self, p):
        d = np.full(len(p), 1e9)
        for part in self.parts:
            q = self.dist(part, p); k = part[5] or self.k
            hh = np.clip(.5 + .5 * (d - q) / k, 0, 1); d = d * (1 - hh) + q * hh - k * hh * (1 - hh)   # なめらかに溶け合わせる
        return d

    def mesh(self):
        lo = np.min([(p[1] - p[2]) if p[0] != "rod" else np.minimum(*p[1]) - max(p[2]) for p in self.parts], 0) - self.h * 3
        hi = np.max([(p[1] + p[2]) if p[0] != "rod" else np.maximum(*p[1]) + max(p[2]) for p in self.parts], 0) + self.h * 3
        ax = [np.arange(lo[i], hi[i], self.h) for i in range(3)]
        g = np.stack(np.meshgrid(*ax, indexing="ij"), -1).reshape(-1, 3)
        vol = np.concatenate([self.field(c) for c in np.array_split(g, max(1, len(g) // 200000))]).reshape([len(a) for a in ax])
        v, f, _, _ = measure.marching_cubes(vol, 0, spacing=(self.h,) * 3); v = v + lo
        e = self.h * .5; n = np.stack([self.field(v + np.eye(3)[i] * e) - self.field(v - np.eye(3)[i] * e) for i in range(3)], 1)
        n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
        if (np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]) * n[f[:, 0]]).sum() < 0: f = f[:, ::-1]
        names = list(self.bones); W = np.zeros((len(v), len(names))); tint = np.zeros((len(v), 3))
        for part in self.parts:
            d = np.abs(self.dist(part, v))   # その部品の表面に近いほど、その部品の色と骨に従う
            W[:, names.index(part[3])] += np.exp(-d / .05); tint[:, part[4]] += np.exp(-d / .02)
        tint /= tint.sum(1, keepdims=True)
        return v, n, f, W, tint

def ball_mesh(c, r, rows=8, cols=12):
    a = np.linspace(0, np.pi, rows + 1)[:, None]; b = np.linspace(0, 2 * np.pi, cols + 1)[None, :]
    n = np.stack([np.sin(a) * np.cos(b), np.cos(a) * np.ones_like(b), np.sin(a) * np.sin(b)], -1).reshape(-1, 3)
    i = (np.arange(rows)[:, None] * (cols + 1) + np.arange(cols)[None, :]).ravel()
    return c + n * r, n, np.concatenate([np.stack([i, i + 1, i + cols + 1], 1), np.stack([i + 1, i + cols + 2, i + cols + 1], 1)])

def write(name, body):
    v, n, f, W, tint = body.mesh(); names = list(body.bones)
    blob, views, acc = bytearray(), [], []
    def push(a, kind, comp, target=None, box=False, norm=False):
        while len(blob) % 4: blob.append(0)
        views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": a.nbytes, **({"target": target} if target else {})}); blob.extend(a.tobytes())
        acc.append({"bufferView": len(views) - 1, "componentType": comp, "count": len(a), "type": kind, **({"normalized": True} if norm else {}), **({"min": a.min(0).tolist(), "max": a.max(0).tolist()} if box else {})}); return len(acc) - 1
    def prim(v, n, f, W, col):
        top = np.argsort(-W, 1)[:, :4]; w = np.take_along_axis(W, top, 1); w /= w.sum(1, keepdims=True); top[w == 0] = 0
        return {"attributes": {"POSITION": push(v.astype("f4"), "VEC3", 5126, 34962, True), "NORMAL": push(n.astype("f4"), "VEC3", 5126, 34962),
            "TEXCOORD_0": push(v[:, :2].astype("f4"), "VEC2", 5126, 34962), "TEXCOORD_1": push(np.stack([v[:, 2], v[:, 2] * 0], 1).astype("f4"), "VEC2", 5126, 34962), "COLOR_0": push(col, "VEC4", 5121, 34962, norm=True),
            "JOINTS_0": push(top.astype("u1"), "VEC4", 5121, 34962), "WEIGHTS_0": push(w.astype("f4"), "VEC4", 5126, 34962)}, "indices": push(f.astype("u4").ravel(), "SCALAR", 5125, 34963)}
    col = np.concatenate([tint[:, [ACCENT]], tint[:, [DARK]], np.zeros((len(v), 1)), np.ones((len(v), 1))], 1)
    prims = [prim(v, n, f, W, (col * 255).astype("u1"))]
    if body.eyes:   # 目(クラゲは光る芯)は別の面にして、つやを付ける
        ev, en, ef, ew = [], [], [], []; base = 0
        for c, r, bone in body.eyes:
            a, b, t = ball_mesh(c, r); w = np.zeros((len(a), len(names))); w[:, names.index(bone)] = 1
            ev.append(a); en.append(b); ef.append(t + base); ew.append(w); base += len(a)
        ev = np.concatenate(ev); prims.append(prim(ev, np.concatenate(en), np.concatenate(ef), np.concatenate(ew), np.full((len(ev), 4), 255, "u1")))
    head = {b: np.array(body.bones[b][1], float) for b in names}
    nodes = [{"name": b, "translation": (head[b] - (head[body.bones[b][0]] if body.bones[b][0] else 0)).tolist(), "children": [names.index(c) for c in names if body.bones[c][0] == b]} for b in names]
    for q in nodes:
        if not q["children"]: del q["children"]
    ibm = np.tile(np.eye(4, dtype="f4"), (len(names), 1, 1)); ibm[:, 3, :3] = -np.array([head[b] for b in names])
    skin = push(ibm.reshape(-1, 16), "MAT4", 5126)
    nodes.append({"name": "body", "mesh": 0, "skin": 0})
    while len(blob) % 4: blob.append(0)
    g = {"asset": {"version": "2.0"}, "scene": 0, "scenes": [{"nodes": [0, len(names)]}], "nodes": nodes, "meshes": [{"name": name, "primitives": prims}],
        "skins": [{"joints": list(range(len(names))), "inverseBindMatrices": skin, "skeleton": 0}], "accessors": acc, "bufferViews": views, "buffers": [{"byteLength": len(blob)}]}
    j = json.dumps(g, separators=(",", ":")).encode(); j += b" " * (-len(j) % 4)
    (OUT / f"{name}.glb").write_bytes(struct.pack("<4sII", b"glTF", 2, 28 + len(j) + len(blob)) + struct.pack("<I4s", len(j), b"JSON") + j + struct.pack("<I4s", len(blob), b"BIN\0") + blob)
    print(name, "頂点", len(v), "骨", len(names), "%.2f MB" % ((OUT / f"{name}.glb").stat().st_size / 1e6), "高さ %.2f" % v[:, 1].max(), flush=True)
    return {b: [list(m[0]), m[1], m[2], m[3]] for b, m in body.moves.items()}

# ---------------------------------------------------------------- 四つ足
def legs(b, x, front, hind, top, r, phases=(0, np.pi, np.pi, 0), toes=False, hoof=DARK, tint=SKIN):
    """front, hind: 付け根の z。top: 付け根の高さ。r: 太さ。ひざから下は歩くときだけ後ろへ折れる"""
    for name, z, s, ph, back in (("FL", front, -1, phases[0], 0), ("FR", front, 1, phases[1], 0), ("BL", hind, -1, phases[2], 1), ("BR", hind, 1, phases[3], 1)):
        hip = (s * x, top, z); knee = (s * x, top * .52, z + (.09 if back else -.02) * top); foot = (s * x, r * .7, z + (.03 if back else 0) * top)
        up = b.bone("leg_" + name, "root", hip, (X, ph, .5, 0)); low = b.bone("shin_" + name, up, knee, (X, ph + 1.2, -.75, 1))
        b.rod(up, hip, knee, r * (1.7 if back else 1.35), r * .85, tint); b.rod(low, knee, foot, r * .8, r * .62, tint)
        b.ball(up, (s * x * .95, top * 1.02, z), (r * 1.5, r * 2.6, r * (2.6 if back else 2.1)))   # 肩と腿の筋肉
        b.ball(low, (s * x, r * .62, z + (.03 if back else 0) * top - r * .35), (r * .9, r * .62, r * 1.25), hoof)
        if toes:
            for t in (-1, 0, 1): b.ball(low, (s * x + t * r * .5, r * .35, foot[2] - r * 1.3), r * .38, hoof)

def trunk_body(b, w, top, front, hind, belly=True):
    """胸・胴・腰。top は背の高さ"""
    b.ball("root", (0, top - w * 1.0, front * .78), (w * .95, w * 1.1, abs(front) * .62))
    b.ball("root", (0, top - w * .98, (front + hind) * .5), (w * .97, w * 1.0, (hind - front) * .54))
    b.ball("root", (0, top - w * .92, hind * .8), (w * .95, w * 1.02, hind * .6))
    if belly: b.ball("root", (0, top - w * 1.62, (front + hind) * .5 + .02), (w * .62, w * .42, (hind - front) * .45), ACCENT)

def head(b, at, size, snout, drop=.25, nose=DARK, cheek=1.0, tint=SKIN):
    """at: 首の先。size: 頭の大きさ。snout: 鼻先までの長さ"""
    h = b.bone("head", "neck", at, (X, .6, .05, 2)); x, y, z = at
    b.ball(h, (0, y + size * .25, z - size * .45), (size * cheek, size, size * 1.15), tint)
    tip = (0, y + size * .1 - snout * drop, z - size * .9 - snout)
    b.rod(h, (0, y + size * .12, z - size * .9), tip, size * .66, size * .42, tint)
    b.ball(h, (0, tip[1] + size * .05, tip[2] - size * .3), size * .2, nose)
    for s in (-1, 1): b.eye((s * size * cheek * .8, y + size * .52, z - size * .95), size * .19)
    return tip

def ears(b, at, size, tilt=.6, tint=SKIN):
    x, y, z = at
    for s, n in ((-1, "L"), (1, "R")):
        e = b.bone("ear_" + n, "head", (s * x, y, z), (Z, 1.0 + s, .12, 2))
        b.rod(e, (s * x, y, z), (s * (x + size * tilt), y + size, z + size * .15), size * .3, size * .12, tint)

def tail(b, at, to, r0, r1, tint=SKIN, swing=.35):
    t = b.bone("tail", "root", at, (Y, 0, swing, 2)); b.rod(t, at, to, r0, r1, tint)

def deer(variant=""):
    b = Body(.024); trunk_body(b, .27, 1.28, -.5, .52); legs(b, .16, -.36, .42, .88, .05)
    b.bone("neck", "root", (0, 1.12, -.5), (X, .3, .06, 0)); b.rod("neck", (0, 1.08, -.48), (0, 1.6, -.8), .21 if variant else .17, .13 if variant else .1)
    if variant: head(b, (0, 1.6, -.8), .125, .3, .45); ears(b, (.07, 1.8, -.82), .11, .2)
    else: head(b, (0, 1.6, -.8), .105, .17); ears(b, (.07, 1.76, -.84), .17)
    if variant:   # 馬: たてがみと長い尾
        b.chain("neck", [(0, 1.3, -.42), (0, 1.62, -.66), (0, 1.84, -.82)], [.08, .075, .05], ACCENT); tail(b, (0, 1.12, .66), (0, .5, .86), .075, .04, ACCENT)
    else:
        tail(b, (0, 1.12, .66), (0, .96, .8), .06, .035, ACCENT)
        for s in (-1, 1):   # 枝角
            b.chain("head", [(s * .06, 1.78, -.86), (s * .2, 2.02, -.8), (s * .28, 2.22, -.76), (s * .23, 2.42, -.86)], [.03, .027, .024, .02], ACCENT)
            b.rod("head", (s * .2, 2.02, -.8), (s * .17, 2.26, -.98), .024, .02, ACCENT)
    return b

def quad():   # 犬・猫・狐
    b = Body(.024, .04); trunk_body(b, .25, .95, -.42, .42); legs(b, .15, -.3, .34, .6, .055, toes=True, hoof=SKIN)
    b.bone("neck", "root", (0, .8, -.42), (X, .3, .05, 0)); b.rod("neck", (0, .78, -.4), (0, .98, -.58), .19, .15)
    tip = head(b, (0, .98, -.58), .2, .2, .2); ears(b, (.13, 1.2, -.62), .22, .25)
    b.ball("head", (0, tip[1] - .02, tip[2] + .1), (.1, .07, .14), ACCENT)
    t = b.bone("tail", "root", (0, .82, .5), (Y, 0, .6, 2)); b.chain(t, [(0, .82, .5), (0, 1.0, .78), (0, 1.14, .92)], [.07, .1, .05]); b.ball(t, (0, 1.14, .93), .06, ACCENT)
    return b

def sheep():
    b = Body(.026, .06); legs(b, .2, -.3, .32, .5, .05, tint=ACCENT)
    b.ball("root", (0, .82, 0), (.46, .42, .6))
    rng = np.random.default_rng(3)
    for i in range(46):   # もこもこの毛
        a, c = rng.uniform(0, 2 * np.pi), rng.uniform(-.95, .95); q = np.array([np.cos(a) * np.sqrt(1 - c * c) * .44, .84 + np.sin(a) * np.sqrt(1 - c * c) * .4, c * .58])
        if q[1] > .5: b.ball("root", q, rng.uniform(.11, .16), k=.035)
    b.bone("neck", "root", (0, .95, -.5), (X, .3, .05, 0)); b.rod("neck", (0, .92, -.48), (0, 1.02, -.66), .17, .13, ACCENT)
    head(b, (0, 1.02, -.66), .14, .12, .5, cheek=.95, tint=ACCENT); ears(b, (.12, 1.1, -.72), .14, 1.2, ACCENT)
    b.ball("head", (0, 1.2, -.66), (.17, .1, .15)); tail(b, (0, .9, .58), (0, .78, .68), .07, .05)
    return b

def camel():
    b = Body(.028); trunk_body(b, .34, 1.52, -.6, .62); legs(b, .2, -.46, .5, 1.05, .06)
    for z in (-.25, .3): b.ball("root", (0, 1.56, z), (.2, .3, .24), k=.12)
    b.bone("neck", "root", (0, 1.2, -.62), (X, .3, .06, 0)); b.chain("neck", [(0, 1.2, -.6), (0, 1.12, -.98), (0, 1.4, -1.16), (0, 1.76, -1.2)], [.19, .14, .12, .1])
    head(b, (0, 1.76, -1.2), .12, .2, .3); ears(b, (.08, 1.9, -1.2), .1); tail(b, (0, 1.3, .74), (0, .8, .86), .045, .03, ACCENT)
    return b

def giraffe():
    b = Body(.028); trunk_body(b, .3, 1.62, -.44, .46); legs(b, .17, -.32, .36, 1.2, .055)
    b.bone("neck", "root", (0, 1.45, -.4), (X, .3, .05, 0)); b.rod("neck", (0, 1.42, -.38), (0, 2.75, -.95), .2, .095)
    b.chain("neck", [(0, 1.62, -.38), (0, 2.2, -.63), (0, 2.78, -.88)], [.06, .05, .04], ACCENT)   # たてがみ
    head(b, (0, 2.75, -.95), .105, .2, .25); ears(b, (.08, 2.88, -.96), .13, 1.1)
    for s in (-1, 1): b.rod("head", (s * .05, 2.9, -.99), (s * .06, 3.08, -.96), .028, .034, ACCENT)
    tail(b, (0, 1.42, .56), (0, .86, .64), .04, .05, ACCENT)
    return b

def elephant(variant=""):
    b = Body(.04, .09); trunk_body(b, .55, 1.72, -.72, .74, False); legs(b, .33, -.48, .5, .85, .15, toes=True)
    b.bone("neck", "root", (0, 1.35, -.8)); h = b.bone("head", "neck", (0, 1.4, -.9), (X, .6, .04, 2))
    b.ball(h, (0, 1.46, -1.0), (.4, .46, .42)); tail(b, (0, 1.3, .85), (0, .8, .98), .05, .035)
    for s in (-1, 1): b.eye((s * .31, 1.54, -1.24), .045)
    if variant:   # 三本角の竜: えり飾り、くちばし、太い尾
        b.ball(h, (0, 1.62, -.74), (.62, .54, .11), ACCENT); b.rod(h, (0, 1.36, -1.2), (0, 1.14, -1.52), .24, .13); b.ball(h, (0, 1.08, -1.58), (.09, .1, .1), DARK)
        b.rod(h, (0, 1.36, -1.3), (0, 1.62, -1.48), .08, .03, ACCENT)
        for s in (-1, 1): b.rod(h, (s * .2, 1.66, -1.1), (s * .28, 2.02, -1.66), .075, .03, ACCENT)
        b.rod("tail", (0, 1.25, .8), (0, .5, 1.5), .3, .06)
    else:
        b.ball(h, (0, 1.74, -.96), (.3, .24, .3))   # 盛り上がった額
        t1 = b.bone("trunk", h, (0, 1.36, -1.32), (X, 0, .22, 2)); t2 = b.bone("trunk2", t1, (0, .82, -1.56), (X, 1.2, .3, 2))
        b.rod(t1, (0, 1.4, -1.3), (0, .82, -1.56), .19, .115); b.rod(t2, (0, .82, -1.56), (0, .3, -1.46), .115, .07)
        for s, n in ((-1, "L"), (1, "R")):
            e = b.bone("ear_" + n, h, (s * .36, 1.6, -.95), (Y, 0, .3 * s, 2)); b.ball(e, (s * .5, 1.45, -.66), (.07, .46, .36), k=.03)   # 耳は首の横に寝ている
            b.rod(h, (s * .2, 1.2, -1.28), (s * .27, .98, -1.76), .06, .03, ACCENT)   # 牙
    return b

# ---------------------------------------------------------------- そのほか
def hopper():   # ウサギ
    b = Body(.024, .045)
    b.ball("root", (0, .5, .08), (.3, .34, .42)); b.ball("root", (0, .62, -.2), (.24, .27, .26)); b.ball("root", (0, .42, .1), (.2, .2, .3), ACCENT); b.ball("root", (0, .52, .52), .13, ACCENT)
    b.bone("neck", "root", (0, .8, -.3)); h = b.bone("head", "neck", (0, .86, -.34), (X, .6, .06, 2))
    b.ball(h, (0, .95, -.38), (.22, .23, .25)); b.rod(h, (0, .92, -.5), (0, .9, -.62), .13, .09); b.ball(h, (0, .92, -.66), .045, ACCENT)
    for s in (-1, 1): b.eye((s * .17, 1.02, -.5), .05)
    for s, n in ((-1, "L"), (1, "R")):
        e = b.bone("ear_" + n, h, (s * .1, 1.12, -.34), (X, 1 + s, .14, 2)); b.rod(e, (s * .1, 1.12, -.34), (s * .17, 1.74, -.2), .075, .05); b.rod(e, (s * .1, 1.2, -.38), (s * .165, 1.66, -.26), .045, .03, ACCENT)
        f = b.bone("leg_" + n, "root", (s * .22, .36, .2), (X, 0, .55, 0))
        b.ball(f, (s * .24, .33, .2), (.13, .22, .26)); b.rod(f, (s * .25, .07, .26), (s * .25, .06, -.12), .07, .06)
        b.rod("root", (s * .13, .42, -.3), (s * .13, .06, -.38), .065, .05); b.ball("root", (s * .13, .05, -.42), (.06, .05, .08), ACCENT)
    return b

def crane():   # ツル・ニワトリ・小型の恐竜
    b = Body(.02, .04)
    b.ball("root", (0, .92, 0), (.24, .27, .44)); b.rod("root", (0, .96, .36), (0, .86, .72), .13, .04)
    for s, n in ((-1, "L"), (1, "R")):
        b.ball("root", (s * .2, .95, .06), (.07, .2, .38), k=.02)   # たたんだ翼
        up = b.bone("leg_" + n, "root", (s * .12, .72, 0), (X, 0 if s < 0 else np.pi, .5, 0)); low = b.bone("shin_" + n, up, (s * .12, .38, .05), (X, (0 if s < 0 else np.pi) + 1.2, -.8, 1))
        b.rod(up, (s * .12, .74, 0), (s * .12, .38, .05), .07, .035); b.rod(low, (s * .12, .38, .05), (s * .12, .03, 0), .03, .028, DARK)
        for t in (-1, 0, 1): b.rod(low, (s * .12, .03, 0), (s * .12 + t * .07, .025, -.13), .026, .02, DARK)
    b.bone("neck", "root", (0, 1.0, -.3), (X, 0, .08, 0)); b.chain("neck", [(0, 1.0, -.3), (0, 1.3, -.42), (0, 1.52, -.42)], [.12, .075, .07])
    h = b.bone("head", "neck", (0, 1.52, -.42), (X, .6, .06, 2)); b.ball(h, (0, 1.58, -.46), (.12, .12, .15)); b.rod(h, (0, 1.57, -.58), (0, 1.53, -.86), .05, .022, DARK); b.ball(h, (0, 1.7, -.45), (.08, .055, .1), ACCENT)
    for s in (-1, 1): b.eye((s * .1, 1.61, -.52), .028)
    return b

def turtle():
    b = Body(.03, .04)
    b.ball("root", (0, .47, 0), (.55, .4, .68)); b.ball("root", (0, .36, 0), (.6, .1, .74), ACCENT, .02)
    for i in range(7):   # 甲羅の鱗板
        a = i * 2 * np.pi / 6; b.ball("root", (np.sin(a) * .3 if i else 0, .78 if i else .86, np.cos(a) * .36 if i else 0), (.14, .065, .15), ACCENT, .015)
    for name, s, z, ph in (("FL", -1, -.4, 0), ("FR", 1, -.4, np.pi), ("BL", -1, .4, np.pi), ("BR", 1, .4, 0)):
        l = b.bone("leg_" + name, "root", (s * .42, .3, z), (Y, ph, .45 * s, 0)); b.rod(l, (s * .4, .3, z), (s * .6, .1, z * 1.25), .13, .1, ACCENT); b.ball(l, (s * .62, .07, z * 1.3), (.13, .07, .15), ACCENT)
    b.bone("neck", "root", (0, .42, -.6), (X, 0, .1, 2)); b.rod("neck", (0, .42, -.58), (0, .6, -.86), .13, .11, ACCENT)
    h = b.bone("head", "neck", (0, .6, -.86)); b.ball(h, (0, .65, -.94), (.16, .15, .2), ACCENT); b.ball(h, (0, .6, -1.1), (.1, .08, .08), ACCENT)
    for s in (-1, 1): b.eye((s * .13, .7, -1.02), .035)
    tail(b, (0, .36, .66), (0, .22, .96), .08, .025, ACCENT)
    return b

def crab():
    b = Body(.024, .035)
    b.ball("root", (0, .48, 0), (.55, .25, .42)); b.ball("root", (0, .63, .02), (.4, .15, .3), ACCENT)
    for s, n in ((-1, "L"), (1, "R")):
        b.rod("root", (s * .14, .6, -.32), (s * .17, .84, -.4), .032, .03); b.eye((s * .17, .88, -.4), .07, "root")
        c = b.bone("claw_" + n, "root", (s * .42, .48, -.25), (Y, 1 + s, .2 * s, 2)); b.rod(c, (s * .42, .48, -.25), (s * .55, .42, -.6), .075, .07); b.ball(c, (s * .5, .42, -.76), (.14, .1, .2), ACCENT); b.rod(c, (s * .46, .42, -.9), (s * .5, .44, -1.02), .05, .025, ACCENT)
        for i in range(3):
            z = -.12 + i * .18; l = b.bone("leg.%s%d" % (n, i), "root", (s * .42, .43, z), (Y, i * 2.0 + (0 if s > 0 else np.pi), .35, 0))
            b.rod(l, (s * .42, .43, z), (s * .82, .57, z), .055, .045); b.rod(l, (s * .82, .57, z), (s * .98, .02, z), .045, .022, ACCENT)
    return b

def bird():   # 飛ぶ鳥。体の中心が原点
    b = Body(.02, .03)
    b.ball("root", (0, 0, 0), (.17, .16, .42)); b.ball("root", (0, -.06, 0), (.13, .1, .34), ACCENT); b.ball("root", (0, 0, .52), (.15, .034, .24), ACCENT)
    b.bone("neck", "root", (0, .05, -.36)); h = b.bone("head", "neck", (0, .08, -.42), (X, .6, .05, 2))
    b.ball(h, (0, .1, -.45), (.13, .13, .15)); b.rod(h, (0, .08, -.57), (0, .04, -.8), .05, .018, DARK)
    for s in (-1, 1): b.eye((s * .11, .13, -.5), .028)
    for s, n in ((-1, "L"), (1, "R")):
        w = b.bone("wing_" + n, "root", (s * .1, .06, -.05), (Z, 0, .75 * s, 2)); t = b.bone("tip_" + n, w, (s * .78, .06, 0), (Z, -.9, .45 * s, 2))
        b.rod(w, (s * .1, .06, -.14), (s * .78, .06, -.14), .045, .03); b.ball(w, (s * .46, .05, .02), (.42, .034, .22)); b.ball(t, (s * 1.14, .05, .06), (.4, .032, .14), ACCENT); b.rod(t, (s * .78, .06, -.14), (s * 1.5, .05, -.02), .03, .018)
    return b

def jelly():   # 傘と触手。芯は別の面にして光らせる
    b = Body(.026, .05)
    b.ball("root", (0, .05, 0), (.6, .42, .6)); b.ball("root", (0, -.14, 0), (.52, .1, .52), ACCENT); b.eye((0, .04, 0), .27, "root")
    for i in range(8):
        a = i * 2 * np.pi / 8; c, s = np.cos(a), np.sin(a)
        t1 = b.bone("tent%d" % i, "root", (c * .36, -.18, s * .36), ((-s, 0, c), a, .3, 2)); t2 = b.bone("tent%db" % i, t1, (c * .36, -.9, s * .36), ((-s, 0, c), a + 1.2, .4, 2))
        b.rod(t1, (c * .36, -.18, s * .36), (c * .36, -.9, s * .36), .05, .035, ACCENT); b.rod(t2, (c * .36, -.9, s * .36), (c * .4, -1.5, s * .4), .035, .022, ACCENT)
    return b

def swimmer(kind):   # 魚・イルカ・クジラ。体の中心が原点。尾は魚が左右、ほかは上下に振る
    b = Body(.02 if kind != "whale" else .024, .05); up = kind == "fish"; ax = Y if up else X
    deep = {"fish": .28, "dolphin": .2, "whale": .3}[kind]; wide = {"fish": .14, "dolphin": .19, "whale": .28}[kind]
    b.ball("root", (0, 0, -.1), (wide, deep, .7)); b.ball("root", (0, -deep * .45, -.12), (wide * .8, deep * .55, .5), ACCENT)
    s1 = b.bone("spine", "root", (0, 0, .3), (ax, 0, .22, 2)); s2 = b.bone("spine2", s1, (0, 0, .62), (ax, -1.0, .35, 2))
    b.rod(s1, (0, 0, .2), (0, 0, .62), max(wide, deep) * .72, .09); b.rod(s2, (0, 0, .62), (0, 0, .82), .09, .06)
    if up: b.ball(s2, (0, 0, .98), (.028, .34, .17), ACCENT); b.ball("root", (0, deep + .05, .0), (.028, .16, .3), ACCENT)
    else: b.ball(s2, (0, 0, .98), (.42, .034, .15)); b.rod("root", (0, deep * .8, .05), (0, deep + (.2 if kind == "dolphin" else .08), .26), .09, .03)
    if kind == "dolphin": b.ball("root", (0, .03, -.58), (.16, .16, .2)); b.rod("root", (0, -.05, -.7), (0, -.08, -1.06), .085, .045)
    if kind == "whale": b.ball("root", (0, -.02, -.56), (wide * .95, deep * .9, .34))
    for s, n in ((-1, "L"), (1, "R")):
        f = b.bone("fin_" + n, "root", (s * wide * .9, -.1, -.22), (Z, 1 + s, .25 * s, 2)); b.ball(f, (s * (wide + .2), -.14, -.16), (.25 if kind != "whale" else .4, .034, .11), ACCENT if up else SKIN)
        b.eye((s * wide * .8, .04, -.56), .035 if kind != "fish" else .05, "root")
    return b

# ---------------------------------------------------------------- 敵。b.eye() で置いた所が光る
def beast():   # 棘のある黒い狼
    b = Body(.026, .045); trunk_body(b, .3, 1.3, -.55, .6, False); legs(b, .2, -.42, .5, .9, .075, toes=True)
    b.ball("root", (0, 1.2, -.45), (.3, .3, .42))   # 盛り上がった肩
    b.bone("neck", "root", (0, 1.1, -.7), (X, .3, .08, 0)); b.rod("neck", (0, 1.08, -.66), (0, 1.3, -1.1), .26, .2)
    tip = head(b, (0, 1.3, -1.1), .2, .34, .2)
    j = b.bone("jaw", "head", (0, 1.24, -1.24), (X, 0, .16, 2)); b.rod(j, (0, 1.2, -1.24), (0, 1.1, -1.62), .09, .05); b.eye((0, 1.2, -1.5), np.array((.07, .03, .16)), j)
    for s in (-1, 1):
        b.rod("head", (s * .14, 1.5, -1.12), (s * .27, 1.95, -.9), .07, .025, DARK)
        for t in (-1, 1): b.rod(j, (s * .05, 1.13, -1.5 + t * .06), (s * .05, 1.24, -1.52 + t * .06), .028, .02, ACCENT)   # 牙
    for i in range(7): b.rod("root", (0, 1.3 - i * .02, -.5 + i * .2), (0, 1.7 - i * .05, -.36 + i * .22), .065, .025, ACCENT)
    t = b.bone("tail", "root", (0, 1.05, .8), (Y, 0, .45, 2)); b.chain(t, [(0, 1.05, .78), (0, 1.2, 1.3), (0, 1.42, 1.72)], [.11, .07, .03])
    return b

def giant():   # 胸に炉を抱えた岩の巨像。顔はなく、光る裂け目だけ
    b = Body(.034, .02)
    b.box("root", (0, 1.42, 0), (.5, .46, .32)); b.box("root", (0, .86, 0), (.33, .2, .25), ACCENT); b.box("root", (0, 2.1, -.03), (.2, .19, .2))
    b.eye((0, 2.12, -.2), np.array((.17, .04, .1)), "root"); b.eye((0, 1.42, -.3), np.array((.17, .2, .12)), "root")
    rng = np.random.default_rng(5)
    for i in range(14):   # 背や肩に積み重なった岩
        c = (rng.uniform(-.5, .5), rng.uniform(1.0, 1.95), rng.uniform(.12, .4)); b.box("root", c, rng.uniform(.09, .2, 3), ACCENT if i % 2 else SKIN)
    for s, n in ((-1, "L"), (1, "R")):
        b.box("root", (s * .68, 1.8, 0), (.24, .22, .25), ACCENT); b.rod("root", (s * .62, 1.98, 0), (s * .82, 2.4, .05), .13, .04, DARK)
        arm = b.bone("arm_" + n, "root", (s * .76, 1.7, 0), (X, 0 if s > 0 else np.pi, .7, 0)); fore = b.bone("fore_" + n, arm, (s * .78, 1.12, 0), (X, (0 if s > 0 else np.pi) + .6, .5, 1))
        b.box(arm, (s * .78, 1.4, 0), (.15, .28, .16)); b.box(fore, (s * .8, .86, -.04), (.2, .24, .21), ACCENT); b.box(fore, (s * .8, .46, -.08), (.25, .17, .26))
        b.eye((s * .78, 1.12, 0), np.array((.17, .045, .18)), fore)
        leg = b.bone("leg_" + n, "root", (s * .3, .9, 0), (X, np.pi if s > 0 else 0, .45, 0))
        b.box(leg, (s * .3, .46, 0), (.19, .3, .2)); b.box(leg, (s * .3, .1, -.08), (.25, .1, .33), ACCENT)
    return b

def spider():  # 光る紋の大蜘蛛
    b = Body(.03, .04)
    b.ball("root", (0, .85, .6), (.5, .42, .62)); b.ball("root", (0, .72, -.15), (.34, .27, .38), ACCENT); b.ball("root", (0, .7, -.55), .2)
    b.eye((0, 1.24, .55), np.array((.2, .05, .28)), "root"); b.eye((0, 1.16, 1.02), np.array((.1, .04, .1)), "root")
    for s, n in ((-1, "L"), (1, "R")):
        for i in range(3): b.eye((s * (.05 + i * .055), .8 - i * .03, -.7 + i * .04), .04, "root")
        f = b.bone("fang_" + n, "root", (s * .07, .62, -.7), (X, 1 + s, .2, 2)); b.rod(f, (s * .07, .64, -.68), (s * .05, .36, -.84), .05, .025, DARK)
        for i in range(4):
            z = -.4 + i * .28; at = np.array((s * .25, .72, z * .5)); knee = at + (s * .75, .55, z * .7); tip = at + (s * 1.35, -.69, z * 1.7)
            l = b.bone("leg_%s%d" % (n, i), "root", at, (Y, i * 1.7 + (0 if s > 0 else np.pi), .32, 0))
            b.rod(l, at, knee, .08, .06); b.rod(l, knee, tip, .06, .03, ACCENT); b.eye(knee, .065, l)
    return b

def wyrm():    # 夜空を泳ぐ竜
    b = Body(.036, .05); prev = "root"
    for i in range(12):
        t = i / 11; r = .34 * np.sin(np.pi * (.12 + t * .88)) + .06; c = np.array((np.sin(t * 7) * .2, 1.0 + np.sin(t * 5) * .12, -.7 + t * 3.2))
        if i % 3 == 2: prev = b.bone("spine%d" % (i // 3), prev, c - (0, 0, .15), (Y, -i * .5, .16, 2))
        b.ball(prev, c, (r, r * .95, .34)); b.eye(c - (0, r * .88, 0), np.array((r * .5, .05, .2)), prev)
        if i % 2: b.rod(prev, c + (0, r * .8, 0), c + (0, r + .3, .16), .07, .025, ACCENT)
    b.bone("neck", "root", (0, 1.05, -.75), (X, 0, .1, 2)); b.rod("neck", (0, 1.05, -.75), (0, 1.4, -1.25), .25, .19)
    h = b.bone("head", "neck", (0, 1.4, -1.25), (X, 1, .08, 2)); b.ball(h, (0, 1.46, -1.45), (.22, .18, .34)); b.rod(h, (0, 1.42, -1.6), (0, 1.38, -1.95), .15, .09, ACCENT)
    j = b.bone("jaw", h, (0, 1.36, -1.5), (X, 0, .2, 2)); b.rod(j, (0, 1.32, -1.5), (0, 1.24, -1.9), .09, .055); b.eye((0, 1.31, -1.74), np.array((.08, .03, .18)), j)
    for s, n in ((-1, "L"), (1, "R")):
        b.eye((s * .15, 1.56, -1.56), .055, h); b.rod(h, (s * .12, 1.6, -1.35), (s * .3, 1.95, -.95), .065, .025, DARK)
        at = np.array((s * .3, 1.25, -.2)); el = at + (s * 1.0, .35, .1); tip = at + (s * 2.2, .1, .5)
        w = b.bone("wing_" + n, "root", at, (Z, 0, .55 * s, 2)); b.rod(w, at, el, .1, .06); b.rod(w, el, tip, .06, .035)
        for q in range(4): b.ball(w, at + (s * (.45 + q * .5), .2 - q * .03, .45 + q * .1), (.42, .05, .34 + q * .09), ACCENT, .03)   # 翼の膜
    return b

def gazer():   # 宙に浮く一つ目。触手を垂らして漂う
    b = Body(.024, .04)
    b.ball("root", (0, 1.2, 0), (.52, .5, .5)); b.eye((0, 1.2, -.42), np.array((.3, .3, .1)), "root"); b.ball("root", (0, 1.2, -.5), (.07, .2, .06), DARK, .01)
    b.ball("root", (0, 1.5, -.3), (.4, .12, .3), ACCENT); b.ball("root", (0, .93, -.3), (.36, .08, .26), ACCENT)
    for i in range(7): b.rod("root", (np.cos(i * .9) * .3, 1.6, np.sin(i * .9) * .3), (np.cos(i * .9) * .55, 2.0 + .12 * np.sin(i * 2.0), np.sin(i * .9) * .55), .08, .025, ACCENT)
    for i in range(6):
        q = i * 2 * np.pi / 6; c, s = np.cos(q), np.sin(q); at = np.array((c * .3, .8, s * .3)); mid = at + (c * .16, -.5, s * .16); tip = mid + (c * .1, -.55, s * .1)
        t1 = b.bone("tent%d" % i, "root", at, ((-s, 0, c), i * 1.1, .4, 2)); t2 = b.bone("tent%db" % i, t1, mid, ((-s, 0, c), i * 1.1 + 1.2, .5, 2))
        b.rod(t1, at, mid, .085, .055); b.rod(t2, mid, tip, .055, .025, ACCENT); b.eye(mid, .06, t2)
    return b

def crag():    # 岩山が四つ足で歩き出した岩獣。背に峰が並び、裂け目の奥が燃える
    b = Body(.036, .025); rng = np.random.default_rng(11)
    b.box("root", (0, 1.05, 0), (.62, .4, .9)); b.box("root", (0, 1.5, .1), (.45, .25, .6), ACCENT)
    for i in range(18):
        c = (rng.uniform(-.55, .55), rng.uniform(1.35, 1.95), rng.uniform(-.75, .85)); b.box("root", c, rng.uniform(.1, .26, 3), ACCENT if i % 3 == 0 else SKIN)
    for i in range(7):   # 峰
        x, z = rng.uniform(-.4, .4), rng.uniform(-.5, .7); b.rod("root", (x, 1.7, z), (x + rng.uniform(-.15, .15), rng.uniform(2.3, 3.0), z + rng.uniform(-.1, .2)), .2, .03, DARK if i % 2 else SKIN)
    h = b.bone("head", "root", (0, 1.1, -.9), (X, .5, .07, 2)); b.box(h, (0, 1.05, -1.2), (.36, .3, .34)); b.box(h, (0, 1.34, -1.15), (.32, .1, .32), ACCENT)
    j = b.bone("jaw", h, (0, .85, -1.0), (X, 0, .12, 2)); b.box(j, (0, .7, -1.25), (.3, .09, .32), ACCENT); b.eye((0, .84, -1.3), np.array((.26, .05, .3)), j)
    for s in (-1, 1):
        b.eye((s * .2, 1.12, -1.55), np.array((.09, .04, .06)), h); b.rod(h, (s * .3, 1.3, -1.3), (s * .52, 1.6, -1.62), .09, .03, DARK)
        b.eye((s * .64, 1.1, .1), np.array((.06, .07, .6)), "root")   # 脇腹の裂け目
    for name, z, s, ph in (("FL", -.6, -1, 0), ("FR", -.6, 1, np.pi), ("BL", .62, -1, np.pi), ("BR", .62, 1, 0)):
        leg = b.bone("leg_" + name, "root", (s * .55, .9, z), (X, ph, .35, 0))
        b.box(leg, (s * .58, .5, z), (.22, .42, .25)); b.box(leg, (s * .6, .12, z - .05), (.28, .12, .32), ACCENT); b.eye((s * .58, .5, z), np.array((.275, .035, .3)), leg)
    return b

def berg():    # 浮かぶ氷山。尖った峰が上にも下にも伸び、裂け目の奥が光る。まわりを氷のかけらが巡る
    b = Body(.034, .012); rng = np.random.default_rng(3)
    b.ball("root", (0, 1.25, 0), (.8, .26, .85))
    for i in range(12):   # 上の峰。中ほど高く
        a = i * 2.4; rr = .08 + .55 * rng.random(); x, z = np.cos(a) * rr, np.sin(a) * rr + .12
        b.rod("root", (x, 1.25, z), (x * 1.1 + rng.uniform(-.08, .08), 3.1 - rr * 2.3 + rng.uniform(-.15, .15), z * 1.1), .32 - rr * .2, .02, ACCENT if i % 3 == 0 else SKIN)
    for i in range(8):    # 下の氷柱
        a = i * 1.9; rr = .08 + .45 * rng.random(); x, z = np.cos(a) * rr, np.sin(a) * rr
        b.rod("root", (x, 1.2, z), (x * .8, .1 + rr * 1.4, z * .8), .26 - rr * .22, .02, ACCENT if i % 2 else SKIN)
    b.eye((0, 1.72, -.33), np.array((.13, .34, .16)), "root"); b.eye((0, 1.25, 0), np.array((.83, .05, .88)), "root")   # 芯と、棚を一周する光の筋
    for i in range(5):    # 巡るかけら
        a = i * 2 * np.pi / 5 + .4; c = np.array((np.cos(a) * 1.25, 1.5 + .35 * np.sin(i * 2.2), np.sin(a) * 1.25))
        sh = b.bone("shard%d" % i, "root", (0, 1.4, 0), (Y, i * 1.3, .3, 2))
        b.rod(sh, c, c + (0, .5, 0), .13, .015, ACCENT); b.rod(sh, c, c - (0, .38, 0), .13, .015)
    return b

def treant():  # 歩く大樹。顔はなく、幹のうろが光る
    b = Body(.036, .05); rng = np.random.default_rng(8)
    b.rod("root", (0, .75, 0), (0, 1.9, .02), .37, .3); b.ball("root", (0, .85, 0), (.44, .3, .42))
    b.eye((0, 1.45, -.28), np.array((.12, .22, .12)), "root")
    for i in range(6): a = i * 1.1; b.ball("root", (np.cos(a) * .32, .9 + i * .17, np.sin(a) * .32), .11, ACCENT)   # 苔
    cr = b.bone("crown", "root", (0, 1.9, 0), (Z, 0, .05, 2)); b.rod(cr, (0, 1.9, .02), (.06, 2.5, .05), .3, .2)
    for i in range(15):
        a = i * 2.4; r = .2 + .6 * rng.random(); b.ball(cr, (np.cos(a) * r, 2.65 + rng.uniform(-.3, .55), np.sin(a) * r + .05), rng.uniform(.3, .46), ACCENT)
    for s, n in ((-1, "L"), (1, "R")):
        ph = 0 if s > 0 else np.pi
        arm = b.bone("arm_" + n, "root", (s * .3, 1.85, 0), (X, ph, .4, 0)); fore = b.bone("fore_" + n, arm, (s * .88, 1.62, -.05), (X, ph + .6, .4, 1))
        b.rod(arm, (s * .25, 1.85, 0), (s * .88, 1.62, -.05), .18, .12); b.rod(fore, (s * .88, 1.62, -.05), (s * 1.02, .92, -.15), .12, .09)
        b.ball(arm, (s * .66, 1.9, .02), .22, ACCENT); b.rod(arm, (s * .55, 1.8, 0), (s * .7, 2.3, .1), .08, .03)
        for t in range(4): b.rod(fore, (s * 1.02, .92, -.15), (s * (1.02 + (t - 1.5) * .13), .48 + .06 * t, -.22 - .09 * (t % 2)), .05, .015)   # 枝の指
        leg = b.bone("leg_" + n, "root", (s * .2, .8, 0), (X, ph + np.pi, .4, 0)); b.rod(leg, (s * .2, .8, 0), (s * .33, .14, -.02), .23, .17)
        for t in range(5): a = t * 1.3 + s; b.rod(leg, (s * .33, .14, -.02), (s * .33 + np.cos(a) * .45, .03, -.02 + np.sin(a) * .45), .1, .03)   # 根
    return b

def titan():   # 鎧の巨人。顔はなく、兜の奥に一つ目が光る
    b = Body(.034, .05)
    b.ball("root", (0, 1.25, .02), (.34, .26, .25)); b.rod("root", (0, 1.35, .03), (0, 1.95, -.02), .3, .42)
    b.ball("root", (0, 2.0, -.05), (.58, .34, .34)); b.ball("root", (0, 2.05, .2), (.5, .3, .25))
    b.box("root", (0, 1.22, 0), (.36, .09, .27), ACCENT, .02); b.eye((0, 1.95, -.36), np.array((.1, .17, .07)), "root")
    nk = b.bone("neck", "root", (0, 2.25, -.05), (X, .4, .05, 2)); b.rod(nk, (0, 2.2, -.05), (0, 2.42, -.1), .17, .15)
    h = b.bone("head", nk, (0, 2.38, -.08), (Y, 0, .12, 2)); b.ball(h, (0, 2.56, -.12), (.2, .24, .23), ACCENT)
    b.eye((0, 2.54, -.3), np.array((.13, .035, .07)), h); b.rod(h, (0, 2.76, -.25), (0, 2.86, .16), .05, .03, DARK)
    for s, n in ((-1, "L"), (1, "R")):
        ph = 0 if s > 0 else np.pi
        b.rod(h, (s * .17, 2.66, -.1), (s * .38, 3.0, -.02), .06, .02, DARK)
        b.ball("root", (s * .66, 2.13, -.02), (.27, .22, .27), ACCENT); b.rod("root", (s * .7, 2.3, 0), (s * .92, 2.62, .05), .07, .02, DARK)
        arm = b.bone("arm_" + n, "root", (s * .7, 2.05, 0), (X, ph, .5, 0)); fore = b.bone("fore_" + n, arm, (s * .8, 1.42, .02), (X, ph + .6, .45, 1))
        b.rod(arm, (s * .7, 2.02, 0), (s * .8, 1.42, .02), .19, .15); b.rod(fore, (s * .8, 1.42, .02), (s * .84, .85, -.08), .16, .19)
        b.rod(fore, (s * .82, 1.25, 0), (s * .84, .95, -.06), .2, .22, ACCENT); b.ball(fore, (s * .85, .68, -.1), (.2, .22, .2))
        leg = b.bone("leg_" + n, "root", (s * .22, 1.15, 0), (X, ph + np.pi, .45, 0)); shin = b.bone("shin_" + n, leg, (s * .25, .62, -.03), (X, ph + np.pi + 1.2, -.6, 1))
        b.rod(leg, (s * .22, 1.15, 0), (s * .25, .62, -.03), .24, .17); b.rod(shin, (s * .25, .62, -.03), (s * .26, .14, .02), .17, .14)
        b.rod(shin, (s * .25, .5, -.03), (s * .26, .22, 0), .19, .18, ACCENT); b.ball(shin, (s * .27, .1, -.1), (.17, .1, .28), DARK)
    return b

def sentinel():   # 石の番兵。首のない角ばった胴に、地に届く太い腕。胸に三筋の光
    b = Body(.034, .02); rng = np.random.default_rng(11)
    b.box("root", (0, 1.45, 0), (.62, .5, .42)); b.box("root", (0, 2.0, .02), (.44, .16, .34), ACCENT); b.box("root", (0, .85, 0), (.36, .18, .28))
    b.eye((0, 1.5, -.4), np.array((.045, .34, .08)), "root")
    for s in (-1, 1): b.eye((s * .26, 1.62, -.4), np.array((.04, .16, .08)), "root")
    for i in range(10): b.box("root", (rng.uniform(-.6, .6), rng.uniform(1.1, 2.1), rng.uniform(.15, .45)), rng.uniform(.1, .22, 3), ACCENT if i % 2 else SKIN)
    for s, n in ((-1, "L"), (1, "R")):
        ph = 0 if s > 0 else np.pi
        b.box("root", (s * .86, 1.85, 0), (.3, .26, .3), ACCENT)
        arm = b.bone("arm_" + n, "root", (s * .9, 1.75, 0), (X, ph, .55, 0)); fore = b.bone("fore_" + n, arm, (s * .95, 1.05, 0), (X, ph + .6, .4, 1))
        b.box(arm, (s * .93, 1.38, 0), (.17, .3, .18)); b.box(fore, (s * .97, .62, -.05), (.27, .4, .28)); b.box(fore, (s * .97, .2, -.08), (.3, .12, .3), ACCENT)
        b.eye((s * .95, 1.05, 0), np.array((.2, .04, .2)), fore)
        leg = b.bone("leg_" + n, "root", (s * .3, .8, 0), (X, ph + np.pi, .4, 0))
        b.box(leg, (s * .3, .42, 0), (.2, .28, .22)); b.box(leg, (s * .3, .1, -.06), (.27, .1, .34), ACCENT)
    return b

def prism():   # 氷晶の番兵。上下に尖った結晶の胴が立ち、腕も脚も氷の刃。胴を一周する光の帯
    b = Body(.03, .012)
    b.rod("root", (0, 1.5, 0), (0, 2.9, 0), .55, .03); b.rod("root", (0, 1.5, 0), (0, .55, 0), .55, .12)
    for i in range(6): a = i * np.pi / 3 + .3; b.rod("root", (np.cos(a) * .3, 1.6, np.sin(a) * .3), (np.cos(a) * .62, 2.35, np.sin(a) * .62), .2, .02, ACCENT)
    b.eye((0, 1.5, 0), np.array((.58, .045, .58)), "root"); b.eye((0, 1.95, -.33), np.array((.05, .2, .1)), "root")
    for s, n in ((-1, "L"), (1, "R")):
        ph = 0 if s > 0 else np.pi
        arm = b.bone("arm_" + n, "root", (s * .6, 1.75, 0), (X, ph, .6, 0))
        b.rod(arm, (s * .6, 1.75, 0), (s * .95, 1.2, 0), .16, .2, ACCENT); b.rod(arm, (s * .95, 1.2, 0), (s * 1.05, .3, -.1), .22, .02)
        b.rod(arm, (s * .6, 1.8, 0), (s * .95, 2.3, .1), .14, .02)
        leg = b.bone("leg_" + n, "root", (s * .25, .8, 0), (X, ph + np.pi, .4, 0)); b.rod(leg, (s * .25, .85, 0), (s * .32, .02, 0), .2, .04)
    return b

def orb():   # 鋼球の番兵。磨かれた球の胴に短い脚、三本爪の腕。正面に十字の光
    b = Body(.03, .03)
    b.ball("root", (0, 1.25, 0), (.8, .78, .8)); b.ball("root", (0, 1.25, 0), (.84, .12, .84), ACCENT); b.ball("root", (0, 2.0, 0), (.3, .12, .3), DARK)
    b.eye((0, 1.45, -.72), np.array((.04, .26, .08)), "root"); b.eye((0, 1.45, -.72), np.array((.26, .04, .08)), "root")
    for s, n in ((-1, "L"), (1, "R")):
        ph = 0 if s > 0 else np.pi
        b.ball("root", (s * .82, 1.45, 0), .2, DARK)
        arm = b.bone("arm_" + n, "root", (s * .85, 1.45, 0), (X, ph, .6, 0)); b.rod(arm, (s * .88, 1.45, 0), (s * 1.1, .85, -.05), .13, .16); b.ball(arm, (s * 1.1, .8, -.05), .2, ACCENT)
        for t in range(3): a = t * 2.1; b.rod(arm, (s * 1.1, .75, -.05), (s * 1.1 + np.cos(a) * .2, .38, -.05 + np.sin(a) * .2), .07, .02, DARK)
        leg = b.bone("leg_" + n, "root", (s * .32, .6, 0), (X, ph + np.pi, .4, 0)); b.rod(leg, (s * .32, .65, 0), (s * .36, .16, 0), .17, .2); b.ball(leg, (s * .36, .1, -.06), (.24, .1, .3), DARK)
    return b

def colossus():   # 古の巨像。山のような肩と地に届く腕、柱の脚。首はなく、胸を縦に貫く光と、肩の光の筋
    b = Body(.034, .03)
    b.box("root", (0, 1.9, 0), (.75, .55, .45)); b.ball("root", (0, 2.5, .05), (.95, .4, .5)); b.box("root", (0, 1.2, 0), (.42, .22, .32), ACCENT); b.ball("root", (0, 2.85, 0), (.3, .16, .3), ACCENT)
    b.eye((0, 1.95, -.44), np.array((.05, .5, .08)), "root")
    for s, n in ((-1, "L"), (1, "R")):
        ph = 0 if s > 0 else np.pi
        b.ball("root", (s * 1.0, 2.45, 0), (.42, .36, .42), ACCENT); b.eye((s * 1.0, 2.5, -.38), np.array((.26, .04, .08)), "root")
        arm = b.bone("arm_" + n, "root", (s * 1.05, 2.3, 0), (X, ph, .45, 0)); fore = b.bone("fore_" + n, arm, (s * 1.12, 1.4, 0), (X, ph + .6, .4, 1))
        b.rod(arm, (s * 1.05, 2.3, 0), (s * 1.12, 1.4, 0), .26, .22); b.rod(fore, (s * 1.12, 1.4, 0), (s * 1.15, .6, -.08), .24, .34); b.box(fore, (s * 1.15, .32, -.1), (.32, .2, .32), ACCENT)
        b.eye((s * 1.12, 1.4, 0), np.array((.27, .05, .27)), fore)
        leg = b.bone("leg_" + n, "root", (s * .38, 1.1, 0), (X, ph + np.pi, .4, 0)); b.rod(leg, (s * .38, 1.1, 0), (s * .42, .3, 0), .3, .34); b.box(leg, (s * .42, .14, -.05), (.38, .14, .42), ACCENT)
    return b

def duelist(top="mask"):   # 人の姿をした剣の将。長い外套の裾、片手に細身の長剣。頭は人の顔ではない:
    # mask なめらかな仮面に光の筋と二本の角 / cage 光る芯を格子が囲む灯籠 / crown 頭はなく、光の玉を刃の輪が巡る
    b = Body(.02, .03)
    b.rod("root", (0, 1.0, 0), (0, 1.42, -.02), .15, .2); b.ball("root", (0, 1.45, 0), (.27, .1, .13)); b.ball("root", (0, .98, 0), (.17, .1, .12), DARK)
    b.eye((0, 1.28, -.18), np.array((.022, .12, .04)), "root")
    nk = b.bone("neck", "root", (0, 1.52, 0), (X, .4, .05, 2)); b.rod(nk, (0, 1.5, 0), (0, 1.62, -.01), .06)
    h = b.bone("head", nk, (0, 1.62, 0), (Y, 0, .12, 2))
    if top == "mask": b.ball(h, (0, 1.72, -.01), (.1, .125, .115), ACCENT); b.eye((0, 1.73, -.11), np.array((.075, .014, .03)), h)
    elif top == "cage":
        b.ball(h, (0, 1.62, 0), (.13, .025, .13), ACCENT); b.ball(h, (0, 1.98, 0), (.13, .025, .13), ACCENT); b.rod(h, (0, 1.98, 0), (0, 2.1, 0), .03, .008, DARK)
        for i in range(6): a = i * np.pi / 3; b.rod(h, (np.cos(a) * .115, 1.62, np.sin(a) * .115), (np.cos(a) * .115, 1.98, np.sin(a) * .115), .014, .014, DARK)
        b.eye((0, 1.8, 0), np.array((.06, .1, .06)), h)
    else:
        b.eye((0, 1.8, 0), .07, h)
        for i in range(5): a = i * 2 * np.pi / 5 + .3; c = np.array((np.cos(a) * .2, 1.8, np.sin(a) * .2)); b.rod(h, c - (0, .12, 0), c + (0, .2, 0), .035, .006, ACCENT)
    coat = b.bone("coat", "root", (0, .95, .08), (X, 0, .15, 2))
    for i in (-1, 0, 1): b.rod(coat, (i * .1, .98, .1), (i * .2, .35, .28), .07, .02, DARK)
    for s, n in ((-1, "L"), (1, "R")):
        ph = 0 if s > 0 else np.pi
        if top == "mask": b.rod(h, (s * .08, 1.8, 0), (s * .2, 2.0, .22), .03, .008, DARK)
        arm = b.bone("arm_" + n, "root", (s * .27, 1.45, 0), (X, ph, .5, 0)); fore = b.bone("fore_" + n, arm, (s * .3, 1.13, 0), (X, ph + .6, .45, 1))
        b.rod(arm, (s * .27, 1.45, 0), (s * .3, 1.13, 0), .055, .045); b.rod(fore, (s * .3, 1.13, 0), (s * .31, .86, -.04), .045, .04); b.ball(fore, (s * .31, .84, -.05), .05, DARK)
        leg = b.bone("leg_" + n, "root", (s * .1, .95, 0), (X, ph + np.pi, .45, 0)); shin = b.bone("shin_" + n, leg, (s * .11, .5, -.01), (X, ph + np.pi + 1.2, -.6, 1))
        b.rod(leg, (s * .1, .95, 0), (s * .11, .5, -.01), .085, .06); b.rod(shin, (s * .11, .5, -.01), (s * .11, .08, 0), .06, .045); b.ball(shin, (s * .11, .04, -.05), (.05, .04, .11), DARK)
    b.rod("fore_R", (.31, .84, -.05), (.31, .92, -1.3), .022, .006, ACCENT); b.rod("fore_R", (.24, .85, -.12), (.38, .85, -.12), .02, .02, DARK)
    b.eye((.31, .88, -.7), np.array((.012, .012, .55)), "fore_R")
    return b

def shroud():   # 衣をまとった見上げるほどの影。裾へ広がる長い衣、地に届く細い腕と長い指。頭巾の奥は暗く、縦に一筋の光だけがある
    b = Body(.04, .05)
    b.rod("root", (0, 2.9, 0), (0, .5, 0), .42, .95); b.ball("root", (0, 2.95, 0), (.75, .3, .4)); b.eye((0, .9, 0), np.array((.9, .03, .9)), "root")
    for i in range(9): a = i * .7; b.rod("root", (np.cos(a) * .8, .6, np.sin(a) * .8), (np.cos(a) * 1.08, .02, np.sin(a) * 1.08), .2, .04, DARK)   # ほつれた裾
    nk = b.bone("neck", "root", (0, 3.05, 0), (X, .4, .04, 2)); h = b.bone("head", nk, (0, 3.1, 0), (Y, 0, .1, 2))
    b.ball(h, (0, 3.4, -.02), (.36, .42, .4)); b.rod(h, (0, 3.6, .1), (0, 4.0, .5), .2, .03); b.ball(h, (0, 3.38, -.2), (.26, .3, .25), DARK)
    b.eye((0, 3.38, -.43), np.array((.035, .2, .05)), h)
    for s, n in ((-1, "L"), (1, "R")):
        ph = 0 if s > 0 else np.pi
        arm = b.bone("arm_" + n, "root", (s * .75, 2.9, 0), (X, ph, .3, 0)); fore = b.bone("fore_" + n, arm, (s * .95, 1.6, -.1), (X, ph + .6, .3, 1))
        b.rod(arm, (s * .75, 2.9, 0), (s * .95, 1.6, -.1), .13, .1); b.rod(arm, (s * .78, 2.85, 0), (s * .97, 1.9, .08), .22, .3, DARK)   # 垂れた袖
        b.rod(fore, (s * .95, 1.6, -.1), (s * 1.0, .6, -.25), .1, .07, ACCENT)
        for t in range(4): b.rod(fore, (s * 1.0, .6, -.25), (s * (1.0 + (t - 1.5) * .09), .12, -.3 - .05 * (t % 2)), .035, .008, ACCENT)
    return b

PLANS = {"deer": deer, "horse": lambda: deer("horse"), "quad": quad, "sheep": sheep, "camel": camel, "giraffe": giraffe, "elephant": elephant, "tri": lambda: elephant("tri"), "hopper": hopper, "crane": crane, "turtle": turtle,
    "crab": crab, "bird": bird, "jelly": jelly, "fish": lambda: swimmer("fish"), "dolphin": lambda: swimmer("dolphin"), "whale": lambda: swimmer("whale"),
    "beast": beast, "giant": giant, "spider": spider, "wyrm": wyrm, "gazer": gazer, "crag": crag, "berg": berg, "treant": treant, "titan": titan,
    "sentinel": sentinel, "prism": prism, "orb": orb, "colossus": colossus, "duelist": duelist, "duelist2": lambda: duelist("cage"), "duelist3": lambda: duelist("crown"), "shroud": shroud}

moves = json.loads((OUT / "moves.json").read_text()) if (OUT / "moves.json").exists() else {}
for name in sys.argv[2:] or PLANS: moves[name] = write(name, PLANS[name]())
(OUT / "moves.json").write_text(json.dumps(moves, separators=(",", ":"), sort_keys=True))
