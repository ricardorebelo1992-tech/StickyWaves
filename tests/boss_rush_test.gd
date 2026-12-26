extends SceneTree
## The Boss Rush: unlocked only after the last Book's boss, every Book's boss in order on its own
## paper with the real loadout, the best time and most bosses kept, Ink per new best, the Crown
## Ring given once, and the real notebook saved meanwhile and back whole afterwards.
## Run: godot --headless --fixed-fps 60 -s res://tests/boss_rush_test.gd

const LIMIT := 60 * 420

var _failed := false
var _frame := 0
var _rush: Node
var _daily: Node
var _gs: Node
var _sb: Node
var _bf: Node
var _real_ids: Array = []
var _real_notes: Array = []
var _lines: Array = []
var _bosses: Array = []
var _papers_ok := true
var _result: Dictionary = {}
var _phase := ""


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failed = true
		push_error("FAIL: " + what)
		print("FAIL: ", what)


func _initialize() -> void:
	seed(7)
	root.add_child(load("res://scenes/main.tscn").instantiate())


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 2:
		_static_checks()
		_start_full_run()
	elif _phase == "full":
		_watch_run()
		if _daily.ended or _frame >= LIMIT:
			_finish_full_run()
			_short_run()
			_done()
			return true
	return false


func _done() -> void:
	print("BOSS RUSH TEST ", "FAILED" if _failed else "PASSED")
	quit(1 if _failed else 0)


func _static_checks() -> void:
	_rush = root.get_node("BossRush")
	_daily = root.get_node("Daily")
	_gs = root.get_node("GameState")
	_sb = root.get_node("Sketchbook")
	_bf = root.get_node("Main/Battlefield")
	var worlds: Array = root.get_node("Balance").data["worlds"]
	# Every Book's boss, Book 1 to the last, never The Last Page.
	var order: Array = _rush.order()
	_check(order.size() == 12, "twelve bosses (%d)" % order.size())
	for i in order.size():
		var o: Dictionary = order[i]
		_check(int(o["world"]) == i and String(o["boss"]) == String(worlds[i]["boss"]), "boss %d is Book %d's own" % [i + 1, i + 1])
		_check(int(o["line"]) == (i + 1) * 10, "boss %d on its Book's last page (%d)" % [i + 1, int(o["line"])])
	# Unlocked once the last boss is beaten.
	_sb.best_line_ever = 120
	_check(not _rush.unlocked(), "locked before Book 12's boss is beaten")
	_sb.best_line_ever = 121
	_check(_rush.unlocked(), "unlocked after Book 12's boss")

	# Bests, prize and crown, without playing.
	var store: Node = root.get_node("Store")
	store.owned.erase(_rush.CROWN)
	_rush.from_dict({})
	_daily.run_time = 50.0
	_rush.beaten = 3
	var r: Dictionary = _rush.score_run()
	_check(bool(r["new_best"]) and int(r["reward"]) == _rush.REWARD_INK and _rush.furthest == 3 and not bool(r["cleared"]), "3 bosses: a new best, Ink")
	_rush.beaten = 2
	r = _rush.score_run()
	_check(not bool(r["new_best"]) and int(r["reward"]) == 0 and _rush.furthest == 3, "fewer bosses: no prize, furthest kept")
	_daily.run_time = 600.0
	_rush.beaten = 12
	r = _rush.score_run()
	_check(bool(r["cleared"]) and bool(r["crown"]) and int(r["reward"]) == _rush.REWARD_INK and is_equal_approx(_rush.best_time, 600.0), "first full clear: the crown, Ink, a best time")
	_check(store.owns(_rush.CROWN), "the Crown Ring is owned")
	_daily.run_time = 700.0
	r = _rush.score_run()
	_check(not bool(r["crown"]) and int(r["reward"]) == 0 and is_equal_approx(_rush.best_time, 600.0), "a slower clear: best time kept, no second crown")
	_daily.run_time = 500.0
	r = _rush.score_run()
	_check(bool(r["new_time"]) and not bool(r["crown"]) and int(r["reward"]) == _rush.REWARD_INK and is_equal_approx(_rush.best_time, 500.0), "a faster clear: new best time and Ink, still one crown")
	var copy: Dictionary = JSON.parse_string(JSON.stringify(_rush.to_dict()))
	_rush.from_dict({"best_time": "x", "furthest": -4})
	_check(_rush.best_time == 0.0 and _rush.furthest == 0, "a damaged file still loads")
	_rush.from_dict(copy)
	_check(is_equal_approx(_rush.best_time, 500.0) and _rush.furthest == 12 and _rush.crowned and _rush.clears == 3, "bests survive a save")
	_rush.from_dict({})
	_daily.run_time = 0.0


