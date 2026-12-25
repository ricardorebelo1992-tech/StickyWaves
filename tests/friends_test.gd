extends SceneTree
## Headless test for the Doodle Friends: unlocks, saving and loading, the Paper Clip Snake,
## Shavings Hedgehog, Origami Crane, Rubber Duck, Chalk Ghost and Little Compass doing their jobs,
## and the damage friends hitting about as hard as each other. The friends are stepped by hand while
## the battlefield is frozen, so nothing else on the page gets in the way.
## Run: godot --headless --fixed-fps 60 -s res://tests/friends_test.gd

var _failures := 0
var _frame := 0
var _gs: Node
var _sb: Node
var _enemy_script: GDScript


func _check(ok: bool, what: String) -> void:
	print(("  ok    " if ok else "  FAIL  ") + what)
	if not ok:
		_failures += 1


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 1:
		_gs = root.get_node("GameState")
		_sb = root.get_node("Sketchbook")
		root.get_node("Store").enabled = false
		_enemy_script = load("res://scripts/figures/enemy.gd")
		_unlock_tests()
		_save_tests()
		_gs.line = 12
		root.add_child(load("res://scenes/main.tscn").instantiate())
		return false
	if _frame < 30:
		return false
	var bf: Node2D = root.get_node("Main/Battlefield")
	bf.process_mode = Node.PROCESS_MODE_DISABLED
	_snake_tests(bf)
	_hedgehog_tests(bf)
	_crane_tests(bf)
	_duck_tests(bf)
	_ghost_tests(bf)
	_compass_tests(bf)
	_balance_tests(bf)
	_card_tests()
	print("TESTS ", "PASSED" if _failures == 0 else "FAILED (%d)" % _failures)
	quit(0 if _failures == 0 else 1)
	return true


func _unlock_tests() -> void:
	print("Unlocks:")
	_check(not root.get_node("SaveGame").enabled, "saving is off in headless runs")
	_sb.friends.clear()
	_sb.friend = ""
	_sb.best_line_ever = 20
	_sb.stats["kills"] = 499
	_sb.check_friends()
	_check(not _sb.friends.has("snake") and not _sb.friends.has("hedgehog") and not _sb.friends.has("crane"), "none of the three before their milestones")
	_sb.best_line_ever = 21
	_sb.check_friends()
	_check(_sb.friends.has("snake") and not _sb.friends.has("crane"), "Paper Clip Snake after beating The Compass (Line 21)")
	_sb.friend = "snake"
	_sb.bump("kills")
	_check(_sb.friends.has("hedgehog") and _sb.friend == "snake", "Shavings Hedgehog after 500 Scribbles; the friend along stays")
	_sb.best_line_ever = 31
	_sb.check_friends()
	_check(_sb.friends.has("crane"), "Origami Crane after beating The Big Spill (Line 31)")
	_sb.best_line_ever = 50
	_sb.check_friends()
	_check(not _sb.friends.has("duck") and not _sb.friends.has("ghost") and not _sb.friends.has("compass"), "no Duck, Ghost or Compass before their bosses")
	_sb.best_line_ever = 51
	_sb.check_friends()
	_check(_sb.friends.has("duck") and not _sb.friends.has("ghost"), "Rubber Duck after beating The Frozen Window (Line 51)")
	_sb.best_line_ever = 101
	_sb.check_friends()
	_check(_sb.friends.has("ghost") and not _sb.friends.has("compass"), "Chalk Ghost after beating The Final Exam (Line 101)")
	_sb.best_line_ever = 111
	_sb.check_friends()
	_check(_sb.friends.has("compass") and _sb.friend == "snake", "Little Compass after beating The Machine (Line 111); the friend along stays")
	var defs: Dictionary = root.get_node("Balance").data["friends"]
	for id in ["snake", "hedgehog", "crane", "duck", "ghost", "compass"]:
		_check(not defs[id].has("price") and not defs[id].has("gems"), "%s is earned, never sold" % id)


