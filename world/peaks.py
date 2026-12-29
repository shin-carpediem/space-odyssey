"""地球の名のある火山と高峰の形を彫る。一つずつ違う骨組み (火口の広さ・すそ野・尾根の走り方) に、火山には放射に走る浅い沢を、高峰には三〜四本の折れた尾根と、傾きの違う大きな岩の面を付ける。
  uv run --with numpy --with scipy python world/peaks.py
  world/peaks.bin   山ごとの、輪と放射の升の高さ・雪・岩の明るさ (world/wonders.gd の _carved が読む)
頂の高さはどれも種類ごとに同じ (TOP)。山を足したり並べ替えたりしたら、wonders.gd の SITES の順に合わせて作り直す。"""
import zlib
from pathlib import Path
import numpy as np
from scipy.interpolate import LinearNDInterpolator
from scipy.ndimage import binary_closing, binary_dilation, binary_fill_holes, gaussian_filter, label, map_coordinates
from scipy.spatial import cKDTree

N, HALF = 208, 156.0      # 彫る升の数と、広さの半分 (m)
NET = {"火山": (44, 96), "高峰": (56, 132)}      # 書き出す網 (輪の数, 放射の数)。wonders.gd と同じ
TOP = {"火山": 140.3, "高峰": 225.8}
WIDE = {"火山": 146.0, "高峰": 126.0}    # 網の半径
FOOT = {"火山": 130.0, "高峰": 105.0}    # 地面に出ている所の半径
# 火山: [火口の半径, 火口の深さ, すその反り, 沢の深さ, 雪の始まる高さ (割合)]
FIRE = {"富士山": [11, 7, 2.0, 5, .60], "キリマンジャロ": [30, 9, 1.65, 5, .78], "ハワイの火山": [27, 13, 1.2, 4, .93], "カムチャツカの火山群": [7, 6, 1.85, 9, .46], "エトナ山": [14, 9, 1.55, 6, .74],
    "トンガリロ": [17, 13, 1.6, 7, .78], "サンガイ": [6, 5, 1.65, 9, .70], "テイデ": [8, 5, 1.7, 6, .80], "ガラパゴス諸島": [38, 22, 1.25, 4, 1.3], "ケニア山": [0, 0, 1.6, 9, .70]}
# 高峰: 尾根の折れ線 [東, 南, 高さ] (m)。左右はそろわない
RIDGE = {"サガルマータ": [[[-86, 16, 66], [-62, 10, 128], [-40, 4, 168], [-18, 2, 206], [0, 0, 225], [16, 22, 200], [31, 40, 188], [60, 74, 70]], [[0, 0, 225], [14, -16, 196], [32, -36, 142], [58, -58, 60]]],
    "デナリ": [[[-92, -42, 58], [-68, -34, 128], [-42, -22, 166], [-18, -8, 202], [4, 0, 225], [24, -4, 204], [48, -9, 150], [80, -20, 52]], [[4, 0, 225], [14, 26, 188], [21, 52, 122], [22, 82, 50]], [[-42, -22, 166], [-46, -76, 72]]],
    "アコンカグア": [[[-98, -24, 46], [-72, -30, 118], [-46, -22, 166], [-27, -14, 206], [-10, -5, 214], [2, 0, 225], [17, 10, 213], [31, 19, 212], [47, 27, 158], [78, 34, 50]], [[2, 0, 225], [14, -62, 70]], [[-27, -14, 206], [-30, 56, 74]]],
    "アオラキ": [[[-60, -64, 56], [-32, -32, 146], [-6, -6, 225], [10, 7, 209], [26, 18, 186], [42, 31, 166], [60, 50, 122], [76, 66, 56]], [[-6, -6, 225], [-54, 30, 74]], [[42, 31, 166], [70, -10, 66]]],
    "ユングフラウ": [[[-94, 22, 58], [-74, 17, 126], [-50, 11, 160], [-24, 4, 188], [0, 0, 225], [20, -6, 198], [42, -13, 172], [62, -20, 116], [86, -30, 48]], [[0, 0, 225], [4, -70, 66]], [[-50, 11, 160], [-44, 66, 62]]],
    "ナンダ・デヴィ": [[[-90, -28, 52], [-60, -19, 132], [-38, -10, 192], [-22, -4, 225], [-6, 0, 194], [9, 5, 163], [24, 9, 163], [41, 12, 181], [57, 19, 150], [73, 30, 104], [88, 40, 54]], [[-22, -4, 225], [-32, 58, 82]], [[41, 12, 181], [32, -64, 72]]]}
SNOW = {"サガルマータ": .42, "デナリ": .26, "アコンカグア": .60, "アオラキ": .34, "ユングフラウ": .34, "ナンダ・デヴィ": .44}   # 雪の始まる高さ (割合)

