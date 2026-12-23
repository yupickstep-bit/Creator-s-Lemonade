# The powers

71 powers a character buys with Power EXP or earns in missions; four are worn at a time, they multiply each other, and
some pairs fuse. Part 1 is what the owner asked for (23 Dec 2026, word for word). Part 2 is what was decided where the
request left something open. Part 3 is how it is built.

## 1. The request

> Build a POWERS system for Creator's Lemonade. Follow CLAUDE.md. I approve every decision written here, so don't stop to ask me. Pick sensible defaults for anything missing and tell me at the end.
>
> GOAL
> Players earn powers by spending EXP or finishing special missions. They equip up to 4, and the right mix stacks until they feel super overpowered. Stronger bare fists must be a real way to play the whole game. There are 71 powers.
>
> HOW IT FITS
> - Powers are separate from skill points and from the 13 traditions (scripts/spec.gd). Leave the traditions and their F5-F8 slots working as they do now.
> - New scripts/powers.gd (Powers, g.powers) and data/powers.json. All numbers go in the JSON.
> - Each power is a row of data built from a small set of shared effects (damage multiplier, on-hit, on-kill, on-hurt, strike, cone, line, area, buff, summon). Don't write 71 separate pieces of code.
> - Save key prog.powers, per character (not in Chars.WORLD_KEYS). Old saves must load.
> - Reuse Spec's skill verbs (do_part: strike, nova, dash, beam, buff, aura, veil) and add only what is missing.
>
> POWER EXP
> - All EXP earned through Skills.give_xp also goes, 1 for 1, into a separate purse called Power EXP. Spending it never lowers your level or uses skill points.
> - An existing character starts once with a quarter of the EXP they have earned in their life.
> - Each power has 5 ranks. Ranks 2 to 5 cost 1x, 2x, 4x and 8x its price. Mission powers unlock free and use 5,000 as their rank price.
>
> SLOTS
> - Equip up to 4 powers, passive or active, only when no foe is chasing you. Only equipped powers work.
> - Hold Left Alt and press 1-4 to use them. Make the hold key rebindable in Final.ACTIONS. Right Alt already calls the blade, and plain 1-9 must still pick the hotbar and cast wand spells.
>
> In the lists: (price, type) and rank 1 -> rank 5. "3x" means 3 times your weapon or fist damage.
>
> POWERS YOU BUY: FIRST SET
> 1. Stonebreaker Hands (400, passive): bare hands hit x1.5 -> x3
> 2. Static Skin (800, passive): hits build Charge; at 10, lightning strikes for 2x -> 5x
> 3. Iron Blood (800, passive): +15% -> +50% max health
> 4. Killer's Eye (1,500, passive): +8% -> +20% crit chance, +50% -> +150% crit damage
> 5. Lifedrinker (1,500, passive): heal 3% -> 8% of damage dealt
> 6. Second Fist (2,500, passive): every 4th -> every 2nd punch lands twice
> 7. Momentum (2,500, passive): each hit within 2 s of the last adds +3% -> +6% damage, up to 20 times
> 8. Battle Rage (2,500, passive): the lower your health the harder you hit, up to x1.4 -> x2.5 at 25% health
> 9. Thunder Dash (2,500, active): dash through foes, shocking each one for 2x -> 5x
> 10. Shockwave Punch (6,000, active): a punch that sends a wave 8 m ahead for 3x -> 7x
> 11. Blink Strike (6,000, active): appear behind the foe you aim at; next hit x2 -> x4
> 12. Quick Soul (6,000, passive): power cooldowns 15% -> 40% shorter; each kill cuts 1 s
> 13. Skyfall (12,000, active): lightning hits every foe within 10 m for 4x -> 10x
> 14. Overflow (12,000, passive): using an active power makes your other powers 20% -> 50% stronger for 6 s
>
> POWERS FROM MISSIONS: FIRST SET
> 15. Thousand Hands (active, 8 s of triple-speed punches): kill 40 foes bare-handed, then win a bare-hands-only duel against a master
> 16. Stormheart (passive, Charge holds 20 and lightning heals you): defeat 3 Alphas or bosses while it is raining
> 17. Giant Form (active, 10 s: you grow, x2 damage, 30% less damage taken): beat the master of a B-rank or higher gate
> 18. Shadow Twin (active, 12 s: a shadow repeats your hits for 40% -> 100%): go to a ruin at night and beat your own shadow, which fights with your weapon and strength
> 19. Time Break (active, foes nearly stop for 4 -> 8 s): clear a C-rank or higher gate without dying or drinking a potion
> 20. Worldpunch (active, one giant punch, 15x -> 40x, long cooldown): secret. Unlock: kill the floor 10 Colossus using only bare hands. Hint: "Break something far too big for you, with nothing in your hands."
> 21. Limit Break (active, 10 s: doubles the bonuses of your other equipped powers): have 4 powers at rank 5, then clear an A-rank or higher gate with 4 equipped
>
> FISTS
> 22. Long Reach (800, passive): punches reach 30% -> 100% further
> 23. Drumroll (1,500, passive): punches are 8% -> 30% faster
> 24. Burning Knuckles (1,500, passive): punches burn for 20% -> 60% of the hit over 3 s
> 25. Frost Knuckles (1,500, passive): punches slow; every 8th -> 4th freezes
> 26. Rocket Punch (2,500, active): your fist flies 15 m and hits for 3x -> 7x
> 27. Sky Uppercut (2,500, active): launch a foe into the air for 3x -> 7x and stun it
> 28. Bone Slam (6,000, active): grab a foe and slam it into the ground, 4x -> 9x to it and everyone near
> 29. Meteor Drop (6,000, active): leap and crash down for 4x -> 10x, more the further you fall
> 30. Catching Hands (6,000, active): for 3 -> 6 s catch enemy shots and throw them back at double damage
>
> ELEMENTS
> 31. Venom Touch (800, passive): hits poison for 15% -> 50% of the hit
> 32. Winter Coat (800, passive): foes that hit you are slowed, with a 10% -> 30% chance to freeze
> 33. Wildfire (2,500, passive): a burning foe that dies sets fire to everyone within 4 -> 8 m
> 34. Brittle Bones (2,500, passive): slowed and frozen foes take +20% -> +80% damage
> 35. Flame Roar (2,500, active): breathe a cone of fire for 3x -> 8x
> 36. Frozen Fangs (2,500, active): a line of ice spikes for 3x -> 7x that slows
> 37. Blinding Dawn (6,000, active): a holy flash hits all within 10 m for 2x -> 5x and stuns 1 -> 3 s
> 38. Storm Cloud (6,000, active): a cloud follows you for 10 s and zaps a foe every second for 1.5x -> 4x
>
> BODY
> 39. Endless Breath (400, passive): +20% -> +100% stamina
> 40. Spiked Hide (800, passive): give back 20% -> 100% of the damage you take
> 41. Slow Mending (1,500, passive): after 4 s without being hit, heal 1% -> 4% of your health a second
> 42. Bedrock (1,500, passive): stand still for 1 s to take 10% -> 30% less damage
> 43. Overheal (2,500, passive): healing past full becomes a shield, up to 10% -> 50% of max health
> 44. Guardian Shell (6,000, active): for 8 s a shell soaks up damage worth 30% -> 100% of max health
>
> SPEED AND SHADOW
> 45. Fast Feet (400, passive): move 8% -> 25% faster
> 46. Backstabber (1,500, passive): hits from behind do +25% -> +100%
> 47. Perfect Timing (2,500, passive): after a perfect dodge, +30% -> +100% damage for 3 s
> 48. Afterimage (2,500, passive): rolling leaves a copy that foes attack for 1 -> 3 s
> 49. Vanishing Smoke (2,500, active): unseen for 4 -> 8 s; your first hit out of it does x2 -> x4
> 50. Shadow Daggers (6,000, active): 5 -> 12 daggers seek foes for 1x each
>
> HUNTER
> 51. Lone Duel (1,500, passive): +20% -> +60% damage when only one foe is near
> 52. Bigger They Are (2,500, passive): +15% -> +60% damage to bosses, Alphas and elites
> 53. Against the Crowd (2,500, passive): +3% -> +8% damage for each foe within 6 m, up to 8 foes
> 54. Last Word (6,000, passive): foes under 10% -> 25% health die at once (bosses take +50% instead)
> 55. Chain Reaction (12,000, passive): slain foes explode for 10% -> 30% of their max health
> 56. Twin Cast (12,000, passive): active powers have a 10% -> 35% chance to fire twice
>
> POWERS FROM MISSIONS: SECOND SET
> 57. Wolf Pack (active, 3 -> 6 ghost wolves fight for you for 12 s): tame 5 creatures
> 58. Dragon's Breath (active, a beam of dragon fire, 5x -> 12x): defeat 3 dragons
> 59. Stone Sentinels (active, two stone guards fight beside you for 10 -> 20 s): solve 3 ruin mechanisms
> 60. Tidal Wave (active, a wall of water sweeps foes back for 4x -> 9x): defeat 5 pond or sea monsters
> 61. Moonlit Blood (passive, +20% -> +60% damage at night): defeat 25 foes at night
> 62. Mirror Skin (passive, 10% -> 35% of shots bounce back): make 25 perfect dodges
> 63. Black Sun (active, a dark star pulls foes in and crushes them, 5x -> 12x): clear a red gate or a double dungeon
> 64. Rider's Fury (passive, +30% -> +100% damage while riding, and your mount tramples): defeat 15 foes while riding
> 65. Golden Fist (passive, +20% -> +80% damage, each hit costs 5 coins): hold 100,000 coins at once
> 66. Lemon Rush (active, 8 -> 14 s of speed, healing and quicker attacks): finish 5 of the Gilded Lemon's secret missions
> 67. Blade Storm (active, copies of your weapon, or stone fists, spin round you for 8 s, 1x -> 2.5x a hit): kill 10 foes with each of 6 kinds of weapon
> 68. Living Weapon (passive, each kill adds +1% damage until you die, up to +30% -> +100%): forge 10 pieces of gear
> 69. Ghost Walk (active, 3 -> 6 s: nothing can hurt you and you pass through foes, but you can't attack): reach floor 15 of the Depths
> 70. Titan's Heart (passive, every hit adds 1% -> 3% of your max health as damage): bring down a Titan
> 71. Wild Card (active, fires a random active power you own, one rank higher): secret. Unlock: own 30 powers. Hint: "Know enough tricks, and one will learn to pick itself."
>
> Missions count what the character has already done where the game has it recorded. Give each one a short original story and a person or sign that starts it, without changing any existing lore. Secret powers show only "???" and their hint. Show progress in the quest tracker. Reuse the existing kill, duel, gate and tracker code.
>
> STACKING
> - Different powers MULTIPLY each other. Example at rank 5: Stonebreaker x3, Second Fist x1.5, Momentum x2.2, Battle Rage x2.5 = about x25 punches.
> - Total power multiplier is capped at x40 in the JSON. Keep the game's existing limits on attack speed, move speed, life steal and damage reduction.
> - Fusions switch on by themselves when both powers are equipped. Show a banner the first time, and keep undiscovered ones as "???" on the page:
>   - Thunder Fists (Stonebreaker Hands + Static Skin): punches build double Charge and the lightning hits everyone near
>   - Hundredfold (Second Fist + Momentum): Momentum stacks to 40
>   - Titan's Clap (Giant Form + Shockwave Punch): the wave is 3x wider and knocks foes down
>   - Army of One (Shadow Twin + Thousand Hands): two shadows
>   - Headhunter (Blink Strike + Killer's Eye): the blink hit always crits, and a kill resets it
>   - Frozen Thunder (Time Break + Skyfall): bolts hang in the air and land together for double damage when time restarts
>   - Blood Engine (Battle Rage + Lifedrinker): full Rage below half health, and double healing there
>   - Fire and Ice (Burning Knuckles + Frost Knuckles): punching a foe that is both burning and slowed bursts for 2x
>   - Returning Fist (Long Reach + Rocket Punch): the fist goes through foes and hits them again on the way back
>   - Inferno (Flame Roar + Wildfire): foes burned by the roar explode when they die
>   - Absolute Zero (Frozen Fangs + Brittle Bones): the spikes freeze, and frozen foes that die shatter into the others
>   - Blood Shield (Lifedrinker + Overheal): stolen life fills the shield twice as fast
>   - Walking Fortress (Bedrock + Spiked Hide): Bedrock works while you move, and Spiked Hide gives back double
>   - Silent Killer (Vanishing Smoke + Backstabber): the first hit out of smoke always counts as from behind and crits
>   - Black Storm (Black Sun + Storm Cloud): the cloud moves over the dark star and strikes everything in it
>   - Lingering Night (Moonlit Blood + Shadow Twin): your shadow stays twice as long at night
>   - Mountain Heart (Iron Blood + Titan's Heart): Titan's Heart counts double against bosses
>
> WATCH OUT FOR
> - Strength does nothing for fists today (Skills.dmg_mul returns 1 for them), so fist powers need their own multiplier in the hit path.
> - Spec.base_dmg already includes tradition fist bonuses. Never count a bonus twice.
> - Extra hits, lightning, thorns, shadow hits and summons must never trigger more extra hits, or Game.hit will loop forever. The only chain allowed is explosions and fire spreading on death: each foe once, 0.1 s apart.
> - Damage based on health needs its own limit: one Chain Reaction blast never does more than 20x your weapon damage.
> - Call player.recompute() whenever powers are equipped, ranked up, or a timed one starts or ends.
> - Bosses resist: Time Break only slows them by half. They can't be frozen solid, launched, grabbed, pulled or knocked down, but they still take the damage.
> - Wolves, sentinels and shadows use the existing ally code, never block you, and leave when time runs out, you die or you change place.
> - Moving powers (dash, blink, leap, Ghost Walk) must never put you inside a wall.
>
> SCREENS AND FEEL
> - A Powers page: a tab beside the F9 Skills page and a button by Level Up in the inventory. Group the 71 powers in tabs (Fists, Elements, Body, Speed and Shadow, Hunter, Missions) and put each of the first 21 in the group it suits. Show the purse, owned, buyable, mission and ??? powers, ranks, prices, the 4 slots, fusions and the total multiplier. Use UIKit and add the page to uifittest's menus().
> - Four power slots on the HUD that don't cover the F5-F8 ones, with cooldowns, plus small counters for Charge and Momentum.
> - An original icon for each of the 71 powers, made with our art kit by one script, clear at small size and with a colour for each group. Fists should visibly glow or spark as powers stack, and big punches need camera kick and sound. Reuse the existing effects and sounds, and keep it cheap on Potato.
> - Add a first-time tip in data/hints.json and a Powers section in the README and CLAUDE.md.
> - Add Power EXP and "unlock all powers" to the admin menu's fixed list.
>
> ORDER
> Work in this order and commit after each step: (1) the purse, slots, saving and page with powers 1-14, (2) powers 15-21 and the first 7 fusions, (3) 22-56 one group at a time, (4) 57-71, (5) the other 10 fusions, icons and polish. Keep going to the end without waiting for me. If a power can't be done properly, say which one and why. Never leave one in the game that does nothing.
>
> TEST AND FINISH
> - Write tests/powerstest.gd (--powerstest): loop over all 71 and check each can be unlocked, equipped and really changes something at rank 1 and rank 5; earning and spending Power EXP leaves level and skill points alone; the 4-slot limit; every mission can be completed; the x25 example and the x40 cap; all 17 fusions; no endless hit loops; save and load, including an old save; F5-F8 and wand keys still work.
> - Run only --powerstest and --basetest. Then push to main, start the Windows build, and give me the release link.

## 2. Decided here (all in `data/powers.json`, change them there)

- **Nothing but its wait.** An active power costs no stamina, mana or coins, only its cooldown. Seconds at rank 1 / rank 5:
  Thunder Dash 8/6, Shockwave Punch 8/6, Blink Strike 10/7, Skyfall 24/18, Thousand Hands 40/30, Giant Form 60/45, Shadow
  Twin 45/35, Time Break 60/45, Worldpunch 90/60, Limit Break 90/60, Rocket Punch 7/5, Sky Uppercut 9/7, Bone Slam 14/10,
  Meteor Drop 14/10, Catching Hands 20/15, Flame Roar 10/7, Frozen Fangs 10/7, Blinding Dawn 22/16, Storm Cloud 26/20,
  Guardian Shell 26/20, Vanishing Smoke 20/15, Shadow Daggers 12/9, Wolf Pack 45/35, Dragon's Breath 24/18, Stone Sentinels
  50/40, Tidal Wave 22/16, Black Sun 35/26, Lemon Rush 45/35, Blade Storm 35/26, Ghost Walk 40/30, Wild Card 15/10.
- **Powers given one number.** Ranks make them last longer: Thousand Hands 8 to 12 s (its punches cost no stamina), Giant
  Form 10 to 16 s, Limit Break 10 to 14 s. Stormheart heals 3% to 8% of your health a strike; worn alone its lightning does
  1.5x to 3x; with 20 Charge it strikes at 10 and twice as hard at 20.
- **Lemon Rush** is +40% speed, +35% attack speed and 4% health a second.
- **"3x"** is three times your weapon's blow, or your fists' when you hold nothing. Thrown bare-handed, a power's own blow
  counts as a fist blow, so Stonebreaker lifts it too.
- **One total.** Every damage power is multiplied, then held at `cap` (x40). Second Fist is inside it: what a punch may gain is
  the cap divided by how often it lands twice. Critical hits are the game's own and stay outside.
- **"Every 8th to every 4th"** at ranks between counts as an average (rank 2 of Frost Knuckles is every 7th).
- **Limit Break** doubles what the others add (x3 becomes x5, +20% becomes +40%), not the whole. **Overflow** lifts them the
  same way. Neither lengthens a power or shortens a wait.
- **The next blow** (Blink Strike, Vanishing Smoke) is one swing, whoever it hits.
- **Titan's Heart** adds at most `titan_cap` times your weapon's damage. **Chain Reaction** at most `blast_cap` (20) times.
- **Traditions stay as they are**: F5 to F8 skills are not multiplied by powers (they weren't by weapons either). Wand spells,
  arrows and thrown weapons are.
- **Slots change only when no foe within 30 m is after you.** Buying and ranking up is allowed any time.
- **Player 2** (split screen) has no powers, nor any share of yours.
- **Who starts each mission** (all of it is data: `data/power_missions.json`):

  | Power | Who starts it | What to do |
  |---|---|---|
  | Thousand Hands | Read the notice in the castle's drill yard, Aldmoor | Defeat 40 foes with your bare hands. Then: Knock at the Hollow Post, at the west end of Lower Aldmoor, and beat Sergeant Ketteridge with your bare hands. |
  | Stormheart | Old Harl, in the Adventurers' Hall, Aldmoor | Defeat 3 Alphas or bosses out in the rain. |
  | Giant Form | The Guild Master, in the Guild office, Aldmoor | Beat the master of a Rank B gate or higher. |
  | Shadow Twin | Read the carved stone in the Old Market of Gorvane, 370 paces south of Aldmoor | Go to the heart of any ruin at night, on foot, and beat your own shadow. |
  | Time Break | The alchemist, in Greenhollow, 130 paces north-east of Aldmoor | Clear a Rank C gate or higher without dying or drinking a potion in it. |
  | Worldpunch | Secret. A board under an empty hook in the trophies room, Aldmoor, gives only the hint | Kill the Colossus of floor 10 with nothing but your bare hands. |
  | Limit Break | The Guild Master of Cindergate, far to the south | Raise 4 powers to rank 5. Then: Clear a Rank A gate or higher with 4 powers equipped. |
  | Wolf Pack | Wenna the Stablemaster, in Aldmoor | Tame 5 creatures. |
  | Dragon's Breath | The Hunter of Frosthelm, far to the north | Defeat 3 dragons. |
  | Stone Sentinels | Ilsabet Marrow, in her map room, Aldmoor | Solve 3 of the mechanisms inside ruins. |
  | Tidal Wave | The washerwoman, in Lower Aldmoor, outside the West Gate | Defeat 5 monsters of the ponds or the sea. |
  | Moonlit Blood | Sister Pell, in the shrine house, Lower Aldmoor | Defeat 25 foes at night. |
  | Mirror Skin | Osric Mailwright, at the Armorer's, Aldmoor | Make 25 perfect dodges: roll just before a blow lands. |
  | Black Sun | The innkeeper of Ashford, 190 paces north of Aldmoor | Clear a red gate or a double dungeon. |
  | Rider's Fury | The coachmaster, at Aldmoor's coach post, outside the West Gate | Defeat 15 foes while riding. |
  | Golden Fist | The Royal Steward, in the Treasury, Aldmoor | Hold 100,000 coins at once. |
  | Lemon Rush | Pip the pot-boy, in the Gilded Lemon, Aldmoor | Finish 5 of the Gilded Lemon's secret missions. |
  | Blade Storm | Rosa, in her tavern, Aldmoor | Defeat 10 foes with each of 6 kinds of weapon. Bare hands and wands are kinds too. |
  | Living Weapon | Master Brandt, at the Weaponsmith's, Aldmoor | Forge 10 pieces of gear. |
  | Ghost Walk | The Stair-Keep's warden, in Aldmoor | Reach floor 15 of the Depths. |
  | Titan's Heart | Read the notice at Redford Halt, on the Old Line just north of Aldmoor | Bring down a Titan. |
  | Wild Card | Secret. The "House rule" board in the gambler's room, Aldmoor, gives only the hint | Own 30 powers. |

After a hard review of the whole system (23 Dec 2026, `review` in the test):

- **One blow of a power** is never past `blow_cap` (200) of your plain ones; a critical hit comes on top. With Blink Strike, Limit
  Break and the rest behind it Worldpunch came to 1,600, and one blow felled the lords of floors 1 to 9.
- **Who resists like a boss**: bosses, Titans, lairs and gate masters, and whoever fights you by name: the duels of stories, traditions and
  missions, wanted monsters, the Lemon's hunts, ruin guardians. A cocoon can't be thrown or pulled either.
- **Time Break**: what a foe threw, laid or set going keeps its foe's pace, so a boss's goes at half speed like the boss.
- **Wild Card**: the power it fires then waits like any other, and one that is waiting can't be drawn.
- **Twin Cast** of Blink Strike or Vanishing Smoke makes the one blow that much harder (x2 is x3, x4 is x7); Meteor Drop strikes
  twice where you land.
- **Frost Knuckles and Winter Coat** can't freeze a foe again for `thaw` (3) seconds after it thawed: it stood frozen for good.
- **Explosions** (Chain Reaction, Wildfire and the fusions) are never critical and don't go through walls. A foe behind a wall is no
  part of the crowd either.
- **Kept in the save**: how long each power still has to wait, and the kills of Living Weapon.
- **Ghost Walk**: no wand, no F5 to F8 and no blade or storm of yours strikes while you are one, and no web holds you.
- **Dragon's Breath** goes where you look: over or before a foe it misses. It and Flame Roar set foes alight on top of their number.
- **Black Sun** opens over the foe you look at, or the nearest before you; with nobody there, as far off as it goes.
- **Moonlit Blood**: the hour stands still in the Depths, so there it stays day or night as it was when you went down.
- **Quicker punches** stop at the game's 75%, gear and powers together.

## 3. How it is built

| File | What it does |
|---|---|
| `data/powers.json` | every power and fusion as a row, `_tune`, the six groups |
| `scripts/powers.gd` (`Powers`, `g.powers`) | yours (purse, ranks, slots, save key `prog.powers`), adds the effects up, answers the game's questions at each blow, wound, kill and step |
| `scripts/power_moves.gd` (`PowerMoves`, `.moves`) | what an active power does |
| `scripts/power_allies.gd` (`.allies`) | shadows, ghost wolves, stone sentinels, the copy a roll leaves |
| `scripts/power_looks.gd` (`.looks`) | your glowing fists, the giant's view, what runs round you while a power lasts |
| `scripts/power_missions.gd` (`.mis`), `data/power_missions.json` | the 22 missions |
| `scripts/powers_ui.gd` (`.ui`) | the Powers page and the four slots on the HUD |
| `tools/art_kit/scripts/power_icons.py` | the 71 icons, `assets/ui/powers/<id>.png` |

The words a row may use (`fx`: what it does while worn or running; `do`: what using it does) are listed at the head of
`powers.gd` and `power_moves.gd`. A row's `v` holds its values: `[kind, rank 1, rank 5]`, kinds `x` a whole multiplier, `%` a
share, `k` times your blow, `N` every Nth, `s` seconds, `m` metres, `n` a number; `d` is its text with `{value}` in it.

**Three kinds of blow** (`Powers.kind`). 1: your own weapon, shot or punch. 2: a power's own blow (its item carries `pw`). 0: a
spark of another (lightning, doubles, thorns, shadows, wolves, explosions): `Game.hit(..., no_chain = true)`. Only 1 and 2 set
anything off, so nothing can loop. The one chain is explosions and fire at a foe's death, `chain_gap` apart: a foe dies once.

**Where the game asks** (all short lines in shared files): `Game.hit` (`mul`, `sure`, `critd`, `steal`, `after_hit`), `Game.kill`
(`on_kill`), `Game._frame` (`tick`, `tick_foe`, `time_things`), `_tick_eshots` (`catches`), `die` (`on_die`), `_clear` (`on_clear`), the
number keys (`number`); `Player.recompute` (`stats`, `hp_mul`), `w_area` (`reach`), `w_cd` (`haste`), `hurt_by` (`safe`, `hurt`),
`mend` (all health you get back goes through it; `spill` keeps what is past full), `try_dash` (`on_roll`); `Spec.on_hurt` (`dr`);
`Skills.give_xp` (`earn`); `CombatFeel.perfect` (`on_dodge`); `Story.lines` (`tracker`); `EnemyLook.pace`. Whatever a foe leaves
behind it (shots, hazards, `StrikeKinds.live`) asks `time_of(its owner)`; what lives by a clock of its own (a gate master's minions, a dragon's
spells) `time_k(e)`.

Test: `--powerstest` (`PW=each,fusions` runs only those parts).
