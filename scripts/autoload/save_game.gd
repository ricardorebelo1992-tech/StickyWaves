extends Node
## Saves the Sketchbook and the current page to user://save.json, loads it on start,
## and pays out shavings for time spent away (it's an idle game).
## Saving is off in headless runs, so tests never touch a real save.

const PATH := "user://save.json"
const VERSION := 1
const AUTOSAVE_SECONDS := 15.0

var enabled := DisplayServer.get_name() != "headless"
var _timer := 0.0


func _ready() -> void:
	if enabled:
		load_game()
	GameState.line_changed.connect(func(_l: int) -> void: save_game())
	GameState.page_started.connect(save_game)
	Sketchbook.ranks_changed.connect(save_game)


func _process(delta: float) -> void:
	_timer += delta
	if _timer >= AUTOSAVE_SECONDS:
		save_game()


func _notification(what: int) -> void:
	# Phones pause apps without closing them, so save on pause as well as on quit.
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED \
			or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		save_game()


func save_game() -> void:
	_timer = 0.0
	if not enabled:
		return
	var data := {
		"version": VERSION,
		"saved_at": Time.get_unix_time_from_system(),
		"sketchbook": Sketchbook.to_dict(),
		"page": GameState.to_dict(),
	}
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data))


func load_game() -> void:
	if not FileAccess.file_exists(PATH):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if not parsed is Dictionary:
		push_warning("Save file is unreadable; starting fresh.")
		return
	var data: Dictionary = parsed
	Sketchbook.from_dict(data.get("sketchbook", {}))
	GameState.from_dict(data.get("page", {}))
	_pay_offline(Time.get_unix_time_from_system() - float(data.get("saved_at", 0.0)))


## Shavings for time away: a fraction of what clearing Lines at this depth would earn.
func _pay_offline(seconds_away: float) -> void:
	var cfg := Balance.section("offline")
	if seconds_away < float(cfg["min_seconds"]):
		return
	var seconds := minf(seconds_away, float(cfg["max_hours"]) * 3600.0)
	var lines := seconds / float(cfg["seconds_per_line"])
	var earned := GameState.earn_shavings(GameState.line_reward(GameState.line) * lines * float(cfg["efficiency"]))
	if earned > 0:
		GameState.welcome_message = "While you were away: +%d shavings" % earned


func delete_save() -> void:
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
