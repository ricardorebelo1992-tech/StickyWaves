class_name MarginScreen
extends NotebookScreen
## The Margin: your Doodle Friend, the six ring slots and every spare weapon.
## Tap a weapon to pick it up, then tap a ring slot to put it there.

var _selected: Dictionary = {}


func _init() -> void:
	super("The Margin")
	GameState.loadout_changed.connect(_on_loadout_changed)
	Sketchbook.friends_changed.connect(mark_dirty)
	Sketchbook.ink_changed.connect(func(_i: int) -> void: mark_dirty())


func _on_loadout_changed() -> void:
	if not _selected.is_empty() and not GameState.weapons.has(_selected):
		_selected = {}
	mark_dirty()


func rebuild() -> void:
	_friends()
	add_section("Your ring")
	var hint := "Tap a ring slot to put the %s there." % GameState.weapon_name(_selected) \
		if not _selected.is_empty() else "Tap a weapon to pick it up, then tap a ring slot."
	add_note(hint)
	var ring := add_grid()
	for i in GameState.equipped.size():
		var w := GameState.equipped[i]
		var card := WeaponCard.new(w, "Slot %d" % (i + 1))
		card.button_pressed = _is_selected(w)
		card.pressed.connect(_on_slot_pressed.bind(i))
		ring.add_child(card)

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

	var spares := GameState.spare_weapons()
	add_section("Spare weapons (%d)" % spares.size())
	if spares.is_empty():
		add_note("Nothing here yet. Smudges and bosses drop weapons.")
		return
	spares.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return GameState.weapon_power(a) > GameState.weapon_power(b))
	var grid := add_grid()
	for w in spares:
		var card := WeaponCard.new(w)
		card.button_pressed = _is_selected(w)
		card.pressed.connect(_on_spare_pressed.bind(w))
		grid.add_child(card)


## Doodle Friends: tap one to bring it along (tap again to go alone); level it up with Ink.
func _friends() -> void:
	add_section("Doodle Friend")
	if Sketchbook.friends.is_empty():
		add_note("Friends tag along and help. Your first one shows up when you beat your first boss.")
	var grid := add_grid()
	for id: String in Balance.data.get("friends", {}):
		var card := FriendCard.new(id)
		card.pressed.connect(func() -> void:
			Sketchbook.set_friend("" if Sketchbook.friend == id else id))
		grid.add_child(card)
	var id := Sketchbook.friend
	if id == "":
		return
	var def: Dictionary = Balance.data["friends"][id]
	var level := int(Sketchbook.friends[id])
	add_note("%s, level %d: %s (%d%% strength)" % [def["name"], level, def["desc"], roundi(Sketchbook.friend_power(id) * 100.0)])
	var cost := Sketchbook.friend_level_cost(id)
	var text := "Max level" if cost < 0 else "Level up: %d Ink (you have %d)" % [cost, Sketchbook.ink]
	body.add_child(make_button(text, func() -> void: Sketchbook.level_friend(id), cost >= 0 and cost <= Sketchbook.ink))


func _is_selected(w: Dictionary) -> bool:
	return not w.is_empty() and not _selected.is_empty() and w["id"] == _selected["id"]


func _on_slot_pressed(slot: int) -> void:
	var here := GameState.equipped[slot]
	if not _selected.is_empty() and not _is_selected(here):
		var w := _selected
		_selected = {}
		GameState.equip(w, slot)
		return
	_selected = {} if _is_selected(here) or here.is_empty() else here
	mark_dirty()


func _on_spare_pressed(w: Dictionary) -> void:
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
