class_name MarginScreen
extends NotebookScreen
## The Margin: your Doodle Friend, the six ring slots, the Doodle's gear and every spare weapon.
## Tap a weapon to pick it up (it glows), then tap a pulsing ring slot to put it there.
## Stickers and gems sit right under the ring: press and hold one to carry it onto a weapon
## (KitDrag; the weapons that can take it light up their empty slots), or tap one, then tap the
## weapon. "Auto" (the wand) fills every empty slot on the ring with the best ones.

var _selected: Dictionary = {}
var _held: Dictionary = {} ## A sticker or gem picked up with no weapon: {"sticker": kind} or {"gem": key}.
var _drag: KitDrag
var _ring: RingView
var _kit: WeaponKit
var _sheet: StickerSheet
var _pouch: GemPouch
var _cards: Array[SpareCard] = []


func _init() -> void:
	super("The Margin")
	GameState.loadout_changed.connect(_on_loadout_changed)
	Sketchbook.friends_changed.connect(mark_dirty)
	GameState.stickers_changed.connect(mark_dirty)
	Sketchbook.gems_changed.connect(mark_dirty)
	Gear.changed.connect(mark_dirty)
	GameState.notes_changed.connect(mark_dirty)
	GameState.page_started.connect(mark_dirty)
	Sketchbook.ink_changed.connect(func(_i: int) -> void: mark_dirty())
	_drag = KitDrag.new()
	_drag.name = "KitDrag"
	_drag.screen = self
	add_child(_drag)
	visibility_changed.connect(func() -> void: if not visible: _drag.cancel())


## The scrolling page (KitDrag scrolls it while something is carried near its edges).
func kit_scroll() -> SmoothScroll:
	return body.get_parent().get_parent() as SmoothScroll


func _on_loadout_changed() -> void:
	if not _selected.is_empty() and not GameState.weapons.has(_selected):
		_selected = {}
	mark_dirty()


func rebuild() -> void:
	_cards.clear()
	_kit = null
	_friends()
	_notes()
	add_section("Your ring")
	var ring := RingView.new()
	ring.selected = _selected
	ring.show_merge = _selected.is_empty() and _held.is_empty()
	ring.drag_item = _held
	ring.slot_pressed.connect(_on_slot_pressed)
	body.add_child(ring)
	_ring = ring
	if not _selected.is_empty():
		add_note(_selected_caption(_selected), 1.0).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var kit := WeaponKit.new(_selected, not GameState.stickers.is_empty(), _pouch_fits())
		kit.peel.connect(_on_peel)
		kit.unsocket.connect(_on_unsocket)
		kit.held_down.connect(func(it: Dictionary, _b: Control) -> void: _drag.press(it))
		body.add_child(kit)
		_kit = kit
	# The stickers and gems right under the ring, so they carry straight up onto a weapon.
	_stickers()
	_gems()

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var unequip := _pic_button(_paint_unequip, _on_unequip, "Move to Margin: take the picked-up weapon off the ring",
		GameState.slot_of(_selected) >= 0 if not _selected.is_empty() else false)
	row.add_child(unequip)
	row.add_child(_pic_button(_paint_best, _on_equip_best, "Equip best: put your strongest weapons on the ring"))
	if not GameState.stickers.is_empty() or not Sketchbook.gems.is_empty():
		var auto := _pic_button(func(b: Button, ink: Color) -> void: KitPics.auto_icon(b, b.size * 0.5 + Vector2(-8, -4), ink, 0.6),
			_on_auto, "Auto: put your best stickers and gems on the ring", GameState.auto_kit_ready())
		auto.name = "AutoKit"
		row.add_child(auto)
	body.add_child(row)
	_merge_button()
	_gear()

	var spares := GameState.spare_weapons()
	if spares.is_empty():
		return
	add_section("Spare weapons")
	spares.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return GameState.weapon_power(a) > GameState.weapon_power(b))
	var grid := add_grid()
	for w in spares:
		var card := SpareCard.new(w)
		card.button_pressed = _is_selected(w)
		card.glow = not _held.is_empty() and can_take(w)
		card.drag_item = _held
		card.mergeable = _selected.is_empty() and _held.is_empty() and GameState.can_merge(w)
		card.pressed.connect(_on_spare_pressed.bind(w))
		grid.add_child(card)
		_cards.append(card)


