class_name MarginScreen
extends NotebookScreen
## The Margin: the six ring slots and every spare weapon.
## Tap a weapon to pick it up, then tap a ring slot to put it there.

var _selected: Dictionary = {}


func _init() -> void:
	super("The Margin")
	GameState.loadout_changed.connect(_on_loadout_changed)


func _on_loadout_changed() -> void:
	if not _selected.is_empty() and not GameState.weapons.has(_selected):
		_selected = {}
	mark_dirty()


func rebuild() -> void:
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

	var spares := GameState.spare_weapons()
	add_section("Spare weapons (%d)" % spares.size())
	if spares.is_empty():
		add_note("Nothing here yet. Beat Smudges and Eraser Spawn, or buy packs in the Pencil Case.")
		return
	spares.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return GameState.weapon_power(a) > GameState.weapon_power(b))
	var grid := add_grid()
	for w in spares:
		var card := WeaponCard.new(w)
		card.button_pressed = _is_selected(w)
		card.pressed.connect(_on_spare_pressed.bind(w))
		grid.add_child(card)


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


func _on_unequip() -> void:
	var w := _selected
	_selected = {}
	GameState.unequip(w)


func _on_equip_best() -> void:
	_selected = {}
	GameState.equip_best()
