"""街の道を、実在の街の道の形から作る。
  uv run --with numpy --with pillow python -I world/streets.py <取得したデータを置く空のフォルダ>
街の中心から 345m ぶんの道を取り、街の平面座標 (x 東, z 南, m) に直して、次の三つを書き出す。
  world/streets.png   道の地図 (街ごとに 256 画素角。描くのは shaders/terrain.gdshader)
  world/fringe.png    街らしさと畑の絵 (街ごとに 128 画素角。同じく terrain.gdshader。作りは world/fringe.py)
  world/streets.json  道の網 (交差点と区間)、建物を建てられる空き地、街灯・並木・四隅のあけておく所 (gates。前に扉が立っていた。並びを変えないために残す)、守りの円、ならした台の縁
外れの道と家は、街ごとに違う形に間引く。間引いた家は半径を負に、街灯と並木は null にして、並びの番号を変えない (壊した記録の鍵になる)。
道のデータの出典: OpenStreetMap (c) OpenStreetMap contributors。Open Database License (ODbL) 1.0。この三つのファイルも同じ条件で使える。"""
import json, math, subprocess, sys, time
from pathlib import Path
sys.path.insert(0, str(Path(__file__).parent))
import numpy as np
from PIL import Image
from fringe import FAR, Fringe

# 街 -> [敷地の番号 (world/planet.gd の EARTH_CITIES の並び。乱数の種なので、街が減っても変えない), 緯度, 経度, 街の広さ (world/planet.gd の _plan_cities が決める半径。tests/towns.gd が確かめる),
#   ゲームの中の地形で、海か険しい山へ出る向き [東から南へ回る角度 (度), 片側の幅 (度)] …, 街並みを縁まで残す向き (度) …, 街並みが深く引っ込む向き [度, 幅] … (海辺では入り江になる)]。座標は、その街らしい道の形が見える中心街
CITIES = {"東京": (0, 35.6595, 139.7005, 250, [(234, 44), (45, 112)], [170], [(48, 17), (296, 14), (232, 12)]), "ニューヨーク": (1, 40.7580, -73.9855, 129, [(45, 37)], [], [(50, 20), (168, 15), (262, 12)]), "カイロ": (2, 30.0478, 31.2386, 248.5, [(270, 50)], [], [(262, 16), (35, 13)]),
    "パリ": (3, 48.8738, 2.2950, 248.8, [(172, 45), (105, 28), (240, 10)], [], [(150, 14), (268, 13)]), "リオデジャネイロ": (4, -22.9035, -43.1790, 198.9, [(67, 45)], [], [(78, 18), (300, 12)]), "シドニー": (5, -33.8688, 151.2093, 157.4, [(35, 44)], [], [(28, 18), (215, 14)])}
R, PLAZA, TILE, SPAN, COLS = 345.0, 40.0, 256, 680.0, 6   # 取る半径 / 中心の広場を巡る道の半径 / 地図の画素 / 地図の一辺(m) / 地図を並べる列
WIDE = {"motorway": 5.0, "trunk": 5.0, "primary": 5.0, "secondary": 3.6, "tertiary": 3.6}   # 道の半分の幅。ほかは 2.8
KINDS = "motorway|trunk|primary|secondary|tertiary|unclassified|residential|living_street|pedestrian"
CACHE = Path(sys.argv[1]); OUT = Path(__file__).parent

def fetch(lat, lon):
    f = CACHE / ("%.4f_%.4f.json" % (lat, lon))   # 場所で覚える。番号で覚えると、街を足し引きしたときに別の街のデータを読んでしまう
    if not f.exists():
        q = '[out:json][timeout:90];way["highway"~"^(%s)(_link)?$"](around:%d,%f,%f);out geom;' % (KINDS, R + 60, lat, lon)
        for wait in (0, 20, 60, 120):   # 続けて頼むと断られるので、間をあけて頼み直す
            time.sleep(wait + 6)
            if subprocess.run(["curl", "-sS", "--fail", "-A", "street-shape-baker", "--data-urlencode", "data=" + q, "https://overpass-api.de/api/interpreter", "-o", str(f)]).returncode == 0: break
            f.unlink(missing_ok=True)
    return json.loads(f.read_text())["elements"]

