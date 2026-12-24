extends SceneTree
## Headless test for the Second Circle Margin Note: an outer ring of weapon slots, weapons
## filling it, the fight zooming out (and back in on a New Edition), the Margin's ring view
## and saving.
## Run: godot --headless --fixed-fps 60 -s res://tests/rings_test.gd

var _failures := 0
var _frame := 0
var _gs: Node
var _bf: Node2D


func _check(ok: bool, what: String) -> void:
	print(("  ok    " if ok else "  FAIL  ") + what)
	if not ok:
		_failures += 1


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 1:
		root.add_child(load("res://scenes/main.tscn").instantiate())
	if _frame == 3:
		_run()
		print("TESTS ", "PASSED" if _failures == 0 else "FAILED (%d)" % _failures)
		quit(0 if _failures == 0 else 1)
	return false


## Runs the battlefield's camera for `seconds` of 60 fps frames.
func _ease(seconds: float) -> void:
	for i in int(seconds * 60):
		_bf._ease_zoom(1.0 / 60.0)


func _run() -> void:
	seed(7)
	_gs = root.get_node("GameState")
	var bal := root.get_node("Balance")
	_bf = root.get_node("Main/Battlefield")
	var ring = _bf.ring
	var cfg: Dictionary = bal.section("ring")
	var def: Dictionary = _gs.note_def("second_circle")
	var outer_n := int(cfg["outer_slots"])
	_gs.start_page()
	var base: int = _gs.equipped.size()

	print("Offered late, and rarely:")
	_check(not def.is_empty() and int(def.get("from_line", 0)) >= 30, "Second Circle only comes deep into a run")
	var heaviest := 0.0
	for id: String in bal.section("margin_notes")["notes"]:
		if id != "second_circle":
			heaviest = maxf(heaviest, float(_gs.note_def(id).get("weight", 1.0)))
	_check(float(def["weight"]) * 3.0 <= heaviest, "it is a rare pick (a third as likely as the common notes or less)")
	_gs.line = 12
	var early := false
	for i in 300:
		if "second_circle" in _gs.roll_notes(3):
			early = true
	_check(not early, "never offered before its Line")
	_gs.line = int(def["from_line"]) + 5
	var late := false
	for i in 300:
		if "second_circle" in _gs.roll_notes(3):
			late = true
	_check(late, "offered after it")

	print("Slots and weapons:")
	_check(_gs.ring_sizes() == [base], "no outer ring to start with")
	for i in base + outer_n:
		_gs.add_weapon(_gs.make_weapon("sword", "common")) # fill the Doodle's own ring, and spares
	_check(_gs.spare_weapons().size() > 0, "a full ring leaves spares in the Margin")
	var spares_before: int = _gs.spare_weapons().size()
	_gs.take_note("second_circle")
	_check(_gs.ring_sizes() == [base, outer_n] and _gs.equipped.size() == base + outer_n, "Second Circle adds an outer ring of %d slots" % outer_n)
	_gs.add_weapon(_gs.make_weapon("bow", "rare"))
	_check(not _gs.equipped[base].is_empty() and _gs.equipped[base]["type"] == "bow", "a new weapon goes into the outer ring")
	_gs.equip_best()
	var filled := 0
	for i in range(base, _gs.equipped.size()):
		if not _gs.equipped[i].is_empty():
			filled += 1
	_check(filled == outer_n and _gs.spare_weapons().size() == spares_before + 1 - outer_n, "Equip best fills the outer slots from the spares")
	ring._rebuild()
	_check(ring.slots.size() == base + outer_n and ring.ring_of(base) == Vector2i(1, 0) and ring.ring_of(base - 1) == Vector2i(0, base - 1), "the fight's ring knows which slots are outer")
	_check(is_equal_approx(ring.slot_radius(base), ring.radius + float(cfg["ring_gap"])) and is_equal_approx(ring.slot_radius(0), ring.radius), "outer weapons ride further out")
	_check(ring.slot_origin(base).distance_to(ring.position) > ring.slot_origin(0).distance_to(ring.position) + 30.0, "and attack from there")

	print("The camera:")
	_check(_bf.target_zoom() < 0.95 and _bf.target_zoom() > 0.6, "the fight wants to zoom out (%.2f)" % _bf.target_zoom())
	var page: Rect2 = _bf.page_rect
	_ease(0.2)
	_check(_bf.zoom < 1.0 and _bf.zoom > _bf.target_zoom(), "it eases out, not in one jump")
	_ease(5.0)
	_check(is_equal_approx(_bf.zoom, _bf.target_zoom()) and is_equal_approx(_bf.scale.x, _bf.zoom), "then settles zoomed out")
	_check(_bf.play_rect.size.x > page.size.x * 1.05, "the page has more room for Scribbles")
	var outer_px: float = ring.slot_radius(base) * _bf.zoom
	_check(outer_px <= ring.radius + float(cfg["zoom_margin"]) * 0.2 + 1.0, "the outer ring is drawn about where a lone ring would be")

	print("Saved, and gone on a New Edition:")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(_gs.to_dict())) # as written to the save file
	var outer_ids: Array = []
	for i in range(base, _gs.equipped.size()):
		outer_ids.append(int(_gs.equipped[i]["id"]))
	_gs.start_page()
	_check(_gs.ring_sizes() == [base], "a New Edition drops the note and its ring")
	_ease(6.0)
	_check(is_equal_approx(_bf.zoom, 1.0) and is_equal_approx(_bf.play_rect.size.x, page.size.x), "and the camera comes back in")
	_gs.from_dict(saved)
	var back: Array = []
	for i in range(base, _gs.equipped.size()):
		back.append(int(_gs.equipped[i].get("id", -1)))
	_check(_gs.ring_sizes() == [base, outer_n] and back == outer_ids, "loading keeps the outer ring and its weapons")

	print("A third ring, at most:")
	_gs.take_note("second_circle")
	_check(_gs.ring_sizes().size() == 3 and _gs.equipped.size() == base + outer_n * 2, "picked again: a third ring")
	var z2: float = _bf.target_zoom()
	_gs.notes.append("second_circle")
	_gs.recalculate()
	_check(_gs.ring_sizes().size() == 3 and is_equal_approx(_bf.target_zoom(), z2), "never more than %d outer rings" % int(cfg["max_extra_rings"]))
	_gs.notes.pop_back()
	_gs.recalculate()
	var maxed := false
	for i in 300:
		if "second_circle" in _gs.roll_notes(3):
			maxed = true
	_check(not maxed, "not offered once it's maxed")

	print("The Margin's ring:")
	var view: Control = load("res://scripts/ui/ring_view.gd").new()
	view.size = Vector2(680, 600)
	root.add_child(view)
	var seen := {}
	for i in _gs.equipped.size():
		var p: Vector2 = view.slot_pos(i)
		if i == 0 or i == base or i == _gs.equipped.size() - 1:
			_check(view.slot_at(p) == i, "slot %d can be tapped" % i)
		seen[Vector2i(p.round())] = true
	_check(seen.size() == _gs.equipped.size(), "every slot of every ring has its own spot")
	_check(view.slot_pos(base).distance_to(view.ring_center()) > view.slot_pos(0).distance_to(view.ring_center()) + 40.0, "outer slots are drawn on an outer circle")
	view.queue_free()
	_gs.start_page()
