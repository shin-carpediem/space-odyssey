"""地球の名のある火山と高峰の形を彫る。一つずつ違う骨組み (火口の広さ・すそ野・尾根の走り方) に、火山には放射に走る浅い沢を、高峰には岩の稜と地層の段を付ける。
  uv run --with numpy --with scipy --with numba python world/peaks.py
  world/peaks.bin   山ごとの、輪と放射の升の高さ・雪・岩の明るさ (world/wonders.gd の _carved が読む)
頂の高さはどれも種類ごとに同じ (TOP)。山を足したり並べ替えたりしたら、wonders.gd の SITES の順に合わせて作り直す。"""
import zlib
from pathlib import Path
import numpy as np
from scipy.ndimage import gaussian_filter, map_coordinates
from ridges import carve, drain

N, HALF = 208, 156.0      # 彫る升の数と、広さの半分 (m)
NET = {"火山": (44, 96), "高峰": (56, 132)}      # 書き出す網 (輪の数, 放射の数)。wonders.gd と同じ
TOP = {"火山": 140.3, "高峰": 225.8}
WIDE = {"火山": 146.0, "高峰": 126.0}    # 網の半径
FOOT = {"火山": 130.0, "高峰": 108.0}    # 地面に出ている所の半径
# 火山: [火口の半径, 火口の深さ, すその反り, 沢の深さ, 雪の始まる高さ (割合)]
FIRE = {"富士山": [11, 7, 2.0, 5, .60], "キリマンジャロ": [30, 9, 1.65, 5, .78], "ハワイの火山": [27, 13, 1.2, 4, .93], "カムチャツカの火山群": [7, 6, 1.85, 9, .46], "エトナ山": [14, 9, 1.55, 6, .74],
    "トンガリロ": [17, 13, 1.6, 7, .78], "サンガイ": [6, 5, 1.65, 9, .70], "テイデ": [8, 5, 1.7, 6, .80], "ガラパゴス諸島": [38, 22, 1.25, 4, 1.3], "ケニア山": [0, 0, 1.6, 9, .70]}
# 高峰: 尾根の折れ線 [東, 南, 高さ] (m)。左右はそろわない
RIDGE = {"サガルマータ": [[[-86, 16, 66], [-62, 10, 128], [-40, 4, 158], [0, 0, 225], [16, 22, 192], [31, 40, 186], [60, 74, 70]], [[0, 0, 225], [30, -34, 132], [58, -58, 56]]],
    "デナリ": [[[-92, -42, 58], [-66, -40, 146], [-34, -28, 198], [-14, -15, 180], [8, 0, 225], [40, -6, 150], [80, -20, 52]], [[8, 0, 225], [20, 46, 120], [22, 82, 50]], [[-34, -28, 198], [-40, -76, 72]]],
    "アコンカグア": [[[-98, -24, 46], [-72, -30, 118], [-44, -22, 150], [-20, -10, 164], [0, 0, 225], [13, 10, 206], [27, 20, 217], [50, 27, 120], [78, 34, 50]], [[0, 0, 225], [14, -62, 70]]],
    "アオラキ": [[[-60, -64, 56], [-32, -32, 138], [-10, -10, 225], [3, 1, 192], [14, 10, 205], [26, 20, 180], [38, 30, 192], [60, 50, 128], [76, 66, 56]], [[-10, -10, 225], [-54, 30, 74]], [[38, 30, 192], [70, -10, 66]]],
    "ユングフラウ": [[[-94, 22, 58], [-76, 18, 140], [-50, 11, 172], [-24, 4, 168], [0, 0, 225], [20, -6, 172], [42, -13, 184], [62, -20, 104], [86, -30, 48]], [[0, 0, 225], [4, -70, 66]], [[-50, 11, 172], [-44, 66, 62]]],
    "ナンダ・デヴィ": [[[-90, -28, 52], [-50, -16, 130], [-20, -3, 225], [2, 5, 158], [20, 8, 162], [40, 12, 204], [64, 24, 116], [88, 40, 54]], [[-20, -3, 225], [-32, 58, 82]], [[40, 12, 204], [32, -64, 72]]]}
SNOW = {"サガルマータ": .42, "デナリ": .26, "アコンカグア": .60, "アオラキ": .34, "ユングフラウ": .34, "ナンダ・デヴィ": .44}   # 雪の始まる高さ (割合)

