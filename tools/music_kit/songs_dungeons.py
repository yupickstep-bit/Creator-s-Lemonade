"""Dungeon and cave songs for the new soundtrack (batch "dungeons"): curious caves, adventurous Depths floors,
heroic deep floors and the hushed calm before a boss. Data only, read by compose.py through songs.py."""

SONGS = [
	# ---------------------------------------------------------------- caves
	{
		"id": "dn_cave_crystal_glimmer", "mood": ["cave", "hollow"], "key": "E", "mode": "lydian", "tempo": 84, "meter": 4,
		"seed": 4011,
		"inst": {"lead": ["vibes", 96, 70, 70], "flute": ["flute", 88, 50, 70], "harp": ["harp", 82, 90, 75],
				 "pad": ["pad_halo", 72, 64, 85], "bass": ["contrabass", 90, 60, 40]},
		"sections": {
			"intro": {"bars": 4, "prog": [0, 1, 0, 1], "parts": {"pad": ("comp", "pad", 60), "bass": ("bass", "pedal", 64)}},
			"A": {"bars": 8, "prog": [0, 1, 4, 0, 5, 1, 3, 4], "rests": 0.25, "parts": {
				"lead": ("mel", 1, 84, "A"), "harp": ("comp", "harp", 58), "pad": ("comp", "pad", 52),
				"bass": ("bass", "long", 72), "perc": ("drums", "light", 62)}},
			"B": {"bars": 8, "prog": [5, 3, 0, 4, 5, 1, 3, 4], "rests": 0.2, "parts": {
				"flute": ("mel", 2, 80, "B"), "harp": ("comp", "arp", 54), "pad": ("comp", "pad", 56),
				"bass": ("bass", "root5", 70)}},
			"A2": {"bars": 8, "prog": [0, 1, 4, 0, 5, 1, 3, 4], "shift": 2, "rests": 0.2, "parts": {
				"lead": ("mel", 1, 88, "A"), "flute": ("mel", 2, 64, "A"), "harp": ("comp", "harp", 60),
				"pad": ("comp", "pad", 54), "bass": ("bass", "long", 74), "perc": ("drums", "light", 66)}},
			"outro": {"bars": 4, "prog": [0, 1, 0, 0], "parts": {"harp": ("comp", "bells", 52), "pad": ("comp", "pad", 50),
				"bass": ("bass", "pedal", 60)}},
		},
		"form": ["intro", "A", "B", "A", "B", "A2", "outro"],
		"end": {"harp": 1}, "room": 70,
	},
	{
		"id": "dn_cave_echoing_grotto", "mood": ["cave", "hollow"], "key": "A", "mode": "dorian", "tempo": 108, "meter": 3,
		"seed": 4027,
		"inst": {"lead": ["marimba", 98, 60, 55], "ocarina": ["ocarina", 90, 76, 65], "kalimba": ["kalimba", 80, 40, 60],
				 "pad": ["pad_warm", 70, 64, 80], "bass": ["bass_nylon", 94, 64, 30]},
		"sections": {
			"intro": {"bars": 4, "prog": [0, 3, 0, 3], "parts": {"kalimba": ("comp", "arp", 64), "bass": ("bass", "waltz", 70)}},
			"A": {"bars": 8, "prog": [0, 3, 0, 4, 0, 3, 6, 0], "parts": {
				"lead": ("mel", 1, 86, "A"), "kalimba": ("comp", "waltz", 58), "pad": ("comp", "pad", 50),
				"bass": ("bass", "waltz", 80), "perc": ("drums", "waltz", 66)}},
			"B": {"bars": 8, "prog": [2, 6, 3, 0, 2, 6, 3, 4], "rests": 0.15, "parts": {
				"ocarina": ("mel", 1, 84, "B"), "kalimba": ("comp", "arp", 56), "pad": ("comp", "pad", 52),
				"bass": ("bass", "long", 76), "perc": ("drums", "light", 60)}},
			"A2": {"bars": 8, "prog": [0, 3, 0, 4, 0, 3, 6, 0], "shift": 2, "parts": {
				"lead": ("mel", 1, 90, "A"), "ocarina": ("mel", 2, 62, "A"), "kalimba": ("comp", "waltz", 60),
				"pad": ("comp", "pad", 52), "bass": ("bass", "waltz", 82), "perc": ("drums", "waltz", 70)}},
		},
		"form": ["intro", "A", "B", "A", "B", "A", "B", "A2", "A2"],
		"end": {"kalimba": 1, "pad": 0}, "room": 65,
	},
	# ---------------------------------------------------------------- Depths, first floors
	{
		"id": "dn_dun1_lantern_steps", "mood": ["dun1"], "key": "G", "mode": "dorian", "tempo": 118, "meter": 4,
		"seed": 4103,
		"inst": {"lead": ["clarinet", 96, 70, 45], "horn": ["horn", 88, 50, 55], "pizz": ["pizz", 92, 40, 45],
				 "cello": ["cello", 86, 80, 45], "bass": ["contrabass", 96, 64, 30]},
		"sections": {
			"intro": {"bars": 4, "prog": [0, 3, 0, 3], "parts": {"pizz": ("comp", "pulse", 70), "bass": ("bass", "root5", 72),
				"perc": ("drums", "sparse", 70)}},
			"A": {"bars": 8, "prog": [0, 2, 3, 0, 0, 2, 6, 4], "parts": {
				"lead": ("mel", 1, 88, "A"), "pizz": ("comp", "pulse", 66), "cello": ("comp", "drone", 58, 0),
				"bass": ("bass", "root5", 82), "perc": ("drums", "light", 70)}},
			"B": {"bars": 8, "prog": [3, 0, 6, 0, 3, 0, 4, 4], "parts": {
				"horn": ("mel", 1, 86, "B"), "pizz": ("comp", "arp", 62), "cello": ("comp", "pad", 56, -1),
				"bass": ("bass", "walk", 80), "perc": ("drums", "folk", 66)}},
			"A2": {"bars": 8, "prog": [0, 2, 3, 0, 0, 2, 6, 4], "shift": 2, "parts": {
				"lead": ("mel", 1, 92, "A"), "horn": ("mel", 0, 66, "A"), "pizz": ("comp", "pulse", 68),
				"cello": ("comp", "drone", 60, 0), "bass": ("bass", "root5", 84), "perc": ("drums", "folk", 72)}},
		},
		"form": ["intro", "A", "B", "A", "B", "A2", "A2"],
		"end": {"pizz": 0, "cello": -1}, "room": 45,
	},
	{
		"id": "dn_dun1_into_the_depths", "mood": ["dun1"], "key": "F", "mode": "mixolydian", "tempo": 100, "meter": 3,
		"seed": 4131,
		"inst": {"lead": ["bassoon", 98, 56, 45], "flute": ["flute", 88, 76, 55], "pizz": ["pizz", 92, 34, 45],
				 "viola": ["viola", 80, 94, 50], "bass": ["cello", 94, 64, 35]},
		"sections": {
			"intro": {"bars": 4, "prog": [0, 6, 3, 0], "parts": {"pizz": ("comp", "waltz", 66), "bass": ("bass", "waltz", 76)}},
			"A": {"bars": 8, "prog": [0, 6, 3, 0, 0, 6, 3, 4], "parts": {
				"lead": ("mel", 0, 90, "A"), "pizz": ("comp", "waltz", 64), "bass": ("bass", "waltz", 84),
				"perc": ("drums", "waltz", 64)}},
			"B": {"bars": 8, "prog": [3, 0, 3, 4, 5, 3, 6, 4], "parts": {
				"flute": ("mel", 2, 84, "B"), "pizz": ("comp", "arp", 58), "viola": ("comp", "pad", 54),
				"bass": ("bass", "long", 80), "perc": ("drums", "light", 62)}},
			"A2": {"bars": 8, "prog": [0, 6, 3, 0, 0, 6, 3, 4], "parts": {
				"lead": ("mel", 0, 88, "A"), "flute": ("mel", 1, 64, "A"), "pizz": ("comp", "waltz", 66),
				"viola": ("comp", "pad", 50), "bass": ("bass", "waltz", 86), "perc": ("drums", "waltz", 68)}},
			"outro": {"bars": 4, "prog": [0, 6, 0, 0], "parts": {"pizz": ("comp", "waltz", 58), "bass": ("bass", "waltz", 70)}},
		},
		"form": ["intro", "A", "B", "A", "B", "A2", "B", "A2", "outro"],
		"end": {"pizz": 0, "viola": 0}, "room": 50,
	},
	# ---------------------------------------------------------------- Depths, deeper floors
	{
		"id": "dn_dun2_whispering_halls", "mood": ["dun2"], "key": "D", "mode": "minor", "tempo": 76, "meter": 4,
		"seed": 4207,
		"inst": {"lead": ["oboe", 94, 60, 65], "horn": ["horn", 90, 74, 70], "choir": ["choir", 74, 64, 85],
				 "harp": ["harp", 76, 36, 70], "bass": ["contrabass", 92, 64, 40]},
		"sections": {
			"intro": {"bars": 4, "prog": [0, 5, 0, 5], "parts": {"choir": ("comp", "pad", 56), "bass": ("bass", "pedal", 64),
				"perc": ("drums", "heart", 58)}},
			"A": {"bars": 8, "prog": [0, 5, 6, 2, 0, 5, 3, 4], "rests": 0.3, "parts": {
				"lead": ("mel", 1, 84, "A"), "choir": ("comp", "pad", 52), "harp": ("comp", "harp", 52),
				"bass": ("bass", "long", 74), "perc": ("drums", "heart", 62)}},
			"B": {"bars": 8, "prog": [2, 6, 0, 4, 2, 6, 3, 4], "rests": 0.15, "legato": 1.0, "parts": {
				"horn": ("mel", 1, 86, "B"), "choir": ("comp", "pad", 56), "harp": ("comp", "arp", 50),
				"bass": ("bass", "long", 76), "perc": ("drums", "sparse", 64)}},
			"A2": {"bars": 8, "prog": [0, 5, 6, 2, 0, 5, 3, 4], "rests": 0.2, "parts": {
				"lead": ("mel", 1, 86, "A"), "horn": ("mel", 0, 62, "B"), "choir": ("comp", "pad", 54),
				"harp": ("comp", "harp", 54), "bass": ("bass", "long", 76), "perc": ("drums", "heart", 64)}},
		},
		"form": ["intro", "A", "B", "A2", "B"],
		"end": {"choir": 0, "harp": 0}, "room": 75,
	},
	{
		"id": "dn_dun2_sunken_library", "mood": ["dun2"], "key": "B", "mode": "minor", "tempo": 96, "meter": 3,
		"seed": 4233,
		"inst": {"lead": ["celesta", 94, 70, 70], "viola": ["viola", 90, 50, 60], "harp": ["harp", 78, 90, 70],
				 "pad": ["slow_strings", 72, 64, 75], "bass": ["cello", 90, 60, 40]},
		"sections": {
			"intro": {"bars": 4, "prog": [0, 3, 4, 0], "parts": {"harp": ("comp", "harp", 62), "bass": ("bass", "pedal", 66)}},
			"A": {"bars": 8, "prog": [0, 3, 4, 0, 5, 3, 4, 0], "rests": 0.2, "parts": {
				"lead": ("mel", 1, 86, "A"), "harp": ("comp", "waltz", 56), "pad": ("comp", "pad", 50),
				"bass": ("bass", "waltz", 78), "perc": ("drums", "sparse", 60)}},
			"B": {"bars": 8, "prog": [2, 6, 5, 3, 2, 6, 3, 4], "parts": {
				"viola": ("mel", 1, 86, "B"), "harp": ("comp", "harp", 54), "pad": ("comp", "pad", 52),
				"bass": ("bass", "long", 76)}},
			"A2": {"bars": 8, "prog": [0, 3, 4, 0, 5, 3, 4, 0], "rests": 0.15, "parts": {
				"lead": ("mel", 1, 88, "A"), "viola": ("mel", 0, 62, "A"), "harp": ("comp", "waltz", 58),
				"pad": ("comp", "pad", 52), "bass": ("bass", "waltz", 80), "perc": ("drums", "sparse", 62)}},
			"outro": {"bars": 4, "prog": [5, 3, 4, 0], "parts": {"harp": ("comp", "bells", 52), "pad": ("comp", "pad", 48),
				"bass": ("bass", "long", 66)}},
		},
		"form": ["intro", "A", "B", "A", "B", "A2", "B", "A2", "outro"],
		"end": {"harp": 0, "pad": 0}, "room": 70,
	},
	# ---------------------------------------------------------------- Depths, deepest floors
	{
		"id": "dn_dun3_iron_descent", "mood": ["dun3"], "key": "E", "mode": "minor", "tempo": 144, "meter": 4,
		"seed": 4307,
		"inst": {"lead": ["horn", 100, 60, 50], "trumpet": ["trumpet", 90, 76, 50], "strings": ["strings", 90, 44, 45],
				 "brass": ["brass", 84, 84, 45], "bass": ["contrabass", 98, 64, 30], "choir": ["choir", 72, 64, 70]},
		"sections": {
			"intro": {"bars": 4, "prog": [0, 0, 5, 6], "parts": {"strings": ("comp", "ostinato", 76), "bass": ("bass", "drive", 78),
				"perc": ("drums", "battle", 70)}},
			"A": {"bars": 8, "prog": [0, 5, 6, 2, 0, 3, 6, 5], "parts": {
				"lead": ("mel", 1, 92, "A"), "strings": ("comp", "ostinato", 72), "brass": ("comp", "stabs", 70),
				"bass": ("bass", "drive", 84), "perc": ("drums", "battle", 78)}},
			"B": {"bars": 8, "prog": [3, 5, 2, 0, 3, 5, 6, 2], "parts": {
				"trumpet": ("mel", 1, 90, "B"), "strings": ("comp", "ostinato", 70), "choir": ("comp", "pad", 58),
				"bass": ("bass", "drive", 82), "perc": ("drums", "boss", 74)}},
			"C": {"bars": 8, "prog": [5, 6, 2, 5, 3, 6, 0, 5], "parts": {
				"lead": ("mel", 0, 86, "B"), "choir": ("comp", "pad", 62), "strings": ("comp", "pulse", 62),
				"bass": ("bass", "long", 80), "perc": ("drums", "heart", 70)}},
			"A2": {"bars": 8, "prog": [0, 5, 6, 2, 0, 3, 6, 5], "shift": 2, "parts": {
				"lead": ("mel", 1, 96, "A"), "trumpet": ("mel", 1, 70, "A"), "strings": ("comp", "ostinato", 74),
				"brass": ("comp", "stabs", 72), "choir": ("comp", "pad", 56), "bass": ("bass", "drive", 86),
				"perc": ("drums", "battle", 82)}},
		},
		"form": ["intro", "A", "B", "A", "C", "A", "B", "A2", "A2"],
		"end": {"brass": 0, "strings": -1}, "room": 45,
	},
	{
		"id": "dn_dun3_heart_of_the_deep", "mood": ["dun3"], "key": "C", "mode": "harmonic", "tempo": 168, "meter": 3,
		"seed": 4339,
		"inst": {"lead": ["violin", 98, 60, 45], "trumpet": ["trumpet", 92, 80, 50], "cello": ["cello", 90, 40, 40],
				 "brass": ["trombone", 82, 90, 45], "bass": ["contrabass", 96, 64, 30]},
		"sections": {
			"intro": {"bars": 4, "prog": [0, 0, 4, 4], "parts": {"cello": ("comp", "ostinato", 74), "bass": ("bass", "gallop", 74)}},
			"A": {"bars": 16, "prog": [0, 3, 4, 0, 0, 5, 3, 4], "parts": {
				"lead": ("mel", 1, 92, "A"), "cello": ("comp", "ostinato", 70), "brass": ("comp", "stabs", 66),
				"bass": ("bass", "gallop", 82), "perc": ("drums", "gallop", 76)}},
			"B": {"bars": 16, "prog": [5, 3, 0, 4, 5, 3, 0, 4], "parts": {
				"trumpet": ("mel", 1, 90, "B"), "cello": ("comp", "ostinato", 68), "brass": ("comp", "pad", 56),
				"bass": ("bass", "drive", 80), "perc": ("drums", "jig", 74)}},
			"C": {"bars": 16, "prog": [3, 0, 5, 4, 3, 5, 4, 4], "parts": {
				"brass": ("mel", 0, 86, "C"), "cello": ("comp", "pad", 60), "lead": ("comp", "pulse", 56),
				"bass": ("bass", "long", 80), "perc": ("drums", "battle", 70)}},
			"A2": {"bars": 16, "prog": [0, 3, 4, 0, 0, 5, 3, 4], "shift": 1, "parts": {
				"lead": ("mel", 1, 96, "A"), "trumpet": ("mel", 0, 68, "A"), "cello": ("comp", "ostinato", 72),
				"brass": ("comp", "stabs", 70), "bass": ("bass", "gallop", 84), "perc": ("drums", "gallop", 80)}},
		},
		"form": ["intro", "A", "B", "A", "C", "B", "A2"],
		"end": {"brass": 0, "cello": -1}, "room": 40,
	},
	# ---------------------------------------------------------------- the calm before a boss
	{
		"id": "dn_calm_held_breath", "mood": ["calm"], "key": "A", "mode": "minor", "tempo": 68, "meter": 4,
		"seed": 4401,
		"inst": {"lead": ["flute", 90, 60, 75], "glock": ["glock", 70, 84, 80], "pad": ["pad_choir", 74, 64, 85],
				 "cello": ["cello", 84, 40, 60], "bass": ["contrabass", 88, 64, 45]},
		"sections": {
			"intro": {"bars": 4, "prog": [0, 0, 5, 5], "parts": {"pad": ("comp", "pad", 54), "bass": ("bass", "pedal", 60)}},
			"A": {"bars": 8, "prog": [0, 5, 3, 4, 0, 5, 2, 4], "rests": 0.5, "legato": 1.0, "parts": {
				"lead": ("mel", 1, 78, "A"), "pad": ("comp", "pad", 50), "glock": ("comp", "bells", 48),
				"bass": ("bass", "pedal", 64), "perc": ("drums", "heart", 54)}},
			"B": {"bars": 8, "prog": [5, 2, 3, 0, 5, 2, 3, 4], "rests": 0.4, "legato": 1.0, "parts": {
				"cello": ("mel", 0, 80, "B"), "pad": ("comp", "pad", 54), "glock": ("comp", "bells", 46),
				"bass": ("bass", "long", 66), "perc": ("drums", "heart", 58)}},
			"A2": {"bars": 8, "prog": [0, 5, 3, 4, 0, 5, 2, 4], "rests": 0.35, "legato": 1.0, "parts": {
				"lead": ("mel", 1, 84, "A"), "cello": ("comp", "drone", 58, 0), "pad": ("comp", "pad", 56),
				"glock": ("comp", "bells", 50), "bass": ("bass", "long", 70), "perc": ("drums", "heart", 64)}},
		},
		"form": ["intro", "A", "B", "A2"],
		"end": {"pad": 0, "glock": 0}, "room": 80,
	},
	{
		"id": "dn_calm_before_the_gate", "mood": ["calm"], "key": "Bb", "mode": "dorian", "tempo": 72, "meter": 3,
		"seed": 4433,
		"inst": {"lead": ["horn", 90, 60, 70], "harp": ["harp", 74, 84, 70], "pad": ["slow_strings", 76, 64, 80],
				 "timp": ["timpani", 80, 50, 55], "bass": ["contrabass", 86, 64, 45]},
		"sections": {
			"intro": {"bars": 4, "prog": [0, 3, 0, 3], "parts": {"harp": ("comp", "harp", 56), "bass": ("bass", "pedal", 60)}},
			"A": {"bars": 8, "prog": [0, 3, 6, 0, 0, 3, 4, 4], "rests": 0.4, "legato": 1.0, "parts": {
				"lead": ("mel", 0, 80, "A"), "harp": ("comp", "harp", 52), "pad": ("comp", "pad", 48),
				"bass": ("bass", "pedal", 64)}},
			"B": {"bars": 8, "prog": [2, 3, 6, 0, 2, 3, 4, 4], "rests": 0.3, "legato": 1.0, "parts": {
				"lead": ("mel", 1, 82, "B"), "pad": ("comp", "pad", 54), "timp": ("bass", "waltz", 62),
				"bass": ("bass", "long", 68), "perc": ("drums", "sparse", 56)}},
			"rise": {"bars": 8, "prog": [0, 3, 6, 0, 3, 6, 4, 4], "shift": 2, "rests": 0.25, "legato": 1.0, "parts": {
				"lead": ("mel", 0, 88, "A"), "harp": ("comp", "arp", 56), "pad": ("comp", "pad", 58),
				"timp": ("bass", "waltz", 70), "bass": ("bass", "long", 72), "perc": ("drums", "heart", 62)}},
		},
		"form": ["intro", "A", "B", "A", "B", "rise"],
		"end": {"pad": 0, "harp": 0}, "room": 75,
	},
]
