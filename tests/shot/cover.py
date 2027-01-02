# 撮った絵 (tests/shot/cover.gd) を、読み込みの画面とアイコンで使う軽い絵にする。黒い地と白い地で撮った二枚の差から、透ける所を求める
# 使い方: uv run -q --with pillow --with numpy python tests/shot/cover.py 画面 岩の絵の前置き 景色の絵 出す前置き 幅
#         uv run -q --with pillow --with numpy python tests/shot/cover.py アイコン 岩の絵の前置き 景色の絵 出す前置き
import json, re, sys
import numpy as np
from PIL import Image, ImageChops, ImageEnhance, ImageFilter
kind, src, view, out = sys.argv[1:5]

def rgba(rgb, a): return Image.fromarray((np.dstack([np.clip(rgb, 0, 1), a]) * 255).astype("uint8"), "RGBA")
def clear(name):
    k, w = (np.asarray(Image.open(f"{src}_{name}_{b}.png").convert("RGB")).astype(float) / 255 for b in "黒白")
    a = np.clip(1 - (w - k).mean(2), 0, 1); a[a < .02] = 0
    return rgba(np.where(a[..., None] > 0, k / np.maximum(a[..., None], .02), 0), a)
def shadow(a, blur, strong, dx, dy):   # a の形の影
    m = Image.new("L", a.size, 0); m.paste(a.filter(ImageFilter.GaussianBlur(blur)), (dx, dy)); o = Image.new("RGBA", a.size, (0, 0, 0, 255)); o.putalpha(m.point(lambda v: int(v * strong))); return o
def scene(contrast, colour):   # 景色に、右奥の低い日の暖かさを重ねる
    im = ImageEnhance.Color(ImageEnhance.Contrast(Image.open(view).convert("RGB")).enhance(contrast)).enhance(colour); w, h = im.size
    y, x = np.mgrid[0:h, 0:w]; d = np.hypot((x / w - 1.02) * 1.0, (y / h - .30) * 1.1); k = np.clip(1 - d / .8, 0, 1)[..., None] ** 1.6 * .44; a = np.asarray(im).astype(float) / 255
    a = a * (1 - .42 * np.clip((y / h - .6) / .4, 0, 1)[..., None])   # 手前の森は濃く
    return Image.fromarray((np.clip(1 - (1 - a) * (1 - np.array([1.0, .72, .40]) * k), 0, 1) * 255).astype("uint8"))