## Merging, pictured: the picked-up weapon and its 2 spare partners slide into one weapon a
## rarity up. Locked (that rarity isn't open yet): the same picture behind a padlock.
func _merge_button() -> void:
	if _selected.is_empty() or GameState.merge_partners(_selected).size() < 2:
		return
	var locked := GameState.next_rarity_lock(_selected)
	if not GameState.can_merge(_selected) and locked == "":
		return # Already the top rarity.
	var next: Dictionary = Balance.rarity_at(Balance.rarity_index(_selected["rarity"]) + 1)
	var tip := "Merge with 2 spare %s weapons → %s %s" % [Balance.rarity(_selected["rarity"])["name"],
		next["name"], GameState.weapon_type_name(String(_selected["type"]))]
	var items: Array[Dictionary] = [_selected]
	items.append_array(GameState.merge_partners(_selected))
	var b := PicButton.new(Vector2(0, 120), _paint_merge.bind(items, next, locked != ""), tip if locked == "" else locked)
	b.name = "MergeWeapons"
	b.disabled = locked != ""
	b.pressed.connect(_on_merge)
	body.add_child(b)


func _paint_merge(b: Button, t: float, items: Array[Dictionary], next: Dictionary, locked: bool) -> void:
	var r := Rect2(Vector2(b.size.x * 0.5 - 220, 4), Vector2(440, b.size.y - 8))
	var next_col := Color(String(next["color"]))
	Pics.paper(b, r, Color(Ink.PLAYER, 0.06), Color(Ink.PLAYER, 0.6 if not locked else 0.3), 71, 2.5)
	var k := 0.3 if locked else fmod(t / 2.4, 1.0)
	MarginPics.merge_anim(b, r.grow_individual(0, 0, -40, 0), k, func(ci: CanvasItem, p: Vector2, f: float, which: int) -> void:
		var w: Dictionary = items[which % 3] # The result (3) is the picked-up weapon, a rarity up.
		var col := next_col if which == 3 else Balance.rarity_color(w["rarity"])
		var sc := f * (2.0 if which == 3 else 1.3)
		ci.draw_set_transform(p + Vector2(-2, 2) * sc, -PI / 4.0, Vector2.ONE * sc)
		WeaponArt.draw(ci, w["type"], col, 0.6 if which == 3 else 0.3, 1.0 if not locked or which < 3 else 0.4, 0.0, 72 + which)
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE), 0.4 if locked else 1.0)
	MarginPics.rarity_pips(b, Vector2(r.end.x - 70, r.end.y - 16), Balance.rarity_index(next["id"]) + 1, next_col, 5.0, 73)
	if locked:
		Pics.padlock(b, Vector2(r.end.x - 30, r.get_center().y - 6), 44.0, 74)


## The loose stickers as a sticker sheet (see StickerSheet). Nothing shows until the first drops.
func _stickers() -> void:
	_sheet = null
	if GameState.stickers.is_empty():
		return
	var room: bool = _selected.is_empty() or _selected.get("stickers", []).size() < GameState.sticker_slots(_selected)
	var sheet := StickerSheet.new(GameState.stickers, String(_held.get("sticker", "")), room, _selected.is_empty())
	sheet.picked.connect(_on_sticker_tapped)
	sheet.held_down.connect(func(kind: String, _b: Control) -> void: _drag.press({"sticker": kind}))
	body.add_child(sheet)
	_sheet = sheet


## The Doodle's gear: four pictured slots, the totals, the picked piece's stats and the spares (see GearRack).
func _gear() -> void:
	add_section("Gear")
	var rack := GearRack.new()
	rack.name = "GearRack"
	rack.poked.connect(mark_dirty)
	body.add_child(rack)


## The gem pouch (see GemPouch). Nothing shows until the first gem drops.
func _gems() -> void:
	_pouch = null
	if Sketchbook.gems.is_empty():
		return
	var pouch := GemPouch.new(Sketchbook.gems, String(_held.get("gem", "")), func(key: String) -> bool:
		return _selected.is_empty() or GameState.socket_block(_selected, key) == "")
	pouch.picked.connect(_on_gem_tapped)
	pouch.merge.connect(_on_merge_gems)
	pouch.held_down.connect(func(key: String, _b: Control) -> void: _drag.press({"gem": key}))
	body.add_child(pouch)
	_pouch = pouch


