class_name Forge
extends RefCounted
## The Forge, part 1 (port of v126 stage 3 and stage 4's wear): every material has real properties worked out from
## what it is (hardness, durability, weight, flexibility, magical conductivity, reinforcement strength, purity,
## stability). A blueprint says what parts a weapon or armor has and what each may be made of. You prepare the
## materials, shape the metal at the anvil (heat, then five strikes), reinforce, enchant, finish and forge it.
## Nothing is random: your materials, preparation, Smithing and work decide the result. Forged things wear as you
## use them and work at half strength when broken, until repaired with their own kind of material.
## (Specializations, synergies, smiths and the great forges come in part 2.)

const LN := {
	"ore": ["metal", {"hard": 55, "dur": 60, "wt": 70, "flex": 35, "cond": 20, "reinf": 60, "stab": 75}], "frostiron": ["metal", {"hard": 65, "dur": 65, "wt": 68, "flex": 30, "cond": 35, "reinf": 65, "stab": 70}],
	"hgold": ["precious", {"hard": 35, "dur": 55, "wt": 80, "flex": 45, "cond": 60, "reinf": 35, "stab": 70}], "lava": ["elemental", {"hard": 45, "dur": 45, "wt": 65, "flex": 25, "cond": 55, "reinf": 40, "stab": 40}],
	"wood": ["wood", {"hard": 28, "dur": 45, "wt": 28, "flex": 72, "cond": 30, "reinf": 15, "stab": 72}], "cactus": ["wood", {"hard": 30, "dur": 40, "wt": 25, "flex": 60, "cond": 25, "reinf": 15, "stab": 65}],
	"wwood": ["wood", {"hard": 32, "dur": 55, "wt": 24, "flex": 70, "cond": 70, "reinf": 15, "stab": 70}],
	"stone": ["stone", {"hard": 58, "dur": 55, "wt": 85, "flex": 5, "cond": 12, "reinf": 45, "stab": 80}], "sandstone": ["stone", {"hard": 45, "dur": 45, "wt": 75, "flex": 5, "cond": 20, "reinf": 35, "stab": 70}],
	"chasmstone": ["stone", {"hard": 62, "dur": 60, "wt": 85, "flex": 5, "cond": 25, "reinf": 50, "stab": 70}], "marble": ["stone", {"hard": 55, "dur": 58, "wt": 80, "flex": 5, "cond": 45, "reinf": 40, "stab": 80}],
	"brim": ["stone", {"hard": 50, "dur": 45, "wt": 75, "flex": 5, "cond": 40, "reinf": 35, "stab": 45}],
	"obsidian": ["crystal", {"hard": 72, "dur": 30, "wt": 50, "flex": 3, "cond": 45, "reinf": 25, "stab": 55}], "crystal": ["crystal", {"hard": 60, "dur": 40, "wt": 45, "flex": 5, "cond": 80, "reinf": 20, "stab": 60}],
	"fcrystal": ["gem", {"hard": 70, "dur": 50, "wt": 35, "flex": 3, "cond": 75, "reinf": 15, "stab": 65}], "gemheart": ["gem", {"hard": 65, "dur": 55, "wt": 40, "flex": 3, "cond": 85, "reinf": 15, "stab": 55}],
	"amber": ["gem", {"hard": 30, "dur": 40, "wt": 25, "flex": 10, "cond": 60, "reinf": 10, "stab": 70}], "ice": ["elemental", {"hard": 40, "dur": 25, "wt": 40, "flex": 5, "cond": 55, "reinf": 15, "stab": 45}],
	"gel": ["monster", {"hard": 8, "dur": 30, "wt": 20, "flex": 90, "cond": 50, "reinf": 10, "stab": 50}], "demon": ["monster", {"hard": 40, "dur": 50, "wt": 45, "flex": 40, "cond": 60, "reinf": 30, "stab": 35}],
	"venom": ["monster", {"hard": 35, "dur": 40, "wt": 20, "flex": 30, "cond": 45, "reinf": 20, "stab": 45}], "scarab": ["monster", {"hard": 50, "dur": 55, "wt": 35, "flex": 30, "cond": 35, "reinf": 45, "stab": 70}],
	"carapace": ["monster", {"hard": 62, "dur": 68, "wt": 55, "flex": 35, "cond": 25, "reinf": 60, "stab": 72}], "shell": ["monster", {"hard": 48, "dur": 50, "wt": 40, "flex": 15, "cond": 40, "reinf": 40, "stab": 70}],
	"hide": ["leather", {"hard": 12, "dur": 55, "wt": 25, "flex": 85, "cond": 15, "reinf": 20, "stab": 80}], "fur": ["leather", {"hard": 8, "dur": 45, "wt": 20, "flex": 90, "cond": 25, "reinf": 10, "stab": 75}],
	"silk": ["cloth", {"hard": 4, "dur": 40, "wt": 6, "flex": 98, "cond": 40, "reinf": 10, "stab": 75}], "banner": ["cloth", {"hard": 6, "dur": 35, "wt": 12, "flex": 92, "cond": 20, "reinf": 8, "stab": 80}],
	"antler": ["bone", {"hard": 45, "dur": 50, "wt": 35, "flex": 40, "cond": 35, "reinf": 35, "stab": 75}], "fbone": ["bone", {"hard": 48, "dur": 52, "wt": 40, "flex": 30, "cond": 40, "reinf": 40, "stab": 70}],
	"hbone": ["bone", {"hard": 50, "dur": 50, "wt": 42, "flex": 28, "cond": 45, "reinf": 40, "stab": 50}],
	"feather": ["organic", {"hard": 2, "dur": 20, "wt": 3, "flex": 95, "cond": 45, "reinf": 2, "stab": 70}], "wing": ["organic", {"hard": 4, "dur": 30, "wt": 4, "flex": 95, "cond": 75, "reinf": 4, "stab": 75}],
	"herb": ["organic", {"hard": 2, "dur": 10, "wt": 3, "flex": 80, "cond": 35, "reinf": 1, "stab": 60}], "wherb": ["organic", {"hard": 2, "dur": 12, "wt": 3, "flex": 80, "cond": 45, "reinf": 1, "stab": 60}],
	"moss": ["organic", {"hard": 3, "dur": 15, "wt": 5, "flex": 80, "cond": 40, "reinf": 2, "stab": 55}], "bloom": ["organic", {"hard": 2, "dur": 15, "wt": 3, "flex": 85, "cond": 65, "reinf": 2, "stab": 70}],
	"rose": ["organic", {"hard": 3, "dur": 15, "wt": 3, "flex": 80, "cond": 50, "reinf": 2, "stab": 65}], "thorn": ["organic", {"hard": 35, "dur": 35, "wt": 10, "flex": 40, "cond": 30, "reinf": 20, "stab": 65}],
	"wisp": ["elemental", {"hard": 2, "dur": 20, "wt": 1, "flex": 50, "cond": 90, "reinf": 2, "stab": 40}], "light": ["elemental", {"hard": 2, "dur": 25, "wt": 1, "flex": 50, "cond": 95, "reinf": 2, "stab": 55}],
	"soul": ["elemental", {"hard": 2, "dur": 20, "wt": 1, "flex": 50, "cond": 90, "reinf": 2, "stab": 25}], "ash": ["elemental", {"hard": 5, "dur": 15, "wt": 4, "flex": 30, "cond": 55, "reinf": 5, "stab": 40}],
	"dust": ["elemental", {"hard": 5, "dur": 15, "wt": 3, "flex": 30, "cond": 50, "reinf": 5, "stab": 45}], "voidash": ["elemental", {"hard": 8, "dur": 20, "wt": 5, "flex": 30, "cond": 85, "reinf": 5, "stab": 25}],
	"relic": ["special", {"hard": 30, "dur": 60, "wt": 15, "flex": 30, "cond": 85, "reinf": 30, "stab": 80}], "trophy": ["special", {"hard": 50, "dur": 60, "wt": 40, "flex": 30, "cond": 60, "reinf": 45, "stab": 60}],
	"wcore": ["special", {"hard": 20, "dur": 50, "wt": 8, "flex": 20, "cond": 95, "reinf": 10, "stab": 65}]}
const CATN := {"metal": "Common metal", "raremetal": "Rare metal", "precious": "Precious metal", "magicmetal": "Magical metal", "ancient": "Ancient metal", "elemental": "Elemental material",
	"monster": "Monster material", "dragon": "Dragon material", "titan": "Titan material", "organic": "Organic", "wood": "Wood", "stone": "Stone", "crystal": "Crystal", "gem": "Gemstone",
	"leather": "Leather", "cloth": "Cloth", "bone": "Bone", "special": "Special component"}
const PROPN := [["hard", "Hardness", "holds its shape and edge"], ["dur", "Durability", "how long it lasts before it needs repair"], ["wt", "Weight", "heavier hits harder but swings slower"],
	["flex", "Flexibility", "takes bending and stress without breaking"], ["cond", "Magical conductivity", "how well it carries magic"], ["reinf", "Reinforcement strength", "how well it strengthens another material"],
	["pur", "Purity", "how clean and consistent it is"], ["stab", "Stability", "how reliably it combines with others"]]
