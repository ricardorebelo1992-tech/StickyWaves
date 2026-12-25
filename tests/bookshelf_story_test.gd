extends SceneTree
## The Bookshelf: builds with nothing reached, and with every Book reached and every strip seen
## each open Book offers the right strip thumbnails to watch again (the ending padlocked until
## the boss falls; the Ink Kraken's runs on into the End of Volume 1). Then every Book's comic strips are built and played through, and a strip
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


func _check(cond: bool, what: String) -> void:
	if not cond:
		_ok = false
		print("FAIL: ", what)


## The open Book's strip thumbnails that can be watched (not padlocked), by name.
func _thumbs() -> Dictionary:
	var out := {}
	for b in _screen.body.find_children("*", "Button", true, false):
		if b.is_queued_for_deletion() or b.get_parent().is_queued_for_deletion():
			continue
		if String(b.name) in ["Opening", "Boss", "Ending"]:
			out[String(b.name)] = b
	return out


func _press(label: String) -> int:
	var t := _thumbs()
	if not t.has(label) or t[label].disabled:
		return 0
	t[label].pressed.emit()
	return 1


## Opens Book `book` on the shelf as a tap on its spine would.
func _open(book: int) -> void:
	_screen._selected = book
	_rebuild()


func _rebuild() -> void:
	_screen._dirty = true
	_screen._rebuild_now()


func _process(_delta: float) -> bool:
	_frame += 1
	var all_worlds: Array = root.get_node("Balance").data["worlds"]
	var worlds: Array = all_worlds.filter(func(w: Dictionary) -> bool: return int(w.get("volume", 1)) == 1)
	var sb := root.get_node("Sketchbook")
	var shelf_gd: GDScript = load("res://scripts/ui/bookshelf_screen.gd")
	if _frame == 2:
		_rebuild()
		_check(_screen.body.get_children().filter(func(c: Node) -> bool: return not c.is_queued_for_deletion()).size() == 3, "two shelves and an open Book")
		_check(_press("Opening") == 0, "no story before any Book is reached")
		# Reach Book 1 only: its opening, nothing of Book 2.
		sb.best_line_ever = 1
		sb.bests = {"v1_endless": 1}
		_open(1)
		_check(_press("Opening") == 1, "Book 1 opening to watch")
		_check(_strips.size() == 1 and _strips[0]["kind"] == "open" and _strips[0]["world"] == "notebook", "Opening replays Book 1's opening strip")
		_check(_press("Ending") == 0 and _press("Boss") == 0, "boss and ending padlocked before they're met")
		_check(_thumbs().has("Ending") and _thumbs()["Ending"].disabled, "the ending is there, padlocked")
		_open(2)
		_check(_thumbs().is_empty(), "a locked Book shows no strips")
		_check(not shelf_gd.unlocked(2), "Book 2 locked")
		_check(shelf_gd.shelf_size() == worlds.size(), "one spine per Book")
	if _frame == 4:
		sb.best_line_ever = 200
		sb.bests = {"v1_endless": 200}
		for w: Dictionary in worlds:
			sb.hints_seen.append("story_" + String(w["id"]))
			sb.hints_seen.append("boss_" + String(w["boss"]))
			if not w.get("endless", false):
				sb.hints_seen.append("outro_" + String(w["id"]))
		sb.hints_seen.append("volume_1_end")
		_strips.clear()
		var counts := {"Opening": 0, "Boss": 0, "Ending": 0}
		for w: Dictionary in worlds:
			_open((int(w["from_line"]) - 1) / 10 + 1)
			for k: String in counts:
				counts[k] += _press(k)
		_check(counts["Opening"] == worlds.size(), "every Book's opening to watch")
		_check(counts["Ending"] == worlds.size() - 1, "every Book's ending to watch (not The Last Page's)")
		_check(counts["Boss"] == worlds.size(), "every Book's boss to watch")
		_check(_strips.size() == worlds.size() * 3 - 1, "each thumbnail asks for its strip")
		var kraken: Array = _strips.filter(func(st: Dictionary) -> bool: return st["kind"] == "outro" and st["world"] == "treasure")
		_check(kraken.size() == 1 and kraken[0].get("then", {}).get("title", "") == "The End of Volume 1", "the Ink Kraken's ending runs on into the End of Volume 1")
		_check(_strips.filter(func(st: Dictionary) -> bool: return st.has("then")).size() == 1, "only that one")
		# Book 14, out past Volume 1, opens from The Last Page's spine.
		root.get_node("GameState").line = 135
		_check(shelf_gd.book_for_spine(worlds.size() - 1) == 14 and shelf_gd.spine_of(14) == worlds.size() - 1, "The Last Page's spine is every Book past Volume 1")
		root.get_node("GameState").line = 1
		# Volume 2's shelf: Book 13 opens once the Kraken has fallen and Volume 2 was reached.
		_check(not _thumbs().is_empty(), "still a Book open")
		_screen._selected = 13
		_screen._selected_track = "v2"
		sb.bests = {"v1_endless": 200}
		_rebuild()
		_check(_press("Opening") == 0 and _press("Boss") == 0, "Book 13's strips padlocked before Volume 2 is reached")
		_strips.clear()
		_check(_screen.body.find_child("SwitchTrack", true, false) != null, "the switch shows once the Kraken has fallen")
		sb.bests["v2"] = 125
		sb.hints_seen.append_array(["story_verso", "boss_the_mirror"])
		_strips.clear()
		_rebuild()
		_check(_press("Opening") == 1 and _press("Boss") == 1 and _press("Ending") == 0, "Book 13: opening and boss to watch, ending padlocked")
		_check(_strips.size() == 2 and _strips[0]["world"] == "verso", "Book 13's strips are The Other Side's")
		sb.bests = {}
	if _frame == 6:
		_play_all_strips(all_worlds)
		for art in _strip_gd.panels_for({"kind": "volume", "world": "verso"}):
			var vsc: Node = _scene_gd.new(art, _strip_gd.world_by_id("verso"), "the_mirror", Vector2(330, 300))
			root.add_child(vsc)
			for i in 16:
				vsc.play(i * 0.25)
			vsc.free()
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
			var last_of_volume: bool = String(w["boss"]) == "ink_kraken" or (int(w.get("volume", 1)) == 2 and _scene_gd.next_world_of(w).is_empty())
			_check(has_next == not last_of_volume, "page turns on after " + String(w["id"]))
			if int(w.get("volume", 1)) == 1:
				_check(_scene_gd.boss_outfit(String(w["boss"])) != "", "an outfit drops after " + String(w["id"]))
