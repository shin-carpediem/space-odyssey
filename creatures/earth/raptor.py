"""人を背に乗せて飛ぶ、大きな海辺のワシの体と塗り。 uv run --with numpy --with scipy --with scikit-image --with fast-simplification --with xatlas --with pillow python creatures/earth/raptor.py
大きさ1で、翼を広げて約 2.4m (本物の大きさ)。ゲームでは何倍にもして使うので、背から見える首すじ・背・翼の上は、絵ではなく一枚ずつの羽で葺く"""
import sys
sys.dont_write_bytecode = True
from parts import *
from animals import QUILL, plume, contour

VANE = lambda u: np.minimum(1, .62 + 1.1 * u)   # 体をおおう羽: 幅だけ。先の丸みと、ほつれた縁は shaders/feather.gdshader が切る
STEM = lambda u: np.minimum(1, .12 + 2.2 * u)   # 重なりのうすい所の羽: 根もとが細く、角が見えない
FINGER = lambda u: np.where(u < .42, .75 + .6 * u, mix(1.0, .56, smooth(.42, .62, u))) * np.clip((1.02 - u) * 9, .02, 1) ** .6   # 初列風切: 中ほどから急に細くなり、広げた指のようにすき間があく

RES = 1024   # 絵の一辺。羽の縁と羽枝はシェーダーが描く
def down(base, tip, rim, veil=.5):   # 体をおおう、やわらかな羽の見本。軸はほとんど見えず、縁だけ淡くほどける
    a, b, e = rgb(base), rgb(tip), rgb(rim)
    def f(u, v): r = np.hypot(u * .92, np.clip((v - .55) / .45, 0, 1)); c = mix(a, b, smooth(.15, .85, v)[:, None]); c = lay(c, e, smooth(.55, 1.0, r) * smooth(.35, .8, v) * veil); return c * (1 + .06 * np.sin((v * 30 - np.abs(u) * 9) * 6.28) - .10 * smooth(.09, .0, np.abs(u)))[:, None]
    return f

