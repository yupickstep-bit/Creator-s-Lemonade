"""Batch 3d: every look in the game as data (godot_pack/data/looks.json): 60 townsfolk roles (two people each),
everyone you can talk to (their own look), adventurers in real armour, and the old game's outfit ids mapped to them."""
import json, random
R = random.Random(17)
SKIN = ["#f0c8a8", "#e0b090", "#d0a07a", "#c8906a", "#b07a54", "#8a5a3a", "#6b4632", "#4a3020"]
HAIR = ["#1a120c", "#2a1a10", "#4a3020", "#6a4020", "#8a5a2a", "#b08040", "#8a8a8a", "#d0d0d4", "#7a2a14"]
EYES = ["#4a3020", "#2a4a6a", "#3a5a3a", "#6a5a3a", "#2a2a2a", "#5a6a7a"]
# drab, believable dyes for common folk; richer ones for the well-off
# dark, muddy dyes: undyed wool, walnut, soot, moss, rust, ash (dark fantasy, nothing bright)
DRAB = ["#3e362b", "#352f27", "#4a4134", "#2b2925", "#403a33", "#3a2e24", "#4b463d", "#2a2a23", "#3f3428", "#343430", "#2f3328", "#3b2a20"]
RICH = ["#3d1d1b", "#1f283a", "#283322", "#33203a", "#4a3414", "#1d3232", "#3e1420", "#161d2c", "#4a2410"]
def tint(rich=False): return R.choice(RICH if rich else DRAB)
HAIRS_M = ["hair_short", "hair_cropped", "hair_wild", "hair_long", "hair_ponytail", None]
HAIRS_F = ["hair_long", "hair_bun", "hair_braid", "hair_ponytail", "hair_short"]
BEARDS = ["beard_short", "beard_full", "beard_goatee", "moustache", "beard_braided", None, None]

def person(sex, age=None, build=None, rich=False, hair=None, beard="rand", skin=None):
    age = age if age is not None else R.choice(["young", "adult", "adult", "adult", "old"])
    keys = {}
    if age == "old": keys["age_elder"] = round(R.uniform(0.6, 1.0), 2)
    if age == "teen": keys["age_teen"] = round(R.uniform(0.6, 1.0), 2)
    b = build or R.choice(["thin", "average", "average", "heavy", "muscular"])
    if b != "average": keys["build_" + b] = round(R.uniform(0.4, 1.0), 2)
    for f in ("face_broad", "face_narrow", "face_soft", "nose_big", "lips_full"):
        if R.random() < 0.3: keys[f] = round(R.uniform(0.3, 1.0), 2)
    hc = R.choice(HAIR[:6]) if age != "old" else R.choice(HAIR[6:8])
    L = dict(sex=sex, skin=skin or R.choice(SKIN), hair_colour=hc, eye_colour=R.choice(EYES), keys=keys, parts=[], armour={},
             height=round(R.uniform(0.95, 1.05) * (0.94 if sex == "f" else 1.0), 3), wear=round(R.uniform(0.2, 0.6), 2))
    h = hair if hair != "rand" and hair is not None else (R.choice(HAIRS_M if sex == "m" else HAIRS_F) if hair is None else None)
    if h: L["parts"].append(dict(part=h, tint=hc))
    else: L["scalp_shadow"] = 0.35
    if sex == "m":
        bd = R.choice(BEARDS) if beard == "rand" else beard
        if bd: L["parts"].append(dict(part=bd, tint=hc))
        else: L["stubble"] = round(R.uniform(0, 0.6), 2)
    return L

def wear(L, *parts, rich=False, tints=None):
    for i, p in enumerate(parts):
        if p is None: continue
        t = (tints or {}).get(p) or tint(rich)
        L["parts"].append(dict(part=p, tint=t))
    return L

