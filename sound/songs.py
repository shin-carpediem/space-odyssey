"""閉じた場所の曲を作る道具。録音は使わず、make.py の部品と、ここの数式だけから作る。
使い方: [OUT=置き場] uv run --with numpy --with soundfile --with pyloudnorm python sound/songs.py [名前 ...]
一曲は、同じ長さの三つの層 (calm 静か、stir 動きだす、fight 戦い)。どれもひと回りでちょうど元に戻るので、いつ足し引きしてもずれず、つなぎ目がない。
sound/ に、層ごとの <名前>_<層>.ogg を書く。鳴らすのは music.gd。OUT を渡すと、静か → 戦い → 静かを続けて聞ける <名前>.mp3 もそこに書く。
"""
import os
import sys
from pathlib import Path
import numpy as np
import soundfile as sf
import make
from make import SR, TAU, band, grit, hump, knock, loud, noise, pan, put, sink, t_of, wide

PRESS = .9    # ogg の圧縮の強さ。make.py の .97 より少しゆるめて、太鼓の当たりのにじみを減らす
RATE = 24000   # 曲は、9 曲で 10 MB に収まるように、粗めの目で書く
LAYERS = {"calm": -25, "stir": -26, "fight": -19}   # 層と、その大きさ (LUFS)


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


