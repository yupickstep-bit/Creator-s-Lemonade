"""Batch "titans": the six shared titan boss themes, the victory fanfare, two gentle sad songs and the game-over sting.
Same data shape as songs.py (see compose.py for the styles)."""

SONGS = [
	{
		# earthy giant: horns over low cello ostinato, choir answer, big toms
		"id": "ti_mountain", "mood": ["titan", "treant", "lavagolem"], "key": "E", "mode": "minor", "tempo": 132, "meter": 4,
		"seed": 6001,
		"inst": {"lead": ["horn", 104, 60, 50], "choir": ["choir", 88, 70, 70], "strings": ["strings", 86, 80, 55],
				 "low": ["cello", 92, 44, 35], "bass": ["contrabass", 98, 64, 25], "timp": ["timpani", 84, 64, 45]},
		"sections": {
			"intro": {"bars": 4, "prog": [0, 5, 3, 4], "shift": -2, "parts": {
				"strings": ("comp", "pad", 66), "low": ("comp", "ostinato", 74, -1), "bass": ("bass", "pedal", 76),
				"perc": ("drums", "heart", 82)}},
			"A": {"bars": 16, "prog": [0, 5, 6, 2, 0, 5, 6, 4], "shift": -2, "parts": {
				"lead": ("mel", 1, 92, "A"), "strings": ("comp", "pad", 64), "low": ("comp", "ostinato", 78, -1),
				"bass": ("bass", "drive", 86), "timp": ("comp", "stabs", 70, -1), "perc": ("drums", "battle", 88)}},
			"B": {"bars": 8, "prog": [3, 4, 2, 5, 3, 6, 4, 4], "shift": -2, "parts": {
				"choir": ("mel", 1, 86, "B"), "strings": ("comp", "ostinato", 66), "low": ("comp", "pad", 62, -1),
				"bass": ("bass", "long", 84), "perc": ("drums", "boss", 82)}},
			"A2": {"bars": 16, "prog": [0, 5, 6, 2, 0, 5, 6, 4], "shift": -2, "parts": {
				"lead": ("mel", 1, 96, "A"), "choir": ("comp", "pad", 60), "low": ("comp", "ostinato", 80, -1),
				"bass": ("bass", "drive", 88), "timp": ("comp", "stabs", 74, -1), "perc": ("drums", "battle", 92)}},
			"bridge": {"bars": 8, "prog": [5, 5, 3, 3, 0, 0, 4, 4], "shift": -2, "rests": 0.3, "parts": {
				"strings": ("mel", 1, 82, "C"), "low": ("comp", "pad", 60, -1), "bass": ("bass", "long", 80),
				"perc": ("drums", "heart", 84)}},
			"A3": {"bars": 16, "prog": [0, 5, 6, 2, 0, 5, 6, 4], "parts": {
				"lead": ("mel", 1, 100, "A"), "choir": ("mel", 1, 72, "A"), "strings": ("comp", "ostinato", 70),
				"bass": ("bass", "drive", 90), "timp": ("comp", "stabs", 78, -1), "perc": ("drums", "boss", 94)}},
		},
		"form": ["intro", "A", "B", "A2", "bridge", "B", "A3"],
		"end": {"choir": 0, "low": -1}, "room": 45,
	},
	{
		# a giant hornet: fast buzzing tremolo strings, violin lead, piccolo answer, galloping drums
		"id": "ti_hive", "mood": ["titan", "hornet"], "key": "F#", "mode": "minor", "tempo": 168, "meter": 4, "seed": 6102,
		"inst": {"lead": ["violin", 102, 56, 40], "pic": ["piccolo", 86, 80, 45], "trem": ["tremolo", 88, 74, 45],
				 "pizz": ["pizz", 80, 40, 35], "brass": ["brass", 90, 64, 45], "bass": ["contrabass", 96, 64, 20]},
		"sections": {
			"intro": {"bars": 8, "prog": [0, 0, 6, 6, 5, 5, 4, 4], "shift": -2, "parts": {
				"trem": ("comp", "ostinato", 74), "pizz": ("comp", "arp", 62), "bass": ("bass", "drive", 78),
				"perc": ("drums", "light", 80)}},
			"A": {"bars": 16, "prog": [0, 6, 5, 4, 0, 6, 3, 4], "shift": -2, "parts": {
				"lead": ("mel", 1, 92, "A"), "trem": ("comp", "ostinato", 70), "pizz": ("comp", "arp", 58),
				"bass": ("bass", "drive", 86), "perc": ("drums", "gallop", 88)}},
			"B": {"bars": 16, "prog": [5, 3, 6, 2, 5, 3, 1, 4], "shift": -2, "parts": {
				"pic": ("mel", 2, 86, "B"), "trem": ("comp", "ostinato", 68), "brass": ("comp", "stabs", 70),
				"bass": ("bass", "gallop", 84), "perc": ("drums", "boss", 84)}},
			"A2": {"bars": 16, "prog": [0, 6, 5, 4, 0, 6, 3, 4], "shift": -2, "parts": {
				"lead": ("mel", 1, 96, "A"), "trem": ("comp", "ostinato", 72), "brass": ("comp", "stabs", 74),
				"bass": ("bass", "drive", 88), "perc": ("drums", "gallop", 92)}},
			"bridge": {"bars": 8, "prog": [3, 3, 4, 4, 5, 5, 4, 4], "shift": -2, "rests": 0.3, "parts": {
				"brass": ("mel", 1, 84, "C"), "trem": ("comp", "pad", 64), "pizz": ("comp", "arp", 60),
				"bass": ("bass", "long", 80), "perc": ("drums", "battle", 80)}},
			"A3": {"bars": 16, "prog": [0, 6, 5, 4, 0, 6, 3, 4], "parts": {
				"lead": ("mel", 1, 100, "A"), "pic": ("mel", 2, 70, "A"), "trem": ("comp", "ostinato", 74),
				"brass": ("comp", "stabs", 76), "bass": ("bass", "drive", 90), "perc": ("drums", "boss", 94)}},
		},
		"form": ["intro", "A", "B", "A2", "bridge", "B", "A3"],
		"end": {"brass": 0}, "room": 35,
	},
	{
		# medusa / fire eel: sinuous harmonic-minor shanai in a driving 6/8, sitar arpeggios, clarinet answer
		"id": "ti_serpent", "mood": ["titan", "medusa", "fireel"], "key": "A", "mode": "harmonic", "tempo": 156, "meter": 3,
		"seed": 6203,
		"inst": {"lead": ["shanai", 98, 58, 50], "clar": ["clarinet", 88, 76, 55], "sitar": ["sitar", 82, 40, 45],
				 "strings": ["strings", 84, 86, 60], "horn": ["horn", 86, 64, 50], "bass": ["contrabass", 96, 64, 25]},
		"sections": {
			"intro": {"bars": 8, "prog": [0, 0, 5, 5, 4, 4, 0, 0], "shift": -2, "parts": {
				"sitar": ("comp", "arp", 70), "strings": ("comp", "drone", 66), "bass": ("bass", "pedal", 74),
				"perc": ("drums", "jig", 76)}},
			"A": {"bars": 16, "prog": [0, 3, 4, 0, 5, 3, 4, 4], "shift": -2, "legato": 0.98, "parts": {
				"lead": ("mel", 1, 92, "A"), "sitar": ("comp", "arp", 64), "strings": ("comp", "pad", 60),
				"bass": ("bass", "drive", 84), "perc": ("drums", "battle", 86)}},
			"B": {"bars": 16, "prog": [5, 5, 2, 2, 3, 3, 4, 4], "shift": -2, "parts": {
				"clar": ("mel", 1, 86, "B"), "strings": ("comp", "ostinato", 66), "horn": ("comp", "stabs", 68),
				"bass": ("bass", "root5", 82), "perc": ("drums", "jig", 84)}},
			"A2": {"bars": 16, "prog": [0, 3, 4, 0, 5, 3, 4, 4], "shift": -2, "legato": 0.98, "parts": {
				"lead": ("mel", 1, 96, "A"), "sitar": ("comp", "arp", 62), "horn": ("comp", "stabs", 72),
				"bass": ("bass", "drive", 88), "perc": ("drums", "battle", 90)}},
			"bridge": {"bars": 8, "prog": [3, 3, 0, 0, 5, 5, 4, 4], "shift": -2, "rests": 0.4, "parts": {
				"horn": ("mel", 1, 84, "C"), "strings": ("comp", "drone", 64), "bass": ("bass", "pedal", 76),
				"perc": ("drums", "heart", 80)}},
			"A3": {"bars": 16, "prog": [0, 3, 4, 0, 5, 3, 4, 4], "legato": 0.98, "parts": {
				"lead": ("mel", 1, 100, "A"), "clar": ("mel", 1, 70, "A"), "strings": ("comp", "ostinato", 70),
				"horn": ("comp", "stabs", 74), "bass": ("bass", "drive", 90), "perc": ("drums", "battle", 94)}},
			"outro": {"bars": 8, "prog": [0, 5, 4, 0], "parts": {
				"sitar": ("comp", "arp", 62), "strings": ("comp", "pad", 62), "bass": ("bass", "long", 76),
				"perc": ("drums", "jig", 72)}},
		},
		"form": ["intro", "A", "B", "A2", "bridge", "B", "A3", "outro"],
		"end": {"strings": 0}, "room": 45,
	},
	{
		# beetle / samurai / bronze warrior: martial trumpet call, taiko ostinato, shamisen answer, war drums
		"id": "ti_colossus", "mood": ["titan", "beetle", "samurai", "bronze"], "key": "C", "mode": "minor", "tempo": 138,
		"meter": 4, "seed": 6304,
		"inst": {"lead": ["trumpet", 102, 60, 45], "sham": ["shamisen", 90, 44, 40], "taiko": ["taiko", 100, 64, 35],
				 "strings": ["strings", 86, 84, 55], "horn": ["horn", 84, 70, 55], "bass": ["contrabass", 96, 64, 20]},
		"sections": {
			"intro": {"bars": 8, "prog": [0, 0, 0, 0, 5, 5, 6, 6], "shift": -2, "parts": {
				"taiko": ("comp", "ostinato", 86, -1), "horn": ("comp", "pad", 62), "bass": ("bass", "pedal", 78),
				"perc": ("drums", "march", 86)}},
			"A": {"bars": 16, "prog": [0, 6, 0, 5, 0, 6, 3, 4], "shift": -2, "parts": {
				"lead": ("mel", 1, 94, "A"), "taiko": ("comp", "ostinato", 80, -1), "strings": ("comp", "ostinato", 64),
				"bass": ("bass", "drive", 86), "perc": ("drums", "battle", 90)}},
			"B": {"bars": 8, "prog": [3, 0, 3, 4, 5, 2, 6, 4], "shift": -2, "parts": {
				"sham": ("mel", 1, 90, "B"), "horn": ("comp", "stabs", 70), "strings": ("comp", "pad", 60),
				"bass": ("bass", "root5", 82), "perc": ("drums", "march", 84)}},
			"A2": {"bars": 16, "prog": [0, 6, 0, 5, 0, 6, 3, 4], "shift": -2, "parts": {
				"lead": ("mel", 1, 98, "A"), "horn": ("comp", "stabs", 74), "taiko": ("comp", "ostinato", 82, -1),
				"bass": ("bass", "drive", 88), "perc": ("drums", "battle", 94)}},
			"break": {"bars": 8, "prog": [0, 5, 3, 4], "shift": -2, "parts": {
				"taiko": ("comp", "ostinato", 80, -1), "horn": ("mel", 1, 94, "C"), "bass": ("bass", "long", 78),
				"perc": ("drums", "battle", 96)}},
			"A3": {"bars": 16, "prog": [0, 6, 0, 5, 0, 6, 3, 4], "parts": {
				"lead": ("mel", 1, 102, "A"), "sham": ("mel", 1, 72, "A"), "strings": ("comp", "ostinato", 68),
				"taiko": ("comp", "ostinato", 84, -1), "bass": ("bass", "drive", 90), "perc": ("drums", "boss", 96)}},
			"outro": {"bars": 4, "prog": [3, 4, 0, 0], "parts": {
				"horn": ("comp", "stabs", 78), "taiko": ("comp", "ostinato", 86, -1), "bass": ("bass", "long", 82),
				"perc": ("drums", "march", 90)}},
		},
		"form": ["intro", "A", "B", "A2", "break", "B", "A3", "outro"],
		"end": {"horn": 0, "taiko": -1}, "room": 40,
	},
	{
		# frost dragon / kraken: glittering glockenspiel over brass chords, horn answer, icy tremolo strings
		"id": "ti_frozen", "mood": ["titan", "frostdragon", "kraken"], "key": "C#", "mode": "dorian", "tempo": 126, "meter": 4,
		"seed": 6405,
		"inst": {"lead": ["glock", 96, 70, 65], "brass": ["brass", 90, 56, 50], "horn": ["horn", 96, 64, 55],
				 "trem": ["tremolo", 80, 90, 65], "choir": ["voice_oohs", 80, 40, 75], "bass": ["tuba", 94, 64, 30]},
		"sections": {
			"intro": {"bars": 4, "prog": [0, 3, 6, 0], "shift": -2, "parts": {
				"trem": ("comp", "pad", 66), "choir": ("comp", "pad", 60), "bass": ("bass", "long", 72),
				"perc": ("drums", "light", 76)}},
			"A": {"bars": 16, "prog": [0, 3, 6, 0, 0, 3, 6, 4], "shift": -2, "parts": {
				"lead": ("mel", 2, 92, "A"), "brass": ("comp", "stabs", 76), "trem": ("comp", "ostinato", 62),
				"bass": ("bass", "root5", 86), "perc": ("drums", "boss", 86)}},
			"B": {"bars": 8, "prog": [6, 3, 0, 0, 6, 3, 4, 4], "shift": -2, "parts": {
				"horn": ("mel", 1, 92, "B"), "trem": ("comp", "pad", 64), "choir": ("comp", "pad", 58),
				"bass": ("bass", "long", 84), "perc": ("drums", "gallop", 82)}},
			"A2": {"bars": 16, "prog": [0, 3, 6, 0, 0, 3, 6, 4], "shift": -2, "parts": {
				"lead": ("mel", 2, 96, "A"), "brass": ("comp", "stabs", 80), "choir": ("comp", "pad", 58),
				"bass": ("bass", "drive", 88), "perc": ("drums", "boss", 90)}},
			"bridge": {"bars": 8, "prog": [6, 6, 3, 3, 2, 2, 4, 4], "shift": -2, "rests": 0.35, "parts": {
				"lead": ("mel", 2, 84, "C"), "choir": ("comp", "pad", 64), "trem": ("comp", "pad", 58),
				"bass": ("bass", "long", 78), "perc": ("drums", "light", 76)}},
			"A3": {"bars": 16, "prog": [0, 3, 6, 0, 0, 3, 6, 4], "parts": {
				"lead": ("mel", 2, 100, "A"), "horn": ("mel", 1, 74, "A"), "brass": ("comp", "stabs", 82),
				"trem": ("comp", "ostinato", 66), "bass": ("bass", "drive", 90), "perc": ("drums", "boss", 94)}},
			"outro": {"bars": 4, "prog": [3, 6, 0, 0], "parts": {
				"brass": ("comp", "pad", 72), "choir": ("comp", "pad", 62), "bass": ("bass", "long", 80),
				"perc": ("drums", "light", 74)}},
		},
		"form": ["intro", "A", "B", "A2", "bridge", "B", "A3", "outro"],
		"end": {"brass": 0, "lead": 1}, "room": 60,
	},
	{
		# vampire, wraith, skeleton army, cthulhu, genie, gargoyle, clock, mech: organ and choir, dramatic but heroic
		"id": "ti_abyss", "mood": ["titan", "vampire", "wraith", "skelarmy", "cthulhu", "genie", "gargoyle", "clock", "mech"],
		"key": "D", "mode": "minor", "tempo": 144, "meter": 4, "seed": 6506,
		"inst": {"lead": ["brass", 100, 60, 50], "choir": ["choir", 92, 72, 70], "organ": ["organ", 82, 50, 60],
				 "strings": ["strings", 86, 86, 55], "timp": ["timpani", 84, 64, 45], "bass": ["contrabass", 98, 64, 25]},
		"sections": {
			"intro": {"bars": 8, "prog": [0, 0, 5, 5, 3, 3, 4, 4], "shift": -2, "parts": {
				"organ": ("comp", "pad", 70), "strings": ("comp", "ostinato", 62), "bass": ("bass", "pedal", 76),
				"perc": ("drums", "heart", 84)}},
			"A": {"bars": 16, "prog": [0, 3, 6, 2, 5, 3, 4, 4], "shift": -2, "parts": {
				"lead": ("mel", 1, 94, "A"), "organ": ("comp", "pad", 62), "strings": ("comp", "ostinato", 70),
				"bass": ("bass", "drive", 88), "timp": ("comp", "stabs", 72, -1), "perc": ("drums", "boss", 90)}},
			"B": {"bars": 16, "prog": [5, 6, 0, 0, 5, 6, 4, 4], "shift": -2, "parts": {
				"choir": ("mel", 1, 90, "B"), "organ": ("comp", "arp", 62), "strings": ("comp", "pad", 60),
				"bass": ("bass", "long", 84), "perc": ("drums", "battle", 84)}},
			"A2": {"bars": 16, "prog": [0, 3, 6, 2, 5, 3, 4, 4], "shift": -2, "parts": {
				"lead": ("mel", 1, 98, "A"), "choir": ("comp", "pad", 62), "strings": ("comp", "ostinato", 72),
				"bass": ("bass", "drive", 90), "timp": ("comp", "stabs", 76, -1), "perc": ("drums", "boss", 94)}},
			"bridge": {"bars": 8, "prog": [3, 3, 0, 0, 5, 5, 4, 4], "shift": -2, "rests": 0.3, "parts": {
				"organ": ("mel", 1, 84, "C"), "choir": ("comp", "pad", 60), "bass": ("bass", "pedal", 78),
				"perc": ("drums", "heart", 86)}},
			"A3": {"bars": 16, "prog": [0, 3, 6, 2, 5, 3, 4, 4], "parts": {
				"lead": ("mel", 1, 102, "A"), "choir": ("mel", 1, 74, "A"), "strings": ("comp", "ostinato", 74),
				"timp": ("comp", "stabs", 80, -1), "bass": ("bass", "drive", 92), "perc": ("drums", "boss", 96)}},
			"outro": {"bars": 8, "prog": [5, 6, 0, 0], "parts": {
				"organ": ("comp", "pad", 72), "choir": ("comp", "pad", 66), "bass": ("bass", "long", 80),
				"perc": ("drums", "heart", 82)}},
		},
		"form": ["intro", "A", "B", "A2", "bridge", "B", "A3", "outro"],
		"end": {"organ": 0, "choir": 0}, "room": 60,
	},
	{
		# a titan falls: bright trumpet fanfare, horn answer, march snare, last-chorus lift
		"id": "ti_victory", "mood": ["victory"], "key": "F", "mode": "major", "tempo": 116, "meter": 4, "seed": 6607,
		"inst": {"lead": ["trumpet", 104, 60, 50], "horn": ["horn", 92, 72, 55], "strings": ["strings", 86, 84, 60],
				 "brass": ["brass", 86, 48, 50], "timp": ["timpani", 84, 64, 45], "bass": ["tuba", 92, 64, 25]},
		"sections": {
			"intro": {"bars": 4, "prog": [0, 3, 4, 0], "shift": -2, "parts": {
				"brass": ("comp", "stabs", 84), "timp": ("comp", "stabs", 80, -1), "bass": ("bass", "root5", 80),
				"perc": ("drums", "march", 86)}},
			"A": {"bars": 8, "prog": [0, 4, 5, 3, 0, 3, 4, 0], "shift": -2, "parts": {
				"lead": ("mel", 1, 96, "A"), "strings": ("comp", "arp", 66), "brass": ("comp", "stabs", 70),
				"bass": ("bass", "root5", 84), "perc": ("drums", "march", 84)}},
			"B": {"bars": 8, "prog": [3, 0, 4, 5, 3, 0, 1, 4], "shift": -2, "parts": {
				"horn": ("mel", 1, 92, "B"), "strings": ("comp", "pad", 64), "brass": ("comp", "pulse", 60),
				"bass": ("bass", "walk", 82), "perc": ("drums", "folk", 76)}},
			"A2": {"bars": 8, "prog": [0, 4, 5, 3, 0, 3, 4, 0], "shift": -2, "parts": {
				"lead": ("mel", 1, 98, "A"), "strings": ("comp", "arp", 68), "brass": ("comp", "stabs", 74),
				"timp": ("comp", "stabs", 72, -1), "bass": ("bass", "root5", 86), "perc": ("drums", "march", 88)}},
			"A3": {"bars": 8, "prog": [0, 4, 5, 3, 0, 3, 4, 0], "parts": {
				"lead": ("mel", 1, 102, "A"), "horn": ("mel", 1, 76, "A"), "strings": ("comp", "arp", 70),
				"brass": ("comp", "stabs", 78), "bass": ("bass", "root5", 88), "perc": ("drums", "march", 92)}},
			"outro": {"bars": 8, "prog": [3, 4, 0, 0, 3, 4, 0, 0], "parts": {
				"brass": ("comp", "pad", 76), "strings": ("comp", "pad", 70), "timp": ("comp", "stabs", 76, -1),
				"bass": ("bass", "long", 84), "perc": ("drums", "march", 86)}},
		},
		"form": ["intro", "A", "B", "A2", "B", "A3", "outro"],
		"end": {"brass": 0, "strings": 0}, "room": 45,
	},
	{
		# gentle and bittersweet: cello song over piano arpeggios, a flute answer that reassures
		"id": "ti_sad_farewell", "mood": ["sad"], "key": "F", "mode": "major", "tempo": 76, "meter": 4, "seed": 6708,
		"inst": {"lead": ["cello", 96, 58, 55], "flute": ["flute", 86, 78, 65], "piano": ["piano", 82, 50, 55],
				 "strings": ["slow_strings", 76, 84, 70], "harp": ["harp", 74, 96, 70], "bass": ["bass_nylon", 84, 64, 30]},
		"sections": {
			"intro": {"bars": 4, "prog": [5, 3, 0, 4], "parts": {
				"piano": ("comp", "arp", 62), "bass": ("bass", "long", 64)}},
			"A": {"bars": 8, "prog": [5, 3, 0, 4, 5, 3, 4, 4], "legato": 1.0, "parts": {
				"lead": ("mel", 0, 84, "A"), "piano": ("comp", "arp", 58), "strings": ("comp", "pad", 50),
				"bass": ("bass", "long", 70)}},
			"B": {"bars": 8, "prog": [3, 4, 2, 5, 1, 4, 0, 0], "rests": 0.15, "parts": {
				"flute": ("mel", 1, 80, "B"), "harp": ("comp", "harp", 58), "strings": ("comp", "pad", 54),
				"bass": ("bass", "long", 72)}},
			"A2": {"bars": 8, "prog": [5, 3, 0, 4, 5, 3, 4, 0], "legato": 1.0, "parts": {
				"lead": ("mel", 0, 86, "A"), "flute": ("mel", 1, 62, "A"), "piano": ("comp", "arp", 58),
				"strings": ("comp", "pad", 56), "bass": ("bass", "long", 72)}},
			"outro": {"bars": 4, "prog": [3, 4, 0, 0], "parts": {
				"harp": ("comp", "harp", 56), "strings": ("comp", "pad", 50), "bass": ("bass", "long", 64)}},
		},
		"form": ["intro", "A", "B", "A2", "B", "A2", "outro"],
		"end": {"piano": 0, "strings": 0}, "room": 60,
	},
	{
		# a comforting waltz-lullaby: celesta tune, nylon guitar waltz, clarinet answer, warm in E dorian
		"id": "ti_sad_lullaby", "mood": ["sad"], "key": "E", "mode": "dorian", "tempo": 96, "meter": 3, "seed": 6809,
		"inst": {"lead": ["celesta", 92, 60, 60], "clar": ["clarinet", 86, 74, 55], "guitar": ["nylon", 82, 44, 45],
				 "strings": ["slow_strings", 72, 88, 70], "bass": ["cello", 84, 56, 40]},
		"sections": {
			"intro": {"bars": 4, "prog": [0, 3, 0, 3], "parts": {
				"guitar": ("comp", "waltz", 60), "bass": ("bass", "waltz", 66)}},
			"A": {"bars": 16, "prog": [0, 3, 6, 2, 0, 3, 4, 0], "rests": 0.15, "parts": {
				"lead": ("mel", 1, 84, "A"), "guitar": ("comp", "waltz", 58), "strings": ("comp", "pad", 48),
				"bass": ("bass", "waltz", 70)}},
			"B": {"bars": 16, "prog": [2, 6, 3, 0, 2, 6, 3, 3], "legato": 1.0, "parts": {
				"clar": ("mel", 1, 84, "B"), "guitar": ("comp", "waltz", 56), "strings": ("comp", "pad", 54),
				"bass": ("bass", "waltz", 70)}},
			"A2": {"bars": 16, "prog": [0, 3, 6, 2, 0, 3, 4, 0], "rests": 0.15, "parts": {
				"lead": ("mel", 1, 86, "A"), "clar": ("mel", 0, 62, "A"), "guitar": ("comp", "waltz", 58),
				"strings": ("comp", "pad", 52), "bass": ("bass", "waltz", 72)}},
			"outro": {"bars": 8, "prog": [3, 0, 3, 0], "parts": {
				"guitar": ("comp", "waltz", 54), "strings": ("comp", "pad", 48), "bass": ("bass", "long", 62)}},
		},
		"form": ["intro", "A", "B", "A2", "outro"],
		"end": {"guitar": 0, "strings": 0}, "room": 55,
	},
	{
		# game over: a short, kind falling phrase on flute over harp, resolving home
		"id": "ti_over", "mood": ["over"], "tags": ["sting"], "key": "G", "mode": "major", "tempo": 66, "meter": 4,
		"seed": 6910,
		"inst": {"lead": ["flute", 88, 64, 65], "harp": ["harp", 80, 80, 70], "strings": ["slow_strings", 72, 48, 70],
				 "bass": ["bass_nylon", 78, 64, 30]},
		"sections": {
			"A": {"bars": 4, "prog": [5, 3, 4, 0], "legato": 1.0, "parts": {
				"lead": ("mel", 1, 80, "A"), "harp": ("comp", "harp", 58), "strings": ("comp", "pad", 52),
				"bass": ("bass", "long", 66)}},
		},
		"form": ["A"],
		"end": {"strings": 0, "harp": 0}, "room": 60,
	},
]
