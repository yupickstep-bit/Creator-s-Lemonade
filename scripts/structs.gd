class_name Structs
extends Node3D
## The structure framework (port of the original's v126 stage 6: RSXC, RSXCOND, RSXPAL, RSXTHEME, RSXT, rstPois,
## rstKit/RSXKIT, rstBuild, rstStreamTick, rstSee, rstLore, rstEnter/rstFloor/rstGo, the puzzles and the Discovery
## Journal):
## - Ruins, towers, underground ways, natural wonders, military posts, settlements and special discoveries, placed
##   once with the world on a jittered grid in every land (one per 340-pace sector at most, never two alike side by
##   side), each with a name from the old tongues, a condition (weathered, burned, overgrown, collapsed...) and
##   a shape built from a kit of parts in that land's stone, timber and roofing.
## - Many have interiors: floors you walk through, with guardians, chests, writings and, at the bottom (or top), a
##   puzzle and the place's guardian. The Sealed Door opens only for someone who has solved three puzzles elsewhere.
## - Seen from afar a place is an unknown landmark; up close it has a name. The Discovery Journal (K) and the map
##   remember everything you've found.

const CAT := {"ruin": ["Ancient ruin", "#e8d8b0"], "tower": ["Tower", "#9fd0ff"], "under": ["Underground", "#c890ff"], "natural": ["Natural wonder", "#7ad05a"],
	"military": ["Military", "#ff8a5a"], "settle": ["Settlement", "#f6cf4e"], "special": ["Special discovery", "#ff6af0"], "legend": ["Legendary", "#ffd860"]}
const COND := {"new": {"n": "New", "dmg": 0.0}, "kept": {"n": "Maintained", "dmg": 0.02}, "weathered": {"n": "Weathered", "dmg": 0.15, "tint": 0.88},
	"damaged": {"n": "Damaged", "dmg": 0.35, "tint": 0.9}, "abandoned": {"n": "Abandoned", "dmg": 0.25, "tint": 0.82}, "overgrown": {"n": "Overgrown", "dmg": 0.3, "vine": 1, "tint": 0.9},
	"collapsed": {"n": "Collapsed", "dmg": 0.6, "rubble": 1, "tint": 0.85}, "flooded": {"n": "Flooded", "dmg": 0.2, "water": 1, "tint": 0.85},
	"burned": {"n": "Burned", "dmg": 0.4, "char": 1, "noroof": 1}, "buried": {"n": "Buried", "dmg": 0.2, "sink": 1, "tint": 0.85}, "restored": {"n": "Partially restored", "dmg": 0.05}}
## each land's building stone, timber, roofing, accent and greenery
const PAL := {"plains": ["#a8a090", "#8a8276", "#6a4a30", "#7a3a2a", "#d8c070", "#5a8a3a"], "forest": ["#7a806a", "#5e6656", "#4a3622", "#3e5a2e", "#8ad06a", "#3a6a2a"],
	"frost": ["#b8c4d0", "#98a6b6", "#5a4a40", "#e8eef4", "#9fe8ff", "#d8e4ee"], "hell": ["#4a3632", "#352624", "#2a1a14", "#5a2018", "#ff6a2a", "#3a2a26"],
	"divine": ["#e8e0cc", "#cfc6b0", "#c8a878", "#e8d080", "#fff0b0", "#c8d8a8"], "desert": ["#d0b07a", "#b89660", "#7a5a38", "#c08850", "#40c0c0", "#c8a868"],
	"shattered": ["#6a6a78", "#50505e", "#3a3440", "#4a3a5a", "#c070ff", "#5a5a6a"], "wyrm": ["#5a4a52", "#443840", "#3a2a22", "#6a2a3a", "#c070ff", "#4a4a3a"],
	"thunder": ["#7a808a", "#5a606a", "#4a3a30", "#3a4a6a", "#fff27a", "#4a5a50"], "hour": ["#a898b8", "#887898", "#6a5040", "#c8a050", "#ffd860", "#6a5a78"],
	"verdant": ["#7a8a6a", "#5a6a4a", "#4a3622", "#3a6a2a", "#ff8ac0", "#2a8a2a"], "ashen": ["#6a6460", "#4a4440", "#2a2420", "#3a2a24", "#ff7a3a", "#5a5652"],
	"battle": ["#8a8070", "#6a6050", "#4a3a2a", "#6a2a22", "#c83a2a", "#6a6248"], "unwritten": ["#e8e4d8", "#c8c4b8", "#2a2a2a", "#1a1a2a", "#2a2a3a", "#dcd8cc"],
	"drowned": ["#6a8a84", "#4a6a64", "#3a4a40", "#2a5a6a", "#6ac0b0", "#3a6a5a"]}
## interiors by theme: wall, floor, ceiling, fog, light
const THEME := {"ruin": ["#c8bca0", "#b0a488", "#8a806a", "#0a0806", "#9a8a6a"], "tower": ["#b0b8c8", "#9a8a74", "#707888", "#080a10", "#8a94b0"],
	"crypt": ["#9aa0b4", "#8a8a96", "#707484", "#06070c", "#6878a0"], "mine": ["#8a7a68", "#7a6a58", "#5a4a3a", "#0b0806", "#8a7458"],
	"crystal": ["#a8b8e0", "#8890b8", "#6a70a0", "#080a18", "#9aa8ff"], "vault": ["#d8c890", "#b8a878", "#8a7a50", "#0a0804", "#c0a060"],
	"library": ["#a08a6a", "#8a6a4a", "#6a5038", "#0a0705", "#b09060"], "fort": ["#a0a0a0", "#8a8478", "#707070", "#0a0a0a", "#9a9a9a"],
	"tree": ["#7a6a48", "#6a5a38", "#4a3a22", "#060a04", "#7a9a5a"], "lab": ["#8a9a9a", "#6a7474", "#506060", "#050a0a", "#60b0a0"]}
## the kinds of structure: names, kit, options, category, lands (all if missing), weight, radius, conditions, interior
## [min floors, max floors, dir, theme], loot 0..3, lore, guard, secret chances, puzzles, folk, rare, locked
const T1 := {
	"r_temple": {"n": ["The Broken Temple of {N}", "Shrine of {N}", "The Fallen Sanctum of {N}"], "kit": "temple", "cat": "ruin", "w": 5, "r": 14, "cond": ["weathered", "damaged", "overgrown", "collapsed", "buried"], "in": [1, 2, "down", "crypt"], "loot": 2, "lore": 0.9, "guard": 0.5, "secret": 0.6, "puz": ["symbols", "bells"]},
	"r_library": {"n": ["The Lost Library of {N}", "{N} Reading Hall", "The Silent Archive of {N}"], "kit": "hall", "o": {"w": 14, "d": 9, "win": 1}, "cat": "ruin", "w": 3, "r": 12, "cond": ["weathered", "damaged", "overgrown", "burned"], "in": [1, 2, "down", "library"], "loot": 1, "lore": 1.0, "guard": 0.3, "secret": 0.7, "puz": ["symbols"]},
	"r_palace": {"n": ["The Ruined Palace of {N}", "{N}'s Hall", "The Lost Royal Hall of {N}"], "kit": "fort", "o": {"s": 22, "keep": 1}, "cat": "ruin", "w": 2, "r": 18, "cond": ["weathered", "damaged", "collapsed", "overgrown"], "in": [2, 3, "up", "ruin"], "loot": 3, "lore": 0.9, "guard": 0.7, "secret": 0.7, "puz": ["symbols", "light"]},
	"r_village": {"n": ["The Empty Village of {N}", "Old {N}", "{N}, Forgotten"], "kit": "village", "o": {"n": [4, 7]}, "cat": "ruin", "w": 4, "r": 20, "cond": ["abandoned", "overgrown", "burned", "collapsed"], "loot": 1, "lore": 0.6, "guard": 0.25},
	"r_market": {"n": ["The Old Market of {N}", "{N} Crossroads Market"], "kit": "market", "cat": "ruin", "w": 2, "r": 14, "cond": ["abandoned", "weathered", "overgrown"], "loot": 1, "lore": 0.5, "guard": 0.2},
	"r_fortress": {"n": ["The Collapsed Fortress of {N}", "Fort {N}"], "kit": "fort", "o": {"s": 18}, "cat": "ruin", "w": 3, "r": 15, "cond": ["collapsed", "damaged", "overgrown", "burned"], "in": [1, 2, "up", "fort"], "loot": 2, "lore": 0.6, "guard": 0.8, "secret": 0.5},
	"t_wizard": {"n": ["{N}'s Tower", "The Spire of {N}", "The Arcane Tower of {N}"], "kit": "tower", "o": {"h": [16, 26], "roof": "cone", "cry": 1}, "cat": "tower", "w": 3, "r": 7, "cond": ["weathered", "damaged", "abandoned", "kept"], "in": [3, 5, "up", "tower"], "loot": 2, "lore": 0.8, "guard": 0.6, "secret": 0.5, "puz": ["light", "symbols"]},
	"t_watch": {"n": ["{N} Watchtower", "The Old Watch of {N}"], "kit": "tower", "o": {"h": [10, 15], "roof": "crenel", "sq": 1}, "cat": "tower", "w": 5, "r": 6, "cond": ["weathered", "damaged", "collapsed", "kept"], "in": [2, 3, "up", "fort"], "loot": 1, "lore": 0.4, "guard": 0.5},
	"t_observ": {"n": ["The {N} Observatory", "The Star-Watch of {N}"], "kit": "tower", "o": {"h": [12, 16], "roof": "dome", "wide": 1}, "cat": "tower", "w": 2, "r": 9, "cond": ["abandoned", "weathered", "damaged"], "in": [2, 4, "up", "lab"], "loot": 2, "lore": 1.0, "guard": 0.3, "secret": 0.4, "puz": ["light"]},
	"t_signal": {"n": ["{N} Signal Tower", "The Beacon of {N}"], "kit": "tower", "o": {"h": [12, 18], "roof": "brazier", "sq": 1}, "cat": "tower", "w": 3, "r": 6, "cond": ["weathered", "abandoned", "damaged"], "loot": 1, "lore": 0.5, "guard": 0.3},
	"t_clock": {"n": ["The Clock Tower of {N}", "{N}'s Hour Tower"], "kit": "tower", "o": {"h": [16, 22], "roof": "clock", "sq": 1}, "cat": "tower", "w": 2, "r": 7, "cond": ["damaged", "weathered", "collapsed"], "in": [3, 4, "up", "tower"], "loot": 2, "lore": 0.8, "guard": 0.4, "puz": ["bells"]},
	"t_prison": {"n": ["The Prison Tower of {N}", "{N} Gaol"], "kit": "tower", "o": {"h": [12, 18], "roof": "crenel"}, "cat": "tower", "w": 2, "r": 7, "cond": ["abandoned", "damaged", "weathered"], "in": [2, 4, "up", "crypt"], "loot": 1, "lore": 0.7, "guard": 0.8, "secret": 0.5},
	"t_light": {"n": ["The {N} Light", "{N} Lighthouse"], "kit": "tower", "o": {"h": [14, 20], "roof": "light", "bands": 1}, "cat": "tower", "lands": ["plains", "desert", "frost", "divine"], "w": 1, "r": 6, "cond": ["weathered", "abandoned", "kept"], "in": [2, 3, "up", "tower"], "loot": 1, "lore": 0.6, "guard": 0.2},
	"u_crypt": {"n": ["The Crypt of {N}", "{N}'s Tomb", "The Barrow of {N}"], "kit": "entrance", "o": {"style": "stairs"}, "cat": "under", "w": 5, "r": 6, "cond": ["weathered", "overgrown", "buried"], "in": [2, 3, "down", "crypt"], "loot": 2, "lore": 0.8, "guard": 0.9, "secret": 0.6, "puz": ["symbols", "bells"]},
	"u_mine": {"n": ["The Old {N} Mine", "{N} Diggings"], "kit": "entrance", "o": {"style": "mine"}, "cat": "under", "w": 4, "r": 8, "cond": ["abandoned", "collapsed", "flooded"], "in": [2, 4, "down", "mine"], "loot": 1, "lore": 0.5, "guard": 0.7, "secret": 0.4},
	"u_vault": {"n": ["The Sealed Vault of {N}", "{N}'s Treasury"], "kit": "entrance", "o": {"style": "vault"}, "cat": "under", "w": 2, "r": 8, "cond": ["weathered", "buried"], "in": [2, 3, "down", "vault"], "loot": 3, "lore": 0.6, "guard": 0.9, "secret": 0.6, "puz": ["symbols", "light"]},
	"u_crystal": {"n": ["The {N} Crystal Hollow", "Glimmerdeep of {N}"], "kit": "entrance", "o": {"style": "crystal"}, "cat": "under", "w": 2, "r": 8, "cond": ["new"], "in": [1, 3, "down", "crystal"], "loot": 2, "lore": 0.4, "guard": 0.6, "secret": 0.5, "puz": ["light"]},
	"u_lab": {"n": ["The Abandoned Laboratory of {N}", "{N}'s Workshop Below"], "kit": "entrance", "o": {"style": "hatch"}, "cat": "under", "w": 2, "r": 6, "cond": ["abandoned", "flooded"], "in": [1, 3, "down", "lab"], "loot": 2, "lore": 1.0, "guard": 0.6, "secret": 0.5, "puz": ["symbols"]},
	"n_tree": {"n": ["The Great Hollow Tree of {N}", "{N}'s Elder Oak"], "kit": "tree", "cat": "natural", "lands": ["forest", "plains", "divine"], "w": 3, "r": 12, "cond": ["new", "overgrown"], "in": [1, 3, "up", "tree"], "loot": 1, "lore": 0.5, "guard": 0.4, "secret": 0.6},
	"n_crystal": {"n": ["The {N} Crystals", "Spires of {N}"], "kit": "crystals", "cat": "natural", "w": 3, "r": 10, "cond": ["new"], "loot": 1, "lore": 0.3, "guard": 0.3},
	"n_arch": {"n": ["The {N} Arch", "Gate of {N}"], "kit": "arch", "cat": "natural", "w": 3, "r": 12, "cond": ["new", "weathered"], "loot": 0, "lore": 0.3},
	"n_fossil": {"n": ["The Bones of {N}", "{N} Fossil Bed"], "kit": "fossil", "cat": "natural", "lands": ["desert", "shattered", "plains", "hell", "frost"], "w": 2, "r": 16, "cond": ["buried", "weathered"], "loot": 1, "lore": 0.6, "guard": 0.3},
	"n_float": {"n": ["The Floating Isle of {N}", "{N}'s Drift"], "kit": "float", "cat": "natural", "lands": ["divine", "shattered", "wyrm", "forest"], "w": 1, "r": 10, "cond": ["new"], "loot": 2, "lore": 0.4},
	"m_camp": {"n": ["{N} War Camp", "The {N} Encampment"], "kit": "camp", "cat": "military", "w": 4, "r": 14, "cond": ["kept", "abandoned", "burned"], "loot": 1, "lore": 0.4, "guard": 0.7, "folk": "guard"},
	"m_fort": {"n": ["Border Fort {N}", "{N} Keep"], "kit": "fort", "o": {"s": 16, "flag": 1}, "cat": "military", "w": 2, "r": 13, "cond": ["kept", "damaged", "abandoned"], "in": [1, 2, "up", "fort"], "loot": 2, "lore": 0.5, "guard": 0.6, "folk": "guard"},
	"m_post": {"n": ["{N} Watch Post", "{N} Lookout"], "kit": "post", "cat": "military", "w": 3, "r": 6, "cond": ["kept", "abandoned"], "loot": 1, "lore": 0.3, "guard": 0.4, "folk": "guard"},
	"m_train": {"n": ["The {N} Training Grounds", "{N} Yard"], "kit": "train", "cat": "military", "w": 2, "r": 12, "cond": ["kept", "abandoned"], "loot": 0, "lore": 0.3, "folk": "guard"},
	"s_farm": {"n": ["{N}", "{N} Farms", "{N}stead"], "kit": "village", "o": {"n": [3, 6], "farm": 1}, "cat": "settle", "w": 4, "r": 20, "cond": ["kept", "kept", "weathered"], "loot": 0, "lore": 0.4, "folk": "farmer"},
	"s_hunt": {"n": ["{N} Hunting Lodge", "The {N} Camp"], "kit": "camp", "o": {"hunt": 1}, "cat": "settle", "lands": ["forest", "frost", "plains", "wyrm"], "w": 2, "r": 12, "cond": ["kept"], "loot": 0, "lore": 0.3, "folk": "farmer"},
	"s_shrine": {"n": ["The Hermitage of {N}", "{N} Chapel"], "kit": "village", "o": {"n": [2, 3], "chapel": 1}, "cat": "settle", "w": 2, "r": 16, "cond": ["kept", "weathered"], "loot": 0, "lore": 0.8, "folk": "sage"},
	"x_colossus": {"n": ["The Broken Colossus of {N}", "{N}'s Fallen Giant"], "kit": "colossus", "cat": "special", "w": 1, "r": 20, "cond": ["weathered", "overgrown", "buried"], "loot": 2, "lore": 0.9, "guard": 0.4, "rare": 1},
	"x_grave": {"n": ["The Giant's Grave at {N}", "{N}'s Barrow-Stone"], "kit": "grave", "cat": "special", "w": 1, "r": 16, "cond": ["weathered", "overgrown"], "in": [2, 3, "down", "crypt"], "loot": 3, "lore": 1.0, "guard": 0.8, "secret": 0.7, "puz": ["bells"], "rare": 1},
	"x_star": {"n": ["The Fallen Star of {N}", "{N} Starfall"], "kit": "star", "cat": "special", "w": 1, "r": 16, "cond": ["new"], "in": [1, 2, "down", "crystal"], "loot": 3, "lore": 0.8, "guard": 0.6, "puz": ["light"], "rare": 1},
	"x_throne": {"n": ["The Forgotten Throne of {N}", "{N}'s Empty Seat"], "kit": "throne", "cat": "special", "w": 1, "r": 12, "cond": ["weathered", "overgrown"], "loot": 2, "lore": 1.0, "guard": 0.5, "rare": 1},
	"x_machine": {"n": ["The Silent Engine of {N}", "{N}'s Machine"], "kit": "machine", "cat": "special", "w": 1, "r": 12, "cond": ["damaged", "weathered"], "in": [1, 2, "down", "lab"], "loot": 3, "lore": 0.9, "guard": 0.7, "puz": ["light", "symbols"], "rare": 1},
	"x_door": {"n": ["The Sealed Door of {N}", "{N}'s Gate"], "kit": "door", "cat": "special", "w": 1, "r": 12, "cond": ["weathered"], "in": [2, 3, "down", "vault"], "loot": 3, "lore": 1.0, "guard": 0.8, "secret": 0.6, "puz": ["symbols", "bells"], "rare": 1, "locked": 1}}

