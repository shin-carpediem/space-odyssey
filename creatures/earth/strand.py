"""毛の断面の絵 strand.png を作る (つなぎ目なし)。R=毛一本ずつの高さ (中心ほど高い) G=束の高さ。 python creatures/earth/strand.py   (numpy pillow が必要)"""
from pathlib import Path
import numpy as np
from PIL import Image
N, M = 256, 40; r = np.random.default_rng(2); y, x = np.mgrid[0:N, 0:N] * M / N; best = np.zeros((N, N))
jx, jy, tall = r.random((3, M, M))
for dx in (-1, 0, 1):
    for dy in (-1, 0, 1):
        i, j = np.floor(x).astype(int) + dx, np.floor(y).astype(int) + dy; a, b = i % M, j % M; d = np.hypot(i + .15 + .7 * jx[a, b] - x, j + .15 + .7 * jy[a, b] - y); best = np.maximum(best, (.45 + .55 * tall[a, b]) * np.clip(1.25 - d / .62, 0, 1))
f = np.fft.fftfreq(N) * N; k = np.hypot(*np.meshgrid(f, f)); clump = np.fft.ifft2(np.fft.fft2(r.normal(size=(N, N))) * np.exp(-((k - 7) / 4) ** 2)).real; clump = np.clip(.5 + clump / clump.std() * .22, 0, 1)
Image.fromarray((np.stack([best, clump, best * 0], -1) * 255).astype("u1")).save(Path(__file__).with_name("strand.png"))