## True if some gem in the pouch would fit the picked-up weapon now.
func _pouch_fits() -> bool:
	for key: String in Sketchbook.gems:
		if GameState.socket_block(_selected, key) == "":
			return true
	return false


## Can weapon `w` take the held sticker or gem?
func can_take(w: Dictionary) -> bool:
	return KitDrag.fits(w, _held)


## Puts the held sticker or gem on `w`. True if it went on (then nothing is held): a slap and the
## weapon shows the burst.
func _apply_held(w: Dictionary) -> bool:
	var done := false
	var it := _held
	if _held.has("sticker"):
		done = GameState.stick(w, String(_held["sticker"]))
		if done:
			StickerSheet.mark_used()
	elif _held.has("gem"):
		done = GameState.socket(w, String(_held["gem"]))
	if done:
		_held = {}
		KitDrag.flash(w, it)
		Audio.play(KitDrag.drop_sound(it))
	mark_dirty()
	return done


# --- Carrying (KitDrag) --------------------------------------------------------------------

## Something was lifted by press-and-hold: light up the weapons that can take it (no rebuild,
## the finger is still down).
func on_lift(it: Dictionary) -> void:
	_held = {}
	if is_instance_valid(_ring):
		_ring.drag_item = it
		_ring.takers.clear()
	for card in _cards:
		if is_instance_valid(card):
			card.drag_item = it
			card.glow = KitDrag.fits(card.weapon, it)
	if is_instance_valid(_sheet) and it.has("sticker") and not it.has("from"):
		_sheet.lifted = String(it["sticker"])
	if is_instance_valid(_pouch) and it.has("gem") and not it.has("from"):
		_pouch.lifted = String(it["gem"])


## Let go at `p` (canvas pixels): onto a weapon that takes it, onto its twins to merge (gems),
## else it flies back. Carried off a weapon and dropped anywhere else, it goes back to the sheet.
func on_drop(it: Dictionary, p: Vector2) -> void:
	var hit := target_at(p, it)
	var w: Dictionary = hit.get("weapon", {})
	if it.has("from"):
		var from: Dictionary = it["from"]
		var index := int(it["index"])
		if not w.is_empty() and KitDrag.fits(w, it):
			# Moved straight from one weapon to another.
			if it.has("sticker"):
				GameState.peel(from, index)
				_held = {"sticker": it["sticker"]}
			else:
				GameState.unsocket(from, index)
				_held = {"gem": it["gem"]}
			_apply_held(w)
		elif not w.is_empty() and int(w.get("id", -1)) == int(from.get("id", -2)):
			mark_dirty() # Back where it was.
		else:
			_drag.fly(it, p, _home_of(it))
			if it.has("sticker"):
				GameState.peel(from, index)
			else:
				GameState.unsocket(from, index)
			mark_dirty()
		return
	if not w.is_empty():
		if KitDrag.fits(w, it):
			_held = it
			_apply_held(w)
			return
		Audio.play("block")
		_drag.fly(it, p, _home_of(it))
	elif hit.has("merge"):
		GameState.merge_gems(String(hit["merge"]))
	elif hit.has("home"):
		_drag.fly(it, p, _home_of(it))
	else:
		# Let go on nothing in particular: it stays picked up, so a tap on a weapon finishes the job.
		_drag.fly(it, p, _home_of(it))
		_held = it
	mark_dirty()


## What's under `p` (canvas pixels): {"weapon": w}, {"merge": gem key} (a gem dropped on its
## twins, 3 or more), {"home": true} (over the sheet or the box), or {}.
func target_at(p: Vector2, it: Dictionary = {}) -> Dictionary:
	var sc := kit_scroll()
	if sc == null or not sc.get_global_rect().has_point(p):
		return {}
	if is_instance_valid(_kit) and _kit.get_global_rect().has_point(p) and not _selected.is_empty():
		return {"weapon": _selected}
	if is_instance_valid(_ring):
		var local: Vector2 = _ring.get_global_transform().affine_inverse() * p
		var i := _ring.slot_at(local)
		if i >= 0 and not GameState.equipped[i].is_empty():
			return {"weapon": GameState.equipped[i]}
	for card in _cards:
		if is_instance_valid(card) and card.get_global_rect().has_point(p):
			return {"weapon": card.weapon}
	if is_instance_valid(_pouch):
		for key: String in Sketchbook.gems:
			var tile := _pouch.find_child("Gem_" + key.replace(":", "_"), true, false) as Control
			if tile and tile.get_global_rect().grow(6).has_point(p):
				var twin := String(it.get("gem", "")) == key and not it.has("from")
				return {"merge": key} if twin and GemPouch.can_merge(key, int(Sketchbook.gems[key])) else {"home": true}
		if _pouch.get_global_rect().has_point(p):
			return {"home": true}
	if is_instance_valid(_sheet) and _sheet.get_global_rect().has_point(p):
		return {"home": true}
	return {}


