extends SceneTree
## Volume 2, Book 14 (The Quiet Song, Lines 131-140): its data and paper, its three Scribbles
## (Hopping Note, Eighth Notes, Forte), the boss The Metronome, the Wave weapons (Toy Trumpet,
## Tuning Fork) and their skill Crescendo, blue coming back, and the Book's spine on the V2 shelf.
## Run: godot --headless --fixed-fps 60 -s res://tests/book14_test.gd

var _failures := 0
var _frame := 0
var _gs: Node
var _sb: Node
var _bal: Node
var _bf: Node
var _enemy: GDScript


func _check(ok: bool, what: String) -> void:
	print(("  ok    " if ok else "  FAIL  ") + what)
	if not ok:
		_failures += 1


func _initialize() -> void:
	_gs = root.get_node("GameState")
	_sb = root.get_node("Sketchbook")
	_bal = root.get_node("Balance")
	_enemy = load("res://scripts/figures/enemy.gd")


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 1:
		_data_tests()
		root.add_child(load("res://scenes/main.tscn").instantiate())
		return false
	if _frame == 3:
		_bf = root.get_node("Main/Battlefield")
		_sb.from_dict({"best_line_ever": 131, "bests": {"v1_endless": 121, "v2": 131}, "hints_seen": ["volume_choice", "volume_1_end"]})
		_gs.from_dict({"line": 131, "best_line": 131, "track": "v2", "edition_from": 121})
		_world_tests()
		_scribble_tests()
		_boss_tests()
		_weapon_tests()
		_story_tests()
	if _frame < 6:
		return false
	print("BOOK 14 TESTS ", "PASSED" if _failures == 0 else "FAILED (%d)" % _failures)
	quit(0 if _failures == 0 else 1)
	return true


func _world(id: String) -> Dictionary:
	for w: Dictionary in _bal.data["worlds"]:
		if w["id"] == id:
			return w
	return {}


func _data_tests() -> void:
	print("Book 14 data:")
	var w := _world("music")
	_check(int(w.get("volume", 1)) == 2 and int(w.get("from_line", 0)) == 131 and String(w.get("boss", "")) == "the_metronome" and String(w.get("color", "")) == "blue",
		"The Quiet Song: Volume 2, Line 131, The Metronome, blue")
	_check(_bal.data["themes"].has("music") and load("res://scripts/world/book_theme.gd").DRAWERS.has("music"), "its paper has a theme and a drawer")
	var used := {}
	for x: Dictionary in _bal.data["worlds"]:
		if x["id"] != "music":
			used[String(x.get("theme", ""))] = true
	_check(not used.has("music"), "the paper is new (no other Book uses it)")
	for id: String in ["hopping_note", "eighth_notes", "forte"]:
		var e: Dictionary = _bal.enemy(id)
		_check(String(e.get("world", "")) == "music" and int(e["first_line"]) >= 131 and int(e["first_line"]) <= 139 and e.has("name") and e.has("desc"), "%s lives in Book 14" % id)
	var m: Dictionary = _bal.enemy("the_metronome")
	_check(bool(m.get("boss", false)) and float(m.get("tempo", 0.0)) > 0.0 and m.get("phases", []).size() == 2, "The Metronome is a boss with a tempo and 3 phases")
	for t: String in ["toy_trumpet", "tuning_fork"]:
		_check(_bal.weapon_family(t) == "wave" and t in _bal.section("shop")["weapon_types"] and int(_bal.weapon(t).get("volume", 1)) == 2, "%s is a Volume 2 Wave weapon that can drop" % t)
	_check(_bal.section("skills").has("wave"), "the Wave family has a skill (Crescendo)")
	print("World lookup:")
	_check(String(_gs.world(131, "v2").get("id", "")) == "music" and String(_gs.world(140, "v2").get("id", "")) == "music", "Volume 2's Lines 131-140 are Book 14")
	_check(String(_gs.world(130, "v2").get("id", "")) == "verso", "Line 130 is still Book 13")
	_check(String(_gs.world(135, "v1_endless").get("id", "")) == "last_page", "The Last Page's track never gets Book 14")
	var daily_books: Array = load("res://scripts/autoload/daily.gd").books()
	_check(not daily_books.has(_bal.data["worlds"].find(w)), "the Daily Page stays in Volume 1")


func _clear_page() -> void:
	_bf._spawn_queue.clear()
	for e in _bf.enemies.duplicate():
		e.die(false)
	for n in _bf.get_node("Projectiles").get_children():
		n.queue_free()


