"""Build the retexture/remodel inventory workbook from the audit data."""
import json, re
from openpyxl import Workbook
from openpyxl.styles import Font, PatternFill, Alignment, Border, Side
from openpyxl.utils import get_column_letter
from openpyxl.worksheet.table import Table, TableStyleInfo

A = "/home/claude/audit/"
R = json.load(open(A + "registries.json")); D = json.load(open(A + "dump1.json")); MAT = json.load(open(A + "materials.json"))
src = open(A + "index_html.txt").read() + open(A + "giants_js.txt").read()
def N(k): return [n.replace("\\", "'") for n in R[k]["names"]]
def K(k): return R[k]["keys"]
rows = []
# quality templates: (Low, Medium, High)
Q = {
 "tex": ("256 px colour map, no extra maps", "512 px colour + normal up close; 256 px at a distance", "1024–2048 px colour, normal, roughness and AO maps"),
 "world": ("256 px colour, lighting baked in, short view distance", "512 px colour + normal near; cheap far ring", "1024–2048 px full map set, parallax/detail up close, long view"),
 "body": ("Simple mesh (~3–5k tris), one shared surface tile", "Full sculpt near, 2 simpler levels at distance", "Full sculpt, every surface textured, highest mesh detail"),
 "big": ("Simplified mesh and textures; effects reduced", "Full model near, simplified far; full effects in fights", "Highest detail model, all textures, all effects and lights"),
 "plant": ("Cross-card trees/plants, no wind, short draw distance", "3D trunks + leaf clusters near, cards far; light wind", "Full leaf clusters, wind on branches and leaves, falling leaves"),
 "item": ("Low-poly model, 256 px texture; flat icon", "Full model, 512 px textures; rendered icon", "Bevelled high-detail model, 1024 px textures; rendered icon"),
 "icon": ("64 px icon", "128 px icon", "256 px icon"),
 "fx": ("Few particles, no lights, no trails", "Normal particles, 1 light, short trails", "Dense particles, glow, lights, smoke and trails"),
 "anim": ("Core moves only; far-away bodies update less often", "Full moves near, reduced far; some secondary motion", "Everything: breathing, weight shift, secondary motion on hair/tails/wings/cloth"),
 "ui": ("Same art, smaller", "Same art", "Same art, sharper"),
}
def add(cat, grp, name, where, now, work, q, note=""):
    lo, me, hi = Q[q]; rows.append([cat, grp, name, where, now, work, lo, me, hi, note])

# ---------- 1 world surfaces ----------
SLOTN = {"stone": "Town stone walls", "castle": "Castle stone", "plaster": "Plaster walls", "wood": "Timber / planks", "roof": "Clay roof tiles", "slate": "Slate roofs", "violet": "Violet slate roofs",
 "plaza": "Plaza / square paving", "dwall": "Dungeon walls", "dfloor": "Dungeon floors", "dceil": "Dungeon ceilings", "cfloor": "Castle floors", "ground": "Overworld ground", "rock": "Cliff / boulder rock",
 "door": "Doors", "ladder": "Ladders", "trim": "Trim / beams / ironwork", "window": "Windows (with night glow)", "leaf": "Tree leaves", "lawn": "Lawn grass", "tuft": "Grass tufts"}
