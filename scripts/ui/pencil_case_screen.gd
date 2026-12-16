class_name PencilCaseScreen
extends NotebookScreen
## The Pencil Case: spend shavings on weapon packs, rarity upgrades and boss loot rerolls.

## [Button, cost] pairs, re-enabled as shavings change without rebuilding the page.
var _priced: Array = []
var _last_result := ""


func _init() -> void:
	super("The Pencil Case")
	GameState.loadout_changed.connect(mark_dirty)
	GameState.loot_changed.connect(mark_dirty)
	GameState.shavings_changed.connect(_update_prices)


func rebuild() -> void:
	_priced.clear()
	add_note("You have %d shavings." % GameState.shavings, 1.0).name = "Wallet"

	if not GameState.pending_loot.is_empty():
		add_section("Boss loot")
		add_note("Reroll any drop you don't like, then keep them all.")
		var grid := add_grid()
		for i in GameState.pending_loot.size():
			var w := GameState.pending_loot[i]
			var col := VBoxContainer.new()
			var card := WeaponCard.new(w)
			card.toggle_mode = false
			col.add_child(card)
			var cost := GameState.reroll_cost(w)
			col.add_child(_priced_button("Reroll (%d)" % cost, cost, GameState.reroll_loot.bind(i)))
			grid.add_child(col)
		body.add_child(make_button("Keep all", GameState.keep_loot))

	add_section("Weapon packs")
	add_note("A random weapon. Pricier packs roll better rarities.")
	var locks: Array[String] = []
	for t in range(1, Balance.rarity_count()):
		var why := GameState.rarity_lock_reason(t)
		if why != "":
			locks.append(why)
	if not locks.is_empty():
		add_note("Locked for now: " + ", ".join(locks) + ".", 0.75)
	var packs: Array = Balance.section("shop")["packs"]
	for i in packs.size():
		var pack: Dictionary = packs[i]
		var cost := int(pack["cost"])
		var b := _priced_button("%s  (%d)" % [pack["name"], cost], cost, _buy.bind(i))
		b.tooltip_text = _odds(pack["weights"])
		body.add_child(b)
		add_note(_odds(pack["weights"]), 0.55)
	if _last_result != "":
		add_note(_last_result, 1.0)

	add_section("Upgrades")
	add_note("Push a weapon up one rarity: more damage and a brighter glow.")
	var owned := GameState.weapons.duplicate()
	owned.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return GameState.weapon_power(a) > GameState.weapon_power(b))
	for w: Dictionary in owned:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var icon := WeaponIcon.new()
		icon.custom_minimum_size = Vector2(80, 60)
		icon.weapon = w
		row.add_child(icon)
		var label := Label.new()
		label.text = GameState.weapon_name(w) + ("  (in ring)" if GameState.slot_of(w) >= 0 else "")
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.add_theme_font_size_override("font_size", 24)
		row.add_child(label)
		var cost := GameState.upgrade_cost(w)
		if cost < 0:
			var maxed := Label.new()
			var lock := GameState.next_rarity_lock(w)
			maxed.text = "Max" if lock == "" else lock
			maxed.add_theme_font_size_override("font_size", 18)
			row.add_child(maxed)
		else:
			var next_name: String = Balance.rarity_at(Balance.rarity_index(w["rarity"]) + 1)["name"]
			row.add_child(_priced_button("%s (%d)" % [next_name, cost], cost, GameState.upgrade.bind(w)))
		body.add_child(row)
	_update_prices()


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


func _buy(index: int) -> void:
	var w := GameState.buy_pack(index)
	if not w.is_empty():
		_last_result = "You got a %s! It's in your %s." % [GameState.weapon_name(w),
			"ring" if GameState.slot_of(w) >= 0 else "Margin"]
		mark_dirty()


## A pack's odds on this page: locked rarities show as "?" and don't count.
func _odds(raw: Array) -> String:
	var weights := GameState.gated_weights(raw)
	var total := 0.0
	for x in weights:
		total += float(x)
	var parts: Array[String] = []
	for i in weights.size():
		if float(weights[i]) > 0.0:
			parts.append("%s %d%%" % [Balance.rarity_at(i)["name"], roundi(100.0 * float(weights[i]) / total)])
		elif float(raw[i]) > 0.0:
			parts.append("%s ?" % Balance.rarity_at(i)["name"])
	return ", ".join(parts)
