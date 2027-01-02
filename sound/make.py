"""音を作る道具。録音は使わず、すべてここの数式から作る。
使い方: uv run --with numpy --with soundfile --with pyloudnorm python sound/make.py [名前 ...]
繰り返す音 (<名前>.ogg、低い音だけの wind_low と fall_low は .wav) は、ひと回りでちょうど元に戻る波だけを足し合わせるので、つなぎ目がない。
足音 (step_<地面>.wav) は、違う足音を 6 つ、等間隔に並べたもの。技の音 (spell_<名前>.wav) も、違う形を SPELLS の数だけ並べてある。sound.gd が切り分けて使う。
"""
import re
import sys
from pathlib import Path
import numpy as np
import pyloudnorm
import soundfile as sf

SR = 32000
HERE = Path(__file__).parent
TAU = 2 * np.pi
rng = np.random.default_rng(1)


# --- 部品 ---
def band(lo, hi, slope=0.0):
    """lo〜hi Hz を通し、外はなだらかに落とす。slope は 1 オクターブあたりの傾き (dB)"""
    def f(q):
        q = np.maximum(q, 1.0)
        return 1 / np.sqrt(1 + (lo / q) ** 4) / np.sqrt(1 + (q / hi) ** 4) * (q / lo) ** (slope / 6.02)
    return f


def noise(n, shape):
    """端と端がつながる雑音。大きさはおよそ 1"""
    q = np.fft.rfftfreq(n, 1 / SR)
    s = (rng.normal(size=q.size) + 1j * rng.normal(size=q.size)) * shape(q)
    s[0] = 0
    x = np.fft.irfft(s, n)
    return x / x.std()


def wide(n, shape, side=.6):
    """左右に広がる雑音"""
    m, s = noise(n, shape), noise(n, shape) * side
    return np.stack([m + s, m - s], 1) / np.hypot(1, side)


def sway(n, hz, lo=0.0):
    """ゆっくり揺れる強さ lo〜1。端と端がつながる"""
    x = noise(n, lambda q: np.exp(-(q / hz) ** 2))
    return lo + (1 - lo) * np.clip(.5 + x * .28, 0, 1)


def pan(x, p):
    """p: -1 左 〜 1 右"""
    a = (p + 1) * np.pi / 4
    return np.stack([x * np.cos(a), x * np.sin(a)], 1) * 1.414


def put(out, at, x, p=0.0):
    """ひと粒を置く。終わりからはみ出した分は、頭へ回る"""
    i = (int(at) + np.arange(len(x))) % len(out)
    np.add.at(out, i, pan(x, p))


def t_of(sec): return np.arange(int(sec * SR)) / SR


def hump(n, rise):
    """0 から立ち上がって 0 へ戻る山。rise は頂の位置 (0〜1)"""
    k = np.arange(n) / n
    return np.sin(np.pi / 2 * np.minimum(k / rise, 1)) ** 2 * np.cos(np.pi / 2 * np.clip((k - rise) / (1 - rise), 0, 1)) ** 2


def grains(sec, rate, lo, hi, size, power=None, spread=.9, rise=.15):
    """細かい粒の集まり。power は粒の濃さの移り変わり。rise が小さいほど、粒の頭が鋭くザラつく"""
    n = int(sec * SR); out = np.zeros((n, 2)); src = noise(n, band(lo, hi))
    for _ in range(int(sec * rate)):
        at = rng.integers(n)
        if power is not None and rng.random() > power[at]: continue
        m = int(rng.uniform(*size) * SR); j = rng.integers(n - m)
        put(out, at, src[j:j + m] * hump(m, rise) * rng.lognormal(-.5, .6), rng.uniform(-spread, spread))
    return out


# --- 地球と、ほかの星にも共通の音 ---
def wind_low():
    n = 17 * SR
    return wide(n, band(110, 420, -3)) * sway(n, .35, .45)[:, None]


def wind_high():   # 高い所や嵐の風。鳴る高さの違う帯が、入れ替わり強まる
    n = 13 * SR
    return sum(wide(n, band(c * .8, c * 1.25)) * (sway(n, .5) ** 2)[:, None] * a for c, a in [(420, 1), (760, .7), (1300, .45), (2300, .25)])


def swish(sec, rate, lo, hi, blade):
    """草むらのひとなで。細い葉が一枚ずつ、高さを変えながら柔らかくすれていく。立ち上がりの鋭い粒や、どの高さも一度に鳴る雑音は、ザラザラに聞こえるので使わない"""
    n = int(sec * SR); pad = int(blade[1] * SR); out = np.zeros(n + pad)
    for _ in range(int(sec * rate)):
        m = int(rng.uniform(*blade) * SR); c = np.exp(rng.uniform(np.log(lo), np.log(hi)))
        at = int(np.clip(rng.normal(.42, .2), 0, 1) * n)
        out[at:at + m] += noise(m, band(c * .85, c * 1.18)) * hump(m, .45) * rng.lognormal(-.5, .5) * (lo / c) ** .5
    return out


def grass():   # 草むらがすれるサラサラ。大小のひとなでが重なっては途切れ、左右へ渡っていく。風の強弱は sound.gd が、草の揺れに合わせて付ける
    n = 19 * SR; out = np.zeros((n, 2)); at = 0.0
    while at < 19:
        sec = rng.uniform(.35, 1.1); x = swish(sec, rng.uniform(70, 150), 2400, 8200, (.05, .17)); k = np.linspace(0, 1, len(x)); a = rng.uniform(-.9, .9); b = np.clip(a + rng.uniform(-.7, .7), -.9, .9)
        p = (a + (b - a) * k + 1) * np.pi / 4; np.add.at(out, (int(at * SR) + np.arange(len(x))) % n, (x * rng.lognormal(-.2, .35))[:, None] * np.stack([np.cos(p), np.sin(p)], 1))
        at += rng.uniform(.07, .24)
    return out


def leaves():
    n = 14 * SR; p = sway(n, .5, .1) ** 1.5
    return grains(14, 420, 1800, 6500, (.04, .13), p, rise=.45) + wide(n, band(1500, 5000, -3), .9) * (p * .25)[:, None]


