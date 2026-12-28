"""アイコンを描く。 uv run --with pillow --with numpy python ui/icon.py   (ui/icon.png に書き出す)
夜空に、輪をまとった星と、魔法の光がひとつ。"""
import numpy as np
from pathlib import Path
from PIL import Image

S = 1024  # 4倍で描いて縮める
y, x = np.mgrid[0:S, 0:S].astype(np.float32) / S * 2 - 1
rng = np.random.default_rng(7)
def over(img, col, a): return img * (1 - a[..., None]) + np.array(col, np.float32) * a[..., None]
def edge(d, w=.006): return np.clip(.5 - d / w, 0, 1)   # 距離 → なめらかな縁

img = np.zeros((S, S, 3), np.float32)
r = np.hypot(x + .25, y - .3)
img += np.array([.05, .04, .13]) + np.array([.22, .1, .34]) * np.exp(-r * 1.6)[..., None] + np.array([.0, .12, .2]) * np.exp(-np.hypot(x - .7, y + .6) * 2.2)[..., None]
for _ in range(70):   # 星
    sx, sy, b = rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(.3, 1)
    img += (np.exp(-((x - sx) ** 2 + (y - sy) ** 2) * 9000) * b)[..., None]

# 輪は傾いた楕円。奥の半分を先に、星の本体をはさんで、手前の半分を後に描く
t = -.42; c, s = np.cos(t), np.sin(t); px, py = x + .06, y - .08
u, v = px * c + py * s, (-px * s + py * c) / .3
rr = np.hypot(u, v); ring = edge(np.abs(rr - .74) - .1) * (.75 + .25 * np.sin(rr * 90))
ring_col = np.stack([.98 - .1 * rr, .78 - .1 * rr, .45 + 0 * rr], -1)
back = ring * (v < 0)
img = img * (1 - back[..., None]) + ring_col * back[..., None] * .8
d = np.hypot(px, py); R = .46; inside = edge(d - R)
nz = np.sqrt(np.clip(1 - (d / R) ** 2, 0, 1)); lit = np.clip((-px * .55 - py * .6) / R + nz * .58, 0, 1) ** .8
band = .5 + .5 * np.sin((py * c - px * s * .3) * 26 + np.sin(px * 9) * .8)
body = (np.array([.1, .5, .62]) * (1 - band[..., None]) + np.array([.28, .72, .7]) * band[..., None]) * (.12 + .95 * lit[..., None]) + np.array([.35, .6, 1.]) * ((1 - nz) ** 3 * lit * .5)[..., None]
img = img * (1 - inside[..., None]) + body * inside[..., None]
img += np.array([.3, .6, 1.]) * (np.exp(-np.clip(d - R, 0, 9) * 14) * (1 - inside) * .35)[..., None]   # 大気のにじみ
front = ring * (v >= 0)
img = img * (1 - front[..., None]) + ring_col * front[..., None]

# 魔法の光: 四方へ伸びる光条
gx, gy = x - .52, y + .52; g = np.hypot(gx, gy)
ray = np.exp(-np.abs(gx) * 55) * np.exp(-np.abs(gy) * 5.5) + np.exp(-np.abs(gy) * 55) * np.exp(-np.abs(gx) * 5.5)
img += np.array([1., .92, .75]) * (ray * 1.3 + np.exp(-g * 22) * 1.6 + np.exp(-g * 5) * .25)[..., None]

# 角の丸い四角に切り抜く
q = np.maximum(np.abs(x), np.abs(y)); k = .78; corner = np.hypot(np.clip(np.abs(x) - k, 0, 9), np.clip(np.abs(y) - k, 0, 9))
alpha = edge(np.where((np.abs(x) > k) & (np.abs(y) > k), corner - (1 - k) + .02, q - .98))
out = np.dstack([np.clip(img, 0, 1) ** (1 / 1.0), alpha])
Image.fromarray((out * 255).astype(np.uint8), "RGBA").resize((256, 256), Image.LANCZOS).save(Path(__file__).with_name("icon.png"))
