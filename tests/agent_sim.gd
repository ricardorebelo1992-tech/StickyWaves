extends SceneTree
## Plays The Last Doodle headless as one of five player "agents", from a fresh save, and writes
## a full JSON log: every weapon that dropped (when, where, what, from what), every decision the
## agent made (merges, upgrades, ring changes, stickers, Sketchbook buys, New Editions) and every
## announcement the game made (Margin Notes, paths, bosses, erasures...), plus a snapshot a minute.
##
## Run: godot --headless --fixed-fps 60 -s res://tests/agent_sim.gd -- <agent> <minutes> <seed> <out.json>
## Agents:
##   ana    AFK: never touches anything, never moves.
##   bruno  Casual: opens the menus every 2 minutes (merge, best ring, one upgrade of the weakest),
##          spends Ink every 5 minutes, flips a New Edition after 5 erasures with no new best. Doesn't move.
##   carla  Active: checks every half second, upgrades the weakest weapon, spends Ink on the core
##          upgrades, flips after 3 stuck erasures, and dodges with the joystick.
##   diogo  Focused: like Carla but pours shavings into his BEST weapon and Ink into damage first;
##          flips early (2 stuck erasures). Dodges.
##   eva    Farmer: active and dodging, keeps a distance (kites), but stays and farms a wall
##          instead of flipping (only after 6 stuck erasures).

var agent := "carla"
var minutes := 60
var out_path := ""
var _frame := 0
var _gs: Node
var _sb: Node
var _bf: Node
var _log: Array = []
var _snapshots: Array = []
var _known_ids := {}
var _last_announce := ""
var _last_announce_frame := -999
var _ring_sig := ""
var _page_best := 0
var _page_erasures := 0
var _world := ""
var _move_dir := Vector2.ZERO

const PROFILES := {
	"ana": {"name": "Ana (AFK)", "shop_every": 0, "sketch_every": 0, "flip_after": 0, "dodge": false, "focus": "weakest", "kite": false, "sketch_order": []},
	"bruno": {"name": "Bruno (casual)", "shop_every": 7200, "sketch_every": 18000, "flip_after": 5, "dodge": false, "focus": "weakest", "kite": false,
		"sketch_order": ["max_hp", "damage", "attack_speed", "armor", "ink_mult"]},
	"carla": {"name": "Carla (ativa)", "shop_every": 30, "sketch_every": 30, "flip_after": 3, "dodge": true, "focus": "weakest", "kite": false,
		"sketch_order": ["damage", "attack_speed", "max_hp", "armor", "ink_mult"]},
	"diogo": {"name": "Diogo (focado)", "shop_every": 30, "sketch_every": 30, "flip_after": 2, "dodge": true, "focus": "best", "kite": false,
		"sketch_order": ["damage", "attack_speed", "ink_mult", "max_hp", "armor"]},
	"eva": {"name": "Eva (farmer)", "shop_every": 30, "sketch_every": 30, "flip_after": 6, "dodge": true, "focus": "weakest", "kite": true,
		"sketch_order": ["max_hp", "armor", "damage", "attack_speed", "regen"]},
}
const SKETCH_REST := ["ink_mult", "shavings_bonus", "regen", "ring_size", "start_weapon", "start_shavings", "loot_luck",
	"upgrade_discount", "bow_speed", "sword_cone", "staff_aoe", "boss_extra_loot", "smudge_rate", "seventh_slot"]


func _p() -> Dictionary:
	return PROFILES[agent]


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 1:
		var args := OS.get_cmdline_user_args()
		if args.size() > 0: agent = args[0]
		if args.size() > 1: minutes = int(args[1])
		seed(int(args[2]) if args.size() > 2 else 1)
		out_path = args[3] if args.size() > 3 else "user://agent_%s.json" % agent
		_gs = root.get_node("GameState")
		_sb = root.get_node("Sketchbook")
		_fresh_save()
		_gs.announced.connect(_on_announced)
		root.add_child(load("res://scenes/main.tscn").instantiate())
		_gs.start_page()
		_bf = root.get_node("Main/Battlefield")
		for w: Dictionary in _gs.weapons:
			_known_ids[w["id"]] = true
			_add("start", "Starts with %s" % _gs.weapon_name(w), {"weapon": _gs.weapon_name(w), "type": w["type"], "rarity": w["rarity"]})
		_ring_sig = _ring()
		print("agent=%s (%s) minutes=%d" % [agent, _p()["name"], minutes])
		return false
	_watch_world()
	_watch_new_weapons()
	var p := _p()
	if int(p["shop_every"]) > 0 and _frame % int(p["shop_every"]) == 0:
		_shop()
	if int(p["sketch_every"]) > 0 and _frame % int(p["sketch_every"]) == 0:
		_sketch()
	if bool(p["dodge"]):
		_dodge()
	_watch_ring()
	if _gs.line > _page_best:
		_page_best = _gs.line
		_page_erasures = 0
	if _frame % 3600 == 0:
		_snapshots.append({"min": _frame / 3600, "line": _gs.line, "best": _gs.best_line, "page_best": _gs.page_best,
			"hp": int(_gs.hp), "max_hp": int(_gs.max_hp), "shavings": _gs.shavings, "ink": _sb.ink,
			"edition": _sb.pages, "ring": _ring(), "owned": _gs.weapons.size()})
		print("  min %2d  line %3d  best %3d  ed %d  ring %s" % [_frame / 3600, _gs.line, _gs.best_line, _sb.pages, _ring()])
	if _frame >= minutes * 3600:
		_finish()
		quit()
		return true
	return false


