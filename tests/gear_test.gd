extends SceneTree
## Headless test for the Doodle's gear (Gear autoload, data/gear.json): pieces and their stats,
## drops, wearing and swapping, 3 → 1 merges, the caps, the stats reaching the fight (max HP,
## armour, heal per page, dodge, move speed), and the Margin's Gear section.
## Run: godot --headless --fixed-fps 60 -s res://tests/gear_test.gd

var _failures := 0
var _frame := 0
var _gear: Node
var _gs: Node
var _bal: Node


func _check(ok: bool, what: String) -> void:
	print(("  ok    " if ok else "  FAIL  ") + what)
	if not ok:
		_failures += 1


func _initialize() -> void:
	seed(77)
	root.add_child(load("res://scenes/main.tscn").instantiate())


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 3:
		_gear = root.get_node("Gear")
		_gs = root.get_node("GameState")
		_bal = root.get_node("Balance")
		_pieces()
		_drops()
		_wearing()
		_merging()
		_fight()
		_margin()
		print("TESTS ", "PASSED" if _failures == 0 else "FAILED (%d)" % _failures)
		quit(0 if _failures == 0 else 1)
	return false


func _reset() -> void:
	_gear.from_dict({})


func _pieces() -> void:
	print("Pieces:")
	_reset()
	var sides: Array = _gear.data["sides"]
	var ok := true
	for slot: String in _gear.slots():
		for tier in _bal.rarity_count():
			var p: Dictionary = _gear.make(slot, _bal.rarity_at(tier)["id"])
			var main := String(p["stats"][0]["s"])
			if not main in _gear.data["main"][slot] or p["stats"].size() - 1 != int(sides[tier]):
				ok = false
			for i in range(1, p["stats"].size()):
				if p["stats"][i]["s"] == main or float(p["stats"][i]["v"]) <= 0.0:
					ok = false
	_check(ok, "every slot and rarity: the slot's main stat, then 0-3 side stats by rarity (never the main one again)")
	var common: Dictionary = _gear.make("helmet", "common")
	var mythic: Dictionary = _gear.make("helmet", "mythic")
	_check(float(mythic["stats"][0]["v"]) > float(common["stats"][0]["v"]) and float(mythic["stats"][0]["v"]) <= 10.0,
		"rarer is stronger, and still modest (a Mythic helmet: at most +10% max HP)")
	_check(_gear.power(mythic) > _gear.power(common), "power ranks a Mythic over a Common")
	_check(_gear.format("max_hp", 5.0) == "+5%" and _gear.format("armor", 1.5) == "+1.5" and _gear.format("dodge", 2.5) == "+2.5%",
		"stats read as short numbers")


func _drops() -> void:
	print("Drops:")
	_reset()
	_check(_gear.roll_drop("boss", 5).is_empty() and _gear.pieces.is_empty(), "no gear before Line 10")
	var got: Dictionary = _gear.roll_drop("boss", 10)
	_check(not got.is_empty() and _gear.pieces.size() == 1, "a boss always leaves a piece (from Line 10)")
	_check(_gear.is_worn(got), "a piece for an empty slot is worn straight away")
	_check(_gear.roll_drop("challenge", 30).is_empty(), "paths other than the Treasure Page leave none")
	var elites := 0
	for i in 2000:
		if randf() < float(_gear.data["drops"]["elite"]):
			elites += 1
	_check(elites > 120 and elites < 300, "Elites drop one about 1 time in 10")
	var deep: Array = _gear.weights_for("boss", 100)
	var early: Array = _gear.weights_for("boss", 10)
	var share := func(w: Array) -> float: return float(w[0]) / w.reduce(func(t: float, x: Variant) -> float: return t + float(x), 0.0)
	_check(share.call(deep) < share.call(early), "deeper bosses lean toward rarer gear")
	var mythics := 0
	for i in 500:
		if _gear.pick_tier(_gear.weights_for("treasure", 50)) >= 3:
			mythics += 1
	_check(mythics == 0, "Treasure Pages never leave Epic or better")
	var heard: Array = []
	var on_announce := func(t: String) -> void: heard.append([t, _gs.announce_pic.duplicate()])
	_gs.announced.connect(on_announce)
	_gear.add(_gear.make("boots", "rare"))
	_gs.announced.disconnect(on_announce)
	_check(heard.size() == 1 and heard[0][1].get("kind", "") == "gear", "a new piece is announced as a picture (kind gear)")
	_check(load("res://scripts/ui/announce_pic.gd").handles({"kind": "gear"}), "AnnouncePic draws gear")


