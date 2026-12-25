extends SceneTree
## Sound effects: every listed sound loads, the comic panels fire their sound effects on cue
## (once, or once per loop), a Bookshop purchase rings the register, and the Sound effects
## switch silences them. The story strips' FWUMP / rumble / POW / POOF / PLOP / page turn fire once,
## dragging a sticker lifts it with one sound, and busy-fight sounds are quiet and rate-limited.
## The cues for gear, dodges, the Daily Page, the fill bucket, templates, Second Circle and the
## Daily Doodles prize each fire from their own trigger (see _new_cues).
## Run: godot --headless --fixed-fps 60 -s res://tests/audio_test.gd

var _frame := 0
var _ok := true


func _check(cond: bool, what: String) -> void:
	if not cond:
		_ok = false
		print("FAIL: ", what)


## Steps a comic panel from 0 to `until` seconds and counts the plays of `id`.
func _count(art: String, id: String, until: float) -> int:
	var audio := root.get_node("Audio")
	var sc: Control = load("res://scripts/ui/comic_scene.gd").new(art, Vector2(660, 280))
	root.add_child(sc)
	var n := 0
	var t := 0.0
	while t < until:
		t += 1.0 / 60.0
		audio._last_played.erase(id)
		sc.play(t)
		if audio._last_played.has(id):
			n += 1
	sc.free()
	return n


## Steps a story-strip panel of the first Book from 0 to `until` seconds, counting plays of `id`.
func _count_strip(art: String, id: String, until: float) -> int:
	var audio := root.get_node("Audio")
	var w: Dictionary = root.get_node("Balance").data["worlds"][0]
	var gd: GDScript = load("res://scripts/ui/strip_scene.gd")
	var sc: Control = gd.new(art, w, String(w["boss"]), Vector2(330, 300))
	root.add_child(sc)
	var n := 0
	var t := 0.0
	while t < until:
		t += 1.0 / 60.0
		audio._last_played.erase(id)
		sc.play(t)
		if audio._last_played.has(id):
			n += 1
	sc.free()
	return n


## Says whether `id` fires while `action` runs (its last play is cleared first, so the rate
## limit can't hide it).
func _fires(id: String, action: Callable) -> bool:
	var audio := root.get_node("Audio")
	audio._last_played.erase(id)
	action.call()
	return audio._last_played.has(id)


