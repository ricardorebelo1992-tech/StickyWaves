extends SceneTree
## Sound effects: every listed sound loads, the comic panels fire their sound effects on cue
## (once, or once per loop), a Bookshop purchase rings the register, and the Sound effects
## switch silences them.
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
