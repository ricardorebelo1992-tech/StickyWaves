extends SceneTree
## Headless test for everything the game keeps on the device: the save (Sketchbook + page,
## with the Doodle Studio drawing and its stickers, friends, hints and comic strips seen,
## Margin Notes, the Doodle's gear), the Bookshop till (wardrobe slots) and the daily ad counts.
## Checks a full round trip, loading a 0.11.0-era save, damaged and hand-edited files, and
## that writes go through a temp file. All files live in a temp folder: the real user://
## save of this machine is never read or written.
## Run: godot --headless --fixed-fps 60 -s res://tests/save_test.gd

var _failures := 0
var _frame := 0
var _dir := ""
var _sg: Node
var _sb: Node
var _gs: Node
var _store: Node
var _ads: Node
var _gear: Node


func _check(ok: bool, what: String) -> void:
	print(("  ok    " if ok else "  FAIL  ") + what)
	if not ok:
		_failures += 1


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 2:
		_setup()
		_round_trip()
		_old_save()
		_damaged()
		_atomic()
		_teardown()
		print("TESTS ", "PASSED" if _failures == 0 else "FAILED (%d)" % _failures)
		quit(0 if _failures == 0 else 1)
	return false


func _setup() -> void:
	_sg = root.get_node("SaveGame")
	_sb = root.get_node("Sketchbook")
	_gs = root.get_node("GameState")
	_store = root.get_node("Store")
	_ads = root.get_node("Ads")
	_gear = root.get_node("Gear")
	_dir = OS.get_temp_dir().path_join("last_doodle_save_test_%d" % OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(_dir)
	_check(not _sg.enabled and not _store.enabled and not _ads.enabled, "nothing saves in headless runs by default")
	_sg.path = _dir.path_join("save.json")
	_store.path = _dir.path_join("store.json")
	_ads.path = _dir.path_join("ads.json")
	_check(not String(_sg.path).begins_with("user://") and not String(_store.path).begins_with("user://")
		and not String(_ads.path).begins_with("user://"), "all three files point at the temp folder")
	_sg.enabled = true
	_store.enabled = true
	_ads.enabled = true


func _teardown() -> void:
	_sg.enabled = false
	_store.enabled = false
	_ads.enabled = false
	for f in DirAccess.get_files_at(_dir):
		DirAccess.remove_absolute(_dir.path_join(f))
	DirAccess.remove_absolute(_dir)


## The parts of a save that should come back exactly (everything but the time it was written).
func _state() -> String:
	var snap: Dictionary = _sg.snapshot()
	return JSON.stringify({"sketchbook": snap["sketchbook"], "page": snap["page"], "gear": snap["gear"]})


func _write(file: String, text: String) -> void:
	var f := FileAccess.open(file, FileAccess.WRITE)
	f.store_string(text)
	f.close()


## A fresh notebook (as after a first install), without touching any file (a loaded page
## saves itself, so saving is paused meanwhile).
func _fresh() -> void:
	_sg.enabled = false
	_sb.from_dict({})
	_gear.from_dict({})
	_gs.from_dict({})
	_store.reset_for_tests()
	_sg.enabled = true


func _rich_sketchbook() -> Dictionary:
	var world := "napkin"
	return {
		"ink": 1234, "pages": 3, "best_line_ever": 57,
		"ranks": {"damage": 2, "attack_speed": 1},
		"met": {"basic": 40, "popup": 3, "spill": 1},
		"stats": {"kills": 500, "bosses": 4, "gear_worn": 4, "gear_legendary": 1, "gear_epic_slots": 2, "daily_runs": 5,
			"daily_best_days": 3, "extra_rings": 2, "bucket_fills": 9, "template_doodles": 1, "goal_days": 4},
		"achieved": ["kills_10"],
		"friends": {"cat": 3, "plane": 1}, "friend": "cat",
		"hints_seen": ["story_" + world, "boss_spill", "outro_" + world, "studio_stickers", "margin_ring", "volume_1_end"],
		"stars": {"1": ["boss"], "3": ["boss", "clean"]},
		"gems": {"ruby:1": 2, "sapphire:2": 1},
		"skin": {"on": true, "mode": "parts", "body": "#ff8800", "keep": {"torso": true, "arm": false, "leg": true},
			"head": [{"c": "ink", "w": 0.3, "p": [0.0, 0.0, 0.5, 0.5, -0.2, 0.4]}],
			"torso": [{"c": "#00aa00", "w": 0.6, "p": [0.1, 0.1, 0.2, 0.9]}],
			"stickers": [{"id": "santa_hat_beard", "on": "head", "side": 0, "x": 0.1, "y": -0.2, "s": 1.2, "r": 0.3},
				{"id": "robber_stripes", "on": "torso", "side": 1, "x": 0.0, "y": 0.0, "s": 1.0, "r": 0.0},
				{"id": "police_shoes", "on": "leg", "side": 0, "x": 0.0, "y": 0.4, "s": 0.8, "r": -0.5}]},
	}


func _rich_page() -> Dictionary:
	return {
		"line": 23, "best_line": 40, "page_best": 23, "shavings": 999, "hp": 50.0,
		"weapons": [
			{"id": 4, "type": "sword", "rarity": "legendary", "traits": [{"id": "dmg", "v": 10}], "stickers": ["fire"], "gems": ["ruby:1"]},
			{"id": 7, "type": "bow", "rarity": "common"},
			{"id": 9, "type": "staff", "rarity": "rare", "traits": [{"id": "crit", "v": 5}]},
		],
		"equipped": [4, 9], "next_weapon_id": 10, "stickers": {"fire": 2, "bolt": 1},
		"notes": ["sharpened", "sharpened", "quick_hand"], "notes_upto": 20,
		"path": "treasure", "paths_upto": 21, "erased_in_book": true,
	}


func _rich_gear() -> Dictionary:
	return {
		"pieces": [
			{"id": 1, "slot": "helmet", "rarity": "rare", "stats": [{"s": "max_hp", "v": 5.0}, {"s": "dodge", "v": 0.8}]},
			{"id": 2, "slot": "boots", "rarity": "common", "stats": [{"s": "move", "v": 3.0}]},
			{"id": 5, "slot": "boots", "rarity": "epic", "stats": [{"s": "move", "v": 6.5}, {"s": "armor", "v": 1.0}, {"s": "regen", "v": 0.9}]},
			{"id": 6, "slot": "charm", "rarity": "uncommon", "stats": [{"s": "regen", "v": 1.5}, {"s": "max_hp", "v": 1.2}]},
		],
		"worn": {"helmet": 1, "boots": 5, "charm": 6}, "next_id": 7,
	}


func _round_trip() -> void:
	print("Round trip:")
	var real_save := "user://save.json"
	var real_had := FileAccess.file_exists(real_save)
	var real_time := FileAccess.get_modified_time(real_save) if real_had else 0
	_fresh()
	_sb.from_dict(_rich_sketchbook())
	_gear.from_dict(_rich_gear())
	_gs.from_dict(_rich_page())
	var before := _state()
	_check(_gear.pieces.size() == 4 and _gear.worn_piece("boots").get("id", -1) == 5 and _gear.worn_piece("armour").is_empty(),
		"gear is set: four pieces, three worn, no armour")
	_check(is_equal_approx(_gs.max_hp, 100.0 * 1.062), "the worn gear's max HP counts (+5% helmet, +1.2% charm)")
	_check(_sb.friend == "cat" and int(_sb.friends["cat"]) == 3, "friends and their levels are set")
	_check((_sb.skin["stickers"] as Array).size() == 3, "the Studio drawing has its three wardrobe stickers")
	_check(_gs.notes.size() == 3 and _gs.path == "treasure", "Margin Notes (stacked) and the page path are set")
	_check(_gs.equipped.filter(func(w: Dictionary) -> bool: return not w.is_empty()).size() == 2, "two weapons are in the ring")
	_sg.save_game()
	_check(FileAccess.file_exists(_sg.path) and not FileAccess.file_exists(_sg.path + ".tmp"),
		"the save is written and no temp file is left behind")
	_fresh()
	_check(_state() != before, "a fresh notebook differs from the saved one")
	_sg.load_game()
	_check(_state() == before, "Sketchbook and page come back exactly after save -> load")
	_check(int(_sb.stats["daily_best_days"]) == 3 and int(_sb.stats["goal_days"]) == 4 and int(_sb.stats["bucket_fills"]) == 9
		and int(_sb.stats["extra_rings"]) == 2 and int(_sb.stats["gear_epic_slots"]) == 2, "the newer achievement counters (gear, Daily, rings, Studio) come back")
	_check("outro_napkin" in _sb.hints_seen and "boss_spill" in _sb.hints_seen and "story_napkin" in _sb.hints_seen,
		"comic strips seen (story_, boss_, outro_) are remembered")
	_check(not _gs.show_strip_once("story_napkin", {}), "a strip already seen doesn't show again after loading")
	_check(_gs.equipped[0].get("id", -1) == 4, "the ring keeps its weapons in their slots")
	_check(_gear.worn_piece("helmet").get("id", -1) == 1 and _gear.spares().size() == 1 and is_equal_approx(_gear.total("move"), 6.5),
		"the gear comes back worn in the same slots, with the same stats")
	_check(is_equal_approx(_gs.max_hp, 100.0 * 1.062), "max HP counts the loaded gear")

	_store.reset_for_tests()
	for id: String in ["santa_hat_beard", "robber_stripes", "police_shoes", "red", "studio_pro"]:
		_store.owned.append(id)
	_store.equip("head", "santa_hat_beard")
	_store.equip("body", "robber_stripes")
	_store.equip("legs", "police_shoes")
	_store.equip("ink", "red")
	var till := JSON.stringify({"owned": _store.owned, "equipped": _store.equipped})
	_store.save()
	_store.reset_for_tests()
	_store._load()
	_check(JSON.stringify({"owned": _store.owned, "equipped": _store.equipped}) == till,
		"the till comes back: Santa's head, a robber's body, police legs and red ink")
	_check(_store.studio_pro(), "Studio Pro is still owned after loading")
	_check(_store.showcase(400) == _store.showcase(400) and _store.showcase(400) != _store.showcase(401),
		"the daily showcase is worked out from the day (nothing to save), the same all day")

	_ads.day = _ads._today()
	_ads.counts = {"_all": 3, "double_offline": 1, "daily_chest": 2}
	_ads._save()
	_ads.day = ""
	_ads.counts = {}
	_ads._load()
	_check(_ads.day == _ads._today() and int(_ads.counts["_all"]) == 3 and int(_ads.counts["daily_chest"]) == 2,
		"today's ad counts come back")

	_check(FileAccess.file_exists(real_save) == real_had
		and (not real_had or FileAccess.get_modified_time(real_save) == real_time), "the real user:// save wasn't touched")


func _old_save() -> void:
	print("0.11.0 save:")
	# As 0.11.0 (build 13) wrote it: no Studio stickers, story notes as hints, old weapons
	# without stickers or gems, boss loot still waiting.
	var old := {
		"version": 1, "saved_at": Time.get_unix_time_from_system() - 2 * 3600.0,
		"sketchbook": {
			"skin": {"on": true, "body": "", "keep": {"torso": true, "arm": true, "leg": true}, "mode": "parts",
				"head": [{"c": "ink", "w": 0.3, "p": [0.0, 0.0, 0.3, 0.3]}], "torso": [], "arm": [], "leg": [], "free": []},
			"ink": 300.0, "pages": 2.0, "best_line_ever": 121.0,
			"ranks": {"damage": 3.0, "pack_luck": 2.0, "reroll_discount": 2.0},
			"met": {"basic": 12.0, "ink_kraken": 1.0},
			"hints_seen": ["books_and_pages", "story_notebook", "story_graph", "volume_1_end"],
			"stats": {"kills": 3000.0, "bosses": 12.0}, "achieved": ["kills_10"],
			"friends": {"cat": 2.0}, "friend": "cat",
			"stars": {"1": ["boss"]}, "gems": {"ruby:1": 1.0},
		},
		"page": {
			"line": 121.0, "best_line": 121.0, "page_best": 121.0, "shavings": 50.0, "hp": 80.0,
			"weapons": [{"id": 1.0, "type": "sword", "rarity": "epic", "traits": [{"id": "dmg", "v": 8.0}]}],
			"pending_loot": [{"id": 2.0, "type": "bow", "rarity": "rare"}],
			"equipped": [1.0, -1.0], "next_weapon_id": 3.0, "stickers": {},
			"notes": [], "notes_upto": 120.0, "path": "", "paths_upto": 120.0, "erased_in_book": false,
		},
	}
	_fresh()
	_write(_sg.path, JSON.stringify(old))
	var paid: Array = []
	var on_paid := func(n: int) -> void: paid.append(n)
	_sg.offline_paid.connect(on_paid)
	_sg.load_game()
	_sg.offline_paid.disconnect(on_paid)
	_check(_sb.best_line_ever == 121 and _sb.pages == 2 and _gs.line == 121, "progress comes back")
	_check(_sb.rank("loot_luck") == 2 and not _sb.ranks.has("pack_luck") and not _sb.ranks.has("reroll_discount")
		and _sb.ink == 300 + 2 + 4, "old upgrades are moved over and Cheap Rerolls are refunded")
	_check(_sb.skin["on"] and (_sb.skin["head"] as Array).size() == 1 and _sb.skin["stickers"] == [],
		"the Studio drawing loads, with no stickers yet")
	_check(_gs.weapons.size() == 2, "boss loot that was waiting goes straight into the weapons")
	_check(_gear.pieces.is_empty() and _gear.worn.is_empty(), "a save from before gear has none")
	_check(_gs.weapons.all(func(w: Dictionary) -> bool: return w.has("stickers") and w.has("gems")),
		"old weapons get sticker and gem slots")
	_check(not _gs.show_strip_once("story_notebook", {}), "an opening read as a story note in 0.11 isn't shown again as a strip")
	var treasure: Dictionary = {}
	for w: Dictionary in root.get_node("Balance").data["worlds"]:
		if w["id"] == "treasure":
			treasure = w
	_check(load("res://scripts/ui/bookshelf_screen.gd").ending_seen(treasure), "the end of Volume 1 counts as the Ink Kraken's Book ending")
	_check(paid.size() == 1 and paid[0] > 0, "two hours away pays shavings")

	# The 0.12 Bookshop's first till: one "outfit" slot.
	_store.reset_for_tests()
	_write(_store.path, JSON.stringify({"owned": ["outfit_wizard_hat", "wizard_hat", "napkin_bib", "ink_colours", "red"],
		"equipped": {"outfit": "wizard_hat", "ink": "red"}}))
	_store._load()
	_check(_store.equipped["head"] == "wizard_hat" and _store.equipped["ink"] == "red"
		and _store.equipped["body"] == "" and _store.equipped["legs"] == "", "an old single outfit moves into its slot (head)")
	_store.reset_for_tests()
	_write(_store.path, JSON.stringify({"owned": ["napkin_bib"], "equipped": {"outfit": "napkin_bib", "ink": "black"}}))
	_store._load()
	_check(_store.equipped["body"] == "napkin_bib" and _store.equipped["head"] == "", "an old outfit that's a body piece goes on the body")
	_store.reset_for_tests()
	_write(_store.path, JSON.stringify({"owned": [], "equipped": {"outfit": "wizard_hat", "ink": "gold"}}))
	_store._load()
	_check(_store.equipped["head"] == "" and _store.equipped["ink"] == "black", "pieces you don't own aren't worn")


func _damaged() -> void:
	print("Damaged files:")
	var sb_done := [0]
	var gs_done := [0]
	var on_sb := func() -> void: sb_done[0] += 1
	var on_gs := func() -> void: gs_done[0] += 1
	_sb.ranks_changed.connect(on_sb)
	_gs.page_started.connect(on_gs)

	_fresh()
	_sb.from_dict(_rich_sketchbook())
	_sg.save_game()
	var good := FileAccess.get_file_as_string(_sg.path)
	_write(_sg.path, good.substr(0, good.length() / 2))
	_fresh()
	_sg.load_game()
	_check(_sb.ink == 0 and _sb.pages == 1, "a cut-off save is ignored: a fresh notebook, no crash")
	_write(_sg.path, "")
	_sg.load_game()
	_write(_sg.path, "[1, 2, 3]")
	_sg.load_game()
	_write(_sg.path, "{\"sketchbook\": 5, \"page\": \"x\"}")
	_sg.load_game()
	_check(_sb.ink == 0 and _gs.line == 1, "empty, non-object and wrong-shaped saves load as fresh")

	var junk := {
		"saved_at": "yesterday",
		"sketchbook": {
			"ink": "lots", "pages": -4, "best_line_ever": null, "ranks": {"damage": "max", "no_such_upgrade": 3, "attack_speed": 9999},
			"met": {"basic": "many", "alien": 3, "popup": 2}, "stats": [1, 2], "achieved": "all",
			"friends": {"dragon": 5, "cat": "two", "plane": 2}, "friend": "dragon",
			"hints_seen": {"a": 1}, "stars": {"1": "boss", "2": [1, "boss"]}, "gems": {"ruby:1": "two", "glass:1": 3, "ruby:99": 1},
			"skin": {"on": "yes", "mode": 5, "body": 7, "keep": [1],
				"head": [{"c": 5, "w": "thick", "p": ["a", null, 0.5, 0.5]}, 3, "x"],
				"stickers": [{"id": 5}, "x", {"id": "pirate_hat", "on": "head", "x": "far", "s": null, "r": [1]}]},
		},
		"page": {
			"line": "ten", "best_line": [], "shavings": {}, "hp": "full", "next_weapon_id": "x",
			"weapons": [5, "x", {"id": "a"}, null,
				{"id": 3, "type": "laser_cannon", "rarity": "ultra", "traits": [{"id": "zap", "v": 1}, "x", {"id": "dmg", "v": "big"}],
					"stickers": [1, "fire", "no_such"], "gems": [null, "glass:1", 4]},
				{"id": 5.0, "type": 9, "rarity": null, "traits": "none"}],
			"pending_loot": "soon", "equipped": ["3", 3, 3, 5],
			"stickers": {"fire": "many", "bolt": 2, "laser": 4}, "notes": [1, "nope", "sharpened"], "notes_upto": "x",
			"path": 4, "paths_upto": null, "erased_in_book": "yes",
		},
		"gear": {"next_id": "x", "worn": {"helmet": 3, "boots": "4", "charm": 9, "cape": 1},
			"pieces": [5, null, {"id": "a", "slot": "helmet"}, {"id": 2, "slot": "cape", "rarity": "rare"},
				{"id": 3, "slot": "helmet", "rarity": "ultra", "stats": [{"s": "laser", "v": 9}, {"s": "dodge", "v": 9999}, "x"]},
				{"id": 3, "slot": "boots", "rarity": "rare", "stats": []},
				{"id": 9, "slot": "boots", "rarity": "rare", "stats": [{"s": "move", "v": "fast"}]}]},
	}
	sb_done[0] = 0
	gs_done[0] = 0
	_sg.offline_amount = 0
	_write(_sg.path, JSON.stringify(junk))
	_sg.load_game()
	_check(sb_done[0] == 1 and gs_done[0] >= 1, "a save full of wrong types loads all the way through")
	_check(_sb.ink == 0 and _sb.pages == 1 and _sb.best_line_ever == 1, "wrong numbers read as their defaults")
	_check(_sb.rank("damage") == 0 and not _sb.ranks.has("no_such_upgrade")
		and _sb.rank("attack_speed") <= int(_sb.entry("attack_speed")["max"]), "unknown upgrades are dropped, ranks stay in range")
	_check(not _sb.met.has("alien") and _sb.met.has("popup") and int(_sb.met["basic"]) == 0, "unknown Scribbles are dropped")
	_check(not _sb.friends.has("dragon") and _sb.friends.has("cat") and int(_sb.friends["plane"]) == 2,
		"unknown friends are dropped, known ones kept")
	_check(_sb.friend == "", "a friend that doesn't exist doesn't come along")
	_check(not "a" in _sb.hints_seen and _sb.achieved == [] and _sb.achieved == []
		and _sb.stats.keys().all(func(k: String) -> bool: return k in ["gear_worn", "gear_epic_slots"]),
		"wrong-shaped lists read as empty (only the gear that did load is counted)")
	_check(_sb.stars.get("1", []) == [] and _sb.stars.get("2", []) == ["boss"], "stars keep only their names")
	_check(not _sb.gems.has("glass:1") and not _sb.gems.has("ruby:99") and not _sb.gems.has("ruby:1"), "unknown or broken gems are dropped")
	var skin: Dictionary = _sb.skin
	_check(skin["on"] == false and skin["mode"] == "parts" and skin["body"] == "", "a broken Studio drawing falls back to its defaults")
	_check((skin["head"] as Array).size() == 1 and (skin["head"][0]["p"] as Array) == [0.0, 0.0, 0.5, 0.5], "a stroke's bad points read as 0")
	_check((skin["stickers"] as Array).size() == 1 and skin["stickers"][0]["x"] == 0.0 and skin["stickers"][0]["s"] == 1.0,
		"broken stickers are dropped and bad numbers reset")
	_check(_gs.line == 1 and _gs.shavings == 0 and _gs.hp == _gs.max_hp, "the page's wrong numbers read as defaults")
	_check(_sg.offline_amount == 0, "a save without a readable time pays nothing for time away")
	_check(_gs.weapons.size() == 2, "weapons without an id are dropped, the rest are mended")
	var w3: Dictionary = _gs.weapons[0]
	_check(w3["type"] == "sword" and w3["rarity"] == "common", "an unknown weapon or rarity becomes a plain sword")
	_check((w3["traits"] as Array).all(func(t: Dictionary) -> bool: return t["id"] in ["dmg", "speed", "range", "crit", "boss"]),
		"unknown traits are dropped")
	_check(not "no_such" in w3["stickers"] and w3["gems"] == [], "unknown stickers and gems on a weapon are dropped")
	_check(_gs.equipped.filter(func(w: Dictionary) -> bool: return not w.is_empty()).size() == 2, "the same weapon is never in two ring slots")
	_check(_gs.stickers == {"bolt": 2}, "the sticker sheet keeps only real stickers")
	_check(_gs.notes == ["sharpened"] and _gs.path == "" and not _gs.erased_in_book, "unknown Margin Notes and paths are dropped")
	_check(int(_gs._next_weapon_id) > 5, "new weapon ids never reuse a loaded one")
	_check(_gear.pieces.size() == 2, "gear without an id or a real slot is dropped, and an id is never used twice")
	var helm: Dictionary = _gear.by_id(3)
	_check(helm.get("rarity", "") == "common" and helm["stats"][0]["s"] == "max_hp" and helm["stats"].size() == 2,
		"an unknown rarity reads as Common, unknown stats are dropped and the main stat is put back")
	_check(float(helm["stats"][1]["v"]) <= 4.0, "a hand-edited stat can't go past a Mythic main stat")
	_check(_gear.worn_piece("helmet").get("id", -1) == 3 and _gear.worn_piece("charm").is_empty() and not _gear.worn.has("cape"),
		"only real pieces in their own slot are worn")
	_check(_gear.make("charm", "rare")["id"] > 9, "new gear ids never reuse a loaded one")
	_sb.ranks_changed.disconnect(on_sb)
	_gs.page_started.disconnect(on_gs)

	_store.reset_for_tests()
	_write(_store.path, "{\"owned\": \"all\", \"equipped\": []")
	_store._load()
	_check(_store.owned.is_empty() and _store.equipped["ink"] == "black", "a cut-off till loads as a fresh one")
	_write(_store.path, JSON.stringify({"owned": [1, null, "pirate_hat", "", "never_made"],
		"equipped": {"head": 5, "body": "pirate_hat", "legs": "never_made", "ink": "rainbow"}}))
	_store._load()
	_check(_store.owned == ["pirate_hat", "never_made"], "only text ids are kept (unknown ones too: a newer build may sell them)")
	_check(_store.equipped == {"head": "", "body": "", "legs": "", "ink": "black", "ring": "dashes", "trail": "", "paper": ""}, "pieces in the wrong slot or unknown aren't worn")
	_store.reset_for_tests()

	_write(_ads.path, JSON.stringify({"day": 5, "counts": {"_all": "many", "daily_chest": 2.0, "x": -3}}))
	_ads._load()
	_check(_ads.day == "" and _ads.counts == {"daily_chest": 2}, "broken ad counts read as sane numbers")
	_write(_ads.path, "{\"day\":")
	_ads._load()
	_check(_ads.day == "" and _ads.counts.is_empty(), "a cut-off ads file reads as no ads watched")
	_check(_ads.left_today() > 0, "ads still work after a broken file")


func _atomic() -> void:
	print("Atomic writes:")
	_fresh()
	_sb.from_dict(_rich_sketchbook())
	_sg.save_game()
	var good := _state()
	# A crash while writing the next save leaves a half temp file; the last good save stays.
	_write(_sg.path + ".tmp", "{\"sketchbook\": {\"ink\": 1")
	_fresh()
	_sg.load_game()
	_check(_state() == good, "a half-written temp file doesn't hurt the last good save")
	_sg.save_game()
	_check(not FileAccess.file_exists(_sg.path + ".tmp"), "the next save replaces the leftover temp file")
	# A crash between writing and renaming: only the whole temp file is there.
	DirAccess.rename_absolute(_sg.path, _sg.path + ".tmp")
	_fresh()
	_sg.load_game()
	_check(_state() == good, "a whole temp file left before its rename is still loaded")
	_sg.delete_save()
	_check(not FileAccess.file_exists(_sg.path) and not FileAccess.file_exists(_sg.path + ".tmp"), "deleting the save removes both files")
	_check(not SaveFile.write_json(_dir.path_join("no_such_folder/save.json"), {}), "a write that can't happen says so")
	_store.owned.append("red")
	_store.save()
	_ads._save()
	_check(FileAccess.file_exists(_store.path) and FileAccess.file_exists(_ads.path)
		and not FileAccess.file_exists(_store.path + ".tmp") and not FileAccess.file_exists(_ads.path + ".tmp"),
		"the till and ad counts are written the same way")
	_store.reset_for_tests()