for k in K("FDMSLOT"): add("World surfaces", "Main texture slots", SLOTN.get(k, k), "Everywhere this surface is used", "Embedded Blender texture (blender.js)", "New texture set", "world")
for k in K("PRESETS"): add("World surfaces", "Procedural material presets", re.sub(r"([A-Z])", r" \1", k).capitalize(), "Buildings, dungeons, terrain (FDMat)", "Drawn by code at load time (FDMat)", "New texture set", "world")
for n in N("LAYERS"): add("World surfaces", "Weathering layers", n.capitalize(), "Overlaid on walls/ground (grime, moss, snow…)", "Drawn by code", "New overlay texture", "tex")
# ---------- 2 lands ----------
for n in N("WBASE"): add("Lands and biomes", "Main lands", n, "Overworld", "Tinted detail maps + code", "Ground, path, cliff and water textures; land palette", "world")
for n in N("RLAND"): add("Lands and biomes", "New lands and realms below", n, "Overworld edges / realms below", "Tinted detail maps + code", "Ground, path, cliff and water textures; land palette", "world")
for n in ["Footfall Plain", "Standing Court (Hollow Stair)", "Ribfields", "Leaning Sea"]: add("Lands and biomes", "Orrin's Silence grounds", n, "Orrin's Silence", "Tinted detail maps + code", "Ground textures, haze", "world")
for n in N("BIOMES"): add("Lands and biomes", "Dungeon themes", n.replace("the ", "").title(), "Forgeborn Depths floors", "Brick/masonry drawn by code", "Wall, floor, ceiling, prop textures", "world")
for k in K("CAVEBIO"): add("Lands and biomes", "Caves", k.capitalize() + " caves", "Caves under the world", "Rough rock by code", "Cave rock, floor, crystal textures", "world")
for n in N("DVRM"): add("Lands and biomes", "Divine / endgame realms", n, "Endgame", "Code colours (wall/floor/ceiling/fog)", "Full realm texture set and props", "world")
for n in N("ORQD"): add("Lands and biomes", "Orrin's Silence dungeons", n, "Orrin's Silence", "Code", "Dungeon texture set", "world")
add("Lands and biomes", "Special", "Chasms (lower layer)", "Shattered Plains", "Code", "Chasm walls, floor, bridges", "world")
add("Lands and biomes", "Special", "Hills (rolling ground)", "Overworld", "Shader displacement", "Hill shading / slope textures", "world")
add("Lands and biomes", "Special", "Far view ground", "Horizon (1000-tile ring)", "Cheap far layer", "Far terrain texture + tree clumps", "world")
add("Lands and biomes", "Water", "Water surface (8 frames)", "Lakes, rivers, sea", "Embedded animated frames (nature.js)", "New water shader: waves, foam, reflections", "world")
add("Lands and biomes", "Water", "Underwater / swimming view", "Diving", "Code", "Underwater fog, caustics", "fx")
# ---------- 3 nature ----------
for n, note in [("Oak tree", ""), ("Big oak", ""), ("Pine / fir", ""), ("Dead tree", ""), ("Cactus", ""), ("Crystal cluster (glows)", ""), ("Bush", ""), ("Rock / boulder", ""), ("Pebbles", ""), ("Fallen log", ""), ("Grass tufts", ""), ("Lawn", ""), ("Dig spot", "")]:
    add("Trees and nature", "Current kinds", n, "Overworld (all lands)", "Blocky code shapes + embedded textures (nature.js)", "New model + textures", "plant", note)
for n in ["Bark (per tree kind)", "Leaf clusters (per tree kind)", "Exposed roots", "Branches that split and taper"]:
    add("Trees and nature", "New detail", n, "All trees", "—", "New model parts + textures", "plant")
for n in ["Wind on leaves and branches", "Falling leaves", "Seasons (spring, summer, autumn, winter)", "Growth stages (sapling, young, mature, ancient)", "Dead variant", "Diseased variant", "Ancient variant"]:
    add("Trees and nature", "New behaviour / variants", n, "All trees", "—", "New variants / animation", "plant")
for n in N("B2CROP"): add("Trees and nature", "Crops", n, "Farms / housing gardens", "Code", "Model + texture, growth stages", "plant")
for k in ["Garden plants (house)", "Flowers", "Moss and vines on ruins"]: add("Trees and nature", "Small plants", k, "Houses, ruins", "Code", "Model + texture", "plant")
# ---------- 4 sky ----------
for n in ["Sky dome (day/night gradient)", "Sun (with glow)", "Moon", "Stars (twinkling)", "Milky Way", "Clouds (6 kinds)", "Sunrise / sunset colours", "Rain", "Highstorm wall", "Fog / haze per land", "Snowfall"]:
    add("Sky and weather", "Sky", n, "Overworld", "Code + embedded (sky.js)", "New texture / shader", "fx" if n in ("Rain", "Highstorm wall", "Snowfall") else "tex")
# ---------- 5 buildings ----------
for n in ["Castle Aldmoor (outside)", "Castle Aldmoor (inside, throne hall)", "Treasury and coin piles", "The Vault", "Bank", "Fountain", "Market and stalls", "Smithy", "Chapel / Church of Lefisha", "Lefisha's shrine", "Lefisha's Lounge (character creator)", "Tavern / Inn", "Wizard Tower", "Housing Office", "King's hall", "Wand Shop (magic anvil)", "Material trader", "Weaponsmith workshop", "Armorer workshop", "Trinketsmith", "Alchemist", "Gem Cutter", "Gambling hall", "Enchanter", "Adventurers' Guild / Hall", "Old Kings' Hall (giant rooms)", "Sites of Grace", "Main gate and walls", "Outer Ward walls", "Lower Aldmoor (outside west gate)", "Training grounds (tutorial)", "Stables (inside: stalls, nameplates)", "Cartographer's house", "Elevator", "Every building's interior", "Houses of the other kingdoms (rooms)"]:
    add("Buildings and places", "Aldmoor", n, "Aldmoor", "Code-built from boxes + world textures", "Remodel + textures", "big")
