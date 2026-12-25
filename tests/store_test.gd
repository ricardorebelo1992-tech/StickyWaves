extends SceneTree
## Headless test for the Bookshop till (Store) and the rewarded-ads counter (Ads):
## buying, earning outfits from bosses, equipping, and the daily ad caps.
## Saving is off in headless runs, so no files are touched.
## Run: godot --headless --fixed-fps 60 -s res://tests/store_test.gd

var _failures := 0
var _frame := 0


func _check(ok: bool, what: String) -> void:
	print(("  ok    " if ok else "  FAIL  ") + what)
	if not ok:
		_failures += 1


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 2:
		_run()
		print("TESTS ", "PASSED" if _failures == 0 else "FAILED (%d)" % _failures)
		quit(0 if _failures == 0 else 1)
	return false


func _run() -> void:
	var store := root.get_node("Store")
	var ads := root.get_node("Ads")
	var gs := root.get_node("GameState")
	var sb := root.get_node("Sketchbook")
	print("Store:")
	_check(not store.enabled and not ads.enabled, "Store and Ads don't save in headless runs")
	_check(store.test_mode(), "the store is in test mode (no real billing yet)")
	store.reset_for_tests()
	_check(store.owns("black") and not store.owns("red"), "the Pencil (black ink) is always owned, other inks aren't")
	_check(not store.studio_pro(), "a fresh till has no Doodle Studio Pro")

	var bought := []
	var on_buy := func(pid: String) -> void: bought.append(pid)
	store.purchased.connect(on_buy)
	store.buy("supporter_pack")
	_check(bought == ["supporter_pack"], "buying fires `purchased`")
	_check(store.owns("supporter_pack") and store.studio_pro() and store.owns("golden_crown") and store.owns("gold"),
		"the Supporter Pack grants Studio Pro, the Golden Crown and Gold Ink")
	var before: int = store.owned.size()
	store.buy("tip")
	_check(bought.size() == 2 and bought[1] == "tip", "a tip goes through")
	_check(store.owned.size() == before and not store.owns("tip"), "a tip grants nothing and isn't owned")
	store.buy("no_such_product")
	_check(bought.size() == 2, "an unknown product can't be bought")
	store.purchased.disconnect(on_buy)

	print("Earning:")
	var earned := []
	var on_earn := func(ids: Array) -> void: earned.append(ids)
	store.earned.connect(on_earn)
	var got: Array = store.earn_for_boss("ink_kraken")
	_check(got == ["pirate_hat"] and store.owns("pirate_hat"), "beating the Ink Kraken earns the Pirate Hat")
	_check(store.earn_for_boss("ink_kraken").is_empty(), "the Pirate Hat is only earned once")
	_check(earned.size() == 1, "`earned` fires once, only when something new is given")
	_check(store.earn_for_boss("not_a_boss").is_empty(), "an unknown boss earns nothing")
	store.earned.disconnect(on_earn)

	print("Equipping:")
	store.equip("outfit", "wizard_hat")
	_check(store.equipped["head"] == "", "can't wear an outfit you don't own")
	store.equip("ink", "red")
	_check(store.equipped["ink"] == "black", "can't use an ink you don't own")
	store.equip("outfit", "pirate_hat")
	_check(store.equipped["head"] == "pirate_hat", "wearing an owned outfit puts it in its slot")
	store.equip("outfit", "gold")
	_check(store.equipped["head"] == "pirate_hat", "an ink can't go in the outfit slot")
	store.equip("body", "pirate_hat")
	_check(store.equipped["body"] == "", "a hat can't go in the body slot")
	store.equip("ink", "golden_crown")
	_check(store.equipped["ink"] == "black", "an outfit can't go in the ink slot")
	store.equip("ink", "studio_pro")
	_check(store.equipped["ink"] == "black", "an unlock can't be worn as an ink")
	store.equip("hat_rack", "pirate_hat")
	_check(not store.equipped.has("hat_rack"), "an unknown slot is refused")
	store.equip("ink", "gold")
	_check(store.equipped["ink"] == "gold", "using owned Gold Ink")
	store.equip("ink", "")
	_check(store.equipped["ink"] == "black", "clearing the ink goes back to the Pencil")
	store.equip("outfit", "")
	_check(store.equipped["head"] == "", "equipping outfit \"\" takes it off")
	store.restore_purchases()
	_check(store.owns("supporter_pack"), "restore_purchases is a no-op in test mode")

	print("Slots and sets:")
	store.reset_for_tests()
	var slots_ok := true
	for o: Dictionary in store.data.get("outfits", []):
		slots_ok = slots_ok and String(o.get("slot", "")) in ["head", "body", "legs"]
	_check(slots_ok, "every outfit has a head, body or legs slot")
	var sets_ok := true
	for st: Dictionary in store.data.get("sets", []):
		var p: Dictionary = store.product(String(st.get("product", "")))
		sets_ok = sets_ok and is_equal_approx(float(p.get("price_eur", 0)), 1.99) and (p.get("grants", []) as Array).size() == 3
		for slot: String in ["head", "body", "legs"]:
			sets_ok = sets_ok and store.slot_of(String(st[slot])) == slot
	_check(sets_ok and (store.data.get("sets", []) as Array).size() >= 6, "every set has one piece per slot and costs 1.99")
	store.buy("set_santa")
	_check(store.owns("santa_hat_beard") and store.owns("santa_coat") and store.owns("santa_boots") and store.set_owned("santa"),
		"buying the Santa set grants all 3 pieces")
	_check(not store.set_owned("police"), "other sets stay unowned")
	store.buy("set_robber")
	store.buy("outfit_police_shoes")
	_check(store.owns("police_shoes") and not store.owns("police_cap"), "a single piece can be bought on its own")
	store.equip("head", "santa_hat_beard")
	store.equip("body", "robber_stripes")
	store.equip("legs", "police_shoes")
	_check(store.worn() == ["santa_hat_beard", "robber_stripes", "police_shoes"], "mixing Santa's head, the Robber's body and the Police legs")
	store.toggle_wear("robber_stripes")
	_check(store.equipped["body"] == "" and store.equipped["head"] == "santa_hat_beard", "tapping the worn piece takes only it off")
	store.toggle_wear("robber_stripes")
	_check(store.equipped["body"] == "robber_stripes", "tapping it again puts it back on")
	store.equip("outfit", "santa_coat")
	_check(store.worn() == ["santa_hat_beard", "santa_coat", "police_shoes"], "equip(\"outfit\", id) swaps just that piece's slot")
	store.wear_set("robber")
	_check(store.worn() == ["robber_mask", "robber_stripes", "robber_sneakers"], "wear_set puts on the whole set")
	store.equip("legs", "robber_mask")
	_check(store.equipped["legs"] == "robber_sneakers", "a head piece can't go on the legs")

	print("Old saves:")
	store.reset_for_tests()
	store.apply_save({"owned": ["outfit_top_hat", "top_hat", "red"], "equipped": {"outfit": "top_hat", "ink": "red"}})
	_check(store.equipped["head"] == "top_hat" and store.equipped["ink"] == "red" and store.equipped["body"] == "",
		"an old single-outfit save wears its hat on the head")
	store.reset_for_tests()
	store.apply_save({"owned": ["napkin_bib"], "equipped": {"outfit": "napkin_bib"}})
	_check(store.equipped["body"] == "napkin_bib" and store.equipped["head"] == "", "an old save's bib goes on the body")
	store.reset_for_tests()
	store.apply_save({"owned": [], "equipped": {"outfit": "top_hat", "head": "wizard_hat"}})
	_check(store.worn().is_empty(), "an old save can't wear what it doesn't own")
	store.reset_for_tests()
	store.apply_save({"owned": ["santa_coat", "jeans"], "equipped": {"head": "", "body": "santa_coat", "legs": "jeans", "ink": "black"}})
	_check(store.worn() == ["santa_coat", "jeans"], "a new save keeps its three slots")

	print("Showcase:")
	var day := 20811
	var a: Array = store.showcase(day)
	var b: Array = store.showcase(day)
	_check(a == b, "the showcase is the same all day")
	_check(a.size() == 10, "10 things in the showcase")
	var keys := {}
	var n_sets := 0
	var earn_in := false
	for e: Dictionary in a:
		keys[String(e["kind"]) + ":" + String(e["id"])] = true
		if e["kind"] == "set":
			n_sets += 1
		elif String(store.outfit(String(e["id"])).get("source", "")) != "shop":
			earn_in = true
	_check(keys.size() == 10, "all 10 are different")
	_check(n_sets == 3, "3 sets and 7 single pieces")
	_check(not earn_in, "no boss or supporter outfit is for sale")
	_check(store.showcase(day + 1) != a, "the next day shows something else")
	var seen := {}
	for k in 6:
		for e: Dictionary in store.showcase(day + k):
			seen[String(e["id"])] = true
	var every := true
	for id: String in store.shop_pieces():
		every = every and seen.has(id)
	for id: String in store.shop_sets():
		every = every and seen.has(id)
	_check(every, "every shop item comes round within 6 days (%d pieces, %d sets)" % [store.shop_pieces().size(), store.shop_sets().size()])
	_check(store.showcase().size() == 10 and store.hours_left() >= 1 and store.hours_left() <= 24, "today's showcase and the hours left")

	print("Boss outfits:")
	store.reset_for_tests()
	var heard := []
	var on_announce := func(t: String) -> void: heard.append(t)
	gs.announced.connect(on_announce)
	var keep_seen: Array = sb.hints_seen.duplicate()
	gs.boss_story("compass")
	_check(store.owns("graph_glasses"), "GameState.boss_story(\"compass\") grants the Graph Glasses")
	_check(heard.has("New outfit: Graph Glasses! Wear it in the Bookshop."), "and announces the new outfit")
	heard.clear()
	gs.boss_story("compass")
	_check(heard.is_empty(), "beating the Compass again announces nothing")
	var all_bosses := true
	for o: Dictionary in store.data.get("outfits", []):
		if String(o.get("source", "")) == "earn":
			gs.boss_story(String(o["boss"]))
			all_bosses = all_bosses and store.owns(String(o["id"]))
	_check(all_bosses, "every boss outfit can be earned through boss_story")
	gs.announced.disconnect(on_announce)
	sb.hints_seen = keep_seen
	store.reset_for_tests()

	print("Rings and trails:")
	_check(store.ring_style() == "dashes" and store.trail_style() == "", "a fresh till has the pencil dashes and no trail")
	_check(store.owns("dashes") and not store.owns("stars") and not store.owns("comet"), "the dashes are always owned, shop styles aren't")
	var outfits_before: Dictionary = store.equipped.duplicate()
	store.equip("ring", "stars")
	store.equip("trail", "comet")
	_check(store.ring_style() == "dashes" and store.trail_style() == "", "an unowned ring or trail can't be worn")
	store.buy("ring_stars")
	store.buy("trail_comet")
	store.equip("ring", "stars")
	store.equip("trail", "comet")
	_check(store.ring_style() == "stars" and store.trail_style() == "comet", "bought ones can be worn")
	for slot: String in ["head", "body", "legs", "ink"]:
		_check(store.equipped[slot] == outfits_before[slot], "wearing a ring and trail leaves \"%s\" alone" % slot)
	store.equip("ring", "comet")
	store.equip("trail", "stars")
	store.equip("head", "stars")
	_check(store.ring_style() == "stars" and store.trail_style() == "comet" and store.equipped["head"] == "", "a trail can't be a ring, a ring can't be a trail or a hat")
	store.equip("trail", "")
	store.equip("ring", "")
	_check(store.trail_style() == "" and store.ring_style() == "dashes", "taking them off: no trail, back to the dashes")
	var keep_achieved: Array = sb.achieved.duplicate()
	sb.achieved.erase("line_20")
	sb.achieved.erase("kills_500")
	_check(not store.owns("ruler") and not store.owns("graphite"), "the Ruler and Graphite start locked")
	sb.achieved.append("line_20")
	sb.achieved.append("kills_500")
	_check(store.owns("ruler") and store.owns("graphite"), "their achievements unlock them for free")
	store.equip("ring", "ruler")
	store.equip("trail", "graphite")
	_check(store.ring_style() == "ruler" and store.trail_style() == "graphite", "earned ones can be worn")
	sb.achieved = keep_achieved
	var styles := 0
	var shop_styles := 0
	for list: String in ["rings", "trails"]:
		for e: Dictionary in store.data.get(list, []):
			styles += 1
			if String(e.get("source", "")) == "shop":
				shop_styles += 1
				var p: Dictionary = store.product(String(e.get("product", "")))
				_check(not p.is_empty() and float(p["price_eur"]) == 0.99 and String(e["id"]) in p["grants"], "%s is sold for €0.99" % e["name"])
	_check(styles == 12 and shop_styles == 8, "7 ring styles (Crown Ring from the Boss Rush) and 5 trails, 8 of them in the shop (%d, %d)" % [styles, shop_styles])
	var showcased := false
	for e: Dictionary in store.showcase():
		showcased = showcased or not store.ring(String(e["id"])).is_empty() or not store.trail(String(e["id"])).is_empty()
	_check(not showcased, "rings and trails stay out of the daily showcase")
	store.reset_for_tests()
	store.apply_save({"owned": ["chalk", "sparkles"], "equipped": {"ring": "chalk", "trail": "sparkles"}})
	_check(store.ring_style() == "chalk" and store.trail_style() == "sparkles", "a saved ring and trail load back")
	store.reset_for_tests()
	store.apply_save({"owned": [], "equipped": {"ring": "chalk", "trail": "sparkles"}})
	_check(store.ring_style() == "dashes" and store.trail_style() == "", "unowned saved ones are refused")
	store.reset_for_tests()

	print("Ads:")
	ads.counts = {}
	ads.day = ""
	_check(ads.test_mode(), "ads are in test mode (no ad network yet)")
	_check(ads.left_today() == 5, "5 ads a day")
	var results := []
	var on_done := func(ok: bool) -> void: results.append(ok)
	ads.show_rewarded("daily_chest", on_done)
	_check(results == [true], "the daily chest ad pays out")
	_check(not ads.can_show("daily_chest"), "the daily chest is once a day")
	ads.show_rewarded("daily_chest", on_done)
	_check(results.size() == 2 and results[1] == false, "a second daily chest is refused")
	_check(ads.left_today() == 4, "one ad used, 4 left")
	for i in 4:
		ads.show_rewarded("offline_double", on_done)
	_check(results.count(true) == 5 and ads.left_today() == 0, "the cap is reached after 5 ads")
	_check(not ads.can_show("offline_double"), "can_show is false after the daily cap")
	ads.show_rewarded("offline_double", on_done)
	_check(results.back() == false and results.count(true) == 5, "no 6th ad")
	ads.counts = {}
	ads.day = ""
