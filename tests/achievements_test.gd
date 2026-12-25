extends SceneTree
## Headless test for the newer achievements: gear (a full set, a merge to Legendary, Epic in every
## slot), the Daily Page (played, a best on 7 days), the Second Circle, the Doodle Studio (bucket,
## a saved template), 7 days of Daily Doodles and the later Books. Checks the counters are hooked
## where things happen, that "best ever" counters never go back down, that a Daily Page run's
## stand-in notebook doesn't count, and that every row has its own picture.
## Run: godot --headless --fixed-fps 60 -s res://tests/achievements_test.gd

var _failures := 0
var _frame := 0
var _sb: Node
var _gear: Node
var _gs: Node
var _daily: Node
var _goals: Node
var _bal: Node


func _check(ok: bool, what: String) -> void:
	print(("  ok    " if ok else "  FAIL  ") + what)
	if not ok:
		_failures += 1


func _initialize() -> void:
	seed(5)
	root.add_child(load("res://scenes/main.tscn").instantiate())


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 3:
		_sb = root.get_node("Sketchbook")
		_gear = root.get_node("Gear")
		_gs = root.get_node("GameState")
		_daily = root.get_node("Daily")
		_goals = root.get_node("Goals")
		_bal = root.get_node("Balance")
		_list()
		_gear_ones()
		_rings()
		_daily_ones()
		_goal_days()
		_studio()
		_books()
		_load()
	if _frame == 5:
		_check(int(_sb.stats.get("gear_worn", 0)) == 4 and "gear_set" in _sb.achieved, "a loaded save with a full gear set is credited")
		print("TESTS ", "PASSED" if _failures == 0 else "FAILED (%d)" % _failures)
		quit(0 if _failures == 0 else 1)
	return false


func _def(id: String) -> Dictionary:
	for a: Dictionary in _bal.data["achievements"]:
		if a["id"] == id:
			return a
	return {}


func _fresh() -> void:
	_sb.from_dict({})
	_gear.from_dict({})
	_sb.achieved = []
	_sb.stats = {}
	_sb.ink = 0


const NEW := ["gear_set", "gear_legendary", "gear_epic", "daily_1", "daily_best_7", "second_circle", "bucket_1",
	"template_1", "goals_7", "line_60", "line_90", "line_120"]


func _list() -> void:
	print("The list:")
	var ok := true
	var ink_ok := true
	for id: String in NEW:
		var a := _def(id)
		ok = ok and not a.is_empty()
		ink_ok = ink_ok and int(a.get("ink", 0)) >= 1 and int(a.get("ink", 0)) <= 15
	_check(ok, "all %d new achievements are in balance.json" % NEW.size())
	_check(ink_ok, "each pays 1-15 Ink, like the others")
	var src := FileAccess.get_file_as_string("res://scripts/ui/field_guide_screen.gd")
	var drawn := true
	for a: Dictionary in _bal.data["achievements"]:
		if not src.contains('"%s":' % a["stat"]):
			drawn = false
			print("    no picture for ", a["stat"])
	_check(drawn, "every achievement's stat has its own picture in the Field Guide row")


func _gear_ones() -> void:
	print("Gear:")
	_fresh()
	for slot: String in ["helmet", "armour", "boots"]:
		_gear.add(_gear.make(slot, "rare"), true)
	_check(int(_sb.stats.get("gear_worn", 0)) == 3 and not "gear_set" in _sb.achieved, "three slots worn: not yet")
	_gear.add(_gear.make("charm", "common"), true)
	_check("gear_set" in _sb.achieved and _sb.ink == int(_def("gear_set")["ink"]), "all four slots worn: Fully Dressed, Ink paid")
	_gear.take_off("charm")
	_check(int(_sb.stats["gear_worn"]) == 4, "taking a piece off doesn't lower the record")
	_check(not "gear_epic" in _sb.achieved, "no Epic gear yet")
	for i in 3:
		_gear.add(_gear.make("helmet", "epic"), true)
	var epic: Dictionary = {}
	for p: Dictionary in _gear.pieces:
		if p["slot"] == "helmet" and p["rarity"] == "epic":
			epic = p
	_check(int(_sb.stats.get("gear_epic_slots", 0)) == 1, "one slot with an Epic piece")
	_check(_gear.merge(epic) and epic["rarity"] == "legendary", "three Epic helmets merge into a Legendary one")
	_check("gear_legendary" in _sb.achieved and int(_sb.stats.get("gear_legendary", 0)) == 1, "Golden Merge")
	for slot: String in ["armour", "boots", "charm"]:
		_gear.add(_gear.make(slot, "epic"), true)
	_check("gear_epic" in _sb.achieved, "an Epic-or-better piece for all four slots: Epic Kit")


