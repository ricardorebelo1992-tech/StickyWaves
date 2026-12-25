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
##   equipped           {"head": "" or id, "body": "" or id, "legs": "" or id, "ink": "black" or id,
##                       "ring": "dashes" or id, "trail": "" (none) or id, "paper": "" (plain) or id}
##   equip(slot, id)    wears an owned cosmetic in `slot` ("" = nothing there); emits `equipped_changed`.
##                      Slot "outfit" puts clothing `id` in its own slot (an "outfit" of "" takes
##                      every piece off), so the old single-outfit callers keep working.
##   toggle_wear(id)    taps a piece of clothing: puts it on, or takes it off if it's already worn
##   wear_set(set_id)   puts on every owned piece of a set
##   worn()             the clothes worn now, head first (only the slots that have something)
##   slot_of(id)        "head", "body" or "legs" for a piece of clothing ("" if it isn't one)
##   inks()             every ink, the found colours of Volume 2 too
##   outfit(id) / ink(id) / ring(id) / trail(id) / product(id) / outfit_set(id)
##                      the data entries ({} if unknown)
##   ring_style() / trail_style()   the ring style and weapon trail worn now ("" = no trail)
##   papers()           every favourite paper: each Book's own ("paper_<theme>", earned by beating
##                      that Book), then the extra ones in cosmetics.json "papers" (earned by an achievement)
##   paper(id) / paper_theme(id)   a paper entry, and the theme it draws with ({} = the plain page)
##   paper_style()      the favourite paper chosen now ("" = plain), drawn behind the notebook screens
##   set_owned(set_id)  every piece of the set is owned
##   showcase(day)      the daily showcase: 10 entries {"kind": "set" or "piece", "id": ...},
##                      deterministic for `day` (days since 1970, local date; -1 = today)
##   today() / hours_left()   today's showcase day, and whole hours until the next one
##   test_mode()        true until a real store backend (Google Play Billing) is plugged in:
##                      purchases then go through for free, clearly labelled as a test.
##   restore_purchases()   asks the real store again for what was bought (no-op in test mode)
##   earned(ids)        signal: cosmetics just given for free by playing
## "black" ink (the Pencil) and the plain "dashes" ring are always owned; a ring or trail with an
## "achievement" is owned once Sketchbook has that achievement. Unknown ids are refused by equip.
## Saved to user://store.json (not in headless runs). A corrupt file loads as a fresh till.

signal owned_changed
signal equipped_changed
signal purchased(product_id: String)
## A "Restore purchases" check ended: how many bought things it found again (-1 = no store to ask: test build).
signal restore_finished(found: int)
signal earned(ids: Array)

const PATH := "user://store.json"
const DEFAULT_INK := "black"
const DEFAULT_RING := "dashes"
const SLOTS := ["head", "body", "legs"]
const SHOWCASE_SETS := 3
const SHOWCASE_PIECES := 7

var data: Dictionary = {}
var owned: Array = [] ## Product ids, unlock ids and cosmetic ids.
var equipped := _fresh_equipped()
var enabled := DisplayServer.get_name() != "headless"
var path := PATH ## Where the till is saved (tests point it at a temp folder).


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
	return id == DEFAULT_INK or id == DEFAULT_RING or id in owned or _earned_by_achievement(id) or _earned_paper(id) \
		or FoundColours.owns_ink(id)


## Rings and trails earned by playing: owned once their achievement is.
func _earned_by_achievement(id: String) -> bool:
	for list: String in ["rings", "trails"]:
		var e := _find(list, id)
		if not e.is_empty():
			var ach := String(e.get("achievement", ""))
			return ach != "" and ach in Sketchbook.achieved
	return false

## Favourite papers are earned only: a Book's paper once that Book is beaten, the extra ones
## with their achievement.
func _earned_paper(id: String) -> bool:
	var e := paper(id)
	if e.is_empty():
		return false
	if e.has("from_line"):
		return Sketchbook.best_line_ever >= int(e["from_line"]) + GameState.PAGES_PER_BOOK
	var ach := String(e.get("achievement", ""))
	return ach != "" and ach in Sketchbook.achieved


