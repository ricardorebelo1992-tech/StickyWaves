extends Node
## Permanent progress that survives every New Page: Ink and Sketchbook upgrades.

signal ink_changed(total: int)
signal ranks_changed
signal met_changed
signal achievements_changed
signal friends_changed
signal skin_changed
signal stars_changed
signal gems_changed
signal bumped(stat: String, amount: int) ## A lifetime stat went up (Daily Doodles listen).

## The Boss Rush clear time (seconds) for the Rush Hour achievement.
const RUSH_FAST := 600.0
## Achievement stats worked out from what you own right now, not stored (see stat_value).
const LIVE := ["gem_tier", "full_kit"]

var ink := 0
var pages := 1 ## Which page this is (1 = first run).
var best_line_ever := 1
var ranks: Dictionary = {}
## Field Guide: Scribble type -> how many you've beaten. A key means you've met it.
var met: Dictionary = {}
var stats: Dictionary = {} ## Lifetime counts for achievements: kills, bosses, erased, legendary.
var achieved: Array = [] ## Achievement ids already earned.
## Doodle Friends: id -> level (a key means unlocked). Kept across every page.
var friends: Dictionary = {}
var friend := "" ## The friend that comes along ("" = none).
var hints_seen: Array = [] ## Tutorial hints already shown (each shows once, ever).
var unread_guide := false ## A new Field Guide entry you haven't opened yet.
var unread_achievements := false ## An achievement earned since the Achievements page was last opened.
var stars: Dictionary = {} ## Book stars earned, kept forever: {"2": ["boss", "clean"]}.
var gems: Dictionary = {} ## The gem pouch, kept forever: "ruby:2" -> how many (see GameState gems).
var skin: Dictionary = {} ## The Doodle Studio drawing (see DoodleSkin). Kept forever, like Ink.
## Best Line on each track (GameState.TRACK_V1: Volume 1 and The Last Page; TRACK_V2: Volume 2),
## kept forever. 0 = never been there. For the Hall of Fame to post per track later.
var bests: Dictionary = {}
var _loading := false ## Inside from_dict: its own signals (gems, stars) mustn't sync half a notebook.
var colors: Array = [] ## Volume 2: the lost colours found again ("grey" from Book 13's Mirror).


func _ready() -> void:
	_watch_records.call_deferred() # The other autoloads are all in the tree by then.


## Keeps the "best ever" achievement stats (a full gear set, the most weapon rings, Daily Page days)
## up to date from the game's own signals.
func _watch_records() -> void:
	Gear.changed.connect(sync_records)
	GameState.notes_changed.connect(sync_records)
	Daily.changed.connect(sync_records)
	GameState.loadout_changed.connect(sync_records)
	GameState.track_changed.connect(sync_records.unbind(1))
	gems_changed.connect(sync_records)
	stars_changed.connect(sync_records)
	BossRush.changed.connect(sync_records)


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
	return SaveFile.count(round(float(e["cost"]) * pow(float(e["growth"]), rank(id))))


func describe(id: String, ranks_to_show: int) -> String:
	return String(entry(id)["desc"]).replace("{v}", _value(id, ranks_to_show))


## Just the number of an upgrade's effect, with its sign and %: "+20%", "-8%", "50".
func short_value(id: String, ranks_to_show: int) -> String:
	var m := RegEx.create_from_string("[+-]?\\{v\\}%?").search(String(entry(id)["desc"]))
	var token := m.get_string() if m else "{v}"
	if ranks_to_show <= 0:
		token = token.trim_prefix("+").trim_prefix("-") # Nothing yet: "0%", not "+0%".
	return token.replace("{v}", _value(id, ranks_to_show))


func _value(id: String, ranks_to_show: int) -> String:
	var v := ranks_to_show * float(entry(id)["per_rank"])
	return str(int(v)) if is_equal_approx(v, round(v)) else "%.1f" % v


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
	ink = SaveFile.add(ink, amount)
	ink_changed.emit(ink)


## Ink an Eraser Spawn drops on `line`: grows with each 10-Line milestone.
func boss_ink(line: int) -> int:
	var loot := Balance.section("loot")
	var tier := maxf(1.0, line / float(loot["boss_every"]))
	return maxi(1, SaveFile.count(round(float(loot["boss_ink_base"]) * pow(tier, float(loot["boss_ink_exponent"])) * mult("ink_mult"))))


# --- Volumes ------------------------------------------------------------------

## The best Line ever reached on a track (0 if never there).
func track_best(track: String) -> int:
	return int(bests.get(track, 0))


