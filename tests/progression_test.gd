extends SceneTree
## Headless test for Phase 3: Ink, Sketchbook upgrades, New Page, saving and
## loading, boss scaling, and ranged Scribbles throwing ink.
## Run: godot --headless --fixed-fps 60 -s res://tests/progression_test.gd

var _failures := 0
var _frame := 0
var _gs: Node
var _sb: Node
var _hp_before := 0.0
var _saw_shot := false


func _check(ok: bool, what: String) -> void:
	print(("  ok    " if ok else "  FAIL  ") + what)
	if not ok:
		_failures += 1


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 1:
		_unit_tests()
		return false
	if _frame == 2:
		_world_tests()
	if _frame == 3:
		# A blot thrown before any Scribbles arrive: only it can hurt the Doodle.
		var bf := root.get_node("Main/Battlefield")
		var shot: Node2D = load("res://scripts/combat/enemy_shot.gd").new()
		shot.battlefield = bf
		shot.position = bf.ring.position + Vector2(150, 0)
		shot.velocity = Vector2(-300, 0)
		shot.damage = 10.0
		bf.get_node("Projectiles").add_child(shot)
	if _frame == 60:
		_check(is_equal_approx(_gs.hp, _hp_before - 10.0 * (1.0 - _gs.armor)), "an ink blot that reaches the Doodle hurts it")
	if _frame < 60 * 30:
		var bf := root.get_node("Main/Battlefield")
		for n in bf.get_node("Projectiles").get_children():
			if n.get_script().resource_path.ends_with("enemy_shot.gd"):
				_saw_shot = true
		return false
	_check(_saw_shot, "ranged Scribbles throw ink blots on Line 8+")
	print("TESTS ", "PASSED" if _failures == 0 else "FAILED (%d)" % _failures)
	quit(0 if _failures == 0 else 1)
	return true


func _unit_tests() -> void:
	seed(3)
	_gs = root.get_node("GameState")
	_sb = root.get_node("Sketchbook")
	_check(not root.get_node("SaveGame").enabled, "saving is off in headless runs")

	print("Ink and the Sketchbook:")
	_check(_sb.boss_ink(10) == 3 and _sb.boss_ink(20) > _sb.boss_ink(10), "boss Ink grows with each milestone")
	_check(not _sb.buy("damage"), "can't buy without Ink")
	_sb.add_ink(100)
	_check(_sb.buy("damage") and _sb.ink == 98 and _sb.cost("damage") == 3, "Sharper Lines costs 2, then 3")
	_check(is_equal_approx(_gs.damage_mult, 1.1), "damage bonus applies right away")
	_sb.buy("max_hp")
	_check(is_equal_approx(_gs.max_hp, 120.0), "Thicker Ink raises max HP to 120")
	_sb.buy("seventh_slot")
	_check(_gs.equipped.size() == 7 and _sb.cost("seventh_slot") == -1, "Seventh Slot adds a ring slot once")
	_sb.buy("armor")
	var hp: float = _gs.hp
	_gs.damage_player(100.0)
	_check(is_equal_approx(_gs.hp, hp - 96.0), "Laminated cuts damage by 4%")

	print("New Page:")
	_sb.buy("start_shavings")
	_sb.buy("start_weapon")
	_gs.line = 23
	_gs.page_best = 18
	_gs.add_shavings(999)
	var pages: int = _sb.pages
	var ink: int = _sb.ink
	var payout: int = _gs.new_page_ink()
	_check(payout == int(round(pow(18 - 9, 1.5))), "New Page after Line 18 pays 27 Ink")
	_gs.new_page()
	_check(_gs.line == 1 and _sb.pages == pages + 1, "back to Line 1 on the next page")
	_check(_gs.shavings == 50, "Pencil Sharpener starts the page with 50 shavings")
	_check(_gs.weapons.size() == 3, "starting weapons plus the head-start weapon")
	# + the payout, + 2 for the "Fresh Start" achievement.
	_check(_sb.ink == ink + payout + 2 and _sb.rank("damage") == 1 and _gs.equipped.size() == 7, "Ink and upgrades survive")

	print("Saving:")
	_gs.add_boss_loot(2, [0, 30, 40, 24, 6])
	_gs.line = 14
	var page_data: Dictionary = JSON.parse_string(JSON.stringify(_gs.to_dict()))
	var sketch_data: Dictionary = JSON.parse_string(JSON.stringify(_sb.to_dict()))
	var equipped_ids: Array = _gs.equipped.map(func(w): return -1 if w.is_empty() else w["id"])
	_gs.new_page()
	_sb.from_dict(sketch_data)
	_gs.from_dict(page_data)
	_check(_gs.line == 14 and _gs.pending_loot.size() == 2, "Line and boss loot come back")
	_check(_gs.equipped.map(func(w): return -1 if w.is_empty() else w["id"]) == equipped_ids, "the same weapons are in the same slots")
	_check(typeof(_gs.weapons[0]["id"]) == TYPE_INT, "weapon ids are ints again after JSON")
	_check(_sb.rank("damage") == 1 and _sb.pages == pages + 1, "Sketchbook comes back")

	print("Bosses:")
	# Loaded by path: class names aren't available yet when a -s script compiles.
	var enemy_script := load("res://scripts/figures/enemy.gd")
	var e10: Node2D = enemy_script.new()
	e10.setup("eraser", 10)
	var e30: Node2D = enemy_script.new()
	e30.setup("eraser", 30)
	var growth := pow(float(root.get_node("Balance").section("lines")["hp_growth"]), 20)
	var bonus := 1.0 + 2.0 * float(root.get_node("Balance").section("loot")["boss_tier_hp_bonus"])
	_check(is_equal_approx(e30.max_hp, e10.max_hp * growth * bonus), "Eraser Spawn on Line 30 has the milestone HP bonus")
	e10.free()
	e30.free()

	print("Ranged Scribbles (simulated Line 8):")
	_gs.new_page()
	_gs.line = 8
	_hp_before = _gs.hp
	root.add_child(load("res://scenes/main.tscn").instantiate())


