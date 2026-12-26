#!/usr/bin/env python3
"""Synthesizes every sound and music loop for The Last Doodle.

Everything is generated from scratch with numpy (no samples), so the audio is
original and license-free. Re-run after tweaking a sound:

    python3 tools/make_audio.py

Writes assets/audio/sfx/*.wav and assets/audio/music/*.ogg (needs ffmpeg).
"""
import os
import subprocess
import wave

import numpy as np

SR = 22050
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "audio")
rng = np.random.default_rng(7)


# --- building blocks ---------------------------------------------------------

def t_of(dur):
    return np.arange(int(dur * SR)) / SR


def noise(dur):
    return rng.uniform(-1, 1, int(dur * SR))


def lowpass(x, cutoff):
    """One-pole low-pass; cutoff may be a number or an array (sweeps)."""
    cut = np.broadcast_to(np.asarray(cutoff, dtype=float), x.shape)
    a = 1.0 - np.exp(-2 * np.pi * cut / SR)
    y = np.empty_like(x)
    acc = 0.0
    for i in range(len(x)):
        acc += a[i] * (x[i] - acc)
        y[i] = acc
    return y


def highpass(x, cutoff):
    return x - lowpass(x, cutoff)


def env(n, attack, release, curve=3.0):
    """Attack then exponential-ish decay over n samples."""
    e = np.ones(n)
    a = max(1, int(attack * SR))
    e[:a] = np.linspace(0, 1, a)
    r = np.linspace(1, 0, n - a) ** curve
    e[a:] = r
    return e


def tone(freq, dur, shape="sine"):
    t = t_of(dur)
    f = np.broadcast_to(np.asarray(freq, dtype=float), t.shape)
    phase = 2 * np.pi * np.cumsum(f) / SR
    if shape == "tri":
        return 2 / np.pi * np.arcsin(np.sin(phase))
    if shape == "square":
        return np.sign(np.sin(phase)) * 0.6
    return np.sin(phase)


def pluck(freq, dur, bright=0.5, decay=0.996):
    """Karplus-Strong plucked string (a soft guitar / ukulele)."""
    n = int(dur * SR)
    period = max(2, int(SR / freq))
    buf = rng.uniform(-1, 1, period) * 0.8
    buf = lowpass(buf, 1500 + 5000 * bright)
    out = np.zeros(n)
    for i in range(n):
        j = i % period
        out[i] = buf[j]
        buf[j] = decay * 0.5 * (buf[j] + buf[(j + 1) % period])
    return out


def norm(x, peak=0.9):
    m = np.max(np.abs(x))
    return x if m == 0 else x / m * peak


def fade(x, ms=6):
    n = min(len(x) // 2, int(ms / 1000 * SR))
    x = x.copy()
    x[:n] *= np.linspace(0, 1, n)
    x[-n:] *= np.linspace(1, 0, n)
    return x


def write_wav(path, x):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    data = (np.clip(x, -1, 1) * 32767).astype(np.int16)
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())


def sfx(name, x, peak=0.85):
    write_wav(os.path.join(ROOT, "sfx", name + ".wav"), fade(norm(x, peak)))


# --- sound effects -----------------------------------------------------------

