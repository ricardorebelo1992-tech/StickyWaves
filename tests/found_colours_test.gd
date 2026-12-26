extends SceneTree
## Volume 2's found colours: a boss's colour comes from its data (`found_colour` on the boss, or
## its world), beating it on Volume 2 saves the colour once, plays the drip (FoundColourFx) and
## unlocks the matching Doodle ink (earned, never sold); the palette on the Bookshelf shows it.
## Run: godot --headless --fixed-fps 60 -s res://tests/found_colours_test.gd

var _failures := 0
var _frame := 0
var _gs: Node
var _sb: Node
var _store: Node
var _found: Array = []


func _check(ok: bool, what: String) -> void:
	print(("  ok    " if ok else "  FAIL  ") + what)
	if not ok:
		_failures += 1


func _initialize() -> void:
	_gs = root.get_node("GameState")
	_sb = root.get_node("Sketchbook")
	_store = root.get_node("Store")
	_store.reset_for_tests()
	_gs.colour_found.connect(func(id: String, at: Vector2) -> void: _found.append([id, at]))


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 1:
		_data_tests()
		root.add_child(load("res://scenes/main.tscn").instantiate())
		return false
	if _frame == 3:
		_find_tests()
	if _frame == 4:
		_palette_tests()
	if _frame < 6:
		return false
	print("FOUND COLOURS TESTS ", "PASSED" if _failures == 0 else "FAILED (%d)" % _failures)
	quit(0 if _failures == 0 else 1)
	return true


func _data_tests() -> void:
	var fc: GDScript = load("res://scripts/ui/found_colours.gd")
	var bal: Node = root.get_node("Balance")
	print("Data:")
	_sb.colors.clear()
	_check(fc.of_boss("the_mirror") == "grey", "The Mirror holds grey (its world's colour)")
	_check(fc.of_boss("eraser") == "", "a Volume 1 boss holds no colour")
	var slots: Array[String] = fc.slots()
	_check(slots.size() == 12 and slots[0] == "grey", "12 wells, Book 13's first")
	# A new Book's boss declares its own colour in balance.json.
	bal.data["enemies"]["test_boss"] = {"boss": true, "name": "Test", "found_colour": "teal"}
	var built: int = bal.data["worlds"].filter(func(w: Dictionary) -> bool: return int(w.get("volume", 1)) == 2).size()
	bal.data["worlds"].append({"id": "test_book", "volume": 2, "from_line": 999, "boss": "test_boss"})
	_check(fc.of_boss("test_boss") == "teal" and fc.slots()[built] == "teal", "a boss's own found_colour fills the next well")
	_check(fc.color_of("teal").is_equal_approx(Color("#2fa7a0")), "...in its paint")
	bal.data["enemies"]["test_boss"]["found_hex"] = "#123456"
	_check(fc.color_of("teal").is_equal_approx(Color("#123456")), "found_hex overrides the paint")
	bal.data["enemies"].erase("test_boss")
	bal.data["worlds"].pop_back()
	print("Inks:")
	_check(not _store.owns("found_grey"), "grey ink not owned before The Mirror falls")
	_check(not _store.ink("found_grey").is_empty() and String(_store.ink("found_grey")["source"]) == "found", "grey ink is a found ink")
	_store.equip("ink", "found_grey")
	_check(String(_store.equipped["ink"]) == "black", "can't wear an ink not found yet")
	_check(_store.data["products"].all(func(p: Dictionary) -> bool: return not "found_grey" in p.get("grants", [])), "no product sells a found ink")


func _find_tests() -> void:
	print("Finding grey:")
	var fx: Node = root.find_child("FoundColourFx", true, false)
	_check(fx != null and not fx.showing(), "the drip is ready and idle")
	_gs.track = "v1_endless"
	_gs.boss_story("the_mirror")
	_check(not "grey" in _sb.colors and _found.is_empty(), "not on Volume 1's track")
	_gs.track = "v2"
	_gs.boss_story("the_mirror", Vector2(360, 400))
	_check("grey" in _sb.colors, "beating The Mirror on Volume 2 saves grey")
	_check(_found.size() == 1 and _found[0][0] == "grey" and _found[0][1] == Vector2(360, 400), "colour_found fires with where the boss stood")
	_check(fx.showing(), "the drip animation plays")
	_gs.boss_story("the_mirror")
	_check(_found.size() == 1 and _sb.colors.count("grey") == 1, "only once")
	var strip: Node = root.find_child("StoryStrip", true, false)
	_check(strip._other_showing(), "the story strip waits for the drip")
	for i in 260:
		fx._process(1.0 / 60.0)
	_check(not fx.showing(), "the drip ends by itself")
	_check(_sb.to_dict()["colors"] == ["grey"], "saved in the Sketchbook")
	_sb.colors.clear()
	_sb.from_dict({"colors": ["grey"]})
	_check(_sb.colors == ["grey"], "and loaded back")
	print("Grey ink:")
	_check(_store.owns("found_grey"), "grey ink unlocked")
	_check(_store.inks().any(func(k: Dictionary) -> bool: return k["id"] == "found_grey"), "listed with the inks")
	_store.equip("ink", "found_grey")
	_check(String(_store.equipped["ink"]) == "found_grey", "the Doodle can wear it")
	var look: Dictionary = load("res://scripts/figures/doodle_skin.gd").current()
	_check(not look.is_empty(), "the Doodle's look changes to grey ink")
	_store.equipped["ink"] = "black"
	_store.apply_save({"equipped": {"ink": "found_grey"}})
	_check(String(_store.equipped["ink"]) == "found_grey", "worn grey ink survives a reload")


func _palette_tests() -> void:
	print("Palette:")
	_sb.best_line_ever = 200
	_sb.bests = {"v1_endless": 200, "v2": 130}
	var shelf: Node = load("res://scripts/ui/bookshelf_screen.gd").new()
	shelf.size = Vector2(720, 1280)
	root.add_child(shelf)
	shelf._dirty = true
	shelf._rebuild_now()
	var pal: Node = shelf.body.find_child("FoundPalette", true, false)
	_check(pal != null, "the Bookshelf shows Volume 2's palette")
	var fc: GDScript = load("res://scripts/ui/found_colours.gd")
	_check(fc.is_found(fc.slots()[0]) and not fc.is_found(fc.slots()[1]), "grey's well filled, the rest empty")
	_sb.bests = {"v1_endless": 60}
	_sb.best_line_ever = 60
	shelf._dirty = true
	shelf._rebuild_now()
	_check(shelf.body.get_children().filter(func(c: Node) -> bool: return String(c.name) == "FoundPalette" and not c.is_queued_for_deletion()).is_empty(), "no palette before Volume 2 opens")
