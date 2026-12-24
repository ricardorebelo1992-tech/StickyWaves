class_name MarginScreen
extends NotebookScreen
## The Margin: your Doodle Friend, the six ring slots and every spare weapon.
## Tap a weapon to pick it up (it glows), then tap a pulsing ring slot to put it there.

var _selected: Dictionary = {}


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
	ring.slot_pressed.connect(_on_slot_pressed)
	body.add_child(ring)
	if not _selected.is_empty():
		add_note(_selected_caption(_selected), 1.0).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var unequip := make_button("Move to Margin", _on_unequip, GameState.slot_of(_selected) >= 0 if not _selected.is_empty() else false)
	unequip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(unequip)
	var best := make_button("Equip best", _on_equip_best)
	best.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(best)
	body.add_child(row)
	# Merging: a weapon eats 2 spares of its rarity (any kind) and goes up one rarity.
	if not _selected.is_empty() and GameState.can_merge(_selected):
		var next: Dictionary = Balance.rarity_at(Balance.rarity_index(_selected["rarity"]) + 1)
		var merge := make_button("Merge with 2 spare %s weapons → %s %s" % [Balance.rarity(_selected["rarity"])["name"],
			next["name"], GameState.weapon_type_name(String(_selected["type"]))], _on_merge)
		merge.add_theme_color_override("font_color", Color(String(next["color"])).darkened(0.35))
		body.add_child(merge)
	elif not _selected.is_empty() and GameState.merge_partners(_selected).size() == 2 and GameState.next_rarity_lock(_selected) != "":
		add_note("Merging these unlocks later: %s." % GameState.next_rarity_lock(_selected), 0.9)
	elif _selected.is_empty() and not GameState.any_mergeable().is_empty():
		add_note("You have spares to merge: pick a weapon up to feed it 2 spares of its rarity.", 0.9)

	_stickers()
	_gems()

	var spares := GameState.spare_weapons()
	add_section("Spare weapons (%d)" % spares.size())
	if spares.is_empty():
		return
	spares.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return GameState.weapon_power(a) > GameState.weapon_power(b))
	var grid := add_grid()
	for w in spares:
		var card := WeaponCard.new(w)
		card.button_pressed = _is_selected(w)
		card.pressed.connect(_on_spare_pressed.bind(w))
		grid.add_child(card)


## Skills and stickers: the picked-up weapon's skill, its sticker slots, and the loose stickers to put on it.
func _stickers() -> void:
	var sheet: Dictionary = GameState.stickers
	if _selected.is_empty():
		if not sheet.is_empty():
			add_section("Stickers")
			add_note(_sheet_text(sheet) + "\nPick a weapon up to stick them on.", 0.8)
		return
	var skill := WeaponRing.skill_def(_selected)
	add_section("Skill: %s" % skill.get("name", "?"))
	var desc := String(skill.get("desc", "")).trim_suffix(".")
	add_note("%s. Charges up as it attacks: fires by itself every %d hits." % [desc, int(skill.get("hits", 0))], 0.8)
	var slots := GameState.sticker_slots(_selected)
	var on: Array = _selected.get("stickers", [])
	add_note("Sticker slots: %d/%d — tap one to peel it off." % [on.size(), slots], 0.7)
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 8)
	for k in on.size():
		var d := GameState.sticker_def(String(on[k]))
		row.add_child(_sticker_button("✕ " + String(d.get("name", on[k])), d, _on_peel.bind(k)))
	if on.is_empty():
		add_note("None yet.", 0.5)
	body.add_child(row)
	if sheet.is_empty():
		add_note("No loose stickers. Elites, Smudges and bosses drop them.", 0.6)
		return
	add_note("Your stickers (tap to stick on):", 0.7)
	var loose := HFlowContainer.new()
	loose.add_theme_constant_override("h_separation", 8)
	loose.add_theme_constant_override("v_separation", 8)
	var room := on.size() < slots
	for kind in sheet:
		var d := GameState.sticker_def(String(kind))
		var b := _sticker_button("%s ×%d" % [d.get("name", kind), int(sheet[kind])], d, _on_stick.bind(String(kind)))
		b.disabled = not room
		b.tooltip_text = String(d.get("desc", ""))
		loose.add_child(b)
	body.add_child(loose)
	if not room:
		add_note("No room: peel one off, or merge this weapon for more slots.", 0.6)


