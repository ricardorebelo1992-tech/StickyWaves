extends Node
## Optional rewarded ads: the player chooses to watch one for a small reward. Never forced,
## never in the middle of a fight, at most `daily_cap` a day (data/cosmetics.json "ads").
##
## CONTRACT (other code relies on these):
##   left_today() -> int            ads still allowed today
##   can_show(reward_id) -> bool    under the daily cap, and under that reward's own "per_day"
##   show_rewarded(reward_id, on_done: Callable)   plays an ad; calls on_done(true) if the
##                                  player earned the reward, on_done(false) if not
##   test_mode() -> bool            true until a real ad network (AdMob) is plugged in: the
##                                  "ad" is then a short placeholder card
## Counts are saved to user://ads.json (not in headless runs) and reset each day.

signal watched(reward_id: String)

const PATH := "user://ads.json"

var day := ""
var counts := {} ## reward_id -> times today; "_all" -> total today
var enabled := DisplayServer.get_name() != "headless"


func _ready() -> void:
	if enabled:
		_load()


func test_mode() -> bool:
	return true


func _today() -> String:
	return Time.get_date_string_from_system()


func _roll_day() -> void:
	if day != _today():
		day = _today()
		counts = {}


func _cfg() -> Dictionary:
	return Store.data.get("ads", {}) if Store.data.has("ads") else {}


func left_today() -> int:
	_roll_day()
	return maxi(0, int(_cfg().get("daily_cap", 5)) - int(counts.get("_all", 0)))


func can_show(reward_id: String) -> bool:
	_roll_day()
	var per_day := int(_cfg().get("rewards", {}).get(reward_id, {}).get("per_day", 999))
	return left_today() > 0 and int(counts.get(reward_id, 0)) < per_day


func show_rewarded(reward_id: String, on_done: Callable) -> void:
	if not can_show(reward_id):
		on_done.call(false)
		return
	# Test mode: no ad network yet, so the reward is given straight away.
	_count(reward_id)
	on_done.call(true)


func _count(reward_id: String) -> void:
	_roll_day()
	counts[reward_id] = int(counts.get(reward_id, 0)) + 1
	counts["_all"] = int(counts.get("_all", 0)) + 1
	_save()
	watched.emit(reward_id)


func _save() -> void:
	if not enabled:
		return
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"day": day, "counts": counts}))


func _load() -> void:
	if not FileAccess.file_exists(PATH):
		return
	var f := FileAccess.open(PATH, FileAccess.READ)
	var d: Variant = JSON.parse_string(f.get_as_text()) if f else null
	if d is Dictionary:
		day = String(d.get("day", ""))
		counts = d.get("counts", {})
