# Creator's Lemonade — project guide

A first-person fantasy dungeon crawler and open-world RPG, ported from an earlier
JavaScript version (`index.html`, `blender.js`, `giants.js` …) to **Godot 4.5**
(standard build, GDScript, Forward Plus). Player-facing docs: `README.md`.
Port history, part by part: `PORT_PLAN.md`. What's ported vs. missing: `FEATURE_AUDIT.md`.

## Layout

- `project.godot` — main scene `main.tscn` (one Node3D running `scripts/game.gd`).
  Autoloads: `DB` (`scripts/data.gd`, game data) and `Sfx` (`scripts/sfx.gd`).
- `scripts/` — all game code (~37k lines of GDScript, one file per system).
  Most scripts are built in code (`preload(...).new()`) and hold a back-reference
  `g` to the Game node. Each file starts with a `##` comment saying what it is and
  which part of the JS original it ports — read that line first.
- `data/*.json` — game content (items, weapons, mats, lands, story, talk, titans …).
- `art/` (`.webp` + `.import`), `music/` (`.ogg`) — assets. Don't hand-edit `.import` / `.uid` files.
- `tests/<name>test.gd` — automated scenario tests (one per system).
- `tools/` — `extract_art.py` (pulls art from the JS game), `export_electron_save.js`.

### Where things live

| System | Files |
|---|---|
| Core loop, dungeon floors, combat, loot, stairs | `game.gd` (largest file), `dungeon.gd`, `enemy.gd`, `extras.gd`, `puff.gd` |
| Player, movement, camera | `player.gd`, `move.gd`, `thirdp.gd`, `pad.gd` |
| Items, inventory, gear, wands | `data.gd`, `inventory.gd`, `item_draw.gd`, `figure.gd`, `wands.gd`, `blades.gd` |
| Crafting, forge, base building | `craft.gd`, `forge.gd`, `forge_ui.gd`, `base.gd` |
| Skills, levels, specializations | `skills.gd`, `spec.gd` |
| Aldmoor (start town) & stations | `town.gd`, `aldmoor.gd`, `stations.gd`, `people.gd`, `folk.gd` |
| Talking to NPCs (no AI, rule-based) | `talk.gd`, `talk_ui.gd` |
| Open world, roads, kingdoms, places | `wild.gd`, `world2.gd`, `roads.gd`, `realms.gd`, `realm_world.gd`, `realm_ui.gd`, `lands.gd`, `places.gd`, `structs.gd`, `expeditions.gd`, `worldmap.gd`, `transport.gd` |
| Special regions | `shattered.gd`, `vast.gd`, `wyrm.gd`, `king.gd`, `orrin.gd`, `deep.gd`, `divinity.gd`, `myth.gd`, `final.gd` |
| Mounts, pets, breeding, fauna | `mounts.gd`, `breed.gd`, `pets.gd`, `fauna.gd` |
| Story, quests, journal | `story.gd`, `pages.gd`, `quests.gd`, `book_ui.gd`, `cine.gd` |
| Characters, saves, settings | `chars.gd`, `saves.gd`, `settings.gd`, `settings_ui.gd`, `title.gd`, `lounge.gd`, `lef_lounge.gd` |
| Look & sound | `art.gd`, `tex.gd`, `sky.gd`, `ui_theme.gd`, `hud.gd`, `music.gd`, `sfx.gd`, `*.gdshader`, `your_art.gd` |
| Multiplayer | `net.gd`, `net_ui.gd`, `split.gd` |

## Run and test (headless, in this container)

Godot 4.5.1 is at `godot` (installed by the environment's setup script; if missing,
it comes from the official `godotengine/godot` 4.5.1-stable release).

```bash
godot --headless --path . --import              # first time in a fresh checkout (builds .godot/)
godot --headless --path . -- --basetest         # run tests/basetest.gd
godot --headless --path . -- --selftest         # full automated play-through
```

`game.gd` loads `tests/<arg>.gd` when the first user arg is `--<arg>`. Tests print
`PASS …` lines and end with `<NAME>TEST OK (0 failed)`. After changing a system, run its
test (e.g. `mounts.gd` → `--mounttest`, `talk.gd` → `--talktest`). Use a timeout
(`timeout 300 godot …`) — some tests run for minutes.

## Conventions

- Keep the existing style: tabs, typed GDScript (`var x := …`, `-> void`), `##` doc
  comments, plain-English comments that explain gameplay intent.
- Gameplay numbers usually come from the JS original; keep them unless asked to rebalance.
- Saves must stay backward compatible (tests check that old saves still load).
- Big files are normal here (`game.gd`, `structs.gd`, `stations.gd`); don't split them unasked.
- 3D assets made in Blender (5.3.1 at `blender`) go to Godot as `.glb`.

## Ruflo (memory & learning)

Ruflo is installed for project memory, not as an MCP server (kept off on purpose:
its ~400 tools would cost ~79k tokens per message). Its hooks in
`.claude/settings.json` record edits and route tasks automatically. Memory lives in
`.swarm/` and is committed, so it carries across sessions — commit it with your work.

```bash
ruflo memory search --query "mount taming"        # recall stored project knowledge
ruflo memory store --key "<topic>" --value "..."  # save a decision or finding
ruflo hooks pretrain                                # refresh after big changes
```

Use swarms only when the user asks for one or for a large multi-system job.