## Gems: the picked-up weapon's sockets, the gem pouch, and merging 3 into 1.
func _gems() -> void:
	var pouch: Dictionary = Sketchbook.gems
	var keys: Array = pouch.keys()
	keys.sort_custom(func(a: String, b: String) -> bool:
		return GameState.gem_tier(a) > GameState.gem_tier(b) if GameState.gem_tier(a) != GameState.gem_tier(b) else a < b)
	var sockets := GameState.gem_sockets(_selected)
	if keys.is_empty() and (sockets == 0 or _selected.get("gems", []).is_empty()):
		return # Nothing to show until the first gem drops.
	add_section("Gems")
	if not _selected.is_empty():
		var on: Array = _selected.get("gems", [])
		if sockets == 0:
			add_note("Only Epic and better weapons have gem sockets.", 0.6)
		else:
			add_note("Sockets: %d/%d (up to %s) — tap a gem to take it out." % [on.size(), sockets,
				Balance.section("gems")["tiers"][GameState.gem_max_tier(_selected) - 1]], 0.7)
			var row := _flow()
			for k in on.size():
				var key := String(on[k])
				var b := _gem_button("✕ " + GameState.gem_name(key), key, _on_unsocket.bind(k))
				b.tooltip_text = GameState.gem_desc(key)
				row.add_child(b)
			if on.is_empty():
				add_note("Empty.", 0.5)
			body.add_child(row)
	if keys.is_empty():
		add_note("Your pouch is empty. Bosses and Elites drop gems from Book 3 on.", 0.6)
		return
	add_note("Your pouch (kept forever)%s:" % (" — tap to socket" if sockets > 0 else ""), 0.7)
	var need := int(Balance.section("gems")["merge"])
	var top := int(Balance.section("gems")["tiers"].size())
	for key: String in keys:
		var row := _flow()
		var b := _gem_button("%s ×%d" % [GameState.gem_name(key), int(pouch[key])], key, _on_socket.bind(key))
		b.disabled = _selected.is_empty() or GameState.socket_block(_selected, key) != ""
		row.add_child(b)
		if int(pouch[key]) >= need and GameState.gem_tier(key) < top:
			var up := "%s:%d" % [GameState.gem_kind(key), GameState.gem_tier(key) + 1]
			row.add_child(_gem_button("Merge %d → %s" % [need, GameState.gem_name(up)], up, _on_merge_gems.bind(key)))
		body.add_child(row)
		add_note("   " + GameState.gem_desc(key), 0.55)


func _flow() -> HFlowContainer:
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 8)
	return row


func _gem_button(text: String, key: String, on_press: Callable) -> Button:
	var b := make_button("◆ " + text, on_press)
	b.add_theme_color_override("font_color", GameState.gem_color(key).darkened(0.25))
	return b


func _on_socket(key: String) -> void:
	GameState.socket(_selected, key)
	mark_dirty()


func _on_unsocket(index: int) -> void:
	GameState.unsocket(_selected, index)
	mark_dirty()


func _on_merge_gems(key: String) -> void:
	GameState.merge_gems(key)
	mark_dirty()

func _sticker_button(text: String, d: Dictionary, on_press: Callable) -> Button:
	var b := make_button(text, on_press)
	b.add_theme_color_override("font_color", Color(String(d.get("color", "#444444"))).darkened(0.35))
	return b


static func _sheet_text(sheet: Dictionary) -> String:
	var parts := PackedStringArray()
	for kind in sheet:
		parts.append("%s ×%d" % [GameState.sticker_def(String(kind)).get("name", kind), int(sheet[kind])])
	return ", ".join(parts)


func _on_stick(kind: String) -> void:
	GameState.stick(_selected, kind)
	mark_dirty()


func _on_peel(index: int) -> void:
	GameState.peel(_selected, index)
	mark_dirty()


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
	if not _selected.is_empty() and not _is_selected(here):
		RingView.mark_used()
		var w := _selected
		_selected = {}
		GameState.equip(w, slot)
		return
	_selected = {} if _is_selected(here) or here.is_empty() else here
	mark_dirty()


func _on_spare_pressed(w: Dictionary) -> void:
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
