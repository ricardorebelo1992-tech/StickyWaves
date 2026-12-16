extends SceneTree
## Headless test for Phase 2: buying, upgrading, equipping, boss loot, and a
## real boss fight on Line 10 that has to end with loot waiting.
## Run: godot --headless --fixed-fps 60 -s res://tests/economy_test.gd

var _failures := 0
var _frame := 0
var _gs: Node
var _saw_boss := false


func _check(ok: bool, what: String) -> void:
	print(("  ok    " if ok else "  FAIL  ") + what)
	if not ok:
		_failures += 1


func _initialize() -> void:
	seed(42)
	_gs = root.get_node("GameState")
	_gs.start_page()
	print("Economy:")
	_check(_gs.weapons.size() == 2, "starts with 2 weapons")
	_check(_gs.buy_pack(0).is_empty(), "can't buy with 0 shavings")
	_gs.add_shavings(5000)
	var w: Dictionary = _gs.buy_pack(2)
	_check(not w.is_empty() and _gs.shavings == 4400, "Masterpiece Pack costs 600")
	_check(_gs.slot_of(w) == 2, "new weapon fills the first empty ring slot")
	var common: Dictionary = _gs.weapons[0]
	_check(_gs.upgrade(common) and common["rarity"] == "uncommon" and _gs.shavings == 4340, "upgrade common -> uncommon for 60")
	var legend: Dictionary = _gs.make_weapon("sword", "legendary")
	_check(_gs.upgrade_cost(legend) == -1, "legendary can't be upgraded")
	_check(int(_gs.perk(_gs.make_weapon("bow", "epic")).get("pierce", 0)) == 2, "epic bow arrows hit up to 2 Scribbles")
	_check(int(_gs.perk(_gs.make_weapon("bow", "legendary")).get("pierce", 0)) == 3, "legendary bow arrows hit up to 3 Scribbles")
	_check(_gs.perk(_gs.make_weapon("bow", "rare")).is_empty(), "rare weapons have no perk")
	_check(int(_gs.perk(_gs.make_weapon("bow", "mythic")).get("pierce", 0)) >= 3, "mythic weapons keep the Legendary perk")
	_check(_gs.upgrade_cost(_gs.make_weapon("bow", "legendary")) == -1, "Mythic only comes from merging, not shavings")
	var epic: Dictionary = _gs.make_weapon("staff", "epic")
	_check(epic["traits"].size() == 2 and epic["traits"][0]["id"] != epic["traits"][1]["id"], "an Epic rolls 2 different traits")
	_check(_gs.make_weapon("staff", "common")["traits"].is_empty(), "a Common has no traits")
	var plain: Dictionary = _gs.make_weapon("sword", "rare")
	plain["traits"] = [{"id": "dmg", "v": 10}]
	var bal := root.get_node("Balance")
	_check(is_equal_approx(_gs.weapon_damage(plain), float(bal.weapon("sword")["damage"]) * float(bal.rarity("rare")["damage_mult"]) * 1.1), "a damage trait raises the weapon's damage")
	_check(is_equal_approx(_gs.trait_value(plain, "dmg"), 0.1), "a +10% dmg trait reads as 0.1")
	var old_save: Dictionary = _gs._clean_weapon({"id": 9, "type": "bow", "rarity": "epic"})
	_check(old_save["traits"].size() == 2, "weapons from older saves get their traits")

	print("Rarity gates:")
	var sb := root.get_node("Sketchbook")
	var keep_best: int = _gs.page_best
	var keep_pages: int = sb.pages
	_gs.page_best = 1
	sb.pages = 1
	_check(_gs.rarity_cap() == 1, "a fresh page only rolls Common and Uncommon")
	var ok_low := true
	for i in 200:
		if bal.rarity_index(_gs.roll_weapon([0, 0, 10, 30, 60])["rarity"]) > 1:
			ok_low = false
	_check(ok_low, "locked rarities never roll, even from a Masterpiece-style table")
	_gs.page_best = 10
	_check(_gs.rarity_cap() == bal.rarity_index("epic"), "Epic opens at Line 10")
	var e1: Dictionary = _gs.make_weapon("sword", "epic")
	_gs.weapons.append(e1)
	_gs.weapons.append(_gs.make_weapon("sword", "epic"))
	_gs.weapons.append(_gs.make_weapon("sword", "epic"))
	_check(not _gs.can_merge(e1) and _gs.next_rarity_lock(e1) == "Legendary from Line 30", "3 Epics can't merge into a Legendary before Line 30")
	_check(_gs.upgrade_cost(e1) == -1, "nor can shavings buy one")
	_gs.page_best = 30
	_check(_gs.can_merge(e1), "from Line 30 they can")
	var l1: Dictionary = _gs.make_weapon("bow", "legendary")
	_check(_gs.next_rarity_lock(l1) == "Mythic after your first New Page", "Mythic waits for a New Page")
	sb.pages = 2
	_check(_gs.rarity_cap() == bal.rarity_count() - 1, "after a New Page and Line 30, Mythic is open")
	var reveals := []
	_gs.rare_find.connect(func(w: Dictionary) -> void: reveals.append(w))
	_check(_gs.merge(e1) and reveals.size() == 1, "merging a Legendary gets the big reveal")
	sb.stats.erase("showcase_compass")
	var before_loot: int = _gs.pending_loot.size()
	var sc: Dictionary = _gs.showcase_drop("compass")
	_check(sc["rarity"] == "epic" and _gs.pending_loot.size() == before_loot + 1, "the first Compass win leaves a showcase Epic")
	_check(_gs.showcase_drop("compass").is_empty(), "only the first time")
	_gs.pending_loot.clear()
	for x in [e1]:
		_gs.weapons.erase(x)
	_gs.weapons = _gs.weapons.filter(func(x: Dictionary) -> bool: return x["rarity"] != "epic")
	_gs.page_best = maxi(keep_best, 30) # The merge tests below need Rare and up open.
	sb.pages = keep_pages

	print("Equipping:")
	for i in 4:
		_gs.buy_pack(0)
	_check(_gs.spare_weapons().size() == 1, "7th weapon goes to the Margin")
	var spare: Dictionary = _gs.spare_weapons()[0]
	var replaced: Dictionary = _gs.equipped[0]
	_gs.equip(spare, 0)
	_check(_gs.slot_of(spare) == 0 and _gs.slot_of(replaced) == -1, "equipping a spare sends the old one to the Margin")
	_gs.equip(spare, 5)
	_check(_gs.slot_of(spare) == 5 and _gs.equipped[0]["id"] != spare["id"], "moving between slots swaps them")
	_gs.unequip(spare)
	_check(_gs.slot_of(spare) == -1 and _gs.equipped[5].is_empty(), "unequip empties the slot")
	_gs.equip_best()
	_check(_gs.spare_weapons().size() == 1 and _gs.weapon_power(_gs.equipped[0]) >= _gs.weapon_power(_gs.spare_weapons()[0]), "equip best keeps the weakest in the Margin")

	print("Boss loot:")
	_gs.add_boss_loot(3, [0, 30, 40, 24, 6])
	_check(_gs.pending_loot.size() == 3, "boss loot waits in the Pencil Case")
	var before: int = _gs.shavings
	_check(_gs.reroll_loot(0) and _gs.shavings == before - 30, "first reroll costs 30")
	_check(_gs.reroll_cost(_gs.pending_loot[0]) == 48, "second reroll costs more")
	var owned: int = _gs.weapons.size()
	_gs.keep_loot()
	_check(_gs.pending_loot.is_empty() and _gs.weapons.size() == owned + 3, "keep all adds the loot")

	print("Merging:")
	var trio: Array[Dictionary] = []
	for i in 3:
		var staff: Dictionary = _gs.make_weapon("staff", "uncommon")
		_gs.weapons.append(staff)
		trio.append(staff)
	var count: int = _gs.weapons.size()
	_check(_gs.can_merge(trio[0]), "3 Uncommon Staffs can merge")
	_check(_gs.merge(trio[0]) and trio[0]["rarity"] == "rare" and _gs.weapons.size() == count - 2, "merging makes 1 Rare Staff from 3")
	_check(not _gs.can_merge(trio[0]), "a lone Rare Staff can't merge")



func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 1:
		# Autoloads finish loading after _initialize, so the fight is set up here.
		print("Boss fight on Line 10 (simulated):")
		_gs.start_page()
		_gs.line = 10
		_gs.max_hp = 100000.0
		_gs.hp = _gs.max_hp
		root.add_child(load("res://scenes/main.tscn").instantiate())
		return false
	var bf := root.get_node_or_null("Main/Battlefield")
	if bf:
		for e in bf.enemies:
			if e.type_id == "eraser":
				_saw_boss = true
	if _gs.line > 10 or _frame > 60 * 240:
		_check(_saw_boss, "an Eraser Spawn appeared")
		_check(_gs.line == 11, "Line 10 was cleared")
		_check(_gs.pending_loot.size() >= 2, "it dropped 2-3 weapons into the Pencil Case")
		print("TESTS ", "PASSED" if _failures == 0 else "FAILED (%d)" % _failures)
		quit(0 if _failures == 0 else 1)
		return true
	return false