## A clean slate: no Sketchbook ranks, no Ink, first Edition, nothing seen.
func _fresh_save() -> void:
	# Headless runs never load a save, so this only makes sure.
	_sb.ranks.clear()
	_sb.ink = 0
	_sb.pages = 1


func _t() -> String:
	var s := _frame / 60
	return "%d:%02d" % [s / 60, s % 60]


func _add(kind: String, text: String, extra := {}) -> void:
	var e := {"t": _t(), "s": _frame / 60, "line": _gs.line, "edition": _sb.pages, "world": _world, "kind": kind, "text": text}
	e.merge(extra)
	_log.append(e)


func _on_announced(text: String) -> void:
	_last_announce = text
	_last_announce_frame = _frame
	var kind := "event"
	if text == "Erased!":
		kind = "erased"
		_page_erasures += 1
	elif text.begins_with("Margin Note"):
		kind = "note"
	elif text.ends_with("is coming!"):
		kind = "boss_coming"
	elif text.contains("beaten"):
		kind = "beaten"
	elif text == "The last Scribbles charge in!":
		kind = "stall"
		var parts: Array[String] = []
		for e in _bf.enemies:
			parts.append("%s at %s hp %.0f/%.0f%s" % [e.type_id, e.position.round(), e.hp, e.max_hp, "" if e.is_targetable() else " (can't be hit)"])
		text += " Left: " + ", ".join(parts) + " | page event: " + _bf.page_event
	elif text.begins_with("Merged into") or text.contains("dropped a") or text.begins_with("Dropped:") or text.begins_with("First time beaten"):
		return # Logged with more detail elsewhere.
	_add(kind, text)


func _watch_world() -> void:
	var w := String(_gs.world().get("name", _gs.world().get("id", "")))
	if w != _world:
		if _world != "":
			_add("world", "Reached %s" % w)
		_world = w


## New weapon ids are drops (merges and upgrades keep the id). The source comes from the
## announcement made in the same moment.
func _watch_new_weapons() -> void:
	for w: Dictionary in _gs.weapons:
		if _known_ids.has(w["id"]):
			continue
		_known_ids[w["id"]] = true
		var src := "other"
		var a := _last_announce if _frame - _last_announce_frame <= 2 else ""
		if w.get("showcase", false):
			src = "boss_first_kill"
		elif a.begins_with("The Smudge"):
			src = "smudge"
		elif a.begins_with("The Elite"):
			src = "elite"
		elif a.begins_with("Dropped:") or a.begins_with("First time beaten") or a.contains("beaten"):
			src = "boss"
		elif a.contains("Edition") or a.contains("Page"):
			src = "start"
		_add("drop", "%s from %s" % [_gs.weapon_name(w), src],
			{"weapon": _gs.weapon_name(w), "type": w["type"], "rarity": w["rarity"], "source": src})


func _watch_ring() -> void:
	var sig := _ring()
	if sig != _ring_sig:
		if agent != "ana" or _frame > 2:
			_add("ring", "Ring: %s" % sig, {"before": _ring_sig, "after": sig})
		_ring_sig = sig


func _ring() -> String:
	var parts: Array[String] = []
	for w: Dictionary in _gs.equipped:
		if not w.is_empty():
			parts.append(_gs.weapon_name(w))
	return ", ".join(parts)


