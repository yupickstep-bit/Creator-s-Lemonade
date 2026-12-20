"""Creator's Lemonade sound kit: every creature, townsperson, step and surrounding sound, synthesized and layered
from scratch (owner, 20 Dec 2026: "20 sounds at least for every enemy and npc and just everything and rain sounds snow
sounds"; answers: synthesized and layered, wordless voices plus actions, enemy chatter now and then, weather, nature,
towns, dungeons and caves). No samples, no AI: glottal pulses through vowel formants for voices, filtered noise for
breath, rain and wind, resonant clicks for bones and chitin, FM chirps for birds and bats.

    python3 tools/sound_kit/sounds.py <out dir> [group ...]

Writes <out>/<group>/<name>.ogg (mono, Vorbis) and <out>/sounds.json (what exists, for scripts/sfx.gd).
Groups: mon (creatures), folk (townsfolk voices), step (footsteps), amb (loops), fx (one-shots: thunder, doors...).
Every sound is seeded from its own name, so a rebuild makes the same files.
"""
import json, os, subprocess, sys, zlib
import numpy as np
from scipy import signal

SR = 22050
OUT = sys.argv[1] if len(sys.argv) > 1 else "assets/sounds"
ONLY = set(sys.argv[2:])
MANIFEST = {}


# ---------------------------------------------------------------- building blocks

def rng_for(name):
    return np.random.default_rng(zlib.crc32(name.encode()))


def t_axis(d):
    return np.arange(int(d * SR)) / SR


def env(n, a=0.01, r=0.1, sustain=1.0, shape=2.0):
    """attack / release envelope over n samples"""
    e = np.ones(n) * sustain
    na = max(1, int(a * SR)); nr = max(1, int(r * SR))
    na = min(na, n); nr = min(nr, n - na) if n - na > 0 else 1
    e[:na] = np.linspace(0, 1, na) ** 0.7 * sustain if sustain else np.linspace(0, 1, na)
    if nr > 0: e[n - nr:] *= np.linspace(1, 0, nr) ** shape
    return e


def curve(points, n):
    """a smooth curve through (time 0..1, value) points"""
    xs = np.array([p[0] for p in points]); ys = np.array([p[1] for p in points])
    x = np.linspace(0, 1, n)
    y = np.interp(x, xs, ys)
    k = max(3, n // 60)
    return np.convolve(np.pad(y, (k, k), mode="edge"), np.ones(k) / k, mode="same")[k:-k]


def glottal(f0, rough=0.0, jitter=0.01, rng=None):
    """a voiced source following the pitch curve f0 (one value per sample): a softened saw with vocal roughness"""
    rng = rng or np.random.default_rng(0)
    n = len(f0)
    jit = 1.0 + jitter * signal.lfilter([0.02], [1, -0.98], rng.standard_normal(n)) * 8
    ph = np.cumsum(f0 * jit / SR)
    saw = 2.0 * (ph % 1.0) - 1.0
    src = signal.lfilter([1.0], [1, -0.85], saw - np.roll(saw, 1)) * 0.3 + saw * 0.4
    if rough > 0:   # growl: the pulse amplitude wobbles at a low, noisy rate
        am = signal.lfilter([0.06], [1, -0.94], rng.standard_normal(n))
        am = am / (np.abs(am).max() + 1e-9)
        sub = np.sin(2 * np.pi * np.cumsum(f0 * 0.5 / SR))
        src = src * (1.0 + rough * am) + rough * 0.35 * sub * np.abs(src)
    return src


def resonate(x, freq, bw):
    """one formant: a two-pole resonator"""
    freq = min(freq, SR * 0.45)
    r = np.exp(-np.pi * bw / SR)
    a1 = -2 * r * np.cos(2 * np.pi * freq / SR); a2 = r * r
    return signal.lfilter([1 - r], [1, a1, a2], x)


VOWELS = {"a": (800, 1200, 2500), "e": (500, 1800, 2500), "i": (300, 2200, 3000), "o": (500, 850, 2400),
          "u": (330, 800, 2300), "@": (550, 1400, 2400), "ae": (700, 1700, 2500), "aw": (650, 1000, 2500)}


def vowel_filter(src, seq, size=1.0, n=None, bw=(80, 110, 160)):
    """the source through formants that glide along the vowel sequence; size > 1 is a bigger throat (lower)"""
    n = len(src)
    out = np.zeros(n)
    segs = len(seq)
    F = np.array([VOWELS[v] for v in seq], dtype=float) / size
    # filter block by block with gliding formants (blocks of 256: smooth enough by ear)
    B = 256
    states = [None, None, None]
    for b0 in range(0, n, B):
        u = b0 / max(1, n - 1) * (segs - 1)
        i0 = int(u); i1 = min(segs - 1, i0 + 1); fr = u - i0
        f = F[i0] * (1 - fr) + F[i1] * fr
        blk = src[b0:b0 + B]
        y = np.zeros(len(blk))
        for k in range(3):
            freq = min(f[k], SR * 0.45); r = np.exp(-np.pi * bw[k] * (1.0 + 0.3 * (size - 1)) / SR)
            a = [1, -2 * r * np.cos(2 * np.pi * freq / SR), r * r]
            if states[k] is None: states[k] = signal.lfilter_zi([1 - r], a) * 0
            yk, states[k] = signal.lfilter([1 - r], a, blk, zi=states[k])
            y += yk * (1.0, 0.6, 0.3)[k]
        out[b0:b0 + B] = y
    return out


def noise(n, rng, color=0.0):
    w = rng.standard_normal(n)
    if color > 0: w = signal.lfilter([1 - color], [1, -color], w)
    return w


def bandpass(x, lo, hi, order=2):
    lo = max(20, lo); hi = min(SR * 0.45, hi)
    b, a = signal.butter(order, [lo / (SR / 2), hi / (SR / 2)], "band")
    return signal.lfilter(b, a, x)


def lowpass(x, f, order=2):
    b, a = signal.butter(order, min(f, SR * 0.45) / (SR / 2), "low")
    return signal.lfilter(b, a, x)


def highpass(x, f, order=2):
    b, a = signal.butter(order, max(20, f) / (SR / 2), "high")
    return signal.lfilter(b, a, x)


def place(buf, x, at):
    i = int(at * SR)
    if i >= len(buf): return
    m = min(len(x), len(buf) - i)
    buf[i:i + m] += x[:m]


def reverb(x, room=0.25, wet=0.18, rng=None):
    """a small, cheap room: a few combs and an all-pass"""
    if wet <= 0: return x
    out = np.zeros(len(x) + int(room * SR * 2))
    out[:len(x)] += x
    for d, g in ((0.0297, 0.7), (0.0371, 0.66), (0.0411, 0.62), (0.0437, 0.6)):
        D = int(d * SR * (0.6 + room * 2.5))
        y = signal.lfilter([1.0], np.r_[1, np.zeros(D - 1), -g * (0.55 + room)], np.r_[x, np.zeros(len(out) - len(x))])
        out += y * wet * 0.25
    return out


def finish(x, peak=0.85, fade=0.01):
    x = np.asarray(x, dtype=float)
    x = x - np.mean(x)
    m = np.abs(x).max()
    if m > 0: x = x / m * peak
    nf = int(fade * SR)
    if nf and len(x) > 2 * nf:
        x[:nf] *= np.linspace(0, 1, nf); x[-nf:] *= np.linspace(1, 0, nf)
    return x


def save(group, name, x, peak=0.85, loop=False):
    x = finish(x, peak, 0.0 if loop else 0.008)
    d = os.path.join(OUT, group)
    os.makedirs(d, exist_ok=True)
    pcm = (np.clip(x, -1, 1) * 32767).astype("<i2").tobytes()
    path = os.path.join(d, name + ".ogg")
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-f", "s16le", "-ar", str(SR), "-ac", "1", "-i", "-",
                    "-c:a", "libvorbis", "-q:a", "3", path], input=pcm, check=True)
    MANIFEST.setdefault(group, []).append(name)