if kind == "画面":
    wide = int(sys.argv[5])
    def save(im, name, q, part=1.0):
        w = round(wide * part); im.resize((w, round(w * im.height / im.width)), Image.LANCZOS).save(f"{out}-{name}.webp", quality=q, method=6, alpha_quality=45)
    save(scene(1.24, 1.14), "view", 52)
    wall = Image.open(f"{src}_wall.png").convert("RGB"); wall.paste((20, 20, 24), (0, 0, int(wall.width * .2), wall.height)); save(wall, "wall", 38, .88)   # 左の端は、残る岩に隠れる
    edge, leaf = clear("edge"), clear("leaf"); save(edge, "edge", 40, .88)
    g = np.asarray(Image.open(f"{src}_glow.png").convert("RGB")).astype(float) / 255; a = np.clip((g.max(2) - .05) * 1.35, 0, 1); hue = np.array([.93, .50, .18]) + (np.array([1, .96, .82]) - np.array([.93, .50, .18])) * (a[..., None] ** 2); save(rgba(hue, a), "glow", 30, .5 if leaf.width > leaf.height else .36)   # 色は明るさから決める。暗い所の色のざらつきが、重さになるので
    w = leaf.width; dark = shadow(leaf.getchannel("A"), w / 260, .7, -w // 300, w // 200); dark.putalpha(ImageChops.darker(dark.getchannel("A"), edge.getchannel("A")))   # 影は岩の上だけ
    save(Image.alpha_composite(dark, leaf), "leaf", 40, .88 if leaf.width > leaf.height else .8)
    def slim(q, far=.0016):   # 見えない細かさの点を省く
        if len(q) < 3: return q
        (ax, ay), (bx, by) = q[0], q[-1]; l = max(((bx - ax) ** 2 + (by - ay) ** 2) ** .5, 1e-9)
        d = [abs((bx - ax) * (y - ay) - (by - ay) * (x - ax)) / l if l > 1e-6 else ((x - ax) ** 2 + (y - ay) ** 2) ** .5 for x, y in q]; i = max(range(len(q)), key=d.__getitem__)
        return slim(q[:i + 1], far)[:-1] + slim(q[i:], far) if d[i] > far else [q[0], q[-1]]
    o = json.loads(re.search(r"SHARDS " + src.rsplit("_", 1)[1] + " (.*)$", open(f"{src.rsplit('_', 1)[0]}.log").read(), re.M).group(1)); seen = lambda s: all(max(p[i] for p in s) > 0 and min(p[i] for p in s) < 1 for i in (0, 1))
    json.dump({"crack": slim(o["crack"]), "stones": [(lambda h: slim(s[:h + 1])[:-1] + slim(s[h:] + s[:1])[:-1])(len(s) // 2) for s in o["stones"] if seen(s)]}, open(f"{out}-shards.json", "w"), separators=(",", ":"))
else:
    N = 1024; fit = lambda im: im.resize((N, N), Image.LANCZOS); edge, leaf = fit(clear("edge")), fit(clear("leaf")); solid = edge.getchannel("A")
    def make(small):   # small: 180 以下。暗い岩、斜めの明るい境、白い滝の三つだけにする
        im = fit(scene(1.3, 1.25))
        if small:
            y = np.clip((np.arange(N) / N - .6) / .4, 0, 1)[:, None, None]; a = np.asarray(im.filter(ImageFilter.GaussianBlur(20))).astype(float); g = np.clip((np.arange(N) / N - .62) / .12, 0, 1)[:, None, None]; a = a * (1 - g) + (np.array([58, 100, 56]) * (1 - y) + np.array([14, 36, 22]) * y) * g
            fine = np.asarray(im).astype(float); white = np.clip((fine.min(2) - 190) / 40, 0, 1) * (1 - g[..., 0]); top = (fine.min(2)[int(N * .2):int(N * .6)] > 225).mean(0); mid = int(np.average(np.arange(N), weights=top ** 3)); white[:, :mid - 34] = 0; white[:, mid + 34:] = 0; white = np.asarray(Image.fromarray((white * 255).astype("uint8")).filter(ImageFilter.MaxFilter(27)).filter(ImageFilter.GaussianBlur(5))).astype(float)[..., None] / 255   # 滝の筋だけを太らせる
            im = Image.fromarray(np.clip(a * np.where((a[..., 2] > a[..., 0] + 14)[..., None], 1, .66) * (1 - white) + 255 * white, 0, 255).astype("uint8"))
        rim = ImageChops.subtract(solid, solid.filter(ImageFilter.GaussianBlur(44 if small else 26)).point(lambda v: max(0, min(255, int((v - 150) * 4)))))   # 岩の、境に近い所
        rim = ImageChops.darker(rim, solid); o = im.convert("RGBA"); o = Image.alpha_composite(o, shadow(solid, 24, .35, 12, 8)); rock = ImageEnhance.Brightness(edge).enhance(.5 if small else .8); rock.putalpha(solid); o = Image.alpha_composite(o, rock)
        lit = Image.new("RGBA", (N, N), (255, 196, 112, 255)); lit.putalpha(rim.filter(ImageFilter.GaussianBlur(3)).point(lambda v: int(v * (1 if small else .55)))); o = Image.alpha_composite(o, lit)
        return o.convert("RGB") if small else Image.alpha_composite(Image.alpha_composite(o, shadow(leaf.getchannel("A"), 12, .75, -8, 12)), leaf).convert("RGB")
    for n in (512, 180, 32): make(n <= 180).resize((n, n), Image.LANCZOS).save(f"{out}-{n}.png")
