class_name MarginScreen
extends NotebookScreen
## The Margin: your Doodle Friend, the six ring slots and every spare weapon.
## Tap a weapon to pick it up (it glows), then tap a pulsing ring slot to put it there.
## Stickers and gems work the same way: tap one, then tap the weapon it goes on.

var _selected: Dictionary = {}
var _held: Dictionary = {} ## A sticker or gem picked up with no weapon: {"sticker": kind} or {"gem": key}.


func _init() -> void:
	super("The Margin")
	GameState.loadout_changed.connect(_on_loadout_changed)
	Sketchbook.friends_changed.connect(mark_dirty)
	GameState.stickers_changed.connect(mark_dirty)
	Sketchbook.gems_changed.connect(mark_dirty)
	GameState.notes_changed.connect(mark_dirty)
	GameState.page_started.connect(mark_dirty)
	Sketchbook.ink_changed.connect(func(_i: int) -> void: mark_dirty())


func _on_loadout_changed() -> void:
	if not _selected.is_empty() and not GameState.weapons.has(_selected):
		_selected = {}
	mark_dirty()


func rebuild() -> void:
	_friends()
	_notes()
	add_section("Your ring")
	var ring := RingView.new()
	ring.selected = _selected
	for i in 6:
		if not _held.is_empty() and can_take(GameState.equipped[i]):
			ring.takers.append(i)
	ring.slot_pressed.connect(_on_slot_pressed)
	body.add_child(ring)
	if not _selected.is_empty():
		add_note(_selected_caption(_selected), 1.0).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var kit := WeaponKit.new(_selected, not GameState.stickers.is_empty(), _pouch_fits())
		kit.peel.connect(_on_peel)
		kit.unsocket.connect(_on_unsocket)
		body.add_child(kit)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var unequip := make_button("Move to Margin", _on_unequip, GameState.slot_of(_selected) >= 0 if not _selected.is_empty() else false)
	unequip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(unequip)
	var best := make_button("Equip best", _on_equip_best)
	best.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(best)
	body.add_child(row)
	_merge_button()
	_stickers()
	_gems()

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
		card.mergeable = _selected.is_empty() and _held.is_empty() and GameState.can_merge(w)
		card.pressed.connect(_on_spare_pressed.bind(w))
		grid.add_child(card)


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
	if GameState.stickers.is_empty():
		return
	add_section("Stickers")
	var room: bool = _selected.is_empty() or _selected.get("stickers", []).size() < GameState.sticker_slots(_selected)
	var sheet := StickerSheet.new(GameState.stickers, String(_held.get("sticker", "")), room, _selected.is_empty())
	sheet.picked.connect(_on_sticker_tapped)
	body.add_child(sheet)


## The gem pouch (see GemPouch). Nothing shows until the first gem drops.
func _gems() -> void:
	if Sketchbook.gems.is_empty():
		return
	add_section("Gems")
	var pouch := GemPouch.new(Sketchbook.gems, String(_held.get("gem", "")), func(key: String) -> bool:
		return _selected.is_empty() or GameState.socket_block(_selected, key) == "")
	pouch.picked.connect(_on_gem_tapped)
	pouch.merge.connect(_on_merge_gems)
	body.add_child(pouch)


## True if some gem in the pouch would fit the picked-up weapon now.
func _pouch_fits() -> bool:
	for key: String in Sketchbook.gems:
		if GameState.socket_block(_selected, key) == "":
			return true
	return false


## Can weapon `w` take the held sticker or gem?
func can_take(w: Dictionary) -> bool:
	if w.is_empty() or _held.is_empty():
		return false
	if _held.has("sticker"):
		return w.get("stickers", []).size() < GameState.sticker_slots(w)
	return GameState.socket_block(w, String(_held["gem"])) == ""


## Puts the held sticker or gem on `w`. True if it went on (then nothing is held).
func _apply_held(w: Dictionary) -> bool:
	var done := false
	if _held.has("sticker"):
		done = GameState.stick(w, String(_held["sticker"]))
		if done:
			StickerSheet.mark_used()
	elif _held.has("gem"):
		done = GameState.socket(w, String(_held["gem"]))
	if done:
		_held = {}
	mark_dirty()
	return done


## A tap on a sheet sticker: straight onto the picked-up weapon, or peel it up to carry.
func _on_sticker_tapped(kind: String) -> void:
	if not _selected.is_empty():
		if GameState.stick(_selected, kind):
			StickerSheet.mark_used()
		return
	_held = {} if _held.get("sticker", "") == kind else {"sticker": kind}
	Audio.play("page")
	mark_dirty()


## A tap on a pouch gem: into the picked-up weapon, or hold it to tap a weapon next.
func _on_gem_tapped(key: String) -> void:
	if not _selected.is_empty():
		GameState.socket(_selected, key)
		return
	_held = {} if _held.get("gem", "") == key else {"gem": key}
	Audio.play("page")
	mark_dirty()


func _on_unsocket(index: int) -> void:
	GameState.unsocket(_selected, index)
	mark_dirty()


func _on_merge_gems(key: String) -> void:
	GameState.merge_gems(key)
	mark_dirty()


func _on_peel(index: int) -> void:
	GameState.peel(_selected, index)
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
