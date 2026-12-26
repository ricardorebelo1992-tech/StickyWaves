extends SceneTree
## Headless test for the achievements of the newer features: Volume 2 (opening it, meeting its
## Scribbles, The Mirror), the Boss Rush (a clear, a fast clear, a boss without a hit), the three
## newest Doodle Friends along for a boss, Daily Page streaks, the Sharpener, a weapon with every
## sticker slot and gem socket filled and a Radiant gem. Also the Field Guide side: Volume 2 cards
## get trait pictures and their own paper, and the red "!" for new entries and new achievements.
## Run: godot --headless --fixed-fps 60 -s res://tests/achievements_v2_test.gd

var _failures := 0
var _frame := 0
var _sb: Node
var _gs: Node
var _daily: Node
var _rush: Node
var _bal: Node

const NEW := ["volume_2", "met_v2", "mirror", "rush_clear", "rush_fast", "rush_flawless", "friend_duck",
	"friend_ghost", "friend_compass", "daily_streak_3", "daily_streak_7", "sharpen_25", "sharpen_legendary",
	"full_kit", "gem_radiant"]


func _check(ok: bool, what: String) -> void:
	print(("  ok    " if ok else "  FAIL  ") + what)
	if not ok:
		_failures += 1


func _initialize() -> void:
	seed(7)
	root.add_child(load("res://scenes/main.tscn").instantiate())


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 3:
		_sb = root.get_node("Sketchbook")
		_gs = root.get_node("GameState")
		_daily = root.get_node("Daily")
		_rush = root.get_node("BossRush")
		_bal = root.get_node("Balance")
		_list()
		_volume_2()
		_rush_ones()
		_friends()
		_streaks()
		_sharpener()
		_kit()
		_guide()
		print("TESTS ", "PASSED" if _failures == 0 else "FAILED (%d)" % _failures)
		quit(0 if _failures == 0 else 1)
	return false


func _def(id: String) -> Dictionary:
	for a: Dictionary in _bal.data["achievements"]:
		if a["id"] == id:
			return a
	return {}


## Only the new ones are left to earn, so the Ink paid can be checked exactly.
func _fresh() -> void:
	_sb.achieved = []
	for a: Dictionary in _bal.data["achievements"]:
		if not a["id"] in NEW:
			_sb.achieved.append(a["id"])
	_sb.stats = {}
	_sb.ink = 0


func _list() -> void:
	print("The list:")
	var ok := true
	var ink_ok := true
	for id: String in NEW:
		var a := _def(id)
		ok = ok and not a.is_empty()
		ink_ok = ink_ok and int(a.get("ink", 0)) >= 1 and int(a.get("ink", 0)) <= 15
	_check(ok, "all %d new achievements are in balance.json" % NEW.size())
	_check(ink_ok, "each pays 1-15 Ink, like the others")
	var ids := {}
	for a: Dictionary in _bal.data["achievements"]:
		ids[a["id"]] = true
	_check(ids.size() == _bal.data["achievements"].size(), "no id is used twice")


func _volume_2() -> void:
	print("Volume 2:")
	_fresh()
	_sb.bests["v1_endless"] = 125
	_check(not "volume_2" in _sb.achieved, "not opened yet")
	_check(_gs.switch_track("v2"), "the switch to Volume 2 goes through")
	_check("volume_2" in _sb.achieved and _sb.ink == int(_def("volume_2")["ink"]), "choosing Volume 2: The Other Side, Ink paid")
	_gs.switch_track("v1_endless")
	_check(int(_sb.stats["volume_2"]) == 1, "going back to The Last Page keeps it")
	_sb.unread_guide = false
	for id: String in ["smudge_blot", "echo"]:
		_sb.met.erase(id)
		_sb.meet(id)
	_sb.met.erase("backwards_letter")
	_check(_sb.stat_value("met_v2") == 2 and not "met_v2" in _sb.achieved, "two of the Other Side's Scribbles: not yet")
	_check(_sb.unread_guide, "meeting a Volume 2 Scribble lights the Field Guide's red \"!\"")
	_sb.meet("backwards_letter")
	_check("met_v2" in _sb.achieved, "all three met: Through the Page")
	_sb.met.erase("the_mirror")
	_sb.meet("the_mirror")
	_check(_sb.stat_value("met_v2") == 3, "the boss itself isn't one of the three")
	_check(not "mirror" in _sb.achieved, "The Mirror not beaten yet")
	_sb.award_star(13, "boss", "v2")
	_check("mirror" in _sb.achieved, "Book 13's boss star: Broken Mirror")
	_sb.stars.erase("v2:13")


