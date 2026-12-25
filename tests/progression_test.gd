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
	_check(_sb.short_value("damage", 1) == "+10%" and _sb.short_value("armor", 2) == "-8%"
		and _sb.short_value("damage", 0) == "0%" and _sb.short_value("start_shavings", 1) == "50",
		"Sketchbook cards show just the number: +10%, -8%, 0%, 50")
	var card: Button = load("res://scripts/ui/sketch_card.gd").new("damage")
	_check(card.numbers() == ["+10%", "+20%"] and card.tooltip_text.contains("weapon damage"), "a card shows now -> next, words in the tooltip")
	card.free()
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
	_check(_gs.weapons.size() == root.get_node("Balance").data["starting_loadout"].size() + 1, "starting weapons plus the head-start weapon")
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
	_check(_gs.line == 14 and _gs.weapons.size() == page_data["weapons"].size(), "Line and weapons come back")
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
func Balance_data_enemies(r: Node) -> Array:
	return r.get_node("Balance").data["enemies"].keys()


func Balance_data_worlds(r: Node) -> Array:
	return r.get_node("Balance").data.get("worlds", [])


func Balance_enemy(r: Node, id: String) -> Dictionary:
	return r.get_node("Balance").enemy(id)


func _spawn_queue_clear(bf) -> void:
	bf._spawn_queue.clear()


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

	print("Waves and new Scribbles:")
	for x in bf.enemies.duplicate():
		x.die(false)
	var blob: Node2D = mk.call("blob", Vector2(250, -250))
	blob.take_hit(99999.0, Vector2.LEFT)
	var mids: Array = bf.enemies.filter(func(x: Node2D) -> bool: return x.type_id == "blob_m")
	_check(mids.size() == 2, "a Big Blob splits into 2 Blobs")
	for m in mids:
		m.reveal = 1.0
		m.take_hit(99999.0, Vector2.LEFT)
	_check(bf.enemies.filter(func(x: Node2D) -> bool: return x.type_id == "blob_s").size() == 4, "and those split into 4 Bloblings")
	for x in bf.enemies.duplicate():
		x.die(false)
	var car: Node2D = mk.call("car", Vector2(-250, -250))
	car.take_hit(99999.0, Vector2.LEFT)
	_check(bf.enemies.size() == 1 and bf.enemies[0].type_id == "basic", "a wrecked Scribble Car lets its driver climb out")
	for x in bf.enemies.duplicate():
		x.die(false)
	var slime: Node2D = mk.call("ink_slime", Vector2(250, -250))
	slime.take_hit(99999.0, Vector2.LEFT)
	var drops: Array = bf.enemies.filter(func(x: Node2D) -> bool: return x.type_id == "ink_slime_s")
	_check(bf.enemies.size() == 2 and drops.size() == 2, "an Ink Slime splits into 2 Ink Drops")
	for d in drops:
		d.reveal = 1.0
		d.take_hit(99999.0, Vector2.LEFT)
	_check(bf.enemies.is_empty(), "and the Ink Drops don't split again")
	var seen_plane := {}
	for at_line in [8, 25, 45]:
		_gs.line = at_line
		for i in 600:
			seen_plane[str(at_line) + ":" + bf._pick_enemy_type()] = true
	_check(seen_plane.has("8:paper_plane") and seen_plane.has("45:paper_plane") and not seen_plane.has("25:paper_plane"), "Paper Planes fly in the notebook and on the desktop only")
	_check(seen_plane.has("25:ink_slime") and not seen_plane.has("8:ink_slime") and not seen_plane.has("45:ink_slime"), "Ink Slimes ooze only on the napkin")
	_gs.line = 14
	_gs.hp = _gs.max_hp
	var rider: Node2D = mk.call("rider", Vector2(240, 0))
	rider._charge_t = 0.0
	rider._process(1.0 / 60.0)
	_check(rider._charge_state == 1 and rider.telegraphing(), "a Scribble Rider rears up (red !) before it charges")
	var rider_hp0: float = _gs.hp
	var rider_hit_at := -1
	for i in 120:
		rider._process(1.0 / 60.0)
		if rider_hit_at < 0 and _gs.hp < rider_hp0:
			rider_hit_at = i
	_check(rider_hit_at > 30, "...then charges straight through the Doodle and hurts it, only after the warning")
	rider.take_hit(99999.0, Vector2.LEFT)
	_check(bf.enemies.size() == 1 and bf.enemies[0].type_id == "basic" and is_equal_approx(bf.enemies[0].reveal, 1.0), "beat the horse and the rider falls off and keeps walking")
	for x in bf.enemies.duplicate():
		x.die(false)
	_gs.line = 8
	_gs.hp = _gs.max_hp
	var pl: Node2D = mk.call("paper_plane", Vector2(230, -100))
	pl._plane_t = 0.0
	pl._process(1.0 / 60.0)
	_check(pl._plane_state == 1 and pl.telegraphing() and pl.aim_at == bf.ring.position, "a Paper Plane aims at the Doodle with a red ! first")
	var pl_hp0: float = _gs.hp
	for i in 52:
		pl._process(1.0 / 60.0)
	_check(pl._plane_state == 2 and is_equal_approx(_gs.hp, pl_hp0), "...then dives, no damage during the warning")
	for i in 60:
		pl._process(1.0 / 60.0)
	_check(_gs.hp < pl_hp0, "the dive hurts a Doodle that stays put")
	pl._plane_state = 0
	pl._plane_t = 0.0
	pl.position = bf.ring.position + Vector2(-230, 100)
	pl._process(1.0 / 60.0)
	bf.ring.position += Vector2(0, 200) # The Doodle steps off the dotted line.
	var pl_hp1: float = _gs.hp
	for i in 100:
		pl._process(1.0 / 60.0)
	_check(is_equal_approx(_gs.hp, pl_hp1), "dragging the Doodle off the line dodges the dive")
	bf.ring.position -= Vector2(0, 200)
	_gs.hp = _gs.max_hp
	for x in bf.enemies.duplicate():
		x.die(false)
	var paper: Node2D = mk.call("paper", Vector2(0, 300))
	var trap2 = bf.spawn_trap("mine", "mouse_trap", Vector2.ZERO, 30.0, "", {}, 30.0, 10.0, Color.WHITE, 0.5)
	trap2.position = paper.position
	trap2._process(0.05)
	_check(not trap2.is_queued_for_deletion() and is_equal_approx(paper.hp, paper.max_hp), "Flying Paper floats over a mouse trap")
	_check(paper.touches(paper.body_center(), 1.0) and paper.body_center().y < paper.position.y - paper.height * 0.6, "Flying Paper is hit up in the air, not at its shadow")
	trap2.free()
	for x in bf.enemies.duplicate():
		x.die(false)
	var plain: Node2D = mk.call("tanky", Vector2(200, 300))
	var hp_plain: float = plain.max_hp
	var boss_one: Node2D = mk.call("tanky", Vector2(-200, 300))
	boss_one.max_hp = hp_plain
	boss_one.hp = hp_plain
	boss_one.make_elite()
	_check(boss_one.elite and boss_one.max_hp >= hp_plain * 3.9 and boss_one.height > plain.height, "an Elite is bigger and about 4x as tough")
	for x in bf.enemies.duplicate():
		x.die(false)
	var keep_queue: Array[String] = bf._spawn_queue.duplicate()
	bf._spawn_queue.clear()
	for i in 10:
		bf._spawn_queue.append("basic")
	bf.wave_pattern = "ring"
	_check(bf._spawn_burst() == 10 and bf.enemies.size() == 10, "a ring wave arrives 10 at once")
	var angles := {}
	for x in bf.enemies:
		angles[int(round(rad_to_deg((x.position - bf.play_rect.get_center()).angle()) / 30.0))] = true
	_check(angles.size() >= 7, "spread all around the page")
	for x in bf.enemies.duplicate():
		x.die(false)
	for i in 6:
		bf._spawn_queue.append("basic")
	bf.wave_pattern = "swarm"
	bf._side_bag = [3] as Array[int]
	bf._spawn_burst()
	var xs: Array = bf.enemies.map(func(x: Node2D) -> float: return x.position.x)
	_check(xs.max() - xs.min() < 160.0 and xs.max() < bf.play_rect.position.x + 200.0, "a swarm comes bunched up from one side")
	for x in bf.enemies.duplicate():
		x.die(false)
	bf._spawn_queue = keep_queue
	# A New Edition started while the Doodle is being rubbed out brings it back whole.
	bf.player.erased = 0.7
	bf._on_page_started()
	_check(bf.player.erased == 0.0 and not bf.player.dying, "a New Edition mid-erase redraws the whole Doodle")
	bf._spawn_queue = keep_queue
	# Page events: forced, each does its twist; boss pages and early pages never roll one.
	var pe_script := load("res://scripts/world/page_events.gd")
	var no_event := true
	for i in 200:
		no_event = no_event and pe_script.roll(2) == ""
	_check(no_event, "pages 1-2 never get an event")
	var saw := {}
	for i in 400:
		saw[pe_script.roll(12)] = true
	_check(saw.size() >= 5, "a later page can roll every event, or none")
	var pe_line: int = _gs.line
	_gs.line = 13
	bf.forced_event = "windy"
	bf._start_line()
	_check(bf.page_event == "windy" and bf.events.wind.length() > 50.0, "a Windy Page blows")
	bf.forced_event = "double_elites"
	bf._start_line()
	_check(bf._spawn_queue.filter(func(x: String) -> bool: return x.begins_with("elite:")).size() == 2, "Double Elites brings two Elites")
	bf.forced_event = "coffee"
	bf._start_line()
	var puddle: Dictionary = bf.events._puddles[0]
	_check(bf.slow_at(puddle["pos"]) < 0.7 and bf.slow_at(Vector2(9999, 9999)) == 1.0, "a coffee puddle slows whoever is in it")
	bf.forced_event = "ink_rain"
	bf._start_line()
	_gs.hp = _gs.max_hp
	bf.events._land(bf.player.position)
	_check(_gs.hp < _gs.max_hp, "an ink blot hurts the Doodle it lands on")
	_gs.hp = _gs.max_hp
	var sh_before: int = _gs.shavings
	_gs.line = 13
	for x in bf.enemies.duplicate():
		x.die(false)
	bf._line_cleared()
	_check(bf.page_event == "" and bf.events.wind == Vector2.ZERO, "the event ends with the page")
	_check(_gs.shavings - sh_before >= int(_gs.line_reward(13) * 1.4 * _gs.shavings_mult * float(root.get_node("Balance").section("economy").get("shavings_scale", 1.0))), "an event page pays extra shavings")
	# Smudge bad-luck protection: even at 0% a Smudge comes after `miniboss_pity` empty pages.
	var sp_loot: Dictionary = root.get_node("Balance").section("loot")
	var sp_keep: float = sp_loot["miniboss_chance"]
	sp_loot["miniboss_chance"] = 0.0
	_gs.line = 6
	bf.pages_since_smudge = 9999
	bf._start_line()
	_check("smudge" in bf._spawn_queue, "an Edition's first Smudge page always has a Smudge")
	var sp_gap := 0
	for i in 12:
		bf._start_line()
		sp_gap += 1
		if "smudge" in bf._spawn_queue:
			break
	_check(sp_gap == int(sp_loot["miniboss_pity"]) + 1, "after %d pages without one, the next page has a Smudge" % int(sp_loot["miniboss_pity"]))
	sp_loot["miniboss_chance"] = sp_keep
	bf._spawn_queue.clear()
	_gs.line = 20
	var boss_event := false
	for i in 30:
		bf._start_line()
		boss_event = boss_event or bf.page_event != ""
	_check(not boss_event, "a boss page never has an event")
	# The path fork: offered once before Page 7, and each path changes that page.
	_gs.paths_upto = 0
	_check(not _gs.paths_due(6) and _gs.paths_due(7) and _gs.paths_due(17) and not _gs.paths_due(18), "the path fork comes before Page 7")
	_gs.offer_paths(17)
	_check(_gs.path == "treasure" and not _gs.paths_due(17), "headless runs take the first path, once")
	_gs.line = 17
	var plain_count := 0
	_gs.clear_path()
	for i in 5:
		bf._start_line()
		plain_count = maxi(plain_count, bf._spawn_queue.size())
	_gs.take_path("rest")
	_gs.hp = _gs.max_hp * 0.3
	bf._start_line()
	_check(bf._spawn_queue.size() < plain_count * 0.7 and is_equal_approx(_gs.hp, _gs.max_hp), "a Rest Page heals you and halves the Scribbles")
	_gs.take_path("challenge")
	bf._start_line()
	_check(bf.page_event != "" and bf._spawn_queue.any(func(x: String) -> bool: return x.begins_with("elite:")), "a Challenge Page has an event and an Elite")
	for x in bf.enemies.duplicate():
		x.die(false)
	var sh0: int = _gs.shavings
	bf._line_cleared()
	_check(_gs.path == "" and _gs.shavings - sh0 >= int(_gs.line_reward(17) * 2.4 * _gs.shavings_mult * float(root.get_node("Balance").section("economy").get("shavings_scale", 1.0))), "a Challenge Page pays x2.5 and the path ends with the page")
	_gs.line = 17
	_gs.take_path("treasure")
	var stick0: int = 0
	for k in _gs.stickers:
		stick0 += int(_gs.stickers[k])
	bf._start_line()
	for x in bf.enemies.duplicate():
		x.die(false)
	bf._line_cleared()
	var stick1: int = 0
	for k in _gs.stickers:
		stick1 += int(_gs.stickers[k])
	_check(stick1 == stick0 + 1, "a Treasure Page gives a sticker")
	var pd: Dictionary = _gs.to_dict()
	_gs.paths_upto = 0
	_gs.path = "rest"
	pd = _gs.to_dict()
	_gs.path = ""
	_gs.from_dict(pd)
	_check(_gs.path == "rest", "the chosen path is saved")
	_gs.clear_path()
	_gs.line = pe_line
	bf._on_page_started()
	bf._spawn_queue = keep_queue
	var cfgw: Dictionary = root.get_node("Balance").section("waves")
	_check(float(cfgw["count_mult"]) >= 2.0, "Lines bring at least twice as many Scribbles")

	print("Phase B weapons:")
	var ring_script := load("res://scripts/combat/weapon_ring.gd")
	var try_weapon := func(type_id: String, at: Vector2) -> Node2D:
		var t: Node2D = mk.call("tanky", at)
		var sl = ring_script.Slot.new()
		sl.weapon = _gs.make_weapon(type_id, "rare")
		var dir: Vector2 = at.normalized()
		var fired: bool = bf.ring._try_attack(sl, bf.ring.position + dir * bf.ring.radius, dir)
		_check(fired, "%s attacks a Scribble in reach" % type_id)
		return t
	for type_id in root.get_node("Balance").section("shop")["weapon_types"]:
		_check(root.get_node("Balance").data["weapons"].has(type_id), "%s is a real weapon" % type_id)
	# Bombs: lobbed at a crowd, they land, fizz, then blow up everything near.
	var bomb_t: Node2D = try_weapon.call("chalk_bomb", Vector2(0, 220))
	var bombs: Array = bf.get_node("Projectiles").get_children().filter(func(n: Node) -> bool: return n.has_method("_explode"))
	_check(bombs.size() == 1, "a bomb is thrown")
	var bomb: Node2D = bombs[0]
	_check(is_equal_approx(bomb_t.hp, 1000.0), "a bomb doesn't hurt anything while it flies")
	for k in 120:
		if is_instance_valid(bomb) and not bomb.is_queued_for_deletion():
			bomb._process(1.0 / 60.0)
	_check(bomb_t.hp < 1000.0 and bomb_t.shred > 0, "a Chalk Dust Bomb blows up and smudges")
	bomb_t.die(false)
	var gren_t: Node2D = try_weapon.call("ink_grenade", Vector2(-220, 0))
	var gren: Node2D = bf.get_node("Projectiles").get_children().filter(func(n: Node) -> bool: return n.has_method("_explode") and not n.is_queued_for_deletion())[0]
	var traps0: int = bf.get_node("Stains").get_children().filter(func(n: Node) -> bool: return str(n.get("kind")) == "puddle").size()
	for k in 120:
		if is_instance_valid(gren) and not gren.is_queued_for_deletion():
			gren._process(1.0 / 60.0)
	_check(bf.get_node("Stains").get_children().filter(func(n: Node) -> bool: return str(n.get("kind")) == "puddle").size() == traps0 + 1, "an Ink Grenade leaves a poison puddle")
	gren_t.die(false)
	var big_t: Node2D = mk.call("tanky", Vector2(0, 200))
	var big_sl = ring_script.Slot.new()
	big_sl.weapon = _gs.make_weapon("water_balloon", "rare")
	_check(bf.ring.fire_skill(big_sl, bf.ring.position, Vector2.DOWN), "The Big One fires at a crowd")
	big_t.die(false)
	for n in bf.get_node("Projectiles").get_children():
		n.free()
	# Guns: a magazine of quick shots, then a reload; Full Auto sprays all the way round.
	var gun_ts: Array = []
	for k in 8:
		gun_ts.append(mk.call("tanky", Vector2.from_angle(TAU * k / 8.0) * 260.0))
	var keep_eq: Array = _gs.equipped.duplicate()
	_gs.equipped.clear()
	_gs.equipped.append(_gs.make_weapon("staple_gun", "rare"))
	bf.ring._rebuild()
	var gun_sl = bf.ring.slots[0]
	gun_sl.cooldown = 0.0
	var fired: Array = []
	var fired_at: Array = []
	var frame := [0]
	var count_shot := func(n: Node) -> void:
		if n.get("kind") == "bullet":
			fired.append(n.velocity.angle())
			fired_at.append(frame[0])
	bf.get_node("Projectiles").child_entered_tree.connect(count_shot)
	for k in 400:
		frame[0] = k
		bf.ring._process(1.0 / 60.0)
	_check(fired.size() >= 11, "a Staple Gun keeps firing (%d shots)" % fired.size())
	var gap_ok: bool = fired.size() < 11 or int(fired_at[10]) - int(fired_at[9]) >= 60
	var quick_ok: bool = fired.size() >= 2 and int(fired_at[1]) - int(fired_at[0]) <= 15
	_check(quick_ok and gap_ok, "quick shots, then a reload after 10")
	fired.clear()
	_check(bf.ring.fire_skill(gun_sl, bf.ring.position, Vector2.RIGHT), "Full Auto starts")
	for k in 80:
		bf.ring._process(1.0 / 60.0)
	var fa_angles := {}
	for a in fired:
		fa_angles[int(round(a * 2.0))] = true
	_check(fired.size() >= 20 and fa_angles.size() >= 8, "Full Auto sprays shots all the way round")
	bf.get_node("Projectiles").child_entered_tree.disconnect(count_shot)
	for x in gun_ts:
		x.die(false)
	for n in bf.get_node("Projectiles").get_children():
		n.free()
	_gs.equipped.clear()
	_gs.equipped.append_array(keep_eq)
	bf.ring._rebuild()
	# Launchers: missiles chase and blow up, cannonballs roll through, fireworks throw sparks.
	var step_shots := func(frames: int) -> void:
		for k in frames:
			for n in bf.get_node("Projectiles").get_children():
				if is_instance_valid(n) and not n.is_queued_for_deletion() and n.has_method("_burst"):
					n._process(1.0 / 60.0)
	var rk_t: Node2D = try_weapon.call("bottle_rocket", Vector2(250, 60))
	step_shots.call(90)
	_check(rk_t.hp < 1000.0, "a Bottle Rocket chases a Scribble down and blows up")
	rk_t.die(false)
	var cb: Array = []
	for k in 3:
		cb.append(mk.call("tanky", Vector2(150 + k * 60, 0)))
	var cb_x: float = cb[2].position.x
	try_weapon.call("pirate_cannon", Vector2(500, 0)).die(false)
	step_shots.call(60)
	_check(cb[0].hp < 1000.0 and cb[1].hp < 1000.0 and cb[2].hp < 1000.0, "a cannonball rolls through a line of Scribbles")
	for x in cb:
		x.die(false)
	var fw_t: Node2D = try_weapon.call("firework_launcher", Vector2(0, -250))
	var sparks := [0]
	var count_spark := func(n: Node) -> void:
		if n.get("kind") == "quill":
			sparks[0] += 1
	bf.get_node("Projectiles").child_entered_tree.connect(count_spark)
	step_shots.call(90)
	bf.get_node("Projectiles").child_entered_tree.disconnect(count_spark)
	_check(sparks[0] == 6, "a Firework bursts into 6 sparks")
	fw_t.die(false)
	for n in bf.get_node("Projectiles").get_children():
		n.free()
	var bar_ts: Array = []
	for k in 5:
		bar_ts.append(mk.call("tanky", Vector2.from_angle(TAU * k / 5.0) * 220.0))
	var bar_sl = ring_script.Slot.new()
	bar_sl.weapon = _gs.make_weapon("bottle_rocket", "rare")
	_check(bf.ring.fire_skill(bar_sl, bf.ring.position, Vector2.RIGHT), "Barrage fires")
	var locks := {}
	var missiles := 0
	for n in bf.get_node("Projectiles").get_children():
		if n.get("kind") == "missile":
			missiles += 1
			locks[n.lock] = true
	_check(missiles == 8 and locks.size() == 5, "Barrage: 8 missiles spread over every Scribble near")
	for x in bar_ts:
		x.die(false)
	for n in bf.get_node("Projectiles").get_children():
		n.free()
	# Flamethrowers: a short cone that sets everything in it burning; Dragon's Breath goes all round.
	var fl_a: Node2D = mk.call("tanky", Vector2(230, 25))
	var fl_b: Node2D = mk.call("tanky", Vector2(230, 60))
	var fl_sl = ring_script.Slot.new()
	fl_sl.weapon = _gs.make_weapon("hot_sauce", "rare")
	var fl_dir := Vector2.RIGHT
	_check(bf.ring._try_attack(fl_sl, bf.ring.position + fl_dir * bf.ring.radius, fl_dir), "a Hot Sauce Sprayer sprays")
	_check(fl_a.burn_time > 0.0 and fl_b.burn_time > 0.0, "everything in the flame catches fire")
	var fr_sl = ring_script.Slot.new()
	fr_sl.weapon = _gs.make_weapon("frost_spray", "rare")
	for k in 6:
		bf.ring._try_attack(fr_sl, bf.ring.position + fl_dir * bf.ring.radius, fl_dir)
	_check(fl_a.frozen > 0.0 or fl_a.chill > 0, "a Frost Spray chills and freezes")
	fl_a.die(false)
	fl_b.die(false)
	var db_ts: Array = []
	for k in 6:
		db_ts.append(mk.call("tanky", Vector2.from_angle(TAU * k / 6.0) * 210.0))
	var keep_eq2: Array = _gs.equipped.duplicate()
	_gs.equipped.clear()
	_gs.equipped.append(_gs.make_weapon("dragon_kettle", "rare"))
	bf.ring._rebuild()
	var db_sl = bf.ring.slots[0]
	_check(bf.ring.fire_skill(db_sl, bf.ring.position, Vector2.RIGHT), "Dragon's Breath starts")
	var puddles0: int = bf.get_node("Stains").get_children().filter(func(n: Node) -> bool: return str(n.get("kind")) == "puddle").size()
	for k in 170:
		bf.ring._process(1.0 / 60.0)
	var all_hit := true
	for x in db_ts:
		all_hit = all_hit and x.hp < 1000.0
	_check(all_hit, "Dragon's Breath burns everything all the way round")
	var fire_ring: Array = bf.get_node("Stains").get_children().filter(func(n: Node) -> bool: return str(n.get("kind")) == "puddle")
	_check(fire_ring.size() - puddles0 == 8 and not fire_ring[-1].slows, "it leaves a ring of fire that doesn't slow")
	for x in db_ts:
		x.die(false)
	for n in fire_ring:
		n.free()
	_gs.equipped.clear()
	_gs.equipped.append_array(keep_eq2)
	bf.ring._rebuild()
	# Lightning: strikes a Scribble from the sky, then jumps on to more nearby.
	var lt: Array = []
	for k in 6:
		lt.append(mk.call("tanky", Vector2(200 + k * 60, 0)))
	var lt_sl = ring_script.Slot.new()
	lt_sl.weapon = _gs.make_weapon("static_balloon", "rare")
	_check(bf.ring._try_attack(lt_sl, bf.ring.position + Vector2.LEFT * bf.ring.radius, Vector2.LEFT), "lightning strikes even behind the weapon")
	var struck := lt.filter(func(x: Node2D) -> bool: return x.hp < 1000.0).size()
	_check(struck >= 3 and struck < 6, "a Static Balloon hits 1 and jumps on to a few more (%d)" % struck)
	for x in lt:
		x.hp = 1000.0
	var wh_sl = ring_script.Slot.new()
	wh_sl.weapon = _gs.make_weapon("cable_whip", "rare")
	bf.ring._try_attack(wh_sl, bf.ring.position + Vector2.RIGHT * bf.ring.radius, Vector2.RIGHT)
	_check(lt.filter(func(x: Node2D) -> bool: return x.hp < 1000.0).size() == 6, "a Charging Cable Whip runs through the whole line")
	var keep_eq3: Array = _gs.equipped.duplicate()
	_gs.equipped.clear()
	_gs.equipped.append(_gs.make_weapon("thunder_jar", "rare"))
	bf.ring._rebuild()
	var ts_sl = bf.ring.slots[0]
	var strikes := [0]
	var count_zap := func(n: Node) -> void:
		if n.get("kind") == 4: # InkEffect.Kind.ZAP
			strikes[0] += 1
	bf.get_node("Effects").child_entered_tree.connect(count_zap)
	_check(bf.ring.fire_skill(ts_sl, bf.ring.position, Vector2.RIGHT), "Thunderstorm starts")
	for k in 250:
		bf.ring._process(1.0 / 60.0)
	bf.get_node("Effects").child_entered_tree.disconnect(count_zap)
	_check(strikes[0] >= 12 and ts_sl.auto_left == 0.0, "Thunderstorm strikes 12 times in 4 seconds (%d bolts)" % strikes[0])
	for x in lt:
		x.die(false)
	_gs.equipped.clear()
	_gs.equipped.append_array(keep_eq3)
	bf.ring._rebuild()
	# Click weapons: instant hits at a point.
	var ck_near: Node2D = mk.call("tanky", Vector2(120, 0))
	var ck_mid: Node2D = mk.call("tanky", Vector2(-220, 40))
	var ck_far: Node2D = mk.call("tanky", Vector2(0, 330))
	var ck_sl = ring_script.Slot.new()
	ck_sl.weapon = _gs.make_weapon("cursor_clicker", "rare")
	ck_sl.weapon["traits"] = []
	_check(bf.ring._try_attack(ck_sl, bf.ring.position + Vector2.LEFT * bf.ring.radius, Vector2.LEFT), "a Cursor Clicker clicks whatever side the Scribble is on")
	_check(ck_near.hp < 1000.0 and is_equal_approx(ck_mid.hp, 1000.0) and is_equal_approx(ck_far.hp, 1000.0), "it clicks the nearest one only")
	var ck_leg = ring_script.Slot.new()
	ck_leg.weapon = _gs.make_weapon("cursor_clicker", "legendary")
	bf.ring._try_attack(ck_leg, bf.ring.position, Vector2.RIGHT)
	_check(ck_mid.hp < 1000.0 and ck_far.hp < 1000.0, "a Legendary one clicks 3 at a time")
	for x in [ck_near, ck_mid, ck_far]:
		x.die(false)
	var ds_in: Array = []
	for k in 4:
		ds_in.append(mk.call("tanky", Vector2(260 + (k % 2) * 50, -40 + (k / 2) * 60)))
	var ds_out: Node2D = mk.call("tanky", Vector2(-300, 0))
	var ds_sl = ring_script.Slot.new()
	ds_sl.weapon = _gs.make_weapon("drag_select", "rare")
	bf.ring._try_attack(ds_sl, bf.ring.position, Vector2.RIGHT)
	_check(ds_in.all(func(x: Node2D) -> bool: return x.hp < 1000.0) and is_equal_approx(ds_out.hp, 1000.0), "Drag Select boxes the whole crowd and nothing outside it")
	for x in ds_in + [ds_out]:
		x.die(false)
	var dk_small: Node2D = mk.call("tanky", Vector2(100, 0))
	var dk_big: Node2D = mk.call("tanky", Vector2(-150, 0))
	dk_big.hp = 1000.0
	dk_small.hp = 300.0
	var dl_sl = ring_script.Slot.new()
	dl_sl.weapon = _gs.make_weapon("delete_key", "rare")
	dl_sl.weapon["traits"] = []
	var dl_dmg: float = bf.ring._weapon_damage(dl_sl.weapon)
	dk_big.hp = dk_big.max_hp * 0.2 + dl_dmg * 0.5
	dk_small.hp = 10.0
	bf.ring._try_attack(dl_sl, bf.ring.position, Vector2.RIGHT)
	_check(dk_big.dying and is_equal_approx(dk_small.hp, 10.0), "the Delete Key goes for the toughest one and deletes it under 20% HP")
	for x in bf.enemies.duplicate():
		x.die(false)
	var sa: Array = []
	for k in 5:
		sa.append(mk.call("tanky", Vector2(-300 + k * 150, (k % 2) * 500 - 250)))
	var keep_eq4: Array = _gs.equipped.duplicate()
	_gs.equipped.clear()
	_gs.equipped.append(_gs.make_weapon("drag_select", "rare"))
	bf.ring._rebuild()
	_check(bf.ring.fire_skill(bf.ring.slots[0], bf.ring.position, Vector2.RIGHT) and sa.all(func(x: Node2D) -> bool: return x.hp < 1000.0), "Select All hits every Scribble on the page")
	for x in sa:
		x.die(false)
	_gs.equipped.clear()
	_gs.equipped.append_array(keep_eq4)
	bf.ring._rebuild()
	var keep_best: int = root.get_node("Sketchbook").best_line_ever
	var keep_l: int = _gs.line
	root.get_node("Sketchbook").best_line_ever = 5
	_gs.line = 5
	_check(not _gs.weapon_types().has("chalk_bomb") and _gs.weapon_types().has("sword"), "bombs don't drop before Book 3")
	root.get_node("Sketchbook").best_line_ever = 21
	_check(_gs.weapon_types().has("ink_grenade"), "bombs drop from Book 3")
	_check(not _gs.weapon_types().has("cursor_clicker"), "Click weapons don't drop before Book 5")
	root.get_node("Sketchbook").best_line_ever = 42
	_check(_gs.weapon_types().has("cursor_clicker") and _gs.weapon_types().has("delete_key"), "Click weapons drop from Book 5")
	root.get_node("Sketchbook").best_line_ever = keep_best
	_gs.line = keep_l
	# Beams hit everything along the line.
	var b1: Node2D = mk.call("tanky", Vector2(150, 0))
	var b2: Node2D = mk.call("tanky", Vector2(300, 0))
	var b3: Node2D = mk.call("tanky", Vector2(150, 200))
	bf.beam(bf.ring.position, Vector2.RIGHT, 400.0, 10.0, 20.0, "", {}, Color.RED)
	_check(b1.hp < 1000.0 and b2.hp < 1000.0 and is_equal_approx(b3.hp, 1000.0), "a beam hits every Scribble on its line and none beside it")
	for x in bf.enemies.duplicate():
		x.die(false)
	# Auras hit everything close, and the Eraser Shield rubs out shots.
	var near_one: Node2D = mk.call("tanky", Vector2(60, 40))
	var far_one: Node2D = mk.call("tanky", Vector2(400, 0))
	var bolt_script := load("res://scripts/combat/enemy_shot.gd")
	var bolt: Node2D = bolt_script.new()
	bolt.position = bf.ring.position + Vector2(-50, 0)
	bf.get_node("Projectiles").add_child(bolt)
	bf.pulse(bf.ring.position, 110.0, 10.0, "frost", {}, Color.BLUE, true)
	_check(near_one.hp < 1000.0 and near_one.chill > 0 and is_equal_approx(far_one.hp, 1000.0), "an Ice Pack aura chills what is close, not what is far")
	_check(bolt.is_queued_for_deletion(), "the Eraser Shield rubs out enemy shots")
	for x in bf.enemies.duplicate():
		x.die(false)
	# Traps: a mouse trap snaps once, glue slows.
	var mine = bf.spawn_trap("mine", "mouse_trap", bf.ring.position + Vector2(200, 0), 30.0, "", {}, 22.0, 10.0, Color.WHITE, 0.5)
	var victim: Node2D = mk.call("tanky", Vector2(200, 0) - Vector2(0, -40))
	victim.position = mine.position + Vector2(0, victim.height * 0.4)
	mine._process(0.05)
	_check(victim.hp < 1000.0 and mine.is_queued_for_deletion(), "a mouse trap snaps on the first Scribble to step on it")
	var glue = bf.spawn_trap("puddle", "glue_puddle", bf.ring.position + Vector2(-200, 0), 3.0, "ink", {}, 44.0, 10.0, Color.WHITE, 0.5)
	var gummed: Node2D = mk.call("tanky", Vector2(-200, 0))
	gummed.position = glue.position + Vector2(0, gummed.height * 0.4)
	glue._process(0.05)
	_check(gummed.chill > 0 and gummed.poison > 0, "glue slows and poisons what walks in it")
	glue.queue_free()
	for x in bf.enemies.duplicate():
		x.die(false)
	# Thrown weapons: bouncing, homing, coming back.
	var s1: Node2D = mk.call("tanky", Vector2(200, 0))
	var s2: Node2D = mk.call("tanky", Vector2(200, 120))
	var star = bf.spawn_projectile("thrown", bf.ring.position + Vector2(100, 0), Vector2(600, 0), 10.0, 400.0, 0.0, Color.WHITE, 0.5)
	star.weapon_type = "shuriken"
	star.bounces = 3
	for i in 60:
		if is_instance_valid(star) and not star.is_queued_for_deletion():
			star._process(1.0 / 60.0)
	_check(s1.hp < 1000.0 and s2.hp < 1000.0, "a shuriken bounces on to the next Scribble")
	for x in bf.enemies.duplicate():
		x.die(false)
	var boom = bf.spawn_projectile("thrown", bf.ring.position, Vector2(480, 0), 10.0, 200.0, 0.0, Color.WHITE, 0.5)
	boom.returns = true
	for i in 120:
		if is_instance_valid(boom) and not boom.is_queued_for_deletion():
			boom._process(1.0 / 60.0)
	_check(boom._returning and boom.is_queued_for_deletion(), "a protractor flies out and comes back to the Doodle")
	var homer: Node2D = mk.call("tanky", Vector2(150, 150))
	var plane = bf.spawn_projectile("thrown", bf.ring.position, Vector2(380, 0), 10.0, 520.0, 0.0, Color.WHITE, 0.5)
	plane.homing = 4.0
	for i in 90:
		if is_instance_valid(plane) and not plane.is_queued_for_deletion():
			plane._process(1.0 / 60.0)
	_check(homer.hp < 1000.0, "a paper plane turns to chase a Scribble")
	for x in bf.enemies.duplicate():
		x.die(false)
	# Every new weapon actually attacks from the ring.
	for type_id in ["ruler_blade", "paper_cutter", "rubber_band", "crayon_staff", "gel_pen", "paper_plane", "protractor", "shuriken",
			"laser_pointer", "magnifying_glass", "highlighter_beam", "ice_pack", "eraser_shield", "stapler_turret", "mouse_trap", "glue_puddle"]:
		var reach: float = _gs.weapon_range(_gs.make_weapon(type_id, "rare"))
		try_weapon.call(type_id, Vector2(0, -1) * minf(bf.ring.radius + reach * 0.5, reach * 0.8) if root.get_node("Balance").weapon_family(type_id) != "aura" else Vector2(0, -reach * 0.5))
		for x in bf.enemies.duplicate():
			x.die(false)
	# Paper Cutter finishes off a nearly dead Scribble.
	var weak: Node2D = mk.call("tanky", Vector2(0, -90))
	weak.hp = 120.0
	var sl2 = ring_script.Slot.new()
	sl2.weapon = _gs.make_weapon("paper_cutter", "common")
	bf.ring._try_attack(sl2, bf.ring.position + Vector2(0, -1) * bf.ring.radius, Vector2(0, -1))
	_check(weak.dying or weak.hp <= 0.0, "the Paper Cutter chops off a Scribble under 15% HP")
	for x in bf.enemies.duplicate():
		x.die(false)
	for n in bf.get_node("Projectiles").get_children() + bf.get_node("Stains").get_children():
		if n.has_method("_nearest_unhit") or "weapon_type" in n:
			n.free()

	print("Joystick:")
	var js: Node2D = bf.joystick
	var js_p0: Vector2 = bf.player.position
	js.press(js_p0 + Vector2(0, 200))
	js.drag(js_p0 + Vector2(5, 200))
	bf._move_doodle(0.5)
	_check(bf.player.position.distance_to(js_p0) < 0.01, "a tiny wobble of the finger doesn't move the Doodle")
	js.drag(js_p0 + Vector2(60, 200))
	bf._move_doodle(0.5)
	_check(bf.player.position.x > js_p0.x + 40.0 and absf(bf.player.position.y - js_p0.y) < 1.0, "slide right and the Doodle walks right")
	var js_half: float = bf.player.position.x - js_p0.x
	js.drag(js_p0 + Vector2(1000, 200))
	_check(js.knob.length() <= 70.01 and js.origin.x > js_p0.x + 500.0, "slide past the rim and the stick follows the finger")
	var js_p1: Vector2 = bf.player.position
	bf._move_doodle(0.5)
	_check(bf.player.position.x - js_p1.x > js_half, "push all the way and it walks faster")
	js.release()
	var js_p2: Vector2 = bf.player.position
	bf._move_doodle(0.5)
	_check(bf.player.position.distance_to(js_p2) < 0.01, "let go and the Doodle stops")
	bf.recenter()

	print("Stalled page safety:")
	for x in bf.enemies.duplicate():
		bf.enemies.erase(x)
		x.free()
	var st_e: Node2D = enemy_script.new()
	bf._place_enemy(st_e, "archer", bf.ring.position + Vector2(0, -500))
	st_e.reveal = 1.0
	bf._stall_count = -1
	bf._watch_stall(0.1)
	bf._watch_stall(30.0)
	_check(st_e.keep_range > 0.0, "a slow page is left alone for a while")
	bf._watch_stall(11.0)
	_check(st_e.keep_range == 0.0, "after 40 s with no Scribble gone, the stragglers charge in")
	bf._watch_stall(36.0)
	_check(bf.enemies.is_empty(), "after 75 s the page clears itself, so it can never get stuck")

	print("Soggy Scribble:")
	var sg: Node2D = enemy_script.new()
	bf._place_enemy(sg, "soggy", bf.ring.position + Vector2(0, -600))
	sg.reveal = 1.0
	sg.take_hit(sg.max_hp * 0.5, Vector2.UP, 0.0, "", {"crit": -1.0})
	var sg_hp: float = sg.hp
	sg._process(1.0)
	_check(sg.hp == sg_hp, "a Soggy Scribble doesn't heal while it keeps getting hit")
	sg._process(1.5)
	sg._process(1.0)
	_check(sg.hp > sg_hp, "it soaks itself back up once left alone for 2 s")
	bf.enemies.erase(sg)
	sg.free()

	print("Loot pacing:")
	var lp_bal: Node = root.get_node("Balance")
	_check(float(lp_bal.section("loot")["miniboss_chance_late"]) < float(lp_bal.section("loot")["miniboss_chance"]) and int(lp_bal.section("loot")["miniboss_late_line"]) == 11, "Smudges thin out after the first boss (Line 11 on)")
	_check(String(lp_bal.enemy("spill").get("showcase", "")) == "epic" and String(lp_bal.enemy("pad").get("showcase", "")) == "legendary", "the Line 30 boss's first win gives an Epic; Legendaries start at Line 40")

	print("World bosses:")
	_check([10, 20, 30, 40, 50, 60, 70].map(func(l): return bf.boss_for_line(l)) == ["eraser", "compass", "spill", "pad", "frozen_window", "group_chat", "high_score"], "each world has its own boss (Lines 10 to 70)")
	_check(bf.boss_for_line(80) == "broken_sign", "Neon City's boss is The Broken Sign (Line 80)")
	# The Retro Desktop (Book 5).
	_check(String(_gs.world(41).get("id", "")) == "desktop" and String(_gs.world(40).get("id", "")) == "sticky", "Book 5 is the Retro Desktop")
	var dk_theme: Script = load("res://scripts/world/book_theme.gd")
	_check(dk_theme.DRAWERS.has("desktop") and String(dk_theme.of_line(45).get("paper", {}).get("drawer", "")) == "desktop", "the desktop has its own wallpaper")
	_gs.line = 45
	var dk_seen := {}
	for i in 400:
		dk_seen[bf._pick_enemy_type()] = true
	_check(dk_seen.has("popup") and dk_seen.has("bug") and dk_seen.has("spinner") and not dk_seen.has("noteshell"), "desktop Scribbles show up on the desktop, sticky ones don't")
	var dk_pop: Node2D = enemy_script.new()
	bf._place_enemy(dk_pop, "popup", bf.ring.position + Vector2(0, -400))
	dk_pop.reveal = 1.0
	var dk_shots0: int = bf.get_node("Projectiles").get_child_count()
	bf.enemy_attacks(dk_pop)
	var dk_kids: Array = bf.get_node("Projectiles").get_children()
	_check(dk_kids.size() > dk_shots0 and str(dk_kids[-1].get("kind")) == "error", "a Pop-up Window throws error messages")
	_check(dk_pop.blink_interval > 0.0 and dk_pop.flier, "a Pop-up Window pops up closer and floats")
	var dk_spin: Node2D = enemy_script.new()
	bf._place_enemy(dk_spin, "spinner", bf.ring.position + Vector2(300, 300))
	dk_spin.reveal = 1.0
	var dk_n: int = bf.enemies.size()
	dk_spin._summon_timer = 0.0
	dk_spin._process(0.016)
	_check(bf.enemies.size() == dk_n + 4, "a Loading Spinner finishes loading: out come Bugs")
	var dk_win: Node2D = enemy_script.new()
	bf._place_enemy(dk_win, "frozen_window", bf.ring.position + Vector2(0, -350))
	dk_win.reveal = 1.0
	dk_win.take_hit(dk_win.max_hp * 0.36, Vector2.UP, 0.0, "", {"crit": -1.0})
	_check(dk_win.phase == 1 and dk_win.armor_hits == 2 and dk_win.armor_regen > 0.0, "The Frozen Window stops responding: frozen panes")
	dk_win.armor_hits = 0
	dk_win.take_hit(dk_win.max_hp * 0.34, Vector2.UP, 0.0, "", {"crit": -1.0})
	_check(dk_win.phase == 2 and dk_win.shot_count == 4 and dk_win.blink_interval > 0.0, "then it crashes: four errors at once, and it jumps around")
	for x in bf.enemies.duplicate():
		x.die(false)
	for n in bf.get_node("Projectiles").get_children():
		n.free()
	var dk_pen: Node2D = load("res://scripts/world/redraw_pen.gd").new()
	var dk_er: Node2D = load("res://scripts/world/eraser_tool.gd").new()
	_check("digital" in dk_pen and "digital" in dk_er and String(_gs.world(45).get("tools", "")) == "digital", "the desktop swaps the pen for a cursor and the eraser for Select + Delete")
	dk_pen.free()
	dk_er.free()
	# The Phone Screen (Book 6).
	_check(String(_gs.world(51).get("id", "")) == "phone" and String(_gs.world(50).get("id", "")) == "desktop", "Book 6 is the Phone Screen")
	_check(dk_theme.DRAWERS.has("phone") and String(dk_theme.of_line(55).get("paper", {}).get("drawer", "")) == "phone", "the phone has its own wallpaper")
	_gs.line = 55
	var ph_seen := {}
	for i in 400:
		ph_seen[bf._pick_enemy_type()] = true
	_check(ph_seen.has("notification") and ph_seen.has("typing") and ph_seen.has("battery_low") and not ph_seen.has("popup") and not ph_seen.has("badge"), "phone Scribbles show up on the phone (Badges only from Notifications)")
	bf._spawn_enemy("notification")
	var ph_note: Node2D = bf.enemies[-1]
	_check(ph_note.type_id == "notification" and ph_note.position.y < bf.ring.position.y - 100.0, "a Notification drops in from the top")
	var ph_n: int = bf.enemies.size()
	ph_note.reveal = 1.0
	ph_note.take_hit(9999.0, Vector2.UP, 0.0, "", {"crit": -1.0})
	var ph_badges: Array = bf.enemies.filter(func(x): return x.type_id == "badge")
	_check(ph_badges.size() == 3 and bf.enemies.size() == ph_n - 1 + 3, "a popped Notification bursts into three Badges")
	var ph_type: Node2D = enemy_script.new()
	bf._place_enemy(ph_type, "typing", bf.ring.position + Vector2(0, -260))
	ph_type.reveal = 1.0
	ph_type.aim_at = bf.ring.position + Vector2(200, 0)
	var ph_shots0: int = bf.get_node("Projectiles").get_child_count()
	bf.enemy_attacks(ph_type)
	var ph_kids: Array = bf.get_node("Projectiles").get_children()
	var ph_shot = ph_kids[-1]
	_check(ph_kids.size() > ph_shots0 and str(ph_shot.get("kind")) == "bubble" and ph_shot.velocity.x > 1.0, "a Typing Bubble sends its message where you were when it started typing")
	_check(is_equal_approx(bf.weapon_drain(), 1.0), "no Low Battery: weapons at full speed")
	var ph_bat: Node2D = enemy_script.new()
	bf._place_enemy(ph_bat, "battery_low", bf.ring.position + Vector2(120, 0))
	ph_bat.reveal = 1.0
	_check(is_equal_approx(bf.weapon_drain(), 0.5), "a Low Battery nearby halves the weapons' speed")
	ph_bat.position = bf.ring.position + Vector2(500, 0)
	_check(is_equal_approx(bf.weapon_drain(), 1.0), "step out of its circle and they're back to full speed")
	var ph_chat: Node2D = enemy_script.new()
	bf._place_enemy(ph_chat, "group_chat", bf.ring.position + Vector2(0, -350))
	ph_chat.reveal = 1.0
	var ph_hp0: float = ph_chat.hp
	ph_chat.take_hit(10.0, Vector2.UP, 0.0, "", {"crit": -1.0})
	_check(ph_chat.armor_hits == 2 and is_equal_approx(ph_chat.hp, ph_hp0), "a hit on The Group Chat pops a reply bubble, not the chat")
	ph_chat.armor_hits = 0
	ph_chat.take_hit(ph_chat.max_hp * 0.36, Vector2.UP, 0.0, "", {"crit": -1.0})
	_check(ph_chat.phase == 1 and ph_chat.shot_count == 3, "then it starts typing a lot: three messages at once")
	ph_chat.take_hit(ph_chat.max_hp * 0.34, Vector2.UP, 0.0, "", {"crit": -1.0})
	_check(ph_chat.phase == 2 and ph_chat.shot_count == 5 and ph_chat.max_armor == 4, "and finally ALL CAPS: five at once and a taller stack")
	for x in bf.enemies.duplicate():
		x.die(false)
	for n in bf.get_node("Projectiles").get_children():
		n.free()
	var ph_pen: Node2D = load("res://scripts/world/redraw_pen.gd").new()
	var ph_er: Node2D = load("res://scripts/world/eraser_tool.gd").new()
	_check("touch" in ph_pen and "touch" in ph_er and String(_gs.world(55).get("tools", "")) == "touch", "the phone swaps the pen and eraser for a fingertip and a swipe")
	ph_pen.free()
	ph_er.free()
	# The Arcade (Book 7).
	_check(String(_gs.world(61).get("id", "")) == "arcade" and String(_gs.world(60).get("id", "")) == "phone", "Book 7 is the Arcade")
	var ar_theme: Dictionary = dk_theme.of_line(65)
	_check(String(ar_theme.get("paper", {}).get("drawer", "")) == "arcade" and dk_theme.DRAWERS.has("arcade") and ar_theme.has("ink"), "the Arcade has a dark screen and light ink for the Doodle")
	_gs.line = 65
	var ar_seen := {}
	for i in 400:
		ar_seen[bf._pick_enemy_type()] = true
	_check(ar_seen.has("invader") and ar_seen.has("pixel_slime") and ar_seen.has("bouncer") and not ar_seen.has("notification") and not ar_seen.has("pixel_slime_m"), "Arcade Scribbles show up in the Arcade")
	var ar_n0: int = bf.enemies.size()
	bf._spawn_enemy("invader")
	var ar_row: Array = bf.enemies.slice(ar_n0)
	_check(ar_row.size() == 5 and ar_row.all(func(x): return x.type_id == "invader" and is_equal_approx(x._step_timer, ar_row[0]._step_timer)), "Block Invaders come in a row of five, hopping in step")
	var ar_inv: Node2D = ar_row[0]
	ar_inv.reveal = 1.0
	ar_inv._step_timer = 0.3
	var ar_p0: Vector2 = ar_inv.position
	ar_inv._process(0.1)
	var ar_still: bool = ar_inv.position.distance_to(ar_p0) < 0.01
	ar_inv._process(0.25)
	_check(ar_still and ar_inv.position.distance_to(ar_p0) > 15.0, "a Block Invader stays put between hops, then jumps a whole square")
	for x in bf.enemies.duplicate():
		x.die(false)
	var ar_slime: Node2D = enemy_script.new()
	bf._place_enemy(ar_slime, "pixel_slime", bf.ring.position + Vector2(0, -300))
	ar_slime.reveal = 1.0
	ar_slime.take_hit(9999.0, Vector2.UP, 0.0, "", {"crit": -1.0})
	_check(bf.enemies.filter(func(x): return x.type_id == "pixel_slime_m").size() == 2, "a Pixel Slime splits into two Slime Blocks")
	for x in bf.enemies.duplicate():
		x.die(false)
	var ar_b: Node2D = enemy_script.new()
	bf._place_enemy(ar_b, "bouncer", Vector2(bf.play_rect.end.x - 10.0, bf.ring.position.y - 300.0))
	ar_b.reveal = 1.0
	ar_b._bounce_vel = Vector2(200, 0)
	ar_b._process(0.016)
	_check(ar_b._bounce_vel.x < 0.0, "a Bouncer bounces off the edge of the screen")
	var ar_hp0: float = _gs.hp
	ar_b.position = bf.ring.position + Vector2(0, ar_b.height * 0.6)
	ar_b._attack_timer = 0.0
	ar_b._process(0.016)
	_check(_gs.hp < ar_hp0 and ar_b._bounce_vel.length() > 1.0, "a Bouncer that flies into the Doodle hurts it, then bounces off")
	_gs.set_hp(_gs.max_hp)
	ar_b.die(false)
	var ar_hs: Node2D = enemy_script.new()
	bf._place_enemy(ar_hs, "high_score", bf.ring.position + Vector2(0, -350))
	ar_hs.reveal = 1.0
	var ar_hs0: float = ar_hs.hp
	ar_hs.take_hit(10.0, Vector2.UP, 0.0, "", {"crit": -1.0})
	_check(ar_hs.armor_hits == 3 and is_equal_approx(ar_hs.hp, ar_hs0), "a hit on The High Score knocks a digit off, not its HP")
	ar_hs.armor_hits = 0
	ar_hs.take_hit(ar_hs.max_hp * 0.36, Vector2.UP, 0.0, "", {"crit": -1.0})
	_check(ar_hs.phase == 1 and ar_hs.armor_hits == 6, "NEW HIGH SCORE: it comes back with six digits")
	var ar_n1: int = bf.enemies.size()
	ar_hs._summon_timer = 0.0
	ar_hs._process(0.016)
	_check(bf.enemies.size() == ar_n1 + 5, "The High Score calls in a whole row of Block Invaders")
	for x in bf.enemies.duplicate():
		x.die(false)
	for n in bf.get_node("Projectiles").get_children():
		n.free()
	var ar_pen: Node2D = load("res://scripts/world/redraw_pen.gd").new()
	var ar_er: Node2D = load("res://scripts/world/eraser_tool.gd").new()
	_check("pixel" in ar_pen and "pixel" in ar_er and String(_gs.world(65).get("tools", "")) == "pixel", "the Arcade swaps the pen and eraser for pixel ones")
	ar_pen.free()
	ar_er.free()
	# Neon City (Book 8).
	_check(String(_gs.world(71).get("id", "")) == "neon" and String(_gs.world(70).get("id", "")) == "arcade", "Book 8 is Neon City")
	var ne_theme: Dictionary = dk_theme.of_line(75)
	_check(String(ne_theme.get("paper", {}).get("drawer", "")) == "neon" and dk_theme.DRAWERS.has("neon") and ne_theme.has("ink"), "Neon City has its own night skyline and light ink")
	_gs.line = 75
	var ne_seen := {}
	for i in 400:
		ne_seen[bf._pick_enemy_type()] = true
	_check(ne_seen.has("flicker") and ne_seen.has("sign_snake") and ne_seen.has("moth") and not ne_seen.has("neon_letter") and not ne_seen.has("invader"), "Neon Scribbles show up in Neon City")
	var ne_f: Node2D = enemy_script.new()
	bf._place_enemy(ne_f, "flicker", bf.ring.position + Vector2(0, -300))
	ne_f.reveal = 1.0
	ne_f._flicker_t = 0.0
	ne_f._process(0.016)
	var ne_lit: bool = ne_f.is_targetable()
	ne_f._flicker_t = ne_f.flicker_on + 0.1
	ne_f._process(0.016)
	var ne_hp0: float = ne_f.hp
	ne_f.take_hit(5.0, Vector2.UP, 0.0, "", {"crit": -1.0})
	_check(ne_lit and ne_f.phased and not ne_f.is_targetable() and is_equal_approx(ne_f.hp, ne_hp0), "a Flicker can be hit while lit, but not while it's dark")
	ne_f.die(false)
	var ne_m: Node2D = enemy_script.new()
	var ne_b: Node2D = enemy_script.new()
	bf._place_enemy(ne_m, "moth", bf.ring.position + Vector2(120, 0))
	bf._place_enemy(ne_b, "basic", bf.ring.position + Vector2(260, 0))
	ne_m.reveal = 1.0
	ne_b.reveal = 1.0
	ne_m.hp = ne_m.max_hp * 0.5
	var ne_m0: float = ne_m.hp
	var ne_b0: float = ne_b.hp
	bf.beam(bf.ring.position, Vector2.RIGHT, 400.0, 20.0, 5.0, "", {"crit": -1.0}, Color.WHITE)
	_check(ne_m.hp > ne_m0 and is_equal_approx(ne_b.hp, ne_b0), "a Neon Moth eats a beam: it heals and shields what's behind it")
	for x in bf.enemies.duplicate():
		x.die(false)
	var ne_s: Node2D = enemy_script.new()
	bf._place_enemy(ne_s, "sign_snake", bf.ring.position + Vector2(0, -300))
	ne_s.reveal = 1.0
	for i in 30:
		ne_s._process(0.05)
	_check(ne_s.word == "OPEN" and ne_s._trail.size() > 5, "a Sign Snake winds along, its word trailing behind")
	ne_s.die(false)
	var ne_sign: Node2D = enemy_script.new()
	bf._place_enemy(ne_sign, "broken_sign", bf.ring.position + Vector2(0, -350))
	ne_sign.reveal = 1.0
	ne_sign.take_hit(ne_sign.max_hp * 0.36, Vector2.UP, 0.0, "", {"crit": -1.0})
	var ne_letters: Array = bf.enemies.filter(func(x): return x.type_id == "neon_letter")
	_check(ne_sign.word == "DIN" and ne_letters.size() == 2 and ne_letters.map(func(x): return x.letter) == ["R", "E"], "The Broken Sign drops its last two letters, which fight as Fallen Letters")
	ne_sign.take_hit(ne_sign.max_hp * 0.34, Vector2.UP, 0.0, "", {"crit": -1.0})
	_check(ne_sign.word == "D" and ne_sign.shot_count == 5, "then it falls apart: two more letters, five sparks at once")
	for x in bf.enemies.duplicate():
		x.die(false)
	for n in bf.get_node("Projectiles").get_children():
		n.free()
	# The Star Chart (Book 9).
	_check(String(_gs.world(81).get("id", "")) == "starchart" and String(_gs.world(80).get("id", "")) == "neon", "Book 9 is the Star Chart")
	_check(bf.boss_for_line(90) == "black_hole", "the Star Chart's boss is The Black Hole (Line 90)")
	var sc_theme: Dictionary = dk_theme.of_line(85)
	_check(String(sc_theme.get("paper", {}).get("drawer", "")) == "starchart" and dk_theme.DRAWERS.has("starchart"), "the Star Chart has its own navy paper")
	_gs.line = 85
	var sc_seen := {}
	for i in 400:
		sc_seen[bf._pick_enemy_type()] = true
	_check(sc_seen.has("constellation") and sc_seen.has("comet") and sc_seen.has("satellite") and not sc_seen.has("star_bit") and not sc_seen.has("flicker"), "Star Chart Scribbles show up on the Star Chart")
	var sc_c: Node2D = enemy_script.new()
	bf._place_enemy(sc_c, "constellation", bf.ring.position + Vector2(0, -300))
	sc_c.reveal = 1.0
	sc_c.take_hit(sc_c.max_hp * 2.0, Vector2.UP, 0.0, "", {"crit": -1.0})
	_check(bf.enemies.filter(func(x): return x.type_id == "star_bit").size() == 3, "a broken Constellation falls apart into 3 Loose Stars")
	for x in bf.enemies.duplicate():
		x.die(false)
	var sc_k: Node2D = enemy_script.new()
	bf._place_enemy(sc_k, "comet", bf.ring.position + Vector2(-500, 0))
	sc_k.reveal = 1.0
	for i in 10:
		sc_k._process(0.05)
	var sc_dir: Vector2 = sc_k._bounce_vel.normalized()
	_check(sc_dir.dot(Vector2.RIGHT) > 0.9 and sc_k._trail.size() > 5, "a Comet streaks straight at the Doodle, leaving a tail")
	sc_k.position = bf.play_rect.end + Vector2(300, 0)
	sc_k._process(0.05)
	_check(bf.play_rect.grow(141.0).has_point(sc_k.position) and sc_k._bounce_vel.normalized().dot((bf.ring.position - sc_k.body_center()).normalized()) > 0.9, "once past the edge it swings round for another pass")
	sc_k.die(false)
	var sc_s: Node2D = enemy_script.new()
	bf._place_enemy(sc_s, "satellite", bf.ring.position + Vector2(0, -200))
	sc_s.reveal = 1.0
	var sc_a0: float = (sc_s.body_center() - bf.ring.position).angle()
	for i in 20:
		sc_s._process(0.05)
	var sc_a1: float = (sc_s.body_center() - bf.ring.position).angle()
	_check(absf(angle_difference(sc_a0, sc_a1)) > 0.1 and sc_s.body_center().distance_to(bf.ring.position) < 300.0, "a Satellite circles round the Doodle at its range")
	sc_s.die(false)
	var sc_h: Node2D = enemy_script.new()
	bf._place_enemy(sc_h, "black_hole", bf.ring.position + Vector2(0, -400))
	sc_h.reveal = 1.0
	var sc_p0: Vector2 = bf.player.position
	bf._move_doodle(0.5)
	_check(bf.hole == sc_h and bf.player.position.y < sc_p0.y - 5.0, "The Black Hole drags the Doodle toward it")
	var sc_shot = bf.spawn_projectile("bow", bf.ring.position + Vector2(-150, -300), Vector2(0, -500), 1.0, 900.0, 0.0, Color.WHITE, 0.5)
	for i in 6:
		sc_shot._process(0.05)
	_check(sc_shot.velocity.x > 20.0, "and bends the Doodle's shots in toward its middle")
	sc_shot.free()
	var sc_pull0: float = sc_h.pull
	sc_h.take_hit(sc_h.max_hp * 0.36, Vector2.UP, 0.0, "", {"crit": -1.0})
	_check(sc_h.pull > sc_pull0 and sc_h.shot_count == 3, "when it grows, it pulls harder")
	for x in bf.enemies.duplicate():
		x.die(false)
	bf._move_doodle(0.016)
	bf.player.position = sc_p0
	_check(bf.hole == null, "no pull once it's gone")
	bf._start_line()
	_check(is_equal_approx(bf.drift, 0.2), "shots drift a little on the Star Chart (low gravity)")
	_spawn_queue_clear(bf)
	_check(root.get_node("Balance").weapon("black_hole_bomb").get("pull", 0) > 0 and "comet_launcher" in _gs.weapon_types() and String(root.get_node("Balance").weapon("orbital_laser")["family"]) == "beam", "space weapons: Comet Launcher, Black Hole Bomb, Orbital Laser")
	var sc_bomb = bf.spawn_bomb("black_hole_bomb", bf.ring.position, bf.ring.position + Vector2(0, -250), 1.0, 85.0, "", {}, Color.WHITE, 0.5, 1.0)
	sc_bomb.pull = 150.0
	var sc_v: Node2D = enemy_script.new()
	bf._place_enemy(sc_v, "basic", bf.ring.position + Vector2(120, -250))
	sc_v.reveal = 1.0
	var sc_vd0: float = sc_v.body_center().distance_to(sc_bomb.to)
	sc_bomb._t = sc_bomb.flight + 0.01
	for i in 5:
		sc_bomb._process(0.05)
	_check(sc_v.body_center().distance_to(sc_bomb.to) < sc_vd0 - 10.0, "a Black Hole Bomb drags Scribbles in before it pops")
	sc_bomb.free()
	for x in bf.enemies.duplicate():
		x.die(false)
	for n in bf.get_node("Projectiles").get_children():
		n.free()
	# The Chalkboard (Book 10).
	_check(String(_gs.world(91).get("id", "")) == "chalkboard" and String(_gs.world(90).get("id", "")) == "starchart", "Book 10 is the Chalkboard")
	_check(bf.boss_for_line(100) == "final_exam" and String(_gs.world(95).get("tools", "")) == "chalk", "its boss is The Final Exam (Line 100), and the tools turn to chalk")
	var cb_pen = load("res://scripts/world/redraw_pen.gd").new()
	var cb_er = load("res://scripts/world/eraser_tool.gd").new()
	_check("chalk" in cb_pen and "chalk" in cb_er, "a chalk stick and a board duster")
	cb_pen.free()
	cb_er.free()
	_gs.line = 95
	var cb_seen := {}
	for i in 400:
		cb_seen[bf._pick_enemy_type()] = true
	_check(cb_seen.has("times_table") and cb_seen.has("pop_quiz") and cb_seen.has("chalk_dust") and not cb_seen.has("exam_question") and not cb_seen.has("comet"), "Chalkboard Scribbles show up on the Chalkboard")
	var cb_t: Node2D = enemy_script.new()
	bf._place_enemy(cb_t, "times_table", bf.ring.position + Vector2(0, 30))
	cb_t.reveal = 1.0
	cb_t._attack_timer = 0.0
	var cb_hp0: float = _gs.hp
	_gs.max_hp = 1e9
	_gs.hp = 1e9
	cb_hp0 = _gs.hp
	cb_t._process(0.016)
	var cb_hp1: float = _gs.hp
	for i in 20:
		cb_t._process(0.016)
	_check(cb_hp1 < cb_hp0 and _gs.hp < cb_hp1, "a Times Table's hit lands twice")
	cb_t.die(false)
	var cb_q: Node2D = enemy_script.new()
	var cb_o: Node2D = enemy_script.new()
	bf._place_enemy(cb_q, "pop_quiz", bf.ring.position + Vector2(-300, -300))
	bf._place_enemy(cb_o, "basic", bf.ring.position + Vector2(300, -300))
	cb_q.reveal = 1.0
	cb_o.reveal = 1.0
	var cb_qp: Vector2 = cb_q.position
	var cb_op: Vector2 = cb_o.position
	bf.quiz_swap(cb_q)
	_check(cb_q.position == cb_op and cb_o.position == cb_qp, "a Pop Quiz swaps places with another Scribble")
	for x in bf.enemies.duplicate():
		x.die(false)
	var cb_d: Node2D = enemy_script.new()
	var cb_in: Node2D = enemy_script.new()
	bf._place_enemy(cb_d, "chalk_dust", bf.ring.position + Vector2(0, -300))
	bf._place_enemy(cb_in, "basic", bf.ring.position + Vector2(0, -300))
	cb_d.reveal = 1.0
	cb_in.reveal = 1.0
	cb_in.position = cb_d.body_center() - (cb_in.body_center() - cb_in.position)
	bf._process(0.0)
	var cb_hidden: bool = not cb_in.is_targetable() and cb_d.is_targetable()
	cb_d.die(false)
	bf._process(0.0)
	_check(cb_hidden and cb_in.is_targetable(), "Scribbles inside Chalk Dust can't be aimed at, until the cloud is gone")
	for x in bf.enemies.duplicate():
		x.die(false)
	var fx_ex: Node2D = enemy_script.new()
	bf._place_enemy(fx_ex, "final_exam", bf.ring.position + Vector2(0, -350))
	fx_ex.reveal = 1.0
	fx_ex._process(0.016)
	var cb_qs: Array = bf.enemies.filter(func(x): return x.type_id == "exam_question")
	var fx_ex0: float = fx_ex.hp
	fx_ex.take_hit(100.0, Vector2.UP, 0.0, "", {"crit": -1.0})
	var cb_shielded: float = fx_ex0 - fx_ex.hp
	for q in cb_qs:
		q.die(false)
	var fx_ex1: float = fx_ex.hp
	fx_ex.take_hit(100.0, Vector2.UP, 0.0, "", {"crit": -1.0})
	_check(cb_qs.size() == 3 and cb_shielded < 75.0 and fx_ex1 - fx_ex.hp > 90.0, "The Final Exam writes 3 questions and is shielded until they're answered")
	fx_ex.take_hit(fx_ex.max_hp * 0.36, Vector2.UP, 0.0, "", {"crit": -1.0})
	_check(bf.enemies.filter(func(x): return x.type_id == "exam_question" and not x.dying).size() == 3 and fx_ex.shot_count == 3, "when hurt it hands out 3 more")
	# The questions float in toward the Doodle and hover just outside its ring, so a player who
	# never moves still breaks them.
	var ex_q: Node2D = bf.enemies.filter(func(x): return x.type_id == "exam_question" and not x.dying)[0]
	ex_q.reveal = 1.0
	var ex_q0: float = ex_q.body_center().distance_to(bf.ring.position)
	for i in 900:
		ex_q._process(1.0 / 60.0)
	var ex_q1: float = ex_q.body_center().distance_to(bf.ring.position)
	_check(ex_q0 > 250.0 and ex_q1 < 200.0 and ex_q1 > 118.0, "Exam Questions drift in toward the Doodle and hover just outside its ring (%.0f -> %.0f px)" % [ex_q0, ex_q1])
	for x in bf.enemies.duplicate():
		x.die(false)
	_check("board_duster" in _gs.weapon_types() and "abacus" in _gs.weapon_types(), "new weapons: Board Duster and Abacus")
	# The Blueprint (Book 11).
	_check(String(_gs.world(101).get("id", "")) == "blueprint" and String(_gs.world(100).get("id", "")) == "chalkboard", "Book 11 is the Blueprint")
	_check(bf.boss_for_line(110) == "the_machine" and dk_theme.DRAWERS.has("blueprint"), "its boss is The Machine (Line 110), on blue blueprint paper")
	_gs.line = 105
	var bp_seen := {}
	for i in 400:
		bp_seen[bf._pick_enemy_type()] = true
	_check(bp_seen.has("gearling") and bp_seen.has("drafting_triangle") and bp_seen.has("tape_worm") and not bp_seen.has("machine_part") and not bp_seen.has("pop_quiz"), "Blueprint Scribbles show up on the Blueprint")
	var bp_t: Node2D = enemy_script.new()
	bf._place_enemy(bp_t, "drafting_triangle", bf.ring.position + Vector2(0, -300))
	_check(bp_t.blocks(Vector2(400, 0)) and bp_t.blocks(Vector2(-400, 0)) and not bp_t.blocks(Vector2(0, 400)) and not bp_t.blocks(Vector2(0, -400)), "a Drafting Triangle blocks shots from both sides, not from above or below")
	bp_t.die(false)
	var bp_w: Node2D = enemy_script.new()
	bf._place_enemy(bp_w, "tape_worm", bf.ring.position + Vector2(0, -400))
	bp_w.reveal = 1.0
	bp_w._dash_t = 0.0
	var bp_d0: float = bp_w.body_center().distance_to(bf.ring.position)
	for i in 8:
		bp_w._process(0.05)
	var bp_d1: float = bp_w.body_center().distance_to(bf.ring.position)
	for i in 10:
		bp_w._process(0.05)
	var bp_d2: float = bp_w.body_center().distance_to(bf.ring.position)
	_check(bp_d0 - bp_d1 > 60.0 and bp_d2 > bp_d1 + 20.0, "a Measuring Tape Worm shoots out at the Doodle, then reels back")
	bp_w.die(false)
	var bp_m: Node2D = enemy_script.new()
	bf._place_enemy(bp_m, "the_machine", bf.ring.position + Vector2(0, -350))
	bp_m.reveal = 1.0
	var bp_sp: float = bp_m.speed
	bp_m._process(0.016)
	var bp_parts: Array = bf.enemies.filter(func(x): return x.type_id == "machine_part")
	_check(bp_parts.size() == 1 and bp_parts[0].word == "legs", "The Machine starts drawing its legs")
	bp_parts[0].die(false)
	bp_m._process(0.016)
	bp_m._process(0.016)
	var bp_left: float = bp_m._build_left
	_check(bp_m.built.is_empty() and bp_left > float(bp_m.build_time) * 1.4, "break a part in time and it starts again, slower")
	for i in 30:
		bp_m._process(0.5)
	_check(bp_m.built.has("legs") and bp_m.speed > bp_sp * 2.0, "left alone, the legs snap on and it walks faster")
	for x in bf.enemies.duplicate():
		x.die(false)
	_check("set_square" in _gs.weapon_types() and "laser_level" in _gs.weapon_types(), "new weapons: Set Square and Laser Level")
	# The Treasure Map (Book 12).
	_check(String(_gs.world(111).get("id", "")) == "treasure" and String(_gs.world(110).get("id", "")) == "blueprint", "Book 12 is the Treasure Map")
	_check(bf.boss_for_line(120) == "ink_kraken" and dk_theme.DRAWERS.has("treasure"), "its boss is The Ink Kraken (Line 120), on parchment")
	_gs.line = 115
	var tm_seen := {}
	for i in 400:
		tm_seen[bf._pick_enemy_type()] = true
	_check(tm_seen.has("skeleton") and tm_seen.has("sea_serpent") and tm_seen.has("parrot") and not tm_seen.has("kraken_tentacle") and not tm_seen.has("gearling"), "Treasure Map Scribbles show up on the Treasure Map")
	var tm_sk: Node2D = enemy_script.new()
	bf._place_enemy(tm_sk, "skeleton", bf.ring.position + Vector2(0, -300))
	var tm_n0: int = bf.enemies.size()
	tm_sk.take_hit(tm_sk.max_hp * 3.0, Vector2.UP, 0.0)
	var tm_again: Array = bf.enemies.filter(func(x): return x.type_id == "skeleton" and not x.dying)
	_check(tm_again.size() == 1 and tm_again[0].rebuilt and tm_again[0].max_hp < tm_sk.max_hp, "a Skeleton Doodle rebuilds once, weaker")
	tm_again[0].reveal = 1.0
	tm_again[0].take_hit(tm_again[0].max_hp * 3.0, Vector2.UP, 0.0)
	_check(bf.enemies.filter(func(x): return x.type_id == "skeleton" and not x.dying).is_empty(), "the second time it stays down")
	var tm_ss: Node2D = enemy_script.new()
	bf._place_enemy(tm_ss, "sea_serpent", bf.ring.position + Vector2(0, -400))
	tm_ss.reveal = 1.0
	tm_ss._dive_t = 0.0
	tm_ss._process(0.05)
	var tm_hp: float = tm_ss.hp
	tm_ss.take_hit(10.0, Vector2.UP, 0.0)
	_check(tm_ss.phased and not tm_ss.is_targetable() and tm_ss.hp == tm_hp, "a Sea Serpent under the paper can't be hit")
	for i in 50:
		tm_ss._process(0.05)
	_check(not tm_ss.phased and tm_ss.body_center().distance_to(bf.ring.position) < 160.0, "it comes up right next to the Doodle")
	tm_ss.die(false)
	var tm_p: Node2D = enemy_script.new()
	bf._place_enemy(tm_p, "parrot", bf.ring.position + Vector2(0, -60))
	_gs.shavings = 100000
	tm_p._steal()
	var tm_took: int = tm_p.stolen
	_check(tm_took > 0 and _gs.shavings == 100000 - tm_took, "a Parrot steals some shavings")
	tm_p.take_hit(tm_p.max_hp * 3.0, Vector2.UP, 0.0)
	_check(_gs.shavings >= 100000, "catch it and you get them all back")
	var tm_k: Node2D = enemy_script.new()
	bf._place_enemy(tm_k, "ink_kraken", bf.ring.position + Vector2(0, -350))
	tm_k.reveal = 1.0
	tm_k._process(0.016)
	_check(tm_k.phased and bf.tentacles_left() == 4 and not tm_k.is_targetable(), "The Ink Kraken hides and raises 4 tentacles")
	for x in bf.enemies.duplicate():
		if x.type_id == "kraken_tentacle":
			x.take_hit(x.max_hp * 3.0, Vector2.UP, 0.0)
	tm_k._process(0.016)
	_check(not tm_k.phased and tm_k.is_targetable(), "break them all and its head comes up")
	for i in 30:
		tm_k._process(0.5)
	_check(tm_k.phased and bf.tentacles_left() == 4, "after a while it sinks and raises them again")
	tm_k.die(true)
	_check(bf.tentacles_left() == 0, "beating it clears its tentacles")
	_check("anchor" in _gs.weapon_types() and "spyglass" in _gs.weapon_types(), "new weapons: Anchor and Spyglass")
	# The Last Page (endless, after Book 12).
	_check(String(_gs.world(121).get("id", "")) == "last_page" and String(_gs.world(999).get("id", "")) == "last_page" and dk_theme.DRAWERS.has("last_page"), "after Book 12 comes The Last Page, and it never ends")
	var lp_bosses := []
	for b in range(13, 30):
		lp_bosses.append(bf.boss_for_line(b * 10))
	var lp_repeat := false
	for i in range(1, lp_bosses.size()):
		lp_repeat = lp_repeat or lp_bosses[i] == lp_bosses[i - 1]
	_check(not lp_repeat and lp_bosses.has("eraser") and lp_bosses.has("ink_kraken") and lp_bosses.has("black_hole"), "an old boss comes back every ten pages, never the same twice in a row")
	_gs.line = 125
	var lp_seen := {}
	for i in 600:
		lp_seen[bf._pick_enemy_type()] = true
	_check(lp_seen.has("basic") and lp_seen.has("pop_quiz") and lp_seen.has("gearling") and lp_seen.has("parrot") and lp_seen.has("comet"), "Scribbles from every Book show up on The Last Page")
	var lp_events := 0
	for i in 10:
		bf._start_line()
		if bf.page_event != "":
			lp_events += 1
	_spawn_queue_clear(bf)
	_check(lp_events == 10, "every page of The Last Page has an event")
	var lp_ok := true
	for id: String in Balance_data_enemies(root):
		var d: Dictionary = root.get_node("Balance").enemy(id)
		if d.get("special", false) or not d.get("spawnable", true):
			continue
		var lp_e: Node2D = enemy_script.new()
		bf._place_enemy(lp_e, id, bf.ring.position + Vector2(0, -320))
		lp_e.reveal = 1.0
		for f in 5:
			lp_e._process(0.1)
		lp_e.die(false)
	_check(lp_ok, "every Scribble can live on The Last Page without errors")
	# Stuck: three erasures on the same Line suggest a New Edition.
	var st_heard := []
	var st_cb := func(text: String) -> void: st_heard.append(text)
	_gs.announced.connect(st_cb)
	_gs.page_best = 45
	for i in 3:
		_gs.line = 40
		_gs.apply_setback()
	_gs.announced.disconnect(st_cb)
	_check(st_heard.any(func(t: String) -> bool: return t.begins_with("Stuck here?")), "erased three times on the same Line, the game suggests a New Edition")
	_gs.hp = _gs.max_hp
	# Story: a Book's closing strip the first time its boss falls; the Ink Kraken's strip leads
	# on to the end of Volume 1.
	var sb_book: Node = root.get_node("Sketchbook")
	sb_book.hints_seen.erase("outro_graph")
	sb_book.hints_seen.erase("outro_treasure")
	sb_book.hints_seen.erase("volume_1_end")
	var sy_strips := []
	var sy_pages := []
	var sy_strip_cb := func(strip: Dictionary) -> void: sy_strips.append(strip)
	var sy_page_cb := func(page: Dictionary) -> void: sy_pages.append(page)
	_gs.story_strip_requested.connect(sy_strip_cb)
	_gs.story_page_requested.connect(sy_page_cb)
	_gs.boss_story("compass")
	_gs.boss_story("compass")
	_check(sy_strips.size() == 1 and sy_strips[0]["kind"] == "outro" and sy_strips[0]["world"] == "graph", "beating a Book's boss shows its closing strip, once ever")
	_gs.boss_story("ink_kraken")
	_gs.boss_story("ink_kraken")
	var sy_then: Dictionary = sy_strips[-1].get("then", {}) if sy_strips.size() == 2 else {}
	_check(sy_pages.is_empty() and String(sy_then.get("title", "")) == "The End of Volume 1" and (sy_then["panels"] as Array).size() == 4, "beating the Ink Kraken shows its strip, then the end of Volume 1, once ever")
	# An old save that saw the Kraken's ending as a note still gets the end of Volume 1 page.
	sb_book.hints_seen.erase("volume_1_end")
	_gs.boss_story("ink_kraken")
	_check(sy_pages.size() == 1 and sy_strips.size() == 2, "the end of Volume 1 on its own when the strip was seen")
	_gs.story_strip_requested.disconnect(sy_strip_cb)
	_gs.story_page_requested.disconnect(sy_page_cb)
	# Tutorial tips are little cartoons with a label of at most 3 words; story notes stay text.
	var hint_pics: GDScript = load("res://scripts/ui/hint_pics.gd")
	var hp_ok: bool = hint_pics.has("books_and_pages")
	for hp_id: String in _gs.HINTS:
		var hp_words: PackedStringArray = String(hint_pics.label(hp_id)).split(" ", false)
		hp_ok = hp_ok and hint_pics.has(hp_id) and Array(hp_words).filter(func(wd: String) -> bool: return wd.length() > 1 or wd.is_valid_int()).size() <= 3
	_check(hp_ok, "every tutorial tip has a picture and a label of 3 words at most")
	var hp_note: Control = load("res://scripts/ui/hint_note.gd").new()
	root.add_child(hp_note)
	hp_note.show_hint("A long sentence nobody reads.", "windup")
	var hp_pic: String = hp_note.showing_pic()
	hp_note._time = 0.0
	hp_note._shown = 0.0
	hp_note._process(0.0)
	hp_note.show_hint("Once upon a time...", "story_notebook")
	_check(hp_pic == "windup" and hp_note.visible and hp_note.showing_pic() == "", "the hint note shows a tip as its cartoon and a story note as text")
	hp_note.queue_free()
	var sy_all := true
	for sy_w: Dictionary in Balance_data_worlds(root):
		var sy_words: Dictionary = sy_w.get("strip", {})
		sy_all = sy_all and String(sy_words.get("loom", "")) != "" and String(sy_words.get("poof", "")) != ""
	_check(sy_all, "every Book has the sound words for its strips")
	for x in bf.enemies.duplicate():
		x.die(false)
	for n in bf.get_node("Projectiles").get_children():
		n.free()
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
	pad._process(6.5)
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
	# Boss phases: at 2/3 HP the Eraser Spawn throws three at a time; one big hit can pass both phases.
	var angry: Node2D = enemy_script.new()
	bf._place_enemy(angry, "eraser", bf.ring.position + Vector2(0, 300))
	angry.reveal = 1.0
	var calm_interval: float = angry.attack_interval
	angry.take_hit(angry.max_hp * 0.4, Vector2.UP, 0.0, "", {"crit": -1.0})
	_check(angry.phase == 1 and angry.shot_count == 3 and angry.attack_interval < calm_interval, "a boss changes phase at 2/3 HP")
	var shots0: int = bf.get_node("Projectiles").get_child_count()
	bf.enemy_attacks(angry)
	_check(bf.get_node("Projectiles").get_child_count() - shots0 == 3, "an angry Eraser Spawn throws three crumbs")
	var slammer: Node2D = enemy_script.new()
	bf._place_enemy(slammer, "compass", bf.ring.position + Vector2(0, 300))
	var r0: float = slammer.slam_radius
	slammer.take_hit(slammer.max_hp * 0.75, Vector2.UP, 0.0, "", {"crit": -1.0})
	_check(slammer.phase == 2 and slammer.slam_radius > r0 and slammer.hp > 0.0, "one big hit can pass both phases")
	var padb: Node2D = enemy_script.new()
	bf._place_enemy(padb, "pad", bf.ring.position + Vector2(0, 300))
	padb.armor_hits = 0
	padb.take_hit(padb.max_hp * 0.4, Vector2.UP, 0.0, "", {"crit": -1.0})
	_check(padb.max_armor == 4 and padb.armor_hits == 4, "Old Sticky grows a thicker pad")
	for x in [angry, slammer, padb]:
		x.die(false)
	for n in bf.get_node("Projectiles").get_children():
		n.free()
	# Gems in combat.
	var gem_foe := func(pos: Vector2) -> Node2D:
		var gf: Node2D = enemy_script.new()
		bf._place_enemy(gf, "crumbs", bf.ring.position + pos)
		gf.reveal = 1.0
		gf.max_hp = 1000.0
		gf.hp = 1000.0
		return gf
	var gm_low: Node2D = gem_foe.call(Vector2(0, 300))
	gm_low.take_hit(905.0, Vector2.UP, 0.0, "", {"crit": -1.0, "gem_execute": 0.1})
	_check(gm_low.dying, "Onyx finishes off a Scribble under 10% HP")
	var gm_mid_hp: Node2D = gem_foe.call(Vector2(0, 300))
	gm_mid_hp.take_hit(500.0, Vector2.UP, 0.0, "", {"crit": -1.0, "gem_execute": 0.1})
	_check(not gm_mid_hp.dying, "Onyx leaves healthier ones alone")
	var gm_boss_ex: Node2D = enemy_script.new()
	bf._place_enemy(gm_boss_ex, "eraser", bf.ring.position + Vector2(0, 300))
	gm_boss_ex.hp = gm_boss_ex.max_hp * 0.02
	gm_boss_ex.phase = 99
	gm_boss_ex.take_hit(1.0, Vector2.UP, 0.0, "", {"crit": -1.0, "gem_execute": 0.5})
	_check(not gm_boss_ex.dying, "Onyx never executes a boss")
	var gm_frz: Node2D = gem_foe.call(Vector2(0, 300))
	gm_frz.take_hit(1.0, Vector2.UP, 0.0, "", {"crit": 5.0, "gem_freeze": 1.0})
	_check(is_equal_approx(gm_frz.frozen, 1.0), "Sapphire: a crit freezes")
	var gm_nofrz: Node2D = gem_foe.call(Vector2(0, 300))
	gm_nofrz.take_hit(1.0, Vector2.UP, 0.0, "", {"crit": -1.0, "gem_freeze": 1.0})
	_check(gm_nofrz.frozen <= 0.0, "Sapphire needs a crit")
	var gm_arc_from: Node2D = gem_foe.call(Vector2(-300, -250))
	var gm_arc_to: Node2D = gem_foe.call(Vector2(-240, -250))
	gm_arc_from.take_hit(100.0, Vector2.UP, 0.0, "", {"crit": 5.0, "gem_chain": 1})
	_check(gm_arc_to.hp < 1000.0, "Topaz: a crit arcs to the next Scribble")
	var gm_boom: Node2D = gem_foe.call(Vector2(0, 300))
	var gm_by: Node2D = gem_foe.call(Vector2(30, 300))
	gm_boom.take_hit(2000.0, Vector2.UP, 0.0, "", {"crit": -1.0, "gem_explode": 1.0})
	_check(gm_boom.dying and gm_by.hp < 1000.0, "Ruby: a kill explodes and hurts the ones round it")
	for x in bf.enemies.duplicate():
		x.die(false)
	gm_boss_ex.die(false)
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