def make_sfx():
    # Sword: a quick pencil-scratch whoosh, filter sweeping up then down.
    d = 0.2
    n = noise(d)
    sweep = 800 + 4000 * np.sin(np.linspace(0, np.pi, len(n)))
    sfx("sword", highpass(lowpass(n, sweep), 300) * env(len(n), 0.02, 0.18, 1.5), 0.6)

    # Bow: a paper "thwip": string twang dropping in pitch plus a tiny noise flick.
    d = 0.18
    tw = tone(np.linspace(520, 180, int(d * SR)), d, "tri") * env(int(d * SR), 0.002, d, 4)
    fl = highpass(noise(d), 2000) * env(int(d * SR), 0.001, 0.05, 6) * 0.5
    sfx("bow", tw + fl, 0.55)

    # Quill: a nib flick and three tiny wet droplet blips.
    d = 0.22
    out = highpass(noise(d), 2500) * env(int(d * SR), 0.001, 0.04, 6) * 0.6
    for k, f in enumerate([1400, 1650, 1250]):
        dd = 0.06
        b = tone(np.linspace(f, f * 1.6, int(dd * SR)), dd) * env(int(dd * SR), 0.002, dd, 3)
        s = int((0.03 + k * 0.04) * SR)
        out[s:s + len(b)] += b * 0.5
    sfx("quill", out, 0.5)

    # Staff: a soft bubbly "bloop" rising.
    d = 0.25
    sfx("staff", tone(np.linspace(220, 520, int(d * SR)) + 30 * np.sin(t_of(d) * 60), d) * env(int(d * SR), 0.01, d, 2.5), 0.5)

    # Orb burst: wet ink splash (low-passed noise) with a soft thump.
    d = 0.35
    sp = lowpass(noise(d), np.linspace(3000, 400, int(d * SR))) * env(int(d * SR), 0.003, d, 2.5)
    th = tone(np.linspace(120, 50, int(d * SR)), d) * env(int(d * SR), 0.002, 0.2, 3)
    sfx("blast", sp + th * 0.8, 0.7)

    # Hit: a short pencil tap.
    d = 0.07
    sfx("hit", lowpass(noise(d), 2500) * env(int(d * SR), 0.001, d, 5) + tone(300, d) * env(int(d * SR), 0.001, d, 6) * 0.4, 0.45)

    # Scribble defeated: a little ink "splat" pop.
    d = 0.18
    sp = lowpass(noise(d), np.linspace(4000, 600, int(d * SR))) * env(int(d * SR), 0.002, d, 3)
    pop = tone(np.linspace(700, 250, int(d * SR)), d) * env(int(d * SR), 0.001, 0.08, 4)
    sfx("splat", sp + pop * 0.6, 0.55)

    # Doodle hurt: a dull paper thud.
    d = 0.16
    sfx("hurt", lowpass(noise(d), 500) * env(int(d * SR), 0.002, d, 3) + tone(np.linspace(140, 70, int(d * SR)), d) * env(int(d * SR), 0.002, d, 3), 0.6)

    # Ink blot thrown by a Blotter.
    d = 0.14
    sfx("blot", tone(np.linspace(380, 260, int(d * SR)), d) * env(int(d * SR), 0.005, d, 2) + lowpass(noise(d), 900) * env(int(d * SR), 0.005, d, 3) * 0.4, 0.4)

    # Line cleared: three plucked notes going up (C E G).
    out = np.zeros(int(0.9 * SR))
    for k, f in enumerate([523.25, 659.25, 783.99]):
        p = pluck(f, 0.6, 0.7, 0.993)
        s = int(k * 0.11 * SR)
        out[s:s + len(p)] += p
    sfx("line_clear", out, 0.6)

    # Eraser Spawn coming: two low ominous plucks and a rumble.
    out = np.zeros(int(1.6 * SR))
    for k, f in enumerate([110.0, 103.83]):
        p = pluck(f, 1.0, 0.3, 0.998)
        s = int(k * 0.45 * SR)
        out[s:s + len(p)] += p
    out += lowpass(noise(1.6), 120) * env(len(out), 0.3, 1.3, 1.5) * 1.5
    sfx("boss", out, 0.8)

    # Boss beaten: a bright little fanfare.
    out = np.zeros(int(1.3 * SR))
    for k, f in enumerate([523.25, 659.25, 783.99, 1046.5]):
        p = pluck(f, 0.8, 0.8, 0.994)
        s = int(k * 0.12 * SR)
        out[s:s + len(p)] += p
    sfx("boss_beaten", out, 0.65)

    # New Page: a rising, hopeful pluck arpeggio over a soft paper swoosh.
    out = np.zeros(int(2.0 * SR))
    for k, f in enumerate([261.63, 329.63, 392.0, 523.25, 659.25, 783.99]):
        p = pluck(f, 1.1, 0.55, 0.9975) * (0.8 + 0.05 * k)
        s = int(k * 0.11 * SR)
        out[s:s + len(p)] += p
    sw = highpass(lowpass(noise(0.6), 3000), 400) * env(int(0.6 * SR), 0.25, 0.35, 2.0) * 0.35
    out[:len(sw)] += sw
    sfx("new_page", out, 0.6)

    # Field Guide entry: a short two-note "ding-ding" chime.
    out = np.zeros(int(0.9 * SR))
    for k, f in enumerate([1046.5, 1568.0]):
        d = 0.75
        c = (tone(f, d) + tone(f * 2.76, d) * 0.25) * env(int(d * SR), 0.003, d, 4.5)
        s = int(k * 0.12 * SR)
        out[s:s + len(c)] += c
    sfx("discover", out, 0.45)

    # Eraser rubbing: rubbery squeaks back and forth (loops while rubbing).
    d = 1.6
    t = t_of(d)
    rub = np.abs(np.sin(t * 2 * np.pi * 4.5))
    squeak = tone(900 + 250 * np.sin(t * 2 * np.pi * 4.5), d, "tri") * 0.25
    gr = lowpass(noise(d), 1800) * 0.8
    sfx("erase", (squeak + gr) * rub * env(len(t), 0.05, d, 0.6), 0.55)

    # Pen redrawing the Doodle: scratchy nib strokes.
    d = 2.5
    t = t_of(d)
    strokes = (np.sin(t * 2 * np.pi * 2.6) > -0.2).astype(float)
    strokes = lowpass(strokes, 30)
    sc = highpass(lowpass(noise(d), 5000), 1500)
    sfx("pen", sc * strokes * env(len(t), 0.05, d, 0.4), 0.35)

    # Page turn: a papery swish.
    d = 0.6
    n = noise(d)
    sw = lowpass(highpass(n, 400), 1000 + 5000 * np.sin(np.linspace(0, np.pi, len(n))) ** 2)
    sfx("page", sw * env(len(n), 0.15, 0.45, 1.5), 0.6)

    # Buying: a pencil-sharpener crank (a run of little clicks).
    out = np.zeros(int(0.45 * SR))
    for k in range(9):
        c = highpass(noise(0.02), 1500) * env(int(0.02 * SR), 0.001, 0.02, 4)
        s = int(k * 0.045 * SR)
        out[s:s + len(c)] += c * (0.6 + 0.4 * (k % 2))
    sfx("buy", out, 0.5)

    # Upgrade: a highlighter squeak sliding up.
    d = 0.3
    sfx("upgrade", tone(np.linspace(900, 1700, int(d * SR)), d, "tri") * env(int(d * SR), 0.01, d, 1.5) * (0.7 + 0.3 * np.sin(t_of(d) * 90)), 0.4)

    # Loot / weapon drop: a sparkly two-note ding.
    out = np.zeros(int(0.7 * SR))
    for k, f in enumerate([1318.5, 1760.0]):
        p = tone(f, 0.5) * env(int(0.5 * SR), 0.002, 0.5, 3)
        s = int(k * 0.08 * SR)
        out[s:s + len(p)] += p
    sfx("loot", out, 0.4)

    # Shield block: a bright little "tink".
    d = 0.2
    tk = tone(1900, d) * env(int(d * SR), 0.001, d, 5) + tone(2870, d) * env(int(d * SR), 0.001, d, 7) * 0.5
    sfx("block", tk + highpass(noise(d), 3000) * env(int(d * SR), 0.001, 0.03, 6) * 0.3, 0.45)

    # Duelist winding up: a metallic scrape rising in pitch.
    d = 0.6
    sc = highpass(lowpass(noise(d), np.linspace(1500, 6000, int(d * SR))), 900)
    ring_ = tone(np.linspace(500, 900, int(d * SR)), d, "tri") * 0.25
    sfx("windup", (sc + ring_) * env(int(d * SR), 0.3, 0.3, 1.2), 0.45)

    # Bow Scribble drawing its bow: a creaky wooden stretch.
    d = 0.7
    n = int(d * SR)
    t = np.arange(n) / SR
    pulses = (np.sin(2 * np.pi * np.cumsum(np.linspace(18, 34, n)) / SR) > 0.6).astype(float)
    creak = highpass(lowpass(noise(d), 1800), 700) * pulses + tone(np.linspace(180, 260, n), d, "saw") * 0.15
    sfx("bowdraw", creak * env(n, 0.2, 0.45, 1.5), 0.4)

    # UI tap: a soft paper tap.
    d = 0.05
    sfx("tap", lowpass(noise(d), 1800) * env(int(d * SR), 0.001, d, 5), 0.35)


# --- story pages, rewards and Margin Notes -----------------------------------

