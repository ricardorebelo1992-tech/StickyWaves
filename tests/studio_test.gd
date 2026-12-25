extends SceneTree
## Headless test for the Doodle Studio paywall: without Doodle Studio Pro only the pencil ink,
## fine and medium pens, "Dress the Doodle" and the classic body can be picked; buying Pro
## opens the rest live. A saved drawing is never changed by opening the Studio.
## Then the sticker drawer: owned Bookshop pieces placed anywhere on the Doodle (free for all),
## stuck to the right part, sized and turned, saved, worn in a fight, and skipped once unowned.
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
		_setup_stickers()
	if _frame == 5:
		_run_stickers()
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
	_check(not _studio._canvas.hint_on(), "the pencil hint stops once there's a drawing")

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


## The visible label text in the Studio, apart from its title.
func _label_words() -> Array:
	var out: Array = []
	for l: Label in _studio.find_children("*", "Label", true, false):
		if l.is_visible_in_tree() and l.name != "Title" and l.text != "":
			out.append(l.text)
	return out


func _near(a: Vector2, b: Vector2, tol := 1.5) -> bool:
	return a.distance_to(b) <= tol


func _setup_stickers() -> void:
	_store.reset_for_tests()
	for id: String in ["party_hat", "graph_glasses", "top_hat", "sneakers"]:
		_store.grant(id)
	var sketchbook := root.get_node("Sketchbook")
	sketchbook.hints_seen.erase("studio_stickers")
	sketchbook.skin = {}
	_studio = load("res://scripts/ui/doodle_studio.gd").new()
	root.add_child(_studio)


