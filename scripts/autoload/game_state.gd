extends Node
## State of the current page (run): Line, shavings, HP and equipped weapons.

signal line_changed(line: int)
signal shavings_changed(total: int)
signal hp_changed(hp: float, max_hp: float)
signal loadout_changed
signal announced(text: String)

var line := 1
var best_line := 1
var shavings := 0
var max_hp := 100.0
var hp := 100.0
var attack_speed := 1.0
var damage_mult := 1.0
## One entry per ring slot: {} for an empty slot, else {"type": ..., "rarity": ...}.
var equipped: Array[Dictionary] = []


func _ready() -> void:
	start_page()


## Starts a fresh page: Line 1, no shavings, starting weapons.
func start_page() -> void:
	line = 1
	shavings = 0
	max_hp = float(Balance.section("player")["max_hp"])
	hp = max_hp
	equipped.clear()
	var slots := int(Balance.section("ring")["slots"])
	for i in slots:
		equipped.append({})
	var loadout: Array = Balance.data["starting_loadout"]
	for i in mini(loadout.size(), slots):
		equipped[i] = (loadout[i] as Dictionary).duplicate()
	line_changed.emit(line)
	shavings_changed.emit(shavings)
	hp_changed.emit(hp, max_hp)
	loadout_changed.emit()


func add_shavings(amount: int) -> void:
	shavings += amount
	shavings_changed.emit(shavings)


func damage_player(amount: float) -> void:
	hp = maxf(0.0, hp - amount)
	hp_changed.emit(hp, max_hp)


func heal(amount: float) -> void:
	hp = minf(max_hp, hp + amount)
	hp_changed.emit(hp, max_hp)


func complete_line() -> void:
	line += 1
	best_line = maxi(best_line, line)
	line_changed.emit(line)


## The Doodle got erased: knock the page back a few Lines and redraw at full HP.
func apply_setback() -> void:
	line = maxi(1, line - int(Balance.section("lines")["death_setback"]))
	hp = max_hp
	line_changed.emit(line)
	hp_changed.emit(hp, max_hp)


func announce(text: String) -> void:
	announced.emit(text)
