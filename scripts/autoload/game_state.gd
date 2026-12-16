extends Node
## State of the current page (run): Line, shavings, HP and weapons.
##
## Weapons are Dictionaries {"id", "type", "rarity", "rerolls"}. `weapons` holds
## every weapon owned; `equipped` holds the same Dictionary objects per ring
## slot ({} for an empty slot). Weapons not in the ring are kept in the Margin.

signal line_changed(line: int)
signal shavings_changed(total: int)
signal hp_changed(hp: float, max_hp: float)
signal loadout_changed
signal loot_changed
signal announced(text: String)

var line := 1
var best_line := 1
var shavings := 0
var max_hp := 100.0
var hp := 100.0
var attack_speed := 1.0
var damage_mult := 1.0
var weapons: Array[Dictionary] = []
var equipped: Array[Dictionary] = []
## Boss loot waiting in the Pencil Case to be rerolled or kept.
var pending_loot: Array[Dictionary] = []

var _next_weapon_id := 1


func _ready() -> void:
	start_page()


## Starts a fresh page: Line 1, no shavings, starting weapons.
func start_page() -> void:
	line = 1
	shavings = 0
	max_hp = float(Balance.section("player")["max_hp"])
	hp = max_hp
	weapons.clear()
	pending_loot.clear()
	equipped.clear()
	for i in int(Balance.section("ring")["slots"]):
		equipped.append({})
	for entry: Dictionary in Balance.data["starting_loadout"]:
		add_weapon(make_weapon(entry["type"], entry["rarity"]))
	line_changed.emit(line)
	shavings_changed.emit(shavings)
	hp_changed.emit(hp, max_hp)
	loadout_changed.emit()
	loot_changed.emit()


# --- Line, HP and shavings -------------------------------------------------

func add_shavings(amount: int) -> void:
	shavings += amount
	shavings_changed.emit(shavings)


## Spends shavings if there are enough. Returns false and spends nothing otherwise.
func spend(amount: int) -> bool:
	if amount > shavings:
		return false
	shavings -= amount
	shavings_changed.emit(shavings)
	return true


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


# --- Weapons ---------------------------------------------------------------

func make_weapon(type_id: String, rarity_id: String) -> Dictionary:
	var w := {"id": _next_weapon_id, "type": type_id, "rarity": rarity_id, "rerolls": 0}
	_next_weapon_id += 1
	return w


## A random weapon type with a rarity picked from `weights` (one per rarity tier).
func roll_weapon(weights: Array) -> Dictionary:
	var types: Array = Balance.section("shop")["weapon_types"]
	var total := 0.0
	for x in weights:
		total += float(x)
	var roll := randf() * total
	var tier := 0
	for i in weights.size():
		roll -= float(weights[i])
		if roll < 0.0:
			tier = i
			break
	return make_weapon(types.pick_random(), Balance.rarity_at(tier)["id"])


func weapon_name(w: Dictionary) -> String:
	return "%s %s" % [Balance.rarity(w["rarity"])["name"], String(w["type"]).capitalize()]


func weapon_damage(w: Dictionary) -> float:
	return float(Balance.weapon(w["type"])["damage"]) * float(Balance.rarity(w["rarity"])["damage_mult"])


## Rough damage per second, used to sort weapons for "Equip best".
func weapon_power(w: Dictionary) -> float:
	return weapon_damage(w) / float(Balance.weapon(w["type"])["cooldown"])


## Adds a weapon to the collection and puts it in an empty ring slot if there is one.
func add_weapon(w: Dictionary) -> void:
	weapons.append(w)
	var empty := _empty_slot()
	if empty >= 0:
		equipped[empty] = w
	loadout_changed.emit()


func slot_of(w: Dictionary) -> int:
	for i in equipped.size():
		if not equipped[i].is_empty() and equipped[i]["id"] == w["id"]:
			return i
	return -1


func spare_weapons() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for w in weapons:
		if slot_of(w) < 0:
			out.append(w)
	return out


## Puts `w` in ring slot `slot`. If `w` was in another slot, the two swap places;
## otherwise whatever was in `slot` goes back to the Margin.
func equip(w: Dictionary, slot: int) -> void:
	var from := slot_of(w)
	var previous := equipped[slot]
	equipped[slot] = w
	if from >= 0 and from != slot:
		equipped[from] = previous
	loadout_changed.emit()


func unequip(w: Dictionary) -> void:
	var slot := slot_of(w)
	if slot >= 0:
		equipped[slot] = {}
		loadout_changed.emit()


## Fills the ring with the strongest weapons owned.
func equip_best() -> void:
	var sorted := weapons.duplicate()
	sorted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return weapon_power(a) > weapon_power(b))
	for i in equipped.size():
		equipped[i] = sorted[i] if i < sorted.size() else {}
	loadout_changed.emit()


func _empty_slot() -> int:
	for i in equipped.size():
		if equipped[i].is_empty():
			return i
	return -1


# --- Pencil Case: buy, upgrade, boss loot -----------------------------------

## Buys a random weapon from a pack. Returns it, or {} if it can't be afforded.
func buy_pack(index: int) -> Dictionary:
	var pack: Dictionary = Balance.section("shop")["packs"][index]
	if not spend(int(pack["cost"])):
		return {}
	var w := roll_weapon(pack["weights"])
	add_weapon(w)
	return w


## Shavings needed to raise `w` one rarity tier, or -1 if it's already the top tier.
func upgrade_cost(w: Dictionary) -> int:
	var costs: Array = Balance.section("shop")["upgrade_costs"]
	var tier := Balance.rarity_index(w["rarity"])
	return int(costs[tier]) if tier < costs.size() and tier < Balance.rarity_count() - 1 else -1


func upgrade(w: Dictionary) -> bool:
	var cost := upgrade_cost(w)
	if cost < 0 or not spend(cost):
		return false
	w["rarity"] = Balance.rarity_at(Balance.rarity_index(w["rarity"]) + 1)["id"]
	loadout_changed.emit()
	return true


## A boss dropped loot. Any loot still waiting is kept first.
func add_boss_loot(count: int, weights: Array) -> void:
	keep_loot()
	for i in count:
		pending_loot.append(roll_weapon(weights))
	loot_changed.emit()


func reroll_cost(w: Dictionary) -> int:
	var shop := Balance.section("shop")
	return int(round(float(shop["reroll_cost"]) * pow(float(shop["reroll_cost_growth"]), int(w["rerolls"]))))


## Replaces one waiting loot weapon with a new roll from the boss loot table.
func reroll_loot(index: int) -> bool:
	var old := pending_loot[index]
	if not spend(reroll_cost(old)):
		return false
	var fresh := roll_weapon(Balance.section("loot")["boss_weights"])
	fresh["rerolls"] = int(old["rerolls"]) + 1
	pending_loot[index] = fresh
	loot_changed.emit()
	return true


func keep_loot() -> void:
	if pending_loot.is_empty():
		return
	for w in pending_loot:
		w["rerolls"] = 0
		add_weapon(w)
	pending_loot.clear()
	loot_changed.emit()
