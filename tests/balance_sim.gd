extends SceneTree
## Balance simulator: plays the game headless with a scripted player and prints
## a per-minute log, for tuning data/balance.json.
##
## Run: godot --headless --fixed-fps 60 -s res://tests/balance_sim.gd -- <idle|active> <minutes> <seed>
##   idle:   never touches the menus (pure AFK)
##   active: keeps boss loot, buys packs and upgrades weapons whenever it can
##   pro:    active, plus spends Ink in the Sketchbook and flips to a New Page when a
##           page stops making progress (3 erasures without a new best on that page)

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
var _reached: Dictionary = {} ## Line -> second it was first reached.
var _page_best := 0
var _page_erasures := 0
var _new_pages: Array[int] = [] ## Seconds at which the bot flipped to a New Page.
var _sb: Node
const SKETCH_PRIORITY := ["damage", "attack_speed", "max_hp", "armor", "ink_mult", "shavings_bonus",
	"regen", "ring_size", "start_weapon", "start_shavings", "pack_luck", "upgrade_discount", "bow_speed",
	"sword_cone", "staff_aoe", "boss_extra_loot", "smudge_rate", "reroll_discount", "seventh_slot"]


var _first_rarity := {} ## Rarity id -> second it first turned up (owned or as loot).


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 1:
		var args := OS.get_cmdline_user_args()
		if args.size() > 0: _strategy = args[0]
		if args.size() > 1: _minutes = int(args[1])
		seed(int(args[2]) if args.size() > 2 else 1)
		_gs = root.get_node("GameState")
		_sb = root.get_node("Sketchbook")
		_gs.announced.connect(_on_announced)
		root.add_child(load("res://scenes/main.tscn").instantiate())
		print("strategy=%s seed=%s" % [_strategy, args[2] if args.size() > 2 else "1"])
		return false
	if _strategy != "idle" and _frame % 30 == 0:
		_shop()
	if _strategy == "pro" and _frame % 30 == 0:
		_sketch()
	if _frame % 60 == 0:
		for w in _gs.weapons + _gs.pending_loot:
			if not _first_rarity.has(w["rarity"]):
				_first_rarity[w["rarity"]] = _frame / 60
	if not _reached.has(_gs.line):
		_reached[_gs.line] = _frame / 60
	if _gs.line > _page_best:
		_page_best = _gs.line
		_page_erasures = 0 # Still making progress on this page.
	if _frame % 3600 == 0:
		var m := _frame / 3600
		print("  min %2d  line %2d  best %2d  hp %3d/%d  shavings %5d  erased %d  weapons %s" % [m, _gs.line, _gs.best_line,
			_gs.hp, _gs.max_hp, _gs.shavings, _erased, _ring()])
	if _frame >= _minutes * 3600:
		print("  RESULT best=%d erased=%d erased_at=%s bosses=%d first_boss=%ss boss_attempts=%d" % [_gs.best_line, _erased,
			_erased_at, _bosses, _first_boss_s, _boss_attempts])
		var marks: Array[String] = []
		for l in [11, 15, 20, 21, 25, 30, 31, 35, 40, 41]:
			if _reached.has(l):
				marks.append("L%d@%dm" % [l, _reached[l] / 60])
		print("  RESULT reached %s ink_left=%d pages_at=%s ranks=%s" % [" ".join(marks), _sb.ink,
			str(_new_pages.map(func(t: int) -> String: return "%dm" % (t / 60))), _sb.ranks])
		var by: Dictionary = root.get_node("Main/Battlefield").damage_taken_by
		var parts: Array[String] = []
		for k: String in by:
			parts.append("%s=%d" % [k, by[k]])
		print("  RESULT damage_by " + " ".join(parts))
		var firsts: Array[String] = []
		for r in ["rare", "epic", "legendary", "mythic"]:
			firsts.append("%s@%s" % [r, ("%.1fm" % (_first_rarity[r] / 60.0)) if _first_rarity.has(r) else "-"])
		print("  RESULT firsts " + " ".join(firsts))
		quit()
		return true
	return false


func _on_announced(text: String) -> void:
	if text == "Erased!":
		_erased += 1
		_erased_at.append(_gs.line)
		_page_erasures += 1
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
	var m: Dictionary = _gs.any_mergeable()
	if not m.is_empty():
		_gs.merge(m)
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


## Spends Ink on the Sketchbook, best-value upgrades first, and flips to a New Page
## once this page stops making progress.
func _sketch() -> void:
	var bought := true
	while bought:
		bought = false
		var best_id := ""
		# Core upgrades first (cheapest of them); the rest only once those are maxed.
		for group in [SKETCH_PRIORITY.slice(0, 5), SKETCH_PRIORITY]:
			for id: String in group:
				var c: int = _sb.cost(id)
				if c >= 0 and (best_id == "" or c < _sb.cost(best_id)):
					best_id = id
			if best_id != "":
				break
		if best_id != "" and _sb.cost(best_id) <= _sb.ink:
			bought = _sb.buy(best_id)
	# Flip once this page is stuck (3 erasures without a new best on it) and the flip pays.
	if _page_erasures >= 3 and _gs.new_page_ink() >= 8:
		_new_pages.append(_frame / 60)
		_page_erasures = 0
		_page_best = 0
		_gs.new_page()