## Where a sticker or gem flies back to (canvas pixels): its spot on the sheet or in the box.
func _home_of(it: Dictionary) -> Vector2:
	if it.has("gem") and is_instance_valid(_pouch):
		var tile := _pouch.find_child("Gem_" + String(it["gem"]).replace(":", "_"), true, false) as Control
		return (tile if tile else _pouch as Control).get_global_rect().get_center()
	if it.has("sticker") and is_instance_valid(_sheet):
		var b := _sheet.find_child("Sticker_" + String(it["sticker"]), true, false) as Control
		return (b if b else _sheet as Control).get_global_rect().get_center()
	return kit_scroll().get_global_rect().get_center() + Vector2(0, 300)


## "Auto": the best stickers and gems onto the ring's empty slots, each weapon slapping.
func _on_auto() -> void:
	var before := {}
	for w: Dictionary in GameState.equipped:
		if not w.is_empty():
			before[int(w["id"])] = [w.get("stickers", []).size(), w.get("gems", []).size()]
	if GameState.auto_kit() <= 0:
		return
	for w: Dictionary in GameState.equipped:
		if w.is_empty() or not before.has(int(w["id"])):
			continue
		var was: Array = before[int(w["id"])]
		if w.get("gems", []).size() > int(was[1]):
			KitDrag.flash(w, {"gem": w["gems"][-1]})
		elif w.get("stickers", []).size() > int(was[0]):
			KitDrag.flash(w, {"sticker": w["stickers"][-1]})
	StickerSheet.mark_used()
	_held = {}
	Audio.play("sticker_slap")
	mark_dirty()


## The Coach's first-sticker ghost: from the first sticker on the sheet to an empty sticker pip on
## a ring weapon (canvas pixels), while the Margin shows both. {} when it can't be shown.
func coach_carry() -> Dictionary:
	if not is_visible_in_tree() or not is_instance_valid(_sheet) or _drag.lifted or not _held.is_empty():
		return {}
	var b := _sheet.first_button()
	var sc := kit_scroll()
	if b == null or sc == null:
		return {}
	var clip := sc.get_global_rect().grow(-20)
	var from := b.get_global_rect().get_center()
	if not clip.has_point(from):
		return {}
	var kind := String(b.name).trim_prefix("Sticker_")
	var to := from + Vector2(0, -300)
	if is_instance_valid(_ring):
		for i in GameState.equipped.size():
			var w := GameState.equipped[i]
			if not KitDrag.fits(w, {"sticker": kind}):
				continue
			var slot := _ring.get_global_transform() * _ring.slot_pos(i)
			for spot: Array in KitPics.pip_spots(w, slot, _ring.slot_radius()):
				if spot[0] == "s" and int(spot[1]) >= w.get("stickers", []).size():
					to = spot[2]
					break
			break
	to.y = maxf(to.y, clip.position.y + 30.0)
	return {"from": from, "to": to, "kind": kind}


## A tap on a sheet sticker: a window shows what it does (moving picture, name, line) with an
## Equip button: straight onto the picked-up weapon, or peel it up to tap a weapon next. Tapping the
## sticker that's already peeled up puts it back. (Press and hold still lifts it to drag.)
func _on_sticker_tapped(kind: String) -> void:
	if _held.get("sticker", "") == kind:
		_held = {}
		mark_dirty()
		return
	var d := GameState.sticker_def(kind)
	_explain_item({"sticker": kind}, String(d.get("name", kind)), String(d.get("desc", "")))


## A tap on a pouch gem: the same window, for the gem.
func _on_gem_tapped(key: String) -> void:
	if _held.get("gem", "") == key:
		_held = {}
		mark_dirty()
		return
	_explain_item({"gem": key}, GameState.gem_name(key), GameState.gem_desc(key))