func _save_tests() -> void:
	print("Saving:")
	_sb.ink = 100
	_check(_sb.level_friend("hedgehog") and int(_sb.friends["hedgehog"]) == 2, "Ink levels the hedgehog up")
	_sb.set_friend("crane")
	var text := JSON.stringify(root.get_node("SaveGame").snapshot())
	_sb.friends.clear()
	_sb.friend = ""
	root.get_node("SaveGame")._apply(JSON.parse_string(text))
	_check(_sb.friends.has("snake") and int(_sb.friends["hedgehog"]) == 2 and _sb.friends.has("crane"), "friends and levels come back")
	_check(_sb.friend == "crane", "the friend along comes back")
	_check(is_equal_approx(_sb.friend_power("hedgehog"), 1.3), "a level-2 friend is 30% stronger")


func _enemy(bf: Node2D, id: String, offset: Vector2) -> Node2D:
	var e: Node2D = _enemy_script.new()
	bf._place_enemy(e, id, bf.player.position + offset)
	e.reveal = 1.0
	return e


func _clear(bf: Node2D) -> void:
	for e in bf.enemies.duplicate():
		bf.enemies.erase(e)
		e.queue_free()


## Steps the friend by hand (the battlefield is frozen) until `done` or `frames` run out.
func _step(f: Node2D, frames: int, done: Callable) -> bool:
	for i in frames:
		f._process(1.0 / 60.0)
		if done.call():
			return true
	return false


func _snake_tests(bf: Node2D) -> void:
	print("Paper Clip Snake:")
	_clear(bf)
	_sb.set_friend("snake")
	var f: Node2D = bf.friend
	_check(f != null and f.friend_id == "snake", "the snake comes along")
	var weak := _enemy(bf, "basic", Vector2(120, 0))
	var tough := _enemy(bf, "tanky", Vector2(-150, 0))
	f._timer = 0.0
	_check(_step(f, 120, func() -> bool: return f._state == "wrap"), "it slithers over and wraps a Scribble")
	_check(tough.held and tough.stuck > 2.0 and not weak.held, "it holds the toughest one in reach, for a few seconds")
	f._process(1.0 / 60.0)
	_check(f.position == tough.position, "it stays coiled round it")
	tough.stuck = 0.0
	f._process(1.0 / 60.0)
	_check(not tough.held and f._state == "return" and f._timer > 0.0, "when the hold runs out it lets go and rests")
	_clear(bf)


func _hedgehog_tests(bf: Node2D) -> void:
	print("Shavings Hedgehog:")
	_sb.set_friend("hedgehog")
	var f: Node2D = bf.friend
	var e := _enemy(bf, "tanky", Vector2(160, 0))
	var before: int = _gs.shavings
	var hp: float = e.hp
	f._timer = 0.0
	_check(_step(f, 120, func() -> bool: return f._state == "roll"), "it curls up and rolls at a Scribble")
	_check(_step(f, 120, func() -> bool: return f._state == "return"), "it bumps into it")
	_check(e.hp < hp, "the bump does a little damage")
	_check(_gs.shavings > before, "shavings fly off into the hedgehog (+%d)" % (_gs.shavings - before))
	_check(not f._curls.is_empty(), "the shavings are drawn flying in")
	_clear(bf)