axis = (np.arange(N) + .5) / N * 2 * HALF - HALF; X, Z = np.meshgrid(axis, axis); D = np.hypot(X, Z); A = np.arctan2(Z, X)
def smooth(a, b, x): x = np.clip((x - a) / (b - a), 0, 1); return x * x * (3 - 2 * x)
def noise(rng, size, octaves=1):   # 波の長さが size (m) ほどの、なめらかなむら (標準偏差 1)
    out = 0
    for k in range(octaves): f = gaussian_filter(rng.normal(size=(N, N)), size / 2 ** k / (2 * HALF / N) / 3.2, mode="wrap"); out = out + f / f.std() * .5 ** k
    return out
def line(paths, jag, steep):   # 折れ線の稜から両側へ切れ落ちる面
    h = np.full((N, N), -1e9)
    for path in paths:
        for (ax, az, ah), (bx, bz, bh) in zip(path, path[1:]):
            t = np.clip(((X - ax) * (bx - ax) + (Z - az) * (bz - az)) / ((bx - ax) ** 2 + (bz - az) ** 2), 0, 1); d = np.hypot(X - ax - t * (bx - ax), Z - az - t * (bz - az))
            h = np.maximum(h, ah + (bh - ah) * t + jag * np.minimum(t, 1 - t) * 2 - steep * d)
    return h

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

def peak(name, rng):   # 三〜四本の主な尾根が頂から折れながら下り、あいだは少ない点を張った、平らで角のある大きな面になる
    top, foot = TOP["高峰"], FOOT["高峰"]; pts = []; ribs = []
    for path in RIDGE[name]:
        path = np.array(path, float); ends = [path[0], path[-1]] if np.hypot(*path[0, :2]) > 60 else [path[-1]]
        for a, b in zip(path, path[1:]):   # 稜線は細かく打って、面の折り目を稜に合わせる
            for t in np.arange(0, 1, 6 / np.hypot(*(b - a)[:2])): pts.append(a + (b - a) * t)
        pts.append(path[-1])
        for e in ends:   # 裾まで伸ばす
            r = np.hypot(*e[:2]); ribs.append(np.arctan2(e[1], e[0])); tip = np.array([*(e[:2] / r * foot), 0])
            for t in np.arange(0, 1.01, .2): pts.append(e + (tip - e) * t)
    ribs = np.sort(ribs); crest = np.array(pts); near_top = lambda x, z: crest[np.argmin(np.hypot(crest[:, 0] - x, crest[:, 1] - z))]
    for a, b in zip(ribs, np.append(ribs[1:], ribs[0] + 2 * np.pi)):   # 尾根のあいだ: 広ければ二つか三つの面に割る
        n = max(1, round((b - a) / 1.0))
        for k in range(n):
            t = a + (b - a) * (k + .5 + rng.uniform(-.12, .12)) / n
            for r, h in ((.30, BROAD.get(name, .57)), (.62, .245)):
                r = foot * r * rng.uniform(.9, 1.12); x, z = r * np.cos(t), r * np.sin(t); c = near_top(x, z); d = np.hypot(c[0] - x, c[1] - z)
                pts.append([x, z, min(top * h * rng.uniform(.84, 1.12), c[2] - .9 * d)])
    for t in np.arange(36) * np.pi / 18: r = foot * rng.uniform(.95, 1.02); pts.append([r * np.cos(t), r * np.sin(t), 0])   # 地面に着く線
    pts += [[134 * np.cos(t), 134 * np.sin(t), -46] for t in np.arange(48) * np.pi / 24]; pts = np.array(pts); still = 2.5 * smooth(foot, foot * .75, D); wob = still * noise(rng, 40), still * noise(rng, 40)
    h = LinearNDInterpolator(pts[:, :2], pts[:, 2], fill_value=-60)(X + wob[0], Z + wob[1])
    slab = 0; tone = 0; high = smooth(3, 22, h) * smooth(2, 45, top - h) * (smooth(4, 30, np.hypot(X - 41, Z - 12)) if name == "ナンダ・デヴィ" else 1)   # 面の上の、傾きの違う岩の板。大きな板の上に小さな板。二つの頂には載せない (先が割れて、角に見える)
    base = np.stack([X + 2 * wob[0], h, Z + 2 * wob[1]], 2)
    for size, lean, lift, ink in ((26, .30, 2.6, .20), (11, .34, 1.2, .15)):   # 立体の升で切るので、急な壁でも縦に伸びない
        n = int(300 * 300 * 280 / size ** 3); cell = rng.uniform((-150, -30, -150), (150, 250, 150), (n, 3)); far, which = cKDTree(cell).query(base, 2); near = which[..., 0]; tilt = rng.normal(0, lean, (n, 3)); shade = rng.uniform(-1, 1, n)
        slab = slab + np.clip(((base - cell[near]) * tilt[near]).sum(2) + lift * shade[near], -7, 7); tone = tone + ink * shade[near] - .8 * ink * smooth(1.6, 0, far[..., 1] - far[..., 0]); big = shade[near] if size == 26 else big   # 板の境は、暗い割れ目
    dip = rng.uniform(0, 2 * np.pi); step = (h + .16 * (X * np.cos(dip) + Z * np.sin(dip)) + 5 * noise(rng, 60)) / 27 + .18 * big; f = step % 1   # 切り立った壁と、雪の積もる棚が交互に来る
    h = h + high * (slab + 27 * .62 * (np.where(f < .42, f * .3, .126 + (f - .42) * 1.507) - f + .15))
    h = h - 1.4 * np.abs(noise(rng, 9)) * smooth(.66 * top, .8 * top, h) * smooth(2, 20, top - h)   # 細かい筋は、頂に近い三分の一だけ
    h = top - np.sqrt(np.maximum(top - h, 0) ** 2 + BLUNT.get(name, 12) ** 2)   # 頂は針にせず、太く丸める
    slabs[name] = tone; return np.maximum(gaussian_filter(h, .5), -60)