def make_sfx_extra():
    """Sounds for the comic pages, the daily chest, welcome-back, ads and Margin Notes.
    Own random seed, so adding them doesn't change any sound or loop above."""
    global rng
    rng = np.random.default_rng(11)

    def at(out, x, sec=0.0, gain=1.0):
        s = int(sec * SR)
        out[s:s + len(x)] += x[:len(out) - s] * gain

    # Comic panel sliding in: a quick paper whoosh, brighter and shorter than a page turn.
    d = 0.32
    n = noise(d)
    sw = lowpass(highpass(n, 600), 1500 + 4500 * np.sin(np.linspace(0, np.pi, len(n))) ** 1.5)
    sfx("panel", sw * env(len(n), 0.12, 0.2, 1.8), 0.5)

    # GLUB!: two wobbly bubbles sinking into ink.
    out = np.zeros(int(0.45 * SR))
    for k, (f0, f1) in enumerate([(320, 140), (260, 120)]):
        dd = 0.2
        t = t_of(dd)
        b = tone(np.linspace(f0, f1, len(t)) * (1 + 0.15 * np.sin(t * 2 * np.pi * 28)), dd) * env(len(t), 0.01, dd, 2.5)
        at(out, b, k * 0.17, 1.0 - 0.3 * k)
    sfx("glub", lowpass(out, 1800), 0.5)

    # CREAK: a lid grinding round, slowing knocks of wood grain.
    d = 0.45
    n = int(d * SR)
    pulses = (np.sin(2 * np.pi * np.cumsum(np.linspace(38, 20, n)) / SR) > 0.5).astype(float)
    cr = highpass(lowpass(noise(d), 2200), 600) * lowpass(pulses, 400) + tone(np.linspace(210, 170, n), d, "tri") * 0.2 * pulses
    sfx("creak", cr * env(n, 0.06, 0.35, 1.3), 0.38)

    # CLICK!: the lid snapping shut, two crisp clicks with a little body.
    out = np.zeros(int(0.16 * SR))
    for k, g in enumerate([0.6, 1.0]):
        dd = 0.05
        c = highpass(noise(dd), 2500) * env(int(dd * SR), 0.0005, dd, 8) + tone(900, dd) * env(int(dd * SR), 0.0005, dd, 7) * 0.5
        at(out, c, k * 0.05, g)
    sfx("click", out, 0.5)

    # PLINK!: an inkwell landing, a bright little glassy ping.
    d = 0.45
    p = (tone(1568, d) + tone(1568 * 2.4, d) * 0.3) * env(int(d * SR), 0.001, d, 5)
    p += highpass(noise(d), 4000) * env(int(d * SR), 0.0005, 0.02, 6) * 0.4
    sfx("plink", p, 0.42)

    # ZOOM!: something dashing past, a whoosh with a rising whistle.
    d = 0.42
    n = int(d * SR)
    wh = lowpass(highpass(noise(d), 400), np.linspace(600, 5000, n))
    wi = tone(np.linspace(500, 1100, n), d, "tri") * 0.2
    sfx("zoom", (wh + wi) * np.sin(np.linspace(0, np.pi, n)) ** 2, 0.45)

    # THE END stamp: a rubber stamp thump on paper.
    d = 0.3
    n = int(d * SR)
    th = tone(np.linspace(130, 45, n), d) * env(n, 0.002, d, 3)
    sl = lowpass(noise(d), 1200) * env(n, 0.001, 0.08, 4)
    sfx("stamp", th + sl * 0.8, 0.7)

    # Daily chest wobble: three soft wooden knocks.
    out = np.zeros(int(0.4 * SR))
    for k in range(3):
        dd = 0.06
        kn = lowpass(noise(dd), 900) * env(int(dd * SR), 0.001, dd, 5) + tone(240 - 20 * k, dd) * env(int(dd * SR), 0.001, dd, 5) * 0.6
        at(out, kn, k * 0.1, 1.0 - 0.25 * k)
    sfx("chest_wobble", out, 0.35)

    # Daily chest opening: the lid pops and a shimmer rises out.
    out = np.zeros(int(0.8 * SR))
    dd = 0.15
    at(out, tone(np.linspace(220, 90, int(dd * SR)), dd) * env(int(dd * SR), 0.001, dd, 3) + lowpass(noise(dd), 1500) * env(int(dd * SR), 0.001, 0.05, 4))
    sh = tone(np.linspace(700, 1500, int(0.6 * SR)), 0.6, "tri") * env(int(0.6 * SR), 0.15, 0.45, 2) * (0.6 + 0.4 * np.sin(t_of(0.6) * 2 * np.pi * 14))
    at(out, sh, 0.1, 0.35)
    sfx("chest_open", out, 0.55)

    # Reward sparkle: a handful of tiny high glints.
    out = np.zeros(int(0.7 * SR))
    for k, f in enumerate([2093, 2637, 2349, 3136, 2794]):
        dd = 0.25
        g = tone(f, dd) * env(int(dd * SR), 0.001, dd, 5)
        at(out, g, k * 0.07, 0.9 - 0.1 * k)
    sfx("sparkle", out, 0.35)

    # Shavings pouring: a trickle of tiny woody ticks, swelling then thinning out.
    d = 1.6
    out = np.zeros(int(d * SR))
    for k in range(70):
        s = rng.uniform(0, 1) ** 1.2 * (d - 0.05)
        dd = 0.012
        c = lowpass(noise(dd), 3500) * env(int(dd * SR), 0.0005, dd, 4)
        at(out, c, s, rng.uniform(0.4, 1.0))
    out *= np.sin(np.linspace(0, np.pi, len(out))) ** 0.6
    sfx("pour", out, 0.4)

    # Bookshop buy: two pencil ticks and a little register "ding".
    out = np.zeros(int(0.7 * SR))
    for k in range(2):
        dd = 0.03
        at(out, highpass(noise(dd), 1800) * env(int(dd * SR), 0.0005, dd, 6), k * 0.07)
    dd = 0.55
    ding = (tone(1760, dd) + tone(2637, dd) * 0.4) * env(int(dd * SR), 0.002, dd, 4)
    at(out, ding, 0.15, 0.6)
    sfx("register", out, 0.45)

    # Ad card collected: a quick bright three-note pluck.
    out = np.zeros(int(0.6 * SR))
    for k, f in enumerate([783.99, 987.77, 1318.5]):
        at(out, pluck(f, 0.4, 0.8, 0.992), k * 0.06)
    sfx("collect", out, 0.45)

    # Margin Note chip popping into the strip: a little paper "pip".
    d = 0.11
    pp = tone(np.linspace(420, 950, int(d * SR)), d) * env(int(d * SR), 0.003, d, 3) + highpass(noise(d), 3000) * env(int(d * SR), 0.001, 0.02, 6) * 0.3
    sfx("note_pop", pp, 0.38)

    # Notes panel opening: sticky notes fluttering out.
    d = 0.35
    n = noise(d)
    fl = lowpass(highpass(n, 700), 2500 + 2500 * np.sin(np.linspace(0, np.pi, len(n))))
    fl *= 0.6 + 0.4 * (np.sin(t_of(d) * 2 * np.pi * 22) > 0)
    sfx("panel_open", lowpass(fl, 5000) * env(len(n), 0.08, 0.27, 1.6), 0.42)

    # Margin Note picked: a sticky note peeled off and slapped down.
    out = np.zeros(int(0.32 * SR))
    dd = 0.12
    at(out, highpass(lowpass(noise(dd), np.linspace(1500, 6000, int(dd * SR))), 1000) * env(int(dd * SR), 0.06, 0.06, 1.5) * 0.6)
    dd = 0.12
    at(out, lowpass(noise(dd), 1100) * env(int(dd * SR), 0.001, dd, 4) + tone(np.linspace(200, 110, int(dd * SR)), dd) * env(int(dd * SR), 0.001, dd, 4) * 0.6, 0.15)
    sfx("note_pick", out, 0.5)


# --- Studio stickers, wardrobe, friends, new Scribbles, story strips, combat juice -----------