func _crane_tests(bf: Node2D) -> void:
	print("Origami Crane:")
	_sb.set_friend("crane")
	var f: Node2D = bf.friend
	f.hop_line = -1
	_gs.hp = _gs.max_hp
	for k in 4:
		_enemy(bf, "basic", Vector2(60, -20 + k * 15))
	var start: Vector2 = bf.player.position
	bf.hurt_player(_gs.max_hp * 0.02)
	_check(f._state == "idle", "a small hit doesn't call the crane")
	bf.hurt_player(_gs.max_hp * 0.2)
	_check(f._state == "swoop" and bf.lifted > 0.0, "a big hit sends it swooping in")
	var hp: float = _gs.hp
	bf.hurt_player(_gs.max_hp * 0.2)
	_check(is_equal_approx(_gs.hp, hp), "no hits land while it carries the Doodle")
	_check(_step(f, 120, func() -> bool: return f._state == "carry"), "it grabs the Doodle")
	_check(_step(f, 120, func() -> bool: return f._state == "idle"), "and sets it down")
	var to: Vector2 = bf.player.position
	_check(to.distance_to(start) > 100.0, "the Doodle hopped %d px" % int(to.distance_to(start)))
	_check(to.x < start.x, "away from the crowd of Scribbles")
	bf.lifted = 0.0
	bf.hurt_player(_gs.max_hp * 0.2)
	_check(f._state == "idle", "only once a page")
	_gs.line += 1
	bf.hurt_player(_gs.max_hp * 0.2)
	_check(f._state == "swoop", "a new page, a new hop")
	_gs.hp = _gs.max_hp
	_clear(bf)


func _tough(bf: Node2D, offset: Vector2) -> Node2D:
	var e := _enemy(bf, "basic", offset)
	e.max_hp = 100000.0
	e.hp = e.max_hp
	return e


func _duck_tests(bf: Node2D) -> void:
	print("Rubber Duck:")
	_sb.set_friend("duck")
	var f: Node2D = bf.friend
	_check(f != null and f.friend_id == "duck", "the duck comes along")
	var row: Array = []
	for k in 3:
		row.append(_tough(bf, Vector2(120 + k * 90, 0)))
	var far := _tough(bf, Vector2(120 + 2 * 90 + 600, 0))
	f._timer = 0.0
	_check(_step(f, 30, func() -> bool: return f._state == "bounce"), "it sets off bouncing")
	_check(_step(f, 400, func() -> bool: return f._state == "return"), "and hops home after its bounces")
	var bonked := row.filter(func(e: Node2D) -> bool: return e.hp < e.max_hp).size()
	_check(bonked == 3, "it bonked all three Scribbles in the row (%d)" % bonked)
	_check(is_equal_approx(far.hp, far.max_hp), "but not one too far from the last")
	_check(f._timer > 0.0, "then it rests")
	_clear(bf)


func _ghost_tests(bf: Node2D) -> void:
	print("Chalk Ghost:")
	_sb.set_friend("ghost")
	var f: Node2D = bf.friend
	var a := _tough(bf, Vector2(110, 0))
	var b := _tough(bf, Vector2(170, 0))
	var aside := _tough(bf, Vector2(140, 260))
	f.position = bf.player.position + Vector2(-40, -14)
	f._timer = 0.0
	_check(_step(f, 30, func() -> bool: return f._state == "drift"), "it drifts off through the Scribbles")
	_check(_step(f, 400, func() -> bool: return f._state == "idle"), "and floats back after its sweep")
	_check(a.chalked > 0.0 and b.chalked > 0.0, "both Scribbles in its path got chalk dust on them")
	_check(a._speed_mult() < 0.7, "the dust slows them (x%.2f)" % a._speed_mult())
	_check(a.hp < a.max_hp, "and the pass does a little damage")
	_check(is_equal_approx(aside._speed_mult(), 1.0), "one off to the side isn't slowed")
	a._tick_statuses(10.0)
	_check(is_equal_approx(a._speed_mult(), 1.0), "the dust wears off")
	_clear(bf)