slabs = {}; BROAD = {"サガルマータ": .64, "アコンカグア": .65, "デナリ": .64, "アオラキ": .61, "ナンダ・デヴィ": .60}   # 頂の太い山は、面の上の方をふくらませる
BLUNT = {"サガルマータ": 14, "アコンカグア": 4}   # 頂の丸み (m)。アコンカグアは、角のある広い稜線

def main():
    out = b""; shapes = {}
    for kind, names, make in [("火山", FIRE, volcano), ("高峰", RIDGE, peak)]:
        for k, name in enumerate(names):
            rng = np.random.default_rng(100 + k + 50 * (kind == "高峰")); h = make(name, rng); RINGS, SEGS = NET[kind]; ring = np.arange(RINGS + 1) / RINGS; ring = WIDE[kind] * ring ** 1.12; turn = np.arange(SEGS) / SEGS * 2 * np.pi
            at = lambda f: map_coordinates(f, [((ring[:, None] * np.sin(turn) + HALF) / (2 * HALF) * N - .5), ((ring[:, None] * np.cos(turn) + HALF) / (2 * HALF) * N - .5)], order=1, mode="nearest")
            hollow = (gaussian_filter(h, 4) - h) / (2.2 if kind == "火山" else 7); gy, gx = np.gradient(gaussian_filter(h, 1), 2 * HALF / N); steep = np.hypot(gx, gy); wy, wx = np.gradient(gaussian_filter(h, 9 / (2 * HALF / N)), 2 * HALF / N); wall = np.hypot(wx, wy)   # wall は岩の面ごとの傾き。細かな急斜面ごとに雪を抜くと、丸い穴が目鼻に見える
            start = FIRE[name][4] if kind == "火山" else SNOW[name]; snow = .5 + (h / TOP[kind] - start) * 4 + np.clip(hollow, -.8, .8) * (.55 if kind == "火山" else .30) + .16 * noise(rng, 22, 2) - (.7 * smooth(2.0, 3.0, wall) * smooth(.97, .85, h / TOP[kind]) if kind == "高峰" else 0)
            tone = np.clip(.5 - np.clip(hollow, -1, 1) * .28 + .10 * noise(rng, 34, 3), 0, 1)   # 岩の明るさ: 稜は日に焼け、沢は暗い
            if kind == "高峰": tone = np.clip(.5 + slabs[name] * smooth(3, 20, h) - np.clip(1.6 * hollow, -.8, 1) * .30 + .07 * np.sin(h / 4.2 + X * .05 + 1.3 * noise(rng, 60)), 0, 1); snow += .3 * np.cos(A + k) + .25 * smooth(1.9, .9, steep) * smooth(start - .22, start - .05, h / TOP[kind]) * smooth(-.35, .35, noise(np.random.default_rng(k), 38))   # 板ごとの明るさと、傾いた地層。雪は棚に低くまで残り、壁からは落ちる。棚の雪は所々で切れ、一本の帯にならない
            if kind == "高峰":   # 雪は頂からひと続きにする。離れた雪、雪に囲まれた岩の穴、雪に食い込む岩の入り江は、目や口に見える
                disk = np.hypot(*np.mgrid[-9:10, -9:10]) < 9.5; on, _ = label(binary_closing(snow > .45, disk)); on = binary_fill_holes(on == on[np.unravel_index(np.argmax(h), h.shape)])
                snow = np.where(on, np.maximum(snow, .72), np.where(binary_dilation(on, iterations=2), snow, np.minimum(snow, .25)))
            q = at(h); q[0] = q[0].mean(); q = np.where(q > 0, q * TOP[kind] / q.max(), q); s = np.clip(at(snow), 0, 1); s[0] = s[0].mean(); w = at(tone); w[0] = w[0].mean()
            shapes[name] = h; out += np.round(q * 64).astype("<i2").tobytes() + np.round(s * 255).astype("u1").tobytes() + np.round(w * 255).astype("u1").tobytes()
    path = Path(__file__).parent / "peaks.bin"; path.write_bytes(zlib.compress(out, 9)); print("山", len(shapes), "書き出し", path.stat().st_size); return shapes

if __name__ == "__main__": main()
