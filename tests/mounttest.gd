extends Node
## mounts, stables, taming, riding (speed, bond, flight, healing, breath, pack hunting), pets and third person.
## Run: -- --mounttest
var g
var fails := 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1


func frames(n: int) -> void:
	for i in n: await get_tree().process_frame


## somewhere with 14 tiles of open, dry ground ahead (yaw 0 = toward -z) and 6 behind (room for the third-person camera at DIST_RIDE)
func open_spot(p) -> bool:
	for r in range(0, 120, 3):
		for a in 16:
			var x: float = p.x + cos(a / 16.0 * TAU) * r; var z: float = p.z + sin(a / 16.0 * TAU) * r
			var ok := true
			for t in range(-6, 15):
				if g.wild.collide(x, z - t, 1.0): ok = false; break   # (circles, not points: a house's wall is thinner than a metre)
				for dx in [-1.0, 0.0, 1.0]:
					if g.wild.in_water(x + dx, z - t): ok = false; break
				if not ok: break
			if ok:
				p.x = x; p.z = z; p.yaw = 0.0; p.pitch = 0.0; return true
	return false


## run forward for n frames; hands back the speed (metres per second of game time, so a slow frame under load
## counts the same for walking and riding)
func run_fwd(p, n: int) -> float:
	var z0: float = p.z; var t0: float = g.time
	p.pad_move = Vector2(1, 0)
	await frames(n)
	p.pad_move = Vector2.ZERO
	return (z0 - p.z) / maxf(0.001, g.time - t0)