func _place(id: String, at: Vector2) -> Node2D:
	var e: Node2D = _enemy.new()
	_bf._place_enemy(e, id, at)
	e.reveal = 1.0
	return e


## Puts the Doodle at `p` (its ring, which is what Scribbles go for).
func _doodle_to(p: Vector2) -> void:
	_bf.player.position = p + Vector2(0, _bf.player.height * 0.5)
	_bf.ring.position = p
	_gs.max_hp = 1000000.0
	_gs.set_hp(_gs.max_hp) # never erased in these checks


func _taken(id: String) -> float:
	return float(_bf.damage_taken_by.get(id, 0.0))


func _world_tests() -> void:
	print("On the page:")
	_gs.line = 135
	var seen := {}
	for i in 600:
		seen[_bf._pick_enemy_type()] = true
	_check(seen.has("hopping_note") and seen.has("eighth_notes") and seen.has("forte"), "Book 14 has its own Scribbles")
	_check(not seen.has("smudge_blot") and not seen.has("parrot"), "and not Book 13's or Volume 1's")
	_check(_bf.boss_for_line(140) == "the_metronome", "Book 14's boss is The Metronome")
	_gs.line = 131
	_check("toy_trumpet" in _gs.weapon_types() and not "tuning_fork" in _gs.weapon_types(), "the Toy Trumpet drops from Line 131, the Tuning Fork later")
	_gs.line = 134
	_check("tuning_fork" in _gs.weapon_types(), "the Tuning Fork from Line 134")
	_gs.line = 135
	_bf.lifted = 0.0
	_bf.damage_taken_by.clear()


func _scribble_tests() -> void:
	_clear_page()
	var home: Vector2 = _bf.play_rect.get_center()
	_doodle_to(home)
	print("Hopping Note:")
	var note: Node2D = _place("hopping_note", home + Vector2(150, 0))
	note._hop_t = 0.01
	note._process(0.02)
	_check(note.hopping() and note.aim_at.distance_to(home) < 5.0, "it jumps at the Doodle, and marks where it lands")
	var far: Node2D = _place("hopping_note", home + Vector2(-600, 0))
	far._hop_t = 0.01
	far._process(0.02)
	_check(far.hopping() and far.aim_at.distance_to(far._hop_from) <= note.HOP_REACH + 1.0, "one jump never goes further than its reach")
	far.die(false)
	var t0: float = _taken("hopping_note")
	for f in 60:
		note._process(1.0 / 60.0)
		if not note.hopping():
			break
	_check(not note.hopping() and note.position.distance_to(home) < 5.0, "it lands on the marked spot")
	_check(_taken("hopping_note") > t0, "landing on a Doodle that stood still hurts")
	note._hop_t = 0.01
	note._process(0.02)
	_doodle_to(home + Vector2(0, 200)) # step out of the ring while it's in the air
	t0 = _taken("hopping_note")
	for f in 60:
		note._process(1.0 / 60.0)
	_check(is_equal_approx(_taken("hopping_note"), t0), "stepping out of the ring before it lands: no hurt")
	note.die(false)

	print("Eighth Notes:")
	_doodle_to(home)
	var pair: Node2D = _place("eighth_notes", home + Vector2(300, 0))
	var seg: PackedVector2Array = pair.beam_points()
	_check(absf(seg[0].distance_to(seg[1]) - 2.0 * float(_bal.enemy("eighth_notes")["baton"])) < 1.0, "the beam joins two notes, a baton's length apart")
	var a0: float = pair._baton_angle
	for f in 120:
		pair._process(1.0 / 60.0)
	_check(absf(angle_difference(a0, pair._baton_angle)) > 0.5, "it twirls")
	_check(pair.body_center().distance_to(home) < 300.0 - 40.0, "and drifts toward the Doodle")
	_check(pair.touches(pair.beam_points()[1], 2.0), "weapons can hit it anywhere on the beam")
	pair.position = home - (pair.body_center() - pair.position) + Vector2(40, 0)
	_bf.damage_taken_by.clear()
	for f in 240:
		pair._process(1.0 / 60.0)
	_check(_taken("eighth_notes") > 0.0, "the twirling beam hurts a Doodle that stands in its sweep")
	pair.die(false)

	print("Forte:")
	_doodle_to(home)
	var ff: Node2D = _place("forte", home + Vector2(200, 0))
	ff._attack_timer = 0.0
	ff._process(1.0 / 60.0)
	_check(ff._windup_left >= 0.0 and ff.aim_at.distance_to(home) < 2.0, "it breathes in, aiming its cone at the Doodle")
	ff.queue_redraw()
	t0 = _taken("forte")
	for f in 90:
		ff._process(1.0 / 60.0)
	_check(_taken("forte") > t0, "the shout hurts a Doodle still in the cone")
	ff._attack_timer = 0.0
	ff._process(1.0 / 60.0)
	_doodle_to(home + Vector2(0, 320)) # sideways, out of the cone
	t0 = _taken("forte")
	for f in 90:
		ff._process(1.0 / 60.0)
	_check(is_equal_approx(_taken("forte"), t0), "walking sideways out of the cone dodges it")
	ff.die(false)


