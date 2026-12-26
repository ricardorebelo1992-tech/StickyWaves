extends SceneTree
## Weapon DPS simulator: a ring of 6 identical weapons (same rarity, no traits, stickers or gems)
## fights a standard scene for a few seconds and the damage it lands is measured. Two scenes per
## Book band: a mixed crowd of that band's Scribbles, and the band's boss alone, kept at its range.
## The Doodle can't be hurt, and weapon damage is scaled by the band's Scribble HP growth so the
## numbers are comparable across bands (DPS = damage landed / s / that growth).
##
## Run: godot --headless --fixed-fps 60 -s res://tests/weapon_dps_sim.gd -- [seconds] [types,comma,separated] [json out]
## weapon_balance_test.gd reuses it with fewer seconds and checks the outliers.

const BANDS := {
	"early": {"line": 15, "boss": "eraser", "boss_line": 10},
	"mid": {"line": 55, "boss": "group_chat", "boss_line": 60},
	"late": {"line": 105, "boss": "broken_sign", "boss_line": 80},
}
const RARITY := "rare"
const CROWD := 16 ## Scribbles kept alive in the crowd scene.
const WARMUP := 2.0 ## Seconds before damage starts counting (the crowd walks in).

var seconds := 8.0 ## Counted seconds per scene.
var types: Array[String] = []
var out_path := ""
## type -> {"early_crowd": dps, "early_boss": dps, ...}
var results := {}

var _frame := 0
var _gs: Node
var _bal: Node
var _bf: Node2D
var _cases: Array = [] ## [type, band, scene]
var _case := -1
var _t := 0.0
var _dmg := 0.0
var _last_hp := {} ## Enemy -> its HP as last seen.
var _spawn_t := 0.0
var _boss: Node2D = null
var done := false
var verbose := true
var hide := true


func _init_args() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0 and args[0] != "":
		seconds = float(args[0])
	if args.size() > 1 and args[1] != "" and args[1] != "all":
		for t in args[1].split(","):
			types.append(t)
	if args.size() > 2:
		out_path = args[2]


func _process(delta: float) -> bool:
	_frame += 1
	if _frame == 1:
		_init_args()
		root.add_child(load("res://scenes/main.tscn").instantiate())
		return false
	if _frame == 3:
		_gs = root.get_node("GameState")
		_bal = root.get_node("Balance")
		_bf = root.get_node("Main/Battlefield")
		for n in ["SaveGame", "Store", "Ads", "Goals"]:
			var node := root.get_node_or_null(n)
			if node != null and "path" in node:
				node.path = "user://weapon_dps_scratch_%s.json" % n
		for n in ["WelcomeBack", "StoryStrip", "TitleScreen"]:
			for c in root.find_children(n, "", true, false):
				c.queue_free()
		_gs.start_page()
		if hide:
			_bf.visible = false # Nothing is drawn: the sim runs a lot faster.
		if types.is_empty():
			for t: String in _bal.data["weapons"]:
				types.append(t)
		for t in types:
			results[t] = {}
			for band: String in BANDS:
				_cases.append([t, band, "crowd"])
				_cases.append([t, band, "boss"])
		_next_case()
		return false
	if _frame < 3 or done:
		return false
	_tick(delta)
	return done


func _next_case() -> void:
	if _case >= 0:
		var c: Array = _cases[_case]
		results[c[0]]["%s_%s" % [c[1], c[2]]] = _dmg / seconds / _scale(c)
		if verbose:
			print("  %s %s %s: %.1f dps  (%d ms)" % [c[0], c[1], c[2], _dmg / seconds / _scale(c), Time.get_ticks_msec()])
	_case += 1
	if _case >= _cases.size():
		_finish()
		return
	var c: Array = _cases[_case]
	seed(hash("%s %s %s" % c)) # The same fight every run.
	_clear()
	var band: Dictionary = BANDS[c[1]]
	_gs.line = int(band["boss_line"] if c[2] == "boss" else band["line"])
	_gs.damage_mult = _scale(c)
	_gs.attack_speed = 1.0
	for i in _gs.equipped.size():
		var w: Dictionary = _gs.make_weapon(c[0], RARITY)
		w["traits"] = []
		_gs.equipped[i] = w
	_bf.ring._rebuild()
	_t = 0.0
	_dmg = 0.0
	_spawn_t = 0.0
	_boss = null
	if c[2] == "boss":
		_spawn_boss(String(band["boss"]))


## The Scribble HP growth at the case's Line (weapon damage is multiplied by it, DPS divided).
func _scale(c: Array) -> float:
	var band: Dictionary = BANDS[c[1]]
	return _bal.line_growth("hp", int(band["boss_line"] if c[2] == "boss" else band["line"]))


