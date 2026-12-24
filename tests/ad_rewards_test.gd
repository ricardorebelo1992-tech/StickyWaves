extends SceneTree
## Headless test for the two optional rewarded ads: doubling the time-away shavings and
## the daily chest (one weapon + shavings, once a day, within the daily ad cap).
## Run: godot --headless --fixed-fps 60 -s res://tests/ad_rewards_test.gd

var _failures := 0
var _frame := 0


func _check(ok: bool, what: String) -> void:
	print(("  ok    " if ok else "  FAIL  ") + what)
	if not ok:
		_failures += 1


func _run() -> void:
	seed(7)
	var gs := root.get_node("GameState")
	var ads := root.get_node("Ads")
	var save := root.get_node("SaveGame")
	gs.start_page()
	gs.line = 20
	gs.page_best = 20
	ads.counts = {}

	print("Time-away shavings, doubled:")
	var before: int = gs.shavings
	save._pay_offline(4.0 * 3600.0)
	var paid: int = save.offline_amount
	_check(paid > 0, "four hours away pays shavings (%d)" % paid)
	_check(gs.shavings - before == paid, "the payout is added once")
	var note: Control = load("res://scripts/ui/welcome_back.gd").new(paid)
	root.add_child(note)
	_check(note.can_double(), "the welcome-back note offers the ad")
	note.watch_ad()
	_check(gs.shavings - before == paid * 2, "after the ad, the amount is paid twice in total")
	_check(not note.can_double(), "it can't be doubled again")
	note.watch_ad()
	_check(gs.shavings - before == paid * 2, "a second tap pays nothing more")
	note.free()
	var none: Control = load("res://scripts/ui/welcome_back.gd").new(0)
	root.add_child(none)
	_check(not none.can_double(), "nothing earned: no ad offered")
	none.free()

	print("Daily chest:")
	ads.counts = {}
	var chest: Control = load("res://scripts/ui/daily_chest_button.gd").new()
	root.add_child(chest)
	_check(chest.state() == "ready" and not chest.button.disabled, "the chest is ready: \"%s\"" % chest.button.tooltip_text)
	var weapons_before: int = gs.weapons.size()
	var shav_before: int = gs.shavings
	var got := []
	chest.opened.connect(func(w: Dictionary, s: int) -> void: got.append([w, s]))
	chest.open_chest()
	_check(gs.weapons.size() == weapons_before + 1, "it gives exactly one weapon")
	_check(gs.shavings > shav_before, "and shavings (+%d)" % (gs.shavings - shav_before))
	var expect: float = gs.line_reward(gs.line) * 2.0 * gs.shavings_mult * float(root.get_node("Balance").section("economy").get("shavings_scale", 1.0))
	_check(absf(float(gs.shavings - shav_before) - expect) <= maxf(2.0, expect * 0.05), "worth about two Lines of play (%d)" % roundi(expect))
	_check(got.size() == 1 and not got[0][0].is_empty(), "the find is announced: %s" % chest.result.text)
	_check(chest.state() == "tomorrow" and chest.button.disabled and "tomorrow" in chest.button.tooltip_text, "then: \"%s\"" % chest.button.tooltip_text)
	var w_after: int = gs.weapons.size()
	var s_after: int = gs.shavings
	chest.open_chest()
	_check(gs.weapons.size() == w_after and gs.shavings == s_after, "a second chest the same day is refused")
	ads.counts = {"_all": 5}
	chest.refresh()
	_check(chest.state() == "cap" and chest.button.disabled and "No more ads today".to_lower() in chest.button.tooltip_text.to_lower(), "at the daily cap: \"%s\"" % chest.button.tooltip_text)
	var capped: Control = load("res://scripts/ui/welcome_back.gd").new(100)
	root.add_child(capped)
	_check(not capped.can_double(), "at the cap the welcome-back note offers no ad")
	capped.free()
	chest.free()


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 1:
		_run() # After the autoloads are ready (Store loads the ad settings in _ready).
	if _frame == 2:
		print("TESTS ", "PASSED" if _failures == 0 else "FAILED (%d)" % _failures)
		quit(0 if _failures == 0 else 1)
	return false
