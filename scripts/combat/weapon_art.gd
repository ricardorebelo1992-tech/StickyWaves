class_name WeaponArt
extends RefCounted
## Draws weapons as ink doodles with a highlighter glow in their rarity color.
## Shared by the weapon ring and the weapon cards in the menus.


## Draws one weapon in the canvas item's current transform, pointing along +x.
## `charge` (0..1) shows the bow being drawn and the staff orb growing;
## `anim` (0..1) is the burst right after an attack.
## `ink_override` recolors the ink lines (a Scribble's red sword); leave it clear for
## the Doodle's own ink.
static func draw(ci: CanvasItem, type_id: String, glow_color: Color, strength: float,
		charge: float, anim: float, s: int, ink_override := Color(0, 0, 0, 0)) -> void:
	var ink := Ink.PLAYER if ink_override.a == 0.0 else ink_override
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
		# The staff head is a ring; while it charges an ink ball gathers in its middle,
		# fed by little streaks spiralling in. It leaves as the shot (anim = just fired).
		var head := Vector2(19, 0)
		var ring_r := 9.0
		Ink.glow_dot(ci, head, ring_r + 2.0, glow_color, strength * (0.35 + 0.65 * charge) + anim * 0.6)
		Ink.circle(ci, head, ring_r, ink, 2.2, s + 3, 0.8)
		var ready := charge * (1.0 - anim)
		if ready > 0.05:
			var t := Time.get_ticks_msec() / 1000.0
			for k in 3:
				var a0 := t * 5.0 + TAU * k / 3.0
				var r0 := ring_r * (1.0 - 0.6 * ready)
				var streak := PackedVector2Array([head + Vector2.from_angle(a0) * r0,
					head + Vector2.from_angle(a0 + 0.9) * r0 * 0.55])
				ci.draw_polyline(streak, Color(ink, 0.55 * ready), 1.4, true)
			var ball_r := 1.5 + 5.0 * ready
			ci.draw_circle(head, ball_r, Color(glow_color.lerp(ink, 0.55), 0.95))
			Ink.circle(ci, head, ball_r, ink, 1.4, s + 9, 0.5)
	for k in shapes.size():
		Ink.stroke(ci, shapes[k], ink, widths[k], s + k * 5, 0.8)
