extends SceneTree
## Settings → "Start over": everything back to a brand-new game; settings and bought things stay.

var f := 0
var ok := true

func _check(c: bool, what: String) -> void:
	if not c:
		print("FAIL: ", what)
		ok = false

func _process(_d: float) -> bool:
	f += 1
	var gs = root.get_node("GameState")
	var sb = root.get_node("Sketchbook")
	if f == 1:
		for n in ["SaveGame", "Daily", "BossRush", "Goals"]:
			root.get_node(n).set("path", "user://start_over_test_%s.json" % n)
		root.get_node("SaveGame").enabled = true
		root.add_child(load("res://scenes/main.tscn").instantiate())
	if f == 30:
		sb.from_dict({"best_line_ever": 77, "pages": 4, "ink": 123, "hints_seen": ["move"], "friends": {"cat": 3}, "gems": {"ruby_1": 2}})
		gs.from_dict({"line": 77, "best_line": 77})
		gs.shavings = 5000
		for i in 4: gs.add_weapon(gs.make_weapon("sword", "epic"))
		root.get_node("SaveGame").save_game()
		root.get_node("Settings").set("music_volume", 0.37)
		root.get_node("SaveGame").start_over()
	if f == 60:
		_check(gs.line == 1 and gs.best_line == 1, "back on Line 1 (line %d)" % gs.line)
		_check(sb.best_line_ever == 1 and sb.pages == 1 and sb.ink == 0, "Sketchbook fresh")
		_check(sb.friends.is_empty() and sb.gems.is_empty() and not "move" in sb.hints_seen, "friends, gems, old hints gone")
		_check(gs.shavings == 0, "no shavings")
		_check(gs.weapons.size() == (root.get_node("Balance").data["starting_loadout"] as Array).size(), "only the starting weapons")
		_check(is_equal_approx(root.get_node("Settings").get("music_volume"), 0.37), "settings kept")
		var data = SaveFile.read_json(root.get_node("SaveGame").path)
		_check(int(data.get("sketchbook", {}).get("best_line_ever", 0)) == 1, "the fresh notebook is what's saved")
		_check(root.get_node_or_null("Main") != null, "the game reloaded")
		for n in ["SaveGame", "Daily", "BossRush", "Goals"]:
			SaveFile.remove(root.get_node(n).get("path"))
		print("START OVER TEST PASSED" if ok else "START OVER TEST FAILED")
		quit()
	return false