func note_best(track: String, at_line: int) -> void:
	bests[track] = maxi(track_best(track), at_line)
	best_line_ever = maxi(best_line_ever, at_line)


## Best Line on The Last Page (0 if it was never reached): Volume 1's track past Book 12.
func last_page_best() -> int:
	var b := track_best(GameState.TRACK_V1)
	return b if b > GameState.VOLUME_2_LINE - 1 else 0


## Best Line on Volume 2 (0 if never opened).
func volume_2_best() -> int:
	return track_best(GameState.TRACK_V2)


func find_color(id: String) -> bool:
	if id == "" or id in colors:
		return false
	colors.append(id)
	return true


# --- Book stars --------------------------------------------------------------

static func star_defs() -> Array:
	return Balance.section("book_stars").get("stars", [])


## Where a Book's stars are kept: "13" for Volume 1's tracks (The Last Page), "v2:13" for Volume 2.
static func star_key(book: int, track := "") -> String:
	return ("v2:%d" % book) if track == "v2" else str(book)


func has_star(book: int, id: String, track := "") -> bool:
	return Array(stars.get(star_key(book, track), [])).has(id)


func book_star_count(book: int, track := "") -> int:
	return Array(stars.get(star_key(book, track), [])).size()


func total_stars() -> int:
	var n := 0
	for b: String in stars:
		n += Array(stars[b]).size()
	return n


## Gives a star (once ever) and its Ink. True if it's new.
func award_star(book: int, id: String, track := "") -> bool:
	if has_star(book, id, track):
		return false
	var got: Array = stars.get(star_key(book, track), [])
	got.append(id)
	stars[star_key(book, track)] = got
	var ink_gain := maxi(1, SaveFile.count(round(boss_ink(book * GameState.PAGES_PER_BOOK) * float(Balance.section("book_stars").get("ink_share", 0.5)))))
	add_ink(ink_gain)
	var nm := id
	for d: Dictionary in star_defs():
		if d["id"] == id:
			nm = String(d["name"])
	GameState.announce("New star: %s! +%d Ink" % [nm, ink_gain], {"kind": "star", "id": id, "amount": ink_gain})
	stars_changed.emit()
	return true


## Records meeting a Scribble type. Returns true the first time.
func meet(type_id: String) -> bool:
	if met.has(type_id):
		return false
	met[type_id] = 0
	unread_guide = unread_guide or type_id != "basic" # Everyone meets the basic one.
	met_changed.emit()
	check_achievements()
	return true


func count_kill(type_id: String) -> void:
	met[type_id] = int(met.get(type_id, 0)) + 1
	bump("kills")


## Adds to a lifetime stat and checks achievements.
func bump(stat: String, amount := 1) -> void:
	stats[stat] = SaveFile.add(int(stats.get(stat, 0)), amount)
	bumped.emit(stat, amount)
	check_achievements()


## Raises a "best ever" stat to `value` if that's higher (it never goes back down).
func record(stat: String, value: int) -> void:
	if value > int(stats.get(stat, 0)):
		stats[stat] = value
		check_achievements()


## Reads the "best ever" stats off the game's state: gear slots worn, slots with an Epic or better
## piece, extra weapon rings, Daily Pages played and days with a Daily best. Skipped while a Daily Page
## run is on (the notebook loaded then is a stand-in that gets thrown away).
func sync_records() -> void:
	if Daily.active or Daily.swapping or _loading:
		return
	var worn := 0
	var epic := 0
	for slot: String in Gear.slots():
		if not Gear.worn_piece(slot).is_empty():
			worn += 1
		for p: Dictionary in Gear.pieces:
			if p["slot"] == slot and Balance.rarity_index(p["rarity"]) >= Balance.rarity_index("epic"):
				epic += 1
				break
	record("gear_worn", worn)
	record("gear_epic_slots", epic)
	record("extra_rings", GameState.extra_rings())
	var runs := 0
	var days := 0
	for b: Dictionary in Daily.best.values():
		runs += int(b.get("tries", 0))
		days += 1 if int(b.get("score", 0)) > 0 else 0
	record("daily_runs", runs)
	record("daily_best_days", days)
	record("daily_streak", daily_streak())
	record("volume_2", 1 if GameState.track == GameState.TRACK_V2 or volume_2_best() > 0 else 0)
	record("boss_the_mirror", 1 if has_star(13, "boss", GameState.TRACK_V2) else 0)
	record("rush_clears", BossRush.clears)
	record("rush_fast", 1 if BossRush.best_time > 0.0 and BossRush.best_time <= RUSH_FAST else 0)
	record("rush_flawless", BossRush.flawless)
	_check_live()


