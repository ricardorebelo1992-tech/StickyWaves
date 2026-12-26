extends SceneTree
## Headless test for Phase 2: the Sharpener, merging, equipping, boss loot, and a
## real boss fight on Line 10 that has to end with loot waiting.
## Run: godot --headless --fixed-fps 60 -s res://tests/economy_test.gd

var _failures := 0
var _frame := 0
var _gs: Node
var _saw_boss := false
var _start_weapons := 0


func _check(ok: bool, what: String) -> void:
	print(("  ok    " if ok else "  FAIL  ") + what)
	if not ok:
		_failures += 1


func _initialize() -> void:
	seed(42)
	_gs = root.get_node("GameState")
	_gs.start_page()
	print("Economy:")
	var start_n: int = root.get_node("Balance").data["starting_loadout"].size()
	_check(_gs.weapons.size() == start_n, "starts with the starting loadout only (%d weapon)" % start_n)
	_check(not _gs.has_method("upgrade") and not _gs.has_method("upgrade_cost"), "shavings never raise a weapon's rarity (only merging does)")
	_gs.page_best = 30
	_check(_gs.sharpen().is_empty() and _gs.weapons.size() == start_n, "the Sharpener needs shavings")
	_gs.add_shavings(5000)
	var w: Dictionary = _gs.make_weapon("bow", "common")
	_gs.add_weapon(w)
	_check(_gs.slot_of(w) == start_n, "a new weapon fills the first empty ring slot")
	_check(int(_gs.perk(_gs.make_weapon("bow", "epic")).get("pierce", 0)) == 2, "epic bow arrows hit up to 2 Scribbles")
	_check(int(_gs.perk(_gs.make_weapon("bow", "legendary")).get("pierce", 0)) == 3, "legendary bow arrows hit up to 3 Scribbles")
	_check(_gs.perk(_gs.make_weapon("bow", "rare")).is_empty(), "rare weapons have no perk")
	_check(int(_gs.perk(_gs.make_weapon("bow", "mythic")).get("pierce", 0)) >= 3, "mythic weapons keep the Legendary perk")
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
	var snap_weapons: Array[Dictionary] = _gs.weapons.duplicate()
	var snap_equipped: Array[Dictionary] = _gs.equipped.duplicate()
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
	_check(not _gs.can_merge(e1) and _gs.next_rarity_lock(e1) == "Legendary from Book 3, Page 10", "3 Epics can't merge into a Legendary before Line 30")
	var no_legend := true
	for i in 300:
		if float(_gs.sharpener_odds()[bal.rarity_index("legendary")]) > 0.0:
			no_legend = false
	_check(no_legend, "nor can the Sharpener roll one")
	_gs.page_best = 30
	_check(_gs.can_merge(e1), "from Line 30 they can")
	var l1: Dictionary = _gs.make_weapon("bow", "legendary")
	_check(_gs.next_rarity_lock(l1) == "Mythic after your first New Edition", "Mythic waits for a New Page")
	# The Pencil Case tells it in pictures: a row per weapon, each top / locked / open.
	var row_script := load("res://scripts/ui/pencil_case_row.gd")
	var l1_row: Control = row_script.new(l1)
	_check(l1_row.state() == "locked" and l1_row._lock_words() == "New Edition", "a Legendary row shows a padlock: New Edition")
	var top_row: Control = row_script.new(_gs.make_weapon("bow", "mythic"))
	_check(top_row.state() == "top", "a Mythic row shows the crown")
	l1_row.free()
	top_row.free()
	var e2: Dictionary = _gs.make_weapon("bow", "epic")
	for k in 3:
		_gs.weapons.append(e2 if k == 0 else _gs.make_weapon("bow", "epic"))
	var case_screen: Control = load("res://scripts/ui/pencil_case_screen.gd").new()
	root.add_child(case_screen)
	case_screen.rebuild()
	var e2_row: Control = null
	for r in case_screen.rows():
		if r.weapon == e2:
			e2_row = r
	_check(e2_row != null and e2_row.state() == "open" and e2_row.merge_button and not e2_row.merge_button.disabled, "an Epic Bow with 2 spare Epic Bows gets a live Merge button")
	_check(e2_row != null and e2_row._stats(e2_row._after())[0].size() == 3, "its damage shows before and after")
	e2_row.merge_pressed.emit(e2)
	_check(e2["rarity"] == "legendary" and case_screen._fx_kind == "merge", "pressing Merge raises it and queues the merge animation")
	for c in case_screen.body.get_children():
		case_screen.body.remove_child(c)
		c.free()
	case_screen.rebuild()
	_check(case_screen._fx_id == -1 and case_screen.rows().size() == _gs.weapons.size(), "the page rebuilds with a row per weapon")
	case_screen.free()
	# Books and Pages: Lines on screen are Books of 10 Pages.
	_check(_gs.page_label(1) == "Book 1 · Page 1" and _gs.page_label(10) == "Book 1 · Page 10", "Lines 1-10 are Book 1")
	_check(_gs.page_label(14) == "Book 2 · Page 4" and _gs.page_words(40) == "Book 4, Page 10", "Line 14 is Book 2, Page 4")
	_check(_gs.book_of(41) == 5 and _gs.page_of(41) == 1, "past the last built world, Books keep counting")
	_check(_gs.edition_name(1) == "1st Edition" and _gs.edition_name(2) == "2nd Edition" and _gs.edition_name(3) == "3rd Edition"
		and _gs.edition_name(11) == "11th Edition" and _gs.edition_name(22) == "22nd Edition", "editions read naturally")
	# Theme packs: every Book has a theme, every theme a real drawer and real decorations.
	var bt := load("res://scripts/world/book_theme.gd")
	var tbal: Node = root.get_node("Balance")
	for bw: Dictionary in tbal.data["worlds"]:
		_check(tbal.data["themes"].has(String(bw.get("theme", ""))), "%s has a theme pack" % bw["name"])
	var decor_src: String = (load("res://scripts/world/papers/decor.gd") as GDScript).source_code
	for id: String in tbal.data["themes"]:
		var th: Dictionary = tbal.data["themes"][id]
		_check(bt.DRAWERS.has(String(th["paper"]["drawer"])), "theme %s has a real paper drawer" % id)
		for d in th.get("decor", []):
			_check(decor_src.contains('"%s":' % d), "theme %s decoration %s exists" % [id, d])
	# Book stars: each earned once ever, pays Ink, survives a save; "clean" needs no erase this Book.
	var st_sb := root.get_node("Sketchbook")
	var st_keep: Dictionary = st_sb.stars.duplicate(true)
	st_sb.stars = {}
	var st_ink: int = st_sb.ink
	var st_line: int = _gs.line
	_gs.line = 20
	_gs.erased_in_book = true
	_gs.hp = _gs.max_hp
	var first_stars: Array = _gs.boss_beaten_stars()
	_check(first_stars == ["boss", "healthy"] and st_sb.ink > st_ink, "beating a boss with full HP after an erase: 2 stars and Ink")
	var st_ink2: int = st_sb.ink
	_check(_gs.boss_beaten_stars().is_empty() and st_sb.ink == st_ink2, "a star is only paid once")
	_gs.line = 20
	_gs.erased_in_book = false
	_gs.hp = _gs.max_hp * 0.2
	_check(_gs.boss_beaten_stars() == ["clean"], "no erase this Book earns the clean star")
	_gs.erased_in_book = true
	_gs.line = 20
	_gs.complete_line()
	_check(not _gs.erased_in_book, "a new Book starts a clean run")
	var st_saved: Dictionary = st_sb.to_dict()
	st_sb.stars = {}
	st_sb.from_dict(st_saved)
	_check(st_sb.book_star_count(2) == 3 and st_sb.total_stars() == 3, "stars are saved")
	st_sb.stars = st_keep
	st_sb.ink = st_ink
	_gs.line = st_line
	_gs.hp = _gs.max_hp
	# Margin Notes: offered on Page 5 and after a boss, once per page per Edition; effects stack.
	var keep_notes: Array[String] = _gs.notes.duplicate()
	var keep_upto: int = _gs.notes_upto
	_gs.notes.clear()
	_gs.notes_upto = 0
	_check(_gs.notes_due(5) and _gs.notes_due(11) and not _gs.notes_due(1) and not _gs.notes_due(7), "Margin Notes come on Page 5 and after a boss")
	var offered: Array[String] = _gs.roll_notes(3)
	_check(offered.size() == 3 and offered[0] != offered[1] and offered[1] != offered[2] and offered[0] != offered[2], "3 different Margin Notes to pick from")
	var dmg_before: float = _gs.damage_mult
	_gs.take_note("sharpened")
	_check(is_equal_approx(_gs.damage_mult, dmg_before * 1.15), "Sharpened Pencil: +15% damage")
	var hp_before: float = _gs.max_hp
	_gs.take_note("glass_pen")
	_check(_gs.max_hp < hp_before and is_equal_approx(_gs.note_bonus("damage"), 0.5), "Glass Pen trades HP for damage, and notes stack")
	var lines_cfg: Dictionary = bal.section("lines")
	var at_cut: float = pow(float(lines_cfg["hp_growth"]), int(lines_cfg["late_from"]) - 1)
	_check(is_equal_approx(bal.line_growth("hp", int(lines_cfg["late_from"])), at_cut)
		and is_equal_approx(bal.line_growth("hp", int(lines_cfg["late_from"]) + 10), at_cut * pow(float(lines_cfg["hp_growth_late"]), 10))
		and is_equal_approx(bal.line_growth("damage", 1), 1.0), "Scribbles grow the gentler late rate after lines.late_from")
	var floor_from := int(lines_cfg["setback_floor_from"])
	var back := int(lines_cfg["death_setback"])
	_check(_gs.setback_line(14) == 14 - back and _gs.setback_line(floor_from - 1) == floor_from - 1 - back
		and _gs.setback_line(92) == 91 and _gs.setback_line(91) == 91 and _gs.setback_line(100) == 100 - back,
		"late Books: an erasure never sends the Doodle behind the first page of its Book")
	_check(_gs.auto_note(["glass_pen", "overcharge", "sharpened"]) == "sharpened" and _gs.auto_note(["glass_pen", "overcharge"]) != "", "the auto-pick skips notes that cost HP when it can")
	_gs.offer_notes(15)
	_check(_gs.notes.size() == 3 and not _gs.notes_due(15) and not _gs.notes_due(5), "headless runs pick a note at once, and a page only offers once")
	var notes_saved: Dictionary = _gs.to_dict()
	_check(notes_saved["notes"].size() == 3 and int(notes_saved["notes_upto"]) == 15, "Margin Notes are saved")
	_gs.notes = keep_notes
	_gs.notes_upto = keep_upto
	_gs.recalculate()
	var shelf_script := load("res://scripts/ui/bookshelf_screen.gd")
	_check(shelf_script.unlocked(1) and shelf_script.shelf_size() >= 5, "the Bookshelf shows every built Book plus a locked one")
	var screen = shelf_script.new()
	root.add_child(screen)
	screen.rebuild()
	_check(screen.body.get_child_count() >= 3, "the Bookshelf builds its shelves and the current Book")
	screen.queue_free()
	sb.pages = 2
	_check(_gs.rarity_cap() == bal.rarity_count() - 1, "after a New Page and Line 30, Mythic is open")
	var reveals := []
	_gs.rare_find.connect(func(w: Dictionary) -> void: reveals.append(w))
	_check(_gs.merge(e1) and reveals.size() == 1, "merging a Legendary gets the big reveal")
	sb.stats.erase("showcase_compass")
	var before_loot: int = _gs.weapons.size()
	var sc: Dictionary = _gs.showcase_drop("compass")
	_check(sc["rarity"] == "epic" and _gs.weapons.size() == before_loot + 1, "the first Compass win leaves a showcase Epic")
	_check(_gs.showcase_drop("compass").is_empty(), "only the first time")
	_gs.weapons = snap_weapons
	_gs.equipped = snap_equipped
	_gs.page_best = maxi(keep_best, 30) # The merge tests below need Rare and up open.
	sb.pages = keep_pages

	print("Equipping:")
	while _gs.spare_weapons().is_empty() and _gs.weapons.size() < 7:
		_gs.add_weapon(_gs.make_weapon("sword", "common"))
	_check(_gs.weapons.size() == 7 and _gs.spare_weapons().size() == 1, "7th weapon goes to the Margin")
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

	print("The Margin's drawn ring:")
	var ring_view: GDScript = load("res://scripts/ui/ring_view.gd")
	var ring: Control = ring_view.new()
	ring.size = Vector2(600, 600)
	var hit_all := true
	for i in 6:
		hit_all = hit_all and ring.slot_at(ring.slot_pos(i)) == i
	_check(hit_all and ring.slot_at(ring.ring_center()) == -1, "each drawn slot is tapped where it's drawn; the Doodle in the middle isn't a slot")
	ring.free()
	sb.hints_seen.erase(ring_view.HINT)
	_check(ring_view.show_finger(), "the tap-tap finger shows until the ring is used")
	var margin: Node = load("res://scripts/ui/margin_screen.gd").new()
	var spare2: Dictionary = _gs.spare_weapons()[0]
	margin._on_spare_pressed(spare2)
	margin._on_slot_pressed(3)
	_check(_gs.slot_of(spare2) == 3 and not ring_view.show_finger(), "tap a spare, tap a slot: it goes there, and the finger is done")
	# A ring weapon picked, another ring weapon tapped: that one is picked (no swap), to kit out one after another.
	var ring_a: Dictionary = _gs.equipped[0]
	var ring_b: Dictionary = _gs.equipped[1]
	if not ring_a.is_empty() and not ring_b.is_empty():
		margin._selected = {}
		margin._on_slot_pressed(0)
		margin._on_slot_pressed(1)
		_check(margin._is_selected(ring_b) and _gs.equipped[0] == ring_a and _gs.equipped[1] == ring_b,
			"pick a ring weapon, tap another: the other is picked and nothing moves")
		margin._selected = {}
	# Stickers and gems: tap one on the sheet / in the pouch, then tap the weapon it goes on.
	var sheet_script: GDScript = load("res://scripts/ui/sticker_sheet.gd")
	sb.hints_seen.erase(sheet_script.HINT)
	var keep_stickers: Dictionary = _gs.stickers.duplicate()
	_gs.stickers = {"battery": 2}
	var target: Dictionary = _gs.equipped[3]
	target["stickers"] = []
	margin._on_sticker_tapped("battery")
	_check(margin.info.is_open() and margin.info.text().contains("Battery") and margin.info.action() == "Equip" and margin._held.is_empty(),
		"tap a sticker: a window says what it does, with an Equip button")
	margin.info.press_action()
	_check(not margin.info.is_open() and margin._held == {"sticker": "battery"} and margin.can_take(target), "Equip: it's held, and a weapon with room can take it")
	margin._on_slot_pressed(3)
	_check(target["stickers"] == ["battery"] and int(_gs.stickers["battery"]) == 1 and margin._held.is_empty(), "then tap a ring weapon: it's stuck on")
	_check(not sheet_script.show_finger(), "the sticker finger is done after the first sticker")
	margin._on_sticker_tapped("battery")
	margin.info.press_action()
	margin._on_sticker_tapped("battery")
	_check(margin._held.is_empty() and not margin.info.is_open(), "tapping the held sticker again puts it down")
	var full: Dictionary = _gs.make_weapon("sword", "common")
	full["stickers"] = ["fire"]
	margin._held = {"sticker": "battery"}
	_check(not margin.can_take(full) and not margin._apply_held(full) and margin._held.has("sticker"), "a weapon with no free slot can't take it, and it stays held")
	margin._held = {}
	var keep_pouch: Dictionary = sb.gems.duplicate()
	sb.gems = {"ruby:1": 3}
	var gem_spare: Dictionary = _gs.make_weapon("sword", "epic")
	_gs.weapons.append(gem_spare)
	margin._on_gem_tapped("ruby:1")
	_check(margin.info.action() == "Equip", "tap a gem: the window offers Equip")
	margin.info.press_action()
	margin._on_spare_pressed(gem_spare)
	_check(gem_spare.get("gems", []) == ["ruby:1"] and int(sb.gems["ruby:1"]) == 2 and margin._held.is_empty(), "tap a gem, tap an Epic spare: it's set in")
	var pouch_script: GDScript = load("res://scripts/ui/gem_pouch.gd")
	_check(not pouch_script.can_merge("ruby:1", 2) and pouch_script.can_merge("ruby:1", 3) and not pouch_script.can_merge("ruby:5", 3) \
		and pouch_script.next_tier("ruby:1") == "ruby:2", "3 → 1 shows for 3 of a gem below the top tier")
	_gs.weapons.erase(gem_spare)
	target["stickers"] = []
	sb.gems = keep_pouch
	_gs.stickers = keep_stickers
	margin.free()
	_check(load("res://scripts/ui/friend_level.gd").max_level() == int(bal.section("friend_levels")["max"]), "one pip per friend level")
	_gs.equip_best()

	print("Boss loot:")
	var owned: int = _gs.weapons.size()
	_gs.add_boss_loot(3, [0, 30, 40, 24, 6])
	_check(_gs.pending_loot.is_empty() and _gs.weapons.size() == owned + 3, "boss loot goes straight to your weapons")
	_check(not _gs.has_method("reroll_loot"), "no loot rerolls")
	var old_page := {"weapons": [], "equipped": [], "pending_loot": [{"id": 900, "type": "bow", "rarity": "rare", "rerolls": 2}]}
	var keep_weapons: Array[Dictionary] = _gs.weapons.duplicate()
	var keep_equipped: Array[Dictionary] = _gs.equipped.duplicate()
	_gs.from_dict(old_page)
	_check(_gs.pending_loot.is_empty() and _gs.weapons.size() == 1 and _gs.weapons[0]["id"] == 900, "loot waiting in an old save joins your weapons")
	_gs.weapons = keep_weapons
	_gs.equipped = keep_equipped
	_gs._next_weapon_id = 1000
	_gs.page_best = 30

	print("Merging:")
	# Only the ones below are uncommon spares, so the merge's partners are known.
	_gs.weapons = _gs.weapons.filter(func(x: Dictionary) -> bool: return x["rarity"] != "uncommon" or _gs.slot_of(x) >= 0)
	var trio: Array[Dictionary] = []
	for t in ["staff", "laser_pointer", "mouse_trap"]:
		var x: Dictionary = _gs.make_weapon(t, "uncommon")
		_gs.weapons.append(x)
		trio.append(x)
	_check(not _gs.can_merge(trio[0]) and _gs.merge_partners(trio[0]).is_empty() and not _gs.merge(trio[0]),
		"3 of a rarity but different types don't merge")
	var twin: Dictionary = _gs.make_weapon("staff", "uncommon")
	_gs.weapons.append(twin)
	_check(not _gs.can_merge(trio[0]) and _gs.merge_partners(trio[0]).size() == 1, "2 staffs and a stranger: still one copy short")
	_gs.weapons.append(_gs.make_weapon("staff", "rare"))
	_check(not _gs.can_merge(trio[0]), "a staff of another rarity doesn't count")
	var third: Dictionary = _gs.make_weapon("staff", "uncommon")
	_gs.weapons.append(third)
	var count: int = _gs.weapons.size()
	_check(_gs.can_merge(trio[0]), "3 staffs of the same rarity can merge")
	_check(_gs.merge(trio[0]) and trio[0]["rarity"] == "rare" and trio[0]["type"] == "staff" and _gs.weapons.size() == count - 2,
		"merging raises it one rarity, keeps its kind, and uses up the 2 copies")
	_check(not _gs.weapons.has(twin) and not _gs.weapons.has(third) and _gs.weapons.has(trio[1]) and _gs.weapons.has(trio[2]),
		"the 2 staffs are gone, the other types stay")
	var partners: Array = _gs.merge_partners(trio[0])
	_check(partners.all(func(p: Dictionary) -> bool: return p["rarity"] == "rare" and p["type"] == "staff"),
		"it only eats copies of itself")
	for p in partners:
		_gs.unequip(p)
		_gs.weapons.erase(p)
	var twins: int = _gs.weapons.filter(func(p: Dictionary) -> bool: return p["rarity"] == "rare" and p["type"] == "staff" and p["id"] != trio[0]["id"]).size()
	_check(_gs.can_merge(trio[0]) == (twins >= 2), "it merges exactly when 2 more Rare Staffs are there")
	# Three of a kind all in the ring still merge: a spare copy is eaten first, then ring copies,
	# and an eaten ring copy's slot goes to the merged weapon if it was a spare.
	var keep_eq: Array = _gs.equipped.duplicate()
	var r1: Dictionary = _gs.make_weapon("ruler_blade", "common")
	var r2: Dictionary = _gs.make_weapon("ruler_blade", "common")
	var r3: Dictionary = _gs.make_weapon("ruler_blade", "common")
	for x in [r1, r2, r3]:
		_gs.weapons.append(x)
	_gs.equip(r1, 0)
	_gs.equip(r2, 1)
	var pids: Array = _gs.merge_partners(r1).map(func(x: Dictionary) -> int: return int(x["id"]))
	_check(pids == [int(r3["id"]), int(r2["id"])], "partners: the spare copy first, then the ring copy")
	_check(_gs.merge(r3) and r3["rarity"] == "uncommon" and _gs.slot_of(r3) >= 0 and not _gs.weapons.has(r1) and not _gs.weapons.has(r2),
		"a spare merging with 2 ring copies takes a ring slot")
	var r4: Dictionary = _gs.make_weapon("ruler_blade", "common")
	var r5: Dictionary = _gs.make_weapon("ruler_blade", "common")
	var r6: Dictionary = _gs.make_weapon("ruler_blade", "common")
	for x in [r4, r5, r6]:
		_gs.weapons.append(x)
	_gs.equip(r4, 0)
	_gs.equip(r5, 1)
	_gs.equip(r6, 2)
	_check(_gs.equipped.size() >= 3 and _gs.merge(r4) and _gs.slot_of(r4) == 0 and _gs.equipped[1].is_empty() and _gs.equipped[2].is_empty(),
		"3 copies all in the ring merge; the eaten ones leave empty slots")
	_gs.equipped = keep_eq
	_gs.weapons.erase(r3)
	_gs.weapons.erase(r4)

	print("Doodle Studio:")
	var sbk: Node = root.get_node("Sketchbook")
	var skin_script: GDScript = load("res://scripts/figures/doodle_skin.gd")
	var dirty := {"on": true, "body": "not a colour", "head": [{"c": "#ff0000", "w": 99, "p": [0, 0, 5, -5]}, {"c": "<b>", "p": [0.1]}, "junk"]}
	var clean: Dictionary = skin_script.sanitize(dirty)
	_check(clean["body"] == "" and clean["head"].size() == 1 and float(clean["head"][0]["p"][2]) == 1.0 and float(clean["head"][0]["w"]) <= 1.5,
		"a saved drawing is cleaned: bad colours dropped, points and widths clamped")
	var keep_skin: Dictionary = sbk.skin
	sbk.skin = clean
	_check(skin_script.active(), "a drawing that's switched on is used")
	var round_trip: Dictionary = sbk.to_dict()
	sbk.skin = {}
	sbk.from_dict(round_trip)
	_check(sbk.skin.get("head", []).size() == 1 and skin_script.active(), "the drawing survives saving and loading")
	var fig: Node = load("res://scripts/figures/player.gd").new()
	skin_script.apply(fig, Color.BLACK)
	_check(fig.head_style == "custom" and fig.custom_head.size() == 1, "the Doodle wears the drawing")
	sbk.skin["on"] = false
	skin_script.apply(fig, Color.BLACK)
	_check(fig.head_style == "face", "switching it off brings the classic Doodle back")
	sbk.skin = skin_script.sanitize({"on": true, "mode": "free", "free": [{"c": "#8b5a2b", "w": 0.5, "p": [-0.5, 0.5, 0.5, 0.5]}], "head": [{"p": [0, 0, 0.1, 0.1]}]})
	skin_script.apply(fig, Color.BLACK)
	_check(fig.free_drawing.size() == 1 and fig.head_style == "face", "Draw anything replaces the whole figure (the head drawing waits in its mode)")
	sbk.skin = skin_script.sanitize({"on": true, "mode": "parts", "torso": [{"c": "ink", "w": 0.3, "p": [-1, -1, 1, 1]}], "keep": {"torso": false}})
	skin_script.apply(fig, Color.BLACK)
	_check(fig.free_drawing.is_empty() and fig.custom_parts["torso"].size() == 1 and not fig.custom_parts["keep"]["torso"], "Dress the Doodle puts drawings on its bones")
	fig.free()
	sbk.skin = keep_skin

	print("Stickers and skills:")
	var sk: Dictionary = bal.section("skills")
	for fam in ["blade", "bow", "staff", "pen", "throw", "beam", "aura", "trap"]:
		_check(sk.has(fam) and int(sk[fam]["hits"]) > 0, "the %s family has a skill" % fam)
	var plainc: Dictionary = _gs.make_weapon("sword", "common")
	plainc["traits"] = []
	_check(_gs.sticker_slots(plainc) == 1 and _gs.sticker_slots(_gs.make_weapon("sword", "mythic")) == 3, "more sticker slots at higher rarities")
	_gs.stickers = {}
	_check(not _gs.stick(plainc, "fire"), "can't stick what you don't have")
	_gs.add_sticker("fire")
	_gs.add_sticker("gold_star")
	var base_dmg: float = _gs.weapon_damage(plainc)
	_check(_gs.stick(plainc, "fire") and _gs.weapon_element(plainc) == "fire", "a Fire sticker sets the weapon on fire")
	_check(not _gs.stick(plainc, "gold_star"), "a Common has only 1 slot")
	_check(_gs.peel(plainc, 0) and _gs.weapon_element(plainc) == "" and int(_gs.stickers.get("fire", 0)) == 1, "peeling puts it back on the sheet")
	_check(_gs.stick(plainc, "gold_star") and _gs.weapon_damage(plainc) > base_dmg * 1.1, "a Gold Star adds damage")
	var saved: Dictionary = _gs.to_dict()
	_check(saved.has("stickers") and int(saved["stickers"].get("fire", 0)) == 1, "loose stickers are saved")
	var s1: Dictionary = _gs.make_weapon("bow", "uncommon")
	var s2: Dictionary = _gs.make_weapon("bow", "uncommon")
	var s3: Dictionary = _gs.make_weapon("bow", "uncommon")
	for x in [s1, s2, s3]:
		_gs.weapons.append(x)
	var eaten: Array = _gs.merge_partners(s1)
	eaten[0]["stickers"] = ["bolt"]
	var bolts: int = int(_gs.stickers.get("bolt", 0))
	_gs.merge(s1)
	_check(int(_gs.stickers.get("bolt", 0)) == bolts + 1, "merging gives back the eaten weapons' stickers")

	print("Gems:")
	var keep_gems: Dictionary = sbk.gems.duplicate()
	sbk.gems = {}
	_check(_gs.gem_sockets(_gs.make_weapon("sword", "rare")) == 0 and _gs.gem_sockets(_gs.make_weapon("sword", "epic")) == 1 \
		and _gs.gem_sockets(_gs.make_weapon("sword", "mythic")) == 2, "sockets: none below Epic, 1 on Epic, 2 on Mythic")
	_check(_gs.gem_name("ruby:2") == "Polished Ruby", "gems are named by tier")
	var gem_epic: Dictionary = _gs.make_weapon("sword", "epic")
	_check(not _gs.socket(gem_epic, "ruby:1"), "can't socket a gem you don't have")
	for i in 3:
		_gs.add_gem("ruby:1", true)
	_check(_gs.socket(gem_epic, "ruby:1") and _gs.gem_value(gem_epic, "explode") > 0.0 and int(sbk.gems["ruby:1"]) == 2, "socketing moves a gem from the pouch into the weapon")
	_check(not _gs.socket(gem_epic, "ruby:1"), "an Epic has only 1 socket")
	_check(float(_gs.hit_bonus(gem_epic).get("gem_explode", 0.0)) > 0.0, "a socketed gem changes the weapon's hits")
	_check(_gs.unsocket(gem_epic, 0) and int(sbk.gems["ruby:1"]) == 3 and gem_epic["gems"].is_empty(), "taking it out puts it back in the pouch")
	_check(_gs.merge_gems("ruby:1") and not sbk.gems.has("ruby:1") and int(sbk.gems.get("ruby:2", 0)) == 1, "3 Chipped merge into 1 Polished")
	_check(not _gs.merge_gems("ruby:2"), "can't merge without 3")
	sbk.gems["onyx:4"] = 1
	_check(_gs.socket_block(gem_epic, "onyx:4") != "" and not _gs.socket(gem_epic, "onyx:4"), "a Flawless gem is too strong for an Epic")
	var gm_amy: Dictionary = _gs.make_weapon("sword", "mythic")
	sbk.gems["amethyst:5"] = 1
	_check(_gs.socket(gm_amy, "amethyst:5") and _gs.socket(gm_amy, "onyx:4") and _gs.gem_value(gm_amy, "charge") > 0.5, "a Mythic takes 2 gems, up to Radiant")
	_check(sbk.to_dict().has("gems"), "the gem pouch is saved")
	var gm_cleaned: Dictionary = _gs._clean_weapon(gm_amy)
	_check(gm_cleaned["gems"] == ["amethyst:5", "onyx:4"], "socketed gems are saved with the weapon")
	_gs.weapons.append(gm_amy)
	var pouch_before: int = _gs.gem_count()
	_gs.start_page()
	_check(_gs.gem_count() == pouch_before + 2, "a New Edition gives socketed gems back: they're kept forever")
	var gm_e1: Dictionary = _gs.make_weapon("bow", "epic")
	var gm_e2: Dictionary = _gs.make_weapon("bow", "epic")
	var gm_e3: Dictionary = _gs.make_weapon("bow", "epic")
	for x in [gm_e1, gm_e2, gm_e3]:
		_gs.weapons.append(x)
	var gm_food: Array = _gs.merge_partners(gm_e1)
	gm_food[0]["gems"] = ["topaz:1"]
	var topaz_n: int = int(sbk.gems.get("topaz:1", 0))
	_gs.page_best = 999
	_gs.best_line = 999
	_gs.merge(gm_e1)
	_check(int(sbk.gems.get("topaz:1", 0)) == topaz_n + 1, "merging gives back the eaten weapons' gems")
	_gs.line = 5
	_check(_gs.roll_gem_drop("boss") == "", "no gems before Book 3")
	_gs.line = 25
	var gm_drop: String = _gs.roll_gem_drop("boss")
	_check(gm_drop.ends_with(":1") and _gs.gem_valid(gm_drop), "a Book 3 boss drops a Chipped gem")
	_gs.line = 1
	sbk.gems = keep_gems

	print("Save codes and cloud save:")
	var sg: Node = root.get_node("SaveGame")
	var cs: Node = root.get_node("CloudSave")
	var sc_ink: int = sbk.ink
	sbk.ink = 4321
	var sc_code: String = sg.export_code()
	_check(sc_code.begins_with("LD1.") and sc_code.length() < 60000, "a save code is one line of text")
	_check(int(sg.decode(sc_code).get("sketchbook", {}).get("ink", 0)) == 4321, "a save code reads back")
	var sc_bad: String = sc_code.substr(0, sc_code.length() - 12) + "AAAAAAAAAAAA"
	_check(sg.decode(sc_bad).is_empty() and sg.decode("hello").is_empty() and sg.decode("").is_empty(), "a cut-off or changed code is refused")
	_check(sg.import_code("nope") != "", "loading a bad code says what went wrong")
	sbk.ink = 1
	_check(sg.import_code("  " + sc_code + "\n") == "" and sbk.ink == 4321, "loading a code brings the notebook back")
	var sc_a := {"sketchbook": {"best_line_ever": 30, "pages": 2, "ink": 5}, "saved_at": 10.0}
	var sc_b := {"sketchbook": {"best_line_ever": 25, "pages": 9, "ink": 999}, "saved_at": 99.0}
	_check(sg.is_ahead(sc_a, sc_b) and not sg.is_ahead(sc_b, sc_a), "the save that got further wins, not the newest")
	_check(not sg.is_ahead(sc_a, sc_a), "a save isn't ahead of itself")
	var sc_doc: Dictionary = cs.firestore_doc(sg.snapshot())
	_check(sc_doc["fields"].has("code") and int(sc_doc["fields"]["best_line"]["integerValue"]) == sbk.best_line_ever, "the cloud copy holds the save code and the progress")
	_check(int(cs.from_firestore_doc(sc_doc).get("sketchbook", {}).get("ink", 0)) == 4321 and cs.from_firestore_doc({}).is_empty(), "the cloud copy reads back")
	_check(cs.state == 0, "cloud save stays off in headless runs")

	print("Hall of Fame:")
	var hf_name: String = cs.guest_name("abc123")
	_check(hf_name == cs.guest_name("abc123") and hf_name.contains(" #") and hf_name != cs.guest_name("xyz789"), "each guest gets a steady made-up name")
	var hf_doc: Dictionary = cs.score_doc("abc123", sg.snapshot())
	_check(hf_doc["fields"]["name"]["stringValue"] == hf_name and int(hf_doc["fields"]["best_line"]["integerValue"]) == sbk.best_line_ever, "the score holds the name and the furthest page")
	_check(not hf_doc["fields"].has("code") and hf_doc["fields"].size() == 4, "the score shares nothing else")
	var hf_rows: Array = cs.scores_from_query([{"readTime": "x"},
		{"document": {"name": "projects/p/databases/(default)/documents/scores/u1", "fields": {"name": {"stringValue": "Brave Quill #0001"}, "best_line": {"integerValue": "42"}, "edition": {"integerValue": "3"}}}},
		{"document": {"name": "projects/p/databases/(default)/documents/scores/u2", "fields": {}}}])
	_check(hf_rows.size() == 2 and hf_rows[0]["uid"] == "u1" and hf_rows[0]["best_line"] == 42 and hf_rows[1]["best_line"] == 1, "Hall of Fame rows read back from Firestore")
	_check(cs.count_from_aggregation([{"result": {"aggregateFields": {"ahead": {"integerValue": "7"}}}}]) == 7 and cs.count_from_aggregation([]) == 0, "your place reads back from Firestore")
	sbk.ink = sc_ink



func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 1:
		# Autoloads finish loading after _initialize, so the fight is set up here.
		print("Boss fight on Line 10 (simulated):")
		_gs.start_page()
		_start_weapons = _gs.weapons.size()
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
		var drops_min := int(root.get_node("Balance").section("loot")["boss_drops_min"])
		_check(_gs.weapons.size() >= _start_weapons + drops_min, "it dropped at least %d weapon(s)" % drops_min)
		print("TESTS ", "PASSED" if _failures == 0 else "FAILED (%d)" % _failures)
		quit(0 if _failures == 0 else 1)
		return true
	return false
