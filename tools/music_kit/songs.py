"""Every song of the new soundtrack, as data for compose.py. Progressions are scale degrees (0 = I, 3 = IV, 4 = V,
5 = vi ...). parts: role -> ("mel", octave, velocity[, theme]) | ("comp", style, vel[, octave]) | ("bass", style, vel)
| ("drums", style, vel). inst: role -> [GM name, volume, pan, reverb send]."""

SONGS = [
	{
		"id": "town_sunny_square", "mood": ["town"], "key": "D", "mode": "major", "tempo": 112, "meter": 4, "seed": 11,
		"inst": {"lead": ["fiddle", 100, 70, 50], "flute": ["recorder", 90, 50, 60], "lute": ["lute", 92, 40, 40],
				 "bass": ["bass_nylon", 96, 64, 20], "harp": ["harp", 80, 90, 70]},
		"sections": {
			"intro": {"bars": 4, "prog": [0, 3, 4, 0], "parts": {"harp": ("comp", "harp", 70), "bass": ("bass", "long", 70)}},
			"A": {"bars": 8, "prog": [0, 4, 5, 3, 0, 3, 4, 0], "parts": {
				"lead": ("mel", 1, 88, "A"), "lute": ("comp", "strum", 66), "bass": ("bass", "root5", 82),
				"perc": ("drums", "folk", 80)}},
			"B": {"bars": 8, "prog": [3, 0, 3, 4, 5, 3, 1, 4], "parts": {
				"flute": ("mel", 2, 84, "B"), "lute": ("comp", "strum", 62), "harp": ("comp", "harp", 58),
				"bass": ("bass", "walk", 80), "perc": ("drums", "folk", 74)}},
			"A2": {"bars": 8, "prog": [0, 4, 5, 3, 0, 3, 4, 0], "parts": {
				"lead": ("mel", 1, 90, "A"), "flute": ("mel", 2, 70, "A"), "lute": ("comp", "strum", 68),
				"bass": ("bass", "root5", 84), "perc": ("drums", "folk", 84)}},
		},
		"form": ["intro", "A", "B", "A2", "B", "A2"],
		"end": {"harp": 0}, "room": 35,
	},
]
