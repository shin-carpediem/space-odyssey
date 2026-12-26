"""BGMを作る。 python make.py <SoundFont> <出力先> [曲名...]   (numpy soundfile tinysoundfont が必要)
名曲は著作権の消滅した作品を自前で編曲したもの、残りはこのゲーム用のオリジナル。"""
import random, re, sys
import numpy as np

SR = 44100
STEP = dict(C=0, D=2, E=4, F=5, G=7, A=9, B=11)
QUAL = {"": (0, 4, 7), "m": (0, 3, 7), "7": (0, 4, 7, 10), "m7": (0, 3, 7, 10), "M7": (0, 4, 7, 11), "9": (0, 4, 10, 14), "m9": (0, 3, 10, 14), "M9": (0, 4, 11, 14),
        "13": (0, 4, 10, 21), "dim": (0, 3, 6, 9), "m7b5": (0, 3, 6, 10), "7b9": (0, 4, 10, 13), "sus": (0, 5, 7), "5": (0, 7), "6": (0, 4, 7, 9), "m6": (0, 3, 7, 9), "add9": (0, 4, 7, 14)}

def key(n):
    m = re.fullmatch(r"([A-G])([#b]*)(-?\d)", n)
    return STEP[m[1]] + m[2].count("#") - m[2].count("b") + 12 * (int(m[3]) + 1)

def chord(s):
    m = re.fullmatch(r"([A-G][#b]?)([^/]*)(?:/([A-G][#b]?))?", s)
    r = key(m[1] + "0") % 12
    return r, QUAL[m[2]], key(m[3] + "0") % 12 if m[3] else r

def near(pc, lo):  # lo 以上で最初の pc
    return lo + (pc - lo) % 12

