"""地球の陸と海の表 (world/earth.bin)。実在の海岸線から海を減らし、東京から歩いて、街・遺構・自然遺産のどこへも行けるよう、陸をつなぐ。
  uv run --with numpy --with scipy python -I world/earth.py
  world/redrawn.bin 実在の海岸線の頃から、地面の変わった升 (core/progress.gd が、前のセーブの傷跡を選ぶ)
  world/earth.bin   360×180 の升 (緯度経度 1 度、赤道で 70 m) が二枚。陸の度合い (.47 より小さければ海。world/planet.gd の _land) と、湿り気の足し引き (128 が 0、両端で ±1。同じく damp)
場所は planet.gd の EARTH_CITIES と RUINS、wonders.gd の SITES から読む。街のまわりの陸と海は、実在のまま変えない。
変えたら world/ridges.py (山の谷) と world/lava_bake.gd (火山のすそ) も動かす。"""
import re, subprocess
from pathlib import Path
import numpy as np
from scipy.ndimage import gaussian_filter
from scipy.spatial import cKDTree

ROOT = Path(__file__).parent.parent; R = float(re.search(r"EARTH_R := ([\d.]+)", (ROOT / "world/galaxy.gd").read_text()).group(1)); SHORE = .47
REAL = "34dedce2:world/earth.bin"   # 実在の海岸線 (Natural Earth, パブリックドメイン)。git の記録から読む
GOAL = .215                         # 海の割合
# 陸の道筋。数字は、湾をよけて曲がる所 (緯度,経度)。東京から東へも西へも、一回りして戻れる輪と、三本の枝
ROADS = ["東京 富士山 武陵源 ハロン湾 サガルマータ ナンダ・デヴィ 遺構3 カイロ パムッカレ プリトヴィツェ パリ ジャイアンツ・コーズウェー グトルフォス 遺構2 ニューヨーク ナイアガラの滝 イエローストーン グランドキャニオン ヨセミテ レッドウッド デナリ 遺構1 東京",
    "カイロ キリマンジャロ ナミブ砂海", "ハロン湾 ウルル グレートバリアリーフ シドニー", "ニューヨーク 35,-84 22,-80 エンジェルフォール ガラパゴス諸島", "エンジェルフォール イグアスの滝 リオデジャネイロ", "イグアスの滝 アコンカグア ロス・グラシアレス"]
# そばに残す海: [広がり (m), 海岸線の入り組み (広がりに対する割合)]
WATER = {"東京": (900, .35), "ニューヨーク": (850, .4), "リオデジャネイロ": (900, .5), "シドニー": (900, .4), "ハロン湾": (430, .45), "グレートバリアリーフ": (760, .5), "ガラパゴス諸島": (560, .5),
    "ロス・グラシアレス": (420, .5), "ジャイアンツ・コーズウェー": (480, .5), "グトルフォス": (480, .5), "レッドウッド": (420, .5), "デナリ": (380, .5)}
# 実在の形の残る海: 緯度の下と上、経度の西と東。道筋から OPEN m より離れた所だけ
KEPT = [(28, 46, -8, 40), (8, 31, -98, -58), (35, 60, 128, 150)]; OPEN = 300
# 砂州: 場所 → [陸の側の緯度経度]。入口の向く側から、岸へ曲がって続く (最後の点は、つながる陸の中)
BARS = {"ハロン湾": [(11.6, 113.0), (12.7, 114.0), (14.6, 113.9), (16.4, 113.0), (18.2, 111.6)], "グレートバリアリーフ": [(-18.35, 147.6), (-18.9, 146.5), (-18.8, 145.2), (-19.6, 143.8)], "ガラパゴス諸島": [(.2, -89.1), (1.5, -88.2), (1.2, -86.2), (2.2, -84.0)]}
# 行く手に見える山並み: [緯度, 経度, 広がり (m)]。もとの地形のむらが高い所を、山の奥の値まで上げる
PEAKS = [(41, 129, 280), (57, -172, 300), (27, 63, 260), (31, 40, 260), (41, 24, 220), (63, -34, 260), (58, -38, 280), (43.5, -42, 260), (38, -53, 260), (40, -55, 240), (51, -123, 280), (56, -170, 280), (53, -174, 280), (45, 136, 240), (10, 30, 260),
    (-8, 38, 260), (-19, 17, 260), (-4, 116, 260), (-12, 137, 260), (26, -86, 240), (24.5, -82, 240), (19.5, -66.5, 300), (-5, -83, 260), (-1, -50, 260), (-9, -50, 260), (-22, -63, 260)]