def graph(ways, lat0, lon0):
    """交差点 (x, z) と区間 (a, b, 半分の幅)。街の縁の外と、中心の広場の中は切り落とし、広場のまわりに円い道を足す"""
    pos, key, edges = [], {}, []
    def node(k, p):
        if k not in key: key[k] = len(pos); pos.append(p)
        return key[k]
    for w in ways:
        t = w.get("tags", {})
        if t.get("area") == "yes" or t.get("tunnel", "no") != "no" or "geometry" not in w: continue
        half = WIDE.get(t["highway"].replace("_link", ""), 2.8)
        pts = [((g["lon"] - lon0) * math.cos(math.radians(lat0)) * 111320.0, -(g["lat"] - lat0) * 110540.0) for g in w["geometry"]]
        for j in range(len(pts) - 1):
            a, b = np.array(pts[j]), np.array(pts[j + 1]); d = b - a; L2 = d @ d
            if L2 < .01 or max(np.hypot(*a), np.hypot(*b)) > R: continue
            # 広場の円と交わる所で切る
            B_, C_ = 2 * (a @ d), a @ a - PLAZA ** 2; disc = B_ * B_ - 4 * L2 * C_; cuts = [0.0, 1.0]
            if disc > 0: cuts += [t_ for t_ in ((-B_ - math.sqrt(disc)) / (2 * L2), (-B_ + math.sqrt(disc)) / (2 * L2)) if 0 < t_ < 1]
            cuts.sort()
            for t0, t1 in zip(cuts, cuts[1:]):
                if np.hypot(*(a + d * (t0 + t1) / 2)) < PLAZA or t1 - t0 < 1e-6: continue
                ends = []
                for t_, nid in ((t0, w["nodes"][j]), (t1, w["nodes"][j + 1])):
                    p = a + d * t_
                    ends.append(node(nid if t_ in (0.0, 1.0) else ("ring", round(math.atan2(p[1], p[0]), 3)), tuple(p)))
                if ends[0] != ends[1]: edges.append((ends[0], ends[1], half))
    for k in range(24): node(("ring", round(-math.pi + k * math.pi / 12 + .001, 3)), None)
    ring = sorted((k[1], i) for k, i in key.items() if isinstance(k, tuple) and k[0] == "ring")
    for a, i in ring: pos[i] = (math.cos(a) * PLAZA, math.sin(a) * PLAZA)
    for (a0, i0), (a1, i1) in zip(ring, ring[1:] + ring[:1]):
        if i0 != i1: edges.append((i0, i1, 3.6))
    return np.array(pos), sorted(set((min(a, b), max(a, b), h) for a, b, h in edges))

def near(P, A, D, H):
    """点 P から、いちばん近い道について [縁までの距離(道の中は負), 中心線のいちばん近い点への向きと距離, その区間の番号]"""
    L2 = (D * D).sum(1); best = np.full(len(P), 1e9); mid = np.zeros((len(P), 2)); idx = np.zeros(len(P), int)
    for s in range(0, len(P), 2048):
        p = P[s:s + 2048, None, :] - A[None]; t = np.clip((p * D[None]).sum(2) / L2[None], 0, 1)
        v = t[..., None] * D[None] - p; e = np.linalg.norm(v, axis=2) - H[None]; k = e.argmin(1); r = np.arange(len(k))
        best[s:s + 2048] = e[r, k]; mid[s:s + 2048] = v[r, k]; idx[s:s + 2048] = k
    return best, mid, idx

def spans(pos, edges): A = pos[[e[0] for e in edges]]; return A, pos[[e[1] for e in edges]] - A, np.array([e[2] for e in edges])

