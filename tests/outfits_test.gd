extends SceneTree
## Headless test for the Bookshop outfits: every outfit has a drawing that survives the Doodle
## Studio's cleaning, and wearing one (with an ink) dresses the classic Doodle and a Studio drawing.
## Run: godot --headless --fixed-fps 60 -s res://tests/outfits_test.gd

var _failures := 0


func _check(ok: bool, what: String) -> void:
	print(("  ok    " if ok else "  FAIL  ") + what)
	if not ok:
		_failures += 1


func _process(_delta: float) -> bool:
	_run() # After the autoloads are ready.
	return true


func _run() -> void:
	var store: Node = root.get_node("Store")
	var sbk: Node = root.get_node("Sketchbook")
	var skin_script: GDScript = load("res://scripts/figures/doodle_skin.gd")
	var outfits: GDScript = load("res://scripts/figures/outfits.gd")
	print("Outfits:")
	var list: Array = store.data.get("outfits", [])
	_check(list.size() >= 19, "cosmetics.json lists the outfits (%d)" % list.size())
	for o: Dictionary in list:
		var id := String(o["id"])
		var s: Dictionary = outfits.skin(id)
		var n := 0
		for part: String in skin_script.PARTS:
			n += (s.get(part, []) as Array).size()
		var clean: Dictionary = skin_script.sanitize(s)
		var m := 0
		for part: String in skin_script.PARTS:
			m += (clean.get(part, []) as Array).size()
		_check(n > 0 and m == n and skin_script.has_drawing(clean), "%s: %d strokes, all kept by sanitize" % [id, n])
	_check(outfits.skin("no_such_hat").is_empty(), "an unknown outfit has no drawing")

	print("Wearing:")
	var keep_skin: Dictionary = sbk.skin
	var keep_eq: Dictionary = store.equipped.duplicate()
	sbk.skin = {}
	var fig: Node = load("res://scripts/figures/player.gd").new()
	store.owned.append_array(["wizard_hat", "red"])
	store.equip("outfit", "wizard_hat")
	store.equip("ink", "red")
	skin_script.apply(fig, Color.BLACK)
	var hat := (outfits.skin("wizard_hat")["head"] as Array).size()
	_check(fig.head_style == "custom" and fig.custom_head.size() == hat + 3, "the classic Doodle wears the hat over its own head and eyes")
	_check(fig.ink_color == Color("#e0413a"), "the red ink colours the Doodle")
	sbk.skin = skin_script.sanitize({"on": true, "body": "#3fae5a", "head": [{"p": [0, 0, 0.2, 0.2]}]})
	sbk.skin_changed.emit()
	skin_script.apply(fig, Color.BLACK)
	_check(fig.custom_head.size() == hat + 1, "a Studio drawing keeps its head and gets the hat on top")
	_check(fig.ink_color == Color("#3fae5a"), "the drawing's own body colour beats the ink")
	_check((sbk.skin["head"] as Array).size() == 1, "the saved drawing itself is untouched")
	store.equip("outfit", "")
	store.equip("ink", "black")
	skin_script.apply(fig, Color.BLACK)
	_check(fig.custom_head.size() == 1 and fig.ink_color == Color("#3fae5a"), "taking the outfit off leaves the drawing")
	sbk.skin = {}
	sbk.skin_changed.emit()
	skin_script.apply(fig, Color.BLACK)
	_check(fig.head_style == "face" and fig.ink_color == Color.BLACK, "and the classic Doodle is back")
	fig.free()
	sbk.skin = keep_skin
	store.equipped = keep_eq

	print("TESTS ", "PASSED" if _failures == 0 else "FAILED (%d)" % _failures)
	quit(0 if _failures == 0 else 1)