func _clear() -> void:
	for e in _bf.enemies:
		e.queue_free()
	_bf.enemies.clear()
	for n in _bf.find_children("*", "Node2D", true, false):
		var sc: Script = n.get_script()
		if sc != null and sc.resource_path.get_file() in ["projectile.gd", "trap.gd", "bomb.gd", "enemy_shot.gd"]:
			n.queue_free()
	_last_hp.clear()
	_bf._state = 0 # PAUSED, for good: the sim spawns the Scribbles itself.
	_bf._state_timer = 1e9
	_bf._set_event("")
	_bf.drift = 0.0
	_bf.player.position = Vector2.ZERO
	_bf.ring.position = Vector2.ZERO


func _spawn_boss(id: String) -> void:
	var e: Node2D = load("res://scripts/figures/enemy.gd").new()
	var dir := Vector2.from_angle(randf() * TAU)
	_bf._place_enemy(e, id, _bf.ring.position + dir * 400.0)
	var keep: float = e.keep_range
	e.position += (_bf.ring.position + dir * keep) - e.body_center()
	# Never killed in the sim, so its own drawing-in (untargetable) doesn't cut into the count.
	e.max_hp *= 100.0
	e.hp = e.max_hp
	_boss = e


func _tick(delta: float) -> void:
	var c: Array = _cases[_case]
	_bf.lifted = 999.0 # The Doodle can't be hit.
	_gs.hp = _gs.max_hp
	if c[2] == "crowd":
		_spawn_t -= delta
		var alive := 0
		for e in _bf.enemies:
			if not e.is_special:
				alive += 1
		if alive < CROWD and _spawn_t <= 0.0:
			_spawn_t = 0.2
			# Close in (not from the page's edge), so the whole crowd is in the fight within the warm-up.
			_bf._spawn_at(_bf._pick_enemy_type(), _bf.ring.position + Vector2.from_angle(randf() * TAU) * 330.0)
	elif not is_instance_valid(_boss) or _boss.dying:
		_spawn_boss(String(BANDS[c[1]]["boss"]))
	# Damage landed since last frame (a Scribble that died counts what it had left).
	var counting := _t >= WARMUP
	var seen := {}
	for e in _bf.enemies:
		if not is_instance_valid(e):
			continue
		if c[2] == "boss" and e != _boss:
			continue
		if c[2] == "crowd" and e.is_special:
			continue
		seen[e] = true
		var now := maxf(0.0, e.hp)
		if _last_hp.has(e) and counting:
			_dmg += maxf(0.0, float(_last_hp[e]) - now)
		_last_hp[e] = now
	for e in _last_hp.keys():
		if not seen.has(e):
			if counting:
				_dmg += float(_last_hp[e]) # Killed: whatever it had left was dealt.
			_last_hp.erase(e)
	_t += delta
	if _t >= seconds + WARMUP:
		_next_case()


## Each weapon's "score" per band: the average of its crowd and boss DPS, each relative to the
## median weapon in that scene (1.0 = a median weapon).
func relative() -> Dictionary:
	var rel := {}
	for t in results:
		rel[t] = {}
	for band: String in BANDS:
		for scene in ["crowd", "boss"]:
			var key := "%s_%s" % [band, scene]
			var med := median(results.keys().map(func(t: String) -> float: return float(results[t][key])))
			for t in results:
				rel[t][key] = float(results[t][key]) / maxf(0.001, med)
	return rel


static func median(xs: Array) -> float:
	var s := xs.duplicate()
	s.sort()
	if s.is_empty():
		return 0.0
	return float(s[s.size() / 2]) if s.size() % 2 == 1 else (float(s[s.size() / 2 - 1]) + float(s[s.size() / 2])) * 0.5


func _finish() -> void:
	var rel := relative()
	print("weapon                 early crowd/boss    mid crowd/boss     late crowd/boss   score")
	var rows := []
	for t in results:
		var r: Dictionary = results[t]
		var score := 0.0
		for k in rel[t]:
			score += float(rel[t][k])
		score /= float(rel[t].size())
		rows.append([t, score])
		print("%-20s %7.1f %7.1f   %7.1f %7.1f   %7.1f %7.1f   %4.2f" % [t, r["early_crowd"], r["early_boss"],
			r["mid_crowd"], r["mid_boss"], r["late_crowd"], r["late_boss"], score])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[1] > b[1])
	print("RANKED " + " ".join(rows.map(func(x: Array) -> String: return "%s=%.2f" % [x[0], x[1]])))
	if out_path != "":
		var f := FileAccess.open(out_path, FileAccess.WRITE)
		f.store_string(JSON.stringify({"dps": results, "rel": rel}, "  "))
	done = true
	on_finished()


## weapon_balance_test.gd overrides this to check the numbers and quit with its own result.
func on_finished() -> void:
	quit(0)