# ---------------------------------------------------------------- voices

def utter(rng, f0, contour, vowels, dur, size=1.0, rough=0.0, breath=0.1, nasal=0.0, jitter=0.01):
    """one sound from a throat: pitch f0 following contour (points of (t, ratio)), gliding through vowels"""
    n = int(dur * SR)
    fc = f0 * curve(contour, n)
    src = glottal(fc, rough, jitter, rng)
    v = vowel_filter(src, vowels, size)
    if breath > 0:
        b = vowel_filter(noise(n, rng), vowels, size) * breath * 0.5
        v = v + b
    if nasal > 0:
        v = v + resonate(src, 250 / size, 60) * nasal
    return v * env(n, 0.015, min(dur * 0.4, 0.12))


def syllables(rng, k, f0, size, rough, breath, span=(0.07, 0.16), gap=(0.02, 0.07), pitch_var=0.25, nasal=0.0,
              vowel_pool=("a", "e", "i", "o", "u", "@")):
    """babble: k short syllables with their own vowels and pitch"""
    parts = []
    for i in range(k):
        d = rng.uniform(*span)
        p0 = 1.0 + rng.uniform(-pitch_var, pitch_var)
        p1 = p0 * rng.uniform(0.85, 1.15)
        vs = [rng.choice(vowel_pool), rng.choice(vowel_pool)]
        parts.append(utter(rng, f0, [(0, p0), (1, p1)], vs, d, size, rough, breath, nasal))
        parts.append(np.zeros(int(rng.uniform(*gap) * SR)))
    return np.concatenate(parts)


# a throat per body: base pitch (Hz), size (formant scale), roughness, breath, nasality
THROATS = {
    "goblin": (330, 0.8, 0.35, 0.15, 0.4), "kobold": (380, 0.75, 0.25, 0.2, 0.3), "gnome": (300, 0.85, 0.1, 0.1, 0.5),
    "imp": (420, 0.7, 0.3, 0.2, 0.2), "orc": (110, 1.35, 0.7, 0.2, 0.1), "troll": (75, 1.6, 0.85, 0.3, 0.05),
    "tyrant": (60, 1.8, 0.9, 0.35, 0.0), "minotaur": (85, 1.6, 0.8, 0.35, 0.3), "knight": (120, 1.15, 0.15, 0.1, 0.0),
    "dknight": (85, 1.3, 0.5, 0.25, 0.0), "cultist": (150, 1.05, 0.2, 0.3, 0.1), "lich": (95, 1.2, 0.4, 0.6, 0.0),
    "demon": (55, 1.9, 0.95, 0.4, 0.0), "dragon": (48, 2.1, 0.9, 0.5, 0.0),
}
VOICED = set(THROATS)


