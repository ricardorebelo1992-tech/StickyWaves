extends SceneTree
## Volume 2 pages feel like Volume 2: the Book's own Scribbles make most of the pool, a curated
## few Volume 1 guests come inked through in grey, earlier Volume 2 Books share a little, and boss
## pages are thinner. Volume 1, The Last Page and the Daily Page keep their pools as they were.
## Also the defensive drawing checks for Book 13's Scribbles (tiny / empty shapes don't draw).
## Run: godot --headless --fixed-fps 60 -s res://tests/volume_pool_test.gd

var _failures := 0
var _frame := 0
var _gs: Node
var _sb: Node
var _bal: Node


func _check(ok: bool, what: String) -> void:
	print(("  ok    " if ok else "  FAIL  ") + what)
	if not ok:
		_failures += 1


func _initialize() -> void:
	_gs = root.get_node("GameState")
	_sb = root.get_node("Sketchbook")
	_bal = root.get_node("Balance")


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 1:
		root.add_child(load("res://scenes/main.tscn").instantiate())
		return false
	if _frame == 3:
		_pool_tests()
		_page_tests()
		_draw_guard_tests()
	if _frame < 6:
		return false
	print("VOLUME POOL TESTS ", "PASSED" if _failures == 0 else "FAILED (%d)" % _failures)
	quit(0 if _failures == 0 else 1)
	return true


func _world(id: String) -> Dictionary:
	for w: Dictionary in _bal.data["worlds"]:
		if w["id"] == id:
			return w
	return {}


func _sample(bf: Node, n: int) -> Dictionary:
	var seen := {}
	for i in n:
		var id: String = bf._pick_enemy_type()
		seen[id] = int(seen.get(id, 0)) + 1
	return seen


## The old every-Scribble-so-far pool (Volume 1's rule), written out again here.
func _old_pool(line: int, w: Dictionary) -> Dictionary:
	var out := {}
	var endless := bool(w.get("endless", false))
	for id: String in _bal.data["enemies"]:
		var def: Dictionary = _bal.data["enemies"][id]
		if def.get("special", false) or not def.get("spawnable", true):
			continue
		if endless and _gs.world_volume(def.get("world")) == 2:
			continue
		if def.has("world") and not endless:
			var home: Variant = def["world"]
			if (String(w["id"]) not in home) if home is Array else String(home) != String(w["id"]):
				continue
		if int(def["first_line"]) <= line:
			out[id] = true
	return out


