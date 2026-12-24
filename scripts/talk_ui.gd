class_name TalkUI
extends Control
## The chat window (port of t5open / t5head / t5line / t5chips / t5send / t5giftUI) and the first-time
## introductions (RINTRO): the first time you use a station, its keeper tells you what they do in a few
## short pages. Press T near anyone to talk: type anything and press Enter, tap a suggestion, give them
## something, or leave. Esc closes it.

const INTRO := {
	"king": ["King Aldric", ["\"Sir Knight! I am Aldric, King of Aldmoor.\"", "Your oath: go down into the Forgeborn Depths under the Stair-Keep and clear as deep as you can. I keep track of the deepest floor you reach.", "I also speak for Aldmoor among the six kingdoms. Pledge to one, and its ruler will set you royal tasks.", "Past the West Gate lie the wild lands. The whole world is yours to explore."]],
	"bank": ["The Royal Steward", ["\"I keep the crown's treasury, and yours.\"", "Coins you deposit here are safe, whatever happens to you down in the dungeon.", "Withdraw them any time you are in Aldmoor. The Vault beside the castle wall keeps your things the same way."]],
	"stairs": ["The Stair-Keep's warden", ["\"The way down starts here.\"", "The Forgeborn Depths: floor after floor, each harder than the last.", "Every floor has a guardian behind locked doors, and every 5th floor a boss. Pick any floor up to the deepest you have reached."]],
	"shop": ["The Merchant", ["\"Gear for sale, and I buy too!\"", "My stock changes now and then, with a few special deals each time.", "Sell me what you do not need for coins."]],
	"gamble": ["The Gambler", ["\"Feeling lucky?\"", "Pay coins for a random prize: coins, gear, anything at all. Sometimes you win big. Sometimes you do not."]],
	"enchant": ["The Enchanter", ["\"Bring me a weapon, and I will bind a power into its edge.\"", "Enchantments add effects to your weapon's hits, like burning, freezing or poisoning the foes it strikes."]],
	"craft": ["The Forge", ["Build weapons and armour from the materials you gather.", "Pick a blueprint, lay in your materials, and work the hammer in time. Better work makes better gear.", "Materials drop from monsters and chests, and lie around the world. Rarer materials make stronger things."]],
	"mtrade": ["The Material Trader", ["\"Wood, stone, gel... I buy and sell them all.\"", "Sell materials you have too many of, or buy the ones you are missing for a recipe."]],
	"guild": ["The Guild Master", ["\"Welcome to the Adventurers' Guild!\"", "The board has quests: bounties, hunts and deliveries, ranked by difficulty. Take one, finish it, and come back to collect.", "Every quest earns guild points. Points raise your rank, and higher ranks unlock harder quests and better rewards."]],
	"wshop": ["Orsolya the Wandwright", ["\"Gems teach spells now, and a wand casts them.\"", "Set gems in a wand and you can cast what they know with the number keys, 1 to 5.", "I sell wands, and the Magic Anvil beside me makes new ones from what you bring."]],
	"wsmith": ["Hagen Ironhand", ["\"Forged steel, honestly priced.\"", "I sell weapons from my own forge, mend yours when they wear, and you can use my forge too."]],
	"armorer": ["Osric Mailwright", ["\"Armour that is made, not found.\"", "Helms, chestpieces, legs and boots from my forge. I mend worn armour as well."]],
	"brandt": ["Master Brandt", ["\"Hm. Another one who wants to learn the hammer.\"", "I teach smithing in lessons. Do what I ask at the Forge, and come back. Each lesson pays, and makes you better."]],
	"stable": ["Wenna the Stablemaster", ["\"Every rider needs a stable.\"", "I build stables for the creatures you tame out in the world. Walk up to one, leap on, and stay on.", "I keep the breeding pen as well, and I have a few pets looking for a home."]],
	"trophies": ["The Keeper of Trophies", ["\"Every boss leaves something behind.\"", "Bring me what you take from the great beasts, and it hangs here for good."]],
	"shrine": ["The Shrine of Lefisha", ["People leave coins and flowers here. Lefisha is the goddess of souls.", "Take the vow of her Church, and you may pray here once a day for each of twelve blessings. Which ones she answers depends on your Faith.", "Press {key:talk} here to talk to her. She listens."]],
}

var g
var P := {}              # who you're talking to (a persona)
var chat: RichTextLabel
var input: LineEdit
var head: RichTextLabel
var chips: HFlowContainer
var giftbox: HFlowContainer
var box: PanelContainer
var intro_box: PanelContainer
const INTRO_EXTRA := 110.0   # the intro box's frame padding and Next button, above the page's own height
var intro_txt: RichTextLabel
var intro_pages: Array = []
var intro_i := 0
var intro_then: Callable
var close_t := -1.0
var no_intros := false