def mon_voice(body, cat, i):
    """a voiced creature: chatter, alert, attack, hurt, death"""
    name = "%s_%s_%d" % (body, cat, i)
    rng = rng_for(name)
    f0, size, rough, breath, nasal = THROATS[body]
    f0 *= rng.uniform(0.9, 1.12)
    big = size > 1.3
    if cat == "chatter":
        k = int(rng.integers(2, 6))
        x = syllables(rng, k, f0, size, rough * 0.8, breath, nasal=nasal,
                      span=(0.1, 0.22) if big else (0.06, 0.14))
        if big and rng.random() < 0.5:   # a snort or a grumble
            x = np.r_[x, utter(rng, f0 * 0.8, [(0, 1), (1, 0.8)], ["o", "u"], 0.35, size, rough, breath * 1.5)]
    elif cat == "alert":
        x = utter(rng, f0, [(0, 0.9), (0.35, 1.45), (1, 1.2)], ["@", "a", "a"], rng.uniform(0.35, 0.6) * (1.4 if big else 1.0),
                  size, rough, breath, nasal)
    elif cat == "attack":
        x = utter(rng, f0, [(0, 1.2), (0.3, 1.35), (1, 0.9)], [rng.choice(["a", "ae", "aw"]), "@"], rng.uniform(0.18, 0.32) * (1.4 if big else 1.0),
                  size, rough * 1.2, breath * 1.4, nasal)
    elif cat == "hurt":
        x = utter(rng, f0, [(0, 1.6), (0.25, 1.4), (1, 0.85)], ["e", "a", "@"], rng.uniform(0.15, 0.3) * (1.3 if big else 1.0),
                  size, rough, breath * 1.2, nasal, jitter=0.03)
    else:   # death: a long falling moan, breaking up
        d = rng.uniform(0.7, 1.1) * (1.4 if big else 1.0)
        x = utter(rng, f0, [(0, 1.3), (0.2, 1.1), (0.7, 0.7), (1, 0.45)], ["a", "o", "u"], d, size, rough * 1.3, breath * 1.6, nasal, jitter=0.05)
        x *= curve([(0, 1), (0.6, 0.8), (1, 0.0)], len(x))
    if body in ("lich", "cultist", "dknight", "demon"):   # a hollow echo in the voice
        x = reverb(x, 0.45, 0.35)
    if body in ("dragon", "demon", "tyrant", "troll") and cat in ("alert", "attack", "death"):   # a roaring chest
        n = len(x)
        x = x + lowpass(noise(n, rng, 0.5), 300) * env(n, 0.05, 0.3) * 0.6 * np.abs(x).max()
    return name, x


def chirp(f0, f1, d, rng, wobble=0.0):
    n = int(d * SR)
    f = np.linspace(f0, f1, n) * (1 + wobble * np.sin(2 * np.pi * rng.uniform(20, 40) * t_axis(d)[:n]))
    return np.sin(2 * np.pi * np.cumsum(f) / SR)


def click(rng, freq, q=30, d=0.03, amp=1.0):
    n = int(d * SR)
    imp = np.zeros(n); imp[0] = 1.0; imp[1:4] = rng.standard_normal(3) * 0.4
    return resonate(imp, freq, freq / q) * amp * 40