const PROPK := ["hard", "dur", "wt", "flex", "cond", "reinf", "pur", "stab"]

## blueprints: weapons, then armor and shields (the specialists' designs come with part 2)
static var BP: Array = [
	{"id": "arming", "n": "Arming Sword", "ty": "Sword", "pat": "slash", "dmg": 1.0, "spd": 1.0, "req": 0}, {"id": "broad", "n": "Broadsword", "ty": "Sword", "pat": "slash", "dmg": 1.15, "spd": 0.9, "req": 4},
	{"id": "saber", "n": "Saber", "ty": "Sword", "pat": "slash", "dmg": 0.95, "spd": 1.15, "req": 6}, {"id": "long", "n": "Longsword", "ty": "Sword", "pat": "slash", "dmg": 1.2, "spd": 0.95, "req": 8},
	{"id": "great", "n": "Greatsword", "ty": "Greatsword", "pat": "slash", "dmg": 1.7, "spd": 0.7, "two": true, "req": 10}, {"id": "dagger", "n": "Dagger", "ty": "Dagger", "pat": "dagger", "dmg": 0.7, "spd": 1.4, "req": 0},
	{"id": "axe", "n": "Hand Axe", "ty": "Axe", "pat": "slash", "dmg": 1.05, "spd": 0.95, "req": 0}, {"id": "gaxe", "n": "Greataxe", "ty": "Great axe", "pat": "slash", "dmg": 1.75, "spd": 0.65, "two": true, "req": 10},
	{"id": "spear", "n": "Spear", "ty": "Spear", "pat": "spear", "dmg": 1.0, "spd": 1.0, "req": 0}, {"id": "halberd", "n": "Halberd", "ty": "Polearm", "pat": "spear", "dmg": 1.5, "spd": 0.75, "two": true, "req": 12},
	{"id": "hammer", "n": "Hammer", "ty": "Hammer", "pat": "hammer", "dmg": 1.1, "spd": 0.9, "req": 0}, {"id": "whammer", "n": "Warhammer", "ty": "Warhammer", "pat": "hammer", "dmg": 1.7, "spd": 0.65, "two": true, "req": 12},
	{"id": "bow", "n": "Longbow", "ty": "Bow", "pat": "bow", "dmg": 0.95, "spd": 1.05, "req": 0, "limbs": true}, {"id": "xbow", "n": "Crossbow", "ty": "Crossbow", "pat": "bow", "dmg": 1.3, "spd": 0.75, "req": 8},
	{"id": "staff", "n": "Staff", "ty": "Staff", "pat": "bolt", "dmg": 1.0, "spd": 1.0, "req": 4, "magic": true}, {"id": "wand", "n": "Wand", "ty": "Wand", "pat": "bolt", "dmg": 0.8, "spd": 1.2, "req": 4, "magic": true, "wand": true},
	{"id": "cap", "n": "Leather Cap", "ty": "Helmet", "arm": "helm", "cls": "L", "req": 0}, {"id": "coif", "n": "Mail Coif", "ty": "Helmet", "arm": "helm", "cls": "M", "req": 3},
	{"id": "phelm", "n": "Plate Helm", "ty": "Helmet", "arm": "helm", "cls": "H", "req": 6}, {"id": "ghelm", "n": "Great Helm", "ty": "Helmet", "arm": "helm", "cls": "H", "req": 12, "mult": 1.2},
	{"id": "jerkin", "n": "Leather Jerkin", "ty": "Chestpiece", "arm": "chest", "cls": "L", "req": 0}, {"id": "hauberk", "n": "Mail Hauberk", "ty": "Chestpiece", "arm": "chest", "cls": "M", "req": 3},
	{"id": "breast", "n": "Breastplate", "ty": "Chestpiece", "arm": "chest", "cls": "H", "req": 6}, {"id": "fplate", "n": "Full Plate", "ty": "Chestpiece", "arm": "chest", "cls": "H", "req": 14, "mult": 1.25},
	{"id": "lleg", "n": "Leather Leggings", "ty": "Leggings", "arm": "legs", "cls": "L", "req": 0}, {"id": "chausses", "n": "Mail Chausses", "ty": "Leggings", "arm": "legs", "cls": "M", "req": 4},
	{"id": "greaves", "n": "Plate Greaves", "ty": "Leggings", "arm": "legs", "cls": "H", "req": 8},
	{"id": "lboot", "n": "Leather Boots", "ty": "Boots", "arm": "boots", "cls": "L", "req": 0}, {"id": "mboot", "n": "Mail Boots", "ty": "Boots", "arm": "boots", "cls": "M", "req": 3},
	{"id": "sabaton", "n": "Sabatons", "ty": "Boots", "arm": "boots", "cls": "H", "req": 8},
	{"id": "buckler", "n": "Buckler", "ty": "Shield", "arm": "shield", "style": "buckler", "cls": "S", "req": 0}, {"id": "rshield", "n": "Round Shield", "ty": "Shield", "arm": "shield", "style": "round", "cls": "M", "req": 2},
	{"id": "kite", "n": "Kite Shield", "ty": "Shield", "arm": "shield", "style": "kite", "cls": "M", "req": 6}, {"id": "tower", "n": "Tower Shield", "ty": "Shield", "arm": "shield", "style": "tower", "cls": "T", "req": 10},
	# designs only a specialist can make
	{"id": "runeblade", "n": "Runeblade", "ty": "Sword", "pat": "slash", "dmg": 1.32, "spd": 1.0, "req": 12, "spec": "blade", "runes": true}, {"id": "flamberge", "n": "Flamberge", "ty": "Greatsword", "pat": "slash", "dmg": 1.95, "spd": 0.7, "two": true, "req": 16, "spec": "blade"},
	{"id": "bearded", "n": "Bearded Axe", "ty": "Axe", "pat": "slash", "dmg": 1.3, "spd": 0.95, "req": 12, "spec": "heavy"}, {"id": "maul", "n": "Maul", "ty": "Warhammer", "pat": "hammer", "dmg": 2.0, "spd": 0.6, "two": true, "req": 16, "spec": "heavy"},
	{"id": "recurve", "n": "Recurve Bow", "ty": "Bow", "pat": "bow", "dmg": 1.18, "spd": 1.1, "req": 12, "spec": "bow", "limbs": true}, {"id": "arbalest", "n": "Arbalest", "ty": "Crossbow", "pat": "bow", "dmg": 1.65, "spd": 0.65, "req": 16, "spec": "bow"},
	{"id": "archstaff", "n": "Archstaff", "ty": "Staff", "pat": "bolt", "dmg": 1.32, "spd": 1.0, "req": 12, "magic": true, "spec": "rune", "runes": true}, {"id": "runewand", "n": "Rune Wand", "ty": "Wand", "pat": "bolt", "dmg": 1.05, "spd": 1.25, "req": 12, "magic": true, "wand": true, "spec": "rune", "runes": true},
	{"id": "gothic", "n": "Gothic Plate", "ty": "Chestpiece", "arm": "chest", "cls": "H", "req": 16, "mult": 1.4, "spec": "armor"}, {"id": "pavise", "n": "Pavise", "ty": "Shield", "arm": "shield", "style": "tower", "cls": "T", "req": 14, "mult": 1.35, "spec": "armor"}]

## specializations: at Smithing 10 a smith chooses a craft, and a second at Smithing 25
const SPEC := {"blade": ["Bladesmith", "Swords, greatswords and daggers come out better (+6% quality, +8% damage). Unlocks the Runeblade and the Flamberge."],
	"heavy": ["Weaponsmith", "Axes, hammers, spears and polearms come out better (+6% quality, +8% damage). Unlocks the Bearded Axe and the Maul."],
	"bow": ["Bowyer", "Bows and crossbows come out better (+6% quality, +8% damage). Unlocks the Recurve Bow and the Arbalest."],
	"armor": ["Armorer", "Armor and shields come out better (+6% quality, +10% defense and health) and wear out 30% slower. Unlocks Gothic Plate and the Pavise."],
	"rune": ["Runesmith", "Staffs and wands come out better (+6% quality, +8% damage), every enchantment is 5% stronger, and clashing elements hurt stability half as much. Unlocks the Archstaff and the Rune Wand."]}

## material synergies: some combinations become something more. Found by forging them; kept in the journal
const SYN := [
	["spellsteel", "Spellsteel", "Magical metal folded around a gemstone heart.", "+12% damage, +15 conductivity"],
	["wyrm", "Wyrmforged", "Two parts of the greatest beasts, forged as one.", "Weapons +10% damage and +20% durability; armor +12% defense, +10% health"],
	["living", "Living Wood", "Wood that still remembers the forest, with something growing at its heart.", "+2% life steal, +10 conductivity"],
	["boneblood", "Bone and Blood", "Bone from one beast, flesh of a monster.", "Weapons +3% life steal; armor +5 thorns"],
	["gilded", "Gilded Edge", "Precious metal over a plain, honest heart.", "Weapons +3% crit; armor +10% luck"],
	["stormglass", "Stormglass", "Crystal that has drunk the lightning.", "Weapons +8% speed; armor +4% cooldown"],
	["echo", "Echo of the Ancients", "Something very old, joined to a relic.", "+30% durability, +5% damage or defense"],
	["titan", "Titan's Weight", "The bones of a giant, carried by you.", "Weapons +15% damage but slower; armor +15% defense but slower"],
	["feather", "Featherlight", "Armor lined with the lightest things that fly or spin.", "+5% move speed"],
	["bulwark", "Bulwark Plate", "Heavy armor riveted with something very strong.", "+15% defense"],
	["frostfire", "Frostfire", "Two elements that hate each other, held in perfect balance.", "Carries both fire and frost; +10% damage or area"],
	["holysilver", "Holy Silver", "Shining precious metal, blessed with light.", "Weapons +8% damage; armor +1 health regen"]]

