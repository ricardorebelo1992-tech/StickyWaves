extends SceneTree
## Headless test for the top bar (Hud): short numbers, and announcements shown as pictures
## (AnnouncePic) when they carry one, as text otherwise, with the text still announced.
## Run: godot --headless --fixed-fps 60 -s res://tests/hud_test.gd

var _failures := 0
var _frame := 0
var _hud: Control


func _check(ok: bool, what: String) -> void:
	print(("  ok    " if ok else "  FAIL  ") + what)
	if not ok:
		_failures += 1


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 2:
		_run()
	if _frame == 2 + 60 * 7:
		_check(_hud.find_children("*", "AnnouncePic", false, false).is_empty(), "picture cards free themselves when done")
		print("TESTS ", "PASSED" if _failures == 0 else "FAILED (%d)" % _failures)
		quit(0 if _failures == 0 else 1)
	return false


func _run() -> void:
	var hud_script := load("res://scripts/ui/hud.gd")
	var pic_script := load("res://scripts/ui/announce_pic.gd")
	var gs := root.get_node("GameState")
	print("Short numbers:")
	_check(hud_script.compact(950) == "950" and hud_script.compact(9999) == "9999", "small counts stay whole")
	_check(hud_script.compact(12345) == "12.3K", "12345 -> 12.3K")
	_check(hud_script.compact(223512528) == "223.5M", "223512528 -> 223.5M")
	_check(hud_script.compact(2000000) == "2M", "2000000 -> 2M (no .0)")
	_check(hud_script.compact(999999) == "1M", "999999 rounds up to 1M, not 1000K")
	_check(hud_script.compact(4.2e9) == "4.2B", "4.2e9 -> 4.2B")

	print("Announcements:")
	_check(pic_script.handles({"kind": "scribble", "id": "basic"}) and not pic_script.handles({}) and not pic_script.handles({"kind": "??"}),
		"only known kinds are drawn as pictures")
	_hud = hud_script.new()
	_hud.size = Vector2(720, 150)
	root.add_child(_hud)
	var heard: Array[String] = []
	var on_heard := func(t: String) -> void: heard.append(t)
	gs.announced.connect(on_heard)
	gs.announce("New Scribble: Ink Slime! (see the Field Guide)", {"kind": "scribble", "id": "ink_slime"})
	_check(heard == ["New Scribble: Ink Slime! (see the Field Guide)"], "the text is still announced (agent_sim reads it)")
	_check(gs.announce_pic.is_empty(), "the picture is only set while the signal runs")
	_check(_hud.find_children("*", "AnnouncePic", false, false).size() == 1, "a new Scribble shows as a picture card")
	gs.announce("Erased!", {"kind": "erased"})
	gs.announce("The Machine's arm broke! It starts again, slower.")
	_check(heard.size() == 3 and heard[1] == "Erased!", "\"Erased!\" is still announced as text")
	_check(_hud._queue.size() == 2, "later announcements wait their turn")
	var first: Node = _hud._pic
	_check(first != null and first.left <= 1.41, "waiting ones hurry the showing card along")
	gs.announce("Margin Note: Sharpened")
	_check(heard[-1] == "Margin Note: Sharpened", "plain announcements are unchanged")
	gs.announced.disconnect(on_heard)
