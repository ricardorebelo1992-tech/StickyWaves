extends Node
## The Doodle's gear: a helmet, armour, boots and a charm. Stats only (never drawn on the
## Doodle, so skins stay clean), small ones: max HP, armour, heal per page, dodge, move speed.
## Unlike the Sketchbook's upgrades, gear drops (bosses, sometimes Elites and Treasure Pages)
## with a rarity and random side stats, can be swapped for builds, and 3 spares of one slot and
## rarity merge into 1 a rarity up. Kept forever, like gems; never sold. Tuning: data/gear.json.
##
## A piece: {"id": 3, "slot": "boots", "rarity": "rare", "stats": [{"s": "move", "v": 5.0}, ...]}
## (stats[0] is the main stat of its slot, the rest are side stats).

signal changed ## Something was found, worn, taken off or merged.
signal found(piece: Dictionary) ## A new piece dropped.

var data: Dictionary = {}
var pieces: Array[Dictionary] = [] ## Every piece owned, worn or spare.
var worn: Dictionary = {} ## slot -> the id of the piece worn there.
var _next_id := 1


func _init() -> void:
	var json := load("res://data/gear.json") as JSON
	assert(json != null, "Could not load res://data/gear.json")
	data = json.data


func slots() -> Array:
	return data["slots"]


func stat_def(stat: String) -> Dictionary:
	return data["stats"].get(stat, {})


func slot_name(slot: String) -> String:
	return String(data["names"].get(slot, slot))


# --- Making pieces ----------------------------------------------------------

## A new piece for `slot` of rarity `rarity_id`, its stats rolled (not owned yet).
func make(slot: String, rarity_id: String) -> Dictionary:
	var tier := Balance.rarity_index(rarity_id)
	var mains: Array = data["main"][slot]
	var p := {"id": _next_id, "slot": slot, "rarity": String(Balance.rarity_at(tier)["id"]), "stats": []}
	_next_id += 1
	var main := String(mains.pick_random())
	p["stats"].append({"s": main, "v": _main_value(main, tier)})
	_fill_sides(p)
	return p


func _main_value(stat: String, tier: int) -> float:
	var list: Array = stat_def(stat)["main"]
	return float(list[clampi(tier, 0, list.size() - 1)])


func _side_base(stat: String, tier: int) -> float:
	var list: Array = stat_def(stat)["side"]
	return float(list[clampi(tier, 0, list.size() - 1)])


## Rolls side stats until `p` has as many as its rarity gives (any stat but its main one).
func _fill_sides(p: Dictionary) -> void:
	var tier := Balance.rarity_index(p["rarity"])
	var want := int(data["sides"][clampi(tier, 0, data["sides"].size() - 1)])
	var pool: Array = data["stats"].keys().filter(func(s: String) -> bool: return s != p["stats"][0]["s"])
	while p["stats"].size() - 1 < want:
		var s := String(pool.pick_random())
		p["stats"].append({"s": s, "v": snappedf(_side_base(s, tier) * randf_range(0.6, 1.0), 0.1)})


## A rarity picked from `weights` (one per rarity tier).
static func pick_tier(weights: Array) -> int:
	var total := 0.0
	for x in weights:
		total += float(x)
	var roll := randf() * total
	for i in weights.size():
		roll -= float(weights[i])
		if roll < 0.0:
			return i
	return 0


## Rarity odds for `source` ("boss", "elite", a path id): bosses lean rarer every 10 Lines.
func weights_for(source: String, at_line: int) -> Array:
	var w: Array = data["weights"].get(source, data["weights"]["elite"])
	if source == "boss":
		var tier := maxi(1, at_line / int(Balance.section("loot")["boss_every"]))
		w = GameState.shift_weights(w, float(data["boss_tier_luck"]) * (tier - 1))
	return w


## Rolls a drop from `source` at `at_line`: maybe a new piece (it's kept, worn if its slot is
## empty, and announced). Returns it, or {}.
func roll_drop(source: String, at_line: int) -> Dictionary:
	if at_line < int(data["first_line"]) or randf() >= float(data["drops"].get(source, 0.0)):
		return {}
	var p := make(String(slots().pick_random()), String(Balance.rarity_at(pick_tier(weights_for(source, at_line)))["id"]))
	add(p)
	return p


