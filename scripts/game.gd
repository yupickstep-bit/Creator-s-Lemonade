extends Node3D
## The game: builds each dungeon floor, spawns monsters, runs combat, loot and the stairs.
## Ported from the JS game's dungeon mode (startFloor0, spawn, fire0, hit, eFire, hurtP).

const MAX_EP := 160
## the 'weapon' for ability damage (frost nova, storm, arcane, retaliate)
const ABIT := {"cat": "atk", "pat": "nova", "elems": [], "traits": [], "dmg": 0.0, "ench": [], "sock": [], "rar": 0, "name": "ability", "mod": ""}          # enemy projectiles on screen at once (same cap as the original)

var dun: Dungeon
var player: Player
var hud: Control
var env: Environment
var music: AudioStreamPlayer
var view_model: Node3D
var floor_n := 1
var time := 0.0
var enemies: Array = []
var pshots: Array = []       # your projectiles
var eshots: Array = []       # monsters' projectiles
var fx: Array = []           # short-lived effects
var pending: Array = []      # delayed blasts (meteor, flask)
var pickups: Array = []      # coins, hearts, weapons, chests
var guard: Enemy = null
var boss_fight := false
var stairs_sealed := false
var over := false
var msgs: Array = []
var reveal_t := 0.0
var near_pick = null
var _mats := {}
var best_floor := 1
var show_char := false
var inv: Control
var inv_vault := false
const VAULTMAX := 48
var vault: Array = []    # kept through death, saved with the slot's progress
var title: Control
var lounge: Control       # Lefisha's Lounge, where characters are made
var forge_ui: Control     # the Forge (the Crafting Table opens it)
var in_title := true
var slot := 0
var codex := {}          # every creature number you've met
var life := {}           # life stats for this computer
var autosave_t := 60.0
var extras: Extras
var town: Town
var stations: Control
var in_town := false
var prog := {}            # this slot's lasting progress: Vault, best floor, levels, treasury, trophies
var stock: Array = []      # the merchant's wares
var elev_ui: Control
var craft: Control
var part_uid := 0
var wild: Wild
var depths: Dungeon
var in_wild := false
var room := ""            # the walk-in room you stand in, or "" (Interiors.frame)
var wild_spawn_t := 0.0
var low := {}            # Lower Aldmoor, built when you come near it (scripts/aldmoor.gd)
var wild_lv_t := 0.0
var prebuild: Array = []   # monster body shapes still to build (one per frame)
var look_t = null      # the monster you're aiming at, for the HUD
var look_cd := 0.0
var hazards: Array = []
var timers: Array = []
var _quiet_t := {}   # pop text -> when it was last shown (combat_feel.json numbers.quiet)
var shake_t := 0.0
var foe_light: OmniLight3D   # falls on monsters only (Enemy.LAYER), so you can read them in the dark (combat_feel.json foe_light)
var flame_cd := 0.0


func _ready() -> void:
	randomize()
	var we := WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 2.0
	env.fog_depth_end = 13.0
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.6
	we.environment = env
	add_child(we)
	dun = Dungeon.new(); add_child(dun)
	depths = dun
	wild = Wild.new(); wild.g = self; wild.visible = false; add_child(wild)
	sky = SkyDay.new(); sky.g = self; add_child(sky)
	ambience = Ambience.new(); ambience.g = self; add_child(ambience)
	fauna = Fauna.new(); fauna.g = self; add_child(fauna)
	mounts = Mounts.new(); mounts.g = self; add_child(mounts)
	pets = Pets.new(); pets.g = self; add_child(pets)
	transport = Transport.new(); transport.g = self; add_child(transport)
	tp = ThirdP.new(); tp.g = self; tp.on = bool(Settings.val("tp")); add_child(tp)
	realm_world = RealmWorld.new(); realm_world.g = self; add_child(realm_world)
	gates = Gates.new(); gates.g = self; add_child(gates)
	shattered = Shattered.new(); shattered.g = self; add_child(shattered)
	yorn = Yornlands.new(); yorn.g = self; add_child(yorn)   # the two crowns' war over the Yornlands (scripts/yorn/yornlands.gd)
	places = Places.new(); places.g = self; add_child(places)
	vast = Vast.new(); vast.g = self; add_child(vast)   # the giants of the first age (Part 39)
	wyrm = Wyrm.new(); wyrm.g = self; add_child(wyrm)   # the Wyrmreach: dragons, Anelse, the God Dragons (Part 40)
	king = King.new(); king.g = self; add_child(king)   # the Chained King and Yusoshi's lamp (Part 41)
	div = Divinity.new(); div.g = self; add_child(div)   # the Eleventh Divinity (Part 41)
	story = Story.new(); story.g = self; add_child(story)   # the storylines, the Kingdom page, the quest tracker (Part 42)
	pages = StoryPages.new(); pages.g = self; add_child(pages)   # story pages with art (Part 43)
	Divinity.setup()
	quests = Quests.new(); quests.g = self; add_child(quests)
	orrin = Orrin.new(); orrin.g = self; add_child(orrin)   # Orrin's Silence and The Ninth Name (Part 43)
	base = Base.new(); base.g = self; add_child(base)   # gathering and base building (Part 44)
	myth = Myth.new(); myth.g = self; add_child(myth)
	final = Final.new(); final.g = self; add_child(final)
	blades = Blades.new(); blades.g = self; add_child(blades)   # Anelse Blades (Part 47)
	deep = Deep.new(); deep.g = self; add_child(deep)
	spec = Spec.new(); spec.g = self; add_child(spec)   # the 13 specialization traditions (Part 48)
	powers = Powers.new(); powers.g = self; add_child(powers)   # the 71 powers (scripts/powers.gd)
	split = Split.new(); split.g = self; add_child(split)   # two players on one screen (Part 50)
	world2 = World2.new(); world2.g = self; add_child(world2)   # the map you uncover, the far view, rain, the signpost, the gate, animals, companions (Part 49)
   # the Sleeper Below, Satan, the gates of Aldmoor (Part 47)   # the loading screen, key rebinding, save backups, the reach arc (Part 46)   # alpha and water monsters, Mythical items, the Coin Cave (Part 45)
	story.add_ach()   # the storylines' achievements, now that the achievements page exists
	div.add_lore()   # the Divinity's chapters and journal pages
	chron = Chronicle.new(); chron.g = self; add_child(chron); chron.add_lore()   # your Chronicle; the newer chapters of the old one
	lemon = Lemonade.new(); lemon.g = self; add_child(lemon)   # the Gilded Lemon: lemonade, rumours, secret missions (scripts/lemonade.gd)
	Realms.ensure()   # the kingdoms, dungeons and roads are laid out once (about 0.2 s)
	extras = Extras.new(); extras.g = self; add_child(extras)
	feel = CombatFeel.new(); feel.g = self; add_child(feel)
	hints = Hints.new(); hints.g = self; add_child(hints)   # one-line tips for new players (scripts/hints.gd)
	tactics = Tactics.new(); tactics.g = self; add_child(tactics)   # smart, fair monster fighting (scripts/tactics.gd)
	strikes = Strikes.new(); strikes.g = self; add_child(strikes)   # the monsters' real attacks (scripts/strikes.gd)
	mind = FoeMind.new(); mind.g = self; add_child(mind)   # what they notice, remember and want (scripts/foe_mind.gd)
	kit = AttackFx.new(); kit.g = self; add_child(kit)   # what their attacks look and sound like (scripts/attack_fx.gd)
	town = Town.new(); town.g = self; add_child(town)
	player = Player.new(); add_child(player); player.g_ref = self; player.mv = Move.new(self, player)
	var lamp := OmniLight3D.new()   # the light you carry
	lamp.light_color = Color("#ffd7a0"); lamp.light_energy = 0.9; lamp.omni_range = 5.5; lamp.position = Vector3(0.15, 0.1, 0)
	lamp.light_cull_mask = 0xFFFFF & ~FPArms.LAYER   # not on your own arms, inches away (scripts/fp_arms.gd)
	player.add_child(lamp)
	var F: Dictionary = CombatFeel.D().foe_light; foe_light = OmniLight3D.new()
	foe_light.light_color = Color(str(F.color)); foe_light.omni_range = F.range; foe_light.omni_attenuation = F.fade; foe_light.light_specular = 0.2
	foe_light.position = Vector3(F.at[0], F.at[1], F.at[2]); foe_light.light_cull_mask = Enemy.LAYER; player.add_child(foe_light)
	_make_view_model()
	music = AudioStreamPlayer.new(); music.volume_db = -10.0; music.bus = "Music"; add_child(music)
	soundtrack = Music.new(); soundtrack.g = self; add_child(soundtrack)
	figure = Figure.new(); figure.g = self; add_child(figure)
	graves = Graves.new(self); add_child(graves)
	pad = Pad.new(); pad.g = self; add_child(pad)
	var layer := CanvasLayer.new(); add_child(layer)
	veil = ColorRect.new(); veil.color = Color("#050304"); veil.set_anchors_preset(Control.PRESET_FULL_RECT)   # under the HUD
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE; veil.visible = false; layer.add_child(veil)
	hud = preload("res://scripts/hud.gd").new()
	hud.g = self
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(hud)
	inv = preload("res://scripts/inventory.gd").new()
	inv.g = self
	inv.set_anchors_preset(Control.PRESET_FULL_RECT)
	inv.visible = false
	layer.add_child(inv)
	stations = preload("res://scripts/stations.gd").new()
	stations.g = self
	stations.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(stations)
	elev_ui = preload("res://scripts/elevator.gd").new()
	elev_ui.g = self
	elev_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(elev_ui)
	book = preload("res://scripts/book_ui.gd").new()
	book.g = self
	book.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(book)
	realm_ui = preload("res://scripts/realm_ui.gd").new()
	realm_ui.g = self
	realm_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(realm_ui)
	craft = preload("res://scripts/craft.gd").new()
	craft.g = self
	craft.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(craft)
	talk_ui = TalkUI.new(); talk_ui.g = self; layer.add_child(talk_ui)
	people = People.new(); people.g = self; add_child(people)
	roads = Roads.new(); roads.g = self; add_child(roads)
	structs = Structs.new(); structs.g = self; add_child(structs)
	Lands.setup(self)
	exped = Expeditions.new(); exped.g = self; add_child(exped); Expeditions.setup(self)
	net = Net.new(); net.g = self; add_child(net)
	net_ui = preload("res://scripts/net_ui.gd").new()
	net_ui.g = self
	net_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(net_ui)
	worldmap = preload("res://scripts/worldmap.gd").new()
	worldmap.g = self
	worldmap.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(worldmap)
	title = preload("res://scripts/title.gd").new()
	title.g = self
	title.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(title)
	settings_ui = preload("res://scripts/settings_ui.gd").new()
	settings_ui.g = self
	settings_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(settings_ui)
	forge_ui = preload("res://scripts/forge_ui.gd").new()
	forge_ui.g = self
	layer.add_child(forge_ui)
	lounge = preload("res://scripts/lounge.gd").new()
	lounge.g = self
	layer.add_child(lounge)
	Chars.load_all()
	Settings.load_all(); Settings.apply(self)
	DB.lean = func() -> Array:
		if in_title: return [[], 4, false]
		var W: Dictionary = player.worn()
		var miss: Array = ["head", "chest", "legs", "feet"].filter(func(k): return W[k] < 0)
		return [miss, 4 - miss.size(), floor_n <= 3 or (4 - miss.size()) < 2]
	worldmap.prepare()
	reload_meta()
	get_tree().set_auto_accept_quit(false)
	to_title()
	if OS.get_cmdline_user_args().size() > 0 and FileAccess.file_exists("res://tests/" + OS.get_cmdline_user_args()[0].trim_prefix("--") + ".gd"):
		# the older tests open stations directly, so only the talk test sees the first-time introductions
		talk_ui.no_intros = OS.get_cmdline_user_args()[0] != "--talktest"
		add_child(load(("res://tests/" + OS.get_cmdline_user_args()[0].trim_prefix("--") + ".gd")).new())


## the title screen, with a dungeon floor slowly turning behind it
func to_title() -> void:
	if dying >= 0.0: _fallen()
	in_title = true; slot = 0; over = false; hard_fallen = false; final.load_hide()
	if gates: gates.reset()
	if prebuild.is_empty():
		# one example monster per body shape (plain and crowned) that has no model of its own, built ahead of play
		var seen := {}
		for m in DB.MONS + DB.BOSSES:
			var k: String = m.body + ("_crown" if (m.get("elder", false) or m.get("boss", false)) else "")
			if not seen.has(k) and EnemyLook.resolve(m) == "": seen[k] = true; prebuild.append([k, m])
	if fx_kept == null: _keep_fx()
	new_run(false)
	for e in enemies: e.dormant = true
	title.open()
	play_music("dun1")


func new_game(n: int) -> void:
	if gates: gates.reset()
	Saves.delete_run(n)
	slot = n
	prog = Saves.load_prog(n)
	_char_in()
	vault = Saves.fix_list(prog.get("vault", []))
	best_floor = max(1, int(prog.get("best", 0)))
	life.runs = int(life.get("runs", 0)) + 1
	deep.on_new()   # a new world's gates stay shut until Floor 10
	in_title = false; title.close()
	new_run(true)
	player.potions = 2
	player.coins = start_coins()
	_start_weapon()
	stock = []
	_retired_dungeons()
	enter_town(false)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## gold a new character starts with (data/start.json, owner's number)
static func start_coins() -> int:
	var f := FileAccess.open("res://data/start.json", FileAccess.READ)
	if f == null: return 0
	var d = JSON.parse_string(f.get_as_text())
	return int(d.get("coins", 0)) if d is Dictionary else 0


## a plain weapon in the first hotbar slot for a new character (data/start.json weapon; none = bare fists as before)
func _start_weapon() -> void:
	var n := str(Forge.start_str("weapon"))
	if n == "": return
	var it := DB.make_weapon(DB.weapon_by_name(n), 1, 0)
	it.mod = ""; it.ench = []   # plain: no rolled modifier or enchantment
	player.ensure_hot(); player.hot[0] = it; player.hsel = 0
	player.sync_hands()


func continue_game(n: int) -> void:
	if gates: gates.reset()
	var sv = Saves.load_run(n)
	if sv == null: new_game(n); return
	slot = n
	prog = Saves.load_prog(n)
	_char_in()
	vault = Saves.fix_list(prog.get("vault", []))
	best_floor = max(1, int(prog.get("best", 0)))
	in_title = false; title.close()
	over = false; dying = -1.0
	Saves.apply_run(self, sv)
	stock = Saves.fix_list(sv.get("stock", []))
	deep.on_load()   # saves from before Part 47 keep their gates open
	_retired_dungeons()
	final.load_show("Waking the kingdom…")   # the loading screen (Part 46)
	if sv.get("wild", false):
		var at := Vector2(float(sv.get("wx", 0.0)), float(sv.get("wz", 0.0)))
		Wild.deep = sv.get("deep", false) and wild.tile(floori(at.x), floori(at.y)) in [Wild.T_CHASM, Wild.T_BRIDGE]   # (a capital's ground may have filled that chasm since)
		enter_wild(at)
		say("Welcome back to the wild.", Color("#9fd8ff"))
	elif sv.get("town", false):
		enter_town(false, false, true)   # beside your bed if you have a house here, as its deed says
		say("Welcome back to Aldmoor.", Color("#9fd8ff"))
	else:
		start_floor()
		say("Welcome back. Floor %d." % floor_n, Color("#9fd8ff"))
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## old saves: the retired kingdom dungeons' tasks and portals (Realms.migrate_legacy) - paid portals are refunded
func _retired_dungeons() -> void:
	var back := Realms.migrate_legacy(self)
	if back > 0:
		player.coins += back
		say("The kingdom dungeons have sealed. Your dungeon portals are gone: %d coins returned." % back, Color("#f6cf4e"))


## the character you play: magic from older saves moves onto them; they're marked as chosen
func _char_in() -> void:
	if not in_wild: wild.leave()   # nothing built for another save's world (Wild.warm)
	wild.setup_look()   # while you wait anyway, not at the gate
	SafeZone.near(self, 0.0, 0.0); world2.far_build()   # and so are the settlements' bounds, the far land and the giants' models, read once
	king._king_model().queue_free(); vast.model("walkers").queue_free()
	var c := Chars.me()
	if prog.has("mp"):
		c.mp = max(float(c.get("mp", 0.0)), float(prog.mp)); prog.erase("mp")
	c.chosen = true
	Chars.save()


func reload_meta() -> void:
	var meta := Saves.load_meta()
	for no in meta.get("codex", []): codex[int(no)] = true
	sky.tod = fmod(float(meta.get("tod", 0.12)), 1.0)
	sky.dayn = int(meta.get("dayn", 0))
	var L: Dictionary = meta.get("life", {})
	if not L.is_empty(): life = L
	if life.is_empty(): life = {"kills": 0, "maxFloor": 0, "deaths": 0, "runs": 0}


## one hidden example of each effect you meet early, made behind the title, one a frame, and never freed: the engine builds a
## look the first time something wears it and throws it away with the last thing that did, so the first cut, chest and level
## held the picture up, and so did the ring and dust of every heavy blow. (Hidden is enough, but it must be on something.)
var fx_kept: Node3D = null
var _fx_left: Array = []   # Callables, each makes one


func _keep_fx() -> void:
	fx_kept = Node3D.new(); fx_kept.visible = false; fx_kept.process_mode = Node.PROCESS_MODE_DISABLED; add_child(fx_kept)
	var wear := func(mesh: Mesh, m: Material) -> Node3D:
		var mi := MeshInstance3D.new(); mi.mesh = mesh; mi.material_override = m; return mi
	_fx_left = [func(): return wear.call(TorusMesh.new(), _fade_mat(Color.WHITE)), func(): return wear.call(SphereMesh.new(), _dust_mat()),
		func(): return wear.call(_strip(Vector3.ZERO, Vector3.RIGHT), _fade_mat(Color.WHITE)), func(): return _num_label("0123456789", Color.WHITE),
		func(): feel._make_sparks(); return Node3D.new(), func(): return MonsterGear.glow("orb", Color.WHITE), func(): return MonsterGear.wave(Color.WHITE, Vector2.ONE), MonsterGear.pool_fire]
	for k in ["anelse:a0", "forge:archstaff", "forge:astrolabe", "gear:b_marsh"]: _fx_left.append(WeaponBuilder.build_item.bind(k))   # glass, runes, gems and painted plate between them
	_fx_left.append(func():
		var t := BladeTrail.new()   # (the reach arc wears the same)
		for i in 2: t.push(Vector3(i, 0, 0), Vector3(i, 1, 0), 1.0)
		t.tick(0.0); return t)
	_fx_left.append(func():
		var w := Wisp.make("wisp"); fx_kept.add_child(w)
		var m := ShaderMaterial.new(); m.shader = EnemyLook.OVERLAY_SHADER   # and the flash of a body that is hit
		for mi in w.find_children("*", "MeshInstance3D", true, false): mi.material_overlay = m
		return Node3D.new())
	if _heart_scene() != null: _fx_left.append(_heart_scene().instantiate)
	_fx_left.append(_flat_drop.bind("coin"))   # (the first kill's coins held the picture up)
	for s in kit.warm_steps(): _fx_left.append(func(): s.call(player.cam.global_position - player.cam.global_basis.z); return Node3D.new())   # the monsters' attacks: drawn once, their looks stay
	_fx_left.append(func(): kit.clear(); return Node3D.new())


func _prebuild_step() -> void:
	if not _fx_left.is_empty(): fx_kept.add_child(_fx_left.pop_front().call())
	var t0 := Time.get_ticks_msec()
	while not prebuild.is_empty() and Time.get_ticks_msec() - t0 < 12:
		var job: Array = prebuild.pop_front()
		if not Puff._meshes.has(job[0]): Puff.mesh_for(job[0], Tex.monster(job[1]).get_image())


## Aldmoor: build the town and put you at its gate. Coming up from the Depths earns 5% on the treasury
## and the merchant restocks.
func enter_town(from_depths: bool, from_wild := false, wake := false) -> void:
	_clear()
	if in_wild: leave_wild()
	msgs = []
	stairs_sealed = false
	in_town = true
	town.build_town()
	if from_wild:
		player.x = town.gate_at.x + 1.2; player.z = town.gate_at.y; player.yaw = -PI / 2.0
	if from_depths:
		var b: int = int(prog.get("bank", 0))
		if b > 0:
			var add := roundi(b * 0.05)
			prog.bank = b + add
			say("The crown adds %d coins of interest to your treasury." % add, Color("#f6cf4e"))
		stock = []
	if stock.is_empty(): stock = stations.make_stock()
	elif not stock.any(func(o): return o.get("cat", "") == "potion"): stock.push_front(stations.POTION.duplicate())   # a load drops it (Saves.fix_item): after one he sold none
	if wake and int(Aldmoor.rh(self).tier) > 0:
		town.stand_at_bed()   # you wake up in your own house, beside your bed
	play_music("dun1")
	save_now()


## the Stair-Keep (or the lift) takes you down to a floor
func leave_town(f: int) -> void:
	town.clear_town()
	if in_wild: leave_wild()
	msgs = []
	in_town = false
	floor_n = f
	Sfx.play("stairs")
	start_floor()


## out through Aldmoor's west gate into the wild lands (or back to where you saved)
func enter_wild(at := Vector2.INF) -> void:
	_clear()
	town.clear_town()
	in_town = false; in_wild = true; stairs_sealed = false
	msgs = []
	dun = wild
	Enemy.set_walls(true)
	veil_on()
	var by_gate := at == Vector2.INF   # on foot through the West Gate (not back from a far cave, a coach or a save)
	if by_gate: at = Vector2(wild.gate.x - 3.0, wild.gate.y)
	player.x = at.x; player.z = at.y; player.jy = 0.0; player.vy = 0.0; player.pitch = 0.0; player.yaw = PI / 2.0
	env.fog_depth_begin = 30.0; env.fog_depth_end = 95.0
	sky.enable(true)
	wild.enter(at)
	_wild_env()
	floor_n = Wild.level_at(player.x, player.z)
	Sfx.play("stairs")
	play_music("dun1")
	if by_gate and hints.on() and not hints.seen("map"): say("The wild lands. Aldmoor's gate is behind you: walk back through it to go home.", Color("#c9e4a0"))   # (the first time out)
	wild.free_spot(player, Player.RADIUS, false, 8.0)   # an old save's spot may now be inside a wall, a piece of furniture or a palace
	save_now()


var sky: SkyDay
var ambience: Ambience     # the place and weather around you, and your footsteps (scripts/ambience.gd)
var fauna: Fauna
var mounts: Mounts      # horses and rare creatures: taming, riding, stables (scripts/mounts.gd)
var pets: Pets          # a Wisp, Wolf or Bat at your side (scripts/pets.gd)
var exped: Expeditions    # expeditions, Ilsabet Marrow, restoration, lost designs, writings (scripts/expeditions.gd)
var structs: Structs      # ruins, towers, wonders, posts, their interiors and puzzles, the Discovery Journal (scripts/structs.gd)
var roads: Roads          # towns, shops and inns, crowds, trade wagons, war fronts, highstorms (scripts/roads.gd)
var people: People         # townsfolk, the shrine and church, weddings, the People page (scripts/people.gd)
var talk_ui: TalkUI       # talking to anyone, and first-time introductions (scripts/talk.gd, talk_ui.gd)
var transport: Transport   # coaches, wagons, portals, boats, lifts, the Old Line (scripts/transport.gd)
var tp: ThirdP          # third person, F3 (scripts/thirdp.gd)
var realm_world: RealmWorld
var gates: Gates             # ranked gates that open in the wild (Dungeon Rework, scripts/gates.gd)
var tactics: Tactics         # monsters dodge, surround, keep range, fall back (scripts/tactics.gd)
var strikes: Strikes         # their real attacks: wind up, step in, land once, stand open (scripts/strikes.gd)
var mind: FoeMind            # what they notice, remember and want (scripts/foe_mind.gd)
var kit: AttackFx            # their attacks' effects: bursts, bolts, breath, marks, beams (scripts/attack_fx.gd)
var feel: CombatFeel         # hit-stop, kicks, knockback, hit sounds, warnings, the perfect dodge (scripts/combat_feel.gd)
var shattered: Shattered
var yorn: Yornlands
var places: Places
var vast: Vast
var wyrm: Wyrm
var king: King
var div: Divinity
var story: Story
var chron: Chronicle   # your own Chronicle and how towns react to you (scripts/chronicle.gd)
var hints: Hints     # tips for new players, once per character (scripts/hints.gd)
var lemon: Lemonade   # the Gilded Lemon (scripts/lemonade.gd)
var orrin: Orrin
var base: Base
var myth: Myth
var final: Final
var blades: Blades
var deep: Deep
var spec: Spec
var powers: Powers
var world2: World2
var split: Split
var pages: StoryPages
var _sty_skip := false
var quests: Quests
var book: Control
var cave := {}            # the cave you're in, if any: {id, bk, x, z, lv}
var in_cave := false
var graves: Graves
var hard_fallen := false   # a Hardcore character died: the run is over for good
var death_t := 0.0
var dforge_chance := 0.18          # the "You died" card
var death_msg: Array = []
var xp_fl: Array = []       # "+12 EXP" floating up by the bar (one at most: xp_up)
var realm_ui: Control
var realm_t := 5.0
var dip_t := 30.0
var wild_land := ""
var net: Net
var soundtrack: Music
var figure: Figure
var pad: Pad
var worldmap: Control
var settings_ui: Control
var view_k := 1.0
var quality := "full"
var _fog_set := Vector2(-1, -1)
var _fog_base := Vector2(2, 13)
var net_ui: Control


func leave_wild() -> void:
	low_clear()
	wild.leave()
	in_wild = false
	dun = depths
	Enemy.set_walls(false)
	player.swim = false; player.wading = false; player.wade = 0.0
	fauna.clear()
	mounts.clear()
	if transport.busy():
		if not transport.ride.is_empty(): transport.ride_end(true)
		if not transport.boat.is_empty(): transport.boat.node.queue_free(); transport.boat = {}
	transport.clear()
	roads.clear()
	structs.clear()
	realm_world.clear()
	gates.clear()
	yorn.clear()
	places.clear()
	Wild.deep = false
	sky.indoor = false


func _wild_env() -> void:
	var bk := Wild.land_at(player.x, player.z)
	var B: Dictionary = Wild.WBIO[bk if bk != "sea" else "plains"]
	var _fc := Color(B.fog)
	if bk != wild_land:
		if wild_land != "": say("You enter %s (level %d)." % [Wild.WNAME[bk].replace("The ", "the "), Wild.level_at(player.x, player.z)], Color("#e8c070"))
		wild_land = bk