## Runs once the main scene (and its Battlefield) exists.
func _world_tests() -> void:
	print("World Scribbles:")
	var bf := root.get_node("Main/Battlefield")
	var enemy_script := load("res://scripts/figures/enemy.gd")
	var saved_line: int = _gs.line
	var seen := {}
	for at_line in [11, 25, 35]:
		_gs.line = at_line
		for i in 400:
			seen[str(at_line) + ":" + bf._pick_enemy_type()] = true
	_check(seen.has("11:ruler") and not seen.has("11:soggy") and not seen.has("11:noteshell"), "graph paper (Line 11) has Rulers, no napkin or sticky Scribbles")
	_check(seen.has("25:soggy") and seen.has("25:crumbs") and not seen.has("25:ruler"), "the napkin (Line 25) has its own Scribbles, no graph ones")
	_check(seen.has("35:folded") and not seen.has("35:half") and not seen.has("35:divider"), "sticky notes (Line 35) have Folded Notes; Remainders never spawn on their own")
	_gs.line = 12
	var div: Node2D = enemy_script.new()
	bf._place_enemy(div, "divider", bf.ring.position + Vector2(300, 0))
	div.take_hit(9999.0, Vector2.LEFT)
	var halves: Array = bf.enemies.filter(func(x): return x.type_id == "half")
	_check(halves.size() == 2, "Long Division splits into two Remainders")
	var shell: Node2D = enemy_script.new()
	bf._place_enemy(shell, "noteshell", bf.ring.position + Vector2(-300, 0))
	shell.take_hit(5.0, Vector2.RIGHT)
	shell.take_hit(5.0, Vector2.RIGHT)
	_check(is_equal_approx(shell.hp, shell.max_hp) and shell.armor_hits == 0, "a Note-Shell's first two hits only peel notes")
	shell.take_hit(5.0, Vector2.RIGHT)
	_check(shell.hp < shell.max_hp, "the third hit does damage")
	print("Elements:")
	_gs.line = 12
	var mk := func(id: String, at: Vector2) -> Node2D:
		var x: Node2D = enemy_script.new()
		bf._place_enemy(x, id, bf.ring.position + at)
		x.reveal = 1.0
		x.max_hp = 1000.0
		x.hp = 1000.0
		return x
	var burner: Node2D = mk.call("tanky", Vector2(300, -200))
	burner.take_hit(10.0, Vector2.LEFT, 0.0, "fire")
	var hp_after: float = burner.hp
	for i in 30:
		burner._tick_statuses(0.05)
	_check(burner.hp < hp_after, "fire keeps burning after the hit")
	var cold: Node2D = mk.call("tanky", Vector2(-300, -200))
	for i in 5:
		cold.take_hit(1.0, Vector2.LEFT, 0.0, "frost")
	_check(cold.frozen > 0.0 and cold.stuck > 0.0, "5 frost hits freeze a Scribble")
	var before_melt: float = cold.hp
	cold.take_hit(10.0, Vector2.LEFT, 0.0, "fire")
	_check(before_melt - cold.hp >= 20.0 and cold.frozen == 0.0, "fire on a frozen Scribble melts it for extra damage")
	var a1: Node2D = mk.call("tanky", Vector2(300, 250))
	var a2: Node2D = mk.call("tanky", Vector2(340, 250))
	a1.take_hit(10.0, Vector2.LEFT, 0.0, "spark")
	_check(a2.hp < a2.max_hp, "spark chains to a Scribble next to it")
	var p1: Node2D = mk.call("basic", Vector2(-300, 250))
	var p2: Node2D = mk.call("tanky", Vector2(-340, 250))
	p1.take_hit(1.0, Vector2.LEFT, 0.0, "ink")
	p1.take_hit(1.0, Vector2.LEFT, 0.0, "ink")
	p1.take_hit(5000.0, Vector2.LEFT, 0.0, "")
	_check(p2.poison > 0, "a poisoned Scribble splashes its poison when it dies")
	var g: Node2D = mk.call("tanky", Vector2(0, 300))
	g.take_hit(1.0, Vector2.LEFT, 0.0, "graphite")
	_check(g.damage_taken_mult() > 1.0, "graphite smudges make it take more damage")
	for x in bf.enemies.duplicate():
		x.die(false)
	_check(_gs.weapon_family(_gs.make_weapon("flamberge", "common")) == "blade" and _gs.weapon_element(_gs.make_weapon("flamberge", "common")) == "fire", "Crayon Flamberge is a fire blade")

	print("World bosses:")
	_check([10, 20, 30, 40, 50].map(func(l): return bf.boss_for_line(l)) == ["eraser", "compass", "spill", "pad", "pad"], "each world has its own boss (Lines 10/20/30/40+)")
	_gs.line = 20
	var compass: Node2D = enemy_script.new()
	bf._place_enemy(compass, "compass", bf.ring.position + Vector2(0, -300))
	var hp0: float = _gs.hp
	compass.aim_at = bf.ring.position + Vector2(400, 0)
	compass._compass_strike()
	_check(is_equal_approx(_gs.hp, hp0), "The Compass misses if the Doodle left the circle")
	compass.aim_at = bf.ring.position
	compass._compass_strike()
	_check(_gs.hp < hp0, "The Compass hurts inside the circle")
	_gs.hp = _gs.max_hp
	var pad: Node2D = enemy_script.new()
	bf._place_enemy(pad, "pad", bf.ring.position + Vector2(300, 300))
	pad.take_hit(1.0, Vector2.LEFT)
	pad.stuck = 10.0 # Frozen, so it only regrows notes.
	pad._process(5.0)
	_check(pad.armor_hits == 3, "Old Sticky grows a peeled note back")
	var shots_before: int = bf.get_node("Projectiles").get_child_count()
	var far: Node2D = enemy_script.new()
	bf._place_enemy(far, "eraser", bf.ring.position + Vector2(0, 600))
	far.reveal = 1.0
	far._attack_timer = 0.0
	far._process(0.05)
	_check(bf.get_node("Projectiles").get_child_count() > shots_before, "a boss attacks from across the page while still walking in")
	for n in bf.get_node("Projectiles").get_children():
		n.free()
	_gs.hp = _gs.max_hp
	var before: int = bf.enemies.size()
	var spill: Node2D = enemy_script.new()
	bf._place_enemy(spill, "spill", bf.ring.position + Vector2(-300, 300))
	bf.summon(spill, "crumbs")
	_check(bf.enemies.size() == before + 4, "The Big Spill shakes loose three Crumbs")
	for x in bf.enemies.duplicate():
		x.die(false)
	_gs.line = saved_line
	_hp_before = _gs.hp