## the great forges of the world: you forge there with their bonuses
static var SITE: Dictionary = {
	"ember": {"n": "The Emberheart Forge", "land": "hell", "el": "fire", "col": "#ff6a2a", "q": 0.06, "rar": 1, "fx": "Lava-fed. What is forged here takes on fire; fire work +12%; works one rarity above your skill."},
	"frost": {"n": "The Frostforge", "land": "frost", "el": "frost", "col": "#7fd8ff", "q": 0.06, "rar": 1, "fx": "Cold as the north. What is forged here takes on frost; frost work +12%; works one rarity above your skill."},
	"star": {"n": "The Starforge", "land": "divine", "el": "holy", "col": "#fff0b0", "q": 0.1, "dur": 1.25, "fx": "Lit by fallen starlight. Holy work +12%, +10% quality, +25% durability."},
	"wyrm": {"n": "The Wyrmfire Forge", "land": "wyrm", "cat": "dragon", "col": "#c070ff", "q": 0.06, "rar": 2, "fx": "Dragonfire. Dragon materials +10% and last longer; works two rarities above your skill."},
	"grove": {"n": "The Heartwood Forge", "land": "forest", "el": "poison", "cat": "wood", "col": "#7ad05a", "q": 0.06, "fx": "A forge grown from a living tree. Wood +10%; what is forged here takes on poison."},
	"sun": {"n": "The Sunglass Forge", "land": "desert", "el": "shock", "cat": "crystal", "col": "#fff27a", "q": 0.06, "fx": "Sand turned to glass by lightning. Crystal +10%; what is forged here takes on lightning."},
	"deep": {"n": "Ancient Dwarven Forge", "dun": true, "cat": "ancient", "col": "#ffb060", "q": 0.12, "rar": 1, "fx": "Dwarven work. +12% quality, ancient materials +10%, works one rarity above your skill."}}

## Master Brandt's apprenticeship: nine lessons [name, what to do, Brandt's ask, Brandt's praise, smithing xp, coins, material, count]
const LESSONS := [
	["The ten steps", "Open the forge and look through its ten steps. Every weapon and every piece of armor goes through them.", "Every smith starts by looking. Open the forge and walk through it.", "Good. You looked properly.", 30, 50, "", 0],
	["Know your metal", "Bring at least eight different materials to the forge so it can examine them.", "Metal is not all the same. Learn what each one wants.", "You will learn to feel the difference in your hands.", 40, 0, "plains.ore.1", 4],
	["Steady hands", "Shape metal at the anvil (step 5) and score 55% or better.", "Steady. The hammer does the work, not your shoulders.", "Better than most apprentices.", 60, 0, "plains.ore.2", 2],
	["Your first blade", "Forge any weapon.", "Now make something that cuts.", "That will cut. Look after it.", 80, 200, "", 0],
	["Armor for the road", "Forge any piece of armor, or a shield.", "A weapon keeps you alive for a moment. Armor keeps you alive for years.", "Now you will come home in one piece.", 100, 0, "plains.hide.1", 4],
	["Mend what breaks", "Repair something you forged, at a forge or at one of the smiths.", "Nothing lasts if you do not care for it.", "Good. A smith who mends is a smith who is trusted.", 100, 300, "", 0],
	["Two become one", "Find a material synergy: two materials that make something more together. Your journal has hints.", "Some materials sing together. Find a pair.", "Ha! Thirty years and that one still surprises me.", 160, 500, "", 0],
	["The old forges", "Somewhere in the lands beyond the walls, and deep in the Depths, there are forges older than Aldmoor. Find one and forge something there.", "The old forges remember things I never learned. Go and find one.", "You found one. Tell me everything.", 220, 800, "", 0],
	["A master's work", "Forge something of Superb quality or better.", "Show me your best.", "That is a master's work. I am proud of you.", 300, 1500, "", 0]]

## the Weaponsmith and the Armorer in Aldmoor
const SHOP := {"wsmith": {"n": "The Weaponsmith", "keeper": "Hagen Ironhand", "col": "#ffb060", "hi": "Good steel at fair prices. Or use my forge and make your own."},
	"armorer": {"n": "The Armorer", "keeper": "Osric Mailwright", "col": "#9fd0ff", "hi": "A blade is only as good as the man still standing behind it. Let's get you covered."}}

static var sim := false     # the shops forge their own stock: no owning, no skill gates
const CLSN := {"L": "Light", "M": "Medium", "H": "Heavy", "S": "Small", "T": "Large"}
const SLOTN := {"shell": ["Shell", "The outer armor: most of the protection, and the weight."], "lining": ["Lining", "The padding inside: comfort, health, and a little magic."],
	"bind": ["Straps", "The straps and binding that hold it together: durability."], "face": ["Face", "The face of the shield, which takes the blows."],
	"rim": ["Rim", "The edge that keeps the face from splitting."], "blade": ["Blade", "The working part: most of the power."], "head": ["Head", "The striking head."],
	"limbs": ["Limbs", "The bending arms of the bow: they need flexibility."], "shaft": ["Shaft", "The body of the staff or wand: it carries the magic."],
	"core": ["Core", "Inside the weapon: backbone, or a channel for magic."], "grip": ["Grip", "What your hand holds: comfort, balance and speed."]}
const PREP := {"metal": [["smelt", "Smelt", "Melt it down and pour off the slag", {"pur": 22, "stab": 5}], ["clean", "Scrub and file", "Clean off rust and grit", {"pur": 10}]],
	"raremetal": [["smelt", "Smelt", "", {"pur": 20, "stab": 6}], ["clean", "Scrub and file", "", {"pur": 10}]], "precious": [["smelt", "Refine", "Burn away impurities", {"pur": 25}], ["clean", "Polish", "", {"pur": 8}]],
	"magicmetal": [["attune", "Smelt and attune", "Smelt it under a calm moon", {"pur": 18, "stab": 12}], ["clean", "Polish", "", {"pur": 8}]], "ancient": [["restore", "Restore", "Strip away the centuries", {"pur": 20, "stab": 10}]],
	"wood": [["season", "Season", "Dry it slowly so it does not warp", {"pur": 15, "flex": 8, "stab": 5}], ["carve", "Carve to shape", "", {"pur": 6}]], "stone": [["cut", "Cut and grind", "", {"pur": 18, "wt": -4}]],
	"crystal": [["cut", "Cut along the grain", "", {"pur": 20, "stab": 6}]], "gem": [["cut", "Facet", "Cut facets so the light, and magic, flow", {"pur": 22, "cond": 6}]], "bone": [["cure", "Boil and cure", "", {"pur": 16, "dur": 6}]],
	"dragon": [["cure", "Temper in fire", "Dragon parts only yield to great heat", {"pur": 15, "stab": 10}]], "titan": [["cure", "Grind and set", "", {"pur": 15, "dur": 8}]], "monster": [["cure", "Clean and harden", "", {"pur": 15, "dur": 5}]],
	"leather": [["tan", "Tan", "", {"pur": 15, "dur": 10}]], "cloth": [["weave", "Weave tight", "", {"pur": 15, "dur": 6}]], "organic": [["dry", "Dry and bind", "", {"pur": 12, "stab": 6}]],
	"elemental": [["attune", "Attune", "Calm it in a warded jar", {"pur": 12, "stab": 18}]], "special": [["clean", "Clean and examine", "", {"pur": 12, "stab": 6}]]}
const REINF := ["metal", "raremetal", "precious", "magicmetal", "ancient", "bone", "monster", "dragon", "titan", "stone"]
const CLASH := {"fire": "frost", "frost": "fire", "holy": "void", "void": "holy"}
const ELC := {"fire": "#ff6a2a", "frost": "#7fd8ff", "poison": "#7ad05a", "shock": "#fff27a", "holy": "#fff0b0", "void": "#b05cff"}
const GEMEL := {"ember": "fire", "frost": "frost", "storm": "shock", "venom": "poison", "leech": "void", "might": "void", "keen": "holy", "fortune": "holy", "scale": "void", "twin": "shock", "haste": "shock", "vast": "poison"}
const TIPS := {1: "Master Brandt: \"First, what are we making? Pick the kind of thing. Bigger things need more skill.\"",
	2: "Brandt: \"A blueprint is the plan. Better designs come as your Smithing grows.\"",
	3: "Brandt: \"Every part wants a different material. Hard for the blade, tough for the core, kind to the hand for the grip.\"",
	4: "Brandt: \"Raw ore makes poor steel. Prepare each material properly and the whole thing is better for it.\"",
	5: "Brandt: \"Keep the metal glowing, then strike when the mark is in the gold. Steady hands, not strong ones.\"",
	6: "Brandt: \"Bands and rivets of a strong material make it last. Use something with good reinforcement strength.\"",
	7: "Brandt: \"Magic needs a channel: a core with good conductivity. And never mix fire with frost, or holy with void.\"",
	8: "Brandt: \"Polish, wrap and a name. A weapon worth carrying deserves a name.\"",
	9: "Brandt: \"Look it over. If you like it, forge it.\"",
	10: "Brandt: \"There. Look after it, and it will look after you.\""}

