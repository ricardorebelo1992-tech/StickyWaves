extends Node
## Player preferences, saved apart from game progress in user://settings.json,
## so they survive a New Page or a deleted save.

signal changed

const PATH := "user://settings.json"

var night_page := false
var screen_shake := true
var damage_numbers := true
var music := true
var sounds := true


func _ready() -> void:
	if FileAccess.file_exists(PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if parsed is Dictionary:
			for key: String in ["night_page", "screen_shake", "damage_numbers", "music", "sounds"]:
				if parsed.has(key):
					set(key, bool(parsed[key]))
	Ink.set_night(night_page)


## Changes one setting, applies it and saves.
func set_option(key: String, value: bool) -> void:
	set(key, value)
	if key == "night_page":
		Ink.set_night(value)
	_save()
	changed.emit()


func _save() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"night_page": night_page, "screen_shake": screen_shake,
			"damage_numbers": damage_numbers, "music": music, "sounds": sounds}, "\t"))
