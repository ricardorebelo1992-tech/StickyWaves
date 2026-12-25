class_name WeaponCard
extends Button
## A tappable card showing a weapon's doodle, name and rarity, and its stats as StatChips
## (pencil = damage, bolt = speed, ring = range, trait chips in green, a star and the perk's
## name, a dot per sticker slot). The same stats in words live in the tooltip (`words()`).

const CHIP_H := 26.0

var weapon: Dictionary = {}
var _icon: WeaponIcon
var _name: Label
var _kind: Label ## "Mythic · Fire": rarity and element, in the rarity colour.
var _stats: Control ## The chip rows.


func _init(w: Dictionary = {}, caption := "") -> void:
	weapon = w
	toggle_mode = true
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(176, 270) # Room for name, rarity, chips, a perk and sticker dots.
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 0)
	add_child(box)
	_icon = WeaponIcon.new()
	_icon.custom_minimum_size = Vector2(0, 54)
	_icon.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(_icon)
	_name = _label(21)
	box.add_child(_name)
	_kind = _label(17)
	box.add_child(_kind)
	_stats = Control.new()
	_stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stats.draw.connect(_draw_stats)
	box.add_child(_stats)
	_refresh(caption)


func _label(font_size: int) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", font_size)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return l


func _refresh(caption: String) -> void:
	_icon.weapon = weapon
	if weapon.is_empty():
		_name.text = caption if caption != "" else "Empty"
		_kind.text = ""
		_stats.custom_minimum_size = Vector2.ZERO
		tooltip_text = ""
		return
	var rarity_col := Balance.rarity_color(weapon["rarity"]).darkened(0.35)
	_name.text = GameState.weapon_type_name(String(weapon["type"]))
	_name.add_theme_color_override("font_color", rarity_col)
	_kind.text = String(Balance.rarity(weapon["rarity"])["name"])
	_kind.add_theme_color_override("font_color", rarity_col)
	var element := GameState.weapon_element(weapon)
	if element != "":
		_kind.text += " · " + String(Balance.element(element).get("name", element))
	var sockets := GameState.gem_sockets(weapon)
	if sockets > 0:
		var gems: Array = weapon.get("gems", [])
		var marks := ""
		for k in sockets:
			marks += "◆" if k < gems.size() else "◇"
		_kind.text += "  " + marks # Gem sockets next to the rarity: ◆ full, ◇ empty.
	_stats.custom_minimum_size = Vector2(0, _stats_height(custom_minimum_size.x - 16.0))
	tooltip_text = words()


## The stat chips: damage, speed, range (not for blades), then the traits.
func chips() -> Array:
	if weapon.is_empty():
		return []
	var drops := int(GameState.perk(weapon).get("drops", Balance.weapon(weapon["type"]).get("drops", 1)))
	var out: Array = [
		StatChips.chip("damage", ("%d×" % drops if drops > 1 else "") + str(roundi(GameState.weapon_damage(weapon))), 0),
		StatChips.chip("attack_speed", "%.2fs" % GameState.weapon_cooldown(weapon), 0),
	]
	if GameState.weapon_family(weapon) != "blade":
		out.append(StatChips.chip("ring", str(roundi(GameState.weapon_range(weapon))), 0))
	return out + StatChips.for_traits(weapon)


## The perk's short name ("Piercing"), or "".
func perk_name() -> String:
	var perk := GameState.perk(weapon)
	return String(perk["perk"]).get_slice(":", 0) if perk.has("perk") else ""


## The chips packed into rows that fit `width`.
func chip_rows(width: float) -> Array:
	var rows: Array = []
	var row: Array = []
	for c: Dictionary in chips():
		if not row.is_empty() and StatChips.row_width(row + [c], CHIP_H) > width:
			rows.append(row)
			row = []
		row.append(c)
	if not row.is_empty():
		rows.append(row)
	return rows


func _stats_height(width: float) -> float:
	if weapon.is_empty():
		return 0.0
	var h := chip_rows(width).size() * CHIP_H * 1.25
	if perk_name() != "":
		h += CHIP_H * 1.1
	if GameState.sticker_slots(weapon) > 0:
		h += CHIP_H * 0.9
	return h + 4.0


## The card's stats in words (for the tooltip, and the Margin's spare cards).
func words() -> String:
	if weapon.is_empty():
		return _name.text
	var drops := int(GameState.perk(weapon).get("drops", Balance.weapon(weapon["type"]).get("drops", 1)))
	var lines := PackedStringArray([_name.text, _kind.text])
	lines.append(("%d×" % drops if drops > 1 else "") + "%d dmg · %.2fs" % [roundi(GameState.weapon_damage(weapon)), GameState.weapon_cooldown(weapon)])
	if GameState.weapon_family(weapon) != "blade":
		lines.append("%d range" % roundi(GameState.weapon_range(weapon)))
	var traits := GameState.traits_text(weapon)
	if traits != "":
		lines.append(traits)
	if perk_name() != "":
		lines.append("★ " + perk_name())
	var slots := GameState.sticker_slots(weapon)
	if slots > 0:
		lines.append("Stickers %d / %d" % [mini(weapon.get("stickers", []).size(), slots), slots])
	return "\n".join(lines)


func _draw_stats() -> void:
	if weapon.is_empty():
		return
	var ink := Ink.PLAYER
	var w := _stats.size.x
	var y := CHIP_H * 0.6
	var s := int(weapon.get("id", 0)) * 13 + 5
	for row: Array in chip_rows(w):
		StatChips.draw_row(_stats, row, Vector2(w * 0.5, y), CHIP_H, 0.0, 1.0, 1.0, ink, s, true)
		y += CHIP_H * 1.25
		s += 17
	var perk := perk_name()
	if perk != "":
		var fs := roundi(CHIP_H * 0.72)
		var tw := Ink.FONT.get_string_size(perk, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var x0 := (w - tw - CHIP_H) * 0.5
		BookshelfScreen.draw_star(_stats, Vector2(x0 + CHIP_H * 0.4, y), CHIP_H * 0.45, true, ink)
		_stats.draw_string(Ink.FONT, Vector2(x0 + CHIP_H, y + fs * 0.36), perk, HORIZONTAL_ALIGNMENT_LEFT, w - x0 - CHIP_H, fs, ink)
		y += CHIP_H * 1.1
	var slots := GameState.sticker_slots(weapon)
	if slots > 0:
		var on: Array = weapon.get("stickers", [])
		for k in slots:
			var p := Vector2(w * 0.5 + (k - (slots - 1) * 0.5) * CHIP_H * 0.9, y)
			if k < on.size():
				MarginPics.sticker(_stats, String(on[k]), p, CHIP_H * 0.32, s + k)
			else:
				Ink.circle(_stats, p, CHIP_H * 0.28, Color(ink, 0.5), 1.6, s + k, 0.4)
