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
    make_sfx()
    make_music()
    make_sfx_extra()
    print("audio written to", os.path.normpath(ROOT))
