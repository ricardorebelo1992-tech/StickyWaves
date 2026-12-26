extends Node
## Saves the Sketchbook and the current page to user://save.json, loads it on start,
## and pays out shavings for time spent away (it's an idle game).
## Saving is off in headless runs, so tests never touch a real save.

const PATH := "user://save.json"
const VERSION := 1
const AUTOSAVE_SECONDS := 15.0

const CODE_PREFIX := "LD1" ## Save codes: "LD1.<checksum>.<gzip+base64 JSON>".

signal saved ## After every save to the device.
signal loaded ## After a save code or a cloud save replaced the notebook.
signal offline_paid(amount: int) ## Shavings were paid for time away (the welcome-back card).

var enabled := DisplayServer.get_name() != "headless"
var path := PATH ## Where the save lives (tests point it at a temp folder).
var _timer := 0.0
## The last time-away payout not yet shown on the welcome-back card (0 once it's shown).
var offline_amount := 0


func _ready() -> void:
	if enabled:
		load_game()
	GameState.line_changed.connect(func(_l: int) -> void: save_game())
	GameState.page_started.connect(save_game)
	Sketchbook.ranks_changed.connect(save_game)
	Gear.changed.connect(save_game)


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
	if not SaveFile.write_json(path, snapshot()):
		push_warning("Couldn't write the save; the last good one is kept.")
	saved.emit()


func load_game() -> void:
	if not SaveFile.exists(path):
		return
	var data := SaveFile.read_json(path)
	if data.is_empty():
		push_warning("Save file is unreadable; starting fresh.")
		return
	_apply(data)
	# A save without a readable time pays nothing (not the full time-away cap).
	var now := Time.get_unix_time_from_system()
	_pay_offline(now - SaveFile.real(data.get("saved_at"), now))


## Shavings for time away: a fraction of what clearing Lines at this depth would earn.
func _pay_offline(seconds_away: float) -> void:
	var cfg := Balance.section("offline")
	if seconds_away < float(cfg["min_seconds"]):
		return
	var seconds := minf(seconds_away, float(cfg["max_hours"]) * 3600.0)
	var lines := seconds / float(cfg["seconds_per_line"])
	var earned := GameState.earn_shavings(GameState.line_reward(GameState.line) * lines * float(cfg["efficiency"]))
	if earned > 0:
		offline_amount = earned
		offline_paid.emit(earned)


func delete_save() -> void:
	SaveFile.remove(path)


## Settings → "Start over": wipes the notebook back to a brand-new game (pages, weapons, Ink,
## Sketchbook, friends, gems, gear, achievements, Daily and Boss Rush records, goals) and reloads the
## game from its title. Kept: settings and the Bookshop's bought things (store.json, real money),
## and the cloud account (whose copy is overwritten with the fresh notebook, so it can't bring the old one back).
func start_over() -> void:
	Daily.drop()
	for file: String in [path, Daily.path, BossRush.path, Goals.path]:
		SaveFile.remove(file)
	Sketchbook.from_dict({})
	Gear.from_dict({})
	GameState.from_dict({})
	GameState.start_page()
	Daily.from_dict({})
	BossRush.from_dict({})
	Goals.from_dict({})
	save_game()
	if CloudSave.state == CloudSave.State.READY:
		CloudSave.backup()
	get_tree().paused = false
	get_tree().reload_current_scene()


## The whole notebook as one dictionary: what's written to the device, to a save code and to the cloud.
func snapshot() -> Dictionary:
	if Daily.active:
		# A Daily Page or Boss Rush run is on: save the notebook it put aside, never the daily page.
		var real := Daily.real_snapshot()
		return {"version": VERSION, "saved_at": Time.get_unix_time_from_system(), "sketchbook": real["sketchbook"], "page": real["page"],
			"gear": Gear.to_dict()} # gear isn't swapped out for a run
	return {
		"version": VERSION,
		"saved_at": Time.get_unix_time_from_system(),
		"sketchbook": Sketchbook.to_dict(),
		"page": GameState.to_dict(),
		"gear": Gear.to_dict(),
	}


func _apply(data: Dictionary) -> void:
	Sketchbook.from_dict(SaveFile.dict(data.get("sketchbook")))
	Gear.from_dict(SaveFile.dict(data.get("gear"))) # Before the page, so max HP counts the gear.
	GameState.from_dict(SaveFile.dict(data.get("page")))


## How far a save got, to pick between two of them: furthest Line ever, then Editions, then Ink, then newest.
static func progress(data: Dictionary) -> Array:
	var sb := SaveFile.dict(data.get("sketchbook"))
	return [SaveFile.num(sb.get("best_line_ever"), 1), SaveFile.num(sb.get("pages"), 1), SaveFile.num(sb.get("ink"), 0),
		SaveFile.real(data.get("saved_at"), 0.0)]


## True if save `a` is further along than save `b`.
static func is_ahead(a: Dictionary, b: Dictionary) -> bool:
	var pa := progress(a)
	var pb := progress(b)
	for i in pa.size():
		if pa[i] != pb[i]:
			return pa[i] > pb[i]
	return false


## A save as one line of text you can copy to another device.
static func encode(data: Dictionary) -> String:
	var json := JSON.stringify(data)
	var packed := json.to_utf8_buffer().compress(FileAccess.COMPRESSION_GZIP)
	return "%s.%s.%s" % [CODE_PREFIX, json.sha256_text().substr(0, 8), Marshalls.raw_to_base64(packed)]


## Reads a save code back. Returns {} if it isn't a whole, valid code.
static func decode(code: String) -> Dictionary:
	var parts := code.strip_edges().replace("\n", "").replace(" ", "").split(".")
	if parts.size() != 3 or parts[0] != CODE_PREFIX:
		return {}
	var packed := Marshalls.base64_to_raw(parts[2])
	if packed.is_empty():
		return {}
	var raw := packed.decompress_dynamic(16 * 1024 * 1024, FileAccess.COMPRESSION_GZIP)
	var json := raw.get_string_from_utf8()
	if json.sha256_text().substr(0, 8) != parts[1]:
		return {} # Cut off or changed while copying.
	var parsed: Variant = JSON.parse_string(json)
	if not parsed is Dictionary or not parsed.get("sketchbook") is Dictionary:
		return {}
	return parsed


## This notebook as a save code.
func export_code() -> String:
	return encode(snapshot())


## Replaces this notebook with the one in `code`. Returns "" if it worked, else what went wrong.
func import_code(code: String) -> String:
	var data := decode(code)
	if data.is_empty():
		return "That code didn't work. Copy the whole code, from LD1 to the end, and try again."
	replace_with(data)
	return ""


## Swaps in a whole other notebook (from a save code or the cloud) and saves it here.
func replace_with(data: Dictionary) -> void:
	Daily.drop()
	_apply(data)
	save_game()
	loaded.emit()
