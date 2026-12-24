# The Yornlands: two crowns and a war that never ends

**Goal:** the ten warlords become two kingdoms, Varrowmark and Saelith, that fight over ten strongholds for ever; you can
swear to one, help it, or hunt what climbs out of the cocoons.

**Spec:** `docs/Update_Spec.md` section 4, "The Yornlands" (the owner's own text; "Build the kingdoms", 23 Dec 2026). This
file says what was decided where that text left something open (part 1), how it is built (part 2) and who builds what (part 3).

**Architecture:** the war is numbers in one saved Dictionary, `prog.yorn`, changed only by `YornWar` (one step a minute of
real time, wherever you are). `Yornlands` (`g.yorn`) shows that war near you through four modules, each a node with its own
script, test and block of numbers in `data/yornlands.json`: strongholds, troops, beasts, court. `Shattered` keeps the land
itself: chasms, ladders, native beasts, Leviathans.

**Stack:** Godot 4.5.1, GDScript, data in JSON.

## Rules for every part

- Security: no code from data, no running of commands, no free change of game data. Talk (typed words) never swears, pays,
  or gives a task: only buttons do.
- No AI model, no internet. Original art only.
- Old saves load. Ids and save keys keep their names (`shattered`, `gemheart`, camp ids, `prog.camps`, `prog.prep`,
  `prog.prtask`, `life.prtier`): read, never deleted or renamed. The camps' rows (id, name, c, x, z) are hashed by
  layouttest: never change them; a new name goes into a field of its own.
- Every number is TUNE in `data/yornlands.json`, in the block of its module.
- Anelse Blades: never "Shardblades"; none before floor 10 of the Depths (`Blades.too_early()`).
- Every building you can walk up to has a door that opens and an inside. No floating text: signs.
- Every fight keeps the owner's rules for monsters (CLAUDE.md, "Monsters with real attacks"): no hurt without a wind-up you can
  see, none through walls, one or two strike at once, a big blow is dodged by a well-timed roll.
- Texts in the game's own words: dry, short, concrete. No em dashes, no words that explain the joke.

## Look out for (each has a test in the part that owns it)

1. A save made on ground that is a wall now, or down in a chasm that has been filled, puts you on open ground (city).
2. You leave in the middle of a fight (death, ladder, fast travel, quit): no soldiers, boss bar or blocked travel stay behind,
   and the Great Beast is as hurt as you left it when you come back (beasts, troops).
3. A stronghold changes hands while you stand in it or talk to its captain: nothing breaks, the old captain is gone (holds, court).
4. The clock was set back, or you come back after a month: at most 240 steps, and one line of news, not a flood (war, director).
5. One huge hit on Duskmane at 13 % health still tames, never kills (beasts).
6. Your own crown turns on you (standing -25 while sworn): the oath ends by itself, and you can swear again later (court).

---

## 1. Decided here

- **The ten houses** are history, not gone: four knelt to the Queen, six to the High King (who each knelt to = whose capital is
  nearer). Older saves: your best standing with a house becomes standing with its crown, and somebody tells you once.
- **The Chasmborn** stay down in the chasms, in the Rift-Eye and the Void stories. On the plateaus only native beasts spawn
  and raid.
- **A stronghold** is one of the ten old camps. An outpost keeps its ground, tents and pavilion whoever holds it; the cloth,
  banners, sign and people are the owner's. Empty: tents down to heaps, a cold fire, no people.
- **The capitals** are walled cities of about 80 m on ground widened for them. They never fall; no band or beast raid goes there.
  They are settlements for the rest of the game (no monsters spawn near), except for soldiers of a crown you are an enemy of.
- **Soldiers** of a crown you are not at war with can't be hurt by you and don't pay you. Those of a crown at -25 or below are
  real opponents: killing one costs 2 standing and its stronghold 10 garrison.
- **You can take an outpost:** sworn to one crown, stand in the middle of the other's outpost with no defenders left, and it is
  your crown's (+5 standing). The spec's own rule for war bands, applied to you.
- **Soldiers alone never finish a Great Beast.** They wear it down to 60 %; the rest is yours.
- **A Great Beast that would be more than 6.25 m wide** can't cross the land's natural bridges, so all six are 6.0 for walls and
  blows and drawn at the spec's size.
- **Its health** is the spec's ratio between the six; the middle one has 1.6 times what the lord of a floor as deep as the land's
  level has (`DB.boss_hp`), and never less than 120 of your strongest blows (`Wyrm.boss_floor`).
- **It keeps its wounds** while it is loose: the share of its health is saved. Left alone it heals 2 % a war step.
- **Tasks**: one at a time, from the ruler; walking away from it is free.
- **Gifts for standing**, in place of the warlords' (one each per crown): 40, 500 coins; 70, a suit of Wardplate. At 50 with the
  crown you are sworn to, two of its soldiers walk with you on the plateaus.
- **Feather Blades**: the twelve named blades keep their names, stories and numbers from 23 Dec (the owner: "Keep it as it is").
  The Great Beasts drop them at 4 %.
- **The Last Light** stays in Anelse's hands (the owner's blades plot); the spec's rule "only once every Great Beast has been
  slain or tamed" is kept as news and an achievement instead.

