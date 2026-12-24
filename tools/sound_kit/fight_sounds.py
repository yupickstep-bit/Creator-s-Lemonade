"""Creator's Lemonade fight sounds: what you hear when something tries to kill you (owner, 23 Dec 2026: "I want every
battle even regular monsters to feel important and like its deadly", "i want fights to feel immersive"). Built on the
sound kit's own synthesizer, sounds.py: no samples, no AI. Every sound is laid up from layers, as a real one is: a dry
crack in the first few milliseconds, a body that falls, something loose (grit, cloth, mail, spit), and the stone round you.

    python3 tools/sound_kit/fight_sounds.py [<out dir> [name ...]]      (assets/sounds; all of LIST)
    python3 tools/sound_kit/fight_sounds.py <out dir> check [name ...]  measures what is there, and how far apart the warnings are

Writes <out>/fight/<name>_<n>.ogg and the group "fight" in <out>/sounds.json; every other group is left as it is.
Every sound is seeded from its own name, so a rebuild makes the same sounds.
"""
import json, multiprocessing, os, subprocess, sys
import numpy as np
from scipy import signal
from scipy.ndimage import gaussian_filter, minimum_filter1d
sys.dont_write_bytecode = True   # leave no __pycache__ beside the tools
import sounds as K   # takes the out folder from the same argument as this script
from sounds import (SR, bandpass, chirp, click, curve, glottal, highpass, lowpass, place, resonate, rng_for, t_axis,
                    vowel_filter)

# name: how many, how loud (dB as ears weigh it, over the loudest tenth of a second), and
#   ! a blow, its loud part is at the very start    | it builds and stops dead    o it loops
LIST = {
    "swing_light": (5, -17, ""), "swing_heavy": (5, -14, ""), "claw": (4, -12.5, "!"), "bite": (4, -12.5, "!"),
    "hurt_flesh": (5, -12, "!"), "hurt_heavy": (4, -10, "!"), "hurt_armor": (4, -11.5, "!"), "block": (4, -11, "!"),
    "parry": (3, -11.5, "!"),
    "slam": (4, -9.5, "!"), "crack": (4, -11.5, "!"), "debris": (4, -17, "!"), "spike": (4, -11, "!"),
    "blast_small": (4, -10, "!"), "blast": (4, -9, "!"), "blast_big": (3, -8.5, "!"),
    "fire_cast": (3, -12, ""), "fire_fly": (2, -14, ""), "fire_hit": (4, -11, "!"), "fire_breath": (1, -13, "o"),
    "ice_cast": (3, -16, ""), "ice_hit": (4, -12, "!"), "zap": (4, -14, "!"), "shock_hit": (4, -10, "!"),
    "void_cast": (3, -13, "|"), "void_hit": (4, -11, "!"), "hex": (3, -17, ""), "holy_cast": (2, -15, ""),
    "holy_hit": (3, -11.5, "!"),
    "acid_spit": (3, -15, "!"), "acid_hit": (4, -13, "!"), "sizzle": (3, -18, ""), "web_shot": (3, -15, "!"),
    "web_hit": (3, -14, "!"),
    "screech": (3, -11.5, ""), "wail": (3, -14.5, ""),
    "beam_charge": (2, -14, "|"), "beam": (3, -10.5, "!"), "rune_draw": (2, -15.5, ""), "rune_burst": (3, -11, "!"),
    "mine_set": (2, -16, "!"), "mine_click": (2, -15, "!"),
    "tell": (6, -15, ""), "notice": (5, -18.5, ""),
    "body_light": (4, -15, "!"), "body_heavy": (4, -11.5, "!"), "heart": (2, -17, ""), "breath": (5, -19, ""),
    # one warning for each kind of attack, learned by ear (owner, 23 Dec 2026: "Each attack has its own clear windup pose and sound")
    "cue_quick": (3, -15, ""), "cue_combo": (3, -14.5, ""), "cue_heavy": (3, -13, "|"), "cue_gap": (3, -14, "!"),
    "cue_around": (3, -15, ""), "cue_shove": (3, -14, ""),
    "cue_beast_quick": (3, -14.5, ""), "cue_beast_heavy": (3, -13, "|"), "cue_beast_gap": (3, -16, "|"), "cue_beast_around": (3, -14.5, ""),
    "cue_stone_quick": (3, -13.5, ""), "cue_stone_heavy": (3, -12, "|"), "cue_stone_step": (3, -11.5, "!"),
    "cue_wet_quick": (3, -15, ""), "cue_wet_heavy": (3, -14, "|"), "cue_bone_quick": (3, -15, ""), "cue_bone_heavy": (3, -14, "|"),
    "cue_cast": (3, -14.5, "|"), "cue_throw": (3, -15, ""),
    "poise_break": (3, -10, "!"), "phase_roar": (3, -9, ""), "swing_huge": (3, -12, ""),
    "horn_varrowmark": (2, -10, ""), "horn_saelith": (2, -11.5, ""),   # the two crowns of the Yornlands, before a war band marches
}
PEAK = 0.85   # the fx group's


# ---------------------------------------------------------------- layers

def size(d):
    return int(d * SR)


def hiss(rng, d):
    return rng.standard_normal(size(d))


def lerp(a, b, u):
    return a + (b - a) * u


def spread(i):
    """two numbers 0..1 that keep the variants of a sound well apart: one for pitch, one for length"""
    return (0.2 + i * 0.618) % 1, (0.5 + i * 0.755) % 1


def full(x):
    return x / (np.abs(x).max() + 1e-9)


def mix(rng, d, *layers, lean=0.45):
    """lay sounds over each other: (sound, gain, start in seconds), each first brought to full level. The balance leans
    a little another way every time (by up to `lean` octaves of level), so no two variants are made alike"""
    x = np.zeros(size(d))
    for s, gain, at in layers: place(x, full(s) * gain * 2 ** rng.uniform(-lean, lean), at)
    return x


def fall(d, tau, a=0.0004):
    """up within a seconds, then dying away by itself"""
    t = t_axis(d)
    return np.clip(t / a, 0, 1) * np.exp(-np.maximum(0, t - a) / tau)


def swell(d, at, up, down):
    """a hump round the moment `at`, with its own way up and way down"""
    t = t_axis(d) - at
    return np.exp(-(t / np.where(t < 0, up, down)) ** 2)


def drift(rng, n, hz, loop=False):
    """a slow random wander, -1..1, changing its mind hz times a second"""
    k = max(4, int(n / SR * hz) + 2)
    y = rng.uniform(-1, 1, k)
    if loop: y[-1] = y[0]
    u = np.linspace(0, k - 1, n, endpoint=not loop)
    j = np.minimum(u.astype(int), k - 2); f = u - j; f = f * f * (3 - 2 * f)
    return y[j] * (1 - f) + y[j + 1] * f


def hump(F, c, w):
    """a band round c Hz, w octaves to each side; as loud high up as low down"""
    return np.exp(-0.5 * (np.log2(F / c) / w) ** 2) * np.sqrt(500 / F)


