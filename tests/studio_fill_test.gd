extends SceneTree
## Headless test for the Doodle Studio extras: the fill bucket (fills only a closed area, never
## leaks out of it, uses only the colours the player has), the starter templates (pictures in a
## picker, load and stay editable, Pro-only like "Draw anything") and the walking legs added
## under a free drawing that has none.
## Run: godot --headless --fixed-fps 60 -s res://tests/studio_fill_test.gd

var _failures := 0
var _frame := 0
var _skin: GDScript
var _tpl: GDScript
var _fig: Variant


func _check(ok: bool, what: String) -> void:
	print(("  ok    " if ok else "  FAIL  ") + what)
	if not ok:
		_failures += 1


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 2:
		_skin = load("res://scripts/figures/doodle_skin.gd")
		_tpl = load("res://scripts/figures/doodle_templates.gd")
		_fill_rules()
		_studio_bucket()
		_templates()
		_legs()
	if _frame == 5:
		_check(not bool(_fig._legs.get("legs", true)), "a figure wearing the blob walks on added legs")
		_fig.queue_free()
		print("STUDIO FILL TEST " + ("PASSED" if _failures == 0 else "FAILED (%d)" % _failures))
		quit(1 if _failures > 0 else 0)
	return false


func _square(a: float, w := 0.32) -> Dictionary:
	return {"c": "ink", "w": w, "p": [-a, -a, a, -a, a, a, -a, a, -a, -a]}


## Every row of fill `f` lies within [-lim, lim] on both axes.
func _inside(f: Dictionary, lim: float) -> bool:
	var flat: Array = f["p"]
	for v: Variant in flat:
		if absf(float(v)) > lim:
			return false
	return true


func _fill_rules() -> void:
	print("Fill rules:")
	var sq := [_square(0.5)]
	var f: Dictionary = _skin.flood_fill(sq, "free", Vector2.ZERO, "ink")
	_check(not f.is_empty() and bool(f.get("fill", false)), "tapping inside a closed square fills it")
	# The line is 0.32 head radii wide = 0.032 units in the free box; the paint stops under it.
	_check(_inside(f, 0.5 + 0.04), "the paint stays inside the square (no leak)")
	_check(_skin.fill_has(f, Vector2(0.3, -0.3)) and not _skin.fill_has(f, Vector2(0.7, 0.0)), "covers the inside, not the outside")
	_check(_skin.flood_fill(sq, "free", Vector2(0.8, 0.8), "ink").is_empty(), "tapping outside the shape fills nothing")
	_check(_skin.flood_fill(sq, "free", Vector2(0.5, 0.0), "ink").is_empty(), "tapping on the line itself fills nothing")
	var u := [{"c": "ink", "w": 0.32, "p": [-0.5, -0.5, -0.5, 0.5, 0.5, 0.5, 0.5, -0.5]}]
	_check(_skin.flood_fill(u, "free", Vector2.ZERO, "ink").is_empty(), "an open shape (a U) doesn't fill: the paint would run out")
	var ring := [_square(0.6), _square(0.2)]
	var between: Dictionary = _skin.flood_fill(ring, "free", Vector2(0.4, 0.0), "ink")
	_check(not between.is_empty() and not _skin.fill_has(between, Vector2.ZERO), "a shape inside a shape: only the ring between them fills")
	var head: Dictionary = _skin.flood_fill([_square(0.4)], "head", Vector2.ZERO, "ink")
	_check(not head.is_empty() and _inside(head, 0.4 + 0.07), "fills on the head board too, bounded")
	var arm: Dictionary = _skin.flood_fill([_square(0.6)], "arm", Vector2.ZERO, "ink")
	_check(not arm.is_empty() and _inside(arm, 0.6 + 0.2), "fills on a body-part board, bounded")
	var clean: Dictionary = _skin.sanitize({"mode": "free", "free": [f, sq[0]]})
	_check((clean["free"] as Array).size() == 2 and bool((clean["free"][0] as Dictionary).get("fill", false)), "a fill survives saving (sanitize)")
	_check(JSON.stringify(clean["free"][0]["p"]) == JSON.stringify(f["p"]), "its rows are kept as they are")


