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
	var slot_parts := {"head": ["head"], "body": ["torso", "arm"], "legs": ["leg"]}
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
		# A piece only draws on its own slot's parts, so pieces from different sets mix.
		var slot := String(o.get("slot", ""))
		var own_parts: Array = slot_parts.get(slot, [])
		var stray := false
		for part: String in skin_script.PARTS:
			if not part in own_parts and not (s.get(part, []) as Array).is_empty():
				stray = true
		_check(slot in slot_parts and not stray, "%s draws only on its %s" % [id, slot])
	_check(outfits.skin("no_such_hat").is_empty(), "an unknown outfit has no drawing")

	print("Wearing:")
	var keep_skin: Dictionary = sbk.skin
	var keep_eq: Dictionary = store.equipped.duplicate()
	sbk.skin = {}
	var fig: Node = load("res://scripts/figures/player.gd").new()
	store.reset_for_tests()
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

	print("Mixing:")
	# Santa's head, the Robber's body and the Police legs, all at once.
	store.owned.append_array(["santa_hat_beard", "robber_stripes", "police_shoes"])
	store.equip("head", "santa_hat_beard")
	store.equip("body", "robber_stripes")
	store.equip("legs", "police_shoes")
	skin_script.apply(fig, Color.BLACK)
	var santa: Dictionary = outfits.skin("santa_hat_beard")
	var robber: Dictionary = outfits.skin("robber_stripes")
	var police: Dictionary = outfits.skin("police_shoes")
	_check(fig.custom_head.size() == 1 + (santa["head"] as Array).size(), "the Studio head wears Santa's hat and beard")
	_check((fig.custom_parts["torso"] as Array).size() == (robber["torso"] as Array).size()
		and (fig.custom_parts["arm"] as Array).size() == (robber["arm"] as Array).size(), "the body wears the Robber's stripes, sleeves too")
	_check((fig.custom_parts["leg"] as Array).size() == (police["leg"] as Array).size(), "the legs wear the Police trousers")
	var look: Dictionary = skin_script.look(["santa_hat_beard", "robber_stripes", "police_shoes"], "black")
	_check((look["leg"] as Array).size() == (police["leg"] as Array).size() and (look["head"] as Array).size() == 1 + (santa["head"] as Array).size(),
		"look() dresses a preview in a list of pieces")
	_check(((skin_script.look("santa_hat_beard", "black") as Dictionary).get("leg", []) as Array).is_empty(), "look() still takes a single piece")
	sbk.skin = {}
	sbk.skin_changed.emit()
	skin_script.apply(fig, Color.BLACK)
	_check(fig.head_style == "custom" and fig.custom_head.size() == 3 + (santa["head"] as Array).size()
		and (fig.custom_parts["leg"] as Array).size() == (police["leg"] as Array).size(), "the classic Doodle wears the mix too")
	store.equip("outfit", "")
	_check(store.worn().is_empty(), "taking the outfit off takes every piece off")
	sbk.skin = skin_script.sanitize({"on": true, "body": "#3fae5a", "head": [{"p": [0, 0, 0.2, 0.2]}]})
	sbk.skin_changed.emit()
	sbk.skin = {}
	sbk.skin_changed.emit()
	skin_script.apply(fig, Color.BLACK)
	_check(fig.head_style == "face" and fig.ink_color == Color.BLACK, "and the classic Doodle is back")
	fig.free()
	sbk.skin = keep_skin
	store.equipped = keep_eq

	print("Fit and contrast:")
	# Santa's hat sits above the classic eyes and his beard hangs below them.
	var clear := true
	for st: Dictionary in santa["head"]:
		var half := float(st["w"]) / 6.0
		var flat: Array = st["p"]
		for i in range(0, flat.size() - 1, 2):
			var x := float(flat[i])
			var y := float(flat[i + 1])
			if x > -0.02 and x < 0.29 and y + half > -0.11 and y - half < 0.0:
				clear = false
	_check(clear, "Santa's hat and beard leave the eyes showing")
	_check(skin_script.head_fit({}) == 1.0, "no drawn head: pieces at their own size")
	var ring: Array = []
	for i in 13:
		ring.append_array([cos(TAU * i / 12.0) * 0.6, sin(TAU * i / 12.0) * 0.6])
	var big := {"on": true, "mode": "parts", "head": [{"c": "ink", "w": 0.3, "p": ring}], "torso": [], "arm": [], "leg": []}
	var fit: float = skin_script.head_fit(big)
	_check(absf(fit - 1.8) < 0.06, "a big drawn head (radius 0.6) fits hats 1.8x (%.2f)" % fit)
	var dressed: Dictionary = skin_script._dress(big, ["top_hat"] as Array[String], "")
	var top_y := 0.0
	for st: Dictionary in dressed["head"]:
		for i in range(1, (st["p"] as Array).size(), 2):
			top_y = minf(top_y, float(st["p"][i]))
	_check(top_y < -0.86 * 1.7, "so the top hat sits on top of it, not inside")
	var ink: GDScript = load("res://scripts/world/ink.gd")
	_check(skin_script.halo("#1b1b1b").a == 0.0, "a light page: no halo on a black hat")
	ink.set_night(true)
	_check(skin_script.halo("#1b1b1b").a > 0.0 and skin_script.halo("#24346b").a > 0.0, "a dark page: black and navy pieces get a light halo")
	_check(skin_script.halo("#ffffff").a == 0.0 and skin_script.halo("#e0413a").a == 0.0 and skin_script.halo("ink").a == 0.0, "but not white, red or the Doodle's own ink")
	ink.set_night(false)

	print("TESTS ", "PASSED" if _failures == 0 else "FAILED (%d)" % _failures)
	quit(0 if _failures == 0 else 1)
