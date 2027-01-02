"""閉じた場所の曲を作る道具。録音は使わず、make.py の部品と、ここの数式だけから作る。
使い方: [OUT=置き場] uv run --with numpy --with soundfile --with pyloudnorm python sound/songs.py [名前 ...]
一曲は、同じ長さの三つ (地の節、動きだす拍、戦い) を重ねた、戦いの曲。ひと回りでちょうど元に戻るので、つなぎ目がない。
sound/ に song_<名前>.ogg を書く。鳴らすのは music.gd。OUT を渡すと、二回り続けて聞ける <名前>.mp3 もそこに書く。 地層を泳ぐエイの曲 (canyon) だけは、重ねずに一つで作る。その開始用の曲は、息をする壁の時の物を、作り直さずに使う
"""
import functools
import os
import sys
from pathlib import Path
import numpy as np
import soundfile as sf
import make
from make import SR, TAU, band, grit, hump, knock, loud, noise, pan, put, sink, t_of, wide

PARTS = [(-23, .5), (-26, 1), (-19, 1)]   # 重ねる三つ (地の節、動きだす拍、戦い) の、そろえる大きさ (LUFS) と、混ぜる強さ
OPEN = -15   # 開始用の曲の大きさ (LUFS)。戦いの曲より、一段上


# --- 部品 ---
def smooth(a, b, x): x = np.clip((x - a) / (b - a), 0, 1); return x * x * (3 - 2 * x)
def hz(m): return 440 * 2 ** ((m - 69) / 12)


def hall(x, sec, wet, lo=150, hi=4000):
    """響き。輪のまま畳み込むので、終わりの響きは頭へ回る"""
    n = len(x); t = np.arange(n) / SR
    tail = np.stack([noise(n, band(lo, hi)) for _ in range(2)], 1) * (np.exp(-t * 6.9 / sec) * np.minimum(t / .03, 1))[:, None]
    tail /= np.sqrt((tail ** 2).sum(0))
    return x + wet * np.fft.irfft(np.fft.rfft(x, axis=0) * np.fft.rfft(tail, axis=0), n, axis=0)


def edge(n, up, down):
    """音の両端を丸める"""
    k = np.arange(n) / SR
    return np.sin(np.pi / 2 * np.minimum(k / up, 1)) ** 2 * np.sin(np.pi / 2 * np.clip((n / SR - k) / down, 0, 1)) ** 2


def modes(f, sec, table, up=.002):
    """叩いた物の鳴り。table は [高さの比, 強さ, 消える速さ]"""
    t = t_of(sec)
    return sum(a * np.sin(TAU * f * r * t + r) * np.exp(-t * d) for r, a, d in table if f * r < 13000) * np.minimum(t / up, 1) * edge(len(t), 1e-4, .05)


def reed(f, sec, bright, up, down, vib=0.0, shape=lambda q: 1.0):
    """倍音の豊かな、のびる音。bright は倍音の落ち方 (小さいほど明るい)、shape は倍音ごとの通り"""
    t = t_of(sec); ph = TAU * f * t + vib * np.sin(TAU * 4.7 * t) * np.minimum(t / .8, 1); e = edge(len(t), up, down)
    out = sum(np.sin(h * ph + h * h) * h ** -bright * shape(h * f) * e ** (1 + .25 * h) for h in range(1, 24) if h * f < 6000)
    return out


# 乾いた縁
def snap(a=1.0): t = t_of(.2); return a * (noise(len(t), band(900, 6500)) * np.exp(-t * 34) * .55 + np.sin(TAU * 196 * t) * np.exp(-t * 40) * .6) * np.minimum(t / .001, 1)

# --- 攻めの楽器 --- 高さ (半音の番号) と秒から、一つの音を作る
@functools.cache
def growl(m, l, d=2.4):   # 低音。二枚の鋸をずらして重ね、歪ませる
    t = t_of(l); y = sum(np.sin(TAU * hz(m + q) * h * t + q * 9) / h for h in range(1, 12) for q in (-.07, .08)); return np.tanh(d * y) * np.exp(-t * .55 / l) * edge(len(t), .003, .03)
@functools.cache
def brass(m, l):   # 低い管のかたまり。吹き込んだ所がいちばん明るい
    t = t_of(l); e = edge(len(t), .014, min(.09, l / 3)); bite = .55 + .45 * np.exp(-t * 9)
    return sum(np.tanh(1.5 * sum(np.sin(TAU * hz(m + d) * h * t + .5 * h * d) * h ** -.75 * (e * bite) ** (.5 + .16 * h) for h in range(1, 20) if hz(m) * h < 6500)) for d in (-.07, 0, .06)) * e / 3
@functools.cache
def bow(m, l): return (reed(hz(m - .06), l, .62, .006, .04, .03)[:int(l * SR)] + reed(hz(m + .07), l, .62, .009, .04, .03)[:int(l * SR)]) * .5
def bite(m, l):   # 強く短い弦。弓が噛む音を混ぜる
    y = bow(m, l); t = t_of(l); k = min(len(t), len(y)); return y[:k] * (.6 + .6 * np.exp(-t[:k] * 14)) + .22 * noise(len(t), band(1800, 6500))[:k] * np.exp(-t[:k] * 55)
def crack(a): return a * (snap() + .5 * noise(int(.2 * SR), band(1500, 7500)) * np.exp(-t_of(.2) * 20) * np.minimum(t_of(.2) / .001, 1))
def scream(c, l, six, b):   # 叫ぶ弦。半音でこすれ合う二つが、小節ごとに登る
    out = np.zeros((int(l * SR), 2))
    for m, g in ((c[2] + 24, -.5), (c[2] + 25, .5)): y = reed(hz(m), l, .7, .25, .06, .12); put(out, 0, y * (.55 + .45 * np.sign(np.sin(TAU * t_of(l)[:len(y)] / six))) * (.5 + .5 * np.arange(len(y)) / len(y)) * .11 * (1 + .3 * (b % 4)), g)
    return out


