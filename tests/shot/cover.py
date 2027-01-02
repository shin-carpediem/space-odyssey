# 撮った絵 (tests/shot/cover.gd) を、読み込みの画面で使う軽い絵にする。黒い地と白い地で撮った二枚の差から、透ける所を求める
# 使い方: uv run -q --with pillow --with numpy python tests/shot/cover.py 撮った絵の前置き 景色の絵 出す前置き 幅
import json, re, sys
import numpy as np
from PIL import Image, ImageEnhance, ImageFilter
src, view, out, wide = sys.argv[1], sys.argv[2], sys.argv[3], int(sys.argv[4])

def clear(name):
    k, w = (np.asarray(Image.open(f"{src}_{name}_{b}.png").convert("RGB")).astype(float) / 255 for b in "黒白")
    a = np.clip(1 - (w - k).mean(2), 0, 1); a[a < .02] = 0
    rgb = np.where(a[..., None] > 0, k / np.maximum(a[..., None], .02), 0)
    return Image.fromarray((np.dstack([np.clip(rgb, 0, 1), a]) * 255).astype("uint8"), "RGBA")

def save(im, name, q, part=1.0):
    w = round(wide * part); im = im.resize((w, round(w * im.height / im.width)), Image.LANCZOS)
    im.save(f"{out}-{name}.webp", quality=q, method=6, alpha_quality=50); return im

far = Image.open(view).convert("RGB"); far = ImageEnhance.Color(ImageEnhance.Contrast(far).enhance(1.22)).enhance(1.12)   # 遠くのかすみを少し払う
save(far, "view", 52)
wall = Image.open(f"{src}_wall.png").convert("RGB"); cut = int(wall.width * .3); wall.paste((20, 20, 24), (0, 0, cut, wall.height))   # 左は、残る岩に隠れる
save(wall, "wall", 38, .88)
save(clear("edge"), "edge", 40, .88)
leaf = clear("leaf"); dark = Image.new("RGBA", leaf.size, (0, 0, 0, 0))   # 岩に落ちる影
dark.putalpha(leaf.getchannel("A").filter(ImageFilter.GaussianBlur(leaf.width / 260)).point(lambda v: int(v * .7)))
shade = Image.new("RGBA", leaf.size, (0, 0, 0, 0)); shade.paste(dark, (-leaf.width // 300, leaf.width // 200)); edge = clear("edge").getchannel("A")
shade.putalpha(Image.fromarray(np.minimum(np.asarray(shade.getchannel("A")), np.asarray(edge))))   # 影は岩の上だけ
save(Image.alpha_composite(shade, leaf), "leaf", 45, .88)
def slim(q, far=.0016):   # 見えない細かさの点を省く
    if len(q) < 3: return q
    (ax, ay), (bx, by) = q[0], q[-1]; l = max(((bx - ax) ** 2 + (by - ay) ** 2) ** .5, 1e-9)
    d = [abs((bx - ax) * (y - ay) - (by - ay) * (x - ax)) / l if l > 1e-6 else ((x - ax) ** 2 + (y - ay) ** 2) ** .5 for x, y in q]; i = max(range(len(q)), key=d.__getitem__)
    return slim(q[:i + 1], far)[:-1] + slim(q[i:], far) if d[i] > far else [q[0], q[-1]]
rows = re.search(r"SHARDS (.*?) ?秒?$", open(f"{src}.log").read(), re.M).group(1)
o = json.loads(rows); seen = lambda s: max(p[0] for p in s) > 0 and min(p[0] for p in s) < 1 and max(p[1] for p in s) > 0 and min(p[1] for p in s) < 1
json.dump({"crack": slim(o["crack"]), "stones": [(lambda h: slim(s[:h + 1])[:-1] + slim(s[h:] + s[:1])[:-1])(len(s) // 2) for s in o["stones"] if seen(s)]}, open(f"{out}-shards.json", "w"), separators=(",", ":"))