static var _P := {}


## the kinds of forged armor the gear system understands (never rolled as loot)
static func setup_db() -> void:
	var PN := {"helm": ["Forged Helm", "head"], "chest": ["Forged Chestpiece", "chest"], "legs": ["Forged Leggings", "legs"], "boots": ["Forged Boots", "feet"]}
	var AB := {"L": "swift", "M": "vigor", "H": "bulwark"}
	var LK := {"helm": {"L": ["cap", "hood"], "M": ["coif", "coif"], "H": ["greathelm", "helm"]}, "legs": {"L": ["leather", "leggings"], "M": ["mail", "legs"], "H": ["plate", "legs"]}}
	for a in PN:
		for c in ["L", "M", "H"]:
			var e := {"n": PN[a][0], "s": {}, "ab": AB[c], "special": true, "slot": PN[a][1], "forged": true}
			if LK.has(a): e.lk = LK[a][c][0]; e.ic = LK[a][c][1]; e.lc = ["#5a3e26", "#5c6066", "#666a70"][["L", "M", "H"].find(c)]
			DB.IT.ARMS["f%s_%s" % [a, c]] = e
	DB.IT.ARMS.fshield_S = {"n": "Forged Buckler", "s": {}, "ab": "bulwark", "defl": 0.1, "dfb": 0.2, "special": true, "slot": "off", "lk": "buckler", "ic": "buckler", "lc": "#5a5c62", "forged": true}
	DB.IT.ARMS.fshield_M = {"n": "Forged Shield", "s": {}, "ab": "bulwark", "defl": 0.08, "dfb": 0.3, "special": true, "slot": "off", "lk": "shield", "ic": "shield", "lc": "#4a4a52", "forged": true}
	DB.IT.ARMS.fshield_T = {"n": "Forged Tower Shield", "s": {}, "ab": "bulwark", "defl": 0.05, "dfb": 0.45, "special": true, "slot": "off", "lk": "shield", "ic": "shield", "lc": "#4a3a2a", "forged": true}


static func craft(g): return g.craft


## a material's properties: from its family, its tier, and its name (rfgProp)
static func prop(g, id: String) -> Dictionary:
	if _P.has(id): return _P[id]
	var m = craft(g).MATI.get(id)
	if m == null: return {}
	var L: Array = LN.get(m.line, ["special", {"hard": 30, "dur": 40, "wt": 30, "flex": 30, "cond": 40, "reinf": 20, "stab": 60}])
	var cat: String = L[0]
	var t := int(m.get("t", 0))
	var rng := RandomNumberGenerator.new(); rng.seed = hash(id)
	var j := func() -> int: return roundi((rng.randf() - 0.5) * 8.0)
	var n := str(m.n).to_lower()
	if n.contains("dragon") or n.contains("wyrm"): cat = "dragon"
	elif n.contains("giant") or n.contains("behemoth") or n.contains("leviathan") or n.contains("treant") or n.contains("titan"): cat = "titan"
	elif (n.contains("ancient") or n.contains("old king") or n.contains("pharaoh") or n.contains("relic")) and cat != "organic": cat = "ancient"
	if m.line == "ore": cat = "metal" if t <= 1 else ("precious" if t <= 3 else "raremetal")
	if m.line == "frostiron": cat = "magicmetal" if t >= 4 else "raremetal"
	if m.line == "hgold": cat = "magicmetal" if t >= 2 else "precious"
	if m.line == "lava" and t >= 3: cat = "magicmetal"
	var b: Dictionary = L[1]
	var el = m.get("el")
	var P := {"id": id, "n": m.n, "cat": cat, "rar": int(m.rar), "t": t, "c": m.c, "el": el if el is String else "", "line": m.line,
		"hard": b.hard + t * 7 + j.call(), "dur": b.dur + t * 8 + j.call(), "wt": b.wt + (-15 if cat == "magicmetal" else 0) + j.call(), "flex": b.flex + j.call(),
		"cond": b.cond + t * 6 + (12 if cat in ["magicmetal", "dragon"] else 0) + j.call(), "reinf": b.reinf + t * 6 + j.call(), "pur": 30 + t * 13 + j.call(),
		"stab": b.stab + j.call() - (6 if el is String else 0), "fx": m.get("fx", []), "mods": m.get("mods", [])}
	if cat == "dragon": P.hard += 10; P.cond += 10; P.dur += 10
	if cat == "titan": P.hard += 12; P.dur += 15; P.wt += 10
	if cat == "ancient": P.stab += 15; P.cond += 8
	for k in PROPK: P[k] = clampi(int(P[k]), 0 if k != "wt" else 1, 100)
	P.stab = maxi(5, P.stab)
	_P[id] = P
	return P


static func bp(id: String) -> Dictionary:
	for B in BP:
		if B.id == id: return B
	return {}


## what parts a blueprint has: [slot, allowed kinds, how many, what it must at least have]
static func slots(B: Dictionary) -> Array:
	var MET := ["metal", "raremetal", "precious", "magicmetal", "ancient", "dragon", "titan"]
	if B.has("arm"):
		if B.arm == "shield":
			return [["face", ["wood", "metal", "raremetal", "precious", "magicmetal", "ancient", "bone", "monster", "dragon", "titan", "stone"], {"buckler": 1, "round": 3, "kite": 4, "tower": 6}.get(B.get("style", ""), 3), {"hard": 20}],
				["rim", MET + ["bone", "monster"], 1, {}], ["bind", ["leather", "cloth"], 1, {}]]
		var q: int = {"helm": [2, 3, 3], "chest": [3, 5, 6], "legs": [2, 4, 5], "boots": [1, 2, 3]}[B.arm][0 if B.cls == "L" else (1 if B.cls == "M" else 2)]
		var sh: Array = ["leather", "cloth", "monster"] if B.cls == "L" else (MET + ["bone", "monster"] if B.cls == "M" else MET + ["bone", "monster", "stone"])
		return [["shell", sh, q, {"hard": 40} if B.cls == "H" else {}], ["lining", ["cloth", "leather", "organic"], 1, {}], ["bind", ["leather", "cloth", "monster"], 1, {}]]
	var hard := ["metal", "raremetal", "precious", "magicmetal", "ancient", "stone", "crystal", "gem", "bone", "dragon", "titan", "monster"]
	if B.get("limbs", false):
		return [["limbs", ["wood", "bone", "monster", "dragon", "titan"], 3, {"flex": 45}], ["core", ["metal", "raremetal", "precious", "magicmetal", "wood", "bone", "monster", "dragon", "special"], 1, {}], ["grip", ["leather", "cloth", "wood", "bone"], 1, {}]]
	if B.get("magic", false):
		return [["shaft", ["wood", "bone", "crystal", "gem", "magicmetal", "precious", "special", "dragon"], 1 if B.get("wand", false) else 3, {}],
			["core", ["crystal", "gem", "elemental", "special", "magicmetal", "precious", "dragon", "organic"], 1, {"cond": 30}], ["grip", ["leather", "cloth", "wood", "bone", "metal", "precious"], 1, {}]]
	var head: bool = B.id in ["axe", "gaxe", "hammer", "whammer", "spear", "halberd", "bearded", "maul"]
	return [["head" if head else "blade", hard, 4 if B.get("two", false) else (1 if B.id == "dagger" else 2), {"hard": 25}],
		["core", ["metal", "raremetal", "precious", "magicmetal", "ancient", "wood", "bone", "crystal", "gem", "elemental", "dragon", "titan", "special"], 1, {}],
		["grip", ["wood", "leather", "cloth", "bone", "metal", "monster"], 1, {}]]


static func new_state() -> Dictionary:
	return {"step": 1, "ty": "", "bp": "", "sel": {}, "prep": {}, "construct": {}, "reinf": "", "reinfN": 1, "gem": {}, "fin": {"polish": 1, "deco": 0, "wrap": 0}, "name": ""}


static func smith(g) -> int: return 60 if sim else craft(g).smith_level()
static func max_rar(g) -> int:
	if sim: return 7
	var st: Dictionary = SITE.get(g.forge_ui.F.get("site", ""), {}) if g.forge_ui else {}
	return mini(9, craft(g).sm_max() + int(st.get("rar", 0)))
static func owned(g, id: String) -> int: return 999 if sim else int(g.player.mats.get(id, 0))


static func specs(g) -> Array: return [] if sim else g.prog.get("forgeSpec", [])
static func spec_slots(g) -> int: return 2 if smith(g) >= 25 else (1 if smith(g) >= 10 else 0)