for k in K("RCOL"): add("Buildings and places", "Kingdom capitals", k.capitalize(), "Six kingdoms", "Code", "Town architecture style + textures", "big")
for k in K("TOWNN"): add("Buildings and places", "Towns by land", k.capitalize() + " towns", "Around the kingdoms", "Code", "Town architecture style + textures", "big")
for k in K("HOMEN"): add("Buildings and places", "Claimable houses (10×10)", k.capitalize() + " house", "Out in the world", "Code", "Remodel + textures", "big")
for n in ["Bed", "Chest", "Forge", "Garden", "Weapon rack", "Trophy", "Rug", "Banner", "Plant", "Fireplace", "Shelf", "Horse stall", "Beast stall", "Crafting table", "Anvil"]:
    add("Buildings and places", "House furniture", n, "Your house", "Code", "Model + texture", "item")
for n in N("RH"): add("Buildings and places", "Stable styles", n, "Your house / stables", "Code", "Remodel + textures", "big")
for k in K("BPIECE"): add("Buildings and places", "Building kit (player building)", k.capitalize(), "Player-built structures", "Code, tinted by tier", "Model + texture for each of 6 tiers (thatch, wood, stone, metal, sig, arcane)", "item")
for k in K("RSXT"):
    add("Buildings and places", "World structures (36 kinds)", k[2:].replace("_", " ").capitalize() + " (" + {"r": "ruin", "t": "tower", "u": "underground", "n": "natural", "m": "military", "s": "settlement", "x": "special"}[k[0]] + ")", "Placed across every land", "Modular code kit", "Kit pieces + textures; 11 conditions (new → burned/buried)", "big")
for n in N("RLEG"): add("Buildings and places", "Legendary places", n, "One of each in the world", "Code", "Remodel + textures", "big")
for n in N("RFSITE"): add("Buildings and places", "Great forges", n, "One per land + deep dungeon", "Code", "Remodel + textures", "big")
for n in ["Footfall statue", "The Hollow Stair", "Ribs", "Skull", "The Unfinished Wall", "Tower", "The Lowered Hand", "The Helm"]: add("Buildings and places", "Orrin's Silence landmarks", n, "Orrin's Silence", "Merged hazed stone", "Remodel + textures", "big")
for n in ["Dungeon walls, floors, ceilings", "Doors and gates (swinging)", "Ladders", "Chests (iron, wood, gold, boss)", "Traps", "Secret rooms", "Monster spawners", "Graves (your dropped loot)", "Camps and campfires", "Torches and lanterns", "Bridges", "Puzzles (two mechanisms)", "Treasure / loot piles", "Mob Rush arena", "The Sleeper Below pit", "Sanctum of Eleven (statues, altar)", "Haven of the Forsaken"]:
    add("Buildings and places", "Dungeon and world props", n, "Dungeons and world", "Code + world textures", "Model + texture", "item")
# ---------- 6 transport ----------
for n in N("TRNBOAT") + ["Coach", "Your wagon", "Cargo carts", "Minecart and rails (the Old Line)", "Cable lift (stations + cable)", "Portals", "Coach posts", "Trade caravans", "Trade wagons"]:
    add("Transport", "Vehicles and travel", n, "Roads, sea, stations", "Code", "Model + textures + animation", "big")
# ---------- 7 people ----------
for k in D["FDBody.outfits"]["items"]:
    p = k.split("~"); base = p[0]
    nice = base.capitalize() if len(p) == 1 else base.capitalize() + " (" + ", ".join(("variant " + x) if x.isdigit() else x for x in p[1:]) + ")"
    if base.startswith("ally_"): nice = "Allied soldier (" + base.split("_")[1] + ")"
    add("People", "Townsfolk and NPC outfits", nice, "Towns, roads, castle", "Code-built body (FDBody) + surface tiles", "New body, face, outfit, textures", "body", "variant of " + base if "~" in k else "")
for k in K("GEAR") if "GEAR" in R else []: pass
for n in ["Player (first-person hands)", "Player (third person, F3)", "Player character creator: 4 age stages", "Player character creator: 8 skin tones", "Player character creator: 7 body builds", "Player character creator: hair styles and colours", "Other players (multiplayer)", "Split-screen player 2"]:
    add("People", "Player", n, "Everywhere", "Code-built body / hand model (hand.js)", "New model + textures + animation", "body")