## Keeps piece `p`: worn straight away if its slot is empty, else a spare.
func add(p: Dictionary, quiet := false) -> void:
	pieces.append(p)
	_next_id = maxi(_next_id, int(p["id"]) + 1)
	if worn_piece(String(p["slot"])).is_empty():
		worn[p["slot"]] = int(p["id"])
	_trim_spares()
	changed.emit()
	if not quiet:
		found.emit(p)
		Audio.play("gear_drop")
		GameState.announce("New gear: %s %s!" % [Balance.rarity(p["rarity"])["name"], slot_name(p["slot"])],
			{"kind": "gear", "piece": p})


## Too many spares: the weakest common ones go first.
func _trim_spares() -> void:
	var cap := int(data.get("max_spares", 40))
	var list := spares()
	if list.size() <= cap:
		return
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return power(a) < power(b))
	for i in list.size() - cap:
		pieces.erase(list[i])


# --- Wearing ----------------------------------------------------------------

func by_id(id: int) -> Dictionary:
	for p in pieces:
		if int(p["id"]) == id:
			return p
	return {}


## The piece worn in `slot`, or {}.
func worn_piece(slot: String) -> Dictionary:
	return by_id(int(worn.get(slot, -1)))


func is_worn(p: Dictionary) -> bool:
	return not p.is_empty() and int(worn.get(p["slot"], -1)) == int(p["id"])


## Every piece not worn, the best first within each slot.
func spares() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p in pieces:
		if not is_worn(p):
			out.append(p)
	var order := slots()
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a["slot"] != b["slot"]:
			return order.find(a["slot"]) < order.find(b["slot"])
		return power(a) > power(b))
	return out


## Puts `p` on (the piece in its slot goes back to the spares).
func wear(p: Dictionary) -> void:
	if p.is_empty() or not p in pieces:
		return
	worn[p["slot"]] = int(p["id"])
	Audio.play("gear_on")
	changed.emit()


func take_off(slot: String) -> void:
	if worn.erase(slot):
		Audio.play("take_off", 0.0)
		changed.emit()


## How strong a piece is, to sort and compare: its stats measured in Common side stats.
func power(p: Dictionary) -> float:
	var total := 0.0
	for st: Dictionary in p["stats"]:
		total += float(st["v"]) / maxf(0.01, _side_base(String(st["s"]), 0))
	return total


## The value of `stat` on piece `p` (0 if it has none).
static func value_on(p: Dictionary, stat: String) -> float:
	var total := 0.0
	for st: Dictionary in p.get("stats", []):
		if st["s"] == stat:
			total += float(st["v"])
	return total


# --- Merging ----------------------------------------------------------------

## The two spares `p` would eat in a merge: same slot and rarity, the weakest first.
func partners(p: Dictionary) -> Array[Dictionary]:
	var pool: Array[Dictionary] = []
	for o in spares():
		if o["id"] != p["id"] and o["slot"] == p["slot"] and o["rarity"] == p["rarity"]:
			pool.append(o)
	pool.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return power(a) < power(b))
	return pool.slice(0, int(data["merge"]) - 1)


func can_merge(p: Dictionary) -> bool:
	return not p.is_empty() and Balance.rarity_index(p["rarity"]) < Balance.rarity_count() - 1 \
		and partners(p).size() == int(data["merge"]) - 1


