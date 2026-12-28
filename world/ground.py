"""地面の質感の型 (world/ground.png) を作る。どの面も継ぎ目なく並ぶ高さの絵で、terrain.gdshader が色と凹凸の両方に使う。
R 芝 (重なり合う葉) / G 小石と土 / B 割れて面の立った岩 / A 落ち葉
作り直す (葉の leaf.png・clump.png も): uv run --with numpy --with scipy --with pillow python world/ground.py"""
import numpy as np
from PIL import Image
from scipy.spatial import cKDTree
from scipy.ndimage import gaussian_filter
N = 512; r = np.random.default_rng(7)
yy, xx = np.mgrid[0:N, 0:N] / N

def norm(a, lo=.5, hi=99.5):
    a0, a1 = np.percentile(a, [lo, hi]); return np.clip((a - a0) / (a1 - a0), 0, 1)
def noise(beta):   # 継ぎ目のない雲模様。beta が大きいほどなだらか
    f = np.hypot(np.fft.fftfreq(N)[:, None], np.fft.fftfreq(N)[None]) * N; f[0, 0] = 1
    return norm(np.fft.ifft2(np.fft.fft2(r.standard_normal((N, N))) / f ** beta).real)
def cells(n, warp=0.0):   # 一番近い点までの距離・二番目との差・その番号・点からのずれ
    p = r.random((n, 2)); big = np.concatenate([p + [i, j] for i in (-1, 0, 1) for j in (-1, 0, 1)])
    w = (np.stack([noise(2), noise(2)], -1) - .5) * warp
    q = np.stack([xx, yy], -1) + w; d, i = cKDTree(big).query(q, k=2)
    return d[..., 0] * n ** .5, (d[..., 1] - d[..., 0]) * n ** .5, i[..., 0] % n, (q - big[i[..., 0]]) * n ** .5

def strokes(n, length, width, bend, leaf=False):   # 細長い葉を下から順に重ねる。葉ごとに高さが違い、付け根は沈む
    h = np.zeros((N, N))
    for k in range(n):
        x, y = r.random(2) * N; a = r.random() * 2 * np.pi; L = length * r.uniform(.6, 1.3); W = width * r.uniform(.7, 1.3); b = r.normal() * bend
        R = int(L) + 4; gx, gy = np.meshgrid(np.arange(-R, R + 1), np.arange(-R, R + 1))
        u = (gx * np.cos(a) + gy * np.sin(a)) / L; v = -gx * np.sin(a) + gy * np.cos(a) + b * L * u * u
        half = W * (np.clip(1 - np.abs(2 * u - 1) ** 2, 0, 1) ** (.8 if leaf else .5))
        m = (u > 0) & (u < 1) & (np.abs(v) < half)
        z = .25 + .5 * k / n + (.12 * u if not leaf else 0) + r.uniform(-.1, .1) - .16 * (np.abs(v) / (half + 1e-6)) ** 2
        if leaf: z -= .08 * (np.abs(v) < .6)   # 葉脈
        iy, ix = (gy + int(y)) % N, (gx + int(x)) % N; h[iy[m], ix[m]] = z[m]
    return h
turf = norm(strokes(9000, 34, 1.7, .25) + .10 * noise(1.5), .2, 99.8)
litter = norm(.35 * strokes(1500, 26, 6.5, .12, True) + .6 * strokes(1100, 30, 8, .15, True) + .05 * noise(1), .2, 99.8)

soil = .22 * noise(1.2) + .10 * noise(.4)
for n, a, keep in [(2600, .16, .5), (700, .34, .32), (170, .62, .22)]:   # 砂利から、こぶし大の石まで
    d, e, i, _ = cells(n, .02); size = r.uniform(.55, 1, n)[i] * (r.random(n) < keep)[i]
    dome = np.sqrt(np.clip(1 - (d / (.52 * size + 1e-6)) ** 2, 0, 1)) * np.clip(e / .12, 0, 1) ** .5 * (size > 0)
    soil = np.maximum(soil, dome * a * size + .12 * (dome > 0) + .05 * noise(.8) * (dome > 0))
soil = norm(soil, .1, 99.9)

rock = .35 * noise(1.7)
for n, a in [(14, .6), (60, .34), (300, .16), (1500, .07)]:   # 傾いた面の寄せ集め。境は細く割れる
    d, e, i, o = cells(n, .10); t = r.normal(size=(n, 2)) * .55; lift = r.random(n)
    rock = rock + a * (lift[i] * .7 + (o * t[i]).sum(-1)) - a * .28 * np.exp(-(e / .05) ** 2)
rock = norm(rock + .05 * noise(.6), .3, 99.7)

out = np.stack([turf, soil, rock, .04 + .96 * litter], -1)
Image.fromarray((out * 255).astype(np.uint8), "RGBA").save(__file__.replace(".py", ".png"), optimize=True)

