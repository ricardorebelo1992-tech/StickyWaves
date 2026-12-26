extends Node
## The Boss Rush, the endgame mode: once Book 12's boss is beaten, every Book's boss back to back
## (Book 1 to 12), each on its own paper, with the player's real loadout (weapons, Sketchbook,
## Friend, gear, this Edition's Margin Notes). Between bosses a short breather: a heal and one of
## three small boons (Margin Notes that last only for the rush). Erased = the run is over.
## Kept: the fastest full clear and the most bosses beaten in one run; each new best pays a little
## Ink; the first full clear gives the Crown Ring (a ring style, earned only, never sold).
##
## It plays on the Daily Page's machinery: `Daily.put_aside("rush")` puts the real notebook aside,
## the normal Battlefield plays the boss pages (Daily's hooks answer for the rush while
## `Daily.kind == "rush"`), `Daily.end_run()` scores it through `score_run()` and `Daily.restore()`
## puts the notebook back. The breather is called by the battlefield (`boss_down()`).
##
## CONTRACT:
##   active                 a Boss Rush is being played
##   order() -> Array       [{world, boss, line}] for every Book of Volume 1, in order
##   unlocked()             the last Book's boss has been beaten (or a rush is on)
##   start()                puts the notebook aside, first boss's page (call under a page turn)
##   boss_down()            a boss page was cleared: next boss (after the boons) or the end
##   take_boon(id)          the picked boon; the next boss's page follows
##   score_run() -> Dict    {time, beaten, total, cleared, new_best, new_time, best_time,
##                           furthest, reward, crown}; called by Daily.end_run()
## Saved to user://boss_rush.json (not in headless runs).

signal changed
signal run_started
signal run_ended(result: Dictionary)
signal boons_offered(choices: Array)

const PATH := "user://boss_rush.json"
const REWARD_INK := 5 ## For each new best (more bosses in one run, or a faster full clear).
const HEAL := 0.5 ## Of max HP, in the breather after each boss.
const CROWN := "crown_ring" ## The ring style earned by the first full clear.
const BREATHER := 2.6 ## Seconds between bosses (longer than the page turn).
## Small, plain boons: Margin Notes with a single effect, kept only for the rush.
const BOONS := ["sharpened", "quick_hand", "thick_lines", "tape_armor", "lucky_doodle"]

var enabled := DisplayServer.get_name() != "headless"
var path := PATH
var best_time := 0.0 ## Fastest full clear in seconds (0 = never cleared).
var furthest := 0 ## Most bosses beaten in one run.
var clears := 0
var crowned := false ## The first full clear's Crown Ring was given.
var flawless := 0 ## Bosses ever beaten in a rush without the Doodle being hit (an achievement).

var index := 0 ## The boss being fought (in `order()`).
var beaten := 0
var boons: Array = []
var picking := false ## The breather's boons are on offer: the next boss waits.
var active: bool:
	get:
		return Daily.active and Daily.kind == "rush"
var _order: Array = []
var _hurt := false ## The Doodle was hit on this boss's page.
var _last_hp := 0.0


func _ready() -> void:
	if enabled:
		load_file()
	GameState.hp_changed.connect(_on_hp)


## Notes a hit on the current boss's page (HP going down; heals and page swaps don't count).
func _on_hp(hp: float, _max_hp: float) -> void:
	if active and not Daily.swapping and not Daily.ended and hp < _last_hp - 0.001:
		_hurt = true
	_last_hp = hp


## A new boss's page: no hits yet.
func _fresh_boss() -> void:
	_hurt = false
	_last_hp = GameState.hp


## Every Book's boss in order: the Book's world index, the boss and the boss's own page.
func order() -> Array:
	if _order.is_empty():
		var worlds: Array = Balance.data.get("worlds", [])
		for i in worlds.size():
			var w: Dictionary = worlds[i]
			# Volume 1's bosses only: Volume 2's Books have their own track (and may get their own rush).
			if bool(w.get("endless", false)) or String(w.get("boss", "")) == "" or int(w.get("volume", 1)) == 2:
				continue
			_order.append({"world": i, "boss": String(w["boss"]), "line": int(w["from_line"]) + GameState.PAGES_PER_BOOK - 1})
	return _order