## the new lands' own kinds of place (stage 7). "realm" leads into one of the lands below or beyond
const T2 := {
	"a_burned": {"n": ["The Burned Village of {N}", "{N}, After the Fire"], "kit": "village", "o": {"n": [4, 7]}, "cat": "ruin", "lands": ["ashen"], "w": 5, "r": 20, "cond": ["burned"], "loot": 1, "lore": 0.8, "guard": 0.5},
	"a_watch": {"n": ["The Ashen Watch of {N}", "{N} Cinder Tower"], "kit": "tower", "o": {"h": [10, 16], "roof": "crenel", "sq": 1}, "cat": "tower", "lands": ["ashen"], "w": 4, "r": 6, "cond": ["burned", "collapsed"], "in": [2, 3, "up", "fort"], "loot": 1, "lore": 0.6, "guard": 0.6},
	"a_temple": {"n": ["The Ash Temple of {N}", "{N}'s Pyre Shrine"], "kit": "temple", "cat": "ruin", "lands": ["ashen"], "w": 3, "r": 14, "cond": ["burned", "buried"], "in": [1, 3, "down", "crypt"], "loot": 2, "lore": 0.9, "guard": 0.7, "secret": 0.6, "puz": ["symbols"]},
	"a_shelter": {"n": ["{N} Shelter", "The Last Shelter of {N}"], "kit": "camp", "cat": "settle", "lands": ["ashen"], "w": 3, "r": 12, "cond": ["abandoned", "kept"], "loot": 1, "lore": 0.7, "folk": "farmer"},
	"v_druid": {"n": ["The Druid Circle of {N}", "{N} Sanctuary"], "kit": "circle", "cat": "natural", "lands": ["verdant"], "w": 4, "r": 12, "cond": ["overgrown", "new"], "loot": 1, "lore": 0.9, "folk": "sage"},
	"v_bridge": {"n": ["The Old Bridge of {N}", "{N} Span"], "kit": "bridge", "cat": "ruin", "lands": ["verdant", "thunder", "drowned"], "w": 3, "r": 14, "cond": ["weathered", "overgrown", "damaged"], "loot": 0, "lore": 0.5},
	"v_trees": {"n": ["The Tree-Town of {N}", "{N} in the Branches"], "kit": "treehouses", "cat": "settle", "lands": ["verdant"], "w": 3, "r": 16, "cond": ["kept", "overgrown"], "loot": 1, "lore": 0.6, "folk": "farmer"},
	"v_temple": {"n": ["The Green Temple of {N}", "{N}'s Overgrown Sanctum"], "kit": "temple", "cat": "ruin", "lands": ["verdant"], "w": 4, "r": 14, "cond": ["overgrown"], "in": [1, 2, "down", "tree"], "loot": 2, "lore": 0.9, "guard": 0.6, "secret": 0.6, "puz": ["symbols", "bells"]},
	"h_storm": {"n": ["The Storm-Struck Tower of {N}", "{N} Lightning Spire"], "kit": "tower", "o": {"h": [16, 24], "roof": "brazier"}, "cat": "tower", "lands": ["thunder"], "w": 4, "r": 7, "cond": ["damaged", "weathered"], "in": [3, 4, "up", "tower"], "loot": 2, "lore": 0.8, "guard": 0.6, "puz": ["light"]},
	"h_shrine": {"n": ["The Storm Shrine of {N}", "{N} Lightning Rods"], "kit": "rods", "cat": "special", "lands": ["thunder"], "w": 3, "r": 10, "cond": ["weathered", "new"], "loot": 1, "lore": 0.9},
	"h_fort": {"n": ["The Mountain Fortress of {N}", "{N} High Keep"], "kit": "fort", "o": {"s": 20, "keep": 1}, "cat": "military", "lands": ["thunder"], "w": 2, "r": 16, "cond": ["kept", "abandoned", "damaged"], "in": [2, 3, "up", "fort"], "loot": 2, "lore": 0.6, "guard": 0.6, "folk": "guard"},
	"o_clock": {"n": ["The Broken Clock of {N}", "{N}'s Stopped Tower"], "kit": "tilted", "o": {"h": [16, 24], "roof": "clock", "sq": 1}, "cat": "tower", "lands": ["hour"], "w": 4, "r": 8, "cond": ["damaged", "collapsed"], "in": [3, 4, "up", "lab"], "loot": 2, "lore": 0.9, "guard": 0.6, "puz": ["bells"]},
	"o_glass": {"n": ["The Hourglass of {N}", "{N}'s Monument to the Hour"], "kit": "hourglass", "cat": "special", "lands": ["hour"], "w": 3, "r": 10, "cond": ["weathered", "damaged"], "loot": 1, "lore": 1.0},
	"o_lab": {"n": ["The Time-Worn Laboratory of {N}", "{N}'s Unfinished Experiment"], "kit": "entrance", "o": {"style": "hatch"}, "cat": "under", "lands": ["hour"], "w": 3, "r": 6, "cond": ["abandoned"], "in": [2, 3, "down", "lab"], "loot": 2, "lore": 1.0, "guard": 0.7, "puz": ["light", "symbols"]},
	"b_fort": {"n": ["The Abandoned Fortress of {N}", "{N}, Held to the Last"], "kit": "fort", "o": {"s": 20}, "cat": "military", "lands": ["battle"], "w": 4, "r": 16, "cond": ["damaged", "collapsed", "abandoned"], "in": [1, 2, "up", "fort"], "loot": 2, "lore": 0.8, "guard": 0.9},
	"b_siege": {"n": ["The Broken Siege of {N}", "{N}'s Engines"], "kit": "siege", "cat": "military", "lands": ["battle"], "w": 4, "r": 12, "cond": ["damaged", "burned"], "loot": 1, "lore": 0.6, "guard": 0.7},
	"b_memorial": {"n": ["The War Memorial of {N}", "{N}'s Stone of Names"], "kit": "memorial", "cat": "special", "lands": ["battle"], "w": 3, "r": 10, "cond": ["weathered"], "loot": 0, "lore": 1.0},
	"b_camp": {"n": ["The Old Camp of {N}", "{N} Bivouac"], "kit": "camp", "cat": "military", "lands": ["battle"], "w": 3, "r": 14, "cond": ["abandoned", "burned"], "loot": 1, "lore": 0.5, "guard": 0.8},
	"w_unfin": {"n": ["The Unfinished Hall of {N}", "{N}, Half-Imagined"], "kit": "unfinished", "cat": "special", "lands": ["unwritten"], "w": 4, "r": 14, "cond": ["new"], "loot": 2, "lore": 0.9, "guard": 0.5},
	"w_mono": {"n": ["The Monolith of {N}", "{N}'s Blank Stone"], "kit": "monolith", "cat": "special", "lands": ["unwritten", "hour"], "w": 3, "r": 8, "cond": ["new"], "loot": 1, "lore": 1.0},
	"w_door": {"n": ["The Archive Door of {N}", "{N}'s Door to Everything"], "kit": "door", "cat": "under", "lands": ["unwritten", "hour"], "w": 2, "r": 12, "cond": ["weathered"], "realm": "archive", "lore": 0.9, "rare": 1},
	"d_sunk": {"n": ["The Sunken Palace of {N}", "{N}'s Drowned Hall"], "kit": "fort", "o": {"s": 20, "keep": 1}, "cat": "ruin", "lands": ["drowned"], "w": 3, "r": 16, "cond": ["flooded", "buried"], "in": [2, 3, "down", "crypt"], "loot": 3, "lore": 0.9, "guard": 0.8, "secret": 0.6, "puz": ["bells"]},
	"d_temple": {"n": ["The Tide Temple of {N}", "{N}'s Bell Temple"], "kit": "temple", "cat": "ruin", "lands": ["drowned"], "w": 3, "r": 14, "cond": ["flooded"], "in": [1, 3, "down", "crypt"], "loot": 2, "lore": 0.9, "guard": 0.6, "puz": ["bells"]},
	"d_vill": {"n": ["{N}, Flooded", "The Drowned Village of {N}"], "kit": "village", "o": {"n": [4, 6]}, "cat": "ruin", "lands": ["drowned"], "w": 4, "r": 20, "cond": ["flooded"], "loot": 1, "lore": 0.6, "guard": 0.4},
	"d_fort": {"n": ["The Coastal Fort of {N}", "{N} Sea-Wall"], "kit": "fort", "o": {"s": 16, "flag": 1}, "cat": "military", "lands": ["drowned"], "w": 2, "r": 13, "cond": ["kept", "flooded"], "loot": 1, "lore": 0.5, "folk": "guard"},
	"g_hollow": {"n": ["The Hollow Gate of {N}", "{N}'s Way Below"], "kit": "entrance", "o": {"style": "mine"}, "cat": "under", "lands": ["thunder", "ashen", "battle"], "w": 2, "r": 8, "cond": ["weathered", "abandoned"], "realm": "hollow", "lore": 0.8},
	"g_root": {"n": ["The Root Hollow of {N}", "{N}'s Way Down"], "kit": "tree", "cat": "under", "lands": ["verdant"], "w": 2, "r": 12, "cond": ["overgrown"], "realm": "worldroot", "lore": 0.8},
	"f_forge": {"n": ["The Cold Forge of {N}", "{N}'s Old Smithy"], "kit": "forgeruin", "cat": "ruin", "lands": ["__none__"], "w": 0, "r": 9, "cond": ["abandoned", "damaged", "overgrown"], "loot": 1, "lore": 0.7, "guard": 0.3},
	"g_dream": {"n": ["The Dreaming Stones of {N}", "{N}'s Sleeping Circle"], "kit": "circle", "cat": "special", "lands": ["verdant", "hour"], "w": 1, "r": 12, "cond": ["new"], "realm": "dream", "lore": 1.0}}
## the legendary places, one of each, placed first (RLEG): in-floors, dir, theme; "realm" opens below the last floor
const LEGT := {"L_star": [3, 3, "down", "crystal", ""], "L_grave": [3, 3, "down", "crypt", ""], "L_throne": [2, 3, "down", "vault", ""], "L_cathedral": [3, 4, "up", "crystal", ""],
	"L_colossus": [2, 3, "down", "lab", ""], "L_observ": [4, 4, "up", "lab", ""], "L_seafort": [3, 3, "down", "crypt", ""], "L_mountain": [3, 3, "down", "mine", "hollow"]}
const LEGDOOR := {"leg_star": Vector2(0, 12), "leg_grave": Vector2(22, 6), "leg_throne": Vector2(0, -6.5), "leg_cathedral": Vector2(0, 21.5), "leg_colossus": Vector2(8, -6.5),
	"leg_observ": Vector2(0, 8.6), "leg_seafort": Vector2(0, 3), "leg_mountain": Vector2(0, 37.5), "circle": Vector2(0, 0)}
static var T: Dictionary = {}


static func types() -> Dictionary:
	if T.is_empty():
		T = T1.duplicate(true)
		T.merge(T2)
		for id in Lands.data().RLEG:
			var LG: Dictionary = Lands.leg(id); var q: Array = LEGT[id]
			T[id] = {"n": [LG.n], "kit": LG.kit, "cat": "legend", "lands": ["__none__"], "w": 0, "r": LG.r, "cond": [LG.cond], "in": [q[0], q[1], q[2], q[3]], "loot": 3, "lore": 1.0,
				"guard": 1.0, "secret": 0.8, "puz": ["symbols", "light", "bells"], "rare": 1, "leg": 1, "below": q[4]}
	return T

const SYL := [["Ost", "Orn", "Thra", "Kes", "Ulm", "Ira", "Dun", "Mor", "Sel", "Ath", "Gor", "Ryn", "Ost", "Ena", "Hal", "Cyr", "Bel", "Var", "Isk", "Tor", "Mael", "Esh", "Quor", "Lun"],
	["ath", "or", "is", "umn", "eth", "ar", "ion", "os", "ec", "wyn", "dral", "gard", "mere", "hollow", "ford", "reach", "vane", "holm"]]
const CIV := [["the Ostrine star-readers", "who built towers to read the sky"], ["the Orn Dominion", "whose roads once crossed every land"], ["the Kessarine keepers", "who wrote everything down and trusted no one"],
	["the hill-folk of Thrain", "who dug for iron and found worse"], ["the Selmarch pilgrims", "who walked from shrine to shrine and never settled"], ["the first smiths", "who came before Aldmoor and taught fire to obey"],
	["the Drowned Court", "who ruled from the coast until the sea came up"], ["the Lantern Order", "who kept watch for something that never arrived"]]
const EV := ["a long winter emptied it", "fire took it in a single night", "a war it did not start ended it", "its people left, one family at a time, and nobody wrote down why",
	"something underneath it woke", "the river moved and the town did not", "a plague came with the traders", "the last of them sealed the doors from the inside", "it was given up as a ransom",
	"the gods stopped answering here, people said"]
const GLY := ["☉", "☾", "✦", "♁"]
const PZ := {"symbols": {"n": "Rune pillars", "m": "match", "clue": "A mural shows the signs in a row.", "obj": "rune pillar"}, "light": {"n": "Mirrors", "m": "match", "clue": "Scorch marks on the far wall show where the light should fall.", "obj": "mirror"},
	"bells": {"n": "Bells", "m": "order", "clue": "An old verse is carved here: it names the bells in order.", "obj": "bell"}}
const SEC := 340
const DEAD := 70

static var list: Array = []   # every place: {id, t, x, z, land, seed, cond, name, nf, rot}
static var by := {}

var g
var built := {}          # id -> {node, stations, chests, folk, sp}
var stations: Array = [] # outside: {key: "door"|"lore"|"folk", x, z, n, id}
var inside: Array = []   # inside: {key: "next"|"lore"|"puz"|"clue", x, z, n, i, node}
var puz := {}            # the puzzle on this floor
var stream_t := 0.0
var _vmat: StandardMaterial3D


# ---------------------------------------------------------------- placement (rstPois), with the world plan

