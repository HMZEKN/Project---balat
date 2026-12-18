#!/usr/bin/env python3
"""Project Balat seslerini sıfırdan üretir (numpy ile sentez).

Hiçbir dış kaynak kullanılmaz; çıkan WAV dosyaları projeye aittir (CC0).
Döngü sesleri frekans alanında üretildiği için baştan sona kesintisiz döner
ve WAV içine 'smpl' döngü bilgisi yazılır (Godot bunu otomatik okur).

Kullanım: python3 tools/make_sounds.py   ->  assets/sounds/*.wav
"""
import os
import struct
import numpy as np

SR = 22050
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "sounds")
rng = np.random.default_rng(1453)


def write_wav(name, x, loop=False):
    x = np.asarray(x, dtype=np.float64)
    peak = np.max(np.abs(x)) or 1.0
    x = x / peak * 0.89
    pcm = (x * 32767).astype("<i2").tobytes()
    n = len(x)
    fmt = struct.pack("<HHIIHH", 1, 1, SR, SR * 2, 2, 16)
    chunks = b"fmt " + struct.pack("<I", len(fmt)) + fmt
    chunks += b"data" + struct.pack("<I", len(pcm)) + pcm
    if loop:
        smpl = struct.pack("<9I", 0, 0, int(1e9 / SR), 60, 0, 0, 0, 1, 0)
        smpl += struct.pack("<6I", 0, 0, 0, n - 1, 0, 0)
        chunks += b"smpl" + struct.pack("<I", len(smpl)) + smpl
    data = b"RIFF" + struct.pack("<I", 4 + len(chunks)) + b"WAVE" + chunks
    with open(os.path.join(OUT, name + ".wav"), "wb") as f:
        f.write(data)
    print(f"{name}.wav  {n / SR:.2f} sn{'  (döngü)' if loop else ''}")


def shaped_noise(n, shape):
    """Döngüsel gürültü: spektrumu shape(f) ile biçimlendirilmiş beyaz gürültü."""
    spec = np.fft.rfft(rng.standard_normal(n))
    f = np.fft.rfftfreq(n, 1 / SR)
    f[0] = 1.0
    return np.fft.irfft(spec * shape(f), n)


def band(lo, hi, slope=2.0):
    def s(f):
        return 1.0 / (1.0 + (lo / f) ** (2 * slope)) / (1.0 + (f / hi) ** (2 * slope))
    return s


def periodic_env(n, cycles, depth, seed_phase=0.0, harmonics=3):
    t = np.arange(n) / n
    e = np.ones(n)
    for k in range(1, harmonics + 1):
        e += depth / k * np.sin(2 * np.pi * cycles * k * t + seed_phase * k + rng.uniform(0, 6.28))
    return np.clip(e, 0.05, None)


def lowpass(x, fc):
    spec = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / SR)
    return np.fft.irfft(spec / (1 + (f / fc) ** 4), len(x))


def adsr(n, a, r):
    e = np.ones(n)
    na, nr = int(a * SR), int(r * SR)
    if na:
        e[:na] = np.linspace(0, 1, na)
    if nr:
        e[-nr:] *= np.linspace(1, 0, nr) ** 2
    return e


def wind():
    n = SR * 14
    x = shaped_noise(n, lambda f: band(60, 900, 1.2)(f) / np.sqrt(f))
    whistle = shaped_noise(n, band(700, 1100, 4.0)) * 0.25
    x = x * periodic_env(n, 2, 0.6) + whistle * periodic_env(n, 3, 0.9)
    write_wav("wind_loop", x, loop=True)


def sea():
    n = SR * 12
    wash = shaped_noise(n, band(150, 2500, 1.5))
    t = np.arange(n) / SR
    # dalga vuruşları: 12 sn'de 4 dalga, kayalara/rıhtıma çarpma
    env = np.zeros(n)
    for k in range(4):
        c = k * 3.0 + rng.uniform(0, 0.6)
        d = (t - c) % 12.0
        env += np.exp(-d / 1.1) * (1 - np.exp(-d / 0.15))
    lap = shaped_noise(n, band(300, 1200, 2.0)) * (0.3 + 0.7 * env)
    low = shaped_noise(n, band(40, 200, 1.5)) * 0.6
    write_wav("sea_loop", wash * (0.25 + 0.6 * env) + lap * 0.5 + low, loop=True)


