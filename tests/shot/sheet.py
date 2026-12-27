"""<前置き>_*.png を縮めて一枚に並べ、<前置き>.jpg に書く"""
import glob, sys
from PIL import Image
fs = sorted(glob.glob(glob.escape(sys.argv[1]) + "_*.png")); assert fs, "画像が一枚も撮れていない"
cols = 3 if len(fs) > 4 else 2
o = Image.new("RGB", (640 * cols, 360 * ((len(fs) + cols - 1) // cols)))
for n, f in enumerate(fs): o.paste(Image.open(f).convert("RGB").resize((640, 360)), ((n % cols) * 640, (n // cols) * 360))
o.save(sys.argv[1] + ".jpg", quality=85); print(sys.argv[1] + ".jpg", len(fs), "枚")
