class_name PencilCaseScreen
extends NotebookScreen
## The Pencil Case: shavings buy weapons at the Sharpener (top: tap it, a random weapon pops
## out), and a weapon goes up a rarity only by eating two spare copies of itself (same type and
## rarity: Merge).
## Told in pictures: the shavings you have as a shaving and a number, the `Sharpener` with its
## price and odds, then each weapon as a `PencilCaseRow`.

var _rows: Array[PencilCaseRow] = []
## The weapon that just went up and how ("merge"), so its rebuilt row can show it.
var _fx_id := -1
var _fx_kind := ""
## The Sharpener lives across rebuilds (a buy rebuilds the page mid-animation).
var sharpener: Sharpener
## The weapon flying out of the Sharpener: its row stays empty until it lands.
var _incoming_id := -1


func _init() -> void:
	super("The Pencil Case")
	GameState.loadout_changed.connect(mark_dirty)
	GameState.loot_changed.connect(mark_dirty)
	GameState.shavings_changed.connect(_update_prices)


## Keeps the Sharpener (and its animation) through the rebuild.
func _rebuild_now() -> void:
	if _dirty and is_instance_valid(sharpener) and sharpener.get_parent() == body:
		body.remove_child(sharpener)
	super()


func rebuild() -> void:
	_rows.clear()
	var wallet := Wallet.new()
	wallet.name = "Wallet"
	body.add_child(wallet)
	if not is_instance_valid(sharpener):
		sharpener = Sharpener.new()
		sharpener.name = "Sharpener"
		sharpener.fly_target = _row_spot
		sharpener.landed.connect(_landed)
		sharpener.bought.connect(func(w: Dictionary) -> void: _incoming_id = int(w.get("id", -1)))
	if sharpener.get_parent() == null:
		body.add_child(sharpener)
	sharpener.refresh()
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
		row.merge_pressed.connect(_merge)
		body.add_child(row)
		_rows.append(row)
		if int(w.get("id", -2)) == _fx_id:
			row.play.call_deferred(_fx_kind)
		if int(w.get("id", -2)) == _incoming_id:
			row.hide_icon()


## Where the Sharpener's weapon flies: the middle of its row's doodle, in the Sharpener's
## coordinates (null until the row is built).
func _row_spot(w: Dictionary) -> Variant:
	for row in _rows:
		if is_instance_valid(row) and int(row.weapon.get("id", -2)) == int(w.get("id", -1)) and row.is_inside_tree():
			var at := row.get_global_transform() * (PencilCaseRow.ICON * 0.5 + Vector2(0, 6))
			return sharpener.get_global_transform().affine_inverse() * at
	return null


func _landed(w: Dictionary) -> void:
	_incoming_id = -1
	for row in _rows:
		if is_instance_valid(row) and int(row.weapon.get("id", -2)) == int(w.get("id", -1)):
			row.play("new")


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
