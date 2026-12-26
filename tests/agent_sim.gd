extends SceneTree
## Plays The Last Doodle headless as one of five player "agents", from a fresh save, and writes
## a full JSON log: every weapon that dropped (when, where, what, from what), every decision the
## agent made (Sharpener buys, merges, ring changes, stickers, Sketchbook buys, New Editions) and every
## announcement the game made (Margin Notes, paths, bosses, erasures...), plus a snapshot a minute.
##
## Run: godot --headless --fixed-fps 60 -s res://tests/agent_sim.gd -- <agent> <minutes> <seed> <out.json> [start=<line>] [patch=<json>] [track=v2]
## track=v2 (with start > 120) plays Volume 2's Books instead of The Last Page.
## With start=<line> the run begins at that Line with the state of a player who got there (see
## _late_start), to measure the late Books that fresh-save runs never reach.
## Agents:
##   ana    AFK: never touches anything, never moves.
##   bruno  Casual: opens the menus every 2 minutes (Sharpener until short, merge, best ring),
##          spends Ink every 5 minutes, flips a New Edition after 5 erasures with no new best. Doesn't move.
##   carla  Active: checks every half second, buys from the Sharpener and merges, spends Ink on the core
##          upgrades, flips after 3 stuck erasures, and dodges with the joystick.
##   diogo  Focused: like Carla but Ink into damage first;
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
var _dmg_at_erase := {} ## damage_taken_by at the last erasure, to tell what did this life in.
var _erase_frame := 0
var _boss_seen := -1.0 ## HP fraction of the boss last seen on the page (the field clears before "Erased!").
var start_line := 0 ## 0 = fresh save; otherwise the Line the run starts on (see _late_start).
var start_track := "" ## "v2": a late start on Volume 2's track.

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
const OBJECTIVES := ["kraken_tentacle", "exam_question", "machine_part"] ## What _dodge walks to.
const SKETCH_REST := ["ink_mult", "shavings_bonus", "regen", "ring_size", "start_weapon", "start_shavings", "loot_luck",
	"upgrade_discount", "bow_speed", "sword_cone", "staff_aoe", "boss_extra_loot", "smudge_rate", "seventh_slot"]


func _merge(into: Dictionary, patch: Dictionary) -> void:
	for k in patch:
		if patch[k] is Dictionary and into.get(k) is Dictionary:
			_merge(into[k], patch[k])
		else:
			into[k] = patch[k]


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
		for a: String in args.slice(4):
			if a.begins_with("start="):
				start_line = int(a.substr(6))
			elif a.begins_with("track="):
				start_track = a.substr(6)
			elif a.begins_with("patch="):
				# A JSON file whose sections are merged over data/balance.json (try a tuning without editing it).
				var patch: Variant = JSON.parse_string(FileAccess.get_file_as_string(a.substr(6)))
				if patch is Dictionary:
					_merge(root.get_node("Balance").data, patch)
		_gs = root.get_node("GameState")
		_sb = root.get_node("Sketchbook")
		_fresh_save()
		_gs.announced.connect(_on_announced)
		root.add_child(load("res://scenes/main.tscn").instantiate())
		seed(int(args[2]) if args.size() > 2 else 1) # Again: main.gd calls randomize() in _ready.
		_gs.start_page()
		_bf = root.get_node("Main/Battlefield")
		for w: Dictionary in _gs.weapons:
			_known_ids[w["id"]] = true
			_add("start", "Starts with %s" % _gs.weapon_name(w), {"weapon": _gs.weapon_name(w), "type": w["type"], "rarity": w["rarity"]})
		_ring_sig = _ring()
		print("agent=%s (%s) minutes=%d start=%d" % [agent, _p()["name"], minutes, start_line])
		return false
	if _frame == 2 and start_line > 1:
		# Frame 2, not 1: main.gd redraws the world for Line 1 in a deferred call on its first frame.
		_late_start(start_line)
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
	if _frame % 10 == 0:
		_watch_boss()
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
		var why := _erase_details()
		_add(kind, text, why)
		print("  %s erased on line %d: %s boss %.2f%s" % [_t(), _gs.line, why["took"], why["boss_hp"], _exam_report()])
		return
	elif text.begins_with("Margin Note"):
		kind = "note"
	elif text.ends_with("is coming!"):
		kind = "boss_coming"
	elif text.contains("beaten"):
		kind = "beaten"
		print("  %s %s (line %d)%s" % [_t(), text, _gs.line, _exam_report()])
	elif text == "The last Scribbles charge in!":
		kind = "stall"
		var parts: Array[String] = []
		for e in _bf.enemies:
			parts.append("%s at %s hp %.0f/%.0f%s" % [e.type_id, e.position.round(), e.hp, e.max_hp, "" if e.is_targetable() else " (can't be hit)"])
		text += " Left: " + ", ".join(parts) + " | page event: " + _bf.page_event
	elif text.begins_with("Merged into") or text.contains("dropped a") or text.begins_with("Dropped:") or text.begins_with("First time beaten"):
		return # Logged with more detail elsewhere.
	_add(kind, text)