def rain():
    n = SR * 10
    hiss = shaped_noise(n, band(1200, 9000, 1.0))
    body = shaped_noise(n, band(200, 1500, 1.0)) * 0.5
    drops = np.zeros(n)
    for _ in range(1600):
        p = rng.integers(0, n)
        ln = rng.integers(40, 160)
        idx = (p + np.arange(ln)) % n
        drops[idx] += rng.standard_normal(ln) * np.exp(-np.arange(ln) / (ln / 5)) * rng.uniform(0.2, 1.0)
    drops = lowpass(drops, 5000)
    x = hiss + body + drops * 0.8
    write_wav("rain_loop", x * periodic_env(n, 1, 0.1), loop=True)


def city():
    n = SR * 16
    rumble = shaped_noise(n, lambda f: band(25, 260, 1.5)(f) / f)
    traffic = shaped_noise(n, band(120, 700, 1.5)) * periodic_env(n, 3, 0.8) * 0.35
    write_wav("city_loop", rumble + traffic, loop=True)


def night():
    """Gece: uzak şehir uğultusu ve çok hafif cırcır böceği."""
    n = SR * 16
    x = shaped_noise(n, lambda f: band(30, 400, 1.5)(f) / f) * 0.8
    x += shaped_noise(n, band(2500, 5000, 3.0)) * periodic_env(n, 8, 0.9) * 0.05
    write_wav("night_loop", x, loop=True)


def gull(name, calls, base):
    parts = []
    for i in range(calls):
        dur = rng.uniform(0.28, 0.5)
        m = int(dur * SR)
        t = np.arange(m) / SR
        f0 = base * rng.uniform(0.92, 1.08)
        # "kiyaa": hızlı yükselip yavaşça düşen perde
        fr = f0 * (0.75 + 0.45 * np.exp(-((t / dur - 0.18) ** 2) / 0.02)) * (1 + 0.03 * np.sin(2 * np.pi * 28 * t))
        ph = 2 * np.pi * np.cumsum(fr) / SR
        y = np.zeros(m)
        for h, a in [(1, 1.0), (2, 0.7), (3, 0.45), (4, 0.25), (5, 0.12)]:
            y += a * np.sin(h * ph)
        y = np.tanh(y * 1.6)
        y += shaped_noise(m, band(1500, 5000, 1.0)) * 0.08
        y *= adsr(m, 0.02, dur * 0.5)
        parts.append(y)
        parts.append(np.zeros(int(rng.uniform(0.06, 0.16) * SR)))
    write_wav(name, np.concatenate(parts))


def ferry_horn():
    dur = 3.2
    m = int(dur * SR)
    t = np.arange(m) / SR
    y = np.zeros(m)
    for f0 in (98.0, 123.5):  # iki borulu düdük
        vib = 1 + 0.004 * np.sin(2 * np.pi * 5 * t)
        ph = 2 * np.pi * f0 * np.cumsum(vib) / SR
        for h in range(1, 12):
            y += np.sin(h * ph) / h ** 1.1
    y = np.tanh(y * 0.8)
    y = lowpass(y, 1600)
    y *= adsr(m, 0.25, 0.9)
    tail = np.zeros(int(1.2 * SR))
    y = np.concatenate([y, tail])
    # uzaktan yankı
    d = int(0.38 * SR)
    y[d:] += y[:-d] * 0.3
    write_wav("ferry_horn", y)


def steps(prefix, count, kind):
    for i in range(count):
        m = int(0.16 * SR)
        t = np.arange(m) / SR
        if kind == "stone":
            y = shaped_noise(m, band(300, rng.uniform(2500, 4000), 1.0)) * np.exp(-t / 0.025)
            y += np.sin(2 * np.pi * rng.uniform(90, 130) * t) * np.exp(-t / 0.02) * 0.6
            # topuk + taban: iki vuruş
            k = int(rng.uniform(0.025, 0.04) * SR)
            y2 = np.zeros(m)
            y2[k:] = y[: m - k] * 0.5
            y = y + y2
        else:  # ahşap iskele
            y = np.sin(2 * np.pi * rng.uniform(150, 200) * t) * np.exp(-t / 0.05)
            y += np.sin(2 * np.pi * rng.uniform(380, 460) * t) * np.exp(-t / 0.03) * 0.4
            y += shaped_noise(m, band(200, 2000, 1.0)) * np.exp(-t / 0.015) * 0.6
        write_wav(f"{prefix}_{i + 1}", y * rng.uniform(0.8, 1.0))


