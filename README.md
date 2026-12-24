# Creator's Lemonade (Godot 4 port)

## Run it
1. Install **Godot 4.5** (standard build, not .NET) from godotengine.org.
2. Open Godot, choose **Import**, and pick this folder's `project.godot`.
3. Press **F5** (Run Project).

## Controls
WASD to move, mouse to look, **Left click** to attack, **Right click** to use your other hand's weapon (or a heavy attack with a two-handed weapon), **Space** to jump, **Ctrl**: hold to sprint, **Shift**: tap to roll (holding Shift sprints too).
- **E** opens your inventory, **G** takes, opens and talks (chests, keepers, the gate, ladders), **H** drinks a potion.
- **Mouse wheel** or **1–9** picks a hotbar slot: what's in it goes into your right hand. **Tab** swaps which hand the left button swings.
- **F9** opens Traditions and Powers. **F5** to **F8** use your tradition skills; hold **Left Alt** and press **1–4** to use your powers.
- **T** talks to whoever is near you. **P** opens the People page. **K** opens the Discovery Journal. **L** opens the Chronicle of Forgeborn. **Z** and **X** are the God Dragons' gifts (without Chronavar's, X slides). **O** opens Storylines, **U** toggles the quest tracker.
- **V** calls your mount out in the world (and gets you down). **F3** switches to third person and back.
- **X** slides while sprinting, **F** fires the grappling hook (if you carry one). Hold **W** and **Space** against a wall, cliff, tree or spire to climb; hold **Space** in the air to glide (with a glider).
- **C** character panel, **J** journal, **M** map of the lands, **N** multiplayer, **Y** chat, **Esc** pause menu (with Settings), **F11** fullscreen.

A controller works too: the left stick moves (press it to sprint), the right stick looks (press it for your mount), RT attacks, LT uses your other hand, A jumps, B rolls, X drinks a potion, Y takes, opens or uses, the D-pad talks (up) and picks a hotbar slot (left and right), and with its down held A, B, X and Y use your four powers, LB swaps hands, RB opens the map, Back opens the inventory, and Start pauses. In menus the left stick moves the pointer, A clicks, X right-clicks, the right stick scrolls and B goes back. Building, the grappling hook, sliding, wand spells, tradition skills, lemonade and typing still need the keyboard.

## Gear
Every life starts in a loincloth, with an Iron Sword and 5,000 coins (`data/start.json`). With no weapon in your hand you punch.
- **Worn gear:** a helmet, chestpiece, leg armour, boots, two rings, three trinkets, and a shield in your left hand. The inventory shows a picture of you in what you wear.
- **The hotbar:** 9 slots. Your right hand holds whatever weapon is in the chosen slot, and your left hand holds a second weapon or a shield.
- **Two-handed weapons** (Greatsword, Warmaul, Halberd and others) hit hard but take both hands.
- **Shields** can turn enemy shots back at whoever fired them.
- Early on, chests and monsters lean toward the armour pieces you're missing.

