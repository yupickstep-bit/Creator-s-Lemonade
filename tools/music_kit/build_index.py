"""Writes data/soundtrack.json from the song specs: which songs each mood, land and titan plays.

    python3 tools/music_kit/build_index.py

Moods come from each song's "mood" list. Lands without their own songs borrow a mood (LAND_FALLBACK); titans
listed in a "titan" song's moods get that song as their theme.
"""
import json, os, sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from songs import SONGS  # noqa: E402

ROOT = os.path.normpath(os.path.join(HERE, "..", ".."))
LANDS = ["thunder", "hour", "verdant", "ashen", "battle", "unwritten", "drowned", "hollow", "worldroot", "archive", "dream"]
LAND_FALLBACK = {"thunder": "storm", "hour": "divine", "verdant": "forest", "ashen": "sad", "battle": "war",
                 "unwritten": "shattered", "drowned": "sea", "hollow": "cave", "worldroot": "forest", "archive": "shrine",
                 "dream": "night"}
TITANS = ["treant", "hornet", "medusa", "beetle", "frostdragon", "kraken", "vampire", "fireel", "lavagolem", "gargoyle",
          "cthulhu", "genie", "clock", "wraith", "mech", "samurai", "skelarmy", "bronze"]
# moods the game asks for (scripts/music.gd); a mood with no song of its own borrows from the next one listed
MOOD_FALLBACK = {"townN": "town", "castle": "town", "shop": "town", "home": "camp", "calm": "dun1", "divine": "shrine",
                 "wyrm": "frost", "hell": "dun3", "shattered": "sky", "storm": "fight", "chasm": "cave", "dun2": "dun1",
                 "dun3": "dun2", "rush": "fight", "war": "fight", "dragon": "boss", "final": "boss", "goblins": "fight",
                 "devil": "boss", "colossus": "boss", "levi": "boss", "victory": "title", "over": "sad", "night": "plains",
                 "sky": "plains", "lemonade": "shop"}


def main() -> None:
    moods: dict = {}
    titans: dict = {}
    for s in SONGS:
        for m in s["mood"]:
            if m in TITANS:
                titans.setdefault(m, s["id"])
                continue
            moods.setdefault(m, []).append(s["id"])
    for m, fb in MOOD_FALLBACK.items():
        if not moods.get(m):
            while fb in MOOD_FALLBACK and not moods.get(fb): fb = MOOD_FALLBACK[fb]
            moods[m] = list(moods.get(fb, []))
    lands = {}
    for k in LANDS:
        own = moods.pop(k, [])
        lands[k] = own + [x for x in moods.get(LAND_FALLBACK[k], []) if x not in own][: max(0, 3 - len(own))]
    for t in TITANS:
        if t not in titans: titans[t] = (moods.get("titan") or moods.get("boss"))[0]
    out = {"_note": "Written by tools/music_kit/build_index.py from tools/music_kit/songs*.py. Do not edit by hand.",
           "moods": moods, "lands": lands, "titans": titans}
    path = os.path.join(ROOT, "data", "soundtrack.json")
    with open(path, "w") as f: json.dump(out, f, indent="\t")
    empty = [m for m, v in moods.items() if not v] + [k for k, v in lands.items() if not v]
    print(f"{path}: {len(moods)} moods, {len(lands)} lands, {len(titans)} titans; {len(SONGS)} songs" + (f"; EMPTY: {empty}" if empty else ""))


if __name__ == "__main__":
    main()
