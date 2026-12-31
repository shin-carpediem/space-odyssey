# 星図の小さな絵 (ui/orbs.webp) を作り直す。先に、星を黒い空で撮る: tests/shot/run.sh orbs
# 使い方: uv run --with pillow --with numpy python tests/shot/orbs.py build/shot/orbs   (画像の名の、_ の前まで)
import sys
import numpy as np
from PIL import Image
NAMES = ["水星", "金星", "地球", "月", "火星", "木星", "エウロパ", "ガニメデ", "土星", "天王星", "海王星", "トリトン"]   # ui/orrery.gd の並びと同じ
SIDE, EACH = 192, 4
sheet = Image.new("RGBA", (SIDE * EACH, SIDE * 3))
for i, n in enumerate(NAMES):
	im = Image.open(f"{sys.argv[1]}_{n}.png").convert("RGB"); w, h = im.size; r = h * (.40 if n == "土星" else .32)
	a = np.asarray(im.crop((int(w / 2 - r), int(h / 2 - r), int(w / 2 + r), int(h / 2 + r))).resize((SIDE, SIDE), Image.LANCZOS)).astype(float) / 255
	y, x = np.mgrid[0:SIDE, 0:SIDE]; d = np.hypot(x - SIDE / 2 + .5, y - SIDE / 2 + .5) / (SIDE / 2) * r / h   # 星の丸の中は透けない。外の輪や水晶は、明るさの分だけ
	disc = np.clip(((.152 if n == "土星" else .238) - d) * 60, 0, 1); glow = np.clip(a.max(2) * 2.2 - .12, 0, 1) * np.clip((r / h - d) * 40, 0, 1)
	al = np.maximum(disc, glow); out = np.dstack([a, al]); sheet.paste(Image.fromarray((out * 255).astype("uint8"), "RGBA"), (i % EACH * SIDE, i // EACH * SIDE))
sheet.save("ui/orbs.webp", quality=88, method=6)