static func rnd(seed: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new(); r.seed = seed
	return r


static func place() -> void:
	types()
	list = []; by = {}
	var avoid: Array = []   # [x, z, distance]
	for id in Realms.K:
		var k: Dictionary = Realms.K[id]
		avoid.append([k.x, k.z, 220.0])
		if k.has("dun"): avoid.append([k.dun.x, k.dun.z, 220.0])
	for L in Realms.lairs: avoid.append([L.x, L.z, 220.0])
	for t in Realms.TITANS: avoid.append([t.x, t.z, 220.0])
	for t in Realms.towns: avoid.append([t.x, t.z, 220.0])
	for c in Realms.camps: avoid.append([c.x, c.z, 220.0])
	for f in Realms.forges: avoid.append([f.x, f.z, 90.0])
	for c in Realms.caves + Realms.ruins + Realms.homes: avoid.append([c.x, c.z, 45.0])
	_place_legends(avoid)
	_place_gates(avoid)
	var cells := int(Realms.WB / SEC)
	for land in Realms.LANDPOS:
		var li: int = Wild.LANDK.find(land)
		if li < 0: continue
		var gp: Array = Realms.LANDPOS[land]
		var x0: int = Realms.LOFS + gp[0] * Realms.WB; var z0: int = Realms.LOFS + gp[1] * Realms.WB
		var types: Array = T.keys().filter(func(k): return not T[k].has("lands") or land in T[k].lands)
		var grid := {}
		for sz in cells:
			for sx in cells:
				var R := rnd(abs(hash("rst:%s:%d:%d" % [land, sx, sz])))
				if R.randf() > 0.62: continue
				var x := roundi(x0 + sx * SEC + DEAD + R.randf() * (SEC - 2 * DEAD)); var z := roundi(z0 + sz * SEC + DEAD + R.randf() * (SEC - 2 * DEAD))
				# no two neighbours alike, and neighbours of a kind are rarer
				var nb: Array = []
				for q in ["%d,%d" % [sx - 1, sz], "%d,%d" % [sx, sz - 1], "%d,%d" % [sx - 1, sz - 1], "%d,%d" % [sx + 1, sz - 1]]:
					if grid.has(q): nb.append(grid[q])
				var W: Array = []; var tot := 0.0
				for k in types:
					var w: float = float(T[k].w) * (2.0 if T2.has(k) else 1.0) * (0.0 if k in nb else 1.0) * (0.4 if nb.any(func(q): return T[q].cat == T[k].cat) else 1.0)
					W.append(w); tot += w
				if tot <= 0.0: continue
				var r := R.randf() * tot; var kk: String = types[0]
				for i in types.size():
					r -= W[i]
					if r <= 0.0: kk = types[i]; break
				var TT: Dictionary = T[kk]
				var rad: float = TT.r
				if Wild.land_of_block(x >> 2, z >> 2) != li: continue
				var ok := true
				for q in 8:
					var b := q / 8.0 * TAU
					if Wild.land_of_block(int(x + cos(b) * (rad + 30)) >> 2, int(z + sin(b) * (rad + 30)) >> 2) != li: ok = false; break
				if not ok: continue
				if Vector2(x - Realms.KX - 24, z - Realms.KZ - 22).length() < 320.0 or Vector2(x - Realms.WC, z - Realms.WC).length() < 260.0: continue
				if avoid.any(func(a): return Vector2(a[0] - x, a[1] - z).length() < rad + a[2]): continue
				if list.any(func(p): return Vector2(p.x - x, p.z - z).length() < rad + (float(T[p.t].r) + 80.0 if T[p.t].has("leg") else 60.0)): continue
				var id := "s%s%d_%d" % [land.substr(0, 2), sx, sz]
				var seed: int = abs(hash(id))
				var cond: String = TT.cond[R.randi() % TT.cond.size()]
				grid["%d,%d" % [sx, sz]] = kk
				var nf := 0
				if TT.has("in"):
					var R7 := rnd(seed + 7)
					nf = int(TT["in"][0]) + int(R7.randf() * (int(TT["in"][1]) - int(TT["in"][0]) + 1))
				var p := {"id": id, "t": kk, "x": x, "z": z, "land": land, "seed": seed, "cond": cond, "name": name_of(TT, seed), "nf": nf, "rot": (seed % 628) / 100.0}
				list.append(p); by[id] = p
				_stamp(p)
	_place_forges(avoid)   # after the grid, so the places of the old lands stay where they were


## legendary places come first; the ordinary ones fill in around them (rlegPois)
static func _place_legends(avoid: Array) -> void:
	for id in Lands.data().RLEG:
		var LG: Dictionary = Lands.leg(id)
		var land: String = LG.land
		var q: Array = Wild.NEWC.get(land, [0, 0, 0])
		var li: int = Wild.LANDK.find(land)
		var rad: float = LG.r
		var tx: float = Realms.LOFS + (q[0] + q[2] * 0.5 + float(LG.at[0]) * 0.5) * Realms.WB
		var tz: float = Realms.LOFS + (q[1] + float(LG.at[1])) * Realms.WB
		var best = null
		var r := 0.0
		while r < 700.0 and best == null:
			var a := 0.0
			while a < TAU and best == null:
				var x := roundi(tx + cos(a) * r); var z := roundi(tz + sin(a) * r)
				a += maxf(0.12, 15.0 / (r if r > 0.0 else 15.0))
				if Wild.land_of_block(x >> 2, z >> 2) != li: continue
				var ok := true
				for k in 10:
					var b := k / 10.0 * TAU
					if Wild.land_of_block(int(x + cos(b) * (rad + 40)) >> 2, int(z + sin(b) * (rad + 40)) >> 2) != li: ok = false; break
				if not ok: continue
				if avoid.any(func(av): return Vector2(av[0] - x, av[1] - z).length() < rad + av[2]): continue
				if list.any(func(p): return Vector2(p.x - x, p.z - z).length() < rad + float(T[p.t].r) + 40.0): continue
				best = Vector2i(x, z)
			r += 15.0
		if best == null: continue
		var seed: int = abs(hash(id))
		var pl := {"id": id, "t": id, "x": best.x, "z": best.y, "land": land, "seed": seed, "cond": LG.cond, "name": LG.n, "nf": int(LEGT[id][0]), "rot": 0.0, "leg": true}
		list.append(pl); by[id] = pl
		_stamp(pl)


## one gate into each realm below or beyond is always there, near the heart of its land
static func _place_gates(avoid: Array) -> void:
	for kk in ["g_root", "w_door", "g_hollow", "g_dream"]:
		var TT: Dictionary = T[kk]; var land: String = TT.lands[0]
		var q: Array = Wild.NEWC[land]; var li: int = Wild.LANDK.find(land); var rad: float = TT.r
		var tx: float = Realms.LOFS + (q[0] + 0.25 + q[2] * 0.5) * Realms.WB + 260.0; var tz: float = Realms.LOFS + (q[1] + 0.5) * Realms.WB - 220.0
		var best = null; var r := 0.0
		while r < 700.0 and best == null:
			var a := 0.0
			while a < TAU and best == null:
				var x := roundi(tx + cos(a) * r); var z := roundi(tz + sin(a) * r)
				a += maxf(0.12, 15.0 / (r if r > 0.0 else 15.0))
				if Wild.land_of_block(x >> 2, z >> 2) != li: continue
				var ok := true
				for k in 8:
					var b := k / 8.0 * TAU
					if Wild.land_of_block(int(x + cos(b) * (rad + 30)) >> 2, int(z + sin(b) * (rad + 30)) >> 2) != li: ok = false; break
				if not ok or avoid.any(func(av): return Vector2(av[0] - x, av[1] - z).length() < rad + av[2]): continue
				if list.any(func(p): return Vector2(p.x - x, p.z - z).length() < rad + float(T[p.t].r) + 60.0): continue
				best = Vector2i(x, z)
			r += 15.0
		if best == null: continue
		var id: String = "G_" + str(kk); var seed: int = abs(hash(id))
		var pl := {"id": id, "t": kk, "x": best.x, "z": best.y, "land": land, "seed": seed, "cond": TT.cond[0], "name": name_of(TT, seed), "nf": 0, "rot": (seed % 628) / 100.0}
		list.append(pl); by[id] = pl
		_stamp(pl)


## a cold forge in every land, one of the places worth restoring (f_forge)
static func _place_forges(avoid: Array) -> void:
	for land in Realms.LANDPOS:
		var li: int = Wild.LANDK.find(land)
		var gp: Array = Realms.LANDPOS[land]
		var half: float = float(Wild.NEWC[land][2]) if Wild.NEWC.has(land) else 0.5
		var tx: float = Realms.LOFS + (gp[0] + (0.25 + half * 0.5 if Wild.NEWC.has(land) else 0.5)) * Realms.WB - 180.0
		var tz: float = Realms.LOFS + (gp[1] + 0.5) * Realms.WB + 240.0
		var rad := 9.0; var best = null; var r := 0.0
		while r < 900.0 and best == null:
			var a := 0.0
			while a < TAU and best == null:
				var x := roundi(tx + cos(a) * r); var z := roundi(tz + sin(a) * r)
				a += maxf(0.12, 15.0 / (r if r > 0.0 else 15.0))
				if Wild.land_of_block(x >> 2, z >> 2) != li: continue
				if Wild.land_of_block((x + 30) >> 2, z >> 2) != li or Wild.land_of_block((x - 30) >> 2, z >> 2) != li or Wild.land_of_block(x >> 2, (z + 30) >> 2) != li or Wild.land_of_block(x >> 2, (z - 30) >> 2) != li: continue
				if Vector2(x - Realms.KX - 24, z - Realms.KZ - 22).length() < 320.0: continue
				if avoid.any(func(av): return Vector2(av[0] - x, av[1] - z).length() < rad + av[2]): continue
				if list.any(func(p): return Vector2(p.x - x, p.z - z).length() < rad + float(T[p.t].r) + 60.0): continue
				best = Vector2i(x, z)
			r += 15.0
		if best == null: continue
		var id: String = "F_forge_" + str(land); var seed: int = abs(hash(id))
		var TT: Dictionary = T["f_forge"]
		var pl := {"id": id, "t": "f_forge", "x": best.x, "z": best.y, "land": land, "seed": seed, "cond": TT.cond[seed % TT.cond.size()], "name": name_of(TT, seed), "nf": 0, "rot": (seed % 628) / 100.0}
		list.append(pl); by[id] = pl
		_stamp(pl)


static func has_way(TT: Dictionary) -> bool: return TT.has("in") or TT.has("realm")


static func name_of(TT: Dictionary, seed: int) -> String:
	var R := rnd(seed)
	var nm: String = SYL[0][R.randi() % SYL[0].size()] + SYL[1][R.randi() % SYL[1].size()]
	return str(TT.n[R.randi() % TT.n.size()]).replace("{N}", nm)


## clear the ground, flatten it and make the place's walls solid (a dry run of its kit)
static func _stamp(p: Dictionary) -> void:
	var TT: Dictionary = T[p.t]
	var rr: int = int(TT.r) + 4
	Realms._clear(p.x, p.z, rr)
	Realms.spots.append([p.x, p.z, float(TT.r) + 2.0, float(TT.r) + 18.0])
	var K := Kit.new(p, true)
	var dw := world_of(p, door_at(p)) if has_way(TT) else Vector2(INF, INF)
	for c in K.solid:
		var w := world_of(p, Vector2(c.x + 0.5, c.y + 0.5))
		var cx := floori(w.x); var cz := floori(w.y)
		if dw.x != INF and Vector2(cx + 0.5 - dw.x, cz + 0.5 - dw.y).length() < 1.6: continue
		Realms._op(cx, cz, Realms.T_HOUSE)


static func world_of(p: Dictionary, l: Vector2) -> Vector2:
	var c := cos(p.rot); var s := sin(p.rot)
	return Vector2(p.x + 0.5 + l.x * c + l.y * s, p.z + 0.5 - l.x * s + l.y * c)


## where the way in is, in the place's own frame (rstDoorAt)
static func door_at(p: Dictionary) -> Vector2:
	var TT: Dictionary = T[p.t]; var o: Dictionary = TT.get("o", {})
	if LEGDOOR.has(TT.kit): return LEGDOOR[TT.kit]
	match TT.kit:
		"tower": return Vector2(0, (4.2 if o.has("wide") else 2.8) + 0.9)
		"entrance":
			match o.style:
				"mine": return Vector2(0, 4)
				"vault": return Vector2(0, 1.4)
				"hatch": return Vector2(0, 1.6)
				"crystal": return Vector2(0, 2.6)
			return Vector2(0, -0.6)
		"temple": return Vector2(0, -5)
		"hall": return Vector2(0, float(o.get("d", 8)) / 2.0 + 0.9)
		"fort": return Vector2(0, 2.4) if o.has("keep") else Vector2(-float(o.get("s", 16)) / 4.0, -float(o.get("s", 16)) / 4.0 + 2.9)
		"tree": return Vector2(0, 6.4)
		"grave": return Vector2(0, 4.4)
		"star": return Vector2(0, 5.2)
		"machine": return Vector2(0, 3)
		"door": return Vector2(0, 1.8)
	return Vector2(0, float(TT.r) * 0.5)


# ---------------------------------------------------------------- the building kit (rstKit, RSXKIT)

class Kit:
	var p: Dictionary
	var TT: Dictionary
	var C: Dictionary
	var pal: Array
	var R: RandomNumberGenerator
	var dry: bool
	var dmg := 0.0
	var sink := 0.0
	var solid := {}          # Vector2i (local cell) -> true
	var V := PackedVector3Array(); var N := PackedVector3Array(); var CL := PackedColorArray(); var I := PackedInt32Array()
	var glows: Array = []    # [Vector3 local, color, size]
	var water := 0.0
	var det := false         # architecture pass: column bases and capitals, pediments, door surrounds, string courses (never the dice)

	func _init(pp: Dictionary, d: bool) -> void:
		p = pp; TT = Structs.T[p.t]; C = Structs.COND[p.cond]; pal = Structs.PAL.get(p.land, Structs.PAL.plains); dry = d
		det = not d and ArchKit.on("struct_detail")
		R = Structs.rnd(p.seed); dmg = float(C.dmg); sink = -1.2 if C.has("sink") else 0.0
		call("k_" + str(TT.kit))
		if C.has("rubble") or dmg > 0.3: rubble(6 + int(R.randf() * 10), float(TT.r) * 0.8, 0, 0)
		if C.has("water"): water = float(TT.r) * 0.85

	func tone(c) -> Color:
		var k: Color = Color(c) if c is String else c
		if C.has("char"): k = k.lerp(Color("#1c1612"), 0.6)
		if C.has("tint"): k = Color(k.r * C.tint, k.g * C.tint, k.b * C.tint)
		var j := (R.randf() - 0.5) * 0.05
		return Color(clampf(k.r + j, 0, 1), clampf(k.g + j, 0, 1), clampf(k.b + j, 0, 1))

	func add(m: PrimitiveMesh, xf: Transform3D, c, raw := false) -> void:
		var col: Color = tone(c) if not raw else Color(c)
		if dry: return
		xf.origin.y += sink
		var a := m.get_mesh_arrays()
		var base := V.size()
		var bn := xf.basis.inverse().transposed()
		for v in a[Mesh.ARRAY_VERTEX]: V.append(xf * v)
		for n in a[Mesh.ARRAY_NORMAL]: N.append((bn * n).normalized())
		var cnt: int = a[Mesh.ARRAY_VERTEX].size()
		for i in cnt: CL.append(col)
		var idx = a[Mesh.ARRAY_INDEX]
		if idx == null or idx.is_empty():
			for i in cnt: I.append(base + i)
		else:
			for i in idx: I.append(base + i)

	func xf(x: float, y: float, z: float, ry := 0.0) -> Transform3D: return Transform3D(Basis(Vector3.UP, ry), Vector3(x, y, z))

	func box(w: float, h: float, d: float, x: float, y: float, z: float, c, ry := 0.0) -> void:
		var m := BoxMesh.new(); m.size = Vector3(w, h, d); add(m, xf(x, y + h / 2.0, z, ry), c)
	func cyl(rt: float, rb: float, h: float, x: float, y: float, z: float, c, seg := 14) -> void:
		var m := CylinderMesh.new(); m.top_radius = rt; m.bottom_radius = rb; m.height = h; m.radial_segments = seg; m.rings = 1; add(m, xf(x, y + h / 2.0, z), c)
	func cone(r: float, h: float, x: float, y: float, z: float, c, seg := 14) -> void: cyl(0.0, r, h, x, y, z, c, seg)
	func sph(r: float, x: float, y: float, z: float, c, sx := 1.0, sy := 1.0, sz := 1.0) -> void:
		var m := SphereMesh.new(); m.radius = r; m.height = r * 2.0; m.radial_segments = 12; m.rings = 6
		add(m, Transform3D(Basis.from_scale(Vector3(sx, sy, sz)), Vector3(x, y, z)), c)
	func oct(r: float, x: float, y: float, z: float, c, sy := 1.0, raw := false) -> void:
		var m := SphereMesh.new(); m.radius = r; m.height = r * 2.0; m.radial_segments = 4; m.rings = 1
		add(m, Transform3D(Basis.from_scale(Vector3(1, sy, 1)), Vector3(x, y, z)), c, raw)
	func torus(rr: float, tube: float, xform: Transform3D, c) -> void:
		var m := TorusMesh.new(); m.inner_radius = rr - tube; m.outer_radius = rr + tube; m.rings = 24; m.ring_segments = 8
		add(m, xform, c)
	func dark(w: float, h: float, d: float, x: float, y: float, z: float, ry := 0.0) -> void:
		var m := BoxMesh.new(); m.size = Vector3(w, h, d); add(m, xf(x, y, z, ry), "#050403", true)
	func glow(y: float, c: String, s: float, x := 0.0, z := 0.0) -> void: glows.append([Vector3(x, y, z), c, s])

	func sol(x: float, z: float) -> void: solid[Vector2i(roundi(x - 0.5), roundi(z - 0.5))] = true
	func solid_box(x0: float, z0: float, x1: float, z1: float) -> void:
		var z := minf(z0, z1)
		while z <= maxf(z0, z1):
			var x := minf(x0, x1)
			while x <= maxf(x0, x1): sol(x, z); x += 0.8
			z += 0.8
	func solid_circ(cx: float, cz: float, r: float) -> void:
		var z := -r
		while z <= r:
			var x := -r
			while x <= r:
				if x * x + z * z <= r * r: sol(cx + x, cz + z)
				x += 0.8
			z += 0.8

	## a wall cut into blocks: condition knocks blocks down; doors and windows stay open
	func wall(x1: float, z1: float, x2: float, z2: float, h: float, t: float, c, o := {}) -> void:
		var L := Vector2(x2 - x1, z2 - z1).length(); var a := atan2(z2 - z1, x2 - x1)
		var n := maxi(1, roundi(L / 1.6)); var sl := L / n
		for i in n:
			var f0 := float(i) / n; var f1 := float(i + 1) / n; var fm := (f0 + f1) / 2.0
			if o.has("door") and fm > o.door[0] and fm < o.door[1]: continue
			var hh := h
			if R.randf() < dmg: hh = h * (0.15 + R.randf() * 0.6)
			if C.has("rubble") and R.randf() < dmg * 0.45: continue
			var cx := x1 + (x2 - x1) * fm; var cz := z1 + (z2 - z1) * fm
			box(sl + 0.02, hh, t, cx, 0, cz, c, -a)
			if hh > 0.9:
				var s := -sl / 2.0
				while s <= sl / 2.0: sol(cx + cos(a) * s, cz + sin(a) * s); s += 0.7
			if o.has("win") and hh > h * 0.85 and i % 2 == 1: dark(sl * 0.35, h * 0.22, t + 0.06, cx, h * 0.6, cz, -a)
			if C.has("vine") and R.randf() < 0.45: box(sl * 0.8, hh * (0.3 + R.randf() * 0.6), t + 0.08, cx, 0, cz, pal[5], -a)

	func rubble(n: int, rad: float, cx: float, cz: float, c = null) -> void:
		for i in n:
			var a := R.randf() * TAU; var d := R.randf() * rad; var s := 0.3 + R.randf() * 0.7
			var ry := R.randf() * 3.0; var rx := (R.randf() - 0.5) * 0.6
			var m := BoxMesh.new(); m.size = Vector3(s, s * 0.6, s * 0.8)
			add(m, Transform3D(Basis(Vector3.UP, ry) * Basis(Vector3.RIGHT, rx), Vector3(cx + cos(a) * d, s * 0.25, cz + sin(a) * d)), c if c != null else pal[1])

	func roof(w: float, d: float, h: float, x: float, y: float, z: float, c, ry := 0.0) -> void:
		if C.has("noroof") or R.randf() < dmg * 0.5: return
		for s in [-1.0, 1.0]:
			var m := BoxMesh.new(); m.size = Vector3(w + 0.4, 0.18, Vector2(d / 2.0, h).length() + 0.25)
			var inner := Transform3D(Basis(Vector3.RIGHT, s * atan2(h, d / 2.0)), Vector3(0, h / 2.0, -s * d / 4.0))
			add(m, Transform3D(Basis(Vector3.UP, ry), Vector3(x, y, z)) * inner, c)

	func door(x: float, z: float, ry := 0.0, w := 1.2, h := 2.0) -> void:
		dark(w, h, 0.12, x, h / 2.0, z, ry)
		if det:   # a dressed stone surround: jambs and a lintel standing proud
			var u := Vector3(cos(ry), 0, -sin(ry))
			for s in [-1.0, 1.0]: dbox(0.22, h + 0.1, 0.26, x + u.x * s * (w / 2.0 + 0.11), 0, z + u.z * s * (w / 2.0 + 0.11), pal[1], ry)
			dbox(w + 0.66, 0.28, 0.3, x, h + 0.05, z, pal[1], ry)

	# ---- architectural detail (det only): fixed colours, no dice, so the place's layout and solids never change
	func dcol(c) -> Color:
		var k: Color = Color(c) if c is String else c
		if C.has("char"): k = k.lerp(Color("#1c1612"), 0.6)
		if C.has("tint"): k = Color(k.r * C.tint, k.g * C.tint, k.b * C.tint)
		return k
	func dbox(w: float, h: float, d: float, x: float, y: float, z: float, c, ry := 0.0) -> void:
		var m := BoxMesh.new(); m.size = Vector3(w, h, d); add(m, xf(x, y + h / 2.0, z, ry), dcol(c), true)
	func dcyl(rt: float, rb: float, h: float, x: float, y: float, z: float, c, seg := 12) -> void:
		var m := CylinderMesh.new(); m.top_radius = rt; m.bottom_radius = rb; m.height = h; m.radial_segments = seg; m.rings = 1
		add(m, xf(x, y + h / 2.0, z), dcol(c), true)

	# ---- the kits
	func k_temple() -> void:
		var W := 9.0 + R.randf() * 4.0; var D := 13.0 + R.randf() * 5.0
		box(W + 3, 0.6, D + 3, 0, 0, 0, pal[1]); box(W + 1.6, 0.5, D + 1.6, 0, 0.6, 0, pal[0])
		var nc := roundi(D / 2.6)
		for s in [-1.0, 1.0]:
			for i in nc:
				var z := -D / 2.0 + 0.8 + i * (D - 1.6) / (nc - 1)
				var h := 2.0 + R.randf() * 4.0 if R.randf() < dmg else 6.5
				cyl(0.42, 0.5, h, s * W / 2.0, 1.1, z, pal[0], 10)
				if det:   # a moulded base, and a capital under the abacus
					dbox(1.08, 0.18, 1.08, s * W / 2.0, 1.1, z, pal[1]); dcyl(0.56, 0.62, 0.2, s * W / 2.0, 1.28, z, pal[1])
					if h > 3: dcyl(0.62, 0.44, 0.34, s * W / 2.0, 1.1 + h - 0.34, z, pal[1])
				if h > 3: box(1.1, 0.35, 1.1, s * W / 2.0, 1.1 + h, z, pal[1])
				solid_box(s * W / 2.0 - 0.4, z - 0.4, s * W / 2.0 + 0.4, z + 0.4)
		if R.randf() > dmg:
			box(W + 0.8, 0.6, D + 0.8, 0, 7.6, 0, pal[1])
			if det:   # a cornice under the roof plate and a pediment at each end
				dbox(W + 1.2, 0.22, D + 1.2, 0, 8.2, 0, pal[1])
				for e in [-1.0, 1.0]:
					var pm := PrismMesh.new(); pm.size = Vector3(W + 1.0, 1.9, 0.5)
					add(pm, xf(0, 8.42 + 0.95, e * (D / 2.0 + 0.2)), dcol(pal[0]), true)
		wall(-W / 2.0 + 0.6, -D / 2.0 + 0.6, W / 2.0 - 0.6, -D / 2.0 + 0.6, 5.5, 0.5, pal[0])
		box(2, 1.1, 1.2, 0, 1.1, -D / 2.0 + 2.2, pal[1]); sph(0.6, 0, 3.3, -D / 2.0 + 2.2, pal[4], 1, 1.6, 1)
		for i in 4: box(W + 3 - i * 0.5, 0.25, 0.8, 0, 0, D / 2.0 + 1.9 + i * 0.6, pal[1])
		dark(1.6, 0.04, 2.2, 0, 1.13, -5)

	func k_hall() -> void:
		var o: Dictionary = TT.get("o", {}); var W: float = o.get("w", 10); var D: float = o.get("d", 8); var H := 4.2
		box(W + 1, 0.3, D + 1, 0, 0, 0, pal[1])
		var wo := {"win": 1} if o.has("win") else {}
		wall(-W / 2, -D / 2, W / 2, -D / 2, H, 0.45, pal[0], wo)
		var wd := wo.duplicate(); wd.door = [0.42, 0.58]
		wall(-W / 2, D / 2, W / 2, D / 2, H, 0.45, pal[0], wd)
		wall(-W / 2, -D / 2, -W / 2, D / 2, H, 0.45, pal[0], wo); wall(W / 2, -D / 2, W / 2, D / 2, H, 0.45, pal[0], wo)
		roof(W, D, 3, 0, H, 0, pal[3]); door(0, D / 2 + 0.05)
		if det:   # quoins up the corners and a plinth course, which a ruin keeps even where its walls fell
			for q in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				for i in 4:
					var lw := 0.7 if i % 2 == 0 else 0.45
					if i * 1.0 + 0.9 > H * (1.0 - dmg): break
					dbox(lw, 0.46, lw, q.x * W / 2, i * 1.0 + 0.3, q.y * D / 2, pal[1])
			dbox(W + 0.7, 0.3, 0.7, 0, 0.0, -D / 2, pal[1]); dbox(0.7, 0.3, D + 0.7, -W / 2, 0.0, 0, pal[1]); dbox(0.7, 0.3, D + 0.7, W / 2, 0.0, 0, pal[1])

	func k_fort() -> void:
		var o: Dictionary = TT.get("o", {}); var S: float = o.get("s", 16); var H := 5.5
		for q in [[-S / 2, -S / 2, S / 2, -S / 2, 0], [S / 2, -S / 2, S / 2, S / 2, 0], [S / 2, S / 2, -S / 2, S / 2, 1], [-S / 2, S / 2, -S / 2, -S / 2, 0]]:
			wall(q[0], q[1], q[2], q[3], H, 0.9, pal[0], {"door": [0.42, 0.58]} if q[4] else {})
		for q in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			var h := 4.0 + R.randf() * 4.0 if R.randf() < dmg else H + 3.5
			cyl(1.9, 2.2, h, q.x * S / 2, 0, q.y * S / 2, pal[1], 12); solid_circ(q.x * S / 2, q.y * S / 2, 2)
			if det:   # a battered foot and a string course
				dcyl(2.25, 2.45, 0.9, q.x * S / 2, 0, q.y * S / 2, pal[0], 12)
				if h > 3.5: dcyl(2.05, 2.05, 0.22, q.x * S / 2, h - 1.2, q.y * S / 2, pal[0], 12)
			if h > H + 2:
				for i in 6:
					var a := i / 6.0 * TAU
					box(0.7, 0.8, 0.7, q.x * S / 2 + cos(a) * 1.6, h, q.y * S / 2 + sin(a) * 1.6, pal[1])
		if o.has("keep"):
			box(7, 8, 7, 0, 0, -2, pal[0]); solid_box(-3.4, -5.4, 3.4, 1.4); roof(7, 7, 3, 0, 8, -2, pal[3]); door(0, 1.55)
		else:
			box(5, 3.4, 4, -S / 4, 0, -S / 4, pal[2]); roof(5, 4, 2, -S / 4, 3.4, -S / 4, pal[3])
			solid_box(-S / 4 - 2.4, -S / 4 - 1.9, -S / 4 + 2.4, -S / 4 + 1.9); door(-S / 4, -S / 4 + 2.05)
		if o.has("flag") and not C.has("char"):
			cyl(0.08, 0.08, 6, S / 2, H + 3.5, S / 2, pal[2], 6); box(1.6, 1, 0.05, S / 2 + 0.85, H + 8.6, S / 2, pal[4])

	func k_village() -> void:
		var o: Dictionary = TT.get("o", {}); var n: int = int(o.n[0]) + int(R.randf() * (int(o.n[1]) - int(o.n[0]) + 1))
		cyl(0.9, 1, 0.8, 0, 0, 0, pal[1], 12); box(0.1, 1.6, 0.1, -0.7, 0.8, 0, pal[2]); box(0.1, 1.6, 0.1, 0.7, 0.8, 0, pal[2]); box(1.8, 0.15, 0.3, 0, 2.3, 0, pal[2]); solid_circ(0, 0, 1)
		for i in n:
			var a := i / float(n) * TAU + R.randf() * 0.4; var d := 8.0 + R.randf() * 7.0
			var x := cos(a) * d; var z := sin(a) * d; var w := 4.0 + R.randf() * 2.0; var dd := 3.5 + R.randf() * 1.5; var ry := -a + PI / 2.0
			var cx := cos(-ry); var sx := sin(-ry)
			var big: bool = o.has("chapel") and i == 0
			var H := 4.5 if big else 2.8; var ww := w + 2.0 if big else w
			for q in [[-ww / 2, -dd / 2, ww / 2, -dd / 2, 0], [ww / 2, -dd / 2, ww / 2, dd / 2, 0], [ww / 2, dd / 2, -ww / 2, dd / 2, 1], [-ww / 2, dd / 2, -ww / 2, -dd / 2, 0]]:
				var P1 := Vector2(x + q[0] * cx - q[1] * sx, z + q[0] * sx + q[1] * cx); var P2 := Vector2(x + q[2] * cx - q[3] * sx, z + q[2] * sx + q[3] * cx)
				wall(P1.x, P1.y, P2.x, P2.y, H, 0.3, pal[0] if i % 2 else pal[2], {"door": [0.4, 0.6], "win": 1} if q[4] else {"win": 1})
			roof(ww, dd, 2.2, x, H, z, pal[3], ry)
			if big and not C.has("noroof"): box(1.4, 4, 1.4, x, H, z, pal[0]); cone(1.1, 2.6, x, H + 4, z, pal[3], 4)
			if o.has("farm") and i % 2 == 0:
				var fx := x * 1.45; var fz := z * 1.45
				box(5, 0.12, 4, fx, 0, fz, "#5a4026")
				for r in 4: box(4.6, 0.35, 0.25, fx, 0.12, fz - 1.5 + r, "#2a2418" if C.has("char") else "#6a9a3a")

	func k_market() -> void:
		for i in 6:
			var a := i / 6.0 * TAU; var x := cos(a) * 7.0; var z := sin(a) * 7.0
			for q in [Vector2(-1, -0.8), Vector2(1, -0.8), Vector2(-1, 0.8), Vector2(1, 0.8)]: box(0.15, 2.2, 0.15, x + q.x, 0, z + q.y, pal[2])
			if R.randf() > dmg: box(2.6, 0.1, 2.2, x, 2.2, z, [pal[4], pal[3], "#c8a070"][i % 3])
			box(2, 0.8, 0.6, x, 0, z, pal[2]); solid_box(x - 1, z - 0.4, x + 1, z + 0.4)
		cyl(2.2, 2.4, 0.6, 0, 0, 0, pal[1], 16); cyl(0.6, 0.8, 2.2, 0, 0.6, 0, pal[0], 10)

	func k_tower() -> void:
		var o: Dictionary = TT.get("o", {})
		var H0: float = float(o.h[0]) + R.randf() * (float(o.h[1]) - float(o.h[0]))
		var broken := R.randf() < dmg
		var H := H0 * (0.55 + R.randf() * 0.25) if broken else H0
		var rad := 4.2 if o.has("wide") else 2.8; var sq: bool = o.has("sq")
		if sq: box(rad * 2, H, rad * 2, 0, 0, 0, pal[0]); solid_box(-rad, -rad, rad, rad)
		else: cyl(rad, rad * 1.12, H, 0, 0, 0, pal[0], 16); solid_circ(0, 0, rad)
		if det:   # a plinth course at the foot
			if sq: dbox(rad * 2 + 0.4, 0.6, rad * 2 + 0.4, 0, 0, 0, pal[1])
			else: dcyl(rad * 1.18, rad * 1.24, 0.6, 0, 0, 0, pal[1], 16)
		var f := 1
		while f < H / 3.5:
			if sq: box(rad * 2 + 0.3, 0.3, rad * 2 + 0.3, 0, f * 3.5, 0, pal[1])
			else: cyl(rad + 0.15, rad + 0.15, 0.3, 0, f * 3.5, 0, pal[1], 16)
			for w in 4:
				var a := w / 4.0 * TAU + f * 0.7
				dark(0.55, 1.1, 0.3, cos(a) * (rad + 0.05), f * 3.5 + 1.4, sin(a) * (rad + 0.05), -a + PI / 2.0)
			f += 1
		door(0, rad + 0.05, 0, 1.3, 2.2)
		if not broken:
			match str(o.roof):
				"cone":
					cone(rad + 0.8, rad * 2.2, 0, H, 0, pal[3], 14)
					if o.has("cry"): oct(0.6, 0, H + rad * 2.2 + 1, 0, pal[4], 1.6, true); glow(H + rad * 2.2 + 1, pal[4], 3)
				"crenel":
					if det:   # corbels carry the parapet out over the wall (machicolations)
						for i in 14:
							var ca := i / 14.0 * TAU
							dbox(0.3, 0.5, 0.4, cos(ca) * (rad + 0.05), H - 0.7, sin(ca) * (rad + 0.05), pal[1], -ca)
						if not sq: dcyl(rad + 0.25, rad + 0.25, 0.25, 0, H - 0.25, 0, pal[1], 16)
						else: dbox(rad * 2 + 0.5, 0.25, rad * 2 + 0.5, 0, H - 0.25, 0, pal[1])
					for i in 10:
						var a := i / 10.0 * TAU
						box(0.8, 0.9, 0.8, cos(a) * (rad - 0.2), H, sin(a) * (rad - 0.2), pal[1])
				"dome": sph(rad, 0, H, 0, "#8aa0b8", 1, 0.75, 1); box(0.5, 0.2, rad * 2.1, 0, H + rad * 0.5, 0, "#2a2a30", 0.4)
				"brazier": cyl(1.4, 0.8, 1, 0, H, 0, "#4a4040", 10); glow(H + 1.6, "#ff8a2a", 4)
				"clock":
					for q in [[0.0, rad + 0.06, 0.0], [rad + 0.06, 0.0, PI / 2.0]]:
						var m := CylinderMesh.new(); m.top_radius = 1.4; m.bottom_radius = 1.4; m.height = 0.12; m.radial_segments = 20
						add(m, Transform3D(Basis(Vector3.UP, q[2]) * Basis(Vector3.RIGHT, PI / 2.0), Vector3(q[0], H - 2.2, q[1])), "#e8e0c8", true)
					cone(rad * 1.5, 4, 0, H, 0, pal[3], 4)
				"light": cyl(rad * 0.8, rad * 0.8, 2, 0, H, 0, "#e8e8e0", 12); cone(rad * 0.9, 1.6, 0, H + 2, 0, pal[3], 12); glow(H + 1, "#fff0a0", 6)
		else: rubble(10, rad * 2.5, 0, 0)
		if o.has("bands"):
			var b := 0.0
			while b < H: cyl(rad + 0.05, rad + 0.05, 1.2, 0, b + 1, 0, "#a03030", 16); b += 4.0

	func k_entrance() -> void:
		var st: String = TT.o.style
		match st:
			"stairs":
				box(5, 0.4, 6, 0, 0, 0, pal[1])
				for s in [-1.0, 1.0]: box(0.8, 3.4, 1, s * 1.8, 0, 1.2, pal[0])
				box(4.4, 0.9, 1, 0, 3.4, 1.2, pal[0]); dark(2.8, 0.06, 3, 0, 0.45, -0.6)
				solid_box(-2.4, 1, -1.4, 1.5); solid_box(1.4, 1, 2.4, 1.5)
				for i in 6: box(0.5 + R.randf(), 0.6 + R.randf() * 1.4, 0.5 + R.randf(), (R.randf() - 0.5) * 9, 0, (R.randf() - 0.5) * 9, pal[1])
			"mine":
				sph(6, 0, 0, -3, pal[1], 1.2, 0.75, 1); solid_circ(0, -3, 5.5)
				for s in [-1.0, 1.0]: box(0.4, 3, 0.4, s * 1.4, 0, 3.1, pal[2])
				box(3.4, 0.4, 0.5, 0, 3, 3.1, pal[2]); dark(2.4, 2.8, 0.05, 0, 1.4, 3.05)
				box(0.12, 0.12, 6, -0.5, 0, 6, "#4a4a50"); box(0.12, 0.12, 6, 0.5, 0, 6, "#4a4a50"); box(1.6, 1, 1.2, 2.5, 0, 6, pal[2])
			"vault":
				box(9, 6, 4, 0, 0, -2, pal[0]); solid_box(-4.5, -4, 4.5, 0)
				var m := CylinderMesh.new(); m.top_radius = 2.1; m.bottom_radius = 2.1; m.height = 0.5; m.radial_segments = 24
				add(m, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0, 2.6, 0.15)), "#6a5a40", true)
				box(10, 0.6, 5, 0, 6, -2, pal[1])
				for s in [-1.0, 1.0]: cyl(0.5, 0.6, 6, s * 3.6, 0, 0.4, pal[1], 10)
			"crystal":
				dark(4, 0.04, 4, 0, 0.05, 0)
				for i in 9:
					var a := i / 9.0 * TAU; var d := 2.6 + R.randf() * 1.6; var h := 1.5 + R.randf() * 3.5; var rz := (R.randf() - 0.5) * 0.5
					var m2 := SphereMesh.new(); m2.radius = 0.7; m2.height = 1.4; m2.radial_segments = 4; m2.rings = 1
					add(m2, Transform3D(Basis(Vector3.BACK, rz) * Basis.from_scale(Vector3(0.7, h, 0.7)), Vector3(cos(a) * d, h * 0.6, sin(a) * d)), "#9fd0ff", true)
				glow(0.8, "#9fd0ff", 5)
			"hatch":
				box(4, 0.3, 4, 0, 0, 0, pal[1]); box(2, 0.2, 2, 0, 0.3, 0, "#5a5a60"); dark(1.6, 0.05, 1.6, 0, 0.52, 0)
				box(0.15, 1.8, 0.15, 1.8, 0, 1.8, "#5a5a60"); box(2, 1.2, 1.4, -3.5, 0, 1, pal[2])

	func k_tree() -> void:
		cyl(4.2, 6, 22, 0, 0, 0, "#5a4028", 16); solid_circ(0, 0, 4.5)
		for i in 7:
			var a := i / 7.0 * TAU + R.randf() * 0.4
			var m := CylinderMesh.new(); m.top_radius = 0.6; m.bottom_radius = 1.6; m.height = 8; m.radial_segments = 8
			add(m, Transform3D(Basis(Vector3.UP, -a) * Basis(Vector3.BACK, PI / 2.0 - 0.35), Vector3(cos(a) * 6, 1.2, sin(a) * 6)), "#4a3620")
		for i in 9:
			var a := R.randf() * TAU; var d := R.randf() * 8.0
			sph(5 + R.randf() * 3, cos(a) * d, 22 + R.randf() * 6, sin(a) * d, "#3a6a2a" if C.has("vine") else ("#4a6a4a" if pal[5] == "#d8e4ee" else "#3e7a32"), 1, 0.7, 1)
		dark(2.4, 3.6, 0.1, 0, 1.8, 5.6)

	func k_crystals() -> void:
		for i in 14:
			var a := R.randf() * TAU; var d := R.randf() * 8.0; var h := 3.0 + R.randf() * 9.0
			var sx := 0.9 + R.randf(); var sz := 0.9 + R.randf(); var rz := (R.randf() - 0.5) * 0.7; var rx := (R.randf() - 0.5) * 0.5
			var m := SphereMesh.new(); m.radius = 1.0; m.height = 2.0; m.radial_segments = 4; m.rings = 1
			add(m, Transform3D(Basis(Vector3.RIGHT, rx) * Basis(Vector3.BACK, rz) * Basis.from_scale(Vector3(sx, h, sz)), Vector3(cos(a) * d, h * 0.7, sin(a) * d)), pal[4], true)
			if h > 6: solid_circ(cos(a) * d, sin(a) * d, 0.9)
		glow(4, pal[4], 10)

	func k_arch() -> void:
		var tube := 1.6 + R.randf()
		torus(9, tube, Transform3D(Basis(Vector3.RIGHT, PI / 2.0) * Basis.from_scale(Vector3(1, 0.8, 1.2)), Vector3.ZERO), pal[1])
		solid_circ(-9, 0, 1.6); solid_circ(9, 0, 1.6); rubble(8, 10, 0, 0, pal[0])

	func k_fossil() -> void:
		for i in 9:
			torus(3.2 + sin(i / 8.0 * PI) * 2.0, 0.32, Transform3D(Basis(Vector3.UP, PI / 2.0) * Basis(Vector3.RIGHT, PI / 2.0), Vector3(-12 + i * 2.8, 0, 0)), "#e8dcc0")
		box(26, 0.9, 0.9, 1, 0.3, 0, "#d8ccb0"); sph(2.4, 14, 1.6, 0, "#e0d4b8", 1.6, 0.9, 1); solid_box(-12, -0.5, 14, 0.5)

	func k_float() -> void:
		var y := 14.0 + R.randf() * 6.0
		var m := CylinderMesh.new(); m.top_radius = 7.0; m.bottom_radius = 0.0; m.height = 10; m.radial_segments = 10
		add(m, xf(0, y - 5, 0), pal[1])
		cyl(7, 7, 0.8, 0, y, 0, pal[5], 12); cyl(0.5, 0.7, 4, 2, y + 0.8, 1, "#5a4028", 8); sph(2.6, 2, y + 5.6, 1, "#3e7a32")
		for i in 4: oct(0.8, (R.randf() - 0.5) * 10, 2 + R.randf() * 3, (R.randf() - 0.5) * 10, pal[4], 2, true)
		glow(y - 2, pal[4], 8)

	func k_camp() -> void:
		var o: Dictionary = TT.get("o", {})
		for i in 24:
			var a := i / 24.0 * TAU
			if abs(sin(a)) > 0.97 and cos(a) > 0: continue
			var h := 0.8 if R.randf() < dmg else 2.0
			cyl(0.14, 0.18, h, cos(a) * 11, 0, sin(a) * 11, pal[2], 5)
			if h > 1: solid_box(cos(a) * 11 - 0.3, sin(a) * 11 - 0.3, cos(a) * 11 + 0.3, sin(a) * 11 + 0.3)
		var tc := "#8a6a48" if o.has("hunt") else ("#2a2420" if C.has("char") else "#b8a888")
		for i in 5:
			var a := i / 5.0 * TAU + 0.3; var x := cos(a) * 6; var z := sin(a) * 6
			var m := CylinderMesh.new(); m.top_radius = 0.0; m.bottom_radius = 2.0; m.height = 2.6; m.radial_segments = 4
			add(m, xf(x, 1.3, z, -a + PI / 4.0), tc); solid_circ(x, z, 1.2)
		cyl(1, 1.1, 0.3, 0, 0, 0, "#3a3430", 10)
		if not C.has("char") and p.cond != "abandoned": glow(0.7, "#ff8a2a", 2.5)
		if o.has("hunt"):
			box(3, 0.15, 1, 3, 1.6, -2, pal[2])
			for i in 3: box(0.5, 0.8, 0.2, 2 + i, 0.9, -2, "#8a5a3a")
		else:
			cyl(0.08, 0.08, 5, -2, 0, -2, pal[2], 6); box(1.3, 0.9, 0.05, -1.3, 4.2, -2, "#2a2420" if C.has("char") else "#c83a2a")

	func k_post() -> void:
		for q in [Vector2(-1.6, -1.6), Vector2(1.6, -1.6), Vector2(1.6, 1.6), Vector2(-1.6, 1.6)]:
			box(0.3, 6, 0.3, q.x, 0, q.y, pal[2]); solid_box(q.x - 0.2, q.y - 0.2, q.x + 0.2, q.y + 0.2)
		box(4, 0.3, 4, 0, 6, 0, pal[2])
		for s in [-1.0, 1.0]: box(4, 1, 0.15, 0, 6.3, s * 2, pal[2]); box(0.15, 1, 4, s * 2, 6.3, 0, pal[2])
		roof(4.4, 4.4, 1.6, 0, 7.4, 0, pal[3])
		for i in 6: box(0.15, 0.08, 1.4, 1.9, i, 2.5, pal[2])

	func k_train() -> void:
		for i in 20:
			var a := i / 20.0 * TAU
			box(0.15, 1.1, 0.15, cos(a) * 10, 0, sin(a) * 10, pal[2])
		for i in 5:
			var x := -6.0 + i * 3.0; var z := -2.0
			cyl(0.12, 0.12, 1.6, x, 0, z, pal[2], 6); sph(0.4, x, 1.8, z, "#c8a868", 1, 1.3, 1); box(1.2, 0.15, 0.15, x, 1.4, z, pal[2])
		for i in 3:
			var m := CylinderMesh.new(); m.top_radius = 0.9; m.bottom_radius = 0.9; m.height = 0.1; m.radial_segments = 14
			add(m, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(-4 + i * 4, 1.2, 5)), "#c83a2a")
		box(4, 1, 1, 5, 0, -6, pal[2])

	func k_colossus() -> void:
		sph(4.2, -6, 2, -4, pal[0], 1, 1.15, 1); box(2.4, 1.2, 1.2, -6, 3.2, -0.4, pal[1])
		for i in 2: box(0.9, 0.6, 0.4, -7.3 + i * 2.6, 3.6, -0.25, "#141210")
		cyl(2.6, 3, 10, 7, 0, 3, pal[0], 10); box(7, 3, 3, 4, 0, -9, pal[0])
		for i in 5: box(0.9, 0.9, 4, 10 + i * 1.1, 0, -8 + (i % 2), pal[0])
		var m := CylinderMesh.new(); m.top_radius = 1.6; m.bottom_radius = 1.8; m.height = 12; m.radial_segments = 8
		add(m, Transform3D(Basis(Vector3.BACK, PI / 2.0), Vector3(-2, 1.6, 9)), pal[1])
		solid_circ(-6, -4, 4.2); solid_circ(7, 3, 3); solid_box(0.5, -10.5, 7.5, -7.5)

	func k_grave() -> void:
		box(16, 1.2, 7, 0, 0, 0, pal[1]); box(14, 1.4, 5, 0, 1.2, 0, pal[0]); box(0.8, 16, 2.4, 0, 0, -5.2, "#8a8a90"); box(7, 0.8, 1, 0, 11, -5.2, "#8a8a90")
		solid_box(-8, -3.5, 8, 3.5); solid_box(-0.6, -6.4, 0.6, -4)
		for i in 6: box(1, 1.6 + R.randf() * 2, 0.5, -7 + i * 2.8, 0, 5.4, pal[1])
		dark(2, 2.6, 0.1, 0, 1.3, 3.56)

	func k_star() -> void:
		torus(10, 2.2, Transform3D(Basis.from_scale(Vector3(1, 0.45, 1)), Vector3.ZERO), "#4a3a30")
		sph(4.2, 0, 2, 0, "#2a2a3a")
		for i in 8: oct(0.6, (R.randf() - 0.5) * 14, 0.5, (R.randf() - 0.5) * 14, "#9fe8ff", 2, true)
		glow(4, "#c8b0ff", 14); solid_circ(0, 0, 4.5); dark(2, 2.4, 0.1, 0, 1.4, 4.3)

	func k_throne() -> void:
		for i in 4: box(10 - i * 2, 0.6, 8 - i * 1.6, 0, i * 0.6, -1, pal[1])
		box(2.4, 5, 2, 0, 2.4, -3.5, pal[4]); box(2.6, 0.5, 2.4, 0, 3.6, -2.6, pal[4])
		for s in [-1.0, 1.0]: box(0.4, 1.2, 2, s * 1.2, 4.1, -2.6, pal[4])
		for i in 6:
			var a := i / 6.0 * TAU; var h := 2.0 + R.randf() * 3.0 if R.randf() < dmg else 7.0
			cyl(0.5, 0.6, h, cos(a) * 8, 0, sin(a) * 8, pal[0], 8); solid_circ(cos(a) * 8, sin(a) * 8, 0.6)
		solid_box(-5, -5, 5, 3)

	func k_machine() -> void:
		for i in 5:
			var r := 1.5 + R.randf() * 2.5; var ry := R.randf() * 3.0; var rx := R.randf() * 0.6; var x := (R.randf() - 0.5) * 10; var z := (R.randf() - 0.5) * 10
			torus(r, 0.4, Transform3D(Basis(Vector3.UP, ry) * Basis(Vector3.RIGHT, rx + PI / 2.0), Vector3(x, r * 0.8, z)), "#6a5a3a")
		box(6, 4, 4, 0, 0, 0, "#5a5a60"); cyl(0.8, 0.8, 7, 2, 4, 0, "#4a4a50", 10); cyl(1.2, 1.4, 3, -2, 4, 1, "#6a5a3a", 8)
		solid_box(-3, -2, 3, 2); glow(3, "#7affe8", 3); dark(1.4, 2, 0.05, 0, 1, 2.02)

	func k_door() -> void:
		sph(12, 0, 0, -8, pal[1], 1.3, 0.9, 0.7); solid_circ(0, -8, 10)
		box(8, 11, 1.4, 0, 0, 0, pal[0]); box(5.6, 8.8, 0.6, 0, 0, 0.6, "#3a3030"); box(0.5, 8.8, 0.62, 0, 0, 0.62, "#5a4a3a")
		for s in [-1.0, 1.0]: cyl(0.7, 0.8, 10, s * 4.6, 0, 0.6, pal[1], 10)
		glow(9, pal[4], 4)
		for i in 7: box(0.5, 0.5, 0.1, -2.4 + i * 0.8, 6 + sin(i) * 1.3, 0.95, pal[4])

	# ---- the new lands' kits (stage 7)
	func k_circle() -> void:
		for i in 9:
			var a := i / 9.0 * TAU; var h := 1.2 if R.randf() < dmg else 2.4 + R.randf() * 1.4
			box(0.9, h, 0.6, cos(a) * 8, 0, sin(a) * 8, pal[1], -a); solid_circ(cos(a) * 8, sin(a) * 8, 0.6)
			if i % 3 == 0 and h > 2: box(0.9, 0.4, 3.4, cos(a + 0.35) * 8, h, sin(a + 0.35) * 8, pal[1], -a - 0.35 - PI / 2.0)
		box(2.4, 0.8, 1.4, 0, 0, 0, pal[0]); glow(1.4, pal[4], 3)
		if C.has("vine"):
			for i in 6: sph(1.2, (R.randf() - 0.5) * 14, 0.4, (R.randf() - 0.5) * 14, pal[5], 1, 0.6, 1)

	func k_bridge() -> void:
		box(22, 1, 4, 0, 2.4, 0, pal[0])
		for x in [-8.0, 0.0, 8.0]: box(2, 2.4, 3.6, x, 0, 0, pal[1])
		for s in [-1.0, 1.0]: wall(-11, s * 2, 11, s * 2, 1.1, 0.35, pal[1])
		box(4, 0.08, 30, 0, 0.05, 0, "#2a5a7a")
		if dmg > 0.3: box(4, 0.6, 4.2, 6, 0, 3, pal[0])

	func k_treehouses() -> void:
		for i in 4:
			var a := i / 4.0 * TAU + 0.4; var x := cos(a) * 9; var z := sin(a) * 9
			cyl(1.4, 2, 16, x, 0, z, "#5a4028", 10); solid_circ(x, z, 1.6)
			for j in 3: sph(4, x + (R.randf() - 0.5) * 4, 15 + R.randf() * 3, z + (R.randf() - 0.5) * 4, pal[5], 1, 0.7, 1)
			cyl(3, 3, 0.3, x, 7, z, pal[2], 12); box(2.6, 2, 2.6, x, 7.3, z, pal[2]); roof(2.6, 2.6, 1.4, x, 9.3, z, pal[3])
			for st in 7: box(0.6, 0.08, 0.3, x + cos(a + 1.6) * 2.4, st, z + sin(a + 1.6) * 2.4, pal[2])
		for i in 4:
			var a := i / 4.0 * TAU + 0.4; var b := (i + 1) / 4.0 * TAU + 0.4
			var x1 := cos(a) * 9; var z1 := sin(a) * 9; var x2 := cos(b) * 9; var z2 := sin(b) * 9
			box(Vector2(x2 - x1, z2 - z1).length(), 0.12, 0.7, (x1 + x2) / 2.0, 7.14, (z1 + z2) / 2.0, pal[2], -atan2(z2 - z1, x2 - x1))

	func k_rods() -> void:
		cyl(5, 5.4, 0.5, 0, 0, 0, pal[1], 14)
		for i in 5:
			var a := i / 5.0 * TAU
			cyl(0.12, 0.2, 8 + R.randf() * 4, cos(a) * 4, 0.5, sin(a) * 4, "#9aa0aa", 6); oct(0.4, cos(a) * 4, 9 + R.randf() * 3, sin(a) * 4, "#fff27a", 1.4, true)
		box(1.4, 2.6, 1.4, 0, 0.5, 0, pal[0]); glow(10, "#c8e0ff", 7); solid_circ(0, 0, 1)

	func k_tilted() -> void:
		var v0 := V.size()
		k_tower()
		var a := 0.12 + R.randf() * 0.1
		if dry: return
		var b := Basis(Vector3.BACK, a)
		for i in range(v0, V.size()): V[i] = b * V[i]; N[i] = b * N[i]

	func k_hourglass() -> void:
		cyl(4, 4.4, 1, 0, 0, 0, pal[1], 16)
		for s in [-1.0, 1.0]: cyl(3.6, 3.6, 0.6, 0, 11.0 if s > 0 else 1.0, 0, pal[3], 16)
		for i in 4:
			var a := i / 4.0 * TAU + 0.78
			cyl(0.3, 0.3, 10, cos(a) * 3.4, 1, sin(a) * 3.4, pal[3], 8)
		var m := CylinderMesh.new(); m.top_radius = 3.0; m.bottom_radius = 0.0; m.height = 4.6; m.radial_segments = 16
		add(m, xf(0, 8.9, 0), "#c8e0ff", true)
		var m2 := CylinderMesh.new(); m2.top_radius = 0.0; m2.bottom_radius = 3.0; m2.height = 4.6; m2.radial_segments = 16
		add(m2, xf(0, 3.9, 0), "#c8e0ff", true)
		cone(2, 1.6, 0, 1.6, 0, "#e8d080", 16); glow(6.6, pal[4], 4); solid_circ(0, 0, 4)

	func k_siege() -> void:
		for n in 2:
			var x := -6.0 if n else 5.0; var z := 3.0 if n else -3.0; var ry := R.randf() * 3.0
			box(4.4, 0.4, 2.6, x, 0.5, z, pal[2], ry)
			for s in [-1.0, 1.0]: box(0.3, 4, 0.3, x + cos(ry) * s * 1.6, 0, z - sin(ry) * s * 1.6, pal[2])
			var arm := BoxMesh.new(); arm.size = Vector3(0.3, 0.3, 7)
			add(arm, Transform3D(Basis(Vector3.UP, ry) * Basis(Vector3.RIGHT, -0.7), Vector3(x, 4.2, z)), pal[2])
			for s in [-1.0, 1.0]:
				var w := CylinderMesh.new(); w.top_radius = 0.9; w.bottom_radius = 0.9; w.height = 0.3; w.radial_segments = 10
				add(w, Transform3D(Basis(Vector3.UP, ry) * Basis(Vector3.RIGHT, PI / 2.0), Vector3(x + sin(ry) * s * 1.4, 0.9, z + cos(ry) * s * 1.4)), pal[2])
			solid_box(x - 1.6, z - 1.6, x + 1.6, z + 1.6)
		rubble(12, 10, 0, 0, pal[1])
		for i in 6: sph(0.5, (R.randf() - 0.5) * 16, 0.4, (R.randf() - 0.5) * 16, "#5a5a5a")

	func k_memorial() -> void:
		box(6, 0.6, 6, 0, 0, 0, pal[1]); box(1.6, 10, 1.6, 0, 0.6, 0, pal[0]); cone(1.2, 1.6, 0, 10.6, 0, pal[0], 4)
		for i in 4:
			var a := i / 4.0 * TAU + 0.78
			box(0.9, 2.4, 0.6, cos(a) * 5, 0, sin(a) * 5, pal[0], -a); sph(0.4, cos(a) * 5, 2.8, sin(a) * 5, pal[0])
		for i in 20: box(0.25, 0.6, 0.12, (R.randf() - 0.5) * 16, 0, (R.randf() - 0.5) * 16, pal[1], R.randf() * 3)
		for i in 14: sph(0.18, (R.randf() - 0.5) * 14, 0.2, (R.randf() - 0.5) * 14, pal[4])
		solid_box(-1, -1, 1, 1)

	func k_monolith() -> void:
		box(3, 16, 1.2, 0, 0, 0, "#1a1a22"); box(5, 0.3, 3, 0, 0, 0, pal[1])
		for i in 5:
			var a := R.randf() * TAU
			oct(0.5, cos(a) * 5, 1 + R.randf() * 8, sin(a) * 5, pal[0], 1.8)
		solid_box(-1.5, -0.6, 1.5, 0.6); glow(16.4, "#ffffff", 3)

	func k_unfinished() -> void:
		box(14, 0.4, 10, 0, 0, 0, pal[1]); wall(-7, -5, 7, -5, 6, 0.5, pal[0]); wall(-7, -5, -7, 5, 2.4, 0.5, pal[0]); wall(7, -5, 7, 5, 4.2, 0.5, pal[0])
		for i in 10: box(0.12, 7, 0.12, -7 + i * 1.55, 0, 5, pal[2])
		box(14, 0.12, 0.4, 0, 3.5, 5, pal[2]); box(14, 0.12, 0.4, 0, 7, 5, pal[2])
		for i in 9:
			var ry := R.randf() * 3.0; var rz := R.randf() - 0.5
			var m := BoxMesh.new(); m.size = Vector3(1.4, 0.8, 0.8)
			add(m, Transform3D(Basis(Vector3.UP, ry) * Basis(Vector3.BACK, rz), Vector3((R.randf() - 0.5) * 14, 7 + R.randf() * 6, (R.randf() - 0.5) * 10)), pal[0])
		for i in 6: dark(2, 0.05, 1, (R.randf() - 0.5) * 10, 0.42, (R.randf() - 0.5) * 8)

	func k_forgeruin() -> void:
		box(8, 0.3, 7, 0, 0, 0, pal[1]); wall(-4, -3.5, 4, -3.5, 3.2, 0.5, pal[0]); wall(-4, -3.5, -4, 3.5, 2.2, 0.5, pal[0])
		box(2.2, 1.2, 1.8, -1.8, 0, -2, pal[0]); box(0.9, 4, 0.9, -1.8, 1.2, -2.4, pal[1]); solid_box(-2.9, -2.9, -0.7, -1.1)
		box(0.5, 0.5, 0.5, 1.2, 0, 0, "#3a3430"); box(1.1, 0.25, 0.45, 1.2, 0.5, 0, "#3a3a40"); cone(0.12, 0.4, 1.8, 0.5, 0, "#3a3a40", 6); rubble(8, 4, 0, 0, pal[1])

	# ---- the legendary places
	func k_leg_star() -> void:
		torus(24, 5, Transform3D(Basis.from_scale(Vector3(1, 0.4, 1)), Vector3.ZERO), "#b8b4a8")
		sph(10, 0, 5, 0, "#2a2838")
		for i in 18:
			var a := i / 18.0 * TAU + R.randf() * 0.2; var d := 8.0 + R.randf() * 12.0; var h := 5.0 + R.randf() * 14.0; var rz := (R.randf() - 0.5) * 0.9; var rx := (R.randf() - 0.5) * 0.9
			var m := SphereMesh.new(); m.radius = 1.2; m.height = 2.4; m.radial_segments = 4; m.rings = 1
			add(m, Transform3D(Basis(Vector3.RIGHT, rx) * Basis(Vector3.BACK, rz) * Basis.from_scale(Vector3(1, h / 1.2, 1)), Vector3(cos(a) * d, h * 0.4, sin(a) * d)), "#c8b0ff" if i % 3 else "#9fe8ff", true)
		for i in 8:
			var m2 := BoxMesh.new(); m2.size = Vector3(0.4, 6, 0.4)
			add(m2, Transform3D(Basis(Vector3.BACK, R.randf() * 3.0), Vector3((R.randf() - 0.5) * 14, 6 + R.randf() * 4, (R.randf() - 0.5) * 14)), "#050403", true)
		glow(8, "#c8b0ff", 30); glow(6, "#ffffff", 12); solid_circ(0, 0, 10); dark(3, 4, 0.1, 0, 2, 10.2)

	func k_leg_grave() -> void:
		sph(7, -16, 4, 0, "#e0d4b8", 1.2, 1, 1.1)
		for i in 2: sph(1.4, -14, 6, -2.6 + i * 5.2, "#141210")
		for i in 12: torus(6 + sin(i / 11.0 * PI) * 3.0, 0.7, Transform3D(Basis(Vector3.UP, PI / 2.0) * Basis(Vector3.RIGHT, PI / 2.0), Vector3(-8 + i * 2.4, 0, 0)), "#e8dcc0")
		box(32, 1.6, 1.6, 6, 0.4, 0, "#d8ccb0")
		for s in [-1.0, 1.0]:
			var m := CylinderMesh.new(); m.top_radius = 0.9; m.bottom_radius = 0.9; m.height = 14; m.radial_segments = 8
			add(m, Transform3D(Basis(Vector3.UP, s * 0.5) * Basis(Vector3.BACK, PI / 2.0), Vector3(-6, 1, s * 9)), "#e0d4b8")
		box(14, 3, 10, 22, 0, 0, pal[0]); box(10, 3, 7, 22, 3, 0, pal[1]); box(4, 5, 0.6, 22, 6, -3.6, "#3a3030")
		box(1.2, 26, 3, 10, 0, -12, "#9a9aa0"); box(10, 1.2, 1.6, 10, 19, -12, "#9a9aa0")
		solid_circ(-16, 0, 7); solid_box(15, -5, 29, 5); solid_box(-8, -1, 22, 1); dark(3, 4, 0.1, 22, 2, 5.06)

	func k_leg_throne() -> void:
		box(36, 0.6, 26, 0, 0, 0, pal[1])
		for s in [-1.0, 1.0]:
			for i in 6:
				var z := -10.0 + i * 4.0; var h := 4.0 + R.randf() * 6.0 if R.randf() < 0.4 else 16.0
				cyl(1.2, 1.4, h, s * 12, 0.6, z, pal[0], 10); solid_circ(s * 12, z, 1.3)
		for i in 5: box(16 - i * 2, 0.8, 6 - i * 0.6, 0, 0.6 + i * 0.8, -10 + i * 0.3, pal[0])
		box(7, 14, 4, 0, 4.6, -13, "#3a3634"); box(8, 1.2, 6, 0, 6, -11, "#3a3634")
		for s in [-1.0, 1.0]: box(1, 3, 5, s * 3.6, 7.2, -11, "#3a3634")
		wall(-18, -13, 18, -13, 14, 1, pal[0]); wall(-18, -13, -18, 13, 10, 1, pal[0]); wall(18, -13, 18, 13, 10, 1, pal[0]); wall(-18, 13, 18, 13, 9, 1, pal[0], {"door": [0.42, 0.58]})
		for i in 4:
			var m := BoxMesh.new(); m.size = Vector3(36, 0.6, 0.6)
			add(m, Transform3D(Basis(Vector3.BACK, (R.randf() - 0.5) * 0.4), Vector3(0, 13 + R.randf() * 2, -8 + i * 5)), "#2a2420")
		glow(2, "#ff7a3a", 6); dark(3, 1.6, 0.1, 0, 1.4, -7.4)

	func k_leg_cathedral() -> void:
		box(20, 0.8, 40, 0, 0, 0, pal[1])
		wall(-10, -20, -10, 20, 18, 1.2, pal[0], {"win": 1}); wall(10, -20, 10, 20, 18, 1.2, pal[0], {"win": 1})
		wall(-10, -20, 10, -20, 22, 1.2, pal[0]); wall(-10, 20, 10, 20, 22, 1.2, pal[0], {"door": [0.4, 0.6]})
		for s in [-1.0, 1.0]:
			for i in 5: box(2, 14, 1.2, s * 11.4, 0, -16 + i * 8, pal[1])
		for s in [-1.0, 1.0]:
			var take := R.randf() > 0.3
			var m := BoxMesh.new(); m.size = Vector3(22, 0.6, 40)
			if take: add(m, Transform3D(Basis(Vector3.BACK, s * 0.85), Vector3(s * 5.6, 24, 0)), pal[3])
		cyl(2.4, 2.8, 24, 0, 0, 22, pal[0], 4); cone(3, 8, 0, 24, 22, pal[3], 4)
		oct(5, 0, 22, -4, "#c8b0ff", 7, true)
		for i in 10:
			var a := R.randf() * TAU; var sy := 3.0 + R.randf() * 3.0; var rz := (R.randf() - 0.5) * 0.8
			var m2 := SphereMesh.new(); m2.radius = 1.4; m2.height = 2.8; m2.radial_segments = 4; m2.rings = 1
			add(m2, Transform3D(Basis(Vector3.BACK, rz) * Basis.from_scale(Vector3(1, sy, 1)), Vector3(cos(a) * 6, 4, -4 + sin(a) * 6)), "#9fe8ff", true)
		glow(26, "#c8b0ff", 22); glow(10, pal[4], 10)

	func k_leg_colossus() -> void:
		sph(9, -14, 5, -8, "#8a7a5a", 1, 1.15, 1); box(5, 2.4, 2.4, -14, 8, -0.2, "#6a5a3a")
		for i in 2: sph(1.2, -16 + i * 4, 9.6, 0.6, "#141210")
		box(22, 10, 12, 8, 0, -14, "#8a7a5a"); cyl(4.5, 5, 20, 22, 0, 10, "#8a7a5a", 12)
		var m := CylinderMesh.new(); m.top_radius = 3.5; m.bottom_radius = 4.0; m.height = 24; m.radial_segments = 10
		add(m, Transform3D(Basis(Vector3.BACK, PI / 2.0), Vector3(-4, 3.6, 14)), "#7a6a4a")
		for i in 5: box(2, 2, 8, -26 + i * 2.4, 0, 8 + (i % 2) * 2, "#8a7a5a")
		for i in 5:
			var rr := 2.6 + R.randf() * 2.0; var rx := R.randf() * 1.5
			torus(rr, 0.6, Transform3D(Basis(Vector3.RIGHT, rx + PI / 2.0), Vector3((R.randf() - 0.5) * 30, 2, (R.randf() - 0.5) * 30)), "#b08840")
		for i in 20: sph(2 + R.randf() * 2, (R.randf() - 0.5) * 44, 1 + R.randf() * 6, (R.randf() - 0.5) * 44, pal[5], 1, 0.6, 1)
		glow(6, "#7affe8", 5); solid_circ(-14, -8, 8); solid_box(-3, -20, 19, -8); solid_circ(22, 10, 5); dark(3, 4, 0.1, 8, 2, -7.9)

	func k_leg_observ() -> void:
		cyl(9, 10, 1, 0, 0, 0, pal[1], 20); cyl(7, 7.5, 14, 0, 1, 0, pal[0], 20); solid_circ(0, 0, 7.5)
		sph(7.6, 0, 15, 0, "#8aa0b8", 1, 0.85, 1); box(1.6, 0.4, 16, 0, 20, 0, "#1a1a20", 0.3)
		var m := CylinderMesh.new(); m.top_radius = 1.2; m.bottom_radius = 1.6; m.height = 16; m.radial_segments = 12
		add(m, Transform3D(Basis(Vector3.UP, 0.3) * Basis(Vector3.RIGHT, -0.9), Vector3(0, 22, 4)), "#b08840")
		for i in 3: torus(10 + i * 2.2, 0.25, Transform3D(Basis(Vector3.RIGHT, 0.3 * i), Vector3(0, 10 + i * 2, 0)), "#c8a050")
		for i in 4:
			var a := i / 4.0 * TAU
			cyl(0.15, 0.2, 9, cos(a) * 11, 0, sin(a) * 11, "#9aa0aa", 6)
		glow(22, "#c8e0ff", 10); dark(1.8, 2.6, 0.1, 0, 2.3, 7.56)

	func k_leg_seafort() -> void:
		sph(20, 0, -6, 0, pal[1], 1, 0.45, 1)
		var S2 := 22.0; var H := 10.0
		for q in [[-S2 / 2, -S2 / 2, S2 / 2, -S2 / 2, 0], [S2 / 2, -S2 / 2, S2 / 2, S2 / 2, 0], [S2 / 2, S2 / 2, -S2 / 2, S2 / 2, 1], [-S2 / 2, S2 / 2, -S2 / 2, -S2 / 2, 0]]:
			wall(q[0], q[1], q[2], q[3], H, 1.2, pal[0], {"door": [0.42, 0.58]} if q[4] else {})
		for q in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			cyl(2.6, 3, H + 6, q.x * S2 / 2, 0, q.y * S2 / 2, pal[0], 12); cone(3.2, 4, q.x * S2 / 2, H + 6, q.y * S2 / 2, pal[3], 12); solid_circ(q.x * S2 / 2, q.y * S2 / 2, 2.8)
		box(8, 14, 8, 0, 0, -2, pal[0]); roof(8, 8, 4, 0, 14, -2, pal[3]); solid_box(-4, -6, 4, 2)
		for i in 4: cyl(0.6, 0.6, 1.2, (R.randf() - 0.5) * 16, H, -S2 / 2, "#2a2a2a", 8)
		water = 30.0; dark(2.4, 3, 0.1, 0, 1.5, 2.05)

	func k_leg_mountain() -> void:
		cone(36, 120, 0, 0, 0, "#7a7068", 24); solid_circ(0, 0, 30)
		for s in [-1.0, 1.0]: box(3, 14, 4, s * 5, 0, 36, pal[0])
		box(13, 3, 4, 0, 14, 36, pal[0]); dark(7, 14, 0.1, 0, 7, 36.1)
		for i in 8: box(0.8, 3, 0.8, (R.randf() - 0.5) * 30, 0, 42 + R.randf() * 8, pal[1])
		glow(4, "#c080ff", 8)


