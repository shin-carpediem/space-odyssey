"""巨木の針葉 (world/needle.png): 2x2 に四通り。左の付け根から右の先へ伸びる小枝に、脇枝が互い違いに出て、短い針葉が両側へ二列に並ぶ。
遠くの房 (world/needles.png) は、その枝を扇に重ねた濃い絵。同じ濃さを、少ない枚数の板で描ける。L 葉ごとの明るさ / A 抜き型
作り直す: uv run --with numpy --with pillow python world/needle.py"""
import numpy as np
from PIL import Image, ImageDraw
M = 512; S = 3; r = np.random.default_rng(11); sheet = Image.new("LA", (M * 2, M * 2))
for quad in range(4):
    im = Image.new("LA", (M * S, M * S)); d = ImageDraw.Draw(im); z = M * S
    def shoot(x, y, a, L, tone, side):   # 一本の枝と、その両側の針葉。side なら脇枝も出す
        n = int(L / .0085); p = np.array([x, y]); bend = float(np.clip(r.normal(), -1, 1)) * .0045
        kids = []
        for i in range(n):
            k = i / n; u = np.array([np.cos(a), np.sin(a)]); q = p + u * L / n
            d.line([*(p * z), *(q * z)], fill=(int(255 * (.16 if side else .3)), 255), width=max(2, int(z * (.0085 if side else .0045) * (1 - .6 * k))))
            for s in (-1, 1):
                if r.random() < .05: continue
                l = (.036 if not side else .026) * r.uniform(.75, 1.15) * (np.sin(np.pi * min(k * 1.0 + .12, 1) ** .8) ** .5 + .15); b = a + s * r.uniform(.85, 1.15); v = np.array([np.cos(b), np.sin(b)]); w = np.array([-v[1], v[0]]) * .0032
                c = int(255 * np.clip(tone * r.uniform(.75, 1.25) * (.7 + .45 * k) + (.08 if s > 0 else 0), .08, 1))
                d.polygon([tuple(t * z) for t in (p - w * .6, p + v * l * .5 - w, p + v * l, p + v * l * .5 + w, p + w * .6)], fill=(c, 255))
            if side and k > .07 and i % 5 == 0: kids.append((q.copy(), a + (1 if len(kids) % 2 else -1) * r.uniform(.75, 1.0), .40 * (1 - k) ** .75 * r.uniform(.75, 1.1) + .04, .45 + .3 * r.random()))
            p = q; a += bend
        for q, b, l, t in kids: shoot(*q, b, l, t, False)
    shoot(.03, .5 + r.uniform(-.04, .04), r.uniform(-.08, .08), .9, .6, True)
    px = np.asarray(im.resize((M, M), Image.LANCZOS)).copy(); px[[0, 1, -1, -2]] = 0; px[:, [0, 1, -1, -2]] = 0   # 隣の絵へにじまない
    sheet.paste(Image.fromarray(px, "LA"), (quad % 2 * M, quad // 2 * M))
sheet.save(__file__.replace(".py", ".png"), optimize=True)
fan = Image.new("LA", (M * 2, M * 2)); one = [sheet.crop((q % 2 * M, q // 2 * M, q % 2 * M + M, q // 2 * M + M)) for q in range(4)]
for quad in range(4):
    im = Image.new("LA", (M, M))
    for k, (a, tone, size) in enumerate([(24, .6, .66), (-24, .65, .66), (12, .8, .82), (-12, .85, .82), (0, 1, .98)]):   # 奥から手前へ。奥ほど暗い。外の枝ほど短く、先のとがった針葉樹の房になる
        w = int(M * size)
        f = np.asarray(one[(quad + k) % 4]).copy(); f[..., 0] = f[..., 0] * tone; f = Image.fromarray(f, "LA").resize((w, w), Image.LANCZOS)
        lay = Image.new("LA", (M, M)); lay.paste(f, (0, (M - w) // 2)); lay = lay.rotate(a, Image.BICUBIC, center=(M * .03, M / 2)); im = Image.alpha_composite(im.convert("RGBA"), lay.convert("RGBA")).convert("LA")
    px = np.asarray(im).copy(); px[[0, 1, -1, -2]] = 0; px[:, [0, 1, -1, -2]] = 0
    fan.paste(Image.fromarray(px, "LA"), (quad % 2 * M, quad // 2 * M))
fan.resize((M, M), Image.LANCZOS).save(__file__.replace(".py", "s.png"), optimize=True)
