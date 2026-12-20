"""Creator's Lemonade music kit: writes songs as notes in code and renders them to .ogg.

No AI and nothing from the internet: every song is a seeded composition built from rules (motifs, chord
progressions, voicings, rhythm cells) in this file, played by free General MIDI soundfonts through FluidSynth,
then mastered with SoX/FFmpeg (reverb, gentle EQ, loudness levelled so every song sits at the same volume).

Soundfonts (free, see docs/Music_Kit.md): /opt/soundfonts/GeneralUser-GS.sf2 (GeneralUser GS licence v2.0,
free use incl. commercial) or /usr/share/sounds/sf2/FluidR3_GM.sf2 (MIT).

    python3 tools/music_kit/compose.py --song town_sunny_square --out /tmp/x      # one song
    python3 tools/music_kit/compose.py --all --out music_new                       # every song in songs.py
    python3 tools/music_kit/compose.py --song X --ly                               # also print sheet music (LilyPond)
"""
import argparse, os, random, subprocess, sys
import mido

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from songs import SONGS  # noqa: E402

SF = [p for p in ["/opt/soundfonts/GeneralUser-GS.sf2", "/usr/share/sounds/sf2/FluidR3_GM.sf2"] if os.path.exists(p)]
TPB = 480                      # ticks per beat
NOTE = {"C": 0, "C#": 1, "Db": 1, "D": 2, "D#": 3, "Eb": 3, "E": 4, "F": 5, "F#": 6, "Gb": 6, "G": 7, "G#": 8,
        "Ab": 8, "A": 9, "A#": 10, "Bb": 10, "B": 11}
MODES = {"major": [0, 2, 4, 5, 7, 9, 11], "minor": [0, 2, 3, 5, 7, 8, 10], "dorian": [0, 2, 3, 5, 7, 9, 10],
         "mixolydian": [0, 2, 4, 5, 7, 9, 10], "lydian": [0, 2, 4, 6, 7, 9, 11], "harmonic": [0, 2, 3, 5, 7, 8, 11],
         "phrygian_dom": [0, 1, 4, 5, 7, 8, 10], "pentatonic": [0, 2, 4, 7, 9], "minor_pent": [0, 3, 5, 7, 10]}
# General MIDI programs by name
GM = {"piano": 0, "harpsichord": 6, "celesta": 8, "glock": 9, "music_box": 10, "vibes": 11, "marimba": 12,
      "dulcimer": 15, "organ": 19, "accordion": 21, "nylon": 24, "lute": 24, "steel": 25, "harp": 46, "violin": 40,
      "viola": 41, "cello": 42, "contrabass": 43, "tremolo": 44, "pizz": 45, "strings": 48, "slow_strings": 49,
      "choir": 52, "voice_oohs": 53, "trumpet": 56, "trombone": 57, "tuba": 58, "horn": 60, "brass": 61,
      "oboe": 68, "bassoon": 70, "clarinet": 71, "piccolo": 72, "flute": 73, "recorder": 74, "pan_flute": 75,
      "whistle": 78, "ocarina": 79, "pad_warm": 89, "pad_choir": 91, "pad_halo": 94, "sitar": 104, "banjo": 105,
      "shamisen": 106, "koto": 107, "kalimba": 108, "bagpipe": 109, "fiddle": 110, "shanai": 111, "timpani": 47,
      "taiko": 116, "steel_drum": 114, "bass_nylon": 32, "fingered_bass": 33}
# percussion keys on channel 10
DR = {"kick": 36, "snare": 38, "clap": 39, "tom_lo": 41, "tom_mid": 45, "tom_hi": 50, "hat": 42, "ride": 51,
      "crash": 49, "tamb": 54, "bongo_hi": 60, "bongo_lo": 61, "conga_hi": 62, "conga_lo": 64, "shaker": 70,
      "wood": 76, "triangle": 81, "cast": 85}