class Song:
    def __init__(self, bpm, bar=4, wet=.25, seed=1):
        self.bpm, self.bar, self.wet = bpm, bar, wet
        self.ev, self.parts, self.len, self.r = [], [], 0, random.Random(seed)

    def part(self, prog, pan=0., drums=False):
        self.parts.append((prog, pan, drums))
        return len(self.parts) - 1

    def hit(self, p, t, d, k, v):
        self.ev.append((t, d, k, v, p)); self.len = max(self.len, t)

    def mel(self, p, text, vol=90, at=0., tr=0, leg=.95):
        """音名:拍 を並べる。長さは次へ引き継ぐ。 + で和音、R で休み、| は小節線(拍数を検算)"""
        t, d, first = at, 1., True
        for tok in text.split():
            if tok == "|":
                x = (t - at) if not first else 0
                if first: base = t; first = False
                assert abs((t - base + 1e-6) % self.bar) < 1e-3, f"小節の拍数が合わない {t - base} … {text[:40]}"
                continue
            n, _, q = tok.partition(":")
            if q: d = float(q)
            if n != "R":
                for k in n.split("+"): self.hit(p, t, d * leg, key(k) + tr, vol + self.r.randint(-5, 5) + (4 if abs(t % self.bar) < .01 else 0))
            t += d
        return t

    def spans(self, prog, at=0.):
        """ "Am7:4 D7:2" → (開始, 長さ, 和音)"""
        t, d, out = at, float(self.bar), []
        for tok in prog.split():
            c, _, q = tok.partition(":")
            if q: d = float(q)
            out.append((t, d, c)); t += d
        return out

    def comp(self, p, prog, lo, hits, vol=60, at=0., dur=.4):
        """和音を刻む。hits は和音の頭からの拍(長さを超えた分は無視)"""
        for t, d, c in self.spans(prog, at):
            r, q, _ = chord(c)
            for h in hits:
                if h < d - 1e-6:
                    for k in sorted({near((r + i) % 12, lo) for i in q}): self.hit(p, t + h, min(dur, d - h), k, vol + self.r.randint(-6, 4))

    def pad(self, p, prog, lo, vol=55, at=0.):
        for t, d, c in self.spans(prog, at):
            r, q, _ = chord(c)
            for k in {near((r + i) % 12, lo) for i in q}: self.hit(p, t, d * 1.02, k, vol)

    def bass(self, p, prog, lo, hits=(0,), vol=80, at=0., dur=.9, fifth=False):
        for t, d, c in self.spans(prog, at):
            r, q, b = chord(c)
            for i, h in enumerate(hits):
                if h < d - 1e-6: self.hit(p, t + h, min(dur, d - h), near(b if not (fifth and i % 2) else (r + 7) % 12, lo), vol + self.r.randint(-5, 5))

    def arp(self, p, prog, lo, step=.5, shape=(0, 1, 2, 3), vol=60, at=0., ring=1.5):
        for t, d, c in self.spans(prog, at):
            r, q, _ = chord(c)
            ks = sorted(near((r + i) % 12, lo) for i in q); ks = ks + [k + 12 for k in ks] + [k + 24 for k in ks]
            for i in range(round(d / step)): self.hit(p, t + i * step, step * ring, ks[shape[i % len(shape)]], vol + self.r.randint(-6, 6))

    def render(self, sf, beats):
        import tinysoundfont
        sy = tinysoundfont.Synth(samplerate=SR, gain=-6); i = sy.sfload(sf)
        for c, (prog, pan, dr) in enumerate(self.parts):
            if dr: sy.program_select(c, i, 128, prog, True)
            else: sy.program_select(c, i, 0, prog)
            sy.control_change(c, 10, int(64 + pan * 60))
        sec = 60 / self.bpm
        q = []
        for t, d, k, v, c in self.ev:
            t %= beats   # 弱起の曲は末尾の伴奏が曲頭へ回り込む
            j = self.r.uniform(-.006, .006) if t > 0 else 0.
            q += [(max(0, t * sec + j), 1, c, k, max(1, min(127, int(v)))), ((t + d) * sec + j, 0, c, k, 0)]
        q.sort(); n = round(beats * sec * SR); tail = SR * 5; out = []; pos = 0
        for t, on, c, k, v in q:
            s = int(t * SR)
            if s > pos: out.append(np.frombuffer(sy.generate(s - pos), np.float32).copy()); pos = s
            sy.noteon(c, k, v) if on else sy.noteoff(c, k)
        if n + tail > pos: out.append(np.frombuffer(sy.generate(n + tail - pos), np.float32).copy())
        a = np.concatenate(out).reshape(-1, 2)[:n + tail]
        # ホールの残響: 減衰する雑音をたたみ込む
        g = np.random.default_rng(3); L = int(SR * 2.6); tt = np.arange(L) / SR
        size = len(a) + L; wet = np.zeros((size, 2))
        for ch in range(2):
            ir = g.standard_normal(L) * np.exp(-tt * 2.6); ir[:int(.018 * SR)] = 0
            ir = np.convolve(ir, np.ones(6) / 6, "same"); ir /= np.sqrt((ir ** 2).sum())
            m = 1 << (size - 1).bit_length()
            wet[:, ch] = np.fft.irfft(np.fft.rfft(a[:, ch], m) * np.fft.rfft(ir, m), m)[:size]
        mix = wet * self.wet; mix[:len(a)] += a
        # 終わりの余韻を頭に重ねて継ぎ目なくループさせる
        o = mix[:n].copy(); rest = mix[n:]; o[:len(rest)] += rest[:n]
        # 全体の平均と、いちばん大きい1秒の、両方に上限を設ける
        sec1 = (o[:n // SR * SR] ** 2).reshape(-1, SR, 2).mean((1, 2)).max()
        o *= min(10 ** (-17 / 20) / np.sqrt((o ** 2).mean()), 10 ** (-13.5 / 20) / np.sqrt(sec1))
        return np.tanh(o * 1.05).astype(np.float32)

# ---------------------------------------------------------------- 名曲の編曲
def jupiter():
    "木星(ホルスト)"
    s = Song(76, 3, wet=.4)
    m = """E4:.5 G4 | A4:1.5 C5:.5 B4:.75 G4:.25 | C5:.5 D5 C5:1 B4 | A4:.5 B4 A4:1 G4 | E4:2 E4:.5 G4 | A4:1.5 C5:.5 B4:.75 G4:.25 | C5:.5 D5 E5:1 E5 | E5:.5 D5 C5:1 D5 | C5:2 G5:.5 E5 |
    D5:1 D5 C5:.5 E5 | D5:1 G4 G5:.5 E5 | D5:1 D5 E5:.5 G5 | A5:2 A5:.5 B5 | C6:1 B5 A5 | G5 C6 E5 | D5 C5 D5:.5 E5 | G5:2 E5:.5 G5 | A5:1.5 C6:.5 B5:.75 G5:.25 | C6:.5 D6 C6:1 B5 | A5:.5 B5 A5:1 G5 | E5:2 E5:.5 G5 | A5:1.5 C6:.5 B5:.75 G5:.25 | C6:.5 D6 E6:1 E6 | E6:.5 D6 C6:1 D6 | C6:2"""
    c = "F:2 G:1 Am:2 G:1 F:2 C:1 Am:3 F:2 G:1 Am:2 C:1 F:1 G:2 C:3 G:2 C:1 G:3 G:2 C:1 F:3 Am:1 Em:1 F:1 C:2 Am:1 F:2 G:1 G:3"
    c2 = "F:2 G:1 Am:2 G:1 F:2 C:1 Am:3 F:2 G:1 Am:2 C:1 F:1 G:2 C:3"
    st, vc, hn, tp, fl, hp, tb, tm = [s.part(*x) for x in ((48, -.3), (42, .4), (60, -.1), (56, .3), (73, .1), (46, -.6), (57, .4), (47, 0.))]
    n = 24 * 3  # 1回目は静かに、2回目は全員で
    s.mel(vc, m, 88, 2, -12); s.mel(hn, m, 58, 2, -12)
    s.mel(st, m, 92, 2 + n); s.mel(st, m, 84, 2 + n, -12); s.mel(hn, m, 88, 2 + n, -12); s.mel(tp, m, 66, 2 + n, -12); s.mel(fl, m, 74, 2 + n)
    for k in (0, 1):
        a = 3 + n * k
        s.pad(st, c + " " + c2, 55, 44 + 14 * k, a); s.arp(hp, c + " " + c2, 48, .5, (0, 1, 2, 4, 3, 2), 58, a)
        s.bass(vc, c + " " + c2, 36, (0,), 72 + 14 * k, a, 3)
    s.pad(tb, c + " " + c2, 48, 62, 3 + n); s.bass(tm, "C G C F C G C C", 36, (0, 2), 74, 3 + n + 48)
    return s, 2 * n

def newworld():
    "新世界より 第2楽章(ドヴォルザーク)"
    s = Song(66, 4, wet=.45)
    a = "E4:1.5 G4:.5 G4:2 | E4:1.5 D4:.5 C4:2 | D4:1.5 E4:.5 G4:1.5 E4:.5 | D4:4 | E4:1.5 G4:.5 G4:2 | E4:1.5 D4:.5 C4:2 | D4:1.5 E4:.5 D4:1.5 C4:.5 | C4:4 |"
    b = "A4:1.5 C5:.5 C5:2 | B4:1.5 G4:.5 A4:2 | A4:1.5 C5:.5 B4:1.5 G4:.5 | A4:4 | A4:1.5 C5:.5 C5:2 | B4:1.5 G4:.5 A4:2 | A4:1.5 C5:.5 B4:1.5 G4:.5 | A4:4 |"
    ca = "C:4 C:2 Am:2 G:4 G:4 C:4 C:2 Am:2 G:4 C:4"; cb = "F:4 Em:2 F:2 F:2 G:2 Am:4 F:4 Em:2 F:2 F:2 G:2 F:2 G:2"
    ob, st, hp, vc, hn, fl = [s.part(*x) for x in ((68, .2), (49, -.2), (46, -.5), (42, .4), (60, .1), (73, -.2))]
    s.mel(ob, "| " + a, 92); s.mel(fl, "| " + b, 82, 32); s.mel(hn, "| " + b, 60, 32, -12); s.mel(st, "| " + a, 90, 64); s.mel(st, "| " + a, 84, 64, 12); s.mel(ob, "| " + a, 60, 64)
    for i, c in enumerate((ca, cb, ca)):
        s.pad(st, c, 55, 42 + 6 * i, i * 32); s.bass(vc, c, 36, (0,), 74, i * 32, 4); s.arp(hp, c, 48, .5, (0, 1, 2, 3, 4, 3, 2, 1), 50, i * 32)
    return s, 96

def morning():
    "朝(グリーグ)"
    s = Song(168, 6, wet=.35)
    p = "B5:1 G#5 F#5 E5 F#5 G#5 | B5 G#5 F#5 E5 F#5:.5 G#5 F#5 G#5 | B5:1 G#5 B5 C#6 G#5 C#6 | B5 G#5 F#5 E5:3 |"
    fl, ob, st, hn, vc, hp = [s.part(*x) for x in ((73, -.3), (68, .3), (48, -.1), (60, .2), (42, .4), (46, -.5))]
    ch = lambda r: {"E": "E:12 C#m:6 E:6", "G#": "G#:12 Fm:6 G#:6", "B": "B:12 G#m:6 B:6", "A": "A:12 F#m:6 B7:6"}[r]
    t = 0
    for who, tr, r, v in ((fl, 0, "E", 84), (ob, -12, "E", 84), (fl, 4, "G#", 84), (ob, -8, "G#", 84), (fl, 7, "B", 88), (ob, -5, "B", 88), (st, -7, "A", 92), (st, 0, "E", 100), (st, -7, "A", 96), (st, 0, "E", 100)):
        s.mel(who, "| " + p, v, t, tr)
        if who == st: s.mel(st, "| " + p, v - 8, t, tr - 12); s.mel(hn, "| " + p, 62, t, tr - 12); s.arp(hp, ch(r), 52, 1, (0, 1, 2, 3, 4, 5), 60, t)
        s.pad(st, ch(r), 56, 42 if who != st else 58, t); s.bass(vc, ch(r), 36, (0, 6), 66, t, 5.8); t += 24
    return s, t

def gymnopedie():
    "ジムノペディ 第1番(サティ)"
    s = Song(76, 3, wet=.45)
    a = "R:3 | R | R | R | R:1 F#5 A5 | G5 F#5 C#5 | B4 C#5 D5 | A4:3 | F#4:12 | "
    b = "R:1 F#5 A5 | G5 F#5 C#5 | B4 C#5 D5 | A4:3 | C#5 | F#5 | E4:9 |"
    ob, fl, hp, st = s.part(68, .2), s.part(73, -.2), s.part(46, -.4), s.part(49, 0.)
    s.mel(ob, "| " + a + b, 84); s.mel(fl, "| " + a + b, 80, 63); s.mel(st, "| " + a + b, 56, 63)
    for i in range(42):
        n, c = (("G2", "B3+D4+F#4"), ("D2", "A3+C#4+F#4"))[i % 2] if i % 21 != 20 else ("A2", "A3+C#4+E4")
        s.mel(hp, f"{n}:3", 72, i * 3); s.mel(hp, f"{c}:2", 56, i * 3 + 1)
        s.pad(st, "GM7" if i % 2 == 0 else "DM7", 54, 34, i * 3)
    return s, 126

def moonlight():
    "月光 第1楽章(ベートーヴェン)"
    s = Song(56, 4, wet=.5)
    bars = [("C#2", ["G#3 C#4 E4"] * 4), ("B1", ["G#3 C#4 E4"] * 4), ("A1:2 F#1", ["A3 C#4 E4"] * 2 + ["A3 D4 F#4"] * 2), ("G#1:2 G#1", ["G#3 B#3 F#4", "G#3 C#4 E4", "G#3 C#4 D#4", "F#3 B#3 D#4"]),
            ("C#2", ["E3 G#3 C#4"] + ["G#3 C#4 E4"] * 3), ("B#1", ["G#3 D#4 F#4"] * 4), ("C#2", ["G#3 C#4 E4"] * 4), ("A1", ["A3 C#4 F#4"] * 4), ("B1", ["G#3 B3 E4"] * 2 + ["A3 B3 D#4"] * 2), ("E2", ["G#3 B3 E4"] * 4),
            ("G#1", ["G#3 B#3 D#4"] * 4), ("G#1", ["F#3 B#3 D#4"] * 4)]
    pi, ob, st = s.part(0), s.part(69, .3), s.part(49, -.3)
    for rep in (0, 1):
        for i, (b, tr) in enumerate(bars):
            t = rep * 48 + i * 4
            s.mel(pi, (b if ":" in b else b + ":4"), 92, t); s.mel(pi, (b if ":" in b else b + ":4"), 78, t, 12)
            for j, g in enumerate(tr):
                for k, n in enumerate(g.split()): s.hit(pi, t + j + k / 3, .5, key(n), 82 + s.r.randint(-4, 4))
        m = "| R:3 G#4:.75 G#4:.25 | G#4:3 G#4:.75 G#4:.25 | G#4:4 | A4 | G#4:2 F#4:1 B4 | E4:4 | D#4 | R |"
        s.mel(pi if rep == 0 else ob, m, (112, 42)[rep], rep * 48 + 16)
        s.pad(st, "C#m:8 A:2 D:2 G#7:4 C#m:4 G#7:4 C#m:4 F#m:4 E:2 B7:2 E:4 G#:4 G#7:4", 52, (20, 26)[rep], rep * 48)
    return s, 96

def mountain():
    "山の魔王の宮殿にて(グリーグ)"
    s = Song(152, 4, wet=.25)
    a = "B2:.5 C#3 D3 E3 F#3 D3 F#3:1 | E#3:.5 C#3 E#3:1 E3:.5 C3 E3:1 | B2:.5 C#3 D3 E3 F#3 D3 F#3 B3 | A3 F#3 D3 F#3 A3:2 |".replace("E#3", "F3")
    b = "F#3:.5 G#3 A#3 B3 C#4 A#3 C#4:1 | D4:.5 A#3 D4:1 C#4:.5 A#3 C#4:1 | F#3:.5 G#3 A#3 B3 C#4 A#3 C#4:1 | D4:.5 A#3 D4:1 C#4:2 |"
    pz, bn, st, br, tm, pc = [s.part(*x) for x in ((45, -.2), (70, .3), (44, -.1), (61, .3), (47, 0.), (72, -.3))]
    t = 0
    for k in range(4):
        for x, ca in ((a, "Bm:4 F:2 C:2 Bm:4 D:4"), (a, "Bm:4 F:2 C:2 Bm:4 D:4"), (b, "F#:4 D:2 F#:2 F#:4 D:2 F#:2"), (a, "Bm:4 F:2 C:2 Bm:4 Bm:4")):
            v = 70 + 10 * k
            s.mel(pz, "| " + x, v, t); s.mel(bn, "| " + x, v - 10, t, 0, .5)
            if k > 0: s.mel(st, "| " + x, v, t, 12); s.bass(tm, ca, 36, (0, 2), v, t)
            if k > 1: s.mel(st, "| " + x, v - 6, t, 24); s.comp(br, ca, 50, (1, 3), v - 8, t, .3)
            if k > 2: s.mel(pc, "| " + x, v - 20, t, 36); s.mel(br, "| " + x, v - 12, t, 12)
            s.bass(pz, ca, 35, (0, 1, 2, 3), v, t, .4, True); t += 16
    return s, t

def tell():
    "ウィリアム・テル序曲 スイス軍の行進(ロッシーニ)"
    s = Song(304, 4, wet=.22)   # 1拍 = 8分音符
    A = "B4:.5 B4 | B4:1 B4:.5 B4 B4:1 B4:.5 B4 | E5:1 F#5 G#5 B4:.5 B4 | B4:1 B4:.5 B4 E5:1 G#5:.5 G#5 | F#5:1 D#5 B4 B4:.5 B4 | B4:1 B4:.5 B4 B4:1 B4:.5 B4 | E5:1 F#5 G#5 E5:.5 G#5 | B5:2.5 A5:.5 G#5 F#5 | E5:1 G#5 E5"
    B = "G#5:.5 G#5 | G#5:1 G#5:.5 G#5 G#5:1 G#5:.5 G#5 | G#5:1 C#6 G#5 F#5:.5 E5 | D#5:1 B4 D#5 F#5:.5 E5 | C#5:1 E5 C#5 G#5:.5 G#5 | G#5:1 G#5:.5 G#5 G#5:1 G#5:.5 G#5 | G#5:1 C#6 G#5 F#5:.5 E5 | D#5:1 E5 F#5 D#5 | B4 B4 B4"
    ca = "E E E B7 E E B7 E"; cb = "C#m C#m G# C#m C#m C#m B7 B7"
    tp, st, pc, vc, hn = [s.part(*x) for x in ((56, .2), (48, -.2), (72, .3), (45, .3), (60, -.3))]
    t = 1
    for i, (m, c) in enumerate(((A, ca), (A, ca), (B, cb), (B, cb), (A, ca), (A, ca), (B, cb), (B, cb), (A, ca), (A, ca))):
        full = i in (1, 4, 5, 8, 9)
        s.mel(tp if m == A else st, m, 88, t - 1, 0, .6); 
        if full: s.mel(st, m, 88, t - 1, 0, .7); s.mel(pc, m, 60, t - 1, 12, .6)
        s.bass(vc, c, 36, (0, 2), 84, t, .8, True); s.comp(hn, c, 52, (1, 3), 62, t, .35); t += 32
    return s, t - 1

def danube():
    "美しく青きドナウ(J.シュトラウス2世)"
    s = Song(168, 3, wet=.35)
    m = """D4:1 | D4 F#4 A4 | A4:2 A5+F#5:1 | A5+F#5 R F#5+D5 | F#5+D5 R D4 | D4 F#4 A4 | A4:2 A5+G5:1 | A5+G5 R G5+C#5 | G5+C#5 R C#4 | C#4 E4 B4 | B4:2 B5+G5:1 | B5+G5 R G5+C#5 | G5+C#5 R C#4 | C#4 E4 B4 | B4:2 B5+G5:1 | B5+G5 R F#5+D5 | F#5+D5 R D4 |
    D4 F#4 A4 | D5:2 D6+A5:1 | D6+A5 R A5+F#5 | A5+F#5 R D4 | D4 F#4 A4 | D5:2 D6+B5:1 | D6+B5 R B5+G5 | B5+G5 R E4 | E4 G4 B4 | B4:3 | B4:1 G#4 A4 | F#5:3 | F#5:1 D5 F#4 | F#4:2 E4:1 | B4:2 A4:1 | D4 D4"""
    c = "D D D D D D A7 A7 A7 A7 A7 A7 A7 A7 D D D D D D D D G G Em Em E7 D D A7 A7 D"
    st, vc, hn, hp, fl, gl = [s.part(*x) for x in ((48, -.2), (45, .3), (60, .2), (46, -.5), (73, .3), (9, .5))]
    for k in (0, 1):
        t = 96 * k
        s.mel(hn if k == 0 else st, m, 88, t); s.mel(st, m, 74 + 14 * k, t, 12 * k)
        if k: s.mel(fl, m, 62, t, 12); s.mel(gl, m, 44, t, 12)
        s.bass(vc, c, 36, (0,), 86, t + 1, .8); s.comp(st, c, 55, (1, 2), 52, t + 1, .4); s.comp(hp, c, 55, (1, 2), 52, t + 1, .5); s.pad(hn, c, 50, 30 + 14 * k, t + 1)
    return s, 192

def zarathustra():
    "ツァラトゥストラはかく語りき 導入部(R.シュトラウス)"
    s = Song(76, 4, wet=.55)
    og, tp, br, tm, st, cy, hn = [s.part(*x) for x in ((19, 0.), (56, .1), (61, .3), (47, -.2), (48, -.2), (48, 0., True), (60, -.3))]
    for t in range(0, 64, 4): s.mel(og, "C1+C2:4", 58, t); s.mel(st, "C2:4", 44, t)
    def fan(t, one, two, v):
        for p in (tp, hn): s.mel(p, "C4:2 G4:2 C5:3.5", v, t, 0 if p == tp else -12)
        for p, lo in ((br, 0), (st, 12), (og, 0)): s.mel(p, one + ":.5 " + two + ":3.5", v + 4, t + 7.5, lo)
        for i in range(10): s.hit(tm, t + 11.5 + i * .5, .45, 43 if i % 2 == 0 else 36, v)
        s.hit(cy, t + 8, 2, 49, v - 10)
    fan(0, "C4+E4+G4+C5", "C4+Eb4+G4+C5", 82); fan(17, "C4+Eb4+G4+C5", "C4+E4+G4+C5", 88)
    s.mel(tp, "C4:2 G4:2 C5:3.5", 96, 34); s.mel(hn, "C4:2 G4:2 C5:3.5", 96, 34, -12)
    end = "C4+E4+G4+C5:.5 A4+C5+F5+A5:2.5 G4+B4+D5+B5:1 G4+C5+E5+C6:2 A4+D5+F5+D6:2 G4+C5+E5+E6:2 A4+C5+F5+F6:2 G4+B4+D5+G6:3 G4+C5+E5+G5+C6:7"
    for p, v in ((br, 100), (st, 100), (og, 84), (tp, 74)): s.mel(p, end, v, 41.5)
    s.bass(tm, "C:4 F:4 G:4 C:4", 36, (0, 1, 2, 3), 92, 46); s.hit(cy, 42, 2, 49, 92); s.hit(cy, 57, 3, 49, 100)
    return s, 72

def joy():
    "歓喜の歌(ベートーヴェン)"
    s = Song(126, 4, wet=.4)
    a = "F#4:1 F#4 G4 A4 | A4 G4 F#4 E4 | D4 D4 E4 F#4 | F#4:1.5 E4:.5 E4:2 | F#4:1 F#4 G4 A4 | A4 G4 F#4 E4 | D4 D4 E4 F#4 | E4:1.5 D4:.5 D4:2 |"
    b = "E4:1 E4 F#4 D4 | E4 F#4:.5 G4 F#4:1 D4 | E4 F#4:.5 G4 F#4:1 E4 | D4 E4 A3 F#4 | F#4 F#4 G4 A4 | A4 G4 F#4 E4 | D4 D4 E4 F#4 | E4:1.5 D4:.5 D4:2 |"
    ca = "D:4 A7:4 Bm:2 G:2 A7:4 D:4 A7:4 Bm:2 G:2 A7:2 D:2"; cb = "A7:2 D:2 A7:2 D:2 A7:2 D:2 E7:2 A7:2 D:4 A7:4 Bm:2 G:2 A7:2 D:2"
    vc, st, ch, tp, br, tm, fl = [s.part(*x) for x in ((42, .3), (48, -.2), (52, 0.), (56, .2), (61, .3), (47, 0.), (73, -.3))]
    s.mel(vc, "| " + a, 88, 0, -12); s.bass(vc, ca, 36, (0,), 60, 0, 2)
    t = 32
    for k, (m, c) in enumerate(((a, ca), (b, cb), (a, ca), (b, cb))):
        s.mel(st, "| " + m, 84 + 6 * k, t); s.pad(st, c, 57, 50, t); s.bass(vc, c, 36, (0, 1, 2, 3), 76, t)
        if k > 1:
            s.mel(ch, "| " + m, 100, t); s.mel(ch, "| " + m, 90, t, 12); s.mel(tp, "| " + m, 84, t, 12); s.mel(fl, "| " + m, 70, t, 24); s.pad(br, c, 50, 72, t); s.bass(tm, c, 36, (0, 1), 84, t)
        t += 32
    return s, t

def sakura():
    "さくらさくら(日本古謡)"
    s = Song(92, 4, wet=.35)
    m = "A4:1 A4 B4:2 | A4:1 A4 B4:2 | A4:1 B4 C5 B4 | A4 B4:.5 A4 F4:2 | E4:1 C4 E4 F4 | E4 E4:.5 C4 B3:2 | A4:1 B4 C5 B4 | A4 B4:.5 A4 F4:2 | E4:1 C4 E4 F4 | E4 E4:.5 C4 B3:2 | A4:1 A4 B4:2 | A4:1 A4 B4:2 | E4:1 F4 B4:.5 A4 F4:1 | E4:4 | R:4 | R:4 |"
    ko, sh, tk, st, sb = [s.part(*x) for x in ((107, -.2), (77, .3), (116, 0.), (49, -.3), (43, .1))]
    pent = [key(x) for x in ("E3", "F3", "A3", "B3", "C4", "E4", "F4", "A4", "B4", "C5", "E5")]
    s.mel(ko, "| " + m, 92); s.mel(sh, "| " + m, 90, 64); s.mel(st, "| " + m, 88, 128); s.mel(sh, "| " + m, 74, 128, 12)
    for i in range(384):  # 五音音階をかけ下りる琴
        t = i * .5
        if t >= 64 or i % 16 > 11: s.hit(ko, t, 1.2, pent[[0, 2, 4, 5, 7, 5, 4, 2, 1, 2, 4, 6, 7, 9, 7, 5][i % 16]], 54 + s.r.randint(-6, 6))
    for b in range(16, 48):
        s.hit(sb, b * 4, 1.8, key("E2") if b % 4 != 2 else key("A1"), 78); s.hit(sb, b * 4 + 2.5, 1.2, key("B1"), 66)
        for h, v, k in ((0, 92, 45), (1.5, 60, 52), (2, 74, 45), (3, 60, 52), (3.5, 66, 52)): s.hit(tk, b * 4 + h, .5, k, v * .5)
    s.pad(st, " ".join(["Am:8 F:8"] * 12), 52, 36)
    return s, 192

def greensleeves():
    "グリーンスリーブス(イングランド民謡)"
    s = Song(176, 6, wet=.35)
    a = "A4:1 | C5:2 D5:1 E5:1.5 F5:.5 E5:1 | D5:2 B4:1 G4:1.5 A4:.5 B4:1 | C5:2 A4:1 A4:1.5 G#4:.5 A4:1 | B4:2 G#4:1 E4:2 A4:1 | C5:2 D5:1 E5:1.5 F5:.5 E5:1 | D5:2 B4:1 G4:1.5 A4:.5 B4:1 | C5:1.5 B4:.5 A4:1 G#4:1.5 F#4:.5 G#4:1 | A4:3 A4:2"
    b = "R:1 | G5:3 G5:1.5 F#5:.5 E5:1 | D5:2 B4:1 G4:1.5 A4:.5 B4:1 | C5:2 A4:1 A4:1.5 G#4:.5 A4:1 | B4:2 G#4:1 E4:3 | G5 G5:1.5 F#5:.5 E5:1 | D5:2 B4:1 G4:1.5 A4:.5 B4:1 | C5:1.5 B4:.5 A4:1 G#4:1.5 F#4:.5 G#4:1 | A4:3 A4:2"
    ca = "Am:6 G:6 Am:6 E:6 Am:6 G:6 Am:3 E:3 Am:6"; cb = "C:6 G:6 Am:6 E:6 C:6 G:6 Am:3 E:3 Am:6"
    rc, hs, lu, st, vc, ob = [s.part(*x) for x in ((73, .1), (46, -.4), (45, .4), (48, -.2), (42, .3), (68, -.2))]
    t = 1
    for k, (m, c) in enumerate(((a, ca), (a, ca), (b, cb), (b, cb), (a, ca), (b, cb))):
        s.mel((rc, ob, rc, st, rc, st)[k], m, 88, t - 1, 12 if k in (0, 2, 4) else 0)
        if k > 2: s.mel(ob, m, 70, t - 1)
        s.arp(lu, c, 48, 1, (0, 1, 2, 3, 2, 1), 66, t); s.arp(hs, c, 60, 1, (0, 2, 1, 3, 1, 2), 44, t); s.bass(vc, c, 36, (0, 3), 74, t, 2.8)
        if k: s.pad(st, c, 55, 40, t)
        t += 48
    return s, t - 1

def sugarplum():
    "金平糖の精の踊り(チャイコフスキー)"
    s = Song(184, 4, wet=.35)   # 1拍 = 8分音符
    a = "G5:.5 E5 | G5:1 F#5 D#5 E5 | D5:.5 D5 D5:1 C#5:.5 C#5 C#5:1 | C5:.5 C5 C5:1 B4:.5 E5 C5 E5 | B4:1 R:2"
    b = "G4:.5 E4 | G4:1 F#4 C5 B4 | G5:.5 G5 G5:1 F#5:.5 F#5 F#5:1 | E5:.5 E5 E5:1 D#5:.5 F#5 E5 F#5 | D#5:1 R:2"
    w = "B5:1 | E6:2 B5:1 G5 | A5:2 F#5 | D6:2 A5:1 F#5 | G5:2 E5 | C6:2 G5:1 E5 | F#5:2 A5 | B5:1 D#6 F#6 A6 | G6 E6 B5"
    cel, gl, pz, bc, st, mb = [s.part(*x) for x in ((8, .2), (9, -.3), (45, -.1), (71, .3), (48, -.3), (46, .5))]
    t = 1; ca = "Em:4 G:2 A7:2 Am:2 Em:2 Em:4"; cb = "Em:4 Em:4 Am:4 B7:4"; cw = "Em:4 D D G C Am B7 Em"
    for k in range(3):
        for m, c in ((a, ca), (b, cb), (a, ca), (b, cb)):
            s.mel(cel, m, 96, t - 1, 12); s.mel(gl, m, 40, t - 1, 12 if k else 0)
            s.bass(pz, c, 40, (0, 2), 80, t, .4); s.comp(pz, c, 52, (1, 3), 62, t, .3)
            s.mel(bc, "R:3 E4:.25 D4 C4 B3", 74, t + 11, -12 if m == a else -12)
            t += 16
        s.mel(st, w, 78, t - 1, -12); s.mel(cel, w, 84, t - 1); s.arp(mb, cw, 57, .5, (0, 1, 2, 3, 4, 3, 2, 1), 56, t); s.bass(pz, cw, 40, (0, 2), 80, t, .5, True); t += 32
    return s, t - 1

def mars():
    "火星(ホルスト)"
    s = Song(150, 5, wet=.35)
    st, vc, br, hn, tm, og = [s.part(*x) for x in ((44, -.3), (43, .3), (57, .3), (60, -.2), (47, 0.), (19, 0.))]
    for b in range(32):
        v = 60 + 34 * min(1, (b % 16) / 11) if b < 16 else 92 - 26 * max(0, (b - 28) / 4)
        for h in (0, 1 / 3, 2 / 3, 1, 2, 3, 3.5, 4):
            s.hit(st, b * 5 + h, .28, key("G3"), v); s.hit(vc, b * 5 + h, .28, key("G2"), v); s.hit(tm, b * 5 + h, .3, key("G2"), v * .9)
    m = "G3:5 | D4 | Db4:10 | G3:5 | D4 | Db4:10 | G3:5 | D4 | Ab4:10 | G4:5 | Db4 | C4:10 |"
    s.mel(hn, "| " + m, 88); s.mel(br, "| " + m, 88, 80); s.mel(hn, "| " + m, 92, 80, 12)
    s.pad(br, "G5:10 Db:10 G5:10 Eb:10 G5:10 Ab:10 Db:10 C:10", 43, 74, 80); s.pad(og, "G5:10 Db:10 G5:10 Eb:10 G5:10 Ab:10 Db:10 C:10", 36, 56, 80)
    return s, 160

def canon():
    "カノン(パッヘルベル)"
    s = Song(60, 4, wet=.45)
    v = ["F#5:2 E5 | D5 C#5 | B4 A4 | B4 C#5 |", "D5:2 C#5 | B4 A4 | G4 F#4 | G4 E4 |", "D5:1 F#5 A5 G5 | F#5 D5 F#5 E5 | D5 B4 D5 A5 | G5 B5 A5 G5 |",
         "D5:.5 C#5 D5 D4 C#4 A4 E4 F#4 | D4 D5 C#5 B4 C#5 F#5 A5 B5 | G5 F#5 E5 G5 F#5 E5 D5 C#5 | B4 A4 G4 F#4 E4 G4 F#4 E4 |",
         "A5:.5 F#5:.25 G5 A5:.5 F#5:.25 G5 A5 A4 B4 C#5 D5 E5 F#5 G5 | F#5:.5 D5:.25 E5 F#5:.5 F#4:.25 G4 A4 B4 A4 G4 A4 F#4 G4 A4 | G4:.5 B4:.25 A4 G4:.5 F#4:.25 E4 F#4 E4 D4 E4 F#4 G4 A4 B4 | G4:.5 B4:.25 A4 B4:.5 C#5:.25 D5 A4 B4 C#5 D5 E5 F#5 G5 A5 |"]
    c = "D:2 A Bm F#m G D G A"
    va, vb, vc, ba, hp = [s.part(*x) for x in ((48, -.5), (49, 0.), (48, .5), (42, .2), (46, -.2))]
    for k in range(8):
        for i, p in enumerate((va, vb, vc)): s.mel(p, "| " + v[(0, 1, 2, 3, 4, 2, 1, 0)[k]], 74, (k + i) % 8 * 16)   # 4小節ずつ遅れて追いかけ、ループの継ぎ目でも途切れない
        s.bass(ba, c, 38, (0,), 72, k * 16, 2); s.arp(hp, c, 50, .5, (0, 1, 2, 3), 48, k * 16)
    return s, 128

def spring():
    "「四季」より 春(ヴィヴァルディ)"
    s = Song(96, 4, wet=.35)
    a = "E5:1 | G#5 G#5 G#5 F#5:.5 E5 | B5:3 B5:.5 A5 | G#5:1 G#5 G#5 F#5:.5 E5 | B5:3 B5:.5 A5 | G#5:1 A5:.5 B5 A5:1 G#5 | F#5:3"
    b = "E5:1 | B5 A5:.5 G#5 A5:1 B5 | C#6 B5:2 E5:1 | B5 A5:.5 G#5 A5:1 B5 | C#6 B5:2 E5:1 | C#6 B5 A5 G#5 | F#5:1.5 E5:.5 E5:1"
    birds = "R:1 | E6:.25 D#6 E6 D#6 E6 R:.75 B5:.25 C#6 B5 C#6 B5:.5 R | G#5:.5 B5 E6:1 R:2 | B5:.25 C#6 B5 C#6 B5 R:.75 E6:.25 D#6 E6 D#6 E6:.5 R | G#6:.5 E6 B5:1 R:2 | E6:.25 D#6 E6 D#6 E6 R:.75 G#5:.25 A5 G#5 A5 G#5:.5 R | B5:1 G#5 E5"
    ca = "E:16 E:2 B7:2 B7:4"; cb = "E:4 A:1 E:3 E:4 A:1 E:3 A:2 E:2 B7:2 E:2"
    vn, st, vc, fl, ob, hp = [s.part(*x) for x in ((40, -.2), (48, .1), (42, .4), (73, -.4), (68, .3), (46, -.5))]
    t = 1
    for k, (m, c) in enumerate(((a, ca), (a, ca), (b, cb), (b, cb), (birds, "E:24"), (b, cb), (birds, "C#m:12 E:12"), (a, ca), (b, cb))):
        if m is birds: s.mel(fl, m, 62, t - 1); s.mel(ob, m, 46, t + 1, -12)
        else:
            s.mel(st, m, 76 if k % 2 == 0 else 62, t - 1); s.mel(vn, m, 56, t - 1); s.bass(vc, c, 40, (0, 1, 2, 3), 60, t, .7)
            if k > 5: s.mel(fl, m, 48, t - 1)
        s.pad(st, c, 52, 38, t); s.arp(hp, c, 52, .5, (0, 1, 2, 3), 42, t); t += 24
    return s, t - 1

def swan():
    "「白鳥の湖」より 情景(チャイコフスキー)"
    s = Song(80, 4, wet=.45)
    a = "F#5:2 B4:.5 C#5 D5 E5 | F#5:1.5 D5:.5 F#5:1.5 D5:.5 | F#5:1.5 B4:.5 D5 B4 G4 D5 | B4:2 R:.5 E5 D5 C#5 |"
    z = "F#5:2 B4:.5 C#5 D5 E5 | F#5:1.5 D5:.5 F#5:1.5 D5:.5 | F#5:1.5 B4:.5 D5 B4 G4 D5 | B4:4 |"
    b = "C#5:1 D5 E5:1.5 F#5:.5 | G5:1.5 F#5:.5 E5:1 F#5 | G5 A5 B5:1.5 A5:.5 | F#5:1 D5 C#5:1.5 A#4:.5 |"
    ca = "Bm:4 Bm:4 Bm:2 G:2 Bm:2 F#7:2"; cz = "Bm:4 Bm:4 Bm:2 G:2 Bm:4"; cb = "A7:4 Em:4 G:4 Bm:2 F#7:2"
    ob, st, tr, hp, hn, vc = [s.part(*x) for x in ((68, .2), (48, -.2), (44, 0.), (46, -.5), (60, .3), (42, .4))]
    for k, (m, c) in enumerate(((a, ca), (z, cz), (b, cb), (z, cz), (a, ca), (z, cz), (b, cb), (z, cz))):
        t = k * 16; full = 3 < k < 7
        s.mel(st if full else ob, "| " + m, 86, t)
        if full: s.mel(hn, "| " + m, 66, t, -12)
        s.pad(tr, c, 54, 36 + 10 * full, t); s.arp(hp, c, 47, .5, (0, 1, 2, 3, 4, 3, 2, 1), 56, t); s.bass(vc, c, 35, (0,), 66, t, 4)
    return s, 128

# ---------------------------------------------------------------- オリジナル
def dawn():
    "未来都市の夜明け"
    s = Song(76, 4, wet=.45)
    a = "A4:2 C5:1 F5 | E5:3 C5:1 | D5:1.5 E5:.5 F5:1 A5 | G5:4 | F5:1.5 D5:.5 F5:1 Bb5 | A5:2 G5:1 F5 | D5 G5 Bb5 A5 | G5:4 |"
    b = "F5:2 E5:1 D5 | C5:3 A4:1 | D5:1.5 C5:.5 Bb4:1 F5 | A5:2 C5 | Bb5:1.5 A5:.5 G5:1 D5 | F5:3 D5:1 | D5 F5 Bb5 D6 | C6:4 |"
    ca = "F C/E Dm C Bb F/A Gm C"; cb = "Dm Am Bb F Gm Dm Bb C"
    st, hn, fl, hp, vc, ob = [s.part(*x) for x in ((49, -.1), (60, .3), (73, -.3), (46, -.5), (42, .4), (68, .2))]
    for k, (m, c) in enumerate(((a, ca), (b, cb), (a, ca), (b, cb))):
        t = 32 * k
        s.mel((hn, ob, st, st)[k], "| " + m, 82, t, -12 if k == 0 else 0)
        if k > 1: s.mel(fl, "| " + m, 54, t, 0 if k == 3 else 12); s.mel(hn, "| " + m, 56, t, -12)
        s.pad(st, c, 53, 42 + 4 * k, t); s.arp(hp, c, 48, .5, (0, 1, 2, 3, 4, 3, 2, 1), 54, t); s.bass(vc, c, 36, (0,), 64, t, 4)
    return s, 128

def steamwaltz():
    "真鍮と蒸気のワルツ"
    s = Song(132, 3, wet=.35)
    h = "D5:2 G5:1 | Bb5:2 A5:1 | G5:2 Eb5:1 | C5:3 | C5:2 F5:1 | A5:2 G5:1 | F5:2 D5:1 | A4 C5 F#5 | G5:2 Eb5:1 | Bb4 Eb5 G5 | Eb5:2 D5:1 | C5 Eb5 G5 | Bb5:2 G5:1 | F#5 A5 C6 | G5:3 | G5:2 R:1 |"
    c = "Gm Gm Cm Cm F F Bb D7 Eb Eb Cm Cm Gm D7 Gm Gm"
    cl, bn, st, pz, hn, ce = [s.part(*x) for x in ((71, .2), (70, .3), (48, -.2), (45, 0.), (60, -.3), (8, .5))]
    for k in range(4):
        t = 48 * k
        s.mel((cl, bn, st, st)[k], "| " + h, 84, t, -12 if k == 1 else 0)
        if k == 3: s.mel(cl, "| " + h, 62, t)
        s.bass(pz, c, 36, (0,), 80, t, .8); s.comp(pz, c, 55, (1, 2), 54, t, .4); s.pad(hn, c, 50, 34 + 6 * (k > 1), t)
        if k % 2: s.arp(ce, c, 72, 1, (0, 2, 1), 44, t)
    return s, 192

def passacaglia():
    "機械仕掛けのパッサカリア"
    s = Song(80, 4, wet=.45)
    c = "Em Em/D C B7 Am Em/G F#m7b5 B7"
    h = "B4:3 E5:1 | D5:2 B4 | C5:1.5 D5:.5 E5:1 G5 | F#5:2 D#5 | E5:1.5 D5:.5 C5:1 A4 | B4:2 G4:1 E5 | C5:1.5 B4:.5 A4:1 E5 | D#5:4 |"
    pz, vc, st, ob, hn, hp = [s.part(*x) for x in ((45, -.3), (42, .3), (49, -.1), (68, .2), (60, .3), (46, -.5))]
    for k in range(5):
        t = 32 * k
        s.bass(vc, c, 36, (0,), 74, t, 4); s.arp(pz, c, 52, .5, (0, 1, 2, 1), 58, t, .8)
        if k: s.mel((None, ob, st, hn, ob)[k], "| " + h, 84, t, -12 if k == 3 else 0); s.pad(st, c, 52, 38, t)
        if k in (2, 3): s.arp(hp, c, 52, .5, (0, 2, 3, 4, 5, 4, 3, 2), 50, t); s.mel(st, "| " + h, 62, t)
    return s, 160

def temple():
    "大理石の神殿"
    s = Song(84, 4, wet=.5)
    ch = "Dm:4 C:4 Dm:4 Am:4 F:4 G:4 Dm:4 Dm:4"
    h = "D5:1.5 E5:.5 F5:1 A5 | G5:3 E5:1 | F5:1.5 E5:.5 D5:1 C5 | A4:4 | C5:1.5 D5:.5 F5:1 A5 | B5:2 A5:1 G5 | A5:1.5 G5:.5 F5:.5 E5 D5 C5 | D5:4 |"
    hp, fl, ch_, st, hn, tm = [s.part(*x) for x in ((46, -.3), (73, .2), (52, 0.), (48, -.2), (60, .3), (47, 0.))]
    for k in range(4):
        t = 32 * k
        s.arp(hp, ch, 50, .5, (0, 2, 3, 4, 5, 4, 3, 2), 72, t); s.bass(hp, ch, 38, (0,), 70, t, 4)
        if k: s.mel((fl, fl, hn, st)[k], "| " + h, 88, t, -12 if k == 2 else 0); s.pad(ch_, ch, 57, 44 + 10 * k, t)
        if k > 1: s.pad(st, ch, 50, 54, t); s.bass(tm, ch, 36, (0, 2.5), 70 + 8 * k, t)
        if k == 3: s.mel(fl, "| " + h, 72, t, 12); s.mel(hn, "| " + h, 76, t, -12)
    return s, 128

def bazaar():
    "砂漠の隊商"
    s = Song(116, 4, wet=.25)
    h = "E4:1 F4:.5 G#4 A4:1 G#4:.5 F4 | E4:3 R:1 | A4:1 B4:.5 C5 D5 C5 B4 A4 | G#4:3 R:1 | B4:.5 C5 D5 E5 F5:1 E5:.5 D5 | C5:1 B4:.5 A4 B4:2 | A4:.5 G#4 F4 G#4 A4 G#4 F4 E4 | E4:3 R:1 |"
    ch = "E F Am E Dm Am F E"
    ob, si, st, ba, cl = [s.part(*x) for x in ((68, .2), (46, -.3), (48, -.2), (45, 0.), (71, .4))]
    for k in range(5):
        t = 32 * k
        s.mel((si, ob, cl, ob, st)[k], "| " + h, 90, t, 0 if k in (0, 2) else 12)
        if k > 2: s.mel(si, "| " + h, 70, t)
        s.bass(ba, ch, 28, (0, 1.5, 2, 3), 86, t, .6, True); s.pad(st, ch, 52, 36, t); s.arp(si, ch, 52, .5, (0, 3, 1, 3, 2, 3, 1, 3), 46, t)
    return s, 160

def prism():
    "プリズムの歌"
    s = Song(80, 4, wet=.6)
    ch = "CM9:4 GM9:4 Am9:4 FM9:4 Em7:4 DM9:4 CM9:4 D:4"
    h = "B5:2 G5:1 D6 | A5:3 F#5:1 | G5:2 E5:1 B5 | A5:4 | G5:2 B5:1 D6 | F#6:3 E6:1 | D6:2 B5:1 G5 | A5:4 |"
    ce, gl, ha, pd, ch_, vc = [s.part(*x) for x in ((8, -.3), (73, .4), (46, .2), (49, 0.), (52, -.1), (42, .3))]
    for k in range(4):
        t = 32 * k
        s.arp(ce, ch, 72, .5, (0, 2, 4, 1, 3, 5, 2, 4), 58, t, 3); s.arp(ha, ch, 48, 1, (0, 2, 3, 5), 58, t, 3); s.pad(pd, ch, 55, 56, t); s.bass(vc, ch, 36, (0,), 58, t, 4)
        if k: s.mel(gl if k % 2 else ch_, "| " + h, 74, t, 0 if k % 2 else -12)
        if k == 3: s.mel(ch_, "| " + h, 66, t, -12); s.mel(ce, "| " + h, 70, t, 12)
    return s, 128

def mushroom():
    "きのこの行進"
    s = Song(112, 4, wet=.3)
    h = "C5:1 R:.5 G4 A4:1 G4 | E4:.5 F4 G4:1 R C5 | D5 R:.5 A4 B4:1 A4 | G4:2 R:1 G4:.5 A4 | Bb4:1 R:.5 A4 G4:1 E4 | F4:.5 A4 C5 F5 E5:1 D5 | C5:.5 B4 A4 G4 F4 E4 D4 B3 | C4:1 G4 C5 R |"
    ch = "C:4 C:4 G7:4 G7:4 C7:4 F:4 G7:4 C:4"
    bn, pz, cl, oc, xy, tu = [s.part(*x) for x in ((70, .3), (45, -.2), (71, .2), (73, -.3), (8, .5), (43, 0.))]
    for k in range(5):
        t = 32 * k
        s.mel((bn, cl, oc, bn, oc)[k], "| " + h, 90, t, -12 if k in (0, 3) else 0, .6)
        if k > 2: s.mel(xy, "| " + h, 62, t, 12, .4)
        s.bass(tu if k % 2 else pz, ch, 36, (0, 2), 84, t, .5, True); s.comp(pz, ch, 55, (1, 3), 68, t, .25)
    return s, 160

def primeval():
    "太古の鼓動"
    s = Song(120, 4, wet=.35)
    ch = "Dm:4 Dm:4 Bb:4 C:4 Dm:4 F:4 G:4 Am:4"
    h = "D4:3 A4:1 | G4:1.5 F4:.5 D4:2 | F4:3 Bb4:1 | A4:1.5 G4:.5 E4:2 | D4:3 A4:1 | C5:1.5 A4:.5 F4:2 | G4:1 A4 B4 D5 | C5:1.5 B4:.5 A4:2 |"
    tm, mb, hn, ch_, ba, fl, st = [s.part(*x) for x in ((47, 0.), (46, .4), (60, -.2), (52, .1), (43, .2), (73, -.4), (48, -.1))]
    for k in range(5):
        t = 32 * k
        s.bass(tm, ch, 36, (0, 2.5), 58, t)
        s.arp(mb, ch, 57, .5, (0, 2, 1, 2, 3, 2, 1, 2), 66, t, .8); s.bass(ba, ch, 28, (0, 2.5), 80, t, 1.4)
        if k: s.mel(hn, "| " + h, 96, t); s.pad(ch_, ch, 50, 40 + 9 * k, t)
        if k in (2, 4): s.mel(fl, "| " + h, 78, t, 12); s.mel(st, "| " + h, 84, t, 12)
    return s, 160

SONGS = [jupiter, newworld, morning, gymnopedie, moonlight, mountain, tell, danube, zarathustra, joy, sakura, greensleeves, sugarplum, mars, canon, spring, swan, dawn, steamwaltz, passacaglia, temple, bazaar, prism, mushroom, primeval]

if __name__ == "__main__":
    import soundfile as sf
    for f in SONGS:
        if len(sys.argv) > 3 and f.__name__ not in sys.argv[3:]: continue
        s, beats = f()
        assert s.len < beats + s.bar, f"{f.__name__}: 曲の長さ {beats} を音 {s.len} がはみ出す"
        a = s.render(sys.argv[1], beats)
        with sf.SoundFile(f"{sys.argv[2]}/{f.__name__}.ogg", "w", SR, 2, format="OGG", subtype="VORBIS", compression_level=.75) as o:
            for i in range(0, len(a), SR): o.write(a[i:i + SR])   # 一括だと libsndfile が落ちることがある
        print(f"{f.__name__:13s} {len(a) / SR:5.0f}s peak {abs(a).max():.2f} notes {len(s.ev)} parts {len(s.parts)} {f.__doc__}", flush=True)