def make_sfx_extra2():
    """Sounds for what came after the first extra pass. Own random seed again, so nothing above
    changes when these are tweaked."""
    global rng
    rng = np.random.default_rng(23)

    def at(out, x, sec=0.0, gain=1.0):
        s = int(sec * SR)
        out[s:s + len(x)] += x[:len(out) - s] * gain

    def burst(dd, lo, hi, curve=5):
        return highpass(lowpass(noise(dd), hi), lo) * env(int(dd * SR), 0.001, dd, curve)

    # Sticker picked up: a short peel, a filtered rip rising in brightness.
    d = 0.13
    n = int(d * SR)
    pe = highpass(lowpass(noise(d), np.linspace(1200, 7000, n)), 900) * np.linspace(0.3, 1, n) ** 2
    sfx("sticker_lift", pe * env(n, 0.08, 0.05, 1.2), 0.4)

    # Sticker stuck on: a flat paper slap with a little body.
    out = np.zeros(int(0.16 * SR))
    at(out, burst(0.05, 300, 3500, 6))
    at(out, tone(np.linspace(240, 120, int(0.08 * SR)), 0.08) * env(int(0.08 * SR), 0.001, 0.08, 5), 0.0, 0.7)
    sfx("sticker_slap", out, 0.55)

    # Pinch / turn: a tiny dry tick, like a ratchet tooth.
    d = 0.03
    tk = np.zeros(int(0.05 * SR))
    at(tk, burst(d, 2500, 8000, 8) + tone(2200, d) * env(int(d * SR), 0.0005, d, 9) * 0.4, 0.008)
    sfx("sticker_tick", tk, 0.3)

    # Sticker binned: paper crumpled into a ball, then a soft drop.
    d = 0.42
    out = np.zeros(int(d * SR))
    for k in range(26):
        s = rng.uniform(0, 0.28)
        at(out, burst(rng.uniform(0.006, 0.02), 1200, rng.uniform(3000, 7000), 4), s, rng.uniform(0.3, 1.0))
    at(out, lowpass(noise(0.07), 700) * env(int(0.07 * SR), 0.001, 0.07, 4), 0.32, 0.9)
    sfx("crumple", out, 0.45)

    # Wardrobe wear: a fabric swish, a low soft whoosh sweeping up.
    d = 0.3
    n = int(d * SR)
    sw = highpass(lowpass(noise(d), np.linspace(600, 2600, n)), 250)
    sfx("wear", sw * np.sin(np.linspace(0, np.pi, n)) ** 1.5, 0.45)

    # Wardrobe take-off: the swish the other way, sweeping down and a touch shorter.
    d = 0.24
    n = int(d * SR)
    sw = highpass(lowpass(noise(d), np.linspace(2400, 500, n)), 250)
    sfx("take_off", sw * np.sin(np.linspace(0, np.pi, n)) ** 1.5, 0.4)

    # A whole set bought: a swish and a bright plucked "ta-da" climbing up.
    out = np.zeros(int(0.9 * SR))
    d = 0.25
    at(out, highpass(lowpass(noise(d), np.linspace(700, 3000, int(d * SR))), 250) * np.sin(np.linspace(0, np.pi, int(d * SR))) ** 1.5, 0.0, 0.5)
    for k, f in enumerate([523.25, 659.25, 783.99, 1046.5]):
        at(out, pluck(f, 0.55, 0.8, 0.993), 0.1 + k * 0.07, 0.8)
    sfx("set_bought", out, 0.5)

    # Paper Clip Snake coils: a metal zip, quick wire clicks speeding up, with a ring on top.
    d = 0.32
    n = int(d * SR)
    rate = np.linspace(25, 90, n)
    clicks = (np.sin(2 * np.pi * np.cumsum(rate) / SR) > 0.85).astype(float)
    ring = (tone(np.linspace(1800, 2600, n), d) + tone(np.linspace(3100, 4200, n), d) * 0.5)
    zp = highpass(noise(d), 3000) * lowpass(clicks, 2000) * 1.4 + ring * lowpass(clicks, 300) * 0.25
    sfx("coil", zp * env(n, 0.02, 0.3, 1.4), 0.38)

    # Hedgehog rolls: a bristly roll, rustling noise pulsing as the spines turn.
    d = 0.42
    n = int(d * SR)
    spin = 0.5 + 0.5 * np.sin(2 * np.pi * np.cumsum(np.linspace(14, 26, n)) / SR)
    br = highpass(lowpass(noise(d), 4500), 1200) * spin ** 2 + lowpass(noise(d), 250) * 0.6
    sfx("roll", br * np.sin(np.linspace(0, np.pi, n)) ** 0.8, 0.4)

    # Hedgehog picks up shavings: a few woody ticks and a little gulp "pip".
    out = np.zeros(int(0.3 * SR))
    for k in range(6):
        at(out, lowpass(noise(0.012), 3500) * env(int(0.012 * SR), 0.0005, 0.012, 4), k * 0.028, 0.6 + 0.07 * k)
    dd = 0.08
    at(out, tone(np.linspace(500, 1100, int(dd * SR)), dd) * env(int(dd * SR), 0.003, dd, 3), 0.18, 0.6)
    sfx("shavings", out, 0.4)

    # Origami Crane swoops: a paper wing whoosh, fluttering as the wings beat.
    d = 0.5
    n = int(d * SR)
    wh = lowpass(highpass(noise(d), 500), 1200 + 3500 * np.sin(np.linspace(0, np.pi, n)))
    flap = 0.45 + 0.55 * (np.sin(t_of(d) * 2 * np.pi * 11) > -0.2)
    sfx("wing", lowpass(wh * flap, 6000) * np.sin(np.linspace(0, np.pi, n)) ** 1.2, 0.45)

    # Ink Slime hop: a short wet squelch.
    d = 0.12
    n = int(d * SR)
    t = t_of(d)
    sq = tone(np.linspace(320, 110, n) * (1 + 0.2 * np.sin(t * 2 * np.pi * 45)), d) * env(n, 0.004, d, 2.5)
    sq += lowpass(noise(d), 900) * env(n, 0.001, 0.05, 4) * 0.5
    sfx("squelch", lowpass(sq, 1600), 0.5)

    # Ink Slime splits: a stretchy squelch pulling apart, then two little plops.
    out = np.zeros(int(0.45 * SR))
    dd = 0.2
    t = t_of(dd)
    at(out, tone(np.linspace(140, 420, len(t)) * (1 + 0.12 * np.sin(t * 2 * np.pi * 30)), dd) * env(len(t), 0.02, dd, 1.5), 0.0, 0.8)
    for k in range(2):
        dd = 0.1
        at(out, tone(np.linspace(260 - 40 * k, 520 - 60 * k, int(dd * SR)), dd) * env(int(dd * SR), 0.003, dd, 3), 0.2 + k * 0.1, 0.8)
    sfx("slime_split", lowpass(out, 2000), 0.5)

    # Paper Plane dives: a whistle falling in pitch over a rushing whoosh.
    d = 0.6
    n = int(d * SR)
    wi = tone(np.linspace(1900, 650, n) * (1 + 0.01 * np.sin(t_of(d) * 2 * np.pi * 7)), d) * 0.5
    wh = lowpass(highpass(noise(d), 600), np.linspace(1500, 4500, n))
    sfx("plane_dive", (wi + wh * 0.7) * np.linspace(0.3, 1, n) * env(n, 0.3, 0.3, 1.2), 0.42)

    # Scribble Rider rears up: a silly hummed whinny, wobbling up then sliding down.
    d = 0.6
    n = int(d * SR)
    t = t_of(d)
    curve = np.concatenate([np.linspace(420, 720, n // 3), np.linspace(720, 330, n - n // 3)])
    wob = 1 + 0.06 * np.sin(t * 2 * np.pi * 17)
    ne = tone(curve * wob, d, "tri") * (0.6 + 0.4 * np.sin(t * 2 * np.pi * 24))
    ne += highpass(noise(d), 2000) * 0.08
    sfx("neigh", lowpass(ne, 2200) * env(n, 0.03, 0.55, 1.5), 0.42)

    # Gallop: pencil-tapped hoof thuds, "ba-da-dum" twice.
    out = np.zeros(int(0.62 * SR))
    for k, s in enumerate([0.0, 0.07, 0.16, 0.32, 0.39, 0.48]):
        dd = 0.07
        th = tone(np.linspace(170, 70, int(dd * SR)), dd) * env(int(dd * SR), 0.001, dd, 4)
        at(out, th, s, 0.75 if k % 3 else 1.0)
        at(out, burst(0.015, 800, 3000, 5), s, 0.3)
    sfx("gallop", out, 0.55)

    # Story strip FWUMP: the Doodle landing, a soft low thump and a puff of air.
    d = 0.35
    n = int(d * SR)
    fw = tone(np.linspace(110, 40, n), d) * env(n, 0.003, d, 3)
    fw += lowpass(noise(d), np.linspace(1800, 300, n)) * env(n, 0.002, 0.25, 2) * 0.7
    sfx("fwump", fw, 0.7)

    # Boss looms: a deep rumble swelling and fading.
    d = 1.5
    n = int(d * SR)
    t = t_of(d)
    ru = lowpass(noise(d), 140) * 3.0 + tone(42 + 3 * np.sin(t * 2 * np.pi * 0.7), d) * 0.5
    ru *= 0.75 + 0.25 * np.sin(t * 2 * np.pi * 9)
    sfx("rumble", ru * np.sin(np.linspace(0, np.pi, n)) ** 0.9, 0.7)

    # POOF: a burst of smoke, a noise puff sweeping down.
    d = 0.45
    n = int(d * SR)
    po = lowpass(noise(d), np.linspace(4000, 300, n)) * env(n, 0.004, d, 2.2)
    po += tone(np.linspace(180, 60, n), d) * env(n, 0.002, 0.2, 3) * 0.5
    sfx("poof", po, 0.6)

    # PLOP: something soft landing on a head, a round bubbly pop.
    d = 0.16
    n = int(d * SR)
    pl = tone(np.linspace(180, 620, n), d) * env(n, 0.002, d, 3) + lowpass(noise(d), 1000) * env(n, 0.001, 0.03, 5) * 0.5
    sfx("plop", pl, 0.55)

    # Page turn in a strip: a sheet lifting over and flopping down, with a crinkle on top.
    d = 0.5
    n = int(d * SR)
    pg = highpass(lowpass(noise(d), 1000 + 3000 * np.sin(np.linspace(0, np.pi, n)) ** 2), 300)
    pg *= np.sin(np.linspace(0, np.pi, n)) ** 1.3
    for k in range(5):
        at(pg, burst(0.01, 2500, 7000, 4), rng.uniform(0.05, 0.35), 0.5)
    at(pg, lowpass(noise(0.06), 600) * env(int(0.06 * SR), 0.001, 0.06, 4), 0.42, 0.6)
    sfx("page_turn", pg, 0.45)

    # Crit POW: a short low thump with a snap on the front.
    d = 0.14
    n = int(d * SR)
    pw = tone(np.linspace(130, 45, n), d) * env(n, 0.001, d, 3)
    at(pw, burst(0.02, 600, 4000, 6), 0.0, 0.6)
    sfx("pow", pw, 0.7)

    # Scribble-out on erase: a pencil scratching back and forth, very short.
    d = 0.16
    n = int(d * SR)
    back = 0.3 + 0.7 * np.abs(np.sin(t_of(d) * 2 * np.pi * 19))
    sc = highpass(lowpass(noise(d), 5000), 1800) * back
    sfx("scratch", sc * env(n, 0.005, 0.15, 1.6), 0.35)


def make_sfx_extra3():
    """Sounds for gear, dodges, the Daily Page, the fill bucket, templates, Second Circle and the
    Daily Doodles prize. Own random seed, so nothing above changes when these are tweaked.
    Run just this pass with: python3 tools/make_audio.py extra3"""
    global rng
    rng = np.random.default_rng(31)

    def at(out, x, sec=0.0, gain=1.0):
        s = int(sec * SR)
        out[s:s + len(x)] += x[:len(out) - s] * gain

    def burst(dd, lo, hi, curve=5):
        return highpass(lowpass(noise(dd), hi), lo) * env(int(dd * SR), 0.001, dd, curve)

    def ping(f, dd, curve=3.0, partials=((1.0, 1.0), (2.76, 0.35), (5.4, 0.15))):
        """A small metal ping: a few inharmonic partials, the high ones fading first."""
        n = int(dd * SR)
        x = np.zeros(n)
        for k, (m, g) in enumerate(partials):
            x += tone(f * m, dd) * env(n, 0.001, dd, curve * (1 + k)) * g
        return x

    # Gear drops: a little metal piece landing on paper, a clank and a smaller bounce.
    out = np.zeros(int(0.42 * SR))
    at(out, ping(880, 0.3, 2.5), 0.0)
    at(out, burst(0.02, 1500, 6000, 6), 0.0, 0.6)
    at(out, ping(930, 0.18, 3.5), 0.13, 0.45)
    at(out, burst(0.012, 1500, 6000, 6), 0.13, 0.3)
    at(out, ping(960, 0.1, 4.0) * 0.2, 0.22)
    at(out, tone(np.linspace(160, 80, int(0.06 * SR)), 0.06) * env(int(0.06 * SR), 0.001, 0.06, 4) * 0.5, 0.0)
    sfx("gear_drop", out, 0.5)

    # Gear merge: two anvil taps, then the piece rings up a bright rising chime.
    out = np.zeros(int(0.85 * SR))
    for k, s in enumerate([0.0, 0.14]):
        at(out, ping(620 + 40 * k, 0.16, 4.0), s, 0.8)
        at(out, burst(0.015, 1000, 5000, 6), s, 0.64)
    for k, f in enumerate([783.99, 1046.5, 1318.5]):
        at(out, ping(f, 0.45, 2.0, ((1.0, 1.0), (2.0, 0.25), (3.0, 0.1))), 0.3 + k * 0.08, 0.55)
    sfx("gear_merge", out, 0.5)

    # Gear on: a buckle snapping shut, a tight click with a little ring after it.
    out = np.zeros(int(0.22 * SR))
    at(out, burst(0.008, 2500, 9000, 6), 0.0, 0.7)
    at(out, burst(0.012, 1200, 6000, 5), 0.045)
    at(out, ping(1500, 0.14, 3.5), 0.045, 0.4)
    at(out, lowpass(noise(0.04), 900) * env(int(0.04 * SR), 0.001, 0.04, 4) * 0.5, 0.045)
    sfx("gear_on", out, 0.45)

    # Dodge: a quick airy whoosh past the ear, swelling and falling in brightness.
    d = 0.22
    n = int(d * SR)
    shape = np.sin(np.linspace(0, np.pi, n)) ** 2
    wh = highpass(lowpass(noise(d), 600 + 5000 * shape), 400) * shape
    sfx("dodge", wh, 0.45)

    # Daily Page button: a calendar sheet torn off its pad, a quick rip.
    d = 0.2
    n = int(d * SR)
    rip = highpass(lowpass(noise(d), np.linspace(2500, 6500, n)), 1200)
    rip *= 0.5 + 0.5 * (np.sin(t_of(d) * 2 * np.pi * np.linspace(40, 90, n)) > 0)
    sfx("tear_off", rip * env(n, 0.01, d, 1.6), 0.4)

    # Daily Page card opens: a sheet flaps down, then a soft two-note "today!" chime.
    out = np.zeros(int(0.6 * SR))
    d = 0.18
    n = int(d * SR)
    at(out, highpass(lowpass(noise(d), 800 + 2500 * np.sin(np.linspace(0, np.pi, n))), 300) * np.sin(np.linspace(0, np.pi, n)), 0.0, 0.6)
    for k, f in enumerate([659.25, 987.77]):
        at(out, pluck(f, 0.4, 0.6, 0.994), 0.12 + k * 0.1, 0.7)
    sfx("daily_open", out, 0.45)

    # Daily Page start: a desk bell "ding" with a pencil tap before it, ready, go.
    out = np.zeros(int(0.7 * SR))
    at(out, burst(0.012, 1000, 5000, 6), 0.0, 0.6)
    at(out, ping(1318.5, 0.6, 1.4, ((1.0, 1.0), (2.0, 0.3), (2.98, 0.15))), 0.06)
    sfx("daily_go", out, 0.5)

    # Daily Page result: a stopwatch clicking stop, two dry clicks.
    out = np.zeros(int(0.2 * SR))
    for k, s in enumerate([0.0, 0.07]):
        at(out, burst(0.01, 2000, 9000, 7), s, 1.0 - 0.3 * k)
        at(out, ping(2600 - 300 * k, 0.05, 6.0), s, 0.5 - 0.15 * k)
    sfx("stopwatch", out, 0.45)

    # The score counting up: a tiny bright tick (rate-limited, so it ticks while it climbs).
    d = 0.035
    tk = np.zeros(int(0.05 * SR))
    at(tk, ping(1900, d, 6.0) * 0.6 + burst(d, 3000, 8000, 8) * 0.4, 0.008)
    sfx("tally", tk, 0.3)

    # New best: the crown lands, a quick little fanfare climbing to a held top note.
    out = np.zeros(int(1.0 * SR))
    for k, f in enumerate([523.25, 659.25, 783.99]):
        at(out, pluck(f, 0.3, 0.8, 0.992), k * 0.08, 0.7)
    at(out, pluck(1046.5, 0.75, 0.85, 0.997), 0.26, 0.9)
    at(out, pluck(1318.5, 0.6, 0.85, 0.996), 0.26, 0.45)
    at(out, ping(2093.0, 0.5, 2.0) * 0.2, 0.28)
    sfx("new_best", out, 0.5)

    # Fill bucket: paint glugging out and spreading, two gulps then a soft spread.
    out = np.zeros(int(0.5 * SR))
    for k, (f0, f1) in enumerate([(260, 520), (300, 640)]):
        dd = 0.09
        t = t_of(dd)
        at(out, tone(np.linspace(f0, f1, len(t)), dd) * env(len(t), 0.004, dd, 2.5), k * 0.08, 0.8)
    d = 0.32
    n = int(d * SR)
    at(out, lowpass(noise(d), np.linspace(1800, 400, n)) * np.sin(np.linspace(0, np.pi, n)) ** 1.5 * 0.6, 0.15)
    sfx("bucket", lowpass(out, 3000), 0.5)

    # Template picked: a sheet slides in and a quick pencil sketch scritches over it.
    out = np.zeros(int(0.5 * SR))
    d = 0.2
    n = int(d * SR)
    at(out, highpass(lowpass(noise(d), np.linspace(3000, 800, n)), 300) * np.sin(np.linspace(0, np.pi, n)), 0.0, 0.5)
    for k in range(4):
        dd = rng.uniform(0.04, 0.07)
        at(out, highpass(lowpass(noise(dd), 5500), 2000) * np.sin(np.linspace(0, np.pi, int(dd * SR))), 0.17 + k * 0.07, 0.8)
    sfx("template", out, 0.4)

    # Second Circle: a new ring grows out, a rising shimmering swirl that rings at the top.
    d = 0.8
    n = int(d * SR)
    t = t_of(d)
    sweep = np.linspace(330, 990, n) ** 1.0
    sw = tone(sweep, d, "tri") * 0.35 + tone(sweep * 1.5 * (1 + 0.004 * np.sin(t * 2 * np.pi * 6)), d) * 0.25
    sw *= np.linspace(0.2, 1, n) * env(n, 0.05, d, 1.3)
    out = np.zeros(int(1.1 * SR))
    at(out, sw)
    at(out, highpass(lowpass(noise(d), np.linspace(1000, 6000, n)), 800) * np.linspace(0, 1, n) * env(n, 0.3, d, 1.5) * 0.25)
    at(out, ping(987.77, 0.45, 2.0, ((1.0, 1.0), (2.0, 0.3))) * 0.6, 0.62)
    sfx("ring_grow", out, 0.45)

    # The page zooms out: a long soft whoosh falling away, like a camera pulling back.
    d = 0.9
    n = int(d * SR)
    zo = lowpass(highpass(noise(d), 150), np.linspace(3500, 400, n)) * env(n, 0.12, d, 1.4)
    zo += tone(np.linspace(220, 110, n), d) * env(n, 0.1, d, 2.0) * 0.25
    sfx("zoom_out", zo, 0.45)

    # Daily Doodles all three done: a bright arpeggio over a glittery sparkle run.
    out = np.zeros(int(1.2 * SR))
    for k, f in enumerate([523.25, 659.25, 783.99, 1046.5, 1318.5]):
        at(out, pluck(f, 0.6, 0.85, 0.995), k * 0.07, 0.75)
    for k in range(10):
        at(out, ping(rng.uniform(2200, 4200), 0.12, 4.0) * 0.25, 0.25 + k * 0.05)
    at(out, pluck(1046.5, 0.8, 0.8, 0.997), 0.45, 0.5)
    sfx("prize_all", out, 0.5)


def make_sfx_extra4():
    """Sounds for Volume 2 (its transition and Scribbles), the stamp weapons, the Rubber Duck /
    Chalk Ghost / Little Compass friends, the Boss Rush, the Sharpener, gems in the Margin and the
    Coach. Own random seed, so nothing above changes when these are tweaked.
    Run just this pass with: python3 tools/make_audio.py extra4"""
    global rng
    rng = np.random.default_rng(41)

    def at(out, x, sec=0.0, gain=1.0):
        s = int(sec * SR)
        out[s:s + len(x)] += x[:len(out) - s] * gain

    def burst(dd, lo, hi, curve=5):
        return highpass(lowpass(noise(dd), hi), lo) * env(int(dd * SR), 0.001, dd, curve)

    def ping(f, dd, curve=3.0, partials=((1.0, 1.0), (2.76, 0.35), (5.4, 0.15))):
        n = int(dd * SR)
        x = np.zeros(n)
        for k, (m, g) in enumerate(partials):
            x += tone(f * m, dd) * env(n, 0.001, dd, curve * (1 + k)) * g
        return x

    def thud(f0, f1, dd, curve=4):
        n = int(dd * SR)
        return tone(np.linspace(f0, f1, n), dd) * env(n, 0.001, dd, curve)

    def bubble(f, dd):
        """A little wet bubble: a sine chirping upward, fast decay."""
        n = int(dd * SR)
        return tone(np.linspace(f, f * 1.8, n), dd) * env(n, 0.002, dd, 3)

    # --- Volume 2's transition ---
    # Ink seeping through the page: a dark wet swell with a few small bubbles in it.
    d = 0.9
    n = int(d * SR)
    out = np.zeros(int(1.0 * SR))
    swell = np.sin(np.linspace(0, np.pi, n)) ** 1.5
    at(out, lowpass(noise(d), 300 + 900 * swell) * swell, 0.0, 0.9)
    for k in range(6):
        at(out, bubble(rng.uniform(180, 380), rng.uniform(0.04, 0.07)), 0.12 + k * 0.12 + rng.uniform(0, 0.05), 0.35)
    sfx("ink_seep", lowpass(out, 2500), 0.5)

    # The ink drains away (going back to The Last Page): the seep run backwards, ending in a gulp.
    d = 0.7
    n = int(d * SR)
    out = np.zeros(int(0.85 * SR))
    rise = np.linspace(0, 1, n) ** 2
    at(out, lowpass(noise(d), 1200 - 900 * np.linspace(0, 1, n)) * rise * env(n, 0.5, 0.2, 1.2), 0.0, 0.8)
    t = t_of(0.12)
    at(out, tone(np.linspace(520, 160, len(t)), 0.12) * env(len(t), 0.005, 0.12, 2.5), 0.62, 0.7)
    sfx("ink_drain", lowpass(out, 2500), 0.5)

    # Volume 2's ink stain beating like a heart: one soft low thump (the cues play it in pairs).
    out = np.zeros(int(0.3 * SR))
    at(out, thud(95, 45, 0.25, 4))
    at(out, lowpass(noise(0.05), 400) * env(int(0.05 * SR), 0.002, 0.05, 4), 0.0, 0.4)
    sfx("ink_beat", out, 0.6)

    # --- Volume 2's Scribbles ---
    # The Mirror gets angry: glass cracks, a sharp snap and a few icy pings running off.
    out = np.zeros(int(0.5 * SR))
    at(out, burst(0.012, 3000, 10000, 8), 0.0)
    at(out, thud(300, 120, 0.05, 5), 0.0, 0.3)
    for k in range(5):
        at(out, ping(rng.uniform(2800, 5200), 0.14, 4.0, ((1.0, 1.0), (2.41, 0.4))), 0.01 + k * 0.035, 0.45 - 0.06 * k)
        at(out, burst(0.006, 4000, 10000, 8), 0.02 + k * 0.04, 0.5)
    sfx("mirror_crack", out, 0.5)

    # The Mirror erased: it shatters, a crash and a shower of falling glass tinkles.
    out = np.zeros(int(1.0 * SR))
    at(out, burst(0.06, 1500, 9000, 3), 0.0, 0.9)
    at(out, thud(160, 60, 0.15, 4), 0.0, 0.5)
    for k in range(16):
        s = 0.03 + k * 0.045 + rng.uniform(0, 0.03)
        at(out, ping(rng.uniform(2400, 6000), 0.12, 4.5, ((1.0, 1.0), (2.41, 0.35))), s, 0.5 * (1 - k / 20))
    sfx("mirror_shatter", out, 0.5)

    # Echo's footsteps: a soft breathy tap and a fainter copy of it just after (it's an echo).
    out = np.zeros(int(0.2 * SR))
    step = highpass(lowpass(noise(0.05), 2500), 500) * env(int(0.05 * SR), 0.004, 0.05, 2.5)
    step += lowpass(noise(0.05), 350) * env(int(0.05 * SR), 0.002, 0.05, 4) * 0.6
    at(out, step)
    at(out, lowpass(step, 1500), 0.09, 0.4)
    sfx("echo_step", out, 0.35)

    # Smudge Blot leaves a smear: a wet squish, a low gloop with a sticky pull off the paper.
    out = np.zeros(int(0.25 * SR))
    t = t_of(0.1)
    at(out, tone(np.linspace(140, 320, len(t)), 0.1) * env(len(t), 0.004, 0.1, 2), 0.0, 0.8)
    d = 0.16
    n = int(d * SR)
    at(out, lowpass(noise(d), np.linspace(700, 2400, n)) * np.sin(np.linspace(0, np.pi, n)) * 0.6, 0.05)
    sfx("smear", lowpass(out, 3000), 0.45)

    # Backwards Letter throws: a reversed paper flick, swelling in then cut off with a tick.
    d = 0.16
    n = int(d * SR)
    out = np.zeros(int(0.2 * SR))
    at(out, highpass(lowpass(noise(d), np.linspace(800, 5000, n)), 500) * np.linspace(0, 1, n) ** 3)
    at(out, burst(0.01, 2500, 8000, 7), 0.155, 0.6)
    sfx("letter_throw", out, 0.4)

    # --- Stamp weapons ---
    # Rubber Stamp: a heavy rubbery thunk, a deep thud with a little bounce and a paper slap.
    out = np.zeros(int(0.32 * SR))
    at(out, thud(130, 50, 0.22, 3.5))
    at(out, burst(0.03, 200, 2500, 5), 0.0, 0.6)
    t = t_of(0.08)
    at(out, tone(220 * (1 + 0.15 * np.sin(t * 2 * np.pi * 30)), 0.08) * env(len(t), 0.001, 0.08, 4) * 0.3, 0.01)
    sfx("stamp_thunk", lowpass(out, 4000), 0.65)

    # Wax Seal: a soft press into hot wax, then a short sizzle that fizzles out.
    out = np.zeros(int(0.5 * SR))
    at(out, thud(110, 60, 0.12, 4), 0.0, 0.7)
    d = 0.42
    n = int(d * SR)
    hiss = highpass(noise(d), 3500) * env(n, 0.01, d, 2.0)
    crackle = (rng.uniform(0, 1, n) > 0.985) * rng.uniform(-1, 1, n)
    at(out, hiss * 0.45 + highpass(crackle, 2000) * env(n, 0.01, d, 1.5) * 0.8, 0.02)
    sfx("wax_sizzle", out, 0.45)

    # --- Doodle Friends ---
    # Rubber Duck: a squeak as it bonks, a nasal tone bending up and back down.
    d = 0.16
    n = int(d * SR)
    t = t_of(d)
    bend = 900 + 500 * np.sin(np.linspace(0, np.pi, n)) + 30 * np.sin(t * 2 * np.pi * 28)
    sq = tone(bend, d, "square") * 0.5 + tone(bend * 2, d) * 0.3
    sq = lowpass(highpass(sq, 500), 3500) * env(n, 0.01, d, 1.4)
    sfx("duck_squeak", sq, 0.4)

    # Chalk Ghost: a dusty "whoo" drifting past, soft airy noise with a faint hollow tone.
    d = 0.55
    n = int(d * SR)
    shape = np.sin(np.linspace(0, np.pi, n)) ** 2
    wh = highpass(lowpass(noise(d), 500 + 2500 * shape), 250) * shape
    t = t_of(d)
    wh += tone(np.linspace(420, 300, n) * (1 + 0.01 * np.sin(t * 2 * np.pi * 5)), d) * shape * 0.15
    sfx("chalk_whoosh", wh, 0.4)

    # Little Compass draws its circle: a pencil scratching round, brightness swinging with the turn.
    d = 0.6
    n = int(d * SR)
    t = t_of(d)
    turn = 0.5 + 0.5 * np.sin(t * 2 * np.pi / d - np.pi / 2)
    sc = highpass(lowpass(noise(d), 2500 + 3000 * turn), 1500)
    sc *= 0.6 + 0.4 * np.abs(np.sin(t * 2 * np.pi * 22))
    sfx("compass_scratch", sc * env(n, 0.04, d, 0.6), 0.35)

    # Little Compass stabs: the needle jabs in, a sharp tick and a short wooden knock.
    out = np.zeros(int(0.22 * SR))
    at(out, burst(0.008, 3000, 10000, 8), 0.0)
    at(out, ping(1700, 0.06, 5.0), 0.0, 0.4)
    at(out, thud(240, 110, 0.1, 5), 0.005, 0.8)
    sfx("compass_stab", out, 0.55)

    # --- Boss Rush ---
    # The breather after a boss: a soft warm two-bell chime, a breath out.
    out = np.zeros(int(0.9 * SR))
    for k, f in enumerate([783.99, 1174.66]):
        at(out, ping(f, 0.7, 1.5, ((1.0, 1.0), (2.0, 0.2), (3.0, 0.08))), k * 0.14, 0.6)
    sfx("rush_breather", out, 0.45)

    # A boon picked: a sticky note slapped down and a quick bright up-pluck.
    out = np.zeros(int(0.45 * SR))
    at(out, burst(0.03, 400, 4000, 6), 0.0, 0.7)
    at(out, pluck(659.25, 0.3, 0.8, 0.993), 0.03, 0.6)
    at(out, pluck(987.77, 0.35, 0.8, 0.994), 0.1, 0.6)
    sfx("boon_pick", out, 0.45)

    # The first full clear: a short crown fanfare, two quick notes into a ringing chord.
    out = np.zeros(int(1.1 * SR))
    at(out, pluck(587.33, 0.2, 0.85, 0.99), 0.0, 0.7)
    at(out, pluck(783.99, 0.2, 0.85, 0.99), 0.09, 0.7)
    for f in [1174.66, 1479.98, 1760.0]:
        at(out, pluck(f, 0.8, 0.85, 0.997), 0.2, 0.5)
    for k in range(6):
        at(out, ping(rng.uniform(2500, 4500), 0.15, 4.0) * 0.2, 0.25 + k * 0.06)
    sfx("crown_win", out, 0.5)

    # --- Sharpener ---
    # The crank turning: a ratchet ticking along with a soft grinding hum (about a second).
    d = 0.9
    out = np.zeros(int(1.0 * SR))
    n = int(d * SR)
    at(out, lowpass(highpass(noise(d), 200), 1400) * np.sin(np.linspace(0, np.pi, n)) * 0.3)
    for k in range(9):
        at(out, burst(0.012, 1500, 7000, 7), k * 0.095, 0.9 - 0.03 * k)
        at(out, ping(1300 + 60 * (k % 2), 0.02, 6.0), k * 0.095, 0.3)
    sfx("crank", out, 0.4)

    # The pencil pops out: a cork-like pop and a little rising pluck.
    out = np.zeros(int(0.4 * SR))
    t = t_of(0.05)
    at(out, tone(np.linspace(300, 900, len(t)), 0.05) * env(len(t), 0.001, 0.05, 3), 0.0, 0.9)
    at(out, burst(0.02, 800, 5000, 6), 0.0, 0.5)
    at(out, pluck(1046.5, 0.3, 0.8, 0.993), 0.04, 0.5)
    sfx("pencil_pop", out, 0.5)

    # --- Margin and Coach ---
    # A gem set in its socket: a glassy clink and a smaller second one.
    out = np.zeros(int(0.35 * SR))
    at(out, ping(2349.3, 0.25, 3.0, ((1.0, 1.0), (2.41, 0.3), (3.9, 0.12))), 0.0)
    at(out, burst(0.006, 3000, 10000, 8), 0.0, 0.5)
    at(out, ping(2793.8, 0.15, 3.5, ((1.0, 1.0), (2.41, 0.25))), 0.06, 0.4)
    sfx("gem_clink", out, 0.45)

    # A Coach hint appears: a soft round bubble pop.
    out = np.zeros(int(0.15 * SR))
    at(out, bubble(500, 0.07), 0.0, 0.9)
    at(out, burst(0.01, 1500, 5000, 6), 0.0, 0.3)
    sfx("coach_pop", out, 0.4)


# --- music -------------------------------------------------------------------

def music_loop(path, chords, bpm, bright, boss=False):
    """Lo-fi "doodling in class" loop: plucked arpeggios, a soft bass and brushed drums."""
    beat = 60.0 / bpm
    bars = len(chords)
    total = int(bars * 4 * beat * SR)
    out = np.zeros(total + SR * 2)
    pattern = [0, 2, 1, 2, 3, 2, 1, 2]  # arpeggio over eighth notes
    for b, chord in enumerate(chords):
        bar_start = b * 4 * beat
        # Bass: the root on beats 1 and 3.
        for k in (0, 2):
            p = pluck(chord[0] / 2, beat * 2, 0.2, 0.997) * 0.9
            s = int((bar_start + k * beat) * SR)
            out[s:s + len(p)] += p
        # Arpeggio.
        for e in range(8):
            note = chord[pattern[e] % len(chord)]
            if e % 4 == 3:
                note *= 2
            p = pluck(note, beat * 1.5, bright, 0.995) * (0.55 if e % 2 else 0.7)
            s = int((bar_start + e * beat / 2) * SR)
            out[s:s + len(p)] += p
        # Drums: soft kick on 1 and 3, brushed snare on 2 and 4, shaker eighths.
        for k in range(4):
            s = int((bar_start + k * beat) * SR)
            if k in (0, 2):
                d = 0.25
                kick = tone(np.linspace(110, 45, int(d * SR)), d) * env(int(d * SR), 0.002, d, 3)
                out[s:s + len(kick)] += kick * (0.9 if boss else 0.7)
            else:
                d = 0.18
                sn = lowpass(highpass(noise(d), 800), 4000) * env(int(d * SR), 0.003, d, 3)
                out[s:s + len(sn)] += sn * 0.25
        for e in range(8):
            d = 0.05
            sh = highpass(noise(d), 5000) * env(int(d * SR), 0.003, d, 3)
            s = int((bar_start + e * beat / 2) * SR)
            out[s:s + len(sh)] += sh * (0.12 if e % 2 else 0.07)
    # Fold the tail that rings past the end back onto the start, so it loops seamlessly.
    tail = out[total:]
    out = out[:total]
    out[:len(tail)] += tail
    out = lowpass(out, 6000 if not boss else 4500)
    # A touch of tape warmth: gentle saturation.
    out = np.tanh(norm(out, 1.0) * 1.3) * 0.7
    tmp = path + ".wav"
    write_wav(tmp, out)
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", tmp, "-c:a", "libvorbis", "-q:a", "3", path], check=True)
    os.remove(tmp)


def make_music():
    C, D, E, F, G, A, B = 261.63, 293.66, 329.63, 349.23, 392.0, 440.0, 493.88
    lo = lambda f: f / 2
    # Calm: C - Am - F - G, twice with a small change.
    calm = [
        [lo(C), E, G, C],
        [lo(A), C, E, A],
        [lo(F), A, C, F],
        [lo(G), B, D, G],
    ]
    calm = calm + calm[:2] + [[lo(F), A, C * 2, F], [lo(G), B, D * 2, G]]
    os.makedirs(os.path.join(ROOT, "music"), exist_ok=True)
    music_loop(os.path.join(ROOT, "music", "calm.ogg"), calm, 84, 0.45)
    # Boss: A minor, darker and a bit faster: Am - F - G - E.
    Gs = 415.3
    boss = [
        [lo(A), C, E, A],
        [lo(F), A, C, F],
        [lo(G), B, D, G],
        [lo(E), Gs, B, E],
    ] * 2
    music_loop(os.path.join(ROOT, "music", "boss.ogg"), boss, 96, 0.3, boss=True)


if __name__ == "__main__":
    import sys
    if sys.argv[1:] == ["extra3"]:
        make_sfx_extra3()
        print("extra3 sfx written to", os.path.normpath(ROOT))
        sys.exit(0)
    if sys.argv[1:] == ["extra4"]:
        make_sfx_extra4()
        print("extra4 sfx written to", os.path.normpath(ROOT))
        sys.exit(0)
    make_sfx()
    make_music()
    make_sfx_extra()
    make_sfx_extra2()
    make_sfx_extra3()
    make_sfx_extra4()
    print("audio written to", os.path.normpath(ROOT))
