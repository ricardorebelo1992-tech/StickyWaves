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
##   restore_purchases()   asks the real store again for what was bought (no-op in test mode)
##   earned(ids)        signal: cosmetics just given for free by playing
## "black" ink (the Pencil) is always owned. Unknown ids are refused by equip.
## Saved to user://store.json (not in headless runs). A corrupt file loads as a fresh till.

signal owned_changed
signal equipped_changed
signal purchased(product_id: String)
signal earned(ids: Array)

const PATH := "user://store.json"
const DEFAULT_INK := "black"

var data: Dictionary = {}
var owned: Array = [] ## Product ids, unlock ids and cosmetic ids.
var equipped := {"outfit": "", "ink": DEFAULT_INK}
var enabled := DisplayServer.get_name() != "headless"


func _ready() -> void:
	var f := FileAccess.open("res://data/cosmetics.json", FileAccess.READ)
	if f:
		var d: Variant = JSON.parse_string(f.get_as_text())
		if d is Dictionary:
			data = d
	if enabled:
		_load()


func test_mode() -> bool:
	return true


func owns(id: String) -> bool:
	return id == DEFAULT_INK or id in owned


func studio_pro() -> bool:
	return owns("studio_pro")


func product(id: String) -> Dictionary:
	return _find("products", id)


func outfit(id: String) -> Dictionary:
	return _find("outfits", id)


func ink(id: String) -> Dictionary:
	return _find("inks", id)


func _find(list: String, id: String) -> Dictionary:
	var entries: Variant = data.get(list, [])
	if not entries is Array:
		return {}
	for e: Variant in entries:
		if e is Dictionary and String(e.get("id", "")) == id:
			return e
	return {}


func buy(product_id: String) -> void:
	var p := product(product_id)
	if p.is_empty():
		return
	# Test mode: no money changes hands. The real backend will call _complete on success.
	_complete(product_id)


## Asks the store backend again for everything this account bought (a new phone, a
## reinstall). Test mode has no backend, so there is nothing to ask.
func restore_purchases() -> void:
	if test_mode():
		return
	# The real backend will call _complete for each purchase it reports.


func _complete(product_id: String) -> void:
	var p := product(product_id)
	if p.is_empty():
		return
	if not product_id in owned and String(p.get("kind", "")) != "tip":
		owned.append(product_id)
	for g: String in p.get("grants", []):
		if not g in owned:
			owned.append(g)
	save()
	owned_changed.emit()
	purchased.emit(product_id)


func grant(id: String) -> void:
	if id == "" or id in owned:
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
	if not got.is_empty():
		earned.emit(got)
	return got


func equip(slot: String, id: String) -> void:
	if not slot in equipped:
		return
	if slot == "ink" and id == "":
		id = DEFAULT_INK
	if id != "":
		var entry := outfit(id) if slot == "outfit" else ink(id)
		if entry.is_empty() or not owns(id):
			return
	if equipped[slot] == id:
		return
	equipped[slot] = id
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
	if not d is Dictionary:
		return
	var o: Variant = d.get("owned", [])
	if o is Array:
		for id: Variant in o:
			if id is String and id != "" and not id in owned:
				owned.append(id)
	var e: Variant = d.get("equipped", {})
	if e is Dictionary:
		var oid: Variant = e.get("outfit", "")
		var iid: Variant = e.get("ink", DEFAULT_INK)
		if oid is String and (oid == "" or (not outfit(oid).is_empty() and owns(oid))):
			equipped["outfit"] = oid
		if iid is String and not ink(iid).is_empty() and owns(iid):
			equipped["ink"] = iid


## Back to a fresh till (nothing owned, nothing worn). Tests only: does not touch the file.
func reset_for_tests() -> void:
	owned.clear()
	equipped = {"outfit": "", "ink": DEFAULT_INK}
