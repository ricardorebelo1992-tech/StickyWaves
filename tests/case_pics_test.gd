extends SceneTree
## Headless test for the Sketchbook / Pencil Case / weapon card picture pass: the screens build
## with no sentence-length labels, weapon stats are StatChips, padlocks say where they open with a
## LockPics book + page (or the next edition), and everything draws a few frames without errors.
## Run: godot --headless --fixed-fps 60 -s res://tests/case_pics_test.gd

const MAX_LABEL := 30

var _failures := 0
var _frame := 0
var _nodes: Array[Node] = []


func _check(ok: bool, what: String) -> void:
	print(("  ok    " if ok else "  FAIL  ") + what)
	if not ok:
		_failures += 1


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 2:
		_run()
	if _frame == 4:
		_check_labels()
	if _frame == 12:
		for n in _nodes:
			n.queue_free()
		print("TESTS ", "PASSED" if _failures == 0 else "FAILED (%d)" % _failures)
		quit(0 if _failures == 0 else 1)
	return false


func _add(c: Control) -> Control:
	c.size = Vector2(680, 1200)
	root.add_child(c)
	_nodes.append(c)
	return c


func _run() -> void:
	var gs := root.get_node("GameState")
	var sb := root.get_node("Sketchbook")
	var LockPics: GDScript = load("res://scripts/ui/lock_pics.gd")
	var WeaponCard: GDScript = load("res://scripts/ui/weapon_card.gd")
	var PencilCaseScreen: GDScript = load("res://scripts/ui/pencil_case_screen.gd")
	var SketchbookScreen: GDScript = load("res://scripts/ui/sketchbook_screen.gd")
	gs.start_page()
	gs.page_best = 14
	sb.pages = 1
	sb.ink = 50

	print("Where a lock opens, as a picture:")
	var epic: Dictionary = gs.make_weapon("shuriken", "epic")
	var legendary: Dictionary = gs.make_weapon("sword", "legendary")
	var rare: Dictionary = gs.make_weapon("bow", "rare")
	var at: int = gs.rarity_unlock_line("legendary")
	_check(LockPics.weapon_target(epic) == {"book": gs.book_of(at), "page": gs.page_of(at)}, "an Epic waits for Legendary's Book and Page")
	_check(LockPics.weapon_target(legendary) == {"edition": true}, "a Legendary waits for a New Edition")
	_check(LockPics.weapon_target(rare).is_empty(), "a Rare on Line 14 is open: no lock")
	_check(LockPics.line_target(10) == {"book": 1, "page": 10}, "Line 10 = Book 1, Page 10")

	print("Weapon card stats as chips:")
	var card: Control = WeaponCard.new(epic)
	var icons: Array = card.chips().map(func(c: Dictionary) -> String: return String(c["icon"]))
	_check(icons.slice(0, 3) == ["damage", "attack_speed", "ring"], "damage, speed and range chips first")
	_check(icons.size() == 3 + epic.get("traits", []).size(), "one chip per trait after them")
	_check(card.tooltip_text.contains("dmg"), "the words live in the tooltip")
	for row: Array in card.chip_rows(160.0):
		_check(load("res://scripts/ui/stat_chips.gd").row_width(row, card.CHIP_H) <= 160.0 or row.size() == 1, "a chip row fits the card")
	_add(card)
	var empty: Control = WeaponCard.new({})
	_check(empty.chips().is_empty(), "an empty slot has no chips")
	_add(empty)

	print("Screens:")
	for t in [["paper_plane", "rare"], ["laser_pointer", "epic"], ["sword", "legendary"], ["bow", "uncommon"]]:
		gs.add_weapon(gs.make_weapon(t[0], t[1]))
	var pc: Control = _add(PencilCaseScreen.new())
	pc._rebuild_now()
	var locked: Array = pc.rows().filter(func(r: Control) -> bool: return r.state() == "locked")
	_check(not locked.is_empty(), "the Pencil Case has locked rows")
	_check(locked.all(func(r: Control) -> bool: return r.tooltip_text != ""), "a locked row keeps the words in its tooltip")
	var sk: Control = _add(SketchbookScreen.new())
	sk._rebuild_now()
	_check(sk.body.get_child_count() > 3, "the Sketchbook builds")


func _check_labels() -> void:
	print("No sentence-length labels:")
	var long: Array[String] = []
	var count := 0
	for n in _nodes:
		for l: Label in n.find_children("*", "Label", true, false):
			if not l.is_visible_in_tree():
				continue
			count += 1
			if l.text.length() > MAX_LABEL:
				long.append(l.text)
	_check(count > 0, "found the labels (%d)" % count)
	_check(long.is_empty(), "every label is %d characters or fewer %s" % [MAX_LABEL, str(long)])
