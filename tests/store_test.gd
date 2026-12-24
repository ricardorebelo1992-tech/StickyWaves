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
	_check(store.equipped["outfit"] == "", "can't wear an outfit you don't own")
	store.equip("ink", "red")
	_check(store.equipped["ink"] == "black", "can't use an ink you don't own")
	store.equip("outfit", "pirate_hat")
	_check(store.equipped["outfit"] == "pirate_hat", "wearing an owned outfit")
	store.equip("outfit", "gold")
	_check(store.equipped["outfit"] == "pirate_hat", "an ink can't go in the outfit slot")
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
	_check(store.equipped["outfit"] == "", "equipping outfit \"\" takes it off")
	store.restore_purchases()
	_check(store.owns("supporter_pack"), "restore_purchases is a no-op in test mode")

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