func _ready() -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb: StyleBox = UIKit.style("wood")   # the game's dark oak frame (task #30); a flat box if the art is missing
	if sb == null:
		var fb := StyleBoxFlat.new(); fb.bg_color = Color("#1a120cf0"); fb.border_color = Color("#6a5232"); fb.set_border_width_all(2); fb.set_corner_radius_all(8)
		fb.content_margin_left = 12; fb.content_margin_right = 12; fb.content_margin_top = 10; fb.content_margin_bottom = 10
		sb = fb
	# the chat window, bottom right
	box = PanelContainer.new(); box.add_theme_stylebox_override("panel", sb)
	box.anchor_left = 1.0; box.anchor_right = 1.0; box.anchor_top = 1.0; box.anchor_bottom = 1.0
	box.offset_left = -580; box.offset_right = -14; box.offset_top = -580; box.offset_bottom = -14
	add_child(box)
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 6); box.add_child(v)
	head = RichTextLabel.new(); head.bbcode_enabled = true; head.fit_content = true; head.scroll_active = false; head.custom_minimum_size = Vector2(0, 50); v.add_child(head)
	chat = RichTextLabel.new(); chat.bbcode_enabled = true; chat.scroll_following = true; chat.size_flags_vertical = Control.SIZE_EXPAND_FILL; chat.add_theme_font_size_override("normal_font_size", 15)
	v.add_child(chat)
	chips = HFlowContainer.new(); v.add_child(chips)
	giftbox = HFlowContainer.new(); giftbox.visible = false; v.add_child(giftbox)
	var row := HBoxContainer.new(); v.add_child(row)
	input = LineEdit.new(); input.size_flags_horizontal = Control.SIZE_EXPAND_FILL; input.max_length = 200; input.placeholder_text = "Say something..."
	input.text_submitted.connect(func(_t): send())
	row.add_child(input)
	for b in [["Say", send], ["Give", toggle_gifts], ["Leave", close]]:
		var bt := Button.new(); bt.text = b[0]; bt.pressed.connect(b[1]); bt.focus_mode = Control.FOCUS_NONE; row.add_child(bt)
	# the introduction pages, in the middle
	intro_box = PanelContainer.new(); intro_box.add_theme_stylebox_override("panel", sb)
	intro_box.anchor_left = 0.5; intro_box.anchor_right = 0.5; intro_box.anchor_top = 0.5; intro_box.anchor_bottom = 0.5
	# the box grows from the middle to fit its page (task #30): as wide as before, as tall as the words
	intro_box.offset_left = -300; intro_box.offset_right = 300; intro_box.offset_top = -40; intro_box.offset_bottom = 40
	intro_box.grow_horizontal = Control.GROW_DIRECTION_BOTH; intro_box.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(intro_box); intro_box.visible = false
	var iv := VBoxContainer.new(); intro_box.add_child(iv)
	intro_txt = RichTextLabel.new(); intro_txt.bbcode_enabled = true; intro_txt.fit_content = true; intro_txt.scroll_active = false; intro_txt.add_theme_font_size_override("normal_font_size", 17)
	intro_txt.custom_minimum_size = Vector2(552, 60)
	iv.add_child(intro_txt)
	var nb := Button.new(); nb.text = "Next"; nb.pressed.connect(intro_next); iv.add_child(nb)


## shrink the intro box back round a shorter page (it only ever grows by itself); a page too tall for the screen
## keeps the box inside it and scrolls instead
func _fit_intro() -> void:
	var cap := get_viewport_rect().size.y - 80.0 - INTRO_EXTRA   # the most the page itself may take
	var tall := intro_txt.get_content_height() > cap
	intro_txt.fit_content = not tall; intro_txt.scroll_active = tall
	intro_txt.custom_minimum_size = Vector2(552, cap if tall else 60.0)
	intro_box.offset_left = -300; intro_box.offset_right = 300; intro_box.offset_top = -40; intro_box.offset_bottom = 40


func busy() -> bool: return visible


func _process(dt: float) -> void:
	if close_t > 0.0:
		close_t -= dt
		if close_t <= 0.0: close()


func _unhandled_input(e: InputEvent) -> void:
	if not visible: return
	if e is InputEventKey and e.pressed and not e.echo:
		if e.physical_keycode == KEY_ESCAPE:
			if intro_box.visible: intro_end()
			else: close()
			get_viewport().set_input_as_handled()
		elif intro_box.visible and e.physical_keycode in [KEY_ENTER, KEY_SPACE, KEY_G]:
			intro_next(); get_viewport().set_input_as_handled()