func total() -> int:
	return order().size()


func unlocked() -> bool:
	return active or (total() > 0 and Sketchbook.best_line_ever > int(order()[-1]["line"]))


## The paper the rush is on now: the current boss's Book.
func world_index() -> int:
	return int(order()[clampi(index, 0, total() - 1)]["world"]) if total() > 0 else 0


func current_boss() -> String:
	return String(order()[clampi(index, 0, total() - 1)]["boss"]) if total() > 0 else ""


## Puts the notebook aside and opens the first boss's page (call it while a page turn hides it).
func start() -> void:
	if Daily.active or total() == 0:
		return
	Daily.put_aside("rush")
	index = 0
	beaten = 0
	boons = []
	picking = false
	var page: Dictionary = Daily.real_snapshot()["page"].duplicate(true)
	page["line"] = int(order()[0]["line"])
	page["path"] = ""
	page["hp"] = 1.0e12 # full
	page["erased_in_book"] = false
	GameState.from_dict(page)
	Daily.swapping = false
	_fresh_boss()
	run_started.emit()
	changed.emit()


## The battlefield cleared a boss page: the breather (heal, then a boon) or, after the last, the end.
func boss_down() -> void:
	if not active or Daily.ended:
		return
	beaten += 1
	if not _hurt:
		flawless += 1
	if beaten >= total():
		Daily.end_run()
		return
	GameState.heal(GameState.max_hp * HEAL)
	Audio.play("rush_breather", 0.0)
	var choices := BOONS.duplicate()
	choices.shuffle()
	choices.resize(3)
	if DisplayServer.get_name() == "headless" or boons_offered.get_connections().is_empty():
		take_boon(String(choices[0]))
	else:
		picking = true
		boons_offered.emit(choices)


## The picked boon (a Margin Note for this rush only), then the next boss's page.
func take_boon(id: String) -> void:
	picking = false
	if not active or Daily.ended:
		return
	if not GameState.note_def(id).is_empty():
		boons.append(id)
		GameState.notes.append(id)
		GameState.recalculate()
		GameState.notes_changed.emit()
	index = mini(index + 1, total() - 1)
	GameState.line = int(order()[index]["line"])
	GameState.line_changed.emit(GameState.line)
	_fresh_boss()
	changed.emit()


## Scores the run (Daily.end_run calls this once): bests kept, the prize and the crown decided.
func score_run() -> Dictionary:
	var time := Daily.run_time
	var cleared := beaten >= total()
	var new_far := beaten > furthest
	var new_time := cleared and (best_time <= 0.0 or time < best_time)
	var crown := cleared and not crowned
	if new_far:
		furthest = beaten
	if new_time:
		best_time = time
	if cleared:
		clears += 1
	if crown:
		crowned = true
		Store.grant(CROWN)
	save()
	changed.emit()
	return {"time": time, "beaten": beaten, "total": total(), "cleared": cleared, "new_best": new_far or new_time,
		"new_time": new_time, "best_time": best_time, "furthest": furthest,
		"reward": REWARD_INK if (new_far or new_time) else 0, "crown": crown}


func restore() -> void:
	Daily.restore()


func to_dict() -> Dictionary:
	return {"best_time": best_time, "furthest": furthest, "clears": clears, "crowned": crowned, "flawless": flawless}


func from_dict(d: Dictionary) -> void:
	best_time = maxf(0.0, SaveFile.real(d.get("best_time"), 0.0))
	furthest = clampi(SaveFile.num(d.get("furthest"), 0), 0, 99)
	clears = maxi(0, SaveFile.num(d.get("clears"), 0))
	crowned = SaveFile.flag(d.get("crowned"))
	flawless = maxi(0, SaveFile.num(d.get("flawless"), 0))


func save() -> void:
	if enabled:
		SaveFile.write_json(path, to_dict())


func load_file() -> void:
	from_dict(SaveFile.read_json(path))
