class_name WeaponCard
extends Button
## A tappable card showing a weapon's doodle, name and damage.

var weapon: Dictionary = {}
var _icon: WeaponIcon
var _name: Label
var _stats: Label


func _init(w: Dictionary = {}, caption := "") -> void:
	weapon = w
	toggle_mode = true
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(176, 196) # Room for name, stats, range and a Legendary perk.
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 0)
	add_child(box)
	_icon = WeaponIcon.new()
	_icon.custom_minimum_size = Vector2(0, 64)
	_icon.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(_icon)
	_name = _label(24)
	box.add_child(_name)
	_stats = _label(20)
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
		_stats.text = ""
		return
	_name.text = GameState.weapon_name(weapon)
	_name.add_theme_color_override("font_color", Balance.rarity_color(weapon["rarity"]).darkened(0.35))
	var drops := int(GameState.perk(weapon).get("drops", Balance.weapon(weapon["type"]).get("drops", 1)))
	_stats.text = ("%d×" % drops if drops > 1 else "") + "%d dmg · %.2fs" % [roundi(GameState.weapon_damage(weapon)), GameState.weapon_cooldown(weapon)]
	if weapon["type"] != "sword":
		_stats.text += "\n%d range" % roundi(GameState.weapon_range(weapon))
	var perk := GameState.perk(weapon)
	if perk.has("perk"):
		_stats.text += "\n★ " + String(perk["perk"]).get_slice(":", 0) # e.g. "★ Piercing"
