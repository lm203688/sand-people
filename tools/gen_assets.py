#!/usr/bin/env python3
"""Deterministic icon + audio generator for Hidden Ones: Sand People."""
import math
import os
import struct
import wave

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ASSETS = os.path.join(ROOT, "assets")
AUDIO = os.path.join(ASSETS, "audio")
os.makedirs(AUDIO, exist_ok=True)


def make_icon():
    S = 1024
    yy, xx = np.mgrid[0:S, 0:S]
    t = yy / float(S)
    arr = np.zeros((S, S, 3), dtype=np.float32)
    arr[:, :, 0] = 10 + 52 * t
    arr[:, :, 1] = 8 + 30 * t
    arr[:, :, 2] = 13 + 22 * t

    def glow(cx, cy, radius, color, strength):
        d = np.sqrt((xx - cx) ** 2 + (yy - cy) ** 2)
        a = np.clip(1.0 - d / radius, 0, 1) ** 2 * strength
        for i in range(3):
            arr[:, :, i] += (color[i] - arr[:, :, i]) * a

    glow(512, 330, 620, (196, 150, 86), 0.62)
    glow(512, 318, 290, (244, 206, 140), 0.52)
    img = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGB").convert("RGBA")
    d = ImageDraw.Draw(img, "RGBA")

    # dust stars
    rng = np.random.default_rng(42)
    for _ in range(120):
        x = int(rng.integers(20, S - 20))
        y = int(rng.integers(20, 380))
        r = int(rng.integers(1, 4))
        d.ellipse([x - r, y - r, x + r, y + r], fill=(245, 226, 186, int(rng.integers(60, 160))))

    # pale storm moon
    d.ellipse([512 - 150, 318 - 150, 512 + 150, 318 + 150], fill=(244, 220, 172, 235))
    d.ellipse([512 - 112, 318 - 112, 512 + 112, 318 + 112], fill=(250, 234, 196, 210))
    d.ellipse([512 - 140, 318 - 120, 512 + 80, 318 + 150], fill=(230, 196, 142, 60))

    # dunes layers
    for i, (base, amp, col) in enumerate([(700, 62, (72, 46, 26, 255)), (770, 88, (42, 27, 16, 255)), (850, 96, (24, 15, 9, 255))]):
        pts = [(0, S)]
        for x in range(0, S + 1, 16):
            y = base - math.sin(x * 0.0065 + i * 2.1) * amp - math.sin(x * 0.017 + i) * 18
            pts.append((x, y))
        pts.append((S, S))
        d.polygon(pts, fill=col)
        d.line(pts[1:-1], fill=(214, 164, 96, 70), width=5)

    # distant beacon on the right dune
    bx, by = 792, 640
    d.line([(bx, by), (bx, by - 120)], fill=(120, 230, 214, 230), width=8)
    d.ellipse([bx - 20, by - 148, bx + 20, by - 108], fill=(126, 236, 220, 240))
    d.ellipse([bx - 58, by - 186, bx + 58, by - 70], outline=(126, 236, 220, 70), width=4)

    # two tall sand people: hollow silhouettes with cyan rim
    def sandman(cx, base, h, w):
        body = [
            (cx - w, base), (cx - w * 0.56, base - h * 0.55),
            (cx - w * 0.36, base - h * 0.86), (cx - w * 0.18, base - h * 0.92),
            (cx + w * 0.18, base - h * 0.92), (cx + w * 0.36, base - h * 0.86),
            (cx + w * 0.56, base - h * 0.55), (cx + w, base),
        ]
        d.polygon(body, fill=(10, 7, 5, 255))
        d.line(body + [body[0]], fill=(136, 230, 224, 200), width=6)
        # head
        hy = base - h * 1.05
        hr = w * 0.34
        d.ellipse([cx - hr, hy - hr * 1.15, cx + hr, hy + hr * 1.15], fill=(10, 7, 5, 255))
        d.ellipse([cx - hr, hy - hr * 1.15, cx + hr, hy + hr * 1.15], outline=(136, 230, 224, 200), width=6)
        # hollow chest void
        vy = base - h * 0.58
        vr = w * 0.30
        d.ellipse([cx - vr, vy - vr * 1.25, cx + vr, vy + vr * 1.25], fill=(0, 0, 0, 255))
        d.ellipse([cx - vr, vy - vr * 1.25, cx + vr, vy + vr * 1.25], outline=(120, 210, 208, 150), width=4)

    sandman(300, 800, 380, 78)
    sandman(560, 845, 430, 88)

    # lone surveyor in foreground
    px, py = 430, 930
    d.ellipse([px - 70, py - 8, px + 90, py + 22], fill=(0, 0, 0, 110))
    d.polygon([(px - 32, py), (px - 22, py - 84), (px + 20, py - 84), (px + 34, py)], fill=(242, 224, 192, 255))
    d.ellipse([px - 18, py - 126, px + 18, py - 90], fill=(242, 224, 192, 255))
    d.rectangle([px - 18, py - 112, px + 18, py - 104], fill=(20, 14, 10, 255))
    # lantern
    d.ellipse([px - 70, py - 116, px - 34, py - 82], fill=(255, 204, 110, 220))
    d.ellipse([px - 86, py - 132, px - 18, py - 66], fill=(255, 198, 100, 50))

    # wind streaks
    for i in range(26):
        x0 = int(rng.integers(-40, S))
        y0 = int(rng.integers(420, 930))
        ln = int(rng.integers(40, 150))
        d.line([(x0, y0), (x0 + ln, y0 - 8)], fill=(240, 204, 150, 32), width=4)

    # vignette
    vig = Image.new("L", (S, S), 0)
    vd = ImageDraw.Draw(vig)
    vd.ellipse([-260, -260, S + 260, S + 260], fill=255)
    vig = vig.filter(ImageFilter.GaussianBlur(120))
    black = Image.new("RGBA", (S, S), (4, 3, 2, 255))
    img = Image.composite(img, black, vig)
    img.convert("RGB").save(os.path.join(ASSETS, "icon.png"))
    img.convert("RGB").resize((512, 512), Image.LANCZOS).save(os.path.join(ASSETS, "icon_512.png"))
    print("icon written")


