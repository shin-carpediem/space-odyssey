"""閉じた場所の曲を作る道具。録音は使わず、make.py の部品と、ここの数式だけから作る。
使い方: [OUT=置き場] uv run --with numpy --with soundfile --with pyloudnorm python sound/songs.py [名前 ...]
一曲は、同じ長さの三つの層 (calm 静か、stir 動きだす、fight 戦い)。どれもひと回りでちょうど元に戻るので、いつ足し引きしてもずれず、つなぎ目がない。
sound/ に、層ごとの <名前>_<層>.ogg を書く。鳴らすのは music.gd。OUT を渡すと、静か → 戦い → 静かを続けて聞ける <名前>.mp3 もそこに書く。
"""
import functools
import os
import sys
from pathlib import Path
import numpy as np
import soundfile as sf
import make
from make import SR, TAU, band, grit, hump, knock, loud, noise, pan, put, sink, t_of, wide

LAYERS = {"calm": -23, "stir": -26, "fight": -19}   # 層と、その大きさ (LUFS)
PRESS = {"calm": .97, "stir": .97, "fight": .9}   # ogg の圧縮の強さ。戦いは、太鼓の当たりがにじまないように、少しゆるめる
RATE = {"calm": 16000, "stir": 16000, "fight": 24000}   # 書き出す目の細かさ。配る量を減らすため、高い音のほとんどない二つの層は粗くする


