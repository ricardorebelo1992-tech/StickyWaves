extends SceneTree
## The Bookshelf's story section: builds with nothing reached, and with every Book reached and
## every strip seen (all entries unfolded), offers the right strips to watch again and the End of
## Volume 1 button. Then every Book's comic strips are built and played through, and a strip
## asked for plays and goes away by itself.
## Run: godot --headless --fixed-fps 60 -s res://tests/bookshelf_story_test.gd

var _frame := 0
var _screen: Node
var _ok := true
var _pages := 0
var _strips: Array[Dictionary] = []
var _strip: Node
var _strip_gd: GDScript
var _scene_gd: GDScript


func _initialize() -> void:
	var sb := root.get_node("Sketchbook")
	sb.best_line_ever = 0
	sb.hints_seen.clear()
	_strip_gd = load("res://scripts/ui/story_strip.gd")
	_scene_gd = load("res://scripts/ui/strip_scene.gd")
	_screen = load("res://scripts/ui/bookshelf_screen.gd").new()
	_screen.size = Vector2(720, 1280)
	root.add_child(_screen)
	root.get_node("GameState").story_page_requested.connect(func(_p: Dictionary) -> void: _pages += 1)
	root.get_node("GameState").story_strip_requested.connect(func(st: Dictionary) -> void: _strips.append(st))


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


func _press(label: String) -> int:
	var n := 0
	for c in _screen.body.get_children():
		if c is HBoxContainer and not c.is_queued_for_deletion():
			for b in c.get_children():
				if b is Button and b.text == label:
					n += 1
					b.pressed.emit()
	return n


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
		# Reach Book 1 only: one folded entry, nothing of Book 2.
		sb.best_line_ever = 1
		_rebuild()
		t = _texts()
		_check("The Story So Far" in t and "Volume 1" in t, "story heading at Book 1")
		_check("Book 1: " in t and not "Book 2: Graph" in t, "only Book 1 listed")
		_screen._story_open[1] = true
		_rebuild()
		t = _texts()
		_check(_press("Opening") == 1, "Book 1 opening to watch when unfolded")
		_check(_strips.size() == 1 and _strips[0]["kind"] == "open" and _strips[0]["world"] == "notebook", "Opening replays Book 1's opening strip")
		_check(_press("Ending") == 0 and _press("Boss") == 0, "no boss or ending before they're met")
		_check("to see how this Book ends" in t, "Book 1 ending hidden before its boss")
		_check(not "Read: The End of Volume 1" in t, "no Volume 1 end button yet")
	if _frame == 4:
		sb.best_line_ever = 200
		for w: Dictionary in worlds:
			sb.hints_seen.append("story_" + String(w["id"]))
			sb.hints_seen.append("boss_" + String(w["boss"]))
			if not w.get("endless", false):
				sb.hints_seen.append("outro_" + String(w["id"]))
		sb.hints_seen.append("volume_1_end")
		for w: Dictionary in worlds:
			_screen._story_open[(int(w["from_line"]) - 1) / 10 + 1] = true
		_rebuild()
		var t := _texts()
		_check("The Last Page\n" in t, "The Last Page heading")
		_strips.clear()
		_check(_press("Opening") == worlds.size(), "every Book's opening to watch")
		_check(_press("Ending") == worlds.size() - 1, "every Book's ending to watch (not The Last Page's)")
		_check(_press("Boss") == worlds.size(), "every Book's boss to watch")
		_check(_strips.size() == worlds.size() * 3 - 1, "each button asks for its strip")
		_check(not "to see how this Book ends" in t, "no locked endings when all seen")
		var found := false
		for c in _screen.body.get_children():
			if c is Button and c.text == "Read: The End of Volume 1" and not c.is_queued_for_deletion():
				found = true
				c.pressed.emit()
		_check(found, "End of Volume 1 button")
		_check(_pages == 1, "button asks for the story page")
	if _frame == 6:
		_play_all_strips(worlds)
		_strips.clear()
		_strip = _strip_gd.new()
		root.add_child(_strip)
		root.get_node("GameState").story_strip_requested.emit({"kind": "outro", "world": "treasure", "then": {"title": "x", "panels": []}})
		_pages = 0
	if _frame == 10:
		_check(_strip.visible, "a strip asked for comes up")
	if _frame < 10 + int(60.0 * (_strip_gd.duration(2) + 0.5)):
		return false
	_check(not _strip.visible, "the strip goes away by itself")
	_check(_pages == 1, "the End of Volume 1 page follows the Ink Kraken's strip")
	print("BOOKSHELF STORY TEST ", "PASSED" if _ok else "FAILED")
	quit(0 if _ok else 1)
	return true


## Builds every panel of every Book's strips and plays each through, checking the boss is the
## real Scribble and every Book but the last turns to a next one.
func _play_all_strips(worlds: Array) -> void:
	for w: Dictionary in worlds:
		_check(w.has("strip") and String(w["strip"].get("loom", "")) != "", "sound words for " + String(w["id"]))
		var kinds := ["open", "boss"] if w.get("endless", false) else ["open", "boss", "outro"]
		for kind: String in kinds:
			var arts: Array = _strip_gd.panels_for({"kind": kind, "world": w["id"]})
			_check(arts.size() >= 1 and arts.size() <= 3, "%s %s strip has 1 to 3 panels" % [w["id"], kind])
			for art in arts:
				var sc: Node = _scene_gd.new(art, w, String(w["boss"]), Vector2(330, 300))
				root.add_child(sc)
				for i in 16:
					sc.play(i * 0.25)
				if sc._boss != null:
					_check(sc._boss.type_id == String(w["boss"]), "the real boss in " + art)
				sc.free()
		if not w.get("endless", false):
			var has_next: bool = "next" in _strip_gd.panels_for({"kind": "outro", "world": w["id"]})
			_check(has_next == (String(w["boss"]) != "ink_kraken"), "page turns on after " + String(w["id"]))
			_check(_scene_gd.boss_outfit(String(w["boss"])) != "", "an outfit drops after " + String(w["id"]))