func _studio_bucket() -> void:
	print("Studio bucket (free tier):")
	var store := root.get_node("Store")
	store.owned.erase("studio_pro")
	var sketchbook := root.get_node("Sketchbook")
	sketchbook.skin = {}
	var studio: Variant = load("res://scripts/ui/doodle_studio.gd").new()
	root.add_child(studio)
	_check(studio.find_child("BucketButton", true, false) != null, "the Studio has a bucket button")
	var bb: Button = studio.find_child("BucketButton", true, false)
	_check(bb != null and bb.text == "", "the bucket button is a picture, no words")
	_check(studio.mode() == "parts", "free tier starts on Dress the Doodle")
	studio.strokes().append(_square(0.4))
	bb.pressed.emit()
	_check(studio.bucket_on(), "tapping the bucket picks it")
	_check(not studio.pick_color("#e0413a"), "the bucket can't take a Pro colour either")
	studio.hide_paywall()
	_check(studio.fill_at(Vector2.ZERO), "the bucket fills the drawn head")
	var fills: Array = studio.strokes().filter(func(s: Dictionary) -> bool: return bool(s.get("fill", false)))
	_check(fills.size() == 1 and String(fills[0]["c"]) == "ink", "with the pencil ink, the only free colour")
	_check(bool((studio.strokes()[0] as Dictionary).get("fill", false)), "the fill sits under the lines")
	_check(not studio.fill_at(Vector2(0.9, 0.9)), "tapping outside the head fills nothing")
	studio._on_undo()
	_check(studio.strokes().size() == 1, "undo takes the fill back")
	print("With Pro:")
	store.buy("studio_pro")
	_check(studio.pick_color("#3a7bd5") and studio.bucket_on(), "a Pro colour keeps the bucket on")
	studio.fill_at(Vector2.ZERO)
	studio.pick_color("#e0413a")
	studio.fill_at(Vector2.ZERO)
	fills = studio.strokes().filter(func(s: Dictionary) -> bool: return bool(s.get("fill", false)))
	_check(fills.size() == 1 and String(fills[0]["c"]) == "#e0413a", "filling again recolours (replaces the old fill)")
	studio.erase_at(Vector2(0.1, 0.1))
	fills = studio.strokes().filter(func(s: Dictionary) -> bool: return bool(s.get("fill", false)))
	_check(fills.is_empty(), "the eraser rubs a fill out from inside it")
	studio.close()
	store.owned.erase("studio_pro")


func _templates() -> void:
	print("Templates:")
	for id: String in _tpl.IDS:
		var st: Array = _tpl.strokes(id)
		var clean: Dictionary = _skin.sanitize({"on": true, "mode": "free", "free": st})
		_check(not st.is_empty() and (clean["free"] as Array).size() == st.size(), "template %s has strokes that save cleanly" % id)
	_check(_tpl.IDS.size() >= 4 and _tpl.IDS.size() <= 6, "4 to 6 templates")
	var store := root.get_node("Store")
	var studio: Variant = load("res://scripts/ui/doodle_studio.gd").new()
	root.add_child(studio)
	var tb: Button = studio.find_child("TemplatesButton", true, false)
	_check(tb != null and tb.text == "", "a picture button opens the templates")
	tb.pressed.emit()
	_check(studio.templates_open(), "the picker opens")
	var thumbs: Array = studio.find_children("Template_*", "", true, false)
	_check(thumbs.size() == _tpl.IDS.size(), "one picture per template")
	_check(thumbs.all(func(t: Variant) -> bool: return bool(t.locked)), "locked without Pro (they're Draw anything drawings)")
	_check(not studio.load_template("cat") and studio.paywall_open(), "without Pro a template offers Pro")
	studio.hide_paywall()
	store.buy("studio_pro")
	_check(studio.load_template("robot"), "with Pro a template loads")
	_check(studio.mode() == "free" and not studio.templates_open(), "into Draw anything, picker closed")
	_check(JSON.stringify(studio.strokes()) == JSON.stringify(_tpl.strokes("robot")), "the drawing is the template")
	var n: int = studio.strokes().size()
	studio.pick_width(_skin.WIDTHS[1])
	var st: Dictionary = studio.begin_stroke(Vector2(0.1, 0.1))
	studio.end_stroke(st)
	_check(studio.strokes().size() == n + 1, "and it can be drawn on")
	_check(studio.fill_at(Vector2(0.0, -0.4)) or studio.fill_at(Vector2(0.3, -0.38)), "and filled with the bucket")
	_tpl.strokes("robot").clear()
	_check(not _tpl.strokes("robot").is_empty(), "editing never changes the template itself")
	studio._on_save()
	var sketchbook := root.get_node("Sketchbook")
	_check(String(sketchbook.skin["mode"]) == "free" and (sketchbook.skin["free"] as Array).size() >= n + 1, "saved as the Doodle")
	sketchbook.skin = {}
	store.owned.erase("studio_pro")


func _legs() -> void:
	print("Walking legs:")
	for id: String in ["cat", "robot", "knight"]:
		_check(bool(_skin.free_legs(_tpl.strokes(id))["legs"]), "%s has legs of its own" % id)
	for id: String in ["ghost", "blob"]:
		_check(not bool(_skin.free_legs(_tpl.strokes(id))["legs"]), "%s has none: it gets walking legs" % id)
	_fig = load("res://scripts/figures/stick_figure.gd").new()
	_fig.height = 80.0
	_fig.position = Vector2(100, 200)
	_fig.free_drawing = _tpl.strokes("blob")
	_fig.move_speed = 60.0
	root.add_child(_fig)