def waves():   # 寄せて、砕けて、引く。間も高さも違う四つ
    n = 29 * SR; low = np.zeros(n); high = np.zeros(n); back = np.zeros(n)
    for at, a in [(0, 1), (6.4, .55), (13.8, .85), (21.5, .65)]:
        for buf, late, sec, rise in [(low, 0, 6, .4), (high, 1.4, 5, .28), (back, 3.0, 5.5, .3)]:
            m = int(sec * SR); i = (int((at + late) * SR) + np.arange(m)) % n
            buf[i] += hump(m, rise) * a
    return wide(n, band(120, 500, -2)) * (.06 + low)[:, None] + wide(n, band(500, 2600, -4), .8) * (.8 * high)[:, None] + wide(n, band(2200, 6000), 1) * (.16 * back)[:, None]


def rain():
    n = 11 * SR; out = wide(n, band(900, 6000, -3), .9) * .5 + grains(11, 900, 1500, 7000, (.003, .012)) * .8
    for _ in range(330):   # 近くの葉や水たまりに落ちる、大きめの滴
        t = t_of(.05); f = rng.uniform(900, 2600)
        put(out, rng.integers(n), np.sin(TAU * f * t * (1 + 2 * t)) * np.exp(-t * 90) * np.minimum(t * 1500, 1) * rng.lognormal(-1.2, .5), rng.uniform(-1, 1))
    return out


def fall_low():   # 滝の轟き。水の塊が次々と落ちて腹に響く。小さなスピーカーでも分かるよう、上の方も少し残す
    n = 13 * SR
    return wide(n, band(45, 190, -3)) * sway(n, 1.2, .6)[:, None] + grains(13, 45, 55, 240, (.15, .5)) * .45 + wide(n, band(190, 800, -5), .8) * (.5 * sway(n, .6, .6))[:, None]


def fall_high():   # 滝の足もとで、水が砕けて散る。雨の粒よりこまかく、途切れない
    n = 11 * SR
    return wide(n, band(800, 3600, -3), .9) * sway(n, .9, .65)[:, None] + grains(11, 1700, 1300, 7000, (.005, .03)) * .7 + grains(11, 60, 450, 1500, (.03, .09)) * .6


# --- 地球でない星。その星だけの、地球ではありえない音を一つずつ ---
def endless(sec, up, bw, low=55.0, octs=7):
    """上がりつづける (下がりつづける) のに、どこへも着かない音。bw が 0 なら澄んだ音、あれば風のような音"""
    n = int(sec * SR); k = np.arange(n) / n
    f0 = round(low * sec / np.log(2)) * np.log(2) / sec   # ひと回りで位相が揃う高さ
    c = np.stack([noise(n, lambda q: np.exp(-(q / bw) ** 2)) + 1j * noise(n, lambda q: np.exp(-(q / bw) ** 2)) for _ in range(2)], 1) if bw else np.exp(1j * np.array([[0, 1.4]]))
    out = np.zeros((n, 2))
    for j in range(octs):
        ph = TAU * f0 * 2 ** j * sec / np.log(2) * (2 ** k - 1)
        out += np.real(c * np.exp(1j * ph)[:, None]) * (np.exp(-((j + k - octs / 2) / 1.35) ** 2) / 2 ** ((j + k) * .35))[:, None]
    return out if up else out[::-1]


def future(): return endless(16, True, 0) * (1 + .15 * wide(16 * SR, band(1, 6)))   # 空へ昇りつづける唸り