func _tap_at(c: Control, pos: Vector2, pressed: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = pressed
	ev.position = pos
	c._gui_input(ev)


func _new_cues() -> void:
	var audio := root.get_node("Audio")
	var gear := root.get_node("Gear")
	var gs := root.get_node("GameState")
	var store := root.get_node("Store")
	var goals := root.get_node("Goals")
	var bf: Node2D = root.get_node("Main/Battlefield")
	for id: String in ["gear_drop", "gear_merge", "gear_on", "dodge", "tear_off", "daily_open", "daily_go", "stopwatch",
			"tally", "new_best", "bucket", "template", "ring_grow", "zoom_out", "prize_all"]:
		_check(id in audio.SFX and audio.MIX.has(id), "new cue listed and mixed: " + id)
		var mix: Array = audio.MIX.get(id, [0.0, 0.0])
		_check(float(mix[0]) <= -4.0 and float(mix[0]) >= -12.0 and float(mix[1]) >= 0.07, "level in line with the rest: " + id)
	# Gear: a drop clinks, three of a kind merge with a forge ring, putting one on buckles it.
	gear.from_dict({})
	var first: Dictionary = gear.make("helmet", "common")
	_check(_fires("gear_drop", func() -> void: gear.add(first)), "a gear drop clinks")
	_check(not _fires("gear_drop", func() -> void: gear.add(gear.make("helmet", "common"), true)), "a quiet add stays quiet")
	var spare: Dictionary = gear.make("helmet", "common")
	gear.add(spare, true)
	gear.add(gear.make("helmet", "common"), true)
	_check(_fires("gear_on", func() -> void: gear.wear(spare)), "wearing gear buckles it on")
	_check(gear.can_merge(spare) and _fires("gear_merge", func() -> void: gear.merge(spare)), "a merge rings the forge")
	# Dodge: the charm's miss whooshes, and spamming it plays once per gap.
	gear.from_dict({})
	var charm: Dictionary = gear.make("charm", "mythic")
	charm["stats"] = [{"s": "dodge", "v": 100.0}]
	gear.add(charm, true)
	gear.wear(charm)
	gs.hp = gs.max_hp
	audio._last_played.erase("dodge")
	var tries := 0
	while not audio._last_played.has("dodge") and tries < 400:
		bf.hurt_player(0.0)
		tries += 1
	_check(audio._last_played.has("dodge"), "a dodged hit whooshes")
	var now := Time.get_ticks_msec() / 1000.0
	audio._last_played["dodge"] = now - 0.1
	audio.play("dodge")
	_check(is_equal_approx(float(audio._last_played["dodge"]), now - 0.1), "dodge spam waits out its gap")
	gear.from_dict({})
	# Daily Page: the button tears a sheet off, the card opens, Play rings the bell, the result
	# clicks the stopwatch, ticks while the score counts, and crowns a new best once.
	var button: Control = load("res://scripts/ui/daily_button.gd").new()
	root.add_child(button)
	_check(_fires("tear_off", func() -> void: _tap_at(button, Vector2(30, 30), false)), "the Daily Page button tears a sheet off")
	button.free()
	var card: Control = load("res://scripts/ui/daily_card.gd").new()
	card.size = Vector2(720, 1280)
	root.add_child(card)
	_check(_fires("daily_open", card.open_intro), "the Daily Page card opens with its chime")
	card._t = 1.0
	_check(_fires("daily_go", func() -> void: _tap_at(card, card.main_button().get_center(), true)), "Play rings the start bell")
	_check(_fires("stopwatch", func() -> void: card.open_result({"score": 420, "new_best": true, "reward": 3})), "the result clicks the stopwatch")
	var ticks := 0
	var crowns := 0
	var early_tick := false
	for i in 150:
		audio._last_played.erase("tally")
		audio._last_played.erase("new_best")
		card._process(1.0 / 60.0)
		if audio._last_played.has("tally"):
			ticks += 1
			early_tick = early_tick or card._t < 0.8
		if audio._last_played.has("new_best"):
			crowns += 1
	_check(ticks > 10 and not early_tick, "the score ticks while it counts up (%d)" % ticks)
	_check(crowns == 1, "a new best crowns once")
	card.open_result({"score": 10, "new_best": false, "reward": 0})
	crowns = 0
	for i in 150:
		audio._last_played.erase("new_best")
		card._process(1.0 / 60.0)
		if audio._last_played.has("new_best"):
			crowns += 1
	_check(crowns == 0, "no fanfare without a new best")
	card.free()
	# Doodle Studio: the bucket pours paint, a template slides a sheet in.
	var studio: Control = load("res://scripts/ui/doodle_studio.gd").new()
	root.add_child(studio)
	studio.strokes().append({"c": "ink", "w": 0.32, "p": [-0.4, -0.4, 0.4, -0.4, 0.4, 0.4, -0.4, 0.4, -0.4, -0.4]})
	_check(_fires("bucket", func() -> void: studio.fill_at(Vector2.ZERO)), "the fill bucket glugs")
	var had_pro: bool = "studio_pro" in store.owned
	store.buy("studio_pro")
	_check(_fires("template", func() -> void: studio.load_template("robot")), "picking a template slides it in")
	if not had_pro:
		store.owned.erase("studio_pro")
	studio.free()
	# Second Circle: the ring grows with a swirl, and the page zooms out after it, once.
	gs.start_page()
	bf._ease_zoom(1.0 / 60.0)
	var picker: Control = load("res://scripts/ui/margin_notes_picker.gd").new()
	_check(_fires("ring_grow", func() -> void: picker._take("second_circle")), "Second Circle grows a ring")
	picker.free()
	var zooms := 0
	for i in 120:
		audio._last_played.erase("zoom_out")
		bf._ease_zoom(1.0 / 60.0)
		if audio._last_played.has("zoom_out"):
			zooms += 1
	_check(zooms == 1, "the page zooms out with one whoosh")
	gs.notes.erase("second_circle")
	# Daily Doodles: the third goal collected plays the all-three prize.
	goals.refresh_day()
	goals.goals = [
		{"kind": "erase", "target": 1, "progress": 1, "collected": false},
		{"kind": "lines", "target": 1, "progress": 1, "collected": false},
		{"kind": "dodge", "target": 1, "progress": 1, "collected": false},
	]
	_check(_fires("collect", func() -> void: goals.collect(0)) and not _fires("prize_all", func() -> void: goals.collect(1)), "the first goals just collect")
	_check(_fires("prize_all", func() -> void: goals.collect(2)), "all three done plays the prize")


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 1:
		for n: String in ["SaveGame", "Store", "Ads", "Goals", "Daily"]:
			root.get_node(n).path = "user://audio_test_%s.json" % n.to_lower()
		root.add_child(load("res://scenes/main.tscn").instantiate())
	if _frame != 3:
		return false
	var audio := root.get_node("Audio")
	var settings := root.get_node("Settings")
	settings.sounds = true
	for id: String in audio.SFX:
		_check(audio._streams.get(id) is AudioStreamWAV, "sound loads: " + id)
	_check(_count("lid", "click", 6.0) == 1, "CLICK! once")
	_check(_count("lid", "creak", 6.0) == 2, "two CREAKs")
	_check(_count("inkwell_found", "plink", 6.0) == 1, "PLINK! once")
	_check(_count("unfinished", "zoom", 3.4) == 0, "no ZOOM! before the run")
	_check(_count("unfinished", "zoom", 3.0 * float(load("res://scripts/ui/comic_scene.gd").CROWD_LOOP)) == 3, "ZOOM! each loop")
	_check(_count_strip("arrive", "fwump", 4.0) == 1, "FWUMP! once")
	_check(_count_strip("arrive", "page_turn", 4.0) == 1, "the page turns once")
	_check(_count_strip("loom", "rumble", 4.0) == 1, "the boss looms with one rumble")
	_check(_count_strip("beaten", "pow", 4.0) == 1, "POW! once")
	_check(_count_strip("beaten", "poof", 4.0) == 1, "POOF! once")
	_check(_count_strip("dressed", "plop", 4.0) == 1, "PLOP! once")
	_check(_count_strip("look", "page_turn", 4.0) == 0, "no page turn without a turn")
	# Busy-fight sounds are quiet and keep a gap, so a crowd doesn't spam them.
	for id: String in ["pow", "scratch", "squelch", "sticker_tick"]:
		var mix: Array = audio.MIX[id]
		_check(float(mix[0]) <= -9.0 and float(mix[1]) >= 0.07, "quiet and rate-limited: " + id)
	var now := Time.get_ticks_msec() / 1000.0
	audio._last_played["scratch"] = now - 0.05
	audio.play("scratch")
	_check(is_equal_approx(float(audio._last_played["scratch"]), now - 0.05), "scratch waits out its gap")
	audio._last_played["scratch"] = now - 1.0
	audio.play("scratch")
	_check(float(audio._last_played["scratch"]) > now - 0.5, "scratch plays after its gap")
	# Dragging a drawer piece: one lift sound, not one per mouse move.
	var studio: Control = load("res://scripts/ui/doodle_studio.gd").new()
	root.add_child(studio)
	audio._last_played.erase("sticker_lift")
	studio.drag_tile("hat", Vector2(100, 100))
	_check(audio._last_played.has("sticker_lift"), "picking a sticker up lifts it")
	audio._last_played.erase("sticker_lift")
	studio.drag_tile("hat", Vector2(120, 110))
	_check(not audio._last_played.has("sticker_lift"), "dragging it on is silent")
	studio.free()
	audio._last_played.erase("register")
	root.get_node("Store").purchased.emit("test")
	_check(audio._last_played.has("register"), "purchase rings the register")
	_new_cues()
	settings.sounds = false
	audio._last_played.erase("tap")
	audio.play("tap")
	_check(not audio._last_played.has("tap"), "Sound effects off silences")
	settings.sounds = true
	print("AUDIO TEST ", "PASSED" if _ok else "FAILED")
	quit(0 if _ok else 1)
	return false