# 足もとの移り変わり: 場所 → そこの湿り気の足し引き。1.1 km 先から、近づくほど強まる。+.3 で森、-.3 で枯れ草と低い木、-.5 で石の荒れ地、-.9 で砂 (terrain.gdshader)
DAMP = {"武陵源": .34, "ハロン湾": .25, "サガルマータ": -.25, "ナンダ・デヴィ": -.2, "遺構3": -.5, "パムッカレ": -.25, "プリトヴィツェ": .3, "ジャイアンツ・コーズウェー": .05, "グトルフォス": -.2, "ナイアガラの滝": .3, "イエローストーン": .2, "グランドキャニオン": -.6, "ヨセミテ": .25,
    "レッドウッド": .4, "デナリ": -.35, "キリマンジャロ": .12, "ナミブ砂海": -1.0, "ウルル": -.75, "グレートバリアリーフ": .2, "エンジェルフォール": .35, "ガラパゴス諸島": -.4, "イグアスの滝": .4, "アコンカグア": -.45, "ロス・グラシアレス": -.2}
# 道の途中だけの足し引き: 二つの場所のあいだの [出発からの道のり (m)、左への離れ (m)、広がり (m)、足し引き]。林と、その切れ目 (尾根の上から行く先が見える所)
GROVES = {("ハロン湾", "サガルマータ"): [(0, 0, 230, -.15)], ("富士山", "武陵源"): [(330, 0, 120, .5), (480, 30, 130, .5), (640, 0, 90, -.2), (830, 0, 110, -.45), (950, 0, 110, -.4)], ("東京", "遺構1"): [(430, 0, 100, -.35), (560, -130, 90, .45), (590, 140, 90, .45), (970, 0, 110, -.5), (1090, 0, 130, -.65), (1210, 0, 130, -.65), (1340, 0, 130, -.6), (1460, 0, 130, -.6)],
    ("キリマンジャロ", "ナミブ砂海"): [(480, 0, 150, .4), (830, 0, 110, -.6), (960, 0, 110, -.5)], ("デナリ", "遺構1"): [(-620, 0, 110, -.45), (-500, 0, 110, -.45), (-370, 0, 110, -.45), (-250, 0, 110, -.45), (-130, 0, 110, -.5)]}
MOVED = ["キリマンジャロ", "ウルル", "ハロン湾", "イグアスの滝", "エンジェルフォール", "ナミブ砂海", "遺構1", "遺構2", "遺構3"]   # 実在の緯度経度から動かした場所
FIELD = (49.7, 57.6)   # 内陸の広い草原。tests の多くが立つ所 (latlon(50, 60) から探した平地)
HILL = {"遺構1": (120, 330)}   # まわりより高い丘の上に置く場所: [平らな頂の半径, すその半径] (m)

