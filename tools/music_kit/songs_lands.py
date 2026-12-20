"""Batch "lands": overworld travel music for Creator's Lemonade (plains, forest, frost, desert, sea, sky, night).
Data only, read by compose.py through songs.py. Ids start ld_, seeds 2000-2999."""

SONGS = [
	# ---------------------------------------------------------------- plains
	{
		"id": "ld_plains_open_road", "mood": ["plains"], "key": "G", "mode": "major", "tempo": 120, "meter": 4, "seed": 2011,
		"inst": {"lead": ["flute", 98, 72, 50], "fiddle": ["fiddle", 88, 50, 45], "guitar": ["steel", 86, 38, 35],
				 "strings": ["strings", 72, 84, 60], "bass": ["fingered_bass", 96, 64, 20]},
		"sections": {
			"intro": {"bars": 4, "prog": [0, 3, 0, 4], "parts": {"guitar": ("comp", "strum", 66), "bass": ("bass", "gallop", 70),
				"perc": ("drums", "gallop", 66)}},
			"A": {"bars": 8, "prog": [0, 4, 5, 3, 0, 4, 3, 4], "parts": {
				"lead": ("mel", 1, 90, "A"), "guitar": ("comp", "strum", 64), "strings": ("comp", "pad", 50),
				"bass": ("bass", "gallop", 82), "perc": ("drums", "gallop", 78)}},
			"B": {"bars": 8, "prog": [3, 4, 2, 5, 3, 4, 1, 4], "parts": {
				"fiddle": ("mel", 1, 88, "B"), "guitar": ("comp", "strum", 60), "strings": ("comp", "pad", 56),
				"bass": ("bass", "root5", 80), "perc": ("drums", "folk", 72)}},
			"A2": {"bars": 8, "prog": [0, 4, 5, 3, 0, 4, 3, 4], "shift": 2, "parts": {
				"lead": ("mel", 1, 94, "A"), "fiddle": ("mel", 0, 66, "A"), "guitar": ("comp", "strum", 68),
				"strings": ("comp", "pad", 58), "bass": ("bass", "gallop", 86), "perc": ("drums", "gallop", 84)}},
			"outro": {"bars": 4, "prog": [3, 4, 0, 0], "shift": 2, "parts": {"guitar": ("comp", "strum", 60),
				"strings": ("comp", "pad", 54), "bass": ("bass", "long", 72)}},
		},
		"form": ["intro", "A", "B", "A", "B", "A2", "A2", "outro"],
		"end": {"strings": 0}, "room": 35,
	},
	{
		"id": "ld_plains_golden_fields", "mood": ["plains"], "key": "F", "mode": "major", "tempo": 108, "meter": 3, "seed": 2023,
		"inst": {"lead": ["clarinet", 96, 60, 50], "accordion": ["accordion", 80, 44, 40], "harp": ["harp", 82, 88, 65],
				 "strings": ["slow_strings", 70, 74, 65], "bass": ["bass_nylon", 94, 64, 20]},
		"sections": {
			"intro": {"bars": 4, "prog": [0, 3, 4, 0], "parts": {"harp": ("comp", "harp", 70), "bass": ("bass", "waltz", 72)}},
			"A": {"bars": 16, "prog": [0, 3, 0, 4, 0, 3, 4, 0], "parts": {
				"lead": ("mel", 1, 88, "A"), "harp": ("comp", "waltz", 60), "bass": ("bass", "waltz", 82),
				"perc": ("drums", "waltz", 70)}},
			"B": {"bars": 16, "prog": [5, 3, 0, 4, 5, 1, 4, 4], "parts": {
				"accordion": ("mel", 1, 86, "B"), "strings": ("comp", "pad", 56), "harp": ("comp", "harp", 56),
				"bass": ("bass", "waltz", 80), "perc": ("drums", "waltz", 66)}},
			"A2": {"bars": 16, "prog": [0, 3, 0, 4, 0, 3, 4, 0], "shift": 1, "parts": {
				"lead": ("mel", 1, 92, "A"), "accordion": ("comp", "waltz", 58), "strings": ("comp", "pad", 54),
				"bass": ("bass", "waltz", 84), "perc": ("drums", "waltz", 74)}},
		},
		"form": ["intro", "A", "B", "A2", "B", "A2"],
		"end": {"harp": 0, "strings": 0}, "room": 45,
	},
	# ---------------------------------------------------------------- forest
	{
		"id": "ld_forest_sunlit_woods", "mood": ["forest", "verdant"], "key": "A", "mode": "mixolydian", "tempo": 104, "meter": 4,
		"seed": 2037,
		"inst": {"lead": ["recorder", 96, 66, 55], "lute": ["lute", 88, 40, 40], "dulcimer": ["dulcimer", 78, 92, 55],
				 "pad": ["pad_warm", 60, 64, 70], "bass": ["bass_nylon", 94, 64, 20]},
		"sections": {
			"intro": {"bars": 4, "prog": [0, 6, 3, 0], "parts": {"lute": ("comp", "arp", 66), "pad": ("comp", "pad", 50),
				"bass": ("bass", "long", 70)}},
			"A": {"bars": 8, "prog": [0, 6, 3, 0, 0, 6, 3, 4], "parts": {
				"lead": ("mel", 1, 88, "A"), "lute": ("comp", "arp", 62), "pad": ("comp", "pad", 48),
				"bass": ("bass", "root5", 80), "perc": ("drums", "light", 70)}},
			"B": {"bars": 8, "prog": [3, 0, 6, 3, 1, 3, 6, 0], "parts": {
				"dulcimer": ("mel", 2, 84, "B"), "lute": ("comp", "strum", 58), "pad": ("comp", "pad", 50),
				"bass": ("bass", "walk", 78), "perc": ("drums", "folk", 66)}},
			"A2": {"bars": 8, "prog": [0, 6, 3, 0, 0, 6, 3, 4], "shift": 2, "parts": {
				"lead": ("mel", 1, 92, "A"), "dulcimer": ("comp", "bells", 56), "lute": ("comp", "arp", 64),
				"bass": ("bass", "root5", 84), "perc": ("drums", "folk", 74)}},
		},
		"form": ["intro", "A", "B", "A", "B", "A2", "A2"],
		"end": {"pad": 0, "lute": 0}, "room": 45,
	},
	{
		"id": "ld_forest_misty_glade", "mood": ["forest", "verdant"], "key": "E", "mode": "dorian", "tempo": 96, "meter": 3, "seed": 2041,
		"inst": {"lead": ["ocarina", 94, 60, 65], "harp": ["harp", 84, 86, 70], "pad": ["pad_choir", 62, 50, 80],
				 "cello": ["cello", 78, 40, 55], "bass": ["contrabass", 86, 64, 30]},
		"sections": {
			"intro": {"bars": 8, "prog": [0, 3, 0, 3], "parts": {"harp": ("comp", "harp", 66), "pad": ("comp", "pad", 46),
				"bass": ("bass", "long", 62)}},
			"A": {"bars": 16, "prog": [0, 3, 0, 3, 6, 3, 0, 0], "rests": 0.2, "parts": {
				"lead": ("mel", 1, 86, "A"), "harp": ("comp", "harp", 58), "pad": ("comp", "pad", 44),
				"bass": ("bass", "waltz", 76), "perc": ("drums", "light", 54)}},
			"B": {"bars": 16, "prog": [2, 6, 3, 0, 2, 6, 3, 4], "rests": 0.15, "parts": {
				"cello": ("mel", 1, 82, "B"), "harp": ("comp", "waltz", 54), "pad": ("comp", "pad", 48),
				"bass": ("bass", "waltz", 74)}},
			"A2": {"bars": 16, "prog": [0, 3, 0, 3, 6, 3, 0, 0], "rests": 0.1, "parts": {
				"lead": ("mel", 1, 90, "A"), "cello": ("mel", 0, 60, "B"), "harp": ("comp", "harp", 60),
				"pad": ("comp", "pad", 46), "bass": ("bass", "waltz", 78), "perc": ("drums", "light", 58)}},
		},
		"form": ["intro", "A", "B", "A2"],
		"end": {"pad": 0, "harp": 0}, "room": 65,
	},
	# ---------------------------------------------------------------- frost
	{
		"id": "ld_frost_high_peaks", "mood": ["frost"], "key": "D", "mode": "dorian", "tempo": 92, "meter": 4, "seed": 2053,
		"inst": {"horn": ["horn", 100, 56, 60], "strings": ["strings", 80, 76, 65], "choir": ["choir", 66, 50, 75],
				 "flute": ["flute", 88, 84, 60], "bass": ["contrabass", 92, 64, 30]},
		"sections": {
			"intro": {"bars": 4, "prog": [0, 6, 3, 0], "parts": {"strings": ("comp", "pad", 58), "bass": ("bass", "pedal", 70),
				"perc": ("drums", "heart", 66)}},
			"A": {"bars": 8, "prog": [0, 6, 3, 0, 0, 6, 3, 4], "parts": {
				"horn": ("mel", 1, 90, "A"), "strings": ("comp", "pad", 56), "bass": ("bass", "long", 80),
				"perc": ("drums", "march", 66)}},
			"B": {"bars": 8, "prog": [2, 6, 0, 4, 2, 6, 3, 3], "parts": {
				"flute": ("mel", 2, 84, "B"), "strings": ("comp", "arp", 56), "choir": ("comp", "pad", 50),
				"bass": ("bass", "root5", 76), "perc": ("drums", "light", 64)}},
			"A2": {"bars": 8, "prog": [0, 6, 3, 0, 0, 6, 3, 4], "shift": 2, "parts": {
				"horn": ("mel", 1, 96, "A"), "flute": ("mel", 2, 64, "A"), "strings": ("comp", "ostinato", 60),
				"choir": ("comp", "pad", 54), "bass": ("bass", "root5", 84), "perc": ("drums", "march", 74)}},
		},
		"form": ["intro", "A", "B", "A", "B", "A2"],
		"end": {"strings": 0, "choir": 0}, "room": 60,
	},
	{
		"id": "ld_frost_hearthward_reel", "mood": ["frost"], "key": "C", "mode": "major", "tempo": 168, "meter": 3, "seed": 2067,
		"inst": {"lead": ["fiddle", 98, 66, 45], "whistle": ["whistle", 88, 88, 50], "horn": ["horn", 84, 46, 55],
				 "harp": ["harp", 74, 30, 55], "bass": ["bass_nylon", 94, 64, 20]},
		"sections": {
			"intro": {"bars": 4, "prog": [0, 4, 0, 4], "parts": {"horn": ("comp", "pad", 60), "bass": ("bass", "long", 70)}},
			"A": {"bars": 16, "prog": [0, 3, 0, 4, 0, 3, 4, 0], "parts": {
				"lead": ("mel", 1, 90, "A"), "harp": ("comp", "waltz", 58), "bass": ("bass", "root5", 82),
				"perc": ("drums", "jig", 80)}},
			"B": {"bars": 16, "prog": [3, 0, 4, 5, 3, 0, 1, 4], "parts": {
				"whistle": ("mel", 2, 86, "B"), "horn": ("comp", "pad", 52), "harp": ("comp", "waltz", 56),
				"bass": ("bass", "root5", 80), "perc": ("drums", "jig", 74)}},
			"A2": {"bars": 16, "prog": [0, 3, 0, 4, 0, 3, 4, 0], "shift": 2, "parts": {
				"lead": ("mel", 1, 94, "A"), "whistle": ("mel", 2, 66, "A"), "horn": ("comp", "stabs", 56),
				"bass": ("bass", "root5", 84), "perc": ("drums", "jig", 84)}},
		},
		"form": ["intro", "A", "B", "A", "B", "A2", "A2"],
		"end": {"horn": 0, "harp": 0}, "room": 40,
	},
	# ---------------------------------------------------------------- desert
	{
		"id": "ld_desert_starlit_dunes", "mood": ["desert", "night"], "key": "E", "mode": "phrygian_dom", "tempo": 84, "meter": 4,
		"seed": 2079,
		"inst": {"lead": ["shanai", 90, 60, 65], "sitar": ["sitar", 78, 38, 55], "pad": ["pad_halo", 62, 70, 80],
				 "flute": ["pan_flute", 86, 86, 65], "bass": ["fingered_bass", 86, 64, 25]},
		"sections": {
			"intro": {"bars": 4, "prog": [0, 1, 0, 0], "parts": {"pad": ("comp", "pad", 50), "sitar": ("comp", "drone", 56),
				"bass": ("bass", "pedal", 62)}},
			"A": {"bars": 8, "prog": [0, 1, 0, 3, 5, 1, 6, 0], "rests": 0.2, "parts": {
				"lead": ("mel", 1, 86, "A"), "pad": ("comp", "pad", 46), "sitar": ("comp", "drone", 54),
				"bass": ("bass", "long", 74), "perc": ("drums", "light", 58)}},
			"B": {"bars": 8, "prog": [5, 3, 1, 0, 5, 3, 6, 0], "rests": 0.15, "parts": {
				"flute": ("mel", 1, 84, "B"), "sitar": ("comp", "arp", 52), "pad": ("comp", "pad", 48),
				"bass": ("bass", "root5", 72), "perc": ("drums", "light", 60)}},
			"A2": {"bars": 8, "prog": [0, 1, 0, 3, 5, 1, 6, 0], "rests": 0.1, "parts": {
				"lead": ("mel", 1, 90, "A"), "flute": ("mel", 2, 60, "A"), "sitar": ("comp", "arp", 54),
				"pad": ("comp", "pad", 48), "bass": ("bass", "root5", 76), "perc": ("drums", "folk", 62)}},
		},
		"form": ["intro", "A", "B", "A2", "B", "A2"],
		"end": {"pad": 0}, "room": 70,
	},
	{
		"id": "ld_desert_bazaar_road", "mood": ["desert"], "key": "D", "mode": "harmonic", "tempo": 126, "meter": 4, "seed": 2083,
		"inst": {"lead": ["oboe", 96, 60, 45], "sitar": ["sitar", 82, 36, 45], "dulcimer": ["dulcimer", 80, 92, 50],
				 "strings": ["pizz", 74, 76, 40], "bass": ["fingered_bass", 96, 64, 20]},
		"sections": {
			"intro": {"bars": 4, "prog": [0, 0, 5, 4], "parts": {"dulcimer": ("comp", "arp", 66), "bass": ("bass", "drive", 70),
				"perc": ("drums", "folk", 70)}},
			"A": {"bars": 8, "prog": [0, 5, 3, 4, 0, 5, 3, 4], "parts": {
				"lead": ("mel", 1, 90, "A"), "dulcimer": ("comp", "arp", 58), "strings": ("comp", "stabs", 60),
				"bass": ("bass", "drive", 82), "perc": ("drums", "dance", 78)}},
			"B": {"bars": 8, "prog": [5, 3, 0, 4, 5, 3, 1, 4], "parts": {
				"sitar": ("mel", 1, 88, "B"), "strings": ("comp", "pulse", 56), "dulcimer": ("comp", "bells", 52),
				"bass": ("bass", "root5", 80), "perc": ("drums", "folk", 76)}},
			"A2": {"bars": 8, "prog": [0, 5, 3, 4, 0, 5, 3, 4], "shift": 2, "parts": {
				"lead": ("mel", 1, 94, "A"), "sitar": ("mel", 0, 62, "A"), "dulcimer": ("comp", "arp", 60),
				"strings": ("comp", "stabs", 62), "bass": ("bass", "drive", 86), "perc": ("drums", "dance", 84)}},
			"outro": {"bars": 4, "prog": [5, 4, 0, 0], "shift": 2, "parts": {"dulcimer": ("comp", "arp", 56),
				"bass": ("bass", "long", 70)}},
		},
		"form": ["intro", "A", "B", "A", "B", "A2", "A2", "outro"],
		"end": {"dulcimer": 0}, "room": 35,
	},
	# ---------------------------------------------------------------- sea
	{
		"id": "ld_sea_rolling_waltz", "mood": ["sea", "drowned"], "key": "G", "mode": "major", "tempo": 116, "meter": 3, "seed": 2097,
		"inst": {"lead": ["accordion", 94, 56, 45], "fiddle": ["fiddle", 90, 82, 50], "guitar": ["nylon", 80, 40, 40],
				 "pad": ["slow_strings", 60, 70, 65], "bass": ["contrabass", 92, 64, 25]},
		"sections": {
			"intro": {"bars": 4, "prog": [0, 4, 4, 0], "parts": {"guitar": ("comp", "waltz", 66), "bass": ("bass", "waltz", 74)}},
			"A": {"bars": 16, "prog": [0, 0, 3, 0, 4, 4, 0, 0], "parts": {
				"lead": ("mel", 1, 88, "A"), "guitar": ("comp", "waltz", 62), "bass": ("bass", "waltz", 82),
				"perc": ("drums", "waltz", 72)}},
			"B": {"bars": 16, "prog": [3, 3, 0, 5, 1, 4, 0, 4], "parts": {
				"fiddle": ("mel", 1, 88, "B"), "guitar": ("comp", "waltz", 58), "pad": ("comp", "pad", 50),
				"bass": ("bass", "waltz", 80), "perc": ("drums", "waltz", 68)}},
			"A2": {"bars": 16, "prog": [0, 0, 3, 0, 4, 4, 0, 0], "shift": 2, "parts": {
				"lead": ("mel", 1, 92, "A"), "fiddle": ("mel", 2, 64, "A"), "guitar": ("comp", "waltz", 64),
				"pad": ("comp", "pad", 50), "bass": ("bass", "waltz", 84), "perc": ("drums", "waltz", 76)}},
		},
		"form": ["intro", "A", "B", "A2", "B", "A2"],
		"end": {"pad": 0, "guitar": 0}, "room": 50,
	},
	{
		"id": "ld_sea_stomping_shanty", "mood": ["sea", "drowned"], "key": "A", "mode": "dorian", "tempo": 132, "meter": 4, "seed": 2101,
		"inst": {"lead": ["fiddle", 98, 72, 40], "accordion": ["accordion", 84, 40, 40], "crew": ["voice_oohs", 82, 56, 55],
				 "banjo": ["banjo", 72, 96, 35], "bass": ["tuba", 88, 64, 20]},
		"sections": {
			"intro": {"bars": 4, "prog": [0, 6, 0, 6], "parts": {"perc": ("drums", "shanty", 86), "bass": ("bass", "root5", 72)}},
			"A": {"bars": 8, "prog": [0, 6, 0, 4, 0, 6, 3, 0], "parts": {
				"lead": ("mel", 1, 92, "A"), "accordion": ("comp", "oompah", 62), "bass": ("bass", "root5", 84),
				"perc": ("drums", "shanty", 84)}},
			"B": {"bars": 8, "prog": [2, 6, 3, 0, 2, 6, 3, 4], "parts": {
				"crew": ("mel", 1, 88, "B"), "accordion": ("comp", "strum", 60), "banjo": ("comp", "pulse", 54),
				"bass": ("bass", "root5", 82), "perc": ("drums", "shanty", 80)}},
			"A2": {"bars": 8, "prog": [0, 6, 0, 4, 0, 6, 3, 0], "shift": 2, "parts": {
				"lead": ("mel", 1, 96, "A"), "crew": ("mel", 0, 66, "A"), "accordion": ("comp", "oompah", 66),
				"banjo": ("comp", "pulse", 56), "bass": ("bass", "root5", 88), "perc": ("drums", "shanty", 90)}},
			"C": {"bars": 8, "prog": [3, 6, 2, 0, 3, 6, 2, 4], "parts": {
				"crew": ("mel", 1, 84, "C"), "banjo": ("comp", "pulse", 52), "bass": ("bass", "long", 76),
				"perc": ("drums", "shanty", 76)}},
		},
		"form": ["intro", "A", "B", "A", "C", "B", "A2", "A2"],
		"end": {"accordion": 0}, "room": 30,
	},
	# ---------------------------------------------------------------- sky
	{
		"id": "ld_sky_floating_isles", "mood": ["sky"], "key": "Eb", "mode": "lydian", "tempo": 100, "meter": 4, "seed": 2113,
		"inst": {"lead": ["flute", 94, 60, 65], "celesta": ["celesta", 76, 90, 70], "harp": ["harp", 80, 36, 70],
				 "pad": ["pad_halo", 62, 64, 85], "bass": ["fingered_bass", 84, 64, 25]},
		"sections": {
			"intro": {"bars": 4, "prog": [0, 1, 0, 1], "parts": {"harp": ("comp", "arp", 64), "pad": ("comp", "pad", 48),
				"celesta": ("comp", "bells", 58)}},
			"A": {"bars": 8, "prog": [0, 1, 0, 4, 5, 1, 4, 0], "parts": {
				"lead": ("mel", 2, 88, "A"), "harp": ("comp", "arp", 58), "pad": ("comp", "pad", 46),
				"bass": ("bass", "long", 76), "perc": ("drums", "light", 58)}},
			"B": {"bars": 8, "prog": [5, 2, 1, 4, 5, 2, 1, 4], "parts": {
				"celesta": ("mel", 2, 84, "B"), "harp": ("comp", "harp", 56), "pad": ("comp", "pad", 50),
				"bass": ("bass", "root5", 74), "perc": ("drums", "light", 56)}},
			"A2": {"bars": 8, "prog": [0, 1, 0, 4, 5, 1, 4, 0], "shift": 3, "parts": {
				"lead": ("mel", 2, 92, "A"), "celesta": ("comp", "bells", 54), "harp": ("comp", "arp", 60),
				"pad": ("comp", "pad", 50), "bass": ("bass", "root5", 78), "perc": ("drums", "light", 62)}},
		},
		"form": ["intro", "A", "B", "A", "B", "A2"],
		"end": {"pad": 0, "harp": 1}, "room": 75,
	},
	{
		"id": "ld_sky_soaring_winds", "mood": ["sky"], "key": "Bb", "mode": "major", "tempo": 138, "meter": 4, "seed": 2129,
		"inst": {"lead": ["violin", 98, 64, 55], "brass": ["brass", 82, 44, 50], "strings": ["strings", 78, 84, 55],
				 "choir": ["choir", 62, 64, 75], "bass": ["contrabass", 92, 64, 25]},
		"sections": {
			"intro": {"bars": 4, "prog": [0, 3, 4, 4], "parts": {"strings": ("comp", "ostinato", 64), "bass": ("bass", "drive", 70)}},
			"A": {"bars": 8, "prog": [0, 3, 4, 5, 3, 0, 1, 4], "parts": {
				"lead": ("mel", 1, 92, "A"), "strings": ("comp", "ostinato", 58), "choir": ("comp", "pad", 46),
				"bass": ("bass", "drive", 82), "perc": ("drums", "march", 72)}},
			"B": {"bars": 8, "prog": [5, 4, 3, 0, 5, 4, 1, 4], "parts": {
				"brass": ("mel", 1, 88, "B"), "strings": ("comp", "pulse", 56), "choir": ("comp", "pad", 52),
				"bass": ("bass", "root5", 80), "perc": ("drums", "light", 72)}},
			"A2": {"bars": 8, "prog": [0, 3, 4, 5, 3, 0, 1, 4], "shift": 2, "parts": {
				"lead": ("mel", 1, 96, "A"), "brass": ("comp", "stabs", 64), "strings": ("comp", "ostinato", 62),
				"choir": ("comp", "pad", 54), "bass": ("bass", "drive", 86), "perc": ("drums", "march", 80)}},
			"outro": {"bars": 8, "prog": [3, 4, 0, 0, 3, 4, 0, 0], "shift": 2, "parts": {"choir": ("comp", "pad", 56),
				"strings": ("comp", "pad", 60), "bass": ("bass", "long", 74)}},
		},
		"form": ["intro", "A", "B", "A", "B", "A2", "A2", "outro"],
		"end": {"choir": 0, "strings": 0}, "room": 55,
	},
	# ---------------------------------------------------------------- night
	{
		"id": "ld_night_moonlit_meadow", "mood": ["night", "plains"], "key": "Ab", "mode": "major", "tempo": 92, "meter": 3, "seed": 2131,
		"inst": {"lead": ["vibes", 90, 60, 70], "music_box": ["music_box", 70, 92, 75], "pad": ["pad_warm", 62, 64, 80],
				 "harp": ["harp", 76, 36, 70], "bass": ["bass_nylon", 82, 64, 30]},
		"sections": {
			"intro": {"bars": 8, "prog": [0, 3, 0, 4], "parts": {"pad": ("comp", "pad", 46), "music_box": ("comp", "bells", 54),
				"bass": ("bass", "long", 60)}},
			"A": {"bars": 16, "prog": [0, 5, 3, 4, 0, 5, 1, 4], "rests": 0.3, "parts": {
				"lead": ("mel", 1, 80, "A"), "harp": ("comp", "waltz", 52), "pad": ("comp", "pad", 44),
				"bass": ("bass", "waltz", 70)}},
			"B": {"bars": 16, "prog": [3, 0, 1, 4, 3, 0, 5, 4], "rests": 0.25, "parts": {
				"music_box": ("mel", 2, 76, "B"), "harp": ("comp", "harp", 52), "pad": ("comp", "pad", 46),
				"bass": ("bass", "long", 68)}},
			"A2": {"bars": 16, "prog": [0, 5, 3, 4, 0, 5, 3, 0], "rests": 0.2, "parts": {
				"lead": ("mel", 1, 84, "A"), "music_box": ("comp", "bells", 50), "harp": ("comp", "waltz", 54),
				"pad": ("comp", "pad", 46), "bass": ("bass", "waltz", 72)}},
		},
		"form": ["intro", "A", "B", "A2"],
		"end": {"pad": 0, "harp": 0}, "room": 70,
	},
	{
		"id": "ld_night_lantern_stars", "mood": ["night", "forest"], "key": "F#", "mode": "pentatonic", "tempo": 76, "meter": 4,
		"seed": 2143,
		"inst": {"lead": ["pan_flute", 90, 58, 70], "kalimba": ["kalimba", 76, 88, 60], "strings": ["slow_strings", 64, 40, 75],
				 "koto": ["koto", 74, 96, 60], "bass": ["fingered_bass", 80, 64, 30]},
		"sections": {
			"intro": {"bars": 4, "prog": [0, 3, 5, 4], "parts": {"kalimba": ("comp", "arp", 58), "strings": ("comp", "pad", 46)}},
			"A": {"bars": 8, "prog": [0, 3, 5, 4, 0, 3, 1, 4], "rests": 0.25, "parts": {
				"lead": ("mel", 1, 84, "A"), "kalimba": ("comp", "arp", 52), "strings": ("comp", "pad", 44),
				"bass": ("bass", "long", 70), "perc": ("drums", "light", 46)}},
			"B": {"bars": 8, "prog": [3, 4, 5, 0, 3, 4, 1, 4], "rests": 0.2, "parts": {
				"koto": ("mel", 1, 82, "B"), "strings": ("comp", "pad", 48), "kalimba": ("comp", "bells", 50),
				"bass": ("bass", "root5", 68)}},
			"A2": {"bars": 8, "prog": [0, 3, 5, 4, 0, 3, 4, 0], "rests": 0.15, "parts": {
				"lead": ("mel", 1, 88, "A"), "koto": ("mel", 2, 58, "B"), "kalimba": ("comp", "arp", 54),
				"strings": ("comp", "pad", 48), "bass": ("bass", "long", 72), "perc": ("drums", "light", 50)}},
		},
		"form": ["intro", "A", "B", "A", "B", "A2"],
		"end": {"strings": 0, "kalimba": 1}, "room": 70,
	},
]
