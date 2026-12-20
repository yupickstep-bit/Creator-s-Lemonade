"""Batch "towns": title, town, townN, castle, shop, home and camp songs for compose.py (same shape as songs.py)."""

SONGS = [
	# ------------------------------------------------------------------ title
	{
		"id": "tw_title_grand", "mood": ["title"], "key": "Eb", "mode": "major", "tempo": 92, "meter": 4, "seed": 1001,
		"inst": {"horn": ["horn", 100, 54, 55], "violin": ["violin", 92, 78, 60], "strings": ["slow_strings", 86, 64, 70],
				 "harp": ["harp", 80, 96, 70], "choir": ["choir", 78, 40, 80], "bass": ["contrabass", 94, 64, 40]},
		"sections": {
			"intro": {"bars": 4, "prog": [0, 5, 3, 4], "parts": {
				"strings": ("comp", "pad", 58), "harp": ("comp", "harp", 64), "bass": ("bass", "long", 64)}},
			"A": {"bars": 8, "prog": [0, 4, 5, 3, 0, 3, 4, 0], "parts": {
				"horn": ("mel", 1, 86, "A"), "strings": ("comp", "pad", 60), "harp": ("comp", "harp", 54),
				"bass": ("bass", "long", 76)}},
			"B": {"bars": 8, "prog": [5, 3, 0, 4, 5, 3, 1, 4], "parts": {
				"violin": ("mel", 2, 82, "B"), "strings": ("comp", "pulse", 54), "harp": ("comp", "harp", 52),
				"bass": ("bass", "root5", 74), "perc": ("drums", "march", 58)}},
			"A2": {"bars": 8, "prog": [0, 4, 5, 3, 0, 3, 4, 0], "shift": 2, "parts": {
				"horn": ("mel", 1, 94, "A"), "violin": ("mel", 2, 68, "A"), "choir": ("comp", "pad", 62),
				"strings": ("comp", "pulse", 58), "bass": ("bass", "root5", 82), "perc": ("drums", "march", 66)}},
			"outro": {"bars": 4, "prog": [3, 4, 3, 0], "shift": 2, "parts": {
				"strings": ("comp", "pad", 60), "choir": ("comp", "pad", 54), "harp": ("comp", "harp", 58),
				"bass": ("bass", "long", 70)}},
		},
		"form": ["intro", "A", "B", "A", "B", "A2", "outro"], "room": 60,
	},
	{
		"id": "tw_title_folk", "mood": ["title"], "key": "G", "mode": "major", "tempo": 104, "meter": 3, "seed": 1002,
		"inst": {"whistle": ["whistle", 92, 52, 55], "fiddle": ["fiddle", 96, 76, 50], "lute": ["lute", 90, 40, 40],
				 "harp": ["harp", 78, 92, 65], "bass": ["bass_nylon", 94, 64, 25]},
		"sections": {
			"intro": {"bars": 4, "prog": [0, 3, 4, 0], "parts": {"harp": ("comp", "harp", 66), "bass": ("bass", "waltz", 70)}},
			"A": {"bars": 16, "prog": [0, 3, 5, 4, 0, 3, 4, 0], "parts": {
				"whistle": ("mel", 2, 86, "A"), "lute": ("comp", "waltz", 64), "bass": ("bass", "waltz", 82),
				"perc": ("drums", "waltz", 76)}},
			"B": {"bars": 8, "prog": [5, 2, 3, 0, 1, 4, 3, 4], "parts": {
				"fiddle": ("mel", 1, 86, "B"), "harp": ("comp", "harp", 58), "lute": ("comp", "waltz", 58),
				"bass": ("bass", "waltz", 78), "perc": ("drums", "waltz", 70)}},
			"A2": {"bars": 16, "prog": [0, 3, 5, 4, 0, 3, 4, 0], "shift": 2, "parts": {
				"fiddle": ("mel", 1, 90, "A"), "whistle": ("mel", 2, 70, "A"), "lute": ("comp", "waltz", 66),
				"harp": ("comp", "harp", 52), "bass": ("bass", "waltz", 84), "perc": ("drums", "waltz", 80)}},
		},
		"form": ["intro", "A", "B", "A", "B", "A2"], "room": 45,
	},
	# ------------------------------------------------------------------ town (day)
	{
		"id": "tw_town_market", "mood": ["town"], "key": "A", "mode": "major", "tempo": 124, "meter": 4, "seed": 1003,
		"inst": {"fiddle": ["fiddle", 98, 72, 45], "accordion": ["accordion", 84, 44, 40], "lute": ["lute", 90, 30, 35],
				 "recorder": ["recorder", 88, 90, 55], "bass": ["bass_nylon", 96, 64, 20]},
		"sections": {
			"intro": {"bars": 4, "prog": [0, 3, 0, 4], "parts": {
				"lute": ("comp", "strum", 66), "bass": ("bass", "root5", 76), "perc": ("drums", "folk", 72)}},
			"A": {"bars": 8, "prog": [0, 3, 0, 4, 0, 3, 4, 0], "parts": {
				"fiddle": ("mel", 1, 90, "A"), "lute": ("comp", "strum", 64), "accordion": ("comp", "oompah", 56),
				"bass": ("bass", "root5", 84), "perc": ("drums", "folk", 82)}},
			"B": {"bars": 8, "prog": [3, 4, 2, 5, 1, 4, 0, 4], "parts": {
				"recorder": ("mel", 2, 84, "B"), "accordion": ("comp", "pad", 50), "lute": ("comp", "strum", 60),
				"bass": ("bass", "walk", 80), "perc": ("drums", "folk", 74)}},
			"A2": {"bars": 8, "prog": [0, 3, 0, 4, 0, 3, 4, 0], "shift": 1, "parts": {
				"fiddle": ("mel", 1, 94, "A"), "recorder": ("mel", 2, 66, "A"), "lute": ("comp", "strum", 68),
				"accordion": ("comp", "oompah", 60), "bass": ("bass", "root5", 86), "perc": ("drums", "folk", 86)}},
		},
		"form": ["intro", "A", "B", "A", "B", "A2", "A2"], "room": 32,
	},
	{
		"id": "tw_town_festival", "mood": ["town"], "key": "F", "mode": "major", "tempo": 172, "meter": 3, "seed": 1004,
		"inst": {"whistle": ["whistle", 94, 56, 45], "fiddle": ["fiddle", 96, 80, 45], "dulcimer": ["dulcimer", 86, 36, 40],
				 "pipes": ["bagpipe", 70, 100, 50], "bass": ["bass_nylon", 94, 64, 20]},
		"sections": {
			"intro": {"bars": 8, "prog": [0, 0, 4, 4, 0, 0, 4, 0], "parts": {
				"pipes": ("comp", "drone", 54), "bass": ("bass", "pedal", 70), "perc": ("drums", "jig", 80)}},
			"A": {"bars": 16, "prog": [0, 0, 3, 4, 0, 0, 4, 0], "parts": {
				"whistle": ("mel", 2, 90, "A"), "dulcimer": ("comp", "strum", 62), "bass": ("bass", "root5", 82),
				"perc": ("drums", "jig", 88)}},
			"B": {"bars": 16, "prog": [5, 3, 0, 4, 5, 3, 4, 4], "parts": {
				"fiddle": ("mel", 1, 90, "B"), "dulcimer": ("comp", "strum", 58), "pipes": ("comp", "drone", 46),
				"bass": ("bass", "root5", 80), "perc": ("drums", "jig", 84)}},
			"A2": {"bars": 16, "prog": [0, 0, 3, 4, 0, 0, 4, 0], "shift": 2, "parts": {
				"fiddle": ("mel", 1, 94, "A"), "whistle": ("mel", 2, 72, "A"), "dulcimer": ("comp", "strum", 64),
				"bass": ("bass", "root5", 86), "perc": ("drums", "jig", 92)}},
			"outro": {"bars": 8, "prog": [3, 4, 0, 0, 3, 4, 0, 0], "shift": 2, "parts": {
				"pipes": ("comp", "drone", 50), "dulcimer": ("comp", "strum", 60), "bass": ("bass", "root5", 80),
				"perc": ("drums", "jig", 84)}},
		},
		"form": ["intro", "A", "B", "A", "B", "A2", "outro"], "room": 30,
	},
	{
		"id": "tw_town_harbour", "mood": ["town"], "key": "Bb", "mode": "major", "tempo": 112, "meter": 3, "seed": 1005,
		"inst": {"accordion": ["accordion", 92, 50, 45], "fiddle": ["fiddle", 94, 82, 50], "steel": ["steel", 84, 34, 40],
				 "pizz": ["pizz", 76, 96, 45], "bass": ["fingered_bass", 94, 64, 20]},
		"sections": {
			"intro": {"bars": 4, "prog": [0, 4, 4, 0], "parts": {
				"steel": ("comp", "waltz", 64), "bass": ("bass", "waltz", 74), "perc": ("drums", "shanty", 66)}},
			"A": {"bars": 16, "prog": [0, 3, 0, 4, 0, 3, 4, 0], "parts": {
				"accordion": ("mel", 1, 88, "A"), "steel": ("comp", "waltz", 62), "bass": ("bass", "waltz", 84),
				"perc": ("drums", "shanty", 78)}},
			"B": {"bars": 8, "prog": [5, 1, 4, 0, 5, 3, 4, 4], "legato": 0.8, "parts": {
				"fiddle": ("mel", 1, 86, "B"), "pizz": ("comp", "waltz", 56), "steel": ("comp", "waltz", 54),
				"bass": ("bass", "waltz", 80), "perc": ("drums", "shanty", 72)}},
			"A2": {"bars": 16, "prog": [0, 3, 0, 4, 0, 3, 4, 0], "shift": 2, "parts": {
				"accordion": ("mel", 1, 92, "A"), "fiddle": ("mel", 2, 66, "A"), "steel": ("comp", "waltz", 66),
				"bass": ("bass", "waltz", 86), "perc": ("drums", "shanty", 84)}},
		},
		"form": ["intro", "A", "B", "A", "B", "A2"], "room": 40,
	},
	{
		"id": "tw_town_old_capital", "mood": ["town"], "key": "Bb", "mode": "major", "tempo": 100, "meter": 4, "seed": 1006,
		"inst": {"oboe": ["oboe", 92, 56, 55], "recorder": ["recorder", 86, 84, 60], "dulcimer": ["dulcimer", 84, 36, 50],
				 "strings": ["strings", 76, 70, 65], "bass": ["cello", 90, 60, 40]},
		"sections": {
			"intro": {"bars": 4, "prog": [0, 3, 0, 3], "parts": {
				"dulcimer": ("comp", "arp", 62), "bass": ("bass", "long", 68)}},
			"A": {"bars": 8, "prog": [0, 3, 0, 4, 5, 3, 4, 0], "parts": {
				"oboe": ("mel", 1, 86, "A"), "dulcimer": ("comp", "arp", 58), "strings": ("comp", "pad", 52),
				"bass": ("bass", "root5", 78), "perc": ("drums", "light", 70)}},
			"B": {"bars": 8, "prog": [5, 2, 3, 0, 5, 2, 1, 4], "parts": {
				"recorder": ("mel", 2, 84, "B"), "strings": ("comp", "pulse", 54), "dulcimer": ("comp", "arp", 52),
				"bass": ("bass", "walk", 76), "perc": ("drums", "folk", 70)}},
			"A2": {"bars": 8, "prog": [0, 3, 0, 4, 5, 3, 4, 0], "shift": 2, "parts": {
				"oboe": ("mel", 1, 90, "A"), "recorder": ("mel", 2, 64, "A"), "strings": ("comp", "pad", 58),
				"dulcimer": ("comp", "arp", 58), "bass": ("bass", "root5", 82), "perc": ("drums", "folk", 76)}},
			"outro": {"bars": 4, "prog": [3, 4, 3, 0], "shift": 2, "parts": {
				"dulcimer": ("comp", "arp", 56), "strings": ("comp", "pad", 50), "bass": ("bass", "long", 66)}},
		},
		"form": ["intro", "A", "B", "A2", "B", "A2", "outro"], "end": {"strings": 0}, "room": 50,
	},
	# ------------------------------------------------------------------ town at night
	{
		"id": "tw_townN_evening", "mood": ["townN"], "key": "Db", "mode": "major", "tempo": 96, "meter": 3, "seed": 1007,
		"inst": {"flute": ["flute", 88, 58, 65], "harp": ["harp", 82, 90, 70], "nylon": ["nylon", 84, 36, 50],
				 "strings": ["slow_strings", 70, 64, 75], "clarinet": ["clarinet", 84, 76, 60], "bass": ["bass_nylon", 88, 64, 30]},
		"sections": {
			"intro": {"bars": 4, "prog": [0, 3, 0, 4], "parts": {
				"harp": ("comp", "harp", 60), "bass": ("bass", "waltz", 64)}},
			"A": {"bars": 16, "prog": [0, 5, 3, 4, 0, 5, 1, 4], "rests": 0.15, "parts": {
				"flute": ("mel", 2, 80, "A"), "nylon": ("comp", "waltz", 54), "strings": ("comp", "pad", 46),
				"bass": ("bass", "waltz", 74), "perc": ("drums", "light", 54)}},
			"B": {"bars": 8, "prog": [3, 2, 1, 4, 3, 2, 1, 4], "rests": 0.2, "parts": {
				"clarinet": ("mel", 1, 78, "B"), "harp": ("comp", "harp", 52), "strings": ("comp", "pad", 48),
				"bass": ("bass", "waltz", 72)}},
			"A2": {"bars": 16, "prog": [0, 5, 3, 4, 0, 5, 1, 4], "rests": 0.1, "parts": {
				"flute": ("mel", 2, 84, "A"), "clarinet": ("mel", 1, 62, "A"), "nylon": ("comp", "waltz", 56),
				"harp": ("comp", "harp", 48), "bass": ("bass", "waltz", 76), "perc": ("drums", "light", 56)}},
			"outro": {"bars": 4, "prog": [3, 4, 3, 0], "parts": {
				"harp": ("comp", "harp", 54), "strings": ("comp", "pad", 46), "bass": ("bass", "waltz", 62)}},
		},
		"form": ["intro", "A", "B", "A2", "B", "A2", "outro"], "end": {"harp": 0}, "room": 60,
	},
	{
		"id": "tw_townN_lantern_inn", "mood": ["townN"], "key": "C", "mode": "mixolydian", "tempo": 116, "meter": 4, "seed": 1008,
		"inst": {"fiddle": ["fiddle", 96, 74, 45], "whistle": ["whistle", 86, 50, 50], "lute": ["lute", 92, 36, 35],
				 "accordion": ["accordion", 78, 92, 40], "bass": ["bass_nylon", 96, 64, 20]},
		"sections": {
			"intro": {"bars": 4, "prog": [0, 6, 3, 0], "parts": {
				"lute": ("comp", "strum", 64), "bass": ("bass", "root5", 74)}},
			"A": {"bars": 8, "prog": [0, 6, 3, 0, 0, 6, 4, 0], "parts": {
				"fiddle": ("mel", 1, 88, "A"), "lute": ("comp", "strum", 64), "bass": ("bass", "root5", 82),
				"perc": ("drums", "folk", 78)}},
			"B": {"bars": 8, "prog": [3, 3, 0, 0, 3, 6, 4, 4], "parts": {
				"whistle": ("mel", 2, 84, "B"), "accordion": ("comp", "pad", 52), "lute": ("comp", "strum", 58),
				"bass": ("bass", "walk", 78), "perc": ("drums", "folk", 72)}},
			"A2": {"bars": 8, "prog": [0, 6, 3, 0, 0, 6, 4, 0], "parts": {
				"fiddle": ("mel", 1, 92, "A"), "whistle": ("mel", 2, 66, "A"), "lute": ("comp", "strum", 66),
				"accordion": ("comp", "oompah", 56), "bass": ("bass", "root5", 84), "perc": ("drums", "folk", 84)}},
		},
		"form": ["intro", "A", "B", "A2", "B", "A2", "A2"], "end": {"lute": 0}, "room": 38,
	},
	# ------------------------------------------------------------------ castle
	{
		"id": "tw_castle_royal", "mood": ["castle"], "key": "D", "mode": "major", "tempo": 104, "meter": 4, "seed": 1009,
		"inst": {"trumpet": ["trumpet", 94, 60, 50], "horn": ["horn", 88, 44, 55], "strings": ["strings", 86, 70, 60],
				 "brass": ["brass", 76, 52, 50], "bass": ["contrabass", 92, 64, 35]},
		"sections": {
			"fanfare": {"bars": 4, "prog": [0, 3, 4, 0], "parts": {
				"brass": ("comp", "stabs", 76), "bass": ("bass", "root5", 78), "perc": ("drums", "march", 74)}},
			"A": {"bars": 8, "prog": [0, 3, 4, 0, 5, 3, 4, 0], "parts": {
				"trumpet": ("mel", 1, 88, "A"), "strings": ("comp", "pulse", 58), "bass": ("bass", "root5", 80),
				"perc": ("drums", "march", 72)}},
			"B": {"bars": 8, "prog": [1, 4, 0, 5, 1, 4, 3, 4], "parts": {
				"horn": ("mel", 1, 84, "B"), "strings": ("comp", "pad", 56), "bass": ("bass", "walk", 76),
				"perc": ("drums", "march", 62)}},
			"A2": {"bars": 8, "prog": [0, 3, 4, 0, 5, 3, 4, 0], "shift": 2, "parts": {
				"trumpet": ("mel", 1, 92, "A"), "horn": ("mel", 0, 66, "A"), "strings": ("comp", "pulse", 62),
				"brass": ("comp", "stabs", 60), "bass": ("bass", "root5", 84), "perc": ("drums", "march", 80)}},
		},
		"form": ["fanfare", "A", "B", "A", "B", "A2", "A2"], "room": 50,
	},
	{
		"id": "tw_castle_court_dance", "mood": ["castle"], "key": "Ab", "mode": "lydian", "tempo": 108, "meter": 3, "seed": 1010,
		"inst": {"recorder": ["recorder", 90, 56, 55], "viola": ["viola", 84, 80, 55], "harpsichord": ["harpsichord", 82, 36, 45],
				 "strings": ["strings", 70, 64, 65], "bass": ["cello", 90, 60, 35]},
		"sections": {
			"intro": {"bars": 4, "prog": [0, 1, 4, 0], "parts": {
				"harpsichord": ("comp", "waltz", 64), "bass": ("bass", "waltz", 72)}},
			"A": {"bars": 16, "prog": [0, 1, 0, 4, 0, 1, 4, 0], "parts": {
				"recorder": ("mel", 2, 86, "A"), "harpsichord": ("comp", "waltz", 62), "bass": ("bass", "waltz", 80),
				"perc": ("drums", "waltz", 64)}},
			"B": {"bars": 8, "prog": [5, 1, 4, 0, 5, 2, 1, 4], "parts": {
				"viola": ("mel", 1, 84, "B"), "strings": ("comp", "pad", 52), "harpsichord": ("comp", "waltz", 56),
				"bass": ("bass", "waltz", 76)}},
			"A2": {"bars": 16, "prog": [0, 1, 0, 4, 0, 1, 4, 0], "parts": {
				"recorder": ("mel", 2, 88, "A"), "viola": ("mel", 1, 64, "A"), "harpsichord": ("comp", "waltz", 64),
				"strings": ("comp", "pad", 48), "bass": ("bass", "waltz", 82), "perc": ("drums", "waltz", 68)}},
		},
		"form": ["intro", "A", "B", "A2", "B", "A2"], "end": {"harpsichord": 0, "strings": 0}, "room": 48,
	},
	# ------------------------------------------------------------------ shops
	{
		"id": "tw_shop_lemonade", "mood": ["shop", "lemonade"], "key": "E", "mode": "major", "tempo": 136, "meter": 4,
		"seed": 1011,
		"inst": {"clarinet": ["clarinet", 94, 58, 40], "fiddle": ["fiddle", 90, 82, 45], "banjo": ["banjo", 84, 34, 30],
				 "pizz": ["pizz", 80, 96, 40], "bass": ["bass_nylon", 96, 64, 20]},
		"sections": {
			"intro": {"bars": 4, "prog": [0, 5, 1, 4], "parts": {
				"pizz": ("comp", "oompah", 66), "bass": ("bass", "root5", 76), "perc": ("drums", "dance", 70)}},
			"A": {"bars": 8, "prog": [0, 5, 1, 4, 0, 3, 4, 0], "legato": 0.6, "parts": {
				"clarinet": ("mel", 1, 90, "A"), "banjo": ("comp", "strum", 62), "pizz": ("comp", "oompah", 56),
				"bass": ("bass", "walk", 84), "perc": ("drums", "dance", 78)}},
			"B": {"bars": 8, "prog": [3, 1, 4, 0, 3, 1, 4, 4], "legato": 0.75, "parts": {
				"fiddle": ("mel", 1, 88, "B"), "banjo": ("comp", "strum", 58), "bass": ("bass", "root5", 80),
				"perc": ("drums", "folk", 76)}},
			"A2": {"bars": 8, "prog": [0, 5, 1, 4, 0, 3, 4, 0], "legato": 0.6, "shift": 1, "parts": {
				"clarinet": ("mel", 1, 94, "A"), "fiddle": ("mel", 2, 64, "A"), "banjo": ("comp", "strum", 64),
				"pizz": ("comp", "oompah", 58), "bass": ("bass", "walk", 86), "perc": ("drums", "dance", 84)}},
			"outro": {"bars": 8, "prog": [0, 5, 1, 4, 3, 4, 0, 0], "shift": 1, "parts": {
				"pizz": ("comp", "oompah", 62), "banjo": ("comp", "strum", 58), "bass": ("bass", "root5", 78),
				"perc": ("drums", "dance", 72)}},
		},
		"form": ["intro", "A", "B", "A", "B", "A2", "A2", "outro"], "room": 28,
	},
	{
		"id": "tw_shop_general", "mood": ["shop"], "key": "Gb", "mode": "major", "tempo": 120, "meter": 3, "seed": 1012,
		"inst": {"marimba": ["marimba", 92, 56, 40], "vibes": ["vibes", 84, 80, 55], "nylon": ["nylon", 84, 36, 40],
				 "flute": ["flute", 80, 90, 55], "bass": ["fingered_bass", 92, 64, 20]},
		"sections": {
			"intro": {"bars": 4, "prog": [0, 3, 4, 0], "parts": {
				"nylon": ("comp", "waltz", 62), "bass": ("bass", "waltz", 72)}},
			"A": {"bars": 16, "prog": [0, 3, 1, 4, 0, 3, 4, 0], "parts": {
				"marimba": ("mel", 1, 88, "A"), "nylon": ("comp", "waltz", 60), "bass": ("bass", "waltz", 80),
				"perc": ("drums", "light", 66)}},
			"B": {"bars": 8, "prog": [5, 2, 3, 4, 5, 2, 1, 4], "parts": {
				"flute": ("mel", 2, 80, "B"), "vibes": ("comp", "bells", 54), "nylon": ("comp", "waltz", 56),
				"bass": ("bass", "waltz", 76), "perc": ("drums", "light", 60)}},
			"A2": {"bars": 16, "prog": [0, 3, 1, 4, 0, 3, 4, 0], "parts": {
				"marimba": ("mel", 1, 90, "A"), "vibes": ("mel", 2, 60, "A"), "nylon": ("comp", "waltz", 62),
				"bass": ("bass", "waltz", 82), "perc": ("drums", "light", 68)}},
		},
		"form": ["intro", "A", "B", "A2", "B", "A2"], "end": {"vibes": 0}, "room": 35,
	},
	# ------------------------------------------------------------------ home
	{
		"id": "tw_home_hearth", "mood": ["home"], "key": "F", "mode": "major", "tempo": 80, "meter": 4, "seed": 1013,
		"inst": {"piano": ["piano", 88, 60, 55], "clarinet": ["clarinet", 82, 80, 60], "harp": ["harp", 76, 40, 65],
				 "strings": ["slow_strings", 66, 64, 70], "bass": ["bass_nylon", 84, 64, 30]},
		"sections": {
			"intro": {"bars": 4, "prog": [0, 3, 0, 4], "parts": {
				"harp": ("comp", "harp", 58), "bass": ("bass", "long", 60)}},
			"A": {"bars": 8, "prog": [0, 2, 3, 0, 5, 3, 4, 0], "rests": 0.2, "parts": {
				"piano": ("mel", 1, 78, "A"), "harp": ("comp", "harp", 52), "strings": ("comp", "pad", 44),
				"bass": ("bass", "long", 70)}},
			"B": {"bars": 8, "prog": [3, 4, 2, 5, 1, 4, 3, 4], "rests": 0.2, "parts": {
				"clarinet": ("mel", 1, 76, "B"), "strings": ("comp", "pad", 48), "harp": ("comp", "harp", 48),
				"bass": ("bass", "root5", 66)}},
			"A2": {"bars": 8, "prog": [0, 2, 3, 0, 5, 3, 4, 0], "rests": 0.15, "parts": {
				"piano": ("mel", 1, 80, "A"), "clarinet": ("mel", 0, 58, "A"), "strings": ("comp", "pad", 48),
				"harp": ("comp", "harp", 48), "bass": ("bass", "long", 70)}},
		},
		"form": ["intro", "A", "B", "A2", "B", "A2"], "end": {"piano": 0, "strings": 0}, "room": 55,
	},
	{
		"id": "tw_home_music_box", "mood": ["home"], "key": "A", "mode": "major", "tempo": 92, "meter": 3, "seed": 1014,
		"inst": {"music_box": ["music_box", 84, 56, 60], "recorder": ["recorder", 80, 82, 60], "nylon": ["nylon", 82, 38, 45],
				 "strings": ["strings", 62, 64, 70], "bass": ["cello", 82, 60, 40]},
		"sections": {
			"intro": {"bars": 4, "prog": [0, 4, 3, 0], "parts": {
				"nylon": ("comp", "arp", 56), "bass": ("bass", "waltz", 62)}},
			"A": {"bars": 16, "prog": [0, 4, 5, 3, 0, 1, 4, 0], "rests": 0.1, "parts": {
				"music_box": ("mel", 2, 80, "A"), "nylon": ("comp", "waltz", 54), "bass": ("bass", "waltz", 70)}},
			"B": {"bars": 8, "prog": [3, 0, 3, 4, 5, 2, 3, 4], "rests": 0.15, "parts": {
				"recorder": ("mel", 1, 78, "B"), "strings": ("comp", "pad", 46), "nylon": ("comp", "arp", 50),
				"bass": ("bass", "waltz", 68)}},
			"A2": {"bars": 16, "prog": [0, 4, 5, 3, 0, 1, 4, 0], "rests": 0.1, "parts": {
				"music_box": ("mel", 2, 82, "A"), "recorder": ("mel", 1, 58, "A"), "nylon": ("comp", "waltz", 56),
				"strings": ("comp", "pad", 42), "bass": ("bass", "waltz", 72)}},
		},
		"form": ["intro", "A", "B", "A2", "B", "A2"], "end": {"music_box": 0, "nylon": 0}, "room": 50,
	},
	# ------------------------------------------------------------------ camp
	{
		"id": "tw_camp_fireside", "mood": ["camp"], "key": "G", "mode": "mixolydian", "tempo": 100, "meter": 4, "seed": 1015,
		"inst": {"ocarina": ["ocarina", 90, 56, 60], "steel": ["steel", 86, 38, 45], "fiddle": ["fiddle", 82, 84, 55],
				 "bass": ["bass_nylon", 88, 64, 25]},
		"sections": {
			"intro": {"bars": 4, "prog": [0, 6, 3, 0], "parts": {
				"steel": ("comp", "strum", 58), "bass": ("bass", "long", 62)}},
			"A": {"bars": 8, "prog": [0, 6, 3, 0, 0, 3, 6, 0], "rests": 0.1, "parts": {
				"ocarina": ("mel", 1, 84, "A"), "steel": ("comp", "strum", 58), "bass": ("bass", "root5", 74),
				"perc": ("drums", "light", 58)}},
			"B": {"bars": 8, "prog": [3, 4, 5, 3, 1, 3, 6, 4], "rests": 0.1, "parts": {
				"fiddle": ("mel", 1, 80, "B"), "steel": ("comp", "strum", 54), "bass": ("bass", "walk", 70),
				"perc": ("drums", "light", 54)}},
			"A2": {"bars": 8, "prog": [0, 6, 3, 0, 0, 3, 6, 0], "rests": 0.05, "parts": {
				"ocarina": ("mel", 1, 86, "A"), "fiddle": ("mel", 2, 60, "A"), "steel": ("comp", "strum", 60),
				"bass": ("bass", "root5", 76), "perc": ("drums", "light", 60)}},
			"outro": {"bars": 4, "prog": [3, 6, 0, 0], "parts": {
				"steel": ("comp", "strum", 52), "bass": ("bass", "long", 60)}},
		},
		"form": ["intro", "A", "B", "A2", "B", "A2", "outro"], "end": {"steel": 0}, "room": 45,
	},
	{
		"id": "tw_camp_starlight", "mood": ["camp"], "key": "E", "mode": "lydian", "tempo": 72, "meter": 3, "seed": 1016,
		"inst": {"pan_flute": ["pan_flute", 86, 58, 70], "kalimba": ["kalimba", 80, 84, 60], "nylon": ["nylon", 80, 40, 55],
				 "pad": ["pad_halo", 62, 64, 80], "bass": ["bass_nylon", 82, 64, 35]},
		"sections": {
			"intro": {"bars": 4, "prog": [0, 1, 0, 1], "parts": {
				"pad": ("comp", "pad", 50), "kalimba": ("comp", "bells", 56), "bass": ("bass", "long", 58)}},
			"A": {"bars": 8, "prog": [0, 1, 5, 0, 0, 1, 4, 0], "rests": 0.25, "legato": 1.0, "parts": {
				"pan_flute": ("mel", 1, 80, "A"), "nylon": ("comp", "arp", 50), "pad": ("comp", "pad", 44),
				"bass": ("bass", "long", 66)}},
			"B": {"bars": 8, "prog": [5, 2, 1, 4, 5, 2, 1, 4], "rests": 0.3, "parts": {
				"kalimba": ("mel", 2, 76, "B"), "pad": ("comp", "pad", 48), "nylon": ("comp", "arp", 46),
				"bass": ("bass", "long", 64)}},
			"A2": {"bars": 8, "prog": [0, 1, 5, 0, 0, 1, 4, 0], "rests": 0.2, "legato": 1.0, "parts": {
				"pan_flute": ("mel", 1, 82, "A"), "kalimba": ("mel", 2, 56, "A"), "nylon": ("comp", "arp", 52),
				"pad": ("comp", "pad", 46), "bass": ("bass", "long", 66)}},
			"outro": {"bars": 4, "prog": [0, 1, 0, 0], "parts": {
				"pad": ("comp", "pad", 46), "kalimba": ("comp", "bells", 50), "bass": ("bass", "long", 56)}},
		},
		"form": ["intro", "A", "B", "A2", "B", "A2", "outro"], "end": {"pad": 0, "nylon": 0}, "room": 70,
	},
]