# ---------------------------------------------------------------- the place, built when you come near (rstBuild, rstStreamTick)

func build(p: Dictionary) -> void:
	var TT: Dictionary = T[p.t]
	var c0: String = p.cond
	if g.exped and g.exped.restored(p.id): p.cond = "kept" if TT.cat == "settle" else "restored"   # restored places look it
	var K := Kit.new(p, false)
	p.cond = c0
	var n := Node3D.new(); n.name = "rst_" + p.id; n.position = Vector3(p.x + 0.5, 0.0, p.z + 0.5); n.rotation.y = p.rot; add_child(n)
	if _vmat == null:
		_vmat = StandardMaterial3D.new(); _vmat.vertex_color_use_as_albedo = true; _vmat.vertex_color_is_srgb = true; _vmat.roughness = 0.92
	if not K.V.is_empty():
		var arr := []; arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = K.V; arr[Mesh.ARRAY_NORMAL] = K.N; arr[Mesh.ARRAY_COLOR] = K.CL; arr[Mesh.ARRAY_INDEX] = K.I
		var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var mi := MeshInstance3D.new(); mi.mesh = am; mi.material_override = _vmat; n.add_child(mi)
	for gl in K.glows:
		var l := OmniLight3D.new(); l.light_color = Color(gl[1]); l.light_energy = 1.6; l.omni_range = float(gl[2]) * 1.6; l.position = gl[0]; n.add_child(l)
	if K.water > 0.0:
		var w := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = K.water; cm.bottom_radius = K.water; cm.height = 0.05; cm.radial_segments = 24; w.mesh = cm
		var wm := StandardMaterial3D.new(); wm.albedo_color = Color(0.165, 0.353, 0.478, 0.75); wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; wm.metallic = 0.3; wm.roughness = 0.1
		var pw := WorldArt.pool(Color(0.165, 0.353, 0.478))   # the art pack's water
		w.material_override = pw if pw != null else wm; w.position.y = 0.12; n.add_child(w)
	var B := {"node": n, "st": [], "chests": [], "folk": [], "sp": false}
	built[p.id] = B
	var R := rnd(p.seed + 3)
	if has_way(TT):
		var dw := world_of(p, door_at(p))
		var lab := Label3D.new(); lab.text = (p.name if known(p.id) else "A way in").to_upper(); lab.modulate = Color("#f6cf4e"); lab.outline_size = 10; lab.font_size = 56; lab.pixel_size = 0.005
		lab.billboard = BaseMaterial3D.BILLBOARD_ENABLED; lab.position = Vector3(dw.x, Wild.gy(dw.x, dw.y) + 2.8, dw.y); add_child(lab); B.label = lab
		B.st.append({"key": "door", "x": dw.x, "z": dw.y, "n": "go into " + (p.name if known(p.id) else "the way in"), "id": p.id})
	if R.randf() < float(TT.get("lore", 0.0)):
		var lw := world_of(p, Vector2(float(TT.r) * 0.45, float(TT.r) * 0.35))
		var pl := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(0.9, 1.1, 0.3); pl.mesh = bm
		var pm := StandardMaterial3D.new(); pm.albedo_color = Color(PAL.get(p.land, PAL.plains)[1]); pl.material_override = pm
		pl.position = Vector3(lw.x, Wild.gy(lw.x, lw.y) + 0.55, lw.y); add_child(pl); B.plq = pl
		B.st.append({"key": "lore", "x": lw.x, "z": lw.y, "n": "read the inscription", "id": p.id})
	if int(TT.get("loot", 0)) > 0 and not TT.has("in") and R.randf() < 0.8:
		var cid: String = "rst_" + str(p.id)
		if not opened(cid):
			var cw := world_of(p, Vector2(-float(TT.r) * 0.3, -float(TT.r) * 0.2))
			g.add_chest(cw.x, cw.y, 1 if int(TT.loot) >= 2 else 0)
			var ch = g.pickups.back(); ch.rst = cid; B.chests.append(ch)
	if TT.has("folk") and p.cond != "abandoned" and p.cond != "burned":
		for i in 3 + int(R.randf() * 3):
			var a := R.randf() * TAU; var d := 3.0 + R.randf() * float(TT.r) * 0.6
			var fw := world_of(p, Vector2(cos(a) * d, sin(a) * d))
			var kind: String = "guard" if TT.folk == "guard" else ("robe" if TT.folk == "sage" else ["villager", "merchant", "villager", "villager"][i % 4])
			var f := Folk.make(kind, ["#5a4a2a", "#3a5a3a", "#6a4a3a", "#4a4a6a"][i % 4], "", 0.75 if i % 4 == 3 and kind == "villager" else 1.0, hash(p.id + str(i)))
			f.position = Vector3(fw.x, Wild.gy(fw.x, fw.y), fw.y); f.player_ref = g.player; add_child(f)
			B.folk.append({"node": f, "x0": fw.x, "z0": fw.y, "x": fw.x, "z": fw.y, "ph": R.randf() * 6.0})
			B.st.append({"key": "folk", "x": fw.x, "z": fw.y, "n": "talk to the " + ("soldier" if TT.folk == "guard" else "resident"), "id": p.id, "f": B.folk.back()})
	B.guards = R.randf() < float(TT.get("guard", 0.0)) * 0.5 and not TT.has("in") and p.cond != "kept"
	B.safe = TT.cat == "settle" or (TT.has("folk") and p.cond == "kept")
	_rx_stations(p, B)
	_restations()


