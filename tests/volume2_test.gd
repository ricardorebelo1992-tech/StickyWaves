extends SceneTree
## Volume 2, Phase 1: the choice after the Ink Kraken, the two tracks (The Last Page and Volume 2)
## with their own places and bests, New Edition on Volume 2, world lookup per track, old saves,
## and Book 13 (The Other Side): its data, Scribbles, the Stamp weapons and The Mirror.
## Run: godot --headless --fixed-fps 60 -s res://tests/volume2_test.gd

var _failures := 0
var _frame := 0
var _gs: Node
var _sb: Node


func _check(ok: bool, what: String) -> void:
	print(("  ok    " if ok else "  FAIL  ") + what)
	if not ok:
		_failures += 1


func _initialize() -> void:
	_gs = root.get_node("GameState")
	_sb = root.get_node("Sketchbook")


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 1:
		_unit_tests()
		root.add_child(load("res://scenes/main.tscn").instantiate())
		return false
	if _frame == 3:
		_world_tests()
	if _frame < 6:
		return false
	print("VOLUME 2 TESTS ", "PASSED" if _failures == 0 else "FAILED (%d)" % _failures)
	quit(0 if _failures == 0 else 1)
	return true


func _world(id: String) -> Dictionary:
	for w: Dictionary in root.get_node("Balance").data["worlds"]:
		if w["id"] == id:
			return w
	return {}


func _unit_tests() -> void:
	var bal: Node = root.get_node("Balance")
	print("Old saves:")
	_sb.from_dict({"best_line_ever": 135, "hints_seen": ["volume_1_end"]})
	_gs.from_dict({"line": 133, "best_line": 135})
	_check(_gs.track == "v1_endless" and _gs.line == 133 and String(_gs.world().get("id", "")) == "last_page", "an old save at Line 133 stays on The Last Page")
	_check(_sb.track_best("v1_endless") == 135 and _sb.track_best("v2") == 0 and _sb.last_page_best() == 135 and _sb.volume_2_best() == 0, "old bests all count for Volume 1's track")
	_check(_gs.volume_2_open(), "an old save past the Kraken can open Volume 2")
	_sb.from_dict({"best_line_ever": 60})
	_check(not _gs.volume_2_open() and _sb.last_page_best() == 0, "Volume 2 is shut before the Kraken falls")

	print("World lookup per track:")
	_check(String(_gs.world(121, "v1_endless").get("id", "")) == "last_page" and String(_gs.world(500, "v1_endless").get("id", "")) == "last_page", "Volume 1's track: Line 121+ is The Last Page")
	_check(String(_gs.world(121, "v2").get("id", "")) == "verso" and String(_gs.world(130, "v2").get("id", "")) == "verso", "Volume 2's track: Line 121 is Book 13, The Other Side")
	_check(String(_gs.world(115, "v2").get("id", "")) == "treasure" and String(_gs.world(5, "v1_endless").get("id", "")) == "notebook", "earlier Lines are Volume 1's Books on either track")
	_check(_gs.book_of(121) == 13 and _gs.book_of(240) == 24, "Volume 2 is Books 13-24 (Lines 121-240)")

	print("The choice and switching:")
	_sb.from_dict({"best_line_ever": 121})
	_gs.from_dict({"line": 121, "best_line": 121})
	_gs.shavings = 777
	var w0: int = _gs.weapons.size()
	_gs.choose_track("v2")
	_check("volume_choice" in _sb.hints_seen and _gs.track == "v2" and _gs.line == 121, "picking Volume 2 opens Book 13, Page 1")
	_check(String(_gs.world().get("id", "")) == "verso", "and the page is The Other Side")
	_check(_gs.shavings == 777 and _gs.weapons.size() == w0, "the Edition comes along (shavings, weapons)")
	for i in 6:
		_gs.complete_line()
	_check(_gs.line == 127 and _sb.volume_2_best() == 127 and _sb.last_page_best() == 121, "Volume 2 keeps its own best")
	_check(_gs.switch_track("v1_endless") and _gs.line == 121 and String(_gs.world().get("id", "")) == "last_page", "switch back: The Last Page where it was left")
	for i in 3:
		_gs.complete_line()
	_check(_sb.last_page_best() == 124 and _sb.volume_2_best() == 127, "The Last Page keeps its own best")
	_check(_gs.switch_track("v2") and _gs.line == 127, "and Volume 2 is still on Line 127")
	var d: Dictionary = _gs.to_dict()
	var sbd: Dictionary = _sb.to_dict()
	_gs.from_dict(JSON.parse_string(JSON.stringify(d)))
	_sb.from_dict(JSON.parse_string(JSON.stringify(sbd)))
	_check(_gs.track == "v2" and _gs.line == 127 and int(_gs.parked.get("line", 0)) == 124, "track and parked place survive a save")
	_check(_sb.volume_2_best() == 127 and _sb.last_page_best() == 124, "per-track bests survive a save")
	_check(not _gs.switch_track("v2"), "switching to the track you're on does nothing")
	_gs.apply_setback()
	_gs.apply_setback()
	_gs.line = 122
	_gs.apply_setback()
	_check(_gs.line == 121, "a setback on Volume 2 never goes back past Book 13")

	print("New Edition on Volume 2:")
	_gs.line = 127
	_gs.page_best = 127
	_check(_gs.new_page_ink() > 0, "climbing on Volume 2 pays Ink")
	_gs.new_page()
	_check(_gs.track == "v2" and _gs.line == 121 and _gs.edition_from == 121, "New Edition on Volume 2 starts at Book 13 (Line 121)")
	_check(_gs.new_page_ink() == 0, "flipping again right away pays nothing")
	_gs.switch_track("v1_endless")
	_check(_gs.line == 121, "the other track starts over too (The Last Page's first page)")
	_gs.new_page()
	_check(_gs.track == "v1_endless" and _gs.line == 1, "New Edition on The Last Page's track starts at Book 1, as before")

	print("Book 13 data:")
	var verso := _world("verso")
	_check(int(verso.get("volume", 1)) == 2 and int(verso["from_line"]) == 121 and String(verso["boss"]) == "the_mirror" and String(verso.get("color", "")) == "grey", "The Other Side: Volume 2, Line 121, The Mirror, grey")
	_check(bal.data["themes"].has("verso") and load("res://scripts/world/book_theme.gd").DRAWERS.has("verso"), "its paper has a theme and a drawer")
	for id: String in ["smudge_blot", "echo", "backwards_letter"]:
		var e: Dictionary = bal.enemy(id)
		_check(String(e.get("world", "")) == "verso" and int(e["first_line"]) >= 121 and e.has("name") and e.has("desc"), "%s lives in Book 13" % id)
	_check(bool(bal.enemy("the_mirror").get("boss", false)) and bool(bal.enemy("the_mirror").get("copies_ring", false)), "The Mirror is a boss that copies the ring")
	for t: String in ["rubber_stamp", "wax_seal"]:
		_check(bal.weapon_family(t) == "stamp" and t in bal.section("shop")["weapon_types"], "%s is a Stamp weapon that can drop" % t)
	_check(bal.section("skills").has("stamp"), "the Stamp family has a skill")
	var daily_books: Array = load("res://scripts/autoload/daily.gd").books()
	_check(not daily_books.has(bal.data["worlds"].find(verso)), "the Daily Page stays in Volume 1")