# --- 攻めの組み立て --- 一小節は steps 個の刻み。小節ごとに型を一つ選び、太鼓も低音も弦も管も、同じ型の強拍へそろえて打つ
# a b 駆ける (強拍は裏へ食い込む)、d 半分の長さで二度畳みかける、r 詰めながら登る、h 半分の速さの重い打ち込み、x 全部で打って、黙り、また全部で打つ
FORM = "abaxabdx" "ababaddr" "hhhxaddr" "abaxabdd" "ababadrx"
LIFT = [0] * 20 + [1] * 4 + [2] * 8 + [3] * 8   # 調を上げていく。頭へ戻る前は黙るので、戻りは段にならない
LEAD = [(bite, -.06, .42, -.35, 4, 0), (bite, .05, .42, .1, 4, 0), (brass, -12, .46, .2, 0, 0), (bite, 12, .22, -.5, 4, 1), (brass, -24, .26, .4, 0, 1)]   # 旋律の [楽器, 高さのずれ, 大きさ, 左右, 人のばらつき (ms), 戦いだけか]
def hush_of(steps): return range(steps // 3, steps - 2)   # x の小節で、黙る所
def war(foe, six, hits, root, chord, lead, spark, blast, steps=12, form=FORM, lift=LIFT, skins=(118, 165, 250), chop=lambda m, l, b, s: bite(m, l), stab=brass, bass=growl, sing=LEAD, held=False, high_=scream, roar=brass, rim=crack, parts=(1.15, .6, .8, 1.05), flow=None, room=(1.2, .13, 250, 6500)):
    """foe は敵と戦う層。静かな層より、太鼓の人数と刻みが増え、和音が半音でぶつかり、足で踏む倍の刻み、叫ぶ高い弦、吠える低い管、場所の打楽器の強打が加わる。
    hits は型ごとの強拍、root と chord は小節ごとの低音と和音、lead は小節ごとの旋律 [(何個目, 長さ, 高さ)]、spark はその場所の打楽器、blast は節目に砕ける音。
    場所の色: skins 太鼓の張り (大中小)、chop 刻み、stab 強拍の和音、bass 低音、sing 旋律 (held なら打ち直さず伸ばす)、high_ 戦いの高い声、roar 吠える声、rim 裏を割る音、parts 太鼓・低音・刻みと和音・旋律の大きさ、flow(n) 全体の強さの波、room 響き"""
    level = 2 if foe else 1; n = round(len(form) * steps * six * SR); rng = make.rng; drum, low, high, song = (np.zeros((n, 2)) for _ in range(4)); near = lambda ms: rng.normal(0, ms / 1000) * SR
    at = lambda b, s=0.0: (b * steps + s) * six * SR; still = hush_of(steps); half = steps // 2
    def add(out, b, s, x, a): i = (int(at(b, s)) + np.arange(len(x))) % n; out[i] += x * a
    def gang(f, many, sec, sub):   # 大きい太鼓を、何人もで。少しずつずれ、皮の張りも立つ所も違う
        x = np.zeros((int((sec + .05) * SR), 2))
        for i in range(many):
            k = f * rng.uniform(.93, 1.07); y = sink(sec, k, .62, 5 / sec, .8) + knock(sec, 22, 1.1, k / 90); put(x, max(0, .012 + rng.normal(0, .006)) * SR, y * rng.uniform(.7, 1), 1.6 * (i + .5) / many - .8)
        put(x, .01 * SR, sink(sec, 88, .55, 8, 1) * sub * many ** .5); return np.tanh(x / many ** .5 * 1.5) * .8
    big = [gang(skins[0], 4 + 3 * level, .7, .5) for _ in range(4)]; mid = [gang(skins[1], 3 + 2 * level, .32, 0) for _ in range(4)]; top = [gang(skins[2], 3 + level, .2, 0) for _ in range(4)]
    step = sink(.16, 120, .55, 26, .8) + knock(.16, 40, 1.0, 1.6)
    any_ = lambda q: q[rng.integers(4)]
    for b, kind in enumerate(form):
        hit = hits[kind]; r, c, up = root[b], chord[b], b % 4 * 2; quiet = lambda s: kind == "x" and int(s) in still
        rise = (lambda s: .45 + .55 * s / steps) if kind == "r" else lambda s: 1.0
        for s in hit:   # 強拍: 全員の太鼓、歪んだ低音、ぶつかる和音
            heavy = s in (0, half) or kind in "hx"; w = rise(s)
            add(drum, b, s, any_(big), (1.05 if heavy else .8) * w); put(low, at(b, s), bass(r - (12 if kind == "h" else 0), (.42 if kind == "h" else .2), 1.5 + level) * .34 * w)
            for j, m in enumerate([r, c[0], c[1], c[1] + 1 if foe else c[2]]):   # 半音でぶつける
                put(high, at(b, s) + near(5), stab(m, six * (5 if kind == "h" else 1.5)) * .17 * w, .5 - .25 * j)
            for j, m in enumerate(c[1:]): put(high, at(b, s) + near(5), chop(m + 12, .16, b, s) * .13 * w, .7 * j - .7)
        for s in range(steps):   # 間を埋める中くらいの太鼓と、休まない低音と、弦の刻み
            if quiet(s): continue
            on = s in hit; w = rise(s)
            add(drum, b, s, any_(mid), (.50 if not on else .34) * w * (1 if foe or s % 2 or kind in "dr" else .5) * (.45 if kind == "h" else 1))
            if foe and kind != "h": add(drum, b, s + .5, any_(top), .2 * w)
            put(low, at(b, s), bass(r + (12 if s in (steps // 3, steps * 3 // 4) else 1 if s == steps - 1 and foe else 0), six * .9, 1.2 + .9 * level) * (.30 if on else .19) * w)
            for q in (0, .5) if foe or kind in "dr" or b % 2 else (0,):
                m = c[(s + int(q * 2)) % 3] + 12 + (up if kind == "r" else 0); put(high, at(b, s + q) + near(3), chop(m, six * .7, b, s + q) * (.15 if on else .09) * w, -.6)
                if foe: put(high, at(b, s + q) + near(3), chop(m + 7, six * .6, b, s + q) * .07 * w, .6)
        for s in hits["back"]:   # 裏を割る乾いた音
            if not quiet(s): put(drum, at(b, s), rim(.62 + .1 * level), .1); add(drum, b, s, any_(top), .5)
        if kind == "r" or kind == "x" or b % 4 == 3:   # 畳みかけ。終わりは倍の細かさ
            for s in np.arange(steps - 2 if kind == "x" else 0 if kind == "r" else steps - 6, steps, .5): add(drum, b, s, any_(top if int(s * 2) % 3 else mid), .35 + .5 * (s % steps) / steps); put(drum, at(b, s), rim(.1 + .35 * s / steps), .1)
        for s, a in spark[kind if kind in spark else "a"]:
            if not quiet(s): a, x = a; add(high, b, s, x(), a * (.75 + .25 * level))
        if foe:
            for s in range(steps):   # 足で踏む太鼓。駆ける馬のように、休まない
                if not quiet(s): put(drum, at(b, s), step * (.62 if s % 3 else .8) * rise(s), 0)
            for s in hit: a, x = spark["hit"]; add(high, b, s, x(), a * rise(s))
            if kind != "x": add(high, b, 0, high_(c, steps * six, six, b), 1)
            if b % 4 == 0 or kind == "h" or form[b - 1] == "x":   # 吠える低い管
                for m, g in ((r, 0), (r + 7, -.5), (r + 12, .5), (r + 13, .2)): put(high, at(b), roar(m, 7 * six) * .34, g)
        if b % 8 == 0 or form[b - 1] in "xr": add(high, b, 0, blast(), .5 + .15 * level); add(drum, b, 0, any_(big), 1.1)
        for s, l, m in lead[b]:   # 旋律。一つの音を、強く短く、何度も打つ
            for p in (0,) if held else np.arange(0, l, 1.0):
                if p % 4 == 1 and l > 2 or quiet(s + p): continue
                w = (1 if p == 0 else .78 if p % 4 == 0 else .58) * rise(s); k = six * (l * .95 if held else 1.9 if p % 4 == 0 and l > 2 else .9 if l >= 1 else .5); v = m + lift[b]
                for f, d, a, g, ms, only in sing:
                    if foe or not only: put(song, at(b, s + p) + (near(ms) if ms else 0), f(v + d, k) * a * w, g)
    # それぞれを一度つぶしてから重ねる。太鼓は芯を残す
    even = lambda x, a: np.tanh(x / np.sqrt((x ** 2).mean() + 1e-12) * a) / a
    drum = even(drum, .24); e = np.convolve(abs(drum).mean(1), np.hanning(1600) / 800, "same"); dip = (1 - .45 * np.clip(e / np.percentile(e, 95), 0, 1))[:, None]   # 太鼓の間は、ほかが少し引いて、当たりを通す
    x = drum * parts[0] + (even(low, .45) * parts[1] + even(high, .3) * parts[2]) * dip + even(song, .3) * parts[3] * dip ** .4
    return hall(x if flow is None else x * flow(n)[:, None], *room)


def part(out, six, steps=12, form=FORM):   # 動きだす層も、黙る所をそろえる
    for b, kind in enumerate(form):
        if kind == "x": i = np.arange(int((b * steps + steps // 3 - .4) * six * SR), int((b * steps + steps - 2) * six * SR)); k = np.minimum(np.minimum(np.arange(len(i)), np.arange(len(i))[::-1]) / 600, 1); out[i] *= (1 - .97 * k)[:, None]
    return out


def tell(form, phrases, steps):   # 一小節ずつの節 [(何個目, 長さ, 高さ)] を、型に合わせて言う。d は二小節ぶんを一小節に畳み、h は伸ばし、r は登り、x は頭と終わりだけを打つ
    out = []
    for b, kind in enumerate(form):
        p, q = phrases[b % len(phrases)], phrases[(b + 1) % len(phrases)]; a, z = p[0][2], p[-1][2]
        out.append({"d": [(o + s / 2, l / 2, m) for o, e in ((0, p), (steps / 2, q)) for s, l, m in e], "x": [(0, 2, a), (2, steps // 3 - 2, z), (steps - 2, 1, z), (steps - 1, 1, z + 1)],
                    "r": [(i * 2, 2, a + [0, 1, 3, 4, 6, 7, 9, 10, 12, 13][i]) for i in range(steps // 2)], "h": [(0, steps // 2, a), (steps // 2, steps - steps // 2, z)]}.get(kind, p))
    return out
def deep(m): return (m - 36) % 12 + 36   # 低音の高さへ
def both(steps, six, form, stir, tail, *a, **k): return war(False, six, *a, steps=steps, form=form, **k), part(hall(stir, *tail), six, steps, form), war(True, six, *a, steps=steps, form=form, **k)


# --- 石番兵 --- 4 拍子を 3+3+2 に割る。レ・ミ♭・ソ・ラ・ド。いちばん低く大きい太鼓が主役で、石の板が鳴り、低い声の群れが主題「レ・ミ♭・ラ」を吠える
def stone():
    six = .15625; steps = 16; form = "abaxabdx" "hhaxaddr" "ababadrx"; lift = [0] * 12 + [1] * 4 + [3] * 8; rng = make.rng; at = lambda b, s=0.0: (b * steps + s) * six * SR
    throat = lambda q: np.exp(-((q - 330) / 130) ** 2) + .5 * np.exp(-((q - 640) / 150) ** 2) + .12
    slab = lambda m, sec=1.6: modes(hz(m), sec, [(1, 1, 3.6), (2.76, .35, 6), (5.4, .16, 10), (8.9, .06, 16)]) + np.pad(noise(1600, band(900, 5000)) * np.exp(-np.arange(1600) / 160), (0, int(sec * SR) - 1600)) * .1
    chant = lambda m, l: np.tanh(2.2 * sum(reed(hz(m + d), l + .05, .35, .012, .07, .05, throat) for d in (-.12, .03, .14)) / 2) * .9   # 低い声の群れ
    gut = functools.cache(lambda m, l: sum(np.sin(TAU * hz(m) * h * t_of(.4)) * h ** -1.0 * np.exp(-t_of(.4) * (6 + 2.4 * h)) for h in range(1, 12)) * np.minimum(t_of(.4) / .002, 1) * edge(int(.4 * SR), 1e-4, .05))   # はじく低い弦
    clack = lambda: pan(modes(rng.uniform(700, 1150), .12, [(1, 1, 45), (1.83, .7, 60), (3.1, .4, 90)]), rng.uniform(-.8, .8)); plate = lambda: pan(slab(50 + 7 * rng.integers(2)), rng.uniform(-.5, .5))
    fallen = lambda: pan(make.rubble(2.0, 26, lambda k: .5 * (1 - k) ** 1.5), -.2) + pan(grit(2.0, 150, 1200, make.die(5), .5), .3)
    hits = {"a": (0, 3, 6, 8, 11, 14), "b": (0, 3, 6, 10, 12, 14), "d": (0, 1.5, 3, 4, 5.5, 7, 8, 9.5, 11, 12, 13.5, 15), "r": (0, 4, 8, 10, 12, 13, 14, 15), "h": (0, 6, 8, 14), "x": (0, 3, 14, 15), "back": (4, 12)}
    spark = {"hit": (.35, plate), "a": [(s, (.5 if s in (3, 6, 11, 14) else .22, clack)) for s in range(16)] + [(0, (.5, plate)), (6, (.4, plate))], "h": [(0, (.8, plate)), (6, (.6, plate)), (14, (.6, plate))]}
    keys = [38, 38, 36, 38, 43, 45]; root = [deep(keys[b // 4] + lift[b]) for b in range(24)]; chord = [[m + lift[b] for m in {38: (50, 57, 62), 36: (48, 55, 63), 43: (50, 55, 62), 45: (51, 57, 64)}[keys[b // 4]]] for b in range(24)]
    tune = [[(0, 6, 62), (6, 6, 63), (12, 4, 57)], [(0, 6, 62), (6, 2, 63), (8, 8, 67)], [(0, 6, 60), (6, 6, 57), (12, 4, 55)], [(0, 3, 62), (3, 3, 63), (6, 10, 69)]]; lead = tell(form, tune, steps)
    stir = np.zeros((60 * SR, 2))
    for b in range(24):   # 動きだす: 爪弾く低い弦と、小さな石
        for s, k in [(0, 0), (3, 0), (6, 1), (8, 0), (11, 7), (14, 0)]: put(stir, at(b, s), gut(root[b] + 12 + k, 0) * (.5 if s in (0, 8) else .3), .25)
        for s in (4, 10, 12): put(stir, at(b, s), pan(modes(880, .12, [(1, 1, 45), (1.83, .7, 60)]), 0).mean(1) * .12, -.6 + .1 * s)
    sing = [(chant, -12, .62, -.25, 6, 0), (chant, 0, .40, .25, 6, 0), (brass, -12, .30, 0, 0, 0), (chant, -24, .45, .4, 6, 1), (bite, 0, .22, -.5, 4, 1)]
    look = dict(lift=lift, skins=(94, 132, 205), chop=lambda m, l, b, s: gut(m - 12, 0), sing=sing, roar=chant, parts=(1.35, .55, .65, 1.0), room=(2.0, .2, 180, 5000))
    def begin():   # 開始用: 9 小節目から三つ。地響きの一打ごとに石の板が積み上がり (五つ。間が詰まっていく)、胸の筋が三つ灯り、響きだけを残して黙り、次の小節の頭へ踏みこむ
        kinds = form[:9] + "hrx" + form[12:]; x = war(True, six, {**hits, "h": (0, 8), "r": (0, 6, 12), "x": (0, 3, 6, 14, 15)}, root, chord, tell(kinds, tune, steps), spark, fallen, steps=steps, form=kinds, **look)
        boom = lambda: sink(1.6, 88, .42, 2.8, 1.3) + knock(1.6, 15, 1.1, .8)
        for i, q in enumerate((0, 8, 16, 22, 28)): put(x, at(9, q), boom() * (.45 + .07 * i), 0); put(x, at(9, q), slab(38 + 5 * i) * .35, -.5 + .25 * i); x[int(at(9, q)):][:2 * SR] += fallen() * .5
        for i, q in enumerate((0, 3, 6)):
            put(x, at(11, q), boom() * (.8 + .1 * i), 0)
            for m, g in ((50 + 7 * i, -.4), (57 + 7 * i, .4)): put(x, at(11, q), slab(m + 12, 1.6) * .4, g); put(x, at(11, q), chant(m, .4 if i < 2 else 1.1) * .22, -g)
        return x, at(9), 3 * steps * six
    return *both(steps, six, form, stir, (2.4, .3, 150, 3000), hits, root, chord, lead, spark, fallen, **look), begin()


# --- 水晶の大空洞 --- 7 拍子 (十六分 14 個を 4+4+6)。明るく浮いた音階 (ミ・ファ♯・ソ♯・ラ♯・シ・ド♯・レ♯) を、低い音が暗く読みかえる。主役は硝子の輪で、3・5・7 の周期で回りながら打ち合う。太鼓は高く軽く、砕ける水晶が裏を割る
def crystal_hall():
    six = .125; steps = 14; form = "abaxabdx" "ababaddr" "haaxabdd" "ababadrx"; lift = [0] * 16 + [2] * 8 + [3] * 8; rng = make.rng; at = lambda b, s=0.0: (b * steps + s) * six * SR
    glass = functools.cache(lambda m, sec: sum(modes(hz(m) * d, sec, [(1, 1, 2.6 / sec + .5), (2.32, .34, 4), (4.25, .18, 7), (6.63, .08, 12)], .002) for d in (1, 1.0023)) / 2)
    crash = lambda sec: noise(int(sec * SR), band(2200, 8000)) * np.exp(-t_of(sec) * 13 / sec) * np.minimum(t_of(sec) / .001, 1) + .8 * modes(rng.uniform(2300, 3900), sec, [(1, 1, 12), (1.47, .7, 20), (2.09, .5, 30)])
    chip = lambda: pan(crash(.22), rng.uniform(-.8, .8)); burst = lambda: pan(crash(1.6), -.4) + pan(crash(1.6), .5)
    keys = [49, 45, 42, 47, 44, 49, 42, 47]; tones = {49: (64, 66, 71), 45: (61, 63, 68), 42: (57, 61, 64), 47: (61, 66, 71), 44: (59, 63, 66)}
    root = [deep(keys[b // 4] + lift[b]) for b in range(32)]; chord = [[m + lift[b] for m in tones[keys[b // 4]]] for b in range(32)]
    hits = {"a": (0, 4, 8, 11), "b": (0, 2, 4, 8, 10, 12), "d": (0, 2, 4, 5.5, 7, 9, 11, 12.5), "r": (0, 4, 8, 10, 11, 12, 13), "h": (0, 4, 8), "x": (0, 2, 12, 13), "back": (4, 8)}
    def spin(period, a, up): return [(s, (a, lambda m=m: pan(glass(m, .9), rng.uniform(-.9, .9)))) for s, m in zip(np.arange(0, 14, period), np.array([64, 71, 78, 80, 76, 83, 71, 75, 78, 80]) + up)]   # 周期の違う輪
    spark = {"hit": (.6, chip), "a": [(s, (.7, chip)) for s in (4, 8, 13)] + spin(1.5, .34, 0) + spin(2.5, .30, 12), "h": [(s, (1.0, chip)) for s in (0, 4, 8)] + spin(1, .4, 0)}
    lead = tell(form, [[(0, 4, 73), (4, 4, 80), (8, 6, 78)], [(0, 8, 76), (8, 6, 75)], [(0, 4, 73), (4, 4, 76), (8, 6, 80)], [(0, 8, 78), (8, 3, 76), (11, 3, 75)]], steps)
    stir = np.zeros((56 * SR, 2))
    for b in range(32):   # 動きだす: 小さな輪が増えて、回りだす
        for i, s in enumerate((0, 3, 5, 8, 10, 12)): put(stir, at(b, s), glass([64, 71, 78, 80, 76, 83][(i * 2 + b) % 6], 1.8) * (.3 if i % 2 == 0 else .2), .85 * np.sin(i + b))
        for s, a in [(0, .5), (8, .3)]: put(stir, at(b, s), modes(hz(root[b] + 12), .9, [(1, 1, 4), (2, .4, 6), (3, .2, 9)], .01) * a, 0)
    beam = lambda m, l: glass(m, max(l, .35)) * 1.1
    sing = [(beam, 0, .62, -.3, 3, 0), (bite, -12, .44, .2, 4, 0), (beam, 12, .30, .4, 3, 0), (brass, -24, .34, .1, 0, 0), (bite, 0, .32, -.45, 4, 1), (brass, -12, .30, .3, 0, 1)]
    def whirl(c, l, six_, b): x = np.zeros((int(l * SR) + SR, 2)); [put(x, i * six_ / 2 * SR, glass(c[i % 3] + 24 + b % 4, .5) * .08 * (1 + b % 4), np.sin(i * .9)) for i in range(int(l / six_) * 2)]; return x   # 輪が倍の速さで巻き上がる
    look = dict(lift=lift, skins=(140, 196, 310), chop=lambda m, l, b, s: glass(m, .3) * .9, sing=sing, high_=whirl, parts=(.95, .55, 1.0, 1.1), room=(2.2, .26, 250, 7000))
    def begin():   # 開始用: 4 小節目から四つ、7 秒。全員の一打のあと、輪の音だけが一つずつ、やがて倍々に増えて奥へ広がり、3.5 秒でいっせいに止まる。余韻のあと、四つ打って並び、5.25 秒から光が走る
        kinds = form[:4] + "123d" + form[8:]; tune = list(lead); tune[4:8] = [[(0, 2, 73)], [(0, 2, 76)], [(0, 2, 80), (6, 2, 73), (8, 2, 76), (10, 2, 78), (12, 2, 80)], lead[14]]
        x = war(True, six, {**hits, "1": (0,), "2": (0,), "3": (0, 6, 8, 10, 12)}, root, chord, tune, spark, burst, steps=steps, form=kinds, **look); go = lambda q: at(4) + q * SR; t = (np.arange(len(x)) - at(4)) / SR
        x *= np.interp(t, [0, .25, .8, 3.48, 3.49, 3.7, 4.0, 4.23, 4.24, 5.2, 5.24], [1, 1, .01, .01, .85, .85, .02, .02, .55, .9, 1.12])[:, None]
        tones_ = [76, 78, 80, 83, 71, 75, 85, 73]; turns = [(q, .9) for q in (.5, 1, 1.5)] + [(1.75 + 1.6 * (i / 44) ** .6, .42 + .008 * i) for i in range(44)]   # 向く輪
        for i, (q, a) in enumerate(turns): deep_ = max(0, (q - 1.5) / 1.9); put(x, go(q), glass(tones_[i * 3 % 8] + 12 * (i % 3 == 2), 1.1) * a * (1 - .45 * deep_), (.25 + .7 * deep_) * (-1) ** i); put(x, go(q), crash(.06) * a * .3, .5 * (-1) ** i)
        boom = lambda: sink(1.3, 112, .42, 3.4, 1.1) + knock(1.3, 18, 1.0, .9)
        for q, a in ((0, .8), (3.5, .6), (4.25, .4), (4.5, .5), (4.75, .6), (5, .7), (5.25, 1.1)): put(x, go(q), boom() * a, 0); put(x, go(q), (glass(64, 1.6) + glass(71, 1.6)) * .35 * a, .2)
        n = int(.5 * SR); put(x, go(5.25), noise(n, band(1500, 8000)) * np.exp(-t_of(.5) * 7) * np.minimum(t_of(.5) / .002, 1) * .5, 0)   # 光が筒を走り抜ける
        return x, at(4), 4 * steps * six
    return *both(steps, six, form, stir, (3.5, .45, 250, 6500), hits, root, chord, lead, spark, burst, **look), begin()


# --- 氷晶兵 --- 6 拍子 (一小節 1.8 秒)。ヘ短調に、半音で軋む二音 (シ・ミ) を足した音階。弓で細くこすった高い弦と、氷の竪琴。主題は、六つの音がこぼれ落ちる形
def ice():
    six = .125; n = 60 * SR; rng = make.rng; at = lambda b, s=0.0: (b * 12 + s) * six * SR
    chords = [[53, 60, 65, 68, 72], [49, 56, 61, 65, 72], [46, 58, 61, 65, 67], [48, 58, 64, 67, 73], [53, 60, 64, 68, 72]]   # 8 小節ずつ
    harp = lambda m, sec=2.4, soft=1.0: sum(np.sin(TAU * hz(m) * h * (1 + .0004 * h * h) * t_of(sec)) * h ** -1.3 * np.exp(-t_of(sec) * (1.6 + 1.5 * soft * h)) for h in range(1, 12) if hz(m) * h < 11000) * np.minimum(t_of(sec) / .002, 1) * edge(int(sec * SR), 1e-4, .1)
    shard = lambda a: a * (noise(int(.2 * SR), band(2600, 8500)) * np.exp(-t_of(.2) * 45) + .5 * modes(rng.uniform(2600, 4300), .2, [(1, 1, 28), (1.59, .6, 40)])) * np.minimum(t_of(.2) / .001, 1)
    def crash():   # 大きな氷が砕ける
        x = np.zeros((int(1.6 * SR), 2)); put(x, 0, noise(len(x), band(1400, 8000)) * np.exp(-t_of(1.6) * 5) * .5)
        for i in range(14): put(x, rng.uniform(0, .7) ** 2 * SR, shard(rng.uniform(.2, .8)), rng.uniform(-.9, .9))
        return x
    chip = lambda: pan(shard(1.0), rng.uniform(-.8, .8))
    def theme(form):   # 主題は、六つ落ちる音。二小節で一度、d では一小節に畳んで、氷の割れ目のように落とす
        fall = [0, -4, -5, -7, -8, -7]; lead = []
        for b, kind in enumerate(form):
            k = b // 8; top = [72, 73, 70, 73, 72][k]; f = [0, -3, -6, -9, -12, -9] if k == 3 else fall; half = f[:3] if b % 2 == 0 else f[3:]
            lead.append({"d": [(i * 2, 2, top + d) for i, d in enumerate(f)], "x": [(0, 3, top), (3, 1, top + f[1]), (10, 1, top + f[2]), (11, 1, top + f[1])], "r": [(i * 2, 2, top + f[5 - i]) for i in range(6)], "h": [(0, 6, top + half[0]), (6, 3, top + half[1]), (9, 3, top + half[2])]}.get(kind) or [(0, 3, top + half[0]), (3, 5, top + half[1]), (8, 4, top + half[2])])
        return lead
    root = [(chords[b // 8][0] + LIFT[b] - 36) % 12 + 36 for b in range(40)]; chord = [[m + LIFT[b] for m in chords[b // 8][1:4]] for b in range(40)]
    hits = {"a": (0, 3, 6, 8, 10), "b": (0, 2, 3, 6, 9, 11), "d": (0, 1.5, 3, 4, 5, 6, 7.5, 9, 10, 11), "r": (0, 3, 6, 8, 9, 10, 11), "h": (0, 6, 11), "x": (0, 1.5, 3, 10, 11), "back": (3, 9)}
    spark = {"hit": (.55, chip), "a": [(3, (.62, chip)), (9, (.62, chip))] + [(s, (.3, chip)) for s in (1, 5, 7, 11)], "d": [(s, (.45, chip)) for s in range(1, 12, 2)], "r": [(s, (.15 + .04 * s, chip)) for s in range(12)], "h": [(3, (.8, chip)), (9, (.8, chip))]}
    stir = np.zeros((n, 2))
    for b in range(40):   # 動きだす: 竪琴が六つずつ回り、低い弦をはじく
        c = [m + LIFT[b] for m in chords[b // 8]]
        for i, j in enumerate([0, 2, 3, 4, 3, 2]): put(stir, at(b, i * 2), harp(c[j] + 12, 1.2, 1.4) * (.30 if i % 3 == 0 else .2), .5 * np.sin(i * 1.1))
        for s, a in [(0, .5), (6, .3)]: put(stir, at(b, s), harp(c[0] + (12 if c[0] < 50 else 0), 1.0, 1.8) * a, 0)
    play = lambda foe, form=FORM: war(foe, six, hits, root, chord, theme(form), spark, crash, form=form)
    def begin():   # 開始用: 8 小節目から四つ。重い三打、畳みかけ、詰めながら登り、四つめの頭で氷がすべて割れる。そのまま次の小節の頭へ走りこむ
        x = play(True, FORM[:8] + "hdrh" + FORM[12:])
        boom = lambda: sink(1.3, 104, .42, 3.2, 1.2) + knock(1.3, 16, 1.0, .9)
        for b, s, a in [(8, 0, .5), (8, 6, .4), (8, 11, .4), (9, 0, .45), (10, 0, .4), (11, 0, .9), (11, 6, .5), (11, 11, .5)]: put(x, at(b, s), boom() * a, 0); put(x, at(b, s), brass(root[b] - 12, .7) * a * .5, -.3); put(x, at(b, s), brass(root[b], .7) * a * .4, .3)
        for s in range(36): put(x, at(8, s), shard(.12 + .010 * s), .8 * np.sin(s * 1.7))   # ひびが、頂へ向かって増えていく
        for d in (0, 1.5, 3): x[int(at(11, d)):][:int(1.6 * SR)] += crash() * (.9 - .2 * d)   # 頂
        return x, at(8), 4 * 12 * six
    return play(False), part(hall(stir, 2.0, .3, 250, 6000), six), play(True), begin()


# --- 鋼球兵 --- 5 拍子 (十六分 20 個を 6+6+4+4、一小節 2.5 秒)。全音と半音が代わるがわる並ぶ、落ち着く所のない音階。機械のように乱れない刻み。銅鑼、鉄の管、鉄床、歯を食いしばるような歪んだ音が主役。主題は「ド・ファ♯・ミ♭」
def steel():
    six = .125; steps = 20; form = "habahbdx" "abhbaddr" "habdadrx"; lift = [0] * 12 + [1] * 4 + [3] * 8; rng = make.rng; at = lambda b, s=0.0: (b * steps + s) * six * SR
    gong = lambda f, sec=3: sum(modes(f * d, sec, [(1, 1, .9), (1.483, .6, 1.1), (2.09, .5, 1.4), (2.56, .35, 1.8), (3.37, .22, 2.4), (4.12, .14, 3), (5.43, .07, 4)], .004) for d in (1, 1.006)) / 2
    pipe = functools.cache(lambda m, l: modes(hz(m), .8, [(1, 1, 5), (2.756, .5, 8), (5.404, .25, 14), (8.93, .1, 22)], .001))
    saw = functools.cache(lambda m, l, dirt=4.0: np.tanh(dirt * sum(np.sin(TAU * hz(m) * h * t_of(l) + h) / h for h in range(1, 16) if hz(m) * h < 7000)) * np.exp(-t_of(l) * .9 / l) * edge(int(l * SR), .002, .02))
    grind = lambda m, l: saw(m, l, 5.0) * (1 + .5 * np.sign(np.sin(TAU * 16 * t_of(l))))   # 歯を食いしばる音
    anvil = lambda: pan(pipe(57, 0) * .4 + .8 * modes(rng.uniform(1250, 1400), .8, [(1, 1, 9), (1.53, .8, 12), (2.31, .6, 16), (3.17, .4, 22)], .001) + .5 * noise(int(.8 * SR), band(1500, 7000)) * np.exp(-t_of(.8) * 60), rng.choice([-.45, .45]))
    tick = lambda: pan(modes(rng.uniform(2100, 2500), .09, [(1, 1, 60), (1.71, .5, 80)], .001), rng.uniform(-.7, .7)); tube = lambda: pan(pipe(48 + 6 * rng.integers(3), 0), rng.uniform(-.6, .6))
    hits = {"a": (0, 3, 6, 9, 12, 16, 18), "b": (0, 2, 6, 8, 12, 14, 16, 19), "d": (0, 3, 6, 8, 10, 13, 16, 18), "r": (0, 6, 12, 14, 16, 17, 18, 19), "h": (0, 6, 12, 16), "x": (0, 3, 6, 18, 19), "back": (6, 16)}
    spark = {"hit": (.45, anvil), "a": [(6, (.7, anvil)), (16, (.7, anvil))] + [(s, (.42, tube)) for s in (0, 3, 9, 12, 14)] + [(s / 2, (.34 if s % 4 == 0 else .18, tick)) for s in range(40)], "h": [(s, (.9, anvil)) for s in (0, 6, 12, 16)]}
    keys = [48, 48, 51, 54, 51, 45]; root = [deep(keys[b // 4] + lift[b]) for b in range(24)]; chord = [[deep(keys[b // 4]) + 12 + lift[b] + o for o in (0, 6, 9)] for b in range(24)]
    tune = [[(0, 6, 60), (6, 6, 66), (12, 8, 63)], [(0, 12, 64), (12, 4, 63), (16, 4, 60)], [(0, 6, 60), (6, 6, 66), (12, 8, 69)], [(0, 6, 70), (6, 6, 69), (12, 8, 66)]]; lead = tell(form, tune, steps)
    stir = np.zeros((60 * SR, 2))
    for b in range(24):   # 動きだす: 鉄の管が 6+6+4+4 を刻み、低い音が一つ所で脈打つ
        for s, d, a in [(0, 0, .5), (6, 6, .3), (12, 3, .34), (16, 0, .3)]: put(stir, at(b, s), pipe(root[b] + 12 + d, 0) * a, -.4 + .05 * s)
        for s in range(0, 20, 2): put(stir, at(b, s), saw(root[b] + 12, .16, 1.2) * (.14 if s in (0, 6, 12, 16) else .06), .1)
    sing = [(grind, -12, .50, -.25, 0, 0), (grind, -11.93, .40, .3, 0, 0), (brass, -12, .34, .1, 0, 0), (grind, 0, .24, -.5, 0, 1), (brass, -24, .30, .4, 0, 1)]
    shriek = lambda c, l, six_, b: pan(sum(np.sin(TAU * np.cumsum(hz(c[2] + 24 + d) * 2 ** (.5 * t_of(l) / l)) / SR) for d in (0, .9, 1.1)) * (t_of(l) / l) ** 2 * edge(int(l * SR), .05, .01) * .05 * (1 + b % 4), .4 * (-1) ** b)   # 鉄が軋みながら、段々に高くなる
    look = dict(lift=lift, skins=(122, 158, 262), chop=lambda m, l, b, s: saw(m - 12, l, 2.0), stab=lambda m, l: .6 * brass(m, l) + .6 * (pipe(m, 0) * edge(int(.8 * SR), 1e-4, .05))[:int(l * SR)], sing=sing, high_=shriek, roar=grind, parts=(.95, .75, .95, 1.0), room=(1.4, .16, 200, 6500))
    blast = lambda: pan(gong(hz(48)), 0) + pan(gong(hz(54)), .4) * .6
    def begin():   # 開始用: 5 小節目から三つ。全員の一打のあと、銅鑼の余韻だけにして、球の転がる音を聞かせる。もう一打、また引いて、止まる一打。一息おいて、全員で火花の筋が走り、次の小節へなだれこむ
        kinds = form[:5] + "hhd" + form[8:]; x = war(True, six, {**hits, "h": (0,)}, root, chord, tell(kinds, tune, steps), spark, blast, steps=steps, form=kinds, **look); t = (np.arange(len(x)) - at(5)) / SR
        x *= np.interp(t, [0, .3, .8, 2.47, 2.49, 2.75, 3.2, 4.97, 4.99], [1, 1, .02, .02, 1, 1, .02, .02, 1])[:, None]
        boom = lambda: sink(1.3, 108, .42, 3.4, 1.2) + knock(1.3, 17, 1.0, .9)
        for q, a in ((0, .9), (20, .7), (35, 1.5), (40, 1.0)):
            put(x, at(5, q), boom() * a, 0); x[int(at(5, q)):][:int(.8 * SR)] += anvil() * a * .6
            if q != 35: put(x, at(5, q), gong(hz(36), 4) * .6 * a, -.2); put(x, at(5, q), gong(hz(42), 4) * .36 * a, .3)
            else: put(x, at(5, q), (brass(36, .22) + brass(42, .22)) * .5, 0)
        for i in range(40): x[int(at(7) + 2.4 * SR * (i / 40) ** .8):][:int(.09 * SR)] += tick() * (.25 + .012 * i)   # 火花の筋。詰まっていく
        return x, at(5), 3 * steps * six
    return *both(steps, six, form, stir, (1.8, .25, 200, 5000), hits, root, chord, lead, spark, blast, **look), begin()


def wall():   # 開始用の曲だけに使う。息をする壁の声: 一つの低い声の倍音だけで叫び、平たい太鼓の輪と、乾いた種の鳴り物が刻む
    six = 10 / 64; steps = 16; form = "bxar" "dbar" "bxhr" "ddar" "bxar" "dxar"; lift = [0] * 16 + [2] * 8; rng = make.rng; at = lambda b, s=0.0: (b * steps + s) * six * SR
    tone = lambda h: 31 + 12 * np.log2(h)   # h 番目の倍音の高さ
    def cry(m, l): x = reed(hz(m), l + .06, .55, .03, .07, .08); return np.tanh(1.6 * x * (1 + .35 * noise(len(x), band(20, 70)))) * .8   # しわがれた叫び
    vowel = functools.cache(lambda m, l, d=2.0: np.tanh(d * sum(np.sin(h * TAU * hz(m) * t_of(l) + h) * (np.exp(-((h * hz(m) - (420 if int(m * 2 + l * 40) % 2 else 800)) / 190) ** 2) + .4 / h) for h in range(1, 22))) * edge(int(l * SR), .012, .03))   # 口の形を変えながら刻む低い声
    gut = functools.cache(lambda m: sum(np.sin(TAU * hz(m) * h * t_of(.16)) / h * np.exp(-t_of(.16) * (16 + 4 * h)) for h in range(1, 10)) * np.minimum(t_of(.16) / .002, 1) * edge(int(.16 * SR), 1e-4, .03))
    def seed(): m = int(rng.uniform(.05, .08) * SR); return pan(noise(m, band(2600, 7500)) * hump(m, .25), rng.uniform(-.8, .8))
    skin = lambda: pan(modes(172, .5, [(1, 1, 9), (1.59, .6, 13), (2.14, .45, 16), (2.65, .3, 20)], .002) + .5 * noise(int(.5 * SR), band(500, 2500)) * np.exp(-t_of(.5) * 60), rng.uniform(-.5, .5))
    tek = lambda a: a * (noise(int(.12 * SR), band(1200, 4500)) * np.exp(-t_of(.12) * 50) + modes(620, .12, [(1, .6, 40), (1.6, .5, 55)], .001))
    gust = lambda: pan(noise(int(1.8 * SR), band(300, 2600)) * np.exp(-t_of(1.8) * 2.2) * np.minimum(t_of(1.8) / .02, 1), 0)
    hits = {"a": (0, 3, 6, 8, 12, 14), "b": (0, 2, 4, 7, 8, 10, 12, 15), "d": (0, 1.5, 3, 4, 6, 7, 8, 9.5, 11, 12, 14, 15), "r": (0, 4, 8, 10, 12, 13, 14, 15), "h": (0, 6, 12), "x": (0, 2, 4, 14, 15), "back": (4, 12)}
    spark = {"hit": (.55, skin), "a": [(s / 2, (.55 if s % 8 == 4 else .28, seed)) for s in range(32)] + [(s, (.45, skin)) for s in (3, 6, 10, 14)], "r": [(s / 2, (.15 + .02 * s, seed)) for s in range(32)]}
    keys = [43] * 12 + [41] * 4 + [43] * 8; root = [deep(keys[b] + lift[b]) for b in range(24)]; chord = [[tone(h) + keys[b] - 43 + lift[b] for h in (3, 4, 5)] for b in range(24)]
    lead = tell(form, [[(s, l, tone(h)) for s, l, h in p] for p in ([(0, 12, 8), (12, 4, 9)], [(0, 8, 10), (8, 8, 11)], [(0, 6, 12), (6, 6, 11), (12, 4, 9)], [(0, 4, 14), (4, 4, 12), (8, 8, 10)])], steps)
    sing = [(cry, 0, .50, -.3, 5, 0), (cry, .09, .44, .3, 5, 0), (cry, -12, .44, 0, 5, 0), (cry, 12, .20, -.5, 5, 1), (brass, -24, .34, .4, 0, 1)]
    howl = lambda c, l, six_, b: pan(sum(np.sin(TAU * np.cumsum(hz(c[2] + 12) * d * 2 ** (.35 * smooth(0, l, t_of(l)))) / SR) + .4 * np.sin(2 * TAU * np.cumsum(hz(c[2] + 12) * d * 2 ** (.35 * smooth(0, l, t_of(l)))) / SR) for d in (1, 1.013)) * (1 + .4 * noise(int(l * SR), band(20, 70))) * hump(int(l * SR), .8) * .07 * (1 + .4 * (b % 4)), .35 * (-1) ** b)
    look = dict(lift=lift, skins=(132, 176, 232), chop=lambda m, l, b, s: gut(m - 12), stab=lambda m, l: cry(m, l) * .8, bass=vowel, sing=sing, high_=howl, roar=lambda m, l: cry(m, l), rim=tek, parts=(1.1, .75, .7, 1.05), room=(1.1, .12, 220, 5500))
    def begin():   # 開始用: 1分に120拍で 6.5 秒。壁が四つ脈打ち、2 秒から吸いこんで詰めながら登り、4 秒で一度にふくらむ。5 秒から伸ばし、5.5 秒で吐ききって、次の息の頭へ入る
        st = 20; cut = int(10 * SR); go = lambda q: (3.5 + q) * SR   # 戦いの曲の、二つめの一息の頭へつなぐ
        tune = list(lead); tune[1] = [(8, 4, tone(8)), (12, 4, tone(9)), (16, 4, tone(10))]; tune[2] = [(0, 4, tone(11))] + [(q, 2, tone(8 + (q - 4) / 2)) for q in range(4, 20, 2)]; tune[3] = [(0, 8, tone(16)), (8, 4, tone(14)), (12, 2, tone(12))]
        x = war(True, .125, {**hits, "1": (8, 12, 16), "r": (0, 4, 8, 12, 14, 16, 17, 18, 19), "3": (0, 8, 12)}, root, chord, tune, spark, gust, steps=st, form=form[0] + "1r3" + form[4:], **look); t = (np.arange(len(x)) - go(0)) / SR
        x *= np.interp(t, [0, 1.4, 1.5, 2, 3.9, 4, 5.6, 6.3, 6.48, 6.5], [.7, .8, .95, .9, .95, 1.15, 1, .4, .25, 0])[:, None]
        boom = lambda: sink(1.3, 104, .42, 3.2, 1.2) + knock(1.3, 16, 1.0, .9)
        for q, a in ((0, .45), (.5, .5), (1, .58), (1.5, .68), (2, .7), (4, 1.1), (5, .75), (5.5, .8)): put(x, go(q), boom() * a, 0); x[int(go(q)):][:int(.5 * SR)] += skin() * a * .6; put(x, go(q), cry(31, .4) * a * .4, 0)
        n = 2 * SR; u = np.arange(n) / n; put(x, go(2), (noise(n, band(300, 1500)) * (1 - u) + noise(n, band(1200, 5200)) * u) * u ** 1.6 * .5 * np.minimum((1 - u) * 60, 1), 0)   # 吸う
        for m, g in ((43, -.4), (50, .4), (55, 0)): put(x, go(5), cry(m, .5) * .22, g)   # 伸ばす
        n = SR; u = np.arange(n) / n; put(x, go(5.5), noise(n, band(250, 2400)) * np.minimum(u * 40, 1) * (1 - u) ** 1.2 * .55, 0)   # 吐く
        x[cut:] = 0; return x, go(0), 6.5
    return begin()


# --- 地層を泳ぐエイ (グランドキャニオンの奥) --- ト短調。1分に120拍で、開始用の曲と同じ速さ。2 秒の小節を 3+3+3+3+2+2 に割り、低い弦がうねる。低い声の群れと笛が、切らずにすべる一本の旋律を歌い、笛の影が半拍おくれて追う。吸い込んで黙ったあとの一打で、飛び出す。高さはどれも平均律に合わせる
def canyon():
    six = .125; steps = 16; bar = steps * six; form = "abab" "abdr" "hbdr" "abab" "hhhb" "abdr" "hbdr" "abrx"; bars = len(form); n = int(bars * bar * SR); rng = make.rng; at = lambda b, s=0.0: (b * steps + s) * six * SR
    jumps = ((8, 9), (24, 10), (31, 6), (0, 6)); lift = [0] * 20 + [2] * 7 + [0] * 5   # 大きな一打の小節と、ふだんよりどれだけ大きいか (dB)。初めの二つが、飛び出す所。あとは、最後の一打と、戦いの頭
    hits = {"a": (0, 3, 6, 9, 12, 14), "b": (0, 3, 6, 8, 11, 14), "d": (0, 1.5, 3, 4.5, 6, 8, 9.5, 11, 12, 14), "r": (0, 4, 8, 10, 12, 13), "h": (0, 6, 9, 12, 14), "x": (0, 2, 4, 14, 15), "back": (4, 12)}
    root = [43, 43, 36, 38, 43, 41, 39, 38, 43, 46, 36, 38, 43, 39, 36, 38, 36, 43, 39, 38, 43, 41, 39, 38, 43, 46, 36, 38, 43, 43, 38, 43]
    chord = [{43: (50, 55, 58), 36: (48, 55, 63), 38: (50, 54, 57), 41: (48, 53, 57), 39: (51, 55, 58), 46: (50, 53, 58)}[r] for r in root]
    swim = [[(0, 3, 55), (3, 3, 58), (6, 6, 62), (12, 2, 60), (14, 2, 58)], [(0, 3, 56), (3, 3, 60), (6, 6, 62), (12, 4, 55)], [(0, 3, 60), (3, 3, 63), (6, 6, 67), (12, 2, 65), (14, 2, 63)], [(0, 6, 62), (6, 3, 60), (9, 3, 57), (12, 4, 54)]]
    rise = [[(0, 3, 55), (3, 3, 58), (6, 6, 62), (12, 2, 65), (14, 2, 62)], [(0, 3, 60), (3, 3, 65), (6, 6, 69), (12, 2, 67), (14, 2, 65)], [(0, 3, 67), (3, 3, 63), (6, 6, 70), (12, 4, 67)], [(0, 4, 62), (4, 4, 66), (8, 6, 69)]]
    leap = [[(0, 6, 74), (6, 3, 70), (9, 3, 67), (12, 2, 68), (14, 2, 70)], [(0, 6, 74), (6, 3, 77), (9, 3, 74), (12, 4, 70)], [(0, 3, 72), (3, 3, 75), (6, 6, 79), (12, 2, 75), (14, 2, 72)], [(0, 4, 74), (4, 4, 69), (8, 4, 66), (12, 3, 62)]]
    turn = [[(0, 3, 62), (3, 3, 58), (6, 6, 55), (12, 2, 57), (14, 2, 58)], [(0, 3, 63), (3, 3, 58), (6, 6, 55), (12, 4, 58)], [(0, 3, 60), (3, 3, 63), (6, 6, 67), (12, 4, 63)], [(0, 6, 62), (6, 3, 66), (9, 3, 69), (12, 4, 66)]]
    dive = [[(0, 8, 60), (8, 8, 63)], [(0, 8, 62), (8, 8, 58)], [(0, 8, 63), (8, 8, 67)], [(0, 6, 62), (6, 6, 66), (12, 4, 69)]]   # 深く潜る
    tune = swim + rise + leap + turn + dive + rise + leap + swim[:2] + [[(0, 4, 62), (4, 4, 66), (8, 6, 69)], [(0, 2, 67), (2, 3, 55), (14, 2, 54)]]
    def line(notes, voice, shift, glide, seed, wave):   # 切らずにすべる、一本の声。強さは一小節に一度、波のように寄せる。ひと回りで位相も元に戻す
        k = np.arange(n) / SR; m, a = np.zeros(n), np.zeros(n); cyc = lambda x, sec, back: np.roll(np.fft.irfft(np.fft.rfft(x) * np.fft.rfft(np.hanning(int(sec * SR)) / np.hanning(int(sec * SR)).sum(), n), n), -int(back * SR))
        for b, bar_ in enumerate(notes):
            for s, l, p in bar_: i, j = int(at(b, s)), int(at(b, s + l)); m[i:j] = p + shift + lift[b]; a[i:j] = 1 - .35 * np.linspace(0, 1, j - i) ** 2
        on = np.maximum.accumulate(np.where(a > 0, np.arange(n), 0)); m = cyc(m[on], glide * 2, glide * 1.0); a = np.clip(cyc(a, .05, .025), 0, 1)
        f = hz(m + .13 * np.sin(TAU * 5 * k + seed) * smooth(.1, .5, a) + .025 * np.sin(TAU * .25 * k + seed)); f *= np.round(f.sum() / SR) / (f.sum() / SR)
        return voice(TAU * np.cumsum(f) / SR, f, a * (1 - wave + wave * np.sin(np.pi * (k % bar) / bar) ** .7))
    def strings(ph, f, a): return sum(np.sin(h * ph + h * h) * h ** -.75 * np.exp(-(h * f / 5200) ** 2) * a ** (1 + .12 * h) / (1 + (150 / (h * f)) ** 2) for h in range(1, 22))
    def voices(ph, f, a): o = .5 - .5 * np.cos(TAU * np.arange(n) / SR / bar); return sum(np.sin(h * ph + h * h) * (np.exp(-((h * f - 420 - 330 * o) / 170) ** 2) + .55 * np.exp(-((h * f - 900 - 250 * o) / 220) ** 2) + .16 / h) for h in range(1, 24)) * a   # 口の形が、ゆっくり「お」から「あ」へ開く
    def flute(ph, f, a): return (np.sin(ph) + .34 * np.sin(2 * ph) + .2 * np.sin(3 * ph) * a + .1 * np.sin(4 * ph) + .22 * noise(n, band(700, 5000)) * (.6 + .4 * np.sin(ph))) * a   # 息の混じる、太い笛
    def many(notes, voice, shift, who, spread, width, glide, wave=.35, hard=.5):   # 少しずつ高さも揺れも違う、何人もで
        q = [2 * i / (who - 1) - 1 for i in range(who)]; x = sum(pan(line(notes, voice, shift + spread * u, glide, 2.4 * i, wave), width * u) for i, u in enumerate(q)); return np.tanh(x / np.sqrt((x ** 2).mean()) * hard) / hard
    def waves():   # 低い弦: 根音と五度を、3 個ずつの波で寄せては返す
        low = [[(0, 6, r), (6, 6, r + 7), (12, 4, r + (3 if r in (43, 36) else 4))] for r in root]; x = many(low, strings, 0, 4, .07, .7, .16, 0, .35) + .6 * many(low, strings, 12, 2, .08, .9, .16, 0, .35)
        s = np.arange(n) / SR / six % steps; u = np.where(s < 12, s % 3 / 3, s % 2 / 2); return x * (.45 + .55 * np.sin(np.pi * u) ** 2 * (1 - .25 * u))[:, None]
    def hands():   # 手で打つ、速い太鼓
        out = np.zeros((n, 2)); skin = [[sink(.22, f * rng.uniform(.97, 1.03), .66, 20, .8) + knock(.22, 34, .8, f / 110) for _ in range(4)] for f in (104, 150, 212)]
        for b, kind in enumerate(form):
            for s in np.arange(0, steps, .5 if kind in "drx" else 1):
                if kind == "x" and 5 <= s < 14: continue
                on = s in hits["a"]; i = 0 if on else (0, 2, 1, 2, 0, 1, 2, 2)[int(s * 2) % 8]; put(out, at(b, s) + max(rng.normal(0, .0025), -.004) * SR, skin[i][rng.integers(4)] * (1 if on else .42 if s % 1 == 0 else .25) * (.35 + .75 * s / steps if kind == "r" else 1), (-.5, .1, .55)[i])
        return out
    def burst(b):   # 飛び出す: 吸い込んで、黙り、岩の割れる一打と、沈む低音、飛び散るかけら
        x = np.zeros((n, 2)); m = int(1.75 * SR); u = np.arange(m) / m; t = t_of(1.6); put(x, at(b - 1), noise(m, band(300, 3800)) * u ** 2.2 * np.minimum((1 - u) * 50, 1) * .5); put(x, at(b), sink(2.4, 82, .42, 1.7, 1.9) * edge(int(2.4 * SR), 1e-3, .5))
        for p in (-.7, 0, .7): put(x, at(b) + abs(rng.normal(0, .004)) * SR, sink(1.1, 108 * rng.uniform(.95, 1.05), .5, 4, 1.1) * edge(int(1.1 * SR), 1e-3, .2) + knock(1.1, 9, 1.0, .8), p)
        put(x, at(b), noise(len(t), band(500, 6000)) * (np.exp(-t * 5) + .6 * np.exp(-t * 40)) * edge(len(t), .002, .3) * .8)
        for _ in range(70): m = int(rng.uniform(.02, .07) * SR); put(x, at(b) + (rng.exponential(.35) + .03) * SR, noise(m, band(900, 5000)) * hump(m, .08) * .3 * rng.random(), rng.uniform(-.9, .9))
        for q, g in ((31, 0), (43, -.4), (50, .4), (55, -.6), (58, .6), (62, 0)): put(x, at(b), brass(q + lift[b], 1.4) * .3, g)
        return x
    drop = lambda: pan(modes(190, .3, [(1, 1, 16), (1.59, .6, 22), (2.14, .45, 28)]), rng.uniform(-.5, .5)); gust = lambda: pan(noise(int(1.2 * SR), band(300, 2600)) * np.exp(-t_of(1.2) * 3.4) * edge(int(1.2 * SR), .01, .2), 0)
    beat = war(False, six, hits, root, chord, [[]] * bars, {"a": [(s, (.3, drop)) for s in (3, 9, 14)]}, gust, steps=steps, form=form, lift=lift, skins=(98, 140, 200), parts=(.9, .5, .2, 0), room=(1.1, .1, 220, 6000))
    late = np.roll(many(tune, flute, 12, 2, .05, .5, .12), int(2 * six * SR), 0)
    x = sum(y * 10 ** ((g - loud(y)) / 20) for g, y in ((-24, beat), (-27, hands()), (-27, waves()), (-22, many(tune, voices, -12, 5, .09, .8, .11)), (-25, many(tune, voices, 0, 3, .08, .8, .11)), (-24, many(tune, flute, 12, 2, .05, .4, .1)), (-31, late)))
    k = np.arange(n) / SR
    for b, _ in jumps[:2]: x *= np.interp(k - b * bar, [-.27, -.22, -.01, 0, .05, .5], [1, .06, .06, .7, .7, 1])[:, None]
    x *= np.interp(k - jumps[2][0] * bar, [5 * six - .1, 5 * six, 14 * six - .03, 14 * six], [1, .05, .05, 1])[:, None]; r = np.sqrt((x ** 2).mean())
    for b, up in jumps: z = burst(b) * (((k - b * bar) % k[-1] < 3) | (b in (8, 24)))[:, None]; x += z * r * 10 ** (up / 20) / np.sqrt((z[int(at(b)):][:int(.3 * SR)] ** 2).mean())
    x *= np.interp(k, [0, 4, 8], [1.22, 1.22, 1])[:, None]   # 開始用の曲から入る所で、大きさが落ちないように
    return np.roll(x, 10 * SR, 0), None, None, wall()   # 開始用の曲の終わり (10 秒) に、旋律の頭を置く


# --- 黒い塊 (溶岩の火山の奥) --- 11 拍 (4+4+3、一小節 1.375 秒)。半音のさらに半分の高さが混じり、どこにも落ち着かない声の群れが、叫ばずに打つ。刻みは逆さに満ちて、切れる。一小節おきに、終わりで何もかもが、ふいに途切れる
def void():
    six = .125; steps = 11; form = "abaxabdx" "abahabdr" "hhhxaddr" "abaxabdd" "ababadrx"; lift = [0] * 16 + [1.5] * 8 + [2.5] * 16; rng = make.rng; at = lambda b, s=0.0: (b * steps + s) * six * SR
    ah = lambda q: np.exp(-((q - 520) / 170) ** 2) + .55 * np.exp(-((q - 900) / 170) ** 2) + .25 * np.exp(-((q - 2500) / 400) ** 2) + .06
    @functools.cache
    def choir(m, l):   # 三人の声を、固まりで打つ。四分の一音ずつ違う
        return np.tanh(1.5 * sum(sum(np.sin(h * TAU * hz(m + d) * t_of(l) + h * h + d) * ah(h * hz(m)) * h ** -.3 for h in range(1, 20) if h * hz(m) < 5500) for d in (-.12, .02, .25))) * edge(int(l * SR), .012, .02)
    suck = functools.cache(lambda m, l: np.tanh(1.8 * sum(np.sin(TAU * hz(m) * h * t_of(l) + h) / h for h in range(1, 14) if hz(m) * h < 6000)) * np.linspace(.05, 1, int(l * SR)) ** 2 * edge(int(l * SR), .002, .006))   # 逆さに満ちて、切れる
    def rush(): m = int(.16 * SR); return pan(noise(m, band(600, 5000)) * np.linspace(0, 1, m) ** 2 * edge(m, .002, .004), rng.uniform(-.7, .7))
    def toll(): x = sum(a * np.sin(TAU * 98 * r * t_of(.5) + r) * np.exp(-t_of(.5) * d) for r, a, d in [(1, 1, 5), (1.41, .7, 6), (2.23, .5, 8), (3.07, .3, 10)]); return pan(x * edge(len(x), .002, .1), 0)
    pit = lambda: pan(sink(1.4, 88, .4, 3, 1.4) + grit(1.4, 160, 1200, make.die(9), .7), 0)
    hits = {"a": (0, 2, 4, 7, 8), "b": (0, 4, 5, 8, 10), "d": (0, 2, 4, 5.5, 7.5, 9.5), "r": (0, 4, 6, 7, 8, 9, 10), "h": (0, 4, 8), "x": (0, 1.5, 9, 10), "back": (4, 8)}
    spark = {"hit": (.5, toll), "a": [(s, (.5, rush)) for s in (2.7, 6.7)] + [(s, (.5, toll)) for s in (4, 8)], "h": [(s, (.9, toll)) for s in (0, 4, 8)] + [(s, (.9, rush)) for s in (2.7, 6.7, 9.7)], "r": [(s, (.15 + .05 * s, rush)) for s in range(11)]}
    keys = [38, 37.5, 36.5, 37.5, 38]; root = [keys[b // 8] + lift[b] for b in range(40)]; chord = [[keys[b // 8] + lift[b] + o for o in ((12, 16, 18.5), (12, 16.5, 19))[b // 2 % 2]] for b in range(40)]
    lead = tell(form, [[(0, 4, 62), (4, 4, 62.5), (8, 3, 66)], [(0, 8, 68.5), (8, 3, 66)], [(0, 4, 63), (4, 4, 67), (8, 3, 70.5)], [(0, 8, 69), (8, 3, 62.5)]], steps)
    stir = np.zeros((55 * SR, 2))
    for b in range(40):   # 動きだす: 逆さの短い息が、4+4+3 の頭へ向かって吸い込まれる
        for s, a in [(0, .5), (4, .3), (8, .38)]: x = suck(root[b] + 24 + (.5 if s == 4 else 0), .4); put(stir, at(b, s) - len(x), x * a * .6, .4 * np.sin(s))
    def snatch(n):   # 途切れ
        g = np.ones(n); u = np.arange(n) / SR / six
        for b in range(40):
            if b % 2: i, j = int(at(b, 9.4 if form[b] not in "xr" else 10.6)), int(at(b, 11)); g[i:j] = 0
        w = np.hanning(200); return np.fft.irfft(np.fft.rfft(g) * np.fft.rfft(np.pad(w / w.sum(), (0, n - 200))), n) * (.82 + .25 * (u % 4) / 4)
    sing = [(choir, 0, .52, -.3, 4, 0), (choir, -12, .52, .3, 4, 0), (brass, -24, .30, 0, 0, 0), (choir, 12.5, .18, -.6, 4, 1), (choir, -24, .40, .5, 4, 1)]
    def pile(c, l, six_, b): return sum(pan(choir(c[j % 3] + 12 + j * .5 + b % 4, l) * (t_of(l) / l) ** 1.5 * .10 * (1 + .3 * (b % 4)), (-.7, 0, .7)[j]) for j in range(3))   # 束のまま、段々に上がっていく
    look = dict(lift=lift, skins=(84, 120, 176), chop=lambda m, l, b, s: suck(m, l), stab=lambda m, l: choir(m, min(l, .5)), bass=lambda m, l, d: suck(m, l) if l < .15 else growl(m, l, d), sing=sing, high_=pile, roar=lambda m, l: choir(m, l) * .8, parts=(1.3, .7, .75, .95), room=(.9, .10, 200, 4500))
    def begin():   # 開始用: 6.5 秒。拍を持たず、全員の一打の間が詰まっていく。打の前には、逆さの息が明かりを飲む。4.3 秒から細かく詰めて登り、5.8 秒の一打で沈み、6.1 秒からは何も鳴らない
        kinds = "x" * len(form); one = war(True, six, {**hits, "x": (0,)}, root, chord, [[(0, 2, 62)]] * len(form), {**spark, "x": [(0, (.5, toll))]}, pit, steps=steps, form=kinds, **look)
        x = np.zeros((int(12 * SR), 2)); go = lambda q: (4.5 + q) * SR; n = int(.6 * SR); fall = np.clip((n / SR - t_of(.6)) / .42, 0, 1)[:, None] ** 1.5
        beats = [0, 1, 1.8, 2.5, 3.1, 3.6, 4, 4.3, 5.8]
        for i, q in enumerate(beats):
            a = .7 + .04 * i if i < 8 else 1.5; b = 2 + 3 * i; x[int(go(q)):][:n] += one[int(at(b)):][:n] * fall * a; x[int(go(q)):][:int(1.4 * SR)] += pit() * .5 * a
            for m, g in ((50 + i * .5, -.5), (56.5 + i * .5, .5)): put(x, go(q), choir(m, .3) * .22 * a, g)
            if 0 < i < 8: l = min(.55, (q - beats[i - 1]) * .7); put(x, go(q - l), suck(50 + i, l) * .75, .5 * (-1) ** i)
        for i in range(30):   # 詰める: 声と逆さの息が、四分の一音ずつ登る
            q = 4.3 + 1.5 * (i + 1) / 31; w = .3 + .7 * i / 30; x[int(go(q - .1)):][:int(.16 * SR)] += rush() * w * 1.6; put(x, go(q), choir(50 + i * .5, .07) * w * 1.1, .6 * (-1) ** i); put(x, go(q), (sink(.16, 130, .5, 24, .8) + knock(.16, 40, 1.0, 1.6)) * w * 1.3, 0)
        x[int(go(4.3)):][:int(1.5 * SR)] += pile([c + 2 for c in chord[8]], 1.5, six, 3) * 4
        x *= np.clip((6.08 - (np.arange(len(x)) / SR - 4.5)) / .12, 0, 1)[:, None]; return x, go(0), 6.5
    return *both(steps, six, form, stir, (2.4, .3, 200, 3000), hits, root, chord, lead, spark, pit, flow=snatch, **look), begin()


# --- 歯車と蒸気の街 (パムッカレの地下) --- 大歯車の歯が一枚進む 1.8 秒が、3 拍子の一小節。40 小節 (72 秒) で歯車が一回りする。レから始まる、古い踊りの音階。足踏みの風琴、木の板、はじく弦、太い管。薄い金属の高い鳴りは使わない (相手の折れる音のため)
def gears():
    six = .125; n = 60 * SR; rng = make.rng; at = lambda b, s=0.0: (b * 12 + s * 4) * six * SR
    chords = [[50, 57, 62, 65, 69], [55, 59, 62, 67, 71], [48, 55, 60, 64, 67], [57, 60, 64, 69, 72], [50, 57, 62, 65, 69], [46, 53, 58, 62, 65], [53, 57, 60, 65, 69], [48, 55, 60, 64, 67], [55, 59, 62, 65, 71], [57, 60, 64, 67, 69]]   # 4 小節ずつ
    wood = lambda m, sec=1.0: modes(hz(m), sec, [(1, 1, 5), (3.93, .22, 16), (9.2, .05, 40)], .002)
    string = lambda m, a=1.0, sec=.8: a * sum(np.sin(TAU * hz(m) * h * t_of(sec)) * h ** -1.2 * np.exp(-t_of(sec) * (4 + 2 * h)) for h in range(1, 10)) * np.minimum(t_of(sec) / .003, 1) * edge(int(sec * SR), 1e-4, .05)
    tock = lambda f, a: a * modes(f, .1, [(1, 1, 55), (1.7, .5, 70), (2.6, .3, 90)], .001)
    iron = lambda f, sec=.6: modes(f * rng.uniform(.98, 1.02), sec, [(1, 1, 8), (1.53, .8, 11), (2.31, .6, 15), (3.17, .4, 21)], .001) * .5 + noise(int(sec * SR), band(1800, 7000)) * np.exp(-t_of(sec) * 55) * .5
    steam = lambda l: noise(int(l * SR), band(900, 5000)) * np.exp(-t_of(l) * 4 / l) * np.minimum(t_of(l) / .006, 1)
    cog = lambda: pan(tock(rng.choice([520, 640, 760]), 1), -.6); anvil = lambda: pan(iron(940), .5) + pan(iron(1310), -.4); ring = lambda: pan(iron(1650, .3), .6); puff = lambda: pan(steam(.25), -.5)
    blast = lambda: pan(iron(560, 1.3), 0) + pan(steam(1.3), .2) * .5
    # 古い踊りの節 (4 小節ずつ)
    tune = [[(0, 0, 74), (0, 2, 77), (1, 0, 76), (1, 2, 72), (2, 0, 74)], [(0, 0, 79), (0, 2, 77), (1, 0, 74), (2, 0, 71)], [(0, 1, 76), (0, 2, 79), (1, 0, 76), (2, 0, 72)], [(0, 0, 76), (1, 0, 72), (1, 1.5, 74), (1, 2, 72), (2, 0, 69)], [(0, 0, 74), (0, 2, 77), (1, 0, 81), (2, 0, 77)],
            [(0, 0, 74), (0, 1.5, 77), (0, 2, 74), (1, 0, 70)], [(0, 0, 72), (0, 2, 77), (1, 0, 76), (2, 0, 72)], [(0, 1, 79), (0, 2, 76), (1, 0, 72), (2, 0, 67)], [(0, 0, 71), (0, 2, 74), (1, 0, 77), (2, 0, 74)], [(0, 0, 76), (1, 0, 74), (1, 2, 72), (2, 0, 69)]]
    lead = []
    for b, form in enumerate(FORM):   # 二小節で節の頭を言い、d ではその二小節を一小節に畳む
        line = tune[b // 4]; bars = [[(s * 4, m) for q, s, m in line if q == j] for j in (0, 1)]; last = line[-1][2]; bars[1] += [(8, last)] if not any(s >= 8 for s, _ in bars[1]) else []
        e = [(s / 2 + 6 * j, m) for j in (0, 1) for s, m in bars[j]] if form == "d" else [(0, last), (3, last + 3), (10, last), (11, last + 1)] if form == "x" else [(i * 2, [0, 2, 3, 5, 6, 8][i] + last) for i in range(6)] if form == "r" else bars[b % 2]
        lead.append([(s, (e + [(12, 0)])[i + 1][0] - s, m) for i, (s, m) in enumerate(e)])
    root = [(chords[b // 4][0] + LIFT[b] - 36) % 12 + 36 for b in range(40)]; chord = [[m + LIFT[b] for m in chords[b // 4][1:4]] for b in range(40)]
    hits = {"a": (0, 3, 4, 7, 8, 11), "b": (0, 2, 4, 6, 8, 10), "d": (0, 1.5, 2, 3.5, 4, 5.5, 6, 7.5, 8, 9.5, 10, 11), "r": (0, 4, 6, 8, 9, 10, 11), "h": (0, 4, 7), "x": (0, 2, 3, 10, 11), "back": (4, 8)}
    spark = {"hit": (.5, anvil), "a": [(4, (.6, anvil)), (8, (.5, anvil))] + [(s, (.3, ring)) for s in (2, 7, 10)] + [(s, (.35, puff)) for s in (6, 11)] + [(s / 2, (.3 if s % 2 == 0 else .16, cog)) for s in range(24)], "h": [(0, (.8, anvil)), (4, (.5, puff)), (7, (.6, anvil))] + [(s, (.4, cog)) for s in range(12)], "r": [(s, (.12 + .04 * s, anvil)) for s in range(12)]}
    stir = np.zeros((n, 2))
    for b in range(40):   # 動きだす: 低い弦が三つを踏み、木の板が細かく噛み合う
        c = [m + LIFT[b] for m in chords[b // 4]]; put(stir, at(b), string(c[0] if c[0] > 47 else c[0] + 12, .7), 0)
        for s in (1, 2): put(stir, at(b, s), string(c[1 + s % 2] + (12 if c[1] < 54 else 0), .3), .3); put(stir, at(b, s), string(c[3], .25), .3)
        for s in range(6): put(stir, at(b, s / 2), wood(c[[1, 3, 4, 2, 4, 3][s]] + (12 if s % 2 else 0), .5) * (.20 if s % 2 == 0 else .13), -.5 + .2 * s); put(stir, at(b, s / 2), tock(700 if s % 2 else 470, .10), .6)
    play = lambda foe: war(foe, six, hits, root, chord, lead, spark, blast)
    def begin():   # 開始用: 3 小節目から五つ、7.5 秒。初めから全開で回り、3 秒で機械が止まる。湯気の中で板が二度折れ、4.5 秒から二歩、6 秒の一打でまた回りだす
        kinds = FORM[:3] + "ad12d" + FORM[8:]; tune_ = list(lead); tune_[3:8] = [lead[2], lead[6], [(0, 2, 62)], [(0, 3, 62), (6, 3, 65)], lead[14]]
        x = war(True, six, {**hits, "1": (0,), "2": (0, 6)}, root, chord, tune_, spark, blast, form=kinds); go = lambda q: at(3) + q * SR; t = (np.arange(len(x)) - at(3)) / SR
        x *= np.interp(t, [0, 1.48, 1.5, 2.98, 3, 3.15, 3.5, 4.48, 4.49, 4.75, 5, 5.23, 5.24, 5.5, 5.75, 5.97, 5.99], [.9, .9, .95, .95, 1, .9, .01, .01, .8, .7, .08, .08, .9, .8, .1, .1, 1.1])[:, None]
        boom = lambda: sink(1.3, 104, .42, 3.4, 1.2) + knock(1.3, 17, 1.0, .9)
        for q, a in ((0, .7), (1.5, .6), (3, .8), (4.5, .75), (5.25, .85), (6, 1.15)): put(x, go(q), boom() * a, 0); put(x, go(q), (wood(38) + string(38, 1, 1.0)) * .5 * a if q != 3 else iron(420, 1.0) * .6, 0)
        n = int(1.3 * SR); put(x, go(3.15), noise(n, band(1500, 5000)) * edge(n, .1, .5) * .035, -.4)   # 湯気が細く抜ける
        for q, f in ((3.5, 900), (4, 1150)): put(x, go(q), tock(f, .9), .15); put(x, go(q), string(50, .35, .5), .15)   # 折り目が入る
        return x, at(3), 5 * 12 * six
    return play(False), part(hall(stir, 1.4, .2, 250, 4000), six), play(True), begin()


# --- 浮いた街 (武陵源の奥の別世界) --- 上も下も同じ空の所。レ・ミ・ソ・ラ・ド は、軸の音から上と下へ同じ開きで並ぶ。どの節も、二つおくれて、軸で裏返した節が追う。主役は、細い刃のような管と、折れる板。刻みの長さが 8・4・2・1・1 と、半分、また半分に折れて詰まる。太鼓は高く乾き、低い音は薄い
def sky():
    six = .125; steps = 16; form = "abaxabdx" "ababaddr" "hxabdd" "ababadrx"; axes = [69, 69, 64, 74, 67, 69, 64, 69]; rng = make.rng; at = lambda b, s=0.0: (b * steps + s) * six * SR
    blade = functools.cache(lambda m, l: np.tanh(1.5 * sum(reed(hz(m + d), l + .03, .6, .010, .05, .04, lambda q: 1 / (1 + (q / 4200) ** 2)) for d in (-.07, .07))) * .8)
    def breath(m, l): x = blade(m, l); return x + .35 * noise(len(x), band(hz(m) * 1.5, hz(m) * 4)) * edge(len(x), .004, .04) * np.exp(-np.arange(len(x)) / SR * 14)
    pluck = functools.cache(lambda m: sum(np.sin(TAU * hz(m) * h * t_of(.3)) * np.sin(h * .9) / h * np.exp(-t_of(.3) * (9 + 2.4 * h)) for h in range(1, 14)) * np.minimum(t_of(.3) / .002, 1) * edge(int(.3 * SR), 1e-4, .06) * 1.6)
    def leaf(f): return modes(f, .16, [(1, 1, 30), (2.43, .6, 50), (4.1, .3, 80)], .0008) + .8 * noise(int(.16 * SR), band(1200, 7000)) * np.exp(-t_of(.16) * 90)   # 折れる板
    fold = lambda i: (.85, lambda: pan(leaf(760 * 1.16 ** i), [-.6, .6, -.35, .35, 0][i])); slap = lambda: pan(leaf(rng.uniform(900, 1500)), rng.uniform(-.7, .7))
    slam = lambda: pan(modes(196, 1.0, [(1, 1, 7), (1.72, .7, 10), (2.9, .5, 15), (4.6, .3, 24)], .001) + .8 * noise(int(1.0 * SR), band(500, 5000)) * np.exp(-t_of(1.0) * 22), 0)
    hits = {"a": (0, 3, 8, 12, 14, 15), "b": (0, 6, 8, 10, 12, 14, 15), "d": (0, 4, 6, 7, 7.5, 8, 12, 14, 15, 15.5), "r": (0, 8, 10, 12, 13, 14, 15), "h": (0, 8, 12), "x": (0, 2, 3, 14, 15), "back": (4, 12)}
    spark = {"hit": (.6, slap), "a": [(s, fold(i)) for i, s in enumerate((0, 8, 12, 14, 15))] + [(s, (.4, slap)) for s in (4, 6, 10)], "d": [(s / 2, fold(i)) for i, s in enumerate((0, 8, 12, 14, 15))] + [(8 + s / 2, fold(i)) for i, s in enumerate((0, 8, 12, 14, 15))]}
    axis = [axes[min(b // 4, 7)] for b in range(30)]; root = [deep(x) for x in axis]; chord = [[x - 17, x - 12, x - 7] for x in axis]   # 和音も、軸から上下へ同じだけ開く
    opens = [[(0, 8, 0), (8, 4, 7), (12, 4, 5)], [(0, 6, 10), (6, 2, 12), (8, 8, 7)], [(0, 4, 5), (4, 4, 7), (8, 8, 12)], [(0, 8, 14), (8, 4, 10), (12, 4, 7)]]
    lead = [[(s, l, x + o) for s, l, o in p] + [(s + 2, min(l, 14 - s), x - o) for s, l, o in p if o and s < 13] for x, p in zip(axis, tell(form, opens, steps))]
    stir = np.zeros((60 * SR, 2))
    for b in range(30):   # 動きだす: はじく弦が、上りと下りを同時に鳴らす
        for i, o in enumerate([0, 7, 5, 10, 12, 10, 5, 7] if b % 2 == 0 else [0, 5, 2, 7, 10, 7, 2, 5]):
            a = .30 if i in (0, 3, 6) else .19; put(stir, at(b, i * 2), pluck(axis[b] + o) * a, .5); put(stir, at(b, i * 2), pluck(axis[b] - o) * a, -.5)
    sing = [(breath, 0, .50, .25, 4, 0), (breath, -12, .34, -.25, 4, 0), (bite, 0, .26, 0, 4, 0), (breath, 12, .22, .55, 4, 1), (brass, -12, .30, -.4, 0, 1)]
    def split(c, l, six_, b):   # 一つの音が、上と下へ同時に開いていく
        t = t_of(l); out = np.zeros((len(t), 2))
        for g in (-1, 1): ph = TAU * np.cumsum(hz(c[1] + 24) * 2 ** (g * (t / l) ** 1.6 * (.25 + .1 * (b % 4)))) / SR; out += pan(sum(np.sin(h * ph) / h for h in (1, 2, 3)) * edge(len(t), .08, .03) * (.4 + .6 * t / l) * .09, .6 * g)
        return out
    look = dict(lift=[0] * 30, skins=(150, 210, 330), chop=lambda m, l, b, s: pluck(m), stab=blade, sing=sing, high_=split, roar=blade, rim=lambda a: a * leaf(1180), parts=(.9, .45, 1.0, 1.1), room=(1.2, .15, 280, 7500))
    def begin():   # 開始用: 5 小節目から三つ、6 秒。頭がいちばん強く、打の間が倍ずつに開いて、小さくなる。3 秒から静まり、4 秒で一つの音が上と下へ開きはじめ、5 秒から太鼓が詰めて登る
        kinds = form[:5] + "12r" + form[8:]; x = war(True, six, {**hits, "1": (0, 2, 4, 8), "2": (0,)}, root, chord, [[(0, 2, 69)] if b in (5, 6) else q for b, q in enumerate(lead)], spark, slam, lift=[0] * 30, steps=steps, form=kinds, **{k: v for k, v in look.items() if k != "lift"})
        go = lambda q: at(5) + q * SR; t = (np.arange(len(x)) - at(5)) / SR
        x *= np.interp(t, [0, .2, .24, .4, .49, .7, .98, .99, 1.2, 1.6, 1.98, 1.99, 2.2, 2.7, 3.98, 4, 4.9, 5, 5.9, 6], [1.25, 1.1, .9, .5, .8, .2, .1, .68, .5, .04, .03, .55, .4, .012, .012, .22, .35, .55, 1.15, 1])[:, None]
        boom = lambda: sink(1.2, 124, .45, 4, 1.0) + knock(1.2, 20, 1.0, 1.0)
        for i, (q, a) in enumerate(((0, 1.2), (.25, .7), (.5, .62), (1, .54), (2, .45), (4, .22), (5, .4))):
            put(x, go(q), boom() * a, 0)
            if i < 5: x[int(go(q)):][:int(.16 * SR)] += fold(i)[1]() * a; x[int(go(q)):][:SR] += slam() * a * .6   # 板が折れる
        t = t_of(2); up = (t / 2) ** 1.5
        for g in (-1, 1):   # 一つの音が、上と下へ一オクターブずつ開く
            ph = TAU * np.cumsum(hz(69) * 2 ** (g * (t / 2) ** 1.4)) / SR; put(x, go(4), sum(np.sin(h * ph) / h for h in range(1, 7)) * (.10 + .30 * up) * edge(len(t), .04, .02) * .5, .6 * g)
        for i in range(24): q = 4 + 2 * (i / 24) ** .7; put(x, go(q), pluck(81 + [0, 7, 5, 12][i % 4]) * (.05 + .008 * i), .7 * (-1) ** i)   # 空に光る折り目
        return x, at(5), 3 * steps * six
    return *both(steps, six, form, stir, (2.4, .3, 300, 5000), hits, root, chord, lead, spark, slam, **look), begin()


# --- 光の街 (ハロン湾の洞窟の奥) --- 7 拍子 (十六分 14 個)。音の並びは ファ♯・ソ♯・ラ・シ・ド♯・レ♯・ミ。主役は、角のある電気の音。厚い和音は、動く狭い窓が通った所だけが聞こえ、窓は小節ごとに、高みから落ち、次の小節で下から走り抜ける。見えない体を、光の幕が切っていくのと同じ作り
def lumen():
    six = .125; steps = 14; form = "abdabadx" "ababaddr" "hbabdaxb" "abdbadrx"; lift = [0] * 16 + [2] * 8 + [3] * 8; rng = make.rng; at = lambda b, s=0.0: (b * steps + s) * six * SR
    gate = lambda b, s: 300 * 2 ** (3.6 * ((1 - s / steps) ** 1.4 if b % 2 == 0 else (s / steps) ** 1.4))   # 窓の高さ (Hz)。落ちる小節と、走る小節
    @functools.cache
    def slit(m, l, g): t = t_of(l); return sum(np.sin(TAU * hz(m + d) * h * t + h * d * 9) * h ** -.4 * np.exp(-((np.log2(hz(m) * h / g)) / .55) ** 2) for d in (0, .06) for h in range(1, 40) if hz(m) * h < 7500) * np.exp(-t * 3) * edge(len(t), .003, .02)
    @functools.cache
    def volt(m, l): t = t_of(l); w = .5 + .22 * np.sin(TAU * 3 * t); ph = TAU * hz(m) * t; return np.tanh(1.8 * sum(np.sin(np.pi * h * w) * np.cos(h * ph) / h for h in range(1, 20) if hz(m) * h < 7000)) * np.exp(-t * 1.5) * edge(len(t), .003, .03)   # 幅の揺れる四角い波
    def curtain(c, l, six_, b):   # 幕が通る
        t = t_of(l); g = np.log2(300 * 2 ** (3.8 * ((1 - t / l) if b % 2 == 0 else t / l) ** 1.3)); out = np.zeros(len(t))
        for m in c:
            for h in range(1, 30):
                if hz(m) * h < 6500: out += np.sin(TAU * hz(m) * h * t + h * h + m) * h ** -.4 * np.exp(-((np.log2(hz(m) * h) - g) / .28) ** 2)
        return pan(out * edge(len(t), .02, .03) * .16, -.4 if b % 2 == 0 else .4)
    clap = lambda a: a * sum(np.roll(noise(int(.3 * SR), band(900, 5200)) * np.exp(-t_of(.3) * 22), int(q * SR)) * (t_of(.3) > q) for q in (0, .011, .023)) * edge(int(.3 * SR), .002, .05) * .8
    tick = lambda: pan(noise(int(.05 * SR), band(5000, 9500)) * np.exp(-t_of(.05) * 90) * np.minimum(t_of(.05) / .001, 1), rng.uniform(-.6, .6))
    def zap(): t = t_of(.22); return pan(np.tanh(2 * np.sin(TAU * np.cumsum(180 + 2600 * np.exp(-t * 26)) / SR)) * np.exp(-t * 14) * edge(len(t), .001, .03), rng.uniform(-.6, .6))
    def drop(): t = t_of(1.6); return pan(sink(1.6, 84, .5, 3, 1) + noise(len(t), band(300, 5000)) * np.exp(-t * 5) * .5 + np.sin(TAU * np.cumsum(90 + 3000 * np.exp(-t * 4)) / SR) * np.exp(-t * 4) * .4, 0)
    keys = [54, 52, 57, 59, 51, 54, 57, 59]; over = {54: (7, 14, 15), 52: (7, 11, 16), 57: (7, 11, 14), 59: (7, 10, 16), 51: (6, 12, 15)}
    root = [deep(keys[b // 4] + lift[b]) for b in range(32)]; chord = [[keys[b // 4] - 12 + lift[b] + o for o in over[keys[b // 4]]] for b in range(32)]
    hits = {"a": (0, 3, 6, 8, 11), "b": (0, 3, 4, 7, 10, 12), "d": (0, 1.5, 3, 4, 5.5, 7, 8.5, 10, 11, 12.5), "r": (0, 4, 7, 9, 11, 12, 13), "h": (0, 6, 10), "x": (0, 1.5, 3, 12, 13), "back": (4, 10)}
    spark = {"hit": (.35, zap), "a": [(s / 2, (.5 if s % 4 == 2 else .26, tick)) for s in range(28)] + [(s, (.4, zap)) for s in (3, 11)], "h": [(s, (.8, zap)) for s in (0, 6, 10)]}
    lead = tell(form, [[(0, 3, 73), (3, 3, 69), (6, 4, 71), (10, 4, 66)], [(0, 8, 68), (8, 6, 73)], [(0, 3, 73), (3, 3, 76), (6, 4, 75), (10, 4, 71)], [(0, 10, 73), (10, 4, 76)]], steps)
    stir = np.zeros((56 * SR, 2))
    for b in range(32):   # 動きだす: 三つずつの脈の上を、窓が通り、当たった所だけ明るい
        for i, s in enumerate((0, 3, 6, 9, 12)): put(stir, at(b, s), slit(chord[b][(i * 2 + b) % 3] + 12, .34, round(gate(b // 2, s))) * (.34 if i % 2 == 0 else .24), .6 * np.sin(i * 1.9))
        for s, a in [(0, .4), (6, .25)]: put(stir, at(b, s), sink(.6, hz(root[b] + 12), .5, 7, a), 0)
    sing = [(volt, 0, .46, -.2, 0, 0), (volt, .08, .36, .3, 0, 0), (volt, -12, .44, .05, 0, 0), (volt, 12, .18, -.5, 0, 1), (brass, -24, .34, .3, 0, 1)]
    look = dict(lift=lift, skins=(112, 168, 244), chop=lambda m, l, b, s: slit(m, l, round(gate(b, s))), stab=volt, sing=sing, high_=curtain, roar=volt, rim=clap, parts=(.9, .85, 1.25, 1.1), room=(1.3, .15, 220, 8000))
    def begin():   # 開始用: 4 小節目から四つ、7 秒。幕が一度落ち、一度走り、3.5 秒ですべて同時に光って全身が見える。4 秒から低い脈だけの闇、5.25 秒から詰めて登る
        kinds = form[:4] + "ab1r" + form[8:]; tune = list(lead); tune[4:8] = [lead[0], lead[1], [(0, 4, 78)], [(i * 2, 2, 69 + [0, 2, 4, 6, 7, 9, 11][i]) for i in range(7)]]
        x = war(True, six, {**hits, "1": (0,)}, root, chord, tune, spark, drop, steps=steps, form=kinds, **look); go = lambda q: at(4) + q * SR; t = (np.arange(len(x)) - at(4)) / SR
        x *= np.interp(t, [0, 1.3, 1.74, 3.1, 3.48, 3.5, 4, 4.25, 5.23, 5.24, 6, 7], [.9, .75, .9, .8, .7, 1.2, 1, .012, .012, .95, 1, 1.05])[:, None]
        boom = lambda: sink(1.3, 100, .44, 3.4, 1.2) + knock(1.3, 18, 1.0, .9)
        for q, a in ((0, .7), (1.75, .7), (3.5, 1.2), (5.25, .9)): put(x, go(q), boom() * a, 0); x[int(go(q)):][:int(.22 * SR)] += zap() * a * .7
        for m, g in ((54, -.5), (61, .5), (66, -.2), (73, .2)): put(x, go(3.5), volt(m, .55) * .30, g)   # 伸ばす
        for b in (4, 5): x[int(go(3.5)):][:int(.5 * SR)] += curtain(chord[6], .5, six, b)[:int(.5 * SR)] * 1.5   # 落ちる幕と走る幕が、同時に
        for q in (4.25, 4.5, 4.75, 5): put(x, go(q), sink(.24, 66, .5, 12, 1) * edge(int(.24 * SR), .004, .05) * .4, 0)   # 闇の中の、低い脈
        return x, at(4), 4 * steps * six
    return *both(steps, six, form, stir, (2.2, .28, 250, 5000), hits, root, chord, lead, spark, drop, **look), begin()


SONGS = [stone, crystal_hall, ice, steel, canyon, void, gears, sky, lumen]   # 並びは変えない。番号が乱数のもとになる


def save(name, x, once=False):
    """24 kHz の ogg に書く。once は、繰り返さない曲"""
    file = make.HERE / name; rate = 24000; n = len(x) * rate // SR
    y = np.fft.irfft(np.fft.rfft(x, axis=0)[:n // 2 + 1], n, axis=0) * rate / SR   # 輪のまま目を粗くする
    y = np.concatenate([y[-rate:], y, y[:rate // 2]]); y[rate - 256:rate + 256] *= np.abs(np.arange(-256, 256) / 256)[:, None]   # 余白と回り方は make.py と同じ
    with sf.SoundFile(file, "w", rate, 2, format="OGG", subtype="VORBIS", compression_level=.9) as o:   # .9: 太鼓の当たりがにじまない圧縮の強さ
        for j in range(0, len(y), rate): o.write(y[j:j + rate])
    make.tune(name, loop=str(not once).lower(), loop_offset=1.0, bpm=60.0, beat_count=-(-n // rate) + 1)
    y = sf.read(file)[0]; y[rate:rate + 256] += y[rate + n:rate + n + 256] * np.linspace(1, 0, 256)[:, None]; y = y[rate:rate + n]   # つなぎ目は Godot と同じに重ねる
    print(f"{name:24} {n / rate:5.1f} 秒  {loud(np.fft.irfft(np.fft.rfft(y, axis=0), len(x), axis=0) * SR / rate):6.1f} LUFS  最大 {20 * np.log10(abs(y).max()):5.1f} dB  {file.stat().st_size // 1024} KB"); return y


def level(x, lufs): return np.tanh(x * 10 ** ((lufs - loud(x)) / 20) / .7) * .7


if __name__ == "__main__":
    out = os.environ.get("OUT")
    for i, f in enumerate(SONGS):
        if len(sys.argv) > 1 and f.__name__ not in sys.argv[1:]: continue
        make.rng = np.random.default_rng(500 + i); parts = f(); y = save(f"song_{f.__name__}.ogg", level(parts[0], -17.1) if parts[1] is None else sum(level(x, lufs) * a for (lufs, a), x in zip(PARTS, parts)))
        if out: sf.write(Path(out) / f"{f.__name__}.mp3", np.tanh(np.tile(y, (2, 1)) / .9) * .9, 24000, format="MP3", subtype="MPEG_LAYER_III")
        for x, a, sec in parts[3:]:   # 開始用の曲 [音、始まる所、長さ]。戦いの曲と同じ目盛りに置く。終わりは次の小節の頭を薄く重ねて、戦いの曲へ渡す
            k = np.arange(len(x)) - int(a); x = x[:int(a + (sec + .6) * SR)]; k = k[:len(x)]
            save(f"song_{f.__name__}_open.ogg", level(x * (np.clip(k / 72, 0, 1) * np.clip((sec + .55 - k / SR) / .35, 0, 1) * np.interp(k / SR, [sec - .02, sec], [1, .35]))[:, None], OPEN), True)
