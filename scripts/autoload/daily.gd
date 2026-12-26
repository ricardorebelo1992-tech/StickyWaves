extends Node
## The Daily Page: one page a day, the same for everyone (seeded from the UTC date). A random
## Book's paper and Scribbles, one twist (fast Scribbles, a single weapon, giant bosses or ink
## rain) and a fixed loadout with no Sketchbook upgrades, so it's fair. Retries are free; only
## the best score of the day counts. The first run of a day pays a few drops of Ink (no gems,
## nothing for sale).
##
## How a run works: `start()` puts the real notebook aside (a deep copy of the save snapshot)
## and swaps in the daily page; the normal Battlefield then plays it, with small hooks asking
## Daily about the twist (`tweak`, `boss_every`, `forced_event`, `pool_line`). When the Doodle is
## erased (or the player gives up) `end_run()` scores it; `restore()` puts the notebook back.
## While a run is on, SaveGame saves the notebook that was put aside, never the daily page.
##
## The Boss Rush (`BossRush`) plays on the same machinery: `put_aside("rush")` / `restore()`,
## with `kind` telling the hooks which special run is on (`active` is true for both).
##
## CONTRACT (other code relies on these):
##   active                  a special run (daily page or boss rush) is being played; the real
##                           notebook is put aside (GameState / Battlefield / Goals hooks check it)
##   kind                    "daily" or "rush" while active
##   swapping                the notebook is being swapped in or out (no page-turn / Book news)
##   today() -> int          days since 1970 by the UTC calendar
##   page_for(day) -> Dict   {"world": index, "twist": id, "seed": int}, the same for everyone
##   score_of(time, kills)   the score: 10 per Scribble erased + 1 per second survived
##   record(day, time, kills) -> Dictionary   keeps the best, pays the reward once a day
##   best_of(day) / rewarded(day)
## Saved to user://daily.json (not in headless runs).

signal changed
signal run_started
signal run_ended(result: Dictionary) ## {score, time, kills, best, new_best, reward}

const PATH := "user://daily.json"
const TWISTS := ["fast", "one_weapon", "giant", "ink_rain"]
const UNLOCK_LINE := 11 ## Book 1 beaten.
const REWARD_INK := 3
const KEEP_DAYS := 30
const FAST_SPEED := 1.8
const GIANT_SCALE := 1.6
const GIANT_HP := 1.3
const WORLD_WEIGHT := 3.0 ## The Book's own Scribbles come this much more often.
## A late Book's Scribbles are drawn for a late Line; on the daily page they start at page 1, so
## they come softened to about a first Book's strength.
const WORLD_SOFTEN := 0.55

var enabled := DisplayServer.get_name() != "headless"
var path := PATH
var best: Dictionary = {} ## "day" -> {"score", "time", "kills", "tries"}
var paid: Array = [] ## Days whose reward was paid.

var active := false
var kind := "" ## Which special run is on: "daily" or "rush" (BossRush).
var swapping := false
var ended := false
var run_day := -1
var run_page: Dictionary = {}
var run_time := 0.0
var run_kills := 0
var _saved: Dictionary = {} ## The real notebook while a run is on: {"sketchbook", "page"}.


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	if enabled:
		load_file()
	Sketchbook.bumped.connect(func(stat: String, amount: int) -> void:
		if active and not ended and stat == "kills":
			run_kills += amount)


func _process(delta: float) -> void:
	if active and not ended:
		run_time += delta


## Days since 1970 by the UTC calendar: everyone's day changes at the same moment.
static func today() -> int:
	return floori(Time.get_unix_time_from_system() / 86400.0)


## The Books a daily page can be on (every Book of Volume 1; not the endless Last Page).
static func books() -> Array:
	var out: Array = []
	var worlds: Array = Balance.data.get("worlds", [])
	for i in worlds.size():
		if not bool(worlds[i].get("endless", false)) and int(worlds[i].get("volume", 1)) == 1:
			out.append(i)
	return out


