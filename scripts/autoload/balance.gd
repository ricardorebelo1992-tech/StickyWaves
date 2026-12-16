extends Node
## Read-only access to res://data/balance.json, where every tuning number lives.

var data: Dictionary = {}


func _init() -> void:
	var json := load("res://data/balance.json") as JSON
	assert(json != null, "Could not load res://data/balance.json")
	data = json.data


func section(name: String) -> Dictionary:
	return data[name]


func weapon(type_id: String) -> Dictionary:
	return data["weapons"][type_id]


func enemy(type_id: String) -> Dictionary:
	return data["enemies"][type_id]


func rarity(rarity_id: String) -> Dictionary:
	for r: Dictionary in data["rarities"]:
		if r["id"] == rarity_id:
			return r
	return data["rarities"][0]


func rarity_color(rarity_id: String) -> Color:
	if rarity_id == "mythic":
		# Mythic shimmers through every colour, like rainbow gel-pen ink.
		return Color.from_hsv(fmod(Time.get_ticks_msec() / 6000.0, 1.0), 0.55, 1.0)
	return Color(String(rarity(rarity_id)["color"]))


## How a weapon attacks: "blade", "bow", "staff" or "pen". Every weapon of a family shares
## the attack code; the weapons themselves are data in balance.json.
func weapon_family(type_id: String) -> String:
	return String(weapon(type_id).get("family", type_id))


## Element settings ({} for none): fire, frost, spark, ink, glitter, graphite.
func element(id: String) -> Dictionary:
	return data.get("elements", {}).get(id, {})


func rarity_count() -> int:
	return (data["rarities"] as Array).size()


func rarity_index(rarity_id: String) -> int:
	var list: Array = data["rarities"]
	for i in list.size():
		if list[i]["id"] == rarity_id:
			return i
	return 0


func rarity_at(index: int) -> Dictionary:
	var list: Array = data["rarities"]
	return list[clampi(index, 0, list.size() - 1)]