axis = (np.arange(N) + .5) / N * 2 * HALF - HALF; X, Z = np.meshgrid(axis, axis); D = np.hypot(X, Z); A = np.arctan2(Z, X)
def smooth(a, b, x): x = np.clip((x - a) / (b - a), 0, 1); return x * x * (3 - 2 * x)
def noise(rng, size, octaves=1):   # 波の長さが size (m) ほどの、なめらかなむら (標準偏差 1)
    out = 0
    for k in range(octaves): f = gaussian_filter(rng.normal(size=(N, N)), size / 2 ** k / (2 * HALF / N) / 3.2, mode="wrap"); out = out + f / f.std() * .5 ** k
    return out
def line(paths, jag, steep, blunt=0):   # 折れ線の稜から両側へ切れ落ちる面
    h = np.full((N, N), -1e9)
    for path in paths:
        for (ax, az, ah), (bx, bz, bh) in zip(path, path[1:]):
            t = np.clip(((X - ax) * (bx - ax) + (Z - az) * (bz - az)) / ((bx - ax) ** 2 + (bz - az) ** 2), 0, 1); d = np.hypot(np.hypot(X - ax - t * (bx - ax), Z - az - t * (bz - az)), blunt) - blunt
            h = np.maximum(h, ah + (bh - ah) * t + jag * np.minimum(t, 1 - t) * 2 - steep * d)
    return h

y, x = np.mgrid[0:N, 0:N]; near = []; far = []
for a, b in [(-1, -1), (-1, 0), (-1, 1), (0, -1), (0, 1), (1, -1), (1, 0), (1, 1)]:
    ok = (y + a >= 0) & (y + a < N) & (x + b >= 0) & (x + b < N); near.append(np.where(ok, (y + a) * N + x + b, -1).ravel()); far.append(np.full(N * N, np.hypot(a, b) * 2 * HALF / N))
near = np.stack(near, 1); far = np.stack(far, 1)
def rain(h, depth, talus, rounds, soft):   # 深さ depth まで、水に削らせる。削る道筋は world/ridges.py と同じ
    q = h.ravel().copy(); low = q - depth.ravel(); fixed = (h < 1).ravel(); xyz = np.stack([X.ravel(), np.zeros(N * N), Z.ravel()], 1).copy()
    for _ in range(rounds): to, order, *_ = drain(q, fixed, near, far); carve(q, fixed, low, np.full(N * N, soft), to, order, xyz, np.full(N * N, talus))
    return q.reshape(N, N)

def gullies(rng, count, long):   # 放射に走る沢筋 (谷底で 1、尾根で 0)。向きと中心からの遠さの面にむらをまき、0 をまたぐ所を谷にする
    f = gaussian_filter(rng.normal(size=(96, 768)), (long, 768 / count / 3.6), mode=("nearest", "wrap")); f /= f.std()
    a = (A + .10 * noise(rng, 60) * smooth(10, 60, D) + .035 * noise(rng, 18)) / (2 * np.pi) * 768; return np.clip(1 - np.abs(map_coordinates(f, [D / 160 * 95, a % 768], order=1, mode="grid-wrap")) * 1.25, 0, 1) ** 1.3

def volcano(name, rng):
    rim, pit, bow, gully, _ = FIRE[name]; top, foot = TOP["火山"], FOOT["火山"]; wob = D * (1 + .035 * noise(rng, 90)); u = np.clip((wob - rim) / (foot - rim), 0, 1)
    h = top * (1 - u) ** bow
    if name == "テイデ": h = 5 * np.logaddexp(.2 * ((top - 34) * (1 - np.clip(wob / 74, 0, 1)) ** 1.25 + 34 * (1 - smooth(50, 90, wob))), .2 * 58 * (1 - np.clip((wob - 58) / (foot - 58), 0, 1)) ** 1.5)   # 広い台地の上に、若い円錐が載る
    if name == "エトナ山": h = np.maximum(h, 88 * (1 - np.clip(np.hypot(X - 34, Z + 20) / 78, 0, 1)) ** 1.3)   # 脇の火口
    if name == "トンガリロ": h = np.maximum(np.maximum(h, 84 * (1 - np.clip((np.hypot(X - 46, Z - 18) - 9) / 64, 0, 1)) ** 1.3), 66 * (1 - np.clip((np.hypot(X + 48, Z + 22) - 7) / 58, 0, 1)) ** 1.3)
    if name == "ケニア山": h = np.maximum(h * .74, line([[[-34, 10, 66], [-12, 3, 112], [0, 0, top], [5, 3, top - 13], [11, 5, top - 3], [30, 16, 84]], [[0, 0, top], [10, -34, 70]]], 4 * noise(rng, 14), 2.4))   # 火山の芯だけが、二つの岩の角になって残る
    deep = gully * smooth(rim - 2, rim + 24, D) * smooth(foot + 4, foot * .7, D); h = h - deep * (gullies(rng, 11, 26) + .55 * gullies(rng, 30, 12) * smooth(20, 60, D)) - .8 * np.abs(noise(rng, 12, 2)) * smooth(rim, rim + 12, D)
    if pit: h = h - pit * smooth(rim * .95, rim * .35, wob) + (1.6 * noise(rng, 26) - 1.5) * np.exp(-((wob - rim) / 7) ** 2)   # 火口と、高さのそろわない縁
    return h - 30 * smooth(foot - 14, WIDE["火山"], D)