func _start_full_run() -> void:
	# A late player: their own strong weapons, upgrades, a Margin Note and Ink.
	_sb.check_achievements()
	for id: String in ["rush_clear", "rush_fast", "rush_flawless"]: # their Ink is checked in achievements_v2_test
		if not id in _sb.achieved:
			_sb.achieved.append(id)
	_sb.ink = 40
	_sb.ranks = {"damage": 5}
	_sb.ranks_changed.emit()
	_gs.line = 57
	_gs.best_line = 121
	_gs.add_weapon(_gs.make_weapon("flamberge", "mythic"))
	_gs.take_note("sharpened")
	_real_ids = _gs.weapons.map(func(w: Dictionary) -> int: return int(w["id"]))
	_real_notes = _gs.notes.duplicate()
	_rush.run_ended.connect(func(res: Dictionary) -> void: _result = res)
	_gs.line_changed.connect(func(l: int) -> void:
		if _rush.active:
			_lines.append(l))
	_rush.start()
	_check(_rush.active and _daily.active and _daily.kind == "rush", "a rush is on")
	_check(_gs.line == 10 and _bf.is_boss_line(10), "starts on Book 1's boss page")
	_check(_gs.weapons.map(func(w: Dictionary) -> int: return int(w["id"])) == _real_ids, "the real weapons come along")
	_check(int(_sb.ranks.get("damage", 0)) == 5 and _gs.notes == _real_notes, "upgrades and Margin Notes come along")
	_check(is_equal_approx(_gs.hp, _gs.max_hp), "full HP to start")
	var snap: Dictionary = root.get_node("SaveGame").snapshot()
	_check(int(snap["page"]["line"]) == 57 and snap.has("gear"), "the real notebook is what gets saved during a rush")
	_check(not _gs.notes_due(11) and not _gs.paths_due(7), "no Margin Notes or forks in a rush")
	_lines = [_gs.line]
	_phase = "full"


func _watch_run() -> void:
	_gs.hp = _gs.max_hp
	var worlds: Array = root.get_node("Balance").data["worlds"]
	var want := String(worlds[_rush.world_index()]["id"])
	if String(_gs.world()["id"]) != want:
		_papers_ok = false
	for e: Node in _bf.enemies.duplicate():
		if bool(root.get_node("Balance").enemy(e.type_id).get("boss", false)):
			if _bosses.is_empty() or _bosses[-1] != e.type_id:
				_bosses.append(e.type_id)
		if not e.dying and _frame % 6 == 0:
			e.die(true)


func _finish_full_run() -> void:
	var order: Array = _rush.order()
	var want_lines := order.map(func(o: Dictionary) -> int: return int(o["line"]))
	var want_bosses := order.map(func(o: Dictionary) -> String: return String(o["boss"]))
	_check(_daily.ended, "the rush ended (frame %d, line %d)" % [_frame, _gs.line])
	_check(_lines == want_lines, "pages in order %s" % str(_lines))
	_check(_bosses == want_bosses, "bosses in order %s" % str(_bosses))
	_check(_papers_ok, "each boss on its own Book's paper")
	_check(bool(_result.get("cleared", false)) and bool(_result.get("crown", false)), "a full clear, crown given")
	_check(int(_result.get("reward", 0)) == _rush.REWARD_INK and _rush.furthest == 12 and _rush.best_time > 0.0, "best kept, prize paid")
	_check(_rush.boons.size() == 11 and _gs.notes.size() == _real_notes.size() + 11, "a boon after every boss but the last")
	_daily.restore()
	_check(not _daily.active and _daily.kind == "" and not _rush.active, "the rush is over")
	_check(_gs.line == 57, "back on the real page")
	_check(_gs.weapons.map(func(w: Dictionary) -> int: return int(w["id"])) == _real_ids, "real weapons back")
	_check(_gs.notes == _real_notes, "the rush's boons are gone")
	_check(_sb.ink == 40 + _rush.REWARD_INK, "Ink back, plus the prize (%d)" % _sb.ink)
	_check(int(_sb.ranks.get("damage", 0)) == 5 and _sb.best_line_ever == 121, "upgrades and best page back")


func _short_run() -> void:
	# Erased by Book 2's boss: no new best (12 already), nothing paid, notebook back.
	var before: float = _rush.best_time
	_rush.start()
	_rush.boss_down()
	_check(_gs.line == 20 and _rush.world_index() == 1, "the next boss's Book")
	var r: Dictionary = _daily.end_run()
	_check(int(r["beaten"]) == 1 and not bool(r["cleared"]) and int(r["reward"]) == 0 and not bool(r["crown"]), "erased early: no prize, no crown")
	_check(is_equal_approx(_rush.best_time, before) and _rush.furthest == 12, "bests kept")
	_daily.restore()
	_check(_gs.line == 57 and _sb.ink == 40 + _rush.REWARD_INK and _gs.notes == _real_notes, "the real notebook back again")
	# The Daily Page still works after a rush.
	_daily.start()
	_check(_daily.active and _daily.kind == "daily" and not _rush.active and _gs.line == 1, "a Daily Page after a rush")
	_daily.restore()
	_check(_gs.line == 57, "and back")
