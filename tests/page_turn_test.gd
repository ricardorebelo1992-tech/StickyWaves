extends SceneTree
## Page turns and the paper: turns asked for while one is sweeping all run (none is dropped), the
## paper put down under the sheet is the one of the Line the page is on when it covers (not the one
## when the turn began), and a node kept in the UI's look lets go of Settings.changed when it goes.
## Run: godot --headless --fixed-fps 60 -s res://tests/page_turn_test.gd

var _failures := 0
var _gs: Node
var _m: Node


func _check(ok: bool, what: String) -> void:
	print(("  ok    " if ok else "  FAIL  ") + what)
	if not ok:
		_failures += 1


func _initialize() -> void:
	_gs = root.get_node("GameState")
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _go(at: int) -> void:
	_gs.line = at
	_gs.line_changed.emit(at)


func _run() -> void:
	root.get_node("Sketchbook").hints_seen.append_array(["books_and_pages"])
	_gs.from_dict({"line": 100, "best_line": 100, "page_best": 100})
	root.add_child(load("res://scenes/main.tscn").instantiate())
	await _frames(5)
	_m = root.get_node("Main")
	_check(_m.paper.theme_id == "chalkboard", "Book 10 opens on the chalkboard")

	print("A Book change, then an erase turn before the sheet covers")
	_go(101) # Book 11: the turn starts, the blueprint goes down when it covers
	await _frames(5)
	_m.battlefield.page_turn_needed.emit()
	await _frames(120)
	_check(_m.paper.theme_id == "blueprint", "Book 11's blueprint is down (was: kept the chalkboard)")

	print("A Book change, then a setback into the Book before")
	_go(110)
	await _frames(5)
	_go(111) # Book 12 (turn under way)...
	await _frames(5)
	_go(106) # ...knocked back into Book 11 before the sheet covers
	await _frames(120)
	_check(_m.paper.theme_id == "blueprint", "back in Book 11: its blueprint stays (was: Book 12's paper)")
	_go(111)
	await _frames(120)
	_check(_m.paper.theme_id == String(_gs.world().get("theme")), "Book 12's paper after its turn")

	print("The Daily Page puts its paper down and takes it away again")
	var daily := root.get_node("Daily")
	var mine := String(_gs.world().get("theme"))
	daily.start()
	await _frames(5)
	_check(_m.paper.theme_id == String(_gs.world().get("theme")), "the Daily Page's paper while it runs")
	daily.restore()
	await _frames(5)
	_check(_m.paper.theme_id == mine, "back to the notebook's own paper (was: kept the Daily Page's) (%s)" % _m.paper.theme_id)

	print("Two turns asked for at once both run")
	var ran: Array = []
	_m.ui.turn_page(func() -> void: ran.append("a"))
	await _frames(10)
	_m.ui.turn_page(func() -> void: ran.append("b"))
	await _frames(120)
	_check(ran == ["a", "b"], "both callbacks ran once, in order (%s)" % [ran])

	print("A node in the UI's look lets go of Settings.changed when it goes")
	var settings := root.get_node("Settings")
	var before: int = settings.changed.get_connections().size()
	var c := Control.new()
	root.add_child(c)
	_m._follow_theme(c)
	_check(settings.changed.get_connections().size() == before + 1, "connected while up")
	settings.changed.emit()
	_check(c.theme == _m.ui.theme, "follows the theme")
	c.queue_free()
	await _frames(2)
	_check(settings.changed.get_connections().size() == before, "disconnected once freed")
	settings.changed.emit() # would log "Lambda capture at index 0 was freed" before the fix

	print("A story strip counting down gives way to a Margin Notes pick (no deadlock)")
	var strip: Node = _m.find_child("StoryStrip", true, false)
	var picker: Node = _m.find_child("MarginNotesPicker", true, false)
	var n := 0
	while (strip.visible or not strip._queue.is_empty()) and n < 3000: # let earlier strips finish
		await process_frame
		n += 1
	_gs.story_strip_requested.emit({"kind": "boss", "world": "notebook", "boss": "eraser"})
	n = 0
	while not (strip.visible and strip._t > 0.0) and n < 600:
		await process_frame
		n += 1
	_check(strip.visible and strip._t < strip.DELAY, "the strip is counting down")
	var notes: Array = Array(root.get_node("Balance").section("margin_notes")["notes"].keys()).slice(0, 3)
	_gs.notes_offered.emit(notes)
	await _frames(10)
	_check(picker.visible, "the pick comes up first (was: both waited for each other)")
	picker._pick(String(notes[0]))
	await _frames(60)
	_check(picker._choices.is_empty(), "the pick is taken")
	await _frames(120)
	_check(strip._t > strip.DELAY, "then the strip carries on")

	print("PASSED" if _failures == 0 else "FAILED (%d)" % _failures)
	quit(1 if _failures else 0)