def paint(rng, x, mag, roll=0.0, nf=256):
    """x through a filter drawn freely over time: mag(T, F) is how much of pitch F passes at the moment T. With roll,
    every band swells and sinks on its own, as fire, smoke and torn air do"""
    f, t, Z = signal.stft(np.pad(x, nf), SR, nperseg=nf, noverlap=nf * 3 // 4)
    T, F = np.meshgrid(np.clip(t - nf / SR, 0, len(x) / SR), np.maximum(f, 25.0))
    M = mag(T, F)
    if roll:
        b = gaussian_filter(rng.standard_normal(M.shape), (max(1.0, nf / 110), 0.013 * SR * 4 / nf))
        M = M * np.exp(roll * b / b.std())
    return signal.istft(Z * M, SR, nperseg=nf, noverlap=nf * 3 // 4)[1][nf:nf + len(x)]


def burst(rng, d, lo, hi, tau, a=0.0004):
    return bandpass(hiss(rng, d), lo, hi) * fall(d, tau, a)


def snap(rng, tau=0.0016, lo=300, hi=9500):
    """the first moment of any blow: a broad dry crack"""
    x = hiss(rng, 0.03) * fall(0.03, tau, 0.0001)
    x[0] = 3.0 * rng.choice([-1, 1])
    return bandpass(x, lo, hi)


def thump(rng, d, f0, f1, drop, tau, grit=0.5, push=1.0):
    """a struck mass: its note falls from f0 to f1 within about `drop` seconds and is soon gone; what goes on after is
    the thing shaking, not a tone. push > 1 thickens it, so a small speaker carries it too"""
    t = t_axis(d)
    f = (f1 + (f0 - f1) * np.exp(-t / drop)) * (1 + 0.09 * drift(rng, len(t), 34))
    note = np.tanh(push * np.sin(2 * np.pi * np.cumsum(f) / SR)) / np.tanh(push) * np.exp(-t / tau - (t / (2.2 * tau)) ** 2)
    shake = full(bandpass(hiss(rng, d), f1 * 0.7, f1 * 2.6)) * np.exp(-t / (tau * 1.1))
    return note + grit * (shake + full(lowpass(hiss(rng, d), f0 * 2.5)) * np.exp(-t / (tau * 0.4)))


def modes(rng, d, fs, taus, amps, split=0.004):
    """a struck thing's own notes, each a near pair that beats, as in anything not perfectly round or even"""
    t = t_axis(d); x = np.zeros(len(t))
    for f, tau, a in zip(fs, taus, amps):
        for s in (-1, 1):
            g = f * (1 + s * split * rng.uniform(0.3, 1))
            if g < SR * 0.46: x += a * np.exp(-t / (tau * rng.uniform(0.75, 1.2))) * np.sin(2 * np.pi * g * t + rng.uniform(0, 6.28))
    return x


def metal(rng, d, f0, k, ring, dull=0.25, beat=0.005):
    """a plate, a rim or a blade: many uneven notes, the high ones dying first; dull < 0 is bright steel"""
    fs = f0 * np.r_[1, 1 + np.cumsum(rng.uniform(0.3, 1.4, k - 1))]
    return modes(rng, d, fs, ring * (f0 / fs) ** 0.6, rng.uniform(0.3, 1, k) * (f0 / fs) ** dull, beat)


def stone(rng, s):
    """one stone landing, from a grain (s 0) to a block (1): a dead clack with no ring to it"""
    f = 5000 * 0.055 ** s * rng.uniform(0.75, 1.3); d = 0.014 + 0.09 * s
    fs = f * np.r_[1, rng.uniform(1.2, 3.8, 4)]
    x = modes(rng, d, fs, (0.0016 + 0.012 * s) * (f / fs) ** 0.5, [1, 0.7, 0.6, 0.45, 0.35], 0.02)
    return full(x) + 0.8 * full(burst(rng, d, f * 0.5, f * 3.5, 0.0009 + 0.005 * s, 0.0002))


def ice(rng, s):
    """one splinter of ice or glass, small (0) or large (1): thin, high and cold"""
    f = 7600 * 0.24 ** s * rng.uniform(0.8, 1.2); tau = 0.006 + 0.03 * s * rng.uniform(0.6, 1.4)
    fs = f * np.r_[1, rng.uniform(1.25, 3.1, 4)]
    return full(modes(rng, tau * 5, fs, tau * (f / fs) ** 0.8, [1, 0.8, 0.6, 0.5, 0.3], 0.004)) + 0.5 * full(burst(rng, tau * 5, 2500, 9500, 0.0012))


def spill(rng, d, k, lo, hi, first, wait, piece=stone):
    """k pieces come down from `first` on, small ones more often than big ones; each bounces till it lies still"""
    x = np.zeros(size(d))
    for _ in range(k):
        s = lerp(lo, hi, rng.random() ** 1.7); a = (0.22 + 0.78 * s) * rng.uniform(0.35, 1)
        t = first + rng.exponential(wait); gap = rng.uniform(0.04, 0.13) * (0.6 + 0.8 * s)
        while t < d - 0.02 and a > 0.03 and gap > 0.007:
            place(x, piece(rng, s) * a, t)
            t += gap; gap *= rng.uniform(0.42, 0.72); a *= rng.uniform(0.35, 0.65)
    return x


def crackle(rng, d, rate, tau, lo, hi, wild=1.7):
    """a rain of tiny snaps, `rate` a second (points over time); a few stand far out above the rest"""
    n = size(d)
    r = np.interp(np.linspace(0, 1, n), *zip(*rate))
    hits = (rng.random(n) < r / SR) * np.minimum(rng.pareto(wild, n) + 0.25, 7)
    return bandpass(signal.lfilter([1], [1, -np.exp(-1 / (tau * SR))], hits) * rng.standard_normal(n), lo, hi)


def creak(rng, d, rate, tones, bw=90, jitter=0.3):
    """stick and slip: leather, ice, a stretched web, a bow on a thick string. `rate`: slips a second (points over
    time); `tones`: what rattles with it"""
    n = size(d)
    r = np.interp(np.linspace(0, 1, n), *zip(*rate)) * (1 + jitter * drift(rng, n, 45))
    slips = np.diff(np.floor(np.cumsum(r) / SR), prepend=0.0) * rng.uniform(0.3, 1, n)
    src = signal.lfilter([1], [1, -np.exp(-1 / (0.0007 * SR))], slips) * (1 + 0.9 * rng.standard_normal(n))
    return sum(resonate(src, f, bw * (1 + 0.6 * k)) * 0.8 ** k for k, f in enumerate(tones))


def wet(rng, d, k, lo=230, hi=1500):
    """spit, blood and slime: bubbles closing under a sucking noise"""
    x = np.zeros(size(d))
    for _ in range(k):
        f = lo * (hi / lo) ** rng.random(); b = rng.uniform(0.008, 0.03)
        place(x, chirp(f, f * rng.uniform(1.15, 1.9), b, rng) * fall(b, b * 0.3, 0.001) * rng.uniform(0.3, 1) ** 2, rng.uniform(0, max(0.001, d - b)))
    w = drift(rng, size(d), 22)
    suck = paint(rng, hiss(rng, d), lambda T, F: hump(F, lo * 2.2 * 2.0 ** (1.1 * np.interp(T, t_axis(d), w)), 0.3), 1.1)
    return (full(x) * 0.8 + full(suck) * 0.7) * np.clip((d - t_axis(d)) / (d * 0.45), 0, 1) ** 1.5


def rustle(rng, d, k, lo=1100, hi=6500):
    """cloth moving: a few soft swishes, each with its own brightness"""
    x = np.zeros(size(d))
    for _ in range(k):
        w = rng.uniform(0.035, 0.1); c = lo * (hi / lo) ** rng.random()
        place(x, bandpass(hiss(rng, w), c * 0.55, c * 1.7) * swell(w, w * 0.3, w * 0.15, w * 0.3) * rng.uniform(0.4, 1), max(0, d - w) * rng.random() ** 1.6)
    return x


def breathe(rng, d, vowels, throat, at, up, down, ragged=0.3):
    """air through a mouth, no voice in it"""
    x = signal.lfilter([1, -0.85], [1], vowel_filter(hiss(rng, d), vowels, throat, bw=(170, 230, 340)))   # breath is bright: no chest in it
    return full(highpass(x, 180)) * swell(d, at, up, down) * (1 + ragged * drift(rng, size(d), 24))


def room(rng, x, rt=0.35, much=0.2, dark=1700):
    """the stone round you: a few early slaps, then a tail that loses its highs first"""
    t = t_axis(rt); w = hiss(rng, rt)
    ir = highpass(lowpass(w, dark), 90) * np.exp(-6.9 * t / rt) + 0.5 * highpass(w, dark) * np.exp(-6.9 * t / (rt * 0.4))
    ir[:size(0.006)] = 0
    ir /= np.sqrt((ir ** 2).sum())
    for at in rng.uniform(0.007, 0.045, 6): ir[size(at)] += rng.choice([-1, 1]) * rng.uniform(0.12, 0.35)
    return x + much * signal.fftconvolve(x, ir)[:len(x)]


def drive(x, g):
    """pushed until it thickens (at four times the rate, so no false notes appear)"""
    return signal.resample_poly(np.tanh(signal.resample_poly(full(x), 4, 1) * g), 1, 4)[:len(x)]


# ---------------------------------------------------------------- blades, claws and what they strike

def swing_light(rng, i):
    p, q = spread(i)
    d = lerp(0.23, 0.34, q); x = np.zeros(size(d))
    for k in range(3 if i in (2, 4) else 1):   # two of the five are a claw: three edges, one behind the other
        o = d * 0.28 + k * rng.uniform(0.012, 0.018); c = lerp(420, 800, p) * (1 + 0.28 * k)
        def edge(T, F):
            v = np.exp(-((T - o) / np.where(T < o, d * 0.15, d * 0.26)) ** 2)   # how fast it goes
            return hump(F, c * (0.45 + 1.3 * v), 0.38) * v ** 1.4 + 0.5 * hump(F, 4300 * (0.45 + 0.7 * v), 0.7) * v ** 3 + 0.3 * hump(F, 170, 0.7) * v
        x += paint(rng, hiss(rng, d), edge, 0.55)
    return mix(rng, d, (x, 1, 0), (rustle(rng, d * 0.8, 3), 0.1, 0))


def swing_heavy(rng, i):
    p, q = spread(i)
    d = lerp(0.46, 0.66, q); o = d * 0.32; c = lerp(150, 270, p); turn = lerp(17, 11, q); ph = rng.uniform(0, 6)
    def club(T, F):
        v = np.exp(-((T - o) / np.where(T < o, d * 0.17, d * 0.27)) ** 2)
        tumble = 1 + 0.4 * np.sin(2 * np.pi * turn * T + ph)   # the head turns over in the air
        return (hump(F, c * (0.5 + 0.9 * v), 0.55) * v ** 1.3 + 0.9 * hump(F, 72, 0.5) * v + 0.3 * hump(F, 1700 * (0.4 + 0.8 * v), 0.8) * v ** 3) * tumble
    x = paint(rng, hiss(rng, d), club, 0.6, 512)
    grip = creak(rng, 0.13, [(0, 80), (1, 150)], [480, 1050, 1900], 170, 0.5) * swell(0.13, 0.05, 0.03, 0.04)
    scales = crackle(rng, d, [(0, 60), (0.35, 900), (1, 60)], 0.002, 900, 4500) * swell(d, o, d * 0.15, d * 0.2)
    return mix(rng, d, (drive(x, 1.3), 1, 0), (grip, 0.09, 0), (scales, 0.16 if i in (1, 4) else 0.03, 0))   # two of them are a tail


def rip(rng, d, c):
    """cloth and hide tearing: hundreds of small snaps, slower and duller as it goes"""
    s = crackle(rng, d, [(0, 2400), (1, 600)], 0.0009, c * 0.45, c * 2.4)
    h = bandpass(hiss(rng, d), c * 0.45, c * 1.6)
    return (s / s.std() + 0.6 * h / h.std()) * fall(d, d * 0.3, 0.0008)


def claw(rng, i):
    p, q = spread(i)
    gap = lerp(0.038, 0.066, q); c = lerp(2500, 1450, p); d = 0.19 + 2 * gap; L = []
    for k in range(3):
        at = k * gap * rng.uniform(0.92, 1.08); g = (1, 0.8, 0.95)[k]
        L += [(snap(rng, 0.0012), 0.6 * g, at), (rip(rng, 0.09 + 0.05 * (k == 2), c * (1 - 0.13 * k)), 0.95 * g, at),
              (thump(rng, 0.13, 240 - 25 * k, 104, 0.014, 0.024), 0.62 * g, at)]
    return room(rng, mix(rng, d, *L, (wet(rng, 0.14, 9), 0.2, 2 * gap + 0.015)), 0.2, 0.14)


def bite(rng, i):
    p, q = spread(i)
    d = lerp(0.3, 0.44, q); jaw = lerp(1.0, 0.52, p); teeth = np.zeros(size(0.09))
    for k in range(6):   # the rows don't meet all at once
        f = jaw * rng.uniform(1000, 3300)
        place(teeth, modes(rng, 0.06, f * np.array([1, 1.62, 2.37]), [0.007, 0.004, 0.003], [1, 0.7, 0.5], 0.01) * (1 if k == 0 else rng.uniform(0.3, 0.8)), 0 if k == 0 else rng.uniform(0.002, 0.016))
    crunch = crackle(rng, 0.12, [(0, 420), (1, 40)], 0.0022, 420 * jaw, 3600) * fall(0.12, 0.05, 0.004)
    maw = breathe(rng, 0.2, ["@", "u"], 1.2 / jaw, 0.05, 0.04, 0.07)
    x = mix(rng, d, (snap(rng), 0.75, 0), (teeth, 1, 0), (thump(rng, 0.2, 290 * jaw, 122 * jaw, 0.014, 0.034), 0.75, 0),
            (crunch, 0.4, 0.012), (wet(rng, 0.2, 15, 260 * jaw, 1500), 0.34, 0.03), (maw, 0.13, 0.08))
    return room(rng, x, 0.2, 0.13)


def hurt_flesh(rng, i):
    p, q = spread(i)
    d = lerp(0.32, 0.5, q); f = lerp(1.1, 0.74, p)
    chest = modes(rng, 0.16, np.array([176, 251, 388]) * f, [0.03, 0.02, 0.011], [1, 0.7, 0.4], 0.02)
    x = mix(rng, d, (snap(rng, 0.0014, 350, 6500), 0.45, 0), (burst(rng, 0.09, 210, 1900 * f, 0.0095), 0.85, 0),
            (thump(rng, 0.3, 230 * f, 86 * f, 0.018, 0.045), 0.9, 0), (chest, 0.6, 0), (rustle(rng, 0.2, 4), 0.2, 0.008),
            (breathe(rng, d - 0.04, ["@", "a", "u"], lerp(0.95, 1.25, p), 0.07, 0.045, lerp(0.07, 0.13, q)), 0.24, 0.035),
            (burst(rng, 0.15, 110, 800 * f, 0.014, 0.003), 0.34 if i % 2 else 0.05, lerp(0.1, 0.15, p)))   # every other one rocks you back
    return room(rng, x, lerp(0.25, 0.45, q), 0.16)


def hurt_heavy(rng, i):
    p, q = spread(i)
    d = lerp(0.52, 0.68, q); f = lerp(1.08, 0.84, p); bone = np.zeros(size(0.1))
    for k in range(3 + i % 2):   # something in you gives
        place(bone, modes(rng, 0.05, rng.uniform(650, 1900) * np.array([1, 1.73, 2.6]), [0.006, 0.004, 0.0025], [1, 0.8, 0.5], 0.02) * rng.uniform(0.5, 1), 0.001 + 0.013 * k * rng.uniform(0.6, 1.4))
    x = mix(rng, d, (snap(rng, 0.0022, 250, 7500), 0.6, 0), (burst(rng, 0.12, 150, 1500 * f, 0.015), 0.9, 0),
            (thump(rng, d, 180 * f, 52 * f, 0.026, 0.11, 0.5, 2.0), 1.05, 0), (bone, 0.5, 0),
            (modes(rng, 0.25, np.array([128, 187, 305]) * f, [0.05, 0.035, 0.016], [1, 0.8, 0.4], 0.02), 0.6, 0),
            (rustle(rng, 0.3, 5), 0.15, 0.01), (breathe(rng, 0.34, ["a", "@", "u"], lerp(1.05, 1.35, p), 0.09, 0.05, 0.12), 0.17, 0.06))
    return room(rng, x, 0.3, 0.14)


def hurt_armor(rng, i):
    p, q = spread(i)
    d = lerp(0.36, 0.56, q); f = lerp(1.15, 0.78, p); mail = np.zeros(size(0.3))
    for _ in range(55):   # rings of mail, most of them in the first moment
        place(mail, click(rng, rng.uniform(2300, 8200), rng.uniform(14, 40), 0.03) * rng.uniform(0.2, 1), rng.exponential(0.045))
    plate = metal(rng, 0.3, 330 * f, 17, 0.05) + 0.5 * metal(rng, 0.3, 710 * f, 11, 0.032)
    x = mix(rng, d, (snap(rng, 0.0016), 0.85, 0), (burst(rng, 0.08, 500, 5200, 0.007), 0.6, 0), (drive(plate, 1.5), 0.75, 0),
            (thump(rng, 0.3, 225 * f, 84 * f, 0.02, 0.05), 0.9, 0), (mail, 0.34, 0.001), (rustle(rng, 0.2, 2), 0.08, 0.03),
            (metal(rng, 0.16, 560 * f, 9, 0.022), 0.2, lerp(0.022, 0.04, q)),   # the plate comes back against its straps
            (metal(rng, 0.2, 420 * f, 12, 0.03), 0.34 if i % 2 else 0.08, lerp(0.075, 0.11, p)), (breathe(rng, 0.3, ["@", "u"], 1.15, 0.08, 0.05, 0.09), 0.12, 0.05))
    return room(rng, x, lerp(0.3, 0.5, q), 0.2, 2300)


def block(rng, i):
    p, q = spread(i)
    d = lerp(0.42, 0.62, q); f = lerp(1.12, 0.8, p)
    plank = modes(rng, 0.3, np.array([168, 257, 384, 531, 722, 1010, 1430]) * f * rng.uniform(0.95, 1.05, 7),
                  [0.05, 0.044, 0.034, 0.026, 0.018, 0.012, 0.008], [1, 0.95, 0.85, 0.65, 0.5, 0.4, 0.3], 0.012)
    rim = metal(rng, 0.4, 780 * f, 13, 0.075)
    x = mix(rng, d, (snap(rng, 0.002), 0.85, 0), (burst(rng, 0.09, 220, 3000, 0.009), 0.75, 0), (drive(plank, 1.4), 1, 0),
            (thump(rng, 0.3, 190 * f, 78 * f, 0.02, 0.05), 0.65, 0), (rim, 0.26, 0),
            (metal(rng, 0.25, 1130 * f, 9, 0.04), 0.13, lerp(0.014, 0.028, q)),   # the boss rattles a moment later
            (crackle(rng, 0.14, [(0, 500), (1, 30)], 0.0016, 1100, 6500), 0.24, 0.003),
            (creak(rng, 0.16, [(0, 170), (1, 60)], [430, 980, 1700], 150, 0.5) * fall(0.16, 0.06, 0.02), 0.09, 0.04),
            (burst(rng, 0.12, 170, 1300 * f, 0.013), 0.42 if i % 2 else 0.08, lerp(0.06, 0.1, p)))   # every other one knocks back on the arm
    return room(rng, x, lerp(0.35, 0.55, q), 0.24)


def parry(rng, i):
    p, q = spread(i)
    d = lerp(0.46, 0.62, q); f = lerp(0.82, 1.3, p); run = lerp(0.07, 0.14, q); t = t_axis(run)
    slide = paint(rng, hiss(rng, run), lambda T, F: (hump(F, (2300 + 2600 * T / run) * f, 0.2) + 0.8 * hump(F, (5200 + 3300 * T / run) * f, 0.2)) * np.exp(-T / (run * 0.45)), 0.9)
    slide *= 0.55 + 0.45 * np.sin(2 * np.pi * np.cumsum(lerp(230, 420, p) * (1 + 0.25 * drift(rng, len(t), 60))) / SR)   # edge chatters on edge
    x = mix(rng, d, (snap(rng, 0.0014, 700, 10500), 1, 0), (burst(rng, 0.06, 1500, 9500, 0.007), 0.7, 0), (metal(rng, d, 830 * f, 20, lerp(0.09, 0.13, q), -0.3, 0.012), 0.62, 0),
            (metal(rng, d, 1370 * f, 16, 0.085, -0.2, 0.014), 0.5, 0.0012), (slide, 0.62, 0.003), (thump(rng, 0.14, 280, 125, 0.012, 0.024), 0.5, 0),
            (snap(rng, 0.001, 1500, 10500), 0.5 if i % 2 else 0.1, lerp(0.045, 0.08, p)), (metal(rng, 0.3, 1640 * f, 12, 0.06, -0.2, 0.014), 0.4 if i % 2 else 0.1, lerp(0.045, 0.08, p)))   # the edges touch twice
    return room(rng, drive(x, 1.3), lerp(0.35, 0.55, q), 0.22, 3000)


# ---------------------------------------------------------------- the ground

def dust(rng, d, tau):
    return paint(rng, hiss(rng, d), lambda T, F: hump(F, 3600, 1.0) * np.exp(-T / tau), 0.5) * np.clip(t_axis(d) / 0.03, 0, 1)


def quake(rng, d, f, tau):
    """the ground itself: a rumble that shudders"""
    x = paint(rng, hiss(rng, d), lambda T, F: (hump(F, f, 0.55) + 0.35 * hump(F, f * 3, 0.6)) * np.exp(-T / tau), 0.7, 1024)
    return x * (1 + 0.45 * drift(rng, size(d), 17))


def slam(rng, i):
    p, q = spread(i)
    d = lerp(0.95, 1.3, q); f = lerp(1.2, 0.76, p)
    x = mix(rng, d, (snap(rng, 0.0024, 200, 9000), 0.8, 0), (burst(rng, 0.3, 90, 1100 * f, 0.042), 1.15, 0), (burst(rng, 0.12, 700, 5200, 0.013), 0.7, 0),
            (thump(rng, d, 170 * f, 46 * f, 0.032, lerp(0.12, 0.17, q), 0.6, 2.4), 1.0, 0), (quake(rng, d, 66 * f, 0.24), 0.55, 0),
            (stone(rng, 0.95), 0.6, 0.001), (spill(rng, d, 7 + i, 0.5, 0.92, 0.07, 0.1), 0.75, 0), (spill(rng, d, 60, 0.0, 0.45, 0.04, 0.2), 0.45, 0),
            (dust(rng, d, 0.24), 0.13, 0.01))
    return room(rng, x, 0.55, 0.2, 1300)


def split(rng, d, k, f):
    """stone giving way: a string of breaks, thick at first, then single ticks running off through the rock"""
    x = np.zeros(size(d)); t = 0.0
    for j in range(k):
        a = (0.88 ** j) * rng.uniform(0.45, 1) if j else 1.0
        place(x, (burst(rng, 0.04, 350 * f, 9000, rng.uniform(0.0008, 0.0035), 0.0001) + 0.6 * np.r_[stone(rng, rng.uniform(0.15, 0.6)), np.zeros(size(0.1))][:size(0.04)]) * a, t)
        t += 0.0025 * 1.24 ** j * rng.exponential(1.0) + 0.0008
        if t > d - 0.03: break
    return x


def crack(rng, i):
    p, q = spread(i)
    d = lerp(0.5, 0.78, q); f = lerp(1.2, 0.75, p)
    slab = modes(rng, 0.25, np.array([213, 331, 497, 742]) * f, [0.03, 0.022, 0.015, 0.01], [1, 0.8, 0.6, 0.4], 0.02)
    x = mix(rng, d, (snap(rng, 0.0018, 250, 10500), 1, 0), (split(rng, d, 26, f), 1, 0), (slab, 0.75, 0), (thump(rng, 0.35, 170 * f, 68 * f, 0.02, 0.055), 0.6, 0),
            (spill(rng, d, 14, 0.05, 0.6, 0.1, 0.14), 0.32, 0), (dust(rng, d, 0.14), 0.06, 0.005))
    return room(rng, x, 0.5, 0.24, 2000)


def debris(rng, i):
    p, q = spread(i)
    d = lerp(0.62, 1.0, q); top = lerp(0.72, 0.95, p)
    x = mix(rng, d, (stone(rng, top * 0.8), 0.8, 0), (stone(rng, 0.45), 0.7, 0.004), (spill(rng, d, 16, 0.3, top, 0.0, d * 0.22), 1, 0), (spill(rng, d, 48, 0.0, 0.4, 0.0, d * 0.25), 0.5, 0),
            (burst(rng, 0.3, 90, 420, 0.07), 0.4, 0), (dust(rng, d, d * 0.3), 0.09, 0))
    return room(rng, x, 0.35, 0.16, 2200)


def spike(rng, i):
    p, q = spread(i)
    d = lerp(0.62, 0.86, q); f = lerp(1.15, 0.78, p); gap = lerp(0.05, 0.085, q)
    L = [(snap(rng, 0.003, 220, 9000), 0.8, 0), (thump(rng, 0.45, 160 * f, 54 * f, 0.026, 0.085, 0.6, 2.0), 0.85, 0), (split(rng, 0.2, 14, f), 0.7, 0)]
    for k in range(3 + i % 2):   # blade after blade grinds up through the floor, and each stops dead
        up = 0.085 + 0.012 * k; at = k * gap
        g = paint(rng, hiss(rng, up), lambda T, F: (hump(F, (330 + 1500 * T / up) * f * (1 + 0.16 * k), 0.75) + 0.3 * hump(F, 4200, 0.6)) * (0.4 + T / up), 1.0)
        g *= 0.45 + 0.55 * np.abs(signal.sawtooth(2 * np.pi * np.cumsum((70 + 16 * k) * (1 + 0.4 * drift(rng, size(up), 70))) / SR))
        L += [(burst(rng, 0.08, 160 * f, 2600 * f, 0.012), 0.75, at), (g, 0.95, at), (stone(rng, 0.7 - 0.06 * k), 0.75, at + up * 0.93)]
    x = mix(rng, d, *L, (spill(rng, d, 34, 0.0, 0.55, 0.1, 0.17), 0.42, 0), (dust(rng, d, 0.2), 0.08, 0.02), (quake(rng, d, 70 * f, 0.14), 0.35, 0))
    return room(rng, x, 0.45, 0.2, 1700)


# ---------------------------------------------------------------- explosions

def explode(rng, d, f, tau, rumble, grit, echo):
    """the air cracks, the pressure follows, and the tail rolls away off the walls, losing its highs as it goes"""
    t = t_axis(d); T0 = 0.0045 / f
    wave = (1 - t / T0) * np.exp(-1.2 * t / T0)   # pressure jumps, then drops below the still air
    body = paint(rng, hiss(rng, d), lambda T, F: hump(F, 420 * f, 2.2) / (1 + (F / (260 * f + 9000 * np.exp(-T / (tau * 0.32)))) ** 4)
                 * np.exp(-T / (1.35 * tau * (300 / np.maximum(F, 60)) ** 0.28)), 0.48 if echo > 1 else 0.3, 512)
    roll = quake(rng, d, 58 * f, rumble) * (1 - np.exp(-t / 0.03))
    L = [(snap(rng, 0.0035, 200, 10500), 0.9, 0), (wave, 0.8, 0), (body, 1.7, 0), (thump(rng, d, 145 * f, 39 * f, 0.045, tau * 0.75, 0.6, 2.4), 0.8, 0), (roll, 0.62 if echo > 1 else 0.35, 0)]
    first = body[:size(0.1)] * fall(0.1, 0.03)
    for k in range(echo):   # it comes back off the walls, duller each time
        L.append((lowpass(first, 2200 / (k + 1)), (0.42 if echo > 1 else 0.25) * 0.72 ** k, (0.07 + 0.095 * k) * rng.uniform(0.85, 1.2) / f ** 0.5))
    L += [(spill(rng, d, grit, 0.0, 0.6, 0.08, d * 0.2), 0.26, 0), (crackle(rng, d, [(0, 500), (0.3, 160), (1, 10)], 0.0014, 1200, 8000) * fall(d, d * 0.3), 0.13, 0.02)]
    return room(rng, drive(mix(rng, d, *L), 1.7), min(0.8, d * 0.5), 0.2, 1200)


def blast_small(rng, i):
    p, q = spread(i)
    return explode(rng, lerp(0.54, 0.68, q), lerp(1.7, 1.2, p), 0.085, 0.11, 14, 1)


def blast(rng, i):
    p, q = spread(i)
    return explode(rng, lerp(1.25, 1.5, q), lerp(1.1, 0.8, p), 0.19, 0.34, 34, 3)


def blast_big(rng, i):
    p, q = spread(i)
    d = lerp(2.1, 2.45, q); f = lerp(0.78, 0.6, p)
    fire = flames(rng, d, lambda T: np.exp(-((T - 0.2) / np.where(T < 0.2, 0.1, 0.42)) ** 2), 0.8)   # the ball of fire opens after the crack
    return mix(rng, d, (explode(rng, d, f, 0.33, 0.6, 60, 5), 1, 0), (fire, 0.4, 0))


# ---------------------------------------------------------------- fire and ice

def flames(rng, d, amp, f=1.0, flap=0.85):
    """fire moving fast: a deep torn roar with a dry edge that grows with it. It flaps; nothing in it is steady"""
    def mag(T, F):
        a = amp(T)
        return a * (hump(F, 105 * f, 0.7) + 0.95 * hump(F, 380 * f, 0.8) + 0.5 * a * hump(F, 1900 * f, 1.1))
    return paint(rng, hiss(rng, d), mag, flap, 512) * (1 + 0.35 * drift(rng, size(d), 26))


def embers(rng, d, rate):
    return crackle(rng, d, rate, 0.0013, 900, 8500, 1.5)


def fire_cast(rng, i):
    p, q = spread(i)
    suck = lerp(0.24, 0.36, q); d = suck + lerp(0.55, 0.68, p); f = lerp(1.15, 0.85, p); u = t_axis(suck) / suck
    inn = paint(rng, hiss(rng, suck), lambda T, F: hump(F, 260 * f * 7.0 ** (T / suck), 0.55) + 0.25 * hump(F, 5000, 0.7), 0.5) * u ** 2.2
    out = d - suck
    whump = flames(rng, out, lambda T: np.exp(-T / (out * 0.36)), f)
    return room(rng, mix(rng, d, (inn, 0.42, 0), (thump(rng, 0.4, 130 * f, 52 * f, 0.05, 0.1, 0.8, 1.6) * np.clip(t_axis(0.4) / 0.006, 0, 1), 0.62, suck),
                         (whump, 1.25, suck - 0.006), (burst(rng, 0.2, 300, 5000, 0.03, 0.006), 0.4, suck), (embers(rng, out, [(0, 260), (0.4, 90), (1, 20)]), 0.24, suck)), 0.35, 0.14)


def fire_fly(rng, i):
    p, q = spread(i)
    d = lerp(0.66, 0.78, q); o = d * lerp(0.34, 0.46, p)
    def ball(T, F):   # it comes at you bright and high, and goes away dull and low
        c = lerp(1.15, 0.9, p) * (1.25 - 0.55 / (1 + np.exp(-(T - o) / 0.05))); v = np.exp(-((T - o) / np.where(T < o, d * 0.24, d * 0.3)) ** 2)
        return v * (hump(F, 120 * c, 0.6) + hump(F, 460 * c, 0.75) + 0.5 * v * hump(F, 2300 * c, 0.9))
    x = paint(rng, hiss(rng, d), ball, 0.55, 512)
    x *= 0.7 + 0.3 * np.sin(2 * np.pi * np.cumsum(lerp(24, 31, p) * (1 + 0.3 * drift(rng, size(d), 12))) / SR)
    return mix(rng, d, (drive(x, 1.4), 1, 0), (embers(rng, d, [(0, 60), (0.45, 300), (1, 60)]) * swell(d, o, d * 0.25, d * 0.3), 0.22, 0))


def fire_hit(rng, i):
    p, q = spread(i)
    d = lerp(0.7, 0.92, q); f = lerp(1.25, 0.85, p)
    x = mix(rng, d, (snap(rng, 0.0026, 250, 8500), 0.7, 0), (burst(rng, 0.2, 180, 4200, 0.022), 0.8, 0), (thump(rng, 0.45, 175 * f, 60 * f, 0.03, 0.075, 0.6, 1.8), 0.72, 0),
            (flames(rng, d, lambda T: np.exp(-T / (d * 0.27)), f, 0.55), 1.4, 0), (embers(rng, d, [(0, 420), (0.3, 200), (1, 25)]), 0.34, 0.01),
            (paint(rng, hiss(rng, d), lambda T, F: hump(F, 1300 * f + 4500 * np.exp(-T / 0.06), 0.8) * np.exp(-T / 0.14), 0.7), 0.55, 0))
    return room(rng, x, 0.4, 0.16)


def fire_breath(rng, i):
    """a roaring jet, three seconds that meet their own beginning: every part of it is made round, so there is no seam"""
    n = 3 * SR; f = np.maximum(np.fft.rfftfreq(n, 1 / SR), 1.0); x = np.zeros(n)
    for c, g in ((52, 0.55), (90, 0.95), (155, 1), (270, 1), (460, 0.95), (800, 0.8), (1400, 0.6), (2400, 0.42), (4100, 0.3), (7000, 0.2)):
        band = np.fft.irfft(np.fft.rfft(rng.standard_normal(n)) * hump(f, c, 0.45), n)
        x += g * band / band.std() * np.exp(0.42 * drift(rng, n, 9 + c ** 0.45, True))   # every band flaps on its own
    x *= 1 + 0.22 * drift(rng, n, 13, True)
    hits = (rng.random(n) < 110 / SR) * np.minimum(rng.pareto(1.6, n) + 0.3, 6)
    spit = np.tile(hits, 2); spit = signal.lfilter([1], [1, -np.exp(-1 / (0.0013 * SR))], spit) * np.tile(rng.standard_normal(n), 2)
    x = full(x) + 0.35 * full(bandpass(spit, 1000, 8500)[n:])
    return drive(np.tile(x, 3), 1.6)[n:2 * n]


def ice_cast(rng, i):
    p, q = spread(i)
    d = lerp(0.72, 0.95, q); f = lerp(1.2, 0.85, p); n = size(d)
    frost = paint(rng, hiss(rng, d), lambda T, F: (hump(F, 5200 * f, 0.6) + 0.35 * hump(F, 1500 * f, 0.7)) * (0.1 + (T / d) ** 1.5), 0.5)
    ticks = np.zeros(n)
    for _ in range(60): place(ticks, ice(rng, rng.uniform(0, 0.55)) * rng.uniform(0.1, 1) ** 2, d * rng.random() ** 0.55 * 0.95)
    groan = creak(rng, d, [(0, 26), (0.5, 60), (0.85, 190), (1, 260)], [700 * f, 1900 * f, 3300 * f], 900, 0.8)   # the sheet tightens: its creak climbs
    groan = paint(rng, groan, lambda T, F: (hump(F, 480 * f * 4.2 ** (T / d), 0.24) + 0.6 * hump(F, 1350 * f * 3.1 ** (T / d), 0.2) + 0.12) / np.sqrt(500 / F), 0.7) * curve([(0, 0.3), (0.3, 0.9), (0.6, 0.5), (0.88, 1), (1, 0.1)], n)
    shut = lerp(0.8, 0.87, p) * d
    return room(rng, mix(rng, d, (frost, 0.34, 0), (ticks, 0.5, 0), (groan, 0.8, 0), (split(rng, 0.13, 10, 1.5), 0.75, shut), (thump(rng, 0.12, 190 * f, 110 * f, 0.02, 0.025), 0.35, shut)), 0.4, 0.2, 3500)


def ice_hit(rng, i):
    p, q = spread(i)
    d = lerp(0.62, 0.88, q); f = lerp(1.15, 0.85, p); shards = np.zeros(size(d))
    for _ in range(50): place(shards, ice(rng, rng.uniform(0.05, 1.45)) * rng.uniform(0.25, 1), rng.exponential(0.022))
    x = mix(rng, d, (snap(rng, 0.0022, 500, 10800), 1, 0), (split(rng, 0.12, 9, 1.7), 0.8, 0), (shards, 0.95, 0.0005), (thump(rng, 0.25, 210 * f, 88 * f, 0.016, 0.04, 0.4), 0.7, 0),
            (burst(rng, 0.1, 900, 6500, 0.014), 0.5, 0), (spill(rng, d, 22, 0.1, 1.2, 0.06, 0.16, ice), 0.5, 0), (spill(rng, d, 7, 0.3, 0.7, 0.03, 0.09), 0.4, 0),
            (paint(rng, hiss(rng, d), lambda T, F: hump(F, 6500, 0.5) * np.exp(-T / 0.13), 0.7), 0.13, 0))
    return room(rng, x, 0.35, 0.16, 3500)


# ---------------------------------------------------------------- lightning, void, curse and light

def arcs(rng, d, rate, hum):
    """electricity: torn strings of sparks, most of them on the beat of a low uneven buzz, cutting out and catching again"""
    n = size(d); gate = np.zeros(n); t = 0.0
    while t < d:
        on = rng.uniform(0.012, 0.06); gate[size(t):size(t + on)] = rng.uniform(0.45, 1); t += on + rng.exponential(0.012)
    ph = np.cumsum(hum * (1 + 0.12 * drift(rng, n, 35))) / SR
    beat = np.maximum(0, np.sin(2 * np.pi * ph)) ** 5
    hits = (rng.random(n) < np.interp(np.linspace(0, 1, n), *zip(*rate)) * (beat * 2.4 + 0.12) * gate / SR) * np.minimum(rng.pareto(1.5, n) + 0.3, 7)
    sparks = highpass(signal.lfilter([1], [1, -np.exp(-1 / (0.00045 * SR))], hits) * rng.standard_normal(n), 1100)
    buzz = bandpass((signal.sawtooth(2 * np.pi * ph) * (0.6 + 0.7 * rng.standard_normal(n)) + beat * 2) * gate, 180, 3200)
    return full(sparks) + 0.45 * full(buzz)


def zap(rng, i):
    p, q = spread(i)
    d = lerp(0.3, 0.42, q); hum = lerp(88, 135, p)
    x = mix(rng, d, (snap(rng, 0.0009, 900, 10800), 1, 0), (arcs(rng, d, [(0, 5200), (0.3, 3200), (1, 500)], hum) * fall(d, d * 0.42), 1, 0),
            (burst(rng, 0.05, 1500, 9500, 0.006), 0.6, 0), (thump(rng, 0.12, 260, 120, 0.012, 0.022), 0.35, 0))
    return room(rng, x, 0.2, 0.12, 4000)


def shock_hit(rng, i):
    p, q = spread(i)
    d = lerp(0.62, 0.85, q); f = lerp(1.15, 0.85, p); tear = np.zeros(size(0.16)); t = 0.0
    while t < 0.13:   # the sky tears before it booms
        place(tear, burst(rng, 0.02, 500, 10500, rng.uniform(0.0006, 0.003), 0.0001) * rng.uniform(0.35, 1) * np.exp(-t / 0.07), t); t += rng.exponential(0.0042) + 0.0006
    x = mix(rng, d, (snap(rng, 0.0028, 300, 10800), 1, 0), (tear, 1, 0), (paint(rng, hiss(rng, d), lambda T, F: hump(F, 700, 1.8) / (1 + (F / (300 + 9500 * np.exp(-T / 0.05))) ** 4) * np.exp(-T / 0.13), 0.6), 1.2, 0),
            (thump(rng, 0.5, 160 * f, 52 * f, 0.03, 0.09, 0.7, 2.0), 0.65, 0), (arcs(rng, d, [(0, 3500), (0.5, 1800), (1, 200)], 104 * f) * fall(d, d * 0.3, 0.02), 0.62, 0.02))
    return room(rng, drive(x, 1.4), 0.6, 0.22, 2000)


def hollow(rng, d, f, k=6):
    """something empty and very large: narrow bands of noise that never settle into a chord"""
    x = np.zeros(size(d))
    for j, r in enumerate((1, 1.43, 1.94, 2.77, 3.86, 5.31, 7.2, 9.7)[:k]):
        y = resonate(hiss(rng, d + 0.3), f * r, 5 + 4 * j)[size(0.3):]; x += y[:len(x)] / y.std() * 0.82 ** j
    return x


def void_cast(rng, i):
    p, q = spread(i)
    d = lerp(0.8, 1.1, q); f = lerp(54, 40, p); s = d - 0.045
    x = mix(rng, s, (hollow(rng, s, f, 8), 1, 0), (metal(rng, s, 143 * f / 45, 12, 0.3), 0.2, 0), (paint(rng, hiss(rng, s), lambda T, F: hump(F, 260 + 1500 * np.exp(-T / 0.08), 0.9), 1.0, 512), 0.5, 0))
    x = room(rng, x * np.exp(-t_axis(s) / (s * 0.24)), 0.5, 0.35, 900)[::-1]   # a deep blow and its echo, run backwards
    return mix(rng, d, (drive(x, 1.5), 1, 0), (thump(rng, 0.045, 150, 55, 0.012, 0.016, 0.5), 0.8, s - 0.001), (snap(rng, 0.001, 300, 5000), 0.3, s - 0.001))


def void_hit(rng, i):
    p, q = spread(i)
    d = lerp(0.72, 0.92, q); f = lerp(1.15, 0.8, p); s = lerp(0.1, 0.15, q); u = t_axis(s) / s
    suck = paint(rng, hiss(rng, s), lambda T, F: hump(F, 180 * f * 8.0 ** (T / s), 0.6), 0.6) * u ** 1.8
    after = d - s
    x = mix(rng, d, (snap(rng, 0.002, 200, 7000), 0.75, 0), (thump(rng, 0.2, 190 * f, 70 * f, 0.014, 0.035, 0.5), 1, 0), (burst(rng, 0.06, 150, 1800, 0.009), 0.6, 0), (suck, 0.6, 0.004),
            (thump(rng, after, 125 * f, 45 * f, 0.05, 0.13, 0.6, 2.2), 0.8, s), (hollow(rng, after, 92 * f) * fall(after, 0.19, 0.004), 1.0, s),
            (modes(rng, after, np.array([187, 281, 433, 612]) * f, [0.12, 0.09, 0.06, 0.04], [1, 0.8, 0.5, 0.4], 0.015), 0.4, s))
    return room(rng, x, 0.7, 0.3, 700)


def whisper(rng, d, throat):
    """unvoiced syllables: breath through a mouth that keeps changing its shape"""
    x = np.zeros(size(d)); t = rng.uniform(0, 0.05)
    while t < d - 0.08:
        w = rng.uniform(0.07, 0.17); vs = list(rng.choice(["a", "e", "i", "o", "u", "@"], 2))
        place(x, breathe(rng, w, vs, throat, w * 0.35, w * 0.2, w * 0.35, 0.5) * rng.uniform(0.5, 1), t)
        if rng.random() < 0.6: place(x, burst(rng, 0.07, 3500, 8500, 0.02, 0.012) * 0.25, t + w * 0.8)   # s, sh
        t += w * rng.uniform(0.75, 1.2)
    return x


def hex(rng, i):
    p, q = spread(i)
    d = lerp(0.82, 1.05, q); n = size(d); f = lerp(610, 820, p); sick = np.zeros(n)
    for r in (1, 1.057, 1.41, 1.498, 2.13, 2.25, 3.2):   # notes too near each other, each a thread of breath
        y = resonate(hiss(rng, d + 0.1), f * r, 11)[size(0.1):][:n]; sick += y / y.std() / r ** 0.6 * (1 + 0.5 * drift(rng, n, 7))
    shape = curve([(0, 0.25), (0.12, 0.9), (0.45, 1), (1, 0.0)], n)
    x = mix(rng, d, (whisper(rng, d, 0.85) + 0.8 * whisper(rng, d, 1.25) + 0.7 * whisper(rng, d, 1.05)[::-1], 1, 0), (sick, 0.36, 0), (wet(rng, d, 26, 180, 900), 0.42, 0),
            (lowpass(hiss(rng, d), 140) * (1 + 0.8 * drift(rng, n, 6)), 0.35, 0))
    return room(rng, x * shape, 0.5, 0.3, 2500)


def toll(rng, d, f, ring):
    """a cast bell: its hum, the struck note, the minor third over it and the rest, every one split because no bell is round"""
    r = np.array([0.5, 1, 1.183, 1.506, 2, 2.514, 2.662, 3.011, 4.166, 5.433, 6.796, 8.215])
    return modes(rng, d, f * r, ring * np.array([0.9, 0.8, 0.85, 0.7, 0.75, 0.5, 0.45, 0.42, 0.34, 0.26, 0.2, 0.16]),
                 [0.35, 0.6, 0.85, 0.6, 1, 0.75, 0.8, 0.7, 0.65, 0.6, 0.5, 0.4], 0.011)


def glow(rng, d, amp, f=1.0):
    """light with weight to it: bright air that shivers"""
    return paint(rng, hiss(rng, d), lambda T, F: amp(T) * (hump(F, 3300 * f, 0.55) + 0.7 * hump(F, 7200 * f, 0.4) + 0.5 * hump(F, 900 * f, 0.8)), 0.5)


def holy_cast(rng, i):
    p, q = spread(i)
    d = lerp(0.85, 1.05, q); f = lerp(196, 233, p); n = size(d); at = d * 0.68; choir = np.zeros(n)
    for r in (1, 1.5, 2, 2.38, 3, 4.03):   # breath held on open fifths
        y = resonate(hiss(rng, d + 0.1), f * r, 7 + 3 * r)[size(0.1):][:n]; choir += y / y.std() / r ** 0.5
    back = toll(rng, at, f, 0.28)[::-1]
    return room(rng, mix(rng, d, (choir * swell(d, at, d * 0.36, d * 0.14), 0.6, 0), (back, 0.5, 0), (glow(rng, d, lambda T: np.exp(-((T - at) / np.where(T < at, d * 0.3, d * 0.13)) ** 2)), 0.75, 0),
                         (toll(rng, d - at, f, 0.12), 0.5, at), (snap(rng, 0.002, 400, 8000), 0.3, at), (thump(rng, 0.25, 140, 66, 0.03, 0.06), 0.55, at)), 0.6, 0.25, 3000)


def holy_hit(rng, i):
    p, q = spread(i)
    d = lerp(0.95, 1.25, q); f = lerp(262, 185, p)
    bell = drive((full(toll(rng, d, f, 0.22)) + 0.4 * full(metal(rng, d, f * 3.4, 14, 0.06))) * (1 + 0.3 * drift(rng, size(d), 45)), 1.8)   # the clapper's own clank
    x = mix(rng, d, (snap(rng, 0.0022, 400, 10500), 0.9, 0), (burst(rng, 0.12, 400, 6000, 0.012), 0.6, 0), (bell, 0.72, 0), (thump(rng, 0.4, 175, 66, 0.025, 0.07, 0.6, 1.5), 0.7, 0),
            (glow(rng, d, lambda T: np.exp(-T / 0.26), lerp(1.1, 0.9, p)), 1.0, 0), (crackle(rng, d, [(0, 700), (0.4, 120), (1, 10)], 0.001, 3000, 10000), 0.16, 0.01))
    return room(rng, x, 0.7, 0.24, 2600)


# ---------------------------------------------------------------- acid and web

def acid_spit(rng, i):
    p, q = spread(i)
    d = lerp(0.32, 0.46, q); f = lerp(1.2, 0.8, p); jet = d - 0.05
    hawk = creak(rng, 0.09, [(0, 75), (1, 130)], [520 * f, 1250 * f, 2300 * f], 190, 0.5) * fall(0.09, 0.04, 0.002)
    spurt = paint(rng, hiss(rng, jet), lambda T, F: (hump(F, (900 + 2600 * T / jet) * f, 0.6) + 0.5 * hump(F, 5200, 0.6)) * np.exp(-T / (jet * 0.33)), 0.95)
    return room(rng, mix(rng, d, (snap(rng, 0.0018, 250, 5500), 0.7, 0), (thump(rng, 0.12, 280 * f, 130 * f, 0.012, 0.022), 0.75, 0), (hawk, 0.7, 0), (spurt, 0.9, 0.012), (wet(rng, d * 0.8, 20, 380 * f, 2300), 0.6, 0.01)), 0.2, 0.12)


def fizz(rng, d, rate):
    """something being eaten: a crowd of tiny bubbles over a thin hiss"""
    return full(crackle(rng, d, rate, 0.0009, 1800, 10500, 1.9)) + 0.3 * full(paint(rng, hiss(rng, d), lambda T, F: hump(F, 5600, 0.7), 0.7))


def acid_hit(rng, i):
    p, q = spread(i)
    d = lerp(0.62, 0.84, q); f = lerp(1.2, 0.8, p)
    drops = np.zeros(size(d))
    for _ in range(14): place(drops, burst(rng, 0.03, 500 * f, 3500, rng.uniform(0.002, 0.007), 0.001) * rng.uniform(0.2, 1), 0.03 + rng.exponential(0.08))
    x = mix(rng, d, (snap(rng, 0.0016, 300, 7000), 0.6, 0), (burst(rng, 0.12, 330 * f, 2700 * f, 0.013), 1, 0), (thump(rng, 0.2, 200 * f, 82 * f, 0.016, 0.036, 0.4), 0.85, 0), (wet(rng, 0.26, 22, 260 * f, 1700), 0.75, 0.004),
            (drops, 0.45, 0), (fizz(rng, d, [(0, 3800), (0.35, 1900), (1, 250)]) * fall(d, d * 0.34, 0.03), 0.5, 0.012))
    return room(rng, x, 0.25, 0.12, 3000)


def sizzle(rng, i):
    p, q = spread(i)
    d = lerp(1.1, 1.3, q); n = size(d); f = lerp(1.2, 0.8, p)
    pits = np.zeros(n)
    for _ in range(9): place(pits, stone(rng, rng.uniform(0.0, 0.35)) * rng.uniform(0.3, 1), rng.uniform(0.05, d * 0.8))   # the floor gives, grain by grain
    x = mix(rng, d, (fizz(rng, d, [(0, 2600), (0.2, 3600), (0.7, 1700), (1, 300)]) * (1 + 0.45 * drift(rng, n, 11)), 0.85, 0), (wet(rng, d, 44, 130 * f, 620 * f), 0.75, 0), (pits, 0.3, 0))
    return room(rng, x * curve([(0, 0.35), (0.05, 1), (0.55, 0.75), (1, 0)], n), 0.25, 0.12, 3000)


def web_shot(rng, i):
    p, q = spread(i)
    d = lerp(0.3, 0.42, q); f = lerp(1.2, 0.82, p); z = lerp(0.12, 0.2, q)
    thread = creak(rng, z, [(0, 130), (0.5, 380), (1, 900)], [780 * f, 1650 * f, 3100 * f, 5200 * f], 260, 0.35) * swell(z, z * 0.4, z * 0.35, z * 0.4)   # it runs out faster and faster
    air = paint(rng, hiss(rng, d), lambda T, F: hump(F, (700 + 2600 * np.minimum(1, T / z)) * f, 0.5) * np.exp(-((T - z * 0.5) / (z * 0.55)) ** 2), 0.7)
    return room(rng, mix(rng, d, (snap(rng, 0.0014, 350, 7000), 0.75, 0), (thump(rng, 0.12, 240 * f, 105 * f, 0.012, 0.024), 0.8, 0), (thread, 0.7, 0.004), (air, 0.7, 0), (wet(rng, 0.13, 10, 420, 2000), 0.45, 0),
                         (snap(rng, 0.0012, 900, 7000), 0.35, z * 0.95)), 0.2, 0.12)


def web_hit(rng, i):
    p, q = spread(i)
    d = lerp(0.5, 0.68, q); f = lerp(1.2, 0.8, p); s = d * 0.72
    pull = creak(rng, s, [(0, 210), (0.35, 95), (0.75, 48), (1, 30)], [330 * f, 640 * f, 1230 * f, 2300 * f], 120, 0.5) * curve([(0, 0.5), (0.25, 1), (1, 0.15)], size(s))
    peel = crackle(rng, s, [(0, 900), (0.4, 420), (1, 90)], 0.0022, 600 * f, 4800, 1.6) * curve([(0, 0.4), (0.2, 1), (1, 0.2)], size(s))
    return room(rng, mix(rng, d, (snap(rng, 0.0015, 250, 5200), 0.55, 0), (burst(rng, 0.1, 190 * f, 1900 * f, 0.013), 1, 0), (thump(rng, 0.2, 190 * f, 84 * f, 0.016, 0.04, 0.4), 0.9, 0), (wet(rng, 0.2, 14, 240 * f, 1300), 0.55, 0.004),
                         (pull, 0.6, 0.03), (peel, 0.5, 0.02)), 0.22, 0.12)


# ---------------------------------------------------------------- voices that aren't human

def screech(rng, i):
    p, q = spread(i)
    d = lerp(0.52, 0.68, q); n = size(d); t = t_axis(d)[:n]; src = np.zeros(n); crack = lerp(0.36, 0.56, p)   # where the voice breaks
    f = lerp(1500, 2200, p) * curve([(0, 0.55), (0.07, 1.18), (crack - 0.04, 1.28), (crack, 0.86), (crack + 0.09, 1.2), (0.78, 0.96), (1, 0.48)], n)
    f *= 1 + 0.035 * np.sin(2 * np.pi * np.cumsum(lerp(23, 31, q) * (1 + 0.3 * drift(rng, n, 10))) / SR)
    wild = np.clip(0.45 + 0.9 * drift(rng, n, 11) + np.exp(-((t / d - crack) / 0.07) ** 2), 0, 1.4)   # it slips between a cry and plain noise
    for k in (1, 1.043, 0.956):   # a throat too small for the breath behind it
        ph = 2 * np.pi * np.cumsum(f * k * (1 + 0.03 * drift(rng, n, 130))) / SR
        src += np.sin(ph + (0.5 + 1.3 * wild) * np.sin(ph * 0.5) + (0.35 + 1.6 * wild) * full(lowpass(rng.standard_normal(n), 1100)))
    c = lambda T: np.interp(T, t, f)
    air = paint(rng, hiss(rng, d), lambda T, F: hump(F, c(T) * 1.5, 0.45) + 0.8 * hump(F, c(T) * 3, 0.4), 0.8)
    rasp = np.cumsum(lerp(92, 66, p) * (1 + 0.25 * drift(rng, n, 25))) / SR
    x = drive((full(src) + 0.55 * full(air)) * (0.3 + 0.7 * np.abs(np.sin(np.pi * rasp)) ** 0.7), 1.7)
    bend = 0.0011 + 0.0008 * np.sin(2 * np.pi * (3.2 + p) * t)   # the air bends: the sound slides over itself
    x = x + 0.7 * np.interp(t - bend, t, x)
    push = paint(rng, hiss(rng, d), lambda T, F: hump(F, 130, 0.6), 0.6, 512) * np.abs(np.sin(np.pi * rasp))
    return room(rng, mix(rng, d, (x * curve([(0, 0.3), (0.05, 1), (0.55, 0.85), (1, 0)], n), 1, 0), (push * swell(d, d * 0.2, d * 0.15, d * 0.35), 0.3, 0)), 0.4, 0.2, 3500)


def wail(rng, i):
    p, q = spread(i)
    d = lerp(1.3, 1.5, q); n = size(d); x = np.zeros(n); f0 = lerp(208, 268, p)
    way = (["u", "o", "a", "o", "u"], ["o", "a", "@", "u", "u"], ["u", "@", "a", "a", "o"])[i % 3]
    for k in (1, 1.031, 0.962, 1.075, 0.497):   # several, none of them agreeing
        c = curve([(0, 0.8 * rng.uniform(0.95, 1.05)), (rng.uniform(0.25, 0.4), rng.uniform(1.1, 1.22)), (0.7, rng.uniform(0.9, 1.0)), (1, rng.uniform(0.66, 0.8))], n) * (1 + 0.012 * drift(rng, n, 9))
        g = glottal(f0 * k * c, 0.2, 0.012, rng)
        x += vowel_filter(0.42 * g / g.std() + 0.75 * rng.standard_normal(n), way, 1.12, bw=(70, 120, 200)) * swell(d, d * rng.uniform(0.3, 0.45), d * 0.2, d * 0.28)
    cold = paint(rng, hiss(rng, d), lambda T, F: hump(F, 2600, 0.8) * np.exp(-((T / d - 0.4) / 0.25) ** 2), 0.8)
    return room(rng, mix(rng, d, (highpass(x, 130), 1, 0), (cold, 0.12, 0)), 0.9, 0.55, 1500)


# ---------------------------------------------------------------- beams, runes and mines

def beam_charge(rng, i):
    p, q = spread(i)
    d = 0.75; n = size(d); u = np.linspace(0, 1, n); x = np.zeros(n); f = lerp(58, 74, p) * 2 ** (1.35 * u ** 1.4)
    for k in (0.82, 0.93, 1.0, 1.09, 1.2):   # voices far apart that close on one note
        x += signal.sawtooth(2 * np.pi * np.cumsum(f * (1 + (k - 1) * (1 - u) ** 1.3) * (1 + 0.012 * drift(rng, n, 30))) / SR)
    x = x / x.std() + 0.55 * rng.standard_normal(n)
    x = paint(rng, x, lambda T, F: hump(F, 210 * 13.0 ** (T / d), 1.1 - 0.72 * T / d) + 0.22 * hump(F, 100, 0.6), 0.22)
    x *= 1 - 0.55 * (0.5 + 0.5 * np.sin(2 * np.pi * np.cumsum(lerp(8, 11, q) + 34 * u ** 2) / SR))   # it shivers faster as it tightens
    air = paint(rng, hiss(rng, d), lambda T, F: hump(F, 2500 + 4500 * T / d, 0.6), 0.6)
    return mix(rng, d, (drive(x * (0.06 + u ** 1.9), 1.6), 1, 0), (crackle(rng, d, [(0, 60), (0.6, 500), (1, 2600)], 0.0007, 1500, 10000) * (0.15 + u ** 1.5), 0.55, 0), (air * u ** 2.2, 0.3, 0))


def beam(rng, i):
    p, q = spread(i)
    d = lerp(0.46, 0.58, q); n = size(d); f = lerp(118, 82, p); t = t_axis(d)[:n]; x = np.zeros(n)
    for k in (1, 1.013, 0.985, 2.02):
        x += signal.sawtooth(2 * np.pi * np.cumsum(f * k * (1 + 0.35 * np.exp(-t / 0.03)) * (1 + 0.03 * drift(rng, n, 60))) / SR)
    x = (x / x.std() + 0.5) * (0.6 + 0.8 * rng.standard_normal(n))   # the hum torn to shreds
    sear = paint(rng, x, lambda T, F: hump(F, 1100 + 5200 * np.exp(-T / 0.12), 0.85) * np.exp(-T / 0.21) + 0.7 * hump(F, 420, 0.7) * np.exp(-T / 0.24), 0.7)
    return room(rng, mix(rng, d, (snap(rng, 0.0024, 300, 10800), 0.95, 0), (drive(sear, 2.0), 1.15, 0), (thump(rng, 0.35, 200, 68, 0.022, 0.06, 0.6, 1.6), 0.6, 0), (burst(rng, 0.12, 1500, 9500, 0.018), 0.55, 0),
                         (fizz(rng, d, [(0, 2600), (1, 300)]) * fall(d, d * 0.35, 0.02), 0.32, 0.02)), 0.4, 0.18, 2600)


def rune_draw(rng, i):
    p, q = spread(i)
    d = lerp(0.95, 1.1, q); n = size(d); end = d * 0.86; f = lerp(1.15, 0.85, p)
    def nib(T, F):   # a point of fire drags round the circle: nearer, farther, nearer
        c = (1500 + 700 * np.sin(2 * np.pi * T / end * 1.5 - 1.2)) * f
        return (hump(F, c, 0.33) + 0.7 * hump(F, c * 2.6, 0.3) + 0.4 * hump(F, 330 * f, 0.6)) * (T < end)
    drag = paint(rng, hiss(rng, d), nib, 1.0) * (0.5 + 0.5 * np.abs(drift(rng, n, 75)))
    low = hollow(rng, d, 52 * f, 4) * np.linspace(0.15, 1, n) ** 1.3 * (t_axis(d)[:n] < end)
    return room(rng, mix(rng, d, (drag * curve([(0, 0.35), (0.1, 0.8), (0.8, 1), (1, 0.7)], n), 0.9, 0), (embers(rng, d, [(0, 120), (0.8, 650), (1, 60)]), 0.55, 0), (low, 0.42, 0), (fizz(rng, d, [(0, 500), (0.85, 1900), (1, 100)]), 0.25, 0),
                         (stone(rng, 0.8), 0.8, end), (thump(rng, d - end, 120 * f, 60 * f, 0.02, 0.04), 0.8, end), (metal(rng, d - end, 520 * f, 8, 0.05), 0.14, end)), 0.4, 0.2)


def rune_burst(rng, i):
    p, q = spread(i)
    d = lerp(0.66, 0.9, q); f = lerp(1.15, 0.82, p); after = d - 0.03
    rise = paint(rng, hiss(rng, d), lambda T, F: (hump(F, 260 * f * 9.0 ** np.minimum(1, T / 0.2), 0.7) + 0.3 * hump(F, 5500, 0.6)) * np.exp(-T / 0.12), 0.9)   # it goes up, not out
    return room(rng, mix(rng, d, (snap(rng, 0.0026, 250, 10000), 0.85, 0), (split(rng, 0.2, 14, f), 0.6, 0), (thump(rng, 0.5, 145 * f, 52 * f, 0.035, 0.09, 0.6, 2.0), 0.75, 0), (rise, 1.3, 0),
                         (hollow(rng, after, 118 * f, 6) * fall(after, 0.14, 0.01), 0.7, 0.01), (embers(rng, d, [(0, 900), (0.3, 350), (1, 30)]), 0.36, 0.02), (spill(rng, d, 16, 0.0, 0.45, 0.12, 0.15), 0.22, 0)), 0.5, 0.2)


def ratchet(rng, clicks, gap, slow, f):
    """a wound spring: pawl over tooth, each click a little tighter than the last"""
    x = np.zeros(size(0.06 + clicks * gap * (1 + slow))); t = 0.0
    for k in range(clicks):
        c = np.r_[burst(rng, 0.03, 1200, 7500, 0.0012, 0.0002) * 0.8, np.zeros(size(0.03))]
        c[:size(0.05)] += sum(click(rng, f * r * (1 + 0.012 * k), 22, 0.05, 0.6)[:size(0.05)] for r in (0.42, 1, 1.71, 2.83))
        place(x, c * rng.uniform(0.7, 1), t); t += gap * (1 + slow * k / clicks) * rng.uniform(0.9, 1.1)
    return x


def mine_set(rng, i):
    p, q = spread(i)
    d = lerp(0.92, 1.1, q); f = lerp(1.15, 0.85, p); second = lerp(0.52, 0.62, q)
    return room(rng, mix(rng, d, (snap(rng, 0.0018, 300, 8000), 0.7, 0), (metal(rng, 0.35, 390 * f, 14, 0.055), 0.8, 0), (thump(rng, 0.25, 190 * f, 82 * f, 0.018, 0.05), 1, 0), (stone(rng, 0.65), 0.5, 0.002),
                         (metal(rng, 0.2, 610 * f, 9, 0.03), 0.35, 0.055), (stone(rng, 0.45), 0.3, 0.057),   # it rocks once
                         (ratchet(rng, 7, 0.021, 0.5, 1750 * f), 0.55, 0.24), (ratchet(rng, 8, 0.022, 0.8, 1880 * f), 0.65, second), (creak(rng, 0.2, [(0, 60), (1, 110)], [900, 2100], 120), 0.08, second)), 0.35, 0.16, 2800)


def mine_click(rng, i):
    p, q = spread(i)
    d = lerp(0.28, 0.34, q); f = lerp(1.15, 0.85, p); w = d - 0.05; n = size(w)
    ph = np.cumsum(np.linspace(62, 128, n) * (1 + 0.08 * drift(rng, n, 50))) / SR
    teeth = np.diff(np.floor(ph), prepend=0.0) * rng.uniform(0.5, 1, n)
    whirr = sum(resonate(signal.lfilter([1], [1, -0.93], teeth) * (1 + rng.standard_normal(n)), g * f, 150) for g in (1300, 2350, 3900)) + 0.02 * bandpass(rng.standard_normal(n), 900, 5000)
    return room(rng, mix(rng, d, (snap(rng, 0.0012, 500, 9500), 0.9, 0), (metal(rng, 0.14, 1050 * f, 11, 0.018), 0.8, 0), (thump(rng, 0.12, 230 * f, 110 * f, 0.012, 0.024), 0.8, 0),
                         (metal(rng, 0.1, 1900 * f, 8, 0.011), 0.55, 0.021), (whirr * swell(w, w * 0.45, w * 0.35, w * 0.4), 0.5, 0.035), (metal(rng, 0.05, 1450 * f, 8, 0.01), 0.4, d - 0.055)), 0.2, 0.12, 3000)


# ---------------------------------------------------------------- warnings, falls and your own body

def tell(rng, i):
    """the warning: iron dragged up, leather taking the strain, a breath in through teeth. One of the three leads"""
    p, q = spread(i)
    d = lerp(0.27, 0.4, q); n = size(d); lead = i % 3; g = lambda k: 1.0 if lead == k else 0.42; top = d * 0.8
    c = lerp(1150, 1750, p)
    iron = paint(rng, hiss(rng, d), lambda T, F: hump(F, c * (1 + 0.7 * T / d), 0.16) + 0.8 * hump(F, 2.41 * c * (1 + 0.6 * T / d), 0.14) + 0.4 * hump(F, 4.3 * c, 0.2), 1.0)
    iron *= 0.35 + 0.65 * np.abs(signal.sawtooth(2 * np.pi * np.cumsum(np.linspace(48, 105, n) * (1 + 0.35 * drift(rng, n, 60))) / SR))
    hide = creak(rng, d, [(0, 60), (0.6, 125), (1, 210)], [390, 830, 1540, 2600], 130, 0.6)
    teeth = paint(rng, hiss(rng, d), lambda T, F: hump(F, 3700 * (1 + 0.35 * T / d), 0.3) + 0.7 * hump(F, 6900, 0.35) + 0.25 * hump(F, 1500, 0.5), 0.35)
    rise = swell(d, top, d * 0.42, d * 0.075); low = lowpass(hiss(rng, d), 130)
    return mix(rng, d, (iron * rise, 0.85 * g(0), 0), (hide * swell(d, top * 0.8, d * 0.4, d * 0.14), 0.95 * g(1), 0), (teeth * rise ** 1.3, 0.8 * g(2), 0), (low * rise, 0.5, 0),
               (rustle(rng, d * 0.7, 3), 0.18, 0), (burst(rng, 0.05, 300, 2600, 0.008, 0.002), 0.3, 0))


def notice(rng, i):
    p, q = spread(i)
    d = lerp(0.86, 1.02, q); n = size(d); f = lerp(39, 55, p); at = lerp(0.02, 0.13, q)
    bow = creak(rng, d, [(0, f * 1.04), (0.25, f), (1, f * 0.9)], [f * 2.07, 187, 312, 540, 1130, 2100], 70, 0.13)
    bow = full(bow) + 0.8 * full(highpass(bow, 420))
    hair = paint(rng, hiss(rng, d), lambda T, F: hump(F, 1700, 0.8), 0.8) * (0.4 + 0.6 * np.abs(drift(rng, n, 60)))
    skin = lerp(94, 70, p)
    drum = modes(rng, 0.6, skin * np.array([1, 1.59, 2.14, 2.3, 2.65, 2.92]), [0.14, 0.09, 0.07, 0.05, 0.05, 0.04], [1, 0.8, 0.6, 0.5, 0.4, 0.3], 0.02) + 0.6 * full(burst(rng, 0.6, 120, 900, 0.012, 0.002))
    far = room(rng, np.r_[lowpass(drum, 520), np.zeros(size(0.2))], 0.8, 0.8, 420)
    return room(rng, mix(rng, d, (bow * swell(d, d * 0.42, d * 0.26, d * 0.3), 0.7, 0), (hair * swell(d, d * 0.42, d * 0.22, d * 0.25), 0.3, 0), (far, 0.8, at)), 0.6, 0.25, 900)


def fall_down(rng, d, f, heavy, knees, trunk, arms):
    """knees, then the trunk, then the arms"""
    def part(s, a, at):
        return [(burst(rng, 0.2, 100 * f, 1600 * f, 0.013 + 0.012 * s * (1 + heavy)), (0.75 + 0.35 * heavy) * a, at), (thump(rng, 0.4, (190 - 45 * heavy) * f, (78 - 30 * heavy) * f, 0.02, (0.035 + 0.04 * s) * (1 + 0.9 * heavy), 0.45), a, at),
                (snap(rng, 0.0015, 300, 5500), 0.32 * a, at)]
    L = part(0.4, 1.0, 0) + part(0.3, 0.5, knees) + part(1.0, 1.0, trunk) + part(0.2, 0.42, arms) + part(0.1, 0.28, arms + 0.06 * (1 + 0.5 * heavy))
    return mix(rng, d, *L, (rustle(rng, trunk + 0.18, 7 + 3 * heavy, 700, 5000), 0.2, 0.01), (rustle(rng, 0.2, 3), 0.12, arms), (breathe(rng, 0.3, ["a", "@", "u"], 1.1 + 0.5 * heavy, 0.05, 0.03, 0.09), 0.16, trunk + 0.01))


def body_light(rng, i):
    p, q = spread(i)
    d = lerp(0.6, 0.76, q); trunk = lerp(0.17, 0.26, q); arms = trunk + lerp(0.07, 0.12, p)
    x = fall_down(rng, d, lerp(1.15, 0.85, p), 0, lerp(0.035, 0.07, p), trunk, arms)
    gear = np.zeros(size(d))
    for _ in range(9): place(gear, click(rng, rng.uniform(1700, 5200), rng.uniform(10, 30), 0.04) * rng.uniform(0.2, 1), trunk + rng.exponential(0.06))
    return room(rng, x + 0.13 * full(gear), 0.3, 0.14)


def body_heavy(rng, i):
    p, q = spread(i)
    d = lerp(0.95, 1.2, q); trunk = lerp(0.25, 0.36, q); arms = trunk + lerp(0.11, 0.17, p); f = lerp(1.1, 0.82, p); late = d - trunk
    x = fall_down(rng, d, f, 1, lerp(0.06, 0.1, p), trunk, arms)
    x = x + mix(rng, d, (thump(rng, late, 120 * f, 42 * f, 0.04, 0.12, 0.6, 2.2), 0.5, trunk), (quake(rng, late, 60 * f, 0.22), 0.5, trunk), (spill(rng, late, 22, 0.0, 0.5, 0.05, 0.15), 0.24, trunk),
                (metal(rng, 0.25, 310 * f, 12, 0.035), 0.16, trunk + 0.004), (dust(rng, late, 0.2), 0.07, trunk))
    return room(rng, x, 0.45, 0.18, 1300)


def heart(rng, i):
    hard = i % 2
    d = (0.64, 0.5)[hard]; dub = (0.29, 0.205)[hard]; k = (1.0, 1.22)[hard]
    def beat(f, tau, a, at):
        return [(thump(rng, 0.35, f * 1.9 * k, f * k, 0.018, tau, 0.35, 1.4 + 1.6 * hard) * np.clip(t_axis(0.35) / 0.008, 0, 1), a, at),
                (burst(rng, 0.12, 95, 300 + 260 * hard, 0.014, 0.004), (0.3 + 0.3 * hard) * a, at)]
    rush = paint(rng, hiss(rng, d), lambda T, F: hump(F, 150, 0.5) * (np.exp(-((T - 0.09) / 0.05) ** 2) + 0.7 * np.exp(-((T - dub - 0.09) / 0.07) ** 2)), 0.5, 512)   # the blood between
    x = mix(rng, d, *beat(47, 0.062, 1, 0), *beat(58, 0.042, 0.72, dub), (rush, 0.22 + 0.14 * hard, 0))
    return lowpass(x, 420 + 500 * hard, 3)


def breath(rng, i):
    p, q = spread(i)
    d = lerp(0.72, 0.92, q); throat = lerp(0.98, 1.2, p); cut = d * lerp(0.4, 0.48, p); n = size(d)
    a, b = size(cut + 0.06) / SR, size(d - cut) / SR
    inn = breathe(rng, a, ["e", "i", "ae"], throat * 0.92, a * 0.62, a * 0.33, a * 0.16, 0.55)   # dragged in, bright, and it catches
    out = breathe(rng, b, ["a", "@", "u"], throat * 1.1, b * 0.22, b * 0.12, b * 0.38, 0.6)
    teeth = paint(rng, hiss(rng, d), lambda T, F: hump(F, 5200, 0.6), 0.6) * swell(d, cut * 0.6, cut * 0.3, cut * 0.2)
    if i % 2: return mix(rng, d, (out, 1, 0), (inn, 0.8, b - 0.05), (rustle(rng, d, 4), 0.06, 0))
    return mix(rng, d, (inn, 0.85, 0), (out, 1, cut), (teeth, 0.13, 0), (rustle(rng, d, 4), 0.06, 0))


# ---------------------------------------------------------------- one warning for each kind of attack

IRON = ((1, 0.16, 1), (2.41, 0.14, 0.8), (4.3, 0.2, 0.4)); ROCK = ((1, 0.45, 1), (2.7, 0.4, 0.6), (7, 0.5, 0.2))   # what a drag sounds in: (times the pitch, octaves wide, how loud)


def near(i):
    """a warning is learned by ear, so its three variants (pitch, length) stay close enough to be one sound"""
    return (1.0, 0.94, 1.06)[i], (1.0, 1.03, 0.97)[i]


def cue(rng, d, *layers):
    return mix(rng, d, *layers, lean=0.08)


def even(x):
    """takes the noise's own accidents out of its loudness: the shape laid on it is then the shape you hear, every time"""
    w = np.hanning(size(0.03)); e = np.sqrt(np.convolve(x ** 2, w / w.sum(), "same"))
    return x / (e + 0.1 * e.max())


def drag(rng, d, c0, c1, r0, r1, bands=IRON, nf=256):
    """one hard thing dragged over another: its bands slide from c0 to c1 Hz while it catches and lets go r0 to r1 times a second"""
    n = size(d)
    x = even(paint(rng, hiss(rng, d), lambda T, F: sum(g * hump(F, k * c0 * (c1 / c0) ** (T / d), w) for k, w, g in bands), 0.5, nf))
    return x * (0.18 + 0.82 * np.abs(signal.sawtooth(2 * np.pi * np.cumsum(np.linspace(r0, r1, n) * (1 + 0.4 * drift(rng, n, 50))) / SR)))


def voice(rng, d, f0, vowels, throat, rough, air, roll=None):
    """a chest and a mouth: the cords follow f0 (points over time), `air` is the breath in it, roll how often a second it rattles"""
    n = size(d); g = glottal(curve(f0, n) * (1 + 0.03 * drift(rng, n, 11)), rough, 0.012, rng)
    x = vowel_filter(g / g.std() + air * rng.standard_normal(n), vowels, throat, bw=(90, 130, 210))
    if roll: x = x * (0.2 + 0.8 * np.abs(np.sin(np.pi * np.cumsum(curve(roll, n) * (1 + 0.25 * drift(rng, n, 20))) / SR)))
    return x


def knock(rng, f):
    """bone on bone: hollow, dry, over at once"""
    x = full(modes(rng, 0.07, f * np.array([1, 1.71, 2.63, 4.1]), [0.009, 0.006, 0.004, 0.002], [1, 0.8, 0.5, 0.35], 0.015)) + 0.4 * full(burst(rng, 0.07, 900, 6500, 0.0012, 0.0002))
    return x / np.sqrt((x ** 2).sum())   # each as strong as the next


def bubble(rng, d, f0, f1):
    """air closing under something thick"""
    return chirp(f0, f1, d, rng) * swell(d, d * 0.3, d * 0.16, d * 0.3) * (1 + 0.5 * drift(rng, size(d), 90))


def climb(d, power, low=0.07):
    """nothing much, then more and more, up to the end"""
    return low + (1 - low) * np.linspace(0, 1, size(d)) ** power


def cue_quick(rng, i):
    """steel slips an inch, and a sharp breath goes in"""
    f, s = near(i); d = 0.35 * s
    return cue(rng, d, (drag(rng, 0.17, 1500 * f, 2700 * f, 70, 150) * swell(0.17, 0.07, 0.04, 0.05), 0.55, 0),
               (creak(rng, 0.15, [(0, 90), (1, 190)], [410 * f, 900 * f, 1700 * f], 130, 0.5) * swell(0.15, 0.06, 0.04, 0.05), 0.35, 0),
               (breathe(rng, d - 0.13, ["@", "e", "i"], 1 / f, 0.125, 0.055, 0.05, 0.15), 1, 0.13))


def cue_combo(rng, i):
    """two quick breaths over a double scrape, the second higher: more than one is coming"""
    f, s = near(i); L = []
    for k in (0, 1):
        at = 0.23 * s * k; g = f * 1.32 ** k
        L += [(drag(rng, 0.12, 2300 * g, 1500 * g, 140, 90) * swell(0.12, 0.035, 0.016, 0.03), 0.65 + 0.35 * k, at),
              (breathe(rng, 0.16, ["e", "i"], 0.92 / g ** 0.5, 0.07, 0.028, 0.03, 0.1), 0.65 + 0.35 * k, at + 0.02)]
    return cue(rng, 0.45 * s, *L)


def cue_heavy(rng, i):
    """a long low strain: leather creaks, plate grinds, a chest fills, all of it rising until the blow is let go"""
    f, s = near(i); d = 1.1 * s; up = climb(d, 2.4)
    hide = highpass(creak(rng, d, [(0, 9), (0.5, 17), (0.85, 34), (1, 60)], [240 * f, 510 * f, 990 * f, 1800 * f], 70, 0.5), 150)
    plate = drag(rng, d, 520 * f, 1500 * f, 16, 75, ((1, 0.1, 1), (1.83, 0.09, 0.8), (3.3, 0.1, 0.5)))
    chest = even(breathe(rng, d, ["u", "o", "a"], 1.2, d, 9, 9, 0.1)) * climb(d, 2.8, 0.02)
    strain = voice(rng, d, [(0, 70 * f), (0.6, 82 * f), (1, 121 * f)], ["u", "u", "@"], 1.25, 0.5, 0.25)
    return cue(rng, d, (hide * climb(d, 1.6, 0.2), 0.7, 0), (plate * up, 0.75, 0), (chest, 1, 0), (strain * up, 0.55, 0))


def cue_gap(rng, i):
    """a boot bites and drags through the grit, the weight goes down on it, and the breath is held"""
    f, s = near(i); d = 0.6 * s; way = swell(0.38, 0.1, 0.07, 0.15)
    grit = paint(rng, hiss(rng, 0.38), lambda T, F: hump(F, 2400 * f * 0.28 ** (T / 0.38), 0.5) + 0.4 * hump(F, 420 * f, 0.6), 0.9) * way
    sink = creak(rng, 0.45, [(0, 120), (0.5, 60), (1, 26)], [270 * f, 560 * f, 1080 * f], 120, 0.4) * swell(0.45, 0.17, 0.1, 0.18)
    return cue(rng, d, (thump(rng, 0.2, 170 * f, 66 * f, 0.018, 0.04, 0.6, 1.5), 1, 0), (burst(rng, 0.1, 260, 2600, 0.016), 0.8, 0), (snap(rng, 0.0015, 300, 6000), 0.4, 0), (grit, 0.8, 0.05),
               (crackle(rng, 0.38, [(0, 900), (0.4, 700), (1, 60)], 0.0012, 1100, 6000) * way, 0.4, 0.05), (sink, 0.5, 0.12), (breathe(rng, 0.24, ["o", "@", "e"], 1.1, 0.14, 0.07, 0.02, 0.15), 0.45, 0.32))


def cue_around(rng, i):
    """cloth and mail swirl as the body winds up against its turn"""
    f, s = near(i); d = 0.5 * s; o = d * 0.56; mail = np.zeros(size(d))
    speed = lambda T: np.exp(-((T - o) / np.where(T < o, d * 0.28, d * 0.2)) ** 2)
    for _ in range(120): place(mail, click(rng, rng.uniform(2600, 7800) * f, rng.uniform(25, 60), 0.05) * rng.uniform(0.2, 1), np.clip(rng.normal(o, d * 0.17), 0, d))
    cloth = even(paint(rng, hiss(rng, d), lambda T, F: hump(F, (240 + 1500 * speed(T) ** 1.5) * f, 0.38), 0.25)) * speed(t_axis(d))
    return cue(rng, d, (cloth * (1 + 0.4 * np.sin(2 * np.pi * 15 * t_axis(d))), 1, 0), (mail, 0.9, 0), (creak(rng, 0.2, [(0, 60), (1, 130)], [350 * f, 760 * f], 140, 0.5) * swell(0.2, 0.09, 0.06, 0.06), 0.25, 0))


def cue_shove(rng, i):
    """a grunt from the belly, and the shield's strap takes the arm"""
    f, s = near(i); d = 0.35 * s
    board = modes(rng, 0.14, np.array([196, 301, 452, 690, 1010]) * f, [0.03, 0.024, 0.018, 0.012, 0.008], [1, 0.9, 0.7, 0.5, 0.3], 0.012)
    strap = creak(rng, 0.2, [(0, 210), (1, 90)], [480 * f, 1080 * f, 2000 * f], 150, 0.5) * fall(0.2, 0.07, 0.01)
    grunt = voice(rng, 0.29, [(0, 92 * f), (0.3, 133 * f), (1, 84 * f)], ["@", "a", "@"], 1.15, 0.6, 0.3) * swell(0.29, 0.1, 0.045, 0.085)
    return cue(rng, d, (board, 0.5, 0), (strap, 0.4, 0), (grunt, 1, 0.045))


def cue_beast_quick(rng, i):
    """a snarl, cut short"""
    f, s = near(i); d = 0.3 * s; mouth = swell(d, d * 0.55, d * 0.3, d * 0.2)
    snarl = voice(rng, d, [(0, 165 * f), (0.4, 370 * f), (0.65, 330 * f), (1, 205 * f)], ["@", "ae", "e"], 0.82, 1.1, 1.3, [(0, 44), (1, 60)])
    return cue(rng, d, (drive(snarl * mouth, 1.8), 1, 0), (paint(rng, hiss(rng, d), lambda T, F: hump(F, 4300 * f, 0.5), 0.4) * mouth, 0.45, 0))


def cue_beast_heavy(rng, i):
    """a growl that climbs from the belly into the teeth"""
    f, s = near(i); d = 0.9 * s; roll = [(0, 17), (0.7, 25), (1, 42)]
    growl = voice(rng, d, [(0, 52 * f), (0.6, 82 * f), (1, 165 * f)], ["u", "o", "a", "ae"], 1.15, 1.0, 0.5, roll)
    teeth = paint(rng, hiss(rng, d), lambda T, F: hump(F, 2900 * f, 0.6), 0.6) * np.linspace(0, 1, size(d)) ** 3
    return cue(rng, d, (drive(growl * climb(d, 1.9, 0.07), 1.7), 1, 0), (teeth, 0.4, 0))


def cue_beast_gap(rng, i):
    """claws find a hold, haunches creak, and it hisses"""
    f, s = near(i); d = 0.5 * s; claws = np.zeros(size(0.22))
    for k in range(5):
        at = 0.031 * k * rng.uniform(0.92, 1.08); place(claws, stone(rng, 0.12), at); place(claws, 0.5 * full(burst(rng, 0.02, 2200, 7000, 0.005)), at)
    haunch = creak(rng, 0.3, [(0, 40), (1, 95)], [230 * f, 480 * f, 900 * f], 110, 0.5) * swell(0.3, 0.16, 0.09, 0.08)
    spit = paint(rng, hiss(rng, d), lambda T, F: hump(F, (4700 + 2600 * T / d) * f, 0.26) + 0.2 * hump(F, 2100 * f, 0.4), 0.3) * climb(d, 2.6, 0)
    return cue(rng, d, (claws, 0.7, 0), (haunch, 0.5, 0.08), (spit, 1, 0))


def cue_beast_around(rng, i):
    """it whirls, and its jaws snap at the end of the turn"""
    f, s = near(i); d = 0.4 * s; at = 0.32 * s; teeth = np.zeros(size(0.07))
    whirl = paint(rng, hiss(rng, at), lambda T, F: hump(F, 300 * f * 4.6 ** (T / at), 0.38), 0.5) * climb(at, 1.3, 0) * np.abs(np.sin(np.pi * np.cumsum(np.linspace(22, 46, size(at))) / SR))
    for k in range(4): place(teeth, modes(rng, 0.05, 1250 * f * rng.uniform(0.8, 1.5) * np.array([1, 1.62, 2.37]), [0.008, 0.005, 0.003], [1, 0.7, 0.5], 0.01), 0.003 * k)
    return cue(rng, d, (whirl, 0.62, 0), (snap(rng, 0.002, 500, 9000), 0.8, at), (teeth, 1, at), (thump(rng, 0.07, 310 * f, 150 * f, 0.01, 0.016), 0.6, at))


def cue_stone_quick(rng, i):
    """a short grind: one block turns on another and lands"""
    f, s = near(i); d = 0.5 * s; at = 0.33 * s
    return cue(rng, d, (drag(rng, at, 330 * f, 620 * f, 24, 44, ROCK, 512) * swell(at, at * 0.7, at * 0.4, at * 0.25), 0.8, 0), (stone(rng, 0.85), 0.9, at), (thump(rng, 0.14, 150 * f, 70 * f, 0.02, 0.035), 1, at),
               (spill(rng, d, 14, 0.0, 0.4, 0.05, 0.12), 0.3, 0))


def cue_stone_heavy(rng, i):
    """rock grinds upward in five lurches, each higher than the last; as each lets go there is a crack, and grit runs off it"""
    f, s = near(i); d = 1.2 * s; n = size(d); t = t_axis(d); ph = np.linspace(0, 1, n) ** 1.2 * 4.96; x = np.zeros(n)   # quicker and quicker
    c = 84 * f * 1.42 ** (np.floor(ph) + 0.5 * (ph % 1)); C = lambda T: np.interp(T, t, c); push = (ph % 1) ** 1.3 * np.clip((1 - ph % 1) / 0.06, 0, 1)
    grind = even(paint(rng, hiss(rng, d), lambda T, F: hump(F, C(T), 0.4) + 0.7 * hump(F, 2.7 * C(T), 0.35) + 0.2 * hump(F, 7 * C(T), 0.4), 0.4, 512))
    grind *= 0.4 + 0.6 * np.abs(signal.sawtooth(2 * np.pi * np.cumsum(c * 0.22 * (1 + 0.4 * drift(rng, n, 50))) / SR))
    for k in range(1, 5):
        at = d * (k / 4.96) ** (1 / 1.2)
        place(x, stone(rng, 0.8 - 0.06 * k), at); place(x, 0.8 * spill(rng, 0.2, 12, 0.0, 0.4, 0.01, 0.04), at)
    up = climb(d, 1.5, 0.16)
    return cue(rng, d, (grind * (0.05 + 0.95 * push) * up, 1, 0), (x * up, 0.6, 0), (even(quake(rng, d, 56 * f, 9)) * push * up, 0.4, 0))


def cue_stone_step(rng, i):
    """a great foot comes down"""
    f, s = near(i); d = 0.35 * s
    return cue(rng, d, (snap(rng, 0.0024, 200, 5000), 0.45, 0), (thump(rng, d, 125 * f, 41 * f, 0.03, 0.08, 0.6, 2.4), 1, 0), (burst(rng, 0.2, 80, 800 * f, 0.03), 0.9, 0), (stone(rng, 1.0), 0.5, 0.001),
               (quake(rng, d, 56 * f, 0.12), 0.45, 0), (spill(rng, d, 16, 0.0, 0.5, 0.05, 0.08), 0.35, 0))


def cue_wet_quick(rng, i):
    """it gathers itself with a gulp"""
    f, s = near(i); d = 0.35 * s
    suck = even(paint(rng, hiss(rng, 0.2), lambda T, F: hump(F, 170 * f * 5.0 ** (T / 0.2), 0.3), 0.4)) * swell(0.2, 0.08, 0.04, 0.07)
    return cue(rng, d, (bubble(rng, 0.14, 130 * f, 430 * f), 0.9, 0.05), (bubble(rng, 0.09, 230 * f, 700 * f), 0.4, 0.18), (suck, 0.8, 0.03), (wet(rng, d, 18, 240 * f, 1600), 0.6, 0))


def cue_wet_heavy(rng, i):
    """it swells, and its skin stretches"""
    f, s = near(i); d = 0.9 * s; n = size(d); up = climb(d, 2.2, 0.06); gas = np.zeros(n)
    skin = paint(rng, creak(rng, d, [(0, 30), (0.5, 85), (1, 340)], [260 * f, 560 * f, 1100 * f, 1900 * f], 260, 0.5), lambda T, F: hump(F, 210 * f * 5.0 ** (T / d), 0.3) / np.sqrt(500 / F) + 0.05, 0.3)
    gut = paint(rng, hiss(rng, d), lambda T, F: hump(F, 135 * f, 0.5) + 0.5 * hump(F, 330 * f * 1.8 ** (T / d), 0.35), 0.4, 512)
    for _ in range(60):   # the bubbles under it come thicker, and higher
        t = d * rng.random() ** 0.55; b = rng.uniform(0.02, 0.05); g = 170 * f * 3.2 ** (t / d) * rng.uniform(0.7, 1.5)
        place(gas, bubble(rng, b, g, g * 1.6) * rng.uniform(0.2, 1), t)
    lap = np.abs(np.sin(np.pi * np.cumsum(np.linspace(4.5, 10, n)) / SR))   # it laps to and fro, quicker as it fills
    return cue(rng, d, (even(skin) * (0.35 + 0.65 * lap) * up, 0.9, 0), (even(gut) * (0.12 + 0.88 * lap) * up, 0.8, 0), (gas * up, 1, 0))


def cue_bone_quick(rng, i):
    """a dry rattle"""
    f, s = near(i); d = 0.35 * s; x = np.zeros(size(d))
    for k in range(13): place(x, knock(rng, (900, 1320, 1060, 1650)[k % 4] * f) * (0.4 + 0.6 * np.exp(-((k - 4) / 3.5) ** 2)) * rng.uniform(0.9, 1), 0.0225 * s * k)
    return room(rng, cue(rng, d, (x, 1, 0), (crackle(rng, d, [(0, 500), (1, 100)], 0.001, 1500, 7000), 0.12, 0)), 0.2, 0.12, 2500)


def cue_bone_heavy(rng, i):
    """joints ratchet back one by one, each tighter than the last"""
    f, s = near(i); d = 0.9 * s; x = np.zeros(size(d)); t = 0.0
    for k in range(7):
        a = 0.3 + 0.7 * (k / 6) ** 3.4
        place(x, knock(rng, 430 * f * 1.09 ** k) * a, t); place(x, knock(rng, 1500 * f * 1.09 ** k) * 0.45 * a, t + 0.017)
        t += (0.152 - 0.006 * k) * s
    dry = creak(rng, d, [(0, 34), (1, 75)], [620 * f, 1450 * f, 2500 * f], 200, 0.6) * climb(d, 1.2, 0.2)
    return room(rng, cue(rng, d, (x, 1, 0), (dry, 0.1, 0)), 0.25, 0.14, 2000)


def cue_cast(rng, i):
    """air drawn in round a low hum that bends"""
    f, s = near(i); d = 0.7 * s
    air = paint(rng, hiss(rng, d), lambda T, F: hump(F, 330 * f * 7.0 ** (T / d), 0.45) + 0.3 * hump(F, 5200, 0.6), 0.5) * climb(d, 1.8, 0.03)
    hum = sum(voice(rng, d, [(0, 92 * k * f), (0.35, 74 * k * f), (0.7, 93 * k * f), (1, 128 * k * f)], ["u", "u", "o"], 1.45, 0.3, 0.12) for k in (1, 1.018, 0.5))
    return cue(rng, d, (hum * climb(d, 1.7, 0.16), 1, 0), (air, 0.9, 0), (rustle(rng, d * 0.7, 3), 0.1, 0))


def cue_throw(rng, i):
    """the arm goes back in a whip of cloth, and a grunt goes with it"""
    f, s = near(i); d = 0.4 * s
    cloth = paint(rng, hiss(rng, 0.27), lambda T, F: hump(F, 900 * f * 3.6 ** (T / 0.27), 0.5), 0.6) * (0.55 * swell(0.27, 0.05, 0.03, 0.04) + swell(0.27, 0.19, 0.05, 0.035))
    grunt = voice(rng, 0.19, [(0, 150 * f), (0.4, 218 * f), (1, 165 * f)], ["@", "ae", "@"], 0.95, 0.5, 0.4) * swell(0.19, 0.08, 0.03, 0.05)
    return cue(rng, d, (cloth, 0.6, 0), (grunt, 1, 0.2 * s))


def poise_break(rng, i):
    """its guard breaks: a great dull crack, the plate rings with it, and then the wind goes out of it"""
    f, s = near(i); d = 0.9 * s
    plate = drive(metal(rng, 0.8, 188 * f, 18, 0.26, 0.05), 1.6); loose = np.zeros(size(0.5))
    for _ in range(16): place(loose, click(rng, rng.uniform(1500, 5200) * f, rng.uniform(18, 45), 0.05) * rng.uniform(0.2, 1), 0.03 + rng.exponential(0.09))
    groan = voice(rng, 0.55, [(0, 128 * f), (0.3, 112 * f), (1, 62 * f)], ["a", "@", "u"], 1.3, 0.5, 0.7) * swell(0.55, 0.14, 0.07, 0.19)
    x = cue(rng, d, (snap(rng, 0.003, 200, 8000), 0.9, 0), (split(rng, 0.18, 11, 0.8), 0.8, 0), (thump(rng, 0.6, 165 * f, 47 * f, 0.028, 0.11, 0.6, 2.4), 1, 0), (burst(rng, 0.2, 140, 1700, 0.02), 0.9, 0),
            (plate, 0.95, 0), (loose, 0.3, 0), (breathe(rng, 0.58, ["a", "@", "u"], 1.3, 0.16, 0.08, 0.2, 0.4), 0.38, 0.28), (groan, 0.34, 0.26))
    return room(rng, x, 0.6, 0.25, 1500)


def phase_roar(rng, i):
    """a second wind: the air is dragged in, and comes back as a roar"""
    f, s = near(i); d = 1.6 * s; at = 0.48 * s; out = d - at; n = size(out)
    roar = sum(voice(rng, out, [(0, 0.75 * k * f), (0.12, 1.25 * k * f), (0.45, 1.1 * k * f), (1, 0.68 * k * f)], ["o", "a", "a", "o", "u"], 1.65, 0.9, 0.8, [(0, 29), (1, 18)]) for k in (57, 72, 95, 133))
    rumble = paint(rng, hiss(rng, d), lambda T, F: hump(F, 75 * f, 0.6) + 0.3 * hump(F, 240 * f, 0.6), 0.6, 512) * swell(d, at + 0.1, at * 0.6, d * 0.4)
    x = cue(rng, d, (rumble, 0.6, 0), (breathe(rng, at, ["u", "o", "a"], 1.7, at * 0.95, at * 0.5, 0.04, 0.3), 0.32, 0), (drive(roar * curve([(0, 0), (0.05, 1), (0.42, 0.85), (1, 0)], n), 2.2), 1, at),
            (thump(rng, 0.5, 125 * f, 42 * f, 0.04, 0.12, 0.6, 2.2), 0.6, at), (paint(rng, hiss(rng, out), lambda T, F: hump(F, 2200, 0.9) * np.exp(-T / 0.5), 0.6), 0.4, at))
    return room(rng, drive(x, 1.5), 0.8, 0.3, 1400)


def swing_huge(rng, i):
    """something as long as a man goes through the air"""
    f, s = near(i); d = 0.5 * s; o = d * 0.5
    def beam(T, F):
        v = np.exp(-((T - o) / np.where(T < o, d * 0.21, d * 0.24)) ** 2)
        return hump(F, 115 * f * (0.5 + v), 0.6) + 0.5 * hump(F, 52, 0.5) + 0.5 * hump(F, 560 * f * (0.4 + 0.9 * v), 0.8) * v + 0.2 * hump(F, 2600 * (0.4 + 0.8 * v), 0.8) * v ** 3
    t = t_axis(d); v = np.exp(-((t - o) / np.where(t < o, d * 0.2, d * 0.23)) ** 2)
    return cue(rng, d, (drive(even(paint(rng, hiss(rng, d), beam, 0.3, 512)) * v ** 1.2 * (1 + 0.3 * np.sin(2 * np.pi * 9 * (t - o) + 1.5)), 1.6), 1, 0))


def horn(rng, d, notes, wide, air):
    """lips on a horn, out in the open. notes: (when, how long, Hz). A note starts under its pitch and swells, and the harder it is
    blown the more of its overtones ring; wide: the Hz where the horn itself is loudest. Then what the cliffs give back"""
    x = np.zeros(size(d))
    for at, s, f in notes:
        n = size(s); t = t_axis(s)[:n]
        v = np.clip(t / 0.08, 0, 1) ** 0.8 * np.clip((s - t) / 0.18, 0, 1) * curve([(0, 0.7), (0.3, 1), (0.8, 0.9), (1, 0.6)], n) * (1 + 0.08 * drift(rng, n, 7))
        ph = 2 * np.pi * np.cumsum(f * (1 - 0.06 * np.exp(-t / 0.05) - 0.03 * np.clip(1 - (s - t) / 0.2, 0, 1)) * (1 + 0.007 * drift(rng, n, 5))) / SR
        y = sum(np.sin(k * ph + rng.uniform(0, 6.3)) * v ** (0.9 + 0.22 * k) / (1 + (k * f / wide) ** 1.7) for k in range(1, 30) if k * f < 9000)
        place(x, y / y.std() + air * bandpass(hiss(rng, s), wide, wide * 5) * v, at)
    x = drive(x, 1.4); far = x * 1.0
    for wait, much, dark in ((0.21, 0.3, 1500), (0.63, 0.2, 900), (1.02, 0.12, 700)): place(far, lowpass(x, dark) * much, wait)
    return room(rng, far, 1.6, 0.3, 1200)


def horn_varrowmark(rng, i):
    """a great horn, low enough to feel: one blast, and a longer one a fifth above it"""
    f = 82 * (1, 0.95)[i]; return horn(rng, 4.6, [(0, 1.05, f), (1.12, (2.0, 2.2)[i], f * 1.5)], 420, 0.5)


def horn_saelith(rng, i):
    """a rider's horn, small and bright: twice short, then a long one a fourth higher"""
    f = 440 * (1, 1.06)[i]; return horn(rng, 3.6, [(0, 0.17, f), (0.23, 0.17, f), (0.46, (1.5, 1.7)[i], f * 4 / 3)], 1500, 0.25)


# ---------------------------------------------------------------- finishing

def weigh(x):
    """the usual loudness weighting (ITU-R BS.1770), made for this sample rate: deep bass counts less, highs more"""
    for f0, Q, G in ((1681.97, 0.7072, 4.0), (38.135, 0.5003, None)):
        k = np.tan(np.pi * f0 / SR); a0 = 1 + k / Q + k * k; a = [1, 2 * (k * k - 1) / a0, (1 - k / Q + k * k) / a0]
        if G: V = 10 ** (G / 20); W = V ** 0.4997; b = [(V + W * k / Q + k * k) / a0, 2 * (k * k - V) / a0, (V - W * k / Q + k * k) / a0]
        else: b = [1, -2, 1]
        x = signal.lfilter(b, a, x)
    return x


def loud(x):
    """dB over the loudest tenth of a second"""
    k = size(0.1); c = np.cumsum(np.r_[0, np.pad(weigh(x), (0, k)) ** 2])
    return 10 * np.log10((c[k:] - c[:-k]).max() / k + 1e-12) - 0.69


def limit(x, top):
    """keep the peaks under `top`: the gain dips 1.5 ms before each one and comes back after; nothing is cut flat"""
    w = size(0.0015)
    g = minimum_filter1d(np.minimum(1, top / np.maximum(np.abs(x), 1e-9)), 2 * w + 1)
    k = np.hanning(2 * w + 3)[1:-1]
    return x * np.convolve(np.pad(g, w, mode="edge"), k / k.sum(), "valid")


def master(x, want, how):
    if how == "o": return limit(x * 10 ** ((want - loud(x)) / 20), PEAK)
    x = highpass(x, 26)
    x = x[:np.nonzero(np.abs(x) > np.abs(x).max() * 0.003)[0][-1] + 1]   # what is too quiet to hear at the end is left off
    fade = size(0.005) if how == "|" else int(len(x) * 0.25)
    x[-fade:] *= np.cos(np.linspace(0, np.pi / 2, fade)) ** 2
    x[:size(0.001)] *= np.linspace(0, 1, size(0.001))
    if how == "|": x = np.pad(x, (0, size(0.012)))   # Vorbis smears a hard stop that is the last thing in the file
    for _ in range(3): x = limit(x * 10 ** ((want - loud(x)) / 20), PEAK)
    w = np.hanning(len(x))
    return x - w * x.sum() / w.sum()   # no standing offset, and both ends still at nothing


def path(name):
    return os.path.join(K.OUT, "fight", name + ".ogg")


def heard(name):
    r = subprocess.run(["ffmpeg", "-loglevel", "error", "-i", path(name), "-f", "f32le", "-"], capture_output=True, check=True)
    return np.frombuffer(r.stdout, "<f4").astype(float)


def top(x):
    """the loudest moment (s): the middle of the loudest twentieth of a second"""
    k = size(0.05); return (np.argmax(np.convolve(np.pad(weigh(x), k) ** 2, np.ones(k), "valid")) - k / 2) / SR


def ear(x):
    """what the ear keeps of a sound: how loud each of 20 bands is every hundredth of a second (dB over nothing, the loudest at 45)"""
    f, t, Z = signal.stft(weigh(x), SR, nperseg=882, noverlap=661); e = np.geomspace(60, 10000, 21)
    B = 10 * np.log10(np.array([(np.abs(Z[(f >= a) & (f < b)]) ** 2).sum(0) for a, b in zip(e, e[1:])]) + 1e-12)
    return np.maximum(0, B - B.max() + 45)


def apart(a, b):
    """how unlike two sounds are (dB), side by side from their first moment on: one that is over is silence against the
    other, and one played up to 6% faster or slower is still the same"""
    best = 99.0
    for r in (0.94, 0.97, 1, 1.03, 1.06):
        c = b[:, np.minimum((np.arange(round(b.shape[1] * r)) / r).round().astype(int), b.shape[1] - 1)]; n = max(a.shape[1], c.shape[1])
        best = min(best, np.sqrt(((np.pad(a, ((0, 0), (0, n - a.shape[1]))) - np.pad(c, ((0, 0), (0, n - c.shape[1])))) ** 2).mean()))
    return best


def make(job):
    kind, i = job
    count, want, how = LIST[kind]
    name = "%s_%d" % (kind, i)
    x = master(globals()[kind](rng_for("fight/" + name), i), want, how)
    peak = np.abs(x).max()
    for _ in range(6):   # Vorbis puts peaks back: measured as it is heard, and turned down till it holds
        K.save("fight", name, x, peak, loop=True)
        got = np.abs(heard(name)).max()
        if got <= 0.88: break
        peak *= 0.86 / got
    return name


def check(kinds):
    """measures every file as it is heard, and says what is wrong with it"""
    bad = 0; total = 0; E = {}
    print("%-18s %5s %6s %6s %6s %5s %7s %6s" % ("", "s", "peak", "loud", "ms", "top", "centre", "<120"))
    for kind in kinds:
        for i in range(LIST[kind][0]):
            name = "%s_%d" % (kind, i); x = heard(name); how = LIST[kind][2]; pk = np.abs(x).max()
            S = np.abs(np.fft.rfft(x)) ** 2; f = np.fft.rfftfreq(len(x), 1 / SR); total += os.path.getsize(path(name))
            hit = np.argmax(np.abs(x) > pk / 2) / SR * 1000
            print("%-18s %5.2f %6.2f %6.1f %6.1f %5.2f %7.0f %5.0f%%" % (name, len(x) / SR, 20 * np.log10(pk), loud(x), hit, top(x), (S * f).sum() / S.sum(), 100 * S[f < 120].sum() / S.sum()), end="")
            if kind.startswith("cue_"): E.setdefault(kind, []).append(ear(x))
            wrong = [w for w, no in (("peak over -1 dB", pk > 0.891), ("starts late", how == "!" and hit > 8), ("off centre", abs(x.mean()) > 0.002),
                                     ("doesn't build", how == "|" and top(x) < 0.7 * len(x) / SR),
                                     ("ends with a click", how != "o" and np.abs(x[-8:]).max() > 0.02),
                                     ("seam", how == "o" and abs(x[0] - x[-1]) > 4 * np.abs(np.diff(x)).std())) if no]
            print("  " + ", ".join(wrong)); bad += len(wrong)
    if len(E) > 1: print("\n%-18s %8s %8s   (dB; a warning must be nearer to itself than to any other)" % ("", "itself", "nearest"))
    for k in E if len(E) > 1 else ():
        own = max(apart(a, b) for a in E[k] for b in E[k]); d, other = min((apart(a, b), o) for o in E if o != k for a in E[k] for b in E[o])
        print("%-18s %8.1f %8.1f   %s%s" % (k, own, d, other, "" if d > 1.25 * own else "   TOO CLOSE")); bad += d <= 1.25 * own
    print("FIGHT SOUNDS %s, %.2f MB" % ("OK" if not bad else "%d WRONG" % bad, total / 1e6))
    return bad


if __name__ == "__main__":
    names = sys.argv[2:]
    measure = names[:1] == ["check"]
    names = names[measure:] or list(LIST)
    if set(names) - set(LIST): sys.exit("no such sound: " + ", ".join(sorted(set(names) - set(LIST))))
    if measure: sys.exit(check(names) > 0)
    with multiprocessing.Pool(2) as pool:
        for name in pool.imap(make, [(k, i) for k in names for i in range(LIST[k][0])]): print(name, flush=True)
    mp = os.path.join(K.OUT, "sounds.json")
    D = json.load(open(mp)) if os.path.exists(mp) else {}
    D["fight"] = ["%s_%d" % (k, i) for k in LIST for i in range(LIST[k][0]) if os.path.exists(path("%s_%d" % (k, i)))]
    with open(mp + ".new", "w") as f: json.dump(D, f, indent=0)
    os.replace(mp + ".new", mp)
    print("FIGHT SOUNDS DONE", len(D["fight"]))