# 60 townsfolk roles: (id, name, outfit for a man, outfit for a woman, notes)
TOP = lambda sex: "dress" if sex == "f" else "tunic"
ROLES = [
 ("fishmonger", "Fishmonger", ["shirt_short", "pants", "apron", "boots"], ["shirt_short", "skirt", "apron", "boots"]),
 ("butcher", "Butcher", ["shirt_short", "pants", "apron", "shoes", "belt"], ["shirt_short", "skirt", "apron", "shoes"]),
 ("washerwoman", "Washerwoman", ["shirt", "pants", "apron"], ["dress", "apron", "scarf", "shoes"]),
 ("miner", "Miner", ["shirt", "pants", "boots", "belt", "cap"], ["shirt", "pants", "boots", "belt", "cap"]),
 ("lumberjack", "Lumberjack", ["shirt", "pants", "boots", "belt", "gloves"], ["shirt", "pants", "boots", "belt"]),
 ("hunter", "Hunter", ["tunic", "pants", "boots", "belt", "hood"], ["tunic", "pants", "boots", "belt", "hood"]),
 ("herbalist", "Herbalist", ["robe", "belt", "shoes", "sash"], ["dress", "apron", "shoes", "scarf"]),
 ("priest", "Priest", ["robe", "sash", "shoes"], ["robe", "sash", "shoes", "hood"]),
 ("nun", "Nun", ["robe", "hood", "shoes"], ["robe", "hood", "shoes"]),
 ("scribe", "Scribe", ["robe", "belt", "shoes"], ["dress", "belt", "shoes"]),
 ("beggar", "Beggar", ["tunic_sleeveless", "breeches", "hood"], ["dress", "scarf", "hood"]),
 ("minstrel", "Minstrel", ["shirt", "jerkin", "pants", "boots", "cap"], ["dress", "sash", "shoes", "cap"]),
 ("tanner", "Tanner", ["shirt_short", "pants", "apron", "boots"], ["shirt_short", "skirt", "apron", "boots"]),
 ("cooper", "Cooper", ["shirt", "pants", "apron", "shoes"], ["shirt", "skirt", "apron", "shoes"]),
 ("mason", "Mason", ["shirt_short", "breeches", "boots", "belt", "apron"], ["shirt", "pants", "boots", "apron"]),
 ("carpenter", "Carpenter", ["shirt", "pants", "belt", "boots", "apron"], ["shirt", "pants", "belt", "boots", "apron"]),
 ("weaver", "Weaver", ["tunic", "pants", "shoes"], ["dress", "scarf", "shoes"]),
 ("potter", "Potter", ["shirt_short", "pants", "apron", "shoes"], ["dress", "apron", "shoes"]),
 ("glassblower", "Glassblower", ["shirt_short", "pants", "apron", "gloves", "boots"], ["shirt_short", "pants", "apron", "gloves", "boots"]),
 ("candlemaker", "Candlemaker", ["tunic", "pants", "apron", "shoes"], ["dress", "apron", "shoes"]),
 ("innkeeper", "Innkeeper", ["shirt", "pants", "apron", "belt", "shoes"], ["dress", "apron", "shoes"]),
 ("barmaid", "Tavern server", ["shirt", "breeches", "apron", "shoes"], ["dress", "apron", "shoes", "scarf"]),
 ("stablehand", "Stablehand", ["shirt", "breeches", "boots"], ["shirt", "pants", "boots"]),
 ("shepherd", "Shepherd", ["tunic", "pants", "cloak", "hood", "boots"], ["dress", "cloak", "hood", "boots"]),
 ("milkmaid", "Dairy hand", ["shirt", "pants", "apron", "shoes"], ["dress", "apron", "scarf", "shoes"]),
 ("beekeeper", "Beekeeper", ["robe", "hood", "gloves", "boots"], ["robe", "hood", "gloves", "boots"]),
 ("gravedigger", "Gravedigger", ["tunic", "pants", "boots", "hood", "gloves"], ["tunic", "pants", "boots", "hood"]),
 ("lamplighter", "Lamplighter", ["tunic", "pants", "boots", "cap", "cloak"], ["dress", "cloak", "cap", "shoes"]),
 ("crier", "Town crier", ["tunic", "pants", "boots", "cap", "sash"], ["dress", "sash", "cap", "shoes"]),
 ("taxman", "Tax collector", ["robe", "belt", "shoes", "cap"], ["dress", "belt", "shoes", "cap"]),
 ("courier", "Courier", ["tunic", "pants", "boots", "belt", "cloak"], ["tunic", "pants", "boots", "belt", "cloak"]),
 ("ferryman", "Ferryman", ["shirt", "pants", "boots", "hood"], ["shirt", "pants", "boots", "hood"]),
 ("sailor", "Sailor", ["shirt_short", "pants", "sash", "shoes"], ["shirt_short", "pants", "sash", "shoes"]),
 ("dockworker", "Dockworker", ["tunic_sleeveless", "pants", "boots", "belt"], ["shirt_short", "pants", "boots", "belt"]),
 ("fisherman", "Fisher", ["shirt", "pants", "boots", "cap"], ["shirt", "skirt", "boots", "scarf"]),
 ("apothecary", "Apothecary", ["robe", "apron", "belt", "shoes"], ["dress", "apron", "belt", "shoes"]),
 ("physician", "Physician", ["robe", "belt", "shoes", "cap"], ["robe", "belt", "shoes", "cap"]),
 ("midwife", "Midwife", ["tunic", "pants", "apron", "shoes"], ["dress", "apron", "scarf", "shoes"]),
 ("pilgrim", "Pilgrim", ["robe", "cloak", "hood", "shoes", "belt"], ["robe", "cloak", "hood", "shoes", "belt"]),
 ("hedgeknight", "Wandering knight", ["gambeson", "pants", "boots", "belt", "cloak"], ["gambeson", "pants", "boots", "belt", "cloak"]),
 ("veteran", "Retired soldier", ["gambeson", "pants", "boots", "belt"], ["gambeson", "pants", "boots", "belt"]),
 ("widow", "Old widow", ["robe", "scarf", "shoes"], ["dress", "scarf", "hood", "shoes"]),
 ("grandfather", "Grandfather", ["tunic", "pants", "cloak", "shoes"], ["dress", "cloak", "shoes"]),
 ("urchin", "Street urchin", ["tunic_sleeveless", "breeches"], ["dress"]),
 ("lady", "Noble lady", ["robe", "sash", "shoes"], ["dress", "sash", "cloak", "shoes"]),
 ("merchantwife", "Merchant's spouse", ["tunic", "pants", "belt", "shoes"], ["dress", "belt", "scarf", "shoes"]),
 ("cook", "Cook", ["shirt_short", "pants", "apron", "cap", "shoes"], ["dress", "apron", "cap", "shoes"]),
 ("apprentice", "Apprentice", ["shirt", "breeches", "apron", "shoes"], ["shirt", "skirt", "apron", "shoes"]),
 ("sweep", "Chimney sweep", ["shirt", "breeches", "cap", "boots"], ["shirt", "pants", "cap", "boots"]),
 ("ratcatcher", "Ratcatcher", ["tunic", "pants", "boots", "belt", "gloves", "hood"], ["tunic", "pants", "boots", "belt", "gloves"]),
 ("falconer", "Falconer", ["jerkin", "shirt", "pants", "boots", "gloves"], ["jerkin", "shirt", "pants", "boots", "gloves"]),
 ("woodcutter", "Woodcutter", ["shirt", "pants", "boots", "belt"], ["shirt", "pants", "boots", "belt"]),
 ("charcoal", "Charcoal burner", ["tunic_sleeveless", "pants", "boots", "apron"], ["tunic", "pants", "boots", "apron"]),
 ("ropemaker", "Ropemaker", ["shirt", "pants", "shoes", "belt"], ["shirt", "skirt", "shoes", "belt"]),
 ("cobbler", "Cobbler", ["shirt", "pants", "apron", "shoes"], ["dress", "apron", "shoes"]),
 ("tailor", "Tailor", ["tunic", "pants", "sash", "shoes"], ["dress", "sash", "shoes"]),
 ("jeweller", "Jeweller", ["robe", "belt", "shoes", "cap"], ["dress", "belt", "shoes", "scarf"]),
 ("clerk", "Clerk", ["tunic", "pants", "belt", "shoes"], ["dress", "belt", "shoes"]),
 ("captain", "Guard captain", ["gambeson", "pants", "boots", "belt", "cloak"], ["gambeson", "pants", "boots", "belt", "cloak"]),
 ("watchman", "Night watchman", ["gambeson", "pants", "boots", "hood", "cloak"], ["gambeson", "pants", "boots", "hood", "cloak"]),
]
RICHROLES = {"lady", "jeweller", "taxman", "merchantwife", "physician", "priest", "tailor"}
ARMOURED = {"captain": {"head": "nasalhelm", "chest": "chain"}, "watchman": {"head": "kettlehat"}, "hedgeknight": {"chest": "chain", "feet": "boots"}, "veteran": {"head": "pothelm"}}
looks = {}
for rid, name, mparts, fparts in ROLES:
    for sex in ("m", "f"):
        age = "teen" if rid == "urchin" else ("old" if rid in ("widow", "grandfather") else None)
        L = person(sex, age=age, rich=rid in RICHROLES)
        wear(L, *(mparts if sex == "m" else fparts), rich=rid in RICHROLES)
        if rid in ARMOURED: L["armour"] = dict(ARMOURED[rid])
        L["name"] = name; L["role"] = rid; L["kind"] = "townsfolk"
        looks[f"{rid}_{sex}"] = L