def mon_other(body, cat, i):
    """creatures without a throat: wet, chitinous, bony, airy, stony"""
    name = "%s_%s_%d" % (body, cat, i)
    rng = rng_for(name)
    big = 1.0 + {"spiderq": 0.6, "worm": 0.5, "golem": 0.8, "beetle": 0.2}.get(body, 0.0)
    dur = {"chatter": rng.uniform(0.5, 1.1), "alert": rng.uniform(0.4, 0.7), "attack": rng.uniform(0.25, 0.45),
           "hurt": rng.uniform(0.2, 0.35), "death": rng.uniform(0.8, 1.3)}[cat] * big
    n = int(dur * SR)
    x = np.zeros(n + SR // 4)
    hot = {"alert": 1.3, "attack": 1.5, "hurt": 1.8, "death": 1.0, "chatter": 1.0}[cat]
    if body == "slime":   # bubbles and squelch
        for k in range(int(rng.integers(3, 9) * (1.5 if cat == "death" else 1))):
            d = rng.uniform(0.04, 0.12)
            f = rng.uniform(180, 520) * hot
            b = chirp(f, f * rng.uniform(1.5, 2.6), d, rng) * env(int(d * SR), 0.003, d * 0.7)
            place(x, b * rng.uniform(0.4, 1.0), rng.uniform(0, dur * 0.85))
        x += lowpass(noise(len(x), rng), 700) * curve([(0, 0.4), (0.5, 0.2 * hot), (1, 0)], len(x)) * 0.5
    elif body in ("bat", "rat"):   # squeaks
        hi = 1.0 if body == "bat" else 0.55
        for k in range(int(rng.integers(1, 4) + (2 if cat == "chatter" else 0))):
            d = rng.uniform(0.04, 0.1) * (2.5 if cat == "death" else 1.0)
            f = rng.uniform(2600, 4200) * hi * (1.15 if cat == "hurt" else 1.0)
            b = chirp(f, f * rng.uniform(0.6, 1.3), d, rng, 0.05) * env(int(d * SR), 0.004, d * 0.5)
            place(x, b, rng.uniform(0, dur * 0.8))
        x += highpass(noise(len(x), rng), 3000) * 0.05
    elif body in ("spider", "spiderq", "beetle"):   # chitter, clicks and a hiss
        nclick = int(rng.integers(6, 18) * (1.5 if cat == "alert" else 1))
        for k in range(nclick):
            place(x, click(rng, rng.uniform(1800, 4200) / big, 25), rng.uniform(0, dur))
        if cat in ("alert", "attack", "hurt", "death") or rng.random() < 0.4:
            h = bandpass(noise(n, rng), 2500 / big, 7000 / big) * env(n, 0.03, dur * 0.5) * (0.6 * hot)
            place(x, h, 0)
        if body == "beetle":   # a wing buzz
            bz = np.sign(np.sin(2 * np.pi * rng.uniform(110, 160) * t_axis(dur))) * env(n, 0.05, 0.2) * 0.25
            place(x, lowpass(bz, 1500), 0)
    elif body == "skull":   # bone rattle and clack
        for k in range(int(rng.integers(5, 14))):
            place(x, click(rng, rng.uniform(900, 2600), 18, 0.05), rng.uniform(0, dur))
        if cat in ("alert", "hurt", "death"):
            place(x, click(rng, 600, 8, 0.12, 1.5), 0.0)   # the jaw snaps
    elif body in ("ghost", "wisp", "eye"):
        tt = t_axis(dur)[:n]
        if body == "ghost":   # an airy wail through a moving vowel
            src = noise(n, rng) * 0.6 + glottal(np.full(n, rng.uniform(180, 260)) * curve([(0, 1), (0.5, 1.4 * hot), (1, 0.8)], n), 0, 0.02, rng) * 0.4
            v = vowel_filter(src, ["u", "o", "a" if hot > 1 else "u", "u"], 1.0)
            x[:n] += v * env(n, dur * 0.3, dur * 0.4)
            x = reverb(x, 0.6, 0.45)
        elif body == "wisp":   # chimes with a shimmer
            base = rng.uniform(500, 900) * hot
            for k, mult in enumerate((1, 2.01, 2.76, 4.07)):
                place(x, np.sin(2 * np.pi * base * mult * tt * (1 + 0.004 * np.sin(2 * np.pi * 6 * tt))) * env(n, 0.01, dur * 0.8) / (k + 1), 0.02 * k)
            x = reverb(x, 0.5, 0.4)
        else:   # an eye: a wet hum and a crackle of power
            hum = np.sin(2 * np.pi * rng.uniform(70, 110) * tt) * (1 + 0.5 * np.sin(2 * np.pi * 5 * tt))
            x[:n] += hum * env(n, 0.05, 0.2) * 0.5
            x[:n] += bandpass(noise(n, rng), 1500, 5000) * env(n, 0.01, dur * 0.6) * 0.3 * hot
            if cat == "attack": x[:n] += chirp(2400, 600, dur, rng) * env(n, 0.005, dur) * 0.4
    elif body in ("golem", "worm", "shroom"):
        if body == "golem":   # stone grinding and a deep groan of rock
            cr = lowpass(noise(n, rng) * (rng.random(n) < 0.02 * hot) * 4, 2500)
            x[:n] += cr + lowpass(noise(n, rng, 0.9), 120) * 3 * env(n, 0.1, 0.3)
            x[:n] += glottal(np.full(n, rng.uniform(40, 60)), 0.9, 0.02, rng) * 0.25 * env(n, 0.1, 0.4)
        elif body == "worm":   # earth moving and a wet maw
            x[:n] += lowpass(noise(n, rng, 0.7), 250) * 2 * env(n, 0.1, 0.3)
            for k in range(int(rng.integers(2, 6))):
                d = rng.uniform(0.05, 0.12)
                place(x, lowpass(noise(int(d * SR), rng), 900) * env(int(d * SR), 0.01, d * 0.6), rng.uniform(0, dur))
        else:   # a mushroom: soft puffs of spores and a creak of stalk
            for k in range(int(rng.integers(1, 4))):
                d = rng.uniform(0.15, 0.3)
                place(x, bandpass(noise(int(d * SR), rng), 400, 2500) * env(int(d * SR), 0.01, d * 0.8), rng.uniform(0, dur * 0.6))
            cr = np.sin(2 * np.pi * np.cumsum(rng.uniform(90, 140) * (1 + 0.4 * curve([(0, 0), (1, 1)], n))) / SR)
            x[:n] += np.sign(cr) * env(n, 0.05, 0.2) * 0.12 * (rng.random() < 0.6)
    else:   # spawner and anything new: a low thrum
        x[:n] += np.sin(2 * np.pi * 55 * t_axis(dur)[:n]) * env(n, 0.05, 0.3)
    if cat == "death": x *= curve([(0, 1), (0.7, 0.7), (1, 0)], len(x))
    return name, x


MON_BODIES = ["slime", "bat", "shroom", "skull", "eye", "wisp", "ghost", "spider", "imp", "worm", "cultist", "golem",
              "knight", "goblin", "gnome", "kobold", "rat", "beetle", "dragon", "orc", "minotaur", "lich", "troll",
              "spiderq", "dknight", "demon", "tyrant"]
MON_CATS = [("chatter", 6), ("alert", 3), ("attack", 4), ("hurt", 4), ("death", 3)]   # 20 per body


def build_mon():
    for b in MON_BODIES:
        for cat, k in MON_CATS:
            for i in range(k):
                name, x = mon_voice(b, cat, i) if b in VOICED else mon_other(b, cat, i)
                save("mon", name, x, 0.8)


# ---------------------------------------------------------------- townsfolk: wordless voices

FOLK = {   # base pitch, size, breath, roughness
    "man": (115, 1.08, 0.12, 0.08), "woman": (210, 0.9, 0.15, 0.03), "oldman": (105, 1.1, 0.25, 0.25),
    "oldwoman": (190, 0.93, 0.28, 0.18), "child": (290, 0.78, 0.12, 0.0), "guard": (100, 1.15, 0.1, 0.15),
}
FOLK_CATS = [("greet", 4), ("talk", 7), ("laugh", 3), ("think", 2), ("bye", 2), ("work", 2)]   # 20 per voice


def folk_voice(kind, cat, i):
    name = "%s_%s_%d" % (kind, cat, i)
    rng = rng_for(name)
    f0, size, breath, rough = FOLK[kind]
    f0 *= rng.uniform(0.93, 1.08)
    if cat == "greet":   # "hm?", "ah!", "oh, hello" in tune only
        x = np.r_[utter(rng, f0, [(0, 0.95), (1, 1.3)], ["@", "e"], rng.uniform(0.18, 0.3), size, rough, breath),
                  np.zeros(int(0.05 * SR)),
                  utter(rng, f0, [(0, 1.2), (1, 0.95)], ["o", "a"], rng.uniform(0.15, 0.3), size, rough, breath)]
    elif cat == "talk":
        x = syllables(rng, int(rng.integers(4, 9)), f0, size, rough, breath, span=(0.07, 0.15), pitch_var=0.15,
                      vowel_pool=("a", "e", "i", "o", "@", "ae"))
        x *= curve([(0, 0.9), (0.5, 1.0), (1, 0.75)], len(x))   # sentences fall at the end
    elif cat == "laugh":
        parts = []
        for k in range(int(rng.integers(3, 7))):
            d = rng.uniform(0.07, 0.11)
            parts.append(utter(rng, f0 * (1.25 - 0.05 * k), [(0, 1.1), (1, 0.95)], ["a", "a"], d, size, rough, breath * 2.0))
            parts.append(np.zeros(int(rng.uniform(0.04, 0.07) * SR)))
        x = np.concatenate(parts)
    elif cat == "think":   # a hum with the mouth shut
        d = rng.uniform(0.5, 0.8)
        src = glottal(f0 * curve([(0, 1.0), (0.5, 0.95), (1, 1.05)], int(d * SR)), rough, 0.01, rng)
        x = resonate(src, 250 / size, 70) * 2 + resonate(src, 1100 / size, 150) * 0.3
        x *= env(len(x), 0.05, 0.2)
    elif cat == "bye":
        x = utter(rng, f0, [(0, 1.25), (0.5, 1.1), (1, 0.85)], ["a", "i", "@"], rng.uniform(0.3, 0.45), size, rough, breath)
    else:   # work: an effort grunt, a sigh
        if i == 0: x = utter(rng, f0 * 0.9, [(0, 1.1), (1, 0.8)], ["@", "u"], 0.22, size, rough + 0.2, breath * 2.5)
        else:
            d = 0.6; n = int(d * SR)
            x = vowel_filter(noise(n, rng), ["a", "@", "u"], size) * env(n, 0.08, 0.35) * 0.8
    return name, reverb(x, 0.2, 0.1)


def build_folk():
    for k in FOLK:
        for cat, m in FOLK_CATS:
            for i in range(m):
                name, x = folk_voice(k, cat, i)
                save("folk", name, x, 0.75)


# ---------------------------------------------------------------- footsteps

def step(surface, i):
    name = "%s_%d" % (surface, i)
    rng = rng_for(name)
    d = 0.22; n = int(d * SR)
    x = np.zeros(n)
    heel = env(int(0.05 * SR), 0.002, 0.045)
    if surface == "stone":
        place(x, bandpass(noise(len(heel), rng), 300, 4000) * heel, 0)
        place(x, click(rng, rng.uniform(1600, 2600), 12, 0.04, 0.3), 0)
        place(x, bandpass(noise(len(heel), rng), 800, 5000) * heel * 0.4, rng.uniform(0.05, 0.08))
    elif surface == "wood":
        place(x, click(rng, rng.uniform(180, 260), 6, 0.12, 1.2), 0)
        place(x, bandpass(noise(len(heel), rng), 200, 2500) * heel * 0.5, 0.0)
        if rng.random() < 0.4: place(x, chirp(320, 280, 0.1, rng) * env(int(0.1 * SR), 0.03, 0.05) * 0.1, 0.06)   # a board creaks
    elif surface == "grass":
        place(x, highpass(noise(int(0.14 * SR), rng), 1500) * env(int(0.14 * SR), 0.02, 0.1) * 0.6, 0)
        place(x, lowpass(noise(len(heel), rng), 400) * heel * 0.6, 0)
    elif surface == "dirt":
        place(x, bandpass(noise(int(0.1 * SR), rng), 150, 1800) * env(int(0.1 * SR), 0.004, 0.08), 0)
        place(x, highpass(noise(int(0.06 * SR), rng), 2500) * env(int(0.06 * SR), 0.01, 0.05) * 0.25, 0.04)
    elif surface == "snow":   # the squeak and crunch of packed snow
        for k in range(int(rng.integers(5, 10))):
            place(x, click(rng, rng.uniform(900, 2400), 4, 0.02, 0.3), rng.uniform(0, 0.12))
        place(x, lowpass(noise(int(0.15 * SR), rng), 1200) * env(int(0.15 * SR), 0.02, 0.1) * 0.5, 0)
    elif surface == "water":   # a splash and drops
        place(x, bandpass(noise(int(0.18 * SR), rng), 400, 4000) * env(int(0.18 * SR), 0.005, 0.15), 0)
        for k in range(3):
            f = rng.uniform(600, 1400)
            place(x, chirp(f, f * 1.8, 0.05, rng) * env(int(0.05 * SR), 0.002, 0.04) * 0.3, rng.uniform(0.04, 0.15))
    elif surface == "metal":   # armoured feet
        place(x, bandpass(noise(len(heel), rng), 300, 3000) * heel, 0)
        for k in range(2): place(x, click(rng, rng.uniform(2400, 4200), 60, 0.12, 0.2), rng.uniform(0.0, 0.04))
    return name, x


def build_step():
    for s in ("stone", "wood", "grass", "dirt", "snow", "water", "metal"):
        for i in range(6):
            name, x = step(s, i)
            save("step", name, x, 0.7)


# ---------------------------------------------------------------- surroundings: seamless loops

def loopify(x, xf=1.0):
    """make x loop: its tail is faded into its head"""
    k = int(xf * SR)
    body = x[:-k].copy()
    w = np.linspace(0, 1, k)
    body[:k] = body[:k] * w + x[-k:] * (1 - w)
    return body


def bird(rng):
    kind = rng.integers(0, 4)
    if kind == 0:   # a two-note whistle
        a = chirp(rng.uniform(2200, 3200), rng.uniform(2600, 3600), 0.12, rng)
        b = chirp(rng.uniform(1800, 2600), rng.uniform(1600, 2400), 0.16, rng)
        x = np.r_[a * env(len(a), 0.01, 0.05), np.zeros(int(0.05 * SR)), b * env(len(b), 0.01, 0.08)]
    elif kind == 1:   # a trill
        parts = []
        f = rng.uniform(3000, 4500)
        for k in range(int(rng.integers(5, 12))):
            c = chirp(f, f * 0.8, 0.035, rng); parts += [c * env(len(c), 0.003, 0.02), np.zeros(int(0.015 * SR))]
        x = np.concatenate(parts)
    elif kind == 2:   # a warble
        d = rng.uniform(0.3, 0.6); n = int(d * SR); tt = t_axis(d)[:n]
        f = rng.uniform(2000, 3000) * (1 + 0.15 * np.sin(2 * np.pi * rng.uniform(8, 16) * tt))
        x = np.sin(2 * np.pi * np.cumsum(f) / SR) * env(n, 0.03, 0.1)
    else:   # a cuckoo-like call, far off
        a = chirp(700, 680, 0.18, rng); b = chirp(560, 540, 0.25, rng)
        x = np.r_[a * env(len(a), 0.02, 0.06), np.zeros(int(0.08 * SR)), b * env(len(b), 0.02, 0.1)] * 0.6
    return x


def amb(kind, d=20.0):
    rng = rng_for("amb_" + kind)
    n = int((d + 1.0) * SR)
    x = np.zeros(n)
    tt = np.arange(n) / SR
    slow = lambda rate, depth: 1 + depth * np.interp(tt, np.linspace(0, tt[-1], int(tt[-1] * rate) + 2), rng.uniform(-1, 1, int(tt[-1] * rate) + 2))
    if kind == "rain_light":
        x += highpass(noise(n, rng), 2500) * 0.25 * slow(0.3, 0.2)
        for k in range(int(d * 40)):   # drops
            place(x, click(rng, rng.uniform(2000, 6000), 8, 0.02, rng.uniform(0.05, 0.25)), rng.uniform(0, d + 1))
    elif kind == "rain_heavy":
        x += bandpass(noise(n, rng), 600, 9000) * 0.6 * slow(0.2, 0.25)
        x += lowpass(noise(n, rng, 0.6), 300) * 0.4
        for k in range(int(d * 120)):
            place(x, click(rng, rng.uniform(1500, 6000), 6, 0.015, rng.uniform(0.05, 0.2)), rng.uniform(0, d + 1))
    elif kind == "wind":
        w = noise(n, rng, 0.0)
        g = slow(0.15, 0.6)
        x += bandpass(w, 200, 1200) * g * 0.8
        x += resonate(w, 400 * slow(0.1, 0.4).mean(), 60) * g * 0.15   # a whistle
    elif kind == "blizzard":
        w = noise(n, rng)
        x += bandpass(w, 300, 3000) * slow(0.4, 0.7) * 1.0 + highpass(noise(n, rng), 4000) * 0.3 * slow(0.6, 0.5)
    elif kind == "forest_day":
        x += bandpass(noise(n, rng), 200, 1500) * 0.06 * slow(0.2, 0.5)   # leaves
        t = 0.0
        while t < d:
            place(x, bird(rng) * rng.uniform(0.15, 0.5), t); t += rng.uniform(0.6, 2.5)
    elif kind == "forest_night":
        # crickets: pulsed tones
        for c in range(3):
            f = rng.uniform(3800, 5200); rate = rng.uniform(14, 22)
            gate = (np.sin(2 * np.pi * rate * tt + rng.uniform(0, 6)) > 0.3) * (np.sin(2 * np.pi * rng.uniform(0.3, 0.6) * tt) > -0.2)
            x += np.sin(2 * np.pi * f * tt) * lowpass(gate.astype(float), 200) * 0.06
        t = rng.uniform(2, 6)
        while t < d:   # an owl
            for k, (f, dd) in enumerate([(420, 0.25), (400, 0.18), (390, 0.35)]):
                c = chirp(f, f * 0.95, dd, rng); place(x, lowpass(c, 900) * env(len(c), 0.04, 0.1) * 0.25, t + k * 0.35)
            t += rng.uniform(7, 14)
    elif kind == "town":
        # a murmuring crowd: many far-off babbles, low-passed
        for k in range(int(d * 2.2)):
            kind2 = rng.choice(list(FOLK))
            f0, size, breath, rough = FOLK[kind2]
            b = syllables(rng, int(rng.integers(3, 8)), f0 * rng.uniform(0.9, 1.1), size, rough, breath, pitch_var=0.15)
            place(x, lowpass(b, 1800) * rng.uniform(0.04, 0.12), rng.uniform(0, d))
        t = rng.uniform(1, 4)
        while t < d:   # a distant hammer on an anvil
            for k in range(int(rng.integers(2, 5))):
                place(x, click(rng, 1800, 80, 0.25, 0.08), t + k * 0.55)
                place(x, click(rng, 2700, 80, 0.2, 0.04), t + k * 0.55)
            t += rng.uniform(5, 11)
        t = rng.uniform(2, 8)
        while t < d:   # a cart rolls by
            cd = 2.5; cn = int(cd * SR)
            place(x, lowpass(noise(cn, rng, 0.5), 500) * np.sin(np.linspace(0, np.pi, cn)) * 0.25, t)
            t += rng.uniform(9, 16)
        x += lowpass(noise(n, rng), 600) * 0.03
    elif kind == "dungeon":
        x += lowpass(noise(n, rng, 0.8), 150) * 0.3 * slow(0.1, 0.4)   # the deep air
        t = 0.0
        while t < d:   # drips into pools
            f = rng.uniform(800, 1600)
            c = chirp(f, f * 2.2, 0.06, rng) * env(int(0.06 * SR), 0.001, 0.05)
            place(x, reverb(c, 0.7, 0.5) * rng.uniform(0.1, 0.3), t); t += rng.uniform(0.7, 3.0)
        t = rng.uniform(4, 9)
        while t < d:   # a far moan through the halls
            m = utter(rng, rng.uniform(70, 110), [(0, 1), (0.5, 1.1), (1, 0.8)], ["u", "o", "u"], 2.2, 1.4, 0.3, 0.6)
            place(x, reverb(lowpass(m, 700), 0.8, 0.6) * 0.06, t); t += rng.uniform(9, 15)
    elif kind == "cave":
        w = noise(n, rng)
        x += bandpass(w, 80, 500) * slow(0.08, 0.6) * 0.5 + resonate(w, 180, 20) * 0.02 * slow(0.1, 0.5)
        t = 0.0
        while t < d:
            f = rng.uniform(900, 2000)
            c = chirp(f, f * 1.8, 0.05, rng) * env(int(0.05 * SR), 0.001, 0.04)
            place(x, reverb(c, 0.9, 0.6) * rng.uniform(0.08, 0.2), t); t += rng.uniform(0.4, 2.0)
        t = rng.uniform(3, 8)
        while t < d:   # a pebble falls
            for k in range(int(rng.integers(2, 5))):
                place(x, click(rng, rng.uniform(1200, 2500), 10, 0.04, 0.1), t + k * rng.uniform(0.08, 0.2))
            t += rng.uniform(6, 12)
    elif kind == "stream":
        x += bandpass(noise(n, rng), 300, 4000) * 0.35 * slow(0.5, 0.2)
        for k in range(int(d * 25)):
            f = rng.uniform(500, 2500)
            place(x, chirp(f, f * rng.uniform(1.3, 2.0), 0.03, rng) * env(int(0.03 * SR), 0.002, 0.02) * 0.08, rng.uniform(0, d + 1))
    elif kind == "sea":
        wave = 0.5 + 0.5 * np.sin(2 * np.pi * tt / 6.5) ** 3
        x += lowpass(noise(n, rng), 900) * (0.2 + 0.8 * np.clip(wave, 0, 1)) * 0.6
        x += highpass(noise(n, rng), 3000) * np.clip(np.roll(wave, int(0.7 * SR)), 0, 1) ** 4 * 0.2   # foam hiss
    elif kind == "fire":
        x += lowpass(noise(n, rng, 0.5), 400) * 0.3 * slow(1.0, 0.4)
        for k in range(int(d * 18)):
            place(x, click(rng, rng.uniform(1500, 5000), 5, 0.01, rng.uniform(0.05, 0.4)), rng.uniform(0, d + 1))
    elif kind == "plains":
        x += bandpass(noise(n, rng), 150, 900) * 0.25 * slow(0.12, 0.6)
        t = 1.0
        while t < d:
            place(x, bird(rng) * rng.uniform(0.06, 0.2), t); t += rng.uniform(2.5, 6)
    elif kind == "swamp":
        t = 0.0
        while t < d:   # frogs
            f = rng.uniform(250, 450)
            for k in range(int(rng.integers(2, 5))):
                c = chirp(f, f * 0.9, 0.07, rng) * np.sign(np.sin(2 * np.pi * 35 * t_axis(0.07)[:int(0.07 * SR)]))
                place(x, lowpass(c, 1500) * env(len(c), 0.005, 0.03) * 0.25, t + k * 0.11)
            t += rng.uniform(0.6, 2.5)
        x += lowpass(noise(n, rng), 600) * 0.05
        for k in range(int(d * 2)):
            place(x, chirp(200, 420, 0.08, rng) * env(int(0.08 * SR), 0.005, 0.06) * 0.1, rng.uniform(0, d))   # bubbles
    return loopify(x, 1.0)


AMB = ["rain_light", "rain_heavy", "wind", "blizzard", "forest_day", "forest_night", "town", "dungeon", "cave", "stream",
       "sea", "fire", "plains", "swamp"]


def build_amb():
    for k in AMB:
        save("amb", k, amb(k), 0.6, loop=True)


# ---------------------------------------------------------------- one-shots: thunder, doors, chests, gates

def fx(kind, i):
    name = "%s_%d" % (kind, i)
    rng = rng_for(name)
    if kind == "thunder":
        d = rng.uniform(3.5, 6.0); n = int(d * SR)
        crack = highpass(noise(int(0.25 * SR), rng), 800) * env(int(0.25 * SR), 0.002, 0.2)
        roll = lowpass(noise(n, rng, 0.3), 220) * curve([(0, 0.2), (0.08, 1.0), (0.4, 0.6), (1, 0)], n)
        x = np.zeros(n); place(x, crack * (0.9 if i % 2 == 0 else 0.2), 0); x += roll * 2.0
        return name, reverb(x, 0.9, 0.3)
    if kind == "door_open" or kind == "door_close":
        d = 0.9; n = int(d * SR); x = np.zeros(n)
        f = rng.uniform(250, 420)
        cr = chirp(f, f * rng.uniform(0.7, 1.3), 0.6, rng)
        place(x, np.sign(cr) * lowpass(np.abs(np.sin(2 * np.pi * 30 * t_axis(0.6))), 2000) * env(int(0.6 * SR), 0.05, 0.2) * 0.15, 0)
        if kind == "door_close":
            place(x, click(rng, 140, 4, 0.25, 1.2), 0.55)
            place(x, lowpass(noise(int(0.1 * SR), rng), 600) * env(int(0.1 * SR), 0.002, 0.09), 0.55)
        else: place(x, click(rng, 900, 20, 0.05, 0.4), 0.0)   # the latch
        return name, reverb(x, 0.3, 0.15)
    if kind == "gate":   # a heavy gate: chains, wood and a deep thud
        d = 2.2; n = int(d * SR); x = np.zeros(n)
        for k in range(int(rng.integers(12, 22))):
            place(x, click(rng, rng.uniform(1800, 3600), 40, 0.08, 0.15), rng.uniform(0, 1.5))
        place(x, lowpass(noise(int(1.6 * SR), rng, 0.6), 300) * env(int(1.6 * SR), 0.2, 0.5) * 0.8, 0.1)
        place(x, click(rng, 70, 3, 0.4, 2.0), 1.6)
        return name, reverb(x, 0.6, 0.25)
    if kind == "chest_open":
        d = 0.7; n = int(d * SR); x = np.zeros(n)
        place(x, click(rng, 1200, 30, 0.06, 0.5), 0.0)
        cr = chirp(rng.uniform(300, 500), rng.uniform(200, 300), 0.4, rng)
        place(x, np.sign(cr) * env(int(0.4 * SR), 0.05, 0.15) * 0.08, 0.05)
        place(x, click(rng, 180, 5, 0.2, 0.8), 0.45)
        return name, x
    if kind == "waystone":   # a waystone wakes
        d = 2.0; n = int(d * SR); tt = t_axis(d)[:n]; x = np.zeros(n)
        base = rng.uniform(180, 240)
        for k, m in enumerate((1, 1.5, 2, 3)):
            x += np.sin(2 * np.pi * base * m * tt) * env(n, 0.3 + 0.1 * k, 0.8) / (k + 1)
        x += lowpass(noise(n, rng, 0.5), 200) * env(n, 0.05, 0.5) * 0.5
        return name, reverb(x, 0.7, 0.4)
    if kind == "splash":
        d = 0.8; n = int(d * SR); x = np.zeros(n)
        place(x, bandpass(noise(int(0.4 * SR), rng), 300, 5000) * env(int(0.4 * SR), 0.005, 0.35), 0)
        for k in range(8):
            f = rng.uniform(600, 1800)
            place(x, chirp(f, f * 1.8, 0.05, rng) * env(int(0.05 * SR), 0.002, 0.04) * 0.3, rng.uniform(0.1, 0.6))
        return name, x
    raise ValueError(kind)


FX = [("thunder", 6), ("door_open", 3), ("door_close", 3), ("gate", 2), ("chest_open", 3), ("waystone", 2), ("splash", 4)]


def build_fx():
    for k, m in FX:
        for i in range(m):
            name, x = fx(k, i)
            save("fx", name, x, 0.85)


if __name__ == "__main__":
    for g, f in (("mon", build_mon), ("folk", build_folk), ("step", build_step), ("amb", build_amb), ("fx", build_fx)):
        if ONLY and g not in ONLY: continue
        f()
        print(g, len(MANIFEST.get(g, [])), flush=True)
    mp = os.path.join(OUT, "sounds.json")
    old = json.load(open(mp)) if os.path.exists(mp) else {}
    old.update(MANIFEST)
    json.dump(old, open(mp, "w"), indent=0)
    print("SOUNDS DONE", sum(len(v) for v in old.values()))
