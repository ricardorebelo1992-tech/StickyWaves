extends SceneTree
## Daily Doodles: the same three goals for a given day, progress from the game's signals,
## each goal pays once, and they survive a save and load.

var _failed := false


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failed = true
		push_error("FAIL: " + what)
		print("FAIL: ", what)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var goals: Node = root.get_node("Goals")
	var gs: Node = root.get_node("GameState")
	var sb: Node = root.get_node("Sketchbook")

	# Deterministic per day; different days differ; nothing asked that can't be done yet.
	var a: Array = goals.roll(20000, 40, true)
	_check(a.size() == 3, "three goals")
	_check(a == goals.roll(20000, 40, true), "same day, same goals")
	var kinds := {}
	for g: Dictionary in a:
		kinds[g["kind"]] = true
	_check(kinds.size() == 3, "three different kinds")
	var varied := false
	for d in range(20001, 20010):
		varied = varied or goals.roll(d, 40, true) != a
	_check(varied, "other days give other goals")
	for d in range(20000, 20030):
		var early: Array = goals.roll(d, 1, false)
		_check(early.size() == 3, "a new player still gets three goals (day %d)" % d)
		for g: Dictionary in early:
			_check(not g["kind"] in ["boss", "dodge", "notes", "outfit"], "nothing out of reach on day %d: %s" % [d, g["kind"]])

	# Progress from signals: pin today's goals to known kinds.
	goals.refresh_day()
	goals.goals = [
		{"kind": "erase", "target": 3, "progress": 0, "collected": false},
		{"kind": "rarity_up", "target": 1, "progress": 0, "collected": false},
		{"kind": "lines", "target": 2, "progress": 0, "collected": false},
	]
	_check(goals.ready_count() == 0, "nothing ready yet")
	sb.count_kill("basic")
	sb.count_kill("basic")
	_check(int(goals.goals[0]["progress"]) == 2, "kills count toward erase")
	sb.count_kill("basic")
	sb.count_kill("basic")
	_check(int(goals.goals[0]["progress"]) == 3, "progress stops at the target")
	_check(goals.done(0) and goals.ready_count() == 1, "erase done")
	sb.bump("rarity_ups")
	_check(goals.done(1), "a rarity up counts")
	gs.line = 5
	gs.line_changed.emit(5)
	gs.line = 6
	gs.line_changed.emit(6)
	_check(goals.done(2), "cleared Lines count")
	gs.line = 3
	gs.line_changed.emit(3)
	_check(int(goals.goals[2]["progress"]) == 2, "going back doesn't count")

	# Collect: once each; the third adds a sticker.
	var ink0: int = sb.ink
	var sh0: int = gs.shavings
	var got: Dictionary = goals.collect(0)
	_check(int(got.get("shavings", 0)) > 0 and gs.shavings > sh0, "shavings paid")
	_check(sb.ink == ink0 + 1, "one Ink paid")
	_check(String(got["sticker"]) == "", "no sticker before all three")
	_check(goals.collect(0).is_empty(), "collects only once")
	_check(sb.ink == ink0 + 1, "no double Ink")
	_check(goals.ready_count() == 2, "two left to collect")
	goals.collect(1)
	var stickers0: int = 0
	for k: String in gs.stickers:
		stickers0 += int(gs.stickers[k])
	got = goals.collect(2)
	var stickers1: int = 0
	for k: String in gs.stickers:
		stickers1 += int(gs.stickers[k])
	_check(String(got["sticker"]) != "" and stickers1 == stickers0 + 1, "a sticker for all three")
	_check(goals.ready_count() == 0, "all collected")

	# Save and load.
	goals.enabled = true
	goals.path = "user://goals_test.json"
	goals.goals[1]["collected"] = false
	goals.goals[1]["progress"] = 0
	goals.save()
	var saved: Dictionary = goals.to_dict()
	goals.goals = []
	goals.day = -1
	goals.load_goals()
	_check(goals.to_dict() == saved, "save/load round trip")
	_check(bool(goals.goals[0]["collected"]) and not bool(goals.goals[1]["collected"]), "collected flags kept")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://goals_test.json"))
	goals.from_dict({"day": 5, "goals": [{"kind": "nope"}]})
	_check(goals.day == -1, "a broken file rolls afresh")
	goals.enabled = false

	# A new day: yesterday's finished-but-uncollected goal is paid, then new goals come.
	goals.day = goals.today() - 1
	goals.goals = [
		{"kind": "erase", "target": 3, "progress": 3, "collected": false},
		{"kind": "lines", "target": 3, "progress": 1, "collected": false},
		{"kind": "rarity_up", "target": 1, "progress": 0, "collected": false},
	]
	var ink1: int = sb.ink
	goals.refresh_day()
	_check(sb.ink == ink1 + 1, "yesterday's finished goal is paid, not lost")
	_check(goals.day == goals.today() and goals.goals.size() == 3, "today's goals rolled")
	_check(goals.ready_count() == 0, "fresh goals start at zero")

	print("goals_test PASSED" if not _failed else "goals_test FAILED")
	quit(1 if _failed else 0)
