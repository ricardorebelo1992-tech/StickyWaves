extends SceneTree
## Sound effects: every listed sound loads, the comic panels fire their sound effects on cue
## (once, or once per loop), a Bookshop purchase rings the register, and the Sound effects
## switch silences them. The story strips' FWUMP / rumble / POW / POOF / PLOP / page turn fire once,
## dragging a sticker lifts it with one sound, and busy-fight sounds are quiet and rate-limited.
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


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame < 3:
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
	settings.sounds = false
	audio._last_played.erase("tap")
	audio.play("tap")
	_check(not audio._last_played.has("tap"), "Sound effects off silences")
	settings.sounds = true
	print("AUDIO TEST ", "PASSED" if _ok else "FAILED")
	quit(0 if _ok else 1)
	return true
