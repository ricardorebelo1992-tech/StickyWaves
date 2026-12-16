class_name WeaponArt
extends RefCounted
## Draws weapons as ink doodles with a highlighter glow in their rarity color.
## Shared by the weapon ring and the weapon cards in the menus.


## Draws one weapon in the canvas item's current transform, pointing along +x.
## `charge` (0..1) shows the bow being drawn and the staff orb growing;
## `anim` (0..1) is the burst right after an attack.
static func draw(ci: CanvasItem, type_id: String, glow_color: Color, strength: float,
		charge: float, anim: float, s: int) -> void:
	var ink := Ink.PLAYER
	var shapes: Array[PackedVector2Array] = []
	var widths: Array[float] = []
	match type_id:
		"sword":
			shapes = [
				PackedVector2Array([Vector2(-6, 0), Vector2(26, 0)]),
				PackedVector2Array([Vector2(-6, -8), Vector2(-6, 8)]),
				PackedVector2Array([Vector2(-6, 0), Vector2(-15, 0)]),
			]
			widths = [2.8, 2.6, 3.4]
		"bow":
			var arc := PackedVector2Array()
			for j in 11:
				var a := lerpf(-1.25, 1.25, j / 10.0)
				arc.append(Vector2(-10, 0) + Vector2(cos(a), sin(a)) * 19.0)
			var pull := -4.0 - 10.0 * charge * (1.0 - anim)
			shapes = [arc, PackedVector2Array([arc[0], Vector2(pull, 0), arc[arc.size() - 1]])]
			widths = [2.8, 1.3]
			if charge > 0.6 and anim < 0.3:
				shapes.append(PackedVector2Array([Vector2(pull, 0), Vector2(pull + 26, 0)]))
				shapes.append(PackedVector2Array([Vector2(pull + 21, -4), Vector2(pull + 26, 0), Vector2(pull + 21, 4)]))
				widths.append_array([1.8, 1.8])
		"staff":
			shapes = [PackedVector2Array([Vector2(-20, 0), Vector2(12, 0)])]
			widths = [3.0]
	for pts in shapes:
		Ink.glow(ci, pts, glow_color, 3.0, strength)
	if type_id == "staff":
		var orb_r := 5.0 + 2.5 * charge + 3.0 * anim
		Ink.glow_dot(ci, Vector2(18, 0), orb_r, glow_color, strength + anim * 0.5)
		Ink.circle(ci, Vector2(18, 0), orb_r, ink, 2.2, s + 3, 0.8)
	for k in shapes.size():
		Ink.stroke(ci, shapes[k], ink, widths[k], s + k * 5, 0.8)
