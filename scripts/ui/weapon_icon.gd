class_name WeaponIcon
extends Control
## A weapon drawn as a doodle with its rarity glow, for menus. Empty shows a dashed slot.

var weapon: Dictionary = {}:
	set(value):
		weapon = value
		queue_redraw()
var _seed := 0
var _boil := -1 ## The boil step the icon was last drawn at.


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_seed = randi() % 100000
	if custom_minimum_size == Vector2.ZERO:
		custom_minimum_size = Vector2(90, 70)


## The lines only boil: redraw when the boil steps, and only while the icon is on screen.
func _process(_delta: float) -> void:
	var b := OnScreen.boil_step()
	if b != _boil and OnScreen.seen(self):
		_boil = b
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