## the living wild around you: chunks, the land's level, monsters that come and go, swimming (port of wildTick)
func wild_tick(dt: float) -> void:
	wild.stream(player.x, player.z)
	var LA := Aldmoor.low_at(self)
	var near_low: bool = not Wild.deep and Vector2(player.x - LA.x + 30.0, player.z - LA.y).length() < 110.0
	if near_low and low.is_empty() and turn(): low = Aldmoor.low_build(self, wild)
	elif not near_low and not low.is_empty(): low_clear()
	if not low.is_empty(): Aldmoor.low_tick(self, dt)   # its walls are stamped in the wild (Aldmoor.low_lay): no pushing out
	wild_lv_t -= dt
	if wild_lv_t <= 0.0:
		wild_lv_t = 0.5
		floor_n = Wild.level_at(player.x, player.z)
		_wild_env()
	# into the water: wade in the shallows (a little slower), swim once it's deep (with a gap between the two
	# depths, so a sloping bed doesn't flip you back and forth); a boat keeps you dry (it lifts jy)
	# A hop over the water keeps the state you had (no splash or camera pop on every jump in the shallows)
	var over: bool = wild.in_water(player.x, player.z) and not (transport != null and transport.busy())
	if not (over and player.jy >= 0.05 and (player.swim or player.wading)):
		var wet: bool = over and player.jy < 0.05
		var dp: float = wild.water_depth(player.x, player.z) if wet else 0.0
		player.swim = wet and (dp >= Wild.wt("swim_on", 0.42) or (player.swim and dp >= Wild.wt("swim_off", 0.36)))
		player.wading = wet and not player.swim
		player.wade = clampf(dp / Wild.wt("swim_on", 0.42), 0.0, 1.0) if player.wading else 0.0
	var WT: Dictionary = DB.mt("wild", {})
	for e in enemies.duplicate():
		if e.has_meta("wild") and left_behind(e.x, e.z): enemies.erase(e); e.queue_free()
	wild_spawn_t -= dt
	if wild_spawn_t > 0.0 or realm_world.safe(player.x, player.z) or Wild.deep or Aldmoor.in_ward(self, player.x, player.z): return
	if boss_fight and is_instance_valid(guard): return   # while you fight a giant nothing else wanders in at your back
	wild_spawn_t = 0.6
	if Vector2(player.x - wild.gate.x, player.z - wild.gate.y).length() < 30.0: return
	if enemies.filter(func(e): return e.has_meta("wild")).size() >= int(WT.get("most", 20)): return
	for t in 12:
		var q := unseen(WT.get("near", [22.0, 34.0])); var x := q.x; var z := q.y
		if not wild.has_ground(x, z, x, z) or wild.is_wall(x, z) or wild.in_water(x, z) or Vector2(x - wild.gate.x, z - wild.gate.y).length() < 25.0 or realm_world.safe(x, z) or SafeZone.near(self, x, z): continue   # (no monster appears by a settlement: scripts/safe_zone.gd)
		var lv := Wild.level_at(x, z); var bk := Wild.land_at(x, z)
		var B: Dictionary = Wild.WBIO[bk if bk != "sea" else "plains"]
		var pool: Array = DB.MONS.filter(func(m): return not m.get("boss", false) and int(m.get("minF", 1)) <= max(1, lv) and m.body in B.bodies and not (m.get("el", "") in B.noel) and StartArea.pool_ok(m, x, z))
		if pool.is_empty(): pool = DB.MONS.filter(func(m): return not m.get("boss", false) and int(m.get("minF", 1)) <= 1 and StartArea.pool_ok(m, x, z))
		if pool.is_empty(): continue
		var wm = Wyrm.wild_mon(lv) if bk == "wyrm" else null   # dragons fill the Wyrmreach
		var f0 := floor_n; floor_n = lv
		var e := spawn(wm if wm != null else pool.pick_random(), x, z)
		if StartArea.alpha_ok(x, z): myth.alpha(e)   # (no Alphas on the gentle ground round Aldmoor)
		free_spot(e)   # an alpha is bigger
		floor_n = f0
		e.set_meta("wild", true); e.set_meta("lv", lv)
		break


## how far round from where you look (x, z) lies, in radians
func off_view(x: float, z: float) -> float:
	var c := get_viewport().get_camera_3d()
	if c == null: return PI
	var f := -c.global_basis.z
	return absf(Vector2(f.x, f.z).angle_to(Vector2(x - c.global_position.x, z - c.global_position.z)))


## is (x, z) on the screen, or just past its edge?
func in_view(x: float, z: float) -> bool:
	var c := get_viewport().get_camera_3d(); var sz := get_viewport().get_visible_rect().size
	return c != null and off_view(x, z) < atan(tan(deg_to_rad(c.fov) / 2.0) * sz.x / sz.y) + 0.15


## from how far off you don't notice something appear (monsters.json _tune.wild `far`)
func far_off(k := 0) -> float: return float((DB.mt("wild", {}) as Dictionary).get("far", [58.0, 70.0])[k])


## where to set down someone who is to come in at q: there, or if you would see them appear, out at `far`, as wide of where you
## look as q is (so whoever walks on meets as many as before)
func out_of_sight(q: Vector2) -> Vector2:
	var at := Vector2(player.x, player.z)
	if at.distance_to(q) >= far_off() or not in_view(q.x, q.y): return q
	var b := get_viewport().get_camera_3d().global_basis.z; var f := -Vector2(b.x, b.z).normalized()
	var side := (q - at).dot(f.orthogonal())
	return at + f.orthogonal() * side + f * sqrt(maxf(0.0, pow(randf_range(far_off(), far_off(1)), 2.0) - side * side))


## a spot about you, `near` metres off, for a monster or an animal to come in at, where you won't see it appear
func unseen(near: Array) -> Vector2:
	return out_of_sight(Vector2(player.x, player.z) + Vector2.from_angle(randf() * TAU) * randf_range(near[0], near[1]))


## so far off that it is taken away: past `gone`, or past `gone_behind` at your back (the room is for those you have yet to meet)
func left_behind(x: float, z: float) -> bool:
	var W: Dictionary = DB.mt("wild", {}); var d := Vector2(x - player.x, z - player.z).length()
	return d > float(W.get("gone", 80.0)) or (d > float(W.get("gone_behind", 45.0)) and off_view(x, z) > 1.9)


## may someone walk up to you now? Not while you travel, tame, or ride faster than a walk
func can_meet() -> bool: return not transport.busy() and (not mounts.riding() or (not mounts.taming() and mounts.ride.sp < 3.0))


## open ground r metres behind you, out of sight: someone who comes looking for you walks up there
func behind(r: float) -> Vector2:
	var at := Vector2(player.x, player.z); var b := Vector2(sin(player.yaw), cos(player.yaw))
	for k in 21:   # straight behind, then further round either way; if all of that is walled off, closer in
		var q := at + b.rotated(ceili(k % 7 / 2.0) * (0.3 if k % 2 else -0.3)) * r * (1.0 - 0.3 * (k / 7))
		if not in_view(q.x, q.y) and dun.los(at.x, at.y, q.x, q.y) and not dun.is_wall(q.x, q.y) and not (in_wild and wild.in_water(q.x, q.y)): return q
	return at + b


func save_now() -> void:
	if in_title or slot <= 0 or over or dying >= 0.0: return   # (going down: death saves in a moment, and leaving the game brings it at once)
	Saves.save_run(self)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		if dying >= 0.0: _fallen()
		save_now()
		net.leave(true)
		get_tree().quit()


func new_run(_begin := true) -> void:
	floor_n = 1; over = false; dying = -1.0
	player.hp = 100.0; player.max_hp = 100.0; player.coins = 0; player.kills = 0
	player.burn = 0.0; player.pT = 0.0; player.slow_t = 0.0
	# every life starts in a loincloth with bare fists (WORN GEAR); the merchant, chests and monsters do the rest
	player.sack = []; player.bag = []; player.gw = 5
	player.hot = []; player.hsel = 0; player.lhand = null; player.ensure_hot()
	player.mats = {}; player.parts = []; craft.C = craft.craft_new()
	player.sync_hands()
	player.recompute(); player.hp = player.max_hp
	player.cur = 0
	start_floor()


## a new game begins in the great hall of Castle Aldmoor. The owner took out the opening flight and the four
## intro pages (20 Dec 2026); the story they told is still in the Chronicle of Forgeborn (L).
func first_steps() -> void:
	if not in_town or town.inside != "": enter_town(false)
	town.stand_in_keep()
	say("You stand in the great hall of Castle Aldmoor. Go out through its doors: the King holds court in the plaza.", Color("#f6cf4e"))
	say("Your quest begins. Press {key:chronicle} at any time to read the Chronicle of Forgeborn.", Color("#f6cf4e"))


## a line for the player. The first three centre lines (danger, what matters now) stand; the rest wait behind them, their time
## not yet running (_msg_tick), and a line already up or waiting is not said twice. feed: a notice (journal, Chronicle,
## achievement, EXP, a new creature, loot) for the small list at the side (hud.gd _feed). now: see say_now
func say(t: String, col: Color = Color("#f3e6c8"), feed: bool = false, now: bool = false) -> void:
	t = Final.keys(t)   # {key:...}: what you press for it, by its name now
	if msgs.any(func(m): return str(m.t) == t): return
	feed = feed or t.begins_with("New creature:")   # the codex says it without the flag
	var mine: Array = msgs.filter(func(m): return bool(m.get("feed", false)) == feed)
	var s := 6.0 if feed else (3.5 if mine.size() >= 3 else 5.0)   # a backlog moves on faster
	var first: Array = msgs.filter(func(m): return m.get("now", false))
	var full: Array = first if now and first.size() > 2 else (mine if mine.size() >= (8 if feed else 6) else [])
	if not full.is_empty(): msgs.erase(full.reduce(func(a, b): return b if b.s - b.life >= a.s - a.life else a))   # the one that has stood the longest goes, never one that still waits before one you have read
	msgs.insert(first.filter(func(m): return m in msgs).size() if now else msgs.size(), {"t": t, "c": col, "life": s, "s": s, "feed": feed, "now": now})


## a line that can't wait: a lord wakes or falls, the doors slam, the answer to a key you just pressed. It stands first, at once
func say_now(t: String, col: Color = Color("#f3e6c8")) -> void: say(t, col, false, true)


## something you got, on the list at the side. The same again counts up on the line it already has ("Pebble × 3")
func got(n: String, col: Color, k := 1) -> void:
	for m in msgs:
		if m.get("got", "") == n:
			m.k += k; m.t = "%s × %d" % [n, m.k]; m.life = m.s - 0.25; return   # its time begins again, without fading in
	say(n if k == 1 else "%s × %d" % [n, k], col, true)
	msgs[-1].merge({"got": n, "k": k})


## the clock of the lines: a centre line's time runs only while it is one of the first three
func _msg_tick(dt: float) -> void:
	var up := 0
	for m in msgs:
		if m.get("feed", false): m.life -= dt
		elif up < 3: up += 1; m.life -= dt
	msgs = msgs.filter(func(m): return m.life > 0.0)


func _clear() -> void:
	if town: town.clear_town()
	Enemy.wall_pad = 0.0   # a gate sets its rock's pad again as you go in
	for e in enemies: e.queue_free()
	for q in pshots + eshots: q.mesh.queue_free()
	for f in fx: f.node.queue_free()
	for p in pickups: p.node.queue_free()
	for h in hazards: h.mesh.queue_free()
	hazards = []; timers = []
	if prog.has("end_due"): later(3.0, _ending)
	near_pick = null; look_t = null
	extras.clear()
	if structs: structs._free_inside()   # a ruin's stairs, writings and puzzle: dying in one left them standing in Aldmoor
	enemies = []; pshots = []; eshots = []; fx = []; pickups = []; pending = []
	guard = null; boss_fight = false
	if tactics: tactics.reset()
	if kit: kit.clear()
	if strikes: strikes.kinds.clear()
	if powers: powers.on_clear()
	if graves: graves.reset_view()
	death_t = 0.0


## a cave out in the wild: rough rock halls full of the land's monsters, a guardian in the deepest one, and the
## way back out where the stairs would be (port of the JS wcave floors)
func enter_cave(c: Dictionary) -> void:
	var lv: int = Wild.level_at(c.x + 0.5, c.z + 7.0)
	_clear()
	leave_wild()
	in_cave = true; cave = c.duplicate(); cave.lv = lv
	floor_n = lv
	var CB := {"plains": ["#8a7a68", "#0b0908", "#8a7458", "#a89880"], "forest": ["#6a7258", "#070a06", "#6a8a58", "#8a9070"], "frost": ["#a8c0d8", "#0a1220", "#90b4dc", "#c8dcf0"],
		"hell": ["#7a3a2a", "#1a0603", "#b0502a", "#a05844"], "divine": ["#d8d0b8", "#141008", "#d8c890", "#e0d8c0"], "wyrm": ["#5a4a4a", "#100606", "#a87a6a", "#6a5450"], "desert": ["#b88a58", "#140c04", "#c8a070", "#c8a878"]}
	var C: Array = CB.get(c.bk, CB.plains)
	var B := {"n": "a cave", "wall": C[0], "floor": C[3], "ceil": "#605850", "fog": C[1], "hemi": C[2], "bodies": Wild.WBIO[c.bk].bodies}
	env.background_color = Color(B.fog); env.fog_light_color = Color(B.fog)
	env.ambient_light_color = Color(B.hemi); env.ambient_light_energy = 0.55
	env.fog_depth_end = 13.0
	player.jy = 0.0; player.vy = 0.0; stairs_sealed = false
	dun.WH = 2.6
	dun.generate()
	dun.compute_doors()
	dun.build(B)
	var r0: Dictionary = dun.rooms[0]
	player.x = r0.cx + 0.5; player.z = r0.cz + 0.5; player.pitch = 0.0
	player.yaw = atan2(-(dun.rooms[1].cx - r0.cx), -(dun.rooms[1].cz - r0.cz))
	var by_d: Array = dun.rooms.slice(1).filter(func(r): return r != dun.stairs)
	by_d.sort_custom(func(a, b): return Vector2(a.cx - r0.cx, a.cz - r0.cz).length() > Vector2(b.cx - r0.cx, b.cz - r0.cz).length())
	var deepest: Dictionary = by_d[0] if not by_d.is_empty() else dun.stairs
	var pool: Array = DB.MONS.filter(func(m): return not m.boss and m.minF <= lv and m.body in B.bodies and not m.get("elder", false))
	if pool.is_empty(): pool = DB.MONS.filter(func(m): return not m.boss and m.minF <= lv)
	for k in 12 + randi() % 6:
		var cc: Vector2 = dun.random_cell(by_d.pick_random() if not by_d.is_empty() else dun.stairs)
		var e := spawn(pool.pick_random(), cc.x, cc.y); e.set_meta("lv", lv)
	var el: Array = DB.MONS.filter(func(m): return not m.boss and m.get("elder", false) and m.body in B.bodies)
	if not el.is_empty():
		guard = spawn(el.pick_random(), deepest.cx + 0.5, deepest.cz + 0.5); guard.dormant = true; guard.set_meta("lv", lv)
	for k in 2:
		var c2: Vector2 = dun.random_cell(by_d.pick_random() if not by_d.is_empty() else deepest)
		add_chest(c2.x, c2.y, 1 if k == 1 else 0)
	say("You enter a cave in the %s. The way out is where the stairs would be." % Wild.WNAME[c.bk].trim_prefix("The "), Color("#e8d8b0"))
	play_music("dun2")
	save_now()


func leave_cave() -> void:
	in_cave = false
	Sfx.play("stairs")
	var c := cave
	cave = {}
	enter_wild(Vector2(c.x + 0.5, c.z + 7.5))
	player.yaw = 0.0


func start_floor() -> void:
	_clear()
	if in_wild: leave_wild()
	in_cave = false
	sky.enable(false)
	in_town = false
	var B := DB.biome_of(floor_n)
	player.phx = false
	env.background_color = Color(B.fog); env.fog_light_color = Color(B.fog)
	env.ambient_light_color = Color(B.hemi); env.ambient_light_energy = 0.55
	env.fog_depth_end = 13.0
	player.jy = 0.0; player.vy = 0.0
	stairs_sealed = false
	deep.sl = null   # (a pit belongs to the floor it was dug in: an arena after it had the old one open in its middle)
	# the Colossus wakes a little more every 10th floor; after floor 10 a Mob Rush comes 1 time in 30
	if floor_n % 10 == 0 and not in_title:
		extras.colo_floor()
		_floor_done(B); return
	if floor_n > 10 and floor_n % 5 != 0 and randf() < 1.0 / 30.0 and not in_title:
		extras.rush_floor()
		_floor_done(B); return
	dun.WH = 4.2 if floor_n % 5 == 0 else 2.6
	var AR: Dictionary = DB.mt("arrive", {})
	var clear_r: float = float(AR.get("clear", 0.0)) if floor_n <= int(AR.get("floors", 0)) else 0.0   # quiet ground where you come in, on the first floors
	for t in 20:   # (nor is the lord's hall the next room there: on 1 floor in 5 its doors slammed behind you after a few steps)
		dun.generate()
		if clear_r <= 0.0 or not dun.rooms.any(func(r): return r.big and Vector2(r.cx - dun.rooms[0].cx, r.cz - dun.rooms[0].cz).length() < clear_r + 4.0): break
	if randf() < 0.55: extras.add_secret()
	dun.compute_doors()
	if player.A.has("light"): dun.seen.fill(1)   # Lantern Light reveals the whole floor
	var r0: Dictionary = dun.rooms[0]
	player.x = r0.cx + 0.5; player.z = r0.cz + 0.5; player.jy = 0.0; player.vy = 0.0; player.pitch = 0.0
	var to := Vector2(dun.rooms[1].cx - r0.cx, dun.rooms[1].cz - r0.cz).normalized(); var best := -2.0
	player.yaw = atan2(-to.x, -to.y)
	for d in dun.doors:   # you face the doorway on that side: three floors in four began with a bare wall before you
		var v := Vector2(d.x + 0.5 - player.x, d.z + 0.5 - player.z).normalized()
		if is_same(d.room, r0) and v.dot(to) > best: best = v.dot(to); player.yaw = atan2(-v.x, -v.y)
	# who lives here: the boss room is the big hall (or the farthest room), the rest are for fights
	var dist0 := func(r): return Vector2(r.cx - r0.cx, r.cz - r0.cz).length()
	var by_d: Array = dun.rooms.slice(1).filter(func(r): return r != dun.stairs)
	by_d.sort_custom(func(a, b): return dist0.call(a) > dist0.call(b))
	var boss_r = null
	for r in by_d:
		if r.big: boss_r = r; break
	if boss_r == null: boss_r = by_d[0]
	var fight: Array = by_d.filter(func(r): return r != boss_r) + [dun.stairs]
	extras.boss_room = boss_r
	deep.make_pit()   # the Sleeper Below, on some floors
	dun.build(B)
	# a swarm room: spawners on its walls and a few fast monsters already out (port of the swarm room)
	var swarm_r = fight[randi() % maxi(1, fight.size() - 1)] if fight.size() > 1 else null
	if swarm_r != null and dist0.call(swarm_r) < clear_r + 4.0: swarm_r = null
	if swarm_r != null and not in_title:
		fight.erase(swarm_r)
		for k in 2 + (1 if floor_n >= 6 else 0): extras.add_spawner(swarm_r)
		for k in 3:
			var cs: Vector2 = dun.random_cell(swarm_r, 1.0)
			var sw = spawn(extras.swarm_pool().pick_random(), cs.x, cs.y); sw.hp *= 0.55
		if fight.is_empty(): fight = [dun.stairs]
	var pool: Array = DB.MONS.filter(func(m): return not m.boss and m.minF <= floor_n)
	var fresh: Array = pool.filter(func(m): return m.minF >= floor_n - 5)
	var bodies: Array = B.get("bodies", [])
	var CW: Dictionary = DB.mt("crowd", {}); var n := roundi(Strikes.at_level(CW.n, floor_n))
	var elders := roundi(Strikes.at_level(CW.elders, floor_n))
	for k in n:
		var src: Array = fresh if (randf() < 0.7 and not fresh.is_empty()) else pool
		if not bodies.is_empty() and randf() < 0.5:
			var themed := src.filter(func(m): return m.body in bodies)
			if not themed.is_empty(): src = themed
		var who: Dictionary = src.pick_random()
		if who.get("elder", false):
			elders -= 1
			if elders < 0: who = pool.filter(func(o): return not o.get("elder", false)).pick_random()
		var c: Vector2 = dun.random_cell(fight[k % fight.size()])
		for tries in 12:
			if Vector2(c.x - player.x, c.y - player.z).length() >= clear_r: break
			c = dun.random_cell(fight.pick_random())
		var e = myth.alpha(spawn(who, c.x, c.y))
		e.worth = maxf(1.0, minf(30.0, 5 + roundi(floor_n * 3.5)) / n)
	# the guardian waits in its hall; every 5th floor it's one of the 8 named bosses and the stairs stay sealed
	var named: bool = floor_n % 5 == 0
	var gm: Dictionary
	if named:
		gm = DB.BOSSES[(floor_n / 5 - 1) % DB.BOSSES.size()].duplicate()
		var bn: int = maxi(0, (floor_n - 5) / 10)   # the first named boss (floor 5) is gentler; later ones keep x2.4 (monsters.json _tune)
		gm.dmg *= DB.boss_k("dmg_k", bn, 2.4); gm.s = float((DB.mt("named_boss", {}) as Dictionary).get("s", 3.2))
	else:
		gm = DB.make_guardian(floor_n)
	guard = spawn(gm, boss_r.cx + 0.5, boss_r.cz + 0.5)
	guard.dormant = true
	guard.hp = DB.boss_hp("named" if named else "lord", floor_n); guard.max_hp = guard.hp   # by the floor, whichever of them stands here
	if not named: soften(guard, floor_n)
	stairs_sealed = named
	# chests
	var nc := 1 + (1 if randf() < 0.35 else 0)
	for k in nc:
		var c2: Vector2 = dun.random_cell(fight.pick_random())
		add_chest(c2.x, c2.y, 1 if randf() < 0.2 + floor_n * 0.02 else 0)
	var c3: Vector2 = dun.random_cell(boss_r, 1.0)
	add_chest(c3.x, c3.y, 1)
	# the Vault (Castle Aldmoor's, until the town is ported): in the first room of floor 1
	var ry := snappedf(player.yaw, PI / 2.0); var rt := Vector2(cos(ry), -sin(ry))   # at your right hand: ahead of you it filled the first thing you saw
	if floor_n == 1: add_vault(player.x + rt.x * 1.5, player.z + rt.y * 1.5, atan2(-rt.x, -rt.y))   # its door to where you come in
	if not in_title:
		extras.place_traps(r0, boss_r)
		if extras.secret != null: extras.secret_stuff()
		if floor_n > 1 and floor_n % 10 == 1: say("You descend into " + B.n + ".", Color("#9fd8ff"))
	if named:
		say("Floor %d. The ground trembles: %s waits, and the stairs stay sealed until it falls." % [floor_n, gm.name], Color("#ffb52e"))
	else:
		say("Floor %d. %s waits in the great hall." % [floor_n, gm.name])
	_floor_done(B)


## what every kind of floor does once it's built: the elevator, music, records and the autosave
func _floor_done(_B: Dictionary) -> void:
	deep.dress_pit()
	if not in_cave and not in_town: deep.on_floor(floor_n, best_floor)
	if not in_title:
		extras.add_elevator()
		# sometimes, past the eighth floor, an Ancient Dwarven Forge still burns (rfsDunTick)
		if not in_cave and floor_n >= 8 and floor_n % 5 != 0 and randf() < float(dforge_chance): add_dforge()
		play_music("dun2" if floor_n % 2 else "dun1")
	if in_depths():
		best_floor = max(best_floor, floor_n)
		prog.best = max(int(prog.get("best", 0)), floor_n)   # (the tracker, the Chronicle, whispers and shops read it as you play)
		life.maxFloor = max(int(life.get("maxFloor", 0)), floor_n)
	save_now()


## on a real floor of the Depths (not the wild, a cave or a gate, or town): only these count toward your deepest floor.
## In the wild and in gates floor_n is the land's or the gate's level.
func in_depths() -> bool:
	return not in_town and not in_wild and not in_cave and not in_title


func spawn(m: Dictionary, x: float, z: float, aq := "") -> Enemy:
	var e := Enemy.new()
	add_child(e)
	e.setup(m, x, z, floor_n)
	enemies.append(e)
	if aq != "": e.set_meta("aq", aq); e.aq_enter(self)   # a water monster (Myth.aqua_spawn): under the water, kept to it
	free_spot(e)
	return e


## a body set down in or against a wall moves to the nearest open ground it can reach (Dungeon.free_spot)
func free_spot(e: Enemy) -> void:
	if e.ai == "spawner" or e.ai == "colo" or dun == null: return
	dun.free_spot(e, e.wall_r(), e.has_meta("aq"))


func on_boss_wake(e: Enemy) -> void:
	if e == guard:
		boss_fight = true
		extras.lock_boss_doors(true)
		say_now(DB.said(e.m.name) + " awakens!", Color("#ff6a5a"))
		play_music("calm")


## a mood's first song, for when the soundtrack setting is off (one fixed song per place)
func play_music(mood: String) -> void:
	if soundtrack.on() and not Music.TRK.is_empty(): return   # the soundtrack picks by mood
	if not Music.TRK.has(mood) and Music.has_track(mood): mood = "@" + mood
	var L: Array = [mood.substr(1)] if mood.begins_with("@") else Music.TRK.get(mood, Music.TRK.get(Music.old_mood(mood), []))
	if L.is_empty() or not Music.has_track(str(L[0])): return
	var s = load("res://music/%s.ogg" % str(L[0]))
	if s == null: return
	if music.stream == s and music.playing: return
	s.loop = true
	music.stream = s
	music.play()


# ---------------------------------------------------------------- input

