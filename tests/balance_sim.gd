extends SceneTree
## Balance simulator: plays the game headless with a scripted player and prints
## a per-minute log, for tuning data/balance.json.
##
## Run: godot --headless --fixed-fps 60 -s res://tests/balance_sim.gd -- <idle|active> <minutes> <seed>
##   idle:   never touches the menus (pure AFK)
##   active: buys from the Sharpener and merges weapons whenever it can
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
var _sharpened := 0 ## Weapons bought from the Sharpener over the run.
var _earned := 0 ## Shavings earned over the run.
var _last_shavings := 0
const SKETCH_PRIORITY := ["damage", "attack_speed", "max_hp", "armor", "ink_mult", "shavings_bonus",
	"regen", "ring_size", "start_weapon", "start_shavings", "loot_luck", "upgrade_discount", "bow_speed",
	"sword_cone", "staff_aoe", "boss_extra_loot", "smudge_rate", "seventh_slot"]


var _first_rarity := {} ## Rarity id -> second it first turned up (owned or as loot).
var _drops: Array[String] = [] ## "m:ss L<line> <what>" for every weapon that dropped.
var _min_hp := {} ## Line -> lowest HP share seen on it (how close the Doodle came to being erased).
var _start_override := "" ## Optional 4th arg: "none", "sword", "bow"... the starting loadout to test.


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 1:
		var args := OS.get_cmdline_user_args()
		if args.size() > 0: _strategy = args[0]
		if args.size() > 1: _minutes = int(args[1])
		seed(int(args[2]) if args.size() > 2 else 1)
		# Optional 5th arg: a JSON file whose sections are merged over data/balance.json,
		# to try a tuning without editing the real file.
		if args.size() > 4 and args[4] != "":
			var patch: Variant = JSON.parse_string(FileAccess.get_file_as_string(args[4]))
			if patch is Dictionary:
				_merge(root.get_node("Balance").data, patch)
		# Optional 4th arg: the starting loadout ("default", "sword", "bow+sword", "none").
		if args.size() > 3 and args[3] != "default":
			_start_override = args[3]
			var loadout: Array = []
			if _start_override != "none":
				for t in _start_override.split("+"):
					loadout.append({"type": t, "rarity": "common"})
			root.get_node("Balance").data["starting_loadout"] = loadout
		_gs = root.get_node("GameState")
		_sb = root.get_node("Sketchbook")
		_gs.announced.connect(_on_announced)
		_gs.shavings_changed.connect(func(total: int) -> void:
			if total > _last_shavings:
				_earned += total - _last_shavings
			_last_shavings = total)
		root.add_child(load("res://scenes/main.tscn").instantiate())
		if args.size() > 3:
			_gs.start_page() # Re-deal the page with the override in place.
		print("strategy=%s seed=%s" % [_strategy, args[2] if args.size() > 2 else "1"])
		return false
	if _strategy != "idle" and _frame % 30 == 0:
		_shop()
	if _strategy == "pro" and _frame % 30 == 0:
		_sketch()
	if _frame % 60 == 0:
		for w in _gs.weapons:
			if not _first_rarity.has(w["rarity"]):
				_first_rarity[w["rarity"]] = _frame / 60
	if not _reached.has(_gs.line):
		_reached[_gs.line] = _frame / 60
	var frac: float = _gs.hp / maxf(1.0, _gs.max_hp)
	if frac < float(_min_hp.get(_gs.line, 2.0)):
		_min_hp[_gs.line] = frac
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
		for l in [11, 15, 20, 21, 25, 30, 31, 35, 40, 41, 50, 51, 60]:
			if _reached.has(l):
				marks.append("L%d@%dm" % [l, _reached[l] / 60])
		print("  RESULT reached %s ink_left=%d pages_at=%s ranks=%s" % [" ".join(marks), _sb.ink,
			str(_new_pages.map(func(t: int) -> String: return "%dm" % (t / 60))), _sb.ranks])
		var by: Dictionary = root.get_node("Main/Battlefield").damage_taken_by
		var parts: Array[String] = []
		for k: String in by:
			parts.append("%s=%d" % [k, by[k]])
		print("  RESULT damage_by " + " ".join(parts))
		print("  RESULT sharpened=%d (this Edition %d, next price %d) shavings_earned=%d" % [_sharpened, _gs.sharpened, _gs.sharpener_price(), _earned])
		var firsts: Array[String] = []
		for r in ["rare", "epic", "legendary", "mythic"]:
			firsts.append("%s@%s" % [r, ("%.1fm" % (_first_rarity[r] / 60.0)) if _first_rarity.has(r) else "-"])
		print("  RESULT firsts " + " ".join(firsts))
		print("  RESULT drops (%d): %s" % [_drops.size(), " | ".join(_drops)])
		var lows: Array[String] = []
		for l in range(1, 21):
			if _min_hp.has(l):
				lows.append("L%d:%d%%" % [l, int(_min_hp[l] * 100.0)])
		print("  RESULT lowest_hp " + " ".join(lows))
		quit()
		return true
	return false


func _on_announced(text: String) -> void:
	if text.contains("dropped a") or text.begins_with("Dropped:") or text.begins_with("First time beaten"):
		var t := _frame / 60
		_drops.append("%d:%02d L%d %s" % [t / 60, t % 60, _gs.line, text.replace("The Smudge dropped a ", "smudge:").replace("The Elite dropped a ", "elite:").replace("Dropped: ", "boss:")])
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


func _merge(into: Dictionary, patch: Dictionary) -> void:
	for k in patch:
		if patch[k] is Dictionary and into.get(k) is Dictionary:
			_merge(into[k], patch[k])
		else:
			into[k] = patch[k]


func _ring() -> String:
	var parts: Array[String] = []
	for w: Dictionary in _gs.equipped:
		if not w.is_empty():
			parts.append(String(w["rarity"]).left(1).to_upper() + String(w["type"]).left(2))
	return " ".join(parts)


func _shop() -> void:
	while _gs.can_sharpen():
		_gs.sharpen()
		_sharpened += 1
	var m: Dictionary = _gs.any_mergeable()
	while not m.is_empty():
		_gs.merge(m)
		m = _gs.any_mergeable()
	_gs.equip_best()
	# Loose stickers go on the ring weapons that have room.
	for kind in _gs.stickers.keys():
		for w: Dictionary in _gs.equipped:
			if not w.is_empty() and _gs.stick(w, kind):
				break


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
