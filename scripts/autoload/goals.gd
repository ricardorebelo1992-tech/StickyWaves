extends Node
## Daily Doodles: three small goals a day, a reason to drop by and nothing more. No streaks,
## no timers, nothing to buy: a goal left unfinished just goes away at midnight, and one that
## was finished but not collected is paid out when the day rolls over.
##
## CONTRACT (other code relies on these):
##   goals              today's goals: [{"kind", "target", "progress", "collected"}] (3 of them)
##   kind_def(kind)     the KINDS entry ({} if unknown)
##   done(i) / ready_count()   goal i is finished; how many are finished but not collected
##   collect(i) -> Dictionary  pays goal i once: {"shavings", "ink", "gem"} ({} if it can't)
##   roll(day, best_line, has_clothes) -> Array   the goals for that day (deterministic)
##   add(kind, amount)  progress on today's goal of that kind (the game's signals call this)
##   today()            days since 1970 by the local calendar
## Progress comes from signals: Sketchbook.bumped (kills, bosses, dodges, rarity_ups),
## GameState.line_changed / notes_changed and Store.equipped_changed.
## Saved to user://goals.json (not in headless runs).

signal changed

const PATH := "user://goals.json"
const COUNT := 3
## Shavings per goal, in Lines' worth of shavings at the current Line.
const LINES_OF_SHAVINGS := 1.5
const INK_PER_GOAL := 1
## Each goal: the picture's id is the kind; `targets` to pick from; `min_line` is the best Line
## ever needed before it can come up (no goal asks for something the player can't do yet).
const KINDS := {
	"erase": {"targets": [150, 300, 500], "min_line": 1},
	"lines": {"targets": [10, 15, 25], "min_line": 1},
	"rarity_up": {"targets": [1, 2], "min_line": 1},
	"dodge": {"targets": [3, 5], "min_line": 6},
	"notes": {"targets": [2, 3], "min_line": 6},
	"boss": {"targets": [1], "min_line": 11},
	"outfit": {"targets": [1], "min_line": 1, "clothes": true},
}
## Sketchbook stats that count toward a kind.
const STATS := {"kills": "erase", "bosses": "boss", "dodges": "dodge", "rarity_ups": "rarity_up"}

var day := -1
var goals: Array = []
var enabled := DisplayServer.get_name() != "headless"
var path := PATH
var _line := 1
var _notes := 0
var _worn: Array[String] = []


func _ready() -> void:
	if enabled:
		load_goals()
	refresh_day()
	Sketchbook.bumped.connect(_on_bumped)
	GameState.line_changed.connect(_on_line)
	GameState.notes_changed.connect(_on_notes)
	GameState.page_started.connect(func() -> void: _notes = 0)
	Store.equipped_changed.connect(_on_worn)
	_line = GameState.line
	_notes = GameState.notes.size()
	_worn = Store.worn()
	# The day can roll over while the game is open.
	var t := Timer.new()
	t.wait_time = 30.0
	t.autostart = true
	t.timeout.connect(refresh_day)
	add_child(t)


func kind_def(kind: String) -> Dictionary:
	return KINDS.get(kind, {})


## Days since 1970 by the player's local calendar.
static func today() -> int:
	var d := Time.get_datetime_dict_from_system()
	return floori(Time.get_unix_time_from_datetime_dict({"year": d["year"], "month": d["month"], "day": d["day"]}) / 86400.0)