def eagle():
    """尾の白い、海辺の大きなワシ。暗い褐色の体、麦わら色の首すじ、大きな鉤形の黄色いくちばし、七本の指のような翼の先"""
    b = Body((.10, -.50), 2.3, .18, .0066, 4200, 900, RES); b.skip, b.thick, b.soft = 9, 3.2, .42; r = np.random.default_rng(11)
    body = b.torso([(-.33, .090, -.070, .082), (-.23, .128, -.135, .135), (-.05, .140, -.165, .158), (.14, .115, -.132, .134), (.31, .072, -.072, .090), (.44, .040, -.022, .056), (.50, .024, -.006, .03)], .03)
    b.bone("neck", "root", (0, .115, -.215)); neck = b.tube([(0, .100, -.485, .052, .056), (0, .088, -.425, .052, .058), (0, .070, -.355, .070, .078), (0, .048, -.28, .098, .102), (0, .015, -.19, .125, .130)], ["head", "neck", "neck", "neck", "root"], "body", .03)
    h = Head(b, (.112, -.435), 6, .185, hinge=(0, .09, -.445)); h.skull([(0, .29, -.30, .32), (.24, .385, -.37, .425), (.50, .375, -.34, .400), (.72, .29, -.26, .270), (.84, .22, -.20, .18)], k=.035); crown = b.parts[-1][0]
    h.rod([(0, .70, .0, .155, .215), (0, .96, .01, .118, .205), (0, 1.20, -.02, .088, .170), (0, 1.36, -.085, .056, .115), (0, 1.43, -.19, .028, .060), (0, 1.425, -.285, .008, .018)], "beak", .012); h.rod([(0, .74, -.15, .10, .050), (0, 1.05, -.175, .070, .040), (0, 1.26, -.175, .030, .022)], "beak", .014)
    h.rod([(.0, 1.34, -.165, .05, .007), (.055, 1.12, -.118, .05, .008), (.125, .72, -.105, .05, .009)], "mouth", .008, True); h.lump((.082, .95, .055), (.018, .035, .022), "nostril", .006, True)
    h.lump((.325, .56, .225), (.125, .040, .22), k=.045, yaw=-14, tilt=6); h.eye((.292, .56, .085), .098, (.84, .52, .02), 6, .74, 1.24, 1.08)   # 目の上にかぶさる骨の庇
    # 翼: 上腕・前腕・手の三つの骨。前の縁だけ肉があり、あとは羽
    w = b.bone("wing_R", "root", (.10, .070, -.09)); f = b.bone("fore_R", w, (.36, .092, -.125)); t = b.bone("tip_R", f, (.68, .078, -.165)); bone = lambda x: w if x < .35 else f if x < .67 else t
    arm = b.tube([(.04, .050, -.03, .165, .042), (.18, .085, -.075, .140, .042), (.36, .095, -.115, .112, .034), (.52, .090, -.145, .092, .028), (.68, .078, -.150, .078, .023), (.80, .070, -.125, .054, .016), (.90, .064, -.092, .030, .010), (.97, .060, -.062, .012, .006)], ["root", w, f, f, t, t, t, t], "wing", .035, side=(0, 0, 1), flat=True)
    # 三つめの数は、先へ向かう縁のほどけ方。体の羽は 1 で丸く切れ、風切羽は小さくして、形のまま縁だけが少しほつれる
    b.swatch = {"sec": (plume("3b2e25", "2a221c", "4a392d", .93, shaft="55463a"), 0, .19, .5), "prim": (plume("3a2e27", "1c1815", "14110f", .5, shaft="4a3e34"), .20, .50, .5), "tail": (plume("b9ac98", "e9e6de", "f4f2ec", .6, shaft="b9b09f"), .51, .68, .5), "cov": (down("30251d", "49382b", "715a44", .55), .69, .80, 1), "nape": (down("6a5440", "a38a68", "cdb993", .6), .81, .87, 1), "mantle": (down("3f3126", "6a533e", "947a5a", .6), .88, .93, 1), "leg": (down("33261d", "4a3829", "5d4937"), .94, .99, 1)}
    for i in range(15): x = .075 + i * .042; L = .375 - .0011 * (i - 5) ** 2; b.blades.append((bone(x), [(x, .052, .0 - .10 * smooth(.2, .6, x)), (x + .008, .057, .16), (x + .014, .048, L)], .037, (0, 1, .1), "sec", True, QUILL, .05))
    for i in range(10):
        u = i / 9; a = V(.69 + .25 * u, .056 - .006 * u, -.10 + .030 * u); ang = mix(.02, 1.26, u ** .9); L = mix(.37, .47, np.sin(np.pi * min(u * .7 + .15, 1))); d = V(np.sin(ang), -.03, np.cos(ang)); b.blades.append((t, [a, a + d * L * .5 + V(0, .010, 0), a + d * L + V(0, .030 * u, 0)], .036 - .005 * u, (0, 1, .02 + .05 * u), "prim", True, FINGER if i > 2 else QUILL, .05))
    for row, (z, L, wide, lift, n) in enumerate(((.045, .150, .030, .020, 19), (.085, .165, .036, .012, 18))):   # 雨覆: 風切羽の根もとに重なる大きな二列。後ろの列は下に敷き、翼を振り上げてもすき間を見せない
        for i in range(n):
            x = .07 + (i + .5 * (row % 2)) * ((.84 - .035 * row) / n); k = smooth(.55, .95, x); zz = z - .075 * smooth(.2, .62, x) + .055 * k; yy = .066 + lift * (1 - .55 * k) + .014 * np.sin(np.pi * min(x / .7, 1)); q = .42 * k + r.normal(0, .03); l = L * (1 - .25 * k) * r.uniform(.92, 1.08); d = V(np.sin(q), 0, np.cos(q))
            b.blades.append((bone(x), [(x, yy - .024, zz), V(x, yy + .002, zz) + d * l * .5, V(x, yy - .004, zz) + d * l], wide, (r.normal(0, .06), 1, .15), "cov", True, STEM, .03))
    arms = len(b.blades)
    for row, at in enumerate(np.linspace(.94, -.97, 15)):   # その前は、腕の肉の上を前の縁まで葺く。前ほど小さい
        if at > .45: continue   # 後ろの縁の近くは、縁を回りこんで根もとが浮く。下の back_ の長い羽がおおう
        n = 29 + row
        for i in range(n):
            j = np.clip((i + .5 * (row % 2)) / n * .93 + .01, 0, 1) * (len(arm.c) - 1); m, e = int(j), j - int(j); c = mix(arm.c[m], arm.c[min(m + 1, len(arm.c) - 1)], e); w2 = mix(arm.r[m], arm.r[min(m + 1, len(arm.r) - 1)], e); over = max(abs(at) * w2[0] - w2[0] + w2[1], 0); y = np.sqrt(max(w2[1] ** 2 - over ** 2, 0)); swell = .020 * smooth(.30, .06, c[0]); p0 = c + V(0, y + swell + .002, at * w2[0])
            k = smooth(.55, .95, c[0]); q = .42 * k + r.normal(0, .05); l = mix(.080, .042, (row / 14)) * (1 - .3 * k) * r.uniform(.9, 1.1); d = V(np.sin(q), .10 * (at < -.6) - .03, np.cos(q)); b.blades.append((bone(c[0]), [p0 - d * .012, p0 + d * l + V(0, .009, 0)], mix(.0185, .0120, row / 14) * (1 - .25 * k), (r.normal(0, .06), 1, -.5 * (at < -.7)), "mantle" if r.random() < .10 + .25 * (c[0] < .16) else "cov", True, VANE, .03))
    for row, th in enumerate((78, 98, 120, 145)):   # 前の縁から下へ回りこむ列
        for i in range(50):
            j = (i + .5 * (row % 2)) / 50 * .92 * (len(arm.c) - 1) + .2; m, e = int(j), j - int(j); c = mix(arm.c[m], arm.c[m + 1], e); w2 = mix(arm.r[m], arm.r[m + 1], e); p0 = c + V(0, w2[1] * np.cos(np.radians(th)), -w2[0] * np.sin(np.radians(th))); q = .75 + r.normal(0, .08); l = .050 * r.uniform(.85, 1.15) * (1 - .3 * smooth(.55, .95, c[0])); b.blades.append((bone(c[0]), [p0, p0 + V(np.sin(q), -.2, np.cos(q)) * l], .013, (0, 1, 0), "cov", True, VANE, .03))
    arms = range(arms, len(b.blades))
    for i in range(16): x = .09 + i * .052; k = smooth(.55, .95, x); a = V(x, .040, -.06 - .055 * smooth(.2, .62, x) + .05 * k); d = V(np.sin(.4 * k), 0, np.cos(.4 * k)); b.blades.append((bone(x), [a, a + d * .08 - V(0, .004, 0), a + d * .16 + V(0, .008, 0)], .034, (0, -1, .1), "cov", True, VANE, .03))
    tl = b.bone("tail", "root", (0, .02, .43))
    for i in range(6): ang = .04 + i * .115; a = V(.006 + .008 * i, .022 - .001 * i, .42); d = V(np.sin(ang), -.03, np.cos(ang)); L = .40 - .012 * i; b.blades.append((tl, [a, a + d * L * .5 + V(0, .008, 0), a + d * L], .044, (0, 1, .05), "tail", True, QUILL, .06))
    # 首すじと背を葺く羽。頭から尾へ流れ、後ろの羽に前の羽が重なる
    furs = len(b.blades)
    def thatch(tube, us, step, L, wide, key, bones, lift=.008, top=0, low=178):   # 下を向く側は、背から見えないので、間をあけて広い羽にする
        for j, u in enumerate(us):
            for g in np.arange(top + step * (.4 + .5 * (j % 2)), low, step):
                broad = 1.0
                if g > 112:
                    if (j + int(g / step)) % 2: continue
                    broad = 1.7
                p, n = tube.edge(np.clip(u + r.normal(0, .008), 0, 1), g + r.normal(0, step * .16)); q, _ = tube.edge(min(u + .04, 1), g); d = unit(q - p) if np.linalg.norm(q - p) > 1e-6 else V(0, 0, 1); d = unit(d + n * .06 + np.cross(n, d) * r.normal(0, .10)); l = L(u) * r.uniform(.80, 1.18); b.blades.append((bones(u), [p - n * .005, p + d * l + n * lift * r.uniform(.6, 1.3)], wide(u) * broad * r.uniform(.85, 1.15), n, key(u, g), True, VANE, .03))
    nape = lambda u, g: "mantle" if r.random() < smooth(.45, .85, u) else "nape"; back = lambda u, g: "mantle" if r.random() < mix(.55, .12, smooth(.0, .5, u)) else "cov"
    thatch(neck, np.linspace(.02, .99, 34), 8, lambda u: mix(.040, .066, u), lambda u: mix(.0072, .0120, u), nape, lambda u: "head" if u < .22 else "neck" if u < .72 else "root", .006)
    thatch(crown, np.linspace(.0, .97, 22), 9, lambda u: mix(.018, .040, u), lambda u: mix(.0042, .0070, u), lambda u, g: "nape", lambda u: "head", .003, 0, 150)
    thatch(body, np.linspace(.08, .96, 31), 8, lambda u: .072, lambda u: .0135, back, lambda u: "root", .007, 0, 84)   # 背
    thatch(body, np.linspace(.12, .60, 18), 6, lambda u: .066, lambda u: .0125, back, lambda u: "root", .009, 0, 34)   # いちばんよく見える、背のまん中
    thatch(neck, np.linspace(.84, 1.0, 9), 6, lambda u: .066, lambda u: .0125, lambda u, g: "mantle" if r.random() < .5 else "cov", lambda u: "root", .008, 0, 110); thatch(body, np.linspace(.08, .24, 9), 6, lambda u: .066, lambda u: .0125, lambda u, g: "mantle" if r.random() < .5 else "cov", lambda u: "root", .008, 0, 100); thatch(neck, np.linspace(.60, .92, 14), 6, lambda u: .060, lambda u: .0120, nape, lambda u: "neck", .008, 0, 80)   # 首の付け根の地肌を隠す
    thatch(body, np.linspace(.03, .92, 26), 11, lambda u: .075, lambda u: .0175, lambda u, g: "cov", lambda u: "root", .006, 84, 180)   # 胸と腹
    back_ = len(b.blades)
    for i in range(4):   # 前の縁の後ろ、大きな雨覆の根もとまでを、もう一度長い羽で葺く。翼を振り上げても地肌が出ない
        for j in range(34):
            e = min((j + .5 * (i % 2)) / 34 * .93 + .01, .99) * (len(arm.c) - 1); m, e = int(e), e % 1; c = mix(arm.c[m], arm.c[m + 1], e); w2 = mix(arm.r[m], arm.r[m + 1], e); k = smooth(.55, .95, c[0]); q = .42 * k + r.normal(0, .05); p0 = c + V(0, w2[1], (.95 - .20 * i) * w2[0]); b.blades.append((bone(c[0]), [p0, p0 + V(np.sin(q), 0, np.cos(q)) * .150 * (1 - .4 * k) * r.uniform(.9, 1.1)], .025 * (1 - .25 * k), (0, 1, 0), "cov", True, STEM, .03))
    for u in (.66, .74, .82, .90, .97):   # 首の後ろから背へかぶさる長い羽。首を下げても、付け根の地肌が出ない
        for g in np.arange(r.uniform(0, 5), 88, 5.5): p, n = neck.edge(u, g + r.normal(0, 1)); b.blades.append(("neck", [p, p + V(n[0] * .02 + r.normal(0, .006), -.012, 1 * .100 * r.uniform(.85, 1.15))], .0125 * r.uniform(.85, 1.15), n, "mantle" if r.random() < .45 else "cov", True, VANE, .03))
    furs, back_ = range(furs, back_), range(back_, len(b.blades))
    for u in np.linspace(.60, .97, 8):   # 後ろ頭の、少し立った羽
        for g in np.arange(r.uniform(2, 9), 96, 9): p, n = crown.edge(u, g + r.normal(0, 2)); d = unit(V(r.normal(0, .12), -.35, 1) + n * r.uniform(.05, .42)); b.blades.append(("head", [p - n * .004, p + d * r.uniform(.026, .058)], r.uniform(.0032, .0052), n, "nape", True, VANE, .03))
    # 脚: 羽におおわれた腿、黄色いうろこの足、曲がった黒い爪
    up = b.bone("leg_R", "root", (.080, -.075, .09)); lo = b.bone("shin_R", up, (.088, -.245, .075)); b.tube([(.075, -.06, .09, .062, .085), (.082, -.15, .085, .050, .064), (.088, -.225, .078, .033, .040), (.088, -.265, .075, .0185, .021), (.088, -.33, .078, .0165, .018), (.088, -.385, .080, .020, .021)], [up, up, up, lo, lo, lo], "leg", .025)
    for i in range(26): g = r.uniform(0, 6.28); y = r.uniform(-.20, -.09); d = V(np.cos(g), 0, np.sin(g)); a = V(.082, y, .083) + d * V(.044, 0, .058); b.blades.append((up, [a, a + V(0, -.045, 0) + d * .010, a + V(0, -.095, .004)], .017, d, "leg", True, VANE, .03))
    ft = b.bone("foot_R", lo, (.088, -.385, .08))
    for dx, dz, l in ((-.050, -.115, 1), (.006, -.135, 1), (.060, -.105, 1), (.008, .070, .8)):
        a = V(.088, -.388, .078); e = a + V(dx, -.016, dz); m = (a + e) / 2 + V(0, .012, 0); d = unit(V(dx, 0, dz)); b.tube([(*a, .015, .015), (*m, .0125, .0125), (*e, .010, .010)], ft, "foot", .008); b.tube([(*(e + V(0, .003, 0)), .0085, .0085), (*(e + d * .026 * l + V(0, .003, 0)), .0062, .0062), (*(e + d * .042 * l - V(0, .018, 0)), .0014, .0014)], ft, "claw", .003)
    snug(b, [*arms, *furs]); snug(b, back_, False)   # 骨がすべてそろってから
    def paint(q):
        x, s, v = h.loc(q.p); up_ = q.n[:, 1]; dark = rgb("3b2d23"); c = np.tile(dark, (len(q.p), 1)); c = lay(c, rgb("6b5440"), smooth(.35, .75, fbm(q.p, .07, 2)) * .55); wing = q.tag("wing"); c = lay(c, rgb("35291f"), np.maximum(wing, q.tag("body")) * smooth(0, .5, up_) * .85); c = lay(c, rgb("4a392c"), wing * smooth(-.1, -.7, up_) * .6)   # 羽のすき間は、影の色
        pale = smooth(-.16, -.36, q.z + .05 * (fbm(q.p, .05, 5) - .5) * 2) * (1 - wing); c = lay(c, rgb("8f7655"), pale * .85); hd = q.tag("head", "beak", "lid", "rim", "mouth", "nostril"); c = lay(c, rgb("ab946d"), hd * .8); c = lay(c, rgb("d8d2c2"), smooth(.37, .45, q.z) * (1 - wing) * .8)
        c, high = contour(q, c, .024, .42); c = shaded(q, c, .6); bk = q.tag("beak"); c = lay(c, mix(rgb("d9b24a"), rgb("c9a04a"), smooth(.9, 1.4, s)[:, None]), bk); c = lay(c, rgb("e3bb3f"), hd * smooth(.78, .86, s) * smooth(1.02, .96, s) * bk)
        lg = np.clip(q.tag("foot") + q.tag("leg") * smooth(-.245, -.262, q.y), 0, 1); sc = np.abs(np.sin(q.y * 190 + q.z * 160)) ** 3; c = lay(c, rgb("d2a02c") * (1 - .14 * sc)[:, None], lg); high = mix(high, .55 - .1 * sc, lg); cl = q.tag("claw"); c = lay(c, rgb("17140f"), cl)
        e = np.linalg.norm(np.stack([x - .30, s - .56, v - .085], 1), axis=1); c = lay(c, rgb("5d4a34"), hd * smooth(.26, .13, e) * .6); c, wet, bare = sockets(q, c, 0 * s, mouth="8a6420", nose="3a2a10"); return out(c, high, 0, np.clip(q.tag("rim") * .9 + bk * .5 + lg * .3 + cl * .6, 0, 1))
    return b, paint

if __name__ == "__main__": b, paint = eagle(); b.name = "eagle"; build("eagle", b, paint)
