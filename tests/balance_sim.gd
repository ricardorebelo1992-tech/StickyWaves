extends SceneTree
## Balance simulator: plays the game headless with a scripted player and prints
## a per-minute log, for tuning data/balance.json.
##
## Run: godot --headless --fixed-fps 60 -s res://tests/balance_sim.gd -- <idle|active> <minutes> <seed>
##   idle:   never touches the menus (pure AFK)
##   active: keeps boss loot, buys packs and upgrades weapons whenever it can

var _strategy := "active"
var _minutes := 15
var _frame := 0
var _gs: Node
var _erased := 0
var _erased_at: Array[int] = []
var _bosses := 0
var _first_boss_s := -1
var _boss_attempts := 0
var _summary: Dictionary = {}


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 1:
		var args := OS.get_cmdline_user_args()
		if args.size() > 0: _strategy = args[0]
		if args.size() > 1: _minutes = int(args[1])
		seed(int(args[2]) if args.size() > 2 else 1)
		_gs = root.get_node("GameState")
		_gs.announced.connect(_on_announced)
		root.add_child(load("res://scenes/main.tscn").instantiate())
		print("strategy=%s seed=%s" % [_strategy, args[2] if args.size() > 2 else "1"])
		return false
	if _strategy == "active" and _frame % 30 == 0:
		_shop()
	if _frame % 3600 == 0:
		var m := _frame / 3600
		print("  min %2d  line %2d  best %2d  hp %3d/%d  shavings %5d  erased %d  weapons %s" % [m, _gs.line, _gs.best_line,
			_gs.hp, _gs.max_hp, _gs.shavings, _erased, _ring()])
	if _frame >= _minutes * 3600:
		print("  RESULT best=%d erased=%d erased_at=%s bosses=%d first_boss=%ss boss_attempts=%d" % [_gs.best_line, _erased,
			_erased_at, _bosses, _first_boss_s, _boss_attempts])
		var by: Dictionary = root.get_node("Main/Battlefield").damage_taken_by
		var parts: Array[String] = []
		for k: String in by:
			parts.append("%s=%d" % [k, by[k]])
		print("  RESULT damage_by " + " ".join(parts))
		quit()
		return true
	return false


func _on_announced(text: String) -> void:
	if text == "Erased!":
		_erased += 1
		_erased_at.append(_gs.line)
	elif text.begins_with("Eraser Spawn beaten"):
		_bosses += 1
		if _first_boss_s < 0:
			_first_boss_s = _frame / 60
	elif text.ends_with("an Eraser Spawn is coming!"):
		_boss_attempts += 1


func _ring() -> String:
	var parts: Array[String] = []
	for w: Dictionary in _gs.equipped:
		if not w.is_empty():
			parts.append(String(w["rarity"]).left(1).to_upper() + String(w["type"]).left(2))
	return " ".join(parts)


func _shop() -> void:
	_gs.keep_loot()
	var empty := false
	for w: Dictionary in _gs.equipped:
		if w.is_empty():
			empty = true
	if empty and _gs.shavings >= 40:
		_gs.buy_pack(0)
	var weakest: Dictionary = {}
	for w: Dictionary in _gs.equipped:
		if not w.is_empty() and _gs.upgrade_cost(w) >= 0 and (weakest.is_empty() or _gs.weapon_power(w) < _gs.weapon_power(weakest)):
			weakest = w
	if not weakest.is_empty() and _gs.upgrade_cost(weakest) <= _gs.shavings:
		_gs.upgrade(weakest)
	if not empty and _gs.shavings >= 600:
		_gs.buy_pack(2)
	_gs.equip_best()