func unbuild(id: String) -> void:
	var B = built.get(id)
	if B == null: return
	if is_instance_valid(B.node): B.node.queue_free()
	for k in ["label", "plq", "post"]:
		if B.has(k) and is_instance_valid(B[k]): B[k].queue_free()
	for f in B.folk:
		if is_instance_valid(f.node): f.node.queue_free()
	for ch in B.chests:
		if ch in g.pickups:
			g.pickups.erase(ch)
			if is_instance_valid(ch.node): ch.node.queue_free()
	built.erase(id)
	_restations()


func _restations() -> void:
	stations = []
	for id in built: stations.append_array(built[id].st)


func near_station():
	var L: Array = inside if g.in_cave and (g.cave.has("st") or g.cave.has("realm")) else stations
	var best = null; var bd := 2.2
	for s in L:
		var d := Vector2(s.x - g.player.x, s.z - g.player.z).length()
		if d < bd: bd = d; best = s
	return best


func tick(dt: float) -> void:
	if g.in_cave and (g.cave.has("st") or g.cave.has("realm")):
		_floor_tick(dt); return
	if not g.in_wild or Wild.deep: return
	var p = g.player
	stream_t -= dt
	if stream_t <= 0.0:
		stream_t = 0.4
		var made := 0
		for q in list:
			var d := Vector2(q.x - p.x, q.z - p.z).length()
			var lg: bool = q.has("leg")   # legendary places draw from further away: you should see them coming
			if not built.has(q.id) and d < (900.0 if lg else 300.0) and made < 1: build(q); made += 1
			elif built.has(q.id) and d > (1000.0 if lg else 380.0): unbuild(q.id)
			if built.has(q.id) and d < 90.0: see(q, d)
			if built.has(q.id) and built[q.id].guards and not built[q.id].sp and d < 40.0 and not built[q.id].safe:
				built[q.id].sp = true
				var lv := Wild.level_at(q.x, q.z); var R := rnd(q.seed + 11)
				for k in 3 + int(R.randf() * 4):
					var a := R.randf() * TAU; var r := 4.0 + R.randf() * float(T[q.t].r) * 0.6
					var x: float = q.x + cos(a) * r; var z: float = q.z + sin(a) * r
					if not g.wild.is_wall(x, z):
						var e = g.roads._mon(lv, q.land, x, z); e.set_meta("wild", true)
	for id in built:
		for f in built[id].folk:
			if not is_instance_valid(f.node): continue
			f.ph += dt * 0.4
			var x: float = f.x0 + sin(f.ph) * 1.2; var z: float = f.z0 + cos(f.ph * 0.7) * 1.2
			if not g.wild.is_wall(x, z):
				f.node.rotation.y = lerp_angle(f.node.rotation.y, atan2(x - f.x, z - f.z), min(1.0, dt * 4.0))
				f.x = x; f.z = z; f.node.position = Vector3(x, Wild.gy(x, z), z)