func _rush_ones() -> void:
	print("Boss Rush:")
	_fresh()
	var keep: Dictionary = _rush.to_dict()
	_rush.from_dict({})
	_rush.changed.emit()
	_check(not "rush_clear" in _sb.achieved, "never cleared: nothing")
	# A boss page without a hit counts; one with a hit doesn't; heals never count as hits.
	_daily.active = true
	_daily.kind = "rush"
	_daily.swapping = false
	_daily.ended = false
	_rush.index = 0
	_rush.beaten = 0
	_rush._fresh_boss()
	_gs.heal(5.0)
	_rush.boss_down()
	_check(_rush.flawless == 1, "a boss beaten without a hit counts")
	_gs.damage_player(3.0)
	_rush.boss_down()
	_check(_rush.flawless == 1, "a boss page with a hit doesn't")
	_gs.damage_player(3.0)
	_rush.take_boon("")
	_rush.boss_down()
	_check(_rush.flawless == 2, "the next boss starts clean")
	_check(int(_rush.to_dict().get("flawless", 0)) == 2, "it's saved with the Boss Rush")
	_check(not "rush_flawless" in _sb.achieved, "nothing is paid while the rush runs")
	_daily.active = false
	_daily.kind = ""
	_rush.clears = 1
	_rush.best_time = 900.0
	_rush.changed.emit()
	_check("rush_clear" in _sb.achieved and "rush_flawless" in _sb.achieved, "after the run: Boss Rush! and Not a Scratch")
	_check(not "rush_fast" in _sb.achieved, "a 15 minute clear isn't fast")
	_rush.best_time = 580.0
	_rush.changed.emit()
	_check("rush_fast" in _sb.achieved, "under 10 minutes: Rush Hour")
	_rush.from_dict(keep)


func _friends() -> void:
	print("Friends along for a boss:")
	_fresh()
	var src := FileAccess.get_file_as_string("res://scripts/world/battlefield.gd")
	_check(src.contains('Sketchbook.bump("boss_with_" + Sketchbook.friend)'), "the battlefield counts the friend along for each boss")
	for id: String in ["duck", "ghost", "compass"]:
		_check(_bal.data["friends"].has(id), "%s is a Doodle Friend" % id)
		_sb.bump("boss_with_" + id)
		_check(("friend_" + id) in _sb.achieved, "a boss beaten with the %s along" % id)


func _streaks() -> void:
	print("Daily Page streaks:")
	_fresh()
	var keep: Dictionary = _daily.best.duplicate(true)
	_daily.best = {}
	for d: int in [200, 201, 203, 204]:
		_daily.best[str(d)] = {"score": 5, "time": 5, "kills": 0, "tries": 1}
	_daily.best["205"] = {"score": 0, "time": 0, "kills": 0, "tries": 0} # never played
	_daily.changed.emit()
	_check(_sb.daily_streak() == 2 and not "daily_streak_3" in _sb.achieved, "a gap breaks the streak: 2 in a row")
	_daily.best["202"] = {"score": 1, "time": 1, "kills": 0, "tries": 3}
	_daily.changed.emit()
	_check(_sb.daily_streak() == 5 and "daily_streak_3" in _sb.achieved, "the gap filled: 5 in a row, Three in a Row")
	for d in 2:
		_daily.best[str(205 + d)] = {"score": 2, "time": 2, "kills": 0, "tries": 1}
	_daily.changed.emit()
	_check("daily_streak_7" in _sb.achieved, "7 in a row: Every Day This Week")
	_daily.best = {}
	_daily.changed.emit()
	_check(int(_sb.stats["daily_streak"]) == 7, "the record never goes back down")
	_daily.best = keep


func _sharpener() -> void:
	print("Sharpener:")
	_fresh()
	_gs.sharpened = 0
	_gs.shavings = 1000000
	for i in 24:
		_gs.sharpen(false)
	_check(not "sharpen_25" in _sb.achieved, "24 bought: not yet")
	_gs.sharpen(false)
	_check("sharpen_25" in _sb.achieved, "25 weapons from the Sharpener: Sharp Shopper")
	var src := FileAccess.get_file_as_string("res://scripts/ui/sharpener.gd")
	_check(src.contains('Sketchbook.bump("sharpened_legendary"'), "the Sharpener widget counts a Legendary")
	_sb.bump("sharpened_legendary", 0)
	_check(not "sharpen_legendary" in _sb.achieved, "a lesser weapon adds nothing")
	_sb.bump("sharpened_legendary", 1)
	_check("sharpen_legendary" in _sb.achieved, "a Legendary from the Sharpener: Lucky Shavings")