## What erased the Doodle: the damage it took this life by source (top 3, rounded), how long the
## life lasted, and how much HP any boss on the page had left.
func _erase_details() -> Dictionary:
	var life := {}
	for k: String in _bf.damage_taken_by:
		var d := float(_bf.damage_taken_by[k]) - float(_dmg_at_erase.get(k, 0.0))
		if d > 0.5:
			life[k] = d
	_dmg_at_erase = _bf.damage_taken_by.duplicate()
	var keys := life.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return life[a] > life[b])
	var top := {}
	for k: String in keys.slice(0, 3):
		top[k] = int(round(life[k]))
	var boss_hp := _boss_seen
	_boss_seen = -1.0
	var out := {"life_s": (_frame - _erase_frame) / 60, "took": top, "max_hp": int(_gs.max_hp), "boss_hp": boss_hp}
	_erase_frame = _frame
	return out


func _watch_boss() -> void:
	for e in _bf.enemies:
		if root.get_node("Balance").enemy(e.type_id).get("boss", false):
			_boss_seen = snappedf(e.hp / e.max_hp, 0.01)
			if e.type_id == "final_exam" and _frame % 60 == 0:
				_exam_probe(e)
			return
	if _gs.line % 10 != 0:
		_boss_seen = -1.0


## The Final Exam fight, once a second: is it shielded, and how far are its questions from the
## Doodle? Printed when the attempt ends (see _on_announced).
var _exam := {}
func _exam_probe(exam: Node) -> void:
	var q := 0
	var qd := 0.0
	for e in _bf.enemies:
		if e.type_id == "exam_question" and not e.dying:
			q += 1
			qd += e.body_center().distance_to(_bf.ring.position)
	_exam["s"] = int(_exam.get("s", 0)) + 1
	if q > 0:
		_exam["shielded"] = int(_exam.get("shielded", 0)) + 1
		_exam["qd"] = float(_exam.get("qd", 0.0)) + qd / q
	_exam["ed"] = float(_exam.get("ed", 0.0)) + exam.body_center().distance_to(_bf.ring.position)


func _exam_report() -> String:
	if _exam.is_empty():
		return ""
	var s := int(_exam["s"])
	var sh := int(_exam.get("shielded", 0))
	var out := " exam %ds shielded %ds q-dist %.0f exam-dist %.0f" % [s, sh, float(_exam.get("qd", 0.0)) / maxi(1, sh), float(_exam["ed"]) / s]
	_exam = {}
	return out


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
	while _gs.can_sharpen():
		var cost: int = _gs.sharpener_price()
		var got: Dictionary = _gs.sharpen()
		if got.is_empty():
			break
		_known_ids[got["id"]] = true
		_add("sharpen", "Sharpened %s for %d shavings" % [_gs.weapon_name(got), cost],
			{"weapon": _gs.weapon_name(got), "type": got["type"], "rarity": got["rarity"], "cost": cost})
	var m: Dictionary = _gs.any_mergeable()
	while not m.is_empty():
		var before: String = _gs.weapon_name(m)
		if not _gs.merge(m):
			break
		_add("merge", "Merged 3x %s into %s" % [before, _gs.weapon_name(m)], {"weapon": _gs.weapon_name(m), "rarity": m["rarity"]})
		m = _gs.any_mergeable()
	_gs.equip_best()
	for kind in _gs.stickers.keys():
		for w: Dictionary in _gs.equipped:
			if not w.is_empty() and _gs.stick(w, kind):
				_add("sticker", "Stuck a %s sticker on %s" % [kind, _gs.weapon_name(w)])
				break