## 2. How it is built

| File | Class | What |
|---|---|---|
| `scripts/yorn/yorn_war.gd` | YornWar | the war as numbers; the only code that changes `prog.yorn` |
| `scripts/yorn/yornlands.gd` | Yornlands, `g.yorn` | the director: clock, news, stations, prompts, map, finds (merchant, rumour) |
| `scripts/yorn/yorn_holds.gd` | YornHolds, `g.yorn.holds` | strongholds near you, outposts' looks |
| `scripts/yorn/yorn_city.gd` | YornCity (static) | Varrowhold and Lanmere Court: ground, buildings, spots |
| `scripts/yorn/yorn_troops.gd` | YornTroops, `g.yorn.troops` | soldiers, war bands, hunters, your two |
| `scripts/yorn/yorn_beasts.gd` | YornBeasts, `g.yorn.beasts` | cocoons, Great Beasts, taming, drops |
| `scripts/yorn/yorn_court.gd` | YornCourt, `g.yorn.court` | rulers, nobles, captains, their page, tasks |
| `scripts/shattered.gd` | Shattered, `g.shattered` | the land: ladders, chasm floor, native beasts and their raids, Leviathans; tents and pavilions |
| `data/yornlands.json` | | every number and line of news; blocks `near` (director, holds), `city`, `troops`, `fight` (the beasts as monsters), `loot` (what cocoons and beasts leave), `court`, `finds` |

A **side** is `"varrowmark"`, `"saelith"` or `""`. A **stronghold** is its camp id (`"vos"`). Places are Vector2(x, z).

### Contracts (names and types are fixed; the bodies are the owner's of that file)