func _run_stickers() -> void:
	var sketchbook := root.get_node("Sketchbook")
	var outfits: GDScript = load("res://scripts/figures/outfits.gd")
	print("Stickers:")
	# The frames: a sticker where a piece is worn draws exactly the piece's own strokes.
	var nat: Dictionary = _skin.natural_sticker("party_hat")
	var drawn: Array = _skin.sticker_strokes(nat)
	var orig: Array = outfits.skin("party_hat")["head"]
	var same := drawn.size() == orig.size()
	for k in mini(drawn.size(), orig.size()):
		for i in (orig[k]["p"] as Array).size():
			same = same and absf(float(drawn[k]["p"][i]) - float(orig[k]["p"][i])) < 0.0005
	_check(nat["on"] == "head" and same, "a hat stuck where it's worn draws just like the worn hat")
	var boot: Dictionary = _skin.natural_sticker("sneakers")
	_check(boot["on"] == "leg" and float(boot["y"]) > 0.7, "a sneaker's own spot is the foot")
	var fig: Node2D = load("res://scripts/figures/stick_figure.gd").new()
	fig.height = 100.0
	fig.animate(0.0)
	var bones: Dictionary = fig.bones()
	var spot: Vector2 = _skin.frame_point(bones, "arm", 0, Vector2(0.3, 0.7))[0]
	var hit: Dictionary = _skin.attach(bones, spot, false)
	_check(hit["on"] == "arm" and hit["side"] == 0 and _near(hit["at"], Vector2(0.3, 0.7), 0.02), "a point on the forearm attaches to the arm, same spot")
	spot = _skin.frame_point(bones, "leg", 1, Vector2(-0.4, 1.3))[0]
	hit = _skin.attach(bones, spot, false)
	_check(hit["on"] == "leg" and hit["side"] == 1 and _near(hit["at"], Vector2(-0.4, 1.3), 0.02), "below the foot still rides the leg (the frame runs on past its end)")
	fig.free()

	_check(not _store.studio_pro(), "no Doodle Studio Pro for the sticker tests")
	var ids: Array = _studio.sticker_ids()
	_check(ids == ["party_hat", "graph_glasses", "top_hat", "sneakers"], "the drawer holds just the owned pieces")
	print("Pictures, not words:")
	var worded: Array = []
	var untipped: Array = []
	for b: Button in _studio.find_children("*", "Button", true, false):
		if b.text != "":
			worded.append(b.text)
		if b.tooltip_text == "":
			untipped.append(String(b.name))
	_check(worded.is_empty(), "no button has words on it %s" % [worded])
	_check(untipped.is_empty(), "every button keeps its name as a tooltip %s" % [untipped])
	_check(_label_words().is_empty(), "no instruction sentences, just the title %s" % [_label_words()])
	for n: String in ["PenIcon", "BodyIcon", "ZoomIcon", "FightIcon"]:
		var icon: Control = _studio.find_child(n, true, false)
		_check(icon != null and icon.tooltip_text != "", "a picture with a tooltip instead of a caption: " + n)
	_check(_studio._canvas.hint_on(), "the empty board plays the pencil hint")
	_studio.open_drawer(true)
	_check(_studio.drawer_open(), "the drawer opens")
	_check(not _studio._canvas.hint_on(), "no pencil hint while the drawer is open")
	_check(_studio.show_hint(), "the first time, the drawer's finger shows how")
	_check(_label_words().is_empty(), "the open drawer has no words, just the finger")
	# The previews and the board wear the worn wardrobe, like the fight.
	_store.equip("head", "top_hat")
	_studio._sync_previews()
	var top: int = (outfits.skin("top_hat")["head"] as Array).size()
	_check(_studio._big.custom_head.size() == 3 + top and _studio._small.custom_head.size() == 3 + top, "the previews wear the worn top hat")
	_check(_studio._canvas._doll.custom_head.size() == 3 + top, "and so does the Doodle on the board")
	_store.equip("head", "")
	_studio._sync_previews()
	_check(_studio._big.head_style == "face", "taking it off in the wardrobe takes it off the previews")
	var canvas: Control = _studio._canvas
	bones = canvas.doll_bones()
	var o: Vector2 = canvas.doll_origin()
	var hr: float = bones["head_r"]
	var head: Vector2 = o + bones["head"]
	# Three hats stacked on the head, glasses on the belly, a sneaker on the head.
	var spots := {"party_hat": head + Vector2(0, -hr * 1.3), "top_hat": head + Vector2(0, -hr * 2.6)}
	var i0: int = _studio.place_sticker("top_hat", head + Vector2(0, -hr * 1.2))
	var i1: int = _studio.place_sticker("party_hat", spots["party_hat"] + Vector2(0, -hr * 1.6))
	var i2: int = _studio.place_sticker("top_hat", spots["top_hat"] + Vector2(0, -hr * 1.6))
	var st: Array = _studio.stickers()
	_check(i0 == 0 and i1 == 1 and i2 == 2 and st.size() == 3, "three hats placed (without Pro)")
	_check(st.all(func(s: Dictionary) -> bool: return s["on"] == "head"), "all three hats stick to the head")
	# Dropped out in the air far beside the head: it comes to rest against the head.
	var far: int = _studio.place_sticker("party_hat", head + Vector2(hr * 8.0, -hr * 0.5))
	var rest: Vector2 = (_studio.sticker_pose(far)[0] as Vector2) - head
	_check(st[far]["on"] == "head" and absf(rest.x) <= hr * (_skin.REACH + 1.05), "a hat dropped far beside the head comes back against it")
	_studio.remove_sticker(far)
	var toe: Vector2 = o + (bones["leg"][0] as PackedVector2Array)[2]
	var li: int = _studio.place_sticker("party_hat", toe + Vector2(hr * 9.0, 0))
	var rest_leg: Vector2 = _studio.sticker_pose(li)[0]
	_check(st[li]["on"] == "leg" and rest_leg.distance_to(toe) < hr * 2.5, "one dropped far in front of the foot sticks to the leg, by the foot")
	_studio.remove_sticker(li)
	_check(not _studio.show_hint(), "the finger stops once a sticker is placed")
	var belly: Vector2 = o + (bones["torso"][0] as PackedVector2Array)[0].lerp((bones["torso"][0] as PackedVector2Array)[1], 0.6)
	var gi: int = _studio.place_sticker("graph_glasses", belly)
	_check(gi == 3 and st[gi]["on"] == "torso", "glasses dropped on the belly stick to the body")
	_check(_near(_studio.sticker_pose(gi)[0], belly), "and sit right where they were dropped")
	var si: int = _studio.place_sticker("sneakers", head)
	_check(st[si]["on"] == "head", "a sneaker on the head sticks to the head")
	var foot: Vector2 = o + (bones["leg"][0] as PackedVector2Array)[2]
	var fi: int = _studio.place_sticker("sneakers", foot + Vector2(4, 0))
	_check(st[fi]["on"] == "leg", "a sneaker by the foot sticks to the leg")
	var hand: Vector2 = o + (bones["arm"][0] as PackedVector2Array)[2]
	var ai: int = _studio.place_sticker("party_hat", hand)
	_check(st[ai]["on"] == "arm", "a hat on the hand sticks to the arm")
	_check(_studio.place_sticker("wizard_hat", head) == -1, "an unowned piece can't be placed")
	_check(_studio.sticker_at(belly) == gi, "tapping the glasses finds them")

	_studio.turn_sticker(gi, 1.5, 0.5)
	_check(is_equal_approx(float(st[gi]["s"]), 1.5) and absf(float(st[gi]["r"]) - 0.5) < 0.001, "pinch: the glasses grow and turn")
	_studio.move_sticker(ai, foot + Vector2(0, -20))
	_check(st[ai]["on"] == "leg", "moving the hat down to the leg re-sticks it to the leg")
	_studio.remove_sticker(ai)
	_check(st.size() == 6, "a sticker is peeled off")
	while _studio.place_sticker("party_hat", head) >= 0:
		pass
	_check(st.size() == _skin.MAX_STICKERS, "the drawer stops at %d stickers" % _skin.MAX_STICKERS)
	while st.size() > 6:
		_studio.remove_sticker(st.size() - 1)

	_studio._on_save()
	var saved: Array = sketchbook.skin.get("stickers", [])
	_check(saved.size() == 6 and _skin.active(), "the stickers are saved with the Studio drawing")
	_check(saved[gi].has("side") and is_equal_approx(float(saved[gi]["s"]), 1.5) and saved[gi]["on"] == "torso", "saved with their part, size and turn")
	var reloaded: Dictionary = _skin.sanitize(JSON.parse_string(JSON.stringify(sketchbook.skin)))
	_check(JSON.stringify(reloaded["stickers"]) == JSON.stringify(_skin.sanitize(sketchbook.skin)["stickers"]), "and load back the same")
	var bad: Dictionary = _skin.sanitize({"mode": "parts", "stickers": [{"id": "top_hat", "on": "nose", "x": 0}, {"id": "top_hat", "on": "head", "x": 99, "s": "big"}, 7]})
	_check(bad["stickers"].size() == 1 and float(bad["stickers"][0]["x"]) == _skin.STICKER_ROOM and float(bad["stickers"][0]["s"]) == 1.0, "a broken save loads only clean stickers")

	var look: Dictionary = _skin.current()
	var want := 0
	for s: Dictionary in saved:
		if s["on"] == "head":
			want += _skin.sticker_strokes(s).size()
	_check((look.get("head", []) as Array).size() == want and look.get("classic_head", false), "the fight's look wears the head stickers over the classic head")
	_check((look.get("torso", []) as Array).size() == _skin.sticker_strokes(saved[gi]).size(), "and the glasses on the body")
	_check(not (look.get("leg_0", []) as Array).is_empty() and (look.get("leg", []) as Array).is_empty() and not look.has("leg_1"), "the sneaker by the front foot is on that leg only")
	var shop: Dictionary = _skin.look(["party_hat"], "black")
	_check((shop.get("head", []) as Array).size() == want + outfits.skin("party_hat")["head"].size(), "the Bookshop mirror wears the stickers on top of the worn clothes")

	_store.owned.erase("top_hat")
	_store.owned_changed.emit()
	var less := 0
	for s: Dictionary in saved:
		if s["on"] == "head" and s["id"] != "top_hat":
			less += _skin.sticker_strokes(s).size()
	_check((_skin.current().get("head", []) as Array).size() == less, "a piece no longer owned is skipped")
	_check(not "top_hat" in _studio.sticker_ids(), "and leaves the drawer")
	_studio.close()
	_store.grant("top_hat")

	print("Stickers in Draw anything:")
	sketchbook.skin = _skin.sanitize({"on": true, "mode": "free", "body": "", "keep": {},
		"free": [{"c": "ink", "w": 0.3, "p": [-0.3, -0.5, 0.3, -0.5, 0.3, 0.9, -0.3, 0.9]}], "stickers": saved})
	_studio = load("res://scripts/ui/doodle_studio.gd").new()
	root.add_child(_studio)
	_done = true
	_studio.open_drawer(true)
	_check(_studio.mode() == "free", "a saved Draw anything drawing opens in Draw anything (no Pro)")
	canvas = _studio._canvas
	var mid: Vector2 = canvas.doll_origin() + Vector2(0, -float(canvas.doll_bones()["height"]) * 0.5)
	var fi2: int = _studio.place_sticker("graph_glasses", mid)
	_check(fi2 >= 0 and _studio.stickers()[fi2]["on"] == "free", "stickers stick to the drawing as a whole")
	_check(_near(_studio.sticker_pose(fi2)[0], mid), "right where they were dropped")
	var ti: int = _studio.place_sticker("top_hat")
	_check(ti >= 0 and _studio.stickers()[ti]["on"] == "free", "tapping a tile sticks it on the drawing too")
	_studio._on_save()
	var free_look: Dictionary = _skin.current()
	var free_want := 1
	for s: Dictionary in sketchbook.skin["stickers"]:
		if s["on"] == "free":
			free_want += _skin.sticker_strokes(s).size()
	_check((free_look.get("free", []) as Array).size() == free_want, "the fight's drawing wears its stickers")
	_check((free_look.get("head", []) as Array).is_empty(), "and not the Dress the Doodle ones")
	_studio.close()
	sketchbook.skin = {}
	_store.reset_for_tests()