func _wearing() -> void:
	print("Wearing:")
	_reset()
	var a: Dictionary = _gear.make("boots", "common")
	var b: Dictionary = _gear.make("boots", "epic")
	_gear.add(a, true)
	_gear.add(b, true)
	_check(_gear.is_worn(a) and not _gear.is_worn(b) and _gear.spares().size() == 1 and _gear.spares()[0]["id"] == b["id"], "the second boots wait as a spare")
	_gear.wear(b)
	_check(_gear.is_worn(b) and not _gear.is_worn(a) and _gear.spares()[0]["id"] == a["id"], "wearing a spare swaps it with the worn one")
	_check(is_equal_approx(_gear.total("move"), _gear.value_on(b, "move")), "totals count only what's worn")
	_gear.take_off("boots")
	_check(_gear.worn_piece("boots").is_empty() and _gear.spares().size() == 2, "taking off sends it back to the spares")
	# Caps: a lot of dodge never adds more than the cap.
	_reset()
	for slot: String in _gear.slots():
		var p: Dictionary = _gear.make(slot, "mythic")
		p["stats"].append({"s": "dodge", "v": 4.0})
		p["stats"].append({"s": "dodge", "v": 4.0})
		_gear.add(p, true)
	_check(_gear.total("dodge") <= float(_gear.stat_def("dodge")["cap"]) and _gear.dodge_chance() <= 0.1, "dodge is capped at 10%")
	var cap := int(_gear.data["max_spares"])
	for i in cap + 5:
		_gear.add(_gear.make("helmet", "common"), true)
	_check(_gear.spares().size() == cap, "spares stop at %d (the weakest go)" % cap)


func _merging() -> void:
	print("Merging:")
	_reset()
	var keep: Dictionary = _gear.make("charm", "uncommon")
	_gear.add(keep, true)
	_gear.add(_gear.make("charm", "uncommon"), true)
	_check(not _gear.can_merge(keep), "two of a kind can't merge")
	_gear.add(_gear.make("charm", "rare"), true)
	_gear.add(_gear.make("helmet", "uncommon"), true)
	_check(not _gear.can_merge(keep), "partners must share the slot and the rarity")
	_gear.add(_gear.make("charm", "uncommon"), true)
	_check(_gear.can_merge(keep) and _gear.partners(keep).size() == 2, "three charms of one rarity can merge")
	var main_before: float = float(keep["stats"][0]["v"])
	var count: int = _gear.pieces.size()
	_check(_gear.merge(keep), "the merge goes through")
	_check(keep["rarity"] == "rare" and _gear.pieces.size() == count - 2 and _gear.is_worn(keep), "3 → 1: a rarity up, still worn, two spares gone")
	_check(float(keep["stats"][0]["v"]) > main_before and keep["stats"].size() - 1 == int(_gear.data["sides"][2]), "the main stat grows and side stats follow the new rarity")
	var top: Dictionary = _gear.make("armour", "mythic")
	_gear.add(top, true)
	_gear.add(_gear.make("armour", "mythic"), true)
	_gear.add(_gear.make("armour", "mythic"), true)
	_check(not _gear.can_merge(top), "Mythic is the top: no merge")