## The achievements read live in stat_value (a Radiant gem, a weapon kitted out): checked only
## when one of them is actually reached, so a load that reaches nothing new changes nothing.
func _check_live() -> void:
	for a: Dictionary in Balance.data.get("achievements", []):
		if String(a["stat"]) in LIVE and not a["id"] in achieved and stat_value(a["stat"]) >= int(a["goal"]):
			check_achievements()
			return


## Which Volume a Scribble's world is in (an id, or a list of ids: the highest), 1 unless it says otherwise.
static func world_volume(world: Variant) -> int:
	var ids: Array = world if world is Array else [str(world)]
	var v := 1
	for w: Dictionary in Balance.data.get("worlds", []):
		if str(w.get("id", "")) in ids:
			v = maxi(v, int(w.get("volume", 1)))
	return v


## The longest run of days in a row with a Daily Page played (Daily keeps the last month).
func daily_streak() -> int:
	var days: Array = []
	for k: String in Daily.best:
		if int(SaveFile.dict(Daily.best[k]).get("tries", 0)) > 0:
			days.append(int(k))
	days.sort()
	var best := 0
	var run := 0
	for i in days.size():
		run = run + 1 if i > 0 and int(days[i]) == int(days[i - 1]) + 1 else 1
		best = maxi(best, run)
	return best


## Current value of an achievement's stat.
func stat_value(stat: String) -> int:
	match stat:
		"best_line": return best_line_ever
		"pages": return pages - 1
		"met": return met.size()
		"gem_tier": # The best gem owned, in the pouch or on a weapon (gems are kept forever).
			var tier := 0
			for key: String in gems:
				tier = maxi(tier, GameState.gem_tier(key))
			for w: Dictionary in GameState.weapons:
				for key: String in w.get("gems", []):
					tier = maxi(tier, GameState.gem_tier(key))
			return tier
		"full_kit": # A weapon with sockets and every sticker slot and gem socket filled.
			for w: Dictionary in GameState.weapons:
				var sockets := GameState.gem_sockets(w)
				if sockets > 0 and Array(w.get("gems", [])).size() >= sockets \
						and Array(w.get("stickers", [])).size() >= GameState.sticker_slots(w):
					return 1
			return 0
		"met_v2": # Volume 2's Scribbles (not its boss).
			var n := 0
			for id: String in met:
				var e := Balance.enemy(id)
				if not e.get("boss", false) and world_volume(e.get("world", "")) == 2:
					n += 1
			return n
	return int(stats.get(stat, 0))


## Unlocks any Doodle Friend whose milestone is reached. The first one comes along at once.
func check_friends() -> void:
	var defs: Dictionary = Balance.data.get("friends", {})
	for id: String in defs:
		var f: Dictionary = defs[id]
		if friends.has(id) or stat_value(f["unlock_stat"]) < int(f["unlock_goal"]):
			continue
		friends[id] = 1
		if friend == "":
			friend = id
		Audio.play("discover")
		GameState.announce("New Doodle Friend: %s! (see the Margin)" % f["name"], {"kind": "friend", "id": id})
		friends_changed.emit()


## How much stronger a friend is than at level 1.
func friend_power(id: String) -> float:
	var lv := Balance.section("friend_levels")
	return 1.0 + float(lv["per_level"]) * (int(friends.get(id, 1)) - 1)


## Ink to raise a friend one level, or -1 at max level / locked.
func friend_level_cost(id: String) -> int:
	if not friends.has(id):
		return -1
	var costs: Array = Balance.section("friend_levels")["costs"]
	var level := int(friends[id])
	return -1 if level - 1 >= costs.size() else int(costs[level - 1])


func level_friend(id: String) -> bool:
	var c := friend_level_cost(id)
	if c < 0 or c > ink:
		return false
	ink -= c
	friends[id] = int(friends[id]) + 1
	Audio.play("upgrade")
	ink_changed.emit(ink)
	friends_changed.emit()
	return true


func set_friend(id: String) -> void:
	if friends.has(id) or id == "":
		friend = id
		friends_changed.emit()