def peak(name, rng):
    top, foot = TOP["高峰"], FOOT["高峰"]; bend = 6 * noise(rng, 52), 6 * noise(rng, 52); calm = smooth(6, 40, D)
    global X, Z; keep = X, Z; X, Z = X + bend[0] * calm, Z + bend[1] * calm; h = line(RIDGE[name], 12 * noise(rng, 15, 2), 2.15 + .28 * noise(rng, 70), 7); X, Z = keep   # 面ごとに急さが違う
    crag = np.abs(noise(rng, 40, 1)) + .55 * np.abs(noise(rng, 20, 1)) + .3 * np.abs(noise(rng, 9, 1)); h = h - 13 * crag * smooth(0, 60, top - h)   # 大きな岩の稜と、崩れたくぼみ
    h = np.logaddexp(0, (h * (1 - np.clip(D / foot, 0, 1) ** 2.6)) / 3) * 3   # 尾根の先は、地面へなだらかに下りる
    h = rain(h, 7 * smooth(5, 40, top - h) + .01, 3.4, 16, .07); step = h / 15 + .7 * noise(rng, 70); h = h - 2.2 * np.abs(step % 1 - .5) * smooth(10, 40, h) * smooth(0, 12, top - h)   # 岩の層が、張り出しと棚になる
    return h - 34 * smooth(foot - 12, WIDE["高峰"], D)

def main():
    out = b""; shapes = {}
    for kind, names, make in [("火山", FIRE, volcano), ("高峰", RIDGE, peak)]:
        for k, name in enumerate(names):
            rng = np.random.default_rng(100 + k + 50 * (kind == "高峰")); h = make(name, rng); RINGS, SEGS = NET[kind]; ring = np.arange(RINGS + 1) / RINGS; ring = WIDE[kind] * ring ** 1.12; turn = np.arange(SEGS) / SEGS * 2 * np.pi
            at = lambda f: map_coordinates(f, [((ring[:, None] * np.sin(turn) + HALF) / (2 * HALF) * N - .5), ((ring[:, None] * np.cos(turn) + HALF) / (2 * HALF) * N - .5)], order=1, mode="nearest")
            hollow = (gaussian_filter(h, 4) - h) / (2.2 if kind == "火山" else 7); gy, gx = np.gradient(gaussian_filter(h, 1), 2 * HALF / N); steep = np.hypot(gx, gy)
            start = FIRE[name][4] if kind == "火山" else SNOW[name]; snow = .5 + (h / TOP[kind] - start) * 4 + np.clip(hollow, -.8, .8) * (.55 if kind == "火山" else .30) + .16 * noise(rng, 22, 2) - (.5 * smooth(2.2, 3.4, steep) if kind == "高峰" else 0)
            tone = np.clip(.5 - np.clip(hollow, -1, 1) * .28 + .10 * noise(rng, 34, 3), 0, 1)   # 岩の明るさ: 稜は日に焼け、沢は暗い
            if kind == "高峰": tone += .13 * np.sin(h / 4.2 + X * .05 + 1.3 * noise(rng, 60)) + .07 * np.sin(h / 1.9 + X * .1); snow += .16 * np.cos(A + k) - .08 * np.sign(np.sin(h / 4.2)) * smooth(1.6, 2.4, steep); tone = np.clip(tone, 0, 1)   # 傾いた地層の帯と、日陰の側で低くまで残る雪
            q = at(h); q[0] = q[0].mean(); q = np.where(q > 0, q * TOP[kind] / q.max(), q); s = np.clip(at(snow), 0, 1); s[0] = s[0].mean(); w = at(tone); w[0] = w[0].mean()
            shapes[name] = h; out += np.round(q * 64).astype("<i2").tobytes() + np.round(s * 255).astype("u1").tobytes() + np.round(w * 255).astype("u1").tobytes()
    path = Path(__file__).parent / "peaks.bin"; path.write_bytes(zlib.compress(out, 9)); print("山", len(shapes), "書き出し", path.stat().st_size); return shapes

if __name__ == "__main__": main()
