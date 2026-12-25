class_name PencilCaseScreen
extends NotebookScreen
## The Pencil Case: raise your weapons a rarity, either by spending shavings (Upgrade) or
## by feeding a weapon two spare weapons of the same rarity (Merge). New weapons only come
## from Smudges and bosses. Told in pictures: each weapon is a `PencilCaseRow`, and the
## shavings you have sit at the top as a shaving and a number.

var _rows: Array[PencilCaseRow] = []
## The weapon that just went up and how ("upgrade"/"merge"), so its rebuilt row can show it.
var _fx_id := -1
var _fx_kind := ""


func _init() -> void:
	super("The Pencil Case")
	GameState.loadout_changed.connect(mark_dirty)
	GameState.loot_changed.connect(mark_dirty)
	GameState.shavings_changed.connect(_update_prices)


func rebuild() -> void:
	_rows.clear()
	var wallet := Wallet.new()
	wallet.name = "Wallet"
	body.add_child(wallet)
	_weapon_rows("Ring", GameState.equipped.filter(func(w: Dictionary) -> bool: return not w.is_empty()))
	var spares := GameState.spare_weapons()
	if not spares.is_empty():
		_weapon_rows("Margin", spares)
	_fx_id = -1
	_fx_kind = ""
	_update_prices()


## All the weapon rows on the page (for tests).
func rows() -> Array[PencilCaseRow]:
	return _rows


func _weapon_rows(title: String, list: Array) -> void:
	add_section(title)
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return GameState.weapon_power(a) > GameState.weapon_power(b))
	for w: Dictionary in list:
		var row := PencilCaseRow.new(w)
		row.upgrade_pressed.connect(_upgrade)
		row.merge_pressed.connect(_merge)
		body.add_child(row)
		_rows.append(row)
		if int(w.get("id", -2)) == _fx_id:
			row.play.call_deferred(_fx_kind)


func _upgrade(w: Dictionary) -> void:
	_raise(w, "upgrade", GameState.upgrade)


func _merge(w: Dictionary) -> void:
	_raise(w, "merge", GameState.merge)


## Raises `w` with `how` and remembers it, so the rebuilt page animates that row.
func _raise(w: Dictionary, kind: String, how: Callable) -> void:
	_fx_id = int(w.get("id", -1))
	_fx_kind = kind
	if not how.call(w):
		_fx_id = -1
		_fx_kind = ""
	else:
		Coach.mark("coach_raise") # The first-time finger on these buttons is done.


func _update_prices(_total := 0) -> void:
	for row in _rows:
		if is_instance_valid(row):
			row.refresh_prices()
	var wallet := body.get_node_or_null("Wallet") as Wallet
	if wallet:
		wallet.set_amount(GameState.shavings)


## The shavings you have: a shaving and the number, which jiggles when it changes.
class Wallet extends Control:
	var amount := -1
	var _kick := 0.0

	func _init() -> void:
		custom_minimum_size = Vector2(0, 56)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_amount(GameState.shavings)

	func set_amount(v: int) -> void:
		if amount >= 0 and v != amount:
			_kick = 1.0
		amount = v
		queue_redraw()

	func _process(delta: float) -> void:
		if _kick > 0.0:
			_kick = maxf(0.0, _kick - delta * 3.0)
			queue_redraw()

	func _draw() -> void:
		var wobble := sin(_kick * 18.0) * _kick * 0.12
		var s := 1.0 + _kick * 0.15
		draw_set_transform(Vector2(30, 28), wobble, Vector2(s, s))
		Pics.shaving(self, Vector2.ZERO, 40.0, -PI * 0.5, 7, Ink.DARK_INK)
		draw_string(Ink.FONT, Vector2(30, 14), Pics.group(amount), HORIZONTAL_ALIGNMENT_LEFT, -1, 40, Ink.PLAYER)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