func _explain_item(it: Dictionary, title: String, desc: String) -> void:
	var fits := _selected.is_empty() or KitDrag.fits(_selected, it)
	var opts := {"title": title, "picture": func(ci: CanvasItem, r: Rect2, t: float) -> void:
		KitPics.info_card(ci, it, r, t)}
	opts["action"] = "Equip"
	opts["on_action"] = _equip_item.bind(it)
	if not fits:
		opts["blocked"] = _why_not(it)
	info.open(desc, info.get_local_mouse_position() if info.is_inside_tree() else Vector2.ZERO, opts)


## Why the picked weapon can't take `it` (shown under the greyed Equip button).
func _why_not(it: Dictionary) -> String:
	if it.has("gem"):
		var why := GameState.socket_block(_selected, String(it["gem"]))
		return why if why != "" else "This weapon can't take it."
	return "No free sticker slot on this weapon."


## Equip from the window: onto the picked-up weapon now, or held so the next weapon tapped gets it.
func _equip_item(it: Dictionary) -> void:
	_held = it
	if not _selected.is_empty():
		if not _apply_held(_selected):
			_held = {}
		return
	Audio.play("page")
	mark_dirty()


func _on_unsocket(index: int) -> void:
	var key := String(_selected.get("gems", [])[index]) if index < _selected.get("gems", []).size() else ""
	var from := _kit_slot_center("GemSocket%d" % index)
	if GameState.unsocket(_selected, index) and key != "":
		_drag.fly({"gem": key}, from, _home_of({"gem": key}))
	mark_dirty()


## A slot on the picked-up weapon's kit, in canvas pixels (for the sticker flying back).
func _kit_slot_center(slot_name: String) -> Vector2:
	var b := _kit.find_child(slot_name, true, false) as Control if is_instance_valid(_kit) else null
	return b.get_global_rect().get_center() if b else kit_scroll().get_global_rect().get_center()


func _on_merge_gems(key: String) -> void:
	GameState.merge_gems(key)
	mark_dirty()


func _on_peel(index: int) -> void:
	var kind := String(_selected.get("stickers", [])[index]) if index < _selected.get("stickers", []).size() else ""
	var from := _kit_slot_center("StickerSlot%d" % index)
	if GameState.peel(_selected, index) and kind != "":
		_drag.fly({"sticker": kind}, from, _home_of({"sticker": kind}) if is_instance_valid(_sheet) else from + Vector2(0, 260))
	mark_dirty()


func _flow() -> HFlowContainer:
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 8)
	return row


## Margin Notes picked this Edition (run perks) as little sticky notes, like the fight's
## notes panel. None yet: one blank note with a question mark.
func _notes() -> void:
	add_section("Margin Notes")
	var row := _flow()
	body.add_child(row)
	if GameState.notes.is_empty():
		var blank := Control.new()
		blank.custom_minimum_size = Vector2(174, 136)
		blank.draw.connect(_draw_blank_note.bind(blank))
		row.add_child(blank)
		return
	var seen: Array[String] = []
	for id in GameState.notes:
		if not String(id) in seen:
			seen.append(String(id))
			row.add_child(NoteCard.new(String(id), seen.size() - 1))


## A dashed, empty sticky note with a "?": no Margin Notes picked yet.
static func _draw_blank_note(c: Control) -> void:
	var r := Rect2(Vector2(8, 8), c.size - Vector2(16, 16))
	var corners := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	for k in 4:
		var a: Vector2 = corners[k]
		var b: Vector2 = corners[(k + 1) % 4]
		for d in 8:
			Ink.line(c, PackedVector2Array([a.lerp(b, d / 8.0), a.lerp(b, (d + 0.5) / 8.0)]), Ink.PENCIL, 3.0)
	Ink.text(c, c.size * 0.5 + Vector2(0, 26), "?", 72, Ink.PENCIL)


## Doodle Friends: tap one to bring it along (tap again to go alone). The one along shows its
## level as pips, with an Ink-drop button to level it up.
func _friends() -> void:
	add_section("Doodle Friend")
	var grid := add_grid()
	for id: String in Balance.data.get("friends", {}):
		var card := FriendCard.new(id)
		card.pressed.connect(func() -> void:
			Sketchbook.set_friend("" if Sketchbook.friend == id else id))
		grid.add_child(card)
	if Sketchbook.friend != "":
		body.add_child(FriendLevel.new(Sketchbook.friend))


