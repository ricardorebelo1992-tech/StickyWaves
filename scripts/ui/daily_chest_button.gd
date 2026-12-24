class_name DailyChestButton
extends VBoxContainer
## The daily chest: once a day the player may watch an optional ad to open it. Inside is one
## weapon, rolled with the same odds as a Smudge drop, plus shavings worth about two Lines
## of play at the current depth. Works on its own: `DailyChestButton.new()` anywhere.

signal opened(weapon: Dictionary, shavings: int)

const REWARD_ID := "daily_chest"
const LINES_OF_SHAVINGS := 2.0

var button: Button
var result: Label
var _waiting := false


func _init() -> void:
	add_theme_constant_override("separation", 8)
	button = Button.new()
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(0, 72)
	button.pressed.connect(open_chest)
	add_child(button)
	result = Label.new()
	result.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result.add_theme_font_size_override("font_size", 24)
	result.visible = false
	add_child(result)
	refresh()


func _ready() -> void:
	Ads.watched.connect(func(_id: String) -> void: refresh())
	visibility_changed.connect(refresh)
	# The day can roll over while the screen is open.
	var t := Timer.new()
	t.wait_time = 30.0
	t.autostart = true
	t.timeout.connect(refresh)
	add_child(t)


## Already opened today ("tomorrow"), out of ads for the day ("cap"), or "ready".
func state() -> String:
	if _waiting:
		return "waiting"
	if Ads.can_show(REWARD_ID):
		return "ready"
	var per_day := int(Ads._cfg().get("rewards", {}).get(REWARD_ID, {}).get("per_day", 1))
	if int(Ads.counts.get(REWARD_ID, 0)) >= per_day:
		return "tomorrow"
	return "cap"


func refresh() -> void:
	match state():
		"ready":
			button.text = "Daily chest: watch an ad"
		"waiting":
			button.text = "Opening the chest..."
		"tomorrow":
			button.text = "Daily chest: come back tomorrow"
		_:
			button.text = "Daily chest: no more ads today"
	button.disabled = state() != "ready"


func open_chest() -> void:
	if state() != "ready":
		return
	_waiting = true
	refresh()
	Ads.show_rewarded(REWARD_ID, _on_ad_done)


func _on_ad_done(rewarded: bool) -> void:
	_waiting = false
	if rewarded:
		var got := GameState.add_boss_loot(1, GameState.smudge_loot_weights())
		var shavings := GameState.earn_shavings(GameState.line_reward(GameState.line) * LINES_OF_SHAVINGS)
		var w: Dictionary = got[0] if not got.is_empty() else {}
		var found := "Daily chest: %s and +%d shavings!" % [GameState.weapon_name(w), shavings] if not w.is_empty() \
				else "Daily chest: +%d shavings!" % shavings
		result.text = found
		result.visible = true
		if not w.is_empty():
			result.add_theme_color_override("font_color", Balance.rarity_color(String(w["rarity"])).darkened(0.35))
		GameState.announce(found)
		Audio.play("loot")
		opened.emit(w, shavings)
	refresh()
