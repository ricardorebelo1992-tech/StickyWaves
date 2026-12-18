class_name WeaponCard
extends Button
## A tappable card showing a weapon's doodle, name and damage.

var weapon: Dictionary = {}
var _icon: WeaponIcon
var _name: Label
var _stats: Label
var _kind: Label ## "Mythic · Fire": rarity and element, in the rarity colour.


func _init(w: Dictionary = {}, caption := "") -> void:
	weapon = w
	toggle_mode = true
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(176, 270) # Room for name, rarity, stats, range, traits and a perk.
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
	_stats = _label(17)
	box.add_child(_stats)
	_refresh(caption)


func _label(font_size: int) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", font_size)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _refresh(caption: String) -> void:
	_icon.weapon = weapon
	if weapon.is_empty():
		_name.text = caption if caption != "" else "Empty"
		_kind.text = ""
		_stats.text = ""
		return
	var rarity_col := Balance.rarity_color(weapon["rarity"]).darkened(0.35)
	_name.text = GameState.weapon_type_name(String(weapon["type"]))
	_name.add_theme_color_override("font_color", rarity_col)
	_kind.text = String(Balance.rarity(weapon["rarity"])["name"])
	_kind.add_theme_color_override("font_color", rarity_col)
	var drops := int(GameState.perk(weapon).get("drops", Balance.weapon(weapon["type"]).get("drops", 1)))
	_stats.text = ("%d×" % drops if drops > 1 else "") + "%d dmg · %.2fs" % [roundi(GameState.weapon_damage(weapon)), GameState.weapon_cooldown(weapon)]
	if GameState.weapon_family(weapon) != "blade":
		_stats.text += "\n%d range" % roundi(GameState.weapon_range(weapon))
	var element := GameState.weapon_element(weapon)
	if element != "":
		_kind.text += " · " + String(Balance.element(element).get("name", element))
	var traits: Array = weapon.get("traits", [])
	if not traits.is_empty():
		# Two traits per line so a Mythic's three still fit.
		var parts := GameState.traits_text(weapon).split(" · ")
		for k in range(0, parts.size(), 2):
			_stats.text += "\n" + " · ".join(parts.slice(k, k + 2))
	var perk := GameState.perk(weapon)
	if perk.has("perk"):
		_stats.text += "\n★ " + String(perk["perk"]).get_slice(":", 0) # e.g. "★ Piercing"
	var on: Array = weapon.get("stickers", [])
	var slots := GameState.sticker_slots(weapon)
	if slots > 0:
		var marks := ""
		for k in slots:
			marks += "●" if k < on.size() else "○"
		_stats.text += "\nStickers " + marks
	var sockets := GameState.gem_sockets(weapon)
	if sockets > 0:
		var gems: Array = weapon.get("gems", [])
		var marks := ""
		for k in sockets:
			marks += "◆" if k < gems.size() else "◇"
		_kind.text += "  " + marks # Gem sockets next to the rarity: ◆ full, ◇ empty.
