extends Node
## The Bookshop's till: what the player owns (bought or earned) and what they wear.
## Looks only: nothing here changes how strong the Doodle is.
##
## CONTRACT (other code relies on these):
##   data           the parsed data/cosmetics.json
##   owns(id)       true if a product, an unlock ("studio_pro") or a cosmetic id is owned
##   studio_pro()   the Doodle Studio's paid tools are open
##   buy(product_id)       starts a purchase; `purchased(product_id)` fires when it goes through
##   grant(id)             gives a cosmetic or unlock for free (earned by playing)
##   earn_for_boss(boss)   grants the outfits whose "boss" is `boss`; returns the ids newly granted
##   equipped           {"outfit": "" or id, "ink": "black" or id}
##   equip(slot, id)    wears an owned cosmetic ("" outfit = none); emits `equipped_changed`
##   outfit(id) / ink(id) / product(id)   the data entries ({} if unknown)
##   test_mode()        true until a real store backend (Google Play Billing) is plugged in:
##                      purchases then go through for free, clearly labelled as a test.
## Saved to user://store.json (not in headless runs).

signal owned_changed
signal equipped_changed
signal purchased(product_id: String)

const PATH := "user://store.json"

var data: Dictionary = {}
var owned: Array = [] ## Product ids, unlock ids and cosmetic ids.
var equipped := {"outfit": "", "ink": "black"}
var enabled := DisplayServer.get_name() != "headless"


func _ready() -> void:
	var f := FileAccess.open("res://data/cosmetics.json", FileAccess.READ)
	if f:
		data = JSON.parse_string(f.get_as_text())
	if enabled:
		_load()


func test_mode() -> bool:
	return true


func owns(id: String) -> bool:
	return id in owned or (id == "black")


func studio_pro() -> bool:
	return owns("studio_pro")


func product(id: String) -> Dictionary:
	return _find("products", id)


func outfit(id: String) -> Dictionary:
	return _find("outfits", id)


func ink(id: String) -> Dictionary:
	return _find("inks", id)


func _find(list: String, id: String) -> Dictionary:
	for e: Dictionary in data.get(list, []):
		if String(e["id"]) == id:
			return e
	return {}


func buy(product_id: String) -> void:
	var p := product(product_id)
	if p.is_empty():
		return
	# Test mode: no money changes hands. The real backend will call _complete on success.
	_complete(product_id)


func _complete(product_id: String) -> void:
	var p := product(product_id)
	if not product_id in owned and String(p.get("kind", "")) != "tip":
		owned.append(product_id)
	for g: String in p.get("grants", []):
		if not g in owned:
			owned.append(g)
	save()
	owned_changed.emit()
	purchased.emit(product_id)


func grant(id: String) -> void:
	if id in owned:
		return
	owned.append(id)
	save()
	owned_changed.emit()


func earn_for_boss(boss: String) -> Array[String]:
	var got: Array[String] = []
	for o: Dictionary in data.get("outfits", []):
		if String(o.get("boss", "")) == boss and not String(o["id"]) in owned:
			grant(String(o["id"]))
			got.append(String(o["id"]))
	return got


func equip(slot: String, id: String) -> void:
	if not slot in equipped:
		return
	if id != "" and not owns(id):
		return
	equipped[slot] = id if id != "" or slot == "outfit" else "black"
	save()
	equipped_changed.emit()


func save() -> void:
	if not enabled:
		return
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"owned": owned, "equipped": equipped}))


func _load() -> void:
	if not FileAccess.file_exists(PATH):
		return
	var f := FileAccess.open(PATH, FileAccess.READ)
	var d: Variant = JSON.parse_string(f.get_as_text()) if f else null
	if d is Dictionary:
		owned = Array(d.get("owned", []))
		var e: Dictionary = d.get("equipped", {})
		equipped["outfit"] = String(e.get("outfit", ""))
		equipped["ink"] = String(e.get("ink", "black"))