func _pool_tests() -> void:
	print("The pool:")
	var bf: Node = root.get_node("Main/Battlefield")
	var verso := _world("verso")
	# Volume 1 and The Last Page: no Volume pool, the old rule unchanged.
	var v1_ok := true
	for w: Dictionary in _bal.data["worlds"]:
		if int(w.get("volume", 1)) < 2 and not bf.volume_pool(int(w["from_line"]) + 5, w).is_empty():
			v1_ok = false
	_check(v1_ok, "no Volume 1 Book (nor The Last Page) uses a Volume pool")
	_gs.from_dict({"line": 55, "best_line": 55})
	var seen := _sample(bf, 3000)
	var old := _old_pool(55, _gs.world())
	_check(seen.keys().all(func(k: String) -> bool: return old.has(k)) and seen.size() >= old.size() - 1,
		"a Volume 1 page still picks from every Scribble so far (Book 6)")
	_check(not bf.is_guest("basic", _gs.world()), "nothing is inked on a Volume 1 page")
	_gs.from_dict({"line": 125, "best_line": 125})
	_check(String(_gs.world().get("id", "")) == "last_page", "Line 125 off the Volume 2 track is The Last Page")
	seen = _sample(bf, 3000)
	old = _old_pool(125, _gs.world())
	_check(seen.keys().all(func(k: String) -> bool: return old.has(k)) and seen.size() >= old.size() - 2 and seen.has("parrot"),
		"The Last Page still picks from every Volume 1 Scribble")
	_check(not bf.is_guest("basic", _gs.world()), "nothing is inked on The Last Page")
	# Volume 2.
	var pool: Dictionary = bf.volume_pool(125, verso)
	var own := 0.0
	var guests := 0.0
	var bad := []
	for id: String in pool:
		var home: Variant = _bal.data["enemies"][id].get("world")
		if home is String and home == "verso":
			own += float(pool[id])
		elif id in _bal.data["volume_pools"]["2"]["guests"]:
			guests += float(pool[id])
		else:
			bad.append(id)
	_check(bad.is_empty(), "Book 13's pool is only its own Scribbles and the curated guests %s" % [bad])
	_check(own >= 0.6 and guests > 0.1 and guests < own and is_equal_approx(own + guests, 1.0),
		"Book 13 Page 5: mostly its own Scribbles (%.2f), some guests (%.2f)" % [own, guests])
	var late: Dictionary = bf.volume_pool(129, verso)
	var late_own := float(late.get("smudge_blot", 0.0)) + float(late.get("echo", 0.0)) + float(late.get("backwards_letter", 0.0))
	_check(late_own >= 0.75 and late_own > own, "by Page 9 it has soaked through: even more its own (%.2f)" % late_own)
	_check(pool.has("smudge_blot") and pool.has("echo") and pool.has("backwards_letter"), "all of Book 13's own Scribbles by Page 5")
	var p121: Dictionary = bf.volume_pool(121, verso)
	_check(p121.has("smudge_blot") and not p121.has("echo") and float(p121["smudge_blot"]) >= 0.5,
		"Page 1: Smudge Blots first, more guests while it starts soaking through (first_line still counts)")
	_check(bf.is_guest("basic", verso) and bf.is_guest("tanky", verso) and not bf.is_guest("echo", verso)
		and not bf.is_guest("the_mirror", verso) and not bf.is_guest("smudge", verso), "only Volume 1 Scribbles are guests on Book 13")
	# A later Book of Volume 2 plugs in by data alone: its own Scribbles, a little of Book 13, guests.
	var worlds: Array = _bal.data["worlds"]
	var test_world := {"id": "pool_test_book", "volume": 2, "from_line": 991, "boss": "the_mirror", "theme": "verso"}
	worlds.append(test_world)
	_bal.data["enemies"]["pool_test_scribble"] = {"first_line": 991, "weight": 5, "world": "pool_test_book"}
	pool = bf.volume_pool(999, test_world)
	var earlier := 0.0 # every earlier Volume 2 Book's Scribbles (Book 13, Book 14...)
	for id: String in pool:
		var home: Variant = _bal.data["enemies"][id].get("world")
		if home is String and home != "pool_test_book":
			earlier += float(pool[id])
	_check(float(pool.get("pool_test_scribble", 0.0)) >= 0.5 and earlier > 0.1 and earlier <= 0.21,
		"a later Volume 2 Book: its own Scribbles, then a little of the earlier Books (%.2f)" % earlier)
	test_world["guests"] = {"fast": 1}
	pool = bf.volume_pool(999, test_world)
	_check(pool.has("fast") and not pool.has("basic"), "a Book can pick its own guests")
	_bal.data["enemies"].erase("pool_test_scribble")
	worlds.erase(test_world)