for grp, names in [("Named NPCs", N("GNPCS") + N("RSPN") + N("STYN") + N("RFOLKD") + ["Master Brandt", "Lefisha", "Ilsabet Marrow (cartographer)", "The King", "Princes of the kingdoms", "Halewyn", "Orrel", "Quart", "Ysolde (Orrin)"]),
                   ("Guild members", ["Guild members (random names, ranks F–S)"]), ("Enemies (people)", ["Bandit cutthroat", "Bandit hexer", "Bandit brute", "Bandit chief", "Soldiers (each kingdom's colours)", "Armies at war fronts"])]:
    for n in names: add("People", grp, n, "See story / towns", "Code-built body (FDBody)", "New body, face, outfit, textures", "body")
# ---------- 8 monsters ----------
BODYN = dict(zip(K("BODY"), N("BODY"))); BODYN.update(dict(zip(K("WEAK"), N("WEAK"))))
for k, n in BODYN.items():
    add("Monsters", "Common monsters", n, "Dungeon and the wild", "Pixel sprite (Potato/Light) or code sculpt (Full/High); Low becomes simple 3D", "New model, textures, animation; 8 versions (normal, Ember, Rime, Bog, Storm, Umbral, Radiant, Elder) + alpha", "body")
for k in K("MKIND"):
    if k.startswith(("t_", "g_")) or k in BODYN or k in ("dummy", "horse"): continue
    add("Monsters", "Other monster bodies", k.capitalize(), "Dungeon, sea, the wild", "Code sculpt (FDCreatures)", "New model, textures, animation", "body")
for n in N("AQK") + ["Chasm Leviathan"]: add("Monsters", "Water monsters", n, "Lakes and sea", "Code sculpt", "New model, textures, swim animation", "body")
for n in N("BOSSES") + ["The Tyrant", "Ignathrax the Elder Dragon", "Uzgar the Orc Warlord", "Malphas the Devil", "Goblin Warcamp king"]:
    add("Bosses and titans", "Dungeon and lair bosses", n, "Dungeon floors / lairs", "Code sculpt, scaled", "Unique model, entrance, phases, death, damage", "big")
for n in N("TITANS"): add("Bosses and titans", "Titans (18)", n, "Arenas in the five lands", "Code sculpt / pixel art", "Unique skeleton, entrance, phases, transformation, death, arena effects", "big")
for n in N("COLO_NAMES"): add("Bosses and titans", "The Colossus (every 10th floor)", n, "Dungeon", "Code", "Stage model + cracks/fire/break-apart", "big")
for n in N("GIANTS") + ["Risen bones of Kaul-Vorath"]: add("Bosses and titans", "The Vast (giants)", n, "The world", "Code-built giant", "Unique model + textures + effects", "big")
for n in N("RGOD"): add("Bosses and titans", "God Dragons", n, "Their nests", "Code (great dragon)", "Unique dragon, talk, fight, death", "big")
for n in ["Anelse (stone angel)", "Vaseshamel, the Chained King (+ six chains)", "Yusoshi the genie (lamp, smoke)", "Harishmal (boss and companion)", "Grimbark the Rotwood Troll", "Hrimvald the Frost Lich", "Azrakel, Lord of Cinders", "Seraphiel the Fallen Archon", "Ankhotep the Undying Pharaoh", "Burrower Queen", "The Warden of the Wall", "The Ninth of the Vast", "The Crownless King", "The Fallen Sentinel", "The First Guardian", "The Guardian of the Last Horizon", "The Hollow Watcher", "The Null King"]:
    add("Bosses and titans", "Story and secret bosses", n, "Story / endgame", "Code", "Unique model, entrance, phases, death, effects", "big")
for n in N("DVG"): add("Bosses and titans", "The Eleven / gods (statues and forms)", n, "Sanctum, divine floors", "Code", "Statue + divine form model", "big")
# ---------- 9 dragons ----------
for n in N("RWY"): add("Dragons", "Wyrmreach dragons (young, adult, elder)", n, "The Wyrmreach", "Code (great dragon, recoloured)", "Unique skull, horns, wings, tail, proportions, walk + full animation set", "big")
for n in ["Wyvern", "Drake (wingless)", "Hydra (3 or 5 heads)", "Great dragon (Cinderwing)", "Ember Dragon (mount)", "Frost Drake (mount)"]:
    add("Dragons", "Other dragon kinds", n, "Dungeon / mounts", "Code", "Unique anatomy + full animation set", "big")