# everyone you can talk to: their own look (a fixed person, not a role)
UNIQUE = [
 ("king_aldmoor", "The King of Aldmoor", "m", "old", ["robe", "cloak", "sash", "shoes"], {"head": "gildcrown"}, True),
 ("banker", "Banker", "m", "adult", ["robe", "belt", "cap", "shoes"], {}, True), ("gate_guard", "Gate guard", "m", "adult", ["gambeson", "pants", "boots", "cloak"], {"head": "kettlehat", "chest": "chain"}, False),
 ("altar_keeper", "Altar keeper", "f", "old", ["robe", "hood", "sash", "shoes"], {}, True), ("shopkeeper", "Shopkeeper", "m", "adult", ["shirt", "pants", "apron", "shoes"], {}, False),
 ("gambler", "Gambler", "m", "young", ["shirt", "jerkin", "pants", "boots", "hood"], {}, True), ("enchanter", "Enchanter", "m", "old", ["robe", "sash", "shoes", "cloak"], {"head": "seerhood"}, True),
 ("craft_master", "Crafting master", "m", "adult", ["shirt_short", "pants", "apron", "gloves", "boots"], {}, False), ("material_trader", "Material trader", "f", "adult", ["tunic", "pants", "boots", "cloak", "belt"], {}, False),
 ("vault_keeper", "Vault keeper", "m", "old", ["robe", "belt", "shoes"], {"head": "mailcoif"}, False), ("guild_master", "Guild master", "f", "adult", ["gambeson", "pants", "boots", "cloak"], {"chest": "leather"}, True),
 ("trinket_seller", "Trinket seller", "f", "young", ["dress", "sash", "scarf", "shoes"], {}, True), ("grace_keeper", "Keeper of the Sites of Grace", "m", "old", ["robe", "hood", "shoes"], {}, False),
 ("steward", "The ruler's steward", "m", "adult", ["robe", "sash", "shoes"], {}, True), ("housing_clerk", "Housing Office clerk", "f", "adult", ["dress", "belt", "shoes"], {}, False),
 ("stablemaster", "Stablemaster", "m", "adult", ["shirt", "jerkin", "breeches", "boots", "gloves"], {}, False), ("mount_trader", "Mount trader", "f", "adult", ["tunic", "pants", "boots", "cloak"], {}, False),
 ("hall_clerk", "Adventurers' Hall clerk", "m", "young", ["tunic", "pants", "belt", "shoes"], {}, False), ("weaponsmith", "The Weaponsmith", "m", "adult", ["shirt_short", "pants", "apron", "gloves", "boots"], {}, False),
 ("armorer", "The Armorer", "f", "adult", ["shirt_short", "pants", "apron", "gloves", "boots"], {"chest": "leather"}, False), ("wand_maker", "Wand maker", "m", "old", ["robe", "sash", "cap", "shoes"], {}, True),
 ("trinketsmith", "Trinketsmith", "m", "adult", ["tunic", "apron", "pants", "shoes"], {}, False), ("alchemist", "Alchemist", "f", "adult", ["robe", "apron", "gloves", "shoes"], {}, False),
 ("gem_cutter", "Gem Cutter", "m", "old", ["robe", "apron", "cap", "shoes"], {}, True), ("innkeeper_inn", "Innkeeper of the Inn", "f", "adult", ["dress", "apron", "shoes"], {}, False),
 ("coachmaster", "Coachmaster", "m", "adult", ["tunic", "pants", "boots", "cloak", "cap"], {}, False), ("portal_keeper", "Portal keeper", "f", "old", ["robe", "hood", "sash", "shoes"], {}, True),
 ("cartographer", "Ilsabet Marrow, cartographer", "f", "adult", ["tunic", "pants", "boots", "cloak", "belt"], {}, False), ("lefisha_priest", "Priest of Lefisha", "m", "adult", ["robe", "sash", "shoes"], {"head": "sunhalo"}, True),
 ("measurer", "Measurer at the Helm", "m", "old", ["robe", "hood", "belt", "shoes"], {}, False), ("hand_keeper", "Keeper at the Lowered Hand", "f", "old", ["robe", "cloak", "hood", "shoes"], {}, False),
 ("master_brandt", "Master Brandt", "m", "old", ["shirt_short", "pants", "apron", "gloves", "boots"], {}, False), ("lefisha", "Lefisha", "f", "young", ["dress", "sash", "cloak"], {"head": "sunhalo"}, True),
 ("velmora", "Archivist Velmora", "f", "old", ["robe", "scarf", "shoes"], {}, True), ("brannoch", "Old Brannoch", "m", "old", ["tunic", "pants", "cloak", "boots"], {}, False),
 ("ysolde", "Pilgrim Ysolde", "f", "adult", ["robe", "cloak", "hood", "shoes"], {}, False), ("hask", "Bone-Reader Hask", "m", "old", ["robe", "hood", "sash"], {"head": "bonemask"}, False),
 ("edda", "Edda of the Oath", "f", "adult", ["gambeson", "pants", "boots", "cloak"], {"chest": "chain"}, False), ("tomm", "Tomm the Watcher", "m", "old", ["tunic", "pants", "cloak", "hood", "boots"], {}, False),
 ("saro", "Old Saro", "m", "old", ["robe", "sash", "shoes"], {}, False), ("kesh", "Kesh of the Peak", "f", "adult", ["tunic", "pants", "boots", "cloak", "hood"], {"feet": "frostboots"}, False),
 ("ysmay", "Ysmay", "f", "young", ["dress", "cloak", "shoes"], {}, True), ("varo", "Varo the Exile", "m", "adult", ["jerkin", "shirt", "pants", "boots", "cloak"], {"chest": "shadow"}, False),
 ("anu", "Anu of the Open Door", "f", "old", ["robe", "sash", "shoes"], {}, False), ("corrin", "Corrin Ashe", "m", "young", ["tunic", "pants", "boots", "belt"], {}, False),
 ("vey", "Mother Vey", "f", "old", ["robe", "hood", "apron"], {}, False), ("odric", "Odric Fennimore", "m", "adult", ["robe", "cap", "belt", "shoes"], {}, True),
 ("tamsa", "Tamsa Emberwake", "f", "young", ["tunic", "pants", "boots", "cloak"], {"head": "embercowl"}, False), ("wenna", "Wenna Burrowe", "f", "adult", ["shirt", "pants", "boots", "apron"], {}, False),
 ("ollo", "Magister Ollo Thrane", "m", "old", ["robe", "cloak", "sash", "shoes"], {"head": "seerhood"}, True), ("ferrin", "Ferrin Gall", "m", "adult", ["jerkin", "shirt", "pants", "boots"], {}, False),
 ("dura", "Dura the Undefeated", "f", "adult", ["gambeson", "pants", "boots", "belt"], {"chest": "gladiator", "legs": "hunterchaps"}, False), ("callow", "Sister Callow", "f", "adult", ["robe", "hood", "sash", "shoes"], {}, False),
 ("hesk", "Envoy Tessaly Hesk", "f", "adult", ["dress", "cloak", "sash", "shoes"], {}, True), ("eryndor", "Eryndor", "m", "old", ["robe", "cloak", "shoes"], {"head": "leafcirclet"}, True),
 ("malrec", "Malrec Voss", "m", "adult", ["robe", "cloak", "belt", "boots"], {"chest": "dreadarc"}, True), ("elowen", "Elowen the Recordkeeper", "f", "old", ["robe", "scarf", "shoes"], {}, False),
 ("serath", "Serath", "m", "young", ["tunic", "pants", "boots", "cloak", "hood"], {}, False), ("rowan", "Rowan", "f", "young", ["tunic", "pants", "boots", "belt"], {}, False),
 ("garran", "Garran Vale", "m", "adult", ["gambeson", "pants", "boots", "cloak"], {"chest": "plate", "head": "nasalhelm"}, True), ("edda_kray", "Marshal Edda Kray", "f", "adult", ["gambeson", "pants", "boots", "cloak"], {"chest": "stormward", "legs": "cuisses"}, True),
 ("nessa", "Nessa Farwalker", "f", "adult", ["tunic", "pants", "boots", "cloak", "hood"], {"feet": "windboots"}, False), ("pale_broker", "The Pale Broker", "m", "adult", ["robe", "cloak", "hood", "shoes"], {}, True),
 ("tessel", "Sister Tessel", "f", "young", ["robe", "hood", "sash"], {}, False),
 ("hilde", "Hilde", "f", "adult", ["dress", "apron", "shoes"], {}, False), ("bram", "Bram", "m", "adult", ["shirt", "pants", "boots", "belt"], {}, False), ("odo", "Odo", "m", "old", ["tunic", "pants", "shoes"], {}, False),
 ("wren", "Wren", "f", "young", ["dress", "scarf", "shoes"], {}, False), ("greta", "Greta", "f", "adult", ["dress", "apron", "shoes"], {}, False), ("corwin", "Corwin", "m", "adult", ["tunic", "pants", "belt", "boots"], {}, False),
 ("isolde", "Isolde", "f", "young", ["dress", "sash", "shoes"], {}, True), ("fenn", "Fenn", "m", "young", ["shirt", "breeches", "boots"], {}, False), ("rosa", "Rosa", "f", "adult", ["dress", "apron", "scarf"], {}, False),
 ("aldo", "Aldo", "m", "old", ["tunic", "pants", "cloak", "shoes"], {}, False), ("maelis", "Sister Maelis", "f", "adult", ["robe", "hood", "shoes"], {}, False), ("jory", "Jory", "m", "teen", ["shirt", "breeches", "shoes"], {}, False),
 ("nell", "Old Nell", "f", "old", ["dress", "scarf", "shoes"], {}, False), ("garrick", "Garrick", "m", "adult", ["gambeson", "pants", "boots"], {"head": "pothelm"}, False),
]
for uid, name, sex, age, parts, arm, rich in UNIQUE:
    L = person(sex, age=age, rich=rich); wear(L, *parts, rich=rich); L["armour"] = arm; L["name"] = name; L["kind"] = "unique"
    looks[uid] = L
