extends SceneTree
## The Bookshelf's story section: builds with nothing reached, and with every Book reached and
## every note seen (all entries unfolded), shows the right texts and the End of Volume 1 button.
## Run: godot --headless --fixed-fps 60 -s res://tests/bookshelf_story_test.gd

var _frame := 0
var _screen: Node
var _ok := true
var _pages := 0


func _initialize() -> void:
	var sb := root.get_node("Sketchbook")
	sb.best_line_ever = 0
	sb.hints_seen.clear()
	_screen = load("res://scripts/ui/bookshelf_screen.gd").new()
	_screen.size = Vector2(720, 1280)
	root.add_child(_screen)
	root.get_node("GameState").story_page_requested.connect(func(_p: Dictionary) -> void: _pages += 1)


func _texts() -> String:
	var out := ""
	for c in _screen.body.get_children():
		if c.is_queued_for_deletion():
			continue
		if c is Label or c is Button:
			out += String(c.text) + "\n"
	return out


func _check(cond: bool, what: String) -> void:
	if not cond:
		_ok = false
		print("FAIL: ", what)


func _rebuild() -> void:
	_screen._dirty = true
	_screen._rebuild_now()


func _process(_delta: float) -> bool:
	_frame += 1
	var worlds: Array = root.get_node("Balance").data["worlds"]
	var sb := root.get_node("Sketchbook")
	if _frame == 2:
		_rebuild()
		var t := _texts()
		_check(not "The Story So Far" in t, "no story before any Book is reached")
		for w: Dictionary in worlds:
			_check(not String(w["story"]) in t, "no story text at 0")
		# Reach Book 1 only: one folded entry, nothing of Book 2.
		sb.best_line_ever = 1
		_rebuild()
		t = _texts()
		_check("The Story So Far" in t and "Volume 1" in t, "story heading at Book 1")
		_check("Book 1: " in t and not "Book 2: Graph" in t, "only Book 1 listed")
		_screen._story_open[1] = true
		_rebuild()
		t = _texts()
		_check(String(worlds[0]["story"]) in t, "Book 1 opening shown when unfolded")
		_check("to read how this Book ends" in t, "Book 1 ending hidden before its boss")
		_check(not "Read: The End of Volume 1" in t, "no Volume 1 end button yet")
	if _frame == 4:
		sb.best_line_ever = 200
		for w: Dictionary in worlds:
			sb.hints_seen.append("story_" + String(w["id"]))
			if w.has("outro"):
				sb.hints_seen.append("outro_" + String(w["id"]))
		sb.hints_seen.append("volume_1_end")
		for w: Dictionary in worlds:
			_screen._story_open[(int(w["from_line"]) - 1) / 10 + 1] = true
		_rebuild()
		var t := _texts()
		_check("The Last Page\n" in t, "The Last Page heading")
		for w: Dictionary in worlds:
			_check(String(w["story"]) in t, "opening of " + String(w["id"]))
			if w.has("outro"):
				_check(String(w["outro"]) in t, "closing of " + String(w["id"]))
		_check(not "to read how this Book ends" in t, "no locked endings when all seen")
		var found := false
		for c in _screen.body.get_children():
			if c is Button and c.text == "Read: The End of Volume 1" and not c.is_queued_for_deletion():
				found = true
				c.pressed.emit()
		_check(found, "End of Volume 1 button")
		_check(_pages == 1, "button asks for the story page")
	if _frame < 6:
		return false
	print("BOOKSHELF STORY TEST ", "PASSED" if _ok else "FAILED")
	quit(0 if _ok else 1)
	return true
