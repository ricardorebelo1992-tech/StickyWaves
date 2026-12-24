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
##   is_showing() -> bool           an ad (or the test card) is on screen right now
## In test mode the placeholder is AdCard (scripts/ui/ad_card.gd): a notebook page with a
## 5-second pencil countdown, then "Collect reward". In headless runs (tests, sims) there is
## no card: the reward is given straight away.
## Counts are saved to user://ads.json (not in headless runs) and reset each day.

signal watched(reward_id: String)

const PATH := "user://ads.json"

var day := ""
var counts := {} ## reward_id -> times today; "_all" -> total today
var enabled := DisplayServer.get_name() != "headless"
var path := PATH ## Where the counts are saved (tests point it at a temp folder).
## The test card. main.gd puts one on its overlay layer and it registers itself here; if
## none is registered (a screen shown on its own) Ads makes one of its own on demand.
var card: AdCard

var _pending_id := "" ## The reward the ad on screen is for; "" when none is showing.
var _pending_done := Callable()


func _ready() -> void:
	if enabled:
		_load()


func test_mode() -> bool:
	return _backend() == null


func is_showing() -> bool:
	return _pending_id != ""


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
	if is_showing() or not can_show(reward_id):
		on_done.call(false)
		return
	if not enabled:
		# Headless (tests, sims): no card, the reward is given straight away.
		_count(reward_id)
		on_done.call(true)
		return
	_pending_id = reward_id
	_pending_done = on_done
	var real := _backend()
	if real != null:
		_backend_show(real, reward_id)
	else:
		_test_card().open(reward_id, _finish)


## Called once the ad (or the test card) is over: `earned` is true only if the player
## watched it to the end and collected.
func _finish(earned: bool) -> void:
	if not is_showing():
		return
	var id := _pending_id
	var done := _pending_done
	_pending_id = ""
	_pending_done = Callable()
	if earned:
		_count(id)
	if done.is_valid():
		done.call(earned)


func _test_card() -> AdCard:
	if card == null or not is_instance_valid(card):
		var layer := CanvasLayer.new()
		layer.layer = 9
		layer.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(layer)
		card = AdCard.new()
		card.name = "AdCard"
		layer.add_child(card)
	return card


# --- Backend --------------------------------------------------------------------------
# The real ad network goes here. When an AdMob plugin is added to the Android/iOS export it
# shows up as an Engine singleton; `_backend()` finds it and `_backend_show()` asks it for a
# rewarded ad. The plugin must end up calling `_finish(true)` when the player earned the
# reward and `_finish(false)` when the ad was closed early or failed to load (connect its
# signals to those, e.g. "rewarded_ad_user_earned_reward" / "rewarded_ad_dismissed_full_screen_content").
# Until then (BACKEND_WIRED false, or no plugin on this device) `_backend()` returns null
# and the test card is used.

const BACKEND_WIRED := false ## Set true once _backend_show() really calls the plugin.
const BACKEND_SINGLETONS: Array[String] = ["AdMob", "GodotAdMob", "PoingGodotAdMob"]


func _backend() -> Object:
	if not BACKEND_WIRED:
		return null
	for n in BACKEND_SINGLETONS:
		if Engine.has_singleton(n):
			return Engine.get_singleton(n)
	return null


func _backend_show(_real: Object, _reward_id: String) -> void:
	# PLUGIN CALL GOES HERE, e.g. _real.show_rewarded_ad() once the ad unit is loaded, with
	# its "earned" / "closed" signals wired to _finish(true) / _finish(false). Pause the
	# fight (get_tree().paused) while it plays, as AdCard does.
	_test_card().open(_reward_id, _finish)


func _count(reward_id: String) -> void:
	_roll_day()
	counts[reward_id] = int(counts.get(reward_id, 0)) + 1
	counts["_all"] = int(counts.get("_all", 0)) + 1
	_save()
	watched.emit(reward_id)


func _save() -> void:
	if not enabled:
		return
	SaveFile.write_json(path, {"day": day, "counts": counts})


## Reads the saved counts (a damaged file reads as no ads watched today).
func _load() -> void:
	var d := SaveFile.read_json(path)
	day = SaveFile.text(d.get("day"))
	counts = {}
	var saved := SaveFile.dict(d.get("counts"))
	for id: Variant in saved:
		var n := SaveFile.num(saved[id], -1)
		if n >= 0:
			counts[String(id)] = n