# ---------------------------------------------------------------- discovery (rstD, rstSee, rstMark)

func dd() -> Dictionary:
	if not (g.prog.get("rstD") is Dictionary): g.prog.rstD = {}
	return g.prog.rstD


func mark(id: String) -> Dictionary:
	var D := dd()
	if not D.has(id): D[id] = {}
	return D[id]


func known(id: String) -> bool: return bool(dd().get(id, {}).get("ex", false))
func opened(cid: String) -> bool: return g.prog.get("rsto", {}).has(cid)


func chest_opened(cid: String) -> void:
	if not (g.prog.get("rsto") is Dictionary): g.prog.rsto = {}
	g.prog.rsto[cid] = true


func see(p: Dictionary, d: float) -> void:
	var D := dd()
	var TT: Dictionary = T[p.t]
	if not D.has(p.id):
		var e := mark(p.id); e.t = Time.get_unix_time_from_system(); e.day = int(g.sky.dayn)
		g.say("Unknown landmark: something %s stands nearby. It is marked on your map." % CAT[TT.cat][0].to_lower(), Color("#e8d8b0"))
		Sfx.play("coin", -10.0, 0.6)
	if d < 22.0 and not known(p.id):
		var e2 := mark(p.id); e2.ex = true; e2.exT = Time.get_unix_time_from_system()
		g.say("%s · %s, %s. Recorded in your Discovery Journal (K)." % [p.name, CAT[TT.cat][0], COND[p.cond].n.to_lower()], Color(CAT[TT.cat][1]))
		g.life.found = int(g.life.get("found", 0)) + 1
		g.quests.life_add("rstex")
		var B = built.get(p.id)
		if B != null and B.has("label"): B.label.text = p.name.to_upper()
		if B != null:
			for s in B.st:
				if s.key == "door": s.n = "go into " + p.name