# owner's requests for particular people
OVERRIDES = {"lefisha": dict(skin="#f2d4c0", hair_colour="#d8b46a", eye_colour="#7ab0e0", stubble=0.0, scalp_shadow=0.0,
                             keys={"face_soft": 0.25, "face_narrow": 0.35, "build_thin": 0.15}, height=0.95,
                             eye_glow=True, aura="#fff1c8", wear=0.0,
                             parts=[dict(part="hair_flowing", tint="#e6c886"), dict(part="robe_divine", tint="#f6f2ea"), dict(part="sash", tint="#c9a24a"),
                                    dict(part="cloak", tint="#fbf8f2"), dict(part="shoes", tint="#c9a24a")])}
for _k, _o in OVERRIDES.items(): looks[_k].update(_o)
# adventurers (and the old game's hero archetypes), dressed in the armour players can wear
ADV = {"fighter": ({"head": "nasalhelm", "chest": "plate", "legs": "cuisses", "feet": "ironboots", "shield": "kshield"}, ["gambeson", "pants"]),
       "barbarian": ({"legs": "hunterchaps", "feet": "frostboots"}, ["loincloth", "belt", "bracers"]),
       "rogue": ({"head": "shadecowl", "chest": "shadow", "feet": "shadeboots"}, ["shirt", "pants", "gloves", "cloak"]),
       "ranger": ({"head": "wolfhood", "chest": "verdant", "legs": "leafstride", "feet": "boots"}, ["shirt", "cloak", "gloves"]),
       "cleric": ({"head": "mailcoif", "chest": "chain", "feet": "boots", "shield": "ironbuckler"}, ["tunic", "pants"]),
       "wizard": ({"head": "seerhood", "chest": "arcrobe"}, ["shoes"]), "warlock": ({"head": "bonemask", "chest": "voidwalk", "feet": "shadeboots"}, ["pants", "cloak"]),
       "bard": ({"chest": "leather", "feet": "boots"}, ["shirt", "pants", "cap", "cloak"]), "knight": ({"head": "greathelm", "chest": "aegis", "legs": "steeltassets", "feet": "gildboots", "shield": "kiteshield"}, ["gambeson", "pants", "cloak"]),
       "mercenary": ({"head": "kettlehat", "chest": "scale", "legs": "chausses", "feet": "ironboots"}, ["gambeson", "pants"]),
       "delver": ({"head": "lamphelm", "chest": "leather", "feet": "boots"}, ["shirt", "pants", "gloves", "belt"])}