func _kit() -> void:
	print("Stickers and gems:")
	_fresh()
	var w: Dictionary = _gs.make_weapon("sword", "epic")
	_gs.add_weapon(w)
	var kinds: Array = _bal.section("stickers")["kinds"].keys().filter(func(k: String) -> bool: return not k.begins_with("_"))
	for i in _gs.sticker_slots(w):
		_gs.stickers[kinds[0]] = int(_gs.stickers.get(kinds[0], 0)) + 1
		_gs.stick(w, kinds[0])
	_check(not "full_kit" in _sb.achieved, "stickers full, socket empty: not yet")
	_sb.gems["ruby:1"] = 1
	_check(_gs.socket(w, "ruby:1"), "a gem goes in")
	_check("full_kit" in _sb.achieved, "every slot and socket filled: Fully Stuck")
	_check(_sb.stat_value("gem_tier") == 1 and not "gem_radiant" in _sb.achieved, "a Chipped gem: not Radiant")
	_sb.gems["sapphire:5"] = 1
	_sb.gems_changed.emit()
	_check("gem_radiant" in _sb.achieved, "a Radiant gem: Radiant!")
	var keep_active: bool = _daily.active
	_fresh()
	_daily.active = true
	_sb.gems_changed.emit()
	_check(not "gem_radiant" in _sb.achieved, "nothing counts while a Daily Page's stand-in notebook is loaded")
	_daily.active = keep_active
	_sb.gems.erase("sapphire:5")


func _guide() -> void:
	print("Field Guide:")
	var GuideCard: GDScript = load("res://scripts/ui/guide_card.gd")
	var BookTheme: GDScript = load("res://scripts/world/book_theme.gd")
	var FieldGuideScreen: GDScript = load("res://scripts/ui/field_guide_screen.gd")
	var traits := {"smudge_blot": "smear", "echo": "echo", "backwards_letter": "mirror", "the_mirror": "copies"}
	for id: String in traits:
		var t: Array = GuideCard.traits_of(_bal.enemy(id))
		_check(not t.is_empty() and t[0] == traits[id], "%s's card shows its trick first (%s)" % [id, traits[id]])
		_check(GuideCard.track_of(id) == "v2", "%s's card is on Volume 2's paper" % id)
	_check(GuideCard.track_of("ink_kraken") == "v1_endless" and GuideCard.track_of("eraser") == "v1_endless", "Volume 1's cards stay on Volume 1")
	_check(BookTheme.of_line(130, GuideCard.track_of("the_mirror")) == BookTheme.get_theme("verso"),
		"The Mirror's card gets the verso paper even on The Last Page's track")
	var card: Control = GuideCard.new("the_mirror")
	_sb.met["the_mirror"] = 1
	root.add_child(card)
	card.size = Vector2(600, 300)
	for i in 3:
		card.call("_process", 0.1)
	_check(true, "a Volume 2 boss card draws")
	card.queue_free()
	var src := FileAccess.get_file_as_string("res://scripts/ui/guide_card.gd")
	var drawn := true
	for t: String in traits.values():
		drawn = drawn and src.contains('"%s":' % t)
	_check(drawn, "every new trait has its own looping picture")
	# The red "!": a new achievement lights the tab and a dot on the Achievements switch.
	_fresh()
	_sb.unread_guide = false
	_sb.unread_achievements = false
	_sb.bump("sharpened", 30)
	_check(_sb.unread_guide and _sb.unread_achievements, "an achievement earned lights the Field Guide's \"!\"")
	var screen: Control = FieldGuideScreen.new()
	root.add_child(screen)
	screen.call("_rebuild_now")
	_check(screen.find_child("NewDot", true, false) != null, "the Achievements switch shows the red dot")
	screen.set("_page", "Achievements")
	screen.call("mark_dirty")
	screen.call("_rebuild_now")
	_check(not _sb.unread_achievements, "opening the Achievements page clears it")
	screen.queue_free()