## Earns any achievement whose goal is reached: a little Ink and an announcement.
func check_achievements() -> void:
	check_friends()
	for a: Dictionary in Balance.data.get("achievements", []):
		if a["id"] in achieved or stat_value(a["stat"]) < int(a["goal"]):
			continue
		achieved.append(a["id"])
		unread_achievements = true
		unread_guide = true
		add_ink(int(a["ink"]))
		Audio.play("discover")
		GameState.announce("Achievement: %s! +%d Ink" % [a["name"], int(a["ink"])], {"kind": "achievement", "id": String(a["id"]), "amount": int(a["ink"])})
		achievements_changed.emit()


func to_dict() -> Dictionary:
	return {"skin": skin, "ink": ink, "pages": pages, "best_line_ever": best_line_ever, "ranks": ranks, "met": met, "hints_seen": hints_seen, "stats": stats, "achieved": achieved, "friends": friends, "friend": friend, "stars": stars, "gems": gems,
		"bests": bests, "colors": colors}


## Takes in a saved Sketchbook. Wrong types read as defaults and ids this build doesn't know
## (friends, Scribbles, upgrades) are dropped, so a damaged save still loads.
func from_dict(d: Dictionary) -> void:
	_loading = true
	ink = clampi(SaveFile.num(d.get("ink"), 0), 0, SaveFile.MAX_COUNT)
	pages = maxi(1, SaveFile.num(d.get("pages"), 1))
	best_line_ever = maxi(1, SaveFile.num(d.get("best_line_ever"), 1))
	# Saves from before Volume 2: every Line so far was on Volume 1.
	var saved_bests := SaveFile.dict(d.get("bests"))
	bests = {"v1_endless": maxi(SaveFile.num(saved_bests.get("v1_endless"), best_line_ever if saved_bests.is_empty() else 0), 1)}
	if SaveFile.num(saved_bests.get("v2"), 0) > 0:
		bests["v2"] = SaveFile.num(saved_bests.get("v2"), 0)
	colors = SaveFile.strings(d.get("colors"))
	skin = DoodleSkin.sanitize(d.get("skin", {}))
	skin_changed.emit()
	hints_seen = SaveFile.strings(d.get("hints_seen"))
	achieved = SaveFile.strings(d.get("achieved"))
	friends = {}
	var defs: Dictionary = Balance.data.get("friends", {})
	var saved_friends := SaveFile.dict(d.get("friends"))
	for id: Variant in saved_friends:
		if defs.has(id):
			friends[String(id)] = maxi(1, SaveFile.num(saved_friends[id], 1))
	friend = SaveFile.text(d.get("friend"))
	if not friends.has(friend):
		friend = ""
	friends_changed.emit()
	stars = {}
	var saved_stars := SaveFile.dict(d.get("stars"))
	for b: Variant in saved_stars:
		stars[String(b)] = SaveFile.strings(saved_stars[b])
	stars_changed.emit()
	gems = {}
	var saved_gems := SaveFile.dict(d.get("gems"))
	for key: Variant in saved_gems:
		if GameState.gem_valid(String(key)) and SaveFile.num(saved_gems[key]) > 0:
			gems[String(key)] = SaveFile.num(saved_gems[key])
	gems_changed.emit()
	stats = {}
	var saved_stats := SaveFile.dict(d.get("stats"))
	for k: Variant in saved_stats:
		stats[String(k)] = SaveFile.num(saved_stats[k])
	_loading = false
	sync_records.call_deferred()
	check_achievements.call_deferred() # Credit progress made before achievements existed.
	met = {}
	var enemies: Dictionary = Balance.data.get("enemies", {})
	var saved_met := SaveFile.dict(d.get("met"))
	for id: Variant in saved_met:
		if enemies.has(id):
			met[String(id)] = maxi(0, SaveFile.num(saved_met[id]))
	met_changed.emit()
	ranks = {}
	var saved := SaveFile.dict(d.get("ranks"))
	for id: Variant in saved:
		var e := entry(String(id))
		if not e.is_empty() or id in ["pack_luck", "reroll_discount"]:
			ranks[String(id)] = clampi(SaveFile.num(saved[id]), 0, int(e.get("max", 50)))
	# Weapon packs and loot rerolls are gone: Lucky Packs became Lucky Loot, and Ink spent
	# on Cheap Rerolls comes back.
	if ranks.has("pack_luck"):
		ranks["loot_luck"] = ranks["pack_luck"]
		ranks.erase("pack_luck")
	if ranks.has("reroll_discount"):
		for i in int(ranks["reroll_discount"]):
			ink += int(round(2.0 * pow(1.8, i)))
		ranks.erase("reroll_discount")
	ink_changed.emit(ink)
	ranks_changed.emit()
