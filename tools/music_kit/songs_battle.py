"""Battle batch: ordinary fights, rushes, wars, dragons, goblins, devils, bosses, the final boss, the colossus and
the leviathan. Heroic and driving, minor keys allowed, never gloomy. Data for compose.py (see songs.py)."""

SONGS = [
	# ---------------------------------------------------------------- fight: folk battle, fiddle and hand drums
	{
		"id": "bt_fight_fiddle_reel", "mood": ["fight"], "key": "E", "mode": "dorian", "tempo": 172, "meter": 3, "seed": 5001,
		"inst": {"lead": ["fiddle", 104, 70, 40], "pipe": ["whistle", 88, 48, 50], "lute": ["lute", 90, 38, 35],
				 "bass": ["bass_nylon", 98, 64, 20], "drone": ["bagpipe", 66, 90, 45]},
		"sections": {
			"intro": {"bars": 4, "prog": [0, 6, 0, 6], "parts": {"drone": ("comp", "drone", 70), "lute": ("comp", "strum", 70),
				"perc": ("drums", "jig", 86)}},
			"A": {"bars": 16, "prog": [0, 6, 0, 4, 0, 6, 3, 0], "parts": {
				"lead": ("mel", 1, 92, "A"), "lute": ("comp", "strum", 68), "bass": ("bass", "root5", 84),
				"perc": ("drums", "jig", 92)}},
			"B": {"bars": 16, "prog": [3, 0, 6, 0, 3, 0, 4, 4], "parts": {
				"pipe": ("mel", 2, 90, "B"), "lute": ("comp", "strum", 64), "drone": ("comp", "drone", 58),
				"bass": ("bass", "walk", 78), "perc": ("drums", "folk", 86)}},
			"A2": {"bars": 16, "prog": [0, 6, 0, 4, 0, 6, 3, 0], "shift": 2, "parts": {
				"lead": ("mel", 1, 96, "A"), "pipe": ("mel", 2, 70, "A"), "lute": ("comp", "strum", 72),
				"bass": ("bass", "root5", 88), "perc": ("drums", "jig", 98)}},
		},
		"form": ["intro", "A", "B", "A", "B", "A2", "A2"],
		"end": {"lute": 0, "drone": 0}, "room": 30,
	},
	# ---------------------------------------------------------------- fight: full orchestra
	{
		"id": "bt_fight_orchestral", "mood": ["fight"], "key": "D", "mode": "minor", "tempo": 152, "meter": 4, "seed": 5002,
		"inst": {"horn": ["horn", 104, 56, 50], "trumpet": ["trumpet", 92, 76, 45], "strings": ["strings", 96, 40, 50],
				 "low": ["cello", 92, 84, 40], "bass": ["contrabass", 98, 64, 30], "flute": ["flute", 94, 92, 55]},
		"sections": {
			"intro": {"bars": 4, "prog": [0, 0, 5, 6], "parts": {"low": ("comp", "ostinato", 88, -1), "bass": ("bass", "drive", 84),
				"perc": ("drums", "battle", 84)}},
			"A": {"bars": 16, "prog": [0, 6, 5, 2, 0, 6, 3, 4], "parts": {
				"horn": ("mel", 1, 94, "A"), "strings": ("comp", "ostinato", 74), "trumpet": ("comp", "stabs", 70),
				"bass": ("bass", "drive", 86), "perc": ("drums", "battle", 90)}},
			"B": {"bars": 8, "prog": [5, 2, 6, 0, 5, 2, 3, 4], "parts": {
				"flute": ("mel", 2, 86, "B"), "strings": ("comp", "pulse", 70), "low": ("comp", "ostinato", 70, -1),
				"bass": ("bass", "long", 76), "perc": ("drums", "gallop", 80)}},
			"A2": {"bars": 16, "prog": [0, 6, 5, 2, 0, 6, 3, 4], "shift": 2, "parts": {
				"horn": ("mel", 1, 98, "A"), "trumpet": ("mel", 2, 74, "A"), "strings": ("comp", "ostinato", 78),
				"low": ("comp", "stabs", 74, -1), "bass": ("bass", "drive", 90), "perc": ("drums", "battle", 96)}},
		},
		"form": ["intro", "A", "B", "A", "B", "A2"],
		"end": {"strings": 0, "horn": 0}, "room": 45,
	},
	# ---------------------------------------------------------------- fight: brass-led march
	{
		"id": "bt_fight_brass_march", "mood": ["fight"], "key": "Bb", "mode": "mixolydian", "tempo": 132, "meter": 4, "seed": 5003,
		"inst": {"trumpet": ["trumpet", 104, 62, 40], "trombone": ["trombone", 94, 44, 40], "horn": ["horn", 88, 84, 50],
				 "tuba": ["tuba", 98, 64, 25], "piccolo": ["piccolo", 92, 96, 50]},
		"sections": {
			"intro": {"bars": 4, "prog": [0, 6, 3, 0], "parts": {"trombone": ("comp", "stabs", 84, -1), "tuba": ("bass", "root5", 86),
				"perc": ("drums", "march", 90)}},
			"A": {"bars": 16, "prog": [0, 6, 3, 0, 0, 6, 4, 0], "parts": {
				"trumpet": ("mel", 1, 94, "A"), "horn": ("comp", "oompah", 72), "tuba": ("bass", "root5", 88),
				"perc": ("drums", "march", 92)}},
			"B": {"bars": 16, "prog": [3, 3, 0, 0, 5, 3, 1, 4], "parts": {
				"piccolo": ("mel", 2, 84, "B"), "trombone": ("comp", "pad", 66, -1), "horn": ("comp", "oompah", 66),
				"tuba": ("bass", "walk", 76), "perc": ("drums", "march", 84)}},
			"A2": {"bars": 16, "prog": [0, 6, 3, 0, 0, 6, 4, 0], "shift": 1, "parts": {
				"trumpet": ("mel", 1, 98, "A"), "piccolo": ("mel", 2, 70, "A"), "trombone": ("comp", "stabs", 78, -1),
				"horn": ("comp", "oompah", 74), "tuba": ("bass", "root5", 92), "perc": ("drums", "march", 98)}},
		},
		"form": ["intro", "A", "B", "A", "B", "A2"],
		"end": {"trombone": -1, "horn": 0}, "room": 35,
	},
	# ---------------------------------------------------------------- fight: choir and strings
	{
		"id": "bt_fight_choir_strings", "mood": ["fight"], "key": "G", "mode": "harmonic", "tempo": 144, "meter": 4, "seed": 5004,
		"inst": {"choir": ["choir", 100, 64, 65], "violins": ["tremolo", 90, 36, 55], "cello": ["cello", 96, 88, 40],
				 "bass": ["contrabass", 96, 64, 30], "oohs": ["voice_oohs", 92, 70, 70]},
		"sections": {
			"intro": {"bars": 4, "prog": [0, 3, 4, 4], "parts": {"cello": ("comp", "ostinato", 86, -1), "bass": ("bass", "long", 80)}},
			"A": {"bars": 16, "prog": [0, 5, 3, 4, 0, 5, 1, 4], "parts": {
				"choir": ("mel", 1, 92, "A"), "violins": ("comp", "pad", 66), "cello": ("comp", "ostinato", 82, -1),
				"bass": ("bass", "drive", 84), "perc": ("drums", "battle", 86)}},
			"B": {"bars": 8, "prog": [5, 3, 0, 4, 5, 3, 1, 4], "parts": {
				"oohs": ("mel", 1, 86, "B"), "violins": ("comp", "arp", 70), "cello": ("comp", "pad", 66, -1),
				"bass": ("bass", "root5", 76), "perc": ("drums", "boss", 76)}},
			"A2": {"bars": 16, "prog": [0, 5, 3, 4, 0, 5, 1, 4], "shift": 3, "parts": {
				"choir": ("mel", 1, 96, "A"), "violins": ("comp", "ostinato", 74), "cello": ("comp", "ostinato", 84, -1),
				"bass": ("bass", "drive", 90), "perc": ("drums", "battle", 94)}},
		},
		"form": ["intro", "A", "B", "A", "B", "A2"],
		"end": {"choir": 0, "violins": 0}, "room": 60,
	},
	# ---------------------------------------------------------------- rush: wave after wave
	{
		"id": "bt_rush_waves", "mood": ["rush"], "key": "C", "mode": "minor", "tempo": 176, "meter": 4, "seed": 5005,
		"inst": {"lead": ["brass", 100, 64, 40], "strings": ["strings", 94, 42, 45], "pulse": ["pizz", 88, 86, 35],
				 "bass": ["fingered_bass", 96, 64, 20], "horn": ["horn", 86, 50, 50]},
		"sections": {
			"intro": {"bars": 8, "prog": [0, 0, 6, 6, 5, 5, 4, 4], "parts": {"strings": ("comp", "ostinato", 82),
				"bass": ("bass", "gallop", 88), "perc": ("drums", "gallop", 86)}},
			"A": {"bars": 16, "prog": [0, 6, 5, 4, 0, 6, 5, 4], "parts": {
				"lead": ("mel", 1, 94, "A"), "strings": ("comp", "ostinato", 76), "pulse": ("comp", "pulse", 70),
				"bass": ("bass", "gallop", 90), "perc": ("drums", "gallop", 92)}},
			"B": {"bars": 16, "prog": [5, 3, 0, 4, 5, 3, 6, 4], "parts": {
				"horn": ("mel", 1, 92, "B"), "strings": ("comp", "ostinato", 74), "pulse": ("comp", "pulse", 66),
				"bass": ("bass", "drive", 80), "perc": ("drums", "boss", 88)}},
			"A2": {"bars": 16, "prog": [0, 6, 5, 4, 0, 6, 5, 4], "shift": 2, "parts": {
				"lead": ("mel", 1, 98, "A"), "horn": ("mel", 1, 72, "A"), "strings": ("comp", "ostinato", 80),
				"pulse": ("comp", "pulse", 72), "bass": ("bass", "gallop", 94), "perc": ("drums", "gallop", 98)}},
			"A3": {"bars": 16, "prog": [0, 6, 5, 4, 0, 6, 5, 4], "shift": 4, "parts": {
				"lead": ("mel", 1, 100, "A"), "horn": ("mel", 1, 76, "A"), "strings": ("comp", "ostinato", 84),
				"pulse": ("comp", "pulse", 74), "bass": ("bass", "gallop", 96), "perc": ("drums", "battle", 100)}},
		},
		"form": ["intro", "A", "B", "A2", "B", "A3"],
		"end": {"strings": 0, "lead": 0}, "room": 35,
	},
	# ---------------------------------------------------------------- war: banners on the field
	{
		"id": "bt_war_banners", "mood": ["war", "battle"], "key": "A", "mode": "minor", "tempo": 120, "meter": 4, "seed": 5006,
		"inst": {"horn": ["horn", 104, 54, 55], "trumpet": ["trumpet", 90, 78, 50], "choir": ["choir", 86, 64, 70],
				 "strings": ["strings", 92, 40, 55], "bass": ["contrabass", 98, 64, 30], "timp": ["timpani", 90, 70, 40]},
		"sections": {
			"intro": {"bars": 4, "prog": [0, 5, 6, 0], "parts": {"choir": ("comp", "pad", 72), "timp": ("bass", "root5", 80),
				"perc": ("drums", "march", 80)}},
			"A": {"bars": 16, "prog": [0, 3, 6, 2, 0, 5, 3, 4], "parts": {
				"horn": ("mel", 1, 94, "A"), "strings": ("comp", "ostinato", 74), "bass": ("bass", "root5", 86),
				"timp": ("bass", "drive", 70), "perc": ("drums", "march", 90)}},
			"B": {"bars": 16, "prog": [2, 6, 0, 0, 5, 3, 6, 4], "parts": {
				"trumpet": ("mel", 1, 92, "B"), "choir": ("comp", "pad", 76), "strings": ("comp", "pulse", 70),
				"bass": ("bass", "long", 80), "perc": ("drums", "battle", 86)}},
			"A2": {"bars": 16, "prog": [0, 3, 6, 2, 0, 5, 3, 4], "shift": 2, "parts": {
				"horn": ("mel", 1, 98, "A"), "choir": ("mel", 1, 72, "A"), "strings": ("comp", "ostinato", 80),
				"trumpet": ("comp", "stabs", 72), "bass": ("bass", "drive", 90), "perc": ("drums", "battle", 96)}},
		},
		"form": ["intro", "A", "B", "A2"],
		"end": {"choir": 0, "strings": 0}, "room": 55,
	},
	# ---------------------------------------------------------------- war: the siege, heavy three
	{
		"id": "bt_war_siege", "mood": ["war"], "key": "F", "mode": "dorian", "tempo": 108, "meter": 3, "seed": 5007,
		"inst": {"trombone": ["trombone", 102, 56, 45], "horn": ["horn", 94, 76, 55], "cello": ["cello", 94, 40, 40],
				 "tuba": ["tuba", 98, 64, 25], "taiko": ["taiko", 92, 64, 40], "choir": ["voice_oohs", 80, 90, 70]},
		"sections": {
			"intro": {"bars": 4, "prog": [0, 6, 0, 6], "parts": {"taiko": ("comp", "stabs", 90, -2), "tuba": ("bass", "long", 86)}},
			"A": {"bars": 16, "prog": [0, 6, 3, 0, 0, 6, 4, 4], "parts": {
				"trombone": ("mel", 0, 96, "A"), "cello": ("comp", "ostinato", 78, -1), "taiko": ("comp", "stabs", 84, -2),
				"tuba": ("bass", "waltz", 88), "perc": ("drums", "boss", 84)}},
			"B": {"bars": 8, "prog": [2, 3, 6, 0, 2, 3, 4, 4], "parts": {
				"horn": ("mel", 1, 92, "B"), "choir": ("comp", "pad", 70), "cello": ("comp", "waltz", 72, -1),
				"tuba": ("bass", "long", 78), "perc": ("drums", "waltz", 84)}},
			"A2": {"bars": 16, "prog": [0, 6, 3, 0, 0, 6, 4, 4], "shift": 2, "parts": {
				"trombone": ("mel", 0, 98, "A"), "horn": ("mel", 1, 76, "A"), "cello": ("comp", "ostinato", 82, -1),
				"taiko": ("comp", "stabs", 88, -2), "tuba": ("bass", "waltz", 92), "perc": ("drums", "boss", 92)}},
		},
		"form": ["intro", "A", "B", "A", "B", "A2"],
		"end": {"trombone": -1, "choir": 0}, "room": 50,
	},
	# ---------------------------------------------------------------- dragon
	{
		"id": "bt_dragon_wings", "mood": ["dragon"], "key": "C#", "mode": "minor", "tempo": 138, "meter": 4, "seed": 5008,
		"inst": {"horn": ["horn", 104, 58, 55], "brass": ["brass", 92, 76, 45], "choir": ["choir", 90, 64, 70],
				 "strings": ["tremolo", 90, 36, 55], "bass": ["contrabass", 98, 64, 30], "flute": ["flute", 92, 96, 60]},
		"sections": {
			"intro": {"bars": 4, "prog": [0, 5, 6, 6], "parts": {"strings": ("comp", "pad", 76), "brass": ("comp", "stabs", 86, -1),
				"bass": ("bass", "long", 86), "perc": ("drums", "boss", 82)}},
			"A": {"bars": 16, "prog": [0, 5, 6, 2, 0, 5, 6, 4], "parts": {
				"horn": ("mel", 1, 96, "A"), "brass": ("comp", "stabs", 78, -1), "strings": ("comp", "ostinato", 74),
				"bass": ("bass", "drive", 88), "perc": ("drums", "boss", 90)}},
			"B": {"bars": 8, "prog": [5, 2, 6, 0, 5, 3, 6, 0], "parts": {
				"flute": ("mel", 2, 88, "B"), "choir": ("comp", "pad", 68), "strings": ("comp", "arp", 70),
				"bass": ("bass", "root5", 76), "perc": ("drums", "gallop", 82)}},
			"A2": {"bars": 16, "prog": [0, 5, 6, 2, 0, 5, 6, 4], "shift": 2, "parts": {
				"horn": ("mel", 1, 100, "A"), "choir": ("mel", 1, 76, "A"), "brass": ("comp", "stabs", 82, -1),
				"strings": ("comp", "ostinato", 80), "bass": ("bass", "drive", 92), "perc": ("drums", "battle", 98)}},
		},
		"form": ["intro", "A", "B", "A2", "B", "A2"],
		"end": {"choir": 0, "brass": -1}, "room": 55,
	},
	# ---------------------------------------------------------------- goblins: comic-heroic, bouncy
	{
		"id": "bt_goblin_scramble", "mood": ["goblins"], "key": "A", "mode": "dorian", "tempo": 150, "meter": 4, "seed": 5009,
		"inst": {"bassoon": ["bassoon", 106, 60, 30], "clarinet": ["clarinet", 92, 80, 40], "pizz": ["pizz", 92, 40, 35],
				 "tuba": ["tuba", 96, 64, 20], "xylo": ["marimba", 80, 96, 40]},
		"sections": {
			"intro": {"bars": 4, "prog": [0, 4, 0, 4], "parts": {"pizz": ("comp", "oompah", 82), "tuba": ("bass", "root5", 88),
				"perc": ("drums", "dance", 80)}},
			"A": {"bars": 16, "prog": [0, 3, 0, 4, 0, 3, 6, 4], "rests": 0.3, "legato": 0.6, "parts": {
				"bassoon": ("mel", 0, 96, "A"), "pizz": ("comp", "oompah", 78), "tuba": ("bass", "root5", 88),
				"perc": ("drums", "dance", 86)}},
			"B": {"bars": 16, "prog": [6, 3, 0, 4, 6, 3, 1, 4], "rests": 0.2, "legato": 0.55, "parts": {
				"clarinet": ("mel", 1, 90, "B"), "xylo": ("comp", "arp", 66), "pizz": ("comp", "oompah", 72),
				"tuba": ("bass", "walk", 80), "perc": ("drums", "march", 80)}},
			"A2": {"bars": 16, "prog": [0, 3, 0, 4, 0, 3, 6, 4], "shift": 1, "rests": 0.25, "legato": 0.6, "parts": {
				"bassoon": ("mel", 0, 98, "A"), "clarinet": ("mel", 1, 74, "A"), "pizz": ("comp", "oompah", 80),
				"xylo": ("comp", "bells", 62), "tuba": ("bass", "root5", 92), "perc": ("drums", "dance", 92)}},
		},
		"form": ["intro", "A", "B", "A", "A2"],
		"end": {"pizz": 0, "tuba": -1}, "room": 25,
	},
	# ---------------------------------------------------------------- devil lair: fiery and dramatic
	{
		"id": "bt_devil_inferno", "mood": ["devil"], "key": "E", "mode": "phrygian_dom", "tempo": 156, "meter": 4, "seed": 5010,
		"inst": {"brass": ["brass", 104, 64, 45], "organ": ["organ", 82, 40, 60], "choir": ["choir", 92, 88, 70],
				 "strings": ["strings", 92, 30, 50], "bass": ["contrabass", 98, 64, 30], "shanai": ["shanai", 86, 76, 50]},
		"sections": {
			"intro": {"bars": 4, "prog": [0, 1, 0, 1], "parts": {"organ": ("comp", "pad", 78), "bass": ("bass", "pedal", 88),
				"perc": ("drums", "boss", 84)}},
			"A": {"bars": 16, "prog": [0, 1, 6, 0, 3, 6, 1, 0], "parts": {
				"brass": ("mel", 1, 96, "A"), "strings": ("comp", "ostinato", 78), "organ": ("comp", "pad", 64),
				"bass": ("bass", "drive", 88), "perc": ("drums", "boss", 92)}},
			"B": {"bars": 8, "prog": [3, 1, 0, 0, 3, 6, 1, 0], "parts": {
				"shanai": ("mel", 1, 90, "B"), "choir": ("comp", "pad", 76), "strings": ("comp", "pulse", 70),
				"bass": ("bass", "root5", 78), "perc": ("drums", "battle", 84)}},
			"A2": {"bars": 16, "prog": [0, 1, 6, 0, 3, 6, 1, 0], "shift": 1, "parts": {
				"brass": ("mel", 1, 100, "A"), "choir": ("mel", 1, 76, "A"), "strings": ("comp", "ostinato", 82),
				"organ": ("comp", "stabs", 70), "bass": ("bass", "drive", 92), "perc": ("drums", "boss", 98)}},
		},
		"form": ["intro", "A", "B", "A", "B", "A2"],
		"end": {"organ": 0, "choir": 0}, "room": 55,
	},
	# ---------------------------------------------------------------- boss 1: the great hall
	{
		"id": "bt_boss_titan_hall", "mood": ["boss"], "key": "D", "mode": "harmonic", "tempo": 140, "meter": 4, "seed": 5011,
		"inst": {"choir": ["choir", 98, 64, 70], "horn": ["horn", 100, 52, 55], "trombone": ["trombone", 92, 80, 45],
				 "strings": ["strings", 92, 36, 50], "timp": ["timpani", 96, 70, 40], "bass": ["contrabass", 96, 64, 30]},
		"sections": {
			"intro": {"bars": 4, "prog": [0, 0, 5, 4], "parts": {"choir": ("comp", "pad", 76), "timp": ("bass", "drive", 86),
				"perc": ("drums", "boss", 84)}},
			"A": {"bars": 16, "prog": [0, 3, 0, 4, 5, 3, 1, 4], "parts": {
				"horn": ("mel", 1, 96, "A"), "strings": ("comp", "ostinato", 78), "trombone": ("comp", "stabs", 76, -1),
				"bass": ("bass", "drive", 88), "timp": ("bass", "root5", 76), "perc": ("drums", "boss", 92)}},
			"B": {"bars": 16, "prog": [3, 0, 5, 4, 3, 0, 1, 4], "parts": {
				"choir": ("mel", 1, 94, "B"), "strings": ("comp", "pulse", 72), "trombone": ("comp", "pad", 66, -1),
				"bass": ("bass", "long", 84), "perc": ("drums", "battle", 88)}},
			"A2": {"bars": 16, "prog": [0, 3, 0, 4, 5, 3, 1, 4], "shift": 2, "parts": {
				"horn": ("mel", 1, 100, "A"), "choir": ("mel", 1, 78, "A"), "strings": ("comp", "ostinato", 82),
				"trombone": ("comp", "stabs", 80, -1), "bass": ("bass", "drive", 92), "timp": ("bass", "root5", 82),
				"perc": ("drums", "boss", 100)}},
		},
		"form": ["intro", "A", "B", "A", "A2"],
		"end": {"choir": 0, "trombone": -1}, "room": 60,
	},
	# ---------------------------------------------------------------- boss 2: storm choir
	{
		"id": "bt_boss_storm_choir", "mood": ["boss"], "key": "F#", "mode": "minor", "tempo": 128, "meter": 4, "seed": 5012,
		"inst": {"choir": ["choir", 100, 64, 70], "trumpet": ["trumpet", 94, 76, 45], "violins": ["tremolo", 92, 36, 55],
				 "cello": ["cello", 94, 90, 40], "bass": ["contrabass", 98, 64, 30], "pad": ["pad_choir", 70, 64, 75]},
		"sections": {
			"intro": {"bars": 8, "prog": [0, 0, 5, 5, 3, 3, 4, 4], "parts": {"pad": ("comp", "pad", 72), "cello": ("comp", "ostinato", 80, -1),
				"bass": ("bass", "long", 84)}},
			"A": {"bars": 16, "prog": [0, 3, 6, 2, 5, 3, 4, 4], "parts": {
				"choir": ("mel", 1, 96, "A"), "violins": ("comp", "pad", 70), "cello": ("comp", "ostinato", 82, -1),
				"bass": ("bass", "drive", 88), "perc": ("drums", "battle", 90)}},
			"B": {"bars": 8, "prog": [5, 6, 0, 0, 5, 6, 4, 4], "parts": {
				"trumpet": ("mel", 1, 94, "B"), "violins": ("comp", "arp", 72), "pad": ("comp", "pad", 62),
				"bass": ("bass", "root5", 80), "perc": ("drums", "boss", 90)}},
			"A2": {"bars": 16, "prog": [0, 3, 6, 2, 5, 3, 4, 4], "shift": 2, "parts": {
				"choir": ("mel", 1, 100, "A"), "trumpet": ("mel", 1, 76, "A"), "violins": ("comp", "ostinato", 78),
				"cello": ("comp", "ostinato", 86, -1), "bass": ("bass", "drive", 92), "perc": ("drums", "boss", 100)}},
		},
		"form": ["intro", "A", "B", "A", "B", "A2"],
		"end": {"choir": 0, "pad": 0}, "room": 65,
	},
	# ---------------------------------------------------------------- boss 3: the iron crown, a fast three
	{
		"id": "bt_boss_iron_crown", "mood": ["boss"], "key": "B", "mode": "minor", "tempo": 168, "meter": 3, "seed": 5013,
		"inst": {"brass": ["brass", 102, 60, 45], "horn": ["horn", 94, 80, 55], "strings": ["strings", 92, 36, 50],
				 "choir": ["choir", 86, 64, 70], "bass": ["contrabass", 98, 64, 30], "timp": ["timpani", 92, 72, 40]},
		"sections": {
			"intro": {"bars": 8, "prog": [0, 0, 5, 4, 0, 0, 5, 4], "parts": {"strings": ("comp", "ostinato", 82),
				"timp": ("bass", "waltz", 90), "perc": ("drums", "boss", 82)}},
			"A": {"bars": 16, "prog": [0, 5, 3, 2, 0, 5, 6, 4], "parts": {
				"brass": ("mel", 1, 96, "A"), "strings": ("comp", "ostinato", 78), "bass": ("bass", "root5", 88),
				"timp": ("bass", "waltz", 84), "perc": ("drums", "boss", 92)}},
			"B": {"bars": 16, "prog": [2, 6, 5, 3, 2, 6, 3, 4], "parts": {
				"horn": ("mel", 1, 94, "B"), "choir": ("comp", "pad", 76), "strings": ("comp", "waltz", 72),
				"bass": ("bass", "long", 80), "perc": ("drums", "jig", 90)}},
			"A2": {"bars": 16, "prog": [0, 5, 3, 2, 0, 5, 6, 4], "shift": 3, "parts": {
				"brass": ("mel", 1, 100, "A"), "choir": ("mel", 1, 78, "A"), "strings": ("comp", "ostinato", 82),
				"bass": ("bass", "root5", 92), "timp": ("bass", "waltz", 90), "perc": ("drums", "boss", 100)}},
		},
		"form": ["intro", "A", "B", "A", "B", "A", "A2"],
		"end": {"choir": 0, "strings": 0}, "room": 55,
	},
	# ---------------------------------------------------------------- final boss: the grandest piece
	{
		"id": "bt_final_last_light", "mood": ["final"], "key": "C", "mode": "harmonic", "tempo": 140, "meter": 4, "seed": 5014,
		"inst": {"choir": ["choir", 100, 64, 70], "horn": ["horn", 100, 50, 55], "trumpet": ["trumpet", 94, 80, 45],
				 "strings": ["strings", 94, 34, 55], "organ": ["organ", 76, 96, 65], "bass": ["contrabass", 98, 64, 30],
				 "timp": ["timpani", 94, 70, 40]},
		"sections": {
			"intro": {"bars": 8, "prog": [0, 0, 5, 5, 3, 3, 4, 4], "parts": {"organ": ("comp", "pad", 78),
				"choir": ("comp", "pad", 70), "bass": ("bass", "pedal", 84)}},
			"rise": {"bars": 8, "prog": [0, 5, 3, 4, 0, 5, 3, 4], "parts": {"strings": ("comp", "ostinato", 80),
				"timp": ("bass", "drive", 82), "bass": ("bass", "long", 86), "perc": ("drums", "battle", 84)}},
			"A": {"bars": 16, "prog": [0, 5, 3, 4, 0, 3, 5, 4], "parts": {
				"horn": ("mel", 1, 96, "A"), "strings": ("comp", "ostinato", 78), "trumpet": ("comp", "stabs", 72),
				"bass": ("bass", "drive", 88), "timp": ("bass", "root5", 78), "perc": ("drums", "boss", 92)}},
			"B": {"bars": 16, "prog": [3, 5, 0, 4, 3, 5, 1, 4], "parts": {
				"choir": ("mel", 1, 96, "B"), "organ": ("comp", "pad", 66), "strings": ("comp", "pulse", 72),
				"bass": ("bass", "root5", 86), "perc": ("drums", "battle", 90)}},
			"C": {"bars": 8, "prog": [5, 3, 0, 0, 5, 3, 4, 4], "rests": 0.2, "parts": {
				"trumpet": ("mel", 2, 92, "C"), "strings": ("comp", "arp", 70), "organ": ("comp", "pad", 62),
				"bass": ("bass", "long", 78), "perc": ("drums", "gallop", 84)}},
			"A2": {"bars": 16, "prog": [0, 5, 3, 4, 0, 3, 5, 4], "shift": 2, "parts": {
				"horn": ("mel", 1, 100, "A"), "choir": ("mel", 1, 78, "A"), "strings": ("comp", "ostinato", 82),
				"trumpet": ("comp", "stabs", 78), "bass": ("bass", "drive", 92), "timp": ("bass", "root5", 84),
				"perc": ("drums", "boss", 98)}},
			"A3": {"bars": 16, "prog": [0, 5, 3, 4, 0, 3, 5, 4], "shift": 5, "parts": {
				"trumpet": ("mel", 1, 102, "A"), "choir": ("mel", 1, 82, "A"), "strings": ("comp", "ostinato", 86),
				"organ": ("comp", "pad", 68), "bass": ("bass", "drive", 92), "timp": ("bass", "root5", 88),
				"perc": ("drums", "boss", 104)}},
		},
		"form": ["intro", "rise", "A", "B", "A", "C", "A2", "B", "A3"],
		"end": {"choir": 0, "organ": 0, "strings": 0}, "room": 65,
	},
	# ---------------------------------------------------------------- colossus: a giant walking
	{
		"id": "bt_colossus_stride", "mood": ["colossus"], "key": "G", "mode": "minor", "tempo": 96, "meter": 4, "seed": 5015,
		"inst": {"horn": ["horn", 104, 54, 55], "tuba": ["tuba", 98, 64, 30], "low": ["contrabass", 94, 70, 30],
				 "choir": ["choir", 90, 64, 70], "strings": ["slow_strings", 88, 36, 60], "taiko": ["taiko", 94, 64, 45]},
		"sections": {
			"intro": {"bars": 4, "prog": [0, 0, 6, 6], "parts": {"taiko": ("comp", "stabs", 92, -2), "low": ("bass", "pedal", 88)}},
			"A": {"bars": 16, "prog": [0, 6, 5, 2, 0, 6, 3, 4], "parts": {
				"horn": ("mel", 1, 96, "A"), "strings": ("comp", "pad", 72), "taiko": ("comp", "stabs", 86, -2),
				"tuba": ("bass", "root5", 88), "perc": ("drums", "battle", 88)}},
			"B": {"bars": 8, "prog": [2, 6, 0, 0, 2, 6, 4, 4], "parts": {
				"choir": ("mel", 1, 94, "B"), "strings": ("comp", "ostinato", 70), "tuba": ("bass", "long", 78),
				"perc": ("drums", "heart", 90)}},
			"A2": {"bars": 16, "prog": [0, 6, 5, 2, 0, 6, 3, 4], "shift": 2, "parts": {
				"horn": ("mel", 1, 100, "A"), "choir": ("mel", 1, 76, "A"), "strings": ("comp", "ostinato", 76),
				"taiko": ("comp", "stabs", 90, -2), "tuba": ("bass", "drive", 90), "perc": ("drums", "boss", 96)}},
		},
		"form": ["intro", "A", "B", "A2"],
		"end": {"choir": 0, "tuba": -1}, "room": 60,
	},
	# ---------------------------------------------------------------- leviathan: rolling sea in three
	{
		"id": "bt_leviathan_tide", "mood": ["levi"], "key": "Eb", "mode": "minor", "tempo": 126, "meter": 3, "seed": 5016,
		"inst": {"trombone": ["trombone", 100, 56, 50], "horn": ["horn", 94, 78, 55], "strings": ["strings", 94, 36, 60],
				 "harp": ["harp", 80, 96, 65], "bass": ["contrabass", 90, 64, 30], "choir": ["voice_oohs", 82, 64, 75]},
		"sections": {
			"intro": {"bars": 8, "prog": [0, 5, 0, 5, 3, 3, 4, 4], "parts": {"harp": ("comp", "harp", 76), "strings": ("comp", "pad", 70),
				"bass": ("bass", "waltz", 84)}},
			"A": {"bars": 16, "prog": [0, 2, 5, 3, 0, 6, 5, 4], "parts": {
				"horn": ("mel", 1, 96, "A"), "strings": ("comp", "waltz", 76), "harp": ("comp", "arp", 66),
				"bass": ("bass", "waltz", 88), "perc": ("drums", "waltz", 88)}},
			"B": {"bars": 16, "prog": [5, 3, 0, 4, 5, 3, 6, 4], "parts": {
				"trombone": ("mel", 0, 96, "B"), "choir": ("comp", "pad", 74), "strings": ("comp", "ostinato", 74),
				"bass": ("bass", "root5", 88), "perc": ("drums", "boss", 86)}},
			"A2": {"bars": 16, "prog": [0, 2, 5, 3, 0, 6, 5, 4], "shift": 2, "parts": {
				"horn": ("mel", 1, 100, "A"), "trombone": ("mel", 0, 78, "A"), "strings": ("comp", "ostinato", 80),
				"harp": ("comp", "arp", 68), "bass": ("bass", "waltz", 92), "perc": ("drums", "battle", 94)}},
		},
		"form": ["intro", "A", "B", "A", "B", "A2"],
		"end": {"strings": 0, "choir": 0}, "room": 60,
	},
]
