"""生き物の体を彫る。 python make.py <出力先> [体型...]   (numpy scikit-image fast-simplification が必要)
丸みのある部品(球と丸い棒)をなめらかに溶け合わせて一体の形にし、骨と重みを付けて 体型.glb に書き出す。
骨の動かし方は moves.json にまとめる。動物も敵も同じ作り(敵は目の面が光る)。色は付けず、頂点の色に「差し色の所」「黒い所」「奥まって陰になる所」だけを記す(塗るのは shaders/fur.gdshader)。
どの体も、Blender (入っていれば) で奥まった所の陰を焼く。ROUGH にある岩の体は、表面も彫る (shade.py)。
正面は -Z、足元が y=0、大きさ1で背丈およそ1.5m。"""
import json, shutil, struct, subprocess, sys, tempfile
from pathlib import Path
import numpy as np
import fast_simplification
from skimage import measure

OUT = Path(sys.argv[1])
X, Y, Z = (1, 0, 0), (0, 1, 0), (0, 0, 1)
SKIN, ACCENT, DARK = 0, 1, 2
# 動きの型: 0 歩くと往復する, 1 片側にだけ曲がる(ひざ), 2 止まっていても揺れる

class Body:
    def __init__(self, h=.03, k=.05):
        self.h, self.k = h, k; self.bones = {"root": (None, (0, 0, 0))}; self.parts = []; self.eyes = []; self.moves = {}; self.reduce = .6; self.lamps = []; self.tall = None; self.slits = []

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

    def slit(self, c, wide, high, deep): self.slits.append((np.array(c, float), wide, high, deep))   # 正面 (-Z) の面に入った、横長の割れ目。面から deep だけ奥まる

    def form(self, bone, c, e, f, tint=SKIN, k=None):   # 式で決める形。f(点) は表面までの近さ。c±e に収まること
        self.parts.append(("form", np.array(c, float), np.array(e, float), bone, tint, k, f))

    def dist(self, part, p):
        kind, a, r = part[:3]
        if kind == "form": return part[6](p)
        if kind == "ball": return (np.linalg.norm((p - a) / r, axis=1) - 1) * r.min()
        if kind == "box": q = np.abs(p - a) - r; return np.linalg.norm(np.maximum(q, 0), axis=1) + np.minimum(q.max(1), 0) - part[6]
        ab = a[1] - a[0]; t = np.clip(((p - a[0]) @ ab) / (ab @ ab), 0, 1)
        return np.linalg.norm(p - a[0] - t[:, None] * ab, axis=1) - (r[0] + (r[1] - r[0]) * t)

    def field(self, p):
        d = np.full(len(p), 1e9)
        for part in self.parts:
            q = self.dist(part, p); k = part[5] or self.k
            hh = np.clip(.5 + .5 * (d - q) / k, 0, 1); d = d * (1 - hh) + q * hh - k * hh * (1 - hh)   # なめらかに溶け合わせる
        for c, wide, high, deep in self.slits: q = np.abs(p - c); d = np.maximum(d, np.minimum(-np.maximum.reduce([q[:, 1] - high, q[:, 0] - wide, p[:, 2] - c[2]]), d + deep))
        return d

    def mesh(self):
        lo = np.min([(p[1] - p[2]) if p[0] != "rod" else np.minimum(*p[1]) - max(p[2]) for p in self.parts], 0) - self.h * 3
        hi = np.max([(p[1] + p[2]) if p[0] != "rod" else np.maximum(*p[1]) + max(p[2]) for p in self.parts], 0) + self.h * 3
        ax = [np.arange(lo[i], hi[i], self.h) for i in range(3)]
        g = np.stack(np.meshgrid(*ax, indexing="ij"), -1).reshape(-1, 3)
        vol = np.concatenate([self.field(c) for c in np.array_split(g, max(1, len(g) // 200000))]).reshape([len(a) for a in ax])
        v, f, _, _ = measure.marching_cubes(vol, 0, spacing=(self.h,) * 3); v = v + lo
        if self.reduce: v, f = fast_simplification.simplify(v.astype("f4"), f.astype("i4"), self.reduce); v = v.astype(float)   # なめらかな面の余分な頂点を間引く。形は変えずに、データを軽くする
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

ROUGH = {"sentinel": .03, "massif": .05, "dusk": .012, "shroud": .035}   # 岩の体に彫る凹凸の深さ。細い部品のある体や、毛・氷・金属・布の体には彫らない

def write(name, body):
    body.reduce = .8 if name == "shroud" else .35 if name in ROUGH else .6   # 表面を彫る岩の体は、彫るぶんの細かさを残す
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
    shade = np.zeros(len(v))
    if shutil.which("blender"):
        with tempfile.TemporaryDirectory() as tmp:
            np.savez(tmp + "/in.npz", v=v, f=f, lamps=np.array(body.lamps, float).reshape(-1, 4))
            subprocess.run(["blender", "-b", "--python-exit-code", "1", "-P", str(Path(__file__).with_name("shade.py")), "--", tmp + "/in.npz", tmp + "/out.npz", str(ROUGH.get(name, 0))], check=True, capture_output=True)
            d = np.load(tmp + "/out.npz"); shade = d["shade"]; keep = np.zeros(len(v))   # 光る所のまわりは彫らない。くぼむと、光る面がはみ出して太って見える
            for c, r, _ in body.eyes: keep = np.maximum(keep, np.clip(1.5 - np.linalg.norm((v - c) / (np.array(r if np.ndim(r) else (r, r, r)) + .08), axis=1), 0, 1))
            v, n = v * keep[:, None] + d["v"] * (1 - keep[:, None]), n * keep[:, None] + d["n"] * (1 - keep[:, None]); n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
        base = np.percentile(shade, 30); shade = np.clip((shade - base) / (1 - base), 0, 1)   # 開けた面は暗くしない。奥まった所だけ落とす
        if len(body.lamps): tint[:, DARK] = 1 - np.exp(-d["lit"] * .28)   # 黒い所の代わりに、奥の灯りが岩肌に落ちる強さを記す
    rim = np.zeros(len(v))   # 割れ目の縁の岩に、奥の光がにじむ強さ。端へ行くほど弱い
    for c, wide, high, deep in body.slits: q = np.abs(v - c); rim = np.maximum(rim, np.exp(-(np.maximum(q[:, 1] - high, 0) / .022) ** 2) * np.clip(1.1 - (q[:, 0] / wide) ** 2, 0, 1) * (v[:, 2] < c[2]))
    if body.tall: v[:, 1] *= body.tall / v[:, 1].max()
    col = np.concatenate([tint[:, [ACCENT]], tint[:, [DARK]], shade[:, None], 1 - rim[:, None]], 1)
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
        slim = 1.0 if toes else .82   # ひづめの脚は、すねが細く節が目立つ
        b.rod(up, hip, knee, r * (1.7 if back else 1.35), r * .85, tint); b.rod(low, knee, foot, r * .8 * slim, r * .62 * slim, tint)
        b.ball(up, (knee[0], knee[1], knee[2] + (r * .25 if back else -r * .2)), r * (1.12 if back else 1.02), tint)   # ひざと飛節の節
        if not toes: b.ball(low, (s * x, r * 1.75, foot[2]), r * .74, tint)   # 球節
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
    if variant == "bison":   # 肩の盛り上がった野牛。頭は低く、短い角と胸の長い毛
        b = Body(.026); trunk_body(b, .36, 1.3, -.55, .55); legs(b, .2, -.4, .44, .72, .065)
        b.ball("root", (0, 1.34, -.38), (.34, .36, .42)); b.ball("root", (0, 1.0, -.52), (.38, .42, .3), ACCENT, .03)
        b.bone("neck", "root", (0, 1.05, -.6), (X, .3, .05, 0)); b.rod("neck", (0, 1.05, -.6), (0, .92, -.92), .3, .24)
        head(b, (0, .92, -.92), .19, .16, .7); ears(b, (.17, 1.1, -.94), .1, 1.2)
        for s in (-1, 1): b.chain("head", [(s * .15, 1.14, -1.0), (s * .32, 1.2, -1.0), (s * .37, 1.4, -1.04)], [.05, .04, .015], ACCENT)
        b.ball("head", (0, .7, -1.0), (.1, .17, .1), ACCENT); tail(b, (0, 1.1, .7), (0, .6, .8), .035, .03); b.ball("tail", (0, .56, .8), .06, ACCENT)
        return b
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

def quad(v=""):   # 犬・猫・狐。v: bear クマ / lion たてがみの大ネコ / boar イノシシ
    w, top, lx, lt, r = {"bear": (.36, 1.05, .22, .62, .09), "lion": (.26, 1.0, .16, .64, .065), "boar": (.31, .88, .17, .46, .06)}.get(v, (.25, .95, .15, .6, .055))
    at = {"bear": (0, 1.06, -.62), "lion": (0, 1.1, -.6), "boar": (0, .74, -.64)}.get(v, (0, .98, -.58)); hs, sn, dr = {"bear": (.25, .15, .3), "lion": (.21, .13, .25), "boar": (.2, .28, .4)}.get(v, (.2, .2, .2))
    b = Body(.024, .04); trunk_body(b, w, top, -.42, .42); legs(b, lx, -.3, .34, lt, r, toes=v != "boar", hoof=DARK if v == "boar" else SKIN)
    b.bone("neck", "root", (0, top - .17, -.42), (X, .3, .05, 0)); b.rod("neck", (0, top - .17, -.4), at, w * .76, w * .6)
    tip = head(b, at, hs, sn, dr)
    if v in ("bear", "lion"):   # 丸い耳
        for s, n in ((-1, "L"), (1, "R")): e = b.bone("ear_" + n, "head", (s * hs * .7, at[1] + hs * 1.1, at[2] - hs * .3), (Z, 1.0 + s, .12, 2)); b.ball(e, (s * hs * .75, at[1] + hs * 1.15, at[2] - hs * .3), hs * .36)
    else: ears(b, (.13, at[1] + .22, at[2] - .04), .14 if v else .22, .25)
    b.ball("head", (0, tip[1] - .02, tip[2] + .1), (.1, .07, .14), ACCENT)
    t = b.bone("tail", "root", (0, top - .13, .5), (Y, 0, .6, 2))
    if v == "bear": b.ball(t, (0, top - .2, .62), .1); b.ball("root", (0, top - .1, -.3), (.3, .24, .3))
    elif v == "lion":   # たてがみと、先に房のある長い尾
        b.chain(t, [(0, .86, .5), (0, .55, .85), (0, .5, 1.15)], [.05, .04, .035]); b.ball(t, (0, .5, 1.2), .08, ACCENT)
        b.ball("neck", (0, 1.02, -.42), (.33, .38, .24), ACCENT, .03); b.ball("head", (0, at[1] + .12, at[2] + .08), (.3, .32, .14), ACCENT, .03)
    elif v == "boar":   # 背の剛毛と牙
        b.rod(t, (0, .76, .5), (0, .6, .68), .03, .02); b.chain("root", [(0, top + .02, -.5), (0, top + .1, -.1), (0, top + .02, .35)], [.04, .05, .03], ACCENT)
        for s in (-1, 1): b.rod("head", (s * .1, tip[1], tip[2] + .12), (s * .15, tip[1] + .16, tip[2] + .02), .035, .012, ACCENT)
    else: b.chain(t, [(0, .82, .5), (0, 1.0, .78), (0, 1.14, .92)], [.07, .1, .05]); b.ball(t, (0, 1.14, .93), .06, ACCENT)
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

def giraffe(v=""):
    if v == "sauro":   # 首の長い竜。柱の脚、太く長い尾
        b = Body(.036, .06); trunk_body(b, .46, 1.55, -.62, .66, False); legs(b, .28, -.44, .5, .85, .12, toes=True)
        b.bone("neck", "root", (0, 1.4, -.6), (X, .3, .04, 0)); b.chain("neck", [(0, 1.3, -.55), (0, 2.1, -1.2), (0, 2.9, -1.55)], [.3, .17, .12])
        head(b, (0, 2.9, -1.55), .13, .14, .3)
        t = b.bone("tail", "root", (0, 1.25, .7), (Y, 0, .3, 2)); b.chain(t, [(0, 1.25, .7), (0, .8, 1.6), (0, .35, 2.6)], [.33, .16, .04])
        return b
    b = Body(.028); trunk_body(b, .3, 1.62, -.44, .46); legs(b, .17, -.32, .36, 1.2, .055)
    b.bone("neck", "root", (0, 1.45, -.4), (X, .3, .05, 0)); b.rod("neck", (0, 1.42, -.38), (0, 2.75, -.95), .2, .095)
    b.chain("neck", [(0, 1.62, -.38), (0, 2.2, -.63), (0, 2.78, -.88)], [.06, .05, .04], ACCENT)   # たてがみ
    head(b, (0, 2.75, -.95), .105, .2, .25); ears(b, (.08, 2.88, -.96), .13, 1.1)
    for s in (-1, 1): b.rod("head", (s * .05, 2.9, -.99), (s * .06, 3.08, -.96), .028, .034, ACCENT)
    tail(b, (0, 1.42, .56), (0, .86, .64), .04, .05, ACCENT)
    return b

def elephant(variant=""):
    if variant == "stego":   # 背に板が並ぶ竜。頭は低く小さく、尾の先に棘
        b = Body(.032, .06); trunk_body(b, .5, 1.6, -.7, .75, False); legs(b, .3, -.5, .55, .8, .13, toes=True)
        b.bone("neck", "root", (0, 1.0, -.8), (X, .3, .05, 0)); b.rod("neck", (0, 1.05, -.75), (0, .6, -1.35), .3, .15)
        h = b.bone("head", "neck", (0, .6, -1.35), (X, .6, .04, 2)); b.ball(h, (0, .6, -1.45), (.14, .13, .22)); b.ball(h, (0, .55, -1.66), (.07, .06, .06), DARK)
        for s in (-1, 1): b.eye((s * .12, .66, -1.5), .035)
        t = b.bone("tail", "root", (0, 1.2, .85), (Y, 0, .3, 2)); b.chain(t, [(0, 1.2, .8), (0, .8, 1.6), (0, .55, 2.3)], [.34, .18, .05])
        for s in (-1, 1):
            for z in (1.9, 2.15): b.rod(t, (0, .65, z), (s * .4, .95, z + .1), .05, .012, ACCENT)
        for i in range(9):
            z = -.95 + i * .3; hgt = .46 - abs(i - 4) * .07; y = 1.62 - .9 * max(0, abs(z - .1) - .5)
            b.ball("root" if z < .85 else t, (.07 * (-1) ** i, y + hgt * .55, z), (.06, hgt, .17), ACCENT, .015)
        return b
    wool = variant == "mammoth"
    b = Body(.04, .09); trunk_body(b, .55, 1.72, -.72, .74, False); legs(b, .33, -.48, .5, .85, .15, toes=True)
    b.bone("neck", "root", (0, 1.35, -.8)); h = b.bone("head", "neck", (0, 1.4, -.9), (X, .6, .04, 2))
    b.ball(h, (0, 1.46, -1.0), (.4, .46, .42)); tail(b, (0, 1.3, .85), (0, .8, .98), .05, .035)
    for s in (-1, 1): b.eye((s * .31, 1.54, -1.24), .045)
    if variant == "tri":   # 三本角の竜: えり飾り、くちばし、太い尾
        b.ball(h, (0, 1.62, -.74), (.62, .54, .11), ACCENT); b.rod(h, (0, 1.36, -1.2), (0, 1.14, -1.52), .24, .13); b.ball(h, (0, 1.08, -1.58), (.09, .1, .1), DARK)
        b.rod(h, (0, 1.36, -1.3), (0, 1.62, -1.48), .08, .03, ACCENT)
        for s in (-1, 1): b.rod(h, (s * .2, 1.66, -1.1), (s * .28, 2.02, -1.66), .075, .03, ACCENT)
        b.rod("tail", (0, 1.25, .8), (0, .5, 1.5), .3, .06)
    else:
        b.ball(h, (0, 1.9 if wool else 1.74, -.96), (.3, .3 if wool else .24, .3))   # 盛り上がった額
        if wool: b.ball("root", (0, 1.84, -.42), (.42, .3, .4)); b.ball("root", (0, .98, 0), (.6, .36, .86))   # 肩のこぶと、垂れた長い毛
        t1 = b.bone("trunk", h, (0, 1.36, -1.32), (X, 0, .22, 2)); t2 = b.bone("trunk2", t1, (0, .82, -1.56), (X, 1.2, .3, 2))
        b.rod(t1, (0, 1.4, -1.3), (0, .82, -1.56), .19, .115); b.rod(t2, (0, .82, -1.56), (0, .3, -1.46), .115, .07)
        for s, n in ((-1, "L"), (1, "R")):
            e = b.bone("ear_" + n, h, (s * .36, 1.6, -.95), (Y, 0, .3 * s, 2)); b.ball(e, (s * .5, 1.45, -.66), (.07, .46, .36), k=.03)   # 耳は首の横に寝ている
            if wool: b.chain(h, [(s * .2, 1.2, -1.28), (s * .42, .62, -1.7), (s * .34, .5, -2.15), (s * .12, .82, -2.4)], [.075, .07, .055, .02], ACCENT)   # 大きく巻いた牙
            else: b.rod(h, (s * .2, 1.2, -1.28), (s * .27, .98, -1.76), .06, .03, ACCENT)   # 牙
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

def crane(v=""):   # ツル・ニワトリ・小型の恐竜。v: ostrich 首と脚の長い走る鳥 / penguin 立って歩く海鳥
    b = Body(.02, .04)
    if v == "penguin":
        b.ball("root", (0, .62, 0), (.27, .5, .25)); b.ball("root", (0, .56, -.1), (.2, .4, .17), ACCENT); b.rod("root", (0, .25, .15), (0, .1, .3), .1, .04)
        for s, n in ((-1, "L"), (1, "R")):
            f = b.bone("leg_" + n, "root", (s * .12, .14, 0), (X, 0 if s < 0 else np.pi, .35, 0)); b.ball(f, (s * .13, .04, -.1), (.1, .04, .16), DARK)
            w = b.bone("wing_" + n, "root", (s * .25, .85, 0), (Z, 0, .2 * s, 2)); b.ball(w, (s * .3, .55, .02), (.05, .34, .13), k=.02)
            b.eye((s * .13, 1.24, -.1), .028)
        b.bone("neck", "root", (0, 1.0, 0), (X, 0, .05, 0)); h = b.bone("head", "neck", (0, 1.08, 0), (X, .6, .06, 2)); b.ball(h, (0, 1.2, -.02), (.17, .17, .18)); b.rod(h, (0, 1.18, -.16), (0, 1.14, -.38), .05, .02, DARK)
        return b
    o = v == "ostrich"; H = (0, 2.0, -.45) if o else (0, 1.52, -.42)
    b.ball("root", (0, .92, 0), (.3, .3, .44) if o else (.24, .27, .44))
    if o: b.ball("root", (0, 1.05, .5), (.2, .22, .2), ACCENT)
    else: b.rod("root", (0, .96, .36), (0, .86, .72), .13, .04)
    for s, n in ((-1, "L"), (1, "R")):
        b.ball("root", (s * (.26 if o else .2), .95, .06), (.08 if o else .07, .2, .38), ACCENT if o else SKIN, k=.02)   # たたんだ翼
        up = b.bone("leg_" + n, "root", (s * .12, .72, 0), (X, 0 if s < 0 else np.pi, .5, 0)); low = b.bone("shin_" + n, up, (s * .12, .38, .05), (X, (0 if s < 0 else np.pi) + 1.2, -.8, 1))
        b.rod(up, (s * .12, .74, 0), (s * .12, .38, .05), .1 if o else .07, .045 if o else .035); b.rod(low, (s * .12, .38, .05), (s * .12, .03, 0), .04 if o else .03, .034 if o else .028, DARK)
        for t in (-1, 0, 1): b.rod(low, (s * .12, .03, 0), (s * .12 + t * .07, .025, -.13), .026, .02, DARK)
        b.eye((s * (.08 if o else .1), H[1] + .09, H[2] - .1), .028)
    b.bone("neck", "root", (0, 1.0, -.3), (X, 0, .08, 0)); b.chain("neck", [(0, 1.05, -.3), (0, 1.5, -.5), H] if o else [(0, 1.0, -.3), (0, 1.3, -.42), H], [.11, .06, .055] if o else [.12, .075, .07])
    h = b.bone("head", "neck", H, (X, .6, .06, 2))
    if o: b.ball(h, (0, 2.06, -.5), (.1, .09, .13)); b.rod(h, (0, 2.04, -.6), (0, 2.01, -.76), .05, .03, DARK)
    else: b.ball(h, (0, 1.58, -.46), (.12, .12, .15)); b.rod(h, (0, 1.57, -.58), (0, 1.53, -.86), .05, .022, DARK); b.ball(h, (0, 1.7, -.45), (.08, .055, .1), ACCENT)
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

def lizard():   # ワニ・大トカゲ。低く長い体を横に張った脚で運ぶ。長い口と、背から尾へ並ぶ突起
    b = Body(.026, .04)
    b.ball("root", (0, .34, 0), (.34, .24, .75)); b.ball("root", (0, .24, 0), (.28, .12, .66), ACCENT)
    for i in range(9): b.ball("root", (0, .58 - abs(i - 4) * .012, -.56 + i * .14), (.05, .06, .06), ACCENT, .015)
    for name, s, z, ph in (("FL", -1, -.45, 0), ("FR", 1, -.45, np.pi), ("BL", -1, .45, np.pi), ("BR", 1, .45, 0)):
        l = b.bone("leg_" + name, "root", (s * .3, .3, z), (Y, ph, .45 * s, 0)); b.rod(l, (s * .3, .3, z), (s * .56, .12, z * 1.15), .1, .08); b.ball(l, (s * .58, .06, z * 1.15 - .06), (.12, .06, .15))
    b.bone("neck", "root", (0, .36, -.65), (X, 0, .06, 2)); b.rod("neck", (0, .36, -.6), (0, .4, -.95), .2, .17)
    h = b.bone("head", "neck", (0, .4, -.95)); b.ball(h, (0, .42, -1.05), (.19, .14, .2)); b.rod(h, (0, .38, -1.1), (0, .34, -1.62), .13, .075); b.ball(h, (0, .39, -1.64), .04, DARK)
    for s in (-1, 1): b.ball(h, (s * .12, .52, -1.02), .07); b.eye((s * .13, .55, -1.05), .04)
    t = b.bone("tail", "root", (0, .34, .7), (Y, 0, .4, 2)); b.chain(t, [(0, .34, .65), (0, .26, 1.3), (0, .14, 2.0)], [.2, .1, .025])
    for i in range(5): b.ball(t, (0, .5 - i * .06, .8 + i * .2), (.035, .05, .05), ACCENT, .015)
    return b

def spider():   # 八本脚。小さな頭胸と、後ろへふくらんだ腹。脚は高く折れて体を吊る
    b = Body(.024, .035)
    b.ball("root", (0, .62, .45), (.42, .36, .5)); b.ball("root", (0, .52, -.15), (.26, .2, .28)); b.ball("root", (0, .82, .5), (.22, .12, .28), ACCENT)
    for s, n in ((-1, "L"), (1, "R")):
        for i in range(2): b.eye((s * (.07 + .1 * i), .6 + .04 * i, -.4 + .03 * i), .045, "root")
        b.rod("root", (s * .08, .45, -.38), (s * .1, .3, -.5), .04, .02, ACCENT)
        for i in range(4):
            a = -.9 + i * .6; dx, dz = np.cos(a), np.sin(a); l = b.bone("leg.%s%d" % (n, i), "root", (s * .2, .5, -.15), (Y, i * 1.6 + (0 if s > 0 else np.pi), .3, 0))
            knee = (s * (.2 + dx * .7), 1.0, -.15 + dz * .7); b.rod(l, (s * .2, .5, -.15), knee, .05, .04); b.rod(l, knee, (s * (.2 + dx * 1.25), .02, -.15 + dz * 1.25), .04, .018, ACCENT)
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

def bird(v=""):   # 飛ぶ鳥。体の中心が原点。v: bat コウモリ / drake 小さな竜 / moth 蝶
    b = Body(.02, .03); thin = .45 if v == "moth" else 1; hy, hz = (.28, -.8) if v == "drake" else (.08, -.42)
    b.ball("root", (0, 0, 0), (.17 * thin, .16 * thin, .42)); b.ball("root", (0, -.06, 0), (.13 * thin, .1 * thin, .34), ACCENT)
    if not v: b.ball("root", (0, 0, .52), (.15, .034, .24), ACCENT)
    b.bone("neck", "root", (0, .05, -.36)); h = b.bone("head", "neck", (0, hy, hz), (X, .6, .05, 2))
    b.ball(h, (0, hy + .02, hz - .03), np.array((.13, .13, .15)) * (.65 if v == "moth" else 1))
    for s in (-1, 1): b.eye((s * (.07 if v == "moth" else .11), hy + .05, hz - .08), .028)
    if not v: b.rod(h, (0, .08, -.57), (0, .04, -.8), .05, .018, DARK)
    elif v == "bat":   # 短い鼻と、立った大きな耳
        b.rod(h, (0, hy, hz - .12), (0, hy - .02, hz - .22), .06, .04)
        for s in (-1, 1): b.rod(h, (s * .08, hy + .1, hz), (s * .14, hy + .34, hz + .02), .05, .015)
    elif v == "moth":
        for s in (-1, 1): b.rod(h, (s * .03, hy + .06, hz - .08), (s * .16, hy + .2, hz - .4), .014, .012, DARK)
    else:   # 竜: 長い首、角、長い尾、ぶら下げた脚
        b.chain("neck", [(0, .03, -.3), (0, .2, -.62), (0, .3, -.82)], [.11, .07, .065]); b.rod(h, (0, hy, hz - .1), (0, hy - .04, hz - .36), .085, .05)
        t2 = b.bone("tail", "root", (0, 0, .38), (Y, 0, .3, 2)); b.chain(t2, [(0, 0, .35), (0, -.04, .9), (0, -.02, 1.35)], [.11, .05, .03]); b.ball(t2, (0, -.02, 1.42), (.1, .025, .1), ACCENT)
        for s in (-1, 1):
            b.rod(h, (s * .07, hy + .1, hz), (s * .12, hy + .26, hz + .2), .03, .01, ACCENT)
            for z in (-.18, .2): b.rod("root", (s * .1, -.08, z), (s * .12, -.3, z + .08), .05, .03)
    for s, n in ((-1, "L"), (1, "R")):
        w = b.bone("wing_" + n, "root", (s * .1, .06, -.05), (Z, 0, .75 * s, 2))
        if v == "moth": b.ball(w, (s * .5, .05, -.16), (.46, .03, .34)); b.ball(w, (s * .38, .05, .3), (.34, .03, .26), ACCENT); continue
        t = b.bone("tip_" + n, w, (s * .78, .06, 0), (Z, -.9, .45 * s, 2)); k = 1.3 if v else 1
        b.rod(w, (s * .1, .06, -.14), (s * .78, .06, -.14), .045, .03); b.ball(w, (s * .46, .05, .02 + .1 * (k - 1)), (.42, .034, .22 * k), ACCENT if v else SKIN)
        b.ball(t, (s * 1.14, .05, .06 + .1 * (k - 1)), (.4, .032, .14 * k * 1.2), ACCENT); b.rod(t, (s * .78, .06, -.14), (s * 1.5, .05, -.02), .03, .018)
        if v:   # 膜を張る指の骨。後ろの縁が尖って波打つ
            b.rod(w, (s * .3, .06, -.14), (s * .34, .05, .5), .03, .012); b.rod(w, (s * .74, .06, -.14), (s * .72, .05, .56), .03, .012); b.rod(t, (s * .8, .06, -.14), (s * 1.12, .05, .5), .03, .012); b.rod(t, (s * .8, .06, -.14), (s * 1.42, .05, .3), .03, .012)
    return b

def jelly(v=""):   # 傘と触手。芯は別の面にして光らせる。v: octo 丸い頭と太い八本の腕
    b = Body(.026, .05)
    if v == "octo":
        b.ball("root", (0, .35, .1), (.42, .5, .48)); b.ball("root", (0, -.05, -.05), (.36, .24, .36))
        for s in (-1, 1): b.ball("root", (s * .26, .05, -.28), .1); b.eye((s * .3, .06, -.34), .07, "root")
        for i in range(8):
            a = i * 2 * np.pi / 8 + .39; c, s = np.cos(a), np.sin(a)
            t1 = b.bone("tent%d" % i, "root", (c * .26, -.2, s * .26), ((-s, 0, c), a, .3, 2)); t2 = b.bone("tent%db" % i, t1, (c * .6, -.7, s * .6), ((-s, 0, c), a + 1.2, .4, 2))
            b.rod(t1, (c * .26, -.18, s * .26), (c * .6, -.7, s * .6), .1, .07, ACCENT); b.rod(t2, (c * .6, -.7, s * .6), (c * .8, -1.3, s * .8), .07, .02, ACCENT)
        return b
    b.ball("root", (0, .05, 0), (.6, .42, .6)); b.ball("root", (0, -.14, 0), (.52, .1, .52), ACCENT); b.eye((0, .04, 0), .27, "root")
    for i in range(8):
        a = i * 2 * np.pi / 8; c, s = np.cos(a), np.sin(a)
        t1 = b.bone("tent%d" % i, "root", (c * .36, -.18, s * .36), ((-s, 0, c), a, .3, 2)); t2 = b.bone("tent%db" % i, t1, (c * .36, -.9, s * .36), ((-s, 0, c), a + 1.2, .4, 2))
        b.rod(t1, (c * .36, -.18, s * .36), (c * .36, -.9, s * .36), .05, .035, ACCENT); b.rod(t2, (c * .36, -.9, s * .36), (c * .4, -1.5, s * .4), .035, .022, ACCENT)
    return b

def swimmer(kind):   # 魚・イルカ・クジラ。体の中心が原点。尾は魚が左右、ほかは上下に振る
    b = Body(.02 if kind != "whale" else .024, .05); up = kind in ("fish", "shark"); ax = Y if up else X
    deep = {"fish": .28, "dolphin": .2, "whale": .3, "shark": .21}[kind]; wide = {"fish": .14, "dolphin": .19, "whale": .28, "shark": .19}[kind]
    b.ball("root", (0, 0, -.1), (wide, deep, .7)); b.ball("root", (0, -deep * .45, -.12), (wide * .8, deep * .55, .5), ACCENT)
    s1 = b.bone("spine", "root", (0, 0, .3), (ax, 0, .22, 2)); s2 = b.bone("spine2", s1, (0, 0, .62), (ax, -1.0, .35, 2))
    b.rod(s1, (0, 0, .2), (0, 0, .62), max(wide, deep) * .72, .09); b.rod(s2, (0, 0, .62), (0, 0, .82), .09, .06)
    if kind == "shark":   # 上が長い尾びれ、高い背びれ、尖った鼻先
        b.chain(s2, [(0, .44, 1.14), (0, 0, .84), (0, -.24, 1.04)], [.02, .07, .02]); b.rod("root", (0, deep * .7, -.12), (0, deep + .36, .16), .1, .02); b.rod("root", (0, 0, -.6), (0, -.03, -1.0), .15, .05)
    elif up: b.ball(s2, (0, 0, .98), (.028, .34, .17), ACCENT); b.ball("root", (0, deep + .05, .0), (.028, .16, .3), ACCENT)
    else: b.ball(s2, (0, 0, .98), (.42, .034, .15)); b.rod("root", (0, deep * .8, .05), (0, deep + (.2 if kind == "dolphin" else .08), .26), .09, .03)
    if kind == "dolphin": b.ball("root", (0, .03, -.58), (.16, .16, .2)); b.rod("root", (0, -.05, -.7), (0, -.08, -1.06), .085, .045)
    if kind == "whale": b.ball("root", (0, -.02, -.56), (wide * .95, deep * .9, .34))
    for s, n in ((-1, "L"), (1, "R")):
        f = b.bone("fin_" + n, "root", (s * wide * .9, -.1, -.22), (Z, 1 + s, .25 * s, 2)); b.ball(f, (s * (wide + .2), -.14, -.16), (.25 if kind != "whale" else .4, .034, .11), ACCENT if kind == "fish" else SKIN)
        b.eye((s * wide * .8, .04, -.56), .035 if kind != "fish" else .05, "root")
    return b

def titan():   # 鎧の巨人。顔はなく、丸い兜に入った横長の割れ目の奥で、一つ目が光る。首を低い襟が囲む
    b = Body(.034, .05)
    b.ball("root", (0, 1.25, .02), (.34, .26, .25)); b.rod("root", (0, 1.35, .03), (0, 1.95, -.02), .3, .42)
    b.ball("root", (0, 2.0, -.05), (.58, .34, .34)); b.ball("root", (0, 2.05, .2), (.5, .3, .25))
    b.box("root", (0, 1.22, 0), (.36, .09, .27), ACCENT, .02); b.eye((0, 1.95, -.36), np.array((.1, .17, .07)), "root")
    nk = b.bone("neck", "root", (0, 2.25, -.05), (X, .4, .05, 2)); b.rod(nk, (0, 2.2, -.05), (0, 2.42, -.1), .17, .15)
    h = b.bone("head", nk, (0, 2.38, -.08), (Y, 0, .12, 2)); b.ball(h, (0, 2.56, -.12), (.2, .24, .23), ACCENT)
    b.ball(h, (0, 2.67, -.09), (.25, .17, .27), ACCENT, .02)   # 頭にかぶさる、丸い兜の鉢
    b.slit((0, 2.66, -.12), .18, .024, .05); b.eye((0, 2.66, -.09), np.array((.235, .06, .232)), h)   # 兜の、目の高さの細い割れ目。底の全体が光り、頭の面より前へは出ない
    ring(b, "root", (0, 2.27, -.02), .27, .12, 16, .085, ACCENT)   # 首をぐるりと囲む、低い襟
    for s, n in ((-1, "L"), (1, "R")):
        ph = 0 if s > 0 else np.pi
        b.ball("root", (s * .66, 2.15, -.02), (.29, .21, .3), ACCENT); b.ball("root", (s * .76, 1.96, -.02), (.25, .14, .28), DARK, .02)   # 二枚重ねの肩当て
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

def hexa(b, bone, c, r0, r1, h, tint=SKIN, turn=0.0, axis=Y):   # 六角の氷。axis の向きに、下の太さ r0、上の太さ r1、長さの半分 h。端は平らで、縁だけ斜めに落ちる。h が小さければ板
    n = np.array(axis, float); n /= np.linalg.norm(n); u = np.cross(n, Z if abs(n[2]) < .7 else Y); u /= np.linalg.norm(u); v = np.cross(n, u); a = turn + np.arange(6) * np.pi / 3; cut = min(.09, h * .5)
    def f(p):
        q = p - np.array(c); y = q @ n; wide = np.max(np.cos(a)[:, None] * (q @ u) + np.sin(a)[:, None] * (q @ v), 0) - (r0 + (r1 - r0) * np.clip(y / h * .5 + .5, 0, 1))
        return np.maximum(np.maximum(wide, np.abs(y) - h), wide + np.abs(y) - h + cut) * .8
    e = max(r0, r1) * 1.2; b.form(bone, c, e * np.sqrt(np.maximum(1 - n * n, 0)) + h * np.abs(n), f, tint)

def prism():   # 氷晶の番兵。頭の平らな六角の氷柱の胴に、一まわり太い氷の襟と肩。胴を一周する光の帯
    b = Body(.03, .012)
    hexa(b, "root", (0, 1.72, 0), .5, .4, .72); b.rod("root", (0, 1.35, 0), (0, .55, 0), .5, .14)
    hexa(b, "root", (0, 1.98, .1), .6, .52, .17, ACCENT, .3)   # 肩を囲む襟。正面の光は隠さない
    b.eye((0, 1.5, 0), np.array((.58, .045, .58)), "root"); b.eye((0, 1.98, -.45), np.array((.05, .22, .1)), "root")
    for s, n in ((-1, "L"), (1, "R")):
        ph = 0 if s > 0 else np.pi
        arm = b.bone("arm_" + n, "root", (s * .6, 1.75, 0), (X, ph, .6, 0))
        b.rod(arm, (s * .6, 1.75, 0), (s * .95, 1.2, 0), .16, .2, ACCENT); b.rod(arm, (s * .95, 1.2, 0), (s * 1.05, .3, -.1), .22, .02)
        hexa(b, arm, (s * .72, 1.8, 0), .3, .24, .17, ACCENT)   # 平らな氷の肩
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

def massif():   # 山そのもの。主峰のまわりに峰が連なり、尾根が裾へ伸びる。頂は雪。手も足も顔もなく、正面の岩肌に横一筋の裂け目が光るだけ
    b = Body(.06, .16)
    b.rod("root", (0, -.2, 0), (0, 3.6, 0), 2.3, .45); b.rod("root", (0, 3.5, 0), (0, 4.45, 0), .8, .18, ACCENT)
    rng = np.random.default_rng(7)
    for a, d, top in ((.4, 1.5, 3.4), (1.9, 1.7, 2.6), (3.3, 1.4, 3.1), (4.6, 1.9, 2.2), (5.6, 1.6, 2.8), (2.6, 2.3, 1.9), (.1, 2.4, 1.7)):   # まわりの峰。先は丸く、高さを違え、背が主峰へつながる。尖って並ぶと、角に見える。高いものは頂が雪
        x, z = np.sin(a) * d, np.cos(a) * d; lean = rng.uniform(-.2, .2, 2); at = np.array((x + lean[0], top - .4, z + lean[1]))
        b.rod("root", (x, -.2, z), at, 1.25, .45); b.rod("root", at - (0, .45, 0), (at[0] * .4, top - .4, at[2] * .4), .62, .75)
        if top > 2.9: b.ball("root", at + (0, .2, 0), (.36, .24, .36), ACCENT)
    for i in range(9):   # 裾へ伸びる尾根
        a = i * .7 + rng.uniform(-.15, .15); r = rng.uniform(3.0, 3.6)
        b.rod("root", (np.sin(a) * 1.2, 1.9, np.cos(a) * 1.2), (np.sin(a) * r, -.1, np.cos(a) * r), .55, .4)
    b.eye((0, 1.45, -1.9), np.array((.32, .022, .25)), "root")
    for n in "abc": b.bone("spare_" + n, "root", (0, 1, 0))   # 動かない骨。骨が4本より少ないと、体のデータを書き出せない
    return b

def shroud():   # 岩の層が、布を掛けたように垂れて重なる巨体。顔も手足もない。層は頂で折れて垂れ、襞を寄せ、欠けた裾の奥から光がもれる。裾の岩の幕が前後に振れて進む
    b = Body(.034, .012)
    smooth = lambda a, c, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (c - a), 0, 1))
    away = lambda a, d: np.angle(np.exp(1j * (a - d)))
    def bend(p): y = p[:, 1] / 5.5; return p[:, 0] / .87 - .62 * y ** 3 + .34 * np.sin(y * 3.3), p[:, 2] / .87 + .5 * y ** 3 - .22 * np.sin(y * 3.2)   # 芯はまっすぐ立たず、うねって前へのしかかる
    def sheet(bone, top, hem, r0, r1, folds, seed, at=(0, 0), tilt=(0, 0), drop=(), deep=.13, thick=.16, span=None, tint=SKIN, fault=None):
        """一枚の層。top で折れて hem まで垂れる。drop: 裾が長く垂れる所の (向き, 幅, 長さ)。span: (向き, 半分の幅) だけの幕。fault: (高さ, 傾き, ずれ) の断層から下が外へずれる"""
        def parts(p):
            x, z = bend(p); x, z, y = x - at[0], z - at[1], p[:, 1]; a = np.arctan2(x, -z); r = np.hypot(x, z)
            edge = hem + .05 * np.sin(a * 5 + seed) + .05 * np.floor(1.7 * np.sin(a * 7 + seed * 2) + 1.2 * np.sin(a * 17 + seed))   # 段に欠けた裾
            for d, w, l in drop: edge = edge - l * np.exp(-(away(a, d) / w) ** 2)
            u = np.clip((top - y) / (top - hem), 0, 1.6); bed = y + .16 * np.sin(a + seed) + .06 * np.sin(a * 3 + seed * 2) + tilt[0] * x
            wave = a * folds / 2 + seed + .7 * np.sin(a * 2 + seed) + .3 * np.sin(y * 1.9 + seed)
            pleat = np.abs(np.sin(wave)) ** .8 - .6 + .3 * np.abs(np.sin(wave * 1.7 + 1))   # 大小の丸い襞と、鋭い谷
            crack = lambda q, k, s: (q / k + s + .35 * np.floor(2 * np.sin(q / k * .37 + s))) % 1
            R = r0 + (r1 - r0) * u ** .6 + deep * np.minimum(u * 1.5, 1) * pleat + .09 * crack(bed, .58, seed) ** 2 + .035 * crack(bed, .19, seed)   # 厚さの違う地層が、庇のように張り出す
            if fault: slip = y < fault[0] + fault[1] * away(a, span[0] if span else 0); R = R + fault[2] * slip; bed = bed + slip * .3
            q0, q1 = r - R + .1, y - (top + tilt[0] * x + tilt[1] * z) + .1
            solid = np.minimum(np.maximum(q0, q1), 0) + np.hypot(np.maximum(q0, 0), np.maximum(q1, 0)) - .1
            side = np.full(len(p), -9.) if span is None else (np.abs(away(a, span[0] + .14 * np.sin(y * 3 + seed))) - span[1]) * np.maximum(r, .3)
            return solid, y - edge, side
        def f(p):
            solid, over, side = parts(p); t = thick + 3 * smooth(.55, .95, over)   # 奥は詰まっている
            return np.maximum(np.maximum(solid, -(solid + t)), np.maximum(-over, side)) * .62
        b.form(bone, (0, (top + hem) / 2 - .2, 0), (1.75, (top - hem) / 2 + 1.0, 1.75), f, tint)
    b.tall = 5.5272   # 背丈は技の出る高さと名札の高さを決めるので、きっちり合わせる
    top = b.bone("crest", "root", (0, 5.0, 0), (Z, 0, .012, 2)); up = b.bone("fall_a", "root", (0, 4.6, 0), (X, .7, .016, 2)); mid = b.bone("fall_b", "root", (0, 3.6, 0), (Z, 1.5, .02, 2)); low = b.bone("fall_c", "root", (0, 2.6, 0), (X, 2.2, .022, 2))
    def slab(bone, c, e, turn, lean, tint):   # 折れて突き出た岩板。turn は横の向き、lean は傾き
        ct, st, cl, sl = np.cos(turn), np.sin(turn), np.cos(lean), np.sin(lean)
        def f(p):
            x, y, z = (p - c).T; x, z = x * ct + z * st, z * ct - x * st; x, y = x * cl + y * sl, y * cl - x * sl
            chip = .06 * np.floor(1.5 * np.sin(z * 9 + turn * 5) + np.sin(z * 23)) + .04 * np.sin(y * (40 if e[1] < .2 else 6) + turn)
            q = np.abs(np.stack([x + chip, y, z + .05 * np.floor(2 * np.sin(x * 8 + lean))], 1)) - e; return (np.linalg.norm(np.maximum(q, 0), axis=1) + np.minimum(q.max(1), 0) - .015) * .8
        m = np.full(3, float(np.linalg.norm(e))); b.form(bone, c, m, f, tint)
    slab(top, (.3, 5.2, -.3), (.6, .07, .42), .3, -.08, SKIN); slab(top, (.36, 5.12, -.2), (.66, .08, .5), 1.0, .06, ACCENT); slab(top, (.24, 5.31, -.3), (.42, .06, .34), -.25, -.05, ACCENT)   # 頂は、芯の真上にほぼ平らに重なる岩板。端が上へ立つと、ツノに見える
    slab(up, (.75, 4.55, .1), (.45, .07, .38), .2, -.22, ACCENT); slab(mid, (-.72, 3.45, -.05), (.42, .06, .4), -.15, .25, SKIN); slab(low, (.55, 2.65, .2), (.4, .06, .35), -.5, -.2, ACCENT)   # 脇にのぞく板
    b.rod("root", (-.08, .3, 0), (-.2, 2.2, 0), .46, .46)   # 芯。欠けた裾の向こうの景色が透けないように
    for i, (a, w, h, fault, chip) in enumerate(((.1, .5, -.16, (1.05, -.75, .15), ((.5, .3, -1.25),)), (1.4, .56, -.02, None, ()), (2.7, .58, -.12, (.7, .5, .14), ()), (3.95, .55, .75, None, ()), (5.15, .5, -.14, None, ()))):   # 地に触れる幕。一枚ずつ振れて進む。正面の一枚は、角が大きく欠け落ちている
        leg = b.bone("hem_%d" % i, "root", (np.sin(a) * .5, 1.9, -np.cos(a) * .5), (X, i * 4 * np.pi / 5, .1, 0)); sheet(leg, 1.95, h, .6, .92 + .14 * (i % 2), 7, i * 1.7, span=(a, w), tint=ACCENT if i % 2 else SKIN, fault=fault, drop=chip)
    slab("hem_3", (-.68, .36, .74), (.24, .44, .16), -.75, .22, ACCENT)   # 裏の一枚は途中で折れ、落ちた塊が足もとに立てかかる
    sheet(low, 2.45, 1.6, .6, .8, 6, 2.1, (.05, .02), (.12, -.1), ((2.0, .4, .6), (6.05, .5, .62), (4.4, .3, .3)))   # 正面は長く垂らす。裾の欠けが二つ並ぶと、目に見える
    sheet(low, 3.05, 2.3, .68, .92, 7, 5.2, (-.06, .04), (-.2, .05), ((5.0, .4, .7), (.95, .5, .5), (5.75, .3, .28)), tint=ACCENT)
    sheet(mid, 3.75, 3.05, .74, .98, 6, 4.4, (.08, .0), (.2, .1), ((1.2, .42, .95), (3.6, .35, -.42)))   # 裏は大きく欠けて、奥がのぞく
    sheet(up, 4.35, 3.75, .8, 1.06, 7, .8, (-.08, -.04), (-.22, -.06), ((5.4, .4, .8), (2.4, .4, .75)), tint=ACCENT)
    sheet(up, 4.85, 4.35, .86, 1.12, 6, 3.7, (.14, .04), (.24, .1), ((1.7, .45, 1.15), (4.2, .35, .45)))
    sheet(top, 5.2, 4.92, .82, 1.0, 5, 3.0, (-.18, -.1), (-.06, -.05), ((4.9, .4, .6), (.5, .3, .28)), .1, tint=ACCENT)
    # 層の奥の灯り (位置, 強さ)。灯りは点なので、近くの岩だけが照り、離れると闇に沈む。頂の近くに二つ並べると目に見えるので、上は左の小さな一つだけにし、腰をいちばん広く明るく、裾へ散らす
    b.lamps = [(.71, 4.34, -.24, .3), (.22, 2.97, -.47, 1.3), (.47, 2.8, -.28, .4), (.54, 1.48, -.43, .6), (-.78, 1.4, -.48, .2), (.31, .61, -.56, 1), (-.37, .23, -.46, .8),
        (.05, .52, .53, 1), (-.66, 2.55, .21, 1), (.27, 3.49, .51, .25), (.17, 4.54, .52, .5), (-.58, 1.24, .44, .6)]
    return b

# ---------------------------------------------------------------- 星の獣。天体をかたどった宙に浮く巨体。海の上と宇宙にだけ現れる
def ring(b, bone, c, r, tilt, n, thick, tint=SKIN, gap=()):   # 傾いた輪。gap の番号の節は欠ける
    ca, sa = np.cos(tilt), np.sin(tilt); pt = lambda i: np.array(c) + (np.cos(i * 2 * np.pi / n) * r, np.sin(i * 2 * np.pi / n) * r * sa, np.sin(i * 2 * np.pi / n) * r * ca)
    for i in range(n):
        if i not in gap: b.rod(bone, pt(i), pt(i + 1), thick, thick, tint)

def dusk():    # 冥い星の刈り手。ひび割れた暗い星を、欠けた輪が巡る。左右の長い鎌の腕は、肩から下へ垂れる
    b = Body(.04, .03); rng = np.random.default_rng(21); C = (0, 1.9, 0)
    b.ball("root", C, .62); b.eye(C, np.array((.64, .045, .64)), "root"); b.eye((0, 1.9, -.5), np.array((.07, .34, .16)), "root")
    for i in range(9): d = rng.normal(0, 1, 3); q = rng.uniform(.14, .3); b.ball("root", np.array(C) + d / np.linalg.norm(d) * (.66 - q), q, DARK)   # 焼け焦げた跡。こぶにはならない高さに
    ring(b, "root", C, 1.05, .45, 22, .07, ACCENT, gap=(3, 4, 12, 17))
    for i in range(7):
        a = i * .9; x, z = np.cos(a) * .3, np.sin(a) * .3
        b.rod("root", (x, 1.45, z), (x * .5, .25 + .5 * rng.random(), z * .5), .13, .015, DARK if i % 2 else SKIN)
    for s, n in ((-1, "L"), (1, "R")):
        arm = b.bone("arm_" + n, "root", (s * .55, 1.85, 0), (Z, 0 if s > 0 else np.pi, .22, 2))   # 頭より上へは上げない。上げると、ツノに見える
        b.chain(arm, [(s * .45, 1.85, 0), (s * 1.15, 1.88, .1), (s * 1.6, 1.55, 0)], [.2, .14, .1])
        bl = b.bone("blade_" + n, arm, (s * 1.6, 1.55, 0), (Z, 1.2 if s > 0 else 1.2 + np.pi, .3, 2))
        b.chain(bl, [(s * 1.6, 1.55, 0), (s * 1.75, .95, -.25), (s * 1.5, .4, -.6), (s * 1.0, .08, -.85)], [.1, .14, .1, .012], ACCENT)   # 鎌の刃
        b.eye((s * 1.6, 1.55, 0), .11, arm)
    return b

def frost():   # 凍てつく星の嵐。なめらかな氷の星を、流氷の輪が巡り、左右に六角の氷の板を重ねた翼が垂れる。上へは何も伸びない
    b = Body(.04, .014); rng = np.random.default_rng(22); C = np.array((0, 1.9, 0))
    b.ball("root", C, (.6, .56, .6)); b.ball("root", C + (0, .3, .05), (.52, .36, .52), ACCENT); b.eye(C, np.array((.63, .04, .63)), "root"); b.eye((0, 1.86, -.5), np.array((.1, .2, .14)), "root")
    floe = b.bone("floe", "root", C, (Z, 1.0, .06, 2))   # 傾いた流氷の輪
    for i in range(18):
        a = i * np.pi / 9 + rng.uniform(-.06, .06); q = 1.1 + rng.uniform(-.07, .07); e = rng.uniform(.09, .16)
        hexa(b, floe, C + (np.cos(a) * q, .3 * np.sin(a) * q - .06, np.sin(a) * q), e, e, .05, ACCENT if i % 2 else SKIN, a, (0, 1, -.3))
    for i in range(6): a = i * 1.1; b.rod("root", C + (np.cos(a) * .2, -.35, np.sin(a) * .2), C + (np.cos(a) * .12, -1.2 - .5 * rng.random(), np.sin(a) * .12), .14, .012)   # 下の氷柱
    for s, n in ((-1, "L"), (1, "R")):
        w = b.bone("wing_" + n, "root", C + (s * .5, .1, 0), (Z, 0 if s > 0 else np.pi, .16, 2))
        b.rod(w, C + (s * .45, .1, .05), C + (s * 1.45, -.45, .16), .12, .05)
        for i, (x, y, q) in enumerate(((.86, .06, .4), (1.24, -.24, .34), (1.52, -.6, .27), (1.6, -.98, .19))):   # 翼は、六角の大きな氷の板を、肩から外へ、下へ、少しずつ重ねる
            hexa(b, w, C + (s * x, y, .06 + i * .07), q, q, .06, SKIN if i % 2 else ACCENT, np.pi / 6 + s * i * .12, (s * .3, .15, -1))
        b.eye(C + (s * .56, .1, -.05), .1, w)
    return b

def nova():    # 生まれたての星。光る芯を、割れた殻と三重の輪が囲む
    b = Body(.04, .014); rng = np.random.default_rng(23); C = np.array((0, 1.9, 0))
    b.eye(C, .36, "root"); b.ball("root", C, .2)
    for i in range(10):   # 割れて浮いた殻
        d = rng.normal(0, 1, 3); d /= np.linalg.norm(d)
        if d[2] > -.6: b.box("root", C + d * .5, rng.uniform(.1, .2, 3), ACCENT if i % 2 else SKIN)
    for i, (r, t) in enumerate(((.85, .2), (1.1, 1.1), (1.4, -.6))):
        rb = b.bone("ring%d" % i, "root", C, ((X, Z, X)[i], i * 2.1, .35, 2)); ring(b, rb, C, r, t, 26, .055, ACCENT if i != 1 else SKIN)
        for j in range(4): a = j * np.pi / 2 + i; b.eye(C + (np.cos(a) * r, np.sin(a) * r * np.sin(t), np.sin(a) * r * np.cos(t)), .085, rb)
    return b

def abyss():   # 虚ろな星。光を呑む黒い球を、輝く円盤と岩の渦が巡る
    b = Body(.04, .02); rng = np.random.default_rng(24); C = np.array((0, 1.9, 0))
    b.ball("root", C, .5, DARK); b.eye(C, np.array((1.25, .025, 1.25)), "root"); ring(b, "root", C, .56, np.pi / 2, 20, .035, ACCENT)   # 球の縁を回る光の環の土台
    b.eye(C, np.array((.6, .6, .03)), "root")
    for i in range(6):    # 渦の腕。岩が連なって巻き込まれていく
        a0 = i * np.pi / 3; arm = b.bone("arm%d" % i, "root", C, (Y, i * 1.05, .3, 2)); pts = []; rad = []
        for j in range(6): a = a0 + j * .42; r = .7 + j * .2; pts.append(C + (np.cos(a) * r, .1 * np.sin(j + i), np.sin(a) * r)); rad.append(.13 - j * .018)
        b.chain(arm, pts, rad, ACCENT if i % 2 else SKIN)
        for j in (2, 4): b.box(arm, pts[j] + rng.uniform(-.1, .1, 3), rng.uniform(.07, .13, 3))
        b.eye(pts[-1], .07, arm)
    return b

PLANS = {"deer": deer, "horse": lambda: deer("horse"), "quad": quad, "sheep": sheep, "camel": camel, "giraffe": giraffe, "elephant": elephant, "hopper": hopper, "crane": crane, "turtle": turtle,
    "bear": lambda: quad("bear"), "mammoth": lambda: elephant("mammoth"),
    "penguin": lambda: crane("penguin"),
    "lizard": lizard, "spider": spider,
    "crab": crab, "bird": bird, "jelly": jelly, "fish": lambda: swimmer("fish"), "dolphin": lambda: swimmer("dolphin"), "whale": lambda: swimmer("whale"),
    "titan": titan,
    "sentinel": sentinel, "prism": prism, "orb": orb, "shroud": shroud, "massif": massif,
    "dusk": dusk, "frost": frost, "nova": nova, "abyss": abyss}

def build(names, plans):
    moves = json.loads((OUT / "moves.json").read_text()) if (OUT / "moves.json").exists() else {}
    for name in names or plans: moves[name] = write(name, plans[name]())
    (OUT / "moves.json").write_text(json.dumps(moves, separators=(",", ":"), sort_keys=True))
if __name__ == "__main__": build(sys.argv[2:], PLANS)
