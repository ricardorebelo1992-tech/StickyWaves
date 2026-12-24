extends SceneTree
## Headless test for the show-don't-tell pass: Margin Notes, path-fork cards and rare-find traits
## as StatChips (icon, arrow, number) built from the data; Field Guide achievements as drawn rows;
## the armed New Edition button drawing its "what goes, what stays" picture.
## Run: godot --headless --fixed-fps 60 -s res://tests/pictures_test.gd

var _failures := 0
var _frame := 0
var _nodes: Array[Control] = []


func _check(ok: bool, what: String) -> void:
	print(("  ok    " if ok else "  FAIL  ") + what)
	if not ok:
		_failures += 1


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 2:
		_run()
	if _frame == 10:
		# Everything drew a few frames without errors; clean up.
		for n in _nodes:
			n.queue_free()
		print("TESTS ", "PASSED" if _failures == 0 else "FAILED (%d)" % _failures)
		quit(0 if _failures == 0 else 1)
	return false


func _texts(chips: Array) -> Array:
	return chips.map(func(c: Dictionary) -> String: return String(c["icon"]) + " " + String(c["text"]))


func _run() -> void:
	var StatChips: GDScript = load("res://scripts/ui/stat_chips.gd")
	var FieldGuideScreen: GDScript = load("res://scripts/ui/field_guide_screen.gd")
	var NewEditionButton: GDScript = load("res://scripts/ui/new_edition_button.gd")
	var PathPicker: GDScript = load("res://scripts/ui/path_picker.gd")
	var MarginNotesPicker: GDScript = load("res://scripts/ui/margin_notes_picker.gd")
	var gs := root.get_node("GameState")
	var sb := root.get_node("Sketchbook")
	var bal := root.get_node("Balance")
	print("Margin Notes as chips:")
	_check(_texts(StatChips.for_note("sharpened")) == ["damage +15%"], "Sharpened Pencil: pencil ↑ +15%")
	_check(_texts(StatChips.for_note("big_circle")) == ["ring +16"], "Big Circle: ring ↑ +16")
	_check(_texts(StatChips.for_note("sticky_fingers")) == ["sticker_drops ×2"], "Sticky Fingers: sticker ×2")
	var glass: Array = StatChips.for_note("glass_pen")
	_check(_texts(glass) == ["damage +35%", "max_hp -20%"], "Glass Pen: the upside first, then the downside")
	_check(int(glass[0]["dir"]) == 1 and bool(glass[0]["good"]) and int(glass[1]["dir"]) == -1 and not bool(glass[1]["good"]),
		"upside = green up arrow, downside = red down arrow")
	var notes: Dictionary = bal.section("margin_notes")["notes"]
	var all_have := true
	for id: String in notes:
		all_have = all_have and not StatChips.for_note(id).is_empty()
	_check(all_have, "every Margin Note has at least one chip")

	print("Path fork as chips:")
	_check(_texts(StatChips.for_path("treasure")) == ["scribbles ×0.6", "shavings ×3", "sticker_drops +1"], "Treasure: fewer Scribbles, ×3 shavings, a sticker")
	_check(_texts(StatChips.for_path("challenge")) == ["event ", "elite ", "shavings ×2.5"], "Challenge: an event, an Elite, ×2.5")
	_check(_texts(StatChips.for_path("rest")) == ["heal_full 100%", "scribbles ×0.5"], "Rest: full heal, half the Scribbles")
	var fewer: Dictionary = StatChips.for_path("rest")[1]
	_check(int(fewer["dir"]) == -1 and bool(fewer["good"]), "fewer Scribbles is a down arrow, and good")

	print("Rare-find traits as chips:")
	var w: Dictionary = gs.make_weapon("sword", "legendary")
	w["traits"] = [{"id": "boss", "v": 28}, {"id": "dmg", "v": 8}]
	_check(_texts(StatChips.for_traits(w)) == ["boss +28%", "damage +8%"], "+28% boss · +8% dmg -> eraser +28%, pencil +8%")
	_check(StatChips.row_width(StatChips.for_traits(w), 40.0) > StatChips.row_width(StatChips.for_traits({}), 40.0), "a row has a width")

	print("Field Guide achievements:")
	var list: Array = bal.data["achievements"]
	var line_def: Dictionary = list.filter(func(a: Dictionary) -> bool: return a["id"] == "line_30")[0]
	var kills_def: Dictionary = list.filter(func(a: Dictionary) -> bool: return a["id"] == "kills_500")[0]
	var row_l: Control = FieldGuideScreen.AchievementRow.new(line_def)
	var row_k: Control = FieldGuideScreen.AchievementRow.new(kills_def)
	_check(row_l.call("goal_label") == "3·10", "Book 3, Page 10 is a book marked 3·10")
	_check(row_k.call("goal_label") == "×500", "Beat 500 Scribbles is a Scribble ×500")
	_check(String(row_k.tooltip_text).contains("Beat 500 Scribbles"), "the sentence lives in the tooltip")
	row_l.free()
	row_k.free()
	var guide: Control = FieldGuideScreen.new()
	guide.size = Vector2(620, 1000)
	root.add_child(guide)
	_nodes.append(guide)
	guide._page = "Achievements"
	guide.visible = true
	guide._dirty = true
	guide._rebuild_now()
	_check(guide.body.find_children("*", "Label", true, false).filter(func(l: Label) -> bool: return l.text.contains("Each pays")).is_empty(),
		"no 'Each pays a little Ink' sentence")
	var rows: Array = guide.body.get_children().filter(func(n: Node) -> bool: return is_instance_of(n, FieldGuideScreen.AchievementRow))
	_check(rows.size() == list.size(), "one drawn row per achievement")

	print("New Edition, armed:")
	sb.pages = 1
	var b: Control = NewEditionButton.new()
	b.size = Vector2(560, 200)
	b.payout = 5
	b.confirming = true
	root.add_child(b)
	_nodes.append(b)
	b.queue_redraw()
	_check(b.confirming, "the armed button draws the reset picture")

	print("Pickers:")
	var pp: Control = PathPicker.new()
	var mp: Control = MarginNotesPicker.new()
	_check(pp._heading()[1] == "" and mp._heading()[1] == "", "no sentence under the heading")
	_check(_texts(pp._card_chips("rest")) == _texts(StatChips.for_path("rest")) and _texts(mp._card_chips("sharpened")) == ["damage +15%"],
		"the cards use the chips")
	pp.free()
	mp.free()