```gdscript
# Yornlands
var stations: Array   # {own: Object, key, n, x, z, camp, node, ask: String, go: Callable, r: 2.4, talk: {key, name, extra}}
                      # whoever offers something to use puts a row here and takes it out again (drop(own)); a walker moves its x, z
var in_land: bool     # you're on the plateaus (not down in the chasms, not in a cave)
func war() -> Dictionary                    # the war (YornWar.of)
func drop(own: Object, camp := "") -> void  # a module's stations go
func on_kill(e: Enemy) -> void              # Game.kill: anything that dies, anywhere (your own part looks at its meta)
func yields(e: Enemy) -> bool               # Game.kill: this one does not die (Duskmane)
func me() -> String                         # your name for the news

# YornHolds
var built: Dictionary                       # id -> {"n": Node3D at (x+.5, 0, z+.5), "own": side, "look": "clean"|"worn"|"empty"}
func seats(id) -> Dictionary                # {"captain": Vector3} or {"ruler": Vector3, "nobles": [3 x Vector3], "captain": Vector3}; Vector3(x, yaw, z), local.
                                            # A capital also carries "throne": how high the ruler's seat is, in metres (missing or 0 = the ruler stands there)
func guards(id) -> Array[Vector2]           # where its soldiers stand, in the world: 6, a capital 10
func gates(id) -> Array[Vector2]            # just outside each opening, in the world
func radius(id) -> float                    # 25, a capital 46
static func banner(par: Node3D, k: String, at: Vector3, yaw: float, h := 2.4, worn := false) -> Node3D   # the crown's cloth; at = its top middle

# YornCity (only for the two capitals)
static func lay(C: Dictionary) -> void      # Realms._camps, after both dice of that camp: ground, bridges, solids, house plans
static func build(g, id: String, n: Node3D) -> void
static func unbuild(g, id: String) -> void
static func tick(g, id: String, dt: float) -> void
static func seats(id) / guards(id) / gates(id)   # as above
static func rect(id: String) -> Rect2       # inside its walls

# YornTroops
func muster(id: String) -> void             # YornHolds just built it: its soldiers come out
func stand_down(id: String) -> void         # it is taken down, or changed hands: they are gone
func gather(cid: int, x: float, z: float, stage: int) -> void   # a cocoon near you: soldiers of both sides come to it
func disperse(cid: int) -> void
func mark(e: Enemy) -> Vector2              # Powers.tick_foe: the soldier this monster fights now (INF: you, as ever)
func struck(e: Enemy, q: Dictionary) -> bool   # Strikes.land, every blow while in_land: true = a soldier took it, not you
                                            # (g.powers.decoy is true while the monster thinks about whom mark() named)
func marks() -> Array                       # for the small map: [[Vector2, Color, radius]]
func _step(a: Dictionary, mv: Vector2)      # a soldier's step (its x, z), a body's width clear of walls
func on_kill(e: Enemy) -> void              # meta "ysol" (its side)

# YornBeasts
var cocoons: Dictionary                     # cocoon id -> its Enemy (meta "cocoon" = id)
var beast: Enemy                            # the Great Beast near you, or null (meta "yb" = its id)
static func mon(id: String) -> Dictionary   # the monster row of a Great Beast ("s": 6.0 for walls and blows, "drawn": how many times that it is drawn, looks only)
func wake(id: String, x: float, z: float) -> Enemy   # puts it down (tick; admin and tests too)
func gone(cid: int, how: String, x: float, z: float) -> void   # the war ended a cocoon: cut, sealed, hatch, dark
func on_kill(e: Enemy) -> void
func yields(e: Enemy) -> bool

# YornCourt
func seat(id: String, n: Node3D) -> void    # YornHolds just built it: its people take their places (YornHolds.seats)
func unseat(id: String) -> void
func open(k: String) -> void                # the ruler's page: Stations mode "yruler"
func draw(s, L: Rect2, x: float, y: float) -> void
func act(s, a: String, arg) -> void         # acts begin with "yo"
func on_kill(e: Enemy) -> void              # the task of fifteen beasts
func broke_cocoon() -> void                 # the other one
func tracker() -> Array                     # for the quest list at the side: [[title, text, Color]], [] = no task
```

Every module also has `var g`, `var y: Yornlands`, `func tick(dt: float)`, `func clear()` (you left the wild, or climbed down).
Game calls `yorn.tick` out in the wild after `shattered.tick`, `yorn.clock` every 5 s everywhere, `yorn.clear` in `leave_wild`.
`YornWar.live` holds the ids of the strongholds near you: the background leaves those to what you see.

**Saved** (`prog.yorn`, a world key): see the head of `yorn_war.gd`. Added by the modules: `b.hp` (the Great Beast's share of
health, 0..1), `task {k, by, n, have}`, `gifts {kingdom: how many}`.

## 3. Who builds what

Each part: its own file and test, its own block in the data, then `--basetest`. Files another part owns are not touched; the
hooks in shared files are already there.

- [x] **A. The director, the outposts and the old camps' end.** `yornlands.gd`, `yorn_holds.gd`, `shattered.gd`, hooks in
  game, hud, stations, worldmap, quests, places, music, roads, world2, talk; tests `yornlandstest`, and shattered, orrin, world2,
  tactics, body, striketest adapted.
- [x] **B. The capitals.** `yorn_city.gd`, `data/homes_yorn.json`, `yorn_kingdoms.gd` (its lost offsets), the ground in
  `realms.gd`/`wild.gd`/`move.gd`, `safe_zone.gd`; test `yorncitytest`; layouttest stays green without a new baseline.
- [x] **C. The Great Beasts' fights.** `data/foes/big_gb_*.json`, their rows in `enemy_models.json`; `striketest` with FOES.
- [x] **D. Troops.** `yorn_troops.gd`; test `yorntroopstest`.
- [x] **E. Cocoons and beasts near you.** `yorn_beasts.gd`, the hearts and Wardplate pieces, Duskmane as a mount; test `yornbeaststest`.
- [x] **F. The court.** `yorn_court.gd`, the looks of the rulers, nobles and captains, page, tasks, gifts; test `yorncourttest`.
- [x] **G. Map, journal, music, admin, texts, docs, a simulated player's route.**
- [x] **H. Together:** whole suite, old saves, simulated players, Windows build.