func papers() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var seen := {}
	for w: Dictionary in Balance.data.get("worlds", []):
		var theme_id := String(w.get("theme", "notebook"))
		if seen.has(theme_id):
			continue
		seen[theme_id] = true
		out.append({"id": "paper_" + theme_id, "name": String(w.get("name", theme_id)), "source": "book",
			"theme_id": theme_id, "from_line": int(w.get("from_line", 1))})
	for e: Variant in data.get("papers", []):
		if e is Dictionary:
			out.append(e)
	return out


func paper(id: String) -> Dictionary:
	if id == "":
		return {}
	for e in papers():
		if String(e.get("id", "")) == id:
			return e
	return {}


func paper_theme(id: String) -> Dictionary:
	var e := paper(id)
	if e.has("theme_id"):
		return BookTheme.get_theme(String(e["theme_id"]))
	var t: Variant = e.get("theme", {})
	return t if t is Dictionary else {}


func paper_style() -> String:
	return String(equipped.get("paper", ""))


func studio_pro() -> bool:
	return owns("studio_pro")


func product(id: String) -> Dictionary:
	return _find("products", id)


func outfit(id: String) -> Dictionary:
	return _find("outfits", id)


func ink(id: String) -> Dictionary:
	var e := _find("inks", id)
	return e if not e.is_empty() else FoundColours.ink_entry(id)


## Every ink: cosmetics.json's, then Volume 2's found colours ("found_<colour>", earned only by
## beating that colour's boss, never sold; see FoundColours).
func inks() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e: Variant in data.get("inks", []):
		if e is Dictionary:
			out.append(e)
	out.append_array(FoundColours.inks())
	return out


func ring(id: String) -> Dictionary:
	return _find("rings", id)


func trail(id: String) -> Dictionary:
	return _find("trails", id)


func ring_style() -> String:
	return String(equipped.get("ring", DEFAULT_RING))


func trail_style() -> String:
	return String(equipped.get("trail", ""))


func outfit_set(id: String) -> Dictionary:
	return _find("sets", id)


func slot_of(id: String) -> String:
	var o := outfit(id)
	if o.is_empty():
		return ""
	var slot := String(o.get("slot", "head"))
	return slot if slot in SLOTS else "head"


func set_owned(set_id: String) -> bool:
	var st := outfit_set(set_id)
	if st.is_empty():
		return false
	for slot: String in SLOTS:
		if not owns(String(st.get(slot, ""))):
			return false
	return true


func worn() -> Array[String]:
	var out: Array[String] = []
	for slot: String in SLOTS:
		var id := String(equipped.get(slot, ""))
		if id != "":
			out.append(id)
	return out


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
		restore_finished.emit.call_deferred(-1)
		return
	# The real backend will call _complete for each purchase it reports, then restore_finished(count).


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
	if slot == "outfit":
		if id == "":
			_set_slots({"head": "", "body": "", "legs": ""})
		elif owns(id) and slot_of(id) != "":
			_set_slots({slot_of(id): id})
		return
	if not slot in equipped:
		return
	if slot == "ink" and id == "":
		id = DEFAULT_INK
	if slot == "ring" and id == "":
		id = DEFAULT_RING
	if id != "":
		if not owns(id):
			return
		if not _fits(slot, id):
			return
	_set_slots({slot: id})


## True if cosmetic `id` can go in `slot` (an ink in "ink", a ring style in "ring"...).
func _fits(slot: String, id: String) -> bool:
	match slot:
		"ink": return not ink(id).is_empty()
		"ring": return not ring(id).is_empty()
		"trail": return not trail(id).is_empty()
		"paper": return not paper(id).is_empty()
	return slot_of(id) == slot


func toggle_wear(id: String) -> void:
	var slot := slot_of(id)
	if slot == "":
		return
	equip(slot, "" if equipped.get(slot, "") == id else id)


func wear_set(set_id: String) -> void:
	var st := outfit_set(set_id)
	var change := {}
	for slot: String in SLOTS:
		var id := String(st.get(slot, ""))
		if owns(id) and slot_of(id) == slot:
			change[slot] = id
	_set_slots(change)


