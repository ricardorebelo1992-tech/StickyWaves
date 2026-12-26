extends SceneTree
## The Sharpener: shavings buy a random weapon, the price grows with each buy and starts over at
## a New Edition, rarity never passes the page's cap, types are only unlocked ones, odds lean
## rarer with the Book reached, merging still raises a weapon, the buy count survives a save,
## and the Pencil Case shows it (the Upgrade button is gone).
## Run: godot --headless --fixed-fps 60 -s res://tests/sharpener_test.gd

var _failed := false
var _gs: Node
var _sb: Node
var _bal: Node


func _initialize() -> void:
	seed(11)
	_gs = root.get_node("GameState")
	_sb = root.get_node("Sketchbook")
	_bal = root.get_node("Balance")
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print(("  ok   " if ok else "  FAIL ") + what)
	if not ok:
		_failed = true


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame


func _max_tier(n: int) -> int:
	var top := 0
	for i in n:
		_gs.shavings = 1 << 40
		_gs.sharpened = 0
		var w: Dictionary = _gs.sharpen()
		top = maxi(top, _bal.rarity_index(w["rarity"]))
		_gs.weapons.erase(w)
		_gs.unequip(w)
	return top


func _run() -> void:
	var cfg: Dictionary = _bal.section("sharpener")
	_sb.pages = 1
	_gs.start_page()
	print("Price:")
	var p0: int = _gs.sharpener_price()
	_check(p0 == roundi(float(cfg["base"])) and _gs.sharpened == 0, "a fresh Edition starts at the base price (%d)" % p0)
	_gs.shavings = p0 - 1
	var before: int = _gs.weapons.size()
	_check(_gs.sharpen().is_empty() and _gs.shavings == p0 - 1 and _gs.weapons.size() == before and _gs.sharpened == 0,
		"one shaving short: nothing bought, nothing spent")
	_gs.shavings = 100000
	var w: Dictionary = _gs.sharpen()
	_check(not w.is_empty() and _gs.weapons.size() == before + 1 and _gs.shavings == 100000 - p0, "a buy spends the price and adds a weapon")
	_check(_gs.slot_of(w) >= 0, "it goes into an empty ring slot")
	var prices: Array[int] = [p0]
	for i in 5:
		prices.append(_gs.sharpener_price())
		_gs.sharpen()
	var grows := true
	for i in range(1, prices.size()):
		grows = grows and prices[i] > prices[i - 1]
	_check(grows and _gs.sharpened == 6, "the price grows with every buy: %s" % str(prices))
	_check(_gs.sharpener_price() == roundi(float(cfg["base"]) * pow(float(cfg["growth"]), 6)), "price = base × growth^buys")
	_sb.ranks["upgrade_discount"] = 3
	_check(_gs.sharpener_price() < roundi(float(cfg["base"]) * pow(float(cfg["growth"]), 6)), "Steady Hand takes some off")
	_sb.ranks.erase("upgrade_discount")
	_check(_gs.sharpener_price(100000) > 0, "an absurd count still gives a finite price")

	print("Save:")
	var saved: Dictionary = _gs.to_dict().duplicate(true)
	_gs.sharpened = 0
	_gs.from_dict(saved)
	_check(_gs.sharpened == 6 and _gs.sharpener_price() == roundi(float(cfg["base"]) * pow(float(cfg["growth"]), 6)),
		"save/load keeps the buy count (and the price)")
	var junk := saved.duplicate(true)
	junk["sharpened"] = "lots"
	_gs.from_dict(junk)
	_check(_gs.sharpened == 0, "a broken count reads as 0")
	_gs.from_dict(saved)

	print("New Edition:")
	_gs.page_best = 25
	_gs.new_page()
	_check(_gs.sharpened == 0 and _gs.sharpener_price() == p0, "a New Edition starts the price over")
	_check(_gs.shavings == int(_sb.bonus("start_shavings")), "and the shavings with it")

	print("Rarity and types:")
	_sb.pages = 1
	_gs.page_best = 1
	_gs.line = 1
	var keep_best: int = _sb.best_line_ever
	_sb.best_line_ever = 1
	var odds: Array = _gs.sharpener_odds()
	var total := 0.0
	for x in odds:
		total += float(x)
	_check(absf(total - 1.0) < 0.001 and odds.size() == _bal.rarity_count(), "odds: one share per rarity, summing to 1")
	_check(_max_tier(400) <= _gs.rarity_cap() and _gs.rarity_cap() == 1, "Book 1, Page 1: never above the cap (Uncommon)")
	var types: Array = _gs.weapon_types()
	var only_open := true
	for i in 200:
		_gs.shavings = 1 << 40
		_gs.sharpened = 0
		var got: Dictionary = _gs.sharpen()
		only_open = only_open and String(got["type"]) in types
		_gs.weapons.erase(got)
		_gs.unequip(got)
	_check(only_open and types.size() < _bal.section("shop")["weapon_types"].size(), "only types unlocked so far (%d of %d)" % [types.size(), _bal.section("shop")["weapon_types"].size()])
	_gs.page_best = 10
	_check(_max_tier(600) <= _bal.rarity_index("epic"), "Line 10: Epic at most")
	_gs.page_best = 29
	_check(float(_gs.sharpener_odds()[_bal.rarity_index("legendary")]) == 0.0, "no Legendary before Line 30")
	# Odds lean rarer deeper in: compare the average tier with an empty collection (no nudge).
	var keep_weapons: Array[Dictionary] = _gs.weapons.duplicate()
	_gs.weapons.clear()
	var avg := func() -> float:
		var o: Array = _gs.sharpener_odds()
		var t := 0.0
		for i in o.size():
			t += i * float(o[i])
		return t
	_gs.page_best = 10
	var at_b1: float = avg.call()
	_gs.page_best = 29
	var at_b3: float = avg.call()
	_check(at_b3 > at_b1, "odds lean rarer deeper in (avg tier %.2f at Book 1, %.2f at Book 3)" % [at_b1, at_b3])
	var plain: float = float(_gs.sharpener_odds()[2])
	_gs.weapons.append(_gs.make_weapon("bow", "rare"))
	_gs.weapons.append(_gs.make_weapon("bow", "rare"))
	_check(is_equal_approx(float(_gs.sharpener_odds()[2]), plain), "the rarity odds don't nudge any more (the type does)")
	print("Type lean:")
	_gs.weapons.clear()
	var types_now: Array = _gs.weapon_types()
	_check(_gs.merge_wants("rare").is_empty() and _gs.pick_type("rare", 1.0) in types_now, "nothing on the way: any type")
	_gs.weapons.append(_gs.make_weapon("bow", "rare"))
	_gs.weapons.append(_gs.make_weapon("bow", "rare"))
	_gs.weapons.append(_gs.make_weapon("sword", "rare"))
	_gs.weapons.append(_gs.make_weapon("staff", "common"))
	var wants: Dictionary = _gs.merge_wants("rare")
	_check(wants.size() == 2 and float(wants["bow"]) > float(wants["sword"]), "2 Rare Bows want a third more than 1 Rare Sword wants a second")
	_check(not wants.has("staff"), "a Common Staff isn't wanted at Rare")
	_check(_gs.copies_of("bow", "rare") == 2 and _gs.copies_of("bow", "common") == 0, "copies_of counts type and rarity")
	var hits := {}
	for i in 400:
		var t: String = _gs.pick_type("rare", 1.0)
		hits[t] = int(hits.get(t, 0)) + 1
	_check(int(hits.get("bow", 0)) + int(hits.get("sword", 0)) == 400 and int(hits.get("bow", 0)) > int(hits.get("sword", 0)),
		"full lean: always a type on the way, the nearly done one most")
	var no_lean_hits := 0
	for i in 400:
		if _gs.pick_type("rare", 0.0) in ["bow", "sword"]:
			no_lean_hits += 1
	_check(no_lean_hits < 120, "no lean: any type (%d/400 bow or sword)" % no_lean_hits)
	_gs.weapons.append(_gs.make_weapon("bow", "rare"))
	_check(not _gs.merge_wants("rare").has("bow"), "3 Rare Bows: done, no more lean to bows")
	# The Sharpener itself leans hard: with a pair waiting, most buys of that rarity match it.
	_gs.weapons.clear()
	_gs.weapons.append(_gs.make_weapon("bow", "common"))
	_gs.weapons.append(_gs.make_weapon("bow", "common"))
	_gs.page_best = 1
	var common_buys := 0
	var common_bows := 0
	for i in 300:
		_gs.shavings = 1 << 40
		_gs.sharpened = 0
		var got: Dictionary = _gs.sharpen(false)
		if got["rarity"] == "common":
			common_buys += 1
			if got["type"] == "bow":
				common_bows += 1
		_gs.weapons.erase(got)
		_gs.unequip(got)
	_check(common_bows > common_buys * 0.45, "the Sharpener leans to the third copy (%d of %d Commons were Bows)" % [common_bows, common_buys])
	# Drops lean too, more gently.
	var drop_bows := 0
	var drop_commons := 0
	for i in 400:
		var d: Dictionary = _gs.roll_weapon([1, 0, 0, 0, 0, 0])
		if d["rarity"] == "common":
			drop_commons += 1
			drop_bows += 1 if d["type"] == "bow" else 0
	_check(drop_bows > drop_commons * 0.15 and drop_bows < drop_commons * 0.6, "drops lean gently (%d of %d Commons were Bows)" % [drop_bows, drop_commons])
	_gs.weapons = keep_weapons
	_sb.best_line_ever = keep_best

	print("Merge:")
	_gs.start_page()
	_gs.page_best = 10
	var a: Dictionary = _gs.make_weapon("bow", "rare")
	_gs.add_weapon(a)
	_gs.weapons.append(_gs.make_weapon("sword", "rare"))
	_gs.weapons.append(_gs.make_weapon("staff", "rare"))
	_check(not _gs.can_merge(a), "3 Rares of different types don't merge")
	_gs.weapons.append(_gs.make_weapon("bow", "rare"))
	_gs.weapons.append(_gs.make_weapon("bow", "rare"))
	var round_trip: Dictionary = _gs.to_dict().duplicate(true)
	_gs.from_dict(round_trip)
	for w2: Dictionary in _gs.weapons:
		if int(w2["id"]) == int(a["id"]):
			a = w2
	_check(_gs.can_merge(a) and _gs.merge_partners(a).size() == 2, "after save/load the 3 Rare Bows can still merge")
	var ups: int = _sb.stat_value("rarity_ups")
	_check(_gs.merge(a) and a["rarity"] == "epic", "3 Rare Bows merge into an Epic Bow")
	_check(a["type"] == "bow" and _gs.copies_of("sword", "rare") == 1 and _gs.copies_of("bow", "rare") == 0, "the sword and staff stay")
	_check(_sb.stat_value("rarity_ups") == ups + 1, "and it counts as a rarity-up")
	_check(not _gs.has_method("upgrade"), "shavings can't raise a rarity any more")

	print("Pencil Case:")
	_gs.start_page()
	_gs.shavings = 100000
	var screen: Control = load("res://scripts/ui/pencil_case_screen.gd").new()
	root.add_child(screen)
	screen.size = Vector2(720, 1280)
	await _wait(3)
	var sh = screen.sharpener
	_check(sh != null and sh.get_parent() == screen.body and sh.get_index() <= 1, "the Sharpener sits at the top")
	var has_upgrade := false
	for row in screen.rows():
		has_upgrade = has_upgrade or "upgrade_button" in row
	_check(not has_upgrade, "no Upgrade button on the rows")
	var n: int = _gs.weapons.size()
	sh.pressed.emit()
	_check(_gs.weapons.size() == n + 1 and sh.busy() and _gs.sharpened == 1, "a tap buys a weapon and starts the animation")
	sh.pressed.emit()
	_check(_gs.weapons.size() == n + 1, "a tap while it's still cranking does nothing")
	await _wait(10)
	_check(screen.sharpener == sh and sh.get_parent() == screen.body and sh.busy(), "the page rebuilds around it, the animation goes on")
	var landed := [false]
	sh.landed.connect(func(_w: Dictionary) -> void: landed[0] = true)
	await _wait(int((sh.HOLD + sh.FLY) * 60) + 10)
	_check(landed[0] and not sh.busy(), "about 2.4 s later the weapon lands in the collection")
	_gs.shavings = 0
	_gs.shavings_changed.emit(0)
	await _wait(2)
	_check(sh.disabled, "out of shavings: the Sharpener greys out")
	screen.queue_free()
	await _wait(2)

	print("TESTS FAILED" if _failed else "TESTS PASSED")
	quit(1 if _failed else 0)