func _boss_tests() -> void:
	print("The Metronome:")
	_clear_page()
	var r: Rect2 = _bf.play_rect
	var home: Vector2 = r.get_center()
	_doodle_to(home)
	var m: Node2D = _place("the_metronome", Vector2(home.x, r.position.y + 100))
	for f in 30:
		m._process(1.0 / 60.0)
	_check(absf(m.position.y - (r.position.y + m.height * 1.45)) < 40.0, "it hangs from the top of the page")
	var angles := []
	var ticks := 0
	for f in int(60 * m.tempo * 1.05):
		m._process(1.0 / 60.0)
		angles.append(m.arm_angle())
		if m._tick_fx == 0.0:
			ticks += 1
	_check(angles.min() < -0.8 and angles.max() > 0.8, "its arm swings both ways across the page")
	_check(ticks >= 2, "tick, tock: it ticks at each end of the swing (%d)" % ticks)
	_check(m.arm_tip().distance_to(m.position) > 400.0, "the arm is long: it reaches far down the page")
	# Under the arm: it hurts. Beside it, out of the swing: safe.
	_bf.damage_taken_by.clear()
	_doodle_to(m.position + Vector2(0, 300))
	for f in int(60 * m.tempo):
		m._process(1.0 / 60.0)
		_doodle_to(Vector2(m.position.x, m.position.y + 300))
	_check(_taken("the_metronome") > 0.0, "standing under its swing gets you hit")
	_bf.damage_taken_by.clear()
	for f in int(60 * m.tempo):
		_doodle_to(m.position + Vector2(170, 10))
		m.position.x = _bf.ring.position.x - 170 # it can't catch up in this test
		m._process(1.0 / 60.0)
	_check(_taken("the_metronome") == 0.0, "standing right beside it, out of the swing, is safe")
	# Every few ticks it stops to wind up: it comes down near the Doodle and its arm can't hurt.
	_doodle_to(home)
	m._ticks = m.rest_every - 1
	m._tick()
	_check(m._rest_left > 0.0, "every %d ticks it stops to wind itself up" % m.rest_every)
	var y0: float = m.position.y
	_bf.damage_taken_by.clear()
	for f in int(60 * (m.rest_time - 0.3)):
		m._process(1.0 / 60.0)
		_doodle_to(home)
	_check(m.position.y > y0 + 100.0 and m.body_center().distance_to(home) < 260.0, "...sinking down where short weapons reach it")
	_check(_taken("the_metronome") == 0.0, "...and its limp arm doesn't hurt")
	for f in 120:
		m._process(1.0 / 60.0)
	_check(m._rest_left <= 0.0 and m._slack < 0.5, "then it swings again")
	# Phases: the tempo goes up, then each tick flings notes.
	var tempo0: float = m.tempo
	m.hp = m.max_hp * 0.59
	m._check_phase()
	_check(m.phase == 1 and m.tempo < tempo0 and m.tick_shots >= 1, "at 66% it speeds up and starts flinging notes")
	var before: int = _bf.get_node("Projectiles").get_child_count()
	m._tick()
	var shots: Array = _bf.get_node("Projectiles").get_children().slice(before)
	_check(shots.size() == m.tick_shots and shots.all(func(s: Node) -> bool: return s.kind == "note"), "a tick throws notes from the weight")
	m.hp = m.max_hp * 0.29
	m._check_phase()
	_check(m.phase == 2 and m.tick_shots == 3, "at 33% it goes presto: more notes")
	m.queue_redraw()
	m.die(true)
	_sb.colors.erase("blue")
	var grey: Color = load("res://scripts/world/papers/music.gd").staff_color()
	_gs.boss_story("the_metronome")
	_check("blue" in _sb.colors, "beating The Metronome brings blue back")
	_check(load("res://scripts/world/papers/music.gd").staff_color() != grey, "and the song's staves are printed in blue again")