static func group(B: Dictionary) -> String:
	if B.has("arm"): return "armor"
	if B.get("magic", false): return "rune"
	if B.pat == "bow": return "bow"
	if B.id in ["axe", "gaxe", "hammer", "whammer", "spear", "halberd", "bearded", "maul"]: return "heavy"
	return "blade"


static func stat(g, k: String, v: float, mx := false) -> void:
	if sim: return
	if not g.prog.has("forgeStats"): g.prog.forgeStats = {}
	var S: Dictionary = g.prog.forgeStats
	S[k] = max(float(S.get(k, 0.0)), v) if mx else float(S.get(k, 0.0)) + v


## the materials you carry are examined by the forge and kept in the journal
static func examine(g) -> void:
	if not g.prog.has("forgeSeen"): g.prog.forgeSeen = {}
	for id in g.player.mats: g.prog.forgeSeen[id] = true


## which synergies a design makes (RFGSYN tests)
static func _syn_test(id: String, P: Dictionary, o: Dictionary) -> bool:
	var arm: bool = o.B.has("arm")
	var cats: Array = P.keys().map(func(k): return P[k].get("cat", ""))
	var pr: Dictionary = o.pr
	match id:
		"spellsteel": return not arm and pr.cat == "magicmetal" and P.has("core") and P.core.cat in ["gem", "crystal"]
		"wyrm": return pr.cat == "dragon" and P.keys().any(func(k): return P[k] != pr and P[k].get("cat", "") in ["dragon", "titan"])
		"living": return not arm and pr.cat == "wood" and P.has("core") and P.core.cat == "organic"
		"boneblood": return pr.cat == "bone" and "monster" in cats
		"gilded": return pr.cat == "precious" and ("metal" in cats or "raremetal" in cats)
		"stormglass": return o.el == "shock" and P.keys().any(func(k): return k != "gem" and P[k].get("cat", "") in ["crystal", "gem"])
		"echo": return "ancient" in cats and "special" in cats
		"titan": return pr.cat == "titan"
		"feather": return arm and P.has("lining") and P.lining.get("line", "") in ["silk", "feather", "wing"]
		"bulwark": return arm and o.B.cls == "H" and P.has("reinf") and int(P.reinf.reinf) >= 70
		"frostfire": return o.clash and o.stab >= 35
		"holysilver": return pr.cat in ["precious", "magicmetal"] and o.el == "holy"
	return false


static func _syn_apply(id: String, o: Dictionary) -> void:
	var arm: bool = o.B.has("arm")
	var s: Dictionary = o.get("s", {})
	match id:
		"spellsteel": o.dmg *= 1.12; o.cond += 15
		"wyrm":
			if arm: s.def *= 1.12; s.hp *= 1.1
			else: o.dmg *= 1.1
			o.durMax *= 1.2
		"living": o.ls += 0.02; o.cond += 10
		"boneblood":
			if arm: s.thorns = float(s.get("thorns", 0.0)) + 5.0
			else: o.ls += 0.03
		"gilded":
			if arm: s.luck = float(s.get("luck", 0.0)) + 0.1
			else: o.crit += 0.03
		"stormglass":
			if arm: s.cdr = float(s.get("cdr", 0.0)) + 0.04
			else: o.spd += 0.08
		"echo":
			o.durMax *= 1.3
			if arm: s.def *= 1.05
			else: o.dmg *= 1.05
		"titan":
			if arm: s.def *= 1.15; s.spd = float(s.get("spd", 0.0)) - 0.03
			else: o.dmg *= 1.15; o.spd -= 0.08
		"feather": s.spd = float(s.get("spd", 0.0)) + 0.05
		"bulwark": s.def *= 1.15
		"frostfire":
			o.dual = true
			if arm: s.area = float(s.get("area", 0.0)) + 0.04
			else: o.dmg *= 1.1
		"holysilver":
			if arm: s.regen = float(s.get("regen", 0.0)) + 1.0
			else: o.dmg *= 1.08


## specializations, the forge you stand at, and synergies (rfgPost)
static func _post(g, o: Dictionary, F: Dictionary) -> void:
	var arm: bool = o.B.has("arm")
	var sp := specs(g)
	o.ls = float(o.get("ls", 0.0))
	o.spec = group(o.B) if group(o.B) in sp else ""
	if o.spec != "":
		o.q = min(1.0, o.q + 0.06)
		if arm: o.s.def *= 1.1; o.s.hp *= 1.1
		else: o.dmg *= 1.08
	if "rune" in sp and o.el != "":
		if arm:
			for k in ["regen", "cdr", "area", "thorns", "ls"]:
				if o.s.has(k): o.s[k] *= 1.05
		else: o.dmg *= 1.05
	var st: Dictionary = SITE.get(F.get("site", ""), {})
	if not st.is_empty():
		o.site = F.site
		o.q = min(1.0, o.q + float(st.get("q", 0.0)))
		if st.has("el") and o.el == "": o.el = st.el; o.siteEl = true
		if st.has("el") and o.el == st.el:
			if arm: o.s.def *= 1.1
			else: o.dmg *= 1.12
		if st.has("cat") and o.pr.cat == st.cat:
			if arm: o.s.def *= 1.1; o.s.hp *= 1.1
			else: o.dmg *= 1.1
			o.durMax *= 1.15
		if st.has("dur"): o.durMax *= float(st.dur)
	o.syn = []
	for Y in SYN:
		if _syn_test(Y[0], o.P, o): o.syn.append(Y[0]); _syn_apply(Y[0], o)
	o.grade = grade(o.q)
	o.durMax = roundi(o.durMax)
	if not arm: o.dmg = roundi(o.dmg); o.cond = roundi(o.cond)
	else:
		for k2 in o.s: o.s[k2] = roundf(o.s[k2] * 10.0) / 10.0 if k2 in ["def", "hp", "thorns"] else roundf(o.s[k2] * 1000.0) / 1000.0


## everything about the thing being made, before it is made (rfgEval)
static func eval(g, F: Dictionary) -> Dictionary:
	var B := bp(F.bp)
	if B.is_empty(): return {}
	var SL := slots(B)
	var out := {"B": B, "SL": SL, "ok": true, "why": [], "mats": {}, "cost": 0}
	var P := {}
	for S in SL:
		var k: String = S[0]
		var id: String = F.sel.get(k, "")
		if id == "": out.ok = false; out.why.append("Choose a material for the " + SLOTN[k][0].to_lower()); continue
		var pp: Dictionary = prop(g, id).duplicate()
		if not pp.get("cat", "") in S[1]:
			out.ok = false; out.why.append("%s can't be used for the %s" % [pp.get("n", id), SLOTN[k][0].to_lower()])
		var pr: String = F.prep.get(k, "")
		if pr != "":
			for o in PREP.get(pp.cat, []):
				if o[0] == pr:
					for a in o[3]: pp[a] = clampi(int(pp[a]) + int(o[3][a]), 0, 100)
		P[k] = pp
		out.mats[id] = int(out.mats.get(id, 0)) + int(S[2])
		for a in S[3]:
			if int(pp[a]) < int(S[3][a]):
				out.ok = false; out.why.append("%s is not %s enough for the %s" % [pp.n, {"flex": "flexible", "hard": "hard", "cond": "conductive"}[a], SLOTN[k][0].to_lower()])
	if F.reinf != "":
		P.reinf = prop(g, F.reinf); out.mats[F.reinf] = int(out.mats.get(F.reinf, 0)) + int(F.reinfN)
	var gem_el := ""
	if not F.gem.is_empty():
		if F.gem.t == "mat":
			var gp := prop(g, F.gem.id); P.gem = gp; gem_el = gp.el; out.mats[F.gem.id] = int(out.mats.get(F.gem.id, 0)) + 1
		elif F.gem.t == "item" and F.gem.i < g.player.bag.size():
			var it: Dictionary = g.player.bag[F.gem.i]
			gem_el = GEMEL.get(it.get("sk", ""), "")
			P.gem = {"n": it.name, "c": Wands.RGEM.get(it.get("sk", ""), ["", "#ffffff"])[1], "cat": "gem", "rar": int(it.rar), "cond": 60 + int(it.rar) * 5, "stab": 70, "hard": 70, "dur": 50, "wt": 3, "flex": 3, "reinf": 10, "pur": 80, "el": gem_el}
	for id in out.mats:
		if owned(g, id) < int(out.mats[id]):
			out.ok = false; out.why.append("Not enough %s (need %d, have %d)" % [craft(g).MATI[id].n, out.mats[id], owned(g, id)])
	var sk := smith(g)
	if int(B.req) > sk: out.ok = false; out.why.append("The %s needs Smithing %d (you have %d)" % [B.n, B.req, sk])
	if B.has("leg") and not Lands.has_bp(g, B.leg): out.ok = false; out.why.append("You have not found this legendary blueprint yet. It lies in %s." % Lands.leg(B.leg).get("n", "a legendary place"))
	if B.has("spec") and not B.spec in specs(g) and not sim: out.ok = false; out.why.append("The %s needs the %s specialization" % [B.n, SPEC[B.spec][0]])
	if not F.gem.is_empty() and not (sk >= 6 or Skills.skill(g, "int") >= 10):
		out.ok = false; out.why.append("Enchanting needs Smithing 6 or Intelligence 10")
	for id in out.mats:
		if int(craft(g).MATI[id].rar) > max_rar(g):
			out.ok = false; out.why.append("Your Smithing is too low to work %s materials like %s" % [DB.RN[int(craft(g).MATI[id].rar)], craft(g).MATI[id].n])
	out.P = P
	if P.size() < 3 or not P.has(SL[0][0]): return out
	return _eval_arm(g, F, out, P, gem_el) if B.has("arm") else _eval_weapon(g, F, out, P, gem_el)


