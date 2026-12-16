class_name PencilCaseScreen
extends NotebookScreen
## The Pencil Case: raise your weapons a rarity, either by spending shavings (Upgrade) or
## by feeding a weapon two spare weapons of the same rarity (Merge). New weapons only come
## from Smudges and bosses.

## [Button, cost] pairs, re-enabled as shavings change without rebuilding the page.
var _priced: Array = []


func _init() -> void:
	super("The Pencil Case")
	GameState.loadout_changed.connect(mark_dirty)
	GameState.loot_changed.connect(mark_dirty)
	GameState.shavings_changed.connect(_update_prices)


func rebuild() -> void:
	_priced.clear()
	add_note("You have %d shavings." % GameState.shavings, 1.0).name = "Wallet"
	add_note("Raise a weapon one rarity: pay shavings, or merge it with 2 spare weapons of the same rarity (any kind; it keeps its own).")
	var locks: Array[String] = []
	for t in range(1, Balance.rarity_count()):
		var why := GameState.rarity_lock_reason(t)
		if why != "":
			locks.append(why)
	if not locks.is_empty():
		add_note("Locked for now: " + ", ".join(locks) + ".", 0.75)

	_weapon_rows("In your ring", GameState.equipped.filter(func(w: Dictionary) -> bool: return not w.is_empty()))
	var spares := GameState.spare_weapons()
	if not spares.is_empty():
		_weapon_rows("In the Margin", spares)
	_update_prices()


func _weapon_rows(title: String, list: Array) -> void:
	add_section(title)
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return GameState.weapon_power(a) > GameState.weapon_power(b))
	for w: Dictionary in list:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var icon := WeaponIcon.new()
		icon.custom_minimum_size = Vector2(72, 56)
		icon.weapon = w
		row.add_child(icon)
		var label := Label.new()
		label.text = GameState.weapon_name(w)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.add_theme_font_size_override("font_size", 22)
		label.add_theme_color_override("font_color", Balance.rarity_color(w["rarity"]).darkened(0.4))
		row.add_child(label)
		var tier := Balance.rarity_index(w["rarity"])
		var lock := GameState.next_rarity_lock(w)
		if tier >= Balance.rarity_count() - 1:
			row.add_child(_small_label("Top rarity"))
		elif lock != "":
			row.add_child(_small_label(lock))
		else:
			var next_name: String = Balance.rarity_at(tier + 1)["name"]
			var cost := GameState.upgrade_cost(w)
			if cost >= 0:
				var up := _priced_button("%d →\n%s" % [cost, next_name], cost, GameState.upgrade.bind(w))
				up.add_theme_font_size_override("font_size", 18)
				row.add_child(up)
			var merge := make_button("Merge →\n%s" % next_name, _merge.bind(w), GameState.can_merge(w))
			merge.add_theme_font_size_override("font_size", 18)
			if not GameState.can_merge(w):
				merge.tooltip_text = "Needs 2 spare %s weapons" % Balance.rarity(w["rarity"])["name"]
			row.add_child(merge)
		body.add_child(row)


func _small_label(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.custom_minimum_size = Vector2(150, 0)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", 17)
	l.modulate.a = 0.7
	return l


func _merge(w: Dictionary) -> void:
	GameState.merge(w)


func _priced_button(text: String, cost: int, on_press: Callable) -> Button:
	var b := make_button(text, on_press)
	_priced.append([b, cost])
	return b


func _update_prices(_total := 0) -> void:
	for pair: Array in _priced:
		var b: Button = pair[0]
		if is_instance_valid(b):
			b.disabled = GameState.shavings < int(pair[1])
	var wallet := body.get_node_or_null("Wallet") as Label
	if wallet:
		wallet.text = "You have %d shavings." % GameState.shavings