func _set_slots(change: Dictionary) -> void:
	var any := false
	for slot: String in change:
		if equipped.get(slot, "") != change[slot]:
			equipped[slot] = change[slot]
			any = true
	if any:
		save()
		equipped_changed.emit()


# --- The daily showcase ------------------------------------------------------------

## Days since 1970 by the player's local calendar.
func today() -> int:
	var d := Time.get_datetime_dict_from_system()
	return floori(Time.get_unix_time_from_datetime_dict({"year": d["year"], "month": d["month"], "day": d["day"]}) / 86400.0)


## Whole hours (rounded up) until the showcase changes at local midnight.
func hours_left() -> int:
	var d := Time.get_datetime_dict_from_system()
	var mins := 24 * 60 - (int(d["hour"]) * 60 + int(d["minute"]))
	return clampi(ceili(mins / 60.0), 1, 24)


## Every piece of clothing sold on its own, in a fixed shuffled order (the showcase walks it).
func shop_pieces() -> Array[String]:
	var out: Array[String] = []
	for o: Dictionary in data.get("outfits", []):
		if String(o.get("source", "")) == "shop" and not product(String(o.get("product", ""))).is_empty():
			out.append(String(o["id"]))
	return _shuffled(out, 7)


func shop_sets() -> Array[String]:
	var out: Array[String] = []
	for st: Dictionary in data.get("sets", []):
		if not product(String(st.get("product", ""))).is_empty():
			out.append(String(st["id"]))
	return _shuffled(out, 3)


## Today's showcase (or day `day`'s): a few sets and single pieces, the same for everyone on
## that date. Each day moves on along a fixed order, so every item comes back within a few days.
func showcase(day := -1) -> Array[Dictionary]:
	if day < 0:
		day = today()
	var out: Array[Dictionary] = []
	var sets := shop_sets()
	for i in mini(SHOWCASE_SETS, sets.size()):
		out.append({"kind": "set", "id": sets[(day * SHOWCASE_SETS + i) % sets.size()]})
	var pieces := shop_pieces()
	for i in mini(SHOWCASE_PIECES, pieces.size()):
		out.append({"kind": "piece", "id": pieces[(day * SHOWCASE_PIECES + i) % pieces.size()]})
	return out


static func _shuffled(list: Array[String], seed_value: int) -> Array[String]:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var out := list.duplicate()
	for i in range(out.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: String = out[i]
		out[i] = out[j]
		out[j] = tmp
	return out


func save() -> void:
	if not enabled:
		return
	SaveFile.write_json(path, {"owned": owned, "equipped": equipped})


func _load() -> void:
	apply_save(SaveFile.read_json(path))


## Takes in a saved till ({"owned": [...], "equipped": {...}}), old single-outfit saves too.
func apply_save(d: Dictionary) -> void:
	var o: Variant = d.get("owned", [])
	if o is Array:
		for id: Variant in o:
			if id is String and id != "" and not id in owned:
				owned.append(id)
	var e: Variant = d.get("equipped", {})
	if e is Dictionary:
		# Old saves had one "outfit" slot: it goes into its own slot now.
		var old: Variant = e.get("outfit", "")
		if old is String and owns(String(old)) and slot_of(String(old)) != "":
			equipped[slot_of(String(old))] = old
		for slot: String in SLOTS:
			var oid: Variant = e.get(slot, null)
			if oid is String and (oid == "" or (owns(String(oid)) and slot_of(String(oid)) == slot)):
				equipped[slot] = oid
		var iid: Variant = e.get("ink", DEFAULT_INK)
		if iid is String and not ink(String(iid)).is_empty() and owns(String(iid)):
			equipped["ink"] = iid
		for slot: String in ["ring", "trail", "paper"]:
			var cid: Variant = e.get(slot, null)
			if cid is String and (cid == "" and slot != "ring" or owns(String(cid)) and _fits(slot, String(cid))):
				equipped[slot] = cid


## Back to a fresh till (nothing owned, nothing worn). Tests only: does not touch the file.
func reset_for_tests() -> void:
	owned.clear()
	equipped = _fresh_equipped()


static func _fresh_equipped() -> Dictionary:
	return {"head": "", "body": "", "legs": "", "ink": DEFAULT_INK, "ring": DEFAULT_RING, "trail": "", "paper": ""}