func _ready() -> void:
	g = get_parent()
	await get_tree().process_frame
	Saves.delete_slot(5)
	g.new_game(5)
	await frames(2)
	var p = g.player
	var M: Mounts = g.mounts
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	# old saves: no creatures yet
	g.prog.erase("rhc")
	var C := M.rhc()
	check(C.horse.is_empty() and C.beast.is_empty() and C.act == null, "an old save loads with empty stables")
	check(Mounts.SP.size() == 16 and Mounts.rar("dragon") == 7 and Mounts.rar("horse") == 0, "15 kinds of creature, from common horses to rare dragons, and Duskmane")
	# the stables
	p.coins = 100000
	check(M.build_stable("beast") == "Build the Horse Stable first.", "the Beast Stable needs the Horse Stable first")
	check(M.build_stable("horse").begins_with("The Horse Stable") and p.coins == 97000, "the Stablemaster builds a Horse Stable (3000 coins: a beginner keeps enough for potions)")
	var st_ok := false
	for s in g.town.stations: if s.key == "stable": st_ok = true
	check(st_ok, "the Stablemaster stands in Aldmoor")
	# out in the world: a horse to tame
	g.enter_wild(); await frames(4)
	p.x -= 40.0   # well off the West Gate: a ride that strays through it is back in town, and the wild's foes are gone
	check(open_spot(p), "found open ground")
	await frames(2)
	var w: Dictionary = M.spawn_near("horse", 1.6)
	await frames(2)
	check(M.near_w == w, "walking up to a wild horse: [G] to leap on")
	g.interact()
	check(M.riding() and M.taming(), "G leaps on, and the taming starts")
	var h0: float = p.hp
	# keep the balance
	for i in 600:
		if not M.taming(): break
		M.ride.b = 0.0; M.ride.v = 0.0
		await frames(1)
	check(M.riding() and not M.taming() and C.horse.size() == 1 and C.act == C.horse[0].id, "keeping your balance tames it: it goes to the Horse Stable and becomes your mount")
	check(w.mine, "it's yours now")
	# a throw: lose the balance on another one
	M.dismount(true)
	await frames(2)
	check(not M.riding(), "V gets you down; your own mount trots home")
	var w2: Dictionary = M.spawn_near("horse", 1.6)
	await frames(2)
	M.mount(w2, true)
	M.ride.b = 1.2
	await frames(2)
	check(not M.riding() and p.hp < h0 and w2.flee > 0.0, "lose the balance and it throws you off (it hurts) and runs")
	# riding is faster
	check(open_spot(p), "open ground again")
	p.hp = p.max_hp
	await frames(2)
	var walk: float = await run_fwd(p, 30)
	check(open_spot(p), "open ground for the ride")
	M.call_mount()
	check(M.riding() and M.ride.w.mine and not M.taming(), "V calls your mount and you ride it")
	await frames(2)
	var rd: float = await run_fwd(p, 30)
	check(rd > walk * 1.3, "riding covers more ground (%.1f vs %.1f m/s walking)" % [rd, walk])
	var b0: float = float(C.horse[0].get("bond", 0.0))
	check(b0 > 0.0, "riding grows your bond (%.5f)" % b0)
	C.horse[0].bond = 1.0
	var s1: float = M.spd()
	C.horse[0].bond = 0.0
	# a playful horse runs another 5% once your bond is past half (its temperament comes from its random id)
	var tmp: String = str(Breed.genes(M.ride.c).tmp)
	var want: float = 1.12 * (1.05 if tmp == "playful" else 1.0)
	check(absf(s1 / M.spd() - want) < 0.01, "a full bond: 12%% faster (%s: x%.3f, want x%.3f)" % [tmp, s1 / M.spd(), want])
	var gn: Dictionary = Breed.genes(M.ride.c)
	C.horse[0].bond = 1.0
	gn.tmp = "playful"; var sp_p: float = M.spd()
	gn.tmp = "calm"; var sp_c: float = M.spd()
	gn.tmp = tmp; C.horse[0].bond = 0.0
	check(absf(sp_p / sp_c - 1.05) < 0.005, "a playful mount with a strong bond: 5% more")
	var cam_y: float = p.position.y
	M.dismount(true); await frames(2)
	check(p.position.y < cam_y - 0.2, "you sit higher in the saddle")
	# rare creatures: build the Beast Stable, keep a pegasus, a unicorn, a dragon
	check(M.build_stable("beast").begins_with("The Beast Stable"), "the Beast Stable (15000 coins)")
	for k in ["pegasus", "unicorn", "dragon", "wolf"]: C.beast.append(Mounts.roll(k))
	# flight
	C.act = C.beast[0].id
	check(open_spot(p), "open ground to fly")
	M.call_mount(); await frames(2)
	check(M.flyer() and M.ride.c.sp == "pegasus", "riding a pegasus")
	p.jy = 5.0; p.vy = 0.0; M.force_up = true
	var wg0: float = M.wing
	await frames(20)
	check(p.vy > 2.0 and M.wing < wg0, "holding Space climbs, on wing endurance (vy %.1f, wings %.1f s)" % [p.vy, M.wing])
	M.force_up = false
	await frames(90)
	check(p.vy < -1.0 and p.jy > 0.0, "let go and you glide down (vy %.1f)" % p.vy)
	check(p.mv.S().m.fly.x > 0.0 or p.mv.L("fly") > 0, "flying grows the Flying mastery")
	var wm0: float = M.wing_max()
	p.mv.S().m.fly.l = int(p.mv.S().m.fly.l) + 2
	check(M.wing_max() > wm0, "wing endurance grows with Flying")
	p.mv.S().m.fly.l = int(p.mv.S().m.fly.l) - 2
	p.jy = 0.0; p.vy = 0.0
	M.dismount(true); await frames(2)
	# the healing horn
	C.act = C.beast[1].id
	M.call_mount(); await frames(1)
	p.hp = p.max_hp * 0.5; p.burn = 2.0
	await frames(20)
	check(p.hp > p.max_hp * 0.5 and p.burn == 0.0, "a unicorn heals you and cures burning")
	M.dismount(true); await frames(2)
	# dragon breath. From here a live foe (and the wild's own) stays near you for seconds and can kill a fresh
	# character, which sends you home and clears the ride; nothing below is about your health, so you can't be hurt
	g.myth.set_creative(true)
	C.act = C.beast[2].id
	M.call_mount(); await frames(1)
	var m: Dictionary = DB.MONS.filter(func(x): return not x.get("boss", false))[0]
	var foe = g.spawn(m, p.x - sin(p.yaw) * 3.0, p.z - cos(p.yaw) * 3.0)
	g.strikes.ask(foe)   # (its own table lays its health factor on the first time it is asked)
	foe.dormant = false; foe.hp = 5000.0; foe.max_hp = 5000.0
	var fh: float = foe.hp
	p.swing = 0.5; M.ride.br = 0.0
	await frames(2)
	check(foe.hp < fh and foe.burn > 0.0, "every attack breathes fire on foes in front of you")
	# a real swing leaves swing at exactly 0.25 (Player.try_fire) when the ride ticks: that must breathe too
	foe.x = p.x - sin(p.yaw) * 3.0; foe.z = p.z - cos(p.yaw) * 3.0; foe.hp = 5000.0; foe.dormant = false
	fh = foe.hp
	p.swing = 0.25; M.ride.br = 0.0
	M._ride_tick(1.0 / 60.0)
	check(foe.hp < fh and M.ride.br > 0.0, "a real swing (swing just set to 0.25) breathes fire too")
	M.dismount(true); await frames(2)
	C.act = C.beast[3].id
	M.call_mount(); await frames(1)
	check(absf(M.dmg_mul() - 1.15) < 0.001, "a Frost Wolf: +15% damage while riding")
	M.dismount(true); await frames(2)
	# pets
	var pr0: int = g.pets.price()
	var cbefore: int = p.coins
	check(g.pets.buy("wisp").begins_with("A Wisp") and p.coins == cbefore - pr0, "adopting a Wisp (%d coins)" % pr0)
	await frames(3)
	check(g.pets.node != null and g.pets.node.visible, "it floats at your shoulder")
	foe.x = p.x + 2.0; foe.z = p.z; foe.hp = 5000.0
	var fh2: float = foe.hp
	await frames(90)
	check(foe.hp < fh2, "it zaps foes in range (%.0f damage)" % (fh2 - foe.hp))
	g.enemies.erase(foe); foe.queue_free()
	for i in 8: g.pets.on_kill()
	check(int(g.prog.pet.lvl) == 2, "kills level it up")
	check(g.pets.buy("wolf").begins_with("A Wolf") and g.pets.pet().kind == "wolf" and int(g.pets.pet().lvl) == 1, "swap to a Wolf")
	await frames(3)
	check(g.pets.kind == "wolf" and not g.pets.R.is_empty(), "the wolf trots beside you")
	# third person: back on open ground (the fights above move you about; a wall or tree behind you pulls the camera in)
	check(open_spot(p), "open ground for the camera")
	await frames(2)
	var was: bool = g.tp.on
	if g.tp.on: g.tp.toggle()
	g.tp.toggle()
	await frames(3)
	check(g.tp.on and g.tp.body != null and g.tp.body.visible and p.cam.position.z > 0.5, "F3: the camera goes behind you and you see yourself")
	C.act = C.horse[0].id
	M.call_mount(); await frames(3)
	check(g.tp.body.sit and p.cam.position.z > 3.0, "riding in third person: you sit in the saddle, the camera pulls back")
	M.dismount(true)
	g.tp.toggle()
	await frames(2)
	check(not g.tp.on and p.cam.position == Vector3.ZERO and not g.tp.body.visible, "F3 again: first person")
	if was: g.tp.toggle()
	# a house's wall behind you or beside you: neither V nor getting down puts you in it or on its far side
	check(open_spot(p), "open ground for a wall")
	var x0: float = p.x; var z0: float = p.z
	var walls: Dictionary = Interiors.wild
	for d in [0.6, 1.5]:
		p.x = x0; p.z = z0; p.yaw = 0.0
		var own: Dictionary = walls.duplicate(true)
		Interiors.add_box(own, Wild.WSIZE, Interiors.box_of(Vector2(x0, z0 + d), 3.0, 0.15))
		Interiors.add_box(own, Wild.WSIZE, Interiors.box_of(Vector2(x0 + d * 0.8, z0), 0.15, 3.0))
		Interiors.wild = own
		M.call_mount()
		check(M.riding() and p.z < z0 + d and not g.wild.collide(p.x, p.z, p.RADIUS), "a wall %.1f m behind you: your mount comes to your side of it" % d)
		p.x = x0; p.z = z0
		M.dismount(true)
		check(p.x < x0 + d * 0.8 and not g.wild.collide(p.x, p.z, p.RADIUS), "a wall %.1f m beside you: you get down on your side of it" % (d * 0.8))
	p.x = x0; p.z = z0; p.yaw = 0.0
	var far: Dictionary = M.spawn_near("horse", 1.6)
	Interiors.wild = walls.duplicate(true)
	Interiors.add_box(Interiors.wild, Wild.WSIZE, Interiors.box_of(Vector2(x0, z0 - 0.8), 3.0, 0.15))
	await frames(1)
	check(M.near_w != far, "a wild horse on the far side of a wall: no leaping onto it")
	Interiors.wild = walls
	await frames(1)
	check(M.near_w == far, "without the wall you can")
	M._remove(far)
	# the stable page and its buttons
	g.stations.open("stable"); g.stations.tab = "beast"
	await frames(2)
	var n0: int = C.beast.size()
	g.stations.act("ract", "beast:1")
	check(C.act == C.beast[1].id, "the stable page: choose which one you ride")
	g.stations.act("rrel", "beast:0")
	check(C.beast.size() == n0, "Release asks twice")
	g.stations.act("rrel", "beast:0")
	check(C.beast.size() == n0 - 1, "and then sets it free")
	g.stations.tab = "pets"; await frames(2)
	g.stations.tab = "horse"; await frames(2)
	g.stations.close()
	# leaving the wild
	M.call_mount(); await frames(1)
	g.enter_town(false, true); await frames(3)
	check(not M.riding() and M.list.is_empty(), "back in Aldmoor: no creatures and no riding")
	M.call_mount()
	check(not M.riding(), "you can't call a mount in town")
	# it all saves
	g.save_now()
	var prg := Saves.load_prog(5)
	check(prg.get("rhc", {}).get("horse", []).size() == 1 and prg.rhc.stab.get("beast", false) and prg.get("pet", {}).get("kind", "") == "wolf", "stables, creatures and your pet save")
	Saves.delete_slot(5)
	print("MOUNTTEST ", "OK" if fails == 0 else "FAILED", " (%d failed)" % fails)
	get_tree().quit()