func _input(e: InputEvent) -> void:
	# Esc works even while you're typing
	if visible and box.visible and e is InputEventKey and e.pressed and e.physical_keycode == KEY_ESCAPE:
		close(); get_viewport().set_input_as_handled()


func _show() -> void:
	visible = true; mouse_filter = Control.MOUSE_FILTER_STOP
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


# ---------------------------------------------------------------- the first time you use a station

## shows the station's introduction the first time; returns true if it did (then runs `then` when you're done)
func intro(key: String, then: Callable) -> bool:
	if not INTRO.has(key) or no_intros: return false
	if not (g.prog.get("intro") is Dictionary): g.prog.intro = {}
	if g.prog.intro.has(key): return false
	g.prog.intro[key] = true
	intro_pages = INTRO[key][1]; intro_i = 0; intro_then = then
	box.visible = false; intro_box.visible = true
	_intro_draw(INTRO[key][0])
	_show()
	return true


## show some pages (a wedding, the Missing Pages) in the same frame, then run `then`
func pages(title: String, L: Array, then: Callable) -> void:
	intro_pages = L; intro_i = 0; intro_then = then
	box.visible = false; intro_box.visible = true
	_intro_draw(title)
	_show()


func _intro_draw(title := "") -> void:
	if title != "": intro_box.set_meta("title", title)
	intro_txt.text = "[color=#ffcf9a][font_size=24]%s[/font_size][/color]\n\n%s\n\n[color=#8a7a66][font_size=12]%d of %d  ·  %s for more[/font_size][/color]" % [intro_box.get_meta("title"), Final.keys(intro_pages[intro_i]), intro_i + 1, intro_pages.size(), Final.key_name("enter")]
	_fit_intro.call_deferred()


func intro_next() -> void:
	intro_i += 1
	if intro_i >= intro_pages.size(): intro_end()
	else: _intro_draw()


func intro_end() -> void:
	intro_box.visible = false; visible = false; mouse_filter = Control.MOUSE_FILTER_IGNORE
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if intro_then.is_valid(): intro_then.call()


# ---------------------------------------------------------------- talking

func open(who: Dictionary) -> void:
	Talk.setup()
	P = Talk.persona(who.key, who.name, who.get("extra", {}))
	var M := Talk.rel(g, P.key)
	if P.divine and int(M.n) == 0: M.a = maxf(float(M.a), 20.0)
	chat.text = ""; giftbox.visible = false; close_t = -1.0
	box.visible = true; intro_box.visible = false
	input.placeholder_text = "Say something to %s..." % P.first
	_head()
	var r := Talk.reply(g, P, "hello")
	var sg: String = g.people.spouse_gift(P.key) if g.people else ""
	var hi: String = g.yorn.court.hello(P.key)   # the two crowns' people greet you by your standing
	line(P.name, (hi if hi != "" else str(r.text)) + (" " + sg if sg != "" else ""), "npc")
	_chips()
	_show()
	input.grab_focus()
	Sfx.play("coin", -24.0, 0.6)


func close() -> void:
	if not visible: return
	visible = false; mouse_filter = Control.MOUSE_FILTER_IGNORE
	input.release_focus()
	for f in g.people.list: f.hold = false
	if g.people.lounge == null: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	g.save_now()


func _head() -> void:
	var M := Talk.rel(g, P.key)
	var s := Talk.status(M, P)
	var a: float = M.a
	var hearts := clampi(roundi(a / 20.0), 0, 5)
	var hs := ("[color=#7a6a5a]" + "✖".repeat(mini(5, ceili(-a / 20.0))) + "[/color]") if a < 0 else ("[color=#ff6a7a]" + "♥".repeat(hearts) + "[/color][color=#4a3a30]" + "♥".repeat(5 - hearts) + "[/color]")
	var rom := "  [color=#ff9ad8][font_size=12]❀ %d[/font_size][/color]" % roundi(float(M.r)) if float(M.r) > 0 and not P.noRom else ""
	var sc := "#ff8a7a" if a < -15 else ("#7de07d" if a >= 55 else "#e8d8b8")
	head.text = "[font_size=20][color=#ffcf6a]%s[/color][/font_size]  [color=#a89a86]%s[/color]  [color=%s][font_size=12](%s)[/font_size][/color]\n%s%s" % [P.name.left(1).to_upper() + P.name.substr(1), P.job, sc, Talk.STN.get(s, s), hs, rom]


func line(who: String, text: String, k: String) -> void:
	var t := Final.keys(text).replace("[", "(").replace("]", ")")
	t = RegEx.create_from_string("\\*([^*]+)\\*").sub(t, "[i][color=#c8b898]$1[/color][/i]", true)
	match k:
		"me": chat.append_text("[right][color=#e8c890]%s[/color][/right]\n" % t)
		"sys": chat.append_text("[center][color=#c8a0f0]%s[/color][/center]\n" % t)
		_: chat.append_text("[color=#ffcf6a][font_size=12]%s[/font_size][/color]\n%s\n" % [who.left(1).to_upper() + who.substr(1), t])