# 葉むら (world/leaf.png): 2x2 に四通り。不ぞろいに枝分かれした小枝に小さな葉がまばらに付き、すき間から空が抜ける。L 葉ごとの明るさと葉脈 / A 抜き型
M = 512; gy, gx = np.mgrid[0:M, 0:M] / M; sheet = np.zeros((M * 2, M * 2, 2))
for quad in range(4):
    lum = np.zeros((M, M)); al = np.zeros((M, M)); tips = []
    def twig(a, ang, L, w, deep):   # 曲がりながら伸び、途中で枝を分ける
        for k in range(6):
            b = a + L / 6 * np.array([np.cos(ang), np.sin(ang)]); d = b - a; u = np.clip(((gx - a[0]) * d[0] + (gy - a[1]) * d[1]) / (d @ d), 0, 1)
            m = np.hypot(gx - a[0] - u * d[0], gy - a[1] - u * d[1]) < w; lum[m] = .2; al[m] = 1
            if deep or k > 1:
                for s in (-1, 1):
                    if r.random() < .8: tips.append((*b, ang + s * r.uniform(.4, 1.3), r.uniform(.05, .088)))
            if not deep and k in (1, 2, 3, 4): twig(b, ang + (1 if k % 2 else -1) * r.uniform(.5, 1.1), L * r.uniform(.3, .55), w * .6, 1)
            a = b; ang += r.normal() * .16
        tips.append((*a, ang, .08))
    for k in range(3): ang = k * 2.09 + r.uniform(-.5, .5); twig(np.array([.5, .5]) - .06 * np.array([np.cos(ang), np.sin(ang)]), ang, r.uniform(.34, .43), .0035, 0)
    r.shuffle(tips)
    for x, y, a, L in tips:
        if not (.1 < x < .9 and .1 < y < .9): continue
        u = ((gx - x) * np.cos(a) + (gy - y) * np.sin(a)) / L; v = (-(gx - x) * np.sin(a) + (gy - y) * np.cos(a)) / L; f = r.uniform(.12, .27)   # f: 傾いた葉は細く見える
        m = (u > 0) & (u < 1) & (np.abs(v) < f * np.sin(np.pi * np.clip(u, 0, 1) ** .8) ** .9)
        lum[m] = np.clip(r.uniform(.3, .85) + .08 * np.sign(v[m]) + .12 * u[m] - .2 * np.exp(-(v[m] / .025) ** 2), .05, 1); al[m] = 1
    sheet[quad // 2 * M:quad // 2 * M + M, quad % 2 * M:quad % 2 * M + M] = np.stack([lum, al], -1)
Image.fromarray((sheet * 255).astype(np.uint8), "LA").resize((1024, 1024)).save(__file__.replace("ground.py", "leaf.png"), optimize=True)

# 遠くの木の葉むら (world/clump.png): 2x2 に四通り。奥の葉は暗く、手前の葉は明るい。縁はほつれ、ところどころに穴があく。L 明るさ / A 抜き型
M = 256; gy, gx = np.mgrid[0:M, 0:M] / M; sheet = np.zeros((M * 2, M * 2, 2))
for quad in range(4):
    lum = np.zeros((M, M)); al = np.zeros((M, M)); lobes = [(.5 + .21 * np.cos(k * 1.26 + quad) * r.uniform(.6, 1.2), .5 + .21 * np.sin(k * 1.26 + quad) * r.uniform(.6, 1.2), r.uniform(.12, .19)) for k in range(5)] + [(.5, .5, .15)]
    for i in range(560):
        cx, cy, cr = lobes[r.integers(6)]; a, d = r.uniform(0, 2 * np.pi), cr * r.random() ** .5 * r.uniform(.8, 1.15); x, y = cx + d * np.cos(a), cy + d * np.sin(a)
        b = np.arctan2(y - .5, x - .5) + r.normal() * .8; L = r.uniform(.055, .095); u = ((gx - x) * np.cos(b) + (gy - y) * np.sin(b)) / L; v = (-(gx - x) * np.sin(b) + (gy - y) * np.cos(b)) / L
        m = (u > 0) & (u < 1) & (np.abs(v) < r.uniform(.16, .3) * np.sin(np.pi * np.clip(u, 0, 1) ** .8) ** .9)
        lum[m] = np.clip((.12 + .62 * i / 560) * r.uniform(.75, 1.25) + .1 * (cy - y) / cr, .03, 1); al[m] = 1   # 絵の上側が明るい
    sheet[quad // 2 * M:quad // 2 * M + M, quad % 2 * M:quad % 2 * M + M] = np.stack([lum, al], -1)
Image.fromarray((sheet * 255).astype(np.uint8), "LA").save(__file__.replace("ground.py", "clump.png"), optimize=True)