## Characters
- Up to **five characters**, each with their own saves in every slot. The world itself (slain Titans, opened ruins, kingdoms' relations) is shared. Switch with **Characters** on the title screen.
- Make one in **Lefisha's Lounge**: a name, an age from 16 to 100 (older starts with more skill points: 3 a year to 24, then 1 a year to 60), a build, skin, hair and beard, your starting skills, and **Hardcore**.
- **Ages:** a year passes every 2 hours of play. Elders (60 and up) are a little frailer and slower. The **Tears of Immortality** on the Level Up page stop you ageing for good.
- **Hardcore:** when that character dies, they and their saves are gone.
- Your old saves belong to your first character, Sir Knight.

## Movement
- **Seven masteries** that level as you move: Climbing, Gliding, Dashing, Flying, Grappling, Swimming and Wall running. Each level makes you better, and some levels unlock a move (climbing leap, flare, dash jump, swing release, wall to wall).
- **Moves:** slide (X while sprinting, jump out of it for a long jump), tap or hold Space for short or long jumps, climb, wall run (sprint-jump along a wall), glide, dive and swim (watch your breath), and the grappling hook (F).
- **The ground matters:** ice is slippery, mud, sand and snow slow you, roads are fast.
- **The Movement page** (the Movement button in your inventory) shows your masteries and your traversal gear. In Aldmoor its **Outfitter** sells gloves, boots, gliders, hook lines, swimming gear and charms; each piece helps one thing and costs another. Save gear sets as profiles.
- **Secrets in the wild:** stone spires to climb, with a prize on top, and sunken caches under the water.

## Mounts and pets
- **Wild creatures** roam the lands: horses in herds, and rarer ones in the right lands: Moonhorn Stags, Dune Striders, Frost Wolves, Kelpies by the water, Shadow Panthers at night, Unicorns, Pegasi, Griffins, Frost Drakes and Ember Dragons.
- **Taming:** walk up to one and press **G** to leap on. It bucks: keep the needle in the green with **A** and **D** until it trusts you. Lose your balance and it throws you off. The Taming skill makes it easier.
- **Stables:** the **Stablemaster** by Aldmoor's West Gate builds a Horse Stable (3,000 coins) and a Beast Stable (15,000), 10 creatures each. Pick which one you ride there; **V** calls it out in the world.
- **Riding** is fast, and each creature has its own speed, jump and gift: moonlit speed, sand running, galloping through water, a shadow cloak, a healing horn, pack hunting, flight (hold **Space** to climb on wing endurance, which grows with the Flying mastery), and frost or fire breath with every attack. Riding your own grows your bond, up to 12% more speed.
- **Pets:** adopt a Wisp, Wolf or Bat from the Stablemaster. It follows you, fights beside you (never in Aldmoor) and levels up as you win, up to level 20.
- **Four flying families:** the Roc (huge, tireless, slow to turn, climbs highest), the Skyreaver (quick and nimble), the Moonwing (only out at night) and the Aetherwing (hangs in the air in a halo). Flying mounts climb on endurance and turn at their own rate; wind pushes them, and thermals (faint columns of warm air) lift them and your glider.
- **Breeding:** every creature has genes: eleven stats, a temperament (calm, curious, playful, protective, independent, nervous, aggressive or loyal), a coat pattern, eyes, wings, crest and rare mutations. In the Stablemaster's **Breeding pen**, pair two that belong together (bond 20% or more): the same kind, the same family, or a rare cross like a griffin and a pegasus. The young one takes after both, grows up over two days, and has a lineage you can look up. A line that holds three unusual marks for three generations becomes a new breed on record, shared by all your characters.
- **Third person (F3):** see yourself, in what you wear, sitting in the saddle when you ride.

## Talking to people
- Walk up to anyone (the keepers in Aldmoor, the realms' rulers, guild masters and traders, the rulers, nobles and captains of the Yornlands, coachmasters) and press **T**. Type whatever you like and press Enter, or tap a suggestion. There is no AI: they read what you write and answer in their own style.
- Everyone has a personality: likes and dislikes, a favourite food, a fear, a dream, a secret, a family. Ask about them, tell them about yourself (your name, what you like, how you feel), ask their opinion of a topic or of someone else, ask for news, advice or a joke.
- They remember you. Friendship grows when you're kind, talk about what they love and bring gifts (**Give**); it falls when you're rude, until you say sorry. Ask if they need help: bring what they want and they'll pay you back.
- The first time you use a station, its keeper tells you what they do.
- **Aldmoor lives its days:** fourteen townsfolk go home at night, work from eight till six, lunch at noon and spend their evenings out. Some have goals that last for days (Jory travels to play in other kingdoms, Aldo repairs the Guild's stonework). Ask them what they're doing. Stand near two of them and you'll overhear them.
- **The People page** (P, or People in your inventory) lists everyone you've met, how they feel about you and what you've learned about them. **Track** puts a marker over someone you're looking for.
- **Romance:** grown-ups who like you enough may agree to court you. Buy a wedding ring (5,000) on the People page and propose; then say "let us have the wedding", or hold it from the People page. Married life makes you a little stronger, and your spouse looks after you once a day. Lefisha herself can be won, with a Ring of Starlight (150,000) and deeds to match.
- **The Shrine of Lefisha** in the plaza: take the vow of her Church and pray. Twelve prayers open as your Faith grows, from a morning blessing to the door of her Lounge.

## Aldmoor
- Five districts: **Market Row** along the north wall, **the Gate Ward** by the West Gate, **the Plaza**, **Castle Square** and **the South Ward**. The top-left of the screen says where you are.
- **Castle Aldmoor** (the Great Hall and its court) and the **Adventurers' Hall** (six adventurers with tips, and the guild board) are real buildings, like every house in town: walk in and out through their doors.
- **The Royal Housing Office** in the South Ward: build a Cottage (1,500, in Timber, Stone, Elven or Dwarven style) or buy a Townhouse (4,000), then grow it into a Manor and a Great Keep. Furnish it: chests that open your Vault, your own forge, a garden that gives materials every 20 minutes, a fireplace, and things to look at.
- **Your house** is where you wake after a fall. Sleep in your bed to wake **Well Rested** (+8% damage and +2 regen for 20 minutes). At night you sleep till morning; by day you take a nap, and if you lie down again you sleep till nightfall (once you have been up a while). Sitting by your fire adds +2 regen.
- Outside the West Gate is the **Outer Ward**, where monsters don't come, and **Lower Aldmoor** along the road west, with Old Maren of the Gatehouse Rest, Corwen the carter and Sister Pell.

## Towns and roads
- **Towns** stand around every kingdom (Millbrook, Ashford and Greenhollow near Aldmoor), each on its own road. Every town has an **inn** (a bed for a while, or until nightfall or morning, a round for the room, and the news from the road) and three shops; every kingdom has a **market row** outside its south gate.
- **Shops:** the Trinketsmith sells trinkets with the land's own blessing, the Alchemist sells potions and **elixirs** that bless you for 10 to 30 minutes, the Gem Cutter sells wand gems and the Armorer sells weapons and armor. Stock changes every 30 minutes and gets better as the kingdom grows.
- **Crowds** fill the towns and kingdoms by day and go home at night.
- **Trade wagons** travel the roads with two guards. Some are ambushed by bandits or monsters: drive them off and the merchants pay you. A lost wagon sours the two kingdoms on each other.
- **War fronts:** when two kingdoms go to war, their armies meet halfway between them. Come close and you fight for your pledged kingdom (or the one Aldmoor likes better); every foe you fell counts.
- **Riftstorms:** every so often the sky blackens in the east. You have about half a minute to reach shelter (a town, a kingdom, a stronghold, a house or a cave) before the storm hits, pushes you west and wears you down, to a tenth of your health at worst.

## Ruins, towers and stranger things
- Out in the lands stand **126 places**: ancient ruins (temples, libraries, palaces, empty villages, old markets, fortresses), towers (wizards' spires, watchtowers, observatories, beacons, clock towers, prisons, lighthouses), underground ways (crypts, mines, sealed vaults, crystal hollows, laboratories), natural wonders (a great hollow tree, crystal spires, stone arches, fossil beds, floating isles), military camps, forts and posts, farms, lodges and hermitages, and a few rare discoveries: a broken colossus, a giant's grave, a fallen star, a forgotten throne, a silent engine and a sealed door.
- Each has its own name and condition. Seen from afar it's an **unknown landmark**; get close and it has a name. Read their **inscriptions** to learn who built them and what happened.
- Many have a **way in** (G): floors to climb or levels to descend, with guardians, chests (each opens once) and writings. At the top or bottom waits the place's guardian and often a **puzzle**: turn the rune pillars or mirrors to match the mural, or strike the bells in the order the verse gives. The **Sealed Door** opens only for someone who has solved three puzzles elsewhere.
- **K** opens the **Discovery Journal**: everything you've found, filtered by kind, with where it is and what you've learned. The map marks them too.

## The new lands
- Out past the old maps, seven more lands rise from the uncharted sea: **Thunderreach** (storm-wracked mountains, level 56) and **the Shattered Hour** (where time broke, level 96) in the far north-west; **the Verdant Expanse** (green past green, level 34) and **Ashenfall** (where ash falls like snow, level 68) in the south-west; **the Drowned Kingdom** (level 62) south of them, beside the open sea; and **the Eternal Battlefield** (level 82) and **the Unwritten Expanse** (pale as parchment, level 110) in the south. Each has its own ground, weather, monsters, music, 25 materials and its own kinds of place: tree-towns, druid circles, storm shrines, broken clock towers, hourglass monuments, siege engines, war memorials, monoliths, unfinished halls, sunken palaces and more.
- Four more lie below or beyond: **the Hollow Below** (through the hollow gates and under the Hollow Mountain), **the Worldroot Depths** (through the root hollows of the Verdant Expanse), **the Infinite Archive** (behind archive doors) and **the Dreaming Lands** (through the dreaming stones, or by sleeping in your own bed on a deep night). Their floors go on as far as you dare, harder the deeper you go.
- **Eight legendary places**, one of each: the Fallen Star, the Giant's Grave, the Forgotten Throne, the Crystal Cathedral, the Broken Colossus, the Lost Observatory, the Sea Fortress and the Hollow Mountain. You can see them from far off. At the end of each, past its guardian, lies a **legendary blueprint** for the Forge and a legendary material.

## Expeditions and restoration
- **Ilsabet Marrow**, the royal cartographer, keeps her map table in Market Row. She gives out **expeditions** made from real places: find an unknown landmark, explore a place to the end, read its history, solve its mechanism, defeat its guardian, find out what happened to a lost expedition, or restore it. You can carry four at once; people in the settlements out in the world ask for help too. Finished ones are claimed in the Discovery Journal (K) for coins and the land's materials, and the nearest show at the right of your screen.
- Her own story, **The Unmapped Lands**, takes you through the new lands in eight steps, and ends with your name on the edge of the royal chart.
- **Restoration:** watchtowers, posts and observatories (they map the places around them), bridges, machines (something rare every day), fallen settlements (trading posts) and the **cold forges**, one in every land (restored, it's a forge of your own with that land's gift), can be made useful again with the land's materials and some coins. It takes a day or two.
- **Lost designs:** eight old blueprints turn up in puzzle compartments and on beaten guardians.
- **Writings:** every inscription, book and journal you read is kept in the journal's Writings tab. The journal also has tabs for expeditions and for the realms, legendary places and designs you've found.

## The Vast
- The giants of the first age still walk the world. **Orm, Hesk and Vael**, the Wanderers, are walking mountains on slow circles (they keep walking while the game is closed: you'll feel their footfalls from far off). **The Bones of Kaul-Vorath** lie east of Aldmoor and whisper when you walk inside the ribs; **Oathcleaver**, a sword the size of a tower, stands in the Frostreach; **Ommorak**, a face in the hill of the Forest, opens its eyes when you stand before it. **Lumeth** swims across the night sky, **Thalassor**'s shadow passes under you when you swim the open sea, **the Rift-Eye** waits in the chasms of the Yornlands, and on some dungeon floors from 3 down there is a pit, and something at the bottom looks up.
- Standing before one changes you for a while, for good or ill: low gravity, a blessing that heals, +50% damage, sight that reaches farther, or blindness, a shockwave, the dead rising out of the grass. The effects show under your health with the seconds left.
- People remember them: Old Brannoch and Pilgrim Ysolde in Aldmoor, and a hermit at each of the still giants. Each giant has a **book**; its pages fill as you find it and stand before it. The **Journal of the Vast** is a tab in the Discovery Journal (K), and the map marks the giants you've found.
- **The Old Kings' Hall**, through the door in Aldmoor's north wall by Market Row, keeps a room for each of the Vast. Find a giant and its statue is unveiled and its Old King's chest opens. Find all eight and the treasury opens: 10,000 coins and Orrin's Unworn Crown.
- **L** opens **the Chronicle of Forgeborn**, the history of the world in thirty-three chapters. Some are blank until you've lived them (finishing a storyline writes its chapter). Its second tab, **Your Chronicle**, tells your own deeds as chapters: the floors, lands, foes, beasts, old things and gods, and every storyline you began, with what you decided and how it ended. Aldmoor reacts to it: people greet you by your deeds and pass on rumours of them, guards salute a known knight, and merchants ask a little less of a famous one.

## Storylines
- Ten stories find you when the way you play points at them: a rumour, then a person. The Crown of Aldmoor, the adventurer's road, conquest, exploration, dragons, forbidden knowledge, legacy, immortality, beasts and the fallen. Each has six chapters, decisions that are remembered for good, and endings that follow from what you decided: a title and a lasting gift. Finish two and a crossover may appear; finish seven and there is a thirteenth.
- **O** opens the Storylines page. **U** shows or hides the quest tracker at the right (the Divinity, Anelse, the Depths, God Dragon tasks, expeditions and storylines).
- The Ruler's story gives you the Granary Ward to govern: the **Kingdom page** (from Storylines), with taxes, orders, advisers and matters to decide, and a share of the takings every day.
- A new world starts in the great hall of Castle Aldmoor (the opening flight and the four intro pages were taken out on 20 Dec 2026; their story is in the Chronicle, L). The Depths' last boss is the Colossus on floor 20: it wakes further as you fight it, and when it falls the ending's pages play and Endless mode opens (the floors below go on without end).
- Every storyline has five achievements on the achievements page.
- The guild board has **escort** quests: save trade wagons from ambushes on the roads.
- In the Yornlands two crowns fight over ten strongholds, wherever you are and for ever: **Varrowmark** in the west, under Queen Ysenne Varrow, and **Saelith** in the east, under High King Edric Lanmere. Each remembers what you do, from -100 to 100. In the two walled capitals, Varrowhold and Lanmere Court, the ruler tells you how the war stands, takes your oath (+20 with that crown, -30 with the other) and has a task for you. At 40 a crown gives you 500 coins, at 70 a suit of Wardplate, and at 50 two soldiers of the crown you are sworn to walk with you. At -25 a crown sends three hunters after you, and its ruler won't speak to you.

## Options
- The pause menu's **Controls & save backups** page: rebind any of 25 actions to any key (Reset all keys puts them back), back up a world (every character in it) to a file, restore one, or open the backups folder.
- In a fight (or just after a swing) a faint arc on the ground shows how far your melee weapon reaches. Settings -> "Weapon reach" turns it off.
- Continuing a game shows a loading screen with a tip until the land around you is ready; any key skips it.

## Rare things
- About one common monster in twelve is an **Alpha**: bigger, half again as strong, with red eyes. It gives twice the EXP and coins and always drops a material.
- Lakes and the sea have their own monsters (sharks, piranha shoals, eels, jellies, crabs, sea serpents) that never leave the water. Swim far out to sea and the **Deep Kraken** may rise.
- **Mythical items** drop very rarely: Prismpaw (a sword that hurls bouncing star-cats) and the Zephyr Treads (hold Space to fly for 8 seconds, faster the longer you stay up) from bosses, the Riftcaller Wand (click to teleport up to 10 tiles) from chests.
- **The Coin Cave**: the Stair-Keep's page opens it every 30 minutes. Survive three waves; every kill drops double coins, and two chests wait at the end.
- **Creative mode**: F10. You can't be hurt; take coins, potions and any item, the Mythical items and six Special items (Meteor Gauntlet, Stormcaller Staff, Black Hole Orb, Treasure Magnet, Lantern of Truth, Shadow Cloak), spawn any monster, skip floors.

## Anelse Blades and the Depths
- **Anelse Blades** (82 of them) drop very rarely, and only once you have reached floor 10 of the Depths: Fallen ones from bosses, chests and the far wilds; Waking ones from bosses in the far wilds; whole ones from the Wyrmreach's dragons; the Blade Above All from a Chasmborn Lord or a Chasm Leviathan in the Yornlands. The Great Beasts of the Yornlands may leave any of the first three, and a broken cocoon a Fallen one. A Fallen blade takes about eight seconds to come to your hand (four once you have bonded with it for five minutes). A Waking blade comes at once, lets you fly for 15 seconds, and its mote talks to you, remembers what you've fought together and swears vows with you (+8% damage each). A whole one gives two Graces that run on Riftlight (a potion fills it). Any of them can sever a foe's soul outright. **Right Alt** opens its story.
- **The Sleeper Below**: on some floors from Floor 3 there's a pit with a stone face. Press G at its rim to lean over: the dream may heal you and show you the floor, or it stirs and wakes everything.
- **Satan** waits behind a red door at the Stair-Keep: take one of three contracts, fulfil it, get a piece of Infernal gear. Each one is harder.
- **Aldmoor's West Gate** is open from the first day: go down into the Depths or out into the world, as you like.

## More to find
- Some ruins, towers and crypts hide a secret room behind a cracked wall (G breaks it).
- Golden sky rings hang over the lands: fly through all six on a winged mount within 90 seconds.
- Every house in the five kingdoms can be entered, and someone lives in each.
- The menus and the HUD are warm wood and gold (Settings: a deep-blue theme instead). Options → Your art lets you use your own pictures for the Depths' walls, creatures and weapons.
- The Forge shows a turning model of what you're making, coloured by the materials you picked.

## Two players
- Plug in a second controller and press Start on it: the screen splits and Player 2 joins with a sword and two potions. Left stick moves, right stick looks, RT swings, A jumps, X drinks a potion, Start leaves. Coins are shared; Player 2 gets back up beside you if they fall.

## Finding your way
- The map of the lands (M) stays dark until you have walked there. Right-click it to place up to 8 waypoints; a beam of light marks each one out in the world. The map always shows every land's name and its danger, and the roads out of Aldmoor.
- A signpost outside Aldmoor's west gate (which swings open as you walk up) names the four nearest lands. Crossing into a land far above your level warns you.
- The far view draws the whole world in the distance (Settings: Far view).
- Rain comes on about one day in four, at the same hours for everyone; Aldmoor's people get under a roof. Hens, cats, dogs, goats and more wander the town.
- Strongholds in the Yornlands change hands while you are away, and before your eyes: a war band that is left alone at the fire takes the place. The two capitals never fall. The map (**M**) shows who holds what.
- Hire a companion from the Adventurers' Guild (the guild tab's button): one guild member walks with you out in the world.

## Traditions (F9)
- Thirteen traditions, each with its own mastery level (to 40), branches of passive and active skills. Four are open from the start (the Twin Soul for two weapons, the Colossus for heavy blows, the Endless Wanderer for travel, the Master Artificer for forging) and grow with milestones. Nine are secret: fight with bare hands, kill unseen, read old writings, tame beasts... and someone will come to find you with a questline of their own, with duels, choices and, for the Empty Hand, an Oath that sets your weapons aside.
- Learning a skill is free once you meet its needs. Passives always work; equip four active skills on **F5–F8**. Magic (keys 1–5) and your character level are separate.
- A house you own shows your Titan trophies, the weapons in your Vault on a rack and the banner of the crown you are sworn to; its garden can be harvested every 20 minutes, and its bed leaves you Well Rested. The Treasury's coins pile up beside its keeper.

## Powers (F9)
- **71 powers** in six groups: Fists, Elements, Body, Speed and Shadow, Hunter, and Missions. Open them with **F9** (the Powers tab beside Traditions) or the **Powers** button in your inventory.
- **Power EXP:** all the EXP you earn also goes into a purse of its own. Spending it never costs you a level or a skill point. An older character starts with a quarter of the EXP they have earned.
- **Four slots:** a power works only while it sits in one. Passive ones work by themselves; use the others with **Left Alt** and **1–4** (you can move that key in Options). You can't change them while a foe is after you.
- **They multiply each other:** the page shows what your blows do now and at their best, up to 40 times. Bare hands with the right four is a way to play the whole game.
- **Ranks:** five for each power. Ranks 2 to 5 cost 1, 2, 4 and 8 times its price.
- **Mission powers** can't be bought. Each has its own task, shown on its page. Two powers are secret: you only get a hint.
- **17 fusions:** some pairs change each other when both are equipped. They stay **???** until you find them.

## Gathering and building
- Out in the wilds, hold attack on a bush, pebbles or a fallen log to gather by hand, on a tree with a Hatchet, on a rock or an ore vein (coloured flecks) with a Pickaxe; look down at grass with a Sickle (fiber) or a Shovel (clay and sand). Everything grows back after a while. What you gather falls to the ground and flies to you. Every save starts with a Flint Hatchet and a Flint Pickaxe; the tool belt beside the hotbar shows their wear.
- **B** opens the Build page: your Build Stash, better tools (Flint, Copper, Iron, Steel, Mythril, Arcane), refining (planks at a Workbench, bricks at a Stonecutter, ingots and glass at a Smelter), repairs, and 28 pieces in six tiers. Choose a piece to build it: click to place, R turns it, [ and ] change the piece, T the tier, hold right click to take one down (half its cost back), G opens doors. B or Esc leaves build mode.
- Your stations work: a Storage Chest (27 items), a Crafting Table (the forge), an Anvil (repairs), a Garden Plot (Flax, Reeds, Saplings), a Trophy Stand and a Bed (Well Rested; you can travel back to it, and if you die in the wilds you wake there).
- The Wand Shop sells Quarrystone (Stonecall) and Heartwood (Woodsplitter) gems that gather at range; the Earthheart (Earthshaper, 3 by 3) is found only on bosses out in the wilds.
- Gathering and Building levels show on the Level Up page; Building opens the higher tiers and makes pieces cheaper.

## Orrin's Silence
- Far east, past the Wyrmreach and the Yornlands, is a country built for something a hundred times your size: the Footfall Plain, the Standing Court, the Ribfields and the Leaning Sea (levels 60 to 104). Its wonders show from far off: sixteen figures in two rows, the Hollow Stair, a ribcage and its skull, the Unfinished Wall, towers fallen into the sea, and the Helm. You can't walk through them, but you can fly over.
- Striders walk over you, Skywhales drift overhead, Stonebacks are hills you can climb, and on the plain Burrowers come up under anyone who stays on the ground.
- The Measurers live by the Helm: Surveyor-Prime Halewyn starts **The Ninth Name**, Chainman Orrel pays for figures (the top of the Stair, four towers from the water, a Stoneback) and Quartermaster Bede sells supplies. The story leads into three dungeons (in at the fallen statue's neck, under the Stair's first step, and through the Wall's middle gate), to the Burrower Queen and the Warden of the Wall, and at last to the Lowered Hand, where Ysolde asks what you want done with the ninth name. There are three endings.

## The Chained King and the lamp
- In the Sunscorch Desert, the upper half of a stone king taller than the clouds is sunk in the mountains, bound by six iron chains: **Vaseshamel, the Chained King**. He shouts at you as if you were his servant, and near him you will see gold that isn't there.
- One of the seven mountains around him is hollow. Find the gap between the boulders and the dark tunnel, and inside is a brass lamp. Rub it: **Yusoshi** comes out. Type a wish in your own words. He tells you what he can do and what it costs (small wishes are free, big ones cost coins or a task), and nothing happens until you agree. Three wishes, and one comes back every three days. He won't grant forever, more wishes or someone else's heart, and there are a few wishes he has been waiting for someone to make.

## The Eleventh Divinity
- By Lefisha's shrine in Aldmoor there is a ring of eleven marks. Once you have seen enough of the world (level 20, a legendary place, or eight places explored), one of them is warm, and stairs go down to **the Sanctum of Eleven**.
- Through its altar you step into the ten Gods' domains. Break two ward stones, beat the guardian, open the prison: Lefisha first, then any seven of the other nine. Recover the memories at the Last Horizon, find the Origin Heart deep in the Worldroot Depths, and begin **the Divine Covenant**: hold the Sanctum through three waves, and Harishmal comes back.
- After that he walks with you (five ways to fight), you build the **Haven of the Forsaken** with coins and divine shards, wear mantles, sit with the Council, help Harishmal and Lefisha home, face the Null King, and make the Final Covenant.

## The Wyrmreach
- The far north-east is dragon country: twelve kinds (Ember, Rime, Storm, Earth, Venom, Shadow, Tide, Wind, Crystal, Magma, Bone and Sun), young, grown and elder, more and older the further north you go. The land has its own 25 materials, scales, fangs, hearts, breath and plumes.
- **Anelse**, a stone angel, holds the Last Light in her nest. Pull it out and she wakes: beat her within ten minutes and it's yours. Run or fall and it goes back to her hands.
- **The four God Dragons** sleep in their nests: Astraveth (space), Chronavar (time), Aurumvex (wealth) and Regnathar (the ruler). They speak to you when you come near. Fight one for its fang (it never rises again), or bring it 30 divine materials (Legendary or better, from the Celestial Heights or the Wyrmreach) and do its ten tasks for its gift: **Z** steps 25 tiles through space, **X** slows time around you, a sixth of what you spend comes back, or you can **tame dragons** (weaken one below a third of its health and press G beside it).

## Getting about
- **Coach posts** stand outside every realm (Aldmoor's is by the West Gate). The coachmaster takes you by road to any post you've found; press **G** to get down early. Buy **your own wagon** (2,500 coins) for no fares, better axles and a bigger bed, and carry **cargo** between posts for pay.
- **Portals:** a carved waystone at every post, ancient arches in the wilds and hidden one-way arches. Wake one once for a fee and it joins your **Portal Directory**. Set your own **portal stone** anywhere from the Movement page (1,500 coins).
- **Boats:** landings on lake shores sell a rowboat, sailing boat or cog. **W** rows and the mouse steers; run onto a shore or press **G** to step out, and the boat waits there. **Ferries** run between landings you've visited across the same water (free if you own a cog).
- **Cable lifts** carry you high over the broken and frozen lands, and the **Old Line**'s minecarts roll between halts all over the world.
- **Trading caravans** wander the roads and sell traversal gear wherever you meet them.

## Skills, stamina and mana
- **EXP and levels:** monsters give EXP (stronger ones give much more, bosses ten times). Each level gives 2 skill points.
- **Twelve skills, up to 150 each:** Vigor, Mind, Endurance, Dexterity, Intelligence, Faith, Luck, Strength, Agility, Arcane, Charisma and Taming, plus Smithing for the Crafting Table. Spend points on the **Level Up** page (the button at the top of the inventory). You can unlearn them all for coins.
- **Stamina:** swings, rolls and sprinting use it. Run dry and you're out of breath until a quarter comes back.
- **Mana:** spell weapons (staves, tomes, rods, beams, auras) use mana and grow with Intelligence. Every spell you cast makes your magic a little stronger.
- **Death:** everything in your pack, hotbar, pouch and purse stays where you fell. You wake in Aldmoor, and you have 10 minutes of play (a pause or an evening away doesn't count) to get back and pick it up. On the first three floors of the Depths you keep your coins (`data/start.json`). Worn gear, skills, the Vault and the Treasury are never lost.
- Things dropped on the ground fade after 10 minutes.

## Wands and spells
- **Gemstones** (Ruby, Sapphire, Topaz, Emerald and eight more) each teach one spell. Common and Uncommon gems teach the first, Rare and Epic the second, and Legendary or rarer the strongest. Gems no longer go into weapons.
- **Wands** come in eight woods, Willow to Worldtree, with 1 to 5 gem slots. **Hold a wand and press 1–5** to cast its spells with mana. A bar over the hotbar shows each spell and its cooldown.
- **Orsolya's Wand Shop**, on the road in from Aldmoor's West Gate, sells wands and gems (up to Epic). Its **magic anvil** sets gems into wands or takes them out, and crafts wands from 3 wand-wood and 1 spell core of the same rarity. Both drop from monsters everywhere.
- Older saves: gems that were in weapons come out into your pack.

## The Forge
The Crafting Table in Aldmoor opens **the Forge** (the old table is one click away).
- Every material has real properties: hardness, durability, weight, flexibility, magical conductivity, reinforcement strength, purity and stability.
- Ten steps: choose what to make and a **blueprint** (34 of them: swords, axes, hammers, spears, bows, staves, wands, helmets, chestpieces, leggings, boots and shields), choose a material for each part, **prepare** them, **shape the metal at the anvil** (keep it glowing, then five strikes in the gold), reinforce, enchant with a gemstone or elemental material, finish and name it, inspect, and forge.
- Nothing is random: your materials, preparation, Smithing and anvil work decide the result. Forging (and repairing) raises your Smithing.
- **Crafts:** at Smithing 10 choose a specialization (Bladesmith, Weaponsmith, Bowyer, Armorer or Runesmith), and a second at 25. Each makes its kind of work better and unlocks two designs only a specialist can make.
- **Synergies:** some materials become something more together (Spellsteel, Gilded Edge, Wyrmforged and nine others). They're discoveries, kept in the **forging journal** with hints for the ones still to find.
- **The great forges:** six of them out in the lands (the Emberheart Forge in the Burning Wastes, the Frostforge, the Starforge, the Wyrmfire Forge, the Heartwood Forge, the Sunglass Forge), and sometimes an Ancient Dwarven Forge deep in the Depths. Forge there for their bonuses.
- **Master Brandt** stands by the forge in Aldmoor with nine lessons for an apprentice.
- **The Weaponsmith and the Armorer** in Aldmoor sell forged goods (new each day), mend things for coins, and let you use their forges.
- **Wear:** forged weapons wear as they strike and forged armour as you're hurt. At zero they're broken and work at half strength until you **repair** them at the forge with their own kind of material.

## Settings
Press **Esc** in game (or **Settings** on the title screen) for:
- Graphics quality (Low, Medium, High or Ultra).
- Size of menus and text (60% to 125%). They already grow with your screen by themselves.
- Field of view, sensitivity, view distance, brightness, weapon size, music volume and sound volume.
- Switches for invert look, head bob, screen shake, damage numbers, minimap, crosshair, FPS counter, soundtrack, keep inventory, fullscreen and V-Sync.

## Map of the lands
Press **M** for the whole world: every land, kingdom, Titan, lair, stronghold, cave, ruin and house. Drag to look around and scroll to zoom. Click a house you've claimed to travel home (not in the middle of a fight, and only up in the world).

## The wild lands
Leave Aldmoor by the West Gate. The world around it streams in as you walk: the Grassy Plains first, then the Whispering Forest to the west, Frostreach to the north, the Burning Wastes to the south, and lands beyond. Monsters there are as strong as the land's level. Walk into a lake to swim. Days pass (8 minutes each), the weather changes with the land, and rabbits, deer, birds and fish live out there. Walk back through the gate to go home.

## Kingdoms
Roads lead from Aldmoor's West Gate to five kingdoms, one in each land. Speak with a ruler (or King Aldric in Aldmoor's plaza) to pledge your sword, donate, take royal tasks and follow the realm's affairs.

## Titans and great bosses
Eighteen Titans wait in arenas of standing stones across the lands. Come close and one wakes with its horde, roaring every few seconds to heal them. Beat it for rare loot (it returns an hour later). Near Aldmoor, roads lead to the Goblin Warcamp (100 goblins and their king), Uzgar's Stockade, the Dragon's Crags and the Devil's Pit.

## The Yornlands
Far to the south-east, chasms split the land into plateaus joined by bridges. A yorn, the shepherds say, is an old wound that aches before bad weather. Nothing worth burning grows there, and a yornheart, the heart of an old Leviathan in its cocoon, keeps a camp warm for a year: that is what two crowns fight over from ten strongholds. A cocoon opens after about seven days. Break it first for its yornheart, or meet what climbs out: one of six **Great Beasts** (Thornmaw, Glasswing, the Hollow Matriarch, the Riftcaller, the Ashen Strider and Duskmane), one at a time, that walks from plateau to plateau and empties the strongholds in its way until somebody kills it. Duskmane can be tamed when it is nearly beaten, and then it carries you. The land's own beasts climb over the edge now and then. Climb down a ladder (**G**) to hunt in the chasms, where the Chasmborn are, whatever fell in and was not looked for, and where Chasm Leviathans prowl.

## Caves, ruins and houses
Every land has caves (walk into the tunnel to go in, and take the stairs back out), ancient ruins whose chests are watched by guardians, and houses you can claim. A claimed house's chest opens your Vault, and its bed lets you sleep till morning or nightfall.

## Guild, journal, achievements and bestiary
Guild Masters in Aldmoor's Market Row and in every kingdom have a quest board: slay, hunt, gather, bounties, bandit camps, bosses and Leviathans, for coins, guild points and items. Ranks run F to S, and each rank makes you stronger and richer. Press J for your journal, achievements and the bestiary.

## Multiplayer
Press **N** in game. One player chooses **Host a game**. The others type the host's address (for example `192.168.1.20`, or `192.168.1.20:47800`) and press **Join**.
- On the same Wi-Fi, use the address the host's menu shows.
- To play over the internet, the host forwards **UDP port 47800** on their router.
- Press **Y** to chat.
- Each player fights their own monsters. You see each other in Aldmoor and the wild lands, and "Go to" in the menu takes you to a friend.

## Crafting
Materials drop from monsters, bosses and chests in the Depths and go into your Pouch (see it in the inventory). At the Crafting Table in Aldmoor, press **Old Crafting Table** and forge a Head, Guard, Grip and Charms from them (mix up to 3 per part and draw each part), then assemble a weapon and share out its stat points. Press **Guide** at the table for every material. Raise Smithing on the Level Up page to work rarer materials.

## Aldmoor
New games start in Aldmoor. Walk up to a keeper and press **G**: the Merchant, Enchanter, Gambler, Royal Treasury, Hall of Trophies, the Vault, the Crafting Table, the Material Trader, and the Stair-Keep down into the Depths. The elevator in the Depths can take you back up.

## Saves
The game saves to 5 slots on its own: when you change floors, every minute, when you close your inventory, and when you quit. Press **Esc**, then **Save & quit to title**, to save and go back to the title screen. If you die you wake in Aldmoor (see **Death** above).

Save files are in `%APPDATA%\Godot\app_userdata\Creator's Lemonade` on Windows.

### Bringing over saves from the old Electron version
1. Close the old game.
2. Install Node.js (nodejs.org), then in this project's `tools` folder run:
   ```
   npm install
   node export_electron_save.js
   ```
   This reads the old game's saves from `%APPDATA%\Forgeborn Depths\Local Storage\leveldb` (it only reads a copy and never changes them). It writes `import.json` into the Godot game's save folder.
3. Start the Godot game and press **Import old saves** on the title screen.

Your runs (floor, coins, weapons with their gems and enchantments, Armor Sack, pack), Vaults, best floors and creature codex come over. Slots you already use in the Godot version are left alone.

## The art
The game uses the original's own art: Blender-baked stone, timber, plaster, roofs and ground with bump and shine maps, the 34 weapon models in your hands, cloth, leather and metal on people, a picture for every weapon and piece of gear, flames on the torches and the painted moon. It's all in the `art` folder. `tools/extract_art.py` rebuilds it from the Electron build. Low and Medium quality leave out the bump maps for speed.

## Music
The soundtrack is 82 songs written for this game (December 2026), brighter in towns and the wild and tense in fights. They are in the `music` folder; `data/soundtrack.json` says which songs play for which mood. The game picks songs by mood: town by day or night, each land, caves, the Depths, fights, bosses, each Titan's own theme, victory and defeat. Songs cross-fade between moods. Turn the soundtrack off or change its volume in Settings.

## Export to Windows
1. Open the project in Godot 4.5.1 and go to **Project > Export**. The **Windows Desktop** preset is already set up.
2. If Godot says export templates are missing, click **Manage Export Templates**, then **Download and Install**.
3. Click **Export Project**. Untick **Export With Debug** for the release build, and save it as `Creators Lemonade.exe`.

You get `Creators Lemonade.exe` and `Creators Lemonade.pck` (most of the size is art and music); keep the two together. GitHub can build it too: **Actions > Windows build > Run workflow** puts a zip on the Releases page. Your saves are kept in `%APPDATA%\Godot\app_userdata\Creator's Lemonade`.

See `PORT_PLAN.md` for what's ported and what's next.
