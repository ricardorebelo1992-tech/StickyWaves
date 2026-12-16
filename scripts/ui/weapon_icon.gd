class_name WeaponIcon
extends Control
## A weapon drawn as a doodle with its rarity glow, for menus. Empty shows a dashed slot.

var weapon: Dictionary = {}:
	set(value):
		weapon = value
		queue_redraw()
var _seed := 0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_seed = randi() % 100000
	if custom_minimum_size == Vector2.ZERO:
		custom_minimum_size = Vector2(90, 70)


func _process(_delta: float) -> void:
	if is_visible_in_tree() and Engine.get_frames_drawn() % 8 == 0:
		queue_redraw()


func _draw() -> void:
	var c := size * 0.5
	if weapon.is_empty():
		Ink.circle(self, c, minf(size.x, size.y) * 0.25, Ink.PENCIL, 2.0, Ink.boil_seed(_seed), 1.2)
		return
	var rarity := Balance.rarity(weapon["rarity"])
	var scale_f := minf(size.x, size.y) / 38.0
	draw_set_transform(c + Vector2(-2, 2) * scale_f, -PI / 4.0, Vector2.ONE * scale_f)
	WeaponArt.draw(self, weapon["type"], Color(String(rarity["color"])), float(rarity["glow"]) + 0.2, 1.0, 0.0,
		Ink.boil_seed(_seed))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
