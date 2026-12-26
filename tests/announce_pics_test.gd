extends SceneTree
## Headless test for "nobody reads text": every GameState.announce() call anywhere in scripts/
## passes a picture kind that AnnouncePic can draw (so the Hud shows a card, never a sentence),
## every non-fight picture kind draws without errors on its card, and the weapon kit's skill
## button is a picture (its name only in the tooltip).
## Run: godot --headless --fixed-fps 60 -s res://tests/announce_pics_test.gd

## Files we may not edit: their announcements stay text (listed so a new one can't slip in).
const TEXT_ONLY := {"res://scripts/autoload/cloud_save.gd": 1}

var _failures := 0
var _frame := 0
var _cards: Array = []


func _check(ok: bool, what: String) -> void:
	print(("  ok    " if ok else "  FAIL  ") + what)
	if not ok:
		_failures += 1


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 2:
		_run()
	if _frame == 2 + 60 * 4:
		var gone := true
		for c: Variant in _cards:
			if is_instance_valid(c):
				gone = false
		_check(gone, "the cards animate through and free themselves")
		print("TESTS ", "PASSED" if _failures == 0 else "FAILED (%d)" % _failures)
		quit(0 if _failures == 0 else 1)
	return false


func _scripts(dir: String, out: Array[String]) -> void:
	var d := DirAccess.open(dir)
	for f in d.get_files():
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	for sub in d.get_directories():
		_scripts(dir.path_join(sub), out)


## Every announce call in `src` (the call's whole text on one line). In game_state.gd the calls
## are bare `announce(`.
func _calls(src: String, bare: bool) -> Array[String]:
	var out: Array[String] = []
	var re := RegEx.create_from_string("(GameState\\.announce\\(|(?<![\\w.])announce\\()" if bare else "GameState\\.announce\\(")
	for m in re.search_all(src):
		var line_start := src.rfind("\n", m.get_start()) + 1
		if src.substr(line_start, m.get_start() - line_start).strip_edges().begins_with("func"):
			continue
		var i := m.get_end()
		var depth := 1
		var in_str := false
		while i < src.length() and depth > 0:
			var ch := src[i]
			if ch == "\"" and src[i - 1] != "\\":
				in_str = not in_str
			elif not in_str:
				if ch == "(" or ch == "[" or ch == "{":
					depth += 1
				elif ch == ")" or ch == "]" or ch == "}":
					depth -= 1
			i += 1
		out.append(src.substr(m.get_start(), i - m.get_start()).replace("\n", " ").replace("\t", ""))
	return out


func _run() -> void:
	var pic_script := load("res://scripts/ui/announce_pic.gd")
	var news := load("res://scripts/ui/news_pics.gd")
	var gs := root.get_node("GameState")

	print("Every announcement in the game is a picture:")
	var files: Array[String] = []
	_scripts("res://scripts", files)
	var re := RegEx.create_from_string("\"kind\":\\s*\"([a-z_]+)\"")
	var total := 0
	for path in files:
		var calls := _calls(FileAccess.get_file_as_string(path), path.ends_with("game_state.gd"))
		if calls.is_empty():
			continue
		if TEXT_ONLY.has(path):
			_check(calls.size() <= int(TEXT_ONLY[path]), "%s: only its known text-only call(s) (%d)" % [path.get_file(), calls.size()])
			continue
		for c in calls:
			total += 1
			var m := re.search(c)
			var kind := m.get_string(1) if m else ""
			_check(kind != "" and pic_script.handles({"kind": kind}),
				"%s: %s -> %s" % [path.get_file(), c.substr(0, 60), kind if kind != "" else "NO PICTURE"])
	_check(total >= 40, "found the game's announcements (%d)" % total)

	print("The new picture kinds draw:")
	var w: Dictionary = gs.make_weapon("sword", "epic")
	var samples: Array = [
		{"kind": "book", "book": 2, "world": "napkin"},
		{"kind": "book", "book": 13, "world": "notebook", "continued": true},
		{"kind": "sticker", "id": "fire"}, {"kind": "gem", "key": "ruby:1"},
		{"kind": "gem", "key": "ruby:2", "merged": true}, {"kind": "merge", "weapon": w},
		{"kind": "achievement", "amount": 3}, {"kind": "thanks"}]
	for id: String in root.get_node("Balance").section("page_paths")["paths"]:
		samples.append({"kind": "path", "id": id})
	for id: String in root.get_node("Balance").section("margin_notes")["notes"]:
		samples.append({"kind": "note", "id": id})
	for st: Dictionary in root.get_node("Balance").section("book_stars")["stars"]:
		samples.append({"kind": "star", "id": String(st["id"]), "amount": 5})
	for k: String in news.KINDS:
		_check(pic_script.handles({"kind": k}), "AnnouncePic handles %s" % k)
	var fits := true
	for pic: Dictionary in samples:
		var card: Control = pic_script.new(pic, Vector2(360, 285))
		root.add_child(card)
		_cards.append(card)
		if card.size.x > 700.0 or card.size.y > 300.0 or card.position.y < 150.0:
			fits = false
			print("    card too big or over the top bar: ", pic, " ", card.size)
	_check(fits, "every card fits under the top bar")

	print("The Hud shows a card, not a line of text:")
	var hud: Control = load("res://scripts/ui/hud.gd").new()
	hud.size = Vector2(720, 150)
	root.add_child(hud)
	gs.add_sticker("fire")
	_check(hud._pic != null and String(hud._pic.kind) == "sticker", "a new sticker shows as its card")
	_cards.append(hud._pic)

	print("Weapon kit:")
	var src := FileAccess.get_file_as_string("res://scripts/ui/weapon_kit.gd")
	_check(src.find("skill_name") < 0, "the skill button never writes the skill's name")
	var kit: Control = load("res://scripts/ui/weapon_kit.gd").new(w)
	root.add_child(kit)
	var btn: Control = kit.get_child(0)
	_check(btn.tooltip_text.find(String(root.get_node("Balance").section("skills")["blade"]["name"])) >= 0, "the name is still in the tooltip")
