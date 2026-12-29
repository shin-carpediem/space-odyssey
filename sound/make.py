"""音を作る道具。録音は使わず、すべてここの数式から作る。
使い方: uv run --with numpy --with soundfile --with pyloudnorm python sound/make.py [名前 ...]
繰り返す音 (<名前>.ogg、低い音だけの cabin と wind_low は .wav) は、ひと回りでちょうど元に戻る波だけを足し合わせるので、つなぎ目がない。
足音 (step_<地面>.wav) は、違う足音を 6 つ、等間隔に並べたもの。sound.gd が切り分けて使う。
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


def grains(sec, rate, lo, hi, size, power=None, spread=.9):
    """細かい粒の集まり。power は粒の濃さの移り変わり"""
    n = int(sec * SR); out = np.zeros((n, 2)); src = noise(n, band(lo, hi))
    for _ in range(int(sec * rate)):
        at = rng.integers(n)
        if power is not None and rng.random() > power[at]: continue
        m = int(rng.uniform(*size) * SR); j = rng.integers(n - m)
        put(out, at, src[j:j + m] * hump(m, .15) * rng.lognormal(-.5, .6), rng.uniform(-spread, spread))
    return out


# --- 地球と、ほかの星にも共通の音 ---
def wind_low():
    n = 17 * SR
    return wide(n, band(110, 420, -3)) * sway(n, .35, .45)[:, None]


def wind_high():   # 高い所や嵐の風。鳴る高さの違う帯が、入れ替わり強まる
    n = 13 * SR
    return sum(wide(n, band(c * .8, c * 1.25)) * (sway(n, .5) ** 2)[:, None] * a for c, a in [(420, 1), (760, .7), (1300, .45), (2300, .25)])


def leaves():
    n = 14 * SR; p = sway(n, .5, .1) ** 1.5
    return grains(14, 1500, 1800, 6500, (.006, .035), p) + wide(n, band(1500, 5000, -3), .9) * (p * .25)[:, None]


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


def insects():   # 草むらの虫。一匹ごとに高さも間も違い、遠いものほど小さい
    n = 19 * SR; out = np.zeros((n, 2))
    for _ in range(9):
        f = rng.uniform(3300, 4700); gap = rng.uniform(.55, 1.5); far = rng.uniform(.15, 1) ** 1.5; p = rng.uniform(-1, 1)
        at = rng.uniform(0, 19); beats = rng.integers(3, 6); left = rng.integers(5, 11)
        for _ in range(int(19 / gap)):
            if left > 0:   # 幾度か鳴いては、しばらく黙る
                for b in range(beats):
                    t = t_of(.032)
                    put(out, (at + b * .042) * SR, np.sin(TAU * f * t + .6 * np.sin(TAU * 60 * t)) * hump(len(t), .4) * far * (.6 + .4 * b / beats), p)
            elif left < -4: left = rng.integers(5, 11)
            left -= 1; at += gap * rng.uniform(.93, 1.07)
    return out


def cabin():   # 船の中。外は聞こえず、低い唸りと、空気の巡る音だけ
    n = 16 * SR; t = np.arange(n) / SR
    hum = sum(a * np.sin(TAU * round(f * 16) / 16 * t + p) for f, a, p in [(61, .8, 0), (61.25, .5, 1), (92, .5, 2), (122.5, .45, 0), (183.8, .2, 1)])
    return wide(n, band(70, 260, -4), .5) + pan(hum, 0) * .45 + wide(n, band(300, 800, -4), .8) * .12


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


def terra(): return endless(15, False, 22, 90, 6)   # 降りつづける風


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


def candy():   # 水飴の泡。はじけた音が巻き戻って、泡へ吸い込まれていく
    n = 15 * SR; out = np.zeros((n, 2))
    for _ in range(26):
        t = t_of(rng.uniform(.35, .9)); s = t[-1]; f = rng.uniform(170, 420)
        x = np.sin(TAU * f * (t + .5 * t * t / s)) * np.exp(-t * 6 / s) * np.minimum(t / .02, 1)
        put(out, rng.integers(n), x[::-1] * np.minimum((s - t) / .03, 1) * rng.uniform(.4, 1), rng.uniform(-.8, .8))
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


def desert():   # 広さの変わる見えない筒を、風が抜ける
    n = 14 * SR; i = np.arange(n); src = wide(n, band(250, 2600, -4), .7); d = SR / (190 + 110 * np.sin(TAU * i / n) + 45 * np.sin(TAU * 3 * i / n)); out = src.copy()
    for k in range(1, 9): out += src[np.round(i - k * d).astype(int) % n] * .84 ** k
    return out * sway(n, .3, .3)[:, None]


def ice():   # 氷の板を渡る響き。地球の氷とは逆に、低い音から先に届いて跳ね上がる
    n = 16 * SR; out = np.zeros((n, 2))
    for _ in range(11):
        s = rng.uniform(.5, 1.1); t = t_of(s); top = rng.uniform(900, 1900); a = rng.uniform(.3, 1)
        ph = TAU * (120 * t + top * s * (t / s) ** 4 / 4); at = rng.integers(n); p = rng.uniform(-.8, .8)
        for e in range(4): put(out, at + e * .27 * SR, np.sin(ph) * hump(len(t), .45) * a * .45 ** e, p * (-1) ** e)
    return out


def lava():   # 吸うばかりで、吐かない息
    n = 19 * SR; e = np.zeros(n)
    for at, s, a in [(0, 5.2, 1), (6.1, 4.3, .7), (11.2, 6.0, .9)]:
        m = int(s * SR); e[(int(at * SR) + np.arange(m)) % n] += hump(m, .88) ** 1.5 * a
    return wide(n, band(90, 350, -3)) * e[:, None] + wide(n, band(400, 1100, -5), .9) * (.5 * e ** 2)[:, None]


def barren():   # 空気のない岩の星。二つの響きのうなりが、速まりも緩みもせず裏返る
    n = 18 * SR; t = np.arange(n) / SR; w = 14 * np.sin(TAU * t / 18)
    return sum(pan(np.sin(TAU * round(f * 18) / 18 * t + s * w), s * .7) * a for f, a in [(88, 1), (133, .5), (177, .25)] for s in (-1, 1))


def exotic():   # 一滴が、昇る音と降りる音に分かれて落ちる
    n = 15 * SR; out = np.zeros((n, 2))
    for _ in range(20):
        t = t_of(.8); f = rng.uniform(420, 900); at = rng.integers(n); a = rng.uniform(.3, 1)
        for s in (-1, 1): put(out, at, np.sin(TAU * f * (t + s * .3 * t * t)) * np.exp(-t * 5) * np.minimum(t / .03, 1) * np.minimum((.8 - t) / .2, 1) * a, s * .8)
    return out


# --- 足音 --- それぞれ違う 6 歩。かかとが着き、少し遅れてつま先が着く
SLOT = .32


def thud(f, decay, a):
    t = t_of(SLOT); f *= rng.uniform(.9, 1.1)
    return a * np.sin(TAU * f * t * (1 - .8 * t)) * np.exp(-t * decay) * np.minimum(t / .004, 1)


def bits(count, lo, hi, size, start, spread, a):
    """砂粒や草の、細かく擦れる音"""
    n = int(SLOT * SR); out = np.zeros(n); src = noise(n, band(lo, hi))
    for _ in range(count):
        m = int(rng.uniform(*size) * SR); at = int(np.clip(start + abs(rng.normal(0, spread)), 0, SLOT - .06) * SR); j = rng.integers(n - m)
        out[at:at + m] += src[j:j + m] * hump(m, .2) * rng.lognormal(-.4, .5) * a
    return out


def step_grass(): return thud(95, 45, .5) + bits(26, 1300, 5000, (.012, .04), .004, .06, .16) + bits(10, 1500, 5500, (.01, .03), .1, .04, .1)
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


# 静けさから鳴り出すときに許す上がり (dB/秒)。機械の音は 1 秒あまりで入れる。鐘は響きが残るよう、泡は元の膨らむ形が残るよう、少し速い。水晶は初めからなだらか
GENTLE = {ancient: 24, candy: 30, colony: 18, cyber: 18, future: 18, machine: 18, steam: 18}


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
LOOPS = [wind_low, wind_high, leaves, waves, rain, insects, cabin, future, terra, cyber, ancient, steam, candy, machine, crystal, colony, desert, ice, lava, barren, exotic]
STEPS = [step_grass, step_soil, step_stone, step_snow, step_water]


def tune(name, **keys):
    """Godot の取り込み設定に、繰り返す範囲を書く (初めて作ったときは、一度 Godot に取り込ませてからもう一度)"""
    cfg = HERE / (name + ".import")
    if not cfg.exists(): return
    t = cfg.read_text()
    for k, v in keys.items(): t = re.sub(rf"^((?:edit/)?{k})=.*$", rf"\1={v}", t, flags=re.M)
    cfg.write_text(t)


def loud(x): return pyloudnorm.Meter(SR).integrated_loudness(np.concatenate([x, x]))


for i, f in enumerate(LOOPS + STEPS):
    if len(sys.argv) > 1 and f.__name__ not in sys.argv[1:]: continue
    rng = np.random.default_rng(100 + i)   # 一つだけ作り直しても、ほかと同じ結果になる
    if f in LOOPS:   # 聞こえる大きさをそろえておき、場面ごとの音量は sound.gd で決める
        x = f(); k = np.arange(len(x)) / SR
        if i > LOOPS.index(cabin): x *= (np.clip(np.minimum(k - .1, len(x) / SR - .1 - k) / 1.6, 0, 1) ** 2)[:, None]   # 星だけの音は、ひと回りごとに静まる
        x *= 10 ** ((-26 - loud(x)) / 20)
        x = np.tanh(x / .5) * .5   # 飛び抜けた山だけを丸める
        if f in GENTLE: x = soften(x, GENTLE[f])
        if f in (cabin, wind_low):   # 途切れない低い音は、圧縮のわずかな粗でも、つなぎ目が鳴る。低い音しかないので、粗い目の wav で正確に回す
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
    else:
        n = int(SLOT * SR); out = []
        for _ in range(6):
            x = f(); x *= np.minimum((n - np.arange(n)) / (.05 * SR), 1); x -= np.linspace(x[0], 0, n)
            out.append(x / np.sqrt(np.mean(np.sort(x ** 2)[-n // 6:])) * .1)   # 鳴っているあいだの強さをそろえる
        x = np.tanh(np.concatenate(out) / .5) * .5; q = np.fft.rfft(x)[:len(x) * 3 // 8 + 1]   # 足音は圧縮せずに持つので、24kHz に落として軽くする
        x = np.fft.irfft(q, len(x) * 3 // 4) * .75
        sf.write(HERE / f"{f.__name__}.wav", x, SR * 3 // 4, subtype="PCM_16")
    print(f"{f.__name__:10} {len(x) / SR:5.1f} 秒  {loud(x) if x.ndim > 1 else np.nan:6.1f} LUFS  最大 {20 * np.log10(abs(x).max()):6.1f} dB")