add("Dragons", "Animations", "Breathing, blinking, roaring, sleeping, landing, takeoff, injury, death, flight, fire breath", "All dragons", "Simple procedural", "New animation set", "anim")
# ---------- 10 animals ----------
for k in K("SPECIES"): add("Animals", "Animals", k.capitalize(), "Towns (livestock/pets) and the wild", "Code sculpt (FDAnimals)", "Model, fur, breeds/coats, baby/adult/elder, grazing/resting/grooming, threat reactions", "body")
for k in K("BIRDS"): add("Animals", "Birds", k.capitalize(), "Towns and the wild", "Code sculpt", "Model, feathers, flight", "body")
for k in D["RSP"]["items"]: add("Animals", "Mounts (tameable, breedable)", k.split("=")[1], "The world / your stables", "Code (horse / creature models)", "Model, coats, genes look, riding animation", "body")
for n in ["Striders", "Skywhales", "Stonebacks", "Burrowers"]: add("Animals", "Orrin's Silence creatures", n, "Orrin's Silence", "Code + chars.js hides", "Model + textures", "big")
for n in N("PETS"): add("Animals", "Pets", n, "Follows you", "Pixel / code", "Model + animation", "body")
for n in ["Horse coats (8)", "Breed patterns (plain, dapple, stripe, socks, blaze, mask)", "Mutations (albino, melanistic, aurora, star-eye, great, longhorn, giant, fleet)"]:
    add("Animals", "Coats and genes", n, "Mounts and animals", "Code tint", "Texture patterns", "tex")
# ---------- 11 wisps ----------
for v in ["Wisp", "Ember Wisp", "Rime Wisp", "Bog Wisp", "Storm Wisp", "Umbral Wisp", "Radiant Wisp", "Elder Wisp", "Pet wisp"]:
    add("Wisps", "Wisps", v, "Dungeon / pet", "Glowing sprite / code", "Living flame: glowing core, swirling particles, smoke trail, pulsing light (colour = look only)", "fx")
# ---------- 12 items ----------
for m in re.finditer(r'"name":"([^"]+)","pat":"(\w+)","elems":\[([^\]]*)\]', src):
    gun = re.search(r"Pistol|Rifle|Blaster|Ray Gun|Cannon|Musket|Launcher|Shotgun|Scattergun|Bombard", m.group(1))
    add("Weapons", "Weapons (dungeon loot)", m.group(1), "Loot, inventory, your hands", "Hand-drawn picture + code 3D model", ("Rune-powered redesign: " if gun else "") + "Model, textures, icon", "item", "attack: " + m.group(2) + (", element " + m.group(3).replace('"', '') if m.group(3) else ""))
for k in K("HWK"): add("Weapons", "Weapon kinds held in hand (3D)", k.capitalize(), "Your hands, NPCs", "Blender mesh (hand.js) / code", "Model + textures", "item")
for n in N("SBD_LIST"): add("Weapons", "Anelse Blades (formerly Shardblades)", n, "Special loot", "Code", "Original new design: model, glow, textures, icon", "item")
ARMBP = {"Leather Cap", "Mail Coif", "Plate Helm", "Great Helm", "Leather Jerkin", "Mail Hauberk", "Breastplate", "Full Plate", "Leather Leggings", "Mail Chausses", "Plate Greaves", "Leather Boots", "Mail Boots", "Sabatons", "Buckler", "Round Shield", "Kite Shield", "Tower Shield", "Gothic Plate", "Pavise", "Crown of the Burned King", "Cathedral Aegis", "Scale Hauberk", "Warden's Helm", "Mirror Shield", "Pathfinder's Boots"}
for n in D["RFGBP"]["items"]:
    if n in ARMBP: add("Armour and gear", "Forged armour blueprints", n, "Forge (built from real materials)", "Generic forged model, tinted", "Its own worn look on your body, in each of the 15 material looks (metal, precious, magic metal, wood, stone, crystal, bone, leather, cloth, organic, elemental, monster, dragon, titan, special)", "item", "Shows on your body when equipped; fitted to every age and build")
    else: add("Weapons", "Forge blueprints", n, "Forge (built from real materials)", "Code from blueprint", "Model parts in each of the 15 material looks", "item")