static func _q(F: Dictionary, pur: float, sk: int, stab: float) -> float:
	var cq: float = float(F.construct.get("q", 0.45))
	return clampf(cq * 0.38 + pur / 100.0 * 0.24 + min(1.0, sk / 40.0) * 0.18 + max(0.0, stab) / 100.0 * 0.2, 0.0, 1.0)


static func grade(q: float) -> String:
	return "Masterwork" if q >= 0.9 else ("Superb" if q >= 0.75 else ("Fine" if q >= 0.6 else ("Good" if q >= 0.45 else ("Common" if q >= 0.3 else "Crude"))))


static func _eval_weapon(g, F: Dictionary, out: Dictionary, P: Dictionary, gem_el: String) -> Dictionary:
	var B: Dictionary = out.B; var SL: Array = out.SL
	var prim: Dictionary = P[SL[0][0]]; var core: Dictionary = P.core; var grip: Dictionary = P.grip
	var el0: String = prim.el if prim.el != "" else core.el
	var el: String = gem_el if gem_el != "" else el0
	var clash: bool = (gem_el != "" and el0 != "" and CLASH.get(gem_el, "") == el0) or (core.el != "" and prim.el != "" and CLASH.get(core.el, "") == prim.el)
	var stab := roundf(min(prim.stab, core.stab, grip.stab, P.reinf.stab if P.has("reinf") else 100, P.gem.stab if P.has("gem") else 100) * 0.6 + (prim.stab + core.stab + grip.stab) / 3.0 * 0.4 - ((15 if "rune" in specs(g) else 30) if clash else 0))
	var rw: float = P.reinf.reinf * min(2, F.reinfN) / 2.0 if P.has("reinf") else 0.0
	var n0: float = SL[0][2]
	var hard: float = prim.hard * 0.6 + core.hard * 0.25 + (P.reinf.hard if P.has("reinf") else prim.hard) * 0.15 + rw * 0.08
	var wt: float = (prim.wt * n0 + core.wt + grip.wt * 0.5 + (P.reinf.wt * F.reinfN * 0.6 if P.has("reinf") else 0.0)) / (n0 + 1.5)
	var flex: float = prim.flex * 0.5 + core.flex * 0.3 + grip.flex * 0.2
	var cond: float = core.cond * 0.5 + prim.cond * 0.3 + (P.gem.cond if P.has("gem") else grip.cond) * 0.2
	var pur: float = (prim.pur * 2.0 + core.pur + grip.pur) / 4.0
	var dur: float = prim.dur * 0.5 + core.dur * 0.2 + grip.dur * 0.1 + rw * 0.35 + pur * 0.1
	var rr: float = prim.rar * 0.55 + core.rar * 0.25 + grip.rar * 0.08 + (P.gem.rar * 0.08 if P.has("gem") else 0.0) + (P.reinf.rar * 0.04 if P.has("reinf") else 0.0)
	var sk := smith(g)
	var q := _q(F, pur, sk, stab)
	var rar := roundi(rr + (0.6 if q > 0.88 else (0.3 if q > 0.75 else 0.0)))
	rar = clampi(rar, 0, mini(7, maxi(prim.rar, core.rar) + 1))
	var lvA: float = (float(craft(g).MATI[F.sel[SL[0][0]]].lv) + float(craft(g).MATI[F.sel.core].lv)) / 2.0
	var magic_mul: float = (0.6 + cond / 120.0) if B.get("magic", false) else 1.0
	var phys_mul: float = 1.0 if B.get("magic", false) else (1.0 + hard / 260.0) * ((0.8 + flex / 250.0) if B.get("limbs", false) else (1.0 + (wt - 40.0) / 450.0))
	var dmg := float(DB.PATS[B.pat].dmg) * 1.05 * float(B.dmg) * (1.0 + lvA * 0.025) * (1.0 + rar * 0.35) * (0.75 + q * 0.5) * magic_mul * phys_mul
	var spd := clampf((float(B.spd) - 1.0) + (45.0 - wt) / 260.0 + flex / 1200.0, -0.4, 0.5)
	var crit: float = min(0.25, [0.0, 0.02, 0.05][int(F.fin.polish)] + hard / 2500.0 + q * 0.03)
	var dmax := 60.0 + dur * 3.0 * (0.7 + q * 0.6)
	out.cost = cost(g, F, rar)
	out.merge({"el": el, "clash": clash, "stab": stab, "hard": roundi(hard), "wt": roundi(wt), "flex": roundi(flex), "cond": cond, "pur": roundi(pur), "dur": roundi(dur),
		"durMax": dmax, "rar": rar, "q": q, "grade": grade(q), "dmg": dmg, "spd": spd, "crit": crit, "pat": B.pat, "lvA": lvA, "pr": prim, "P": P}, true)
	_post(g, out, F)
	if clash: out.why.append("Warning: %s and %s fight each other. The weapon will be unstable." % [gem_el, el0])
	if stab < 20: out.ok = false; out.why.append("Too unstable to hold together. Choose calmer materials, or prepare them better.")
	return out


static func _eval_arm(g, F: Dictionary, out: Dictionary, P: Dictionary, gem_el: String) -> Dictionary:
	var B: Dictionary = out.B; var SL: Array = out.SL
	var sh: Dictionary = P[SL[0][0]]; var li: Dictionary = P[SL[1][0]]; var bi: Dictionary = P[SL[2][0]]
	var rf = P.get("reinf", P.get("rim"))
	var el0: String = sh.el
	var el: String = gem_el if gem_el != "" else el0
	var clash: bool = gem_el != "" and el0 != "" and CLASH.get(gem_el, "") == el0
	var stab := roundf(min(sh.stab, li.stab, bi.stab, rf.stab if rf else 100, P.gem.stab if P.has("gem") else 100) * 0.6 + (sh.stab + li.stab + bi.stab) / 3.0 * 0.4 - ((15 if "rune" in specs(g) else 30) if clash else 0))
	var rw: float = P.reinf.reinf * min(2, F.reinfN) / 2.0 if P.has("reinf") else 0.0
	var n0: float = SL[0][2]
	var hard: float = sh.hard * 0.7 + (rf.hard if rf else sh.hard) * 0.2 + rw * 0.1
	var wt: float = (sh.wt * n0 + li.wt * 0.5 + bi.wt * 0.5 + (rf.wt * 0.5 if rf else 0.0)) / (n0 + 1.5)
	var flex: float = sh.flex * 0.5 + li.flex * 0.3 + bi.flex * 0.2
	var cond: float = li.cond * 0.4 + sh.cond * 0.3 + (P.gem.cond if P.has("gem") else bi.cond) * 0.3
	var pur: float = (sh.pur * 2.0 + li.pur + bi.pur) / 4.0
	var dur: float = sh.dur * 0.45 + bi.dur * 0.2 + li.dur * 0.1 + rw * 0.35 + pur * 0.1
	var rr: float = sh.rar * 0.6 + li.rar * 0.15 + bi.rar * 0.1 + (P.gem.rar * 0.1 if P.has("gem") else 0.0) + (rf.rar * 0.05 if rf else 0.0)
	var q := _q(F, pur, smith(g), stab)
	var rar := clampi(roundi(rr + (0.6 if q > 0.88 else (0.3 if q > 0.75 else 0.0))), 0, mini(7, maxi(sh.rar, li.rar) + 1))
	var lvA: float = float(craft(g).MATI[F.sel[SL[0][0]]].lv)
	var PC: Dictionary = {"helm": {"def": 6.5, "hp": 6}, "chest": {"def": 13, "hp": 14}, "legs": {"def": 9, "hp": 9}, "boots": {"def": 4, "hp": 4}, "shield": {"def": 7, "hp": 5}}[B.arm]
	var CL: Dictionary = {"L": {"def": 0.55, "hp": 0.85, "spd": 0.05}, "M": {"def": 0.85, "hp": 1.0, "spd": 0.0}, "H": {"def": 1.25, "hp": 1.15, "spd": -0.035}, "S": {"def": 0.6, "hp": 0.6, "spd": 0.0}, "T": {"def": 1.3, "hp": 1.2, "spd": -0.05}}[B.cls]
	var mult: float = float(B.get("mult", 1.0)) * (1.0 + lvA * 0.025) * (1.0 + rar * 0.35) * (0.75 + q * 0.5)
	var s := {"def": PC.def * CL.def * (hard * 0.8 + dur * 0.2) / 52.0 * mult, "hp": PC.hp * CL.hp * (sh.dur * 0.6 + li.dur * 0.4) / 60.0 * mult}
	var spd: float = CL.spd * (1.8 if B.arm == "boots" else 1.0) - (wt - 35.0) / 1100.0 * (1.4 if B.cls in ["H", "T"] else 0.8)
	if B.arm == "boots" and B.cls == "L": spd += 0.04
	if absf(spd) > 0.005: s.spd = clampf(spd, -0.12, 0.22)
	if B.cls == "L" and sh.cat in ["leather", "monster"]: s.crit = 0.02
	if li.cat in ["organic", "cloth"] and li.cond >= 45: s.regen = li.cond / 100.0 * 0.8
	if sh.cat == "monster" or sh.line == "thorn": s.thorns = 3.0 + rar * 1.5
	if sh.cat == "precious": s.luck = 0.06 + rar * 0.02; s.gold = 0.04
	if el != "":
		var k: float = min(1.4, cond / 70.0) * (1.0 if gem_el != "" else 0.6)
		var EB: Array = {"fire": ["area", 0.05], "frost": ["def", 0.0], "shock": ["cdr", 0.05], "poison": ["thorns", 5.0], "holy": ["regen", 1.0], "void": ["ls", 0.012]}.get(el, [])
		if not EB.is_empty():
			if EB[0] == "def": s.def *= 1.0 + 0.12 * k
			else: s[EB[0]] = float(s.get(EB[0], 0.0)) + EB[1] * k
	out.cost = cost(g, F, rar)
	out.merge({"el": el, "clash": clash, "stab": stab, "hard": roundi(hard), "wt": roundi(wt), "flex": roundi(flex), "cond": roundi(cond), "pur": roundi(pur), "dur": roundi(dur),
		"durMax": (60.0 + dur * 3.0 * (0.7 + q * 0.6)) * (1.2 if B.arm == "shield" else 1.0), "rar": rar, "q": q, "grade": grade(q), "s": s, "lvA": lvA, "pr": sh, "P": P}, true)
	_post(g, out, F)
	if clash: out.why.append("Warning: %s and %s fight each other. The armor will be unstable." % [gem_el, el0])
	if stab < 20: out.ok = false; out.why.append("Too unstable to hold together. Choose calmer materials, or prepare them better.")
	return out


