"""Batch "magic": shrines, divine temple, dragon peaks, fiery realm, shattered realm, storm, chasm and the strange
lands (thunder, hour, unwritten, worldroot, dream, archive, ashen). Data for compose.py, same shape as songs.py."""

SONGS = [
	{
		"id": "mg_shrine_lantern_hall", "mood": ["shrine"], "key": "F", "mode": "major", "tempo": 72, "meter": 4, "seed": 3001,
		"inst": {"choir": ["choir", 96, 64, 80], "organ": ["organ", 78, 50, 75], "harp": ["harp", 80, 90, 70],
				 "flute": ["flute", 88, 76, 70], "bass": ["contrabass", 84, 64, 50]},
		"sections": {
			"intro": {"bars": 4, "prog": [0, 3, 0, 4], "parts": {"organ": ("comp", "pad", 60), "bass": ("bass", "pedal", 60)}},
			"A": {"bars": 8, "prog": [0, 4, 5, 3, 0, 1, 4, 0], "legato": 1.0, "parts": {
				"choir": ("mel", 1, 82, "A"), "organ": ("comp", "pad", 58), "bass": ("bass", "long", 70)}},
			"B": {"bars": 8, "prog": [5, 3, 0, 4, 5, 2, 3, 4], "rests": 0.2, "parts": {
				"flute": ("mel", 2, 80, "B"), "harp": ("comp", "harp", 62), "organ": ("comp", "pad", 50),
				"bass": ("bass", "long", 66)}},
			"A2": {"bars": 8, "prog": [0, 4, 5, 3, 0, 1, 4, 0], "legato": 1.0, "parts": {
				"choir": ("mel", 1, 86, "A"), "flute": ("mel", 2, 62, "A"), "harp": ("comp", "harp", 56),
				"organ": ("comp", "pad", 56), "bass": ("bass", "long", 72)}},
			"A3": {"bars": 8, "prog": [0, 4, 5, 3, 0, 1, 4, 0], "shift": 2, "legato": 1.0, "parts": {
				"choir": ("mel", 1, 90, "A"), "harp": ("comp", "harp", 60), "organ": ("comp", "pad", 60),
				"bass": ("bass", "long", 74)}},
			"outro": {"bars": 4, "prog": [3, 3, 0, 0], "parts": {"organ": ("comp", "pad", 54), "harp": ("comp", "bells", 50),
				"bass": ("bass", "pedal", 60)}},
		},
		"form": ["intro", "A", "B", "A2", "B", "A3", "outro"],
		"end": {"organ": 0, "choir": 1}, "room": 75,
	},
	{
		"id": "mg_shrine_still_water", "mood": ["shrine"], "key": "Eb", "mode": "lydian", "tempo": 84, "meter": 3, "seed": 3002,
		"inst": {"voice": ["voice_oohs", 92, 64, 80], "organ": ["organ", 70, 40, 70], "celesta": ["celesta", 82, 88, 70],
				 "strings": ["slow_strings", 76, 54, 70], "bass": ["cello", 82, 64, 50]},
		"sections": {
			"intro": {"bars": 4, "prog": [0, 1, 0, 1], "parts": {"celesta": ("comp", "bells", 60), "bass": ("bass", "long", 58)}},
			"A": {"bars": 8, "prog": [0, 1, 0, 4, 5, 2, 1, 0], "legato": 1.0, "parts": {
				"voice": ("mel", 1, 84, "A"), "organ": ("comp", "pad", 54), "bass": ("bass", "waltz", 70)}},
			"B": {"bars": 8, "prog": [4, 5, 1, 0, 4, 5, 1, 4], "rests": 0.25, "parts": {
				"celesta": ("mel", 2, 78, "B"), "strings": ("comp", "pad", 58), "bass": ("bass", "waltz", 66)}},
			"A2": {"bars": 8, "prog": [0, 1, 0, 4, 5, 2, 1, 0], "legato": 1.0, "parts": {
				"voice": ("mel", 1, 86, "A"), "celesta": ("comp", "waltz", 52), "strings": ("comp", "pad", 54),
				"bass": ("bass", "waltz", 70)}},
			"C": {"bars": 8, "prog": [5, 2, 1, 0, 5, 2, 4, 4], "parts": {
				"strings": ("mel", 1, 80, "C"), "organ": ("comp", "pad", 50), "celesta": ("comp", "bells", 48),
				"bass": ("bass", "long", 64)}},
			"outro": {"bars": 4, "prog": [1, 1, 0, 0], "parts": {"celesta": ("comp", "bells", 54), "organ": ("comp", "pad", 48)}},
		},
		"form": ["intro", "A", "B", "A2", "C", "A", "B", "A2", "outro"],
		"end": {"organ": 0, "celesta": 1}, "room": 70,
	},
	{
		"id": "mg_divine_golden_spire", "mood": ["divine"], "key": "A", "mode": "major", "tempo": 92, "meter": 4, "seed": 3003,
		"inst": {"choir": ["choir", 98, 64, 85], "horn": ["horn", 90, 44, 65], "strings": ["strings", 84, 80, 70],
				 "harp": ["harp", 80, 100, 70], "organ": ["pad_choir", 70, 64, 80], "bass": ["contrabass", 86, 64, 45]},
		"sections": {
			"intro": {"bars": 4, "prog": [0, 3, 5, 4], "parts": {"harp": ("comp", "harp", 66), "organ": ("comp", "pad", 56),
				"bass": ("bass", "long", 64)}},
			"A": {"bars": 8, "prog": [0, 4, 5, 3, 0, 4, 3, 4], "parts": {
				"choir": ("mel", 1, 86, "A"), "harp": ("comp", "harp", 58), "strings": ("comp", "pad", 56),
				"bass": ("bass", "long", 74)}},
			"B": {"bars": 8, "prog": [3, 4, 2, 5, 1, 4, 3, 4], "parts": {
				"horn": ("mel", 1, 88, "B"), "strings": ("comp", "arp", 60), "organ": ("comp", "pad", 50),
				"bass": ("bass", "root5", 76), "perc": ("drums", "light", 70)}},
			"A2": {"bars": 8, "prog": [0, 4, 5, 3, 0, 4, 3, 4], "parts": {
				"choir": ("mel", 1, 90, "A"), "horn": ("mel", 0, 66, "A"), "strings": ("comp", "arp", 60),
				"harp": ("comp", "harp", 56), "bass": ("bass", "root5", 78), "perc": ("drums", "light", 72)}},
			"A3": {"bars": 8, "prog": [0, 4, 5, 3, 0, 4, 3, 0], "shift": 2, "parts": {
				"choir": ("mel", 1, 94, "A"), "horn": ("comp", "pad", 60), "strings": ("comp", "arp", 64),
				"harp": ("comp", "harp", 58), "bass": ("bass", "root5", 80), "perc": ("drums", "light", 76)}},
			"outro": {"bars": 4, "prog": [3, 4, 0, 0], "parts": {"harp": ("comp", "harp", 56), "organ": ("comp", "pad", 52),
				"bass": ("bass", "long", 62)}},
		},
		"form": ["intro", "A", "B", "A2", "B", "A3", "outro"],
		"end": {"organ": 0, "strings": 0, "choir": 1}, "room": 78,
	},
	{
		"id": "mg_wyrm_crown_of_peaks", "mood": ["wyrm"], "key": "C", "mode": "mixolydian", "tempo": 104, "meter": 4, "seed": 3004,
		"inst": {"horn": ["horn", 100, 50, 60], "brass": ["brass", 86, 80, 55], "strings": ["strings", 86, 40, 60],
				 "choir": ["choir", 80, 90, 75], "timp": ["timpani", 84, 64, 50], "bass": ["contrabass", 92, 64, 40]},
		"sections": {
			"intro": {"bars": 4, "prog": [0, 6, 3, 0], "parts": {"strings": ("comp", "pad", 64), "timp": ("comp", "stabs", 70),
				"bass": ("bass", "long", 74)}},
			"A": {"bars": 8, "prog": [0, 6, 3, 0, 0, 6, 4, 4], "parts": {
				"horn": ("mel", 1, 92, "A"), "strings": ("comp", "ostinato", 64), "choir": ("comp", "pad", 52),
				"bass": ("bass", "root5", 82), "perc": ("drums", "march", 78)}},
			"B": {"bars": 8, "prog": [5, 3, 6, 0, 5, 3, 1, 4], "parts": {
				"strings": ("mel", 1, 86, "B"), "choir": ("comp", "pad", 58), "brass": ("comp", "stabs", 62),
				"bass": ("bass", "long", 78), "perc": ("drums", "battle", 70)}},
			"A2": {"bars": 8, "prog": [0, 6, 3, 0, 0, 6, 4, 0], "parts": {
				"horn": ("mel", 1, 96, "A"), "choir": ("mel", 1, 66, "A"), "strings": ("comp", "ostinato", 66),
				"brass": ("comp", "stabs", 64), "bass": ("bass", "root5", 84), "perc": ("drums", "march", 82)}},
			"A3": {"bars": 8, "prog": [0, 6, 3, 0, 0, 6, 4, 0], "shift": 2, "parts": {
				"horn": ("mel", 1, 100, "A"), "strings": ("comp", "ostinato", 68), "brass": ("comp", "stabs", 68),
				"choir": ("comp", "pad", 60), "timp": ("comp", "stabs", 70), "bass": ("bass", "root5", 86),
				"perc": ("drums", "battle", 82)}},
			"outro": {"bars": 4, "prog": [6, 3, 0, 0], "parts": {"strings": ("comp", "pad", 62), "choir": ("comp", "pad", 56),
				"bass": ("bass", "long", 70)}},
		},
		"form": ["intro", "A", "B", "A2", "B", "A2", "A3", "outro"],
		"end": {"brass": 0, "strings": 0}, "room": 60,
	},
	{
		"id": "mg_hell_ember_forge", "mood": ["hell"], "key": "E", "mode": "minor", "tempo": 144, "meter": 4, "seed": 3005,
		"inst": {"brass": ["brass", 96, 50, 45], "strings": ["strings", 90, 80, 45], "choir": ["choir", 82, 64, 65],
				 "trumpet": ["trumpet", 94, 40, 45], "taiko": ["taiko", 88, 64, 40], "bass": ["fingered_bass", 96, 64, 25]},
		"sections": {
			"intro": {"bars": 4, "prog": [0, 0, 5, 6], "parts": {"strings": ("comp", "ostinato", 70), "bass": ("bass", "drive", 80),
				"perc": ("drums", "battle", 78)}},
			"A": {"bars": 8, "prog": [0, 5, 6, 2, 0, 5, 3, 4], "parts": {
				"trumpet": ("mel", 1, 92, "A"), "strings": ("comp", "ostinato", 68), "brass": ("comp", "stabs", 66),
				"bass": ("bass", "drive", 86), "perc": ("drums", "boss", 84)}},
			"B": {"bars": 8, "prog": [3, 4, 6, 5, 3, 4, 2, 4], "parts": {
				"strings": ("mel", 1, 90, "B"), "choir": ("comp", "pad", 62), "taiko": ("comp", "stabs", 70),
				"bass": ("bass", "gallop", 82), "perc": ("drums", "battle", 82)}},
			"A2": {"bars": 8, "prog": [0, 5, 6, 2, 0, 5, 3, 4], "parts": {
				"trumpet": ("mel", 1, 96, "A"), "choir": ("mel", 1, 68, "A"), "strings": ("comp", "ostinato", 70),
				"brass": ("comp", "stabs", 70), "bass": ("bass", "drive", 88), "perc": ("drums", "boss", 88)}},
			"C": {"bars": 8, "prog": [5, 2, 6, 3, 5, 2, 4, 4], "parts": {
				"brass": ("mel", 0, 90, "C"), "strings": ("comp", "pulse", 62), "choir": ("comp", "pad", 58),
				"bass": ("bass", "root5", 82), "perc": ("drums", "gallop", 80)}},
			"A3": {"bars": 8, "prog": [0, 5, 6, 2, 0, 5, 4, 0], "shift": 2, "parts": {
				"trumpet": ("mel", 1, 98, "A"), "strings": ("comp", "ostinato", 72), "brass": ("comp", "stabs", 72),
				"choir": ("comp", "pad", 62), "bass": ("bass", "drive", 90), "perc": ("drums", "boss", 90)}},
			"outro": {"bars": 4, "prog": [5, 6, 0, 0], "parts": {"strings": ("comp", "ostinato", 66), "taiko": ("comp", "stabs", 70),
				"bass": ("bass", "drive", 82), "perc": ("drums", "battle", 84)}},
		},
		"form": ["intro", "A", "B", "A2", "C", "B", "A2", "A3", "outro"],
		"end": {"brass": 0, "strings": 0}, "room": 45,
	},
	{
		"id": "mg_shattered_drift", "mood": ["shattered"], "key": "G", "mode": "lydian", "tempo": 120, "meter": 3, "seed": 3006,
		"inst": {"celesta": ["celesta", 92, 50, 75], "vibes": ["vibes", 88, 80, 75], "halo": ["pad_halo", 74, 64, 85],
				 "flute": ["flute", 86, 90, 70], "bass": ["fingered_bass", 84, 64, 35]},
		"sections": {
			"intro": {"bars": 4, "prog": [0, 1, 0, 1], "parts": {"halo": ("comp", "pad", 58), "vibes": ("comp", "bells", 60)}},
			"A": {"bars": 8, "prog": [0, 1, 6, 4, 0, 1, 5, 4], "parts": {
				"celesta": ("mel", 2, 86, "A"), "halo": ("comp", "pad", 54), "vibes": ("comp", "waltz", 52),
				"bass": ("bass", "waltz", 76), "perc": ("drums", "light", 60)}},
			"B": {"bars": 8, "prog": [5, 1, 2, 5, 6, 1, 4, 4], "rests": 0.2, "parts": {
				"flute": ("mel", 1, 84, "B"), "vibes": ("comp", "arp", 56), "halo": ("comp", "pad", 50),
				"bass": ("bass", "long", 72)}},
			"A2": {"bars": 8, "prog": [0, 1, 6, 4, 0, 1, 5, 4], "parts": {
				"celesta": ("mel", 2, 88, "A"), "flute": ("mel", 1, 64, "A"), "vibes": ("comp", "waltz", 54),
				"halo": ("comp", "pad", 52), "bass": ("bass", "waltz", 78), "perc": ("drums", "light", 64)}},
			"A3": {"bars": 8, "prog": [0, 1, 6, 4, 0, 1, 4, 0], "shift": 3, "parts": {
				"celesta": ("mel", 2, 90, "A"), "vibes": ("comp", "arp", 56), "halo": ("comp", "pad", 54),
				"bass": ("bass", "waltz", 78), "perc": ("drums", "light", 66)}},
			"outro": {"bars": 4, "prog": [1, 1, 0, 0], "parts": {"vibes": ("comp", "bells", 56), "halo": ("comp", "pad", 50)}},
		},
		"form": ["intro", "A", "B", "A2", "B", "A", "B", "A2", "A3", "outro"],
		"end": {"halo": 0, "celesta": 1}, "room": 75,
	},
	{
		"id": "mg_storm_high_gale", "mood": ["storm"], "key": "A", "mode": "minor", "tempo": 152, "meter": 4, "seed": 3007,
		"inst": {"horn": ["horn", 98, 50, 55], "tremolo": ["tremolo", 82, 80, 55], "strings": ["strings", 88, 40, 50],
				 "brass": ["brass", 86, 70, 50], "choir": ["choir", 76, 64, 70], "bass": ["contrabass", 94, 64, 35]},
		"sections": {
			"intro": {"bars": 4, "prog": [0, 0, 6, 6], "parts": {"tremolo": ("comp", "pad", 66), "bass": ("bass", "gallop", 78),
				"perc": ("drums", "gallop", 74)}},
			"A": {"bars": 8, "prog": [0, 6, 5, 4, 0, 6, 3, 4], "parts": {
				"horn": ("mel", 0, 94, "A"), "strings": ("comp", "ostinato", 68), "tremolo": ("comp", "pad", 52),
				"bass": ("bass", "gallop", 84), "perc": ("drums", "gallop", 82)}},
			"B": {"bars": 8, "prog": [5, 2, 6, 3, 5, 2, 4, 4], "parts": {
				"strings": ("mel", 1, 90, "B"), "brass": ("comp", "stabs", 68), "choir": ("comp", "pad", 58),
				"bass": ("bass", "drive", 84), "perc": ("drums", "battle", 82)}},
			"A2": {"bars": 8, "prog": [0, 6, 5, 4, 0, 6, 3, 4], "parts": {
				"horn": ("mel", 0, 98, "A"), "choir": ("mel", 1, 66, "A"), "strings": ("comp", "ostinato", 70),
				"brass": ("comp", "stabs", 66), "bass": ("bass", "gallop", 86), "perc": ("drums", "gallop", 86)}},
			"C": {"bars": 8, "prog": [2, 6, 3, 0, 2, 6, 4, 4], "parts": {
				"brass": ("mel", 0, 88, "C"), "tremolo": ("comp", "pad", 58), "strings": ("comp", "pulse", 60),
				"bass": ("bass", "root5", 80), "perc": ("drums", "march", 76)}},
			"A3": {"bars": 8, "prog": [0, 6, 5, 4, 0, 6, 4, 0], "shift": 2, "parts": {
				"horn": ("mel", 0, 100, "A"), "strings": ("comp", "ostinato", 72), "brass": ("comp", "stabs", 70),
				"choir": ("comp", "pad", 60), "bass": ("bass", "gallop", 88), "perc": ("drums", "battle", 88)}},
			"outro": {"bars": 4, "prog": [6, 4, 0, 0], "parts": {"tremolo": ("comp", "pad", 62), "bass": ("bass", "gallop", 80),
				"perc": ("drums", "gallop", 80)}},
		},
		"form": ["intro", "A", "B", "A2", "C", "B", "A2", "A3", "outro"],
		"end": {"brass": 0, "strings": 0}, "room": 50,
	},
	{
		"id": "mg_chasm_far_below", "mood": ["chasm"], "key": "B", "mode": "dorian", "tempo": 80, "meter": 4, "seed": 3008,
		"inst": {"flute": ["flute", 90, 60, 80], "choir": ["pad_choir", 76, 64, 85], "cello": ["cello", 86, 44, 65],
				 "harp": ["harp", 78, 92, 75], "bass": ["contrabass", 82, 64, 55]},
		"sections": {
			"intro": {"bars": 4, "prog": [0, 3, 0, 3], "parts": {"choir": ("comp", "drone", 66), "bass": ("bass", "pedal", 62),
				"perc": ("drums", "heart", 62)}},
			"A": {"bars": 8, "prog": [0, 3, 6, 2, 0, 3, 4, 0], "rests": 0.2, "parts": {
				"flute": ("mel", 1, 86, "A"), "choir": ("comp", "pad", 54), "harp": ("comp", "harp", 56),
				"bass": ("bass", "long", 70), "perc": ("drums", "sparse", 66)}},
			"B": {"bars": 8, "prog": [2, 6, 3, 0, 2, 6, 4, 4], "parts": {
				"cello": ("mel", 0, 84, "B"), "choir": ("comp", "pad", 56), "harp": ("comp", "bells", 50),
				"bass": ("bass", "long", 68), "perc": ("drums", "heart", 64)}},
			"A2": {"bars": 8, "prog": [0, 3, 6, 2, 0, 3, 4, 0], "rests": 0.15, "parts": {
				"flute": ("mel", 1, 88, "A"), "cello": ("mel", 0, 62, "A"), "choir": ("comp", "pad", 56),
				"harp": ("comp", "harp", 58), "bass": ("bass", "long", 72), "perc": ("drums", "sparse", 68)}},
			"outro": {"bars": 4, "prog": [3, 6, 0, 0], "parts": {"choir": ("comp", "drone", 60), "harp": ("comp", "bells", 50),
				"bass": ("bass", "pedal", 58)}},
		},
		"form": ["intro", "A", "B", "A2", "B", "A2", "outro"],
		"end": {"choir": 0, "harp": 1}, "room": 80,
	},
	{
		"id": "mg_thunder_peaks_march", "mood": ["thunder"], "key": "E", "mode": "dorian", "tempo": 132, "meter": 4, "seed": 3009,
		"inst": {"horn": ["horn", 98, 54, 55], "trumpet": ["trumpet", 88, 84, 50], "strings": ["strings", 86, 40, 55],
				 "timp": ["timpani", 86, 64, 45], "bass": ["contrabass", 92, 64, 35]},
		"sections": {
			"intro": {"bars": 4, "prog": [0, 3, 0, 6], "parts": {"timp": ("comp", "stabs", 76), "strings": ("comp", "pad", 60),
				"bass": ("bass", "long", 72), "perc": ("drums", "march", 74)}},
			"A": {"bars": 8, "prog": [0, 3, 6, 0, 0, 3, 6, 0], "parts": {
				"horn": ("mel", 1, 92, "A"), "strings": ("comp", "ostinato", 66), "bass": ("bass", "root5", 82),
				"perc": ("drums", "march", 80)}},
			"B": {"bars": 8, "prog": [2, 3, 4, 3, 2, 6, 4, 4], "parts": {
				"trumpet": ("mel", 1, 90, "B"), "strings": ("comp", "pulse", 62), "timp": ("comp", "stabs", 70),
				"bass": ("bass", "drive", 82), "perc": ("drums", "battle", 80)}},
			"A2": {"bars": 8, "prog": [0, 3, 6, 0, 0, 3, 6, 0], "parts": {
				"horn": ("mel", 1, 96, "A"), "trumpet": ("mel", 1, 66, "A"), "strings": ("comp", "ostinato", 68),
				"timp": ("comp", "stabs", 70), "bass": ("bass", "root5", 84), "perc": ("drums", "march", 84)}},
			"A3": {"bars": 8, "prog": [0, 3, 6, 0, 0, 3, 4, 0], "shift": 2, "parts": {
				"horn": ("mel", 1, 100, "A"), "trumpet": ("comp", "stabs", 64), "strings": ("comp", "ostinato", 70),
				"timp": ("comp", "stabs", 74), "bass": ("bass", "drive", 86), "perc": ("drums", "battle", 86)}},
			"outro": {"bars": 4, "prog": [6, 3, 0, 0], "parts": {"strings": ("comp", "pad", 62), "timp": ("comp", "stabs", 74),
				"bass": ("bass", "long", 72), "perc": ("drums", "march", 78)}},
		},
		"form": ["intro", "A", "B", "A2", "B", "A2", "B", "A3", "outro"],
		"end": {"strings": 0, "horn": 0}, "room": 55,
	},
	{
		"id": "mg_hour_clockwork", "mood": ["hour"], "key": "D", "mode": "major", "tempo": 126, "meter": 4, "seed": 3010,
		"inst": {"box": ["music_box", 94, 60, 55], "celesta": ["celesta", 86, 90, 60], "pizz": ["pizz", 84, 40, 45],
				 "clarinet": ["clarinet", 86, 76, 50], "bass": ["bassoon", 84, 64, 35]},
		"sections": {
			"intro": {"bars": 4, "prog": [0, 4, 0, 4], "parts": {"pizz": ("comp", "pulse", 66), "perc": ("drums", "light", 66)}},
			"A": {"bars": 8, "prog": [0, 3, 1, 4, 0, 3, 4, 0], "parts": {
				"box": ("mel", 2, 88, "A"), "pizz": ("comp", "pulse", 62), "bass": ("bass", "root5", 78),
				"perc": ("drums", "light", 70)}},
			"B": {"bars": 8, "prog": [5, 1, 4, 0, 5, 1, 6, 4], "parts": {
				"clarinet": ("mel", 1, 86, "B"), "celesta": ("comp", "arp", 56), "pizz": ("comp", "oompah", 60),
				"bass": ("bass", "walk", 76), "perc": ("drums", "light", 66)}},
			"A2": {"bars": 8, "prog": [0, 3, 1, 4, 0, 3, 4, 0], "parts": {
				"box": ("mel", 2, 90, "A"), "clarinet": ("mel", 1, 64, "A"), "celesta": ("comp", "arp", 54),
				"pizz": ("comp", "pulse", 62), "bass": ("bass", "root5", 80), "perc": ("drums", "light", 72)}},
			"A3": {"bars": 8, "prog": [0, 3, 1, 4, 0, 3, 4, 0], "shift": 2, "parts": {
				"box": ("mel", 2, 92, "A"), "celesta": ("mel", 2, 66, "A"), "pizz": ("comp", "pulse", 64),
				"bass": ("bass", "walk", 80), "perc": ("drums", "light", 74)}},
			"outro": {"bars": 4, "prog": [3, 4, 0, 0], "parts": {"celesta": ("comp", "bells", 60), "pizz": ("comp", "pulse", 56)}},
		},
		"form": ["intro", "A", "B", "A2", "B", "A2", "A3", "outro"],
		"end": {"box": 1, "pizz": 0}, "room": 40,
	},
	{
		"id": "mg_unwritten_void", "mood": ["unwritten"], "key": "Ab", "mode": "lydian", "tempo": 66, "meter": 4, "seed": 3011,
		"inst": {"vibes": ["vibes", 90, 56, 85], "halo": ["pad_halo", 78, 64, 85], "warm": ["pad_warm", 74, 40, 80],
				 "voice": ["voice_oohs", 82, 90, 85], "bass": ["fingered_bass", 80, 64, 50]},
		"sections": {
			"intro": {"bars": 4, "prog": [0, 1, 0, 1], "parts": {"halo": ("comp", "pad", 58), "bass": ("bass", "pedal", 56)}},
			"A": {"bars": 8, "prog": [0, 1, 5, 4, 0, 1, 2, 0], "rests": 0.4, "parts": {
				"vibes": ("mel", 1, 84, "A"), "halo": ("comp", "pad", 54), "bass": ("bass", "long", 64)}},
			"B": {"bars": 8, "prog": [5, 2, 1, 0, 5, 2, 1, 4], "legato": 1.0, "parts": {
				"voice": ("mel", 1, 80, "B"), "warm": ("comp", "pad", 54), "vibes": ("comp", "bells", 48),
				"bass": ("bass", "long", 62)}},
			"A2": {"bars": 8, "prog": [0, 1, 5, 4, 0, 1, 4, 0], "rests": 0.35, "parts": {
				"vibes": ("mel", 1, 86, "A"), "voice": ("mel", 1, 58, "A"), "halo": ("comp", "pad", 54),
				"warm": ("comp", "arp", 44), "bass": ("bass", "long", 66)}},
			"outro": {"bars": 4, "prog": [1, 1, 0, 0], "parts": {"halo": ("comp", "pad", 52), "vibes": ("comp", "bells", 46)}},
		},
		"form": ["intro", "A", "B", "A2", "B", "A2", "outro"],
		"end": {"halo": 0}, "room": 80,
	},
	{
		"id": "mg_worldroot_mire", "mood": ["worldroot"], "key": "F", "mode": "mixolydian", "tempo": 100, "meter": 4, "seed": 3012,
		"inst": {"pipe": ["pan_flute", 92, 54, 55], "marimba": ["marimba", 86, 80, 40], "kalimba": ["kalimba", 82, 36, 45],
				 "bassoon": ["bassoon", 84, 70, 40], "bass": ["bass_nylon", 92, 64, 25]},
		"sections": {
			"intro": {"bars": 4, "prog": [0, 6, 0, 6], "parts": {"kalimba": ("comp", "arp", 64), "bass": ("bass", "root5", 72),
				"perc": ("drums", "folk", 64)}},
			"A": {"bars": 8, "prog": [0, 5, 6, 3, 0, 5, 6, 0], "parts": {
				"pipe": ("mel", 1, 88, "A"), "marimba": ("comp", "pulse", 60), "bass": ("bass", "root5", 82),
				"perc": ("drums", "folk", 74)}},
			"B": {"bars": 8, "prog": [3, 4, 5, 3, 1, 4, 6, 4], "parts": {
				"bassoon": ("mel", 0, 86, "B"), "kalimba": ("comp", "arp", 58), "marimba": ("comp", "oompah", 56),
				"bass": ("bass", "walk", 78), "perc": ("drums", "folk", 70)}},
			"A2": {"bars": 8, "prog": [0, 5, 6, 3, 0, 5, 6, 0], "parts": {
				"pipe": ("mel", 1, 90, "A"), "marimba": ("mel", 1, 62, "A"), "kalimba": ("comp", "arp", 56),
				"bass": ("bass", "root5", 84), "perc": ("drums", "folk", 78)}},
			"A3": {"bars": 8, "prog": [0, 5, 6, 3, 0, 5, 4, 0], "shift": 2, "parts": {
				"pipe": ("mel", 1, 92, "A"), "marimba": ("comp", "pulse", 62), "kalimba": ("comp", "arp", 56),
				"bass": ("bass", "walk", 84), "perc": ("drums", "folk", 80)}},
			"outro": {"bars": 4, "prog": [6, 3, 0, 0], "parts": {"kalimba": ("comp", "arp", 58), "bass": ("bass", "long", 70)}},
		},
		"form": ["intro", "A", "B", "A2", "B", "A2", "A3", "outro"],
		"end": {"marimba": 0, "kalimba": 1}, "room": 35,
	},
	{
		"id": "mg_dream_waltz", "mood": ["dream"], "key": "Db", "mode": "major", "tempo": 96, "meter": 3, "seed": 3013,
		"inst": {"celesta": ["celesta", 92, 54, 75], "harp": ["harp", 84, 86, 75], "strings": ["slow_strings", 80, 40, 75],
				 "flute": ["flute", 86, 76, 70], "bass": ["contrabass", 80, 64, 50]},
		"sections": {
			"intro": {"bars": 4, "prog": [0, 3, 0, 4], "parts": {"harp": ("comp", "harp", 64), "bass": ("bass", "waltz", 62)}},
			"A": {"bars": 8, "prog": [0, 5, 3, 4, 0, 5, 1, 4], "parts": {
				"celesta": ("mel", 2, 86, "A"), "harp": ("comp", "waltz", 56), "strings": ("comp", "pad", 50),
				"bass": ("bass", "waltz", 72), "perc": ("drums", "waltz", 54)}},
			"B": {"bars": 8, "prog": [3, 2, 5, 0, 3, 2, 1, 4], "parts": {
				"flute": ("mel", 1, 84, "B"), "harp": ("comp", "harp", 58), "strings": ("comp", "pad", 52),
				"bass": ("bass", "waltz", 70)}},
			"A2": {"bars": 8, "prog": [0, 5, 3, 4, 0, 5, 4, 0], "parts": {
				"celesta": ("mel", 2, 88, "A"), "flute": ("mel", 1, 60, "A"), "harp": ("comp", "waltz", 56),
				"strings": ("comp", "pad", 52), "bass": ("bass", "waltz", 72), "perc": ("drums", "waltz", 56)}},
			"C": {"bars": 8, "prog": [5, 1, 4, 0, 5, 1, 3, 4], "legato": 1.0, "parts": {
				"strings": ("mel", 1, 82, "C"), "harp": ("comp", "harp", 54), "bass": ("bass", "waltz", 68)}},
			"A3": {"bars": 8, "prog": [0, 5, 3, 4, 0, 5, 4, 0], "shift": 2, "parts": {
				"celesta": ("mel", 2, 90, "A"), "harp": ("comp", "harp", 58), "strings": ("comp", "pad", 54),
				"bass": ("bass", "waltz", 72), "perc": ("drums", "waltz", 56)}},
			"outro": {"bars": 4, "prog": [3, 3, 0, 0], "parts": {"harp": ("comp", "harp", 54), "strings": ("comp", "pad", 48)}},
		},
		"form": ["intro", "A", "B", "A2", "C", "B", "A3", "outro"],
		"end": {"strings": 0, "celesta": 1}, "room": 72,
	},
	{
		"id": "mg_archive_quiet_stacks", "mood": ["archive"], "key": "Bb", "mode": "major", "tempo": 88, "meter": 4, "seed": 3014,
		"inst": {"harpsi": ["harpsichord", 84, 44, 45], "clarinet": ["clarinet", 90, 70, 55], "recorder": ["recorder", 86, 90, 55],
				 "viola": ["viola", 72, 30, 55], "bass": ["pizz", 86, 64, 35]},
		"sections": {
			"intro": {"bars": 4, "prog": [0, 3, 4, 0], "parts": {"harpsi": ("comp", "arp", 64), "bass": ("bass", "long", 62)}},
			"A": {"bars": 8, "prog": [0, 5, 1, 4, 0, 5, 3, 4], "parts": {
				"clarinet": ("mel", 1, 86, "A"), "harpsi": ("comp", "arp", 58), "bass": ("bass", "walk", 74)}},
			"B": {"bars": 8, "prog": [3, 0, 1, 4, 2, 5, 1, 4], "parts": {
				"recorder": ("mel", 2, 84, "B"), "harpsi": ("comp", "arp", 56), "viola": ("comp", "pad", 50),
				"bass": ("bass", "walk", 72), "perc": ("drums", "light", 54)}},
			"A2": {"bars": 8, "prog": [0, 5, 1, 4, 0, 5, 4, 0], "parts": {
				"clarinet": ("mel", 1, 88, "A"), "recorder": ("mel", 2, 60, "A"), "harpsi": ("comp", "arp", 58),
				"viola": ("comp", "pad", 48), "bass": ("bass", "walk", 76), "perc": ("drums", "light", 56)}},
			"outro": {"bars": 4, "prog": [3, 4, 0, 0], "parts": {"harpsi": ("comp", "arp", 56), "viola": ("comp", "pad", 46),
				"bass": ("bass", "long", 62)}},
		},
		"form": ["intro", "A", "B", "A2", "B", "A2", "outro"],
		"end": {"harpsi": 0, "viola": 0}, "room": 45,
	},
	{
		"id": "mg_ashen_embers_bloom", "mood": ["ashen"], "key": "E", "mode": "minor", "tempo": 86, "meter": 4, "seed": 3015,
		"inst": {"oboe": ["oboe", 90, 56, 60], "guitar": ["nylon", 84, 80, 45], "cello": ["cello", 84, 40, 55],
				 "strings": ["strings", 74, 64, 65], "ocarina": ["ocarina", 86, 90, 60], "bass": ["contrabass", 84, 64, 40]},
		"sections": {
			"intro": {"bars": 4, "prog": [0, 5, 2, 6], "parts": {"guitar": ("comp", "arp", 62), "bass": ("bass", "long", 62)}},
			"A": {"bars": 8, "prog": [0, 5, 6, 2, 0, 5, 3, 4], "rests": 0.15, "parts": {
				"oboe": ("mel", 1, 86, "A"), "guitar": ("comp", "arp", 58), "bass": ("bass", "long", 72)}},
			"B": {"bars": 8, "prog": [2, 6, 5, 2, 3, 0, 3, 4], "parts": {
				"ocarina": ("mel", 1, 84, "B"), "guitar": ("comp", "arp", 56), "strings": ("comp", "pad", 52),
				"bass": ("bass", "root5", 74), "perc": ("drums", "light", 56)}},
			"A2": {"bars": 8, "prog": [0, 5, 6, 2, 0, 5, 3, 4], "parts": {
				"oboe": ("mel", 1, 88, "A"), "cello": ("mel", 0, 62, "A"), "guitar": ("comp", "arp", 56),
				"strings": ("comp", "pad", 50), "bass": ("bass", "root5", 76), "perc": ("drums", "light", 58)}},
			"B2": {"bars": 8, "prog": [2, 6, 5, 2, 3, 6, 2, 2], "shift": 2, "parts": {
				"ocarina": ("mel", 1, 88, "B"), "oboe": ("mel", 1, 60, "B"), "guitar": ("comp", "arp", 58),
				"strings": ("comp", "pad", 56), "bass": ("bass", "root5", 78), "perc": ("drums", "light", 60)}},
			"outro": {"bars": 4, "prog": [5, 6, 2, 2], "parts": {"guitar": ("comp", "arp", 56), "strings": ("comp", "pad", 48),
				"bass": ("bass", "long", 62)}},
		},
		"form": ["intro", "A", "B", "A2", "B", "A2", "B2", "outro"],
		"end": {"strings": 0, "guitar": 1}, "room": 55,
	},
]
