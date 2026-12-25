extends SceneTree
## The transition into Volume 2 (VolumeTransition): tapping Volume 2's book plays the long one the
## first time and the short one after, then picks Volume 2 (Book 13) and its opening strip; a tap
## skips it; the Bookshelf's switch plays it too (long the first time, short later, the reverse
## going back to The Last Page) and switches track at its end.
## Run: godot --headless --fixed-fps 60 -s res://tests/volume_transition_test.gd

var _failures := 0
var _gs: Node
var _sb: Node
var _strips: Array = []


func _check(ok: bool, what: String) -> void:
	print(("  ok    " if ok else "  FAIL  ") + what)
	if not ok:
		_failures += 1


func _initialize() -> void:
	_gs = root.get_node("GameState")
	_sb = root.get_node("Sketchbook")
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _tap(at: Vector2) -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	ev.position = at
	return ev


## Puts the save just past the Ink Kraken, on The Last Page.
func _fresh(hints: Array) -> void:
	_sb.from_dict({"best_line_ever": 121, "bests": {"v1_endless": 121}, "hints_seen": hints})
	_gs.from_dict({"line": 121, "best_line": 121})


## Brings up the choice of two books and returns it, ready for a tap.
func _choice() -> Control:
	_gs.story_page_requested.emit({"title": "", "panels": [], "choice": true})
	await _frames(40)
	var page: Node = root.get_node("Main").find_child("StoryPage", true, false)
	return page._choice as Control


## Frames until the track is `t` (or `limit`).
func _until_track(t: String, limit: int) -> int:
	var n := 0
	while _gs.track != t and n < limit:
		await process_frame
		n += 1
	return n


func _run() -> void:
	root.add_child(load("res://scenes/main.tscn").instantiate())
	await _frames(3)
	_gs.story_strip_requested.connect(func(s: Dictionary) -> void: _strips.append(s))
	var vt_gd := load("res://scripts/ui/volume_transition.gd")

	print("The first time, from the choice:")
	_fresh(["volume_1_end"])
	var choice: Control = await _choice()
	choice._gui_input(_tap(choice.book_rect(1).get_center()))
	await process_frame
	var vt: Control = choice.get_node_or_null("VolumeTransition")
	_check(vt != null and vt.mode == vt_gd.Mode.LONG, "tapping Volume 2 plays the long transition")
	_check(vt_gd.HINT in _sb.hints_seen, "and remembers it was seen")
	_check(_gs.track == "v1_endless", "nothing is picked while it plays")
	await _frames(120)
	_check(vt.part("open") > 0.0 or vt.part("beat") > 0.0, "the book beats and opens")
	var n: int = 121 + await _until_track("v2", 600)
	_check(n >= 330 and n <= 400, "it lasts about 6 seconds (%d frames)" % n)
	_check(_gs.track == "v2" and _gs.book_of(_gs.line) == 13, "then Volume 2 is picked: Book 13")
	_check(_strips.any(func(s: Dictionary) -> bool: return s.get("kind", "") == "volume"), "and Volume 2's opening strip plays")
	await _frames(30)
	_check(not is_instance_valid(vt), "the transition goes away")

	print("Later, from the choice again:")
	_gs.switch_track("v1_endless")
	choice = await _choice()
	choice._gui_input(_tap(choice.book_rect(1).get_center()))
	await process_frame
	vt = choice.get_node_or_null("VolumeTransition")
	_check(vt != null and vt.mode == vt_gd.Mode.SHORT, "the short one once the long one was seen")
	n = await _until_track("v2", 600)
	_check(n > 90 and n <= 140, "it is short (%d frames)" % n)

	print("A tap skips it:")
	_fresh(["volume_1_end"])
	choice = await _choice()
	choice._gui_input(_tap(choice.book_rect(1).get_center()))
	await _frames(30)
	vt = choice.get_node_or_null("VolumeTransition")
	vt._gui_input(_tap(Vector2(100, 100)))
	await process_frame
	_check(_gs.track == "v2", "the pick is made at once")
	choice = await _choice()
	choice._gui_input(_tap(choice.book_rect(0).get_center()))
	await _frames(40)
	_check(_gs.track == "v1_endless" and choice.get_node_or_null("VolumeTransition") == null, "The Last Page's book picks straight away, no transition")
	_gs.switch_track("v2")

	print("The Bookshelf's switch:")
	var shelf: Node = null
	var shelf_gd := load("res://scripts/ui/bookshelf_screen.gd")
	for c: Node in root.get_node("Main").find_children("*", "", true, false):
		if c.get_script() == shelf_gd:
			shelf = c
	_check(shelf != null, "the Bookshelf is there")
	shelf._switch()
	await process_frame
	vt = root.get_node("VolumeTransitionLayer/VolumeTransition")
	_check(vt.mode == vt_gd.Mode.BACK and _gs.track == "v2", "back to The Last Page: the reverse plays first")
	shelf._switch() # a second tap while it plays does nothing
	n = await _until_track("v1_endless", 600)
	_check(n > 100 and n < 160, "then The Last Page (%d frames)" % n)
	await _frames(30)
	_check(not root.has_node("VolumeTransitionLayer"), "and it's gone")
	shelf._switch()
	await process_frame
	vt = root.get_node("VolumeTransitionLayer/VolumeTransition")
	_check(vt.mode == vt_gd.Mode.SHORT, "on to Volume 2 again: the short one")
	n = await _until_track("v2", 600)
	_check(_gs.track == "v2" and n < 160, "then Volume 2")
	await _frames(30)
	_sb.hints_seen.erase(vt_gd.HINT)
	_gs.switch_track("v1_endless")
	shelf._switch()
	await process_frame
	vt = root.get_node("VolumeTransitionLayer/VolumeTransition")
	_check(vt.mode == vt_gd.Mode.LONG, "the long one if the Bookshelf is the first way in")
	n = await _until_track("v2", 600)
	_check(n >= 330 and n <= 400, "and it ends on Volume 2 (%d frames)" % n)

	print("VOLUME TRANSITION TESTS ", "PASSED" if _failures == 0 else "FAILED (%d)" % _failures)
	quit(0 if _failures == 0 else 1)