func _compass_tests(bf: Node2D) -> void:
	print("Little Compass:")
	_sb.set_friend("compass")
	var f: Node2D = bf.friend
	var crowd: Array = []
	for k in 3:
		crowd.append(_tough(bf, Vector2(160 + k * 40, -30 + k * 30)))
	var lone := _tough(bf, Vector2(-200, 0))
	var center: Vector2 = f.crowd_center(bf.player.position, 320.0, 95.0)
	_check(center.distance_to(bf.player.position + Vector2(200, 0)) < 30.0, "it picks the middle of the crowd, not the lone Scribble")
	var spread_before: float = crowd[0].position.distance_to(crowd[2].position)
	f._timer = 0.0
	_check(_step(f, 120, func() -> bool: return f._state == "circle"), "it walks over and starts drawing its circle")
	_check(_step(f, 120, func() -> bool: return f._state == "pull"), "it closes the circle")
	_check(_step(f, 120, func() -> bool: return f._state == "return"), "then pulls and stabs")
	var spread_after: float = crowd[0].position.distance_to(crowd[2].position)
	_check(spread_after < spread_before - 20.0, "the Scribbles were pulled into a huddle (%d -> %d px)" % [int(spread_before), int(spread_after)])
	_check(crowd.all(func(e: Node2D) -> bool: return e.hp < e.max_hp), "the stab hits everyone inside")
	_check(is_equal_approx(lone.hp, lone.max_hp), "not the lone one outside")
	_check(f._mark > 0.9, "the pencil circle stays on the page for a moment")
	_clear(bf)


## Each damage friend at level 1 against the same three Scribbles for 20 s: the new ones land
## within reach of the old ones.
func _balance_tests(bf: Node2D) -> void:
	print("Balance:")
	var dealt := {}
	for id in ["cat", "plane", "hedgehog", "duck", "ghost", "compass"]:
		_sb.friends[id] = 1
		_sb.set_friend(id)
		var f: Node2D = bf.friend
		var foes: Array = []
		for k in 3:
			foes.append(_tough(bf, Vector2(140 + k * 50, -40 + k * 40)))
		f.position = bf.player.position + Vector2(-50, 0)
		f._timer = 0.0
		for i in 20 * 60:
			f._process(1.0 / 60.0)
		var total := 0.0
		for e: Node2D in foes:
			total += e.max_hp - e.hp
		dealt[id] = total / 20.0
		_clear(bf)
	print("    damage per second: ", dealt)
	# Hitters against the Cat and Paper Plane; the Ghost (it's mostly about the slow) against the
	# Hedgehog (mostly about the shavings).
	var hitters := (float(dealt["cat"]) + float(dealt["plane"])) / 2.0
	for id in ["duck", "compass"]:
		var r := float(dealt[id]) / hitters
		_check(r > 0.5 and r < 1.5, "%s hits about as hard as the Cat and Paper Plane (x%.2f)" % [id, r])
	var r := float(dealt["ghost"]) / float(dealt["hedgehog"])
	_check(r > 0.5 and r < 1.8, "the Ghost's chip damage is like the Hedgehog's (x%.2f)" % r)


func _card_tests() -> void:
	print("Cards:")
	var card_script := load("res://scripts/ui/friend_card.gd")
	for id: String in root.get_node("Balance").data["friends"]:
		var card: Control = card_script.new(id)
		root.add_child(card)
		var demo: Node2D = card.find_children("*", "Node2D", true, false)[0]
		var moved := false
		var first: Vector2 = demo._fig.position
		for k in 30:
			demo._process(0.1)
			moved = moved or demo._fig.position != first or demo._fig._bounce > 0.0 or demo._fig._state != "idle"
		_check(moved, "%s's card loops a little picture of what it does" % id)
		card.queue_free()
	_sb.friends.erase("ghost")
	var locked: Control = card_script.new("ghost")
	root.add_child(locked)
	var pics := locked.find_children("*", "Control", true, false).filter(func(c: Node) -> bool: return c.get("book") != null)
	_check(pics.size() == 1 and int(pics[0].book) == 10, "a locked Chalk Ghost shows the boss to beat and Book 10")
	_check(locked.find_children("*", "Label", true, false).all(func(l: Label) -> bool: return not l.text.contains("Beat")), "as a picture, not words")
	locked.queue_free()
