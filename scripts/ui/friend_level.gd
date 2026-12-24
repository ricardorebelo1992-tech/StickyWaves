class_name FriendLevel
extends HBoxContainer
## The friend who's along, in pictures: its level as a row of inked pips (one per level, empty
## ones still to come), and a level-up button that shows only an Ink drop and the price.

var friend_id := ""
var _seed := 0


func _init(id: String) -> void:
	friend_id = id
	_seed = randi() % 10000
	add_theme_constant_override("separation", 16)
	var pips := Control.new()
	pips.custom_minimum_size = Vector2(0, 64)
	pips.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pips.draw.connect(_draw_pips.bind(pips))
	add_child(pips)
	var cost := Sketchbook.friend_level_cost(id)
	if cost < 0:
		return # Max level: every pip is full, nothing to buy.
	var up := Button.new()
	up.name = "LevelUp"
	up.focus_mode = Control.FOCUS_NONE
	up.custom_minimum_size = Vector2(190, 64)
	up.disabled = cost > Sketchbook.ink
	up.tooltip_text = "Level up"
	up.pressed.connect(func() -> void: Sketchbook.level_friend(friend_id))
	up.draw.connect(_draw_price.bind(up, cost))
	add_child(up)


## Highest level a friend can reach.
static func max_level() -> int:
	return Balance.section("friend_levels")["costs"].size() + 1


func _draw_pips(ci: Control) -> void:
	var level := int(Sketchbook.friends.get(friend_id, 1))
	var n := max_level()
	var step := minf(44.0, (ci.size.x - 20.0) / maxf(1.0, n))
	var r := minf(15.0, step * 0.38)
	for i in n:
		var p := Vector2(r + 6.0 + i * step, ci.size.y * 0.5)
		var s := _seed + i * 3
		if i < level:
			Ink.disc(ci, p, r, Color(Ink.PLAYER, 0.9))
			Ink.circle(ci, p, r, Ink.PLAYER, 2.5, s, 0.8)
		else:
			Ink.circle(ci, p, r, Ink.PENCIL, 2.5, s, 0.8)


func _draw_price(b: Button, cost: int) -> void:
	var a := 0.4 if b.disabled else 1.0
	var c := Vector2(42, b.size.y * 0.5)
	# An up arrow on the drop says "more"; the number says how much Ink.
	ink_drop(b, c, 20.0, _seed, a)
	Ink.stroke(b, PackedVector2Array([c + Vector2(-6, 6), c + Vector2(0, -2), c + Vector2(6, 6)]), Color(Color.WHITE, a), 3.0, _seed + 1, 0.3)
	Ink.text(b, Vector2(c.x + 30 + Ink.FONT.get_string_size(str(cost), HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x * 0.5, c.y + 12), str(cost), 34, Color(Ink.PLAYER, a))


## An Ink drop (the Sketchbook currency) about `s` px tall, centred on `c`.
static func ink_drop(ci: CanvasItem, c: Vector2, s: float, seed_v: int, alpha := 1.0) -> void:
	var col := Color("2a3a8c")
	var r := s * 0.55
	var body := c + Vector2(0, s * 0.18)
	Ink.disc(ci, body, r, Color(col, alpha))
	Ink.fill(ci, PackedVector2Array([c + Vector2(0, -s * 0.95), body + Vector2(r * 0.92, -r * 0.4), body + Vector2(-r * 0.92, -r * 0.4)]), Color(col, alpha))
	var edge := PackedVector2Array([c + Vector2(0, -s * 0.95), body + Vector2(r * 0.95, -r * 0.3)])
	for k in 9:
		edge.append(body + Vector2.from_angle(-0.3 + (PI + 0.6) * k / 8.0) * r)
	edge.append(c + Vector2(0, -s * 0.95))
	Ink.stroke(ci, edge, Color(Ink.PLAYER, alpha), 2.0, seed_v, 0.6)
	Ink.disc(ci, body + Vector2(-r * 0.4, -r * 0.3), r * 0.18, Color(1, 1, 1, 0.6 * alpha))