def survey(no, lat, lon):
    """街の全部の道と空き地と街灯。まだ間引かない"""
    pos, edges = graph(fetch(lat, lon), lat, lon); rng = np.random.default_rng(no); A, D, H = spans(pos, edges)
    yaw = lambda j: math.atan2(-D[j, 1], D[j, 0])   # 建物の辺を、道の向きにそろえる回転
    # あけておく所: 中心を囲む四隅の、道ばたの歩道に立てる
    c = np.arange(-90, 90.1, 1.5); gx, gz = np.meshgrid(c, c); W = np.stack([gx.ravel(), gz.ravel()], 1); e, m, k = near(W, A, D, H); ok = (np.abs(e - 1.0) < .35) & (np.hypot(W[:, 0], W[:, 1]) > PLAZA + 8)
    gates = []
    for sx, sz in ((-1, -1), (1, -1), (-1, 1), (1, 1)):
        j = np.where(ok, np.hypot(W[:, 0] - sx * 55.6, W[:, 1] - sz * 21.6), 1e9).argmin(); gates.append((W[j, 0], W[j, 1], yaw(k[j])))
    # 空き地: 道から離れた所へ、広い順に円を詰める [x, z, 半径, 向き]
    c = np.arange(-R, R + .1, 5.0); gx, gz = np.meshgrid(c, c); P = np.stack([gx.ravel(), gz.ravel()], 1); rr = np.hypot(P[:, 0], P[:, 1]); P = P[(rr < R - 10) & (rr > PLAZA + 8)]
    e, m, k = near(P, A, D, H); room = np.minimum(e - 2.0, 13.0); lots = [(g[0], g[1], 2.5, 0.0) for g in gates]
    for j in np.argsort(-room):
        if room[j] < 4.5: break
        L = np.array(lots); r = min(room[j], (np.hypot(L[:, 0] - P[j, 0], L[:, 1] - P[j, 1]) - L[:, 2] - 1.0).min())
        if r >= 4.5: lots.append((P[j, 0], P[j, 1], r, yaw(k[j])))
    lots = lots[4:]
    # 街灯と並木: 道ばたに、道の両側へ振り分けて
    lamps, trees = [], []
    for j in range(len(edges)):
        L = np.hypot(*D[j]); nrm = np.array((-D[j, 1], D[j, 0])) / L
        for out, step, off in ((lamps, 40.0, .8), (trees, 22.0, 1.2)):
            for _ in range(int(L / step + rng.random())):
                side = 1 if (out is lamps) == (rng.random() < .5) else -1
                out.append(tuple(A[j] + D[j] * rng.random() + nrm * side * (H[j] + off)) + (math.atan2(nrm[0] * side, nrm[1] * side),))   # 街灯の腕 (-Z) を道へ向ける
    def clear(items, lo):
        if not items: return []
        Q = np.array(items); e, m, k = near(Q[:, :2], A, D, H); r = np.hypot(Q[:, 0], Q[:, 1])
        return [q for q, d, c in zip(items, e, r) if d > lo and PLAZA + 4 < c < R - 10 and all(math.hypot(q[0] - g[0], q[1] - g[1]) > 3 for g in gates)]
    flat = lambda rows, n: [round(float(v), 2 if c >= n else 1) for row in rows for c, v in enumerate(row)]
    return {"n": flat(pos, 9), "e": [v for a, b, h in edges for v in (a, b, h)], "lots": flat(lots, 3), "lamps": flat(clear(lamps, .5), 2), "trees": flat([t[:2] for t in clear(trees, .8)], 9), "gates": flat(gates, 2)}