func _sketch() -> void:
	_buy_sketches()
	# From a late start, a New Edition with nothing left to buy in the Sketchbook only throws the
	# page away for Ink that buys nothing (agents don't level Friends), so a sensible player keeps
	# pushing instead. Fresh-save runs never meet this (the Sketchbook isn't full by then).
	if start_line > 1 and _sketchbook_full():
		return
	if int(_p()["flip_after"]) > 0 and _page_erasures >= int(_p()["flip_after"]) and _gs.new_page_ink() >= 8:
		var ink: int = _gs.new_page_ink()
		_add("new_edition", "New Edition at Line %d (best this page %d): +%d Ink" % [_gs.line, _gs.page_best, ink], {"ink": ink})
		_page_erasures = 0
		_page_best = 0
		_gs.new_page()


func _sketchbook_full() -> bool:
	for e: Dictionary in _sb.entries():
		if _sb.cost(String(e["id"])) >= 0:
			return false
	return true


## Spends Ink the agent's way: the cheapest of its sketch_order first, then the cheapest of the rest.
func _buy_sketches() -> void:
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


# --- Late start ---------------------------------------------------------------
# Assumptions, all taken from the round-11 fresh-save runs (agents/r11 and r11b, 3 hours each,
# bruno/carla/diogo/eva), the only data on players who reached Book 5 and beyond:
#  * Ink: the whole Sketchbook costs 2034 Ink. Agents had spent 1050-1190 of it when they first
#    reached Line 50, and every agent that got past Line 55 had it full (2034) by Line 55-63.
#    So the budget is 1190 at Line 50 plus 85 per Line after it (full from about Line 61), spent
#    with the agent's own sketch_order logic.
#  * Editions: at Line 50 bruno was on his 3rd-4th Edition, carla her 4th-5th, diogo his 4th-6th
#    (he flips earliest); one more every ~20 Lines after that (bruno 5th at 79, carla 8th at 63).
#  * Ring: at Line 50 the ring was Legendary with 0-1 Mythic (a few Epics); at Lines 60-79 it was
#    Legendary with 1-3 Mythics (bruno at 79: 2). Extrapolated: one Mythic more every 10 Lines,
#    1 at Line 51 .. 7 at 111, the rest Legendary, plus 3 Legendary spares (agents owned 9-12).
#    Each weapon is the best (weapon_power) of 3 random types that can drop at that Line, as
#    "Equip best" keeps the strongest of what dropped. Traits roll as usual.
#  * Stickers: agents stuck about 0.4 a Line on the Edition that got to 50: that many random
#    stickers go on the sheet and the agent's next shop sticks them.
#  * Margin Notes: picked the way a headless run picks them, for every Line that would have
#    offered them on the way up this Edition (Page 1 and 5 of each Book).
#  * Every boss before the start Line was beaten once (showcase drops already given, "bosses"
#    stat), every Doodle Friend is unlocked at level 1 (agents never level them), Cat comes along.
#  * Shavings start at 0 (carla and diogo spend them all as they come; bruno's hoard buys
#    nothing: Legendary is the top upgrade, Mythic only comes from merges).
const LATE_EDITIONS := {"bruno": 4, "carla": 5, "diogo": 6, "ana": 3, "eva": 3}