func _chips() -> void:
	for ch in chips.get_children(): ch.queue_free()
	var M := Talk.rel(g, P.key)
	var others: Array = Talk.people(g).filter(func(q): return q.key != P.key and not q.divine)
	var L: Array = ["How are you?", "What is your name?", "What do you do?", "Any news?", "What do you like?", "Need any help?", "Tell me a joke", "Any advice?",
		"Tell me about " + Talk.p(["the Depths", "dragons", "the King", "Lefisha", "magic", "Aldmoor", "the Chained King"]), "Where do you live?", "What is your dream?", "Goodbye"]
	if not others.is_empty(): L.append("What do you think of %s?" % Talk.p(others).name)
	if float(M.a) >= 45: L.append("Tell me a secret")
	if not P.noRom and float(M.a) >= 25: L.append("You look lovely today")
	var pick: Array = []
	var pw: String = g.powers.mis.ask(P.key) if g.powers.mis else ""   # what they know of a power
	if pw == "": pw = g.yorn.court.ask(P.key)
	if pw != "": pick.append(pw)
	while pick.size() < 5 and not L.is_empty(): pick.append(L.pop_at(Talk.rng.randi() % L.size()))
	for t in pick:
		var b := Button.new(); b.text = t; b.focus_mode = Control.FOCUS_NONE; b.add_theme_font_size_override("font_size", 11)
		if t == pw: b.add_theme_color_override("font_color", Color("#ffe08a"))
		b.pressed.connect(func(): input.text = t; send())
		chips.add_child(b)


func send(t := "") -> void:
	if t == "": t = input.text.strip_edges()
	if t == "" or P.is_empty(): return
	input.text = ""
	line("You", t, "me")
	var r: Dictionary = g.powers.mis.answer(P.key, t) if g.powers.mis else {}
	if r.is_empty(): r = g.yorn.court.answer(P.key, t)
	if r.is_empty(): r = Talk.reply(g, P, t)
	line(P.name, r.text, "npc")
	_head(); _chips()
	if r.get("eng", false): line("", "💍 You are engaged! Say \"let us have the wedding\" when you are ready, or open the People page (%s)." % Final.key_name("people"), "sys")
	if r.get("wedNow", false):
		var key: String = P.key
		close(); g.people.wedding(key); return
	if r.end: close_t = 1.3
	input.grab_focus()


func toggle_gifts() -> void:
	giftbox.visible = not giftbox.visible
	if not giftbox.visible: return
	for ch in giftbox.get_children(): ch.queue_free()
	var pl = g.player
	var opts: Array = []
	for v in [10, 100, 1000]:
		if pl.coins >= v: opts.append(["%d coins" % v, {"t": "coins", "n": v}, Color("#f6cf4e")])
	if pl.potions > 0: opts.append(["Healing potion", {"t": "potion"}, Color("#ff8a8a")])
	var ms: Array = pl.mats.keys().filter(func(k): return int(pl.mats[k]) > 0 and g.craft.MATI.has(k))
	ms.sort_custom(func(a, b): return int(g.craft.MATI[a].rar) > int(g.craft.MATI[b].rar))
	for k in ms.slice(0, 16): opts.append(["%s ×%d" % [g.craft.MATI[k].n, pl.mats[k]], {"t": "mat", "id": k}, ItemDraw.rc(int(g.craft.MATI[k].rar))])
	for it in pl.bag.slice(0, 16):
		if it is Dictionary and not it.get("lock", false): opts.append([DB.full_name(it), {"t": "item", "it": it}, ItemDraw.rc(int(it.get("rar", 0)))])
	if opts.is_empty():
		var l := Label.new(); l.text = "You have nothing to give."; giftbox.add_child(l); return
	for o in opts:
		var b := Button.new(); b.text = o[0]; b.focus_mode = Control.FOCUS_NONE; b.add_theme_font_size_override("font_size", 11); b.add_theme_color_override("font_color", o[2])
		var gf: Dictionary = o[1]; var label: String = RegEx.create_from_string(" ×\\d+$").sub(o[0], "")
		b.pressed.connect(func(): give(gf, label))
		giftbox.add_child(b)


func give(gf: Dictionary, label: String) -> void:
	var r := Talk.give(g, P, gf)
	if r == "": return
	line("You", "*gives %s*" % label, "me")
	line(P.name, r, "npc")
	_head(); giftbox.visible = false
	Sfx.play("coin", -10.0)