func _shop() -> void:
	var m: Dictionary = _gs.any_mergeable()
	while not m.is_empty():
		var before: String = _gs.weapon_name(m)
		if not _gs.merge(m):
			break
		_add("merge", "Merged 3x %s into %s" % [before, _gs.weapon_name(m)], {"weapon": _gs.weapon_name(m), "rarity": m["rarity"]})
		m = _gs.any_mergeable()
	_gs.equip_best()
	var pick: Dictionary = {}
	for w: Dictionary in _gs.equipped:
		if w.is_empty() or _gs.upgrade_cost(w) < 0:
			continue
		if pick.is_empty():
			pick = w
		elif _p()["focus"] == "best" and _gs.weapon_power(w) > _gs.weapon_power(pick):
			pick = w
		elif _p()["focus"] == "weakest" and _gs.weapon_power(w) < _gs.weapon_power(pick):
			pick = w
	if not pick.is_empty():
		var cost: int = _gs.upgrade_cost(pick)
		if cost <= _gs.shavings:
			var before: String = _gs.weapon_name(pick)
			if _gs.upgrade(pick):
				_add("upgrade", "Upgraded %s to %s for %d shavings" % [before, _gs.weapon_name(pick), cost],
					{"weapon": _gs.weapon_name(pick), "rarity": pick["rarity"], "cost": cost})
	_gs.equip_best()
	for kind in _gs.stickers.keys():
		for w: Dictionary in _gs.equipped:
			if not w.is_empty() and _gs.stick(w, kind):
				_add("sticker", "Stuck a %s sticker on %s" % [kind, _gs.weapon_name(w)])
				break


func _sketch() -> void:
	var order: Array = _p()["sketch_order"]
	var bought := true
	while bought:
		bought = false
		var best_id := ""
		for group in [order, order + SKETCH_REST]:
			for id: String in group:
				var c: int = _sb.cost(id)
				if c >= 0 and (best_id == "" or c < _sb.cost(best_id)):
					best_id = id
			if best_id != "":
				break
		if best_id != "":
			var c: int = _sb.cost(best_id)
			if c <= _sb.ink and _sb.buy(best_id):
				bought = true
				_add("sketch", "Sketchbook: %s rank %d for %d Ink" % [best_id, _sb.rank(best_id), c], {"upgrade": best_id, "cost": c})
	if int(_p()["flip_after"]) > 0 and _page_erasures >= int(_p()["flip_after"]) and _gs.new_page_ink() >= 8:
		var ink: int = _gs.new_page_ink()
		_add("new_edition", "New Edition at Line %d (best this page %d): +%d Ink" % [_gs.line, _gs.page_best, ink], {"ink": ink})
		_page_erasures = 0
		_page_best = 0
		_gs.new_page()


## Walks away from nearby Scribbles (a kiter keeps a wider berth) and back toward the middle.
func _dodge() -> void:
	var me: Vector2 = _bf.player.position
	var push := Vector2.ZERO
	var reach := 260.0 if bool(_p()["kite"]) else 150.0
	for e in _bf.enemies:
		var d: Vector2 = me - e.position
		var l := d.length()
		if l < reach and l > 0.1:
			push += d / l * (reach - l) / reach * (2.0 if root.get_node("Balance").enemy(e.type_id).get("boss", false) else 1.0)
	push += (-me) / 400.0 * 0.6 # Drift back to the middle of the page.
	_move_dir = _move_dir.lerp(push, 0.15)
	var j = _bf.joystick
	if _move_dir.length() > 0.25:
		j.active = true
		j.knob = _move_dir.normalized() * j.RADIUS * clampf(_move_dir.length(), 0.4, 1.0)
	else:
		j.active = false
		j.knob = Vector2.ZERO


func _finish() -> void:
	var drops := _log.filter(func(e: Dictionary) -> bool: return e["kind"] == "drop")
	var summary := {"agent": agent, "name": _p()["name"], "minutes": minutes, "best_line": _gs.best_line,
		"line": _gs.line, "editions": _sb.pages, "ink": _sb.ink, "ranks": _sb.ranks, "drops": drops.size(),
		"erased": _log.filter(func(e: Dictionary) -> bool: return e["kind"] == "erased").size(),
		"ring": _ring(), "owned": _gs.weapons.size(), "damage_by": _bf.damage_taken_by}
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	f.store_string(JSON.stringify({"summary": summary, "log": _log, "snapshots": _snapshots}, "  "))
	f.close()
	print("  DONE best=%d editions=%d drops=%d erased=%d -> %s" % [summary["best_line"], summary["editions"], summary["drops"], summary["erased"], out_path])