for aid, (arm, parts) in ADV.items():
    for sex in ("m", "f"):
        L = person(sex, build="muscular" if aid in ("fighter", "barbarian", "knight") else None); wear(L, *parts); L["armour"] = dict(arm); L["name"] = aid.capitalize(); L["kind"] = "adventurer"
        looks[f"adv_{aid}_{sex}"] = L
# the old game's outfit ids -> a look (so the port can keep the same ids)
OLD = {"baker": "cook_f", "farmer": "shepherd_m", "smith": "craft_master", "noble": "lady_f", "sage": "scribe_m", "child": "urchin_m", "bard": "minstrel_m", "trader": "material_trader",
       "monk": "priest_m", "lad": "apprentice_m", "guard": "gate_guard", "steward": "steward", "king": "king_aldmoor", "bandCut": "ratcatcher_m", "bandHex": "pilgrim_f",
       "bandBrute": "dockworker_m", "bandChief": "captain_m", "soldier": "captain_m", "merchant": "banker", "gambler": "gambler", "enchanter": "enchanter", "wander": "beggar_m"}
for i in range(5): OLD[f"vill{i}"] = ROLES[i * 7][0] + ("_m" if i % 2 == 0 else "_f")
json.dump(looks, open("/home/claude/godot_pack/data/looks.json", "w"), indent=1)
json.dump(OLD, open("/home/claude/godot_pack/data/old_outfit_to_look.json", "w"), indent=1)
print(len(looks), "looks;", sum(1 for v in looks.values() if v["kind"] == "townsfolk"), "townsfolk,", sum(1 for v in looks.values() if v["kind"] == "unique"), "unique,",
      sum(1 for v in looks.values() if v["kind"] == "adventurer"), "adventurers")
