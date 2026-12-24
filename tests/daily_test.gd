extends SceneTree
## The Daily Page: the page is the same for everyone on a given UTC day, only the best score of a
## day is kept, the prize is paid once a day, a run plays on a fixed loadout with no upgrades,
## the real notebook is what gets saved meanwhile, and it comes back whole afterwards.
## Run: godot --headless --fixed-fps 60 -s res://tests/daily_test.gd

var _failed := false
var _frame := 0
var _daily: Node
var _gs: Node
var _sb: Node
var _real_ids: Array = []
var _goals_before := []


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failed = true
		push_error("FAIL: " + what)
		print("FAIL: ", what)


func _initialize() -> void:
	seed(99)
	root.add_child(load("res://scenes/main.tscn").instantiate())


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 2:
		_static_checks()
		_start_run()
	elif _frame > 2 and _frame < 60 * 40:
		if _frame == 60 * 30:
			_mid_run()
		if not _daily.active or _daily.ended:
			_frame = 60 * 40 # erased early: score it now
	if _frame == 60 * 40:
		_finish_run()
		print("DAILY TEST ", "FAILED" if _failed else "PASSED")
		quit(1 if _failed else 0)
		return true
	return false


func _static_checks() -> void:
	_daily = root.get_node("Daily")
	_gs = root.get_node("GameState")
	_sb = root.get_node("Sketchbook")
	var bal: Node = root.get_node("Balance")
	# The same page all day, for everyone; days differ; never the endless Last Page.
	var p: Dictionary = _daily.page_for(20500)
	_check(p == _daily.page_for(20500), "same day, same page")
	var worlds := {}
	var twists := {}
	for d in range(20500, 20600):
		var q: Dictionary = _daily.page_for(d)
		worlds[q["world"]] = true
		twists[q["twist"]] = true
		_check(not bool(bal.data["worlds"][q["world"]].get("endless", false)), "no endless page (day %d)" % d)
	_check(worlds.size() >= 8, "many Books over 100 days (%d)" % worlds.size())
	_check(twists.size() == _daily.TWISTS.size(), "every twist turns up")
	_check(_daily.today() == floori(Time.get_unix_time_from_system() / 86400.0), "today is the UTC day")

	# Best score kept, prize once a day.
	_daily.best = {}
	_daily.paid = []
	var day: int = _daily.today()
	var r1: Dictionary = _daily.record(day, 60.0, 10) # 160
	_check(int(r1["score"]) == 160 and bool(r1["new_best"]) and int(r1["reward"]) == _daily.REWARD_INK, "first run: best and prize")
	var r2: Dictionary = _daily.record(day, 30.0, 2) # 50
	_check(not bool(r2["new_best"]) and int(r2["best"]) == 160 and int(r2["reward"]) == 0, "a worse retry keeps the best, no second prize")
	var r3: Dictionary = _daily.record(day, 90.0, 20)
	_check(bool(r3["new_best"]) and _daily.best_score(day) == 290 and int(r3["reward"]) == 0, "a better retry is the new best, still one prize")
	_check(int(_daily.record(day - 1, 10.0, 1)["reward"]) == _daily.REWARD_INK, "another day has its own prize")
	# Saved and loaded.
	var copy: Dictionary = JSON.parse_string(JSON.stringify(_daily.to_dict()))
	_daily.from_dict(copy)
	_check(_daily.best_score(day) == 290 and _daily.rewarded(day) and _daily.rewarded(day - 1), "best and prize survive a save")
	_daily.from_dict({"best": {"x": 3, "5": "bad"}, "paid": ["a", -2]})
	_check(_daily.best.has("5") and not _daily.best.has("x") and _daily.paid.is_empty(), "a damaged file still loads")
	_daily.best = {}
	_daily.paid = []

	# Hooks for the twist.
	_daily.active = true
	_daily.run_page = {"world": 0, "twist": "fast", "seed": 1}
	var e: Node = load("res://scripts/figures/enemy.gd").new()
	e.setup("basic", 1)
	var v: float = e.speed
	_daily.tweak(e)
	_check(is_equal_approx(e.speed, v * _daily.FAST_SPEED), "fast day: Scribbles are faster")
	_daily.run_page["twist"] = "giant"
	e.setup("eraser", 10)
	var h: float = e.height
	_daily.tweak(e)
	_check(is_equal_approx(e.height, h * _daily.GIANT_SCALE) and _daily.boss_every() == 5, "giant day: big bosses, more often")
	e.free()
	_daily.run_page["twist"] = "ink_rain"
	_check(_daily.forced_event() == "ink_rain", "ink rain day: every page rains")
	_daily.run_page["twist"] = "one_weapon"
	_check(_daily.loadout(_daily.run_page).size() == 1, "one weapon day: one weapon")
	_daily.active = false