func _unhandled_input(e: InputEvent) -> void:
	if dying >= 0.0: return   # you are going down: your hands don't answer any more
	if in_title or talk_ui.visible or people.lounge != null or elev_ui.visible or stations.visible or craft.visible or forge_ui.visible or realm_ui.visible or book.visible or net_ui.busy() or settings_ui.busy() or worldmap.visible: return
	if inv.visible:
		if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode in [KEY_ESCAPE, KEY_I, KEY_TAB, KEY_E]:
			inv.close(); Input.mouse_mode = Input.MOUSE_MODE_CAPTURED; save_now()
			get_viewport().set_input_as_handled()
		return
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_I and not over:
		inv.open(); return
	if e is InputEventMouseButton and e.pressed and Player.mouse_on() and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_hot_pick(player.hsel + (1 if e.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1)); return
	if e is InputEventMouseButton and e.pressed: player.tap[e.button_index] = Engine.get_process_frames()
	if e is InputEventMouseButton and e.pressed and not Player.mouse_on() and not over:
		save_now()
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_viewport().set_input_as_handled()
		return
	if e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_ESCAPE:
				if show_char: show_char = false   # it closes like every other page
				else: settings_ui.open_pause()
			KEY_M: worldmap.open()
			KEY_SPACE: player.try_jump()
			KEY_X: if not wyrm.slow_time() and player.mv and not mounts.riding() and not transport.busy(): player.mv.slide_try()   # Chronavar's Patience, or a slide
			KEY_Z: wyrm.space_step()   # Astraveth's Folded Star
			KEY_F: if player.mv and not mounts.riding() and not transport.busy(): player.mv.hook_fire()
			KEY_V: if not over and not transport.busy(): mounts.call_mount()
			KEY_F3: tp.toggle()
			KEY_F10: stations.open("creative")   # Creative mode (Part 45)
			KEY_F9: stations.open("powers" if powers.S().get("pg") == "powers" else "skills")   # the traditions (Part 48) or the powers: the page you used last
			KEY_F5, KEY_F6, KEY_F7, KEY_F8: if not over: spec.cast(e.physical_keycode - KEY_F5)
			KEY_T: if not over and not transport.busy(): talk_open()
			KEY_P: if not over: stations.open("people")
			KEY_K: if not over: stations.open("discover")
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9:
				# with the powers' key held, 1-4 use them; holding a wand, 1-5 cast its spells; otherwise they pick a hotbar slot
				if powers.number(e.physical_keycode - KEY_1): return
				if e.physical_keycode > KEY_5 or over or not Wands.cast(self, e.physical_keycode - KEY_1): _hot_pick(e.physical_keycode - KEY_1)
			KEY_TAB: swap_hand()
			KEY_E: if not over: inv.open()            # E opens the inventory, G talks and uses (the original's keys)
			KEY_G: interact()
			KEY_C: show_char = not show_char
			KEY_J: if not over: book.open("journal")
			KEY_L: if not over: vast.open_book("forge")   # the Chronicle of Forgeborn
			KEY_U: story.toggle_qt()   # the quest tracker
			KEY_O: if not over: stations.open("storylines")   # the Storylines page (and the Kingdom page)
			KEY_N: if not over: net_ui.open()
			KEY_Y: if not over: net_ui.chat()
			KEY_H: player.drink_potion(self)
			KEY_R: if not over and not base.on: lemon.drink_next()   # a bottle of the Gilded Lemon's lemonade
			KEY_ENTER: if over: to_title()
			KEY_Q:
				if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not over:
					save_now(); to_title()
			KEY_F11:
				Settings.S.fullscreen = not bool(Settings.val("fullscreen")); Settings.apply(self); Settings.save_all()


## choose a hotbar slot: what's in it goes into your right hand
var hot_name_t := 0.0

func _hot_pick(j: int) -> void:
	player.select_hot(j)
	hot_name_t = 1.8
	Sfx.play("swing", -26.0, 1.4)


func swap_hand() -> void:
	if player.weapons.size() > 1: player.cur = 1 - player.cur


# ---------------------------------------------------------------- the frame

var turns := 99       # how many big things may still be built this frame (one inside _process, as many as you like outside it)
var _waiting := false # something had to wait for the next frame
## may something big be built right now (a village, a giant, a ruin)? One a frame: stepping out of Aldmoor built a dozen in
## the same frame, 0.8 s. Ask last, and only when there is something to build; refused, ask again next frame
func turn() -> bool:
	if turns <= 0: _waiting = true; return false
	turns -= 1
	return true


func _process(dt: float) -> void:
	turns = 1; _waiting = false
	_frame(dt)
	turns = 99
	if veil.visible: _veil_tick(minf(dt, 0.05))


var veil: ColorRect   # the dark you step through into a new place, till what stands near has been built
var _veil_t := 0.0
func veil_on() -> void:
	veil.visible = true; veil.modulate.a = 1.0; _veil_t = 0.0


func _veil_tick(dt: float) -> void:
	_veil_t += dt
	if not _waiting or _veil_t > 1.0: veil.modulate.a -= dt / 0.3   # (never a second in the dark, whatever is still to come)
	veil.visible = veil.modulate.a > 0.0


## a page is open and the world waits
func paused() -> bool:
	return over or talk_ui.visible or people.lounge != null or inv.visible or elev_ui.visible or stations.visible or craft.visible or forge_ui.visible or realm_ui.visible \
		or book.visible or net_ui.busy() or settings_ui.busy() or worldmap.visible or pages.on


func _frame(dt: float) -> void:
	dt = min(dt, 0.05)
	var wdt := dt * (feel.tick(dt) if feel else 1.0)   # the fight's clock: a hit-stop or a perfect dodge slows it, not you
	if pages and pages.on: return   # the story pages hold the world (asked after the feel: it clears your dulled ears for them)
	time += dt
	soundtrack.tick(dt)
	figure.tick(dt, inv.visible)
	_view_fog()
	_msg_tick(dt)
	_tick_fx(dt)
	_flicker()
	view_model.visible = not in_title and not tp.on
	if in_title or not prebuild.is_empty() or not _fx_left.is_empty(): _prebuild_step()
	if in_title:
		player.yaw += dt * 0.12; player.pitch = 0.0
		player.position = Vector3(player.x, Player.EYE, player.z); player.rotation = Vector3(0, player.yaw, 0)
		return
	if paused(): return
	if in_town: town.tick(dt)
	vast.tick(dt)
	wyrm.tick(dt)
	king.tick(dt)
	div.tick(dt)
	story.tick(dt)
	chron.tick(dt)
	lemon.tick(dt)
	orrin.tick(dt)
	base.tick(dt)
	myth.tick(dt)
	blades.tick(dt)
	deep.tick(dt)
	spec.tick(dt)
	powers.tick(dt)
	world2.tick(dt)
	quests.tick(dt)
	gates.banner_t -= dt; gates.card_t -= dt   # the gates' banner and clear screen fade wherever you are
	if in_wild:
		wild_tick(dt); realm_world.tick(dt); gates.tick(dt); shattered.tick(dt); yorn.tick(dt); places.tick(dt)
		if not in_wild: return
		if not Wild.deep: fauna.tick(dt)
		sky.indoor = realm_world.in_dun != "" or Wild.deep or king.fog_cap() > 0.0   # the hollow mountain is dark inside
	realm_t -= dt
	if realm_t <= 0.0: realm_t = 5.0; Realms.tick(self); yorn.clock()
	dip_t -= dt
	if dip_t <= 0.0: dip_t = 45.0; Realms.dip_tick(self)
	if in_town or in_wild: sky.tick(dt)
	autosave_t -= dt
	if autosave_t <= 0.0: autosave_t = 60.0; save_now()
	if dying >= 0.0: player.fall(self)
	else: player.tick(dt, self)
	mounts.tick(dt)
	people.tick(dt)
	Interiors.frame(self, dt)
	roads.tick(dt)
	structs.tick(dt)
	exped.tick(dt)
	transport.tick(dt)
	pets.tick(dt)
	tp.tick(dt)
	shake_t = max(0.0, shake_t - dt)
	if shake_t > 0.0:
		player.cam.h_offset = randf_range(-1, 1) * shake_t * 0.08
		player.cam.v_offset = randf_range(-1, 1) * shake_t * 0.08
	else:
		player.cam.h_offset = 0.0; player.cam.v_offset = 0.0
	_update_view_model(dt)
	_trail_tick(dt)
	if tactics: tactics.tick(wdt)
	if strikes: strikes.tick(wdt); mind.tick(wdt)
	for e in enemies: powers.tick_foe(e, wdt)
	_tick_pshots(dt)
	player.ab_tick(dt, self)
	extras.trap_tick(wdt * powers.time_things())   # (Time Break holds the traps too; what a foe threw or laid keeps its foe's pace, Powers.time_of)
	extras.doors_tick(dt)
	extras.secret_tick()
	extras.rush_tick(wdt)
	extras.colo_tick(wdt * powers.time_big())
	_tick_eshots(wdt)
	_tick_hazards(wdt)
	if kit: kit.tick(wdt)
	_tick_timers(wdt * (powers.time_big() if boss_fight else powers.time_things()))
	_tick_pending(dt)
	for e in enemies.duplicate():
		if e.hp <= 0.0: kill(e)
	_tick_pickups(dt)
	graves.tick(dt); graves.despawn_tick(dt)
	Chars.tick(dt, self)
	death_t -= dt
	for f in xp_fl: f.t += dt
	xp_fl = xp_fl.filter(func(f): return f.t < 1.6)
	look_cd -= dt
	if look_cd <= 0.0: look_cd = 0.1; look_t = aim_target()
	if look_t != null and not is_instance_valid(look_t): look_t = null
	reveal_t -= dt
	if reveal_t <= 0.0 and not in_wild: reveal_t = 0.2; _reveal()
	# what lies outside is made ready while you are in here (stepping out stopped the game for a second or two); the Coin
	# Cave, a dream and the divine realms let you out in Aldmoor
	if in_cave and not (cave.has("coin") or cave.get("bed", false) or cave.get("dv", false)): wild.warm(Vector2(cave.x + 0.5, cave.z + 7.5))
	if in_cave and cave.has("gate"): gates.inside_tick(dt)
	if not in_cave and not gates.inside.is_empty(): gates._left_behind()   # died or went home from inside a gate
	if (player.hp <= 0.0 or dying >= 0.0) and _go_down(dt): return
	# stairs
	if in_cave and int(player.x) == dun.stairs.cx and int(player.z) == dun.stairs.cz:
		if cave.has("gate"): gates.at_exit()
		elif cave.has("st") or cave.has("realm"): structs.back()
		else: leave_cave()
		return
	if int(player.x) == dun.stairs.cx and int(player.z) == dun.stairs.cz:
		if stairs_sealed:
			if not msgs.any(func(m): return m.t.begins_with("Sealed")): say_now("Sealed. The stairs open when the boss falls.", Color("#ff9a7a"))
		else:
			Sfx.play("stairs"); floor_n += 1; start_floor(); return


## you have no health left. The feather or Lefisha may still hold you up (false); else you go down, seen through your own eyes, and
## only then comes what death brings. The world goes on meanwhile, for everybody; nothing hurts, heals or moves you any more
var dying := -1.0   # seconds since the blow that killed you (-1: you stand)
func _go_down(dt: float) -> bool:
	if dying < 0.0:
		if player.A.has("phoenix") and not player.phx:
			player.phx = true; player.hp = player.max_hp * 0.5; player.burn = 0.0; player.pT = 0.0
			say("Your Phoenix Feather flares! You rise again.", Color("#ff9a3c")); fx_ring(Vector3(player.x, 0.05, player.z), 3.0, Color("#ff9a3c"))
			return false
		if not Settings.val("keepInv") and people.mercy(): return false
		dying = 0.0; feel.go_down(); player.go_down()
	else: dying += dt
	player.hp = 0.0
	if dying >= CombatFeel.num("death.s", 1.8): _fallen()
	return true


func _fallen() -> void:
	dying = -1.0
	if tp.on: tp.clear()   # (your body gets up again as a new one)
	feel.wake()
	if not Settings.val("keepInv"): die(); return
	# Keep inventory: you wake in Aldmoor with everything you carried
	powers.on_die()
	life.deaths = int(life.get("deaths", 0)) + 1
	player.hp = player.max_hp; player.burn = 0.0; player.pT = 0.0; player.slow_t = 0.0
	if in_cave: in_cave = false; cave = {}
	enter_town(false, false, true)
	say("You fall... and wake in Aldmoor, everything you carried still with you.", Color("#ff9a7a"))


## you fall: everything you carry stays where you fell as a grave for 10 minutes, and you wake in Aldmoor
## (the original's death since graves came in). Worn gear, skills, the Vault and the Treasury stay with you.
func die() -> void:
	dying = -1.0
	var where: String = "in Aldmoor" if in_town else ("in a cave of " + Wild.WNAME.get(cave.get("bk", ""), "the wild lands") if in_cave else ("in " + Wild.WNAME.get(Wild.land_at(player.x, player.z), "the wild lands") if in_wild else "on floor %d" % floor_n)).replace("The ", "the ")
	if in_cave and cave.has("st"): where = "in " + str((Structs.by.get(cave.st, {}) as Dictionary).get("name", "a ruin"))   # a tower, a ruin or a mine by its name
	if in_cave and cave.has("gate") and gates and not gates.inside.is_empty():   # a gate is its own place; the sack waits at its mouth
		where = "in a Rank %s gate (%s)" % [str(gates.inside.get("shown", "?")), gates.theme_name(gates.inside)]
	var deep_death: bool = in_depths()
	var keep: bool = deep_death and floor_n <= int(Forge.start_num("keep_coins_floors", 0.0))   # the first floors leave you your coins (owner, 23 Dec 2026)
	life.deaths = int(life.get("deaths", 0)) + 1
	# Hardcore: they are gone, with every save they had
	if Chars.hard_death(where):
		over = true; hard_fallen = true
		player.hp = 0.0
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		play_music("over")
		var m0 := Saves.load_meta(); m0.codex = codex.keys(); m0.life = life; Saves.save_meta(m0)
		return
	prog.vault = vault
	if deep_death:
		prog.best = max(int(prog.get("best", 0)), floor_n)   # only a real Depths floor counts (not a land's or a gate's level)
		stock = []   # the merchant restocks, as when you walk back up: a plain weapon waits, for yours is down there
	var G: Dictionary = graves.make(where, keep)
	if powers: powers.on_die()
	player.hp = player.max_hp; player.burn = 0.0; player.pT = 0.0; player.pd = 0.0; player.slow_t = 0.0
	player.inv = 2.0; player.phx = false; player.dash_t = -1.0
	player.stam = player.stam_max(); player.mana = player.mana_max(); player.exh = false
	var was_wild: bool = in_wild and not in_cave
	if in_cave: in_cave = false; cave = {}
	enter_town(false, false, true)
	var bed: bool = was_wild and base.bed_ok()
	if bed: enter_wild(base.bed_at())   # you slept in your base's bed: you wake there (b2DeathTick)
	death_t = 4.5
	var left: Array = []   # what the sack really took
	for k in [["item", G.get("items", []).size()], ["material", G.get("mats", {}).values().reduce(func(a, b): return a + int(b), 0)], ["coin", G.get("coins", 0)]]:
		if int(k[1]) > 0: left.append("%d %s%s" % [k[1], k[0], "" if int(k[1]) == 1 else "s"])
	death_msg = ["You died " + where, ("You keep your %d coins. " % player.coins if keep and player.coins > 0 else "")
		+ ("" if left.is_empty() else "Left where you fell: %s.\nGet back within 10 minutes to recover it all. " % ", ".join(left))
		+ "You wake in %s." % ("your bed" if bed else "Aldmoor")]
	Sfx.play_bank("fight", "breath", -4.0, 0.9, "Body")   # you wake with a start
	var m := Saves.load_meta(); m.codex = codex.keys(); m.life = life; Saves.save_meta(m)
	save_now()


## the View distance setting stretches whatever fog the place set
func _view_fog() -> void:
	if not is_equal_approx(env.fog_depth_end, _fog_set.y) or not is_equal_approx(env.fog_depth_begin, _fog_set.x):
		var b := Vector2(env.fog_depth_begin, env.fog_depth_end)
		_fog_base = b
	env.fog_depth_begin = _fog_base.x * view_k; env.fog_depth_end = _fog_base.y * view_k
	_fog_set = Vector2(env.fog_depth_begin, env.fog_depth_end)
	if vast and vast.fog_mul() != 1.0:   # Watcher's Sight, Blinded
		env.fog_depth_end *= vast.fog_mul(); env.fog_depth_begin = minf(env.fog_depth_begin, env.fog_depth_end * 0.6)
		_fog_set = Vector2(env.fog_depth_begin, env.fog_depth_end)
	if king and king.fog_cap() > 0.0:   # inside the hollow mountain it is dark
		env.fog_depth_end = minf(env.fog_depth_end, king.fog_cap()); env.fog_depth_begin = minf(env.fog_depth_begin, 2.5); _fog_set = Vector2(env.fog_depth_begin, env.fog_depth_end)
	if world2: world2.far_fog(env); _fog_set = Vector2(env.fog_depth_begin, env.fog_depth_end)   # the far view pushes the haze out (Part 49)
	player.cam.far = max(60.0, env.fog_depth_end + 10.0, vast.far_need() if vast else 0.0, orrin.far_need() if orrin else 0.0)


func _flicker() -> void:
	var F: Dictionary = CombatFeel.D().foe_light
	var k := 1.0 - sky.day if sky.on and not sky.indoor and not in_cave else (float(F.open) if in_cave and dun.open_top else 1.0)
	foe_light.light_energy = float(F.energy) * k
	for f in get_tree().get_nodes_in_group("flame"):
		f.frame = int(time * 14.0 + float(f.get_meta("ph", 0.0))) % 16
	for l in get_tree().get_nodes_in_group("torch"):
		var s: float = l.get_meta("flicker")
		l.light_energy = 1.25 + sin(time * 9.0 + s) * 0.12 + sin(time * 23.0 + s * 2.0) * 0.08


func _reveal() -> void:
	var px := int(player.x); var pz := int(player.z)
	for j in range(pz - 5, pz + 6):
		for i in range(px - 5, px + 6):
			if i < 0 or j < 0 or i >= dun.N or j >= dun.N: continue
			if dun.seen[j * dun.N + i]: continue
			if Vector2(i - px, j - pz).length() <= 5.5 and dun.los(player.x, player.z, i + 0.5, j + 0.5):
				dun.seen[j * dun.N + i] = 1
			elif dun.map[j * dun.N + i] == 1 and Vector2(i - px, j - pz).length() <= 5.5:
				# walls next to a seen floor tile show up too
				for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var a: int = i + d.x; var b: int = j + d.y
					if a >= 0 and b >= 0 and a < dun.N and b < dun.N and dun.map[b * dun.N + a] == 0 and dun.seen[b * dun.N + a]:
						dun.seen[j * dun.N + i] = 1; break


# ---------------------------------------------------------------- your attacks (port of fire0)

func _mat(c: Color) -> StandardMaterial3D:
	var k := c.to_html()
	if _mats.has(k): return _mats[k]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	m.emission_enabled = true; m.emission = c; m.emission_energy_multiplier = 2.0
	_mats[k] = m
	return m


func w_color(w: Dictionary) -> Color:
	var el: Array = w.get("elems", [])
	return Color(DB.EL[el[0]].c) if el.size() > 0 else Color("#cfe6ff")


func _shot(w: Dictionary, off: float, spd: float, pc: int, life: float, r: float, d: float, extra: Dictionary = {}) -> void:
	var A = player.aim_dir()
	var a := atan2(A.z, A.x) + off
	var hd := Vector2(A.x, A.z).length()
	var vy = A.y / max(hd, 0.001)
	var hv = aim_help_vy(A)   # aiming near a foe: the shot crosses it where your crosshair does
	if hv != null: vy = hv
	var AS := _assist(A, spd)   # a foe near the crosshair: lead it, and some kinds bend toward it in flight
	if not AS.is_empty(): a += float(AS.da)
	var L := sqrt(1.0 + vy * vy)
	var vel := Vector3(cos(a) / L, vy / L, sin(a) / L) * spd
	var mesh := MonsterGear.your_shot(w, w_color(w))   # an arrow, the thrown weapon itself, or a soft glow
	if mesh is MeshInstance3D: mesh.scale = Vector3.ONE * maxf(0.6, r * 8.0) * (0.5 if mesh.has_meta("small") else 1.0)
	MonsterGear.fly(mesh, vel, 0.0)
	var pos := Vector3(player.x, Player.EYE + player.jy - 0.15, player.z) + vel * 0.045
	mesh.position = pos + Vector3(0, Wild.gy(pos.x, pos.z), 0)
	add_child(mesh)
	var q := {"mesh": mesh, "pos": pos, "vel": vel, "d": d, "w": w, "pc": pc, "l": life, "r": r, "hs": []}
	if w.get("bounce", false) is bool and w.get("bounce", false): q.bounce = 2
	if w.get("homing", false): q.homing = true
	if w.get("split", false): q.split = true
	var sk := CombatFeel.num("aim_assist.seek." + str(w.get("pat", "")), 0.0)
	if not AS.is_empty() and sk > 0.0: q.seek = AS.e; q.seek_k = sk
	q.merge(extra)
	pshots.append(q)


func player_fire(w: Dictionary) -> void:
	if feel: feel.src_player = true
	_player_fire(w)
	if feel: feel.src_player = false


func _player_fire(w: Dictionary) -> void:
	var pat: String = w["pat"]
	var n := 2 if "multi" in w["traits"] else 1
	var twin := {"twin": []} if n > 1 else {}   # whom this throw has struck: both shots share the list (_tick_pshots)
	var pierce = "pierce" in w["traits"]
	var area = player.w_area(w)
	var d: float = player.w_dmg(w) * (feel.swing_mul if feel else 1.0)   # a clean strike bites harder, a winded one less
	var c := w_color(w)
	var A = player.aim_dir()
	var a0 := atan2(A.z, A.x)
	var melee: Dictionary = Final.REACH   # each melee kind's [radius, half-angle], shared with the reach arc on the ground
	# a clean strike, a riposte or a heavy blow can't be read and dodged (snapshot: the first hit uses the riposte up)
	var sure: bool = (feel != null and (feel.counter_t > 0.0 or feel.clean_t > 0.0)) or w.get("heavy", false)
	if w.get("orbit", false):
		for e in enemies:
			if not e.dormant and Vector2(e.x - player.x, e.z - player.z).length() < 1.6 * area + e.cr: hit(e, d * 0.4, w)
		fx_ring(Vector3(player.x, 0.1, player.z), 1.6 * area, c)
	if melee.has(pat):
		var near_e: Enemy = null   # the nearest foe the blow lands on (a punch puffs there)
		var R: float = melee[pat][0] * area * float(w.get("slash_mul", 1.0)); var half: float = melee[pat][1]
		for k in n:
			var aa := a0 + k * PI
			for e in enemies:
				if e.dormant: continue
				var dd := Vector2(e.x - player.x, e.z - player.z).length()
				var da: float = abs(wrapf(atan2(e.z - player.z, e.x - player.x) - aa, -PI, PI))
				if dd < R + e.cr and da < half and dun.los(player.x, player.z, e.x, e.z):
					if tactics and tactics.evade_melee(e, aa, sure): continue   # it read the blow and stepped out of it
					if near_e == null or dd < Vector2(near_e.x - player.x, near_e.z - player.z).length(): near_e = e
					hit(e, d, w)
					if pat == "hammer" and not feel: e.kb += Vector2(cos(aa), sin(aa)) * 0.6 * CombatFeel.num("react.knock.decay", 9.0)   # (the feel pushes it smoothly)
			# a fist: a puff where the knuckles land. Blades draw their own streak as they move (_trail_tick), not here
			if pat == "fist": fx_punch(aa, R, -1.0 if w.get("left", false) else 1.0, near_e)
			if pat == "fist" and powers.looks: powers.looks.punch(-1.0 if w.get("left", false) else 1.0, near_e)
		myth.prism(w, d)   # Prismpaw's star-cats
		if w.has("sb"): blades.on_swing(w, d)   # Bladewind, a living blade's forms
		if pat == "hammer" and not AttackFx.on(): fx_ring(Vector3(player.x + cos(a0) * 1.2, 0.05, player.z + sin(a0) * 1.2), 1.2, c)
		feel.landed = near_e != null
		if near_e != null: Sfx.play({"hammer": "smash", "dagger": "stab", "whip": "whip", "fist": "punch"}.get(pat, "slash"), -6.0, 0.85 if w.has("sb") else 1.0)   # a sound for each kind of weapon
		else: feel.on_air(w, R)
		return
	Sfx.play({"bolt": "zap", "chain": "zap", "nova": "boom", "meteor": "boom", "beam": "hum", "aura": "hum", "bow": "bow", "arrow": "bow", "multi": "bow", "spear": "throw", "throw": "throw", "shuriken": "throw", "boomerang": "throw", "siphon": "magic", "flask": "throw", "orbit": "magic"}.get(pat, "shoot"), -10.0)
	match pat:
		"bolt":
			var bv := shot_v("bolt", 11.0)   # range kept: life x speed
			for k in n: _shot(w, (k - (n - 1) / 2.0) * 0.15, bv, 4 if pierce else 1, 1.4 * 11.0 / bv, 0.12 * sqrt(area), d, twin)
		"spear":
			for k in n: _shot(w, (k - (n - 1) / 2.0) * 0.12, 16.0, 99, 1.0, 0.16 * sqrt(area), d, twin)
		"scatter":
			var m := 5 + (n - 1) * 2
			var sv := shot_v("scatter", 12.0); var sl := CombatFeel.num("shot_speed.scatter_range", 6.6) / sv
			for k in m: _shot(w, (k - (m - 1) / 2.0) * 0.12, sv, 2 if pierce else 1, sl, 0.08 * sqrt(area), d)
		"bow":
			var av := shot_v("bow", 20.0)
			for k in n: _shot(w, (k - (n - 1) / 2.0) * 0.08, av, 3 if pierce else 1, 1.5 * 20.0 / av, 0.08, d, twin)
		"shuriken":
			for k in 3 + (n - 1) * 2: _shot(w, (k - 1) * 0.22, 12.0, 1, 1.1, 0.09, d, {"bounce": 2})
		"boomerang":
			for k in n: _shot(w, (k - (n - 1) / 2.0) * 0.2, 10.0, 99, 1.6, 0.14 * sqrt(area), d, twin.merged({"ret": 0.5}))
		"beam":
			var origin := Vector3(player.x, Player.EYE + player.jy - 0.15, player.z)
			var bv = aim_help_vy(A)   # the beam gets the same help as shots
			if bv != null:
				var bh := maxf(0.001, Vector2(A.x, A.z).length())
				A = Vector3(A.x / bh, float(bv), A.z / bh).normalized()
			var end := origin
			for s in 60:
				var p = origin + A * (s * 0.2)
				if dun.is_wall(p.x, p.z) or p.y < 0.0: break
				end = p
			for e in enemies:
				if e.dormant: continue
				var ep := Vector3(e.x, e.eye_y(time), e.z)
				var t: float = clamp((ep - origin).dot(A), 0.0, (end - origin).length())
				if (origin + A * t).distance_to(ep) < e.cr + 0.25 * area: hit(e, d, w)
			fx_line(origin + Vector3(0, -0.1, 0), end, c)
		"nova", "orbit", "aura":
			var R2: float = {"nova": 3.3, "orbit": 1.8, "aura": 1.8}[pat] * area
			for e in enemies:
				if not e.dormant and Vector2(e.x - player.x, e.z - player.z).length() < R2 + e.cr: hit(e, d, w)
			fx_ring(Vector3(player.x, 0.1, player.z), R2, c)
		"chain", "siphon":
			var t0 = nearest(player.x, player.z, 7.0, [], true)
			if t0 == null: return
			var pts := [Vector3(player.x, Player.EYE - 0.2, player.z)]
			var seen := [t0]; var cur = t0
			for j in (3 if pat == "chain" else 1) + (2 if pierce else 0):
				pts.append(Vector3(cur.x, cur.eye_y(time), cur.z))
				hit(cur, d * (1.0 if j == 0 else 0.75), w)
				if pat == "siphon": player.mend(d * 0.15, true)
				cur = nearest(cur.x, cur.z, 3.5, seen, true)
				if cur == null: break
				seen.append(cur)
			for i in pts.size() - 1: fx_line(pts[i], pts[i + 1], c)
		"meteor", "flask":
			var tgt = aim_target()
			var at := Vector2(tgt.x, tgt.z) if tgt else Vector2(player.x, player.z) + Vector2(A.x, A.z).normalized() * 5.0
			pending.append({"t": 0.45 if pat == "meteor" else 0.3, "x": at.x, "z": at.y, "R": (1.6 if pat == "meteor" else 1.3) * area, "d": d, "w": w, "pool": pat == "flask"})
			fx_ring(Vector3(at.x, 0.06, at.y), 0.4, c)
		_:
			_shot(w, 0.0, 11.0, 1, 1.4, 0.12, d)


