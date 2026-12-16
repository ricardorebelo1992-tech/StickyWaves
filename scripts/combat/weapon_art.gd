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
	if Balance.data["weapons"].has(type_id):
		# Weapons of a family share a drawing; elemental ones are drawn in their crayon colour.
		var def := Balance.weapon(type_id)
		if ink_override.a == 0.0 and def.has("ink"):
			ink = Color(String(def["ink"]))
		type_id = String(def.get("art", type_id))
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
		"quill":
			# A feather pen: shaft, a split nib at the tip and a feather along the back.
			var vane := PackedVector2Array([Vector2(-20, 0), Vector2(-14, -7), Vector2(-2, -8), Vector2(6, -3), Vector2(8, 0)])
			var vane2 := PackedVector2Array([Vector2(-20, 0), Vector2(-12, 5), Vector2(-2, 5), Vector2(6, 2)])
			shapes = [
				PackedVector2Array([Vector2(-22, 0), Vector2(14, 0)]),
				vane, vane2,
				PackedVector2Array([Vector2(14, -3), Vector2(22, 0), Vector2(14, 3), Vector2(14, -3)]),
			]
			widths = [2.4, 2.0, 2.0, 2.2]
		"ruler":
			# A long wooden ruler with tick marks.
			shapes = [
				PackedVector2Array([Vector2(-14, -4), Vector2(30, -4), Vector2(30, 4), Vector2(-14, 4), Vector2(-14, -4)]),
				PackedVector2Array([Vector2(-14, 0), Vector2(-22, 0)]),
			]
			widths = [2.2, 3.2]
			for k in 6:
				var x := -10.0 + k * 7.0
				shapes.append(PackedVector2Array([Vector2(x, -4), Vector2(x, -1.0 if k % 2 else 0.5)]))
				widths.append(1.2)
		"cutter":
			# A paper-cutter arm: a heavy blade with a round handle at the hinge.
			shapes = [
				PackedVector2Array([Vector2(-10, 0), Vector2(26, -3), Vector2(28, 1), Vector2(-10, 4)]),
				PackedVector2Array([Vector2(-10, 0), Vector2(-20, -2)]),
			]
			widths = [2.6, 3.6]
		"slingshot":
			# A Y-shaped slingshot with a stretched rubber band.
			var pull := -2.0 - 8.0 * charge * (1.0 - anim)
			shapes = [
				PackedVector2Array([Vector2(-18, 0), Vector2(-2, 0), Vector2(8, -9)]),
				PackedVector2Array([Vector2(-2, 0), Vector2(8, 9)]),
				PackedVector2Array([Vector2(8, -9), Vector2(pull, 0), Vector2(8, 9)]),
			]
			widths = [2.8, 2.8, 1.2]
		"crayon":
			# A fat crayon: wrapper stripes and a blunt cone tip.
			shapes = [
				PackedVector2Array([Vector2(-20, -4), Vector2(10, -4), Vector2(18, 0), Vector2(10, 4), Vector2(-20, 4), Vector2(-20, -4)]),
				PackedVector2Array([Vector2(-12, -4), Vector2(-12, 4)]),
				PackedVector2Array([Vector2(2, -4), Vector2(2, 4)]),
			]
			widths = [2.4, 1.4, 1.4]
		"plane":
			# A folded paper plane, nose along +x.
			shapes = [
				PackedVector2Array([Vector2(16, 0), Vector2(-12, -11), Vector2(-6, 0), Vector2(-12, 11), Vector2(16, 0)]),
				PackedVector2Array([Vector2(16, 0), Vector2(-6, 0)]),
			]
			widths = [2.0, 1.4]
		"protractor":
			# A half-moon protractor with its little degree ticks.
			var arc := PackedVector2Array()
			for j in 11:
				var a := lerpf(-PI * 0.5, PI * 0.5, j / 10.0)
				arc.append(Vector2(cos(a), sin(a)) * 15.0)
			arc.append(arc[0])
			shapes = [arc, PackedVector2Array([Vector2(0, -6), Vector2(0, 6)])]
			widths = [2.2, 1.2]
			for j in 5:
				var a := lerpf(-PI * 0.5, PI * 0.5, (j + 0.5) / 5.0)
				shapes.append(PackedVector2Array([Vector2.from_angle(a) * 11.0, Vector2.from_angle(a) * 15.0]))
				widths.append(1.0)
		"shuriken":
			# A four-pointed paper star.
			var star := PackedVector2Array()
			for j in 9:
				var a := TAU * j / 8.0
				star.append(Vector2.from_angle(a) * (14.0 if j % 2 == 0 else 5.0))
			shapes = [star]
			widths = [2.2]
		"laser":
			# A laser pointer: a slim tube with a button and a bright dot at the tip.
			shapes = [
				PackedVector2Array([Vector2(-18, -3), Vector2(14, -3), Vector2(14, 3), Vector2(-18, 3), Vector2(-18, -3)]),
				PackedVector2Array([Vector2(-4, -3), Vector2(-4, -6), Vector2(1, -6), Vector2(1, -3)]),
			]
			widths = [2.2, 1.6]
		"magnifier":
			# A magnifying glass: a handle and a big round lens.
			shapes = [PackedVector2Array([Vector2(-20, 0), Vector2(2, 0)])]
			widths = [3.4]
		"highlighter":
			# A chunky highlighter with a slanted chisel tip.
			shapes = [
				PackedVector2Array([Vector2(-18, -5), Vector2(10, -5), Vector2(10, 5), Vector2(-18, 5), Vector2(-18, -5)]),
				PackedVector2Array([Vector2(10, -5), Vector2(20, -2), Vector2(18, 3), Vector2(10, 5)]),
				PackedVector2Array([Vector2(-6, -5), Vector2(-6, 5)]),
			]
			widths = [2.2, 2.0, 1.4]
		"icepack":
			# A lumpy ice pack with a cross on it.
			shapes = [
				PackedVector2Array([Vector2(-12, -9), Vector2(12, -10), Vector2(13, 9), Vector2(-11, 10), Vector2(-12, -9)]),
				PackedVector2Array([Vector2(0, -5), Vector2(0, 5)]),
				PackedVector2Array([Vector2(-5, 0), Vector2(5, 0)]),
			]
			widths = [2.2, 2.0, 2.0]
		"eraser":
			# A pink rubber with its blue sleeve.
			shapes = [
				PackedVector2Array([Vector2(-14, -7), Vector2(14, -7), Vector2(14, 7), Vector2(-14, 7), Vector2(-14, -7)]),
				PackedVector2Array([Vector2(-2, -7), Vector2(-2, 7)]),
			]
			widths = [2.2, 1.6]
		"stapler":
			# A stapler: base, hinged top and a staple poking out.
			shapes = [
				PackedVector2Array([Vector2(-16, 6), Vector2(16, 6)]),
				PackedVector2Array([Vector2(-16, 6), Vector2(-14, -4), Vector2(14, -2), Vector2(16, 2)]),
				PackedVector2Array([Vector2(16, 2), Vector2(19, 2), Vector2(19, 6)]),
			]
			widths = [3.0, 2.4, 1.4]
		"mousetrap":
			# A mouse trap: a wooden board, the snap bar and a wedge of cheese.
			shapes = [
				PackedVector2Array([Vector2(-14, -8), Vector2(14, -8), Vector2(14, 8), Vector2(-14, 8), Vector2(-14, -8)]),
				PackedVector2Array([Vector2(-6, -8), Vector2(-6, 8)]),
				PackedVector2Array([Vector2(4, -3), Vector2(10, 0), Vector2(4, 3), Vector2(4, -3)]),
			]
			widths = [2.2, 2.0, 1.4]
		"glue":
			# A glue bottle with an orange cap.
			shapes = [
				PackedVector2Array([Vector2(-14, -7), Vector2(6, -7), Vector2(10, -3), Vector2(10, 3), Vector2(6, 7), Vector2(-14, 7), Vector2(-14, -7)]),
				PackedVector2Array([Vector2(10, 0), Vector2(18, 0)]),
			]
			widths = [2.2, 3.0]
	# Only the main stroke (blade, bow arc, shaft) glows: glowing every little part made the
	# halo pile up where strokes cross, e.g. bright at the sword's hilt and dim on the blade.
	if not shapes.is_empty():
		Ink.glow(ci, shapes[0], glow_color, 6.0, strength * 1.25)
	if type_id == "quill":
		# Barbs on the feather, and an ink bead swelling on the nib as it charges.
		for k in 4:
			var x := -16.0 + k * 5.0
			Ink.stroke(ci, PackedVector2Array([Vector2(x, 0), Vector2(x + 4, -6)]), Color(ink, 0.6), 1.2, s + 20 + k, 0.3)
		var bead := charge * (1.0 - anim)
		if bead > 0.1:
			ci.draw_circle(Vector2(24, 0), 1.5 + 3.0 * bead, Color(ink, 0.9))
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
	# Little fills that make the new drawings read at a glance.
	match type_id:
		"laser":
			ci.draw_circle(Vector2(17, 0), 2.5 + 1.5 * charge, Color("e83a3a"))
		"magnifier":
			ci.draw_circle(Vector2(12, 0), 10.0, Color(glow_color.lightened(0.6), 0.35))
			Ink.circle(ci, Vector2(12, 0), 10.0, ink, 2.4, s + 3, 0.6)
		"icepack":
			ci.draw_colored_polygon(PackedVector2Array([Vector2(-12, -9), Vector2(12, -10), Vector2(13, 9), Vector2(-11, 10)]), Color("cfe8ff", 0.8))
		"eraser":
			ci.draw_colored_polygon(PackedVector2Array([Vector2(-14, -7), Vector2(-2, -7), Vector2(-2, 7), Vector2(-14, 7)]), Color("f4a6b8"))
			ci.draw_colored_polygon(PackedVector2Array([Vector2(-2, -7), Vector2(14, -7), Vector2(14, 7), Vector2(-2, 7)]), Color("6d9fe0", 0.8))
		"highlighter":
			ci.draw_colored_polygon(PackedVector2Array([Vector2(10, -5), Vector2(20, -2), Vector2(18, 3), Vector2(10, 5)]), Color(ink, 0.7))
		"mousetrap":
			ci.draw_colored_polygon(PackedVector2Array([Vector2(-14, -8), Vector2(14, -8), Vector2(14, 8), Vector2(-14, 8)]), Color("d9b380", 0.7))
			ci.draw_colored_polygon(PackedVector2Array([Vector2(4, -3), Vector2(10, 0), Vector2(4, 3)]), Color("f5d142"))
		"glue":
			ci.draw_colored_polygon(PackedVector2Array([Vector2(-14, -7), Vector2(6, -7), Vector2(10, -3), Vector2(10, 3), Vector2(6, 7), Vector2(-14, 7)]), Color("f8f8f0", 0.9))
		"crayon":
			ci.draw_colored_polygon(PackedVector2Array([Vector2(-20, -4), Vector2(10, -4), Vector2(18, 0), Vector2(10, 4), Vector2(-20, 4)]), Color(ink, 0.45))
		"shuriken", "plane":
			pass
	for k in shapes.size():
		Ink.stroke(ci, shapes[k], ink, widths[k], s + k * 5, 0.8)