def tea_clink():
    """İnce belli çay bardağına kaşık değmesi."""
    for i in range(3):
        m = int(0.7 * SR)
        t = np.arange(m) / SR
        y = np.zeros(m)
        base = rng.uniform(2300, 2700)
        for r, a, d in [(1.0, 1.0, 0.18), (1.48, 0.6, 0.12), (2.33, 0.35, 0.08), (3.1, 0.2, 0.05)]:
            y += a * np.sin(2 * np.pi * base * r * t) * np.exp(-t / d)
        # bazen iki kez değsin
        if i != 1:
            k = int(rng.uniform(0.12, 0.2) * SR)
            y[k:] += y[: m - k] * 0.6
        y[: int(0.002 * SR)] *= np.linspace(0, 1, int(0.002 * SR))
        write_wav(f"tea_clink_{i + 1}", y)


def scissors():
    for i in range(2):
        m = int(0.12 * SR)
        t = np.arange(m) / SR
        y = shaped_noise(m, band(3000, 9000, 2.0)) * np.exp(-t / 0.012)
        y += np.sin(2 * np.pi * 4200 * t) * np.exp(-t / 0.02) * 0.3
        write_wav(f"scissors_{i + 1}", y)


def cat_meow():
    for i in range(2):
        dur = rng.uniform(0.55, 0.8)
        m = int(dur * SR)
        t = np.arange(m) / SR
        u = t / dur
        fr = 520 + 380 * np.sin(np.pi * np.clip(u * 1.2, 0, 1)) - 150 * u
        ph = 2 * np.pi * np.cumsum(fr) / SR
        y = np.zeros(m)
        for h, a in [(1, 1.0), (2, 0.6), (3, 0.35), (4, 0.2)]:
            y += a * np.sin(h * ph)
        # "m-iyav": ağız açılıp kapanma (formant benzeri genlik)
        y *= np.sin(np.pi * u) ** 0.7 * (0.6 + 0.4 * np.sin(np.pi * np.clip(u * 1.5, 0, 1)))
        write_wav(f"cat_meow_{i + 1}", y * adsr(m, 0.03, 0.15))


def pigeon_coo():
    m = int(1.4 * SR)
    t = np.arange(m) / SR
    y = np.zeros(m)
    for c in (0.0, 0.45, 0.75):
        u = t - c
        w = (u > 0) & (u < 0.35)
        fr = 330 + 60 * np.sin(np.pi * np.clip(u / 0.35, 0, 1))
        y += w * np.sin(2 * np.pi * np.cumsum(fr) / SR) * np.sin(np.pi * np.clip(u / 0.35, 0, 1)) ** 2
    write_wav("pigeon_coo", lowpass(y, 900))


def wings():
    """Güvercin sürüsü havalanırken kanat çırpışları."""
    m = int(1.6 * SR)
    y = np.zeros(m)
    for _ in range(9):  # birkaç kuş
        start = rng.uniform(0, 0.35)
        rate = rng.uniform(9, 13)
        for k in range(int(rate * 1.1)):
            c = int((start + k / rate) * SR)
            ln = int(0.05 * SR)
            if c + ln >= m:
                break
            burst = shaped_noise(ln, band(250, 2500, 1.0)) * np.sin(np.linspace(0, np.pi, ln)) ** 2
            y[c:c + ln] += burst * (1 - k / (rate * 1.2)) * rng.uniform(0.5, 1.0)
    write_wav("wings_flap", y)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    wind(); sea(); rain(); city(); night()
    gull("gull_1", 3, 1350); gull("gull_2", 2, 1150); gull("gull_3", 4, 1500)
    ferry_horn()
    steps("step_stone", 4, "stone"); steps("step_wood", 3, "wood")
    tea_clink(); scissors(); cat_meow(); pigeon_coo(); wings()
