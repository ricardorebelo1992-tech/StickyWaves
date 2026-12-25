extends SceneTree
## The first-time hints without words (Coach): each one shows once, at its moment, goes away
## when the player does the thing, and never comes back (kept in Sketchbook.hints_seen).
## Run: godot --headless --fixed-fps 60 -s res://tests/coach_test.gd

var _failed := false
var _frame := 0
var _coach: Node
var _ui: Node
var _bf: Node
var _gs: Node
var _sb: Node


func _initialize() -> void:
	seed(7)
	_sb = root.get_node("Sketchbook")
	_gs = root.get_node("GameState")
	# Story strips and the old text notes would hold the stage; this test is about the Coach.
	for id: String in _gs.HINTS:
		if id != "move":
			_sb.hints_seen.append(id)
	for w: Dictionary in root.get_node("Balance").data["worlds"]:
		_sb.hints_seen.append("story_" + String(w["id"]))
		_sb.hints_seen.append("boss_" + String(w.get("boss", "")))
	_sb.hints_seen.append("books_and_pages")
	root.add_child(load("res://scenes/main.tscn").instantiate())
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print(("  ok   " if ok else "  FAIL ") + what)
	if not ok:
		_failed = true


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame


## Waits up to `seconds` for the Coach to show `id`.
func _wait_for(id: String, seconds := 6.0) -> bool:
	for i in int(seconds * 60):
		if _coach.current() == id:
			return true
		await process_frame
	return _coach.current() == id


func _clear_hint() -> void:
	await _wait(int(1.0 * 60))


func _run() -> void:
	_ui = root.get_node("Main").ui
	_coach = _ui.coach
	_bf = root.get_node("Main/Battlefield")
	_gs.hp = 1e9
	_gs.max_hp = 1e9
	var coach_script: GDScript = load("res://scripts/ui/coach.gd")

	# 1. The ghost stick under the Doodle, a moment after the page opens.
	_check(_coach.current() == "", "nothing at the very start")
	_check(await _wait_for("move"), "the ghost stick shows on the page")
	_check(String(_coach._target.get("kind", "")) == "drag", "it's a drag gesture")
	_check(_coach.mouse_filter == Control.MOUSE_FILTER_IGNORE, "it never takes a touch")
	_bf.joystick.press(Vector2.ZERO)
	_bf.joystick.drag(Vector2(60, 0))
	await _wait(60)
	_bf.joystick.release()
	await _wait(5)
	_check("move" in _sb.hints_seen, "walking marks it done")
	_check(_coach.current() != "move", "and it goes away")
	_check(_ui._hint.showing_pic() != "move", "the old move note isn't shown on top")

	# 2. Raising a weapon: the Pencil Case tab glows, then its button.
	_gs.shavings = 100000
	_check(await _wait_for("coach_raise"), "Pencil Case hint when the Sharpener is affordable")
	var tab_rect: Rect2 = _ui.tab_button("Pencil Case").get_global_rect()
	_check(_coach._target.get("kind", "") == "tap" and (_coach._target["rect"] as Rect2).intersects(tab_rect), "points at the Pencil Case tab")
	_ui._show_screen("Pencil Case")
	await _wait(20)
	var btn: Control = _coach._raise_button()
	_check(btn != null and _coach.current() == "coach_raise" and (_coach._target["rect"] as Rect2).intersects(btn.get_global_rect()),
		"inside, it points at the button")
	_check(btn != null and btn.has_method("busy"), "with nothing to merge, it's the Sharpener")
	btn.pressed.emit()
	await _wait(5)
	_check("coach_raise" in _sb.hints_seen and _coach.current() != "coach_raise", "a Sharpener buy ends it")
	_ui._show_screen("Page")

	# 3. The first Sketchbook upgrade.
	_sb.ink = 100000
	_check(await _wait_for("coach_sketch"), "Sketchbook hint once Ink buys something")
	_ui._show_screen("Sketchbook")
	await _wait(20)
	_check(_coach.current() == "coach_sketch" and _coach._sketch_card() != null, "inside, it points at an upgrade card")
	_sb.buy(_coach._sketch_card().upgrade_id)
	await _wait(5)
	_check("coach_sketch" in _sb.hints_seen and _coach.current() != "coach_sketch", "buying ends it")
	_ui._show_screen("Page")

	# 4. A first boss: a red ring round it, the ghost finger slides away.
	var boss_id := String(root.get_node("Balance").data["worlds"][0]["boss"])
	_bf._spawn_enemy(boss_id)
	_check(await _wait_for("coach_boss"), "first boss gets the ring")
	_check(String(_coach._target.get("kind", "")) == "boss", "it's the boss gesture")
	_bf.joystick.press(Vector2.ZERO)
	_bf.joystick.drag(Vector2(0, 60))
	await _wait(80)
	_bf.joystick.release()
	_check("coach_boss" in _sb.hints_seen, "walking away from it ends it")
	for e in _bf.enemies.duplicate():
		_bf.enemies.erase(e)
		e.queue_free()
	await _wait(30)

	# 5. A new weapon turned up: the Margin tab. (The Field Guide's "!" waits for step 6.)
	_sb.unread_guide = false
	await _wait(10)
	_gs.add_weapon(_gs.make_weapon("sword", "common"))
	_check(await _wait_for("coach_weapon"), "a new weapon points at the Margin tab")
	_ui._show_screen("Margin")
	await _wait(5)
	_check("coach_weapon" in _sb.hints_seen, "opening the Margin ends it")
	_ui._show_screen("Page")

	# 6. The Field Guide "!", and an ignored hint is dropped after SHOWS showings.
	_sb.unread_guide = true
	_check(await _wait_for("coach_guide"), "the Field Guide's red \"!\" gets a tap hint")
	for i in coach_script.SHOWS:
		await _wait_for("coach_guide", 2.0)
		_coach._t = coach_script.SHOW_TIME
		await _wait(2)
		_coach._rest["coach_guide"] = 0.0
	await _wait(5)
	_check("coach_guide" in _sb.hints_seen, "ignored %d times, it's dropped for good" % coach_script.SHOWS)

	# 7. Never again: the conditions all hold, nothing shows; the save keeps the ids.
	_gs.add_weapon(_gs.make_weapon("sword", "common"))
	_sb.unread_guide = true
	await _wait(int(4.0 * 60))
	_check(_coach.current() == "", "done hints never come back")
	var saved: Dictionary = _sb.to_dict()
	_sb.hints_seen = []
	_sb.from_dict(saved)
	var all := true
	for id: String in coach_script.STEPS:
		all = all and id in _sb.hints_seen
	_check(all, "every hint id is kept in the save")

	# 8. A seasoned notebook gets none of them.
	_sb.hints_seen = []
	_sb.pages = 2 # A 2nd Edition.
	var fresh: Node = coach_script.new()
	root.add_child(fresh)
	var none_left := true
	for id: String in coach_script.STEPS:
		none_left = none_left and id in _sb.hints_seen
	_check(none_left, "players past their first Edition skip them")
	fresh.queue_free()
	await _wait(2)

	print("COACH TEST ", "FAILED" if _failed else "PASSED")
	# Let the sounds still playing finish cleanly, so nothing leaks at exit.
	var audio := root.get_node("Audio")
	for p: AudioStreamPlayer in audio._pool + audio._music.values():
		p.stop()
	root.get_node("Main").queue_free()
	await _wait(3)
	quit(1 if _failed else 0)