def way(la, lo): a, o = np.radians(la), np.radians(lo); return np.stack([np.cos(a) * np.cos(o), np.sin(a) * np.ones_like(o), -np.cos(a) * np.sin(o)], -1)   # planet.gd の latlon
def unit(x): return x / np.linalg.norm(x, axis=-1, keepdims=True)
def arc(a, b, n=60): t = np.linspace(0, 1, n)[:, None]; return unit(a * (1 - t) + b * t)
def places():
    planet = (ROOT / "world/planet.gd").read_text(); wonders = (ROOT / "world/wonders.gd").read_text(); num = r"(-?[\d.]+), (-?[\d.]+)"
    out = {a: (float(b), float(c)) for a, b, c in re.findall(r'\["([^"]+)", ' + num + r', "', wonders)} | {a: (float(b), float(c)) for a, b, c in re.findall(r'\["([^"]+)", ' + num + r"\]", planet)}
    ruins = re.search(r"const RUINS := (.*)", planet).group(1); out |= {"遺構%d" % (i + 1): (float(a), float(b)) for i, (a, b) in enumerate(re.findall(num, ruins))}
    return {k: way(np.float64(a), np.float64(b)) for k, (a, b) in out.items()}
AT = places(); CITIES = ["東京", "ニューヨーク", "カイロ", "パリ", "リオデジャネイロ", "シドニー"]
STEPS = [(a, b) for r in ROADS for a, b in zip(r.split(), r.split()[1:])]
def spot(k): return AT[k] if k in AT else way(*np.array(k.split(","), float))
LINE = np.concatenate([arc(spot(a), spot(b)) for a, b in STEPS])
def far(p, pts): return R * np.arccos(np.clip((p @ np.atleast_2d(pts).T).max(-1), -1, 1))   # いちばん近い点までの道のり
def real(): return np.frombuffer(subprocess.run(["git", "show", REAL], cwd=ROOT, check=True, capture_output=True).stdout, "u1").reshape(180, 360) / 255