## The goals for `day`: the same for everyone who has got as far. Kinds are shuffled with the
## day as the seed and the first three the player can do are taken.
static func roll(for_day: int, best_line: int, has_clothes: bool) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("daily_doodles_%d" % for_day)
	var kinds: Array = KINDS.keys()
	kinds.sort()
	for i in range(kinds.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: Variant = kinds[i]
		kinds[i] = kinds[j]
		kinds[j] = tmp
	var out: Array = []
	for kind: String in kinds:
		var def: Dictionary = KINDS[kind]
		var targets: Array = def["targets"]
		var target := int(targets[rng.randi_range(0, targets.size() - 1)])
		if best_line < int(def["min_line"]) or (bool(def.get("clothes", false)) and not has_clothes):
			continue
		if out.size() < COUNT:
			out.append({"kind": kind, "target": target, "progress": 0, "collected": false})
	return out


## Starts a new set of goals when the date has changed (paying any left uncollected).
func refresh_day() -> void:
	var now := today()
	if now == day and goals.size() == COUNT:
		return
	if day >= 0:
		for i in goals.size():
			collect(i, true)
	day = now
	goals = roll(day, Sketchbook.best_line_ever, _has_clothes())
	save()
	changed.emit()


func _has_clothes() -> bool:
	for id: String in Store.owned:
		if Store.slot_of(id) != "":
			return true
	return false


func done(i: int) -> bool:
	return i >= 0 and i < goals.size() and int(goals[i]["progress"]) >= int(goals[i]["target"])


func ready_count() -> int:
	var n := 0
	for i in goals.size():
		if done(i) and not bool(goals[i]["collected"]):
			n += 1
	return n


## Adds `amount` to today's goal of `kind`, if there is one.
func add(kind: String, amount := 1) -> void:
	if amount <= 0 or Daily.active or Daily.swapping:
		return # The Daily Page is a page of its own: it doesn't count toward the goals.
	refresh_day()
	for i in goals.size():
		var g: Dictionary = goals[i]
		if g["kind"] != kind or done(i):
			continue
		g["progress"] = mini(int(g["target"]), int(g["progress"]) + amount)
		if done(i):
			Audio.play("stamp")
		save()
		changed.emit()


## Pays goal `i` (once): shavings worth a few Lines and a drop of Ink; the last of the three
## adds a Chipped gem (gems outlive a New Edition, stickers don't). `quiet` skips the sound (used when yesterday's goals are paid at midnight).
func collect(i: int, quiet := false) -> Dictionary:
	if not done(i) or bool(goals[i]["collected"]):
		return {}
	goals[i]["collected"] = true
	var got := {
		"shavings": GameState.earn_shavings(GameState.line_reward(GameState.line) * LINES_OF_SHAVINGS),
		"ink": INK_PER_GOAL,
		"gem": "",
	}
	Sketchbook.add_ink(INK_PER_GOAL)
	var all := true
	for g: Dictionary in goals:
		all = all and bool(g["collected"])
	if all:
		got["gem"] = GameState.roll_gem()
		GameState.add_gem(got["gem"], true)
		Sketchbook.bump("goal_days")
	if not quiet:
		Audio.play("prize_all" if all else "collect", 0.0 if all else 0.08)
	save()
	changed.emit()
	return got


func _on_bumped(stat: String, amount: int) -> void:
	if STATS.has(stat):
		add(STATS[stat], amount)


func _on_line(l: int) -> void:
	if l > _line:
		add("lines", l - _line)
	_line = l


func _on_notes() -> void:
	var n := GameState.notes.size()
	if n > _notes:
		add("notes", n - _notes)
	_notes = n


## Putting on a piece of clothing that wasn't worn a moment ago.
func _on_worn() -> void:
	var now := Store.worn()
	for id in now:
		if not id in _worn:
			add("outfit")
			break
	_worn = now


func to_dict() -> Dictionary:
	return {"day": day, "goals": goals}


func from_dict(d: Dictionary) -> void:
	day = int(d.get("day", -1))
	goals = []
	for g: Variant in d.get("goals", []):
		if g is Dictionary and KINDS.has(String(g.get("kind", ""))):
			goals.append({"kind": String(g["kind"]), "target": maxi(1, int(g.get("target", 1))),
				"progress": maxi(0, int(g.get("progress", 0))), "collected": bool(g.get("collected", false))})
	if goals.size() != COUNT:
		day = -1 # A broken file: roll today's goals afresh.


func save() -> void:
	if not enabled:
		return
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(to_dict()))


func load_goals() -> void:
	if not FileAccess.file_exists(path):
		return
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if d is Dictionary:
		from_dict(d)