func nearest(x: float, z: float, md: float, ex: Array, need_los: bool):
	var best = null; var bd := md
	for e in enemies:
		if e.dormant or e in ex: continue
		var d := Vector2(e.x - x, e.z - z).length()
		if d < bd and (not need_los or dun.los(x, z, e.x, e.z)): bd = d; best = e
	return best


## vertical aim help (task 42; fixed 22 Dec 2026). Shots fly from just under your eye, which is higher than it was
## (data/stature.json eye). When a foe is near where you aim (aim_cone from your eye, up to aim_range) a shot or beam
## is bent to cross it at the height your crosshair crosses it, kept inside its body: what the crosshair is on is what
## you hit. (The old help kept the old eye's crossing height, which put every shot 0.65 m under the crosshair: small
## foes were shot into the ground in front of them.) Returns the slope (rise per metre along the ground), or null.
func aim_help_vy(A: Vector3):
	var eye := Vector3(player.x, Player.EYE + player.jy, player.z)
	var e = _aim_foe(A, eye, Player._stat("aim_cone", 0.35), Player._stat("aim_range", 32.0))
	if e == null: return null
	var hd := maxf(0.001, Vector2(A.x, A.z).length())
	var ht := maxf(0.5, Vector2(e.x - player.x, e.z - player.z).length())
	var cy: float = eye.y + A.y / hd * ht   # where the crosshair crosses it
	var ey: float = e.eye_y(time)
	var band: float = (float(e.m.s) * 0.6 + 0.2) * 0.7   # inside the shot's hit band (_tick_pshots)
	var y := clampf(cy, maxf(0.05, ey - band), ey + band)
	return (y - (eye.y - 0.15)) / ht


## the awake foe nearest the line you aim along, within cone radians and rng metres, that you can see
func _aim_foe(A: Vector3, eye: Vector3, cone: float, rng: float):
	var best = null; var ba := cone
	for e in enemies:
		if e.dormant or e.hp <= 0.0: continue
		var to := Vector3(e.x, e.eye_y(time), e.z) - eye
		if to.length() > rng: continue
		var ang := A.angle_to(to)
		if ang < ba and dun.los(player.x, player.z, e.x, e.z): ba = ang; best = e
	return best


## light aim help across (data/combat_feel.json aim_assist): a foe close to the crosshair (cone) is led (where it
## will be when the shot gets there, at most max_lead radians off your aim) and a shot of a kind in "seek" bends
## toward it in flight (radians per second). Returns {"da": the turn, "e": the foe} or {}.
func _assist(A: Vector3, spd: float) -> Dictionary:
	if CombatFeel.num("aim_assist.on", 1.0) <= 0.0: return {}
	var eye := Vector3(player.x, Player.EYE + player.jy, player.z)
	var e = _aim_foe(A, eye, CombatFeel.num("aim_assist.cone", 0.16), CombatFeel.num("aim_assist.range", 22.0))
	if e == null: return {}
	var to := Vector2(e.x - player.x, e.z - player.z)
	var lead: Vector2 = to + e.mdir * e.vel * (to.length() / maxf(1.0, spd))   # where it will be when the shot arrives
	var a0 := atan2(A.z, A.x)
	var ml := CombatFeel.num("aim_assist.max_lead", 0.14)
	return {"da": clampf(wrapf(atan2(lead.y, lead.x) - a0, -PI, PI), -ml, ml), "e": e}


## a shot kind's speed (data/combat_feel.json shot_speed; the old numbers as defaults)
static func shot_v(pat: String, def: float) -> float:
	return CombatFeel.num("shot_speed." + pat, def)


## the foe closest to where you're looking
func aim_target():
	var A = player.aim_dir()
	var best = null; var ba := 0.35
	for e in enemies:
		if e.dormant: continue
		var to := Vector3(e.x - player.x, e.eye_y(time) - Player.EYE, e.z - player.z)
		if to.length() > 14.0: continue
		var ang = A.angle_to(to)
		if ang < ba and dun.los(player.x, player.z, e.x, e.z): ba = ang; best = e
	return best


func _tick_pshots(dt: float) -> void:
	for q in pshots.duplicate():
		q.l -= dt
		if q.has("ret"):
			q.ret -= dt
			if q.ret <= 0.0:
				var to = Vector3(player.x, Player.EYE - 0.15, player.z) - q.pos
				q.vel = to.normalized() * 10.0
				if to.length() < 0.5: q.l = 0.0
		if q.has("seek"):   # light homing on the foe you aimed at, until it dies or the shot passes it
			var se = q.seek
			if not is_instance_valid(se) or se.hp <= 0.0 or se in q.hs: q.erase("seek")
			else:
				var tv: Vector3 = Vector3(se.x, se.eye_y(time), se.z) - q.pos
				if Vector2(tv.x, tv.z).dot(Vector2(q.vel.x, q.vel.z)) <= 0.0: q.erase("seek")
				else:
					var sp0: float = q.vel.length()
					var ang: float = q.vel.angle_to(tv)
					if ang > 0.0001: q.vel = q.vel.slerp(tv.normalized() * sp0, minf(1.0, float(q.seek_k) * dt / ang))
		if q.get("homing", false):
			var ht = nearest(q.pos.x, q.pos.z, 6.0, q.hs, true)
			if ht:
				var want: Vector3 = (Vector3(ht.x, ht.eye_y(time), ht.z) - q.pos).normalized() * q.vel.length()
				q.vel = q.vel.lerp(want, min(1.0, dt * 4.0))
		var np: Vector3 = q.pos + q.vel * dt
		if dun.seg_wall(q.pos.x, q.pos.z, np.x, np.z) or np.y < 0.0 or np.y > (dun.sky_h if dun.open_top else dun.WH):
			if q.get("bounce", 0) > 0:
				q.bounce -= 1
				if dun.is_wall(np.x, q.pos.z): q.vel.x = -q.vel.x
				if dun.is_wall(q.pos.x, np.z): q.vel.z = -q.vel.z
				np = q.pos
			elif not q.has("ret"):
				q.l = 0.0
		var op: Vector3 = q.pos
		q.pos = np
		q.mesh.position = np + Vector3(0, Wild.gy(np.x, np.z), 0)
		MonsterGear.fly(q.mesh, q.vel, dt)
		var sg := Vector2(np.x - op.x, np.z - op.z)
		for e in enemies:
			if e.dormant or e in q.hs: continue
			# the nearest point of this frame's flight, not just where it ended: an arrow covers half a metre a frame and
			# passed clean through a small foe between two frames
			var cp: Vector3 = op.lerp(np, clampf(Vector2(e.x - op.x, e.z - op.z).dot(sg) / maxf(sg.length_squared(), 1e-6), 0.0, 1.0))
			if Vector2(e.x - cp.x, e.z - cp.z).length() < e.cr + q.r and abs(e.eye_y(time) - cp.y) < e.m.s * 0.6 + 0.2:
				q.hs.append(e)
				if feel: feel.src_player = true
				var again: bool = q.has("twin") and e in q.twin
				if q.has("twin"): q.twin.append(e)
				hit(e, q.d * (CombatFeel.num("twin_k", 1.0) if again else 1.0), q.w, q.get("spark", false)); q.pc -= 1
				if feel: feel.src_player = false
				if q.get("split", false):
					q.split = false
					for k in 3:
						var sa := atan2(q.vel.z, q.vel.x) + (k - 1) * 0.6
						var sm := MonsterGear.your_shot(q.w, w_color(q.w)); sm.scale = q.mesh.scale * 0.6
						sm.position = np; add_child(sm)
						pshots.append({"mesh": sm, "pos": np, "vel": Vector3(cos(sa), 0, sin(sa)) * 9.0, "d": q.d * 0.4, "w": q.w, "pc": 1, "l": 0.5, "r": q.r * 0.7, "hs": [e]})
				if q.pc <= 0: q.l = 0.0; break
		if q.l <= 0.0:
			q.mesh.queue_free(); pshots.erase(q)


func _tick_pending(dt: float) -> void:
	for b in pending.duplicate():
		b.t -= dt
		if b.t > 0.0: continue
		pending.erase(b)
		var c := w_color(b.w)
		fx_ring(Vector3(b.x, 0.08, b.z), b.R, c)
		for e in enemies:
			if not e.dormant and Vector2(e.x - b.x, e.z - b.z).length() < b.R + e.cr:
				if feel: feel.src_player = true
				hit(e, b.d, b.w)
				if feel: feel.src_player = false
				if b.pool: e.burn = 2.0; e.bd = max(e.bd, b.d * 0.3)
		Sfx.play("hit", -4.0, 0.6)


## damage a monster (port of hit(): effects, crits, the six elements and enchantment procs)
func hit(e: Enemy, d: float, w: Dictionary, no_chain := false) -> void:
	if e.has_meta("taken"): d *= float(e.get_meta("taken"))   # an Armored gate elite shrugs off part of it
	if e.ai == "spawner": extras.spawner_hit(e); return
	if e.dormant or e.hp <= 0.0 or e.under or (e.M and e.M.get("hide", false)): return
	if is_same(w, ABIT): e.set_meta("pw_hit", true)   # your trinket, your relic: what falls to it is your kill (Powers.yours)
	if w.has("forged"): d = Forge.weapon_hit(self, w.get("_src", w), d)   # forged weapons wear; broken, half as hard
	if w.has("sb"): d *= blades.mul(w)   # an untrained Anelse Blade glances off; a bonded one bites
	if w.name != "ability": d = spec.on_hit(e, d, w)   # sneaking, marks, dragons, bare hands (Part 48)
	d = powers.mul(e, d, w, no_chain)
	var Mx: Dictionary = e.M if e.M else Enemy.NOFX
	if w.get("name", "") != "ability": d *= mounts.dmg_mul() * people.dmg_mul() * vast.dmg_mul()   # a Frost Wolf's pack hunting
	d *= Mx.get("in", 1.0) * (Strikes.num("poise.weak", 1.3) if e.stag > 0.0 else 1.0)   # staggered: it takes more
	if e.rollT > 0.0: d *= 0.5
	if e.sub and not Enemy.player_dives(player): d *= float(Enemy.aq_data().get("sub_dmg", 0.5))   # under the water, unless you dive too
	if e.hurt_snd <= 0.0: e.hurt_snd = float(SoundBank.tune("mon.hurt_gap", 0.35)); e.voice("hurt")
	if e.stk.has("weaken"): d *= 1.0 + 0.07 * e.stk.weaken.n
	if e.frzT > 0.0: d *= 1.2
	if Mx.get("brit", 1.0) > 1.0 and w.get("pat", "") in ["slash", "spear", "orbit"]: d *= Mx.brit
	if Mx.get("mark", 1.0) > 1.0 and not player.weapons.is_empty() and w == player.weapons[0]: d *= Mx.mark
	e.st.erase("sleep")   # a sleeping foe wakes when hit
	var col := Color.WHITE
	var is_ab: bool = w.name == "ability"
	var BX: Dictionary = {} if is_ab else player.bst_of(w)
	var SX: Dictionary = {} if is_ab else player.sock_fx(w)
	var crit: float = (float(player.st.get("crit", 0.05)) if is_ab else player.w_crit(w)) + Mx.get("critIn", 0.0) + powers.sure(w, no_chain)
	if powers.guest: crit -= powers.stat("crit")   # (Player 2: your powers are not theirs)
	if randf() < crit and not w.get("nocrit", false):
		d *= 2.0 + (0.0 if is_ab else float(w.get("cs", {}).get("critd", 0.0)) + (0.0 if powers.guest else powers.critd())); col = Color("#ffd34d")
	for el in w.get("elems", []):
		match el:
			"fire": e.burn = 3.0; e.bd = max(e.bd, d * 0.3)
			"frost": e.slow = 1.5
			"poison": e.pT = 4.0; e.pd = min(e.pd + d * 0.12, d * 1.5)
			"holy": player.mend(0.6, true)
			"void":
				if randf() < 0.2: d *= 2.0; col = Color("#c9a3ff")
			"shock":
				if not no_chain and randf() < 0.35:
					var n2 = nearest(e.x, e.z, 3.0, [e], false)
					if n2:
						fx_line(Vector3(e.x, e.eye_y(time), e.z), Vector3(n2.x, n2.eye_y(time), n2.z), Color(DB.EL.shock.c))
						hit(n2, d * 0.5, w, true)
	var mine: bool = feel != null and feel.src_player and not no_chain
	if mine: d = feel.bonus(d)   # a riposte after a perfect dodge
	e.hp -= d; e.flash = 0.1; e.aggro = true
	if mine: feel.on_hit(e, d, w, col == Color("#ffd34d"))
	if w.has("sb") and not no_chain: blades.on_hit(e, d, w)   # Soulsever, paralysis, the Surges
	var no: int = int(e.m.get("no", 0))
	if no > 0 and no <= DB.MONS.size() and not codex.has(no):
		codex[no] = true; say("New creature: %s (#%d)" % [e.m.name, no], Color("#c9e4a0"))
	var nsz := 1.0
	if mine: nsz = 1.0 + clampf(d / maxf(1.0, e.max_hp), 0.0, 1.0) * 0.7 + (0.3 if col == Color("#ffd34d") else 0.0)
	# smaller, above and to the right of what you hit, so it never covers it (combat_feel.json numbers)
	nsz = CombatFeel.num("numbers.font", 28.0) / 28.0 * (1.0 + (nsz - 1.0) * CombatFeel.num("numbers.big", 1.0))
	var rt: Vector3 = player.cam.global_transform.basis.x; rt.y = 0.0
	var nk := clampf(num_far(Vector3(e.x, e.eye_y(time), e.z)) / CombatFeel.num("numbers.ref", 3.5), 0.35, 2.0)   # nearer the foe the nearer you are, so it stays by it on the screen
	var nat := Vector3(e.x, e.eye_y(time) + (e.m.s * 0.5 + CombatFeel.num("numbers.rise", 0.0)) * minf(1.0, nk), e.z) + rt.normalized() * (CombatFeel.num("numbers.side", 0.0) * nk + e.cr * minf(1.0, nk + 0.2))
	pop_num(nat, str(roundi(d)), col, nsz)
	if feel: feel.hit_fx(e, mine)   # a sound and sparks for what it is made of
	else: Sfx.play("hit", -12.0)
	if no_chain: return
	# Ember ability, gems, trinket boosts, lifesteal
	if player.A.has("ember") and randf() < min(0.5, 0.12 * player.A.ember): e.burn = 3.0; e.bd = max(e.bd, d * 0.3)
	if SX.get("twin", 0.0) > 0.0 and randf() < min(0.6, SX.twin): e.hp -= d; pop_text(e, "×2", Color("#ffd84a"))
	if SX.get("leech", 0.0) > 0.0: player.mend(d * SX.leech, true)
	if randf() < min(0.8, SX.get("ember", 0.0) + BX.get("burn", 0.0)): e.burn = 3.0; e.bd = max(e.bd, d * 0.35)
	if randf() < min(0.8, SX.get("frost", 0.0) + BX.get("chill", 0.0)): e.slow = max(e.slow, 1.6)
	if randf() < min(0.8, SX.get("venom", 0.0) + BX.get("venom", 0.0)): e.pT = 4.0; e.pd = max(e.pd, d * 0.15)
	if randf() < min(0.7, SX.get("storm", 0.0) + BX.get("zap", 0.0)):
		var nz = nearest(e.x, e.z, 3.5, [e], false)
		if nz:
			fx_line(Vector3(e.x, e.eye_y(time), e.z), Vector3(nz.x, nz.eye_y(time), nz.z), Color("#ffe88a"))
			hit(nz, d * 0.6, w, true)
	if SX.get("fortune", 0.0) > 0.0 and e.hp <= 0.0: drop_coins((6.0 + floor_n * 3.0) * SX.fortune * 4.0, e.x, e.z)
	player.mend(d * powers.steal(float(player.st.get("ls", 0.0)) + float(w.get("cs", {}).get("ls", 0.0)) - (powers.stat("ls") if powers.guest else 0.0)), true)
	# trinket stacks and weapon enchantments
	for k in player.procs:
		if randf() < player.procs[k]: e.add_stack(k, d, self)
	for k in w.get("ench", []):
		var F: Dictionary = DB.FXD.get(k, {})
		if not F.is_empty() and randf() < F.ch * (1.0 + BX.get("fx", 0.0)): e.add_fx(k, d, self)
	powers.after_hit(e, d, w)


func kill(e: Enemy) -> void:
	if extras.colo_holds(e): return   # the Colossus still has further to wake
	if powers.mis and powers.mis.yields(e): return   # who fights you for a power does not die of it
	if yorn.yields(e): return   # nor does the one Great Beast that can be tamed
	enemies.erase(e)
	player.kills += 1
	pets.on_kill()
	life.kills = int(life.get("kills", 0)) + 1
	Sfx.play("kill", -8.0)
	e.voice("death")
	if feel: feel.on_kill(e)
	if not AttackFx.on(): fx_ring(Vector3(e.x, 0.05, e.z), e.m.s * 0.8, Color(e.m.c))   # (else its body lands: CombatFeel.body_down)
	var boss: bool = e.m.get("boss", false)
	var elder: bool = e.m.get("elder", false)
	var luck: float = player.st.get("luck", 0.0)
	# Vigor heals and Swiftness speeds you up on every kill
	if player.A.has("vigor"): player.mend(2.0 * player.A.vigor)
	if player.A.has("swift"): player.swift_t = 2.0
	# EXP: stronger monsters give much more, bosses ten times, elders three (rXpKill)
	Wands.mat_drop(self, e)
	var xp := Skills.xp_for(self, e) * (0.3 if e.minion else e.worth)
	Skills.give_xp(self, xp)
	xp_up(roundi(xp))
	var v := (3.0 + floor_n * 2.0) * (8.0 if boss else (2.0 if elder else (0.3 if e.minion else 1.0))) * e.worth * myth.coin_mul()
	drop_coins(v, e.x, e.z)
	var gate_mon: bool = in_cave and cave.has("gate")   # inside a gate the loot comes from the gate's own tables (Gates.on_kill)
	if not e.minion and not gate_mon: _stash(e, luck)
	if not e.minion and not gate_mon: craft.on_kill(e)
	if in_wild: Realms.on_kill(self, e)
	if e.has_meta("warK"): roads.war_kill(e)
	if e.has_meta("rstG"): structs.on_kill(e)
	if e.has_meta("dunboss"): realm_world.boss_down(e)
	wyrm.on_kill(e)
	div.on_kill(e)
	story.on_kill(e)
	orrin.on_kill(e)
	base.on_kill(e)
	myth.on_kill(e)
	blades.on_kill(e)
	deep.on_kill(e)
	spec.on_kill(e)
	powers.on_kill(e)
	quests.on_kill(e)
	if in_cave and e == guard: quests.life_add("caves")   # a gate's master counts too (owner's answer 7)
	if in_cave and cave.has("gate"): gates.on_kill(e)
	if e.has_meta("gbreak"): gates.break_kill(e)
	if e.has_meta("titan") or e.has_meta("lairboss"): realm_world.giant_down(e)
	if e.has_meta("levi") or e.has_meta("void"): shattered.on_death(e)
	yorn.on_kill(e)
	if randf() < (1.0 if boss else (0.04 if e.minion else (0.25 if elder else 0.08))) * e.worth:
		add_pickup("heart", e.x + 0.3, e.z - 0.2, {})
	if gate_mon or e.has_meta("yb"):   # (a Great Beast leaves what is its own: YornBeasts._slain)
		pass
	elif boss:
		# a boss drops a rare item, its own gear, and gems past floor 5 (port of the boss loot)
		var r := randf()
		var rar := 5 if r < 0.03 else (4 if r < 0.15 else (3 if r < 0.55 else 2))
		add_pickup("item", e.x, e.z, {"it": DB.make_item(rar, floor_n)})
		if e.m.has("gear_w"): add_pickup("item", e.x + 0.5, e.z, {"it": DB.gear_drop(e.m, luck, floor_n)})
		if floor_n > 5:
			add_pickup("item", e.x - 0.6, e.z + 0.4, {"it": DB.make_gem(DB.roll_rar(luck, floor_n, 1))})
			if floor_n % 5 == 0: add_pickup("item", e.x + 0.6, e.z + 0.4, {"it": DB.make_gem(DB.roll_rar(luck, floor_n, 2))})
	else:
		var ch := ((0.01 if e.minion else (0.1 if elder else 0.03)) + luck * 0.02) * e.worth
		if e.m.has("gear_w") and randf() < ch * 0.5:
			add_pickup("item", e.x, e.z, {"it": DB.gear_drop(e.m, luck, floor_n)})
			say(e.m.name + " dropped some of its gear!", Color("#cfc0a0"), true)
		if floor_n > 5 and not e.minion and randf() < (0.08 if elder else 0.015) * e.worth:
			add_pickup("item", e.x + 0.25, e.z - 0.25, {"it": DB.make_gem(DB.roll_rar(luck, floor_n))})
		if elder and randf() < 0.2 * e.worth: add_chest(e.x, e.z, 0)
	if e == guard:
		guard = null; boss_fight = false
		extras.lock_boss_doors(false)
		say_now(DB.said(e.m.name) + " has fallen!", Color("#ffdf6b"))
		if stairs_sealed:
			stairs_sealed = false
			say_now("The stairs are open!", Color("#9fe4ff"))
		if in_depths(): deep.on_cleared(floor_n)
		if floor_n % 5 == 0 and e.m.has("body") and DB.BOSS_DEFS.any(func(b): return b.body == e.m.body):
			var T: Dictionary = prog.get("trophies", {})
			if not T.has(e.m.body):
				T[e.m.body] = 1; prog.trophies = T; player.recompute()
				var bname: String = e.m.name   # (the lambda must not hold the enemy: it is freed before it runs)
				later(2.5, func(): say("A trophy of %s will stand in the Hall of Trophies: +3%% damage forever!" % bname, Color("#ffb347")))
		var last: int = DB.mt("final_floor", 20)
		if e.m.has("colo") and floor_n >= last and not prog.has("endless"):   # (deeper: a save that was already past it)
			# the Forgeborn falls: the ending's pages, and Endless mode opens (showStory('end'))
			prog.endless = 1; prog.end_due = 1; quests.life_add("endless")
			later(3.0, _ending)
		play_music("dun2")
	e.leave_body()
	if e.look == null or not e.look.dead: feel.body_down(Vector3(e.x, Wild.gy(e.x, e.z), e.z), feel.fall_of(e))   # no body stays: it is gone in its dust
	e.queue_free()


## the ending's pages. They are owed (prog.end_due) until you see them: whoever died, took the stairs or left the game in the
## seconds after the last blow never got them
func _ending() -> void:
	if not prog.has("end_due"): return
	if in_title or dying >= 0.0 or death_t > 0.0: later(1.0, _ending); return
	prog.erase("end_due")
	pages.show_story("end", func(): say("Endless mode is open: the Stair-Keep goes on past floor %d, and the floors keep getting harder." % DB.mt("final_floor", 20), Color("#ffcf6a")))


## a gnome (the foe that runs from you) caught and killed drops the purse it lifted: coins by its level, now and then
## an item (data/monsters.json _tune.stash)
func _stash(e: Enemy, luck: float) -> void:
	var S: Dictionary = DB.mt("stash", {})
	if S.is_empty() or not (str(e.m.get("body", "")) in (S.get("bodies", []) as Array)): return
	var lv: int = maxi(1, int(e.get_meta("lv", floor_n)))
	drop_coins((float(S.get("coins", 8.0)) + float(S.get("per_lv", 3.0)) * lv) * e.worth, e.x, e.z)
	if randf() < float(S.get("item_ch", 0.1)) * e.worth:
		add_pickup("item", e.x + 0.35, e.z + 0.2, {"it": DB.make_item(DB.roll_rar(luck, lv), lv)})
	pop_text(e, str(S.get("text", "STASH!")), Color("#ffd34d"))


## coins, with Greed and your coin gain (port of dropCoins)
func drop_coins(v: float, x: float, z: float) -> void:
	v *= 1.0 + 0.2 * player.A.get("greed", 0.0)
	v *= 1.0 + float(player.st.get("gold", 0.0))
	var n := mini(10, int(ceil(v / 4.0)))
	for k in n:
		var a := randf() * TAU; var r := randf() * 0.4
		add_pickup("coin", x + cos(a) * r, z + sin(a) * r, {"v": maxi(1, roundi(v / n))})