for n in ["Voidstep", "Prismpaw (star-cat sword)", "Zephyr Treads (flight boots)", "Riftcaller Wand"]: add("Weapons", "Mythical items", n, "Special", "Code", "Model, effects, icon", "item")
for n in N("SPECIALS"): add("Weapons", "Special items", n.capitalize(), "Creative menu", "Code", "Model, effects, icon", "item")
add("Weapons", "Wands", "Wands (8 woods × 1–5 gem slots)", "Wand Shop", "Code", "Model per wood + gem sockets", "item")
for n in N("ARMS"): add("Armour and gear", "Armour (chest, boots, shields)", n, "Worn by you / NPCs", "Generic look picked by name (jerkin, mail, cuirass, robe) + colour", "Its own worn look on your body (unique model + textures), plus item model and icon", "item", "Shows on your body when equipped; fitted to every age and build")
for n in N("WRNEW"): add("Armour and gear", "Helmets, leggings, shields", n, "Worn by you / NPCs", "Generic look (cap, hood, kettle, nasal, coif, great helm…) + colour", "Its own worn look on your body (unique model + textures), plus item model and icon", "item", "Shows on your body when equipped; fitted to every age and build")
for n in N("WRRINGS"): add("Armour and gear", "Rings", n, "Two ring slots", "Icon only", "Ring on the finger (visible up close) + icon", "item")
for n in N("TRKS"): add("Armour and gear", "Trinkets", n, "Three trinket slots", "Icon (cloak, gloves, belt show on body)", "Worn look on your body where it makes sense (cloak, gloves, belt, circlet, amulet, lantern, totem, fang, feather, orb…) + icon", "item")
add("Armour and gear", "Starting look", "Loincloth and bare fists", "Every new life", "Code", "New model + textures", "item")
for n in N("MVGEAR"): add("Armour and gear", "Movement gear", n, "Climbing, gliding, swimming", "Icon / code", "Model + icon", "item")
for k in K("RGEM"): add("Armour and gear", "Gemstones (12 spells)", k.capitalize() + " gem", "Wands", "Code cut stone", "Gem model + icon", "item")
for k in K("BTOOL"): add("Armour and gear", "Tools", k.capitalize(), "Gathering", "Code", "Model + icon", "item")
LN = dict(zip(K("WBASE"), N("WBASE"))); LN.update(dict(zip(K("RLAND"), N("RLAND"))))
for land, kind, role, names in MAT:
    land = LN.get(land, land)
    for t, n in enumerate(names): add("Materials", "Materials: " + land, n, "Dropped in " + land, "Tinted icon shape", "Icon (and model where it drops)", "icon", kind + " line, tier " + str(t + 1))
for n in "Willow Twig,Yew Branch,Ironwood Rod,Moonwood Bough,Starwood Limb,Dreamwood Heart,Godwood Splinter,Worldtree Heartwood,Spark Dust,Mana Pearl,Spirit Ember,Arcane Heart,Phoenix Core,Void Core,Divine Core,World Core".split(","):
    add("Materials", "Materials: wand-making", n, "All over the world", "Tinted icon shape", "Icon", "icon")
add("Materials", "Materials: wyrmreach", "Wyrmreach materials (dragon line)", "The Wyrmreach", "Tinted icon shape", "Icon", "icon")
for n in ["Coins", "Potions", "Keys", "Books (the Chronicle, giant books)", "Quest items", "Trophies (house)", "Lamp of Yusoshi"]: add("Armour and gear", "Other items", n, "Inventory / world", "Code / icon", "Model + icon", "item")
# ---------- 13 effects ----------
for k in K("DEF"): add("Effects", "Projectiles", k, "Combat", "Code particles (FDFx)", "New projectile, trail, impact", "fx")
for n in N("PATS"): add("Effects", "Attack patterns", n, "Combat", "Code", "New effect look", "fx")
for k in K("HIT"): add("Effects", "Impacts", k.capitalize(), "Combat", "Code", "New impact effect", "fx")
for n in N("SHK") : add("Effects", "Spells (wand)", n, "Casting", "Code", "New spell effect", "fx")
for n in N("ABIL"): add("Effects", "Abilities", n, "Combat", "Code", "New effect", "fx")
for n in ["Flame", "Smoke (4)", "Embers", "Sparks", "Blood", "Dust", "Magic glow", "Weapon reach arc", "Dodge roll", "Heavy attack ground shake", "Level up", "Torchlight"]:
    add("Effects", "Particles and general", n, "Everywhere", "Embedded (fx.js) / code", "New texture / effect", "fx")
# ---------- 14 UI ----------
for n in N("FXD"): add("Interface", "Status effect badges (80)", n, "HUD", "Pixel badge", "New icon", "icon")
for n in ["Inventory icons from 3D models (381)", "Weapon pictures (377 hand-drawn PNGs, replaced)", "Panel background", "Buttons", "Hotbar", "Health, stamina, mana, EXP bars", "World map", "Minimap", "Loading screen", "Title screen", "Bestiary / creative pictures", "Journal, Chronicle and book pages", "Rarity colours (8 names)"]:
    add("Interface", "Interface", n, "Menus and HUD", "Embedded / code", "Restyle to dark fantasy", "ui")