## its history: who built it, what happened, where they went (rstLore)
func lore(p: Dictionary) -> Array:
	if p.has("leg"): return Lands.leg(p.id).lore.duplicate()   # legendary lore replaces the generated history
	var R := rnd(p.seed + 21); var TT: Dictionary = T[p.t]
	var c: Array = CIV[R.randi() % CIV.size()]; var ev: String = EV[R.randi() % EV.size()]
	var age: String = ["three hundred", "five hundred", "eight hundred", "a thousand", "nobody knows how many"][R.randi() % 5]
	var L: Array = ["%s was raised by %s, %s." % [p.name, c[0], c[1]], "It stood for %s years. Then %s." % [age, ev]]
	if TT.cat == "settle": L[0] = "%s is a %s that keeps to itself; its oldest stones were laid by %s." % [p.name, "garrison" if TT.get("folk", "") == "guard" else "small community", c[0]]
	if TT.cat == "natural": L[0] = "No hand built %s. %s came to it as pilgrims and carved their marks into it." % [p.name, str(c[0]).capitalize()]
	if TT.cat == "military": L[1] = "The soldiers here watch the roads for Aldmoor." if p.cond == "kept" else "It was a post of %s. Then %s." % [c[0], ev]
	var where: String = ["below", "behind the altar", "up", "where the light falls", "under the third stone"][R.randi() % 5]
	var shows: String = ["a crowned figure with no face", "a dragon bowing", "a door with an eye on it", "seven stars in a ring", "a hammer striking a star"][R.randi() % 5]
	var nm: String = SYL[0][R.randi() % 24] + SYL[1][R.randi() % 18]
	L.append(["A line scratched underneath, newer: \"If you read this, look %s.\"" % where, "The carving shows %s." % shows, "Someone has added a name in charcoal: %s." % nm][R.randi() % 3])
	return L


func read(id: String) -> void:
	mark(id).lore = true
	if g.exped: g.exped.write(by[id].name, " ".join(lore(by[id])))   # everything you read is kept
	g.stations.rst_read = id; g.stations.open("rstlore")


func talk(s: Dictionary) -> String:
	var p: Dictionary = by[s.id]; var TT: Dictionary = T[p.t]
	var L: Array = ["Roads are quiet. Mostly.", "Aldmoor sends us bread and orders. Never enough of either.", "If you see smoke to the north, it isn't ours."] if TT.get("folk", "") == "guard" else \
		["Not many travellers come this way.", "We keep to ourselves, but you're welcome to rest.", "My grandmother said the old stones here were older than the hills.", "Watch the woods after dark."]
	return "%s: \"%s\"" % [p.name, L.pick_random()]


# ---------------------------------------------------------------- interiors (rstEnter, rstFloor, rstGo)

func unseal(p: Dictionary) -> bool:
	var have: int = dd().values().filter(func(e): return e.get("puz", false)).size()
	if have >= 3:
		mark(p.id).unsealed = true
		g.say("The great door knows the patterns you have solved elsewhere. It grinds open.", Color("#ffd860"))
		return true
	g.say("The door is covered in rune-locks. The pattern seems to follow puzzles solved in other places (%d/3)." % have, Color("#e8d8b0"))
	return false


func enter(id: String, fl := 0) -> void:
	var p: Dictionary = by[id]; var TT: Dictionary = T[p.t]
	if TT.has("realm"):
		mark(id).ex = true
		var dw0 := world_of(p, door_at(p))
		enter_realm(TT.realm, dw0)
		return
	if not TT.has("in"): return
	if TT.has("locked") and not dd().get(id, {}).get("unsealed", false) and not unseal(p): return
	var e := mark(id); e.ex = true; e["in"] = true
	var dw := world_of(p, door_at(p))
	var lv := Wild.level_at(p.x, p.z) + (8 if TT.has("rare") else 3)
	g._clear()
	if g.in_wild: g.leave_wild()
	g.in_cave = true
	g.cave = {"st": id, "x": dw.x - 0.5, "z": dw.y + 1.5 - 7.5, "bk": p.land, "lv": lv, "fl": fl}
	_floor()


func _floor() -> void:
	for o in inside:
		if o.has("node") and is_instance_valid(o.node): o.node.queue_free()
	inside = []; puz = {}
	var c: Dictionary = g.cave; var p: Dictionary = by[c.st]; var TT: Dictionary = T[p.t]
	var IN: Array = TT["in"]; var th: Array = THEME.get(IN[3], THEME.ruin)
	var fl: int = c.fl; var last: bool = fl >= int(p.nf) - 1
	var R := rnd(p.seed + 100 + fl)
	var lv: int = int(c.lv) + fl * 3
	g.floor_n = lv
	var B := {"n": p.name, "wall": th[0], "floor": th[1], "ceil": th[2], "fog": th[3], "hemi": th[4], "bodies": Wild.WBIO[p.land].bodies}
	var env: Environment = g.env
	env.background_color = Color(B.fog); env.fog_light_color = Color(B.fog)
	env.ambient_light_color = Color(B.hemi); env.ambient_light_energy = 0.6; env.fog_depth_end = 14.0
	g.player.jy = 0.0; g.player.vy = 0.0; g.stairs_sealed = false
	g.dun.WH = 3.2 if IN[2] == "up" else 2.8
	seed(p.seed * 31 + fl)
	g.dun.generate()
	# a secret room behind a cracked wall, in places that have them (rstGen's addSecret, Part 51)
	g.extras.secret = null
	if float(TT.get("secret", 0.0)) > 0.0 and randf() < float(TT.secret): g.extras.add_secret()
	randomize()
	g.dun.compute_doors()
	g.dun.build(B)
	if g.extras.secret != null:
		if dd().get(p.id, {}).has("sec%d" % fl):   # found before: the wall stays open and the treasure stays taken
			g.extras.secret.open = true; g.dun.break_wall(int(g.extras.secret.cx), int(g.extras.secret.cz))
		else: g.extras.secret_stuff()
	var r0: Dictionary = g.dun.rooms[0]
	g.player.x = r0.cx + 0.5; g.player.z = r0.cz + 0.5; g.player.pitch = 0.0; g.player.yaw = 0.0
	var rest: Array = g.dun.rooms.slice(1).filter(func(r): return r != g.dun.stairs)
	var far: Array = rest.duplicate()
	far.sort_custom(func(a, b): return Vector2(a.cx - r0.cx, a.cz - r0.cz).length() > Vector2(b.cx - r0.cx, b.cz - r0.cz).length())
	if far.is_empty(): far = [g.dun.stairs]; rest = far
	var cell := func(r: Dictionary) -> Vector2: return g.dun.random_cell(r)
	# onward: up the stairs or further down
	if not last:
		var rn: Dictionary = far[0]
		var x: float = rn.cx + 0.5; var z: float = rn.cz + 0.5
		var gm := _stair_mesh(IN[2]); gm.position = Vector3(x, 0, z); add_child(gm)
		inside.append({"key": "next", "x": x, "z": z, "n": "take the stairs " + IN[2], "node": gm})
	var state: Dictionary = dd().get(p.id, {})
	var pool: Array = DB.MONS.filter(func(m): return not m.get("boss", false) and int(m.get("minF", 1)) <= lv and m.body in B.bodies and not m.get("elder", false) and float(m.get("s", 1.0)) <= 2.0)
	if pool.is_empty(): pool = DB.MONS.filter(func(m): return not m.get("boss", false) and int(m.get("minF", 1)) <= 1)
	if float(TT.get("guard", 0.0)) > 0.0:
		var nn := roundi(float(TT.guard) * (4 + fl * 2 + (4 if TT.has("rare") else 0)))
		for k in nn:
			var q: Vector2 = cell.call(rest[R.randi() % rest.size()])
			var e = g.spawn(pool[R.randi() % pool.size()], q.x, q.y); e.set_meta("lv", lv)
		if last and not state.get("guard", false):
			var q2: Vector2 = cell.call(far[0])
			var gm2: Dictionary = pool[R.randi() % pool.size()].duplicate()
			gm2.name = str(gm2.name) + " of " + str(p.name).trim_prefix("The ")
			gm2.s = float(gm2.get("s", 1.0)) * 1.35
			var f0: int = g.floor_n; g.floor_n = lv + 6
			var ge = g.spawn(gm2, q2.x, q2.y)
			g.floor_n = f0
			ge.hp *= 4.0; ge.max_hp = ge.hp; ge.set_meta("rstG", p.id); ge.set_meta("lv", lv + 6)
			g.guard = ge
	# treasure: more and better the deeper you go and the rarer the place; never twice from the same chest
	var nch: int = (1 + (1 if last else 0) + (1 if int(TT.loot) >= 3 and last else 0)) if int(TT.get("loot", 0)) > 0 else 0
	for i in nch:
		var cid := "rst_%s_%d_%d" % [p.id, fl, i]
		if opened(cid): continue
		var r: Dictionary = far[0] if i == 0 and last else rest[R.randi() % rest.size()]
		var q3: Vector2 = cell.call(r)
		g.add_chest(q3.x, q3.y, 1 if int(TT.loot) >= 2 or last else 0)
		g.pickups.back().rst = cid
	if R.randf() < float(TT.get("lore", 0.0)):
		var q4: Vector2 = cell.call(rest[R.randi() % rest.size()])
		var wr := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(0.7, 0.9, 0.25); wr.mesh = bm
		var wm := StandardMaterial3D.new(); wm.albedo_color = Color("#8a7a5a"); wm.emission_enabled = true; wm.emission = Color("#2a2010"); wr.material_override = wm
		wr.position = Vector3(q4.x, 0.45, q4.y); add_child(wr)
		inside.append({"key": "lore", "x": q4.x, "z": q4.y, "n": "read the writings", "node": wr, "id": p.id})
	if last and TT.has("puz") and not state.get("puz", false): _puzzle(p, far[1] if far.size() > 1 else far[0], R)
	if last and TT.has("leg"):
		# the legendary guardian, the blueprint, and for the Hollow Mountain the way down into the Hollow Below
		var LG: Dictionary = Lands.leg(p.id)
		for en in g.enemies:
			if en.get_meta("rstG", "") == p.id:
				en.m = en.m.duplicate(); en.m.name = LG.boss; en.hp *= 1.8; en.max_hp = en.hp
		if not Lands.has_bp(g, p.id):
			var rb: Dictionary = far[0]
			var bpn := MeshInstance3D.new(); var bbm := BoxMesh.new(); bbm.size = Vector3(0.9, 1.1, 0.12); bpn.mesh = bbm
			var bmm := StandardMaterial3D.new(); bmm.albedo_color = Color("#e8d8a0"); bmm.emission_enabled = true; bmm.emission = Color("#6a5020"); bpn.material_override = bmm
			bpn.position = Vector3(rb.cx + 0.5, 1.0, rb.cz + 0.5); add_child(bpn)
			var gl := OmniLight3D.new(); gl.light_color = Color("#ffd860"); gl.light_energy = 1.5; gl.omni_range = 4.0; bpn.add_child(gl)
			inside.append({"key": "legbp", "x": rb.cx + 0.5, "z": rb.cz + 0.5, "n": "take the legendary blueprint", "node": bpn, "id": p.id})
		if str(TT.get("below", "")) != "":
			var r2: Dictionary = far[1] if far.size() > 1 else far[0]
			var gm3 := _stair_mesh("down"); gm3.position = Vector3(r2.cx + 0.5, 0, r2.cz + 0.5); add_child(gm3)
			inside.append({"key": "below", "x": r2.cx + 0.5, "z": r2.cz + 1.2, "n": "go down into " + Lands.L(TT.below).n, "node": gm3, "realm": TT.below})
	if last: g.exped.camp_floor(p)   # a lost expedition's last camp
	var e3 := mark(p.id); e3.fl = maxi(int(e3.get("fl", 0)), fl + 1)
	var txt: String
	if fl == 0: txt = "%s. %sThe stairs you came in by lead back out." % [p.name, ("Stairs lead up. " if IN[2] == "up" else "The way goes down. ") if int(p.nf) > 1 else ""]
	else: txt = "%s %d of %d.%s" % ["Floor" if IN[2] == "up" else "Level", fl + 1, p.nf, " This is as far as it goes." if last else ""]
	g.say(txt, Color("#e8d8b0"))
	g.play_music("scary_2_crypt")
	g.save_now()


func _stair_mesh(dir: String) -> Node3D:
	var n := Node3D.new()
	var m := StandardMaterial3D.new(); m.albedo_color = Color("#8a7a62")
	for i in 5:
		var b := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(1.2, 0.18, 0.32); b.mesh = bm; b.material_override = m
		b.position = Vector3(0, i * 0.24 if dir == "up" else 0.0, (i - 2) * 0.32)
		if dir != "up": b.scale.x = 1.0 - 0.1 * i
		n.add_child(b)
	var l := OmniLight3D.new(); l.light_color = Color("#ffd890"); l.light_energy = 1.2; l.omni_range = 4.0; l.position.y = 1.0; n.add_child(l)
	return n


## the floor's own stairs lead back a floor; from the first they lead outside
func back() -> void:
	var c: Dictionary = g.cave
	if c.has("realm"):
		_free_inside()
		if c.get("dv", false):
			# up the stairs into the chapel yard of Aldmoor
			g.in_cave = false; g.cave = {}
			g.enter_town(false); g.div.came_back()
			return
		if c.get("bed", false):
			# waking up from a dream: back in your own bed
			g.in_cave = false; g.cave = {}
			g.enter_town(false, false, true)
			g.say("You wake up in your own bed. The dream is already fading.", Color("#d0b0ff"))
		else: g.leave_cave()
		return
	if int(c.fl) > 0:
		Sfx.play("stairs"); g._clear(); c.fl = int(c.fl) - 1; _floor()
	else:
		for o in inside:
			if o.has("node") and is_instance_valid(o.node): o.node.queue_free()
		inside = []; puz = {}
		g.leave_cave()


func onward() -> void:
	Sfx.play("stairs"); g._clear(); g.cave.fl = int(g.cave.fl) + 1; _floor()


func _floor_tick(_dt: float) -> void:
	pass


# ---------------------------------------------------------------- puzzles (rstPuzzle, rstPuzUse, rstPuzDone)

func _puzzle(p: Dictionary, r: Dictionary, R: RandomNumberGenerator) -> void:
	var kinds: Array = T[p.t].puz
	var k: String = kinds[R.randi() % kinds.size()]
	var Z: Dictionary = PZ[k]
	var tgt: Array = [R.randi() % 4, R.randi() % 4, R.randi() % 4]
	var order: Array = [0, 1, 2]
	for i in range(2, 0, -1):
		var j := R.randi() % (i + 1); var t2 = order[i]; order[i] = order[j]; order[j] = t2
	puz = {"k": k, "tgt": tgt, "order": order, "set": [0, 0, 0], "hit": [], "id": p.id, "done": false}
	var w: float = maxf(3.0, r.w - 2.0)
	for i in 3:
		var x: float = r.x + 1 + (i + 0.5) * w / 3.0; var z: float = r.z + 1.2
		var node := MeshInstance3D.new()
		var m := StandardMaterial3D.new(); m.albedo_color = Color("#c8a040") if k == "bells" else Color("#8a8a98"); m.emission_enabled = true; m.emission = Color("#1a1a22")
		if k == "bells":
			var cm := CylinderMesh.new(); cm.top_radius = 0.1; cm.bottom_radius = 0.35; cm.height = 0.6; node.mesh = cm; node.position = Vector3(x, 1.4, z)
		else:
			var bm := BoxMesh.new(); bm.size = Vector3(0.5, 1.4, 0.5); node.mesh = bm; node.position = Vector3(x, 0.7, z)
		node.material_override = m; add_child(node)
		var lab := Label3D.new(); lab.text = ["LOW", "MID", "HIGH"][i] if k == "bells" else GLY[0]; lab.modulate = Color("#ffe0a0"); lab.font_size = 64; lab.pixel_size = 0.006
		lab.billboard = BaseMaterial3D.BILLBOARD_ENABLED; lab.position = Vector3(0, 1.4 if k != "bells" else 0.8, 0); node.add_child(lab)
		inside.append({"key": "puz", "x": x, "z": z + 0.6, "n": ("strike the %s bell" % ["low", "middle", "high"][i]) if k == "bells" else "turn the " + Z.obj, "i": i, "node": node, "lab": lab})
	var cx: float = r.x + r.w / 2.0; var cz: float = r.z + r.h - 1
	var mur := MeshInstance3D.new(); var mb := BoxMesh.new(); mb.size = Vector3(1.6, 1.2, 0.2); mur.mesh = mb
	var mm := StandardMaterial3D.new(); mm.albedo_color = Color("#6a5a48"); mm.emission_enabled = true; mm.emission = Color("#1a1208"); mur.material_override = mm
	mur.position = Vector3(cx, 1.2, cz); add_child(mur)
	var lw := ["low", "middle", "high"]
	puz.clue = ("%s \"First the %s, then the %s, and last the %s.\"" % [Z.clue, lw[order[0]], lw[order[1]], lw[order[2]]]) if k == "bells" else "%s %s" % [Z.clue, "  ".join(tgt.map(func(t): return GLY[t]))]
	inside.append({"key": "clue", "x": cx, "z": cz - 0.6, "n": "study the " + ("verse" if k == "bells" else "mural"), "node": mur})