## `p` eats two spares of its slot and rarity and goes up one rarity: its main stat grows to
## the new rarity's, its side stats grow with it, and a new side stat may join.
func merge(p: Dictionary) -> bool:
	if not can_merge(p):
		return false
	for o in partners(p):
		pieces.erase(o)
	var old := Balance.rarity_index(p["rarity"])
	var tier := old + 1
	p["rarity"] = String(Balance.rarity_at(tier)["id"])
	p["stats"][0]["v"] = _main_value(String(p["stats"][0]["s"]), tier)
	for i in range(1, p["stats"].size()):
		var st: Dictionary = p["stats"][i]
		st["v"] = snappedf(float(st["v"]) * _side_base(String(st["s"]), tier) / maxf(0.01, _side_base(String(st["s"]), old)), 0.1)
	_fill_sides(p)
	Audio.play("gear_merge", 0.0)
	Sketchbook.bump("rarity_ups")
	if tier == Balance.rarity_index("legendary"):
		Sketchbook.bump("gear_legendary")
	changed.emit()
	return true


## The best piece that could merge right now (for badges), or {}.
func any_mergeable() -> Dictionary:
	for p in pieces:
		if can_merge(p):
			return p
	return {}


# --- Stats ------------------------------------------------------------------

## The total of `stat` over the worn pieces, capped (percent, or armour points).
func total(stat: String) -> float:
	var sum := 0.0
	for slot: String in slots():
		sum += value_on(worn_piece(slot), stat)
	return minf(sum, float(stat_def(stat).get("cap", 100.0)))


## Max HP multiplier from gear (1.05 = +5%).
func hp_mult() -> float:
	return 1.0 + total("max_hp") / 100.0


## Move speed multiplier from gear.
func move_mult() -> float:
	return 1.0 + total("move") / 100.0


## Chance (0..1) to dodge a hit completely.
func dodge_chance() -> float:
	return total("dodge") / 100.0


## Share of max HP healed when a page is cleared.
func page_heal() -> float:
	return total("regen") / 100.0


## "+5%" / "+1.5" for `v` of `stat`.
func format(stat: String, v: float) -> String:
	var n := str(snappedf(v, 0.1)).trim_suffix(".0")
	return "+" + n + ("%" if bool(stat_def(stat).get("percent", true)) else "")


# --- Saving -----------------------------------------------------------------

func to_dict() -> Dictionary:
	return {"pieces": pieces, "worn": worn, "next_id": _next_id}


## Takes in saved gear. Broken pieces and unknown stats are dropped.
func from_dict(d: Dictionary) -> void:
	pieces.clear()
	worn.clear()
	_next_id = maxi(1, SaveFile.num(d.get("next_id"), 1))
	var seen: Array[int] = []
	for v: Variant in SaveFile.arr(d.get("pieces")):
		var p := _clean(v)
		if not p.is_empty() and not int(p["id"]) in seen:
			seen.append(int(p["id"]))
			pieces.append(p)
			_next_id = maxi(_next_id, int(p["id"]) + 1)
	var saved_worn := SaveFile.dict(d.get("worn"))
	for slot: String in slots():
		var p := by_id(SaveFile.num(saved_worn.get(slot), -1))
		if not p.is_empty() and p["slot"] == slot:
			worn[slot] = int(p["id"])
	changed.emit()


func _clean(v: Variant) -> Dictionary:
	if not v is Dictionary:
		return {}
	var id := SaveFile.num(v.get("id"), -1)
	var slot := SaveFile.text(v.get("slot"))
	if id < 0 or not slot in slots():
		return {}
	var rarity := SaveFile.text(v.get("rarity"))
	if Balance.rarity(rarity)["id"] != rarity:
		rarity = String(Balance.rarity_at(0)["id"])
	var p := {"id": id, "slot": slot, "rarity": rarity, "stats": []}
	for st: Variant in SaveFile.arr(v.get("stats")):
		if st is Dictionary and data["stats"].has(SaveFile.text(st.get("s"))):
			var s := SaveFile.text(st.get("s"))
			# No stat is ever worth more than a Mythic main stat (a hand-edited 9999 isn't).
			p["stats"].append({"s": s, "v": clampf(SaveFile.real(st.get("v")), 0.0, _main_value(s, 99))})
	var mains: Array = data["main"][slot]
	if p["stats"].is_empty() or not String(p["stats"][0]["s"]) in mains:
		p["stats"].push_front({"s": String(mains[0]), "v": _main_value(String(mains[0]), Balance.rarity_index(rarity))})
	return p
