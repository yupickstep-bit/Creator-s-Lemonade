extends Node
## talking to anyone: personalities, reading what you type, replies in their own style, memory of you,
## rudeness and apologies, topics and true facts, rumours, favours and gifts, the chat window, and first-time
## introductions. Run: -- --talktest
var g
var fails = 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1


func frames(n: int) -> void:
	for i in n: await get_tree().process_frame


func _ready() -> void:
	g = get_parent()
	await get_tree().process_frame
	Saves.delete_slot(5)
	g.new_game(5)
	await frames(2)
	var p = g.player
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	g.prog.erase("rel"); g.prog.erase("intro")
	Talk.setup()
	check(Talk.D.T5TOP.size() > 30 and Talk.D.SYM.size() > 200 and Talk.RX.intents.size() > 30, "the phrase banks, topics and patterns load (%d phrases, %d topics, %d patterns)" % [Talk.D.SYM.size(), Talk.D.T5TOP.size(), Talk.RX.intents.size()])
	var mar = Talk.persona("n:Martha the Baker", "Martha the Baker")
	check(mar.sty == "folksy" and mar.job == "the baker" and mar.first == "Martha" and "food" in mar.likes, "Martha the Baker is folksy and loves food")
	var a1 = Talk.persona("test:x1", "Edda Vane"); Talk.CACHE.erase("test:x1")
	var a2 = Talk.persona("test:x1", "Edda Vane")
	check(a1.food == a2.food and a1.sty == a2.sty and a1.likes == a2.likes, "a stranger's personality is always the same (%s, loves %s)" % [a2.sty, ", ".join(a2.likes)])
	# reading what you typed
	var R = Talk.parse("Hi! My name is Arlo and I really like fishing. I'm so tired.", [])
	check(R.I.has("greet") and R.name == "arlo" and R.like == "fishing" and R.feel == "tired", "reading: a greeting, your name, what you like, how you feel")
	check(Talk.fix(Talk.norm("tell me about the dragn")).contains("dragon"), "typos are forgiven (dragn → dragon)")
	check(Talk.tidy("hello there , a apple.  yes") == "Hello there, an apple. Yes", "tidying: " + Talk.tidy("hello there , a apple.  yes"))
	# talking
	var P = Talk.persona("n:the Merchant", "the Merchant")
	var M = Talk.rel(g, P.key)
	var r = Talk.reply(g, P, "hello")
	check(r.text.length() > 3 and M.n == 1, "meeting the Merchant: \"%s\"" % r.text)
	r = Talk.reply(g, P, "My name is Arlo")
	check(Talk.st(g).pf.get("name", "") == "Arlo" and M.kn == 1, "telling them your name: \"%s\"" % r.text)
	r = Talk.reply(g, P, "what do you do?")
	check(r.text.length() > 3, "asking what they do: \"%s\"" % r.text)
	r = Talk.reply(g, P, "what do you think about dragons?")
	check(M.get("lt", "") != "" and r.text.length() > 3, "a topic (%s): \"%s\"" % [M.get("lt", ""), r.text])
	var a0: float = M.a
	r = Talk.reply(g, P, "you are stupid and ugly")
	check(M.a < a0 and M.ins == 1, "an insult hurts (%.0f → %.0f): \"%s\"" % [a0, M.a, r.text])
	var a3: float = M.a
	r = Talk.reply(g, P, "I am sorry")
	check(M.a > a3, "an apology helps: \"%s\"" % r.text)
	r = Talk.reply(g, P, "any news?")
	check(r.text.length() > 10, "rumours: \"%s\"" % r.text)
	r = Talk.reply(g, P, "can you give me some advice?")
	check(r.text.length() > 10, "advice: \"%s\"" % r.text)
	r = Talk.reply(g, P, "tell me a joke")
	check(r.text.length() > 10, "a joke: \"%s\"" % r.text)
	# talking alone can only do so much in a day
	for i in 10: Talk.reply(g, P, "you are wonderful and so wise")
	check(M.dg <= 12.0, "talking alone can only win so much friendship a day (%.0f)" % M.dg)
	# favours and gifts
	M.want = null
	var got = false
	for i in 6:
		Talk.reply(g, P, "do you need any help?")
		if M.get("want") != null: got = true; break
	check(got and g.craft.MATI.has(M.want), "a favour: they want %s" % Talk.mat_name(g, M.want))
	if got:
		p.mats[M.want] = 1
		var aw: float = M.a; var cw: int = p.coins
		var gt = Talk.give(g, P, {"t": "mat", "id": M.want})
		check(M.a >= aw + 12.0 - 0.01 or M.a >= 100.0, "bringing it means a lot: \"%s\"" % gt)
		check(p.coins > cw and M.get("want") == null, "and they reward you")
	p.coins = 5000
	var P2 = Talk.persona("n:the Gambler", "the Gambler")
	var M2 = Talk.rel(g, P2.key)
	var c0: int = p.coins
	var gt2 = Talk.give(g, P2, {"t": "coins", "n": 100})
	check(p.coins == c0 - 100 and M2.a > 0, "a gift of coins: \"%s\"" % gt2)
	check(Talk.give(g, P2, {"t": "coins", "n": 999999}) == "", "you can't give what you don't have")
	# the King won't be wooed
	var K = Talk.persona("n:King Aldric", "King Aldric")
	r = Talk.reply(g, K, "you are so beautiful, kiss me")
	check(Talk.rel(g, K.key).st == "" and r.text.length() > 3, "the King declines your advances: \"%s\"" % r.text)
	check(Talk.status(M, P) != "", "how you stand: %s" % Talk.STN[Talk.status(M, P)])
	# the window and introductions in Aldmoor
	var shop
	for s in g.town.stations: if s.key == "shop": shop = s
	p.x = shop.x; p.z = shop.z   # your spot inside the shop, by the door (keepers work indoors)
	await frames(2)
	var tt = g.talk_target()
	check(tt != null and tt.name == "the Merchant", "near the Merchant: [T] talk")
	g.talk_open()
	await frames(2)
	check(g.talk_ui.visible and g.talk_ui.chat.get_parsed_text().length() > 5, "the chat window opens and they speak first")
	g.talk_ui.send("how are you?")
	await frames(2)
	check(g.talk_ui.chat.get_parsed_text().contains("how are you?"), "you type, they answer")
	g.talk_ui.toggle_gifts()
	check(g.talk_ui.giftbox.get_child_count() > 0, "the Give list")
	g.talk_ui.close()
	check(not g.talk_ui.visible, "Leave closes it")
	g.interact()
	await frames(1)
	check(g.talk_ui.visible and g.talk_ui.intro_box.visible and not g.stations.visible, "the first time at a station, its keeper tells you what they do")
	g.talk_ui.intro_end()
	await frames(1)
	check(g.stations.visible and g.stations.mode == "shop", "then the shop opens")
	g.stations.close()
	g.interact()
	await frames(1)
	check(not g.talk_ui.visible and g.stations.visible, "after that, it opens straight away")
	g.stations.close()
	# it saves
	g.save_now()
	var prg := Saves.load_prog(5)
	check(prg.get("rel", {}).get("r", {}).has("n:the Merchant") and prg.rel.pf.get("name", "") == "Arlo" and prg.get("intro", {}).has("shop"), "everyone's memory of you saves with your character")
	Saves.delete_slot(5)
	print("TALKTEST ", "OK" if fails == 0 else "FAILED", " (%d failed)" % fails)
	get_tree().quit()
