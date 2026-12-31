"""街の境目を、野へほどく。街ごとに違う形の「街らしさ」(1 街なか 〜 0 野) を作り、外れの道と空き地を間引き、野の先まで数本の道を伸ばし、道ばたに畑と空き地を散らす。
world/streets.py が使う。ならした敷地 (radius) の中だけに家を建て、敷地の外では、道と畑が元の野の起伏に沿う。"""
import base64, heapq, math
import numpy as np

GRID, CELL, FAR = 64, 8.0, 336.0   # 街らしさの地図の一辺の升 / 草木を置かない升の一辺 (m) / 道の地図の端 (m)
step = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))

class Fringe:
    def __init__(s, radius, seed, deep=.46, toward=(), wet=(), bays=()):
        """deep: いちばん深い入り江が、縁から中心へどこまで入るか (半径に対する割合)。toward: 街並みを縁の近くまで残す向き / wet: 海か険しい山へ出るので、野の先まで道を伸ばさない向き / bays: 街並みが深く引っ込む向き (どれもラジアン)"""
        s.wet = wet; s.R, s.rng = radius, np.random.default_rng(seed * 7919 + 5); a = np.linspace(0, math.tau, 720, endpoint=False); w = np.zeros(720)
        for k in range(2, 10): w += s.rng.normal(0, 1 / k ** .7) * np.cos(k * a + s.rng.uniform(0, math.tau))
        w = (w - w.min()) / (w.max() - w.min())
        for t in toward: w = np.maximum(w, np.exp(-(((a - t + math.pi) % math.tau - math.pi) / .3) ** 2) * .95)
        s.lim = radius * .86   # 家は、ここまで
        deep *= min(1, max(.62, radius / 230)); s.edge = 1 - deep * (1 - w) ** 1.15   # 向きごとの、街の縁までの割合
        for t, w in bays: s.edge = np.minimum(s.edge, 1 - .5 * np.exp(-(((a - t + math.pi) % math.tau - math.pi) / w) ** 2 / 2))
        s.mesh = s.rng.random((40, 40)); s.fine = s.rng.random((40, 40))
    def _noise(s, P, size, mesh):   # なめらかな、まだらの模様 (0〜1)
        q = P / size + 400.0; i = np.floor(q).astype(int); f = q - i; f = f * f * (3 - 2 * f); g = lambda dx, dz: mesh[(i[:, 1] + dz) % 40, (i[:, 0] + dx) % 40]
        return (g(0, 0) * (1 - f[:, 0]) + g(1, 0) * f[:, 0]) * (1 - f[:, 1]) + (g(0, 1) * (1 - f[:, 0]) + g(1, 1) * f[:, 0]) * f[:, 1]
    def at(s, P):
        P = np.atleast_2d(np.asarray(P, float)); r = np.hypot(P[:, 0], P[:, 1]); e = s.rim(P)
        u = r / e + (s._noise(P, 62, s.mesh) - .5) * .42 + (s._noise(P, 24, s.fine) - .5) * .16
        return np.maximum(step(1.0, .56, u), step(76, 58, r)) * step(s.lim, s.lim - 26, r)   # 中心の広場のまわりは、小さな街でも街なか

    def rim(s, P): return s.R * s.edge[(np.arctan2(P[:, 1], P[:, 0]) / math.tau * 720).astype(int) % 720]   # その向きの、街並みの縁までの距離
    def dry(s, P):
        a = np.arctan2(P[..., 1], P[..., 0]); return np.all([np.abs((a - t + math.pi) % math.tau - math.pi) > w for t, w in s.wet], 0) if s.wet else np.ones(a.shape, bool)
    def roads(s, pos, edges):
        """外れの道を間引く。街なかの道はみな残し、外へは、数本だけが違う長さで伸びて途切れる。そのうち四本ほどは、敷地を出て野の先まで続く"""
        n = len(pos); r = np.hypot(pos[:, 0], pos[:, 1]); own = s.at(pos); out = s.rim(pos); adj = [[] for _ in range(n)]; dry = s.dry(pos); end = np.where(dry, FAR, s.R + 34)   # 海へ落ちる向きの道は、浜で終わる
        for j, (a, b, h) in enumerate(edges):
            if r[a] < end[a] and r[b] < end[b]: L = float(np.hypot(*(pos[a] - pos[b]))) * (.6 if h > 3 else 1); adj[a].append((b, L, j)); adj[b].append((a, L, j))
        keep = {j for j, (a, b, h) in enumerate(edges) if min(own[a], own[b]) > .5}
        core = {k for j in keep for k in edges[j][:2]}; far = [math.inf] * n; by = [None] * n; heap = [(0.0, k) for k in core]
        for k in core: far[k] = 0.0
        heapq.heapify(heap)
        while heap:
            d, k = heapq.heappop(heap)
            if d > far[k]: continue
            for m, L, j in adj[k]:
                if d + L < far[m]: far[m] = d + L; by[m] = (k, j); heapq.heappush(heap, (d + L, m))
        turn = np.arctan2(pos[:, 1], pos[:, 0]); long = []   # 野の先まで行く道: 遠くて、回り道の少ない端から、向きを離して選ぶ
        for k in sorted((k for k in range(n) if far[k] < math.inf and r[k] > (min(s.R + 45, FAR - 45) if dry[k] else s.R + 6)), key=lambda k: far[k] - 1.5 * r[k]):
            if len(long) < 4 and all(abs((turn[k] - turn[q] + math.pi) % math.tau - math.pi) > .9 for q in long): long.append(k)
        tips = [k for k in range(n) if 20 < far[k] < math.inf and r[k] < min(s.lim, 1.25 * out[k])]; s.rng.shuffle(tips); chosen = []
        for k in tips:   # 伸ばす道の先。隣どうしは離す
            if len(chosen) >= 6 + s.R / 22: break
            if all(np.hypot(*(pos[k] - pos[q])) > 40 for q in chosen): chosen.append(k)
        for k in chosen + long:
            while by[k]: keep.add(by[k][1]); k = by[k][0]
        for j, (a, b, h) in enumerate(edges):   # 街なかのすぐ外の横道は、まばらに残る
            if j not in keep and min(far[a], far[b]) < 45 and max(r[a], r[b]) < s.lim and s.rng.random() < .35 * (own[a] + own[b]): keep.add(j)
        while True:   # 街なかにつながらない切れ端と、短すぎる枝を落とす
            link = {}
            for j in keep: a, b, _ = edges[j]; link.setdefault(a, []).append((b, j)); link.setdefault(b, []).append((a, j))
            seen, todo = set(core), list(core)
            while todo:
                for m, _ in link.get(todo.pop(), ()):
                    if m not in seen: seen.add(m); todo.append(m)
            drop = {j for j in keep if edges[j][0] not in seen}
            for k, near in link.items():
                if len(near) == 1 and k not in core and k in seen:
                    m, j = near[0]; run = float(np.hypot(*(pos[k] - pos[m]))); at, last = m, j
                    while len(link[at]) == 2 and at not in core and run < 16: m2, j2 = next(q for q in link[at] if q[1] != last); run += float(np.hypot(*(pos[at] - pos[m2]))); at, last = m2, j2
                    if run < 16: drop.add(j)
            if not drop: break
            keep -= drop
        out = [e for j, e in enumerate(edges) if j in keep]; used = sorted({k for e in out for k in e[:2]}); new = {k: i for i, k in enumerate(used)}
        return pos[used], [(new[a], new[b], h) for a, b, h in out]

    def stays(s, P, gap, size):
        """空き地に家を残すか。gap は、残った道の縁までの距離。街らしさが薄いほどまばらになり、外れでは道ばたと、野の中の一軒家だけになる"""
        r = np.hypot(P[:, 0], P[:, 1]); c = s.at(P); luck = s.rng.random(len(c)); far = step(s.lim, s.R * .5, r)
        return (r + size < np.minimum(s.lim, s.rim(P) * 1.32)) & (((c > .55) & (gap < 45)) | ((gap < 26) & (luck < .16 + .3 * far + c * 1.5)) | ((gap < 70) & (luck < .1 * far)))
    def fields(s, pos, edges, gap, lots, bare=()):
        """道ばたと、家のまわりの畑と空き地: [x, z, 半分の幅, 半分の奥行き, 向き, 種類 (0 青い作物 / 1 実った麦 / 2 すいた土 / 3 空き地)]。街から離れるほどまばらになる。bare: 畑を置かず、草の野のまま残す所 [x, z, 半径] …"""
        out = []; A = np.array([pos[a] for a, b, h in edges]); D = np.array([pos[b] for a, b, h in edges]) - A; L = np.hypot(D[:, 0], D[:, 1]); most = 12 + s.R / 9
        for _ in range(4000):
            if len(out) >= most: break
            j = s.rng.choice(len(edges), p=L / L.sum()); w, d = s.rng.uniform(12, 30), s.rng.uniform(8, 19); way = D[j] / L[j]; side = np.array((-way[1], way[0])) * s.rng.choice((-1, 1))
            c = A[j] + D[j] * s.rng.random() + side * (edges[j][2] + 3 + d + (s.rng.random() < .35) * s.rng.uniform(d, d * 2.6)); r = math.hypot(*c)
            if s.at(c)[0] > .3 or r > FAR - 20 or not s.dry(c[None])[0] and r > s.R or s.rng.random() < step(s.R * .8, FAR + 40, r) or any(math.hypot(c[0] - q[0], c[1] - q[1]) < q[2] + math.hypot(w, d) for q in bare): continue
            u, v = np.meshgrid(np.linspace(-1, 1, 7), np.linspace(-1, 1, 5)); Q = c + np.outer(u.ravel() * w, way) + np.outer(v.ravel() * d, side)
            if gap(Q).min() < 1.5 or any(np.min(np.hypot(Q[:, 0] - q[0], Q[:, 1] - q[1])) < q[2] + 1.5 for q in lots) or any(math.hypot(c[0] - q[0], c[1] - q[1]) < math.hypot(w, d) * .8 + math.hypot(q[2], q[3]) * .8 for q in out): continue
            out.append((c[0], c[1], w, d, math.atan2(way[1], way[0]), 3 if s.at(c)[0] > .06 and s.rng.random() < .5 else int(s.rng.integers(0, 3))))
        return out
    def brink(s, things, n=72):
        """ならした土の台の縁: 向きごとに、家と道がのる所までの半径。街並みの引っ込んだ向きでは台も引っ込み、海辺の街の岸が、入り江と岬になる"""
        a = np.arange(n) * math.tau / n; out = np.full(n, 78.0)
        for x, z, r in things:
            q = math.hypot(x, z); wide = math.asin(min(1, (r + 14) / max(q, r + 15))) + math.tau / n; out = np.where(np.abs((a - math.atan2(z, x) + math.pi) % math.tau - math.pi) < wide, np.maximum(out, q + r + 10), out)
        far = out.copy(); soft = np.array([.06, .12, .2, .24, .2, .12, .06])
        for _ in range(2): far = np.maximum(out, sum(np.roll(far, i - 3) * k for i, k in enumerate(soft)))
        return np.minimum(far, s.R + 10)
    def paint(s, size, span, fields):
        """描く側が読む絵: R 街らしさ、G 畑の縁までの隔たり (.5 が縁、1 で 8m 内側)、B いちばん近い畑の種類 (上位2ビット) と、うねの向き (下位6ビット)"""
        c = (np.arange(size) + .5) / size * span - span / 2; gx, gz = np.meshgrid(c, c); Q = np.stack([gx.ravel(), gz.ravel()], 1); best = np.full(len(Q), 99.0); code = np.zeros(len(Q), int)
        for x, z, w, d, t, kind in fields:
            p = Q - (x, z); u = np.abs(p @ (math.cos(t), math.sin(t))) - w; v = np.abs(p @ (-math.sin(t), math.cos(t))) - d; e = np.maximum(u, v); near = e < best; best[near] = e[near]; code[near] = kind * 64 + int((t % math.pi) / math.pi * 64) % 64
        return np.stack([s.at(Q) * 255 + .5, np.clip(.5 - best / 16, 0, 1) * 255 + .5, code], 1).astype("u1").reshape(size, size, 3)
    def maps(s, span, wide, gap, lots, fields):
        """遊びの側が読む二枚の地図。full: 野の草木を置かない升 (道と家と畑と、敷きつめた街なか)。cover: 街らしさ。道も家もない所まで舗装が広がらないよう、近くに何もなければ下げる"""
        def look(side, n):
            c = (np.arange(n) + .5) / n * side - side / 2; gx, gz = np.meshgrid(c, c); Q = np.stack([gx.ravel(), gz.ravel()], 1); near = np.minimum(gap(Q), np.hypot(Q[:, 0], Q[:, 1]) - 40)   # まん中の広場 (半径 40 m) は、道も家もないが敷石
            for q in lots: near = np.minimum(near, np.hypot(Q[:, 0] - q[0], Q[:, 1] - q[1]) - q[2])
            return Q, near, s.at(Q) * step(26, 7, near)
        n = math.ceil(span / CELL); Q, near, own = look(n * CELL, n); full = (near < 4) | (own > .88); pack = lambda b: base64.b64encode(b.tobytes()).decode()
        for x, z, w, d, t, kind in fields: p = Q - (x, z); full |= (np.abs(p @ (math.cos(t), math.sin(t))) < w + 1) & (np.abs(p @ (-math.sin(t), math.cos(t))) < d + 1)
        return {"cells": n, "full": pack(np.packbits(full, bitorder="little")), "across": wide, "cover": pack((look(wide, GRID)[2] * 255 + .5).astype("u1"))}
