extends Node
## Player preferences, saved apart from game progress in user://settings.json,
## so they survive a New Page or a deleted save.

signal changed
signal volume_changed ## A volume slider moved (kept apart so the screen doesn't rebuild mid-drag).

const PATH := "user://settings.json"

var night_page := false
var screen_shake := true
var damage_numbers := true
var music := true
var sounds := true
var hall_of_fame := true ## Show this player's furthest page (under a made-up guest name) to others.
var music_volume := 0.8 ## 0..1
var sounds_volume := 0.8 ## 0..1


func _ready() -> void:
	if FileAccess.file_exists(PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if parsed is Dictionary:
			for key: String in ["night_page", "screen_shake", "damage_numbers", "music", "sounds", "hall_of_fame"]:
				if parsed.has(key):
					set(key, bool(parsed[key]))
			for key: String in ["music_volume", "sounds_volume"]:
				if parsed.has(key):
					set(key, clampf(float(parsed[key]), 0.0, 1.0))
	Ink.set_night(night_page)


## Changes one setting, applies it and saves.
func set_option(key: String, value: bool) -> void:
	set(key, value)
	if key == "night_page":
		Ink.set_night(value)
	_save()
	changed.emit()


## Sets a volume (0..1). Saves only when asked (when the slider is let go).
func set_volume(key: String, value: float, save := false) -> void:
	set(key, clampf(value, 0.0, 1.0))
	volume_changed.emit()
	if save:
		_save()


func _save() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"night_page": night_page, "screen_shake": screen_shake,
			"damage_numbers": damage_numbers, "music": music, "sounds": sounds, "hall_of_fame": hall_of_fame,
			"music_volume": music_volume, "sounds_volume": sounds_volume}, "\t"))