# --- 部品 ---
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
    lead = tell(form, [[(0, 6, 62), (6, 6, 63), (12, 4, 57)], [(0, 6, 62), (6, 2, 63), (8, 8, 67)], [(0, 6, 60), (6, 6, 57), (12, 4, 55)], [(0, 3, 62), (3, 3, 63), (6, 10, 69)]], steps)
    stir = np.zeros((60 * SR, 2))
    for b in range(24):   # 動きだす: 爪弾く低い弦と、小さな石
        for s, k in [(0, 0), (3, 0), (6, 1), (8, 0), (11, 7), (14, 0)]: put(stir, at(b, s), gut(root[b] + 12 + k, 0) * (.5 if s in (0, 8) else .3), .25)
        for s in (4, 10, 12): put(stir, at(b, s), pan(modes(880, .12, [(1, 1, 45), (1.83, .7, 60)]), 0).mean(1) * .12, -.6 + .1 * s)
    sing = [(chant, -12, .62, -.25, 6, 0), (chant, 0, .40, .25, 6, 0), (brass, -12, .30, 0, 0, 0), (chant, -24, .45, .4, 6, 1), (bite, 0, .22, -.5, 4, 1)]
    return both(steps, six, form, stir, (2.4, .3, 150, 3000), hits, root, chord, lead, spark, fallen, lift=lift, skins=(94, 132, 205), chop=lambda m, l, b, s: gut(m - 12, 0), sing=sing, roar=chant, parts=(1.35, .55, .65, 1.0), room=(2.0, .2, 180, 5000))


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
    return both(steps, six, form, stir, (3.5, .45, 250, 6500), hits, root, chord, lead, spark, burst, lift=lift, skins=(140, 196, 310), chop=lambda m, l, b, s: glass(m, .3) * .9, sing=sing, high_=whirl, parts=(.95, .55, 1.0, 1.1), room=(2.2, .26, 250, 7000))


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
    # 主題は、六つ落ちる音。二小節で一度、d では一小節に畳んで、氷の割れ目のように落とす
    fall = [0, -4, -5, -7, -8, -7]; lead = []
    for b, form in enumerate(FORM):
        k = b // 8; top = [72, 73, 70, 73, 72][k]; f = [0, -3, -6, -9, -12, -9] if k == 3 else fall; half = f[:3] if b % 2 == 0 else f[3:]
        lead.append({"d": [(i * 2, 2, top + d) for i, d in enumerate(f)], "x": [(0, 3, top), (3, 1, top + f[1]), (10, 1, top + f[2]), (11, 1, top + f[1])], "r": [(i * 2, 2, top + f[5 - i]) for i in range(6)], "h": [(0, 6, top + half[0]), (6, 3, top + half[1]), (9, 3, top + half[2])]}.get(form) or [(0, 3, top + half[0]), (3, 5, top + half[1]), (8, 4, top + half[2])])
    root = [(chords[b // 8][0] + LIFT[b] - 36) % 12 + 36 for b in range(40)]; chord = [[m + LIFT[b] for m in chords[b // 8][1:4]] for b in range(40)]
    hits = {"a": (0, 3, 6, 8, 10), "b": (0, 2, 3, 6, 9, 11), "d": (0, 1.5, 3, 4, 5, 6, 7.5, 9, 10, 11), "r": (0, 3, 6, 8, 9, 10, 11), "h": (0, 6, 11), "x": (0, 1.5, 3, 10, 11), "back": (3, 9)}
    spark = {"hit": (.55, chip), "a": [(3, (.62, chip)), (9, (.62, chip))] + [(s, (.3, chip)) for s in (1, 5, 7, 11)], "d": [(s, (.45, chip)) for s in range(1, 12, 2)], "r": [(s, (.15 + .04 * s, chip)) for s in range(12)], "h": [(3, (.8, chip)), (9, (.8, chip))]}
    stir = np.zeros((n, 2))
    for b in range(40):   # 動きだす: 竪琴が六つずつ回り、低い弦をはじく
        c = [m + LIFT[b] for m in chords[b // 8]]
        for i, j in enumerate([0, 2, 3, 4, 3, 2]): put(stir, at(b, i * 2), harp(c[j] + 12, 1.2, 1.4) * (.30 if i % 3 == 0 else .2), .5 * np.sin(i * 1.1))
        for s, a in [(0, .5), (6, .3)]: put(stir, at(b, s), harp(c[0] + (12 if c[0] < 50 else 0), 1.0, 1.8) * a, 0)
    play = lambda foe: war(foe, six, hits, root, chord, lead, spark, crash)
    return play(False), part(hall(stir, 2.0, .3, 250, 6000), six), play(True)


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
    lead = tell(form, [[(0, 6, 60), (6, 6, 66), (12, 8, 63)], [(0, 12, 64), (12, 4, 63), (16, 4, 60)], [(0, 6, 60), (6, 6, 66), (12, 8, 69)], [(0, 6, 70), (6, 6, 69), (12, 8, 66)]], steps)
    stir = np.zeros((60 * SR, 2))
    for b in range(24):   # 動きだす: 鉄の管が 6+6+4+4 を刻み、低い音が一つ所で脈打つ
        for s, d, a in [(0, 0, .5), (6, 6, .3), (12, 3, .34), (16, 0, .3)]: put(stir, at(b, s), pipe(root[b] + 12 + d, 0) * a, -.4 + .05 * s)
        for s in range(0, 20, 2): put(stir, at(b, s), saw(root[b] + 12, .16, 1.2) * (.14 if s in (0, 6, 12, 16) else .06), .1)
    sing = [(grind, -12, .50, -.25, 0, 0), (grind, -11.93, .40, .3, 0, 0), (brass, -12, .34, .1, 0, 0), (grind, 0, .24, -.5, 0, 1), (brass, -24, .30, .4, 0, 1)]
    shriek = lambda c, l, six_, b: pan(sum(np.sin(TAU * np.cumsum(hz(c[2] + 24 + d) * 2 ** (.5 * t_of(l) / l)) / SR) for d in (0, .9, 1.1)) * (t_of(l) / l) ** 2 * edge(int(l * SR), .05, .01) * .05 * (1 + b % 4), .4 * (-1) ** b)   # 鉄が軋みながら、段々に高くなる
    return both(steps, six, form, stir, (1.8, .25, 200, 5000), hits, root, chord, lead, spark, lambda: pan(gong(hz(48)), 0) + pan(gong(hz(54)), .4) * .6, lift=lift, skins=(122, 158, 262), chop=lambda m, l, b, s: saw(m - 12, l, 2.0), stab=lambda m, l: .6 * brass(m, l) + .6 * (pipe(m, 0) * edge(int(.8 * SR), 1e-4, .05))[:int(l * SR)], sing=sing, high_=shriek, roar=grind, parts=(.95, .75, .95, 1.0), room=(1.4, .16, 200, 6500))


# --- 息をする壁 (グランドキャニオンの奥) --- 壁の息と同じ 10 秒で満ち、10 秒で引く。旋律は、一つの低い声の倍音だけで歌う (平均律にない高さが混じる)。乾いた種の鳴り物と、平たい太鼓。打ってのびる鐘のような音は使わない
def canyon():
    n = 80 * SR; six = 10 / 64; rng = make.rng; at = lambda b, s=0.0: (b * 10 + s * six) * SR; base = 98.0   # 一息 = 16 分 64 個
    calm, stir, fight = (np.zeros((n, 2)) for _ in range(3))
    low = lambda q: q ** 4 / (q ** 4 + 170 ** 4)   # 風のうなり (60〜150 Hz) の場所を空ける
    def song(f, path, sec, loud_, body=.5, sharp=.42):   # 倍音の歌。path は [秒, 何番目の倍音] を、すべるようにつなぐ
        t = t_of(sec); h0 = np.interp(t, [p[0] for p in path], [p[1] for p in path]); w = np.hanning(int(.22 * SR)); h0 = np.convolve(np.pad(h0, len(w), "edge"), w / w.sum(), "same")[len(w):-len(w)]
        ph = TAU * f * t + .03 * np.sin(TAU * 5.1 * t); out = np.zeros(len(t))
        for h in range(1, 25): out += np.sin(h * ph + h * h) * (body * np.exp(-((h * f - 420) / 190) ** 2) * low(h * f) + loud_ * np.exp(-((h - h0) / sharp) ** 2))
        return out
    airs = [[(0, 8), (1.4, 8), (1.7, 9), (3, 9), (3.3, 10), (5, 10)], [(0, 12), (1.2, 12), (1.5, 10), (2.6, 10), (2.9, 9), (5, 8)], [(0, 8), (.9, 9), (1.8, 11), (3.4, 11), (3.7, 10), (5, 9)], [(0, 9), (1.6, 8), (3.2, 6), (5, 6)]]
    # 静か: 5 秒かけて満ち、5 秒かけて引く。引く息でだけ、倍音が歌う。二息に一度は歌わない
    for b in range(8):
        f = base * (8 / 9 if b in (4, 5) else 1); t = t_of(11.5); e = np.sin(np.pi * np.clip(t / 11, 0, 1)) ** 2
        for d, p in [(1, -.4), (1.004, .4), (1.5, 0)]: put(calm, at(b) - .5 * SR, song(f * d, [(0, 5), (11.5, 5)], 11.5, 0, .55) * e * (.30 if d < 1.4 else .13), p)
        if b % 2 == 0 or b == 5: x = song(f, airs[(b // 2) % 4], 5, .55, .12); put(calm, at(b, 30), x * edge(len(x), .7, 1.6) * .34, .15 * (-1) ** b)
        m = int(4.6 * SR); put(calm, at(b, 1), noise(m, band(420, 1100)) * hump(m, .8) * .028, -.5); put(calm, at(b, 33), noise(m, band(300, 700)) * hump(m, .2) * .03, .5)
    # 動きだす: 種の鳴り物と、指先で打つ太鼓が、息に合わせて寄せては引く
    def seeds(a): m = int(rng.uniform(.05, .08) * SR); x = noise(m, band(2600, 7500)) * hump(m, .25); return sum(np.pad(x, (int(q * SR), int(.06 * SR) - int(q * SR))) * g for q, g in [(0, 1), (rng.uniform(.012, .03), .6)]) * a
    skin = lambda f, a, d=11: a * (modes(f, .6, [(1, 1, d), (1.59, .55, d * 1.4), (2.14, .4, d * 1.7), (2.65, .25, d * 2)], .002) + .25 * noise(int(.6 * SR), band(500, 2500)) * np.exp(-t_of(.6) * 70))
    tek = lambda a: a * (noise(int(.12 * SR), band(1200, 4500)) * np.exp(-t_of(.12) * 60) * .6 + modes(620, .12, [(1, .5, 40), (1.6, .4, 55)], .001))
    for b in range(8):
        for s in range(0, 64, 2): put(stir, at(b, s), seeds((.05 + .13 * np.sin(np.pi * (s + 4) / 68) ** 2) * (1 if s % 8 in (0, 6) else .5)), .6 * np.sin(s * .4))
        for q in range(4):
            for s, a in [(0, .6), (6, .34), (10, .42)]: put(stir, at(b, q * 16 + s), skin(172 if s == 0 else 205, a), -.2)
    # 戦い: 平たい太鼓の輪と、口の形を変えながら刻む低い声。倍音の歌が、しわがれた弦になって叫ぶ
    for b in range(8):
        f = base * (8 / 9 if b in (4, 5) else 1)
        for q in range(4):
            for s, a in [(0, 1), (6, .75), (8, .5), (12, .7)]: put(fight, at(b, q * 16 + s), skin(158, a, 8) + sink(.6, 112, .65, 8, .5 * a), 0)
            for s, a in [(3, .7), (4, .4), (10, .8), (14, .55), (15, .4)]: put(fight, at(b, q * 16 + s), tek(a * .55), .5 * (-1) ** s)
            for s in range(16): put(fight, at(b, q * 16 + s), seeds(.17 if s % 4 == 2 else .08), -.7 + .09 * s)
            for s, l, c in [(0, 3, 420), (3, 3, 800), (6, 2, 520), (8, 4, 380), (12, 2, 950), (14, 2, 600)]:
                t = t_of(l * six); put(fight, at(b, q * 16 + s), sum(np.sin(h * TAU * f * t + h) * (np.exp(-((h * f - c) / 170) ** 2) + .25 * h ** -.8) * low(h * f) for h in range(1, 20)) * edge(len(t), .02, .06) * .34, 0)
    cries = [[(0, 12, 8), (12, 4, 9), (16, 16, 10), (32, 12, 12), (44, 4, 11), (48, 16, 10)], [(0, 12, 12), (12, 4, 11), (16, 12, 10), (28, 4, 9), (32, 32, 8)], [(0, 8, 8), (8, 8, 9), (16, 24, 11), (40, 8, 10), (48, 16, 9)], [(0, 24, 12), (24, 8, 14), (32, 16, 12), (48, 8, 10), (56, 8, 9)]]
    for b in range(8):
        f = base * (8 / 9 if b in (4, 5) else 1) / 2
        for s, l, h in cries[b % 4]:
            for d, p in [(1, -.3), (1.005, .3)]: x = reed(f * h * d, l * six + .2, .7, .07, .2, .07); put(fight, at(b, s), x * (1 + .25 * noise(len(x), band(20, 70))) * .19, p)
    return hall(calm, 4.5, .55, 200, 2600), hall(stir, 1.6, .25, 250, 5000), hall(fight, 1.6, .25, 220, 5000)


# --- 黒い塊 (溶岩の火山の奥) --- 拍のない、長くのびる声の束。半音のさらに半分の高さが混じり、どこにも落ち着かない。音は打たれず、逆さに満ちてきて、ふいに途切れる。戦いは 11 拍 (4+4+3) で、小節の終わりごとに息をのむ
def void():
    e8 = .25; n = 77 * SR; rng = make.rng; at = lambda b, s=0.0: (b * 11 + s) * e8 * SR
    calm, stir, fight = (np.zeros((n, 2)) for _ in range(3))
    ah = lambda q: np.exp(-((q - 520) / 170) ** 2) + .55 * np.exp(-((q - 900) / 170) ** 2) + .12 * np.exp(-((q - 2500) / 400) ** 2) + .06
    def choir(m, l, up, down, to=None):   # 三人の声。to へ、気づかないほどゆっくりずれていく
        t = t_of(l); out = np.zeros((len(t), 2))
        for d, p in [(-.09, -.7), (.02, 0), (.10, .7)]:
            f = hz(m + d + ((to if to is not None else m) - m) * smooth(.2, .8, t / l) + .05 * np.sin(TAU * rng.uniform(4.2, 5.2) * t)); ph = TAU * np.cumsum(f) / SR
            out += pan(sum(np.sin(h * ph + h * h) * ah(h * hz(m)) * h ** -.35 for h in range(1, 20) if h * hz(m) < 5000) * edge(len(t), up, down), p)
        return out / 3
    def lay(out, i, x): np.add.at(out, (int(i) + np.arange(len(x))) % n, x)
    turn = lambda f, sec: sum(a * np.sin(TAU * f * r * t_of(sec) + r) * np.exp(-t_of(sec) * d) for r, a, d in [(1, 1, 1.1), (1.41, .6, 1.6), (2.23, .4, 2.2), (3.07, .2, 3)])[::-1] * edge(int(sec * SR), .3, .012)   # 逆さに満ちて、切れる響き
    # 静か: 声の束が、四分の一音ずつずれながら入れ替わる。ときどき、逆さの響きが近づいて、消える
    for b, m, to in [(0, 50, 50), (0, 56, 56.5), (5, 61.5, 61), (7, 50, 49.5), (9, 57, 56), (14, 48.5, 48.5), (14, 54.5, 55), (18, 60.5, 61.5), (21, 49.5, 50), (22, 55.5, 56)]:
        lay(calm, at(b), choir(m, 20, 6, 8, to) * (.34 if m < 53 else .24 if m < 58 else .13))
    for b, f, sec in [(4, 233, 4.5), (12, 175, 5.5), (19, 247, 4), (25, 196, 5)]: put(calm, at(b), turn(f, sec) * .15, rng.uniform(-.6, .6))
    # 動きだす: 逆さの短い息が、4+4+3 の頭へ向かって吸い込まれる。低い二つの音がうなる
    for b in range(28):
        r = [50, 49.5, 48.5, 49.5][b // 7]
        for s, a in [(0, .5), (4, .3), (8, .38)]: x = turn(hz(r + 12 + (.5 if s == 4 else 0)), .8); put(stir, at(b, s) - len(x), x * a, .4 * np.sin(s)); m = int(.7 * SR); put(stir, at(b, s) - m, noise(m, band(350, 1300)) * np.linspace(0, 1, m) ** 3 * edge(m, .01, .01) * .10 * a, 0)
    for q in range(4):
        t = t_of(24); put(stir, at(q * 7) - 2 * SR, sum(np.sin(TAU * hz(m) * h * t + h) * h ** -1.4 for m in ([50, 49.5, 48.5, 49.5][q], [50, 49.5, 48.5, 49.5][q] + .28) for h in range(1, 7)) * edge(len(t), 3, 4) * .10, 0)
    # 戦い: 低い一打のあとを、逆さの音が追う。声は叫ばず、束のまま、段々に上がっていく。小節の終わりの一つは、何も鳴らさない
    for b in range(28):
        r = [50, 49.5, 48.5, 49.5][b // 7]
        for s, a in [(0, 1), (4, .7), (6.5, .4), (8, .8)]: put(fight, at(b, s), sink(.8, 96, .5, 7, a) + knock(.8, 16, .3 * a) + grit(.8, 200, 900, make.die(30), .3 * a), 0)
        for s, l, d in [(2, 1.6, 0), (4, 1.6, .5), (6, 1.6, 6), (8, 1.6, 1), (10, 1.8, 6.5)]: x = turn(hz(r + 12 + d), l * e8); put(fight, at(b, s) - len(x), x * .42, .55 * np.sin(s * 1.7))
        for s in range(10):
            t = t_of(e8 * .9); f = hz(r + (0 if s not in (3, 7) else .5)); put(fight, at(b, s), np.tanh(1.7 * sum(np.sin(TAU * f * h * t + h) / h for h in range(1, 12))) * np.linspace(.15, 1, len(t)) ** 1.5 * edge(len(t), .01, .015) * (.20 if s in (0, 4, 8) else .13), .25 * (-1) ** s)
        if b % 2 == 0:
            for k, m in enumerate([[62, 66, 68.5], [62, 66.5, 69], [63, 67, 70.5], [61.5, 66, 68.5], [60.5, 64.5, 68], [61, 65.5, 69], [62, 67, 70]][b // 2 % 7]): lay(fight, at(b), choir(m, 21 * e8, .5 + .2 * k, .12, m + (.5 if k == 2 else 0)) * (.42 if k == 2 else .24))
    return hall(calm, 9, 1.0, 180, 3200), hall(stir, 3, .3, 200, 3000), hall(fight, 1.5, .18, 200, 4500)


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
    return play(False), part(hall(stir, 1.4, .2, 250, 4000), six), play(True)


# --- 宙に浮いた街 (武陵源の奥) --- 一小節 2 秒の 4 拍子、36 小節。上も下も同じ空なので、軸の音から上と下が同じ並びになる音階 (全・半・全・全・全・半・全) を使い、どの節にも、軸で裏返した節を重ねる。
# 戦いの拍は、板を半分に折り、また半分に折る形 (8・4・2・1・1)。四小節ごとに細く立ち、倒れて打つ。打ってのびる高い響きは使わない
def sky():
    six = .125; n = 72 * SR; rng = make.rng; at = lambda b, s=0.0: (b * 16 + s) * six * SR
    calm, stir, fight = (np.zeros((n, 2)) for _ in range(3))
    axes = [69, 69, 64, 69, 74, 67, 69, 64, 62]   # 4 小節ごとの軸
    def pipe(m, l, up=.35, down=.7):   # 息の多い、細い管
        f = hz(m); t = t_of(l); e = edge(len(t), up, down); v = TAU * f * t + .05 * np.sin(TAU * 4.3 * t) * np.clip(t - .6, 0, 1)
        return ((np.sin(v) + .05 * np.sin(2 * v) + .16 * np.sin(3 * v) + .04 * np.sin(5 * v)) + noise(len(t), band(f * .95, f * 1.9)) * .09) * e
    air = lambda m, l: sum(reed(hz(m + d), l, 1.7, 2.2, 2.6) for d in (-.05, .06)) / 2
    pluck = lambda m, sec=.9, d=3.5: sum(np.sin(TAU * hz(m) * h * t_of(sec)) * np.sin(h * .9) / h * np.exp(-t_of(sec) * (d + 1.6 * h)) for h in range(1, 11)) * np.minimum(t_of(sec) / .003, 1) * edge(int(sec * SR), 1e-4, .06)
    # 静か: 軸から上と下へ同じだけ開いた和音が、低い音のないまま浮かぶ。細い管の節を、二拍おくれて、裏返しの節が映す
    opens = [(0, 7, 12), (0, 5, 10), (2, 7, 14), (0, 5, 12), (2, 9, 12), (0, 7, 10)]
    for k, x in enumerate(axes):
        for h in (0, 1):
            for j, o in enumerate(opens[(k * 2 + h) % 6]):
                for m, p in {(x + o, .25 + .25 * j), (x - o, -.25 - .25 * j)} if o else {(x, 0)}: put(calm, at(k * 4 + h * 2) - 1.5 * SR, air(m, 7) * [.20, .17, .10][j] * (1 if m > 54 else .5), p)
    airs = [[(0, 6, 7), (6, 2, 9), (8, 12, 5)], [(0, 4, 2), (4, 4, 5), (8, 4, 10), (12, 14, 7)], [(4, 6, 7), (10, 14, 2)], [(0, 6, 12), (6, 2, 10), (8, 4, 7), (12, 12, 9)], [(0, 8, 5), (8, 16, 0)],
            [(4, 4, 7), (8, 4, 9), (12, 14, 12)], [(0, 6, 14), (6, 2, 12), (8, 16, 7)], [(0, 4, 5), (4, 4, 2), (8, 14, 7)], [(8, 16, 2)]]   # [何個目の 8 分, 長さ, 軸からの開き]
    for k, line in enumerate(airs):
        for s, l, o in line:
            put(calm, at(k * 4, s * 2), pipe(axes[k] + o, l * .25 + .5) * .30, .4); put(calm, at(k * 4, s * 2 + 8), pipe(axes[k] - o + (12 if axes[k] - o < 57 else 0), l * .25 + .5) * .20, -.5)
    # 動きだす: はじく弦が、上りと下りを同時に鳴らす。紙を折るような、かすかな乾いた音
    crease = lambda a: a * noise(int(.05 * SR), band(1500, 5000)) * np.exp(-t_of(.05) * 90) * np.minimum(t_of(.05) / .002, 1)
    for b in range(36):
        x = axes[b // 4]
        for i, o in enumerate([0, 7, 5, 10, 12, 10, 5, 7] if b % 2 == 0 else [0, 5, 2, 7, 10, 7, 2, 5]):
            a = .30 if i in (0, 3, 6) else .19
            put(stir, at(b, i * 2), pluck(x + o) * a, .5); put(stir, at(b, i * 2), pluck(x - o) * a, -.5)
        for s, a in [(0, .5), (6, .25), (8, .38)]: put(stir, at(b, s), pluck(x - 12 if x > 64 else x, 1.1, 2.5) * a + sink(1.1, 128, .7, 8, .5 * a), 0)
        for s in (4, 12, 14, 15): put(stir, at(b, s), crease(.10), .6 * (-1) ** s)
    # 戦い: 乾いた板が、半分、また半分と折れて詰まる。四小節目は細く立って静まり、次の頭へ倒れて打つ
    def snap(f, a): return a * (modes(f, .16, [(1, 1, 38), (2.43, .6, 60), (4.1, .3, 90)], .0008) + .55 * noise(int(.16 * SR), band(1200, 7000)) * np.exp(-t_of(.16) * 110))
    slam = lambda a: a * (modes(196, .7, [(1, 1, 11), (1.72, .7, 16), (2.9, .5, 24), (4.6, .3, 34)], .001) + sink(.7, 100, .5, 6, 1) + .5 * noise(int(.7 * SR), band(500, 5000)) * np.exp(-t_of(.7) * 45) + knock(.7, 14, .4))
    low = lambda m, l: np.tanh(1.5 * sum(np.sin(TAU * hz(m) * h * t_of(l)) / h for h in range(1, 9))) * np.exp(-t_of(l) * 6) * edge(int(l * SR), .004, .04)
    blade = lambda m, l: sum(reed(hz(m + d), l, .8, .03, .12, .04, lambda q: 1 / (1 + (q / 2600) ** 2)) for d in (-.07, .07)) / 2
    for b in range(36):
        x = axes[b // 4]; r = x - 24 if x > 66 else x - 12; thin = b % 4 == 3
        for i, s in enumerate((0, 8, 12, 14, 15)): put(fight, at(b, s), snap(760 * 1.16 ** i, .72 - .04 * i), [-.6, .6, -.35, .35, 0][i])
        for s in (4, 6, 10) if not thin else (): put(fight, at(b, s), snap(1500, .2), .7 * (-1) ** (s // 2))
        for s, a in [(0, 1), (6, .6), (8, .85), (11, .45), (14, .6)] if not thin else [(0, .8)]: put(fight, at(b, s), sink(.5, 112, .55, 9, a) + knock(.5, 18, .4 * a), 0)
        for s in range(0, 16 if not thin else 4, 2): put(fight, at(b, s), low(r + {6: 7, 10: 10, 14: 5}.get(s, 0), .24) * (.36 if s in (0, 8) else .25), .1)
        if b % 4 == 0: put(fight, at(b), slam(.95), 0)
        if thin: t = t_of(1.0); put(fight, at(b, 8), np.sin(TAU * np.cumsum(hz(x + 12) * 2 ** (-2.5 * t ** 2.5)) / SR) * t ** 1.5 * edge(len(t), .1, .02) * .16 + noise(len(t), band(400, 2400)) * t ** 3 * edge(len(t), .1, .02) * .10, -.3)
    folds = [[0, 7, 5, 10, 12, 10], [12, 7, 9, 5, 2, 0], [5, 7, 10, 12, 14, 12], [14, 12, 7, 10, 5, 7]]   # 節も、長さが半分ずつになる (16 分 16・8・4・2・1・1)
    for k, x in enumerate(axes):
        for h in (0, 1):
            for (s, l), o in zip([(0, 16), (16, 8), (24, 4), (28, 2), (30, 1), (31, 1)], folds[(k + 2 * h + k // 4) % 4]):
                put(fight, at(k * 4 + h * 2, s), blade(x + o, l * six + .1) * .28, .3); put(fight, at(k * 4 + h * 2, s), blade(x - o, l * six + .1) * .20, -.4)
    return hall(calm, 6, .8, 300, 6000), hall(stir, 2.4, .3, 300, 5000), hall(fight, 1.1, .16, 250, 6000)


# --- 光の街 (ハロン湾の洞窟の奥) --- 一拍 .5 秒の 7 拍子、20 小節 (70 秒)。鳴りつづける厚い和音は聞こえず、ゆっくり動く狭い窓が通った所だけが聞こえる。見えない体を、光の幕が切っていくのと同じ作り。
# 音の並びは ファ♯・ソ♯・ラ・シ・ド♯・レ♯・ミ。戦いでは窓が小節ごとに落ち、次の小節で走る (寝て落ちる幕と、立って走る幕)
def lumen():
    six = .125; n = 70 * SR; rng = make.rng; at = lambda b, s=0.0: (b * 28 + s) * six * SR
    calm, stir, fight = (np.zeros((n, 2)) for _ in range(3))
    roots = [54, 52, 57, 59, 51]   # 4 小節ずつ
    over = [[0, 7, 14, 15, 21], [0, 7, 11, 16, 21], [0, 7, 11, 14, 18], [0, 7, 10, 16, 21], [0, 6, 12, 15, 22]]   # 和音の、根からの開き
    def cut(ms, l, path, wide_=.16, bright=.55, up=.02, down=.05):   # 厚い和音を、窓 (中心の高さ path(0〜1) Hz) の通る所だけ鳴らす
        t = t_of(l); f0 = np.log2(path(t / l)); out = np.zeros(len(t))
        for m in ms:
            for h in range(1, 30):
                f = hz(m) * h
                if f > 6500: break
                out += np.sin(TAU * f * t + h * h + m) * h ** -bright * np.exp(-((np.log2(f) - f0) / wide_) ** 2)
        return out * edge(len(t), up, down)
    # 静か: 低い和音がかすかに続き、窓が一つ、四小節かけて上り下りする。窓が倍音に重なるたび、ひとりでに節が聞こえる
    for k, r in enumerate(roots):
        c = [r + o for o in over[k]]; L = 28 * 4 * six + 3
        for j, m in enumerate(c[:3]): put(calm, at(k * 4) - 1.5 * SR, reed(hz(m - (12 if m > 60 else 0)), L, 2.3, 2.6, 2.8, .03) * .13, (-.4, .4, 0)[j])
        hump_ = lambda u: 300 * 2 ** (2.1 * np.sin(np.pi * u) ** 1.3)
        for d, p in [(-.04, -.7), (.05, .7)]: put(calm, at(k * 4) - 1.5 * SR, cut([m + d for m in c], L, hump_, .11, .35, 2.5, 2.8) * .34, p)
    dot = lambda m, a, sec=1.6: a * (np.sin(TAU * hz(m) * t_of(sec)) + .18 * np.sin(TAU * hz(m) * 2 * t_of(sec))) * np.exp(-t_of(sec) * 2.6) * np.minimum(t_of(sec) / .012, 1) * edge(int(sec * SR), 1e-4, .2)
    for b, s, m in [(0, 8, 73), (1, 16, 71), (2, 4, 68), (3, 12, 69), (4, 20, 71), (6, 4, 68), (6, 24, 66), (8, 4, 76), (9, 12, 75), (10, 0, 71), (11, 16, 73), (12, 20, 78), (13, 20, 75), (15, 8, 73), (16, 12, 69), (17, 20, 70), (18, 12, 66), (19, 12, 75)]:
        for e in range(3): put(calm, at(b, s + e * 6), dot(m, .13 * .5 ** e), (-.5, .5, 0)[e])   # 遠くの灯り。同じ音が二度、遠のく
    # 動きだす: 三つずつの脈が、小節の終わりで一つあふれる (3 が八つと 4)。窓が脈の上を通り、当たった所だけ明るい
    for b in range(20):
        k = b // 4; r = roots[k]; c = [r + o for o in over[k]]
        for i, s in enumerate(range(0, 27, 3)):
            g = 420 * 2 ** (2.2 * (.5 - .5 * np.cos(TAU * (b * 28 + s) / 112))); m = c[(i * 2 + b) % 5]; put(stir, at(b, s), cut([m, m + .06], .34, lambda u, g=g: g * 2 ** (-.5 * u), .5, .5, .004, .12) * np.exp(-t_of(.34) * 7) * (.34 if i % 2 == 0 else .24), .6 * np.sin(i * 1.9))
        for s, a in [(0, .8), (9, .45), (12, .6), (21, .5)]: put(stir, at(b, s), sink(.7, r and hz(r - 12) * 1.5, .5, 7, .5 * a), 0)
        for s in (6, 15, 24): put(stir, at(b, s), noise(int(.09 * SR), band(1800, 4200)) * np.exp(-t_of(.09) * 50) * np.minimum(t_of(.09) / .004, 1) * .13, .4 if s != 15 else -.4)
    # 戦い: 角のある低い音が 16 分で走りつづけ、窓がその上を、奇数の小節では高みから落ち、偶数の小節では下から走り抜ける。着いた所で打つ
    def bass(m, l, g): t = t_of(l); return np.tanh(1.6 * sum(np.sin(TAU * hz(m) * h * t) / h * (1 / (1 + (hz(m) * h / g) ** 4)) for h in range(1, 26) if hz(m) * h < 6000)) * np.exp(-t * 5) * edge(len(t), .003, .02)
    clap = lambda a: a * sum(np.roll(noise(int(.3 * SR), band(900, 5200)) * np.exp(-t_of(.3) * 26), int(q * SR)) * (t_of(.3) > q) for q in (0, .011, .023)) * edge(int(.3 * SR), .002, .05)
    tick = lambda a: a * noise(int(.05 * SR), band(5000, 9500)) * np.exp(-t_of(.05) * 90) * np.minimum(t_of(.05) / .001, 1)
    for b in range(20):
        k = b // 4; r = roots[k]; lo = r - 12 if r > 52 else r; c = [r + o for o in over[k]]; fall = b % 2 == 0
        for s in range(28):
            u = s / 28; g = 260 * 2 ** (3.2 * ((1 - u) ** 1.6 if fall else u ** 1.8)); m = lo + {3: 12, 7: 7 if r != 51 else 6, 11: 12, 14: 10 if r != 51 else 9, 17: 7 if r != 51 else 6, 20: 12, 23: 7 if r != 51 else 6, 25: 12, 27: 10 if r != 51 else 9}.get(s, 0)
            put(fight, at(b, s), bass(m, six * 1.05, g) * (.62 if s % 4 == 0 else .44), .12 * (-1) ** s)
        for s, a in [(0, 1), (6, .7), (8, .85), (14, .6), (16, .95), (22, .55), (24, .8)]: put(fight, at(b, s), sink(.45, 104, .55, 9, a) + knock(.45, 16, .4 * a), 0)
        for s in (4, 12, 20): put(fight, at(b, s), clap(.30), .12)
        for s in range(0, 28, 2): put(fight, at(b, s), tick(.11 if s % 4 else .06), .5 * (-1) ** (s // 2))
        put(fight, at(b), cut([m + d for m in c for d in (-.05, .05)], 28 * six + .1, (lambda u: 3800 * 2 ** (-3.3 * u ** 1.5)) if fall else (lambda u: 380 * 2 ** (3.3 * u ** 1.5)), .32, .5, .03, .08) * .17, -.35 if fall else .35)   # 幕が通る
        if not fall: m = int(8 * six * SR); put(fight, at(b, 20), noise(m, band(600, 5200)) * (np.arange(m) / m) ** 3 * edge(m, .05, .01) * .17, .3)
        if b % 4 == 0: put(fight, at(b), sink(1.4, 70, .6, 3, .8) + noise(int(1.4 * SR), band(300, 3000)) * np.exp(-t_of(1.4) * 6) * .14, 0)
    def lead(m, l): t = t_of(l); w = .5 + .18 * np.sin(TAU * .7 * t); ph = TAU * hz(m) * t + .07 * np.sin(TAU * 5.1 * t) * np.clip(t - .3, 0, 1); return sum(np.sin(np.pi * h * w) * np.cos(h * ph) / h / (1 + (hz(m) * h / 3000) ** 2) for h in range(1, 14)) * edge(len(t), .012, .09)   # 幅の揺れる四角い波
    lines = [[(0, 6, 73), (6, 6, 69), (12, 8, 71), (20, 8, 66), (28, 24, 68), (56, 6, 73), (62, 6, 76), (68, 8, 75), (76, 8, 71), (84, 24, 73)], [(0, 6, 76), (6, 6, 75), (12, 8, 71), (20, 8, 73), (28, 24, 68), (56, 6, 71), (62, 6, 75), (68, 8, 76), (76, 8, 73), (84, 24, 78)],
             [(0, 6, 76), (6, 6, 73), (12, 8, 71), (20, 8, 69), (28, 24, 76), (56, 6, 75), (62, 6, 73), (68, 8, 68), (76, 8, 71), (84, 24, 69)], [(0, 6, 75), (6, 6, 78), (12, 8, 73), (20, 8, 75), (28, 24, 71), (56, 6, 78), (62, 6, 80), (68, 8, 75), (76, 8, 76), (84, 24, 73)],
             [(0, 6, 75), (6, 6, 73), (12, 8, 69), (20, 8, 70), (28, 24, 66), (56, 6, 69), (62, 6, 73), (68, 8, 75), (76, 8, 72), (84, 24, 70)]]
    for k, line in enumerate(lines):
        for s, l, m in line: put(fight, at(k * 4, s), lead(m, l * six * .95) * .26, .2); put(fight, at(k * 4, s + 3), lead(m, l * six * .6) * .08, -.6)
    return hall(calm, 7, .8, 200, 5000), hall(stir, 2.6, .32, 250, 5000), hall(fight, 1.3, .17, 220, 6000)


SONGS = [stone, crystal_hall, ice, steel, canyon, void, gears, sky, lumen]   # 並びは変えない。番号が乱数のもとになる


# --- 足し引き --- 盛り上がり heat (0〜1) から、層ごとの大きさ。ゲームでも同じ式を使う
def smooth(a, b, x): x = np.clip((x - a) / (b - a), 0, 1); return x * x * (3 - 2 * x)
def mix(heat): return {"calm": 1 - .5 * smooth(.4, 1, heat), "stir": smooth(0, .45, heat), "fight": smooth(.4, 1, heat)}


def show(layers, sec=92):
    """静か (36 秒) → 動きだす → 戦い → 倒す (70 秒) → 静か。盛り上がりは 2 秒、静まりは 4 秒ほどでなじむ"""
    step = SR // 60; heat = 0.0; line = []
    for i in range(sec * 60):
        t = i / 60; to = .45 if 36 < t < 44 else 1.0 if 44 <= t < 70 else 0.0
        heat += (to - heat) * (1 - np.exp(-1 / 60 / (1.2 if to > heat else 2.2))); line.append(heat)
    n = sec * SR; k = np.arange(n); h = np.interp(k / step, np.arange(len(line)), line); g = mix(h)
    x = sum(layers[q][k % len(layers[q])] * g[q][:, None] for q in LAYERS)
    return x * (smooth(0, 4, k / SR) * smooth(0, 6, sec - k / SR))[:, None]


if __name__ == "__main__":
    out = os.environ.get("OUT")
    for i, f in enumerate(SONGS):
        if len(sys.argv) > 1 and f.__name__ not in sys.argv[1:]: continue
        make.rng = np.random.default_rng(500 + i); layers = {}
        for q, x in zip(LAYERS, f()):
            name = f"{f.__name__}_{q}.ogg"; file = make.HERE / name; rate = RATE[q]
            x *= 10 ** ((LAYERS[q] - loud(x)) / 20); x = np.tanh(x / .7) * .7; n = len(x) * rate // SR
            y = np.fft.irfft(np.fft.rfft(x, axis=0)[:n // 2 + 1], n, axis=0) * rate / SR   # 輪のまま目を粗くする
            y = np.concatenate([y[-rate:], y, y[:rate // 2]]); y[rate - 256:rate + 256] *= np.abs(np.arange(-256, 256) / 256)[:, None]   # 余白と回り方は make.py と同じ
            with sf.SoundFile(file, "w", rate, 2, format="OGG", subtype="VORBIS", compression_level=PRESS[q]) as o:
                for j in range(0, len(y), rate): o.write(y[j:j + rate])
            make.tune(name, loop="true", loop_offset=1.0, bpm=60.0, beat_count=n // rate + 1)
            y = sf.read(file)[0]; y[rate:rate + 256] += y[rate + n:rate + n + 256] * np.linspace(1, 0, 256)[:, None]; layers[q] = np.fft.irfft(np.fft.rfft(y[rate:rate + n], axis=0), len(x), axis=0) * SR / rate   # つなぎ目は Godot と同じに重ねる。聞き比べは、ゲームで鳴る圧縮後の音から作る
            print(f"{name:24} {n / rate:5.1f} 秒  {loud(x):6.1f} LUFS  最大 {20 * np.log10(abs(x).max()):5.1f} dB  {file.stat().st_size // 1024} KB")
        if out: x = show(layers); sf.write(Path(out) / f"{f.__name__}.mp3", np.tanh(x / .9) * .9, SR, format="MP3", subtype="MPEG_LAYER_III")