class Song:
    """one piece: key, mode, tempo, a list of sections, each with a chord progression (scale degrees)"""

    def __init__(self, spec: dict):
        self.s = spec
        self.r = random.Random(spec.get("seed", hash(spec["id"]) & 0xffff))
        self.root = 48 + NOTE[spec.get("key", "C")]
        self.mode = MODES[spec.get("mode", "major")]
        self.full = MODES["major"] if len(self.mode) < 7 and spec.get("mode") == "pentatonic" else (
            MODES["minor"] if len(self.mode) < 7 else self.mode)
        self.bpb = spec.get("meter", 4)          # beats per bar (3 or 4 or 6 as 6/8 felt in 2)
        self.tracks = {}                         # role -> list of (tick, dur, note, vel)
        self.drums = []

    # -------------------------------------------------------------- pitch helpers
    def deg(self, d: int, octv: int = 0) -> int:
        """scale degree (0-based, can run past 7) of the full heptatonic scale to a MIDI note"""
        sc = self.full
        return self.root + 12 * (octv + d // 7) + sc[d % 7]

    def chord(self, d: int, kind: str = "triad") -> list:
        tones = [d, d + 2, d + 4] + ([d + 6] if kind == "7" else []) + ([d + 1] if kind == "sus2" else [])
        return [self.deg(t) for t in tones]

    def in_scale(self, n: int) -> bool:
        return (n - self.root) % 12 in self.mode

    def near(self, pool: list, target: int) -> int:
        return min(pool, key=lambda n: (abs(n - target), n))

    # -------------------------------------------------------------- writing
    def add(self, role: str, t: float, dur: float, note: int, vel: int) -> None:
        self.tracks.setdefault(role, []).append((int(t * TPB), max(1, int(dur * TPB)), int(note), max(1, min(127, int(vel)))))

    def drum(self, t: float, key: str, vel: int) -> None:
        self.drums.append((int(t * TPB), int(TPB * 0.25), DR[key], max(1, min(127, int(vel)))))

    # -------------------------------------------------------------- motif-based melody
    def motif(self, beats: int) -> list:
        """a short rhythmic idea: list of (onset, length) in beats filling `beats` beats"""
        cells = self.s.get("cells") or ([[1, 0.5, 0.5], [0.5, 0.5, 1], [1.5, 0.5], [1, 1], [0.75, 0.25, 1], [2]]
                                         if self.bpb != 3 else [[1, 0.5, 0.5], [2, 1], [1, 1, 1], [1.5, 0.5, 1]])
        out, t = [], 0.0
        while t < beats - 1e-6:
            c = self.r.choice(cells)
            for L in c:
                if t >= beats - 1e-6: break
                L = min(L, beats - t)
                out.append((t, L)); t += L
        return out

    def melody(self, sec: dict, t0: float, bars: int, prog: list, role: str, octv: int, vel: int,
               motif=None, contour=None) -> tuple:
        """a melody over the progression built from a repeated, sequenced motif; ends phrases on chord tones"""
        bpb = self.bpb
        motif = motif or self.motif(bpb * 2)
        contour = contour or [self.r.choice([-1, 0, 1, 2]) for _ in motif]
        cur = self.deg(self.r.choice([0, 2, 4]), octv)
        for b in range(0, bars, 2):
            for k, (on, L) in enumerate(motif):
                bar = b + int(on // bpb)
                if bar >= bars: break
                cd = prog[bar % len(prog)]
                tones = [n + 12 * o for n in self.chord(cd) for o in range(octv - 1, octv + 3)]
                strong = (on % bpb) in (0, 2) if bpb == 4 else (on % bpb) == 0
                step = contour[k % len(contour)] + (self.r.choice([-1, 1]) if self.r.random() < 0.25 else 0)
                target = cur + step * 2
                if strong or L >= 1.0:
                    n = self.near(tones, target)
                else:
                    sc = [m for m in range(target - 3, target + 4) if self.in_scale(m)]
                    n = self.near(sc, target) if sc else self.near(tones, target)
                lo, hi = self.deg(0, octv) - 3, self.deg(0, octv) + 17
                while n < lo: n += 12
                while n > hi: n -= 12
                last = (b + 2 >= bars or (b + 2) % 4 == 0) and k == len(motif) - 1
                if not last and not strong and self.r.random() < sec.get("rests", 0.0): continue
                if last: n = self.near([x for x in tones if (x - self.root) % 12 in (0, self.full[2], self.full[4])], n)
                art = sec.get("legato", 0.92)
                self.add(role, t0 + b * bpb + on, L * art, n, vel + self.r.randint(-6, 6) + (8 if strong else 0))
                cur = n
            # vary the motif a little on the second half of each 4-bar phrase
            if b % 4 == 2 and self.r.random() < 0.5:
                contour = [c + self.r.choice([-1, 0, 0, 1]) for c in contour]
        return motif, contour

    # -------------------------------------------------------------- accompaniment
    def comp(self, style: str, t0: float, bars: int, prog: list, role: str, vel: int, octv: int = 0) -> None:
        bpb = self.bpb
        for b in range(bars):
            cd = prog[b % len(prog)]
            ch = [n + 12 * octv for n in self.chord(cd, self.s.get("chord_kind", "triad"))]
            # voice-lead: keep chords near middle C
            ch = [n if n >= 52 + 12 * octv else n + 12 for n in ch]
            t = t0 + b * bpb
            if style == "pad":
                for n in ch: self.add(role, t, bpb * 0.98, n, vel)
            elif style == "arp":
                pat = ch + [ch[1] + 12, ch[0] + 12, ch[2]]
                step = 0.5
                for i in range(int(bpb / step)): self.add(role, t + i * step, step * 1.6, pat[i % len(pat)], vel - (i % 2) * 8)
            elif style == "strum":
                beats = [0, 1, 1.5, 2.5, 3] if bpb == 4 else [0, 1, 2]
                for on in beats:
                    for j, n in enumerate(ch + [ch[0] + 12]): self.add(role, t + on + j * 0.02, 0.45, n, vel - (0 if on % 2 == 0 else 10))
            elif style == "oompah":
                for on in range(bpb):
                    if on % 2 == 1 or bpb == 3 and on > 0:
                        for n in ch: self.add(role, t + on, 0.4, n, vel - 6)
            elif style == "pulse":
                for i in range(bpb * 2):
                    for n in ch[:2]: self.add(role, t + i * 0.5, 0.35, n, vel - (0 if i % 2 == 0 else 14))
            elif style == "waltz":   # chord on beats 2 and 3 (bass plays 1)
                for on in range(1, bpb):
                    for n in ch: self.add(role, t + on, 0.7, n, vel - 6)
            elif style == "drone":   # root and fifth held through the bar, an octave down
                self.add(role, t, bpb * 0.99, ch[0] - 12, vel); self.add(role, t, bpb * 0.99, ch[2] - 12, vel - 10)
            elif style == "ostinato":   # driving eighths: root, fifth, octave, fifth
                pat = [ch[0], ch[2], ch[0] + 12, ch[2]]
                for i in range(bpb * 2): self.add(role, t + i * 0.5, 0.42, pat[i % 4], vel - (0 if i % 2 == 0 else 12))
            elif style == "stabs":   # short accents on 1 and the and of 2
                for on in ([0, 1.5, 3] if bpb == 4 else [0, 1.5]):
                    for n in ch: self.add(role, t + on, 0.3, n, vel - (0 if on == 0 else 8))
            elif style == "bells":   # sparse high chord tones
                for i, on in enumerate([0, bpb / 2]):
                    self.add(role, t + on, bpb, ch[(b + i) % 3] + 12, vel - 6 * i)
            elif style == "harp":
                pat = [ch[0] - 12, ch[0], ch[1], ch[2], ch[0] + 12, ch[2], ch[1], ch[0]]
                step = bpb / len(pat)
                for i, n in enumerate(pat): self.add(role, t + i * step, step * 3, n, vel - 4 * (i % 3))

    def bass(self, style: str, t0: float, bars: int, prog: list, role: str, vel: int) -> None:
        bpb = self.bpb
        for b in range(bars):
            cd = prog[b % len(prog)]
            r = self.deg(cd, -1)
            if r > self.root - 1: r -= 12
            t = t0 + b * bpb
            if style == "long": self.add(role, t, bpb * 0.97, r, vel)
            elif style == "root5":
                self.add(role, t, bpb / 2 * 0.9, r, vel)
                self.add(role, t + bpb / 2, bpb / 2 * 0.9, self.deg(cd + 4, -1) - (12 if self.deg(cd + 4, -1) > r + 12 else 0), vel - 8)
            elif style == "walk":
                nxt = self.deg(prog[(b + 1) % len(prog)], -1)
                notes = [r, self.deg(cd + 2, -1), self.deg(cd + 4, -1), nxt + (1 if nxt < r else -1)]
                for i in range(bpb): self.add(role, t + i, 0.9, notes[i % 4] - (12 if notes[i % 4] > r + 14 else 0), vel - 6 * (i % 2))
            elif style == "gallop":
                for i in range(bpb):
                    self.add(role, t + i, 0.45, r, vel); self.add(role, t + i + 0.5, 0.2, r, vel - 14); self.add(role, t + i + 0.75, 0.2, r, vel - 14)
            elif style == "waltz":
                self.add(role, t, 0.9, r, vel)
            elif style == "pedal":   # the tonic held under everything
                self.add(role, t, bpb * 0.98, self.root - 12, vel)
            elif style == "drive":
                for i in range(bpb * 2): self.add(role, t + i * 0.5, 0.4, r, vel - (0 if i % 2 == 0 else 12))

    def drums_for(self, style: str, t0: float, bars: int, vel: int, fill: bool) -> None:
        bpb = self.bpb
        for b in range(bars):
            t = t0 + b * bpb
            last = fill and b == bars - 1
            if style == "folk":   # frame drum + tambourine
                for i in range(bpb):
                    self.drum(t + i, "tom_lo" if i == 0 else "bongo_lo", vel - (0 if i == 0 else 18))
                    self.drum(t + i + 0.5, "tamb", vel - 30)
                if last:
                    for i in range(4): self.drum(t + bpb - 1 + i * 0.25, "bongo_hi", vel - 10)
            elif style == "march":
                for i in range(bpb):
                    self.drum(t + i, "snare" if i % 2 else "kick", vel - (6 if i % 2 else 0))
                    if i % 2: self.drum(t + i + 0.5, "snare", vel - 28)
                if last:
                    for i in range(8): self.drum(t + bpb - 2 + i * 0.25, "snare", vel - 20 + i * 3)
            elif style == "battle":   # taiko-ish toms with timpani accents
                for i in range(bpb * 2):
                    k = "tom_lo" if i % 4 == 0 else ("tom_mid" if i % 4 == 2 else "tom_hi")
                    self.drum(t + i * 0.5, k, vel - (0 if i % 2 == 0 else 20))
                self.drum(t, "kick", vel)
                if b % 4 == 0: self.drum(t, "crash", vel - 20)
            elif style == "light":
                self.drum(t, "shaker", vel - 25)
                for i in range(bpb * 2): self.drum(t + i * 0.5, "shaker", vel - 30 - (0 if i % 2 == 0 else 10))
                if b % 2 == 1: self.drum(t + bpb - 1, "triangle", vel - 25)
            elif style == "heart":   # slow pulse for dungeons
                self.drum(t, "tom_lo", vel - 10)
                if bpb == 4: self.drum(t + 2.5, "tom_lo", vel - 25)
            elif style == "waltz":
                self.drum(t, "kick", vel - 10)
                for i in range(1, bpb): self.drum(t + i, "tamb", vel - 28)
            elif style == "jig":   # 3-beat bars played fast: a 6/8 jig feel
                self.drum(t, "tom_lo", vel); self.drum(t + 1, "bongo_hi", vel - 22); self.drum(t + 2, "bongo_lo", vel - 18)
                if b % 2 == 1: self.drum(t + 2, "tamb", vel - 20)
            elif style == "shanty":   # stomp and clap
                for i in range(bpb):
                    self.drum(t + i, "kick" if i % 2 == 0 else "clap", vel - (0 if i % 2 == 0 else 8))
            elif style == "gallop":
                for i in range(bpb):
                    self.drum(t + i, "tom_lo", vel - 4); self.drum(t + i + 0.5, "tom_hi", vel - 22); self.drum(t + i + 0.75, "tom_hi", vel - 22)
                if b % 4 == 0: self.drum(t, "crash", vel - 24)
            elif style == "boss":   # heavy: kick, snare backbeat, a low tom pickup, crashes
                for i in range(bpb):
                    self.drum(t + i, "kick", vel - (0 if i % 2 == 0 else 14))
                    if i % 2 == 1: self.drum(t + i, "snare", vel - 4)
                self.drum(t + bpb - 0.5, "tom_lo", vel - 10)
                if b % 2 == 0: self.drum(t, "crash", vel - 16)
            elif style == "sparse":   # dungeon: a soft low hit every other bar, a far woodblock
                if b % 2 == 0: self.drum(t, "tom_lo", vel - 18)
                if self.r.random() < 0.4: self.drum(t + self.r.choice([1.5, 2.5, 3.0]) % bpb, "wood", vel - 34)
            elif style == "dance":
                for i in range(bpb):
                    self.drum(t + i, "kick" if i % 2 == 0 else "clap", vel - (0 if i % 2 == 0 else 10))
                    self.drum(t + i + 0.5, "tamb", vel - 24)

    # -------------------------------------------------------------- the whole song
    def build(self) -> None:
        t = 0.0
        S = self.s
        themes = {}
        base_root = self.root
        for sec in S["form"]:
            d = S["sections"][sec]
            bars = d.get("bars", 8)
            prog = d["prog"]
            self.root = base_root + d.get("shift", 0)   # a key change (a lift for the last chorus)
            for role, spec in d.get("parts", {}).items():
                kind = spec[0]
                if kind == "mel":
                    key = spec[3] if len(spec) > 3 else sec
                    m, c = themes.get(key, (None, None))
                    themes[key] = self.melody(d, t, bars, prog, role, spec[1], spec[2], m, c)
                elif kind == "comp": self.comp(spec[1], t, bars, prog, role, spec[2], spec[3] if len(spec) > 3 else 0)
                elif kind == "bass": self.bass(spec[1], t, bars, prog, role, spec[2])
                elif kind == "drums": self.drums_for(spec[1], t, bars, spec[2], d.get("fill", True))
            t += bars * self.bpb
        self.root = base_root
        # a last tonic chord to end on
        for role, prog_n in S.get("end", {}).items():
            for n in self.chord(0): self.add(role, t, self.bpb * 2, n + 12 * prog_n, 70)
        self.length_beats = t + self.bpb * 2

    def midi(self, path: str) -> None:
        mf = mido.MidiFile(ticks_per_beat=TPB)
        tempo = mido.bpm2tempo(self.s.get("tempo", 100))
        meta = mido.MidiTrack(); mf.tracks.append(meta)
        meta.append(mido.MetaMessage("set_tempo", tempo=tempo, time=0))
        num = self.bpb if self.bpb != 6 else 6
        meta.append(mido.MetaMessage("time_signature", numerator=num, denominator=8 if num == 6 else 4, time=0))
        inst = self.s["inst"]
        ch = 0
        for role, notes in self.tracks.items():
            if ch == 9: ch = 10
            tr = mido.MidiTrack(); mf.tracks.append(tr)
            prog, vol, pan, rev = (inst[role] + [100, 64, 60])[:4] if isinstance(inst[role], list) else (inst[role], 100, 64, 60)
            tr.append(mido.Message("program_change", channel=ch, program=GM.get(prog, prog) if isinstance(prog, str) else prog, time=0))
            tr.append(mido.Message("control_change", channel=ch, control=7, value=vol, time=0))
            tr.append(mido.Message("control_change", channel=ch, control=10, value=pan, time=0))
            tr.append(mido.Message("control_change", channel=ch, control=91, value=rev, time=0))
            self._write(tr, notes, ch)
            ch += 1
        if self.drums:
            tr = mido.MidiTrack(); mf.tracks.append(tr)
            tr.append(mido.Message("control_change", channel=9, control=7, value=self.s.get("drum_vol", 95), time=0))
            tr.append(mido.Message("control_change", channel=9, control=91, value=40, time=0))
            self._write(tr, self.drums, 9)
        mf.save(path)

    @staticmethod
    def _write(tr, notes, ch) -> None:
        ev = []
        for t, d, n, v in notes:
            ev.append((t, 1, n, v)); ev.append((t + d, 0, n, 0))
        ev.sort(key=lambda e: (e[0], e[1]))
        now = 0
        for t, on, n, v in ev:
            tr.append(mido.Message("note_on" if on else "note_off", channel=ch, note=max(0, min(127, n)), velocity=v, time=t - now))
            now = t


COMP = {"pad", "arp", "strum", "oompah", "pulse", "harp", "waltz", "drone", "ostinato", "stabs", "bells"}
BASS = {"long", "root5", "walk", "drive", "gallop", "waltz", "pedal"}
DRUMS = {"folk", "march", "battle", "light", "heart", "dance", "waltz", "jig", "shanty", "gallop", "boss", "sparse"}


def check(spec: dict) -> list:
    """everything wrong with one song spec (empty list = fine)"""
    err = []
    sid = spec.get("id", "?")
    for k in ["id", "mood", "inst", "sections", "form"]:
        if k not in spec: err.append(f"{sid}: missing {k}")
    if err: return err
    if spec.get("key", "C") not in NOTE: err.append(f"{sid}: bad key {spec.get('key')}")
    if spec.get("mode", "major") not in MODES: err.append(f"{sid}: bad mode {spec.get('mode')}")
    if spec.get("meter", 4) not in (3, 4): err.append(f"{sid}: meter must be 3 or 4")
    for role, v in spec["inst"].items():
        name = v[0] if isinstance(v, list) else v
        if isinstance(name, str) and name not in GM: err.append(f"{sid}: instrument {name} not in GM")
    for f in spec["form"]:
        if f not in spec["sections"]: err.append(f"{sid}: form names missing section {f}")
    for sn, d in spec["sections"].items():
        if not d.get("prog") or not all(isinstance(x, int) for x in d["prog"]): err.append(f"{sid}/{sn}: prog must be ints")
        for role, p in d.get("parts", {}).items():
            kind = p[0]
            if kind != "drums" and role not in spec["inst"]: err.append(f"{sid}/{sn}: role {role} has no instrument")
            if kind == "comp" and p[1] not in COMP: err.append(f"{sid}/{sn}: comp style {p[1]}")
            if kind == "bass" and p[1] not in BASS: err.append(f"{sid}/{sn}: bass style {p[1]}")
            if kind == "drums" and p[1] not in DRUMS: err.append(f"{sid}/{sn}: drum style {p[1]}")
            if kind not in ("mel", "comp", "bass", "drums"): err.append(f"{sid}/{sn}: part kind {kind}")
    for role in spec.get("end", {}):
        if role not in spec["inst"]: err.append(f"{sid}: end role {role} has no instrument")
    try:
        s = Song(spec); s.build()
        secs = s.length_beats * 60.0 / spec.get("tempo", 100)
        if secs < 40 and "sting" not in spec.get("tags", []): err.append(f"{sid}: only {secs:.0f} s long")
        if secs > 330: err.append(f"{sid}: {secs:.0f} s is too long")
    except Exception as e:  # noqa: BLE001
        err.append(f"{sid}: build failed: {e!r}")
    return err


def render(spec: dict, out_dir: str, keep_mid: bool = False) -> str:
    song = Song(spec); song.build()
    os.makedirs(out_dir, exist_ok=True)
    mid = os.path.join(out_dir, spec["id"] + ".mid")
    wav = os.path.join(out_dir, spec["id"] + ".raw.wav")
    wet = os.path.join(out_dir, spec["id"] + ".wet.wav")
    ogg = os.path.join(out_dir, spec["id"] + ".ogg")
    song.midi(mid)
    sf = spec.get("sf", SF[0])
    subprocess.run(["fluidsynth", "-ni", "-q", "-g", "0.5", "-r", "44100", "-R", "1", "-C", "1", "-F", wav, sf, mid], check=True,
                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    room = spec.get("room", 40)
    subprocess.run(["sox", wav, wet, "reverb", str(room), "50", "90", "100", "8", "0", "bass", "-1", "treble", "+1",
                    "fade", "q", "0.05", "-0", "2.5", "silence", "-l", "0", "", "-1", "1.5", "0.2%"], check=False,
                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    if not os.path.exists(wet) or os.path.getsize(wet) < 1000:
        subprocess.run(["sox", wav, wet, "reverb", str(room), "fade", "q", "0.05", "-0", "2.5"], check=True)
    # loudness levelled: every song at the same perceived volume
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wet, "-af", "loudnorm=I=-18:TP=-1.5:LRA=11",
                    "-ar", "44100", "-c:a", "libvorbis", "-q:a", "4", ogg], check=True)
    for p in [wav, wet] + ([] if keep_mid else [mid]):
        if os.path.exists(p): os.remove(p)
    return ogg


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--song"); ap.add_argument("--all", action="store_true")
    ap.add_argument("--out", default="music_new"); ap.add_argument("--mid", action="store_true")
    ap.add_argument("--check", action="store_true", help="check every song spec, render nothing")
    a = ap.parse_args()
    if a.check:
        ids = [s["id"] for s in SONGS]
        errs = [f"duplicate id {i}" for i in set(ids) if ids.count(i) > 1]
        for s in SONGS: errs += check(s)
        print("\n".join(errs) if errs else f"all {len(SONGS)} songs OK")
        sys.exit(1 if errs else 0)
    ids = [s["id"] for s in SONGS] if a.all else [a.song]
    for i in ids:
        spec = next(s for s in SONGS if s["id"] == i)
        print(render(spec, a.out, a.mid))


if __name__ == "__main__":
    main()