# --- 石番兵 --- 72 拍、4 拍子を 3+3+2 に割る。レ・ミ♭・ソ・ラ・ド。石の板、低い詠み声、皮の太鼓、土の笛。主題は「レ・ミ♭・ラ」
def stone():
    beat = 60 / 72; bar = 4 * beat; six = beat / 4; n = round(24 * bar * SR); rng = make.rng
    calm, stir, fight = (np.zeros((n, 2)) for _ in range(3))
    at = lambda b, s=0.0: (b * bar + s * six) * SR   # 小節と、16 分の何個目
    throat = lambda q: np.exp(-((q - 330) / 130) ** 2) + .5 * np.exp(-((q - 640) / 150) ** 2) + .12
    slab = lambda m, sec=2.6: modes(hz(m), sec, [(1, 1, 2.6), (2.76, .35, 5), (5.4, .16, 9), (8.9, .06, 16)]) + .25 * modes(hz(m) * .5, sec, [(1, 1, 5)]) + np.pad(noise(1600, band(900, 5000)) * np.exp(-np.arange(1600) / 160), (0, int(sec * SR) - 1600)) * .06
    drum = lambda f, a=1.0: a * (sink(.9, f, .62, 6, 1) + knock(.9, 13, .45, .9) + grit(.9, 200, 1400, lambda t: np.exp(-t * 60), .35))
    clack = lambda a: a * modes(rng.uniform(700, 1150), .12, [(1, 1, 45), (1.83, .7, 60), (3.1, .4, 90)])

    # 静か: 詠み声が、息を継ぎながら低く続く。石の板が遠くで三つ鳴っては、長く黙る。土の笛は、ひと回りに二度だけ
    for b, m in [(0, 38), (4, 38), (8, 36), (12, 38), (16, 31), (20, 33)]:
        for d, p in [(-.06, -.5), (.05, .5), (0, 0)]:
            for up, a in [(12, .5), (19 if m != 33 else 17, .3)]: put(calm, at(b) + rng.uniform(0, .3) * SR, reed(hz(m + up + d), 4.7 * bar, .5, 3.4, 4.4, .05, throat) * a * .34, p)
    theme = [[(0, 62), (6, 63), (12, 57)], [(0, 62), (6, 63), (12, 67)], [(0, 60), (6, 57), (12, 55)], [(0, 62), (6, 63), (12, 57), (28, 50)]]
    for b, q in [(1, 0), (5, 1), (9, 2), (13, 3), (17, 0), (20, 2)]:
        for s, m in theme[q]: put(calm, at(b, s), slab(m) * rng.uniform(.75, 1) * .5, -.45 + .3 * (s / 6))
    for b, line in [(6, [(0, 14, 74), (14, 4, 75), (18, 18, 69)]), (18, [(0, 10, 67), (10, 6, 69), (16, 4, 72), (20, 26, 69)])]:
        for s, l, m in line:
            f = hz(m); t = t_of(l * six + .25); e = edge(len(t), .14, .3); v = TAU * f * t + .045 * f / 60 * np.sin(TAU * 4.6 * t) * np.clip(t - .5, 0, 1)
            put(calm, at(b, s), ((np.sin(v) + .13 * np.sin(2 * v) + .09 * np.sin(3 * v)) * e + noise(len(t), band(f * .9, f * 2.4)) * .055 * e) * .30, .35)
    for b in (3, 15): put(calm, at(b, 8), make.rubble(2.2, 9, lambda k: .5 * (1 - k)) * .10, .6)

    # 動きだす: 胸の鼓動のような太鼓と、爪弾く低い弦。石が小さく拍を刻む
    for b in range(24):
        root = [38, 38, 36, 38, 43, 45][b // 4]
        put(stir, at(b), drum(132, .75), -.1); put(stir, at(b, 6), drum(150, .45), .1)
        for s, k in [(0, 0), (3, 0), (6, 1 if root == 38 else 0), (8, 0), (11, 7), (14, 0)]:
            put(stir, at(b, s), sum(np.sin(TAU * hz(root + 12 + k) * h * t_of(.7)) * h ** -1.1 * np.exp(-t_of(.7) * (5 + 2.2 * h)) for h in range(1, 9)) * np.minimum(t_of(.7) / .003, 1) * (.42 if s in (0, 8) else .27), .25)
        for s in (4, 10, 12): put(stir, at(b, s), clack(.10), rng.uniform(-.8, .8))

    # 戦い: 3+3+2 を一小節に二度。大太鼓、砕ける石、低い角笛の主題
    horn = lambda m, l: reed(hz(m), l * six + .12, .85, .05, .16, .04) + reed(hz(m + .07), l * six + .12, .95, .07, .16, .05)
    lines = [[(0, 6, 50), (6, 6, 51), (12, 20, 45)], [(0, 6, 50), (6, 6, 51), (12, 12, 55), (24, 8, 51)], [(0, 6, 48), (6, 6, 50), (12, 20, 43)], [(0, 6, 50), (6, 6, 51), (12, 8, 57), (20, 12, 55)],
             [(0, 12, 55), (12, 4, 57), (16, 16, 60)], [(0, 12, 57), (12, 4, 55), (16, 6, 51), (22, 10, 50)]]
    for b in range(24):
        for s, a in [(0, 1), (3, .5), (6, .72), (8, .85), (11, .5), (14, .66)]: put(fight, at(b, s), drum(86 if s in (0, 8) else 122, a), 0 if s in (0, 8) else .35 * (-1) ** s)
        for s in range(16):
            if s not in (0, 8): put(fight, at(b, s), clack(.26 if s in (3, 6, 11, 14) else .11), .7 * np.sin(s * 2.4))
        if b % 4 == 3:
            for s in (12, 13, 14, 15): put(fight, at(b, s), drum(150 - 9 * (s - 12), .5 + .1 * (s - 12)), .6 - .4 * (s - 12))
        if b % 4 == 0: put(fight, at(b), make.rubble(2.0, 26, lambda k: .5 * (1 - k) ** 1.5) * .8 + grit(2.0, 150, 1200, make.die(5), .5), -.3)
        for s, l, m in lines[b // 2 % 6 if b < 12 else [4, 5, 0, 1, 4, 3][(b - 12) // 2]] if b % 2 == 0 else []:
            put(fight, at(b, s), horn(m, l) * .30, -.2); put(fight, at(b, s), horn(m + 12, l) * .13, .3)
    return hall(calm, 5.5, .75, 120, 2600), hall(stir, 3, .35, 150, 3000), hall(fight, 2.4, .3, 180, 4000)


# --- 水晶の大空洞 --- 一つ一つの輪が、自分の周期で鳴る。16 分 420 個でひと回りし、3・4・5・7 のどの周期の輪も、頭でいちどだけそろう。
# 明るく浮いた音階 (ミ・ファ♯・ソ♯・ラ♯・シ・ド♯・レ♯)。戦いは 7 拍 (2+2+3) で、低い音が同じ和音を暗く読みかえる
def crystal_hall():
    six = .15; part = 84; n = round(420 * six * SR); rng = make.rng; at = lambda s: s * six * SR
    calm, stir, fight = (np.zeros((n, 2)) for _ in range(3))
    chords = [[64, 71, 78, 80, 82], [61, 68, 75, 76, 83], [57, 64, 73, 75, 80], [66, 71, 73, 76, 80], [59, 66, 75, 78, 83]]
    roots = [49, 45, 42, 47, 44]
    glass = lambda f, sec, up=.012: sum(modes(f * d, sec, [(1, 1, 2.2 / sec + .5), (2.32, .22, 2.2), (4.25, .10, 4), (6.63, .04, 7)], up) for d in (1, 1.0017)) / 2
    def ring(out, period, phase, octave, a, sec, up, rest=()):   # 周期 period の輪。ひと打ちごとに、左右へ回りながら和音の音をたどる
        for i, s in enumerate(range(phase, 420 + phase, period)):
            if (s % 420) // part in rest and s % part > 40: continue
            c = chords[s % 420 // part]; put(out, at(s), glass(hz(c[(i * 2 + period) % 5] + octave), sec, up) * a * rng.uniform(.75, 1), .85 * np.sin(i * 2 * np.pi / 7 + period))
    def bowl(out, s, l, m, a, p):   # 縁をこすった杯。打つ音がなく、満ちて引く。わずかにずれた二つがうなる
        t = t_of(l * six); e = hump(len(t), .45)
        for d, q in [(0, p), (.45, -p)]: put(out, at(s), sum(g * np.sin(TAU * (hz(m) * r + d) * t + r) for r, g in [(1, 1), (2, .16), (3.01, .07)]) * e * a, q)

    # 静か: 杯の響きが満ち引きし、大きな輪がまばらに鳴る。二つの和音の終わりでは、輪が黙る
    for k, c in enumerate(chords):
        for j, m in enumerate(c[:4]): bowl(calm, k * part - 8 + j * 9, 88, m if m < 74 else m - 12, [.34, .3, .22, .18][j], .6 * (-1) ** j)
        bowl(calm, k * part + 40, 50, c[4] + 12, .035, .8)
    for q in [(28, 0, 0, .30), (35, 5, 12, .17), (60, 11, 12, .13), (84, 30, -12, .34)]: ring(calm, *q, 4.5, .02, (1, 3))
    # 動きだす: 小さな輪が増えて、回りだす。氷の下で、低い音が 7 つごとに打つ
    for q in [(10, 0, 0, .26), (12, 4, 0, .22), (15, 7, 12, .13)]: ring(stir, *q, 2.0, .006)
    for s in range(0, 420, 14):
        for o, a in [(0, .5), (8, .3)]: put(stir, at(s + o), modes(hz(roots[s // part] + 12), .9, [(1, 1, 4), (2, .4, 6), (3, .2, 9)], .01) * a, 0)
    # 戦い: 3・4・5・7 の輪が一度に回り、低い音と砕ける氷が 2+2+3 を打つ。上で、長い旋律がのびる
    for q in [(3, 0, 0, .20), (4, 0, 12, .13), (5, 0, 0, .22), (7, 0, 12, .15)]: ring(fight, *q, 1.1, .003)
    crack = lambda sec, a: a * (noise(int(sec * SR), band(2200, 8000)) * np.exp(-t_of(sec) * 26 / sec * .5) + .6 * modes(rng.uniform(2300, 3900), sec, [(1, 1, 30), (1.47, .7, 38), (2.09, .5, 50)])) * np.minimum(t_of(sec) / .001, 1)
    for s in range(0, 420, 14):
        r = roots[s // part]
        for o in range(0, 14, 2):
            t = t_of(.34); f = hz(r + (12 if o in (2, 6, 12) else 0)); put(fight, at(s + o), np.tanh(1.8 * sum(np.sin(TAU * f * h * t) / h * np.exp(-t * 3 * h) for h in range(1, 9))) * np.exp(-t * 5) * edge(len(t), .004, .05) * (.55 if o in (0, 4, 8) else .32), 0)
        for o, a in [(0, 1), (4, .6), (8, .8)]: put(fight, at(s + o), (sink(.7, 92, .5, 7, 1) + knock(.7, 15, .3)) * a * .75, 0)
        for o, a in [(4, .10), (11, .075), (12, .04), (13, .055)]: put(fight, at(s + o), crack(.22, a), .6 * (-1) ** o)
        if s % part == 0: put(fight, at(s), crack(1.4, .13), -.4)
    tune = [[(0, 28, 73), (28, 28, 80), (56, 14, 78), (70, 14, 76)], [(0, 42, 76), (42, 14, 75), (56, 28, 73)], [(0, 28, 69), (28, 28, 73), (56, 28, 76)], [(0, 42, 78), (42, 14, 76), (56, 28, 75)], [(0, 28, 75), (28, 14, 71), (42, 14, 75), (56, 28, 78)]]
    for k, line in enumerate(tune):
        for s, l, m in line:
            for d, p in [(-.06, -.5), (.06, .5)]: put(fight, at(k * part + s), reed(hz(m + d), l * six + .3, 1.5, .12, .35, .05) * .20, p)
    return hall(calm, 7, .9, 250, 6500), hall(stir, 4, .5, 250, 6500), hall(fight, 3, .35, 250, 7000)


SONGS = [stone, crystal_hall]


# --- 足し引き --- 盛り上がり heat (0〜1) から、層ごとの大きさ。ゲームでも同じ式を使う
def smooth(a, b, x): x = np.clip((x - a) / (b - a), 0, 1); return x * x * (3 - 2 * x)
def mix(heat): return {"calm": 1 - .5 * smooth(.4, 1, heat), "stir": smooth(0, .45, heat), "fight": smooth(.4, 1, heat)}


def show(layers, sec=92):
    """静か (36 秒) → 動きだす → 戦い → 倒す (70 秒) → 静か。盛り上がりは 2 秒、静まりは 4 秒ほどでなじむ"""
    step = RATE // 60; heat = 0.0; line = []
    for i in range(sec * 60):
        t = i / 60; to = .45 if 36 < t < 44 else 1.0 if 44 <= t < 70 else 0.0
        heat += (to - heat) * (1 - np.exp(-1 / 60 / (1.2 if to > heat else 2.2))); line.append(heat)
    n = sec * RATE; k = np.arange(n); h = np.interp(k / step, np.arange(len(line)), line); g = mix(h)
    x = sum(layers[q][k % len(layers[q])] * g[q][:, None] for q in LAYERS)
    return x * (smooth(0, 4, k / RATE) * smooth(0, 6, sec - k / RATE))[:, None]


if __name__ == "__main__":
    out = os.environ.get("OUT")
    for i, f in enumerate(SONGS):
        if len(sys.argv) > 1 and f.__name__ not in sys.argv[1:]: continue
        make.rng = np.random.default_rng(500 + i); layers = {}
        for q, x in zip(LAYERS, f()):
            name = f"{f.__name__}_{q}.ogg"; file = make.HERE / name
            x *= 10 ** ((LAYERS[q] - loud(x)) / 20); x = np.tanh(x / .7) * .7; n = len(x) * RATE // SR
            y = np.fft.irfft(np.fft.rfft(x, axis=0)[:n // 2 + 1], n, axis=0) * RATE / SR   # 輪のまま目を粗くする
            y = np.concatenate([y[-RATE:], y, y[:RATE // 2]]); y[RATE - 256:RATE + 256] *= np.abs(np.arange(-256, 256) / 256)[:, None]   # 余白と回り方は make.py と同じ
            with sf.SoundFile(file, "w", RATE, 2, format="OGG", subtype="VORBIS", compression_level=PRESS) as o:
                for j in range(0, len(y), RATE): o.write(y[j:j + RATE])
            make.tune(name, loop="true", loop_offset=1.0, bpm=60.0, beat_count=n // RATE + 1)
            layers[q] = sf.read(file)[0][RATE:RATE + n]   # 聞き比べは、ゲームで鳴る圧縮後の音から作る
            print(f"{name:24} {n / RATE:5.1f} 秒  {loud(x):6.1f} LUFS  最大 {20 * np.log10(abs(x).max()):5.1f} dB  {file.stat().st_size // 1024} KB")
        if out: x = show(layers); sf.write(Path(out) / f"{f.__name__}.mp3", np.tanh(x / .9) * .9, RATE, format="MP3", subtype="MPEG_LAYER_III")