# ---------- 15 animation ----------
for n in ["People: walk, run, idle (breathing, weight shift), talk, work, sit, sleep", "People: combat (each weapon kind), hit, death", "Monsters: per family (humanoid, beast, insect, serpent, fish, floater, slime)", "Bosses: entrance, phases, transformation, deterioration, death", "Animals: graze, rest, groom, flee, attack", "Mounts: walk, trot, gallop, jump, fly, swim", "Flyers: takeoff, glide, flap, land", "Secondary motion: hair, beards, tails, wings, cloth, capes", "Faces: blinking, expressions, mouth while talking", "Player first-person hands: every weapon kind", "Environment reactions: footsteps, water splashes, leaves"]:
    add("Animation", "Animation sets", n, "All", "Procedural / simple clips", "New animation", "anim")


# ---------- additions from the owner's answers (17 Dec) ----------
for n, c, note in [("Blood wisp", "Red", "new kind"), ("Fire wisp", "Orange", "the Ember wisp"), ("Sun wisp", "Yellow", "new kind"), ("Nature wisp", "Green", "the Bog wisp"), ("Frost wisp", "Cyan", "the Rime wisp"),
                   ("Arcane wisp", "Blue", "new kind"), ("Void wisp", "Purple", "the Umbral wisp"), ("Spirit wisp", "Pink", "new kind"), ("Divine wisp", "White", "the Radiant wisp"), ("Corruption wisp", "Black with violet edges", "new kind")]:
    add("Wisps", "The ten wisp colours", n, "Dungeon and the wild", "New" if note == "new kind" else "Existing wisp, renamed in look", "Living flame in " + c.lower() + ": glowing core, swirling particles, smoke trail, pulsing light", "fx", note)
HEADS = ["Arming blade", "Broad blade", "Curved saber blade", "Long blade", "Great blade", "Flame-edged blade", "Dagger blade", "Cleaver", "Hand axe head", "Bearded axe head", "Double axe head", "Mace head (flanged)", "Morningstar head", "Warhammer head", "Maul head", "Spear tip", "Halberd head", "Scythe blade", "Bow limbs", "Staff crown"]
GUARDS = ["Straight crossguard", "Swept crossguard", "Ring guard", "Disc guard", "Basket hilt", "Quillon block", "Winged guard", "Clawed guard", "Skull guard", "Rune ring", "Collar (axe / mace)", "Langets (polearm)", "Bow grip riser", "Staff collar"]
GRIPS = ["Leather wrap", "Cord wrap", "Wire wrap", "Bone grip", "Antler grip", "Wooden haft", "Iron-banded haft", "Long polearm shaft", "Two-hand grip", "Ridged grip", "Scaled grip", "Chain-wrapped grip", "Carved runic grip", "Bow handle"]
CHARMS = ["Round pommel", "Disc pommel", "Spiked pommel", "Skull pommel", "Gem pommel", "Ring pommel", "Tassel", "Bone charm", "Rune stone", "Feather charm", "Chain and talisman", "Spike butt cap"]
STY = ["Iron", "Runed", "Bone", "Obsidian", "Gilded"]
for part, L in [("Heads and blades", HEADS), ("Guards", GUARDS), ("Grips", GRIPS), ("Charms and pommels", CHARMS)]:
    for b in L:
        for st in STY: add("Weapons", "Weapon parts (auto-drawn, combine at the crafting table)", st + " " + b.lower(), "Crafting table", "New (today you draw each part by hand)", "Part model + picture; snaps onto any matching part", "item")
ROLES = ["Fishmonger", "Butcher", "Washerwoman", "Miner", "Lumberjack", "Hunter", "Herbalist", "Priest", "Nun", "Scribe", "Beggar", "Minstrel", "Tanner", "Cooper", "Mason", "Carpenter", "Weaver", "Potter", "Glassblower", "Candlemaker", "Innkeeper", "Barmaid", "Stablehand", "Shepherd", "Milkmaid", "Beekeeper", "Gravedigger", "Lamplighter", "Town crier", "Tax collector", "Courier", "Ferryman", "Sailor", "Dockworker", "Fisherman", "Apothecary", "Physician", "Midwife", "Pilgrim", "Wandering knight", "Retired soldier", "Old widow", "Grandfather", "Street urchin", "Noble lady", "Merchant's wife", "Cook", "Apprentice", "Chimney sweep", "Ratcatcher", "Falconer", "Woodcutter", "Charcoal burner", "Ropemaker", "Cobbler", "Tailor", "Jeweller", "Clerk", "Guard captain", "Night watchman"]
for r in ROLES: add("People", "Basic townsfolk looks (60, each with own outfit)", r, "Towns of every land", "New", "New body, face, outfit, textures; colour variations by land", "body")
for r in ["King of Aldmoor", "Banker", "Gate guard", "Altar keeper", "Shopkeeper", "Gambler", "Enchanter", "Crafting master", "Material trader", "Vault keeper", "Guild master", "Trinket seller", "Site of Grace keeper", "Ruler's steward", "Princes (one per kingdom)", "Residents you can visit", "Housing Office clerk", "Stablemaster", "Mount trader", "Adventurers' Hall clerk", "Weaponsmith", "Armorer", "Wand maker", "Trinketsmith", "Alchemist", "Gem Cutter", "Innkeeper (Inn)", "Coachmaster", "Portal keeper", "Cartographer", "Priests of the Church of Lefisha", "Measurers at the Helm", "Keeper at the Lowered Hand", "Townsfolk who live their days (each person you talk to)"]:
    add("People", "People you can talk to (each their own look)", r, "Towns and story", "Shared outfit", "Unique look and outfit", "body")