def cyber():   # 粗い目で写し取った雨。空気の揺れが、段々の階段になっている
    n = 14 * SR; out = np.zeros((n, 2)); src = wide(n, band(200, 3000, -3), 1)
    step = np.repeat(rng.choice([8, 16, 32, 64], 14 * 5), SR // 5)   # 0.2 秒ごとに目の粗さが変わる
    gate = np.repeat(rng.random(14 * 20) < .3, SR // 20).astype(float)
    gate = np.real(np.fft.ifft(np.fft.fft(gate) * np.fft.fft(np.r_[np.hanning(400), np.zeros(n - 400)] / np.hanning(400).sum())))   # 角を丸める
    i = np.arange(n); out = src[i // step * step] * gate[:, None]
    return np.fft.irfft(np.fft.rfft(out, axis=0) * band(150, 3200)(np.fft.rfftfreq(n, 1 / SR))[:, None], n, axis=0)


def ancient():   # 石の鐘。鳴りながら、だんだん低く沈んでいく
    n = 21 * SR; out = np.zeros((n, 2))
    for at, f, p in [(0, 172, -.3), (7.7, 139, .4), (13.2, 201, 0)]:
        t = t_of(9); fall = 9 * (1 - np.exp(-t / 9))   # 高さは 1 → 0.37 へ滑り落ちる
        x = sum(a * np.sin(TAU * f * r * fall) * np.exp(-t * d) for r, a, d in [(1, 1, .45), (1.51, .5, .6), (2.27, .4, .8), (3.13, .18, 1.2)])
        put(out, at * SR, x * np.minimum(t / .25, 1) ** 2 * np.minimum((9 - t) / 2, 1), p)
    return out


def steam():   # 遅くなりつづけるのに、いつまでも止まらない蒸気の拍
    sec = 18; n = sec * SR; out = np.zeros((n, 2)); base = round(.5 * sec / np.log(2) / 2) * 2 * np.log(2) / sec
    src = noise(n, band(300, 1800, -3))
    for j in range(5):
        r = base * 2 ** j; total = r * sec / np.log(2) / 2   # この層がひと回りで打つ拍の数
        for b in range(round(total)):
            k = -np.log2(1 - b / (2 * total)); a = np.exp(-((j - k - 1.6) / 1.1) ** 2)
            m = int(SR * .5 / (1 + (j - k) * .5 if j > k else 1)); i = rng.integers(n - m)
            put(out, k * n, src[i:i + m] * hump(m, .18) * a, .5 * (-1) ** b)
    return out


def machine():   # 鋼の大地の下で、素数だけを数える拍
    n = 17 * SR; out = np.zeros((n, 2)); at = .2; i = 0
    for q in [2, 3, 5, 7, 11, 13, 17, 19, 23]:
        for _ in range(q):
            t = t_of(.3); x = sum(a * np.sin(TAU * f * t) * np.exp(-t * d) for f, a, d in [(143, 1, 14), (331, .4, 22), (587, .22, 30), (911, .1, 40)])
            put(out, at * SR, x * np.minimum(t / .008, 1) * np.minimum((.3 - t) / .05, 1), .4 * (-1) ** i); at += .118; i += 1
        at += .5
    return out


def crystal():   # 結晶の響き。打つ音がなく、澄んだ音がひとりでに満ちては引く。高さの並びは音階にしない
    n = 18 * SR; t = np.arange(n) / SR; out = np.zeros((n, 2))
    for f in [523.3, 611.9, 787.1, 1013.7, 1189.2, 1531.4, 1987.3]:
        for d in (0, .33):   # わずかにずれた二つがうなる
            out += pan(np.sin(TAU * round((f + d) * 18) / 18 * t + rng.uniform(0, 6)), rng.uniform(-.9, .9)) * (sway(n, .16) ** 3 / (f / 523))[:, None]
    return out


def colony():   # 空気のない月。足の裏から骨へ伝わる、鳴りやまない地の響き
    n = 20 * SR; t = np.arange(n) / SR
    return sum(pan(np.sin(TAU * round(f * 20) / 20 * t + 1.5 * sway(n, 1)), p) * (sway(n, .2) ** 2)[:, None] for f, p in [(73, 0), (81.3, -.4), (97.6, .4), (118.9, -.2), (141.2, .2)])


def lava():   # 吸うばかりで、吐かない息
    n = 19 * SR; e = np.zeros(n)
    for at, s, a in [(0, 5.2, 1), (6.1, 4.3, .7), (11.2, 6.0, .9)]:
        m = int(s * SR); e[(int(at * SR) + np.arange(m)) % n] += hump(m, .88) ** 1.5 * a
    return wide(n, band(90, 350, -3)) * e[:, None] + wide(n, band(400, 1100, -5), .9) * (.5 * e ** 2)[:, None]


# --- 閉じた場所 --- 棲むものを倒したあと、曲の代わりに残る音 (sound.gd の ROOMS)
def cavern():   # 岩の空洞を抜ける、ゆっくりした息。空洞の鳴る高さが、入れ替わり膨らむ。小さなスピーカーでも分かるよう、上の方も残す
    n = 29 * SR; out = wide(n, band(160, 900, -4), .9) * (.35 * sway(n, .12, .4))[:, None]
    for f, w, a, p in [(138, 9, .6, 0), (207, 13, .7, -.4), (311, 20, .8, .45), (466, 34, .6, -.2), (702, 60, .4, .3)]:
        out += pan(noise(n, lambda q: np.exp(-((q - f) / w) ** 2)), p) * (a * sway(n, .09) ** 1.5)[:, None]
    return out


def glow():   # 光の線が鳴らす、かすかな唸り。高さは音階にせず、ゆっくり揺れる。足もとの浅い水が、ときどき寄せる
    n = 23 * SR; t = np.arange(n) / SR; out = np.zeros((n, 2))
    for f, a, p in [(119, 1, 0), (238.4, .7, -.5), (357.1, .5, .5), (476.9, .34, -.3), (716.2, .2, .35), (1071.7, .08, 0)]:
        for d in (0, .27): out += pan(np.sin(TAU * round((f + d) * 23) / 23 * t + rng.uniform(0, 6)), p) * (a * sway(n, .14, .15))[:, None]
    return out + wide(n, band(350, 1600, -3), 1) * (.9 * sway(n, .3) ** 3)[:, None]


def drip():   # しずくが一つ、水に落ちる。当たりのあと、泡が高く跳ね上がって鳴る
    t = t_of(.9); f = rng.uniform(620, 1150); x = np.zeros(len(t))
    for at, a, k in [(0, 1, 1), (rng.uniform(.07, .13), .45, rng.uniform(1.25, 1.6))]:
        u = np.maximum(t - at, 0); x += a * np.sin(TAU * f * k * (u + 1.1 * u ** 2)) * np.exp(-u * 26) * np.minimum(u / .004, 1)
    return x + noise(len(t), band(1500, 4500)) * np.exp(-t * 160) * np.minimum(t / .001, 1) * .12


# --- 足音 --- それぞれ違う 6 歩。かかとが着き、少し遅れてつま先が着く
SLOT = .32


def thud(f, decay, a):
    t = t_of(SLOT); f *= rng.uniform(.9, 1.1)
    return a * np.sin(TAU * f * t * (1 - .8 * t)) * np.exp(-t * decay) * np.minimum(t / .004, 1)


def bits(count, lo, hi, size, start, spread, a, rise=.2):
    """砂粒や草の、細かく擦れる音"""
    n = int(SLOT * SR); out = np.zeros(n); src = noise(n, band(lo, hi))
    for _ in range(count):
        m = int(rng.uniform(*size) * SR); at = int(np.clip(start + abs(rng.normal(0, spread)), 0, SLOT - .06) * SR); j = rng.integers(n - m)
        out[at:at + m] += src[j:j + m] * hump(m, rise) * rng.lognormal(-.4, .5) * a
    return out


def step_grass(): return thud(95, 45, .5) + bits(16, 1600, 6000, (.03, .06), .004, .06, .16, .45) + bits(7, 1900, 6500, (.03, .06), .1, .04, .1, .45)   # 葉は柔らかく擦れる。粒の頭を鋭くしない
def step_soil(): return thud(105, 38, .9) + bits(18, 300, 1500, (.01, .035), .002, .035, .2) + bits(8, 1200, 3800, (.004, .012), .05, .05, .09)


def step_stone():
    t = t_of(SLOT); lo = rng.uniform(70, 240)   # 石は、低い響きが一歩ごとに揃うと同じ音に聞こえる。高さも長さも強さも散らす
    out = noise(len(t), band(lo, lo * rng.uniform(1.4, 2.4))) * np.minimum(t / rng.uniform(.002, .008), 1) * np.exp(-t * rng.uniform(35, 90)) * rng.uniform(.12, .3)
    for at, a in [(0, 1), (rng.uniform(.05, .11), rng.uniform(.3, .75))]:   # かかと、つま先
        u = np.maximum(t - at, 0); on = (t >= at) * np.minimum(u / .002, 1)
        out += a * on * sum(g * rng.uniform(.2, 1.3) * np.sin(TAU * f * rng.uniform(.72, 1.35) * u) * np.exp(-u * d) for f, g, d in [(620, .26, 90), (1150, .22, 130), (1900, .1, 190)])
        out += a * on * noise(len(t), band(900, 4200)) * .15 * np.exp(-u * 160)
    return out + bits(6, 1500, 4500, (.004, .012), .03, .05, .04)


def step_snow(): return thud(85, 40, .35) + bits(60, 500, 3200, (.006, .02), .01, .08, .13) + bits(25, 350, 1100, (.02, .05), .03, .06, .1)


def step_water():
    out = thud(110, 30, .3) + bits(30, 500, 3800, (.02, .06), .004, .07, .12)
    for _ in range(5):   # 泡
        t = t_of(.07); f = rng.uniform(450, 1100); i = int(rng.uniform(.03, .22) * SR)
        out[i:i + len(t)] += .14 * np.sin(TAU * f * (t + 3 * t * t)) * np.exp(-t * 55) * np.minimum(t / .003, 1)
    return out


# --- 技 --- 鈍く重い当たり。小さなスピーカーは 100Hz より下をほとんど出せないので、100〜400Hz の胴鳴りと、ざらついた砂の音を必ず重ねる
def sink(sec, f, low, decay, a, rise=.005):
    """沈みこむ低い音。f から low 倍の高さへ落ちる。つぶして倍音を足すので、低い所が出なくても高さが分かる"""
    t = t_of(sec); ph = TAU * f * (low * t + (1 - low) * (1 - np.exp(-t * 16)) / 16)
    return a * np.tanh(1.8 * np.sin(ph)) * np.exp(-t * decay) * (1 - np.exp(-t / rise))


def knock(sec, decay, a, lo=1.0):
    """土や岩の胴鳴り。澄んだ音程に聞こえないよう、倍にならない高さを並べる"""
    t = t_of(sec); f = rng.uniform(118, 150) * lo
    return a * sum(g * np.sin(TAU * f * r * rng.uniform(.93, 1.07) * t + rng.uniform(0, 1)) * np.exp(-t * decay * d) for r, g, d in [(1, 1, 1), (1.57, .8, 1.3), (2.13, .6, 1.7), (2.81, .35, 2.2)]) * np.minimum(t / .004, 1)


def grit(sec, lo, hi, env, a, rough=70):
    """鈍いざらつき。砂や砕けた岩が擦れるように、細かく強弱がつく"""
    n = int(sec * SR); t = np.arange(n) / SR
    r = np.abs(noise(n, lambda q: np.exp(-(q / rough) ** 2)))
    return a * noise(n, band(lo, hi, -3)) * (.25 + r) * env(t)


def rubble(sec, count, power, lo=(.7, 1.9), size=(.08, .2)):
    """岩くれの当たり。power(0〜1) が、その時刻の強さ"""
    n = int(sec * SR); out = np.zeros(n)
    for _ in range(count):
        k = rng.random(); m = rng.uniform(*size); x = knock(m, 28, 1, rng.uniform(*lo)) + grit(m, 200, 1100, lambda t: np.exp(-t * 45), .5)
        i = int(k * (n - len(x))); out[i:i + len(x)] += x * power(k) * rng.lognormal(-.3, .5)
    return out


def die(d, rise=.004): return lambda t: np.exp(-t * d) * np.minimum(t / rise, 1)
def swell(sec, top, p=2.0): return lambda t: np.where(t < top, (t / top) ** p, np.clip((sec - t) / (sec - top), 0, 1) ** 1.5)


def cast(): return sink(.3, rng.uniform(100, 125), .6, 20, .7) + knock(.3, 26, .35) + grit(.3, 160, 700, die(26), .3)


def stab():   # 剣が土に突き刺さる「ドッ」。当たり、胴鳴り、刃が土へ沈む短いざらつき
    return sink(.32, rng.uniform(96, 134), .55, 24, 1) + knock(.32, 27, .85, rng.uniform(.9, 1.2)) + grit(.32, 170, 850, die(38), .65) + grit(.32, 140, 420, lambda t: hump(len(t), .2) ** 2, .1)


def last_stab():   # 最後の一打。重く、地面がしばらく鳴る
    return sink(2, 84, .5, 3.2, 1) + knock(2, 6, .8, .85) + grit(2, 130, 700, die(9), .6) + grit(2, 90, 330, die(1.9, .05), .4, 14)


def burst():   # 爆ぜる。割れ目が広がり、土をかぶる
    return sink(1.3, rng.uniform(78, 96), .5, 5.5, 1) + knock(1.3, 9, .7) + grit(1.3, 130, 900, die(7), .7) + rubble(1.3, 14, lambda k: .3 * (1 - k))


def crumble(): return rubble(1.7, 46, lambda k: (1 - k) ** 1.4 * .5) + grit(1.7, 140, 800, swell(1.7, .15, 1), .35, 24)


def flurry():   # 光の矢の大群。細い風切りが左右の高さをばらけて次々に抜け、数が増えて一つの流れになり、締めの数本で太く終わる
    sec = 2.9; x = knock(sec, 60, .05) * 0; n = len(x)
    at = np.concatenate([np.arange(6) * .07, np.sort(rng.uniform(.4, 2.05, 64)), 2.08 + np.arange(8) * .03])
    for i, a in enumerate(at):
        big = i >= 70; d = rng.uniform(.3, .42) * (1.35 if big else 1); m = int(d * SR); k = np.arange(m) / m; f = rng.uniform(520, 900) * (.62 if big else 1)
        whiz = noise(m, band(f * .7, f * 1.9)) * np.sin(np.pi * k ** .6) ** 2 * (1 - .35 * k); s = int(a * SR); m = min(m, n - s)
        x[s:s + m] += whiz[:m] * rng.uniform(.5, 1) * (1.7 if big else 1)
    return x + grit(sec, 110, 420, lambda t: np.clip((t - .6) / .5, 0, 1) * np.clip((sec - .2 - t) / .5, 0, 1), .8, 30)   # 遠くで土のはじける、低いざわめき


def fall():   # 隕石が迫る。遠い唸りが十秒かけて近づき、空気が裂けるように荒れていく
    t = t_of(10.7); k = np.minimum(t / 10, 1); e = .03 + .97 * k ** 2.6
    low = np.tanh(1.5 * np.sin(TAU * np.cumsum(58 + 34 * k ** 2 + 2 * np.sin(TAU * 1.7 * t)) / SR))
    return (low * .45 + noise(len(t), band(70, 240, -2)) * .7 + grit(10.7, 180, 700, lambda t: k ** 1.5, .6, 18)) * e * np.minimum(t / .8, 1) * np.clip((10.7 - t) / .75, 0, 1) ** 1.6   # 落ちたあとの唸りが、衝撃の音が届くまでをつなぐ


def impact():   # 隕石が落ちる。いちばん大きく、いちばん長い
    return sink(5, 78, .5, 1.3, .8, .01) + knock(5, 2.2, 1.2, 1.05) + grit(5, 130, 800, die(1.4, .012), 1.3, 40) + rubble(5, 130, lambda k: .9 * (1 - k) ** 1.5, (.6, 1.6), (.12, .35)) + grit(5, 80, 300, die(.7, .3), .9, 7)


def circle():   # 空に陣が開く。澄んだ音にせず、低いうなりが重なりながら広がっていく
    sec = 2.8; t = t_of(sec); x = sum(a * np.sin(TAU * f * (1 + .05 * (1 - np.exp(-t))) * t + np.sin(TAU * w * t)) for f, a, w in [(82, 1, 1.3), (85.5, .9, .9), (124, .7, 2.1), (167, .5, 1.7), (252, .3, 2.9)])
    return (np.tanh(x * .8) * .7 + grit(sec, 120, 480, lambda t: 1 + 0 * t, .5, 14)) * swell(sec, .6, 1.2)(t)   # 陣は 0.6 秒で開ききる


def push():   # 陣から岩が押し出される。重い岩と岩が、引っかかっては滑り、擦れてきしむ
    sec = 3.1; t = t_of(sec); f = 17 + 9 * t / sec + 5 * sway(len(t), 3); jerk = np.maximum(np.sin(TAU * np.cumsum(f) / SR), 0) ** 5
    x = noise(len(t), band(95, 430, -2)) * jerk
    return (x / np.abs(x).max() * 2.2 + grit(sec, 130, 650, lambda t: 1 + 0 * t, .5, 9) + np.tanh(1.6 * np.sin(TAU * (64 + 5 * t) * t)) * .35) * swell(sec, 2.6, 1.2)(t) + rubble(sec, 45, lambda k: .5 * k)   # 2.6 秒で抜けきる


def pull():   # 黒い太陽が吸い込む。逆さまの低いうねりが、太りながら沈んでいく
    sec = 2.78; t = t_of(sec); k = t / sec; ph = TAU * np.cumsum(168 - 92 * k ** 1.5) / SR
    x = np.tanh(1.6 * (np.sin(ph) + .7 * np.sin(ph * 1.503))) * (1 + .5 * np.sin(TAU * np.cumsum(4 + 11 * k) / SR)) * .6
    return (x + grit(sec, 130, 520, lambda t: t / sec, .7, 30)) * (.05 + k ** 2) * np.minimum(t / .1, 1) * np.minimum((sec - t) / .025, 1)


def collapse():   # それが爆ぜる。一度深く沈み、うねりながら遠のく
    t = t_of(3.4); return sink(3.4, 74, .42, 2, 1.1, .008) + knock(3.4, 5, .8, .8) + grit(3.4, 100, 750, die(3.2, .008), .9) + noise(len(t), band(80, 320, -2)) * np.exp(-t * 1.3) * (.5 + .5 * np.sin(TAU * 5.5 * t * np.exp(-t * .3))) * .55 * np.minimum(t / .2, 1)


def gather():   # 大地がはがれ、岩が集まって固まる。まばらな当たりが、詰まっていく
    return rubble(4.25, 120, lambda k: (.12 + k ** 1.6) * .6) + grit(4.25, 90, 420, swell(4.25, 3.9, 1.5), .5, 12)


def crush():   # 岩塊が内へつぶれて消える。乾いた一打のあと、音ごと吸い込まれる
    t = t_of(1.1); return sink(1.1, 118, .3, 5, 1.1) + knock(1.1, 14, 1) + grit(1.1, 150, 900, die(18), .8) + grit(1.1, 110, 360, lambda t: np.clip(1 - t / .85, 0, 1) ** 2, .4, 20)


def heave():   # 根が地を割って噴き上がる
    return sink(1.9, 88, .7, 3.4, .9, .03) + grit(1.9, 110, 620, swell(1.9, .22, 1), .9, 22) + rubble(1.9, 40, lambda k: .45 * (1 - k))


def quake():   # 大地がめくれる前ぶれの地鳴り。腹に響く低い唸りが、止まっては這い寄り、太っていく。低い音だけでは来る向きが分からないので、土の割れる、少し高いざらつきを混ぜる
    sec = 10.5; t = t_of(sec); n = len(t); k = np.minimum(t / 8.5, 1); e = (.16 + .84 * k ** 1.6) * np.minimum(t / .5, 1) * np.clip((sec - t) / 2, 0, 1) ** 1.5
    low = np.tanh(1.3 * noise(n, band(34, 78, -3))) * (.45 + .55 * sway(n, .9)) + .35 * np.tanh(1.5 * np.sin(TAU * np.cumsum(43 + 7 * k + 3 * sway(n, 1.5)) / SR))
    return (low * .9 + grit(sec, 180, 760, lambda t: .25 + .75 * sway(n, 1.6), .55, 16)) * e + rubble(sec, 90, lambda q: .55 * q ** 1.5, (.55, 1.3), (.12, .3)) * np.clip((sec - t) / 2, 0, 1)


def surge():   # 土の波が走る。重い土が、あとからあとから崩れて押し寄せる。続けて鳴らして、つながるように満ち引きする
    sec = 5.6; t = t_of(sec); n = len(t); e = np.minimum(t / .9, 1) * np.clip((sec - t) / 1.1, 0, 1)
    return (np.tanh(1.4 * noise(n, band(38, 110, -3))) * .8 + grit(sec, 160, 900, lambda t: .55 + .45 * sway(n, 2.5), 1.0, 26)) * e + rubble(sec, 130, lambda k: .6 * np.sin(np.pi * k) ** .5, (.6, 1.5), (.1, .26))


def squeeze():   # 締め上げる。太い木がきしみ、鈍く詰まる
    sec = .95; t = t_of(sec); f = rng.uniform(44, 58); jerk = np.maximum(np.sin(TAU * np.cumsum(f * (1 + .5 * t / sec + .25 * sway(len(t), 9))) / SR), 0) ** 7   # 引っかかっては滑る、細かな繰り返し
    creak = np.fft.irfft(np.fft.rfft(jerk * (.6 + .4 * np.abs(noise(len(t), band(60, 900))))) * band(220, 620)(np.fft.rfftfreq(len(t), 1 / SR)), len(t))
    return creak / np.abs(creak).max() * hump(len(t), .3) * 2.2 + sink(sec, rng.uniform(80, 98), .6, 8, .5, .012) + knock(sec, 14, .35)


def rift():   # 空間が断たれ、開いている。物の当たりがなく、うつろな低い響きだけが口を開ける
    sec = 2.05; t = t_of(sec); x = sum(a * np.sin(TAU * f * t + 1.2 * np.sin(TAU * w * t)) for f, a, w in [(103, 1, 3.1), (109.5, .9, 2.3), (161, .6, 4.7), (243, .45, 3.7), (251, .4, 1.9)])
    return (np.tanh(x * .8) * .7 + grit(sec, 150, 520, lambda t: 1 + 0 * t, .3, 50)) * np.minimum(t / .16, 1) ** 1.5 * np.clip((sec - t) / .3, 0, 1)


def shatter():   # 裂け目が閉じ、縁が砕け落ちる。続けて何枚も割れる
    out = np.zeros(int(2.3 * SR))
    for i, at in enumerate([0, .09, .16, .27, .41]):
        x = (sink(.8, 104 - 7 * i, .5, 8, 1) + knock(.8, 12, .9, 1.15) + grit(.8, 170, 1100, die(15), .8)) * [1, .7, .8, .5, .4][i]; j = int(at * SR); out[j:j + len(x)] += x
    return out + rubble(2.3, 50, lambda k: .4 * (1 - k) ** 1.5, (.9, 2.1))


def swing():   # 大刃が空気を押しのける。重い風が、真ん中でいちばん太る
    sec = 2.12; t = t_of(sec); n = len(t); e = np.exp(-((t - 1.06) / .4) ** 2); out = np.zeros(n)
    for lo, hi, s in [(80, 170, .7), (160, 330, .45), (280, 620, .3)]: out += noise(n, band(lo, hi)) * np.exp(-((t - 1.06) / s) ** 2) * (1 if hi < 300 else .8)   # 速いほど高い帯が混じる
    return (out + np.tanh(1.5 * np.sin(TAU * np.cumsum(76 + 44 * e) / SR)) * e * .8) * np.minimum(t / .1, 1) * np.minimum((sec - t) / .2, 1)


# 大地と街が元へ戻る技は、長さが変わっても合うように、四つの部品に分ける (並べるのは spells.gd の mend)
def wing():   # 大きな翼の打ち下ろし。腹にくる低い風のひと押しと、羽どうしの擦れる音
    return grit(.85, 45, 210, swell(.85, .17, 1.4), 1.0, 12) + grit(.85, 220, 900, swell(.85, .14, 2), .38, 30) + grit(.85, 1300, 4200, swell(.6, .11, 2.5), .07, 55)


def soft(sec, lo, hi, chord, a):   # 物の当たりがない、やわらかな低い盛り上がり
    t = t_of(sec); return noise(len(t), band(lo, hi, -2)) * a + grit(sec, 140, 480, lambda t: 1 + 0 * t, a * .7, 14) + sum(np.sin(TAU * f * t + 1.3 * p) for p, f in enumerate(chord)) * .2


def mend_rise(): return soft(2.6, 90, 320, (98, 98.7, 147), .5) * hump(int(2.6 * SR), .7)   # 塵が浮く
def mend_flock(): return (soft(3.2, 110, 420, (rng.uniform(104, 122), rng.uniform(150, 170), 219), .45) + rubble(3.2, 26, lambda k: .2, (.8, 1.5))[::-1]) * hump(int(3.2 * SR), .5)   # 集まる。半分ずつ重ねて続ける
def mend_set(): return sink(.5, rng.uniform(98, 132), .75, 11, .8, .018) + knock(.5, 15, .5, rng.uniform(.85, 1.3)) * np.minimum(t_of(.5) / .02, 1) + grit(.5, 150, 520, die(16, .02), .3)   # 塊が一つ、収まる
def toll():   # 折りたたまれた薄い金物が、床に落ちて一度だけ鳴る。板の鳴りは、整数倍に並ばない
    t = t_of(2.4); return sum(a * np.sin(TAU * 1174.7 * k * t + i) * np.exp(-t * d) for i, (k, a, d) in enumerate(((1, 1, 2.2), (1.004, .5, 2.0), (2.32, .5, 4.5), (4.25, .22, 9), (5.6, .1, 16)))) * np.minimum(t / .001, 1) + knock(2.4, 60, .25)
def mend_end(): return sink(2.6, 92, .8, 1.9, .9, .05) + soft(2.6, 80, 300, (98, 98.5, 147), .35) * np.exp(-t_of(2.6) * 1.2) * np.minimum(t_of(2.6) / .08, 1)   # 大地が落ち着く


# 氷河の奥の水晶 (world/grotto.gd)。曲がロ長調なので、倍音も和音もその中の音だけにする
def chime():   # 結晶が一つ鳴る。嬰ハの澄んだ一音。高さは鳴らす側が決める
    t = t_of(3.2); return sum(a * np.sin(TAU * 1108.73 * h * t + p) * np.exp(-t * d) for h, a, d, p in [(1, 1, 1.5, 0), (1.0018, .6, 1.7, 1), (2.001, .34, 2.8, 2), (3.004, .16, 5, 0), (4.01, .07, 9, 1)]) * np.minimum(t / .003, 1) + noise(len(t), band(2600, 6000)) * np.exp(-t * 90) * .22


def chorus():   # 大空洞じゅうの柱が、低い方から順に加わって応える。嬰ヘ・嬰ハ・嬰ト・嬰ニ
    sec = 7.0; t = t_of(sec); out = np.zeros(len(t))
    for i, f in enumerate([369.99, 554.37, 830.61, 1244.51]):
        k = np.maximum(t - .16 * i, 0); e = (1 - np.exp(-k * 7)) * np.exp(-k * (.55 + .12 * i))
        out += e * sum(a * np.sin(TAU * f * h * t + p) for h, a, p in [(1, 1, i), (1.0021, .8, 2 * i), (.9984, .6, 3), (2.001, .16, 1)]) * [1, .8, .62, .5][i]
    return out * np.minimum((sec - t) / .8, 1)


# 静けさから鳴り出すときに許す上がり (dB/秒)。機械の音は 1 秒あまりで入れる。鐘は響きが残るよう、少し速い。水晶は初めからなだらか
GENTLE = {ancient: 24, colony: 18, cyber: 18, future: 18, machine: 18, steam: 18}


# --- 番人の前ぶれ --- 攻めが出る少し前に止まる。息を詰める間を残して、当たりを待たせる
def scrape():   # 石番兵。重い石の板が、引っかかっては滑り、急に止まる
    sec = 1.75; t = t_of(sec); slip = np.cumsum(7 + 9 * t + 2.5 * noise(len(t), band(1, 9))) / SR % 1; catch = slip ** 2.2 * np.minimum((1 - slip) / .06, 1)
    drag = (grit(sec, 320, 2600, lambda t: 1, 1.0, 120) + .5 * grit(sec, 120, 420, lambda t: 1, 1.0)) * (.25 + 1.3 * catch) * np.minimum(t / .05, 1) * (.55 + .45 * t / 1.45) * (t < 1.45)
    i = int(1.45 * SR); drag[i:] += (knock(sec - 1.45, 17, 1.3) + sink(sec - 1.45, 112, .6, 14, .9) + grit(sec - 1.45, 300, 2200, die(30), .8))[:len(t) - i]; return drag

def creak():   # 鋼球兵。大きな鉄の球が、軸の上できしみながら回り、回りきって止まる
    sec = 1.75; n = int(sec * SR); t = t_of(sec); turn = np.cumsum(np.where(t < 1.5, 13 + 30 * (t / 1.5) ** 1.6, 0)) / SR; hit = np.zeros(n); at = np.flatnonzero(np.diff(np.floor(turn)) > 0); hit[at] = rng.uniform(.5, 1, len(at)) * (.5 + .5 * at / n)
    ring = sum(a * np.sin(TAU * f * t_of(.4) * (1 + .05 * t_of(.4)) + f) * np.exp(-t_of(.4) * d) for f, a, d in [(196, 1, 14), (347, .9, 16), (611, .8, 20), (1043, .6, 26), (1710, .35, 34), (2630, .18, 42)])
    x = np.fft.irfft(np.fft.rfft(hit, 2 * n) * np.fft.rfft(ring, 2 * n))[:n]; i = int(1.5 * SR); x[i:] += (ring[:n - i] * 1.2 + knock(sec - 1.5, 15, .8)[:n - i]); return x + .25 * grit(sec, 180, 900, swell(sec, 1.5, 1), 1)

def rime():   # 氷晶兵。氷がきしんで、ひびが走る。高い所から落ちる短い音が、詰まっていく
    sec = 1.75; n = int(sec * SR); x = .45 * grit(sec, 1400, 6000, swell(sec, 1.5, 1.5), 1, 160)
    for k in np.linspace(0, 1, 26) ** .6:
        m = rng.uniform(.08, .2); u = t_of(m); f = rng.uniform(900, 1500); y = np.sin(TAU * (f * u + f * 1.6 * .02 * (1 - np.exp(-u / .02)))) * np.exp(-u * 26) + .8 * noise(len(u), band(1800, 7000)) * np.exp(-u * 90); i = int(k * (n - len(y)) * .88); x[i:i + len(y)] += y * (.35 + .65 * k) * np.minimum(u / .001, 1)
    return x

def strain():   # 大空洞の輪。硝子が張りつめていく。わずかにずれた二つの高さが、うなりを速めながら上ずり、ふっと切れる
    sec = 3.2; t = t_of(sec); up = 2 ** (7 / 12 * (t / sec) ** 2); x = np.zeros(len(t))
    for r, a in [(1, 1), (2.32, .4), (4.25, .22)]:
        for d in (1, 1.004 + .012 * t / sec): x += a * np.sin(TAU * np.cumsum(554.4 * r * d * up) / SR)
    return x * (.12 + .88 * (t / sec) ** 1.3) * np.minimum(t / .03, 1) * np.minimum((sec - t) / .04, 1) + .15 * noise(len(t), band(2500, 7000)) * (t / sec) ** 3 * np.minimum((sec - t) / .04, 1)


def soften(x, up):
    """静かな所からの鳴り出しだけを絞り、なだらかに立ち上げる。鳴りつづけている間は変えない"""
    h = SR // 100; n = len(x) // h
    p = (x[:n * h] ** 2).mean(1).reshape(n, h).mean(1); w = np.roll(np.r_[np.ones(40) / 40, np.zeros(n - 40)], -20)
    e = 10 * np.log10(np.maximum(np.fft.irfft(np.fft.rfft(p) * np.fft.rfft(w), n), 10 ** -5.6))   # 前後 0.4 秒の強さ。-56dB より下は聞こえない
    m = e.copy(); v = e.min()
    for i in range(2 * n): v = min(max(e[i % n], v - 1), v + up / 100); m[i % n] = v   # 二周して、つなぎ目もそろえる
    g = np.minimum(m - e, 0); w = np.hanning(21); g = np.convolve(np.r_[g[-10:], g, g[:10]], w / w.sum(), "valid")
    return x * 10 ** (np.interp(np.arange(len(x)) / h, np.arange(n) + .5, g, period=n) / 20)[:, None]


# --- 書き出し ---
# None は、なくした音の番。詰めると、後ろの音の乱数が変わる
LOOPS = [wind_low, wind_high, leaves, waves, rain, grass, fall_low, fall_high,
    None, None, None, steam, None,   # None: 使わなくなった番。詰めると、後ろの音の乱数が変わる。future、cyber、ancient、colony は式だけ残してあり、番に戻せば作り直せる
    machine, crystal, None, None,
    None, lava, cavern, glow]
STEPS = [step_grass, step_soil, step_stone, step_snow, step_water]
SPELLS = {cast: 3, stab: 6, last_stab: 1, burst: 3, crumble: 2, flurry: 1, fall: 1, impact: 1, pull: 1, collapse: 1, gather: 1, crush: 1, heave: 1, squeeze: 3, rift: 1, shatter: 1, swing: 1, mend_rise: 1, mend_flock: 2, mend_set: 4, mend_end: 1, circle: 1, push: 1, wing: 4, chime: 1, chorus: 1, toll: 1, quake: 1, surge: 1, scrape: 1, creak: 1, rime: 1, strain: 1, drip: 5}   # 技の音と、違う形の数


def tune(name, **keys):
    """Godot の取り込み設定に、繰り返す範囲を書く (初めて作ったときは、一度 Godot に取り込ませてからもう一度)"""
    cfg = HERE / (name + ".import")
    if not cfg.exists(): return
    t = cfg.read_text()
    for k, v in keys.items(): t = re.sub(rf"^((?:edit/)?{k})=.*$", rf"\1={v}", t, flags=re.M)
    cfg.write_text(t)


def loud(x): return pyloudnorm.Meter(SR).integrated_loudness(np.concatenate([x, x]))


for i, f in enumerate(LOOPS + STEPS + list(SPELLS) if __name__ == "__main__" else []):   # songs.py が部品だけを借りるときは、何も作らない
    if f is None or len(sys.argv) > 1 and f.__name__ not in sys.argv[1:]: continue
    rng = np.random.default_rng(100 + i)   # 一つだけ作り直しても、ほかと同じ結果になる
    if f in LOOPS:   # 聞こえる大きさをそろえておき、場面ごとの音量は sound.gd で決める
        x = f(); k = np.arange(len(x)) / SR
        if i > LOOPS.index(fall_high) and f not in (cavern, glow): x *= (np.clip(np.minimum(k - .1, len(x) / SR - .1 - k) / 1.6, 0, 1) ** 2)[:, None]   # 星だけの音は、ひと回りごとに静まる
        x *= 10 ** ((-26 - loud(x)) / 20)
        x = np.tanh(x / .5) * .5   # 飛び抜けた山だけを丸める
        if f in GENTLE: x = soften(x, GENTLE[f])
        if f in (wind_low, fall_low):   # 途切れない低い音は、圧縮のわずかな粗でも、つなぎ目が鳴る。低い音しかないので、粗い目の wav で正確に回す
            q = np.fft.rfft(x, axis=0)[:len(x) // 8 + 1]; y = np.fft.irfft(q, len(x) // 4, axis=0) / 4
            # wav の圧縮 (QOA) は、頭では予測が空から始まってざらつく。ひと塊 (5120 個) の助走を付けて、温まった所へ戻る。
            # 塊の境目や音の終わりでちょうど回ると 1 個だけ跳ねるので、1000 個ずらす (助走は終わりと同じ波なので、どこで回っても同じ)
            sf.write(HERE / f"{f.__name__}.wav", np.concatenate([y[-5120:], y]), SR // 4, subtype="PCM_16"); tune(f"{f.__name__}.wav", loop_mode=2, loop_begin=4120, loop_end=len(y) + 4120); print(f.__name__); continue
        x = np.concatenate([x[-SR:], x, x[:SR // 2]])   # 圧縮は音の端を崩すので、前に 1 秒、後ろに半秒の余白を付け、内側だけを繰り返す (.import の loop_offset と beat_count)
        k = np.arange(-256, 256) / 256   # Godot は回るとき、終わりの続きの 256 個を引かせながら頭に重ねる。頭を同じだけ満ちさせておくと、足して元の波に戻る
        x[SR - 256:SR + 256] *= np.abs(k)[:, None]
        tune(f"{f.__name__}.ogg", loop="true", loop_offset=1.0, bpm=60.0, beat_count=(len(x) - SR // 2) // SR)
        with sf.SoundFile(HERE / f"{f.__name__}.ogg", "w", SR, 2, format="OGG", subtype="VORBIS", compression_level=.97) as o:
            for j in range(0, len(x), SR): o.write(x[j:j + SR])
    elif f in SPELLS:   # いちばん強い 0.2 秒の強さをそろえる。場面ごとの強さは arcana.gd が決める
        rate = 16000; out = []
        for _ in range(SPELLS[f]):
            x = f(); m = 40 if f in (cast, stab) else 200; x[-m:] *= np.linspace(1, 0, m)
            e = np.convolve(x ** 2, np.ones(SR // 5) / (SR // 5), "same").max(); x = np.tanh(x / np.sqrt(e) * .2 / .5) * .5; n = len(x) // 40 * 40; x = x[:n]
            out.append(np.fft.irfft(np.fft.rfft(x)[:n * rate // SR // 2 + 1], n * rate // SR) * rate / SR)
        x = np.concatenate(out); sf.write(HERE / f"spell_{f.__name__}.wav", x, rate, subtype="PCM_16")
        tune(f"spell_{f.__name__}.wav", **{"compress/mode": 0 if SPELLS[f] > 1 else 2})   # 切り分けるものは、圧縮せずに持つ
        print(f"{f.__name__:10} {len(x) / rate:5.1f} 秒  最大 {20 * np.log10(abs(x).max()):6.1f} dB"); continue
    else:
        n = int(SLOT * SR); out = []
        for _ in range(6):
            x = f(); x *= np.minimum((n - np.arange(n)) / (.05 * SR), 1); x -= np.linspace(x[0], 0, n)
            out.append(x / np.sqrt(np.mean(np.sort(x ** 2)[-n // 6:])) * .1)   # 鳴っているあいだの強さをそろえる
        x = np.tanh(np.concatenate(out) / .5) * .5; q = np.fft.rfft(x)[:len(x) * 3 // 8 + 1]   # 足音は圧縮せずに持つので、24kHz に落として軽くする
        x = np.fft.irfft(q, len(x) * 3 // 4) * .75
        sf.write(HERE / f"{f.__name__}.wav", x, SR * 3 // 4, subtype="PCM_16")
    print(f"{f.__name__:10} {len(x) / SR:5.1f} 秒  {loud(x) if x.ndim > 1 else np.nan:6.1f} LUFS  最大 {20 * np.log10(abs(x).max()):6.1f} dB")