func _start_run() -> void:
	# A player well into the game, with upgrades, Ink and their own weapons.
	_sb.best_line_ever = 40
	_sb.check_achievements() # earned now, so none pays Ink later and muddles the count
	_sb.ink = 50
	_sb.ranks = {"damage": 3, "max_hp": 2}
	_sb.ranks_changed.emit()
	_gs.line = 23
	_gs.best_line = 23
	_gs.add_weapon(_gs.make_weapon("flamberge", "epic"))
	_real_ids = _gs.weapons.map(func(w: Dictionary) -> int: return int(w["id"]))
	var goals: Node = root.get_node("Goals")
	_goals_before = goals.goals.map(func(g: Dictionary) -> int: return int(g["progress"]))
	_check(_daily.unlocked(), "unlocked after Book 1")
	_daily.start()
	var page: Dictionary = _daily.page_for(_daily.today())
	_check(_daily.active and _gs.line == 1, "the run starts on page 1")
	_check(_gs.weapons.size() == _daily.loadout(page).size(), "the fixed loadout")
	_check(_sb.ranks.is_empty() and _sb.ink == 0 and _sb.friend == "", "no upgrades, Ink or Friend in the run")
	_check(is_equal_approx(_gs.max_hp, float(root.get_node("Balance").section("player")["max_hp"])), "base HP")
	_check(String(_gs.world()["id"]) == String(_daily.world_def(page)["id"]), "on the day's Book paper")
	var snap: Dictionary = root.get_node("SaveGame").snapshot()
	_check(int(snap["page"]["line"]) == 23 and int(snap["sketchbook"]["ink"]) == 50, "the real notebook is what gets saved during a run")
	_check(not _gs.notes_due(5) and not _gs.paths_due(7), "no Margin Notes or forks in a run")
	# The Book's own Scribbles come from page 1.
	var bf: Node = root.get_node("Main/Battlefield")
	var wid := String(_daily.world_def(page)["id"])
	var own := 0
	for i in 200:
		var id: String = bf._pick_enemy_type()
		var home: Variant = root.get_node("Balance").enemy(id).get("world", "")
		if (wid in home) if home is Array else String(home) == wid:
			own += 1
	_check(own > 0 or _daily.scribble_of(page) == "basic", "the Book's own Scribbles on page 1 (%d of 200)" % own)


func _mid_run() -> void:
	_check(_daily.run_time > 5.0, "the clock runs (%.1f s)" % _daily.run_time)
	var goals: Node = root.get_node("Goals")
	_check(goals.goals.map(func(g: Dictionary) -> int: return int(g["progress"])) == _goals_before, "the run doesn't count toward Daily Doodles")


func _finish_run() -> void:
	var kills: int = _daily.run_kills
	var r: Dictionary = _daily.end_run() if not _daily.ended else {"reward": _daily.REWARD_INK, "score": _daily.best_score(_daily.today())}
	_check(kills > 0, "Scribbles erased in the run (%d)" % kills)
	_check(int(r["reward"]) == _daily.REWARD_INK, "first run of the day pays")
	_check(_daily.best_score(_daily.today()) == _daily.score_of(_daily.run_time, kills), "best score recorded")
	_daily.restore()
	_check(not _daily.active and _gs.line == 23, "back on the real page")
	_check(_gs.weapons.map(func(w: Dictionary) -> int: return int(w["id"])) == _real_ids, "real weapons back")
	_check(_sb.ink == 50 + _daily.REWARD_INK, "Ink back, plus the prize (%d)" % _sb.ink)
	_check(int(_sb.ranks.get("damage", 0)) == 3 and _sb.best_line_ever == 40, "upgrades and best Line back")
	# A second run the same day: no second prize.
	_daily.start()
	var r2: Dictionary = _daily.end_run()
	_daily.restore()
	_check(int(r2["reward"]) == 0 and _sb.ink == 50 + _daily.REWARD_INK, "no second prize the same day")