func _page_tests() -> void:
	print("On the page:")
	var bf: Node = root.get_node("Main/Battlefield")
	bf._spawn_queue.clear()
	for e in bf.enemies.duplicate():
		e.die(false)
	_sb.from_dict({"best_line_ever": 129, "bests": {"v1_endless": 121, "v2": 129}})
	_gs.from_dict({"line": 125, "best_line": 129})
	bf._start_line()
	var lp_count: int = bf._spawn_queue.size()
	_gs.from_dict({"line": 125, "best_line": 129, "track": "v2"})
	_check(_gs.track == "v2" and String(_gs.world().get("id", "")) == "verso", "on Book 13")
	bf._start_line()
	var v2_count: int = bf._spawn_queue.size()
	_check(v2_count < lp_count, "a Book 13 page has fewer (tougher) Scribbles than The Last Page's (%d < %d)" % [v2_count, lp_count])
	var counts := {}
	for id: String in bf._spawn_queue:
		counts[id.trim_prefix("elite:")] = true
	_check(not counts.has("parrot") and not counts.has("horse") and not counts.has("car"), "no un-curated Volume 1 Scribbles on Book 13's page")
	_check(bf._max_alive() == int(_bal.data["waves"]["max_alive"]), "a normal Book 13 page can fill up as usual")
	bf._spawn_queue.clear()
	# Guests come inked through in grey; Book 13's own don't.
	var enemy_script := load("res://scripts/figures/enemy.gd")
	var g: Node2D = enemy_script.new()
	bf._place_enemy(g, "basic", bf.ring.position + Vector2(300, 0))
	var o: Node2D = enemy_script.new()
	bf._place_enemy(o, "echo", bf.ring.position + Vector2(-300, 0))
	var ink := Color(String(_bal.data["volume_pools"]["2"]["guest_ink"]))
	_check(g.inked and g.ink_color.is_equal_approx(ink), "a Volume 1 guest is inked through in grey")
	_check(not o.inked, "Book 13's own Echo is not")
	g.die(false)
	o.die(false)
	# The boss page: thinner, and capped while the boss is out.
	_gs.line = 130
	bf._start_line()
	var boss_count: int = bf._spawn_queue.size()
	_check(bf._spawn_queue.has("the_mirror") and boss_count <= 30, "The Mirror's page is thin (%d)" % boss_count)
	_check(bf._max_alive() == int(_bal.data["volume_pools"]["2"]["boss_max_alive"]), "and never crowded while the boss is out")
	bf._spawn_queue.clear()
	_gs.from_dict({"line": 130, "best_line": 130})
	_check(bf._max_alive() == int(_bal.data["waves"]["max_alive"]), "The Last Page's boss page is as before")
	_gs.from_dict({"line": 10, "best_line": 10})
	_check(bf._max_alive() == int(_bal.data["waves"]["max_alive"]), "Volume 1's boss pages are as before")


func _draw_guard_tests() -> void:
	print("Drawing guards:")
	var bf: Node = root.get_node("Main/Battlefield")
	_check(Ink.safe_points(PackedVector2Array([Vector2.ZERO])).size() == 0, "a one-point line is not drawn")
	_check(Ink.safe_points(PackedVector2Array([Vector2.ONE, Vector2.ONE, Vector2.ONE])).size() == 0, "a line of one repeated point is not drawn")
	_check(Ink.safe_points(PackedVector2Array([Vector2.ZERO, Vector2.ONE])).size() == 2, "a real line still is")
	_check(not Ink.safe_polygon(PackedVector2Array([Vector2.ZERO, Vector2.ONE, Vector2(2, 2)])), "a flat polygon is not filled")
	_check(Ink.safe_polygon(PackedVector2Array([Vector2.ZERO, Vector2(10, 0), Vector2(0, 10)])), "a real polygon still is")
	# Book 13's Scribbles draw at any size without errors (tiny, just revealed), with an empty trail:
	# they stay on the page for the next frames' draws.
	_gs.from_dict({"line": 125, "best_line": 129, "track": "v2"})
	bf._spawn_queue.clear()
	bf.trail.clear()
	var enemy_script := load("res://scripts/figures/enemy.gd")
	var made := 0
	for id: String in ["smudge_blot", "echo", "backwards_letter", "the_mirror"]:
		for h: float in [0.0, 0.5, 3.0, 40.0]:
			var e: Node2D = enemy_script.new()
			bf._place_enemy(e, id, bf.ring.position + Vector2(200 + made * 10, 0))
			e.height = h
			e.reveal = 1.0
			e.queue_redraw()
			made += 1
	_check(made == 16, "Book 13's Scribbles are put on the page at every size, to be drawn")