func _rings() -> void:
	print("Second Circle:")
	_fresh()
	_gs.notes.clear()
	_gs.notes_changed.emit()
	_check(int(_sb.stats.get("extra_rings", 0)) == 0 and not "second_circle" in _sb.achieved, "one ring: not yet")
	_gs.notes.assign(["second_circle"])
	_gs.notes_changed.emit()
	_check("second_circle" in _sb.achieved, "the Second Circle note gives a second ring")
	_gs.notes.clear()
	_gs.notes_changed.emit()
	_check(int(_sb.stats["extra_rings"]) == 1, "a New Edition (no notes) keeps the record")


func _daily_ones() -> void:
	print("Daily Page:")
	_fresh()
	var keep: Dictionary = _daily.best.duplicate(true)
	_daily.active = true
	_daily.best = {"100": {"score": 50, "time": 30, "kills": 2, "tries": 1}}
	_daily.changed.emit()
	_check(not "daily_1" in _sb.achieved, "nothing counts while a run's stand-in notebook is loaded")
	_daily.active = false
	_daily.changed.emit()
	_check("daily_1" in _sb.achieved, "one Daily Page played: Page of the Day")
	for d in 5:
		_daily.best[str(101 + d)] = {"score": 10 + d, "time": 1, "kills": 1, "tries": 2}
	_daily.best["110"] = {"score": 0, "time": 0, "kills": 0, "tries": 1} # started, never scored
	_daily.changed.emit()
	_check(int(_sb.stats["daily_best_days"]) == 6 and not "daily_best_7" in _sb.achieved, "a best on 6 days: not yet")
	_check(int(_sb.stats["daily_runs"]) == 12, "every try counts as a Daily Page played")
	_daily.best["111"] = {"score": 7, "time": 7, "kills": 0, "tries": 1}
	_daily.changed.emit()
	_check("daily_best_7" in _sb.achieved, "a best on 7 days: A Week of Bests")
	_daily.best = {"111": {"score": 7, "time": 7, "kills": 0, "tries": 1}}
	_daily.changed.emit()
	_check(int(_sb.stats["daily_best_days"]) == 7, "old days dropping out of the Daily's 30 doesn't lower the record")
	_daily.best = keep


func _goal_days() -> void:
	print("Daily Doodles:")
	_fresh()
	_goals.refresh_day()
	for day in 7:
		for g: Dictionary in _goals.goals:
			g["progress"] = g["target"]
			g["collected"] = false
		for i in _goals.goals.size():
			_goals.collect(i, true)
		if day == 0:
			_goals.collect(0, true)
			_check(int(_sb.stats.get("goal_days", 0)) == 1, "clearing all three counts once a day")
	_check("goals_7" in _sb.achieved, "seven days cleared: A Week of Doodles")


func _studio() -> void:
	print("Doodle Studio:")
	_fresh()
	var store := root.get_node("Store")
	var had_pro: bool = "studio_pro" in store.owned
	store.buy("studio_pro")
	var studio: Variant = load("res://scripts/ui/doodle_studio.gd").new()
	root.add_child(studio)
	studio.strokes().append({"c": "ink", "w": 0.32, "p": [-0.4, -0.4, 0.4, -0.4, 0.4, 0.4, -0.4, 0.4, -0.4, -0.4]})
	studio._on_save()
	_check(not "template_1" in _sb.achieved, "saving your own drawing isn't a template")
	studio = load("res://scripts/ui/doodle_studio.gd").new()
	root.add_child(studio)
	studio.strokes().append({"c": "ink", "w": 0.32, "p": [-0.4, -0.4, 0.4, -0.4, 0.4, 0.4, -0.4, 0.4, -0.4, -0.4]})
	_check(studio.fill_at(Vector2.ZERO) and "bucket_1" in _sb.achieved, "a fill with the bucket: Paint Bucket")
	_check(studio.load_template("robot"), "a template loads")
	studio._on_save()
	_check("template_1" in _sb.achieved, "saving a drawing started from a template: Traced It")
	_sb.skin = {}
	if not had_pro:
		store.owned.erase("studio_pro")


func _books() -> void:
	print("Books:")
	_fresh()
	var guide: GDScript = load("res://scripts/ui/field_guide_screen.gd")
	var row: Control = guide.AchievementRow.new(_def("line_120"))
	_check(row.call("goal_label") == "12·10", "Book 12 is a book marked 12·10")
	row.free()
	_sb.best_line_ever = 95
	_sb.check_achievements()
	_check("line_60" in _sb.achieved and "line_90" in _sb.achieved and not "line_120" in _sb.achieved, "Book 10 reached: Book 6 and 9 done, 12 not yet")


func _load() -> void:
	print("Loading:")
	_gear.from_dict({})
	for slot: String in _gear.slots():
		_gear.add(_gear.make(slot, "common"), true)
	_sb.from_dict({"stats": {"kills": 3}}) # a save from before these counters; checked two frames on
