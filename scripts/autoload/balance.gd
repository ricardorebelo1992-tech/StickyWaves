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
	return Color(String(rarity(rarity_id)["color"]))
