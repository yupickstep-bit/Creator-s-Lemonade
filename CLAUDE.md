# Creator's Lemonade — project guide

A first-person fantasy dungeon crawler and open-world RPG, ported from an earlier
JavaScript version (`index.html`, `blender.js`, `giants.js` …) to **Godot 4.5**
(standard build, GDScript, Forward Plus). Player-facing docs: `README.md`.
Port history, part by part: `PORT_PLAN.md`. What's ported vs. missing: `FEATURE_AUDIT.md`.

## Owner's ground rules (from `docs/Update_Spec.md` §0 — always follow)

- **Security:** the game never gets unrestricted access to run arbitrary code, edit project files, run
  commands or change arbitrary game data. Use a controlled system of approved game actions. Dialogue must
  never directly run game actions.
- **No AI:** no AI model or external AI API in the game, and nothing that needs internet access.
- **Lore:** never silently rewrite established facts.
- **Original art only:** Dark and Darker is visual inspiration only (grim, torchlit, worn) — never copy it.
- **Ask first:** if a design decision could significantly affect existing gameplay or save data, explain it
  and ask the owner before doing it.
- **Art is made here (owner's change, 19 Dec 2026; replaces the old "art handoff" rule):** do NOT end replies with
  `ART HANDOFF` blocks any more. When code needs art (models, textures, icons, UI art), make it in this workspace
  with the owner's own pipeline: Blender scripts and 2D painters in `tools/art_kit/scripts/`, method and conventions
  in `docs/Art_Pipeline_Summary.md` (metres, +Y up, tiers Potato/Light/Full/High, textures high/medium/low, own
  models only, check a rendered sheet before shipping, say honestly what is weak). New build scripts go in
  `tools/art_kit/scripts/` too. Blender is at `blender` (run `blender -b --python <script> -- <args>`).
- **Saves:** old saves must keep loading. Keep internal ids and save keys when renaming; change display names only.
- **Anelse Blades, never "Shardblades"** (owner, 22 Dec 2026): Fallen / Waking Anelse Blade on screen; the kind keys
  (`dead`, `living`, `honor`, `one`) and `sb` ids stay. None fall anywhere until floor 10 of the Depths is reached
  (`Blades.too_early`, `data/monsters.json` `_tune.blade_floor`).
- **The game's stories are its own** (owner, 23 Dec 2026): no name from the Stormlight books in them. Motes (sparks from the fire Anelse forged in), their ten
  Choirs, vows, Graces, Riftlight, Wardplate, Riftstorms; the old words
  (`spren`, `ideal`, `SURGE`, `highstorm`) live on only as keys. All 40 Fallen blades circle one mystery, the Day of Setting Down (RLORE
  chapter V): the motes all tired in one day, nobody remembers why, and no story may explain it. A story says of a sword
  only what its model shows (`design` in items_catalog.json lists rings, crowns and tassels that were never built). Old saves' gear is renamed in `Saves.OLD_NAMES`. `--deeptest`.
  The shape of the blades' story is still close to those books: the owner was asked and keeps it (23 Dec 2026), and with it the credit line on
  the blades' page.
  The Yornlands (were the Shattered Plains, key `shattered`; a yorn is an old wound that aches before bad weather): ten houses of
  shepherds fought over yornhearts (key `gemheart`), because one keeps a camp warm for a year and only grass and scrub grow there; the
  Tenfold Pact shared them out until a winter with nine. Then came two crowns (below, "The two kingdoms"); the houses are history, four knelt
  to the Queen, six to the High King (`docs/Story_Changes.md`). The storyline is still "The War of Ten Banners". The Chasmborn (meta `void`) are
  what fell into the chasms and was not looked for: leftovers, nobody's army, never up on the plateaus; the Rift-Eye comes up in one of them.
  Older saves know the old names:
  `Shattered.talk_key`, `Saves.OLD_NAMES` (whole names only: a player may have named a blade), `Saves.fix_words` (every key of the save that
  keeps a sentence is in `load_prog`'s list; a new one belongs there). "Void Shard" is the Chasm Shard, because Riftshard is the Riftbreach's
  stone. `--shatteredtest`, `--talktest`.
- TUNE numbers in the spec are starting values: keep them in `data/*.json`, not in code.

The full list of requested updates is `docs/Update_Spec.md`. Treat it as the roadmap, and check what the
game already does before building any part of it (some may already exist under older names or keys).
Queued after it: `docs/Dungeon_Rework_Plan.md` (generative ranked gates). It requires a check-in with the owner
after every phase. Phase 0 (no-code discovery) is `docs/dungeon-discovery.md`, with the owner's answers at its end;
where the plan and the spec's §3 "Dungeon gates" differ, the plan's numbers win.
- Phase 1 (done): the five kingdom dungeons are off behind `Realms.USE_LEGACY_DUNGEONS`; old saves migrate in
  `Realms.migrate_legacy`; `--layouttest` guards the world layout.
- Phase 2 (done): ranked gates open in the wild (`scripts/gates.gd`, data `data/gates/ranks.json` + `themes.json`,
  save key `prog.gate`, shared by a slot's characters; `--gatetest`, pictures `--gateshots`).
- Phase 3 (done): the dungeon behind a gate. `scripts/gate_gen.gd` (`GateGen.layout`, seed-only room graph, shape in
  `data/gates/layout.json`) feeds `Dungeon.load_layout`; `Gates.enter/leave` run it as a cave (`g.cave.gate = id`);
  kills/chests are kept on the gate (`dead`, `opened`); the master's death clears it. `--gatedungeontest`.
- Phase 4 (done): who is inside (`data/gates/foes.json`): the theme's monsters with level rising by room depth,
  elites with 1-3 data-defined modifiers (`Gates.make_elite`; `game.hit` reads meta `taken`), each theme's named
  master (`Gates.boss_def`: themes.json `boss` + `boss_base` fighting style, model by name in `enemy_models.json`),
  minions (B+), phases (A: 2, S: 3), GATE CLEARED banner and reward chests. `--gatefoetest`.
- Phase 5 (done): rewards (`data/gates/materials.json`). 21 gate materials (`b: "gate"`, ids `gate.<line>.<t>`,
  registered by `Gates.setup_mats` from `Craft._ready`; each copies crafting behaviour from an existing material via
  `like`). Inside a gate all loot comes from the gate's tables, rolled from `gate.seed` + the source id
  (`Gates.roll_loot` / `roll_clear` / `_pay`): kills (`on_kill`), chests (`open_chest`), ore seams in mining rooms
  (`mine`, needs a Pickaxe; pickup kind `"ore"`), first-clear bonuses (`prog.gate.firsts`), red x1.5, and a double
  dungeon's hidden master in a forced secret room. The clear's coins, EXP and first-clear bonus are paid as the
  master falls. `Gates.sim_clear` + `--gateloottest` print averages for tuning. New gates carry `gen` (`Gates.GEN`):
  bump it when a change would rebuild an already-open gate differently, and keep the old build for older gates.
- Phase 6 (done): gate breaks (`ranks.json` `break`; setting `gateBreaks`). An unbeaten gate whose time runs out
  goes to state `broken` (`Gates.break_gate`): its theme's monsters (meta `gbreak`) are brought out around it while
  you are near (`_break_tick`), only kills lower the saved `brk_left`, the last kill pays the `break` table
  (`break_kill`). Map and minimap mark it; guards fight them. No town attacks (the game has no such system).
  `--gatebreaktest`.
- Phase 7 (done): gate UI. HUD: `Gates.title()` counts rooms (`q.been`), the master's bar is notched at its phases
  (`phase_marks`), the minimap marks the ways out and the master's hall, the clear screen (`draw_card`, tally in
  `q.stats`, shown `ranks.json` `clear_card_s` seconds). Journal (J) has a Gates tab (`Gates.draw_list`: Hunter rank =
  Guild rank, totals, last clear `prog.gate.last`, gates standing and broken). Achievements from `ranks.json`
  `achievements` (life keys `gates`, `gateS`, `breaks`). `Gates.reset()` runs on title/new/continue. `--gateuitest`;
  pictures `--gaterewardshots`. Gate clears pay Guild points (`ranks.json` `guild_pts`, doubled on a theme+rank first; breaks half; `Quests.add_pts`).
- Landscapes (done): what lies behind a gate (`scripts/gate/gate_scape.gd`, `data/gates/landscapes.json`). A gate
  rolls a scene from its seed when it opens and keeps the id (`scape`; "" or missing = the built brick dungeon, so
  older gates are unchanged; `Gates.GEN` is 3). Styles: `cave` (rock roof), `outdoor` (open sky, cliffs, clifftop
  trees, its own sun), `dimension` (floating islands, `gate_void_sky.gdshader`). `GateGen.layout(..., shape)` keeps
  the room graph and rounds rooms off / frays corridors (`_organic`); brick layouts are tile-for-tile as before.
  `Dungeon.build` takes `wall_h`, `no_ceil` (`open_top`, `sky_h`), `no_walls`, `floor_depth`, `no_torches`,
  `plain_cell`. `GateScape.dress` sets sky, fog, light, props and motes; `restore` gives the environment back
  (leave, death, title). Scene ids are save data: add scenes, never rename or remove them. `--gatelandtest`;
  pictures `--gatelandshots`. The project's own models (`assets/models/gate/land`, made by
  `tools/art_kit/scripts/gate_land_props.py`): `islet_a/b` the floating rocks, and each scene's `land` list places stalagmites, hanging stalactites (caves),
  glowing mushrooms and ruins (`GateScape._land_props`, own dice). Models wear the scene's surfaces (`land_dressed`).
  Natural rock walls are one unbroken face (`scripts/gate/rock_face.gd` `RockFace`, numbers in landscapes.json `rock`): the line round the
  open tiles is traced (`loops`), softened a little and raised in cracked, stepped bands; tiles and collision are unchanged. Potato
  keeps blocks (`Dungeon.wall_mm`); the secret's cracked wall is still a square block (`Dungeon.wall_own`).
  A cave's roof is rough rock too (`RockFace.roof`, `roof_rise`, `roof_block`): level at the walls, climbing over open ground, never
  lower than `Dungeon.WH`; what hangs from it asks `RockFace.roof_at`. Crystals: `WorldArt.crystal_mat` (`scripts/world/crystal.gdshader`).
- What is over your head in a built gate: `scripts/gate/gate_vault.gd` (`GateVault`, numbers per theme in `data/gates/layout.json`
  `vaults`): each room has its own cross vault, long arch or iron girders springing from the cornice and rising above `Dungeon.WH`
  (nothing hangs lower than the old flat ceiling); corridors stay flat, Potato too. Looks only: shots and the camera still go by WH.
- Art pack 13 (done; guide `docs/Gate_Monsters_Pack.md`): each theme's monsters wear the pack's `gm_<theme>_<kind>` models
  and names inside gates and at breaks (`themes.json` `models`, `Gates.gate_look`; stats unchanged), elite marks
  (`EliteMarks`), master enrage glow, painted clear banner and card (`GateBanner`, `GateUI`), the hidden master as a
  ghost (`EchoMaster`), ore seam models that wear down (`OreSeam`, `materials.json` `seam_models`), a tear in the air at
  a break (`GateTear`), map markers. `scripts/gate/gate_tex.gd` is the project's copy on purpose (two fixes).
- Combined gates (owner, 21 Dec 2026): now and then a new gate tears open beside an open gate nobody has entered and the two
  run together (`Gates._mix_spawn` -> `Gates.merge`; both close as state `merged`, one new gate opens on the first's spot).
  New keys only on these gates: `theme2`, `mix` (1), `scape2`, `from`; every other gate builds exactly as before (no GEN bump).
  Higher rank wins; red/double if either; more rooms. `mon_theme` splits monsters, minions and break spawns between both themes,
  `mat_theme` splits the theme materials (first-clear bonus for each theme), both masters stand in the hall (`boss2`, meta
  `gtwin`, `twin_hp`), wake together, and the gate clears when both fall (`Gates.masters`: the HUD draws a bar for each still standing). Landscape: the second
  theme's scene in the first's style (`GateScape.pick_mix`), blended by `GateScape.blend` (first's walls, second's ground, sky/fog/light
  between, props from both); built ones take the second theme's floor and the air between (`_mix_built`). Names `theme_name`.
  Numbers: `ranks.json` `mix`. `--mixgatetest`.
- Story and your Chronicle (owner, 21 Dec 2026): the Chronicle of Forgeborn (L; `data/vast.json` RLORE, the in-game bible) is
  deepened to match the storylines (Old Kings and Aldren, the five houses, Ashenfall, the Sleeper, the Tenfold Pact, the First
  Flight; Vashar is now "four hundred years ago", which keeps the Chained King's 400 years true). `scripts/chronicle.gd`
  (`Chronicle`, `g.chron`, data `data/chronicle.json`) adds XIX and one locked chapter per storyline (`sty_<id>`, opened when
  it is finished), sorts the book by numeral, and keeps Your Chronicle (the L book's second tab): deeds as chapters
  (save key `prog.chron`, per character; `live` deeds are world facts, written only if they happen while you play), plus a
  chapter per storyline from its steps, decisions and ending. Renown: tiers give a merchant discount (`Skills.cha_f`), talk
  greetings and rumours (`talk.gd` `reply`/`gossip`), guards and passers-by in Aldmoor remark (`_remarks`). `--chronicletest`.
- The Gilded Lemon (owner, 21 Dec 2026): Aldmoor's lemonade shop, `scripts/lemonade.gd` (`Lemonade`, `g.lemon`), data
  `data/lemonade.json`, save key `prog.lemon` (additive). Its own HouseKit house on the South Lane (`AldmoorMap.LEMON`;
  street side `Lemonade.facade`, the room you walk into `dress_inside`: Tansy Vell's counter, Pip's rumour table, Quiet
  Wren's booth; `first_visit` tells its story the first time you stand in it; stations modes `lemon`/`lemon_rum`/`lemon_info`,
  act prefix `lm`; tune `lemonade` while `Town.room` is "lemon").
  Lemonade potions go in a satchel, R drinks (action `lemon`), buffs via `prog.elix`; icons `assets/ui/lemon/` from
  `tools/art_kit/scripts/lemon_icons.py`. Rumours (one at a time) change `Chronicle.price_f` (`Lemonade.price_k`), the shop's
  and Wren's prices, a free guild refresh, and Chronicle remarks/greetings/gossip; a boast without renown flops. 22 secret
  missions (hunt/visit/slay/bring/floor; places by `town:`/`king:`/`ruin:` key) plus the shop's own (`creator`, unlocks the
  Creator's Lemonade); kills via `Quests.on_kill`, tracker via `Story.lines`, Chronicle deeds k `lemon`/`lemonshop`. Lore is
  new and additive (the Creator is the ledger's unnamed first keeper). `--lemonadetest`.
- Huge things (owner, 21 Dec 2026, "megalophobia things have old textures"): `scripts/mega_art.gd` (`MegaArt`, data `data/mega.json`)
  gives the block-built giants new models (`assets/models/mega/`, `tools/art_kit/scripts/mega_models.py`) and painted sets
  (`assets/textures/mega/<set>/`, `mega_tex.py`; local triplanar, tiles per model in `tiles`): the Wanderers, Kaul-Vorath's
  ribs, Oathcleaver, Ommorak and the Sleeper, Lumeth/Thalassor (`Vast._mega`), the Colossus (`Extras._colo_mega`: parts wear
  stone/crack/flesh as they wake), Anelse and the nest spikes (`Wyrm._build`), the Chained King, his pillars and crags
  (`King`), Orrin's wonders, Striders, skywhales, Stonebacks (`Orrin._mega_build`). Same sizes, pivots and part names, so
  animation, pushes, collision, hitboxes and fights are unchanged; a missing file or `on: false` brings back the old build.
  A glow map must be multiplied (`emission_operator`): added to white emission it lights the whole surface (the floor-10 Colossus's white arm).
  Titans, the Leviathan and gate masters already wear pack models. `--megatest`.
  Close to: a second, finer layer of the giant's own set (`MegaArt.near_tex`, `near` by model; its light and dark only, faded
  out in the texture's own small mip levels, so nothing changes past some 50 m and Potato has none), and carved panels, chain and
  armour scales at reading height round the Chained King and the Standing Court (`MegaArt.foot`: `mega_foot.glb` from
  `mega_foot.py`, set along the cut of the model at the land's own height, drawn within `foot_far_m`; not solid).
  The King's crags, pillars, rocks and chains are out of the haze like him (`MegaArt.own`): in it they stood as flat white shapes.
  His skin and the Wanderer's carry stain and shade in the vertex colour over their whole height (`mega_models.py` `stain`, material
  `vertex_color_use_as_albedo`), so the painted set's repeat doesn't show. His chain is `king_link.glb`, laid evenly along a curve, each link a
  quarter turn from the last (`King.LINK` = the hole's length). His ribs stay above the plates at his foot, which follow the model's cut.
- The Depths' bosses (owner, 23 Dec 2026, `--bosstest`): a floor's boss has the health `_tune.boss_hp` (monsters.json,
  `DB.boss_hp`) gives its kind there, whichever of the named ones stands on it; the bosses' own `hp` only counts outside. A Mob Rush's champion
  has 1.6 times its floor's lord.
  How many monsters live on a floor, and how few of them Elders: `_tune.crowd`, dealt round the rooms by turns. Each is `worth` so many of the
  crowd that stood there before (`Enemy.worth`): its EXP, coins, what may fall and the Depths' contracts count it so many times.
  A lord sleeps until you step into its hall (`Extras.doors_tick`) or shoot it; then the doors shut, but still let you in from outside.
  Floor 20 (`final_floor`) is the end of the story: its Colossus brings the ending (owed as `prog.end_due` until you have seen it) and Endless mode (`prog.endless`); the
  floors below are Endless. The Colossus wakes further as you fight it (`_tune.colossus`: stages 1-5 on floor 10, 6-10 on
  floor 20, fully awake below): `colo.t` is its stage (what it can do), `Extras.colo_tier()` its floor (how hard it hits).
- Hints for new players (owner, 21 Dec 2026): `scripts/hints.gd` (`Hints`, `g.hints`), text and numbers in `data/hints.json`.
  A one-line tip ("Tip: ...", wood plate low in the middle, drawn by `hud.gd` via `Hints.draw`) the first time each thing
  comes up: talk, shop (`shop_keys`), bag, map (the wild), attack (a foe within `foe_r`), dodge (a blow taken), level,
  skills (F9, F5-F8), lemon (R), ride, gate, swim. `look()` polls 4x a second; `want(id)` queues (data `order`), one at a time,
  never while a menu is open. Once per character: save key `prog.hints.seen` (additive; an older save at `seasoned_level`+
  starts with all seen but the one about powers). `{key:<name>}` in the text shows the bound key (`Final.keys`). Setting `hints` turns them off.
  `--hintstest`; pictures `--hintshots`. (Move's own technique tips, `Move.tip`, are separate.)
- Menus warm wood and gold (owner, 21 Dec 2026): the deep-blue theme (`blueTheme`, `UiTheme`) is off by default. A settings
  file without `themeV2` (written before) had the old default saved, so `Settings.load_all` turns it off once; a choice made
  since is kept.
- Lettering: `scripts/ui_font.gd` (`UIFont`): Cinzel for sizes 20+, Alegreya Sans Bold below (SIL OFL, licences in
  `assets/fonts/`); every UI `_txt` helper draws through `UIFont.text`, and it and the map's names through `UIFont.line`,
  which draws at the screen's own pixels: Godot puts letters on whole steps of the page, so on a page grown for a big
  screen words ran together. Both fonts are imported with quarter-pixel placement (`subpixel_positioning=3`; "auto" turns
  it off above 20 px). Godot's own windows use `UIFont.wide()`, a pixel more between words. Signs (crowns, ticks, stars, the
  storylines' and specialities' emoji) come from `assets/fonts/Signs.ttf`, made by `tools/art_kit/scripts/sign_font.py`: with a
  new sign run it again (`--uifittest` names what is missing); never lean on the player's own fonts (a box where there is none).
  A variable font's weight is set by its tag's number (`name_to_tag("wght")`): by name Godot takes no notice, and headings were thin.
- UI look and fit (task #30): `scripts/ui_kit.gd` (`UIKit`, numbers in `data/ui_look.json`) draws every menu's panels
  (`panel`: wood, inset, parchment, plate), buttons (`button`, never changes the rect), slots (`well`) and HUD plates,
  and measures, wraps, shrinks or cuts text to fit (`wrap_lines`, `fit_size`, `cut`). Frames are
  `assets/ui/frame/` from `tools/art_kit/scripts/ui_frame_art.py`; `UIKit.theme()` dresses Godot's own windows.
  Never change a shared frame in place (use `UIKit.tinted`): it makes every themed window lay out again each frame.
  Full-screen menus too big for a small screen are drawn smaller (`shrink_begin/end`; map clicks with `unscale` or
  store `to_screen` rects). `--uifittest` checks text against panel edges (and for button labels cut to "…") at 1280x800
  and 1024x640, the character creator too; `--menushots`.
  A town window is as big as what it shows: `fit_modes` gives [width, its top (0 = the middle of the screen), least width to lay the page
  out on]; the top stays where it settled while you turn its tabs. The wood frame stands `frame_out` px outside the menu, clear of the
  words. What follows a heading is placed by measuring it (`Stations.title`, `head_end`), never at a fixed x. The test also fails when
  a text, button or box lies on another (`UIKit._clash`), and walks every page twice: a new game, and `old_hand()`, who has played for months
  (full bags, eight-figure coins, everyone met). A new page goes in its `menus()` or `more_menus()`.
  Draw a row's or card's flat box with `UIKit.card` (a bare `draw_rect` isn't counted); half-done pages are walked too (`picked_menus()`).
  The HUD and the moment of a level-up are checked as well (`level_ups()`), the cards in the middle of the screen (`hud._card`: you died, you fell,
  click to play; `cards()`) and the character page, which is drawn smaller to fit, hides the quest list and closes with Esc (`char_page()`).
  `UIKit.measure` gives a text's width as drawn, `UIFont.px` is the one rounding rule.
  What the game says to you: `Game.say` writes in the middle, where the first three lines stand and the rest wait behind them (a waiting line's
  time doesn't run); `say_now` is for what can't wait (a lord wakes or falls, the answer to a key) and stands first at once; `got` puts loot on the
  list at the side and counts the same thing up ("Pebble × 3"); `say(..., true)` is a notice there. Whatever stands over the hotbar goes up by
  `hud._up` while a wand's spells lie there. `busy_hud()` in `--uifittest` draws the play screen at its fullest.
- Size of menus and text: everything 2D is laid out for a 1280x800 screen and `Settings.fit_ui` (each frame, from
  `SettingsUI`) grows it with the window through `content_scale_factor`, times the player's `uiScale` setting (Settings >
  "Size of menus and text"). So the screen a menu sees (`get_viewport_rect`) is at least 1024x640, never the window's
  pixels: use `get_window().size` for those (a 3D view's size), and `screen_relative` for mouse look. `--settingstest`.
- The game's icon (`icon.png`: window, taskbar, .exe): `tools/art_kit/scripts/app_icon.py`. The export writes it and the
  game's name into the .exe (`modify_resources`; Godot 4.5 needs no extra tool for it). The picture while the game loads is
  `assets/ui/boot_splash.png` (`boot_splash.py`, from the icon's 512 px render and the title's lettering).
- King Aldric stands in the plaza facing south: his banner hangs behind him (north), his talk spot is before him.
- Houses: every town house is `HouseKit.build` (`scripts/house_kit.gd`): footing, timber-plaster walls, a two-slope
  tiled roof (`roof_for` picks clay / slate / violet from the kingdom's roof colour, or pass `roof_key`), door, shuttered
  windows, chimney. Used by `aldmoor.gd` (Lower Aldmoor), `town.gd`, `roads.gd`, `realm_world.gd`. Dressing only: no
  collision or door spots live in it (open houses: see Working townsfolk indoors). Your first-person arms are `Game._vm_arm` / `_vm_dress` (skin and sleeve follow
  `player.gear_look()`). Pictures for judging fit: `--fitshots`.
- Architecture pass (owner, 21 Dec 2026): `scripts/arch_kit.gd` (`ArchKit`, data `data/arch.json`: a style per kingdom, `lands`
  -> style, what each quality draws in `levels`, Potato stays cheap). Models from `tools/art_kit/scripts/arch_kit.py` in
  `assets/models/arch` (column parts, pilaster caps, round/pointed arches, cornice, plinth, quoins, window surround, dormer,
  finial, cone/dome/pyramid caps, battlement, merlon, buttress; slots stone/trim/roof/iron/gold/glass, world triplanar so
  joins have no seams). HouseKit: varied rooflines and storeys (`ArchKit.roofline`), quoins, eaves cornices, stone window
  surrounds, dormers, finials, turrets, parapets; walls/footings/gables now world-projected; style from `o.style` or
  `ArchKit.style_now` (set by RealmWorld and Roads while building). Dungeon.build (built walls only): skirting, cornice, door
  arches, corner pilasters, ribs (`Dungeon.trim_at`, cleared by `break_wall`). Kingdoms: towers (big round corner towers since package D), arched gates, merlons,
  buttresses, kerbed cross streets with gutters, a paved plaza (lamps moved onto the kerbs). Aldmoor: corner towers, wall
  mouldings. Structs' kit: column bases/capitals, pediments, door surrounds, quoins, corbels (`Kit.det`, never the dice). Looks
  only: no collision, tiles or saves change. `--archtest`.
- Your body (owner asked, 19 Dec 2026): Lefisha's Lounge has a second panel: male/female (`look.sex`), hair and beard
  styles (`look.hstyle`, `look.bstyle`), and shape sliders (`Chars.SHAPE`, values 0..1 in `look.shape`; `Chars.shape_of`
  falls back to the old `build`). `Folk._dressed_look` turns them into shape keys, height, `bone_scale`, `bone_reach`
  (applied in `PeopleKit.build_look`). Chest and rear (`L.chest`, `L.butt`, -1..1) have no shape keys, so `PeopleKit._reshape` rebuilds
  the body mesh and every skinned piece worn on it with the same push (skipped headless: no mesh data there). Looks only: nothing in play reads them. The middle of every slider is exactly
  the body as made, so older characters are unchanged. Pictures: `--bodyshots`.
  With nothing on you wear `loincloth_rough` and `rope_belt`, a woman the shift and the rope; under armour the close loincloth (`loincloth_rope.py`).
- How tall you stand (owner, task 42, "meet in the middle"): `data/stature.json` read by `Player._stat` (`Player.EYE` is a
  static var from it, 1.30, was 0.8). Your third-person body `body_k`, every townsperson `Folk.folk_k()`, mounts and
  animals `beast_k` (looks only; `Mounts.bk()`, `PackBeast.make`; not the `draft:` coach horses and ox), swim/boat/gondola/coach
  eyes kept at their old heights. Aim help (`Game.aim_help_vy`, shots and the beam): near a foe a shot is bent to cross it where it
  did from the old 0.8 eye, so the same shots hit and miss (difficulty unchanged). Third-person camera kept under a roof
  (`Dungeon.roofed` rooms only; hand-built interiors are not covered, `ThirdP.ceil_room`). `--staturetest`; pictures `--statureshots`.
- Combat feel (owner asked, 20 Dec 2026): `scripts/combat_feel.gd` (`CombatFeel`, `g.feel`), numbers in `data/combat_feel.json`:
  hit-stop (small stops can't chain, `hitstop.min_gap`), camera kick, foe reactions (knockback, tilt, poise and stagger;
  heavy blows always stagger ordinary foes, not elites/bosses), material hit sounds, wind-ups with tells (`tell`, ground
  marks for slams via `hz` (`StrikeKinds.mark_of`: the ground cracks, freezes, scorches), crouch before pounces/charges; any stun or freeze cancels a wind-up through `cancel_n`),
  perfect dodge slow-mo and riposte, clean strikes (click within `stamina.early` of ready). Hit-stops were lengthened for weight (light 0.045 s, heavy 0.09) and
  the player's melee has its own kick (`kick.melee`, rolled by `kick.roll`). Settings `hitstop`, `rumble`.
  Sfx builds its newer sounds a frame at a time after start (`_lazy`). `--feeltest`.
  In the dark a soft light of its own falls on monsters and what they hold and on nothing else (`Game.foe_light`, layer `Enemy.LAYER`, numbers `foe_light`):
  none by day. A model with a light hide carries `pale` (`enemy_models.json`; measured, over 0.25) and stays out of it, or it stands there white.
  Your own side of a fight (owner, 23 Dec 2026, "fights to feel immersive"; numbers in the same file, a pair = light and heavy).
  `hurt`: whatever takes health from you calls `on_hurt(lost, src, soaked)` (a flame, poison or deep water `seep`), and all of it goes by the share
  of your health: red edges (`edges`), kick, hands, push (`Player.thrown`: never into a wall, water or off an edge), dulled sound, impact; blows close
  together are felt as one, as hard as all of them, once the last has rung out (`gap`, `_feel`). `near`: below 30 % heart, colour, muffle. The bus "Body" is your own body's sounds: only "SFX" is ever
  dulled (`_muffle`). `swing`: a blow is heard as it goes (`whoosh`, loudest as it lands); one that meets nothing is only air, or what a wall answers
  (`on_air`). `fall`: `EnemyLook._falling` watches a dead body's trunk come down and `body_down` gives the thud and dust as it lands.
  How each kind comes to lie is measured from its model, not set by hand: `tools/anim_kit/deaths.gd` writes `data/monster_deaths.json`; run it again after a new
  model or death clip (`--animcovertest` fails on a body in the ground or in the air). `words`: `Game.say_p` writes
  small beside the crosshair; `numbers.warn` words stay only over a monster without a table, and no switch hides them. `death`: `Game.dying` counts while you
  go down (`_go_down`, `Player.fall`), then `_fallen` brings `die()`, which itself takes no time. Nothing answers, moves or carries you off meanwhile:
  whatever reads a key, a button or the ground under you by itself asks `dying`. A test that sets your health to 0 sets
  `CombatFeel.D().death.s` to 0 first.
- Smart fighting (owner, task 44, "smart but fair"): `scripts/tactics.gd` (`Tactics`, `g.tactics`), every number in
  `data/tactics.json` (rows per body or `body.gear`; no row = no part). Foes may read your swing (`evade_melee`, called in
  `_player_fire`) or sidestep a shot (`_shots`); never on a clean strike, riposte or heavy blow (`sure`, snapshotted once per
  swing), from behind, during a wind-up, in their first `aware_s`, and each try costs a cooldown (chances capped at `cap` 0.35).
  Close fighters spread round you (`_slots`, slots turned off walls) and only `tokens` press in (gates contact damage and the
  sword goblin's cut); shooters hold `range` while they see you (strafing only where there is room); a hurt foe may fall back once a life and come back (never heals; gate-break
  monsters never). Pack alert `pack_alert_r` (no chains). It only hands `Enemy._move` a virtual target (`target_for`), so every
  style keeps its own move. Skipped: bosses, `m.kit`, `skip_ai`, `skip_meta` (pond `aq`, scripted movers, gate masters), `g.guard`.
  Allies (pets, roads allies, companion): `pick_target`, `ally_spot` (out of your aim and danger marks),
  `far_spot`, `ally_back` (falls back once when low, no regen). Hooks: `pets.gd` (`ally_spot`, `pick_target`, `far_spot`),
  `roads.gd` (wagon guards and war allies; `_foe_of` counts gate-break monsters), `world2.gd`
  (companion goal), `Enemy._move` (`target_for`), `Game._player_fire` (`evade_melee`). Setting `smartFoes` (and data `on`)
  turns it all off, and the old code paths run. Nothing is saved. `--tacticstest`.
- Monsters with real attacks (owner, 23 Dec 2026: "readable but dangerous, patient, and punishing when the player gets greedy"):
  a monster with a table in `data/foes/` has attacks (`scripts/strikes.gd` `Strikes`, `g.strikes`) and a mind
  (`scripts/foe_mind.gd` `FoeMind`, `g.mind`); one without fights as before (touch, kit). A table is found by the model it wears, then
  `gm_<kind>`, body.gear, body; a boss's (`"big": true`) by `name_<its name>`, `big_<model>` (or that model's family: `big_w` = every
  dragon of the Wyrmreach, a kind's own rows in `big_w_<kind>`), `big_<body>`. Everything that fights has one: ordinary body, gate monster,
  boss, master, Titan, dragon, God Dragon, Anelse, Leviathan, Burrower. A floor lord needs none: `lord_of` grows its body's own table by its size and lays
  `tune.lord.table` over it (a named boss made from an ordinary body asks for the same with `"grown": "<body>"`).
  A Titan's horde and the goblins' hundred (metas `horde`, `army`) strike by turns and softer (`tune.crowd`); so do raiders (`goals`) and
  a wagon's ambushers (`wgt`): the next blow begins `band` seconds after the last. A script that leads a monster sets `Enemy.led` every frame, it
  never moves it itself. `"forward": true` in a model's row (`enemy_models.json`) turns round attack clips that step back.
  The old way still: the Colossus and whatever swims. `--striketest` asks everything the game sets down and names whoever has no attacks
  without a reason in its list (`NONE`).
  Numbers for all: `_shared.json` `tune` (`on: false` = everyone the old way). A table may be `like` another (its own keys laid over that
  one's; write your own `look`), with rows more (`with`) or fewer (`without`). `hp_k` and `dmg_k` ([[level, times]]) are how long it lives and how
  hard it hits there; a minion and the metas `own_hp_meta` keep the health they were given.
  An attack is a row of data: `range` (its skin to your middle), `angle`, `windup`, `active`, `recovery`, `damage`, `poise`, `cooldown`,
  `weight`, `phase`, `next` (its combination), `use` (quick, delayed, gap, ranged, around), clip, cue, its step (`lunge`, `end`). It
  draws back and hangs there, turning with you; its line is set `lock_s` before the blow; it touches you once, only in its active moment,
  never through a wall; `most` strike at once and their blows come `gap` apart, and what one of them lands within half a second (a volley) takes
  two fifths of your health at most (`half`, `Strikes._room`); between them it circles, steps in, backs off or stands (`pace`).
  Your blows drain a hidden bar (`struck`): empty, it staggers 2.5 s and takes x1.3. The mind: a sight cone, your noise, being hit; it
  loses you after 6 s out of its sight or away from its home, walks back and heals; it answers what it saw (a drink, many rolls, your
  place at its back, blow after blow), .2-.35 s later. Whatever hides you goes into `FoeMind.hidden()`. Its blows weigh your armour against its level
  (`Strikes.blow`), read at yours / `lv_k` at most. Metas `skip_meta` keep the old way, `stay_meta` never lose you. A giant's row may rear it up
  and lean it into the blow (`rear`, `tip`: degrees) or strike behind it (`tail: true`); a monster's `voice` = whose sounds it makes. `EnemyLook.strike` fits a clip to
  the attack: `fight/` moves (`data/fight_clips.json`) carry `raise`/`hit`/`open`, other clips take them from the row (`from`: taken up from that second).
  Those 31 moves are for bodies on the people skeleton only (no `gm_*`, `boss_*`, `gb_*`), written as poses in `tools/anim_kit/fight_clips.py <folder>` and baked, one library a body, into
  `assets/anims/fight` by `godot --headless --path . --script tools/anim_kit/fight_libs.gd -- <folder>`: run both after a change. They are made for a weapon that stands 60 degrees out of the
  hand's line (`monster_gear.json` `own`). To freeze a body for a picture stop its child `EnemyLook.LOD_SCRIPT` too: it plays the clip on. `--fightcliptest`, pictures `--fightclipshots`.
  More than a blow at arm's length is a row's `kind` (`scripts/strike_kinds.gd` `StrikeKinds`: its header says what each does; what a row
  leaves out stands in `_shared.json` `kinds`): shot, lob, charge, dive, burrow, zone, beam, breath, call, wave, ring, spikes, blink. Each
  can be stepped out of or jumped, none goes through a wall, and a stagger takes back whatever it had begun. `--strikekindstest`.
  While something is after you (`FoeMind.fight_t`) wounds close by themselves at `you.regen_k` of the usual speed, and the life your blows
  bring back comes to `you.steal_s` of your full health a second at most (`sip`, asked by `Player.mend`; Lifedrinker adds its own share).
  In a test `tests/foemon.gd` makes any of them by a short name (`goblin.archer`, `gm_rime_hound+elite`, `name:Bloodhorn`, `master:riftbreach`, `rat+lord`, `god:time`, `wyrm:ice+elder`, `anelse`).
  A potion takes `you.drink_s`, the flask in your left hand: a roll or a solid blow breaks it off and you keep it. A roll with nothing held goes
  back. Admin menu: "Show what monsters think". `--striketest` (it also walks every table: whole rows, no distance where nothing fits).
- Enemies and walls (owner, task 43): every enemy mover uses `Enemy.wall_r()` (movement radius: the model's footprint
  `EnemyLook.foot` x `enemy_models.json` `wall_fit.k`, never below `cr`, capped by `wall_cap`; hits keep `cr`), plus a gate's
  `landscapes.json` `wall_pad` (`Enemy.set_walls`, set in `enter_wild`/`leave_wild`/`Gates.enter`). Ghosts and wraiths no longer
  phase through walls. `Game.spawn` runs `Dungeon.free_spot`; `Enemy.tick` runs `Dungeon.unstick` every `wall_fit.unstick_t`;
  knockback is substepped; summons/minions need line of sight. `Dungeon.move` cuts a blocked step to its largest free part and
  slips a grazed corner sideways (player too), so wide bodies turn 1-tile corridors; keep `cap_grid` + pad under 0.45.
  Town stalls (`Realms._stall_cells`), the wells, the kingdom crafting table and Aldmoor's stalls, map table, anvil and
  gatehouse towers sit on their solid tiles. `--enemymovetest` (also checks town and Aldmoor building bounds).
  Pond and sea monsters (`data/aqua.json`, `Enemy._aqua`, kind set before placing via `Game.spawn(m, x, z, aq)`): in the water
  they cruise under the surface and never sit still, rise/breach/bite/dive (bite kinds) or surface, shoot once and dive
  (shoot kinds); blows on a body wholly under (`Enemy.sub`) do `sub_dmg` unless you dive (`Enemy.player_dives`); on land
  they move as their base body. Their models are centred (`EnemyLook.aq_c`, `half_h`); `Enemy.pitch` tips the nose.
  Pictures: `POND=1 --monstershots`.
  Smooth motion (`enemy_models.json` `motion`, `blend`; rigs carry `walk_v`/`run_v`): `Enemy.turn` is a spring toward
  `face_dir` (charge/leap/roll line, else where it walks unless its style strafes or it is about to attack, else you; frozen or
  stunned: no turn), also for old bodies. `EnemyLook` smooths `Enemy.vel` into `vs`, walks at once on `moved` and stops after
  `stop_t`, picks run with hysteresis, plays walk/run at `vs / (clip_v * s)` (`_match_steps`), eases a clip's root lift over
  its blend, and a light hit on a moving body only leans it (`hit_lean`); big hits keep the `hit` clip. Burrowers sink and
  rise over `sink_t` (`Enemy.sink`).
- Monsters that animate, slower small ones, quiet ground round settlements (owner, 21 Dec 2026, task 64):
  Animation: the pack's clips are imported as play-once, so every user must set its loops itself. `EnemyLook._set_loops`
  now does it for every monster (it was once per kind: a people-bodied monster after the first of its kind was gone, and
  Low quality's lighter `_potato.glb` files after a quality change, walked one cycle and froze), `Wisp._ready` for wisps.
  `walk_v` / `run_v` (rig or model, `enemy_models.json`) are the ground speed the clip was made for, measured from planted
  feet (people 1.15 / 2.85 per metre of `s`, was 2.2 / 3.6); walk/run switch at `sqrt(walk_v * run_v)`; a model may carry
  its own `speed_k` (rats and spiders step up to 3x) or `steps: false` (floaters). Legs that still can't keep up (gate
  hounds on a rat's body: their rig has only a walk) show as `EnemyLook.lag` and the body bounds (`motion.bound`), so
  nothing slides stiffly. `DistanceAnimLOD.step_for`: within 12 m (`NEAR`) everything animates on every frame at every
  quality. Wild animals: `fauna.gd` speeds are data, the code-built lizard wriggles, a kind may carry `rate` in
  `animal_looks.json` (rabbits step up to 3.2x). `--animcovertest` (every monster body, gate kind, master and animal kind
  must move, loop, advance and have attack/hit/death); pictures `--animcovershots`.
  Speed: `data/monster_speed.json` (`DB.AI` is read from its `bodies` at start, `DB.mv` for the burst moves, `DB.fauna_v`):
  rat 3.4 -> 2.85, bat 3.6 -> 3.0, spider 3.0 -> 2.5, goblin 2.9 -> 2.45, imp/skull/worm/kobold/spiderq 2.6 -> 2.4, the
  zigzag's sideways part 0.8 -> 0.7, leap 9 -> 8, roll 8 -> 7, gate elites' Swift 1.45 -> 1.3 (`gates/foes.json`). You walk
  3.2 and sprint 4.96; the fastest (an elder rat) now covers 4.59 over the ground and closes at 3.76. Health and damage
  are unchanged. Water monsters (`Myth.AQK`) keep their own speeds.
  Gentle start (owner, 21 Dec 2026): `scripts/start_area.gd` (`StartArea`, `data/start_area.json`). Plains and sea only,
  measured from the middle of Aldmoor: `Wild.level_at` is held to `lv0` (1) within `r0` and rises a level every `step` m
  until the land's own level (about 800 m out; far out and other lands unchanged). The wild spawner (`pool_ok`): only
  `gentle_bodies` and no Alphas within `gentle_r`, no element kinds (Bog Slimes, Ember ...) or elders within `plain_r`;
  water monsters (`StartArea.aqua`, `Myth.aqua_tick`): only `aqua_kinds`, at most `aqua_max`. The plains ponds by town
  were level 6-8 with Bog Slimes; now level 1-5, plain kinds. `--startareatest`.
  Quiet ground: `scripts/safe_zone.gd` (`SafeZone`, `data/safe_zone.json`, `pad` 25 m) knows every settlement's bounds:
  Aldmoor's walls, Lower Aldmoor + the West Gate, the five kingdom towns with their market rows, the road towns
  (`Realms.towns`), lived-in villages (`Structs.list`, cat `settle` with folk, not abandoned/burned) and coach posts. Not
  zones: war camps, forts, ruins, homes. `SafeZone.near(g, x, z)` is asked by the wild's spawner (`Game.wild_tick`),
  water monsters (`Myth.aqua_spot`), wagon ambushes and war soldiers (`roads.gd`), the Yornlands' spots, the
  risen bones, new gates (`Gates.spot_ok`); `SafeZone.out` moves a bounty, bandit camp, Lemonade hunt or ruin guardian
  set down too near out past the edge. Exceptions on purpose: a broken gate's monsters (`Gates._break_spawn`), story and
  speciality duels fought where an NPC stands (`Story` styDuel, `spec.gd`), Divinity rituals, boss summons, creative
  mode. Monsters are not turned back at the edge. Nothing is saved. `--safezonetest`. A new `class_name` needs
  `--import` run twice before tests see it.
- Water and shores (owner, task 49): `Wild._shape` computes a chunk's
  shore field lazily (worker in `_build_job`, else `height()`/`water_depth()`; `tile()`/`gen_data` stay tiles-only): `wd`
  signed distance to the waterline, `gh` ground corners (natural banks slope to the water; cliffs, plazas, walls, houses,
  bridge heads keep their height and get a skirt face down to the bed), `bh` beds deepening going in (sea deeper), `dk`
  road-bridge decks over lakes (water under them). Neighbour tiles come from `Wild._tiles_of` (locked cache). Numbers in
  `data/water.json` (`Wild.wt`). Wet sand/mud band: UV.y mask in `land_terrain.gdshader` (`shore` set in `land_looks.json`).
  Wading then swimming (`player.wading`/`wade`, hysteresis `swim_on`/`swim_off`, feet on `Wild.foot` whenever you're in the water, wading, swimming or hopping, so only `sink` eases at the switch (`Player.sink_to`),
  `Wild.foot`/`bed`/`depth`), water footsteps, splashes and ripples (`Ambience._wet`, `splashes_n`). `--watertest`
  (also checks every sunken cache is swim-deep). The water itself: `scripts/water/water_common.gdshaderinc` included by
  `water_low` (no screen/depth read, no swell), `water` (Medium) and `water_high` (`WorldArt.WATERS`; `WorldArt.water()` per tier,
  pools `baked_depth = false`). The mesh's UV.x is the depth, UV.y the swell (`D.wk`: `data/water.json` `wave.lands`, 0 near
  shores). Swells: `Wild.WTERMS`, clock `Wild.wtime` -> global `water_time`; `Wild.wave_y` (first two terms) lifts boats and
  swimmers. Look numbers: `water.json` `look`. Maps (normals, foam, caustics): `tools/art_kit/scripts/b2d_sky.py water`.
  Pictures: `--worldshots` spots `lake_shore`, `lake_low`, `sea_swim`, `sea_coast`. No rivers or fountain exist in the game.
- Your hands: the left button always swings the main weapon or the fists, the right one the other hand: `Player.mouse_down` also counts a click
  shorter than a frame (`Player.tap`), `mouse_on` is the one test for "the game holds the mouse", `sync_hands` makes the right hand main again after
  an empty slot (`--clicktest`). An empty left hand punches (RMB; `Player.hand(1)`/`left_free`, timer `lswing`); fists draw `fx_punch`, not
  the blade streak. First-person arms are your real body mesh (`scripts/fp_arms.gd`, `data/fp_arms.json`). The rig's claw hand is
  shrunk away (`rig_hand`) under modelled hands (`assets/models/fp/{fist,punch,open,pinch}_{R,L}.glb` from
  `tools/art_kit/scripts/fp_fist.py`: separate three-jointed fingers, thumb, knuckles and nails joined but never melted
  together, creases darkened in the vertex colour, which `_fit_mesh` multiplies into the skin tint): `fist` wraps a grip
  (channel at `grip_in_hand`, must match the script's `GRIP`), `punch` is the bare fist, `open` casts, `pinch` hooks a bow
  string (`Game._update_view_model` picks; `Game.vm_left` says what the left hand has: shield, blade, on, bow, cast).
  Arm rules (owner played it, 21 Dec 2026, "hand animations are messed up"), all in `FPArms`: (1) only bone TURNS are ever
  written (`set_grot`; scale and joints are reset from `rest_s`/rest each solve). Writing whole global poses back made the
  forearm's scale creep every frame until the arm was a long thin pole after a minute of play; `TPMoves._turn`/`_leg` use
  `set_grot` too. (2) An arm never locks straight: `soft_reach` (`reach_soft`..`reach_max`), and in first person a far grip
  takes the shoulder with it (`follow`, the collar bone carries the whole arm). (3) The elbow leans toward where the hand
  points (`pole_hand`) and may only swing round at `pole_rate`. (4) The hand may roll round its handle and slant across the
  palm toward the forearm's line (`ease_wrist`, `FPArms.wrist_free` per family from `holds.<family>.wrist`; `R.adj` keeps the
  weapon's own turn in `grip_now`). (5) A hand coming into or out of use is raised/lowered over `use_s`. (6) `holds`
  (`hold_of`, `Game.vm_hold`, read by third person too): a spear's fist is turned onto its shaft, and a hammer's or spear's
  shaft carries the left hand (`L_on`; `on_shaft` slides it back along the shaft to stay in reach). A shield sits before the
  left hand in its own guard (`fp_arms.json` `shield`, stance `shield`), a second weapon shows in the left fist (`_vm_left`,
  stance `blade`) and its blows swing the LEFT arm (`Player.swing_off`, looks only), a bow has a nocked arrow
  (`vm_parts.arrow`). IK, rig lookup and hands are static (`rig_of`, `solve`, `add_hands`, `grip_now`) and shared with third
  person. Bone names (`clavicle/upper_arm/forearm/hand/fingers/thumb.L/R`, `hips`, `spine`, `chest`, `neck`, `head`,
  `thigh/shin/foot`) are depended on. The fists wear the hand's own material (`material_override`, which PeopleKit dresses:
  skin tone or gloves; gloves/gauntlets win, then bare skin); `FP_LOG=1` prints which. Pictures (use Vulkan: Forward+ is what
  the game runs): `--fpshots` (`FP_ONLY=<kind>`, `FP_SKIN=#4a2c1c`, `FP_GLOVES=1`); `FP_SHEET=1|<patterns>` tiles every move
  of a weapon kind into contact sheets (`FP_T`, `FP_MOVE`, `FP_TILE`, `FP_NOLEFT`, `FP_ONE`, `FP_LROT`/`FP_RROT` to tune a
  hold; "shield" and "dual" are patterns too); `FP_TRACE=1` plays every move through the real view-model code at 240 steps a
  second and prints stretch, elbow, wrist bend, pops and shortfall per move (`FPTRACE OK`). `--fpmovetest` checks the IK
  headless (no creep after 3000 poses, never straight). `FolkLayers._rot_global` still writes whole poses (townsfolk; not
  changed here).
- People skin regions: the glTF import stores every V as 1 - v, so `character.gdshader` reads the region/zone code as
  `1 - UV2.y` (before, all bare skin took the lip tint, the chosen skin tone hardly showed, and tuck/hide never worked).
  `UV.y` (rest height: texture placement and the clothes' wear) is still the flipped value; left as it was. Older pictures used
  the Compatibility renderer, where light skin reads near white in full sun; the game itself runs Forward+, and software
  Vulkan now works here (`--rendering-driver vulkan` under xvfb; slow, so use a small `--resolution` for contact sheets).
  A code belongs to a point of the mesh: hand it on as weights (the shader's `part`), never blended itself (from skin 0 to jaw 5
  it passes 1 and 3: dark cracks on every face). Eyebrows and lips are drawn by where they lie on the face (`face`, `FACE` in
  people.gd, one per body), since the codes only mark a square round the mouth and the eyelids. `skirt_y`: a plate's rings are drawn in front only;
  `top_y`: a loincloth starts at a coat's hem; `boot_y`: legs and trousers aren't drawn inside a boot (`part_cover.json` `boot_top`: a new kind of footwear needs a row).
- Weapon reach arc (`Final._arc_tick`; `Final.REACH` is also the melee table `Game._player_fire` hits with): only while an
  awake foe is near or just after a melee swing, faded in and out; never swimming, riding, in a boat/coach or with a page
  open; it lies on the ground point by point and is rebuilt only when you move or turn. Numbers (bands, fades, foe range)
  `data/combat_feel.json` `reach_arc`; setting `reach` ("Weapon reach"). `--reacharctest`; picture
  `SHOTS_ONLY=reach_fight --worldshots`. `Shattered.spot(..., sweep)`: only the cocoon also sweeps the ring in order when 60
  random tries miss. `ThirdP.DIST` is the third-person camera's reach.
- Controls: Ctrl holds sprint (action `sprint` in `Final.ACTIONS`, rebindable); Shift taps roll. New characters start with
  the gold in `data/start.json` (5,000). Music defaults to 20% (`musicV2` moves an untouched old 35% once).
- Attack moves (owner, 20 Dec 2026): first-person swings are keyframed poses in `data/fp_moves.json` (built by
  `tools/anim_kit/fp_moves.py`), played by `scripts/fp_moves.gd` (`FPMoves`: Hermite curves, combos, heavy moves, live
  layers; `t_r`/`t_l` say where each hand is in its move; the left hand's move is a bare punch on `lswing` or an off-hand
  weapon's blow on `swing`, `l_swing`). Keep one-handed thrusts within about 0.3 m forward (the arm's reach; `FP_TRACE`
  shows `fell`). `--fpmovetest`; pictures `FP_SHEET=<pat> --fpshots`. Third person plays the same moves
  (`scripts/tp_moves.gd`, `TPMoves`, a SkeletonModifier3D on your third-person body, put on by `ThirdP` as `tp.moves`;
  numbers `data/tp_moves.json`): the view model's grips are mapped onto your shoulders (`map_grip`, its own `shoulder`
  so the guard sits at the chest) and reached with FPArms' IK; each key's body channel `b` = [hips yaw, chest yaw, lean,
  side, crouch, step] (worked out in `fp_moves.py` `body_of`, read by `FPMoves.sample_body`) coils the hips (they lead)
  and chest, steps the lead foot in with leg IK, keeps the head on target. A copy of the view model's weapon sits in the
  hand (`weapon_k`). The legs keep the clip; the layer fades back after `guard_s` (weapons stay carried, `carry`). The
  old single clip still plays for the box body and in the saddle (`rider_attack_r`). Nothing writes gameplay timers.
  `--tpmovetest`; pictures `--tpshots` (`TP_MOVES=<pat>`, `TP_MOVE=<move>`, `TP_T=`; `TP_SHEET=1|<patterns>` for contact sheets).
  Weapon swings rework (owner, 21 Dec 2026, "the weapon slicing animations need a fix"): every melee kind's light, combo and
  heavy moves (slash_*, whip_*, dag_*, ham_*) are written as poses in `fp_moves.py` `posed()`: where the fist is and which
  way the weapon points; the turn round the handle follows the forearm (`grip_frame`) and is stored as a quaternion `q`/`lq`
  (after the stance's Euler turn; `FPMoves.grip_basis`), played with Godot's spherical cubic (Euler keys hit gimbal lock
  when a blade points ahead). A key's `s` scales its slope (0 = a dead stop: the cocked hold and the coil). Phases: guard,
  lift, cocked, coil, a fast strike whose blade crosses the screen's middle at contact (`hit` 0.36, heavies `hit_heavy` 0.42),
  follow-through, stop, recovery. Sets carry `len`/`len_heavy` (the swing's length in seconds, capped by the weapon's
  cooldown: `FPMoves.timing`); `FPMoves` reads the swing's length from the timer (`sw_len`). Melee damage, hit-stop and sparks
  land at the strike frame: `Player.try_fire` keeps the blow in `Player.strike` and `Player.land_strike` fires it when the
  timer reaches `len * (1 - hit)` (sword 0.20 s light / 0.42 s heavy, dagger 0.12/0.25, whip 0.22/0.38, hammer 0.38/0.63;
  the cooldown and so the DPS are unchanged). The camera kick rolls with the cut (`CombatFeel.swing_dir`, move `dir`).
  The streak is `BladeTrail` (`scripts/blade_trail.gd`): a thin ribbon over the blade's outer part from its real positions
  (`Game._trail_tick` samples the poses between frames in first person, the body's hand in third), as strong as the tip is
  fast, gone in `trail.life` (0.11 s); numbers `combat_feel.json` `trail`. The old flat arc (`fx_arc`) is gone; fists keep
  `fx_punch`; a shield leaves no streak. `python3 tools/anim_kit/fp_moves.py --check` prints contact distance from the middle,
  tip speeds and wrist bends; `FP_PLAY=1` with `FP_SHEET` plays each tile through the real timer with a foe standing ahead.
- Townsfolk motion (task #45): lively folk (a `Folk` with `player_ref`, not your body, statues or `make_dressed`) run
  `scripts/people/folk_motion.gd` (`FolkMotion`: role and work picks, blends, speed-matched walks, eased turns, greetings,
  talk, work loops with tools in hand) and `folk_layers.gd` (`FolkLayers`, a SkeletonModifier3D: breathing, head look-at,
  blinks). Numbers and role pools in `data/folk_anims.json` (`on: false` = the old code). 89 clips (plus 2 axis checks) are data
  (`data/folk_clips.json` from `tools/anim_kit/folk_clips.py`, built into an AnimationLibrary "folk" by `FolkClips`;
  attach it before the first play: adding a library to a playing player crashes 4.5.1). Fingers curl with -x; bent
  forearms are turned in (`ADDUCT`). Tools: `tools/art_kit/scripts/folk_tools.py` -> `assets/models/people/tools/`, placed
  per tool in `folk_anims.json` `props`. Use own RNGs only (global dice feed dungeon building). A swing (`attack()`)
  sets `fight_t` (allies: no greetings/chat/fidgets, quick turns, no look-at for `idle.fight_t` s); `Folk.lively_ok = false`
  keeps a body on the plain code. Jobs match `work` keys as whole words (substring only inside look ids). `--folkanimtest`;
  pictures `--folkanimshots` (`FOLK_CLIPS=<part>`, `FOLK_CLOSE=1`, `FOLK_AT`).
- People at home (22 Dec 2026): `Folk.home_pose(clip, house_id)` is the one way to seat or lay someone ("" up, `work`,
  `sit_chair`, `sit_eat` with spoon or cup, `sleep_bed`), `Folk.lie(at, ry)` puts them on a mattress (`HomeKit.MATTRESS` heights).
  Seats, tables and counters are drawn lower (`hk` in homes.json items) because the folk are 1.4 m tall; `Folk.SEAT` matches.
  Sleepers (`SLEEPS`: back, side, curled) are a second body in a nightshirt, eyes shut, under a blanket in the house's own wool that
  fits how they lie: `data/folk_sleep.json`, measured by `tools/anim_kit/folk_sleep.py`; run it after `folk_clips.py` if a sleep clip
  changes (`Folk._cover` draws it out to the foot of the bed). A child or teen (`age_teen`) is the grown body made smaller with a bigger head (`PeopleKit.build_look`: the shape key moves
  the mesh but not the bones), and `PeopleKit.SOCKET` moves the eyes with an elder's or a broad face. Keepers use `work_counter` (palms on the counter) among their work, brought to the counter's height at any size by `FolkLayers._palm` (`folk_anims.json` palm); a guard's spear stays upright (`FolkLayers._carry`).
  A run's planted foot is solved for (`folk_clips.py` `thigh`), so `walk_v` is the clip's own speed. The five rulers' looks are aliases in
  `folk_looks.json`; King Haldor's long beard and fur mantle come from `tools/art_kit/scripts/ruler_parts.py`.
  The Gilded Lemon's three have aliases too. Long hair lies over the clothes: `hair_over_cloth.py` (run once on the original part).
  The pack's clothes are the bare body pushed outward. Two scripts put that right, each run once per model, on the original: `boot_toes.py` (boots and shoes
  get a toe-cap instead of toes) and `cloth_drape.py` (what a woman wears hangs over her chest, in every body shape). A new boot or chest piece goes through them.
  `hair_tidy.py` drops loose chips from the hair and beards (any time) and smooths the long hair over the ears (`--ears`, once, after that).
  `--folkanimtest` holds hands below the shoulders, seats, sleepers and the spear; pictures `PEOPLE_SHOTS=<names> --peopleshots`
  (sleepers, tables, keepers, the pavilion, Sandhaven's market row, the bailey).
- Our own props (`scripts/prop_kit.gd` `PropKit.make(id)`, models from `tools/art_kit/scripts/props_v2.py` in
  `assets/models/props/`): chests (lid opens), the Vault, the magic anvil, coach/wagon/caravan (`wheel_*` nodes spin),
  waystones (the settlement portals became waystones: same ids `s_<post>`, old saves renamed for display only), the West
  Gate's gatehouse and the castle entrance (both with `door_l`/`door_r` that open as you walk up; walking through
  leaves town / goes in, `Town._gate_tick`, `Town._doors_tick`, and `World2.gate_tick` from the wild side), and the
  smaller double doors `hall_doors` (stone arch) and `house_doors` (timber) from `wall_doors()`. Material slots
  are named for what they're made of and dressed with the game's texture sets. Pictures: `--propshots`.
- Doors you walk through (owner, 21 Dec 2026: "walk through the double doors without touching buttons"; `scripts/door_kit.gd`
  `DoorKit`): every big door in Aldmoor is a pair of leaves in a real doorway. `DoorKit.wall_run` builds a wall with the
  doorway cut out, `passage` lines the cut (stone or timber, two sconces, a dark way on; `day` = a way out with the sky at
  its end), `model` hangs the leaves, `door`/`tick` swing them as you come within 4 m and fire when you walk through.
  `Town.doors` holds the records: `castle` (the keep's doors: they only swing, you walk on into the Great Hall) and
  `kings` outside, `exit` inside the Old Kings' Hall; `Town.door_armed` is the arming rule (false after you arrive through
  a door, true again 2.2 m from every door), so arriving never sends you back. Station keys `door:kings` and `exit` still
  work with the key. Wall doors: `Aldmoor.DOORW` (opening, model), `EXITS` (the way out seen from inside). The West Gate
  has a gate passage behind its leaves. `DoorKit.passage` `o.through` lines a doorway you walk straight through (no end
  wall). Never stand a door prop on a wall face: cut the wall (`wall_run`) and line it (`passage`).
- Castle forecourt (owner: "make the castle area bigger because I walked out and im glitched in buildings"):
  `AldmoorMap.FORECOURT` (x 57-72, z 30-36) is kept clear in front of the keep's doors: paving, a landing, two braziers
  (`BRAZIERS`, the only solid tiles in it); the bailey runs on south to its wall (`BAILEY_S`) and out west through the
  curtain wall's arch (`CURTAIN_ARCH`). Its south end is the guard's drill yard (`AldmoorMap.SAND`/`YARD`/`WAGON`, drawn and made
  solid by `Aldmoor.dress_yard`: sand, dummies, archery butts, arms, a wagon and stores along the walls). `Town.go_out` (the Old Kings' Hall) -> `stand_free`: free ground facing away
  from the door. `--townexitstest` holds all of it (a new game in the Great Hall and out, the Old Kings' Hall both ways
  without a key, walking in and out of every building, waking at home, the Depths, the West Gate, a road town and a
  kingdom: stand free, walk 3 m).
- No two faces in one plane (owner: "textures merge in to each other such as the stair area"): Aldmoor's walls are four
  runs that don't overlap (the old castle-wall and gate-wall boxes lay in the town wall's face), the Stair-Keep's
  stair-head is a real stairwell (`WorkRooms._stairwell`, floor cut by `HouseKit` `o.floor_hole`, ground by
  `Town.stair_hole`; `below: true`), door models are sunk 2 cm into their wall. Give overlapping things a real gap or
  cut one of them; never render-priority tricks. Pictures with the real renderer: `--townshots` (`TOWN_SHOTS=<names>`); `--zfighttest` walks every box and slab in Aldmoor, its interiors, a road town and a kingdom for faces sharing a plane.
- Wagons, coachmasters, the Old Line (owner, 21 Dec 2026): every wheeled thing is a PropKit model with turning `wheel_*`
  nodes: `Transport.MODELS` (coach, your wagon, the trading caravan, the Old Line's `minecart_v2`) and the kingdoms' trade
  wagons (`Roads.wagon_mesh`: `caravan_v2` turned to +X, canvas tinted in the realm colour via `PropKit.make(..., tints)`,
  two oxen, wheels roll in `_wagon_step`, hit flash is a `material_overlay`). The old box builds stay only as fallbacks.
  Teams are harnessed (`scripts/harness.gd` `Harness.rig(cart, team)`, numbers in `data/transport.json` `coach.harness`): collars or an ox
  yoke on the necks, traces to the swingletrees, reins from the bit to the driver's rail, redrawn as the animals move. It ties
  named spots in the models (`tug_*`, `rein_*`, `pole_tip`); a `flame_*` spot in any PropKit model burns with the game's flame.
  The Portal Directory shows `Transport.PORT_ROWS` portals a page. Pictures of the teams, castle lanterns, floor-10 Colossus, directory and
  gates: `SHOTS_ONLY=coach_side,castle_door,colossus10,directory,gate_<scene>,crypt --worldfixshots`.
  A coachmaster stands at every coach post (`Transport._coachmaster`: Folk look `coachmaster`, per-post aliases
  `coachmaster_<post>` in `folk_looks.json`, `Signs.tag`, turns to you in `_cm_tick`); the post's prompt and talk
  (`post:<id>`) sit on him. Old Line halts (`Transport._halt`): `rail_turntable` (switch lever) with a cart on it, the
  `rail_halt` platform/shelter/lamp placed clear of every line (`_halt_clear`) with its `Signs.board`, and `rail_track`
  lengths (a `rail_trestle` over water, a `rail_viaduct` over a chasm: rails, cart and rider go by `Wild.rim`, the ground with its chasms filled) laid over the ground to halfway along each line as chunked MultiMeshes
  (`PropKit.baked_mesh`). Models: `props_v2.py` (`PROPS_ONLY=rail`); slots `timber`, `gravel`, `rust`, `shadow`. There are
  no rail tunnels in the game. Nothing saved changes. `--wagonstest`; pictures `--wagonshots`.
  Which lines run: `Transport.way_ok` keeps track off settlements, ruins and cliffs, and off what the roads go round (`Realms._in_way`:
  a cave's mound, a house for sale, a camp's wall), which left 102 of the 500 halts with
  no line. `data/rail_ways.json` (made by `-- --railbake`, rerun it if the world plan or the rail numbers change) adds 62
  ways round that reach 77 of them, each to the nearest halt it can (`Transport.ways`, corners rounded); the 25 nothing can reach are not
  built (`bare`). `lines_of(halt)` is the one list the halt, its page and the ride use. The bake also writes down every halt's spot
  and the straight lines that run (`Transport.plan`), so `Transport.clear_track` can take trees and rocks off the track
  (`rail.clear_m`) as the land is made without moving a halt.
- A coach's route (`Transport.coach_route`) leaves the road just before it draws level with the post (`_leg`) and is pulled
  straight and rounded (`_ease`, `coach.pull_m`, `coach.ease`), never over a wall, floor or water; transporttest holds its sharpest bend under 60 degrees.
- Lefisha's statue is grey stone and holds still (`Folk.to_stone`, `still`); the eleven marks are a carved rune stone
  (`tools/art_kit/scripts/rune_ring.py`). Only `Folk` station nodes turn to watch you (`Town.tick`, `RealmWorld`,
  `Shattered`): the rune stone, the shrine and the magic anvil's mote used to spin with you (owner: "i want it a statue").
  The little graveyard by the shrine is gone (owner: "remove the graves in the middle of castle town"). The Material Trader's stall is in Market Row (`AldmoorMap.SPOT.mtrade`, by Ilsabet's map room); town walls are 7 m.
- Working townsfolk indoors (owner, 21 Dec 2026): `scripts/work_rooms.gd` (`WorkRooms.build`) puts a keeper in an open
  HouseKit house (`o.hollow`: walls a tile thick, a doorway you walk through, open leaves, floor, ceiling, lamp;
  `HouseKit.open_cells` gives wall/floor tiles), their `Signs.board` over the door, keeper at the back, counter/anvil/desk
  in front, your spot before the counter (`spots`). Stations keep their keys and carry `room`; `near_station` (Town, Roads, RealmWorld)
  only offers them inside and within `WorkRooms.REACH` of that spot, never at the door (owner, 23 Dec 2026). Aldmoor: the six shop houses plus `Town.WORKS` (Weaponsmith with Brandt, Stable, Wand Shop with
  the magic anvil, Guild office, Armorer, Ilsabet's map room; `WorkRooms.build` `o.wall_t` 0.3 gives thin walls and
  furniture `boxes` instead of solid tiles); coins inside the Treasury (`Town.pile_c`). Road towns: the inn
  and three shops (`Realms.TOWNW`); kingdoms: Guild and Material Trader (`Realms.KWORKS`) and the market shops
  (`Realms.MARKETH`, were stalls; road towns and market rows are thin-walled Interiors houses since package C, the kingdoms'
  Guild and Material Trader since package D, below); the rest are stamped T_HOUSE walls / T_HFLOOR rooms, counters T_HWALL (`Realms._open_ops`,
  `WorkRooms.solid_of`: the same cells `build` draws furniture on). Shelves stay within 0.25 of the back wall (`--enemymovetest`). Outside on
  purpose: King Aldric and the kingdom rulers (they hold court in the plaza), Aldmoor's Material Trader (Market Row),
  strollers, guards, story folk. `--workindoorstest` walks to each and opens it.
- Walk-in interiors, the shared kit (owner, task 59: "every building [should have] openable doors and interiors"; package K
  of the build plan; Aldmoor (A) uses it, areas B-E convert their buildings with it next). Collision: `Dungeon.tile_wall(i, j)`
  is the old whole-tile test (Wild overrides it: tiles, your base, chasms); `thin_at(i, j)` lists turned boxes of 6 floats
  (cx, cz, hx, hz, cos, sin) per tile (a grid's `dun.thin`, the wild's `Interiors.wild`); `is_wall(x, z)` = tile or a box
  (padded 0.08), `collide` = tiles then circle-vs-box, `wall_raw` tiles only, `seg_wall` for shots (game.gd's two shot
  tests; the old end-point test where there are no thin walls), `ceil_at` (roofed floor, a stamped room's ceiling, or 99:
  `ThirdP.ceil_room`), and `move` splits a step over 0.25 m only where thin walls exist. `scripts/interiors.gd` (`Interiors`,
  static): `plan` (pure layout: walls from `HouseKit.wall_rects`, doorway, furniture from `data/homes.json` sets kept out
  of the lane in from the door, beds, seats, work spots; `rot`/`pivot` turn a whole house), `boxes`, `stamp_wild` (only in
  `Realms._layout`), `stamp_grid`, `shell` (HouseKit with `o.wall_t`/`gap`/`leaf: false`/`glass`/`ceil`, plus
  `DoorKit.leaf` hinged leaves: one up to 1.3 m, two above, models `door_plank`/`door_iron` from props_v2.py),
  `dress`/`undress` (one merged mesh per material and one faded light; Low: plain boxes, Medium up: the furniture models,
  High/Ultra rugs, shadows and glass; see Furniture below), `add`/`drop` per settlement, `frame` (Game._process: `DoorKit.swing` for
  anyone near, dressing by distance and the tier cap every 0.5 s, `g.room`, `Sky.under_roof`, riders turned back at
  doorways), and `resident`/`night_spot`/`home_time`/`route`/`street_path`/`walk`/`talkers` (Game.talk_target; waking
  someone in bed gets `Talk.woke`'s greeting). `wall_t` defaults to 1.0 everywhere, so nothing changes until an area opts in.
  `enter_wild` frees you from a wall (`free_spot`, 4 m). Riding never puts you in or through a wall: `Mounts._spot` (calling it, getting down,
  being thrown) and `near_w`; `--mounttest`. `--interiorstest`; pictures `--interiorshots`. `night_spot`
  names the clip (see People at home).
  Indoors the town behind the walls isn't drawn: `HouseKit._occluder` leaves a hidden sheet in every open house's walls
  (group `walls_hide`, open at the doorway and windows: a new opening must be told to it), and `Interiors._came_in` shows
  it and turns on occlusion culling only for the room you are in. Facing away from the door's wall (`_sees_out`), the sun's
  shadows reach only as far as the room (`SkyDay.SUN_FAR` otherwise). Other houses' lamps throw only the shadows of their
  own pieces (layer `Interiors.HOUSE`).
- Furniture (22 Dec 2026, rooms that look real and differ): `scripts/home_kit.gd` (`HomeKit`) draws
  rooms from `assets/models/props/home_kit.glb` (`tools/art_kit/scripts/home_props.py`: one mesh per piece named for its kind in
  `homes.json` items, other looks `bed2`, `bed3`, the goods of a trade on a shelf `goods_<trade>`, things on a table `top_<what>`;
  no textures of its own: slots wear the game's sets, times the vertex colours), merged into one mesh per material (the last
  40 rooms are kept in `HomeKit._rooms` and shared: never change such a mesh in place), with flames in hearths and forges. `Interiors.furniture(par, [{k, size, xf, goods, top}], o)` is the one call (houses, `WorkRooms.furnishing`,
  `Aldmoor.house_plan`, the Hall's tables, and `Aldmoor.furnish`: the castle's Great Hall, the Gilded Lemon and the Old Kings' Hall, laid
  out in `homes_aldmoor.json` "rooms" with `hall_kit.glb` from `hall_props.py`; behind the throne the wall carries its `canopy` and
  four `hanging`s, cloth worked in gold by `hung()`, and the court's notice leans on an `easel`); Low or a kind without a model draws `Interiors.parts`' boxes. Layouts: a set with
  `variants` stands for several, picked by the house's id (`Interiors.set_for`, never the global dice); `lay` says where the beds go
  (back, side, dorm, apart, along), `nook` screens them off behind a partition with a curtained gap (`P.nook.gate`; walkers go
  through `Interiors.via`); items stand on a `wall`, in the `mid`, or `by` a table, slide along to a free place and are left out when
  there is none. Shops pick `shop_<trade>_a/b` by what they sell (`Roads.trade_of`); Aldmoor's by key (`WorkRooms.TRADES`/`ALONG`).
  Your house: `homes_aldmoor.json` "house" per tier plus what you bought, in six places along the walls. `--interiorstest` checks
  every furnished room in the game (no piece in another or in a wall, a way to every bed, seat, work spot and station);
  pictures `HOMES=<ids> --homeshots`. The Depths' elevator is `elevator.glb` from the same script.
- No plain boxes (owner: every model and texture replaced; 23 Dec 2026). A flat colour is only for what glows, dark openings and
  thin trims; else `HouseKit.mat(set, tint)` (tint = colour wanted / the set's average, may pass 1), `Art.cloth`, or a furniture piece
  (`Interiors.furniture` outdoors: y `-HomeKit.FLOOR`). Lefisha's hall is one builder, `LefLounge.hall` (`lounge_kit.glb` from
  `lounge_props.py`, `world/white_marble` from `white_marble.py`, `cloud_sea.gdshader`): dusk behind the character creator, built when
  it first opens, with her seated between the two panels; pink day in her Lounge. `HouseKit.craft_table` is the Crafting
  Table everywhere. `stone_kit.glb` (`stone_props.py`): the ruins' inscriptions, puzzle stones, bells and murals (`Structs._piece`)
  and a camp's fire. Your base: stations are furniture merged to one mesh (`Base.KITS`, boxes on Low), gathered things lie there as
  what they are (`DROPM`). Arches name their stuff by colour (`Transport.STUFF`). Boats (`Boats.meshes`: planked hull, oars that dip, a sail above your eye), small tents and flags
  (`Pavilion.tent`/`flag`, `Shattered.draw_tent`) are parametric sheets and rods (`Pavilion._sheet`/`_rod`; keep a SurfaceTool all
  indexed: `append_from` drops what was added without an index). The hollow mountain's way in lies on its shell, rocks line its tunnel (`King._walls`). A long box in planks, dark planks or old
  timber goes through `HouseKit._box` (or `HouseKit.stand(mi)`): the grain runs along it, else a post is a stack of blocks. A heap
  or bank is a ball through `WorldArt.rumple`.
- Road towns, market rows and claimable homes walk-in (task 59, package C; numbers and sets in `data/homes_roads.json`):
  every road-town house (`Realms.TOWNH`, grown outward: inn 10x7 with a double iron door, three shops, homes A/B/C), every
  kingdom market shop (`Realms.MARKETH`, 5.8x6 in two pairs 0.4 m apart) and every claimable home is a 0.3 m thin-walled
  Interiors house. Laid out in `Realms._layout` (`Roads.lay_town`/`lay_market`, `Places.lay_home`) and kept in
  `Roads.plans`/`Places.plans`, never as keys on `Realms.towns` (`--layouttest`); market doorsteps are cleared of trees.
  Shops and the inn: keeper behind the counter (`Roads.keeper_spots`), station in front of it, `room` the inside
  (`Roads.room_rect`); no more counter tiles (`Realms.counters`) in road towns. Claimable homes keep their 8x8 room (walls'
  inner faces on the old ring; the ring is paved) and every station; the old cone roof is a HouseKit roof. Townsfolk
  (`Roads.town_crowd`/`_town_folk`): 12 with keys `tv:<town>:<i>`, faces from the key, names per land, homes (`live`),
  guards on watch (`watch`); evenings home by `Interiors.street_path` + `route`, seated at table, asleep in bed
  (People at home), talkable through `Interiors.talkers`; the kingdoms' crowds use the same code (package D).
  Whoever wanders the streets keeps `Roads.YOUR_ROOM` from you (`_make_room`: they step aside if you arrive on top of them).
  Shopkeepers work all night (shops stay open). `--roadhomestest`; pictures `--roadhomeshots`.
- Kingdom towns and camps walk-in (task 59, package D; numbers, footprints and sets in `data/homes_kingdoms.json`): in every
  kingdom the keep is a stone great hall (12x8, 0.5 m walls, 4 m ceiling, double iron door: throne, braziers, banners, long
  tables) and the six houses (Inn, Weaver, Hunter, Healer, Miller, Old Cottage; grown, `kingdoms.house`) plus the Guild office
  and Material Trader (`Realms.KWORKS`, keeper behind the counter as in package C) are 0.3 m thin-walled Interiors houses.
  Laid out in `Realms._layout` by `RealmWorld.lay_kingdom`, kept in `RealmWorld.plans[realm]` (0 hall, 1-6 houses, 7 guild,
  8 trader; `k.houses` is gone, nothing new on `Realms.K`), drawn in `RealmWorld.build`, owner `k:<realm>` in Interiors;
  `RealmWorld.room_name` names the house for the HUD. The old [G] swap rooms (`World2.house_doors`/`enter_house`, `room_res`)
  are gone; `World2.HOUSEN`/`HOUSEL` stay: each house has its named resident (`Roads._kingdom_folk`, keys
  `home:<realm>:<i>`, names from `kingdoms.named` by `Talk.h32`, HOUSEL's lines as greetings through the persona's `lines`),
  at work inside by day, at table and in bed at night; the ruler's steward stands by the throne (`World2.STEWARDL`). The 18
  strollers (`Roads.town_crowd` with the kingdom's data: `live`, `ri0`, `posts`) go home at night (travellers lodge at the
  inn) and three guards keep the hall. The ruler's dais is 2 m further out (`kingdoms.ruler`, north street from z0 + 15),
  `RealmWorld.safe` reaches z0 + 58. Big round corner towers are back (owner: `kingdoms.towers` r 2.4, h 9.5,
  `RealmWorld.tower_at`/`tower_cells`: every tile round each one's foot is solid T_HOUSE except the wall's own). Outposts of
  the Yornlands (the old warcamps): the great tent is an open-fronted pavilion (`Shattered.lay_camp`/`lay_pavilion`/`draw_pavilion`, cloth, poles and ropes from `scripts/pavilion.gd`, map table,
  cot; burnt to low walls where nobody holds it) and the small tents are solid, each open toward the fire on a bedroll (`draw_tent`; ten: the two the pavilion stands on are left out, `Shattered.tents`); at the
  Measurers' camp Halewyn's tent is a pavilion and the other three are solid (`Orrin.lay_camp`). New furniture kinds
  (throne, brazier, longtable, carpet, banner, loom, rack, sacks, quern, maptable, bedroll) are drawn by `Interiors.parts`.
  `--kingdomhomestest`; pictures `--kingdomhomeshots`.
- Aldmoor walk-in (owner, task 59, package A): Aldmoor is 80x80 (`scripts/aldmoor_map.gd`, `AldmoorMap`: every building's
  rectangle and door side, spots, lamps, stalls, people's spots, districts, `footprints()`). Every building is a real one
  in the streets, entered by walking through its doorway (no key, nothing rebuilt; `Town.room` / `room_at` / `rooms` with
  each door and its way out, `place_name` for the HUD): the keep (`Town._keep`: stone mass round the Great Hall, ceiling
  6.5 m, grand doors south onto the forecourt, the court and throne by `Aldmoor.dress_keep`; a new game starts there,
  `Town.stand_in_keep`), its bailey and curtain wall (`_bailey`), the Adventurers' Hall (`_hall`, `Aldmoor.dress_hall`),
  your plot (`_plot`: a fenced lot for sale, or your house; `rebuild_house` swaps it in place when the Housing Office
  changes it), the Gilded Lemon, the stone Treasury and Stair-Keep, thin-walled (0.3 m) shops and works, and nine homes
  (`AldmoorMap.HOMES`, furniture sets in `data/homes_aldmoor.json`): cottages, Rosa's tavern, the chapel house, the guard
  post. Only the Old Kings' Hall is still a separate hall (`go_inside("kings")`). Townsfolk live in them (`People.home_of`,
  `settle`, `regrid` blocks every building and `_way` goes in and out by its door): home at night, asleep in bed from
  21:30 (`homes.json` `schedule`; you can talk to them, they wake grumbling), at work by day; nothing in a home to take.
  Big fat corner towers are back (`AldmoorMap.TOWER_R` 3.2, `tower_cells`: the whole square round each is solid).
  Save keys and station keys are unchanged (`door:castle`/`hall`/`house`/`lemon` stations are gone: you walk in).
  Every bed of your own is `Aldmoor.sleep` (`homes.json` `rest`): at night until morning, by day a nap, and lying down again straight
  after it until nightfall (`sleep_on`, an inn's room too); not twice in one day, because wishes, prayers and builders count days.
  `--aldmoormaptest`; pictures `--townshots`.
- Lower Aldmoor walk-in (task 59, package B; sets and numbers in `data/homes_aldmoor.json` "low" and `low_*` sets): the
  ten `Aldmoor.LOW_HOUSES` keep their footprints and are 0.3 m thin-walled Interiors houses, doors facing the road. Laid
  out with the world (`Realms._layout` -> `Aldmoor.low_lay`, before the roads: floors stamped over the trees, walls and
  furniture in `Interiors.wild`, doorsteps cleared, the ground laid flat round each house through `Realms.level_lat`, a
  "no hills here" lattice that is not a road), so you, monsters and animals all meet the walls; `low_collide` is gone.
  Drawn within 110 m (`low_build`, owner "low"; `low_origin()` = `low_at`). Old Maren keeps the Gatehouse Rest (house 0:
  bar, tables, three beds, sign) from behind her bar, Sister Pell has the shrine house (3: altar, a pallet), Corwen stands
  by his cart by day and sleeps in house 5, and the other seven households are named by trade only (`titles`, keys
  `low:<i>`; the three named keep `n:<name>`). Cottages have straw pallets (`Interiors.plan` takes a set's `bed_k`; the
  `pallet` part). Everyone is at work at home by day, at table in the evening, asleep from 21:30 (`low_tick`, talkable
  through `Interiors.talkers`). `--aldmoortest` (walls from both sides, monsters, doors, day and night); pictures `--lowershots`.
- Wild ruins and landmarks walk-in (task 59, package E; numbers and sets in `data/homes_wild.json` "struct"): towers
  (`kit` "tower", round or square; the leaning clock stays solid), fort keeps and barracks, library halls, vaults, the
  hollow tree, the grave chamber and the four legendary places (sea fort, observatory, giant's tomb, colossus) have a
  ground room behind a doorway (`Structs.room_kind`). The stairs down/up stand in that room (`stair_at`) and are walked
  onto (within `way_r`, re-armed `way_arm` off); climbing out lands at `exit_at` in the room. Every village house has a
  doorway facing the well (1.2 m lived, 1.6 m ruin) and an Interiors plan (`wild_home`/`wild_chapel`/`wild_ruin`); lived
  villages, kept keeps and barracks get hinged leaves and folk who go home at night. Walls under 0.6 m, rooms and solid
  furniture are `Kit.strips` boxes in `Interiors.wild` (from `_stamp_inside`; the new drawing takes no dice, so places
  not hollowed keep their shapes; villages are re-laid; archtest compares dry and real strips); thicker walls stay solid
  tiles. Drawn dressing is gated by the arch level `struct_inside`. `--structinsidetest`; pictures `--structinsideshots`. Not done: tree-town huts, the watch post, a
  restored place's furniture collision (stamped from its first condition).
- Ruins' floors and damage (play-through, Dec 2026): `scripts/ruin_floor.gd` (`RuinFloor`, all numbers and lists in
  `data/ruin_floors.json`). Eleven looks (keep, fort, tower, library, lab, vault, crypt, gaol, mine, crystal, tree; by the
  place's interior theme, `kinds` for the exceptions), each its own wall, floor, ceiling and stonework from sets already in the
  game and its own room uses (barracks, armoury, larder, study, coffers, niches, cells...). `Structs._floor` rolls rooms,
  stairs, chests and monsters exactly as before; `RuinFloor.dress` then stands furniture along the walls on its own dice,
  off the ways in, the stairs, chests and monsters, with a way past every piece; above `walk_over` it is solid
  (`Dungeon.thin`). Models: `HomeKit` reads a second file, `ruin_kit.glb` (`tools/art_kit/scripts/ruin_props.py`).
  Damage by condition: below ground `wear`, above it `Structs.Kit.wear` (`outside`): ragged tops where walls broke, stones
  fallen out with a heap at the foot, lost merlons and cracks (pieces
  of the kit, as many as the place has stone for), moss and soot (decals, `Structs.wear_of`). Its own dice and
  never solid, so shapes and solids stay. Above ground every wild structure wears one stone (`Structs._vmat`, strength 3: at 1 it stood black
  in daylight). `--ruinfloortest` (`PLACES=99` walks every ruin floor); pictures `--ruinshots`.
- Signs, not floating text (owner): `scripts/signs.gd` — `Signs.board` (a wooden board, carved lettering on both faces:
  shop signs, stall boards, door plaques, coach posts), `Signs.post` (a signpost beside a thing out in the wild: a ruin's way in,
  a gate's portal, a cave, a home for sale), `Signs.posted` (a name across a lane) and `Signs.tag` (a small name over a person or a thing).
  "\n" in a board's words makes a second line. The Old Kings' Hall has its names on boards over the statues (`Vast._name_board`), the
  Sanctum's eleven gods are stone people (`Folk.to_stone`) with a name plate on the foot, the Ancient Dwarven Forge's name is on its hood.
- Gates and plants: `Gates.find_spot` steps aside to where nothing grows through the stone base and the ground is near level, `Gates.build`
  turns the signpost to the clearest side (`plants_near`). On a slope the base's top is level with the highest ground round it, with a second
  step below; `Wild.keep_bare` keeps tufts and pebbles off it (nothing saved). Built and cave gates call
  `SkyDay.roofed()`: the day's sky and sun shone in there and glossy walls mirrored it as white lines (wild caves and ruins still have it). Cacti (`tools/art_kit/scripts/cactus.py`): six shapes in `land_art.json` `tree_sets`, colours in the vertices.
- A ruin says how dangerous it is inside (`Structs.way_lv`): in the door's prompt and, once you know its name, in the HUD line on its ground.
- Village squares and the ground under wild houses and ruins are trodden earth with soft edges (`Wild._trodden`, drawn like a road); a
  kingdom keeps its stone. Under the open sky the fog takes the colour of the sky behind a thing (`fog_aerial_perspective`, sky.gd).
  `SkyDay.tick` sets the haze's distances and then calls `Game._view_fog` itself: any line that sets them later in the frame
  puts a wall of haze at 95 m in front of the far view (world2test). The sky's `fogc` is linear.
  The far land wears each land's `far` colour (`land_art.json`: its ground textures' mean; change them with the textures), painted on a worker.
  Its hills wear the same picture without the lakes (`dry`): a pixel of lake is 32 m wide and turned the hills beside it teal.
  Out to `World2.FAR_R` (512 m) it has the world's own hills (`far_land`, from `Wild.lat_raw`) and groves where Wild grows trees (`far_trees.glb` from
  `far_trees.py`: one MultiMesh a shape, crown colours `far_trees` in `land_art.json`); beyond that it is flat and bare.
  On four cores Godot gives plain `add_task` work ONE worker, the one that makes the ground at your feet: anything long goes in the
  fast lane (`add_task(..., true)`, as `World2._far_ring` does), and asks `Realms.flat` / `Wild.lat_raw` with only the `spots` near it.
- Monster weapons and shots (owner): `scripts/monster_gear.gd` (`MonsterGear`), `data/monster_gear.json`, models from
  `tools/art_kit/scripts/monster_gear.py` in `assets/models/monster_gear`. Bodies hold their weapon in a closed right
  fist (`MonsterGear.Fist`, a SkeletonModifier3D over every clip: fingers shut, haft across the palm, up and forward while the arm hangs,
  point first in a thrust; `fist`, and `rest`/`grip` per weapon; an entry with `rot` is fixed to the hand bone instead), sized to the
  body once in the world (`_fit`); shots with a `tx` fly as real things (dagger, arrow, axe, bone, rock/boulder, web, bomb),
  mushrooms puff drifting spore clouds that seek you. Goblins roll a kind (`Enemy.gear`: sword 60, archer 20, bomb 10,
  shaman 10) and attack as it (`Game.goblin_attack`, `goblin_cut`). `--monstergeartest`; pictures `GEAR_ONLY=1 --monstershots`.
- Sounds (owner): `tools/sound_kit/sounds.py` synthesizes everything (no samples, no AI) into `assets/sounds/<group>/`
  with `sounds.json`: 20 per monster body (`mon/<body>_<chatter|alert|attack|hurt|death>_<n>`), 20 per townsperson voice
  (`folk/<man|woman|oldman|oldwoman|child|guard>_<greet|talk|laugh|think|bye|work>_<n>`), footsteps on 7 surfaces, 14 loops
  (`amb/`: rain, wind, blizzard, forest day/night, town, dungeon, cave, sea, swamp...), one-shots (`fx/`: thunder, doors,
  gate, chest, waystone, splash). `SoundBank` picks and loads them; `Sfx.play_bank` / `Sfx.play_at` (3D, fades with
  distance); `Enemy.voice`, `Folk.say`; `Ambience` (`g.ambience`) plays place + weather loops, thunder, your footsteps.
  Numbers in `data/sound_tune.json`. `--soundtest`.
  Fight sounds (group `fight`, played by `AttackFx.sound`): `tools/sound_kit/fight_sounds.py <out> [name ...]` builds only what you name. Each kind
  of attack has its own warning, `cue_*` (steel, `beast`, `stone`, `wet`, `bone`; cast, throw), learned by ear: the heavy ones build and stop dead where
  the blow comes. `... <out> check` measures them and fails when two are too alike.
- Admin menu (owner): Pause -> "Enter a code" -> `admin` opens `scripts/admin.gd` (items of any rarity, materials, heal,
  coins, levels, gear, time, held weather `SkyDay.force_wx`, open/break/close gates, travel to Aldmoor, the kingdoms, the
  Depths; the page Yornlands: go to a stronghold, hand it to a crown, send a band or a raid, wake a Great Beast, set your standing). A fixed list of actions in `run()`; typed text is only compared with "admin" or used to filter the item list.
  `--admintest`.
- The Site of Grace was removed from town (owner): the Level Up page (`stations` mode `grace`) opens from the inventory.
- Music kit: `tools/music_kit/` (`compose.py` + `songs.py`) writes songs as notes and renders them with FluidSynth and free
  soundfonts (GeneralUser GS in `/opt/soundfonts`, FluidR3 GM), mastered with SoX/FFmpeg. No AI. The 82 songs in `music/`
  replaced the old 133 (owner, 20 Dec 2026); `build_index.py` writes `data/soundtrack.json`, read by `Music` (`TRK`
  moods, `TRKT` Titans, `land_songs`). `Game.play_music` takes a mood (old song names map via `Music.old_mood`).
  Guide and licences: `docs/Music_Kit.md`.
- World map as a dark atlas (task #50): `scripts/atlas.gd` (`Atlas`), numbers in `data/atlas.json`, art from
  `tools/art_kit/scripts/map_atlas_art.py` in `assets/ui/map/`. `worldmap.gd` keeps the plain picture `img` (far view)
  and paints the inked one on first open, kept as `user://worldmap_atlas_<hash>.png` (hash of `CACHE`, atlas.json and
  `Atlas.PAINT_V`: bump `PAINT_V` when `paint` changes). The HUD minimap is `Atlas.mini` (built from `wild.tile()`), drawn
  on `hud.mini_ci`, a layer the deep-blue theme leaves alone; `wild.minimap()` is no longer used, so a new wild tile
  type must be added to `Atlas.mini`'s match (unknown tiles show as grass). The world map is off the blue theme.
  `worldmap._txt` only asks for a name; `_letter` places them all once the map is drawn, the lands' own included, off each other and off
  your arrow (one without room waits until you zoom in): never letter the map another way.
  `--mapatlastest`; pictures `--mapshots`.
- Play-test round 1 fixes (22 Dec 2026, `--playfix2test`, pictures `--playfix2shots`): `monsters.json` `_tune` holds
  `lords` (floors 1-8: how much of their damage), `volley` (`Game.volley_k`: the first shot of one attacker's
  volley hurts in full, the rest a little), `arrive` (no monsters near where you come in on floors 1-2, nor the lord's
  hall as the next room: `start_floor` draws again, up to 20 times) and `summons`
  (most a caller keeps, `Enemy.kids`). A holy shot no longer heals a boss, and bosses don't regenerate.
  `prog.best` is the deepest floor you stood on and rises as you play; `Deep.cleared()` is how many are behind you
  (`prog.cleared`): the Chronicle's floor deeds use it. A sack keeps `slots` and puts each thing back in the hand or
  hotbar slot it came from (or the next free one); its ten minutes (`left`) run only while you play. On floors 1 to `keep_coins_floors` (`data/start.json`) of the Depths your coins stay with you;
  after a death there the merchant has fresh stock, and he always has potions (`Stations.POTION`). A weapon bought with an empty hand goes straight
  into it (`Stations.take_home`). `--skilltest`. Shots: `MonsterGear.your_shot`/`glow`/`pool_tex` (thrown weapons fly as themselves, magic is
  a soft glow; never a plain ball). Fists hit when the fist gets there (`FPMoves.timing`). Riding, your hands rest on
  the reins (`rein_k`, `fp_arms.json` `reins`).
  Riding reins are `Harness.reins` (bit to your two hands). Horses' tails: `horse_tail.py`, then their manes:
  `horse_mane.py` (each run once per model, on the original; the Duskmane's, mount and great beast, are violet and glow), and last `horse_hair.py` (fine strands and a dull sheen in
  the normal and roughness maps, or the hair shines in bars; not the Duskmane yet); `bridle.py` makes each ridden horse a bridle of straps for its own head.
  Weapon icons: `wp_assemble.py icons` renders them from the parts, then `icon_bolden.py` makes them thick and bright; in the grip
  models `primary` is the metal caps and `secondary` the wrap or shaft (`weapon_parts.json` had it the wrong way round); a big icon drawn small goes through
  `ItemArt.soft` (the canvas filter is nearest, thin lines vanished; `assets/icons` import with mipmaps). Place names stand on
  boards (`Signs.posted`). `Lemonade.danger` = the level a hunted foe comes at, shown wherever the hunt is named.
  Lamps are `HouseKit.lantern` (doors, Aldmoor's and the road towns' posts). A chunk's road mask `pm` is made in `Wild._shape` with
  the next chunks' tiles, so roads join at the borders; a land's `tint` colours its grass only. What a caller raises behind a
  gate wears that gate's look (`Game._summon_look`). `--watertest`'s "view moves smoothly" depends on the frame rate: on a busy
  machine run it with `--fixed-fps 60`.
- Play-test round 2 fixes (22 Dec 2026, `--playfix3test`): foes keep `Enemy.near` from you (their own radius, plus your
  horse's body while you ride: `_tune` `touch.ride`), so stop distance, touch, leap and roll all use it, not `cr`. Mines
  keep `mines.gap` apart. A shot with `wave` is one piece of a slash: `MonsterGear.wave`/`wave_fit` widen the pieces so
  they stay one curved band. Behind a gate a void blow ignores half your armour (`foes.json` `blows.void_def`,
  `Gates.void_def`), and burn and poison follow what got through; elsewhere void still ignores it all. A dropped sack is
  `grave_sack.glb` (`grave_sack.py`). A save made at home wakes you at home. HUD text widths are remembered
  (`UIKit.measure`), and a button with no room isn't drawn. The title only prebuilds bodies without a model.
- Play-test round 3 fixes (23 Dec 2026, `--playfix4test`): out in the wild, once you already stand in solid ground (down on a
  mountainside, or pushed into a tree) `Move._way_out` lets you walk on until you are clear; from open ground every wall still
  stops you. A giant's push ends in `Vast._off_wall`. `Game._clear` empties `Structs.inside`, so what a ruin holds goes
  however you leave it (death too); the Sanctum's statues belong to its floor (`g.dun`). Bounties and bandit camps stand on
  `Lemonade.open_near`. The Sleeper has one pit a floor (`Deep.make_pit`, never in the lord's hall); it is also the one
  that counts as one of the Vast. The plain wand and the iron bow's limbs are wood. No snow on `Wild.HOT` lands' hills; the
  ground beside a town's paving is one mid tone (lighter was white at noon). Rain and snow close the sky fully, and a
  raindrop fills its quad (`weather_mat` streak). Lumeth's glow follows its painted hide, each part in its own colour.
  The Sleeper's pit wears the pack's stone and the carved face (`Vast.model("sleeper")`), looking up.
- Play-test round 4 fixes (23 Dec 2026). Saves: every save file goes through `Saves.put` (written beside the old one, read back, moved
  over; the one before stays as `.bak`) and `Saves._read` takes the first copy that reads, so a power cut loses nothing. Ask with
  `Saves.there`, delete with `Saves.forget` (by hand a copy would bring the save back). A world backup carries `chars.json`;
  `Final.restore` finds or adds its characters (`Chars.take_in`). `--finaltest`, `--chartest`.
  Keys: a text that names a key writes `{key:<name>}` (`Final.NAMES`) and goes through `Final.keys` (`Game.say`, the hints and the
  stations' pages do it already; one word: `Final.key_name`). It shows the player's own key, or the pad's button while a pad is in use
  (`Pad.using`); `--talktest` fails on a key called by its letter. A key that is taken changes places with the other action (`Final.bind`). Controller (`scripts/pad.gd`): in play each
  button does what `PLAY` says; on a page the left stick moves the pointer, A clicks, B is Esc, the D-pad picks, the right stick
  scrolls. The key events it makes carry the meta `pad`, its mouse events the device `Pad.MINE`. `Game.paused()` is the one list of
  pages that stop the game. In split screen player 1's HUD keeps to its own half, drawn smaller (`Split._fit`). `--padtest`.
  While you fight a giant (`boss_fight` with a `guard`) nothing else wanders in. Out in the wild nothing appears before your eyes: monsters and animals come in at `Game.unseen` (near you behind your back, far out
  where you look, and leave sooner at your back; numbers `monsters.json` `_tune.wild`). Whoever is to come in at a spot of its own asks
  `Game.out_of_sight` (a wagon's ambush, a war front), and someone who comes to speak with you walks up from `Game.behind`, only when
  `can_meet`. While you are in a cave, gate or ruin `Wild.warm` makes the land outside ready. `--wildtest`, `--storytest`, `--spectest`, `--cavetest`.
  Kingdoms and towns far off are their real buildings as plain shapes (`World2._far_boxes`, from the same plans; colours in `arch.json`
  `far`: change them with the textures); Aldmoor's outside (`Wild._build_castle`) has the town's own towers and keep. Snow is one box of
  flakes that goes with your eye (`sky/snow.gdshader`), the riftstorm's front `sky/storm_wall.gdshader` (under it the day goes dark: `SkyDay.tick` `gloom`). A bare hand is rounded off at the
  joint and the body's own wrist fills it (`FPArms._fit_mesh`, `fp_arms.json` `wrist_round`, `wrist_fill`; gloves keep their cuff). `Game._keep_fx` keeps one hidden example of each effect you meet early, made behind the title:
  the engine drops a look with the last thing that wears it and builds it again at the next blow. A new effect many fights use goes in its list (the monsters' attacks: `AttackFx.warm_steps`, one a frame).
- The land is made off the main thread: `Wild.stream(sync)` builds its pieces on every worker at once, `Wild.warm` (Town's
  gate tick, within 40 m of the West Gate) builds what lies outside before you step out, and code that looks far ahead asks
  `Wild.has_ground` first (null now, ask again) instead of `tile()`/`is_wall()`, which make a missing chunk on the spot
  (70 ms). The every-second search for landmarks and halts is `Move.site_near`; `World2._far_plant` lays out the far trees
  on a worker. A 780 m ride: 22 frames over 100 ms before, none after.
- One big thing a frame: whatever builds a village, giant, ruin, gate or halt in its tick asks `Game.turn()` last, just before
  building (false: ask again next frame; asked and then nothing built starves the rest, give it back with `turns += 1`).
  A test that goes somewhere waits until the place is built (up to 30 frames), never a fixed 2 or 3.
  `Game.veil_on()` is the short dark on stepping outside or through a gate, held (1 s at most) while something still waits
  its turn. A gate's layout, vault, rock and roof are arithmetic (`GateVault.make`, `RockFace.make`, `make_roof`: no nodes,
  no game state) done on a worker from 14 m off (`Gates.get_ready`, `spawn.ready_within`; `enter` waits if it isn't done).
  New gates look at one place a frame (`_open_next`); `find_spot` is the same search all at once. `People._glb` keeps read models.
- Main roads go round what was built beside them (`Realms._round`, `_way_round`: houses, walls, ruins, cave mounds; 1 m
  steps, three tiles clear); a road that meets nothing is unchanged. A minecart ride keeps both its halts standing
  (`ride.halts`) and each lays its half of the line (`TRACK_FAR`), so the rails never end in the open.
  Track and cart lean with the ground, along and across (`_lay_chunk`, `_ride_tick`), and no tuft or pebble grows between the rails
  (`Transport.on_track`). `PropKit.baked_mesh` bakes in where the model's mesh stands (the track lay 4 cm low and 0.8 m along without it).
- `mega_models.py` must export materials ("EXPORT"): without slot names every giant fell back to plain stone (`--megatest`
  checks the names).
- Powers (owner, 23 Dec 2026; their request word for word, what was decided and how it is built: `docs/Powers_Spec.md`): 71 powers, each a row of
  `data/powers.json` (all numbers; `_tune.cap` holds the whole multiplier at x40), bought with Power EXP (all EXP also goes into that purse: `Skills.give_xp` ->
  `Powers.earn`) or earned in 22 missions (`data/power_missions.json`), five ranks, four worn at a time (hold Left Alt and 1-4, action `power`; slots change only
  when nothing is after you), 17 fusions that switch on by themselves. `scripts/powers.gd` (`Powers`, `g.powers`, save key `prog.powers`, per character) adds up what is
  worn and answers the game's questions at every blow, wound, kill and step; `power_moves.gd` is what using one does; `power_allies.gd` the shadows, wolves and
  sentinels; `power_looks.gd` glowing fists and what surrounds you; `power_missions.gd`; `powers_ui.gd` the page (a tab beside F9's Skills, a button by Level Up)
  and the HUD's four slots; icons `assets/ui/powers/` from `tools/art_kit/scripts/power_icons.py`. A new power is a row made of the words listed at the head of
  `powers.gd` and `power_moves.gd`, never code of its own. Whatever a blow sets off besides (lightning, doubles, thorns, shadows, wolves) is struck with
  `Game.hit(..., no_chain = true)`, or it would set itself off for ever. All health you get back goes through `Player.mend`. Separate from the traditions (`spec.gd`,
  F5-F8), whose fist bonus `Spec.base_dmg` already holds: never count it again. A test with frozen frames must turn the player's node itself (aiming follows the
  camera). `--powerstest` (`PW=each,fusions` runs only those parts).
  Missions are begun by asking a working person or reading a sign (`pw:<sign>` through `Spec.near_station`). They count from what the game wrote down
  (`_count`, `_seed`) or from their own counters in `prog.powers.c`; begun ones are in `.m`. Ketteridge and your shadow fight by
  `data/foes/knight.fists|shade|shade_bow|shade_cast.json`, never die (`yields`) and are fitted to you by `_tune.fight`. `PW=missions` (`PM=<parts>`;
  `PM=levels` prints how hard both fights are).
- The two kingdoms of the Yornlands (owner, 23 Dec 2026, "Build the kingdoms"; their words: `docs/Update_Spec.md` section 4; what was decided: `docs/Yornlands_Spec.md`):
  Varrowmark and Saelith fight for ever over ten strongholds on the old warcamps' ground. The war is numbers in `prog.yorn` (a world key), changed only by
  `scripts/yorn/yorn_war.gd` (`YornWar`, all static: a step a minute of real time wherever you are, at most 240 to catch up). `scripts/yorn/yornlands.gd`
  (`Yornlands`, `g.yorn`) shows it near you: `stations` is the one list of whatever can be used or spoken with there (put a row in, take yours out with `drop`);
  `holds` stands the strongholds up (an outpost keeps the camp's ground, tents and pavilion, the cloth and banners are its owner's; the two capitals are `YornCity`, laid
  out with the world, plans in `data/homes_yorn.json`); `troops` are the soldiers, bands and hunters (Saelith's lancers ride and get down to fight); `beasts` the cocoons
  (`cocoon_stage1..5.glb` from `yorn_cocoon.py`, a light at their node `core`) and the one Great Beast; `court` the rulers, nobles and captains, whose page is `yruler`
  (acts begin with `yo`). In a stronghold that has only now come up round you they are simply there (`fresh`); where one changed hands they come and go unseen. While the screen
  is dark (`veil`) court and soldiers don't wait for their `Game.turn()`: a capital is some 50 pieces and takes them all. A soldier is a dictionary with a `Folk`, not an Enemy: `mark` names the one a monster fights now, `struck` lets
  him take the blow; those of a crown at -25 or below are real monsters (meta `ysol`). A Great Beast (metas `yb`; a cocoon `cocoon`) has a table of its own in `data/foes/big_gb_*.json` (Thornmaw's is
  `name_thornmaw.json`: the story's Thornmaws share his body), never loses you, keeps its wounds (`b.hp`) and Duskmane gives in instead of dying (`yields`).
  A table's `far` says from how far off it attacks; a model row's `hover` is how high it hangs between two attacks, `mouth` where its breath and shots start (as the head bone sees it). Every number and every line of news is in `data/yornlands.json`. `Realms.camps`' rows, ids and `prog.camps`,
  `prog.prep` never change (a name goes into `holds` there). `--yornlandstest`, `--yornwartest`, `--yornsavetest` (four real saves from the ten warlords' time, `tests/old_saves`),
  `--yorncitytest`, `--yorntroopstest`, `--yornbeaststest`, `--yorncourttest`, `--yornfoestest`, `--yornalltest` (one long day of it, all parts together); pictures `--yornshots` (`YS=<names>`).
  Whoever still has a place to march to (meta `goals`) marches on however far off you are (`FoeMind.stays`).
- Not built (owner to decide): the Varrowmark Warhorse and the Saelith Courser for coins and standing (Update_Spec section 5; both have models), a separate Hunter rank,
  a Gate Forge recipe, the spec's six more themes (need art), monsters from breaks attacking towns.

## Asset packs (`assets/`, pack scripts in `scripts/<subfolder>/`)

The dark-fantasy art overhaul: PBR texture sets (`assets/textures/<group>/<set>/{high,medium,low}`),
rigged models with animations (`assets/models/`), icons, and drop-in scripts (`scripts/quality`, `world`,
`nature`, `sky`, `water`, `weather`, `creatures`, `people`, `gate`, `items`, `yorn`). Guides:
`docs/Asset_Pack_README.md` and `docs/Batch*.md` / `docs/*_Pack.md`. They are wired in.
Autoloads `Quality` (follows the game's own quality setting), `LandLooks` (the pack's `Lands`), `Nature` and
`PeopleKit` (the pack's `People`), renamed because the game already has `class_name Lands`/`People`.
What draws what: people `folk.gd` + `data/folk_looks.json`; monsters/bosses/dragons `scripts/creatures/enemy_look.gd`
+ `data/enemy_models.json`; animals/pets/mounts `scripts/creatures/pack_beast.gd` + `data/animal_looks.json`;
items/icons `scripts/items/item_art.gd` + `data/item_art.json`; world `scripts/world_art.gd` + `data/land_art.json`.
Each falls back to the old procedural build if a file fails to load. `--packtest` checks the pack scripts compile.
Tests share one `user://` save folder across checkouts: never run two Godot tests at once.

**Textures already swapped in (via `scripts/art.gd`):** every wall, floor, roof, ground and rock surface
(`Art.surface` / `Art.PBR` maps each old key to a pack set; `Art.tier()` picks low/medium/high from the
quality setting), people's cloth, leather, mail, skin and hair (`Art.CLOTH_PBR`), oak bark, and the moon
(`sky.gd`). Kept on the old art on purpose: leaf, window, ladder, tuft, wool/gambeson (the pack's wool is a
houndstooth check: nothing in the game wears `people/wool`), and the player's own Depths pictures (`YourArt`). `Art.VC_BALANCE` keeps vertex-coloured
land surfaces neutral. Screenshots for checking art: `tests/shots.gd` (see its header; needs xvfb, ~5 min). The pack's land table
is `data/land_looks.json` (renamed: the game's own `data/lands.json` is different data). Note the pack wants
an autoload named `Lands`, which clashes with the game's `class_name Lands` — resolve before registering.
**People:** `Folk` (every NPC, your third-person/gear-screen body) builds the pack's rigged person via the
`PeopleKit` autoload and plays its clips; which look draws whom is `data/folk_looks.json` (plus a `who` argument
to `Folk.make`). The old box body is the fallback. Close-up pictures: `tests/folkshots.gd`.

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
| Skills, levels, specializations, powers | `skills.gd`, `spec.gd`, `powers.gd`, `power_*.gd`, `powers_ui.gd` |
| Aldmoor (start town) & stations | `town.gd`, `aldmoor.gd`, `stations.gd`, `people.gd`, `folk.gd` |
| Talking to NPCs (no AI, rule-based) | `talk.gd`, `talk_ui.gd` |
| Open world, roads, kingdoms, places | `wild.gd`, `world2.gd`, `roads.gd`, `realms.gd`, `realm_world.gd`, `realm_ui.gd`, `lands.gd`, `places.gd`, `structs.gd`, `expeditions.gd`, `worldmap.gd`, `transport.gd` |
| The Yornlands' two kingdoms | `yorn/yornlands.gd`, `yorn/yorn_*.gd` |
| Special regions | `shattered.gd`, `vast.gd`, `wyrm.gd`, `king.gd`, `orrin.gd`, `deep.gd`, `divinity.gd`, `myth.gd`, `final.gd` |
| Mounts, pets, breeding, fauna | `mounts.gd`, `breed.gd`, `pets.gd`, `fauna.gd` |
| Story, quests, journal | `story.gd`, `pages.gd`, `quests.gd`, `book_ui.gd` (the opening cutscene `cine.gd` and the intro pages were removed, owner 20 Dec 2026; a new game starts in the castle hall via `Game.first_steps`) |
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
- The game's words must be true. `--talktest` reads every sentence of `data/*.json` and `scripts/`: it fails when one names a
  thing that was taken out (`GONE`) or when a place is not where the words say (its table, checked on `AldmoorMap` and the
  world plan). It also walks a new character by the first words to the King, a shop, the Stair-Keep and floor 1. When
  something goes or moves, change the words and add to both lists. The creator's line follows `data/start.json`.
- A new game starts with an Iron Sword in hand (`data/start.json` weapon) and King Aldric's first talk is his errand
  (`story.json` ERRAND): tests that talk to him set `prog.story.c.errand` to 4. Held models leave the hand at once
  (`Game._vm_drop`), so the new one keeps its name (`PackWeapon`). The selftest's Colossus fight runs in Creative mode.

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

## Building a download (Windows)
- Export templates for 4.5.1 live in `~/.local/share/godot/export_templates/4.5.1.stable/` (fetched from the Godot
  GitHub release; only the Windows ones are installed). `godot --headless --path . --export-release "Windows Desktop"
  "build/Creators Lemonade.exe"` writes the exe and a separate `.pck` (embedding is off: the pack is over 2 GB).
- Trying the finished package here: unzip the release; `PKG_TESTS=<zip of tests/*.gd> godot --main-pack <pck> --headless --script
  tools/release/pkg_driver.gd -- --<name>test` runs any test on the package's own data. The real .exe runs in Wine: `apt-get
  install --no-install-recommends wine64 xdotool`, `mkdir -p /run/user/0` (or wineserver crashes), Xvfb, then
  `WINEPREFIX=<dir> WINEDLLOVERRIDES="mscoree,mshtml=" /usr/lib/wine/wine64 "Creators Lemonade.exe"`, pictures with `import
  -window root`, keys and clicks with `xdotool` (slow: put `{"quality":"potato"}` in its settings.json).
- `tools/release/*.txt` go into the zip: How to play, and the engine's and fonts' licences (`licences.gd` writes them; again after an engine update).
- 3D textures import as VRAM compressed (S3TC) with mipmaps; model and item textures are capped at 1024, the Ultra
  ("high") surface tier at 1536, so the zip stays under GitHub's 2 GB release-file limit. UI and icons stay lossless
  (code reads their pixels). Files sent in chat are capped at 400 MB and this session can't create releases, so
  `.github/workflows/windows-build.yml` builds on GitHub and publishes one zip on the Releases page: push a tag
  `build-YYYYMMDD` (or Run workflow from the Actions tab). From a Claude session, tag pushes are refused (403), but
  `gh workflow run windows-build.yml --ref main` starts it (the release is then tagged `build-YYYYMMDD-HHMM`) and
  `gh run view <id>` shows how it went.

