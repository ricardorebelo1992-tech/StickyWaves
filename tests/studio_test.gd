extends SceneTree
## Headless test for the Doodle Studio paywall: without Doodle Studio Pro only the pencil ink,
## fine and medium pens, "Dress the Doodle" and the classic body can be picked; buying Pro
## opens the rest live. A saved drawing is never changed by opening the Studio.
## Run: godot --headless --fixed-fps 60 -s res://tests/studio_test.gd

var _failures := 0
var _frame := 0
var _studio: Variant
var _skin: GDScript
var _done := false
var _widths: Array = []
var _store: Node


func _check(ok: bool, what: String) -> void:
	print(("  ok    " if ok else "  FAIL  ") + what)
	if not ok:
		_failures += 1


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 2:
		_run()
		_check(_done, "the whole test ran")
		print("STUDIO TEST " + ("PASSED" if _failures == 0 else "FAILED (%d)" % _failures))
		quit(1 if _failures > 0 else 0)
	return false


func _run() -> void:
	# Loaded at run time: the autoloads these scripts use only exist once the tree is up.
	_skin = load("res://scripts/figures/doodle_skin.gd")
	_widths = _skin.WIDTHS
	_store = root.get_node("Store")
	var sketchbook := root.get_node("Sketchbook")
	_store.owned.erase("studio_pro")
	_check(not _store.studio_pro(), "Store starts without Doodle Studio Pro")

	# A saved Pro drawing (red bold strokes, a blue body) must survive untouched.
	var saved := {"on": true, "mode": "parts", "body": "#3a7bd5", "keep": {"torso": true, "arm": true, "leg": true},
			"head": [{"c": "#e0413a", "w": _widths[2], "p": [0.0, 0.0, 0.3, 0.3]}],
			"torso": [], "arm": [], "leg": [], "free": []}
	sketchbook.skin = _skin.sanitize(saved)
	var before: String = JSON.stringify(sketchbook.skin)

	_studio = load("res://scripts/ui/doodle_studio.gd").new()
	root.add_child(_studio)
	print("Free tier:")
	_check(_studio.pen_color() == "ink" and is_equal_approx(_studio.pen_width(), _widths[1]), "starts on the pencil ink, medium pen")
	_check(not _studio.pick_color("#e0413a"), "refuses a red pen")
	_check(_studio.pen_color() == "ink", "pen stays pencil ink")
	_check(_studio.paywall_open(), "tapping a locked colour opens the Pro panel")
	var buy: Button = _studio.find_child("Buy", true, false)
	_check(buy != null and buy.text == "Unlock (free in this test build)", "the Buy button says it's free in this test build")
	_studio.hide_paywall()
	for c: String in _skin.COLORS:
		if c != "ink":
			_check(not _studio.pick_color(c), "refuses pen colour " + c)
	_studio.hide_paywall()
	_check(_studio.pick_color("ink"), "allows the pencil ink")
	_check(not _studio.pick_width(_widths[2]), "refuses the bold pen")
	_check(is_equal_approx(_studio.pen_width(), _widths[1]), "pen stays medium")
	_studio.hide_paywall()
	_check(_studio.pick_width(_widths[0]) and _studio.pick_width(_widths[1]), "allows fine and medium pens")
	_check(not _studio.pick_body("#3fae5a"), "refuses a body colour")
	_studio.hide_paywall()
	_check(_studio.body() == "#3a7bd5", "the saved Pro body colour is kept")
	_check(not _studio.pick_mode("free"), "refuses Draw anything")
	_studio.hide_paywall()
	_check(_studio.pick_mode("parts") and _studio.mode() == "parts", "allows Dress the Doodle")
	_check(JSON.stringify(sketchbook.skin) == before, "the saved drawing is unchanged")
	var st: Dictionary = _studio.begin_stroke(Vector2.ZERO)
	_check(not st.is_empty() and st["c"] == "ink", "draws in pencil ink in Dress the Doodle")
	_studio.end_stroke(st)

	print("After buying Doodle Studio Pro:")
	_studio.show_paywall()
	_store.buy("studio_pro")
	_check(_store.studio_pro(), "Store owns studio_pro")
	_check(not _studio.paywall_open(), "the Pro panel closes after buying")
	_check(_studio.pick_color("#e0413a") and _studio.pen_color() == "#e0413a", "allows a red pen")
	_check(_studio.pick_width(_widths[2]) and is_equal_approx(_studio.pen_width(), _widths[2]), "allows the bold pen")
	_check(_studio.pick_body("#3fae5a") and _studio.body() == "#3fae5a", "allows a body colour")
	_check(_studio.pick_mode("free") and _studio.mode() == "free", "allows Draw anything")
	_check(not _studio.paywall_open(), "no Pro panel once owned")
	_studio.close()
	_done = true