static func cost(g, F: Dictionary, rar: int) -> int:
	var n := 0
	for k in F.prep:
		if F.prep[k] != "": n += 1
	return roundi((25 + rar * 40 + [0, 40, 120][int(F.fin.deco)] + [0, 15, 60][int(F.fin.polish)] + n * 12) * Skills.cha_f(g))


static func def_name(g, F: Dictionary, E: Dictionary) -> String:
	var B := bp(F.bp)
	var prim: String = F.sel.get(E.SL[0][0], "") if E.has("SL") else ""
	var w := ""
	if prim != "":
		var re := RegEx.new(); re.compile(" (Ore|Log|Chunk|Shard|Slab|Bough|Branch|Ingot|Flake|Edge|Rib|Spine|Hide|Pelt)$")
		w = re.sub(str(craft(g).MATI[prim].n), "")
	if (w + " " + B.n).length() > 24: w = w.split(" ")[0]
	if (w + " " + B.n).length() > 24: w = ""
	return (w + " " + B.n).strip_edges()


## forge it: the item is made first, and only then are the materials used up (rfgForge, rfgMakeItem)
static func make(g, F: Dictionary) -> Dictionary:
	var E := eval(g, F)
	var p = g.player
	if E.is_empty() or not E.ok: return {"why": E.why[0] if not E.is_empty() and not E.why.is_empty() else "Not ready."}
	if not sim and p.coins < E.cost: return {"why": "Not enough coins."}
	if not sim and p.bag.size() >= p.BAGMAX: return {"why": "Your pack is full."}
	var B: Dictionary = E.B
	var nm: String = (F.name.strip_edges() if F.name.strip_edges() != "" else def_name(g, F, E)).substr(0, 24)
	var fg := {"bp": B.id, "q": snappedf(E.q, 0.01), "grade": E.grade, "props": {"hard": E.hard, "wt": E.wt, "flex": E.flex, "cond": E.cond, "stab": E.stab, "pur": E.pur}, "mats": E.mats,
		"wear": 0.7 if E.spec == "armor" else 1.0, "polish": int(F.fin.polish), "deco": int(F.fin.deco), "wrap": int(F.fin.wrap), "el": E.el, "syn": E.syn.duplicate(), "spc": E.spec, "site": E.get("site", "")}
	# the colours of what it's made of, for its model (Part 53: rfgModel's part colours)
	var col := {}
	for k in F.sel:
		var mid: String = str(F.sel[k])
		if mid == "" or not craft(g).MATI.has(mid): continue
		var mc = craft(g).MATI[mid].get("c", "#c8c4bc")
		if mc is Array: mc = mc[mini(int(craft(g).MATI[mid].get("t", 0)), mc.size() - 1)]
		var role := "grip" if k == "grip" else ("trim" if k in ["core", "rim", "bind", "lining"] else "blade")
		if not col.has(role): col[role] = str(mc)
	fg.col = col
	var it: Dictionary
	if B.has("arm"):
		var base: String = "f%s_%s" % [B.arm, B.cls]
		it = {"cat": "arm", "bases": [base], "s": E.s.duplicate(), "rar": E.rar, "name": nm, "crafted": true, "dur": float(E.durMax), "durMax": E.durMax, "forged": fg, "mod": ""}
	else:
		var P: Dictionary = DB.PATS[E.pat]
		it = {"cat": "atk", "pat": E.pat, "elems": ["fire", "frost"] if E.get("dual", false) else ([E.el] if E.el != "" else []), "traits": [], "dmg": float(E.dmg), "cd": P.cd, "crit": P.get("crit", 0.0), "rar": E.rar, "name": nm, "crafted": true,
			"ench": [], "sock": [], "mod": "", "cs": {"spd": E.spd, "crit": E.crit, "critd": 0.0, "size": 0.1 if B.get("two", false) else 0.0, "ls": E.ls}, "two": B.get("two", false),
			"dur": float(E.durMax), "durMax": E.durMax, "forged": fg}
		if B.get("wand", false): it.wand = true; it.wid = str(Time.get_ticks_usec())
		var fx: Array = []
		for k in E.P:
			var pp: Dictionary = E.P[k]
			for f in pp.get("fx", []):
				if fx.size() < (2 if E.rar >= 4 else 1) and not f in fx and DB.FXD.has(f): fx.append(f)
		it.ench = fx
		for md in E.P.core.get("mods", []):
			if md in ["pierce", "multi", "big", "swift"] and it.traits.size() < 1 and DB.IT.TR.has(md): it.traits.append(md)
	if sim: return {"it": it, "E": E}
	for id in E.mats:
		p.mats[id] = int(p.mats[id]) - int(E.mats[id])
		if p.mats[id] <= 0: p.mats.erase(id)
	if not F.gem.is_empty() and F.gem.t == "item" and F.gem.i < p.bag.size(): p.bag.remove_at(F.gem.i)
	p.coins -= E.cost
	p.bag.append(it)
	stat(g, "made", 1)
	# the journal of designs, and Smithing grows with every forging (rfgFinish, rfgXP)
	if not g.prog.has("forgeJ"): g.prog.forgeJ = {}
	var key: String = B.id + ":" + "+".join(F.sel.values())
	if E.get("site", "") != "": key += "@" + E.site
	if not g.prog.forgeJ.has(key):
		it.forged.first = true
		g.prog.forgeJ[key] = {"n": it.name, "bp": B.id, "mats": F.sel.duplicate(), "grade": E.grade, "rar": E.rar, "d": Time.get_unix_time_from_system(), "site": E.get("site", "")}
	# new synergies are discoveries
	if not g.prog.has("forgeSyn"): g.prog.forgeSyn = {}
	var found: Array = []
	for y in E.syn:
		if not g.prog.forgeSyn.has(y):
			g.prog.forgeSyn[y] = Time.get_unix_time_from_system()
			for Y in SYN:
				if Y[0] == y: found.append(Y[1])
	if not found.is_empty(): g.say("New discovery: %s!" % ", ".join(found), Color("#ffd860"))
	xp(g, 10 + E.rar * 8)
	return {"it": it, "E": E}


## Smithing grows as you forge and repair (rfgXP)
static func xp(g, n: int) -> int:
	if g.get("spec") != null: g.spec.on_forge(n)   # the Master Artificer
	var x := int(g.prog.get("forgeXP", 0)) + n
	var L := smith(g); var up := 0
	while x >= 25 + L * 6:
		x -= 25 + L * 6; L += 1; up += 1
	g.prog.forgeXP = x
	if up > 0:
		if not g.prog.has("lv"): g.prog.lv = {"L": 1, "a": {}}
		g.prog.lv.a.smith = int(g.prog.lv.a.get("smith", 0)) + up
		g.say("Smithing %d: your forging is getting better." % smith(g), Color("#d8a870"))
	return up


# ---------------------------------------------------------------- wear and repair