def fray(i, no, size, wet, toward, bays, m, atlas, rim):
    """外れの道と家を間引き、残った道だけで地図を描く"""
    rows = lambda key, n: np.array(m[key], float).reshape(-1, n); rad = np.radians; f = Fringe(size, no, toward=rad(toward), wet=[tuple(rad(q)) for q in wet], bays=[tuple(rad(q)) for q in bays])
    pos, edges = f.roads(rows("n", 2), [(int(a), int(b), h) for a, b, h in rows("e", 3)]); A, D, H = spans(pos, edges); gap = lambda P: near(P, A, D, H)[0]; ang = np.arctan2(D[:, 1], D[:, 0])
    # 道の地図: R・G 中心線のいちばん近い点へのずれ (x, z。±16m。なめらかに補間して読む), B いちばん近い交差点までの距離 (0〜32m), A 道の幅の種類 (上位2ビット) と道の向き (下位6ビット。0〜180度を64等分)。A は補間せずに読む
    c = (np.arange(TILE) + .5) / TILE * SPAN - SPAN / 2; gx, gz = np.meshgrid(c, c); e, off, k = near(np.stack([gx.ravel(), gz.ravel()], 1), A, D, H)
    deg = np.bincount(np.array([e_[:2] for e_ in edges]).ravel(), minlength=len(pos)); J = pos[deg >= 3]; G = np.stack([gx.ravel(), gz.ravel()], 1)   # 三つ以上の道が集まる所が交差点
    jd = np.min([np.hypot(G[:, 0] - q[0], G[:, 1] - q[1]) for q in J], 0) if len(J) else np.full(len(G), 99.0)
    px = np.stack([off[:, 0] / 32 + .5, off[:, 1] / 32 + .5, jd / 32], 1); code = np.searchsorted([3.2, 4.3], H[k]) * 64 + np.floor((ang[k] % math.pi) / math.pi * 64).astype(int) % 64
    atlas[(i // COLS) * TILE:(i // COLS + 1) * TILE, (i % COLS) * TILE:(i % COLS + 1) * TILE] = np.dstack([(np.clip(px, 0, 1) * 255 + .5).astype("u1").reshape(TILE, TILE, 3), code.astype("u1").reshape(TILE, TILE)])
    lots = rows("lots", 4); lots = lots[np.hypot(lots[:, 0], lots[:, 1]) <= size - 18]; on = f.stays(lots[:, :2], gap(lots[:, :2]), lots[:, 2]); homes = lots[on].copy(); lots[~on, 2] *= -1
    guard = round(max(np.hypot(homes[:, 0], homes[:, 1]) + homes[:, 2]) + 5, 1); r = np.hypot(pos[:, 0], pos[:, 1])   # 守りの円: 家がみな収まる、いちばん小さな円
    brink = f.brink([(x, z, q) for x, z, q, _ in homes] + [(x, z, 6) for (x, z), q in zip(pos, r) if q < guard]); flat = lambda P: np.hypot(P[..., 0], P[..., 1]) < np.interp(np.degrees(np.arctan2(P[..., 1], P[..., 0])) % 360, np.arange(73) * 5, np.append(brink, brink[0])) - 4
    plots = f.fields(pos, edges, gap, homes, START if no == 0 else ()); rim[:, i * PIX:(i + 1) * PIX] = f.paint(PIX, SPAN, plots)
    def beside(key, n, edge):   # 道が残った所の街灯と並木だけを残す
        q = rows(key, n); q = q[np.hypot(q[:, 0], q[:, 1]) < size - edge]; stay = (gap(q[:, :2]) < 2.2) & (f.at(q[:, :2]) > (.35 if key == "lamps" else .1)) & flat(q[:, :2]) & (np.hypot(q[:, 0], q[:, 1]) < guard - 3); return [round(v, 2) if s else None for r, s in zip(q.tolist(), stay) for v in r]
    walk = [e for e in edges if flat(pos[list(e[:2])]).all() and max(r[list(e[:2])]) < guard]; skirt = round(min(FAR + 4, max(r.max(), max((math.hypot(q[0], q[1]) + math.hypot(q[2], q[3]) for q in plots), default=0)) + 6), 1)   # walk: 住人と車が通う、平らな所の道
    return {"tile": i, "radius": size, "guard": guard, "skirt": skirt, "brink": [round(v, 1) for v in brink.tolist()], "n": [round(v, 1) for v in pos.ravel().tolist()], "e": [v for e in walk for v in e], "lots": [round(v, 2) for v in lots.ravel().tolist()], "lamps": beside("lamps", 3, 14), "trees": beside("trees", 2, 16), "gates": m["gates"],
        **f.maps(skirt * 2 + 16, SPAN, gap, homes, plots)}, len(plots)

START = [(-306, 88, 70), (-245, 68, 40)]   # 旅の始まりに立つ所 (core/main.gd の FROM) と、街までの手前。草と花のまま残す
PIX = 128   # 境目の絵の、街ごとの画素
kept = CACHE / "survey.json"; full = json.loads(kept.read_text()) if kept.exists() else {name: survey(*at[:3]) for name, at in CITIES.items()}; kept.write_text(json.dumps(full))
atlas = np.zeros((math.ceil(len(CITIES) / COLS) * TILE, COLS * TILE, 4), "u1"); atlas[..., :2] = 255; rim = np.zeros((PIX, len(CITIES) * PIX, 3), "u1"); data = {}
for i, (name, at) in enumerate(CITIES.items()):
    data[name], plots = fray(i, at[0], *at[3:], full[name], atlas, rim); m = data[name]; print(i, name, "区間", len(full[name]["e"]) // 3, "→", len(m["e"]) // 3, "家", len(m["lots"]) // 4, "→", sum(r > 0 for r in m["lots"][2::4]), "街灯", len(m["lamps"]) // 3 - m["lamps"][::3].count(None), "畑", plots, "広さ", at[3], "円", m["guard"], "すそ", m["skirt"], "台", min(m["brink"]), max(m["brink"]))
Image.fromarray(atlas, "RGBA").save(OUT / "streets.png", optimize=True); Image.fromarray(rim, "RGB").save(OUT / "fringe.png", optimize=True)
(OUT / "streets.json").write_text(json.dumps(data, ensure_ascii=False, separators=(",", ":")))