def land():
    la = 89.5 - np.arange(180); lo = -179.5 + np.arange(360); G = way(la[:, None], lo[None] * np.ones((180, 1))); area = np.cos(np.radians(la))[:, None] * np.ones((1, 360)); area /= area.sum()
    # 球の上でむらのそろった揺らぎ (緯度経度の升でならすと、極の近くで横に伸びる)。-1〜1 くらい
    def noise(seed, size, octaves=4):
        rng = np.random.default_rng(seed); out = 0
        for k in range(octaves):
            w = rng.normal(size=(48, 3)); w *= (2 * np.pi * R / (size / 2 ** k) * rng.uniform(.7, 1.3, 48) / np.linalg.norm(w, axis=1))[:, None]; out = out + .6 ** k * np.sin(G @ w.T + rng.random(48) * 6.283).sum(-1) / 24 ** .5
        return out / 1.3
    m0 = real(); sea0 = m0 < SHORE; road = far(G, LINE[np.all([far(LINE, AT[k]) > d for k, d in (("ハロン湾", 400), ("グレートバリアリーフ", 260), ("ガラパゴス諸島", 360))], 0)]); homes = far(G, np.array([AT[k] for a in STEPS for k in a if k in AT])); near = np.minimum(road, homes); rough = noise(5, 900, 5)
    def shape(line):   # 海にする所
        wet = sea0 & (near + rough * 260 > line)
        for a, b, c, d in KEPT: wet |= sea0 & (la[:, None] > a) & (la[:, None] < b) & (lo[None] > c) & (lo[None] < d) & (near + rough * 140 > OPEN)
        for k, (r, jag) in WATER.items(): wet |= sea0 & (far(G, AT[k]) + rough * r * jag < r) & (road > 60)
        wet |= (noise(8, 1500, 4) > 1.55) & (near > 260) & ~sea0 & (m0 < .8)   # 奥地の湖
        return wet
    lo_, hi = 200.0, 9000.0
    for _ in range(30):
        line = (lo_ + hi) / 2
        if (area * shape(line)).sum() > GOAL: lo_ = line
        else: hi = line
    wet = shape(hi); wet &= road > 60; new = sea0 & ~wet; m = gaussian_filter((~wet).astype(float), .9, mode=("nearest", "wrap")); m = np.clip((m - .5) * 1.25 + .5, 0, 1)
    # 元からの陸は、表の値をそのまま使う。新しい陸は、低い丘と浅い谷がおよそ 400 m ごとに入れかわる。高くしすぎると、山の谷の表 (ridges.bin) が増える
    roll = .66 + .11 * noise(11, 800, 3); inner = np.where(new, roll, np.maximum(m0, roll)); m = np.where(~wet, np.minimum(np.maximum(inner, .5), np.where(new, m, 1)), np.minimum(m, .44)); keep = ~sea0 & (gaussian_filter((wet | new).astype(float), 1) < .02); m = np.where(keep, m0, m)
    # 谷と川筋: むらの 0 の線は、枝分かれしながらどこまでも曲がって続く。道筋の近くでは浅い谷に、離れれば底に水がたまる。物の足もとは平らなまま
    vale = gaussian_filter(np.clip(1.3 - np.abs(noise(31, 1700, 2)) / .22, 0, 1), .6, mode=("nearest", "wrap")) * np.clip((homes - 190) / 80, 0, 1) * np.clip((np.where(sea0, 1500, 600) - road) / 300, 0, 1); m = np.where(m >= SHORE, np.maximum(m - .42 * vale, np.clip(.64 - road / 1300, .42, .54)), m)
    for a, b, wide in PEAKS: k = np.clip(1.5 * (1 - far(G, way(np.float64(a), np.float64(b))) / wide), 0, 1); m = np.where(m >= SHORE, np.maximum(m, .6 + .4 * k) * (k > 0) + m * (k <= 0), m)
    for k, (top, foot) in HILL.items(): d = far(G, AT[k]); w = np.clip((foot - d) / (foot - top), 0, 1); m = np.where((m >= SHORE) & (d < foot + 250), np.minimum(m, .6 + .32 * np.clip((d - foot) / 250, 0, 1)) * (w <= 0) + (.6 + .3 * w * w * (3 - 2 * w)) * (w > 0), m)
    for k in ("ハロン湾", "グレートバリアリーフ"): m = np.where(far(G, AT[k]) < 105, np.minimum(m, .30), m)   # 海に立つ物の足もと
    o = AT["ハロン湾"]; x = unit(np.cross(o, [.3, .8, .5])); u, v = R * G @ (x * np.cos(56.1) + np.cross(o, x) * np.sin(56.1)), R * G @ np.cross(x * np.cos(56.1) + np.cross(o, x) * np.sin(56.1), o); r = far(G, o); m = np.where((r > 105) & (r < 300) & ((u - v * .2 > 90) | (v > 140)), np.maximum(m, .6), m)   # 浜の後ろの丘 (ridges.py の SHORE) は、木の生える陸
    for k, path in BARS.items():   # 幅は 30〜70 m のあいだでゆらぐ。足もとの 45 m は水に残す
        pts = np.concatenate([arc(way(np.float64(a[0]), np.float64(a[1])), way(np.float64(b[0]), np.float64(b[1]))) for a, b in zip(path, path[1:])]); d = far(G, pts); m = np.maximum(m, np.where(far(G, AT[k]) > 45, np.clip(.66 + .05 * noise(21, 260, 1) - d / 70 * .22, 0, 1) * (d < 80), 0))
    for k in CITIES: w = np.clip((460 - far(G, AT[k])) / 130, 0, 1) * (1 - np.clip((130 - road) / 50, 0, 1) * (far(G, AT[k]) > 300)); m = m * (1 - w) + m0 * w   # 街のまわりは、表の値まで実在のまま
    for k, r in [(k, 300) for k in AT if k not in MOVED + CITIES + ["富士山"] and any(k in q for q in STEPS)] + [(FIELD, 900), ((34.0, -118.2), 500)]:   # 動かしていない遺産のまわりと、FIELD と、グランドキャニオンの足もとの傾きを決める敷地 (ロサンゼルス) の、元から陸の所は、実在の地面のまま
        w = np.clip((r - far(G, AT[k] if k in AT else way(*np.float64(k)))) / 110, 0, 1) * ~sea0; m = m * (1 - w) + np.maximum(m0, SHORE + .01) * w
    w = np.clip((200 - far(G, way(34.0, -118.2))) / 50, 0, 1); m = m * (1 - w) + m0 * w   # ロサンゼルスの敷地の高さは、中心の値だけで決まる。そこは海も実在のまま
    d = far(G, AT["富士山"]); w = np.clip((300 - d) / 110, 0, 1) * (1 - np.clip((130 - road) / 50, 0, 1) * np.clip((d - 150) / 40, 0, 1)); m = m * (1 - w) + m0 * w   # 富士山の裾も、東京のそばの実在の地面のまま。道の通る所だけは陸でつなぐ
    d = far(G, arc(along("富士山", "武陵源", 165, 125), along("富士山", "武陵源", 340, 50))); m = np.maximum(m, np.where((far(G, AT["富士山"]) > 165) & (d < 80), .68 - d / 70 * .22, 0))   # 富士山の裾の、乾いた岸から対岸へ渡る地峡
    w = np.clip((430 - far(G, AT["遺構3"])) / 200, 0, 1); m = m * (1 - w) + .6 * w   # 遺構3 は、石の荒れ地の、なだらかな野に立つ。値が低いほど、山のむらが弱い
    return m, m0, area