## everything you carry that was forged
static func all_items(p) -> Array:
	var L: Array = []
	for it in p.bag + p.hot + [p.lhand] + p.sack.map(func(c): return c.it):
		if it is Dictionary and not L.has(it): L.append(it)
	return L


static func broke(g, it: Dictionary) -> void:
	if it.get("broke", false): return
	it.broke = true
	g.say("Your %s broke! Half strength until a repair at the forge." % DB.full_name(it), Color("#ff9a5a"))   # (a sword or leggings: right for both)
	Sfx.play("hit", -4.0, 0.6)
	g.player.recompute()


## a forged weapon wears a little with every strike; broken, it hits for half
static func weapon_hit(g, w: Dictionary, d: float) -> float:
	if not w.has("forged") or not w.has("durMax"): return d
	if float(w.dur) <= 0.0: return d * 0.5
	w.dur = max(0.0, float(w.dur) - 0.25 * float(w.forged.get("wear", 1.0)))
	if w.dur <= 0.0: broke(g, w)
	return d


## forged armor wears as you are hurt
static func armor_hurt(g, lost: float) -> void:
	for it in g.player.gear_list():
		if it.has("forged") and it.has("durMax") and float(it.dur) > 0.0:
			it.dur = max(0.0, float(it.dur) - lost * 0.06 * float(it.forged.get("wear", 1.0)))
			if it.dur <= 0.0: broke(g, it)


static func repair_cost(g, it: Dictionary) -> Dictionary:
	var f: float = max(0.0, 1.0 - float(it.dur) / float(it.durMax))
	if f <= 0.0: return {}
	var mats: Dictionary = it.forged.get("mats", {})
	var main := ""
	for id in mats:
		if craft(g).MATI.has(id) and (main == "" or int(mats[id]) > int(mats[main])): main = id
	var mp := prop(g, main) if main != "" else {}
	var n := maxi(1, ceili(f * 2.0))
	var opts: Array = []
	if not mp.is_empty():
		for id in g.player.mats:
			if craft(g).MATI.has(id) and owned(g, id) >= n and prop(g, id).cat == mp.cat and int(craft(g).MATI[id].rar) >= int(craft(g).MATI[main].rar): opts.append(id)
		opts.sort_custom(func(a, b): return a == main or (b != main and int(craft(g).MATI[a].rar) < int(craft(g).MATI[b].rar)))
	return {"f": f, "n": n, "main": main, "opts": opts, "coins": roundi((10 + int(it.rar) * 25) * f * Skills.cha_f(g))}


static func repair(g, it: Dictionary) -> String:
	var C := repair_cost(g, it)
	if C.is_empty(): return "It's in perfect condition."
	if C.opts.is_empty(): return "You need %d %s or something like it." % [C.n, craft(g).MATI[C.main].n if C.main != "" else "matching material"]
	if g.player.coins < C.coins: return "Not enough coins."
	var m: String = C.opts[0]
	g.player.mats[m] = int(g.player.mats[m]) - int(C.n)
	if g.player.mats[m] <= 0: g.player.mats.erase(m)
	g.player.coins -= C.coins
	it.dur = float(it.durMax); it.erase("broke")
	xp(g, 2 + int(it.rar)); stat(g, "rep", 1)
	g.player.recompute()
	Sfx.play("hit", -8.0, 1.2)
	return "%s is as good as new." % DB.full_name(it)


# ---------------------------------------------------------------- the apprenticeship, the shops

static func lesson_done(g, i: int) -> bool:
	var S: Dictionary = g.prog.get("forgeStats", {})
	var J: Array = g.prog.get("forgeJ", {}).values()
	match i:
		0: return float(S.get("open", 0)) >= 1
		1: return g.prog.get("forgeSeen", {}).size() >= 8
		2: return float(S.get("mini", 0)) >= 0.55
		3: return J.any(func(e): return not bp(e.bp).has("arm"))
		4: return J.any(func(e): return bp(e.bp).has("arm"))
		5: return float(S.get("rep", 0)) >= 1
		6: return g.prog.get("forgeSyn", {}).size() >= 1
		7: return J.any(func(e): return str(e.get("site", "")) != "")
		8: return J.any(func(e): return e.grade in ["Superb", "Masterwork"])
	return false


## the lesson you're on (the first not yet shown to Brandt), or -1 when you've learned everything
static func lesson_cur(g) -> int:
	var C: Dictionary = g.prog.get("forgeL", {})
	for i in LESSONS.size():
		if not C.has(str(i)): return i
	return -1


static func lesson_claim(g, i: int) -> String:
	if i != lesson_cur(g) or not lesson_done(g, i): return ""
	if not g.prog.has("forgeL"): g.prog.forgeL = {}
	g.prog.forgeL[str(i)] = Time.get_unix_time_from_system()
	var L: Array = LESSONS[i]
	if int(L[5]) > 0: g.player.coins += int(L[5])
	if L[6] != "" and craft(g).MATI.has(L[6]): craft(g).add_mat(L[6], int(L[7]))
	xp(g, int(L[4]))
	return "Brandt: \"%s\"" % L[3]


## a value from data/start.json (what a new character starts with, and the smiths' early stock)
static func start_str(k: String) -> Variant:
	var f := FileAccess.open("res://data/start.json", FileAccess.READ)
	var d = JSON.parse_string(f.get_as_text()) if f != null else null
	return d.get(k, "") if d is Dictionary else ""


static func start_num(k: String, def: float) -> float:
	var v = start_str(k)
	return float(v) if (v is float or v is int) else def


## a day's stock of forged goods at the Weaponsmith or the Armorer: six pieces, better as your Smithing grows. One of every
## kind before a second of any (blade, dagger, spear, hammer, bow, staff; head, chest, legs, boots, shield): whoever starts as
## an archer finds a bow, whatever the day (three spears and three swords were all there was)
static func shop_stock(g, shop: String) -> Array:
	if not g.prog.has("forgeShop"): g.prog.forgeShop = {}
	var tier := clampi(floori(craft(g).smith_level() / 8.0), 0, 4)
	var day := int(Time.get_unix_time_from_system() / 86400.0)
	# made from the materials of lands near your level (a new character was offered a divine-marble blade that one-shot
	# every floor-1 to 5 foe): material lv up to your level + data/start.json shop_lv_pad
	var lv_cap: int = floori((int(Skills.sk(g).get("L", 1)) + int(start_num("shop_lv_pad", 99.0))) / 5.0) * 5   # (in steps of 5: not a new stock every level)
	var key := "%s:%d:%d:%d" % [shop, day, tier, lv_cap]
	var C: Dictionary = g.prog.forgeShop.get(shop, {})
	if C.get("k", "") == key: return C.L
	var rng := RandomNumberGenerator.new(); rng.seed = hash(key)
	var bps: Array = BP.filter(func(b): return not b.has("spec") and not b.has("leg") and (b.has("arm") if shop == "armorer" else not b.has("arm")) and int(b.req) <= 6 + tier * 4)
	var ids: Array = craft(g).MATI.keys()
	var L: Array = []; var kinds := []
	sim = true
	var site_keep: String = g.forge_ui.F.get("site", "") if g.forge_ui else ""
	if g.forge_ui: g.forge_ui.F.site = ""
	var t := 0
	while L.size() < 6 and t < 80:
		t += 1
		var pool: Array = bps.filter(func(b): return t > 60 or not b.get("arm", b.get("pat")) in kinds)   # (a kind these materials can't make is passed over in the end)
		if pool.is_empty(): pool = bps
		var B: Dictionary = pool[rng.randi() % pool.size()]
		var sel := {}; var ok := true
		for S in slots(B):
			var c: Array = ids.filter(func(id):
				var P := prop(g, id)
				if not P.cat in S[1] or craft(g).MATI[id].get("role", "") == "wand" or int(craft(g).MATI[id].get("t", 0)) > tier: return false
				if int(craft(g).MATI[id].get("lv", 0)) > lv_cap: return false
				for a in S[3]:
					if int(P[a]) < int(S[3][a]): return false
				return true)
			if c.is_empty(): ok = false; break
			sel[S[0]] = c[rng.randi() % c.size()]
		if not ok: continue
		var F := new_state(); F.bp = B.id; F.sel = sel; F.construct = {"q": 0.5 + rng.randf() * 0.35}
		F.fin = {"polish": 1 if rng.randf() < 0.5 else 2, "deco": 1 if rng.randf() < 0.2 else 0, "wrap": rng.randi() % 6}
		var r := make(g, F)
		if not r.has("it"): continue
		var E: Dictionary = r.E
		L.append({"it": r.it, "p": roundi((120.0 * pow(E.rar + 1, 1.7) + float(E.lvA) * 25.0) * (0.8 + E.q * 0.6) / 10.0) * 10, "sold": false})
		kinds.append(B.get("arm", B.get("pat")))
	sim = false
	if g.forge_ui: g.forge_ui.F.site = site_keep
	g.prog.forgeShop[shop] = {"k": key, "L": L}
	return L


static func shop_repair_cost(g, it: Dictionary) -> int:
	var C := repair_cost(g, it)
	return roundi(float(C.get("coins", 0)) * 2.5 + 20)