SR = 22050


def mix(*arrs):
    n = max(len(a) for a in arrs)
    out = np.zeros(n)
    for a in arrs:
        out[:len(a)] += a
    return out


def save_wav(name, samples):
    samples = np.clip(samples, -1.0, 1.0)
    data = (samples * 32767.0).astype(np.int16)
    path = os.path.join(AUDIO, name)
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())
    print("wav", name, len(data) / SR)


def tone(freq, dur, amp=0.5, decay=6.0, slide=0.0):
    t = np.arange(int(SR * dur)) / SR
    f = freq + slide * t
    phase = 2 * np.pi * np.cumsum(f) / SR
    return amp * np.sin(phase) * np.exp(-decay * t)


def noise_burst(dur, amp=0.4, decay=10.0, seed=1, lp=0.2):
    rng = np.random.default_rng(seed)
    n = int(SR * dur)
    raw = rng.normal(0, 1, n)
    out = np.zeros(n)
    acc = 0.0
    for i in range(n):
        acc += lp * (raw[i] - acc)
        out[i] = acc
    t = np.arange(n) / SR
    return amp * out * np.exp(-decay * t)


def make_audio():
    # Wind loop: 8 seconds, seamless by crossfading tail.
    dur = 8.0
    n = int(SR * dur)
    rng = np.random.default_rng(7)
    raw = rng.normal(0, 1, n + SR)
    lp1 = np.convolve(raw, np.ones(180) / 180, mode="valid")[:n]
    lp2 = np.convolve(raw, np.ones(600) / 600, mode="valid")[:n]
    t = np.arange(n) / SR
    gust = 0.55 + 0.25 * np.sin(2 * np.pi * t / 8.0) + 0.14 * np.sin(2 * np.pi * t * 3.0 / 8.0)
    wind = (lp1 * 1.6 + lp2 * 2.4) * gust
    # make loop seamless: crossfade last 0.4s with first 0.4s
    xf = int(SR * 0.4)
    fade = np.linspace(0, 1, xf)
    wind[:xf] = wind[:xf] * fade + wind[-xf:] * (1 - fade)
    wind = wind[:-xf]
    wind = wind / max(1e-6, np.max(np.abs(wind))) * 0.62
    save_wav("wind_loop.wav", wind)

    # Heartbeat loop: 1.2s double thump.
    n = int(SR * 1.2)
    heart = np.zeros(n)
    for offset, amp in [(0.0, 0.85), (0.24, 0.62)]:
        seg = tone(58, 0.22, amp, decay=14.0, slide=-40.0)
        i0 = int(SR * offset)
        heart[i0:i0 + len(seg)] += seg[: n - i0]
    save_wav("heart_loop.wav", heart)

    # UI click
    save_wav("click.wav", tone(620, 0.06, 0.35, 30))
    # pickup / core sparkling
    c = tone(880, 0.25, 0.45, 9) + tone(1320, 0.25, 0.22, 11)
    save_wav("pickup.wav", c)
    save_wav("core.wav", tone(760, 0.4, 0.5, 7, 420) + tone(1140, 0.4, 0.25, 8))
    # salt hiss
    save_wav("salt.wav", mix(noise_burst(0.5, 0.38, 5.0, 3, 0.6), tone(140, 0.3, 0.18, 8)))
    save_wav("salt_pickup.wav", tone(520, 0.18, 0.4, 12) + tone(700, 0.18, 0.2, 14))
    # lamp relay click
    save_wav("lamp.wav", mix(tone(340, 0.08, 0.4, 24), noise_burst(0.05, 0.2, 30, 4, 0.9)))
    # visor sweep
    t = np.arange(int(SR * 0.3)) / SR
    sweep = 0.32 * np.sin(2 * np.pi * (300 + 900 * t) * t) * np.exp(-5 * t)
    save_wav("visor.wav", sweep)
    # detection ping: rising alert
    t = np.arange(int(SR * 0.55)) / SR
    det = 0.48 * np.sin(2 * np.pi * (420 + 520 * t) * t) * np.exp(-2.5 * t)
    det += 0.2 * np.sin(2 * np.pi * (840 + 1040 * t) * t) * np.exp(-4.0 * t)
    save_wav("detect.wav", det)
    # caught: low rag + sand burst
    low = tone(90, 0.8, 0.7, 2.8, -45)
    save_wav("caught.wav", mix(low, noise_burst(0.8, 0.5, 3.0, 11, 0.12)))
    # clear chime
    ch = np.zeros(int(SR * 1.0))
    for i, f in enumerate([523.25, 659.25, 783.99]):
        seg = tone(f, 0.5, 0.34, 4.5)
        i0 = int(SR * 0.12 * i)
        ch[i0:i0 + len(seg)] += seg[: len(ch) - i0]
    save_wav("clear.wav", ch)
    save_wav("water.wav", tone(360, 0.22, 0.4, 10, 180))
    save_wav("battery.wav", mix(tone(700, 0.18, 0.34, 14, -220), tone(1040, 0.14, 0.2, 18)))
    save_wav("no_power.wav", noise_burst(0.14, 0.35, 20, 8, 0.5))
    save_wav("no_salt.wav", noise_burst(0.16, 0.3, 16, 9, 0.3))


if __name__ == "__main__":
    make_icon()
    make_audio()
    print("ASSETS DONE")