func _late_start(at_line: int) -> void:
	var bal: Node = root.get_node("Balance")
	_sb.pages = int(LATE_EDITIONS.get(agent, 4)) + maxi(0, at_line - 51) / 20
	_sb.best_line_ever = at_line
	_sb.ink = 1190 + 85 * maxi(0, at_line - 50)
	_buy_sketches()
	for id: String in bal.data.get("friends", {}):
		_sb.friends[id] = 1
	_sb.friend = "cat"
	_sb.friends_changed.emit()
	var bosses := 0
	for w: Dictionary in bal.data["worlds"]:
		var boss_line := int(w["from_line"]) + 9
		if boss_line < at_line:
			bosses += 1
			_sb.stats["showcase_" + String(w["boss"])] = 1
	_sb.stats["bosses"] = bosses
	_sb.stats["pages"] = _sb.pages - 1
	if start_track == "v2" and at_line > 120:
		# On Volume 2: the choice made, the track switched (its Editions start at Book 13).
		_sb.hints_seen.append_array(["volume_choice", "volume_1_end", "volume_2_transition"])
		_gs.track = "v2"
		_gs.edition_from = 121
		_sb.bests["v2"] = at_line
	# The page itself.
	if start_track != "":
		_gs.track = start_track
		_gs.edition_from = mini(at_line, 121)
	_gs.line = at_line
	_gs.page_best = at_line
	_gs.best_line = at_line
	_gs.paths_upto = at_line - 1
	for l in range(2, at_line):
		if _gs.notes_due(l):
			_gs.offer_notes(l)
	_gs.notes_upto = at_line - 1 # Line at_line itself offers its notes when it starts, as usual.
	for w: Dictionary in _gs.weapons.duplicate():
		_gs.unequip(w)
	_gs.weapons.clear()
	_gs.recalculate()
	var mythics := clampi((at_line - 41) / 10, 1, 7)
	var count: int = _gs.equipped.size() + 3
	for i in count:
		var rarity := "mythic" if i < mythics else "legendary"
		var best: Dictionary = {}
		for k in 3:
			var w: Dictionary = _gs.make_weapon(_gs.weapon_types().pick_random(), rarity)
			if best.is_empty() or _gs.weapon_power(w) > _gs.weapon_power(best):
				best = w
		_gs.add_weapon(best)
	_gs.equip_best()
	for i in int(round(0.4 * at_line)):
		_gs.add_sticker(_gs.roll_sticker())
	_gs.shavings = 0
	_gs.set_hp(_gs.max_hp)
	for w: Dictionary in _gs.weapons:
		_known_ids[w["id"]] = true
	_page_best = at_line
	_gs.line_changed.emit(at_line)
	_gs.shavings_changed.emit(0)
	_gs.loadout_changed.emit()
	# A player who got here has merged, equipped and stuck those stickers long ago: shop once now,
	# or a casual agent (first shop at 2 min) fights the first pages with bare weapons and slides back.
	_shop()
	_ring_sig = _ring()
	_add("late_start", "Starts at Line %d: Edition %d, %d Ink spent, %d Margin Notes, ring %s" % [at_line, _sb.pages,
		_spent_ink(), _gs.notes.size(), _ring()], {"ink_left": _sb.ink, "ranks": _sb.ranks.duplicate()})
	print("  late start line %d ed %d ink left %d notes %d ring %s" % [at_line, _sb.pages, _sb.ink, _gs.notes.size(), _ring()])


func _spent_ink() -> int:
	var total := 0
	for e: Dictionary in _sb.entries():
		var id := String(e["id"])
		for r in _sb.rank(id):
			total += int(round(float(e["cost"]) * pow(float(e["growth"]), r)))
	return total


## Walks away from nearby Scribbles (a kiter keeps a wider berth) and back toward the middle.
## When a boss hides behind something that has to be broken first (Kraken Tentacles, Exam
## Questions, Machine parts), walks over to the nearest one instead, as a player would.
func _dodge() -> void:
	var me: Vector2 = _bf.player.position
	var push := Vector2.ZERO
	var reach := 260.0 if bool(_p()["kite"]) else 150.0
	var goal: Node2D = null
	for e in _bf.enemies:
		if e.type_id in OBJECTIVES and not e.dying and (goal == null or me.distance_to(e.position) < me.distance_to(goal.position)):
			goal = e
	# The Metronome: stand beside it, out of its arm's swing; while it winds up, go and hit it.
	var spot := Vector2.INF
	for e in _bf.enemies:
		if e.type_id == "the_metronome" and not e.dying:
			var side := signf(me.x - e.position.x) if absf(me.x - e.position.x) > 1.0 else 1.0
			spot = e.body_center() + Vector2(side * 60.0, 60.0) if e._rest_left > 0.0 else e.position + Vector2(side * 170.0, 40.0)
	for e in _bf.enemies:
		if e == goal or (spot != Vector2.INF and e.type_id == "the_metronome"):
			continue
		var d: Vector2 = me - e.position
		var l := d.length()
		if l < reach and l > 0.1:
			push += d / l * (reach - l) / reach * (2.0 if root.get_node("Balance").enemy(e.type_id).get("boss", false) else 1.0)
	if spot != Vector2.INF:
		if me.distance_to(spot) > 30.0:
			push += (spot - me).normalized() * 0.9
	elif goal == null:
		push += (-me) / 400.0 * 0.6 # Drift back to the middle of the page.
	elif me.distance_to(goal.position) > 120.0:
		push += (goal.position - me).normalized() * 0.9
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
		"ring": _ring(), "owned": _gs.weapons.size(), "damage_by": _bf.damage_taken_by, "start_line": start_line}
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	f.store_string(JSON.stringify({"summary": summary, "log": _log, "snapshots": _snapshots}, "  "))
	f.close()
	print("  DONE best=%d editions=%d drops=%d erased=%d -> %s" % [summary["best_line"], summary["editions"], summary["drops"], summary["erased"], out_path])