add("People", "Adventurers", "Adventurers and guild members wear real armour", "Guild, dungeon, roads", "Hero archetype outfits", "Dressed from the same armour pieces you can wear", "body")

# ---------- workbook ----------
wb = Workbook(); ws = wb.active; ws.title = "Inventory"
H = ["ID", "Category", "Group", "Item", "Where in the game", "How it is made now", "New work", "Low", "Medium", "High", "Notes"]
ws.append(H)
for i, r in enumerate(rows, 1): ws.append([i] + r)
F = Font(name="Arial", size=10); FB = Font(name="Arial", size=10, bold=True, color="FFFFFF")
for row in ws.iter_rows(min_row=2):
    for c in row: c.font = F; c.alignment = Alignment(vertical="top", wrap_text=c.column in (7, 8, 9, 10, 11))
for c in ws[1]: c.font = FB; c.fill = PatternFill("solid", fgColor="3A2E26"); c.alignment = Alignment(vertical="center", wrap_text=True)
W = [6, 18, 30, 34, 28, 30, 38, 30, 32, 34, 26]
for i, w in enumerate(W, 1): ws.column_dimensions[get_column_letter(i)].width = w
ws.freeze_panes = "E2"
t = Table(displayName="Inventory", ref=f"A1:K{len(rows) + 1}"); t.tableStyleInfo = TableStyleInfo(name="TableStyleLight9", showRowStripes=True); ws.add_table(t)

# summary with formulas
sm = wb.create_sheet("Summary", 0)
sm["A1"] = "Creator's Lemonade: full retexture and remodel list"; sm["A1"].font = Font(name="Arial", size=14, bold=True)
sm["A2"] = "Every row on the Inventory sheet gets new work. Filter by Category or Group there. Quality settings become three: Low, Medium, High."; sm["A2"].font = F
sm["A4"], sm["B4"] = "Category", "Items"
for c in (sm["A4"], sm["B4"]): c.font = FB; c.fill = PatternFill("solid", fgColor="3A2E26")
cats = list(dict.fromkeys(r[0] for r in rows))
for j, cat in enumerate(cats, 5):
    sm.cell(j, 1, cat).font = F; c = sm.cell(j, 2, f'=COUNTIF(Inventory!$B:$B,A{j})'); c.font = F; c.number_format = "#,##0"
end = 5 + len(cats)
sm.cell(end, 1, "Total").font = Font(name="Arial", size=10, bold=True); c = sm.cell(end, 2, f"=SUM(B5:B{end - 1})"); c.font = Font(name="Arial", size=10, bold=True); c.number_format = "#,##0"
r0 = end + 2
sm.cell(r0, 1, "Quality settings").font = Font(name="Arial", size=12, bold=True)
for k, (a, b) in enumerate([("Low", "Frame rate above everything. Smaller textures, simpler models, fewer effects, shorter view distance."),
                            ("Medium", "Full quality up close; things get simpler automatically with distance."),
                            ("High", "Maximum quality whatever the frame rate.")], 1):
    sm.cell(r0 + k, 1, a).font = Font(name="Arial", size=10, bold=True); sm.cell(r0 + k, 2, b).font = F
sm.cell(r0 + 5, 1, "Counts are formulas over the Inventory sheet. Source: an audit of every file in the game zip uploaded on 17 Dec 2026.").font = Font(name="Arial", size=9, italic=True)
sm.column_dimensions["A"].width = 26; sm.column_dimensions["B"].width = 100
wb.save("/home/claude/out/Creators_Lemonade_Retexture_List.xlsx"); print(len(rows), "rows;", len(cats), "categories")