func _weapon_tests() -> void:
	print("Wave weapons:")
	_clear_page()
	var home: Vector2 = _bf.play_rect.get_center()
	_doodle_to(home)
	var a: Node2D = _place("hopping_note", home + Vector2(140, 0))
	var b: Node2D = _place("hopping_note", home + Vector2(250, 10))
	a._hop_t = 99.0
	b._hop_t = 99.0
	var ha: float = a.hp
	var hb: float = b.hp
	var ring: Node = _bf.ring
	var slot = ring.slots[0]
	slot.weapon = _gs.make_weapon("toy_trumpet", "common")
	_check(ring._try_attack(slot, ring.position, Vector2.RIGHT), "the Toy Trumpet toots at a Scribble ahead")
	var wave: Node = null
	for n in _bf.get_node("Projectiles").get_children():
		if n.get_script().resource_path.ends_with("projectile.gd") and n.kind == "wave":
			wave = n
	_check(wave != null, "a sound wave rolls out")
	if wave != null:
		for f in 90:
			if is_instance_valid(wave):
				wave._process(1.0 / 60.0)
		_check(a.hp < ha and b.hp < hb, "it rolls through both Scribbles in a row")
	var c: Node2D = _place("hopping_note", home + Vector2(-160, 0))
	c._hop_t = 99.0
	var hc: float = c.hp
	var before: int = _bf.get_node("Projectiles").get_child_count()
	_check(ring.fire_skill(slot, ring.position, Vector2.RIGHT), "Crescendo fires")
	var waves: Array = _bf.get_node("Projectiles").get_children().slice(before).filter(func(n: Node) -> bool: return n.kind == "wave")
	_check(waves.size() == int(_bal.section("skills")["wave"]["waves"]) and waves.all(func(n: Node) -> bool: return n.arc_half >= PI), "three full rings of sound")
	for f in 90:
		for wv in waves:
			if is_instance_valid(wv):
				wv._process(1.0 / 60.0)
	_check(c.hp < hc, "the rings reach Scribbles behind the Doodle too")
	slot.weapon = _gs.make_weapon("tuning_fork", "legendary")
	_check(_gs.weapon_element(slot.weapon) == "spark", "the Tuning Fork's note zaps (spark)")
	_clear_page()


func _story_tests() -> void:
	print("Story and Bookshelf:")
	var strip := load("res://scripts/ui/story_strip.gd")
	var scene := load("res://scripts/ui/strip_scene.gd")
	_check(String(scene.next_world_of(_world("verso")).get("id", "")) == "music", "Book 13's ending turns the page to Book 14")
	_check(strip.panels_for({"kind": "open", "world": "music"}).size() == 3 and strip.panels_for({"kind": "boss", "world": "music"}).size() == 1, "Book 14 has an opening and a boss strip")
	_check(strip.panels_for({"kind": "outro", "world": "music"}).size() >= 2, "and an ending")
	_check("found" in strip.panels_for({"kind": "outro", "world": "music"}) and "found" in strip.panels_for({"kind": "outro", "world": "verso"}), "Volume 2 endings show the lost colour splashing back")
	_check(scene.found_color(_world("music")).b > 0.6, "Book 14's colour is blue")
	var shelf := load("res://scripts/ui/bookshelf_screen.gd")
	_check(shelf.volume_2_worlds().size() >= 2 and String(shelf.volume_2_worlds()[1]["id"]) == "music", "the V2 shelf's second spine is Book 14")
	_check(shelf.unlocked(14, "v2"), "Book 14 opens on the shelf once Volume 2 reaches Line 131")
	_sb.bests["v2"] = 125
	_gs.line = 125
	_gs.best_line = 125
	_check(not shelf.unlocked(14, "v2"), "and is shut before that")
	# Every panel builds and plays without errors.
	for kind: String in ["open", "boss", "outro"]:
		for art: String in strip.panels_for({"kind": kind, "world": "music"}):
			var p: Node = scene.new(art, _world("music"), "the_metronome", Vector2(600, 400))
			root.add_child(p)
			p.play(0.8)
			p.play(2.0)
			p.queue_free()
	_check(true, "Book 14's strip panels build")