func puz_use(o: Dictionary) -> void:
	if puz.is_empty() or puz.done: return
	if PZ[puz.k].m == "match":
		puz.set[o.i] = (int(puz.set[o.i]) + 1) % 4
		o.lab.text = GLY[puz.set[o.i]]
		Sfx.play("hit", -8.0, 1.4)
		if puz.set == puz.tgt: puz_done()
	else:
		puz.hit.append(o.i)
		Sfx.play("magic", -6.0, 0.8 + o.i * 0.25)
		var ok := true
		for i in puz.hit.size():
			if puz.hit[i] != puz.order[i]: ok = false
		if not ok: puz.hit = []; g.say("The bells clash. The echo dies away. Start again.", Color("#e8d8b0"))
		elif puz.hit.size() == 3: puz_done()


func puz_done() -> void:
	puz.done = true
	mark(puz.id).puz = true
	var o: Dictionary = inside.filter(func(s): return s.key == "puz")[1]
	g.add_chest(o.x, o.z + 1.0, 1)
	g.pickups.back().rst = "rst_%s_puz" % puz.id
	g.drop_coins(80.0 + g.floor_n * 6.0, o.x, o.z + 1.4)
	Sfx.play("stairs")
	g.say("Something clicks deep in the stone. A hidden compartment opens.", Color("#ffd860"))
	# a gem inside, and sometimes a lost design (Part 38)
	var gem: Dictionary = DB.make_gem(mini(3, int(T[by[puz.id].t].get("loot", 1))))
	if g.player.bag.size() < g.player.BAGMAX: g.player.bag.append(gem); g.say("Inside the compartment: %s." % DB.full_name(gem), Color("#9fd0ff"))
	if randf() < 0.45: g.exped.lost_design()


## the place's guardian falls: it remembers being beaten
func on_kill(e) -> void:
	var id: String = e.get_meta("rstG", "")
	if id == "" or not by.has(id): return
	mark(id).guard = true
	g.say("The guardian of %s falls." % by[id].name, Color("#ffd860"))
	if randf() < 0.35: g.exped.lost_design()


func use(s: Dictionary) -> void:
	match s.key:
		"legbp": take_bp(s)
		"below": enter_realm(s.realm, Vector2(g.cave.x + 0.5, g.cave.z + 7.5 - 1.5))
		"deeper":
			if not g.div.block_deeper() and not g.orrin.block_deeper(): deeper()
		"rlore":
			var od2 := Orrin.is_od(g.cave.realm)
			var lt: String = Orrin.lore(g.cave.realm) if od2 else Lands.realm_lore(g.cave.realm)
			g.say(lt, Color("#e8dcc0"))
			g.exped.write("%s: %s..." % [Divinity.name_of(g.cave.realm) if Divinity.is_dv(g.cave.realm) else (Orrin.OD[g.cave.realm].n if od2 else Wild.WNAME[g.cave.realm]), lt.left(24)], lt)
		"door": enter(s.id)
		"lore": read(s.id if s.has("id") else g.cave.st)
		"folk":
			if not g.exped.ask_from(s): g.say(talk(s), Color("#e8dcc0"))
		"rxrest": g.stations.rx_place = s.id; g.stations.open("rxrest")
		"dvward", "dvmem", "dvheart", "dvprison", "dvaltar": g.div.use(s)
		"orqheart", "orqroom": g.orrin.use_inside(s)
		"rxtrade": g.stations.rx_place = s.id; g.stations.open("rxtrade")
		"rxmach": g.say(g.exped.use_machine(by[s.id]), Color("#9fd0ff"))
		"rxforge": g.forge_ui.open(g.exped.forge_site(by[s.id]))
		"rxcamp": g.exped.read_camp(s)
		"next": onward()
		"puz": puz_use(s)
		"clue": g.say(puz.get("clue", ""), Color("#ffe0a0"))


func clear() -> void:
	for id in built.keys(): unbuild(id)


# ---------------------------------------------------------------- for the Discovery Journal and the map

## "340 paces north-east of Aldmoor"
static func dir_txt(x: float, z: float) -> String:
	var dx := x - (Realms.KX + 24); var dz := z - (Realms.KZ + 22)
	var d := roundi(Vector2(dx, dz).length() / 10.0) * 10
	var a := atan2(dx, -dz)
	var NN := ["north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west"]
	return "%d paces %s of Aldmoor" % [d, NN[roundi(fposmod(a, TAU) / (TAU / 8.0)) % 8]]


# ---------------------------------------------------------------- the realms below and beyond (rlEnter, rlFloor, rlProps)

func _free_inside() -> void:
	for o in inside:
		if o.has("node") and is_instance_valid(o.node): o.node.queue_free()
	inside = []; puz = {}


## into the Hollow Below, the Worldroot Depths, the Infinite Archive or the Dreaming Lands. at = where you'll come
## back out (in the wilds); a dream from your bed (at = null) wakes you at home
func enter_realm(realm: String, at = null) -> void:
	var RL: Dictionary = Divinity.RL(realm) if Divinity.is_dv(realm) else (Orrin.RL(realm) if Orrin.is_od(realm) else Lands.L(realm))   # the divine realms (Part 41), Orrin's dungeons (Part 43)
	var bed: bool = at == null
	var back_at: Vector2 = at if at != null else Vector2(Realms.KX - 3.0, Realms.KZ + 22.5)
	_free_inside()
	g._clear()
	if g.in_wild: g.leave_wild()
	if g.in_town: g.town.clear_town(); g.in_town = false
	g.in_cave = true
	g.cave = {"realm": realm, "x": back_at.x - 0.5, "z": back_at.y + 2.0 - 7.5, "bk": realm, "lv": int(RL.lv), "depth": 0, "bed": bed}
	var R: Dictionary = g.prog.get("realmD", {})
	R[realm] = maxi(int(R.get(realm, 0)), 1); g.prog.realmD = R
	g.quests.jr_add("land_" + realm)
	Sfx.play("stairs")
	_realm_floor()


func deeper() -> void:
	Sfx.play("stairs"); g._clear(); _free_inside(); g.cave.depth = int(g.cave.depth) + 1; _realm_floor()


func _realm_floor() -> void:
	var c: Dictionary = g.cave; var realm: String = c.realm; var dv := Divinity.is_dv(realm)
	var od := Orrin.is_od(realm)
	var RL: Dictionary = Divinity.RL(realm) if dv else (Orrin.RL(realm) if od else Lands.L(realm))
	var th: Array = Divinity.th(realm) if dv else (Orrin.th(realm) if od else Lands.RLR[realm]); var d: int = int(c.depth)
	var lv: int = int(c.lv) + d * 5
	g.floor_n = lv
	g.sky.enable(false)
	var B := {"n": RL.n, "wall": th[0], "floor": th[1], "ceil": th[2], "fog": th[3], "hemi": th[4], "bodies": Divinity.bodies(realm) if dv else (Orrin.bodies(realm) if od else Wild.WBIO[realm].bodies)}
	var env: Environment = g.env
	env.background_color = Color(B.fog); env.fog_light_color = Color(B.fog)
	env.ambient_light_color = Color(B.hemi); env.ambient_light_energy = 0.65; env.fog_depth_end = 16.0
	g.player.jy = 0.0; g.player.vy = 0.0; g.stairs_sealed = false
	g.dun.WH = 4.0 if th[5] else (4.2 if realm == "archive" else 3.6)
	while true:
		g.dun.generate()
		if g.dun.rooms.size() >= 7: break
	g.dun.compute_doors()
	g.dun.build(B)
	var r0: Dictionary = g.dun.rooms[0]
	g.player.x = r0.cx + 0.5; g.player.z = r0.cz + 0.5; g.player.yaw = 0.0; g.player.pitch = 0.0
	var rest: Array = g.dun.rooms.slice(1).filter(func(r): return r != g.dun.stairs)
	var far: Array = rest.duplicate()
	far.sort_custom(func(a, b): return Vector2(a.cx - r0.cx, a.cz - r0.cz).length() > Vector2(b.cx - r0.cx, b.cz - r0.cz).length())
	var pool: Array = DB.MONS.filter(func(m): return not m.get("boss", false) and int(m.get("minF", 1)) <= lv and m.body in B.bodies and float(m.get("s", 1.0)) <= 2.0)
	if pool.is_empty(): pool = DB.MONS.filter(func(m): return not m.get("boss", false) and int(m.get("minF", 1)) <= 1)
	for k in 14 + d * 2:
		var q: Vector2 = g.dun.random_cell(rest.pick_random())
		var e = g.spawn(pool.pick_random(), q.x, q.y); e.set_meta("lv", lv)
	for k in 2 + (1 if d > 2 else 0):
		var q2: Vector2 = g.dun.random_cell(rest.pick_random())
		g.add_chest(q2.x, q2.y, 1 if randf() < 0.4 + d * 0.1 else 0)
	var rf: Dictionary = far[0]
	var gm := _stair_mesh("down"); gm.position = Vector3(rf.cx + 0.5, 0, rf.cz + 0.5); add_child(gm)
	inside.append({"key": "deeper", "x": rf.cx + 0.5, "z": rf.cz + 1.2, "n": "go further in", "node": gm})
	_realm_props(th[6], rest)
	if randf() < 0.6:
		var q3: Vector2 = g.dun.random_cell(rest.pick_random())
		var wr := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(0.7, 0.9, 0.25); wr.mesh = bm
		var wm := StandardMaterial3D.new(); wm.albedo_color = Color("#8a7a5a"); wm.emission_enabled = true; wm.emission = Color("#2a2010"); wr.material_override = wm
		wr.position = Vector3(q3.x, 0.45, q3.y); add_child(wr)
		inside.append({"key": "rlore", "x": q3.x, "z": q3.y, "n": "read the book" if realm == "archive" else "read the writings", "node": wr})
	var RD: Dictionary = g.prog.get("realmD", {})
	RD[realm] = maxi(int(RD.get(realm, 0)), d + 1); g.prog.realmD = RD
	g.guard = null
	if d == 0: g.say("%s. The stairs you came by lead back." % RL.n, Color("#d0b0ff"))
	else: g.say("%s, depth %d. It only gets stranger from here." % [RL.n, d + 1], Color("#d0b0ff"))
	if dv or realm == "worldroot": g.div.on_floor()   # wards, guardians, prisons, the Sanctum, the Origin Heart
	if od: g.orrin.on_floor()   # the Hollow Heart, the Ninth Plinth, the Warden of the Wall
	g.play_music(RL.mus.pick_random())
	g.save_now()


## crystals, roots, bookshelves or floating dream-things in the rooms (rlProps), one mesh
func _realm_props(kind: String, rest: Array) -> void:
	var K := {"V": PackedVector3Array(), "N": PackedVector3Array(), "C": PackedColorArray(), "I": PackedInt32Array()}
	var add := func(m: PrimitiveMesh, xf: Transform3D, col: Color) -> void:
		var a := m.get_mesh_arrays(); var base: int = K.V.size(); var bn := xf.basis.inverse().transposed()
		for v in a[Mesh.ARRAY_VERTEX]: K.V.append(xf * v)
		for nn in a[Mesh.ARRAY_NORMAL]: K.N.append((bn * nn).normalized())
		for i in a[Mesh.ARRAY_VERTEX].size(): K.C.append(col)
		for i in a[Mesh.ARRAY_INDEX]: K.I.append(base + i)
	for r in rest:
		if r.w < 4 or r.h < 4: continue
		var cx: float = r.x + r.w / 2.0; var cz: float = r.z + r.h / 2.0
		match kind:
			"hollow":
				for i in 3:
					var m := SphereMesh.new(); m.radius = 0.4; m.height = 0.8; m.radial_segments = 4; m.rings = 1
					add.call(m, Transform3D(Basis.from_scale(Vector3(1, 2.0 + randf() * 2.0, 1)), Vector3(r.x + 0.6 + randf() * (r.w - 1.2), 0.8, r.z + 0.6 + randf() * (r.h - 1.2))), Color("#c080ff"))
				if randf() < 0.3:
					var b := BoxMesh.new(); b.size = Vector3(2, 1.6, 1.6); add.call(b, Transform3D(Basis(), Vector3(cx, 0.8, cz)), Color("#6a6070"))
			"root":
				if randf() < 0.6:
					var cy := CylinderMesh.new(); cy.top_radius = 0.5; cy.bottom_radius = 0.7; cy.height = maxf(r.w, r.h) + 2.0; cy.radial_segments = 8
					add.call(cy, Transform3D(Basis(Vector3.UP, randf() * 3.0) * Basis(Vector3.BACK, PI / 2.0), Vector3(cx, 2.4 + randf(), cz)), Color("#5a4028"))
				for i in 3:
					var sp := SphereMesh.new(); sp.radius = 0.3 + randf() * 0.4; sp.height = sp.radius * 2.0; sp.radial_segments = 8; sp.rings = 4
					add.call(sp, Transform3D(Basis(), Vector3(r.x + 0.6 + randf() * (r.w - 1.2), 0.2, r.z + 0.6 + randf() * (r.h - 1.2))), Color("#8af06a"))
			"books":
				var x: float = r.x + 0.5
				while x < r.x + r.w - 0.5:
					if g.dun.is_wall(x, r.z - 0.5):
						var sh := BoxMesh.new(); sh.size = Vector3(0.95, 2.6, 0.35); add.call(sh, Transform3D(Basis(), Vector3(x, 1.3, r.z + 0.2)), Color("#4a2e1a"))
						for st in 4:
							var bk := BoxMesh.new(); bk.size = Vector3(0.85, 0.4, 0.3)
							add.call(bk, Transform3D(Basis(), Vector3(x, 0.4 + st * 0.6, r.z + 0.24)), Color(["#8a2a2a", "#2a4a8a", "#3a6a2a", "#8a7a3a"][(st + int(x)) % 4]))
					x += 1.0
			"dream":
				for i in 2:
					var bx := BoxMesh.new(); bx.size = Vector3(0.6 + randf(), 0.6 + randf(), 0.6 + randf())
					add.call(bx, Transform3D(Basis(Vector3.UP, randf() * 3.0) * Basis(Vector3.RIGHT, randf() * 3.0), Vector3(r.x + randf() * r.w, 1.5 + randf() * 1.8, r.z + randf() * r.h)), Color(["#ffd0f0", "#d0e0ff", "#fff0c0", "#d0ffe8"][i % 4]))
	if K.V.is_empty(): return
	var arr := []; arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = K.V; arr[Mesh.ARRAY_NORMAL] = K.N; arr[Mesh.ARRAY_COLOR] = K.C; arr[Mesh.ARRAY_INDEX] = K.I
	var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new(); mi.mesh = am
	var mat := StandardMaterial3D.new(); mat.vertex_color_use_as_albedo = true; mat.vertex_color_is_srgb = true
	if kind in ["dream", "hollow"]: mat.emission_enabled = true; mat.emission = Color("#3a2a4a") if kind == "dream" else Color("#1a0a2a")
	mi.material_override = mat; add_child(mi)
	inside.append({"key": "props", "x": -999.0, "z": -999.0, "n": "", "node": mi})


## a legendary blueprint: forge it at any forge (and a legendary material with it)
func take_bp(s: Dictionary) -> void:
	if g.enemies.any(func(e): return e.get_meta("rstG", "") == s.id and e.hp > 0.0):
		g.say("The guardian still stands between you and it.", Color("#ff9a7a")); return
	var LG: Dictionary = Lands.leg(s.id)
	var P: Dictionary = g.prog.get("rflegBP", {})
	P[s.id] = Time.get_unix_time_from_system(); g.prog.rflegBP = P
	g.player.mats[LG.mat] = int(g.player.mats.get(LG.mat, 0)) + 1
	mark(s.id).bp = true
	var bpn: String = LG.bp
	for b in Lands.LEGBP:
		if b.id == LG.bp: bpn = b.n
	var mn: String = g.craft.MATI[LG.mat].n if g.craft.MATI.has(LG.mat) else "a legendary material"
	g.say("Legendary blueprint: %s. Found in %s. Forge it at any forge. You also took %s." % [bpn, LG.n, mn], Color("#ffd860"))
	Sfx.play("stairs")
	if is_instance_valid(s.node): s.node.queue_free()
	inside.erase(s)
	g.save_now()


## what you can do here now: restore it, trade, the machine, your restored forge (rstBuild's restoration half)
func _rx_stations(p: Dictionary, B: Dictionary) -> void:
	var E = g.exped
	if E == null: return
	var TT: Dictionary = T[p.t]
	var D: Dictionary = E.restore_def(p)
	var r: Dictionary = E.rr().get(p.id, {})
	var at := world_of(p, Vector2(float(TT.r) * 0.8, float(TT.r) * 0.8))   # outside its walls
	if not D.is_empty() and r.get("s", "") != "done":
		B.st.append({"key": "rxrest", "x": at.x, "z": at.y, "n": ("see the restoration under way at " if r.get("s", "") == "work" else "see what it would take to restore ") + p.name, "id": p.id})
		var post := MeshInstance3D.new(); var pm := BoxMesh.new(); pm.size = Vector3(0.12, 1.6, 0.12); post.mesh = pm
		var mm := StandardMaterial3D.new(); mm.albedo_color = Color("#8a6a40"); post.material_override = mm; post.position = Vector3(at.x, Wild.gy(at.x, at.y) + 0.8, at.y); add_child(post)
		var lab := Label3D.new(); lab.text = "RESTORATION UNDER WAY" if r.get("s", "") == "work" else "COULD BE RESTORED"; lab.modulate = Color("#e8d8b0"); lab.font_size = 48; lab.pixel_size = 0.0045
		lab.outline_size = 8; lab.billboard = BaseMaterial3D.BILLBOARD_ENABLED; lab.position = Vector3(0, 1.3, 0); post.add_child(lab)
		B.post = post
		if r.get("s", "") == "work":
			# scaffolding
			var c := world_of(p, Vector2(0, float(TT.r) * 0.5))
			for i in 6:
				var sb := MeshInstance3D.new(); var sm := BoxMesh.new(); sm.size = Vector3(0.15, 5, 0.15); sb.mesh = sm; sb.material_override = mm
				sb.position = Vector3(-3 + i * 1.2, 2.5, 0); post.add_child(sb); sb.global_position = Vector3(c.x - 3 + i * 1.2, Wild.gy(c.x, c.y) + 2.5, c.y)
	if (TT.cat == "settle" and p.cond == "kept" and r.is_empty()) or (r.get("s", "") == "done" and r.svc == "trade"):
		B.st.append({"key": "rxtrade", "x": at.x, "z": at.y, "n": "trade at %s's trading post" % p.name, "id": p.id})
	if r.get("s", "") == "done" and r.svc == "machine": B.st.append({"key": "rxmach", "x": at.x, "z": at.y, "n": "check the machine", "id": p.id})
	if r.get("s", "") == "done" and r.svc == "forge": B.st.append({"key": "rxforge", "x": at.x, "z": at.y, "n": "work at your restored forge", "id": p.id})