def along(a, b, u, v):   # a から b へ u m (負なら b から戻って)、左へ v m の所
    p, q = spot(a), spot(b); p, q, u = (p, q, u) if u >= 0 else (q, p, -u); t = unit(q - p * (p @ q)); v = v if np.allclose(p, spot(a)) else -v; return unit(p + t * np.tan(u / R) + np.cross(p, t) * v / R)
def damp():
    G = way(89.5 - np.arange(180)[:, None], (-179.5 + np.arange(360))[None] * np.ones((180, 1))); out = np.zeros((180, 360)); all_ = np.zeros((180, 360))
    for k, v in DAMP.items(): w = np.clip((1100 - far(G, AT[k])) / 900, 0, 1); w = w * w * (3 - 2 * w); out += w * w * v; all_ += w
    out = out / np.maximum(all_, 1)   # 二つの場所の間では、近い方へ寄る
    for (a, b), some in GROVES.items():
        for u, v, wide, by in some: w = np.exp(-(far(G, along(a, b, u, v)) / wide) ** 2); out = out * (1 - .6 * w) + by * w
    for k in CITIES: out *= np.clip((far(G, AT[k]) - 440) / 130, 0, 1)
    out *= np.clip((far(G, way(*np.float64(FIELD))) - 800) / 200, 0, 1)
    return out

# 前のセーブのために: 地面か、立つ物の変わった升 (1 升 1 ビット)。木と岩は区画ごとに番号が付くので、区画の届く 150 m まで広げる
def redrawn(m, m0, wet):
    G = way(89.5 - np.arange(180)[:, None], (-179.5 + np.arange(360))[None] * np.ones((180, 1))); hit = (np.abs(np.round(m * 255) - np.round(m0 * 255)) > 0) | (wet != 128); out = far(G, np.array([AT[k] for k in MOVED])) < 260
    out |= cKDTree(G[hit] * R).query(G * R)[0] < 150; return np.packbits(out)

if __name__ == "__main__":
    m, m0, area = land(); wet = np.clip(np.round(128 + damp() * 127), 1, 255).astype("u1"); redrawn(m, m0, wet).tofile(ROOT / "world/redrawn.bin"); np.stack([(m * 255).round().astype("u1"), wet]).tofile(ROOT / "world/earth.bin"); print("海 %.1f%% → %.1f%%" % ((area * (m0 < SHORE)).sum() * 100, (area * (m < SHORE)).sum() * 100))
