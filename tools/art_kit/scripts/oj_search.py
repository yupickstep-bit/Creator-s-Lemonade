"""search the CC-BY / CC0 Objaverse index: python3 -I oj_search.py term [term ...]  (env ANIM=1 only animated)"""
import json, sys, os, re
D = json.load(open("/home/claude/ext/objaverse/ok.json"))
terms = [t.lower() for t in sys.argv[1:]]
bad = re.compile(r"stylized|stylised|hand ?painted|handpainted|toon|anime|kawaii|chibi|fortnite|vrchat|vrc|furry|fursona|oc\\b|meme|low ?poly|lowpoly|voxel|minecraft|pixel|cartoon|chibi|toy|lego|cute|figurine|statue|print|stl|scan of|keychain|nsfw|sex|nude", re.I)
ip = re.compile(r"lotr|lord of the rings|tolkien|warcraft|\\bwow\\b|blizzard|skyrim|elder scrolls|pokemon|pok[eé]mon|marvel|disney|pixar|star ?wars|mandalorian|zelda|nintendo|elden|dark souls|souls|witcher|thrones|got\\b|toothless|httyd|smaug|godzilla|dota|league of legends|\\blol\\b|overwatch|fortnite|harry potter|hobbit|diablo|monster hunter|final fantasy|dragon ball|spyro|shrek|dreamworks|d&d|dnd|dungeons|beholder|mind ?flayer|hearthstone|runescape|genshin|resident evil|doom|halo|digimon|yugioh|magic the gathering|mtg|warhammer|games workshop|bethesda|fallout|minecraft|roblox|sonic|mario|kirby|undertale|five nights|fnaf|scp|ghibli|naruto|one piece|bleach", re.I)
res = []
for k, v in D.items():
    name = v["n"].lower(); tags = " ".join(v["t"]).lower()
    words = set(re.findall(r"[a-z]+", name + " " + tags))
    if not all(t in words or t + "s" in words for t in terms): continue
    if bad.search(v["n"] + " " + tags) or ip.search(v["n"] + " " + tags): continue
    if not (4000 <= v["fc"] <= 400000): continue
    if os.environ.get("ANIM") and not v["a"]: continue
    good = len(re.findall(r"realistic|pbr|dark ?fantasy|horror|creepy|grim|sculpt|zbrush|substance|game ?ready|gameready|undead|monster|creature", v["n"].lower() + " " + tags))
    sc = (1 + 0.5 * good) * v["lk"] * 3 + v["vw"] / 200 + (40 if v["a"] else 0) + (60 if v["sp"] else 0) + (25 if any(t in name for t in terms) else 0)
    res.append((sc, k, v))
res.sort(key=lambda r: -r[0])
for sc, k, v in res[:int(os.environ.get("N", "12"))]:
    print(f"{sc:7.0f} {k} {v['L']:3} anim={v['a']} faces={v['fc']} likes={v['lk']} | {v['n'][:50]} | by {v['u']}")
print(len(res), "matches")
