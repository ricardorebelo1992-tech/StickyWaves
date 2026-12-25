extends SceneTree
## Headless test for the in-fight announcements as pictures: every GameState.announce() in the
## fight (Battlefield, Enemy) carries a picture kind AnnouncePic draws, every page event and wave
## pattern has its picture, every boss can be drawn on its intro card, and the pick cards show
## pictures (the path fork too).
## Run: godot --headless --fixed-fps 60 -s res://tests/fight_announce_test.gd

var _failures := 0
var _frame := 0
var _hud: Control
var _cards: Array = []


func _check(ok: bool, what: String) -> void:
	print(("  ok    " if ok else "  FAIL  ") + what)
	if not ok:
		_failures += 1


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 2:
		_run()
	if _frame == 2 + 60 * 2:
		# The cards have animated for two seconds; the bosses slid into place.
		var placed := true
		for c: Control in _cards:
			if String(c.kind) == "boss" and absf(c._fig.position.x - c.size.x * 0.5) > 12.0:
				placed = false
		_check(placed, "a boss slides in and stops in the middle of its card")
	if _frame == 2 + 60 * 5:
		_check(_hud.find_children("*", "AnnouncePic", false, false).is_empty(), "the fight cards free themselves when done")
		print("TESTS ", "PASSED" if _failures == 0 else "FAILED (%d)" % _failures)
		quit(0 if _failures == 0 else 1)
	return false


## Every `GameState.announce(...)` call in `path`, joined onto one line each.
func _calls(path: String) -> Array[String]:
	var src := FileAccess.get_file_as_string(path)
	var out: Array[String] = []
	var at := src.find("GameState.announce(")
	while at >= 0:
		var i := at + "GameState.announce(".length()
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
		out.append(src.substr(at, i - at).replace("\n", " "))
		at = src.find("GameState.announce(", i)
	return out


func _run() -> void:
	var pic_script := load("res://scripts/ui/announce_pic.gd")
	var fight_pics := load("res://scripts/ui/fight_pics.gd")
	var balance := root.get_node("Balance")
	var gs := root.get_node("GameState")

	print("Every fight announcement is a picture:")
	var re := RegEx.create_from_string("\"kind\":\\s*\"([a-z_]+)\"")
	for path in ["res://scripts/world/battlefield.gd", "res://scripts/figures/enemy.gd"]:
		var calls := _calls(path)
		_check(calls.size() >= 5, "%s announces things (%d calls)" % [path.get_file(), calls.size()])
		for c in calls:
			var m := re.search(c)
			var kind := m.get_string(1) if m else ""
			_check(kind != "" and pic_script.handles({"kind": kind}), "%s: %s -> %s" % [path.get_file(), c.substr(19, 46), kind if kind != "" else "NO PICTURE"])

	print("Events and wave patterns:")
	for id: String in balance.section("page_events")["events"]:
		_check(fight_pics.EVENT_TAGS.has(id) and String(fight_pics.EVENT_TAGS[id]).split(" ").size() == 1,
			"page event %s has an icon and a one-word tag" % id)
	for p in ["trickle", "swarm", "rows", "ring"]:
		_check(pic_script.handles({"kind": "page", "page": 3, "pattern": p}), "wave pattern %s is drawn" % p)

	print("Cards:")
	_hud = load("res://scripts/ui/hud.gd").new()
	_hud.size = Vector2(720, 150)
	root.add_child(_hud)
	var samples: Array = [{"kind": "last_page", "boss": "eraser"}, {"kind": "page", "page": 4, "pattern": "swarm"},
		{"kind": "page", "page": 2, "pattern": "rows"}, {"kind": "elite"}, {"kind": "elite_down"}, {"kind": "smudge"},
		{"kind": "charge"}, {"kind": "machine", "part": "arms", "broke": true}, {"kind": "machine", "part": "cannon"},
		{"kind": "kraken", "up": true}, {"kind": "kraken", "up": false}, {"kind": "parrot", "amount": 40},
		{"kind": "rage", "id": "eraser"}]
	for id: String in balance.section("page_events")["events"]:
		samples.append({"kind": "event", "id": id})
	var bosses := 0
	for id: String in balance.data["enemies"]:
		if bool(balance.enemy(id).get("boss", false)):
			samples.append({"kind": "boss", "id": id})
			bosses += 1
	_check(bosses >= 10, "every boss gets an intro card (%d)" % bosses)
	var all_ok := true
	for pic: Dictionary in samples:
		var card: Control = pic_script.new(pic, Vector2(360, 285))
		root.add_child(card)
		_cards.append(card)
		var sz: Vector2 = card.size
		if sz.x > 700.0 or sz.y > 300.0 or card.position.y < 150.0:
			all_ok = false
			print("    card too big or over the top bar: ", pic, " ", sz, " ", card.position)
		if String(pic["kind"]) in ["boss", "rage", "smudge"] and (card._fig == null or card._fig.scale.x * card._fig.height > 200.0):
			all_ok = false
			print("    figure missing or too big: ", pic)
	_check(all_ok, "every card fits under the top bar and its figure fits on it")
	_check(pic_script.duration({"kind": "boss"}) > pic_script.duration({"kind": "elite"}), "a boss intro stays a little longer")
	var heard: Array[String] = []
	gs.announced.connect(func(t: String) -> void: heard.append(t))
	gs.announce("THE COMPASS!", {"kind": "boss", "id": "compass"})
	_check(heard == ["THE COMPASS!"], "the text is still announced (the sims read it)")
	_check(_hud._pic != null and String(_hud._pic.kind) == "boss", "a boss shows as its picture card, no line of text")
	_check(is_equal_approx(_hud._announce_time, 3.0), "for 3 seconds")

	print("Pick cards:")
	var sc := load("res://scripts/ui/stat_chips.gd")
	for id: String in balance.section("margin_notes")["notes"]:
		var fx: String = load("res://scripts/ui/note_icon.gd").main_effect(id)
		_check(not sc.for_note(id).is_empty() or fx != "", "Margin Note %s shows chips or its picture, never a sentence" % id)
	var src := FileAccess.get_file_as_string("res://scripts/ui/margin_notes_picker.gd")
	_check(src.find("text[1]") < 0, "the note picker never writes a card's sentence")
	for id: String in balance.section("page_paths")["paths"]:
		_check(FileAccess.get_file_as_string("res://scripts/ui/path_picker.gd").find("\"%s\":" % id) >= 0, "path %s has its own picture" % id)
