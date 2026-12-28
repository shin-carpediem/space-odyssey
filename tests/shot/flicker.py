"""進みながらの連写 (polish の SET=move) から、ちらつきを測る。使い方: flicker.py <前置き> → 場面ごとの値と、ちらつく所を赤くした <前置き>_flicker.jpg
一歩が細かいので、なめらかに流れる画は、前後の平均がまん中のコマに近い。粒が明滅すると大きく外れる。画面を上から4段に分け、外れの平均 (0〜255) を出す"""
import glob, re, sys
import numpy as np
from PIL import Image
runs = {}
for f in glob.glob(glob.escape(sys.argv[1]) + "_*+*.png"): runs.setdefault(re.search(r"_([^_]+)\+\d+\.png$", f)[1], []).append(f)
assert runs, "連写がない"
out = []
for n, fs in sorted(runs.items()):
    a = np.stack([np.asarray(Image.open(f).convert("L"), np.float32) for f in sorted(fs, key=lambda f: int(re.search(r"\+(\d+)", f)[1]))])
    d = np.abs(a[1:-1] - (a[:-2] + a[2:]) / 2).mean(0)
    print(f"{n}: " + " / ".join(f"{q.mean():.2f}" for q in np.array_split(d, 4)) + f"  上位1% {np.percentile(d, 99):.1f}")
    g = a[3] * .6; out.append(np.stack([np.clip(g + d * 8, 0, 255), g, g], 2).astype(np.uint8))
Image.fromarray(np.concatenate([np.concatenate((out + out[-1:])[i:i + 2], 1) for i in range(0, len(out), 2)])).save(sys.argv[1] + "_flicker.jpg", quality=88)
