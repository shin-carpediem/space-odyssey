"""水晶の劈開面の型 (world/facets.png) を作る。継ぎ目なく並ぶ、まっすぐな縁の多角形の割れ目模様。水晶の星の地面と海 (shaders/gem.gdshaderinc) が読む。
R・G 面の傾き / B 縁までの距離 (0 が縁) / A 面ごとの乱数
作り直す: uv run --with numpy --with pillow python -I world/facets.py"""
import numpy as np
from PIL import Image
FINE = 3; N, K = 512 * FINE, 150; r = np.random.default_rng(11)
p = r.random((K, 2)); w = r.random(K) ** 2 * .012   # 重みを付けて、大きな面と小さなかけらを混ぜる
big = np.concatenate([p + [i, j] for i in (-1, 0, 1) for j in (-1, 0, 1)]); keep = ((big > -.3) & (big < 1.3)).all(1)
at = big[keep]; own = (np.arange(len(big)) % K)[keep]; wt = w[own]
cell = np.zeros((N, N), int); edge = np.zeros((N, N))
for y in range(N):
    q = np.stack([(np.arange(N) + .5) / N, np.full(N, (y + .5) / N)], -1)
    d = ((q[:, None] - at[None]) ** 2).sum(-1) - wt; i = d.argmin(1); m = d[np.arange(N), i]
    gap = (d - m[:, None]) / (2 * np.sqrt(((at[None] - at[i][:, None]) ** 2).sum(-1)) + 1e-9); gap[np.arange(N), i] = 9
    cell[y] = own[i]; edge[y] = gap.min(1)
a = r.random(K) * 2 * np.pi; tilt = r.random(K) ** .7 * .5
out = np.stack([.5 + np.cos(a)[cell] * tilt[cell], .5 + np.sin(a)[cell] * tilt[cell], np.clip(edge * K ** .5 * 2, 0, 1), r.random(K)[cell]], -1)
out = out.reshape(512, FINE, 512, FINE, 4).mean((1, 3))   # 細かく描いてからならす。面の境に階段が出ない
Image.fromarray((out * 255 + .5).astype(np.uint8), "RGBA").save(__file__.replace(".py", ".png"), optimize=True)