# ---------------------------------------------------------------- monster attacks (port of KA, eP, eDir, eLob, hz, epEnd, bossSpecial)

const TX_COL := {"glob": "#7ad04a", "spore": "#b0d050", "bone": "#efe6d0", "web": "#f0f0f0", "rock": "#8a857c", "dagger": "#d8dce4",
	"axe": "#b8bcc4", "ember": "#ff8a3a", "flame": "#ffb040", "wave": "#c9a3ff", "ghost": "#cfe6ff",
	"hex": "#8fdc3a", "arrow": "#b08a5a", "bomb": "#8a6a4a"}


func later(t: float, f: Callable) -> void:
	timers.append({"t": t, "f": f})


## "+12 EXP" floats up over the bars; more while it is there is added to it (two lines lay on each other)
func xp_up(n: int) -> void:
	if not xp_fl.is_empty(): xp_fl[-1].n += n; xp_fl[-1].t = 0.0
	else: xp_fl.append({"t": 0.0, "n": n})


## a small word about you beside the crosshair, never across the foe (a perfect dodge, a blow your ward stopped)
func say_p(txt: String, c: Color) -> void: feel.word(txt, c)


## a heavy two-handed swing shakes the ground (rHeavyFx)
func heavy_fx(w: Dictionary) -> void:
	var a := player.aim_dir()
	var at := Vector3(player.x + a.x * 1.6, 0.05, player.z + a.z * 1.6)
	var ham: bool = w.get("pat", "") == "hammer"
	if ham or feel.landed or not w.get("pat", "") in CombatFeel.MELEE: shake(0.38); Sfx.play("hit", -4.0, 0.7)
	if AttackFx.on(): kit.play("slam" if ham else "puff", at if ham else Vector3(player.x + a.x * 0.7, 0.05, player.z + a.z * 0.7), {"look": "stone", "k": 0.5 if ham else 1.0})
	else: fx_ring(at, 1.9, w_color(w)); dust(at.x, at.z, 7)


## puffs of dust (rDust)
func _dust_mat() -> StandardMaterial3D:
	var m := _fade_mat(Color(0.8, 0.73, 0.6, 0.55)); m.cull_mode = BaseMaterial3D.CULL_BACK
	return m


func dust(x: float, z: float, n: int) -> void:
	for i in n:
		var a := randf() * TAU; var r := randf() * 0.5
		var m := MeshInstance3D.new()
		var sm := SphereMesh.new(); sm.radius = 0.12; sm.height = 0.24; sm.radial_segments = 6; sm.rings = 4
		m.mesh = sm
		var mat := _dust_mat(); m.material_override = mat
		m.position = Vector3(x + cos(a) * r, 0.12 + Wild.gy(x, z), z + sin(a) * r)
		add_child(m)
		var tw := create_tween().set_parallel()
		tw.tween_property(m, "scale", Vector3.ONE * 2.6, 0.6)
		tw.tween_property(mat, "albedo_color:a", 0.0, 0.6)
		tw.chain().tween_callback(m.queue_free)


func shake(v: float) -> void:
	if not Settings.val("shake"): return
	shake_t = max(shake_t, v)


func pop_text(e: Enemy, txt: String, c: Color) -> void:
	var warns: bool = txt in ((CombatFeel.D().get("numbers", {}) as Dictionary).get("warn", []) as Array)
	if warns and e.sk_on == 1: return   # one with a table shows it by itself
	if txt in ((CombatFeel.D().get("numbers", {}) as Dictionary).get("quiet", []) as Array):   # a DODGE now and then, not on every sidestep
		if time - float(_quiet_t.get(txt, -1e9)) < CombatFeel.num("numbers.quiet_s", 2.5): return
		_quiet_t[txt] = time
	pop_num(Vector3(e.x, e.eye_y(time) + e.m.s * 0.7, e.z), txt, c, 1.0, warns)


func aim_e(e: Enemy, o: float = 0.0) -> float:
	return atan2(player.z - e.z, player.x - e.x) + o


func ray_len(x: float, z: float, a: float, mx: float) -> float:
	var s := 0.3
	while s < mx and not dun.is_wall(x + cos(a) * s, z + sin(a) * s): s += 0.2
	return s


## one enemy projectile with any of the original's options (eP)
func e_proj(e: Enemy, pos: Vector3, vel: Vector3, o: Dictionary = {}):
	if eshots.size() > MAX_EP: return null
	var el: String = o.get("el", e.m.get("el", ""))
	var c: Color
	if o.has("tx"): c = Color(TX_COL.get(o.tx, "#ffffff"))
	elif el != "": c = Color(DB.EL[el].c)
	else: c = Color("#ffdf6b") if e.m.get("boss", false) else Color("#ff4d4d")
	if o.get("tx", "") == "glob" and el != "" and el != "poison": c = Color(DB.EL[el].c)
	var sz: float = o.get("sz", 1.0) * (1.6 if e.m.get("boss", false) else 1.1)
	# a real thing where there is one (MonsterGear): a dagger, an arrow, a bone, a rock, a web, a spore cloud
	var tx: String = o.get("tx", "")
	var mesh: Node3D = null
	if o.get("cloud", false): mesh = MonsterGear.spore_cloud(1.0, c)
	elif tx != "": mesh = MonsterGear.shot("boulder" if tx == "rock" and float(o.get("sz", 1.0)) >= 2.0 else tx, 1.0)
	if o.has("wave"): mesh = MonsterGear.wave(c, o.wh)
	if o.has("node"): mesh = o.node   # made ready by the attack-effects kit (strike_kinds.gd)
	if mesh == null:
		mesh = MonsterGear.glow("flame" if tx in ["flame", "ember"] else "orb", c)
	mesh.scale = Vector3.ONE * sz
	mesh.set_meta("s0", sz)
	mesh.position = pos + Vector3(0, Wild.gy(pos.x, pos.z), 0); add_child(mesh)
	var q := {"mesh": mesh, "pos": pos, "vel": vel, "home": 0.0, "el": el, "l": 5.0, "src": e, "gs": 1.0, "age": 0.0}
	q.merge(o, true)
	q.d = e.dmg * float(e.M.get("out", 1.0) if e.M else 1.0) * float(o.get("dm", 1.0))
	if e.M and e.M.get("null", false): q.el = ""
	if q.has("wave"): q.r0 = e.cr; MonsterGear.wave_fit(q)
	if q.home is bool: q.home = 1.6 if q.home else 0.0
	eshots.append(q)
	return q


## a shot fired straight at you along angle a (eDir)
func e_dir(e: Enemy, a: float, spd: float, o: Dictionary = {}):
	var y := e.eye_y(time)
	var hd := maxf(1.0, Vector2(player.x - e.x, player.z - e.z).length())
	var vy = (Player.EYE - 0.25 - y) / hd
	return e_proj(e, Vector3(e.x + cos(a) * e.cr, y, e.z + sin(a) * e.cr), Vector3(cos(a) * spd, vy * spd, sin(a) * spd), o)


## a lobbed shot that arcs to land on (tx,tz) (eLob)
func e_lob(e: Enemy, tx: float, tz: float, o: Dictionary = {}):
	var y0 := maxf(0.4, e.eye_y(time))
	var dx := tx - e.x; var dz := tz - e.z
	var hd := maxf(0.5, Vector2(dx, dz).length())
	var sp: float = o.get("spd", 6.0)
	var T := hd / sp; var gr := 9.0
	var vy := (0.05 - y0 + 0.5 * gr * T * T) / T
	var oo := {"g": gr}; oo.merge(o, true)
	return e_proj(e, Vector3(e.x, y0, e.z), Vector3(dx / hd * sp, vy, dz / hd * sp), oo)


## the old basic shot (eshot): aimed at you, normalized speed
func enemy_shot(e: Enemy, off: float, spd: float, home: bool) -> void:
	var sy := e.eye_y(time)
	var dx = player.x - e.x; var dz = player.z - e.z
	var hd = maxf(0.001, Vector2(dx, dz).length())
	var a := atan2(dz, dx) + off
	var vy = (Player.EYE - 0.25 - sy) / hd
	var L := sqrt(1.0 + vy * vy)
	e_proj(e, Vector3(e.x + cos(a) * e.cr, sy, e.z + sin(a) * e.cr), Vector3(cos(a) / L, vy / L, sin(a) / L) * spd, {"home": 1.6 if home else 0.0})


func enemy_ring_shot(e: Enemy, a: float, spd: float) -> void:
	e_proj(e, Vector3(e.x + cos(a) * e.cr, Player.EYE - 0.25, e.z + sin(a) * e.cr), Vector3(cos(a), 0, sin(a)) * spd)


## a danger zone on the ground: a telegraphed blast, a lingering pool, a mine or a laser line (hz)
func hz(o: Dictionary) -> bool:
	if hazards.size() > 70: return false
	if str(o.get("kind", "")) == "" and AttackFx.on():   # the ground shows what is about to land on it: cracks run, frost creeps (it was a flat disc)
		var lk := str(o.get("lk", o.get("el", "")))
		if lk in ["", "steel"]: lk = "stone"
		o = o.merged({"mark": StrikeKinds.mark_of(lk), "lk": lk, "t0": o.get("t", 1.0), "grow": true}, true)
	if o.has("mark"):   # a mark of the attack-effects kit, with whatever lies on it (strike_kinds.gd)
		var mk: MeshInstance3D = kit.mark(str(o.mark), o.x, o.z, o.R, str(o.lk)); AttackFx.show_k(mk, 0.0 if o.get("grow", false) else 1.0)
		var th: Node3D = kit.thing(str(o.get("thing", "")), str(o.lk))
		if th != null: th.scale = Vector3.ONE * 0.5 / AttackFx._long(str(o.thing), th); mk.add_child(th)
		hazards.append({"t0": 1.0, "t": 1.0, "kind": "", "mesh": mk, "tk": 0.0}.merged(o, true))
		return true
	var c := Color(o.get("c", "#ff3a2a"))
	var mi := MeshInstance3D.new()
	var mat := _fade_mat(c); mat.albedo_color.a = 0.15
	if o.get("kind", "") == "beam":
		var bm := BoxMesh.new(); bm.size = Vector3(0.22, 0.05, 1.0); mi.mesh = bm
		mat.albedo_color.a = 0.35
		var ax: float = o.x + cos(o.a) * o.L; var az: float = o.z + sin(o.a) * o.L
		mi.position = Vector3((o.x + ax) / 2.0, Player.EYE - 0.3, (o.z + az) / 2.0)
		mi.scale = Vector3(1, 1, o.L)
		mi.rotation.y = -o.a + PI / 2.0
	elif o.get("kind", "") == "pool":   # a ragged patch, burning if it is fire (it was a flat, hard-edged disc)
		var pm := PlaneMesh.new(); pm.size = Vector2(2.1, 2.1); mi.mesh = pm
		mat.albedo_texture = MonsterGear.pool_tex()
		mi.position = Vector3(o.x, 0.05 + randf() * 0.01 + Wild.gy(o.x, o.z), o.z); mi.scale = Vector3(o.R, 1, o.R)
		if str(o.get("el", "")) == "fire" and Quality.level > 0: mi.add_child(MonsterGear.pool_fire())
	else:
		var cm := CylinderMesh.new(); cm.top_radius = 1.0; cm.bottom_radius = 1.0; cm.height = 0.02; cm.radial_segments = 24
		mi.mesh = cm; mi.position = Vector3(o.x, 0.05 + randf() * 0.01 + Wild.gy(o.x, o.z), o.z); mi.scale = Vector3(o.R, 1, o.R)
	mi.material_override = mat
	add_child(mi)
	var h := {"t0": o.get("t", 1.0), "t": o.get("t", 1.0), "kind": "", "mesh": mi, "tk": 0.0}
	if o.get("grow", false):   # a brighter disc that grows to the edge as the moment comes
		var gm := MeshInstance3D.new(); gm.mesh = mi.mesh
		var gmat := _fade_mat(c); gmat.albedo_color.a = 0.4; gm.material_override = gmat
		gm.position.y = 0.006; gm.scale = Vector3(0.02, 1, 0.02)
		mi.add_child(gm); h.gm = gm
	h.merge(o, true)
	h.t0 = h.t
	hazards.append(h)
	return true


func fissure(e: Enemy, a: float, n: int) -> void:
	for i in range(1, n + 1):
		var x := e.x + cos(a) * (e.cr + i * 0.75); var z := e.z + sin(a) * (e.cr + i * 0.75)
		if dun.is_wall(x, z): break
		hz({"x": x, "z": z, "R": 0.6, "t": 0.45 + i * 0.08, "dmg": e.dmg * 1.3, "el": e.m.el, "src": e, "ground": true, "c": "#d9b38c"})


func summon(e: Enemy, body: String, n: int, far := 0.8, tries := 0) -> Array:
	var L: Array = []
	var pool := DB.MONS.filter(func(m): return m.body == body and not m.boss and not m.elder)
	if pool.is_empty(): pool = [DB.MONS[0]]
	for k in maxi(n, tries):
		if L.size() >= n or enemies.size() >= 60 or e.kids >= int((DB.mt("summons", {}) as Dictionary).get("max", 6)): break
		var a := randf() * TAU
		var x := e.x + cos(a) * (e.cr + far); var z := e.z + sin(a) * (e.cr + far)
		if not dun.is_wall(x, z) and dun.los(e.x, e.z, x, z) and not dun.collide(x, z, 0.3):   # never beyond a wall
			var s := spawn(_summon_look(pool.pick_random()), x, z); s.aggro = true; s.minion = true
			s.spawned_by = weakref(e); e.kids += 1; L.append(s)
	return L


## behind a gate, what a caller raises looks and is named like the rest of that gate's monsters
func _summon_look(m: Dictionary) -> Dictionary:
	if gates == null or gates.inside.is_empty(): return m
	var kind: String = {"skull": "_floater", "spider": "_crawler", "goblin": "_thrall"}.get(str(m.body), "")
	for GM in (gates.theme_info(str(gates.inside.get("theme", ""))).get("models", {}) as Dictionary).values():
		if kind != "" and str(GM[0]).ends_with(kind):
			var o := m.duplicate(); o.gmodel = str(GM[0]); o.name = str(GM[1])
			return o
	return m


func _ring_out(e: Enemy, n: int, spd: float, y: float, at := Vector2.INF) -> void:
	var c := Vector2(e.x, e.z) if at == Vector2.INF else at
	for i in n:
		var a := float(i) / n * TAU + e.ph
		e_proj(e, Vector3(c.x + cos(a) * e.cr, y, c.y + sin(a) * e.cr), Vector3(cos(a) * spd, 0, sin(a) * spd))


## every monster attack by name (KA in the original)
func attack(e: Enemy, k: String) -> void:
	var p = player
	match k:
		"single": enemy_shot(e, 0.0, 5.0, false)
		"spread":
			for o in [-0.28, 0.0, 0.28]: enemy_shot(e, o, 4.6, false)
		"spread5":
			for i in range(-2, 3): enemy_shot(e, i * 0.2, 5.0, false)
		"burst": e.bq = 3; e.bT = 0.0
		"homing": enemy_shot(e, 0.0, 2.6, true)
		"homing3":
			for o in [-0.6, 0.0, 0.6]: enemy_shot(e, o, 2.6, true)
		"ring": _ring_out(e, 18 if e.m.get("boss", false) else 12, 3.6, Player.EYE - 0.25)
		"special": boss_special(e)
		"acid":
			var AC: Dictionary = DB.mt("acid", {})   # (monsters.json _tune.acid)
			for j in e.eN(1):
				e_lob(e, p.x + (randf_range(-1.25, 1.25) if j else 0.0), p.z + (randf_range(-1.25, 1.25) if j else 0.0),
					{"spd": 5.5, "el": e.m.el if e.m.el != "" else "poison", "land": "pool", "dm": float(AC.get("hit", 1.0)), "pr": {"R": float(AC.get("R", 0.65)), "life": float(AC.get("life", 3.5)), "dmg": e.dmg * float(AC.get("pool", 0.45)), "c": "#7ad04a"}, "tx": "glob"})
		"screech":
			var n := e.eN(3)
			for j in n: e_dir(e, aim_e(e, (j - (n - 1) / 2.0) * 0.28), 4.0, {"grow": 1.8, "slowP": 1.4, "dm": 0.7, "tx": "wave", "sz": 1.3})
		"spores":   # drifting clouds that come for you, and leave a sickly pool where they burst (owner)
			var n := e.eN(2)
			var sp := MonsterGear.tune("spore_tune", "spd", 1.7)
			for j in n:
				e_dir(e, aim_e(e, (j - (n - 1) / 2.0) * 0.7), sp, {"cloud": true, "home": MonsterGear.tune("spore_tune", "home", 0.9),
					"l": MonsterGear.tune("spore_tune", "life", 5.5), "dm": MonsterGear.tune("spore_tune", "dm", 0.7), "sz": 1.5, "rad": 0.5,
					"el": e.m.el if e.m.el != "" else "poison", "land": "pool", "pr": {"R": 0.7, "life": 3.0, "dmg": e.dmg * 0.3, "c": "#b0d050"}, "tx": "spore"})
		"bone":
			var n := e.eN(1)
			for j in n: e_dir(e, aim_e(e, (j - (n - 1) / 2.0) * 0.45), 6.0, {"ret": 0.8, "sz": 1.2, "dm": 1.1, "tx": "bone"})
		"laser":
			var a := aim_e(e)
			hz({"kind": "beam", "x": e.x, "z": e.z, "a": a, "L": ray_len(e.x, e.z, a, 13.0), "t": 0.75, "dmg": e.dmg * 2.0, "el": e.m.el, "src": e, "c": "#ff2a2a"})
			e.lz = 0.95
			if e.pow_k > 1.2:
				var wr = weakref(e)
				later(0.55, func():
					var e2 = wr.get_ref()
					if e2 and e2.hp > 0.0:
						var b: float = aim_e(e2)
						hz({"kind": "beam", "x": e2.x, "z": e2.z, "a": b, "L": ray_len(e2.x, e2.z, b, 13.0), "t": 0.6, "dmg": e2.dmg * 2.0, "el": e2.m.el, "src": e2, "c": "#ff2a2a"})
						e2.lz = 0.8)
		"spiral":
			var n := e.eN(10); var a0 := aim_e(e); var dir := 1.0 if e.ph > 3.0 else -1.0
			for i in n: e_dir(e, a0 + i * TAU / n, 3.1, {"av": 1.5 * dir, "l": 4.5})
		"wail":
			var n := e.eN(6)
			for i in n: e_dir(e, aim_e(e, i * TAU / n), 2.6, {"thru": true, "home": 1.4, "dm": 0.8, "tx": "ghost", "sz": 1.1})
		"web":
			var n := e.eN(1)
			for j in n: e_dir(e, aim_e(e, (j - (n - 1) / 2.0) * 0.3), 5.5, {"web": true, "sz": 1.5, "dm": 0.5, "tx": "web"})
		"fireball":
			var n := e.eN(1)
			for j in n: e_dir(e, aim_e(e, (j - (n - 1) / 2.0) * 0.3), 5.0, {"burst": 6, "l": 1.6, "sz": 1.05, "dm": 1.1, "el": e.m.el if e.m.el != "" else "fire"})
		"fissure":
			var n := e.eN(1)
			for j in n: fissure(e, aim_e(e, (j - (n - 1) / 2.0) * 0.5), 10)
		"runes":
			for j in e.eN(3):
				var a := randf() * TAU; var r := (1.4 + randf() * 1.2) if j else 0.0
				hz({"x": p.x + cos(a) * r, "z": p.z + sin(a) * r, "R": 1.05, "t": 1.1 + j * 0.15, "dmg": e.dmg * 1.7, "el": e.m.el if e.m.el != "" else "void", "src": e, "c": "#c46bff"})
		"boulder":
			e_lob(e, p.x, p.z, {"spd": 5.0, "sz": 2.4, "rad": 0.6, "land": "shards", "n": e.eN(8), "dm": 1.6, "tx": "rock"})
			if e.m.boss: pop_text(e, "BOULDER", Color("#c0b8a0"))
		"slash":
			var n := e.eN(7)
			for j in n:   # side by side they are one curved wave of light (MonsterGear.wave), thinning out to its ends
				var ta := 1.0 - 2.0 * (j + 1) / n; var tb := 1.0 - 2.0 * j / n
				e_dir(e, aim_e(e, (j - (n - 1) / 2.0) * 0.07), 6.2, {"dm": 0.8, "wave": 0.07, "wh": Vector2(1.0 - ta * ta, 1.0 - tb * tb)})
		"dagger": goblin_attack(e)
		"mine":
			if e.mines < e.eN(3) and not hazards.any(func(h): return h.kind == "mine" and Vector2(h.x - e.x, h.z - e.z).length() < float((DB.mt("mines", {}) as Dictionary).get("gap", 2.0))):   # never one on another: a step set the whole heap off
				e.mines += 1
				hz({"kind": "mine", "x": e.x, "z": e.z, "R": 0.9, "life": 25.0, "dmg": e.dmg * 2.2, "el": e.m.el, "src": e, "c": "#ffd84a"})
			e_dir(e, aim_e(e), 5.0, {"dm": 0.6})
		"sling":
			for j in e.eN(3):
				e_lob(e, p.x + randf_range(-1.2, 1.2), p.z + randf_range(-1.2, 1.2), {"spd": 6.0, "land": "boom", "R": 0.9, "dm": 0.9, "tx": "rock", "sz": 0.8})
		"pounce":
			var d := Vector2(p.x - e.x, p.z - e.z).length()
			if d >= 1.1 and d <= 5.0:   # it crouches (a glint), then springs at where you are then
				e.lungeW = feel.num("windup.pounce", 0.42) if feel else 0.0; e.lmiss = false; pop_text(e, "!", Color("#ff5a5a"))
				if feel and e.lungeW > 0.0: feel.warn(e, "lunge", e.lungeW)
				else: e.lungeW = 0.0; e.leapT = 0.4; e.ldx = (p.x - e.x) / d; e.ldz = (p.z - e.z) / d
		"roll":
			if Vector2(p.x - e.x, p.z - e.z).length() <= 8.0:
				e.rollW = feel.num("windup.roll", 0.5) if feel else 0.5; pop_text(e, "!", Color("#ffd84a"))
				if feel: feel.warn(e, "lunge", e.rollW)
		"charge":
			var d := Vector2(p.x - e.x, p.z - e.z).length()
			if d < 2.0 or d > 9.0:
				if e.m.boss: attack(e, "slash")
			else:
				e.chW = feel.num("windup.charge", 0.55) if feel else 0.55; pop_text(e, "CHARGE!", Color("#ff5a3a"))
				if feel: feel.warn(e, "lunge", e.chW)
		"flame":
			e.flameT = 2.0 if e.m.boss else 1.4; e.fa = aim_e(e); pop_text(e, "FLAMES", Color("#ff8a3a"))
		"fireballs":
			for j in e.eN(3):
				e_lob(e, p.x + (randf_range(-2, 2) if j else 0.0), p.z + (randf_range(-2, 2) if j else 0.0),
					{"spd": 6.0, "el": "fire", "land": "pool", "pr": {"R": 1.3, "life": 3.0, "dmg": e.dmg * 0.4, "c": "#ff6a2a"}, "tx": "ember", "sz": 2.0, "dm": 1.2})
			pop_text(e, "FIRE BOMBS", Color("#ff8a3a"))
		"axe":
			for o in [0.0, -0.5, 0.5].slice(0, 3 if e.m.boss else 1):
				e_dir(e, aim_e(e, o), 6.5, {"ret": 0.9, "sz": 2.2, "rad": 0.55, "dm": 1.4, "tx": "axe"})
			pop_text(e, "AXE", Color("#d0d0d0"))
		"slam":   # a ground mark fills first; jump or roll out of it (combat feel)
			ground_slam(e, e.cr + 2.4, feel.num("windup.slam", 0.62) if feel else 0.0, 24 if e.m.boss else 14, 2.8)
			pop_text(e, "GROUND SLAM", Color("#d9b38c"))
		"warcry": summon(e, "goblin", 3); pop_text(e, "WAR CRY", Color("#ffdf6b"))
		"raise": summon(e, "skull", 3); pop_text(e, "RISE, MY SERVANTS", Color("#c46bff"))
		"brood": summon(e, "spider", 4); pop_text(e, "THE BROOD HATCHES", Color("#c46bff"))
		"stomp":
			for o in [-0.5, 0.0, 0.5]: fissure(e, aim_e(e, o), 12)
			shake(0.35); pop_text(e, "STOMP", Color("#d9b38c"))
		"quake":
			var a := aim_e(e); var n := 8 if e.m.body == "tyrant" else 5
			for j in n: fissure(e, a + j * TAU / n, 12)
			shake(0.45); pop_text(e, "QUAKE", Color("#d9b38c"))
		"web3":
			for o in [-0.35, 0.0, 0.35]: e_dir(e, aim_e(e, o), 5.5, {"web": true, "sz": 1.7, "dm": 0.6, "tx": "web"})
			pop_text(e, "WEB", Color("#e8e2cf"))
		"meteors":
			for j in 7:
				var a := randf() * TAU; var r := randf() * 3.5 if j else 0.0
				hz({"x": p.x + cos(a) * r, "z": p.z + sin(a) * r, "R": 1.2, "t": 0.9 + j * 0.12, "dmg": e.dmg * 1.8, "el": "fire", "src": e, "c": "#ff6a2a", "big": true})
			pop_text(e, "METEOR RAIN", Color("#ff6a2a"))
		"hellfire":
			for j in 5: enemy_shot(e, (j - 2) * 0.25, 3.4, true)
			for i in 16:
				var a := i / 16.0 * TAU
				e_proj(e, Vector3(e.x, Player.EYE - 0.25, e.z), Vector3(cos(a) * 4.0, 0, sin(a) * 4.0))
			pop_text(e, "HELLFIRE", Color("#ff3a1a"))
		_: enemy_shot(e, 0.0, 5.0, false)


