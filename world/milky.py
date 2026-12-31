"""天の川の帯 (world/milky.png) を作る。見分けられないほど暗い星を、一つずつ撒いて重ねた明るさ。空 (shaders/sky.gdshader) が読む。
横は銀河に沿った向き (まん中が銀河の中心)、縦は面からの隔たり ±WIDE 度。明るさは平方根で入れてある。
作り直す: uv run --with numpy --with pillow python -I world/milky.py"""
import numpy as np
from PIL import Image
W, H, WIDE = 4096, 512, 22.5; r = np.random.default_rng(5)
l = (np.arange(W) + .5) / W * 360 - 180; b = ((np.arange(H) + .5) / H * 2 - 1) * WIDE; L, B = np.meshgrid(l, b)
def noise(cell, sx=1.0):   # 横に継ぎ目のない、なめらかな乱れ。cell は粒の大きさ (度)
    nx = max(int(360 / (cell * sx)), 3); ny = int(2 * WIDE / cell) + 3; g = r.normal(size=(ny, nx))
    x = (L + 180) / 360 * nx; y = (B + WIDE) / cell; i, j = np.floor(x).astype(int), np.floor(y).astype(int); u, v = x - i, y - j; u, v = u * u * (3 - 2 * u), v * v * (3 - 2 * v)
    return (g[j, i % nx] * (1 - u) + g[j, (i + 1) % nx] * u) * (1 - v) + (g[j + 1, i % nx] * (1 - u) + g[j + 1, (i + 1) % nx] * u) * v
def fbm(cell, n, sx=1.0, keep=.55): return sum(noise(cell / 2 ** k, sx) * keep ** k for k in range(n)) / sum(keep ** (2 * k) for k in range(n)) ** .5
heart = np.exp(-(L / 52) ** 2); far = .5 + .5 * np.cos(np.radians(L))
bend = B + fbm(30, 3) * 1.6; thick = 3.6 + 3.2 * heart
stars = np.exp(-np.abs(bend) / thick) * (.26 + .30 * far + .60 * heart) + 1.0 * np.exp(-np.hypot(L / 11, (B + 1) / 7.5) ** 1.5)
stars *= np.exp(fbm(9, 6, 1.6) * .42)   # 星の雲
# ちりの筋: まん中を裂く大きな割れ目と、そこから斜めに延びる枝。境ははっきりさせる
lane = bend - 1.0 + fbm(18, 6, 1.7, .62) * 1.9 - 2.2 * np.sin(np.radians(L * 2.3 + 20)) * heart; cloud = fbm(5, 8, 2.0, .68)
gap = np.clip(.92 + fbm(9, 5, 1.5, .6) * .38, .25, 1.25)   # すじは、所々で細り、途切れる
deep = np.exp(-(lane / ((.55 + .75 * gap) * (1.0 + heart))) ** 2) * gap * (.30 + .85 * np.exp(-(L / 75) ** 2)) + .42 * np.exp(-(bend / 6.5) ** 2)
limb = np.exp(-((B - 3.0 - L * .16 + fbm(12, 6, 1.5, .6) * 1.5) / 1.0) ** 2) * np.exp(-((L - 26) / 26) ** 2)   # 中心から斜めに立ち上がる枝
dust = 1 / (1 + np.exp(-(cloud * 1.15 + (deep + limb * .8) * 3.0 - 2.65) * 2.3)); wisp = np.clip(fbm(3.5, 7, 1.5, .7) - .4, 0, 2) * np.exp(-(bend / 8) ** 2)
thin = np.clip(.85 + fbm(5, 6, 1.4, .65) * .34, .25, 1.1)   # 濃い芯と、星の透ける薄い縁
stars *= np.exp(-dust * 2.8 * thin - wisp * .6)
stars *= np.clip((WIDE - np.abs(B)) / 7, 0, 1) ** 1.5   # 絵の縁では、何もない空へ消える
out = stars * .55   # 溶け合った光
for flux, many in ((.18, 1.4), (.45, .30), (1.0, .075), (2.0, .018), (4.0, .004)): out += flux * r.poisson(stars * many)   # 粒の見える星。明るいほど少ない
out = (out + .22 * (np.roll(out, 1, 1) + np.roll(out, -1, 1)) + .22 * (np.roll(out, 1, 0) + np.roll(out, -1, 0))) / 1.88   # 光のにじみ
Image.fromarray((np.sqrt(np.clip(out / 3.2, 0, 1)) * 255 + .5).astype(np.uint8), "L").save(__file__.replace(".py", ".png"), optimize=True)