func _world_tests() -> void:
	var bf: Node = root.get_node("Main/Battlefield")
	var enemy_script := load("res://scripts/figures/enemy.gd")
	print("On the page:")
	_sb.from_dict({"best_line_ever": 121, "bests": {"v1_endless": 121}})
	_gs.from_dict({"line": 121, "best_line": 121})
	# The Last Page never gets Volume 2's Scribbles or bosses.
	var seen := {}
	for i in 500:
		seen[bf._pick_enemy_type()] = true
	_check(not seen.has("smudge_blot") and not seen.has("echo") and not seen.has("backwards_letter"), "no Volume 2 Scribbles on The Last Page")
	var lp_bosses := []
	for b in range(13, 40):
		lp_bosses.append(bf.boss_for_line(b * 10))
	_check(not lp_bosses.has("the_mirror"), "The Mirror never comes back on The Last Page")
	_check(not "rubber_stamp" in _gs.weapon_types(), "Stamp weapons don't drop on The Last Page")
	_gs.switch_track("v2")
	_gs.line = 125
	seen.clear()
	for i in 500:
		seen[bf._pick_enemy_type()] = true
	_check(seen.has("smudge_blot") and seen.has("echo") and seen.has("backwards_letter") and not seen.has("parrot"), "Book 13 has its own Scribbles")
	_check(bf.boss_for_line(130) == "the_mirror", "Book 13's boss is The Mirror")
	_gs.line = 121
	_check("rubber_stamp" in _gs.weapon_types() and not "wax_seal" in _gs.weapon_types(), "the Rubber Stamp drops from Line 121, the Wax Seal later")
	bf._spawn_queue.clear()
	for e in bf.enemies.duplicate():
		e.die(false)
	# Each Scribble runs without errors.
	var smeared := 0
	for id: String in ["smudge_blot", "echo", "backwards_letter", "the_mirror"]:
		var e: Node2D = enemy_script.new()
		bf._place_enemy(e, id, bf.ring.position + Vector2(260, -200))
		e.reveal = 1.0
		for f in 30:
			bf._tick_trail(0.1)
			e._process(0.1)
		e.queue_redraw()
		if id == "smudge_blot":
			smeared = bf.smears.size()
	var blot: Node2D = bf.enemies.filter(func(x: Node2D) -> bool: return x.type_id == "smudge_blot")[0]
	_check(smeared >= 3, "a Smudge Blot leaves smears as it goes")
	bf.add_smear(bf.player.position, 3.0, 0.5, 40.0)
	_check(is_equal_approx(bf.smear_slow(bf.player.position), 0.5) and is_equal_approx(bf.smear_slow(bf.player.position + Vector2(400, 0)), 1.0), "a smear slows the Doodle only where it is")
	blot.die(false)
	# Echo: walks the Doodle's own path.
	bf.trail.clear()
	for i in 30:
		bf.trail.append(bf.ring.position + Vector2(-300 + i * 10, 0))
	_check(bf.echo_point(1.0).is_equal_approx(bf.ring.position + Vector2(-300 + 19 * 10, 0)), "the Echo's spot is where the Doodle was a second ago")
	# Backwards Letter: stands opposite, across the middle of the page.
	var letter: Node2D = bf.enemies.filter(func(x: Node2D) -> bool: return x.type_id == "backwards_letter")[0]
	_check(signf(letter.position.x - bf.play_rect.get_center().x) != signf(bf.ring.position.x - bf.play_rect.get_center().x) or absf(letter.position.x - bf.ring.position.x) >= 150.0, "the Backwards Letter keeps to the other side")
	# The Mirror throws copies of the ring's own weapons.
	var mirror: Node2D = bf.enemies.filter(func(x: Node2D) -> bool: return x.type_id == "the_mirror")[0]
	var types: Array[String] = mirror.copied_ring()
	var own := 0
	for w: Dictionary in _gs.equipped:
		if not w.is_empty():
			own += 1
	_check(types.size() == maxi(3, mini(own, 8)), "The Mirror copies the ring (%d weapons)" % types.size())
	var before: int = bf.get_node("Projectiles").get_child_count()
	bf.enemy_attacks(mirror)
	var shots := bf.get_node("Projectiles").get_children().slice(before)
	_check(shots.size() == types.size() and shots.all(func(s: Node) -> bool: return s.kind == "copy" and s.weapon_type != ""), "...and throws them back: one per weapon")
	mirror.die(true)
	_gs.boss_story("the_mirror")
	_check("grey" in _sb.colors, "beating The Mirror brings grey back")
	# A stamp slams down and leaves its mark.
	for x in bf.enemies.duplicate():
		x.die(false)
	var target: Node2D = enemy_script.new()
	bf._place_enemy(target, "smudge_blot", bf.ring.position + Vector2(150, 0))
	target.reveal = 1.0
	var hp0: float = target.hp
	var stamp: Dictionary = _gs.make_weapon("rubber_stamp", "common")
	var ring: Node = bf.ring
	var slot = ring.slots[0] if "slots" in ring else null
	if slot != null:
		slot.weapon = stamp
		_check(ring._try_attack(slot, ring.position, Vector2.RIGHT), "a Rubber Stamp finds a crowd to stamp")
		var bomb: Node = null
		for n in bf.get_node("Projectiles").get_children():
			if n.get_script().resource_path.ends_with("bomb.gd") and n.stamp:
				bomb = n
		_check(bomb != null, "the stamp drops from above")
		if bomb != null:
			for f in 30:
				bomb._process(1.0 / 30.0)
			_check(target.hp < hp0, "it slams and hurts")
			var marks := 0
			for n in bf._stains.get_children():
				if n.get_script() != null and n.get_script().resource_path.ends_with("trap.gd") and n.kind == "mark":
					marks += 1
			_check(marks >= 1, "and leaves an inky mark")
	else:
		_check(false, "the weapon ring has slots")
