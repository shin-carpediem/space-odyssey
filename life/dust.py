"""大きな土煙の絵 (life/dust.png) を作る。縁が雑音でちぎれ、真ん中が濃い4つの違う形を、横2・縦2に並べたもの。山の巨体の一撃 (life/assault.gd の _haze) が、一枚ごとに一つを選ぶ。
色は明るさのむら (土の色は材質が掛ける)、A は濃さ
作り直す: uv run --with numpy --with pillow python -I life/dust.py"""
import numpy as np
from PIL import Image
W, H = 256, 128; r = np.random.default_rng(5)
def noise(w, h, step):   # なめらかな値の雑音
    g = r.random((h // step + 3, w // step + 3)); y, x = np.mgrid[0:h, 0:w] / step; i, j = y.astype(int), x.astype(int); s = lambda t: t * t * (3 - 2 * t); a, b = s(y - i), s(x - j)
    return (g[i, j] * (1 - b) + g[i, j + 1] * b) * (1 - a) + (g[i + 1, j] * (1 - b) + g[i + 1, j + 1] * b) * a
def fbm(first): return sum(noise(W, H, max(first >> k, 2)) * .5 ** k for k in range(5)) / sum(.5 ** k for k in range(5))
def smooth(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def puff():
    y, x = np.mgrid[0:H, 0:W]; x = (x + .5) / W * 2 - 1; y = (y + .5) / H * 2 - 1
    lump = np.full((H, W), -9.0)   # 大きさの違うかたまりを寄せて、丸一つに見えない輪郭にする
    for _ in range(7): cx, cy, s = r.uniform(-.5, .5), r.uniform(-.25, .4), r.uniform(.3, .55); lump = np.maximum(lump, 1 - np.hypot((x - cx) / s / 1.15, (y - cy) / s / 1.25))
    torn = fbm(48); fine = fbm(16); body = lump + .35 + (torn - .5) * 1.7 + (fine - .5) * .7
    a = smooth(-.25, .95, body) * smooth(1, .62, np.abs(x)) * smooth(1, .6, np.abs(y))
    light = .74 + .5 * (fine - .5) + .5 * (torn - .5) - .14 * y   # 上ほど日を受けて明るい
    return np.stack([light] * 3 + [a * .95], -1)
out = np.concatenate([np.concatenate([puff(), puff()], 1) for _ in range(2)], 0)
Image.fromarray((np.clip(out, 0, 1) * 255 + .5).astype(np.uint8), "RGBA").save(__file__.replace(".py", ".png"), optimize=True)