## The picked-up weapon in a few words: "Epic Bow · 42 dmg".
static func _selected_caption(w: Dictionary) -> String:
	return "%s · %d dmg" % [GameState.weapon_name(w), roundi(GameState.weapon_damage(w))]


func _is_selected(w: Dictionary) -> bool:
	return not w.is_empty() and not _selected.is_empty() and w["id"] == _selected["id"]


func _on_slot_pressed(slot: int) -> void:
	var here := GameState.equipped[slot]
	if not _held.is_empty():
		if not here.is_empty():
			_apply_held(here)
		return
	# A ring weapon picked and another ring weapon tapped: pick that one instead (so you can kit out
	# one weapon after another). Only a spare, or a tap on an empty slot, moves a weapon.
	if not _selected.is_empty() and not here.is_empty() and not _is_selected(here) and GameState.slot_of(_selected) >= 0:
		Audio.play("page")
		_selected = here
		mark_dirty()
		return
	if not _selected.is_empty() and not _is_selected(here):
		RingView.mark_used()
		var w := _selected
		_selected = {}
		GameState.equip(w, slot)
		return
	_selected = {} if _is_selected(here) or here.is_empty() else here
	mark_dirty()


func _on_spare_pressed(w: Dictionary) -> void:
	if not _held.is_empty():
		_apply_held(w)
		return
	Audio.play("page")
	_selected = {} if _is_selected(w) else w
	mark_dirty()


func _on_merge() -> void:
	GameState.merge(_selected)


func _on_unequip() -> void:
	var w := _selected
	_selected = {}
	GameState.unequip(w)


func _on_equip_best() -> void:
	_selected = {}
	GameState.equip_best()


## A normal notebook button with a picture instead of words (the words go in the tooltip).
func _pic_button(painter: Callable, on_press: Callable, tip: String, enabled := true) -> Button:
	var b := make_button("", on_press, enabled)
	b.tooltip_text = tip
	b.custom_minimum_size.y = 72
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.draw.connect(func() -> void: painter.call(b, Color(Ink.DARK_INK, 0.35 if b.disabled else 1.0)))
	return b


## "Move to Margin": a weapon hops off a little ring onto the notebook's red margin line.
func _paint_unequip(b: Button, ink: Color) -> void:
	var c := b.size * 0.5
	var s := Ink.boil_seed(301)
	var ring := c + Vector2(34, 0)
	Ink.circle(b, ring, 20.0, ink, 3.0, s, 1.0)
	var margin_x := c.x - 52.0
	Ink.stroke(b, PackedVector2Array([Vector2(margin_x, c.y - 26), Vector2(margin_x, c.y + 26)]), Color(Ink.HIT, ink.a), 3.0, s + 1, 0.4)
	var from := ring + Vector2(-24, -4)
	var to := Vector2(margin_x + 12, c.y - 4)
	Ink.stroke(b, PackedVector2Array([from, (from + to) * 0.5 + Vector2(0, -14), to]), ink, 3.0, s + 2, 0.5)
	Ink.stroke(b, PackedVector2Array([to + Vector2(8, -8), to, to + Vector2(9, 5)]), ink, 3.0, s + 3, 0.4)
	b.draw_set_transform(ring + Vector2(0, -20), -PI / 4.0, Vector2.ONE * 0.42)
	WeaponArt.draw(b, "sword", ink, 0.0, 0.0, 0.0, s + 4, ink)
	b.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## "Equip best": a full ring with a crown on top and a green up arrow.
func _paint_best(b: Button, ink: Color) -> void:
	var c := b.size * 0.5 + Vector2(-10, 6)
	var s := Ink.boil_seed(311)
	Ink.circle(b, c, 20.0, ink, 3.0, s, 1.0)
	for k in 6:
		Ink.disc(b, c + Vector2.from_angle(-PI / 2.0 + TAU * k / 6.0) * 20.0, 5.0, Color(Pics.GOLD, ink.a))
	Pics.crown(b, c + Vector2(0, -30), 18.0, s + 2)
	var up := Color(Pics.GREEN, ink.a)
	var a := c + Vector2(42, 0)
	Ink.stroke(b, PackedVector2Array([a + Vector2(0, 14), a + Vector2(0, -12)]), up, 4.0, s + 3, 0.4)
	Ink.stroke(b, PackedVector2Array([a + Vector2(-9, -3), a + Vector2(0, -13), a + Vector2(9, -3)]), up, 4.0, s + 4, 0.4)
