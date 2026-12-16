extends Node
## Permanent progress that survives every New Page: Ink and Sketchbook upgrades.

signal ink_changed(total: int)
signal ranks_changed
signal met_changed

var ink := 0
var pages := 1 ## Which page this is (1 = first run).
var best_line_ever := 1
var ranks: Dictionary = {}
## Field Guide: Scribble type -> how many you've beaten. A key means you've met it.
var met: Dictionary = {}
var hints_seen: Array = [] ## Tutorial hints already shown (each shows once, ever).
var unread_guide := false ## A new Field Guide entry you haven't opened yet.


func entries() -> Array:
	return Balance.data["sketchbook"]


func entry(id: String) -> Dictionary:
	for e: Dictionary in entries():
		if e["id"] == id:
			return e
	return {}


func rank(id: String) -> int:
	return int(ranks.get(id, 0))


## Total effect of an upgrade: rank × per_rank (a percent, a flat amount or 1 for on/off).
func bonus(id: String) -> float:
	return rank(id) * float(entry(id)["per_rank"])


## Bonus as a multiplier, e.g. 3 ranks of +10% -> 1.3.
func mult(id: String) -> float:
	return 1.0 + bonus(id) / 100.0


func cost(id: String) -> int:
	var e := entry(id)
	if rank(id) >= int(e["max"]):
		return -1
	return int(round(float(e["cost"]) * pow(float(e["growth"]), rank(id))))


func describe(id: String, ranks_to_show: int) -> String:
	var e := entry(id)
	var v := ranks_to_show * float(e["per_rank"])
	return String(e["desc"]).replace("{v}", str(int(v)) if is_equal_approx(v, round(v)) else "%.1f" % v)


func buy(id: String) -> bool:
	var c := cost(id)
	if c < 0 or c > ink:
		return false
	ink -= c
	ranks[id] = rank(id) + 1
	Audio.play("upgrade", 0.0)
	ink_changed.emit(ink)
	ranks_changed.emit()
	return true


func add_ink(amount: int) -> void:
	ink += amount
	ink_changed.emit(ink)


## Ink an Eraser Spawn drops on `line`: grows with each 10-Line milestone.
func boss_ink(line: int) -> int:
	var loot := Balance.section("loot")
	var tier := maxf(1.0, line / float(loot["boss_every"]))
	return maxi(1, int(round(float(loot["boss_ink_base"]) * pow(tier, float(loot["boss_ink_exponent"])) * mult("ink_mult"))))


## Records meeting a Scribble type. Returns true the first time.
func meet(type_id: String) -> bool:
	if met.has(type_id):
		return false
	met[type_id] = 0
	unread_guide = unread_guide or type_id != "basic" # Everyone meets the basic one.
	met_changed.emit()
	return true


func count_kill(type_id: String) -> void:
	met[type_id] = int(met.get(type_id, 0)) + 1


func to_dict() -> Dictionary:
	return {"ink": ink, "pages": pages, "best_line_ever": best_line_ever, "ranks": ranks, "met": met, "hints_seen": hints_seen}


func from_dict(d: Dictionary) -> void:
	ink = int(d.get("ink", 0))
	pages = int(d.get("pages", 1))
	best_line_ever = int(d.get("best_line_ever", 1))
	hints_seen = Array(d.get("hints_seen", []))
	met = {}
	var saved_met: Dictionary = d.get("met", {})
	for id: String in saved_met:
		met[id] = int(saved_met[id])
	met_changed.emit()
	ranks = {}
	var saved: Dictionary = d.get("ranks", {})
	for id: String in saved:
		ranks[id] = int(saved[id])
	ink_changed.emit(ink)
	ranks_changed.emit()