func boss_special(e: Enemy) -> void:
	var b: String = e.m.body
	var d := maxf(0.001, Vector2(player.x - e.x, player.z - e.z).length())
	match b:
		"dragon":
			for i in range(-5, 6): enemy_shot(e, i * 0.08, 6.5, false)
			pop_text(e, "FIRE BREATH", Color("#ff8a3a"))
		"minotaur", "dknight":
			if feel and feel.num("windup.boss_charge", 0.5) > 0.0:   # a glint and a crouch, then the long charge
				e.chW = feel.num("windup.boss_charge", 0.5); e.ch_len = 0.95; feel.warn(e, "lunge", e.chW)
			else:
				e.chargeT = 0.95; e.chit = false; e.cdx = (player.x - e.x) / d; e.cdz = (player.z - e.z) / d
			pop_text(e, "CHARGE!", Color("#ff5a3a"))
		"orc", "tyrant", "golem":
			ground_slam(e, 3.2, feel.num("windup.boss_slam", 0.78) if feel else 0.0, 24, 2.6, true)
			pop_text(e, "GROUND SLAM", Color("#d9b38c"))
		"lich", "spiderq":
			summon(e, "skull" if b == "lich" else "spider", 3 if b == "lich" else 4)
			pop_text(e, "RISE, MY SERVANTS" if b == "lich" else "THE BROOD HATCHES", Color("#c46bff"))
		"demon": attack(e, "hellfire")
		_:
			for i in 28:
				var a := i / 28.0 * TAU + e.ph
				var sp := 3.0 + i % 2
				e_proj(e, Vector3(e.x, Player.EYE - 0.25, e.z), Vector3(cos(a) * sp, 0, sin(a) * sp))
			pop_text(e, "FURY", Color("#ffdf6b"))


## a ground slam: a mark on the ground fills for w seconds (the monster holds still), then it lands: the ring
## hurts you if you're inside and on the ground, and throws n shards outward. Staggering or killing the monster
## first stops it. w = 0 lands at once (the old way).
func ground_slam(e: Enemy, R: float, w: float, n: int, sv: float, cr_only := false) -> void:
	if e.chargeT > 0.0 or e.chW > 0.0 or hazards.size() > 70: w = 0.0
	if w <= 0.0:
		var d := Vector2(player.x - e.x, player.z - e.z).length()
		fx_ring(Vector3(e.x, 0.05, e.z), R, Color("#d9b38c")); shake(0.5)
		if d < R and (cr_only or player.jy < 0.35): player.hurt_by(e.dmg * 2.0, e.m.el, e)
		_ring_out(e, n, sv, Player.EYE - 0.35)
		return
	e.hold_t = w
	hz({"x": e.x, "z": e.z, "R": R - 0.2, "t": w, "dmg": e.dmg * 2.0, "el": e.m.el, "src": e, "c": "#d9b38c",
		"ground": not cr_only, "grow": true, "need": true, "cn": e.cancel_n, "slam": n, "sv": sv})
	if feel: feel.play_at("tell", Vector3(e.x, 1.0, e.z), -8.0)


## a goblin fights as its kind (MonsterGear, owner): a sword goblin cuts you up close and only now and then throws
## a knife, an archer shoots arrows, a bomber lobs a pot bomb, a shaman (about 1 in 10) sends a sickly green hex
func goblin_attack(e: Enemy) -> void:
	var p = player
	var T := "goblin_tune"
	var d := Vector2(p.x - e.x, p.z - e.z).length()
	match e.gear:
		"archer":
			e_dir(e, aim_e(e), MonsterGear.tune(T, "arrow_spd", 10.0), {"dm": MonsterGear.tune(T, "arrow_dm", 0.9), "sz": 1.0, "tx": "arrow"})
		"bomb":
			e_lob(e, p.x + randf_range(-0.6, 0.6), p.z + randf_range(-0.6, 0.6), {"spd": 6.0, "land": "boom", "R": MonsterGear.tune(T, "bomb_R", 1.1),
				"dm": MonsterGear.tune(T, "bomb_dm", 1.0), "tx": "bomb", "sz": 1.0})
		"shaman":
			e_dir(e, aim_e(e), MonsterGear.tune(T, "hex_spd", 3.6), {"dm": MonsterGear.tune(T, "hex_dm", 0.95), "home": MonsterGear.tune(T, "hex_home", 1.3),
				"el": e.m.el if e.m.el != "" else "poison", "tx": "hex", "sz": 1.4})
		"sword":
			if d < e.cr + MonsterGear.tune(T, "reach", 1.7) and not e.no_token:   # waiting its turn in a pack: it throws instead
				goblin_cut(e)
			elif randf() < MonsterGear.tune(T, "throw_chance", 0.25):
				e_dir(e, aim_e(e), 8.5, {"dm": 0.75, "sz": 0.9, "tx": "dagger"})
		_:   # an old goblin with no kind (a boss, a Titan's): its two thrown daggers, as before
			var n := e.eN(2)
			for j in n: e_dir(e, aim_e(e, (j - (n - 1) / 2.0) * 0.08), 8.5, {"dm": 0.75, "sz": 0.9, "tx": "dagger"})


## a sword goblin's cut: it lands if you are still in reach and didn't roll through it
func goblin_cut(e: Enemy) -> void:
	var p = player
	var d := Vector2(p.x - e.x, p.z - e.z).length()
	var a := aim_e(e)
	fx_ring(Vector3(e.x + cos(a) * (e.cr + 0.5), 0.05, e.z + sin(a) * (e.cr + 0.5)), 0.6, Color("#d8dce4"))
	Sfx.play("swing", -6.0, 1.25)
	if d > e.cr + MonsterGear.tune("goblin_tune", "reach", 1.7) + 0.3: return
	if feel and feel.dodged(e): return
	p.hurt_by(e.dmg * MonsterGear.tune("goblin_tune", "cut_dm", 1.1) * float(e.M.get("out", 1.0) if e.M else 1.0), e.el_now(), e)


## a projectile's ending: pools, explosions, shards and embers (epEnd)
func _ep_end(q: Dictionary) -> void:
	if q.has("sk"): strikes.kinds.shot_ends(q); return
	var e = q.src
	if not is_instance_valid(e): return
	var land: String = q.get("land", "")
	var at := Vector2(q.pos.x, q.pos.z)
	if land == "pool" and q.has("pr"):
		hz({"kind": "pool", "x": at.x, "z": at.y, "R": q.pr.R, "life": q.pr.life, "dmg": q.pr.dmg, "el": q.el, "src": e, "c": q.pr.c})
	elif land == "boom":
		var R: float = q.get("R", 1.0)
		fx_ring(Vector3(at.x, 0.05, at.y), R, Color("#d9b38c"))
		if not q.get("hitP", false) and Vector2(player.x - at.x, player.z - at.y).length() < R and player.jy < 0.35: player.hurt_by(q.d, q.el, e)
	elif land == "shards":
		fx_ring(Vector3(at.x, 0.05, at.y), 1.3, Color("#c0b8a0")); shake(0.2)
		var n: int = q.get("n", 8)
		for i in n:
			var a := float(i) / n * TAU
			e_proj(e, Vector3(at.x, Player.EYE - 0.3, at.y), Vector3(cos(a) * 4.2, 0, sin(a) * 4.2), {"dm": 0.6, "tx": "rock", "sz": 0.7})
	var nb: int = q.get("burst", 0)
	for i in nb:
		var a := float(i) / nb * TAU
		e_proj(e, Vector3(at.x - q.vel.x * 0.04, maxf(0.4, q.pos.y), at.y - q.vel.z * 0.04), Vector3(cos(a) * 3.6, 0, sin(a) * 3.6),
			{"dm": 0.5, "el": q.el, "tx": "ember", "sz": 0.8, "l": 1.2})


## one attack's shots that reach you together count as one blow: the first lands whole, the rest only a little
## (monsters.json _tune.volley). A lord's 13-shot fan used to land 13 full blows in one frame.
func volley_k(src) -> float:
	if not (is_instance_valid(src) and src is Enemy): return 1.0
	var V: Dictionary = DB.mt("volley", {})
	if time - src.vol_t < float(V.get("gap", 0.0)): return float(V.get("rest", 1.0))
	src.vol_t = time
	return 1.0


## the lords of the first floors hit softer (monsters.json _tune.lords, by floor)
func soften(e: Enemy, f: int) -> void:
	var D: Array = (DB.mt("lords", {}) as Dictionary).get("dmg_k", [])
	if f >= 1 and f <= D.size(): e.dmg *= float(D[f - 1])


func _tick_eshots(dt0: float) -> void:
	var pp := Vector3(player.x, Player.EYE - 0.25 + player.jy, player.z)
	var vcam: Camera3D = get_viewport().get_camera_3d()   # first or third person
	var camp: Vector3 = vcam.global_position if vcam != null else player.cam.global_position
	var near_r := CombatFeel.num("cam_fade.shot_r", 0.5)
	for q in eshots.duplicate():
		var dt: float = dt0 * powers.time_of(q.get("src"))   # (broken time: a shot goes at the pace of whoever let it go)
		q.l -= dt; q.age += dt
		if q.has("g"): q.vel.y -= q.g * dt
		if q.get("flame", false):
			var k := maxf(0.0, 1.0 - 2.2 * dt); q.vel *= k; q.mesh.scale *= 1.0 + 1.4 * dt
			q.mesh.transparency = clampf(q.age / maxf(0.01, q.age + q.l), 0.0, 1.0)   # it thins as it spreads
		if q.has("wave"): MonsterGear.wave_fit(q)
		if q.has("grow"):
			var g0: float = q.gs; q.gs = g0 + q.grow * dt; q.mesh.scale *= q.gs / g0
		if q.has("av"):
			var c := cos(q.av * dt); var s2 := sin(q.av * dt)
			q.vel = Vector3(q.vel.x * c - q.vel.z * s2, q.vel.y, q.vel.x * s2 + q.vel.z * c)
		if q.has("ret") and is_instance_valid(q.src):
			q.rt = q.get("rt", 0.0) + dt
			if q.rt > q.ret:
				var to := Vector2(q.src.x - q.pos.x, q.src.z - q.pos.z)
				var sp := maxf(4.0, Vector2(q.vel.x, q.vel.z).length())
				var n := to.normalized() * sp
				q.vel = Vector3(n.x, 0, n.y); q.thru = true
				if to.length() < 0.6 or q.src.hp <= 0.0: q.l = 0.0
		if q.home > 0.0:
			var want: Vector3 = (Vector3(player.x, Player.EYE - 0.25, player.z) - q.pos).normalized() * q.vel.length()
			q.vel = q.vel.lerp(want, min(1.0, dt * q.home))
		q.pos += q.vel * dt
		q.mesh.position = q.pos + Vector3(0, Wild.gy(q.pos.x, q.pos.z), 0)
		q.mesh.visible = q.mesh.position.distance_to(camp) > near_r * q.mesh.scale.x   # never a flat sheet of flame over the screen
		if q.mesh.has_meta("cloud"): MonsterGear.churn(q.mesh, q.age)
		else: MonsterGear.fly(q.mesh, q.vel, dt)
		if (dun.seg_wall(q.pos.x - q.vel.x * dt, q.pos.z - q.vel.z * dt, q.pos.x, q.pos.z) and not q.get("thru", false)) or q.pos.y < 0.0: q.l = 0.0
		elif q.l > 0.0 and not q.get("miss", false) and q.pos.distance_to(pp) < float(q.get("rad", 0.62 if q.get("big", false) else 0.36)) * q.gs:
			if not q.get("flame", false) and feel and feel.dodged(q.src):
				q.miss = true   # you rolled through it: it flies on past (no web, no slow)
				continue
			if powers.catches(q): continue   # caught, or bounced: it is your shot now
			q.l = 0.0; q.hitP = true
			if q.get("flame", false):
				if flame_cd <= 0.0: flame_cd = 0.12; player.hurt_by(q.d, q.el, q.src)
			elif player.defl > 0.0 and randf() < player.defl and player.dash_t <= -0.1:
				say_p("deflected", Color("#cfe6ff")); Sfx.play("hit", -8.0, 1.6)
				if q.src != null and is_instance_valid(q.src) and q.src is Enemy: hit(q.src, q.d * player.dfb * 3.0, ABIT, true)
			elif q.has("sk"): strikes.kinds.shot_hits(q)
			else: player.hurt_by(q.d * volley_k(q.src), q.el, q.src)
			if powers.safe(): pass   # (a web doesn't hold a ghost)
			elif q.get("web", false):
				if player.slow_t <= 0.0: say_now("Webbed!", Color("#e8e2cf"))   # once, not again while you are still stuck
				player.slow_t = max(player.slow_t, 2.5); player.slow0 = player.slow_t
			if q.has("slowP") and not powers.safe(): player.slow_t = max(player.slow_t, q.slowP); player.slow0 = player.slow_t
		if q.l <= 0.0 or q.age > 10.0:
			_ep_end(q)
			q.mesh.queue_free(); eshots.erase(q)


func _tick_hazards(dt0: float) -> void:
	flame_cd -= dt0
	var p = player
	for h in hazards.duplicate():
		var keep := false; var dt: float = dt0 * powers.time_of(h.get("src"))
		var mat := h.mesh.material_override as StandardMaterial3D   # (null: a mark of the kit)
		if h.kind == "pool":
			h.life -= dt; h.tk -= dt
			if mat: mat.albedo_color.a = 0.6 * min(1.0, h.life / 0.5)
			if h.tk <= 0.0 and Vector2(p.x - h.x, p.z - h.z).length() < h.R and (p.jy < 0.25 or h.has("tall")):
				h.tk = 0.5
				if h.has("slow") and not powers.safe(): p.slow_t = maxf(p.slow_t, h.slow); p.slow0 = p.slow_t
				if h.dmg > 0.0: p.hurt_by(h.dmg, h.el, h.get("src"))
			keep = h.life > 0.0
		elif h.kind == "mine":
			h.life -= dt; h.arm = h.get("arm", 0.6) - dt
			if mat: mat.albedo_color.a = 0.35 + 0.3 * sin(time * 8.0)
			else: AttackFx.show_k(h.mesh, 0.35 + 0.3 * sin(time * 8.0))
			if h.arm <= 0.0 and Vector2(p.x - h.x, p.z - h.z).length() < 1.0:
				h.kind = "blast"; h.t = 0.35; h.t0 = 0.35; h.R = 1.6
				if mat: h.mesh.scale = Vector3(1.6, 1, 1.6)
				else: h.mesh.queue_free(); h.mesh = kit.mark("scorch", h.x, h.z, h.R, h.lk); kit.sound("mine_click", Vector3(h.x, 0.2, h.z))
				if is_instance_valid(h.src): h.src.mines = maxi(0, h.src.mines - 1)
			keep = h.life > 0.0 or h.kind == "blast"
		else:
			h.t -= dt
			var k = 1.0 - maxf(0.0, h.t) / h.t0
			var wfl := CombatFeel.num("warn_disc.flicker", 0.25)   # calmer than it was (combat_feel.json warn_disc)
			if mat == null: AttackFx.show_k(h.mesh, k)
			else: mat.albedo_color.a = (0.3 if h.kind == "beam" else CombatFeel.num("warn_disc.base", 0.12)) + CombatFeel.num("warn_disc.peak", 0.5) * k * (1.0 - wfl + wfl * sin(time * CombatFeel.num("warn_disc.hz", 22.0)))
			if h.has("gm"): h.gm.scale = Vector3(maxf(0.02, k), 1.0, maxf(0.02, k))   # the mark fills from the middle
			if h.t > 0.0:
				keep = true
			elif h.kind == "beam":
				var cx := cos(h.a); var cz := sin(h.a)
				var dx: float = p.x - h.x; var dz: float = p.z - h.z
				var al := dx * cx + dz * cz; var pp: float = abs(-dx * cz + dz * cx)
				if al > 0.0 and al < h.L and pp < 0.45 and not (feel and feel.dodged(h.get("src"))): p.hurt_by(h.dmg, h.el, h.get("src"))
				fx_line(Vector3(h.x, Player.EYE - 0.3, h.z), Vector3(h.x + cx * h.L, Player.EYE - 0.3, h.z + cz * h.L), Color(h.c))
			elif h.get("need", false) and (not is_instance_valid(h.src) or h.src.hp <= 0.0 or h.src.cancel_n != h.cn):
				pass   # the slam never came: its monster fell or was staggered first
			elif h.get("show", false): h.came = true   # a mark only: the blow itself does the hurting (strikes.gd)
			else:
				h.came = true
				if Vector2(p.x - h.x, p.z - h.z).length() < h.R + 0.2 and not (h.get("ground", false) and p.jy > 0.35):
					if not (feel and feel.dodged(h.get("src"))): p.hurt_by(h.dmg, h.el, h.get("src"))
				if h.has("mark"): kit.play("slam" if h.lk == "stone" else "blast", Vector3(h.x, 0.1, h.z), {"look": h.lk, "k": h.R * 0.7})
				else: fx_ring(Vector3(h.x, 0.06, h.z), h.R, Color(h.c))
				if h.has("slam"):
					shake(0.5)
					if feel: feel.play_at("hit_stone", Vector3(h.x, 0.5, h.z), -4.0, 0.6)
					_ring_out(h.src, int(h.slam), float(h.sv), Player.EYE - 0.35)
				if h.get("big", false): shake(0.25)
				var rocks: int = h.get("rocks", 0)
				if rocks > 0 and is_instance_valid(h.src):
					for i in rocks:
						var a := float(i) / rocks * TAU
						e_proj(h.src, Vector3(h.x, Player.EYE - 0.3, h.z), Vector3(cos(a) * 4.0, 0, sin(a) * 4.0), {"tx": "rock", "sz": 0.8, "dm": 0.7})
		if not keep:
			if h.has("mark"): kit.landed(h.mesh, h.kind == "blast" or h.has("came"))
			else: h.mesh.queue_free()
			hazards.erase(h)


func _tick_timers(dt: float) -> void:
	for t in timers.duplicate():
		t.t -= dt
		if t.t <= 0.0:
			timers.erase(t)
			t.f.call()


# ---------------------------------------------------------------- loot

func add_chest(x: float, z: float, tier: int) -> void:
	# our own chest models (scripts/prop_kit.gd): a plain iron-banded one, or a rich gilded one for better loot
	var pm := PropKit.make("chest_rich" if tier else "chest_wood")
	if pm != null:
		pm.position = Vector3(x, 0.0, z); pm.rotation.y = randf_range(-0.5, 0.5) + (PI if randf() < 0.5 else 0.0)
		pm.scale = Vector3.ONE * 0.9
		add_child(pm)
		pickups.append({"kind": "chest", "node": pm, "x": x, "z": z, "tier": tier, "ph": randf() * TAU})
		return
	var b := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(0.6, 0.4, 0.4)
	var m := StandardMaterial3D.new(); m.albedo_color = Color("#d8a83a") if tier else Color("#7a5230")
	m.metallic = 0.5 if tier else 0.0; m.roughness = 0.5
	b.mesh = bm; b.material_override = m; b.position = Vector3(x, 0.2, z)
	var lid := MeshInstance3D.new(); var lm := BoxMesh.new(); lm.size = Vector3(0.64, 0.08, 0.44)
	var m2 := StandardMaterial3D.new(); m2.albedo_color = Color("#3a2a1a"); lid.mesh = lm; lid.material_override = m2
	lid.position = Vector3(0, 0.22, 0); b.add_child(lid)
	add_child(b)
	pickups.append({"kind": "chest", "node": b, "x": x, "z": z, "tier": tier, "ph": randf() * TAU})


func add_dforge() -> void:
	for t in 12:
		if dun.rooms.size() < 4: return
		var r: Dictionary = dun.rooms[1 + randi() % (dun.rooms.size() - 1)]
		if r == dun.stairs: continue
		var x: float = r.cx + 0.5; var z: float = r.cz + 0.5
		if dun.is_wall(x, z): continue
		var n := Node3D.new(); n.position = Vector3(x, 0, z); add_child(n)
		var F: Array = []   # a stone hearth under its hood, burning, with an anvil and bars beside it (HomeKit)
		for B in [["forge", 0.0, -0.5, 1.2, 0.0], ["anvil", 0.95, 0.15, 1.2, 0.3], ["ingots", -1.15, -0.5, 1.0, 0.2]]:
			var A: Array = Interiors.data().items[B[0]].size
			F.append({"k": B[0], "size": Vector3(A[0], A[1], A[2]), "xf": Transform3D(Basis(Vector3.UP, B[4]).scaled(Vector3.ONE * float(B[3])), Vector3(B[1], -HomeKit.FLOOR * float(B[3]), B[2]))})
		Interiors.furniture(n, F)
		var gl := OmniLight3D.new(); gl.light_color = Color("#ffb060"); gl.light_energy = 2.2; gl.omni_range = 7.0; gl.position = Vector3(0, 1.3, 0); n.add_child(gl)
		Signs.board(n, "Ancient Dwarven Forge", Vector3(0, 2.2, -0.42), 0.0, Color("#ffb060"), 1.5, 0.3)   # its name on the hood
		pickups.append({"kind": "dforge", "node": n, "x": x, "z": z + 0.9, "ph": 0.0})
		say("Somewhere on this floor, a hammer rings. An Ancient Dwarven Forge still burns down here.", Color("#ffb060"))
		return