func _fight() -> void:
	print("In the fight:")
	_reset()
	_gs.recalculate()
	var base_hp: float = _gs.max_hp
	var base_armor: float = _gs.armor
	var helm: Dictionary = {"id": 900, "slot": "helmet", "rarity": "epic", "stats": [{"s": "max_hp", "v": 6.0}, {"s": "regen", "v": 2.0}]}
	var plate: Dictionary = {"id": 901, "slot": "armour", "rarity": "epic", "stats": [{"s": "armor", "v": 2.5}]}
	_gear.add(helm, true)
	_gear.add(plate, true)
	_check(is_equal_approx(_gs.max_hp, base_hp * 1.06), "a +6% helmet raises max HP by 6%")
	_check(is_equal_approx(_gs.armor, base_armor + 0.025), "+2.5 armour takes 2.5% off every hit")
	_check(is_equal_approx(_gear.page_heal(), 0.02), "+2% heal per page")
	var bf := root.get_node("Main/Battlefield")
	var boots: Dictionary = {"id": 902, "slot": "boots", "rarity": "epic", "stats": [{"s": "move", "v": 10.0}]}
	_gear.add(boots, true)
	_check(is_equal_approx(_gear.move_mult(), 1.1), "+10% boots: the Doodle walks 10% faster")
	_gs.set_hp(_gs.max_hp)
	var full: float = _gs.hp
	bf.hurt_player(10.0, "")
	_check(_gs.hp < full, "without dodge a hit lands")
	# A charm with every hit dodged (the cap lifted for the test).
	var cfg: Dictionary = _gear.stat_def("dodge")
	var old_cap: float = float(cfg["cap"])
	cfg["cap"] = 100.0
	_gear.add({"id": 903, "slot": "charm", "rarity": "mythic", "stats": [{"s": "dodge", "v": 100.0}]}, true)
	var before: float = _gs.hp
	for i in 5:
		bf.hurt_player(10.0, "")
	_check(is_equal_approx(_gs.hp, before), "a dodged hit does nothing")
	cfg["cap"] = old_cap
	_reset()
	_check(is_equal_approx(_gs.max_hp, base_hp) and is_equal_approx(_gs.armor, base_armor), "no gear: back to the plain stats")
	_check(_gear.make("helmet", "common")["id"] != _gear.make("helmet", "common")["id"], "every piece gets its own id")


func _margin() -> void:
	print("The Margin:")
	_reset()
	_gear.add({"id": 1, "slot": "helmet", "rarity": "rare", "stats": [{"s": "max_hp", "v": 5.0}, {"s": "dodge", "v": 0.8}]}, true)
	_gear.add({"id": 2, "slot": "helmet", "rarity": "common", "stats": [{"s": "max_hp", "v": 3.0}]}, true)
	var rack_script: GDScript = load("res://scripts/ui/gear_rack.gd")
	rack_script.picked_id = -1
	var rack: Control = rack_script.new()
	root.add_child(rack)
	var slots := rack.find_children("Slot_*", "", true, false)
	_check(slots.size() == 4, "four pictured slots")
	_check(rack.find_child("Spare_2", true, false) != null and rack.find_child("StatCard", true, false) == null, "the spare shows; no card until a tap")
	var picked := [0]
	rack.poked.connect(func() -> void: picked[0] += 1)
	(rack.find_child("Spare_2", true, false) as Button).pressed.emit()
	_check(picked[0] == 1 and rack_script.picked_id == 2, "tapping a spare picks it")
	rack.free()
	rack = rack_script.new()
	root.add_child(rack)
	_check(rack.find_child("StatCard", true, false) != null and rack.find_child("Wear", true, false) != null, "a picked spare shows its stat card and a wear button")
	(rack.find_child("Wear", true, false) as Button).pressed.emit()
	_check(_gear.worn_piece("helmet").get("id", -1) == 2, "the wear button puts it on")
	rack.free()
	rack_script.picked_id = -1
	var margin: Control = load("res://scripts/ui/margin_screen.gd").new()
	root.add_child(margin)
	margin._rebuild_now()
	_check(margin.find_child("GearRack", true, false) != null and margin.find_children("Slot_*", "", true, false).size() == 4,
		"the Margin has a Gear section")
	margin.free()
	_reset()