## Today's page for everyone: which Book, which twist and the seed for its loadout and spawns.
static func page_for(day: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("daily_page_%d" % day)
	var list := books()
	var world := int(list[rng.randi_range(0, list.size() - 1)]) if not list.is_empty() else 0
	var twist: String = TWISTS[rng.randi_range(0, TWISTS.size() - 1)]
	return {"world": world, "twist": twist, "seed": rng.randi()}


static func score_of(time: float, kills: int) -> int:
	return kills * 10 + int(time)


func unlocked() -> bool:
	return active or Sketchbook.best_line_ever >= UNLOCK_LINE


func best_of(day: int) -> Dictionary:
	return SaveFile.dict(best.get(str(day)))


func best_score(day: int) -> int:
	return SaveFile.num(best_of(day).get("score"), 0)


func rewarded(day: int) -> bool:
	return day in paid


func world_def(page: Dictionary) -> Dictionary:
	var worlds: Array = Balance.data.get("worlds", [])
	return worlds[clampi(int(page.get("world", 0)), 0, worlds.size() - 1)] if not worlds.is_empty() else {}


## The Book's own Scribble to show in pictures (its first one), or the plain Scribble.
func scribble_of(page: Dictionary) -> String:
	var wid := String(world_def(page).get("id", ""))
	var pick := "basic"
	var first := 99999
	var defs: Dictionary = Balance.data.get("enemies", {})
	for id: String in defs:
		var d: Dictionary = defs[id]
		if d.get("special", false) or not d.get("spawnable", true) or not d.has("world"):
			continue
		var home: Variant = d["world"]
		var here: bool = (wid in home) if home is Array else String(home) == wid
		if here and int(d["first_line"]) < first:
			first = int(d["first_line"])
			pick = id
	return pick


## The fixed loadout: three Uncommon weapons, or one Epic bow on a "one weapon" day.
static func loadout(page: Dictionary) -> Array:
	if String(page.get("twist", "")) == "one_weapon":
		return [{"type": "bow", "rarity": "epic"}]
	return [{"type": "sword", "rarity": "uncommon"}, {"type": "bow", "rarity": "uncommon"}, {"type": "staff", "rarity": "uncommon"}]


# --- Hooks the fight asks while a run is on -------------------------------------------------------

func twist() -> String:
	return String(run_page.get("twist", "")) if daily_on() else ""


## A Daily Page run (not a Boss Rush) is on.
func daily_on() -> bool:
	return active and kind != "rush"


func world_index() -> int:
	if active and kind == "rush":
		return BossRush.world_index()
	return int(run_page.get("world", 0))


## The Book number shown on the page heading during a run.
func book() -> int:
	return world_index() + 1


## Bosses every 10 pages, every 5 on a giant day.
func boss_every() -> int:
	if active and kind == "rush":
		return int(Balance.section("loot")["boss_every"])
	return 5 if twist() == "giant" else 10


## The event every normal page has on this day ("" = rolled as usual).
func forced_event() -> String:
	return "ink_rain" if twist() == "ink_rain" else ""


## When a Book's own Scribble can first come on the daily page: as many pages in as it is in its Book.
func pool_line(def: Dictionary) -> int:
	var first := int(def["first_line"])
	if def.has("world") and not (active and kind == "rush"):
		first = maxi(1, first - int(world_def(run_page).get("from_line", 1)) + 1)
	return first


func pool_weight(def: Dictionary) -> float:
	return float(def["weight"]) * (WORLD_WEIGHT if def.has("world") and not (active and kind == "rush") else 1.0)


## A Scribble just put on the daily page: the day's twist changes it.
func tweak(e: Enemy) -> void:
	if active and kind == "rush":
		return # The Boss Rush plays every boss as it is on its own page.
	var def := Balance.enemy(e.type_id)
	if def.has("world") or (def.get("boss", false) and world_index() > 0) or not def.get("spawnable", true):
		e.max_hp *= WORLD_SOFTEN
		e.hp = e.max_hp
		e.damage *= WORLD_SOFTEN
	match twist():
		"fast":
			e.speed *= FAST_SPEED
		"giant":
			if Balance.enemy(e.type_id).get("boss", false):
				e.height *= GIANT_SCALE
				e.line_width *= GIANT_SCALE
				e.hit_radius *= GIANT_SCALE
				e.max_hp *= GIANT_HP
				e.hp = e.max_hp


# --- A run ------------------------------------------------------------------------------------------

## Puts the notebook aside and starts today's page (call it while a page turn hides the screen).
func start() -> void:
	if active:
		return
	run_day = today()
	run_page = page_for(run_day)
	put_aside("daily")
	seed(int(run_page["seed"])) # the same spawns and traits for everyone, as far as play allows
	# No upgrades, no Friend, no Ink to spend; every Scribble counts as met (no news pop-ups).
	var sb: Dictionary = _saved["sketchbook"].duplicate(true)
	sb["ranks"] = {}
	sb["friend"] = ""
	sb["ink"] = 0
	var met: Dictionary = SaveFile.dict(sb.get("met"))
	for id: String in Balance.data.get("enemies", {}):
		if not met.has(id):
			met[id] = 0
	sb["met"] = met
	Sketchbook.from_dict(sb)
	var weapons: Array = []
	var slots: Array = []
	for i in loadout(run_page).size():
		var entry: Dictionary = loadout(run_page)[i]
		var w := GameState.make_weapon(String(entry["type"]), String(entry["rarity"]))
		w["id"] = i + 1
		weapons.append(w)
		slots.append(i + 1)
	GameState.from_dict({"line": 1, "best_line": 1, "page_best": 1, "shavings": 0, "hp": 1.0e9, "weapons": weapons,
		"equipped": slots, "next_weapon_id": weapons.size() + 1, "notes_upto": 9999, "paths_upto": 9999})
	swapping = false
	var b := best_of(run_day)
	b["tries"] = SaveFile.num(b.get("tries"), 0) + 1
	b["score"] = SaveFile.num(b.get("score"), 0)
	best[str(run_day)] = b
	save()
	run_started.emit()
	changed.emit()


## Puts the real notebook aside (a deep copy) and starts the clock for a special run of `k`
## ("daily" or "rush"). Leaves `swapping` on: the caller loads its run, then turns it off.
func put_aside(k: String) -> void:
	_saved = {"sketchbook": Sketchbook.to_dict().duplicate(true), "page": GameState.to_dict().duplicate(true)}
	run_time = 0.0
	run_kills = 0
	ended = false
	kind = k
	swapping = true
	active = true


## Scores the run (once): the best of the day is kept and the day's reward paid into the notebook
## that was put aside. The daily page stays on screen until `restore()`. A Boss Rush is scored by
## BossRush (and its own `run_ended` signal fires instead).
func end_run() -> Dictionary:
	if not active or ended:
		return {}
	ended = true
	var rush := kind == "rush"
	var result := BossRush.score_run() if rush else record(run_day, run_time, run_kills)
	if int(result.get("reward", 0)) > 0 and _saved.has("sketchbook"):
		_saved["sketchbook"]["ink"] = SaveFile.num(_saved["sketchbook"].get("ink"), 0) + int(result["reward"])
	SaveGame.save_game()
	if rush:
		BossRush.run_ended.emit(result)
	else:
		run_ended.emit(result)
	return result


## Puts the real notebook back (call it while a page turn hides the screen).
func restore() -> void:
	if not active:
		return
	if not ended:
		end_run()
	swapping = true
	# Off the run before the notebook comes back: its line_changed must look the Line up on the
	# notebook's own Book (still "active", the page kept the Daily/Rush paper after a run).
	active = false
	kind = ""
	Sketchbook.from_dict(_saved.get("sketchbook", {}))
	GameState.from_dict(_saved.get("page", {}))
	swapping = false
	ended = false
	_saved = {}
	randomize()
	SaveGame.save_game()
	changed.emit()


## Keeps the day's best and pays the reward the first time a run of that day ends.
## Returns {score, time, kills, best, new_best, reward}.
func record(day: int, time: float, kills: int) -> Dictionary:
	var score := score_of(time, kills)
	var b := best_of(day)
	var old := SaveFile.num(b.get("score"), 0)
	var new_best := score > old
	if new_best:
		b["score"] = score
		b["time"] = int(time)
		b["kills"] = kills
	b["tries"] = maxi(1, SaveFile.num(b.get("tries"), 0))
	best[str(day)] = b
	var reward := 0
	if not rewarded(day):
		paid.append(day)
		reward = REWARD_INK
	_trim()
	save()
	changed.emit()
	return {"score": score, "time": time, "kills": kills, "best": maxi(score, old), "new_best": new_best, "reward": reward}


## A save code or the cloud is replacing the notebook mid-run: that notebook wins, the run is dropped.
func drop() -> void:
	if not active:
		return
	active = false
	kind = ""
	ended = false
	_saved = {}
	changed.emit()


## The notebook to save while a run is on: the one put aside, never the daily page.
func real_snapshot() -> Dictionary:
	return {"sketchbook": _saved.get("sketchbook", {}), "page": _saved.get("page", {})}


func _trim() -> void:
	var cut := today() - KEEP_DAYS
	for k: String in best.keys():
		if int(k) < cut:
			best.erase(k)
	paid = paid.filter(func(d: Variant) -> bool: return int(d) >= cut)


func to_dict() -> Dictionary:
	return {"best": best, "paid": paid}


func from_dict(d: Dictionary) -> void:
	best = {}
	var saved := SaveFile.dict(d.get("best"))
	for k: Variant in saved:
		var v := SaveFile.dict(saved[k])
		if String(k).is_valid_int():
			best[String(k)] = {"score": maxi(0, SaveFile.num(v.get("score"))), "time": maxi(0, SaveFile.num(v.get("time"))),
				"kills": maxi(0, SaveFile.num(v.get("kills"))), "tries": maxi(0, SaveFile.num(v.get("tries")))}
	paid = []
	for x: Variant in SaveFile.arr(d.get("paid")):
		var n := SaveFile.num(x, -1)
		if n >= 0 and not n in paid:
			paid.append(n)


func save() -> void:
	if enabled:
		SaveFile.write_json(path, to_dict())


func load_file() -> void:
	from_dict(SaveFile.read_json(path))