func add_vault(x: float, z: float, face := 0.0) -> void:
	# a great strongbox on a stone plinth (scripts/prop_kit.gd), its name on a plate on its crown
	var vm := PropKit.make("vault")
	var root := Node3D.new(); root.position = Vector3(x, 0.0, z); root.rotation.y = face
	vm.scale = Vector3.ONE * 0.72; root.add_child(vm)
	var sign := Label3D.new(); sign.text = "THE VAULT"; sign.modulate = Color("#1a1006"); sign.outline_modulate = sign.modulate; sign.outline_size = 5
	sign.font = UIFont.title()
	sign.font_size = 40; sign.pixel_size = 0.31 / sign.font.get_string_size(sign.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x   # as wide as the plate allows
	sign.position = Vector3(0, 1.47, 0.462) * 0.72; root.add_child(sign)   # the plate's face is at 0.455
	add_child(root)
	pickups.append({"kind": "vault", "node": root, "x": x, "z": z, "ph": 0.0})


func add_pickup(kind: String, x: float, z: float, data: Dictionary) -> void:
	var node: Node3D
	if kind == "item":
		node = Node3D.new()
		var it: Dictionary = data.it
		var c := Color(DB.RC[mini(it.rar, DB.RC.size() - 1)])
		var mi := MeshInstance3D.new()
		match it.cat:
			"atk":
				var bm := BoxMesh.new(); bm.size = Vector3(0.06, 0.55, 0.12); mi.mesh = bm
			"arm":
				var bm2 := BoxMesh.new(); bm2.size = Vector3(0.32, 0.34, 0.16); mi.mesh = bm2
			"trk":
				var tm := TorusMesh.new(); tm.inner_radius = 0.08; tm.outer_radius = 0.14; mi.mesh = tm; mi.rotation.x = PI / 2.0
			_:
				var gm := SphereMesh.new(); gm.radius = 0.09; gm.height = 0.18; gm.radial_segments = 4; gm.rings = 2; mi.mesh = gm
				c = Color(DB.IT.SHK[it.sk].c)
		mi.material_override = _mat(c)
		var pm := ItemArt.display_model(it)   # the art pack's model of it (Batch 5); else the old block
		if pm != null: pm.name = "PackDrop"; node.add_child(pm); mi.queue_free()
		else: node.add_child(mi)
		var lab := Label3D.new(); lab.font = UIFont.body(); lab.text = DB.full_name(it); lab.modulate = c; lab.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lab.pixel_size = 0.0025; lab.font_size = 22; lab.position = Vector3(0, 0.38, 0); lab.outline_size = 6
		lab.visibility_range_end = 5.0
		node.add_child(lab)
	elif kind == "heart" and _heart_scene() != null:   # our own model (tools/art_kit/scripts/heart_pickup.py), not a flat pixel sprite
		node = _heart_scene().instantiate()
		for gi in node.find_children("*", "GeometryInstance3D", true, false): (gi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	else: node = _flat_drop(kind)
	node.position = Vector3(x, 0.3 + Wild.gy(x, z), z)
	add_child(node)
	var p := {"kind": kind, "node": node, "x": x, "z": z, "ph": randf() * TAU}
	p.merge(data)
	pickups.append(p)


## a coin on the ground (or a heart, should its model be missing)
func _flat_drop(kind: String) -> Sprite3D:
	var s := Sprite3D.new()
	s.texture = Tex.coin() if kind == "coin" else Tex.heart()
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED; s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.pixel_size = 0.028 if kind == "coin" else 0.04; s.shaded = false
	var ci := ItemArt.coin_icon() if kind == "coin" else null   # the art pack's coins (Batch 5)
	if ci != null: s.texture = ci; s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS; s.pixel_size = 0.0022; s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	return s


static var _heart_ps: PackedScene = null
static var _heart_tried := false
static func _heart_scene() -> PackedScene:
	if not _heart_tried:
		_heart_tried = true
		var r = load("res://assets/models/props/heart_pickup.glb") if ResourceLoader.exists("res://assets/models/props/heart_pickup.glb") else null
		_heart_ps = r if r is PackedScene else null
	return _heart_ps


func _tick_pickups(dt: float) -> void:
	near_pick = null
	var best := 1.3
	for p in pickups.duplicate():
		var d := Vector2(p.x - player.x, p.z - player.z).length()
		match p.kind:
			"coin":
				if d < 1.6:   # coins fly to you
					var k: float = min(1.0, dt * 8.0)
					p.x += (player.x - p.x) * k; p.z += (player.z - p.z) * k
				p.node.position = Vector3(p.x, 0.18 + sin(time * 4.0 + p.ph) * 0.04 + Wild.gy(p.x, p.z), p.z)
				if d < 0.35:
					player.coins += p.v; Sfx.play("coin", -14.0); p.node.queue_free(); pickups.erase(p)
			"heart":
				p.node.position.y = 0.3 + sin(time * 3.0 + p.ph) * 0.06 + Wild.gy(p.x, p.z)
				if not (p.node is Sprite3D): p.node.rotation.y = time * 1.8 + p.ph   # the model turns slowly as it bobs
				if d < 0.5 and player.hp < player.max_hp:
					player.mend(player.max_hp * 0.2); Sfx.play("coin", -8.0, 0.6)
					p.node.queue_free(); pickups.erase(p)
			"item":
				p.node.rotation.y = time * 1.5
				p.node.position.y = 0.4 + sin(time * 2.0 + p.ph) * 0.06 + Wild.gy(p.x, p.z)
				if p.get("fresh", false):
					if d > 1.0: p.fresh = false
				elif d < 0.6:
					# walking over loot puts it in your pack (port of the loot pickup)
					if player.bag.size() >= player.BAGMAX:
						if not p.get("warned", false): p.warned = true; say("Your pack is full. Open it with {key:inv} and drop or store something.", Color("#ff9a7a"))
					else:
						var hk: int = player.hot.find(null) if p.it.get("cat", "") == "atk" else -1
						if hk >= 0: player.hot[hk] = p.it; player.sync_hands()
						else: player.bag.append(p.it)
						p.node.queue_free(); pickups.erase(p)
						got(DB.full_name(p.it), Color(DB.RC[mini(p.it.rar, DB.RC.size() - 1)]))
						Sfx.play("coin", -8.0, 1.3)
			"vault", "elevator", "dforge":
				if d < best + (0.5 if p.kind == "elevator" else 0.0): best = d; near_pick = p
			"chest", "ore":
				if d < best: best = d; near_pick = p


func interact() -> void:
	if in_town:
		var st = town.near_station()
		if st != null:
			if st.key != "gate" and not st.key.begins_with("door:") and not st.key.begins_with("gk:") and not st.key.begins_with("dv:") and not st.key.begins_with("sty:") and not st.key in ["exit", "person", "hbed", "hfire", "hgarden", "hchest", "hforge", "cart"] and talk_ui.intro(st.key, func(): _station_go(st)): return   # the first time: what they do
			_station_go(st)
			return
	_interact_rest()


## open a town station's page
func _station_go(st: Dictionary) -> void:
	if not _sty_skip and story.intercept(st, func(): _sty_skip = true; _station_go(st); _sty_skip = false): return   # a storyline is waiting with them
	if true:
		if true:
			if st.key == "gate":
				if not deep.gates_open(): say("The gates of Aldmoor stay shut. The King will open them once you have cleared Floor %d." % Deep.GATE, Color("#ffcf6a")); return
				enter_wild(); return
			if st.key.begins_with("door:"): town.go_inside(st.key.substr(5)); say("You go into " + ("your house" if st.key == "door:house" else st.n) + ".", Color("#e8dcc0")); return
			if st.key == "exit": town.go_out(); return
			if st.key.begins_with("gk:"): vast.use(st); return
			if st.key.begins_with("dv:"): div.use_town(st); return
			if st.key == "cart": exped.offer = exped.make_offer("Ilsabet"); stations.open("cart"); return
			if st.key == "person":
				talk_ui.open(st.talk); return
			if st.key == "hbed":
				var night0 := Aldmoor.late(self)
				say(Aldmoor.sleep(self), Color("#9fd8ff")); save_now()
				if night0: stations.open("dreamask")   # on deep nights, the Dreaming Lands (Part 37)
				return
			if st.key == "hfire": say(Aldmoor.warm(self), Color("#ffb070")); return
			if st.key == "hgarden": say(Aldmoor.harvest(self), Color("#9fe08a")); return
			if st.key == "hchest": inv_vault = true; inv.open(); return
			if st.key == "hforge": forge_ui.open(); return
			if st.key == "king": realm_ui.open("aldmoor"); return
			if st.key == "shrine":
				if Talk.st(self).get("wed") == "n:Lefisha" and not people.church().m: people.open_lounge(); return
				stations.open("church"); return
			if st.key == "guild": book.open("guild", true); return
			if st.key == "wshop": stations.open("wands"); return
			if st.key == "manvil": stations.open("wands"); stations.tab = "anvil"; return
			if st.key == "craft": forge_ui.open()   # the Forge; the old table is one click away
			elif st.key == "brandt": forge_ui.open(); forge_ui.page = "lessons"
			elif st.key in ["wsmith", "armorer"]: stations.open(st.key)
			elif st.key == "mtrade": craft.open("trade")
			else: stations.open(st.key)
			return


func _interact_rest() -> void:
	if in_wild and Vector2(player.x - wild.gate.x, player.z - wild.gate.y).length() < 2.4:
		enter_town(false, true); return
	if in_wild and transport.busy(): transport.g_key(); return
	if in_wild and transport.near_s != null: transport.use(transport.near_s); return
	if in_wild and gates.near_gate != null: gates.use(gates.near_gate); return
	if in_wild and mounts.near_w != null and not mounts.riding():
		mounts.mount(mounts.near_w, true); return
	if myth.near_station() != null: myth.leave_cave(); return
	if deep.near_station() != null: deep.lean(); return
	var spn = spec.near_station()
	if spn != null: spec.talk(spn.key); return
	if (in_wild or (in_cave and (cave.has("st") or cave.has("realm")))) and structs.near_station() != null:
		structs.use(structs.near_station()); return
	if in_wild and roads.near_station() != null:
		var rs0 = roads.near_station()
		stations.tshop = rs0.shop; stations.open("tshop" if rs0.key == "tshop" else "inn"); return
	if in_wild:
		var bs = base.near_station()
		if bs != null: base.use(bs); return
		if wyrm.anelse_near() != null: wyrm.pull(); return
		if king.lamp_near() != null: king.rub(); return
		var sn = story.near_station()
		if sn != null: story.talk(sn.key.substr(4)); return
		var on = orrin.near_station()
		if on != null: orrin.use(on); return
		if wyrm.tame_near() != null: wyrm.tame(); return
		var gs = vast.near_station()
		if gs != null: vast.talk(gs.gk); return
		var hs = places.near_station()
		if hs != null: places.use(hs); return
		var lad = shattered.near_ladder()
		if lad != null: shattered.climb(lad); return
		if yorn.use(): return
		var rs = realm_world.near_station()
		if rs != null:
			if rs.key == "ruler": realm_ui.open(rs.realm)
			elif rs.key == "guild": book.open("guild", true)
			elif rs.key == "craft": craft.open("craft")
			elif rs.key == "mtrade": craft.open("trade")
			return
	if extras.near_crack: extras.break_crack(); return
	if near_pick == null or not (near_pick in pickups) or not is_instance_valid(near_pick.node):
		near_pick = null; return
	if near_pick.kind == "elevator": elev_ui.open(); return
	if near_pick.kind == "dforge": forge_ui.open("deep"); return
	if near_pick.kind == "ore": gates.mine(near_pick); return
	var p = near_pick
	if p.kind == "chest":
		Sfx.play("chest")
		pickups.erase(p); PropKit.open_chest(p.node)   # the lid swings open, then the chest goes
		if p.has("ruin"): places.ruin_opened(p.ruin); quests.jr_page()
		if p.has("rst"): structs.chest_opened(p.rst)
		if p.has("gchest"): gates.open_chest(p); return   # a gate's chest: loot by rank, from the gate's seed
		var luck: float = player.st.get("luck", 0.0)
		add_pickup("item", p.x, p.z, {"it": DB.make_item(DB.roll_rar(luck, floor_n, p.tier * 2), floor_n)})
		if p.tier and randf() < 0.5: add_pickup("item", p.x + 0.4, p.z, {"it": DB.make_item(DB.roll_rar(luck, floor_n, 1), floor_n)})
		if floor_n > 5 and randf() < 0.25: add_pickup("item", p.x - 0.4, p.z, {"it": DB.make_gem(DB.roll_rar(luck, floor_n))})
		drop_coins((2.0 + floor_n) * (3 + p.tier * 4), p.x, p.z)
		craft.on_chest(p.tier)
		myth.on_chest(p.x, p.z)
		blades.on_chest(p.x, p.z)
		return
	if p.kind == "vault":
		inv_vault = true; inv.open()


## put an item on the floor in front of you (from the inventory)
func drop_on_floor(it: Dictionary) -> void:
	var f = -player.cam.global_transform.basis.z
	var at := Vector2(player.x + f.x * 0.8, player.z + f.z * 0.8)
	if dun.is_wall(at.x, at.y): at = Vector2(player.x, player.z)
	add_pickup("item", at.x, at.y, {"it": it, "fresh": true})


# ---------------------------------------------------------------- effects

func _fade_mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = c; m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func fx_ring(at: Vector3, R: float, c: Color) -> void:
	var t := TorusMesh.new(); t.inner_radius = 0.85; t.outer_radius = 1.0; t.rings = 24; t.ring_segments = 4
	var mi := MeshInstance3D.new(); mi.mesh = t; mi.material_override = _fade_mat(c)
	mi.position = at + Vector3(0, Wild.gy(at.x, at.z), 0); mi.scale = Vector3(R * 0.3, 0.05, R * 0.3); add_child(mi)
	fx.append({"node": mi, "t": 0.0, "T": 0.35, "kind": "ring", "R": R})


## a punch: a soft puff of dust where the knuckles land (on the foe e, at the height you look at; no foe: a faint one
## in the air ahead). side 1 = the right fist, -1 the left.
func fx_punch(a: float, R: float, side: float, e: Enemy = null) -> void:
	var A = player.aim_dir()
	var dir := Vector3(cos(a), 0, sin(a)); var rt := Vector3(-sin(a), 0, cos(a))
	var eye := Vector3(player.x, Player.EYE + player.jy - 0.15, player.z)
	var at := eye + Vector3(A.x, A.y, A.z) * minf(0.9, R * 0.6) + rt * side * 0.12
	if e != null:
		var d := Vector2(e.x - player.x, e.z - player.z).length()
		var y: float = eye.y + A.y / maxf(0.2, Vector2(A.x, A.z).length()) * d
		y = clampf(y, e.eye_y(time) - e.m.s * 0.35, e.eye_y(time) + e.m.s * 0.25)
		# back from the foe along your line of sight, so it shows on its chest and not down by its knees
		at = Vector3(e.x, y, e.z).lerp(eye, clampf(e.cr * 0.9 / maxf(0.01, d), 0.0, 0.6)) + rt * side * 0.06
	var mi := MonsterGear.glow("puff", Color("#efe4d2"))
	mi.position = at + Vector3(0, Wild.gy(at.x, at.z), 0)
	mi.set_meta("a", 0.0 if e != null else 0.55)   # how see-through it starts
	add_child(mi)
	fx.append({"node": mi, "t": 0.0, "T": 0.2, "kind": "punch"})


func fx_line(a: Vector3, b: Vector3, c: Color) -> void:
	a.y += Wild.gy(a.x, a.z); b.y += Wild.gy(b.x, b.z)
	var mi := MeshInstance3D.new(); mi.mesh = _strip(a, b); mi.material_override = _fade_mat(c)
	add_child(mi)
	fx.append({"node": mi, "t": 0.0, "T": 0.15, "kind": "fade"})


func _strip(a: Vector3, b: Vector3) -> ImmediateMesh:
	var im := ImmediateMesh.new()
	var side := (b - a).cross(Vector3.UP).normalized() * 0.04
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	im.surface_add_vertex(a - side); im.surface_add_vertex(a + side)
	im.surface_add_vertex(b - side); im.surface_add_vertex(b + side)
	im.surface_end()
	return im


## must: shown whatever the setting "Damage numbers" says (a warning that has no other sign)
func pop_num(at: Vector3, txt: String, c: Color, sz := 1.0, must := false) -> void:
	if not must and not Settings.val("dmgNums"): return
	# about the same size, drift and scatter on the screen near or far (it was tiny at 5 m, and flew off beside a close foe)
	var far := num_far(at)
	var nk := clampf(far / CombatFeel.num("numbers.ref", 3.5), 0.35, 2.0)
	var l := _num_label(txt, c); l.pixel_size = 0.0035 * clampf(far / CombatFeel.num("numbers.size_ref", 1.9), 0.75, 3.0); l.font_size = int(28.0 * sz)
	l.position = at + Vector3(randf_range(-0.15, 0.15) * nk, Wild.gy(at.x, at.z), randf_range(-0.15, 0.15) * nk); add_child(l)
	fx.append({"node": l, "t": 0.0, "T": 0.6, "kind": "num", "v": 0.8 * nk})


func _num_label(txt: String, c: Color) -> Label3D:
	var l := Label3D.new(); l.text = txt; l.modulate = c; l.outline_size = 10; l.font_size = 28
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED; l.fixed_size = false; l.no_depth_test = true
	if txt.to_lower() != txt.to_upper(): l.font = UIFont.body()   # words are in the game's own lettering
	return l


## how far the camera is from a spot (y without the ground's height)
func num_far(at: Vector3) -> float:
	var cam := get_viewport().get_camera_3d()
	return (cam.global_position if cam != null else player.cam.global_position).distance_to(at + Vector3(0, Wild.gy(at.x, at.z), 0))


func _tick_fx(dt: float) -> void:
	for f in fx.duplicate():
		f.t += dt
		var k: float = f.t / f.T
		if k >= 1.0:
			f.node.queue_free(); fx.erase(f); continue
		match f.kind:
			"ring":
				var s: float = f.R * (0.3 + 0.7 * k)
				f.node.scale = Vector3(s, 0.05, s)
				f.node.material_override.albedo_color.a = 1.0 - k
			"fade":
				f.node.material_override.albedo_color.a = 0.45 * (1.0 - k)
			"punch":
				f.node.scale = Vector3.ONE * (0.3 + 0.55 * k)
				f.node.transparency = lerpf(float(f.node.get_meta("a", 0.0)), 1.0, k)
			"num":
				f.node.position.y += dt * float(f.v)
				f.node.modulate.a = 1.0 - k * k


# ---------------------------------------------------------------- the weapon in your hand

## first-person hands holding the weapon (in the spirit of the JS hand.js): a sword, an axe or hammer, a spear,
## a bow or a staff with a glowing orb, chosen by the weapon's pattern, each with its own swing
const VM_FAM := {"slash": "sword", "dagger": "dagger", "whip": "sword", "boomerang": "axe", "hammer": "hammer", "spear": "spear", "shuriken": "dagger",
	"bow": "bow", "scatter": "bow", "bolt": "staff", "beam": "staff", "chain": "staff", "meteor": "staff", "nova": "staff", "aura": "staff",
	"orbit": "staff", "siphon": "staff", "flask": "staff", "fist": "fist"}
var vm_parts := {}
var vm_mat: StandardMaterial3D
var vm_glow: StandardMaterial3D
var vm_key := ""
var vm_test := {}   # tests only: fixed grip poses for pictures
var fp_moves: FPMoves = null   # your attack moves in first person (scripts/fp_moves.gd)
var fp_arms: FPArms = null   # your own arms in first person: the third-person body's, posed to the grips (scripts/fp_arms.gd)
var vm_fam := ""


func _vm_box(par: Node3D, s: Vector3, p: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = s; mi.mesh = bm; mi.material_override = m; mi.position = p
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; par.add_child(mi)
	return mi


## one of your own arms in first person: a tapered forearm running back out of view, a cuff, and a closed hand with
## knuckles and a thumb. `side` is 1 for the right arm, -1 for the left. The node's origin is the grip, as before.
## What it wears follows your body and your chest armour (_vm_dress).
func _vm_arm(par: Node3D, side: float) -> void:
	var part := func(mesh: Mesh, pos: Vector3, rot: Vector3, sc: Vector3, kind: String) -> void:
		var mi := MeshInstance3D.new(); mi.mesh = mesh; mi.position = pos; mi.rotation = rot; mi.scale = sc
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.set_meta("vm", kind); par.add_child(mi)
		if not vm_parts.has("arm"): vm_parts.arm = []
		vm_parts.arm.append(mi)
	var fore := CylinderMesh.new(); fore.top_radius = 0.056; fore.bottom_radius = 0.036; fore.height = 0.36; fore.radial_segments = 10; fore.rings = 1
	part.call(fore, Vector3(0.02 * side, -0.045, 0.24), Vector3(PI / 2.0, 0, 0), Vector3(1, 1, 0.9), "sleeve")
	var cuff := CylinderMesh.new(); cuff.top_radius = 0.043; cuff.bottom_radius = 0.046; cuff.height = 0.035; cuff.radial_segments = 10
	part.call(cuff, Vector3(0.012 * side, -0.03, 0.075), Vector3(PI / 2.0, 0, 0), Vector3(1, 1, 0.9), "cuff")
	# built at their real size (the skin is mapped in metres), with only a slight squash
	var ball := SphereMesh.new(); ball.radius = 0.044; ball.height = 0.082; ball.radial_segments = 12; ball.rings = 6
	part.call(ball, Vector3(0, -0.005, 0.012), Vector3.ZERO, Vector3(1.0, 1.0, 1.2), "skin")                          # the back of the hand
	var kn := CapsuleMesh.new(); kn.radius = 0.019; kn.height = 0.086; kn.radial_segments = 8; kn.rings = 3
	part.call(kn, Vector3(0, 0.008, -0.04), Vector3(0, 0, PI / 2.0), Vector3.ONE, "skin")                              # the curled fingers
	var th := CapsuleMesh.new(); th.radius = 0.013; th.height = 0.066; th.radial_segments = 8; th.rings = 3
	part.call(th, Vector3(-0.04 * side, 0.012, -0.012), Vector3(0.5, 0, 0.35 * side), Vector3.ONE, "skin")            # the thumb


## dress your first-person arms: your own skin, and the sleeve of whatever is on your chest (bare arms with nothing on)
var _vm_look := ""
func _vm_dress() -> void:
	if not vm_parts.has("arm"): return
	var L: Dictionary = player.gear_look() if player else {}
	# your real arms (the third-person body's) when they can be built; the drawn ones below are the fallback
	var real: bool = fp_arms != null and fp_arms.build(L)
	for mi in vm_parts.arm: mi.visible = not real
	if real: return
	var T: Array = L.get("torso", [])
	var key := "%s|%s|%s" % [L.get("skin", ""), T, Art.tier()]
	if key == _vm_look: return
	_vm_look = key
	var skin := Art.cloth("skin", Color(str(L.get("skin", "#c89a78"))).lerp(Color("#a89484"), 0.45))   # seen this close the full tint reads orange
	var surf: String = {"robe": "wool", "mail": "mail", "jerkin": "leather", "gambeson": "gamb", "cuirass": "plate"}.get(str(T[0]) if T.size() > 0 else "", "")
	var sleeve: Material = Art.cloth(surf, Color(str(T[1]))) if surf != "" and T.size() > 1 else skin
	var cuff: Material = Art.cloth("leather", Color("#3a2a1c")) if surf != "" else skin
	for mi in vm_parts.arm:
		match str(mi.get_meta("vm")):
			"skin": mi.material_override = skin
			"sleeve": mi.material_override = sleeve
			"cuff": mi.material_override = cuff; mi.visible = surf != ""


func _make_view_model() -> void:
	view_model = Node3D.new()
	player.cam.add_child(view_model)
	var wood: Material = Art.surface("wood", Color("#8a6a4a"), 0.5)
	vm_mat = StandardMaterial3D.new(); vm_mat.metallic = 0.7; vm_mat.roughness = 0.3
	vm_glow = StandardMaterial3D.new(); vm_glow.emission_enabled = true; vm_glow.emission_energy_multiplier = 0.7
	# the right hand and forearm, with every weapon it can hold (only one shows)
	var rh := Node3D.new(); rh.position = Vector3(0.34, -0.33, -0.6); view_model.add_child(rh); vm_parts.rh = rh
	_vm_arm(rh, 1.0)
	var W := {}
	var sword := Node3D.new(); rh.add_child(sword); W.sword = sword
	_vm_box(sword, Vector3(0.035, 0.14, 0.035), Vector3(0, 0.02, 0), wood)
	_vm_box(sword, Vector3(0.03, 0.03, 0.16), Vector3(0, 0.1, 0), wood)
	_vm_box(sword, Vector3(0.025, 0.46, 0.06), Vector3(0, 0.34, 0), vm_mat)
	var dagger := Node3D.new(); rh.add_child(dagger); W.dagger = dagger
	_vm_box(dagger, Vector3(0.03, 0.1, 0.03), Vector3(0, 0.0, 0), wood)
	_vm_box(dagger, Vector3(0.02, 0.22, 0.05), Vector3(0, 0.16, 0), vm_mat)
	var axe := Node3D.new(); rh.add_child(axe); W.axe = axe
	_vm_box(axe, Vector3(0.035, 0.5, 0.035), Vector3(0, 0.18, 0), wood)
	_vm_box(axe, Vector3(0.03, 0.16, 0.2), Vector3(0, 0.38, 0.08), vm_mat)
	var hammer := Node3D.new(); rh.add_child(hammer); W.hammer = hammer
	_vm_box(hammer, Vector3(0.04, 0.55, 0.04), Vector3(0, 0.2, 0), wood)
	_vm_box(hammer, Vector3(0.14, 0.14, 0.26), Vector3(0, 0.46, 0), vm_mat)
	var spear := Node3D.new(); rh.add_child(spear); W.spear = spear
	_vm_box(spear, Vector3(0.03, 0.03, 1.1), Vector3(0, 0.02, -0.3), wood)
	_vm_box(spear, Vector3(0.02, 0.06, 0.16), Vector3(0, 0.02, -0.92), vm_mat)
	var staff := Node3D.new(); rh.add_child(staff); W.staff = staff
	_vm_box(staff, Vector3(0.04, 0.62, 0.04), Vector3(0, 0.2, 0), wood)
	var orb := MeshInstance3D.new(); var sm := SphereMesh.new(); sm.radius = 0.045; sm.height = 0.09; orb.mesh = sm; orb.material_override = vm_glow
	orb.position = Vector3(0, 0.55, 0); orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; staff.add_child(orb); vm_parts.orb = orb
	vm_parts.W = W
	# the left hand: it holds the bow, and comes up to cast
	var lh := Node3D.new(); lh.position = Vector3(-0.34, -0.37, -0.6); view_model.add_child(lh); vm_parts.lh = lh
	_vm_arm(lh, -1.0)
	var bow := Node3D.new(); lh.add_child(bow); vm_parts.bow = bow
	for i in 5:
		var t := (i - 2) / 2.0
		_vm_box(bow, Vector3(0.03, 0.16, 0.03), Vector3(0, t * 0.15, -0.02 - (1.0 - t * t) * 0.06), vm_mat).rotation.x = t * 0.5
	_vm_box(bow, Vector3(0.006, 0.6, 0.006), Vector3(0, 0, 0.04), _mat(Color("#b8ae98")))
	var light := OmniLight3D.new(); light.light_energy = 0.0; light.omni_range = 2.5; light.position = Vector3(0.3, 0.2, -0.6); view_model.add_child(light); vm_parts.light = light
	# the arrow on the string: nocked in the string hand, lying over the bow hand, gone while it flies
	var arrow := Node3D.new(); arrow.visible = false; view_model.add_child(arrow); vm_parts.arrow = arrow
	var shaft := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 0.0045; cm.bottom_radius = 0.0045; cm.height = 1.0; cm.radial_segments = 6; cm.rings = 1
	shaft.mesh = cm; shaft.material_override = wood; shaft.rotation.x = PI / 2.0; shaft.position.z = -0.5
	shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; arrow.add_child(shaft); vm_parts.arrow_shaft = shaft
	var head := MeshInstance3D.new(); var hm := CylinderMesh.new(); hm.top_radius = 0.0; hm.bottom_radius = 0.011; hm.height = 0.05; hm.radial_segments = 4; hm.rings = 1
	head.mesh = hm; head.material_override = vm_mat; head.rotation.x = -PI / 2.0
	head.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; arrow.add_child(head); vm_parts.arrow_head = head
	var feather := StandardMaterial3D.new(); feather.albedo_color = Color("#6e5f4c"); feather.roughness = 1.0   # grey goose, small (they were big white squares)
	for i in 3:
		var fl := _vm_box(arrow, Vector3(0.0012, 0.011, 0.055), Vector3(0, 0, -0.06), feather)
		fl.rotation.z = i * TAU / 3.0; fl.position += fl.basis * Vector3(0, 0.0085, 0)
	fp_arms = FPArms.new(); fp_arms.name = "FPArms"; view_model.add_child(fp_arms)
	_vm_look = ""; _vm_dress()
	# the streaks your blades leave (scripts/blade_trail.gd): each hand's in first person, and one in the world for
	# third person
	for sd in ["R", "L"]:
		var tr := BladeTrail.new(); tr.name = "Trail" + sd; view_model.add_child(tr); vm_trail[sd] = tr
	tp_trail = BladeTrail.new(); tp_trail.name = "TPTrail"; tp_trail.top_level = true; tp_trail.smooth = true; add_child(tp_trail)


## the original's real weapon model (hand.js) in place of the block one, sized and placed like it
const VM_LEN := {"sword": 0.66, "dagger": 0.34, "axe": 0.6, "hammer": 0.64, "staff": 0.82, "spear": 1.3, "bow": 0.74}

## the weapon in your other hand (two weapons): its model in the left fist. It used to be missing: an empty fist
func _vm_left(w2) -> void:
	if vm_parts.has("left") and is_instance_valid(vm_parts.left): vm_parts.left.queue_free()
	vm_parts.erase("left")
	if not (w2 is Dictionary): return
	var holder := Node3D.new(); holder.name = "LeftWeapon"
	var n: Node3D = ItemArt.model(w2) if not (w2.get("art") is Array) else null
	var fam2: String = VM_FAM.get(str(w2.get("pat", "")), "sword")
	if n != null:
		for gi in n.find_children("*", "GeometryInstance3D", true, false): (gi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(n)
		var b := ItemArt.bounds(n)
		n.scale = Vector3.ONE * (ItemArt.view_length(str(n.get_meta("held", "any"))) / maxf(0.01, maxf(b.size.x, maxf(b.size.y, b.size.z))))
		n.position = Vector3(0, -0.01, 0)
	else:   # no model for it: a plain blade
		_vm_box(holder, Vector3(0.03, 0.12, 0.03), Vector3(0, 0.01, 0), Art.surface("wood", Color("#8a6a4a"), 0.5))
		_vm_box(holder, Vector3(0.022, 0.26 if fam2 == "dagger" else 0.42, 0.05), Vector3(0, 0.2 if fam2 == "dagger" else 0.28, 0), vm_mat)
	(vm_parts.lh as Node3D).add_child(holder)
	vm_parts.left = holder


## take a held model out of the hand at once: queued to be freed, it kept its name until the frame ended, and the new
## one (PackWeapon, PackShield) was renamed beside it
func _vm_drop(k: String) -> void:
	var n = vm_parts.get(k)
	if n is Node and is_instance_valid(n):
		if (n as Node).get_parent(): (n as Node).get_parent().remove_child(n)
		(n as Node).queue_free()
	vm_parts.erase(k)


func _vm_real(w: Dictionary, fam: String) -> void:
	vm_gun = fam == "bow" and (str(w.get("pat", "")) == "scatter" or ItemArt.is_gun(ItemArt.key_for(w)))
	_vm_drop("shield"); vm_parts.orb.visible = true
	_vm_left(player.weapons[1 - player.cur] if player.weapons.size() > 1 and fam != "fist" else null)
	if fam == "fist":   # bare hands: no weapon at all
		_vm_drop("real")
		for k in vm_parts.W: vm_parts.W[k].visible = false
		vm_parts.bow.visible = false
		return
	_vm_drop("real")
	for c in vm_parts.W.staff.get_children(): c.visible = true
	vm_parts.orb.position = Vector3(0, 0.55, 0)
	if w.get("art") is Array: return     # a crafted weapon keeps the shape you drew
	if ItemArt.view_model(self, w, fam):   # the art pack's model (Batch 5); else the original's below
		# a ring or a star (a chakram, a throwing star) is held by its rim, not worn round the fist
		if str(w.get("pat", "")) == "shuriken" and vm_parts.has("real") and (vm_parts.real as Node3D).get_child_count() > 0:
			var rb := ItemArt.bounds(vm_parts.real)
			if rb.size.x > rb.size.y * 0.7 and rb.size.y > rb.size.x * 0.7 and absf(rb.get_center().y) < rb.size.y * 0.25:
				((vm_parts.real as Node3D).get_child(0) as Node3D).position.y += rb.size.y * 0.5 - 0.02
		return
	var kind := Art.weapon_kind(w)
	var mesh := Art.weapon_mesh(w, kind)
	if mesh == null: return
	var D := Art.weapon_data(kind)
	var lo: Vector3 = D.lo; var hi: Vector3 = D.hi; var sz := hi - lo; var ctr := (lo + hi) / 2.0
	var mi := MeshInstance3D.new(); mi.mesh = mesh; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var holder := Node3D.new(); holder.add_child(mi)
	var long_y: bool = sz.y >= max(sz.x, sz.z) * 0.9
	var L: float = VM_LEN.get(fam, 0.6)
	var k: float = L / sz.y if long_y else 0.3 / max(sz.x, max(sz.y, sz.z))
	mi.scale = Vector3.ONE * k
	if fam == "bow" or not long_y:
		mi.position = -ctr * k + (Vector3.ZERO if fam == "bow" else Vector3(0, 0.12, 0))
	else:
		mi.position = Vector3(-ctr.x * k, -0.08 - lo.y * k, -ctr.z * k)
	if fam == "spear":
		holder.rotation.x = -PI / 2.0; holder.position = Vector3(0, 0.02, 0.35)
	var par: Node3D = vm_parts.lh if fam == "bow" else vm_parts.rh
	par.add_child(holder)
	vm_parts.real = holder
	# the block weapon steps aside
	if fam == "bow": vm_parts.bow.visible = false
	elif vm_parts.W.has(fam): vm_parts.W[fam].visible = false
	if fam == "staff":   # the orb sits on the real staff's head
		vm_parts.W.staff.visible = true
		for c in vm_parts.W.staff.get_children(): c.visible = c == vm_parts.orb
		vm_parts.orb.position = Vector3(0, -0.08 + L, 0)


## what the left hand is doing, for its guard and its shape: "shield", "blade" (a second weapon), "on" (on the shaft
## of a hammer or spear), "bow", "cast" (a staff's open hand), "" (bare)
var vm_left := ""
var vm_hold := {"R": Transform3D(), "L": Transform3D()}   # each hand against its grip node (FPArms.hold_of; third person reads it too)
var rein_k := 0.0       # 1 = your hands are on the reins (riding, no blow in progress)
var vm_reined := false
var vm_reins = null     # the straps from the bit to your hands (Harness; it goes with the horse)
var vm_gun := false   # the bow family's weapon is a gun or a crossbow (a scatter gun, a rifle): no nocked arrow, no string hand


func _update_view_model(dt: float) -> void:
	if Engine.get_process_frames() % 30 == 0: _vm_dress()   # your gear may have changed
	if player.weapons.is_empty(): return
	var w: Dictionary = player.weapons[player.cur]
	var fam: String = VM_FAM.get(w.pat, "sword")
	vm_fam = fam
	var w2 = player.weapons[1 - player.cur] if player.weapons.size() > 1 else null
	var sh = player.shield()
	var key: String = w.name + fam + "|" + (str(w2.name) if w2 is Dictionary else "") + "|" + (str(sh.get("name", "s")) if sh is Dictionary else "")
	if key != vm_key:
		vm_key = key
		var c := Color(DB.RC[w.rar]).lerp(w_color(w), 0.5)
		vm_mat.albedo_color = c
		vm_mat.emission_enabled = w.rar >= 3 or w.elems.size() > 0; vm_mat.emission = c; vm_mat.emission_energy_multiplier = 0.6
		vm_glow.albedo_color = w_color(w); vm_glow.emission = w_color(w)
		for k in vm_parts.W: vm_parts.W[k].visible = k == fam
		vm_parts.bow.visible = fam == "bow"
		vm_parts.light.light_color = w_color(w)
		_vm_real(w, fam)
		fp_arms.relayer()   # out of the light of the lamp you carry, like the hands: it bleached what they hold
	# your attacks: the family's stance plus the move playing (scripts/fp_moves.gd, data/fp_moves.json)
	if fp_moves == null: fp_moves = FPMoves.new(); fp_moves.g = self
	var bob := Vector3(sin(player.bobt * 0.5) * 0.01, abs(cos(player.bobt * 0.5)) * 0.012, 0)
	var rh: Node3D = vm_parts.rh; var lh: Node3D = vm_parts.lh
	# what the left hand has: a shield, a second weapon, a place on a long shaft, the bow, a spell, or nothing
	var HD: Dictionary = FPArms.D().get("holds", {}).get(fam, {})
	vm_left = "shield" if vm_parts.has("shield") else ("blade" if vm_parts.has("left") else ("bow" if fam == "bow" else ("cast" if fam == "staff" else ("on" if HD.has("L_on") else ""))))
	var st := FPMoves.stance(fam, vm_left if vm_left in ["shield", "blade", "on"] else "")
	var mv: Dictionary = fp_moves.tick(dt, str(w.pat), fam)
	var jo: Vector4 = feel.hands()   # a blow you took throws both hands back
	bob += Vector3(jo.x, jo.y, jo.z); st.rr += Vector3(jo.w, 0.0, -jo.x * 3.0); st.lr += Vector3(jo.w, 0.0, -jo.x * 3.0)
	vm_st = st; vm_bob = bob
	rh.position = st.rp + mv.rp + bob; rh.basis = FPMoves.grip_basis(st.rr + mv.rr, mv.rq)
	lh.position = st.lp + mv.lp + bob; lh.basis = FPMoves.grip_basis(st.lr + mv.lr, mv.lq)
	var punching: bool = player.lswing > 0.0 or (fp_moves.cur_l != "" and not fp_moves.l_swing) or (fp_moves.rec_l > 0.0 and vm_left == "")
	lh.visible = vm_left != "" or fam == "fist" or punching
	vm_parts.light.light_energy = 0.0
	if fam == "staff":
		var gl: float = clampf(float(mv.g), 0.0, 1.2)
		vm_parts.orb.scale = Vector3.ONE * (1.0 + gl * 0.6 + sin(time * 6.0) * 0.06)
		vm_parts.light.light_energy = 0.2 + gl * 0.8
	if not vm_test.is_empty():   # picture tests (tests/fpshots.gd) hold the grips still
		rh.position = vm_test.get("rp", rh.position); lh.position = vm_test.get("lp", lh.position)
		if vm_test.has("rr"): rh.basis = FPMoves.grip_basis(vm_test.rr, vm_test.get("rq", Quaternion.IDENTITY))
		if vm_test.has("lr"): lh.basis = FPMoves.grip_basis(vm_test.lr, vm_test.get("lq", Quaternion.IDENTITY))
		if vm_test.has("lv"): lh.visible = vm_test.lv
	# swimming: open hands sweep the water in a slow stroke (in time with your kicks) and the weapon is put away; they
	# used to stay in the fist guard
	var stroke: bool = player.swim and fp_moves.cur == "" and not punching and vm_test.is_empty()
	# a thrown weapon is out of your hand while the throw plays: it is the shot in the air
	var thrown: bool = str(w.pat) in ["spear", "boomerang", "shuriken"] and fp_moves.cur != "" and vm_test.is_empty()
	for pk in ["real", "shield", "left"]:
		if vm_parts.has(pk) and is_instance_valid(vm_parts[pk]): (vm_parts[pk] as Node3D).visible = not stroke and not (thrown and pk == "real")
	if stroke:
		var sa: float = player.bobt * 0.45
		var reach: float = 0.5 + 0.5 * sin(sa)   # 0 drawn in, 1 out in front
		for sd in [1.0, -1.0]:
			var hnd: Node3D = rh if sd > 0.0 else lh
			hnd.position = Vector3(sd * (0.06 + 0.18 * (1.0 - reach) + 0.06 * maxf(0.0, cos(sa))), -0.17 + 0.04 * cos(sa), -0.34 - 0.2 * reach)
			hnd.basis = Basis.from_euler(Vector3(-0.6, sd * (0.5 - 0.4 * reach), sd * 1.2))
		lh.visible = true
	# riding: both fists rest on the reins, low over the saddle, and the weapon is put away until you strike (they used
	# to stay up in the fighting guard)
	var on_reins: bool = mounts != null and mounts.riding() and fp_moves.cur == "" and fp_moves.rec <= 0.0 and not punching and not stroke and vm_test.is_empty()
	var RN: Dictionary = FPArms.D().get("reins", {})
	rein_k = move_toward(rein_k, 1.0 if on_reins else 0.0, dt / (float(RN.get("t", 0.3)) if on_reins else 0.08))
	if rein_k > 0.0:
		var tilt := Basis(Vector3.RIGHT, -clampf(player.pitch, -float(RN.get("tilt", 0.6)), float(RN.get("tilt", 0.6))))
		var rk := smoothstep(0.0, 1.0, rein_k)
		for sd in [1.0, -1.0]:
			var hnd: Node3D = rh if sd > 0.0 else lh
			var at := FPArms.vec_of(RN.get("pos"), Vector3(0.105, -0.33, -0.44)); var tr := FPArms.vec_of(RN.get("rot"), Vector3(-28, 14, 24))
			at.x *= sd; tr.y *= sd; tr.z *= sd
			var want := Transform3D(tilt * Basis.from_euler(tr * (PI / 180.0)), tilt * at + bob * 0.6)
			hnd.transform = Transform3D(hnd.basis.orthonormalized(), hnd.position).interpolate_with(want, rk)
		lh.visible = true
		if rein_k > 0.5:
			for pk in ["real", "shield", "left"]:
				if vm_parts.has(pk) and is_instance_valid(vm_parts[pk]): (vm_parts[pk] as Node3D).visible = false
			if vm_parts.W.has(fam): (vm_parts.W[fam] as Node3D).visible = false
			vm_parts.bow.visible = false
	elif vm_reined:
		vm_key = ""   # the weapon is back in your hand: show it again
	vm_reined = rein_k > 0.5
	if on_reins and vm_reined and (vm_reins == null or not is_instance_valid(vm_reins)): vm_reins = Harness.reins(mounts.ride.w.R.get("pk"), [lh, rh])
	if vm_reins != null and is_instance_valid(vm_reins): vm_reins.visible = vm_reined and not tp.on
	# drinking a potion: the flask comes up to your lips in the left hand and the weapon sinks (Player.drink_potion)
	var dk: float = player.drink_k()
	if dk > 0.0:
		rh.position.y -= 0.14 * dk
		lh.transform = Transform3D(lh.basis.orthonormalized(), lh.position).interpolate_with(Transform3D(Basis.from_euler(Vector3(-1.15, 0.35, 0.2)), Vector3(-0.05, -0.13, -0.3)), dk)
		lh.visible = true
		for pk in ["shield", "left"]: if vm_parts.has(pk) and is_instance_valid(vm_parts[pk]): (vm_parts[pk] as Node3D).visible = false
	if dk > 0.0 or vm_flask != null: _vm_flask(dk > 0.05)
	# a hammer's or spear's shaft carries the left hand: it sits on the weapon wherever the right hand takes it (it
	# used to float beside it), unless it is busy punching
	vm_hold.R = FPArms.hold_of(HD.get("R"))
	vm_hold.L = Transform3D()
	if stroke or rein_k > 0.0 or dk > 0.0: pass
	elif vm_left == "on" and not punching: lh.transform = rh.transform * FPArms.on_shaft(HD.get("L_on"), rh.transform, fp_arms.shoulder_vm("L") if fp_arms != null and fp_arms.ok else FPArms.vec("shoulder", Vector3(0, -0.34, 0.02)) + Vector3(-0.22, 0, 0))
	elif punching and vm_left in ["bow", "cast"]: lh.position = st.lp + mv.lp * 0.45 + bob   # a hand that holds something only shoves
	# how far each hand may turn on what it holds to spare the wrist (a round shaft: freely; a blade: a little)
	var WF: Dictionary = HD.get("wrist", {})
	for sd in ["R", "L"]:
		var wv = WF.get(sd)
		FPArms.wrist_free[sd] = Vector2(float(wv[0]), float(wv[1])) if wv is Array and wv.size() >= 2 else Vector2(FPArms.num("wrist_roll", 25.0), FPArms.num("wrist_slant", 26.0))
	if punching and vm_left == "": FPArms.wrist_free.L = Vector2(FPArms.num("wrist_roll", 25.0), FPArms.num("wrist_slant", 26.0))
	# the arrow: from the string hand over the bow hand, until it is loosed (then again once the hands are home)
	var arrow: Node3D = vm_parts.arrow
	var mt: float = float(vm_test.get("t", -1.0)) if not vm_test.is_empty() else (fp_moves.t_r if fp_moves.cur != "" else -1.0)
	arrow.visible = fam == "bow" and not vm_gun and not stroke and rein_k < 0.5 and (mt < 0.5 or mt >= 1.0) and fp_moves.rec <= 0.0
	if arrow.visible:
		var nock: Vector3 = rh.transform * FPArms.vec_of(FPArms.D().get("arrow_nock"), Vector3(0, 0.02, -0.02))
		var rest: Vector3 = lh.transform * FPArms.vec_of(FPArms.D().get("arrow_rest"), Vector3(0.03, 0.05, 0))
		var dir := rest - nock
		if dir.length() > 0.05:
			arrow.position = nock
			arrow.basis = Basis.looking_at(dir.normalized(), Vector3.UP)
			var al := maxf(FPArms.num("arrow_len", 0.72), dir.length() + 0.1)
			(vm_parts.arrow_shaft as Node3D).scale = Vector3(1, al, 1); (vm_parts.arrow_shaft as Node3D).position.z = -al / 2.0
			(vm_parts.arrow_head as Node3D).position.z = -al - 0.02
	if fp_arms != null and fp_arms.ok:   # your real arms reach for the grips
		fp_arms.curl.R = 0.65 if fam == "bow" else 1.0
		fp_arms.curl.L = 0.2 if fam == "staff" else 1.0
		# hand shapes: a bow's string hand hooks the string, a staff's left hand opens to cast, bare
		# fists are tight punch fists, a hand on a grip wraps it
		fp_arms.shape.R = "pinch" if fam == "bow" and not vm_gun else ("punch" if fam == "fist" else "fist")
		fp_arms.shape.L = "open" if vm_left == "cast" else ("punch" if vm_left == "" or punching else "fist")
		if stroke: fp_arms.shape.R = "open"; fp_arms.shape.L = "open"
		if dk > 0.0: fp_arms.shape.L = "fist"; fp_arms.curl.L = 1.0
		if rein_k > 0.5: fp_arms.shape.R = "fist"; fp_arms.shape.L = "fist"; fp_arms.curl.R = 1.0; fp_arms.curl.L = 1.0
		fp_arms.hold.R = vm_hold.R; fp_arms.hold.L = vm_hold.L
		if powers.looks: powers.looks.hands(fp_arms)
		fp_arms.pose(rh, lh, true, lh.visible, dt)


## the red flask in your left hand while you drink (the potion model's first bottle)
var vm_flask: MeshInstance3D = null
func _vm_flask(on: bool) -> void:
	if vm_flask == null:
		var ps = load("res://assets/models/items/misc/potions.glb")
		var n: Node = ps.instantiate() if ps is PackedScene else null
		var mi: MeshInstance3D = n.find_children("*", "MeshInstance3D", true, false)[0] if n != null else null
		vm_flask = MeshInstance3D.new()
		if mi != null:
			var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, mi.mesh.surface_get_arrays(0)); am.surface_set_material(0, mi.mesh.surface_get_material(0))
			vm_flask.mesh = am
		if n != null: n.free()
		vm_flask.position = Vector3(0.04, 0.02, 0.0)   # (that bottle stands 4 cm to the side in the model)
		vm_flask.layers = (vm_parts.lh as Node3D).find_children("*", "VisualInstance3D", true, false)[0].layers if not (vm_parts.lh as Node3D).find_children("*", "VisualInstance3D", true, false).is_empty() else 1
		(vm_parts.lh as Node3D).add_child(vm_flask)
	vm_flask.visible = on


## the blade streaks (scripts/blade_trail.gd; the owner, 21 Dec 2026). First person: while a melee move plays, the
## striking part of the weapon in each hand is placed where the move had it at several moments between the last frame
## and this one (FPMoves.right_at/left_at, corrected onto where the arm really put the grip this frame), so the
## ribbon follows the blade's true path however fast it moves. Third person: the weapon in your body's hand, once a
## frame, bent smooth. A trail ages with the swing (slowed in a hit-stop) and fades in a tenth of a second.
var vm_trail := {}             # "R"/"L" -> BladeTrail under the view model
var tp_trail: BladeTrail = null
var vm_st := {}                # this frame's stance and bob (the trail rebuilds poses between frames with them)
var vm_bob := Vector3.ZERO
var _blade_key := ""
var _blade := {}               # "R"/"L" -> [inner, outer]: the striking part in its grip's frame
var _tr := {"R": {"mv": "", "t": 0.0, "b": Vector3.ZERO}, "L": {"mv": "", "t": 0.0, "b": Vector3.ZERO}, "tp": {"b": Vector3.ZERO, "on": false}}


## the striking part of what a grip node holds, in that node's frame: [inner, outer] along its longest reach
## (data/combat_feel.json trail.from: where along it the streak starts)
func _blade_in(holder: Node3D) -> Array:
	if holder == null or not is_instance_valid(holder): return []
	var b: AABB = holder.transform * ItemArt.bounds(holder)
	var best := -1.0; var tip := Vector3.ZERO
	for ax in 3:
		for far in [b.position[ax], b.end[ax]]:
			if absf(far) > best:
				best = absf(far); tip = b.get_center(); tip[ax] = far
	if best < 0.15: return []
	var f := BladeTrail.num("from_hammer" if vm_fam == "hammer" else "from", 0.78)
	return [tip * f, tip]


func _trail_tick(dt: float) -> void:
	if vm_trail.is_empty() or player.weapons.is_empty(): return
	var vk: float = feel.vm_k() if feel else 1.0
	var w: Dictionary = player.weapons[player.cur]
	if vm_key + vm_left != _blade_key:   # the weapons changed: find their striking parts again
		_blade_key = vm_key + vm_left; _blade = {}
		var real: Node3D = vm_parts.get("real") if vm_parts.has("real") else null
		if real == null and vm_parts.W.has(vm_fam) and (vm_parts.W[vm_fam] as Node3D).visible: real = vm_parts.W[vm_fam]
		var bR := _blade_in(real)
		if not bR.is_empty(): _blade.R = bR
		var bL := _blade_in(vm_parts.get("left") if vm_parts.has("left") and vm_left == "blade" else null)   # a shield leaves no streak
		if not bL.is_empty(): _blade.L = bL
		var c := Color(BladeTrail.num("r", 0.86), BladeTrail.num("g", 0.84), BladeTrail.num("b", 0.8))
		if not (w.get("elems", []) as Array).is_empty(): c = c.lerp(w_color(w), BladeTrail.num("tint", 0.35))
		for sd in vm_trail: (vm_trail[sd] as BladeTrail).col = c
		tp_trail.col = c
	var melee: bool = Final.REACH.has(str(w.get("pat", ""))) and str(w.get("pat", "")) != "fist"
	var fm := fp_moves
	for sd in ["R", "L"]:
		var tr: BladeTrail = vm_trail[sd]
		var S: Dictionary = _tr[sd]
		var mvid: String = "" if fm == null else (fm.cur if sd == "R" else (fm.cur_l if fm.l_swing else ""))
		var t_now: float = 0.0 if fm == null else (fm.t_r if sd == "R" else fm.t_l)
		var go: bool = melee and _blade.has(sd) and mvid != "" and not tp.on and vm_st.has("rp")
		if go and mvid == str(S.mv) and t_now >= float(S.t):
			var node: Node3D = vm_parts.rh if sd == "R" else vm_parts.lh
			var C: Transform3D = node.transform * _pose_tf(sd, t_now).affine_inverse()   # where the arm really put the grip
			var n := clampi(ceili((t_now - float(S.t)) / BladeTrail.num("step", 0.006)), 1, 24)
			var B: Array = _blade[sd]
			var t0: float = float(S.t)
			for i in range(1, n + 1):
				var ts := lerpf(t0, t_now, float(i) / n)
				var T: Transform3D = C * _pose_tf(sd, ts)
				var a: Vector3 = T * (B[0] as Vector3); var b: Vector3 = T * (B[1] as Vector3)
				var v: float = (b - (S.b as Vector3)).length() / maxf(0.0001, dt / n)
				tr.push(a, b, BladeTrail.strength(v), dt * vk * (1.0 - float(i) / n))
				S.b = b
		elif go:   # a new blow: start from here
			var T0: Transform3D = (vm_parts.rh if sd == "R" else vm_parts.lh).transform
			S.b = T0 * (_blade[sd][1] as Vector3)
		S.mv = mvid if go else ""
		S.t = t_now
		tr.tick(dt * vk)
	# third person: the weapon in your body's hand
	var TS: Dictionary = _tr.tp
	var M = tp.moves if tp and tp.on else null
	var gR = M.grips.get("R") if M != null else null
	if M != null and melee and _blade.has("R") and gR is Node3D and is_instance_valid(gR) and str(M.mv) != "":
		var T: Transform3D = (gR as Node3D).global_transform
		var a: Vector3 = T * (_blade.R[0] as Vector3); var b: Vector3 = T * (_blade.R[1] as Vector3)
		var v: float = (b - (TS.b as Vector3)).length() / maxf(0.0001, dt) if TS.on else 0.0
		tp_trail.push(a, b, BladeTrail.strength(v))
		TS.b = b; TS.on = true
	else:
		TS.on = false
	tp_trail.tick(dt * vk)


## a grip's place in the view model at move time t, as _update_view_model would set it (stance, move, live layers, bob)
func _pose_tf(sd: String, t: float) -> Transform3D:
	var o: Dictionary = fp_moves.right_at(t) if sd == "R" else fp_moves.left_at(t)
	var L: Dictionary = fp_moves.live
	if sd == "R":
		return Transform3D(FPMoves.grip_basis(vm_st.rr + o.rr + L.get("rr", Vector3.ZERO), o.rq), vm_st.rp + o.rp + L.get("rp", Vector3.ZERO) + vm_bob)
	return Transform3D(FPMoves.grip_basis(vm_st.lr + o.lr + L.get("lr", Vector3.ZERO), o.lq), vm_st.lp + o.lp + L.get("lp", Vector3.ZERO) + vm_bob)


## who you could talk to right now (the nearest person within reach): {key, name, extra, x, z}
func talk_target():
	var L: Array = []
	if in_town:
		for s in town.stations:
			if Talk.KIND.has(s.key) and s.node != null: L.append({"x": s.x, "z": s.z, "key": "n:" + Talk.KIND[s.key], "name": Talk.KIND[s.key]})   # (the guild board is nobody)
			if s.key == "shrine": L.append({"x": s.x, "z": s.z, "key": "n:Lefisha", "name": "Lefisha"})
			if s.has("talk"): L.append({"x": s.x, "z": s.z, "key": s.talk.key, "name": s.talk.name, "extra": s.talk.extra})
			if s.key == "cart": L.append({"x": s.x, "z": s.z, "key": "n:Ilsabet Marrow", "name": "Ilsabet Marrow", "extra": {"job": "the royal cartographer", "g": "f", "who": {"sty": "scholarly", "like": ["star", "book", "travel"]}}})
		for f in people.list:
			if f.vis: L.append({"x": f.x, "z": f.z, "key": "folk:" + f.fid, "name": f.name, "extra": {"who": f.d.who, "g": f.d.g, "age": f.d.who.age, "job": f.d.who.job, "asleep": bool(f.get("asleep", false))}, "folk": f})
	elif in_wild:
		for s in realm_world.stations:
			var R: Array = Realms.REALMS.filter(func(r): return r.id == s.get("realm", ""))
			var rn: String = R[0].name if not R.is_empty() else "the realm"
			match s.key:
				"ruler": L.append({"x": s.x, "z": s.z, "key": "n:" + str(s.n), "name": str(s.n), "extra": {"job": "the ruler of " + rn, "who": {"sty": "courtly", "like": ["king", "war"], "noRom": true, "tr": {"proud": 0.8, "formal": 0.9}}}})
				"guild": L.append({"x": s.x, "z": s.z, "key": "guild:" + s.realm, "name": "the Guild Master of " + rn, "extra": {"job": "the Guild Master of " + rn}})
				"mtrade": L.append({"x": s.x, "z": s.z, "key": "mtrade:" + s.realm, "name": "the Material Trader of " + rn, "extra": {"job": "a material trader"}})
		L.append_array(yorn.talk_rows())
		for s in roads.stations:
			L.append({"x": s.x, "z": s.z, "key": "shop:" + s.shop.id, "name": ("the innkeeper of " + s.n) if s.key == "inn" else ("the " + s.n), "extra": {"job": "the innkeeper at " + s.n if s.key == "inn" else "a shopkeeper, the " + s.n}})
		for sp in transport.spots:
			if sp.kind == "post": L.append({"x": sp.x, "z": sp.z, "key": "post:" + sp.o.id, "name": "the coachmaster of " + sp.o.n, "extra": {"job": "the coachmaster at the %s coach post" % sp.o.n, "g": "m"}})
	L.append_array(Interiors.talkers(self))   # people at home in a walk-in house
	var best = null; var bd := 2.8
	for o in L:
		var d := Vector2(o.x - player.x, o.z - player.z).length()
		if d < bd: bd = d; best = o
	return best


func low_clear() -> void:
	if not low.is_empty() and is_instance_valid(low.node): low.node.queue_free()
	if not low.is_empty(): Interiors.drop("low")
	low = {}


func talk_open() -> void:
	var t = talk_target()
	if t == null: return
	if t.has("folk"): t.folk.hold = true   # they stop to talk
	Talk.woke = str(t.key) if bool((t.get("extra", {}) as Dictionary).get("asleep", false)) else ""
	talk_ui.open(t)
