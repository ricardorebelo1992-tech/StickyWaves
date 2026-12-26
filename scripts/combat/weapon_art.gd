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
		"clicker":
			# A computer mouse with its cable trailing behind, pointing ahead.
			shapes = [
				PackedVector2Array([Vector2(-8, -8), Vector2(8, -9), Vector2(15, -4), Vector2(16, 0), Vector2(15, 4), Vector2(8, 9), Vector2(-8, 8), Vector2(-10, 0), Vector2(-8, -8)]),
				PackedVector2Array([Vector2(16, 0), Vector2(6, 0)]),
				PackedVector2Array([Vector2(-10, 0), Vector2(-15, -3), Vector2(-19, 2), Vector2(-24, -1)]),
			]
			widths = [2.4, 1.6, 1.4]
		"selectbox":
			# A dashed selection box with an arrow cursor dragging its corner.
			shapes = [
				PackedVector2Array([Vector2(-14, -11), Vector2(-6, -11)]),
				PackedVector2Array([Vector2(-1, -11), Vector2(7, -11)]),
				PackedVector2Array([Vector2(-14, -11), Vector2(-14, -3)]),
				PackedVector2Array([Vector2(-14, 2), Vector2(-14, 9)]),
				PackedVector2Array([Vector2(-14, 9), Vector2(-6, 9)]),
				PackedVector2Array([Vector2(8, 5), Vector2(8, 20), Vector2(12, 16), Vector2(15, 22), Vector2(17, 21), Vector2(14, 15), Vector2(19, 15), Vector2(8, 5)]),
			]
			widths = [1.8, 1.8, 1.8, 1.8, 1.8, 1.6]
		"deletekey":
			# A big "Delete" keyboard key.
			shapes = [
				PackedVector2Array([Vector2(-14, -11), Vector2(14, -11), Vector2(14, 11), Vector2(-14, 11), Vector2(-14, -11)]),
				PackedVector2Array([Vector2(-10, -7), Vector2(10, -7), Vector2(10, 5), Vector2(-10, 5), Vector2(-10, -7)]),
				PackedVector2Array([Vector2(-6, -1), Vector2(6, -1)]),
				PackedVector2Array([Vector2(2, -4), Vector2(6, -1), Vector2(2, 2)]),
			]
			widths = [2.4, 1.2, 1.8, 1.8]
		"staticballoon":
			# A balloon crackling with static: a round blob, its string and a zig-zag spark.
			shapes = [
				Ink.circle_points(Vector2(2, 0), 11.0, 8, 0.8, 14),
				PackedVector2Array([Vector2(-9, 0), Vector2(-14, 3), Vector2(-18, -2), Vector2(-22, 2)]),
				PackedVector2Array([Vector2(14, -10), Vector2(18, -6), Vector2(15, -4), Vector2(20, 0)]),
			]
			widths = [2.2, 1.4, 1.8]
		"cable":
			# A charging cable coiled like a whip, with its plug at the end.
			shapes = [
				PackedVector2Array([Vector2(-18, 2), Vector2(-10, -6), Vector2(-2, 4), Vector2(6, -5), Vector2(12, 0)]),
				PackedVector2Array([Vector2(12, -4), Vector2(20, -4), Vector2(20, 4), Vector2(12, 4), Vector2(12, -4)]),
				PackedVector2Array([Vector2(20, -2), Vector2(24, -2)]),
			]
			widths = [2.4, 2.0, 1.4]
		"jar":
			# A jar with a little storm cloud and a bolt inside.
			shapes = [
				PackedVector2Array([Vector2(-12, -10), Vector2(12, -10), Vector2(13, 11), Vector2(-13, 11), Vector2(-12, -10)]),
				PackedVector2Array([Vector2(-14, -13), Vector2(14, -13)]),
				PackedVector2Array([Vector2(1, -2), Vector2(-3, 4), Vector2(2, 4), Vector2(-2, 10)]),
			]
			widths = [2.2, 3.0, 1.8]
		"saucebottle":
			# A squeezy hot sauce bottle with a pointy nozzle.
			shapes = [
				PackedVector2Array([Vector2(-14, -7), Vector2(4, -7), Vector2(10, -3), Vector2(10, 3), Vector2(4, 7), Vector2(-14, 7), Vector2(-14, -7)]),
				PackedVector2Array([Vector2(10, -2), Vector2(19, 0), Vector2(10, 2)]),
				PackedVector2Array([Vector2(-8, -3), Vector2(-2, 3)]),
			]
			widths = [2.2, 1.8, 1.6]
		"kettle":
			# A kettle: a round pot, a lid knob, a handle and a long spout.
			shapes = [
				PackedVector2Array([Vector2(-12, 8), Vector2(-14, -2), Vector2(-8, -9), Vector2(4, -9), Vector2(10, -2), Vector2(8, 8), Vector2(-12, 8)]),
				PackedVector2Array([Vector2(8, 2), Vector2(18, -6), Vector2(21, -6)]),
				PackedVector2Array([Vector2(-9, -9), Vector2(-4, -15), Vector2(3, -9)]),
			]
			widths = [2.4, 2.4, 1.8]
		"sprayer":
			# A spray can with a nozzle on top.
			shapes = [
				PackedVector2Array([Vector2(-14, -6), Vector2(8, -6), Vector2(8, 6), Vector2(-14, 6), Vector2(-14, -6)]),
				PackedVector2Array([Vector2(8, -3), Vector2(13, -3), Vector2(13, 3), Vector2(8, 3)]),
				PackedVector2Array([Vector2(13, 0), Vector2(18, 0)]),
			]
			widths = [2.2, 1.8, 1.6]
		"stamp":
			# A rubber stamp: a round knob, a neck and a block with the rubber pad at the front.
			shapes = [
				Ink.circle_points(Vector2(-15, 0), 5.0, 3, 0.2, 10),
				PackedVector2Array([Vector2(-10, 0), Vector2(1, 0)]),
				PackedVector2Array([Vector2(1, -10), Vector2(10, -10), Vector2(10, 10), Vector2(1, 10), Vector2(1, -10)]),
				PackedVector2Array([Vector2(13, -9), Vector2(13, 9)]),
			]
			widths = [2.0, 3.4, 2.2, 3.0]
		"seal":
			# A wax-seal stamp: a turned wooden handle and a round brass seal at the front.
			shapes = [
				PackedVector2Array([Vector2(-18, -3), Vector2(-6, -4), Vector2(-2, -2), Vector2(-2, 2), Vector2(-6, 4), Vector2(-18, 3), Vector2(-18, -3)]),
				PackedVector2Array([Vector2(-2, 0), Vector2(6, 0)]),
				PackedVector2Array([Vector2(6, -9), Vector2(11, -9), Vector2(11, 9), Vector2(6, 9), Vector2(6, -9)]),
			]
			widths = [2.0, 2.6, 2.2]
		"trumpet":
			# A toy trumpet: the tube from the mouthpiece, three valves on top and a flared bell.
			shapes = [
				PackedVector2Array([Vector2(-18, 0), Vector2(6, 0)]),
				PackedVector2Array([Vector2(6, -3), Vector2(13, -7), Vector2(19, -11), Vector2(19, 11), Vector2(13, 7), Vector2(6, 3), Vector2(6, -3)]),
				PackedVector2Array([Vector2(-6, 0), Vector2(-6, -7)]),
				PackedVector2Array([Vector2(-2, 0), Vector2(-2, -7)]),
				PackedVector2Array([Vector2(2, 0), Vector2(2, -7)]),
				PackedVector2Array([Vector2(-20, -3), Vector2(-20, 3)]),
			]
			widths = [3.2, 2.2, 1.8, 1.8, 1.8, 2.4]
		"fork":
			# A tuning fork: a stem and two long prongs, buzzing apart a little after it rings.
			var buzz := 1.0 + 1.5 * anim
			shapes = [
				PackedVector2Array([Vector2(-20, 0), Vector2(-5, 0)]),
				PackedVector2Array([Vector2(18, -4.0 - buzz), Vector2(0, -5), Vector2(-5, -3), Vector2(-6, 0), Vector2(-5, 3), Vector2(0, 5), Vector2(18, 4.0 + buzz)]),
			]
			widths = [3.0, 2.4]
		"anchor":
			# An anchor: a ring at the top, the shank, a cross bar and two curved flukes.
			shapes = [
				PackedVector2Array([Vector2(0, -16), Vector2(0, 13)]),
				PackedVector2Array([Vector2(-7, -9), Vector2(7, -9)]),
				PackedVector2Array([Vector2(-13, 4), Vector2(-11, 10), Vector2(-5, 14), Vector2(0, 14), Vector2(5, 14), Vector2(11, 10), Vector2(13, 4)]),
				Ink.circle_points(Vector2(0, -18), 3.0, 3, 0.2, 10),
			]
			widths = [3.0, 2.4, 2.6, 1.8]
		"spyglass":
			# A spyglass: three telescoping tubes getting thinner toward the eyepiece.
			shapes = [
				PackedVector2Array([Vector2(-17, -3), Vector2(-6, -3), Vector2(-6, 3), Vector2(-17, 3), Vector2(-17, -3)]),
				PackedVector2Array([Vector2(-6, -4), Vector2(5, -4), Vector2(5, 4), Vector2(-6, 4), Vector2(-6, -4)]),
				PackedVector2Array([Vector2(5, -6), Vector2(17, -6), Vector2(17, 6), Vector2(5, 6), Vector2(5, -6)]),
			]
			widths = [1.8, 2.0, 2.2]
		"setsquare":
			# A set square: a right triangle with a triangle cut out of the middle.
			shapes = [
				PackedVector2Array([Vector2(-13, 11), Vector2(15, 11), Vector2(-13, -15), Vector2(-13, 11)]),
				PackedVector2Array([Vector2(-7, 6), Vector2(3, 6), Vector2(-7, -4), Vector2(-7, 6)]),
			]
			widths = [2.4, 1.4]
		"level":
			# A laser level: a long box with a bubble window and a lens at the front.
			shapes = [
				PackedVector2Array([Vector2(-17, -6), Vector2(13, -6), Vector2(13, 6), Vector2(-17, 6), Vector2(-17, -6)]),
				PackedVector2Array([Vector2(-8, -2), Vector2(2, -2), Vector2(2, 2), Vector2(-8, 2), Vector2(-8, -2)]),
			]
			widths = [2.2, 1.4]
		"duster":
			# A board duster: a wooden block on a strip of felt.
			shapes = [
				PackedVector2Array([Vector2(-15, -9), Vector2(15, -9), Vector2(15, 1), Vector2(-15, 1), Vector2(-15, -9)]),
				PackedVector2Array([Vector2(-15, 1), Vector2(15, 1), Vector2(15, 7), Vector2(-15, 7), Vector2(-15, 1)]),
				PackedVector2Array([Vector2(-9, -5), Vector2(9, -5)]),
			]
			widths = [2.2, 1.8, 1.4]
		"abacus":
			# An abacus: a frame with three rods of beads.
			shapes = [
				PackedVector2Array([Vector2(-14, -12), Vector2(14, -12), Vector2(14, 12), Vector2(-14, 12), Vector2(-14, -12)]),
				PackedVector2Array([Vector2(-14, -5), Vector2(14, -5)]),
				PackedVector2Array([Vector2(-14, 1), Vector2(14, 1)]),
				PackedVector2Array([Vector2(-14, 7), Vector2(14, 7)]),
			]
			widths = [2.4, 1.2, 1.2, 1.2]
		"comet":
			# A comet launcher: a stubby tube with a star sight, a comet peeking out the end.
			shapes = [
				PackedVector2Array([Vector2(-16, -6), Vector2(10, -6), Vector2(10, 6), Vector2(-16, 6), Vector2(-16, -6)]),
				Ink.circle_points(Vector2(16, 0), 5.0, 3, 0.4, 10),
				PackedVector2Array([Vector2(-6, 6), Vector2(-10, 13)]),
				PackedVector2Array([Vector2(-2, -6), Vector2(-2, -11), Vector2(2, -11)]),
			]
			widths = [2.2, 1.8, 2.2, 1.6]
		"blackhole":
			# A Black Hole Bomb: a dark ball with a ring round it, like a tiny planet, and a fuse.
			shapes = [
				Ink.circle_points(Vector2(-2, 2), 10.0, 5, 0.5, 14),
				PackedVector2Array([Vector2(-17, 6), Vector2(-6, -1), Vector2(6, -3), Vector2(14, -4)]),
				PackedVector2Array([Vector2(6, -7), Vector2(10, -11), Vector2(13, -9)]),
			]
			widths = [2.4, 1.8, 1.8]
		"dish":
			# The Orbital Laser: a little satellite dish on a stand.
			var dish := PackedVector2Array()
			for j in 9:
				var a := lerpf(-PI * 0.45, PI * 0.45, j / 8.0)
				dish.append(Vector2(-cos(a) * 9.0 + 4.0, sin(a) * 13.0))
			shapes = [dish, PackedVector2Array([Vector2(-5, 0), Vector2(14, 0)]),
				PackedVector2Array([Vector2(-3, 2), Vector2(-12, 12), Vector2(-4, 12)])]
			widths = [2.4, 1.6, 2.0]
		"rocket":
			# A bottle rocket: a little rocket on a long stick.
			shapes = [
				PackedVector2Array([Vector2(2, -5), Vector2(16, -5), Vector2(22, 0), Vector2(16, 5), Vector2(2, 5), Vector2(2, -5)]),
				PackedVector2Array([Vector2(2, 0), Vector2(-20, 0)]),
				PackedVector2Array([Vector2(4, -5), Vector2(0, -9)]),
			]
			widths = [2.2, 1.8, 1.6]
		"cannon":
			# A pirate cannon: a fat barrel on a round wheel.
			shapes = [
				PackedVector2Array([Vector2(-12, -7), Vector2(16, -5), Vector2(16, 5), Vector2(-12, 7), Vector2(-12, -7)]),
				Ink.circle_points(Vector2(-4, 8), 6.0, 4, 0.5, 10),
				PackedVector2Array([Vector2(16, -7), Vector2(16, 7)]),
			]
			widths = [2.6, 2.0, 3.0]
		"firework":
			# A firework tube with a star on top.
			shapes = [
				PackedVector2Array([Vector2(-14, -6), Vector2(10, -6), Vector2(10, 6), Vector2(-14, 6), Vector2(-14, -6)]),
				PackedVector2Array([Vector2(10, 0), Vector2(16, -5), Vector2(14, 1), Vector2(20, 2), Vector2(14, 4), Vector2(15, 9)]),
				PackedVector2Array([Vector2(-6, -6), Vector2(-6, 6)]),
			]
			widths = [2.2, 1.6, 1.4]
		"staplegun":
			# A staple gun: a long top, a grip underneath and a staple at the nose.
			shapes = [
				PackedVector2Array([Vector2(-14, -6), Vector2(16, -6), Vector2(16, 1), Vector2(-14, 1), Vector2(-14, -6)]),
				PackedVector2Array([Vector2(-10, 1), Vector2(-12, 11), Vector2(-5, 11), Vector2(-3, 1)]),
				PackedVector2Array([Vector2(16, -4), Vector2(20, -4), Vector2(20, 0)]),
			]
			widths = [2.4, 2.2, 1.4]
		"squirt":
			# A squirt pen: a fat barrel with a pump and a little nozzle.
			shapes = [
				PackedVector2Array([Vector2(-12, -5), Vector2(10, -5), Vector2(14, -2), Vector2(14, 2), Vector2(10, 5), Vector2(-12, 5), Vector2(-12, -5)]),
				PackedVector2Array([Vector2(14, 0), Vector2(20, 0)]),
				PackedVector2Array([Vector2(-6, 5), Vector2(-9, 12)]),
			]
			widths = [2.2, 2.2, 2.4]
		"nailgun":
			# A chunky nail gun with a nail sticking out.
			shapes = [
				PackedVector2Array([Vector2(-12, -8), Vector2(10, -8), Vector2(10, 3), Vector2(-12, 3), Vector2(-12, -8)]),
				PackedVector2Array([Vector2(-6, 3), Vector2(-8, 12)]),
				PackedVector2Array([Vector2(10, -2), Vector2(20, -2)]),
			]
			widths = [2.6, 3.0, 1.6]
		"rifle":
			# A long rivet rifle: barrel, a stock and a scope on top.
			shapes = [
				PackedVector2Array([Vector2(-8, 0), Vector2(26, 0)]),
				PackedVector2Array([Vector2(-8, -3), Vector2(-20, 2), Vector2(-20, 7), Vector2(-8, 4)]),
				PackedVector2Array([Vector2(2, -4), Vector2(12, -4)]),
			]
			widths = [3.2, 2.2, 2.6]
		"bomb":
			# A round cartoon bomb with a curly fuse.
			shapes = [
				Ink.circle_points(Vector2(-2, 2), 11.0, 5, 0.6, 14),
				PackedVector2Array([Vector2(6, -6), Vector2(10, -10), Vector2(13, -8), Vector2(16, -10)]),
				PackedVector2Array([Vector2(3, -8), Vector2(8, -5)]),
			]
			widths = [2.4, 1.8, 3.0]
		"balloon":
			# A water balloon: a round blob with a little knot.
			shapes = [
				Ink.circle_points(Vector2(-2, 0), 11.0, 6, 0.8, 14),
				PackedVector2Array([Vector2(9, 0), Vector2(13, -3), Vector2(13, 3), Vector2(9, 0)]),
			]
			widths = [2.2, 1.6]
		"grenade":
			# A pineapple-ish grenade: an oval with grooves, a lever and a ring pin.
			shapes = [
				PackedVector2Array([Vector2(-12, -6), Vector2(-4, -10), Vector2(6, -9), Vector2(11, -3), Vector2(11, 4), Vector2(5, 9), Vector2(-5, 10), Vector2(-12, 6), Vector2(-12, -6)]),
				PackedVector2Array([Vector2(-1, -10), Vector2(-1, 10)]),
				PackedVector2Array([Vector2(11, -3), Vector2(17, -6), Vector2(17, 2)]),
			]
			widths = [2.2, 1.4, 2.0]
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
			Ink.disc(ci, Vector2(24, 0), 1.5 + 3.0 * bead, Color(ink, 0.9))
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
				Ink.line(ci, streak, Color(ink, 0.55 * ready), 1.4)
			var ball_r := 1.5 + 5.0 * ready
			Ink.disc(ci, head, ball_r, Color(glow_color.lerp(ink, 0.55), 0.95))
			Ink.circle(ci, head, ball_r, ink, 1.4, s + 9, 0.5)
	# Little fills that make the new drawings read at a glance.
	match type_id:
		"laser":
			Ink.disc(ci, Vector2(17, 0), 2.5 + 1.5 * charge, Color("e83a3a"))
		"magnifier":
			Ink.disc(ci, Vector2(12, 0), 10.0, Color(glow_color.lightened(0.6), 0.35))
			Ink.circle(ci, Vector2(12, 0), 10.0, ink, 2.4, s + 3, 0.6)
		"icepack":
			Ink.fill(ci, PackedVector2Array([Vector2(-12, -9), Vector2(12, -10), Vector2(13, 9), Vector2(-11, 10)]), Color("cfe8ff", 0.8))
		"eraser":
			Ink.fill(ci, PackedVector2Array([Vector2(-14, -7), Vector2(-2, -7), Vector2(-2, 7), Vector2(-14, 7)]), Color("f4a6b8"))
			Ink.fill(ci, PackedVector2Array([Vector2(-2, -7), Vector2(14, -7), Vector2(14, 7), Vector2(-2, 7)]), Color("6d9fe0", 0.8))
		"highlighter":
			Ink.fill(ci, PackedVector2Array([Vector2(10, -5), Vector2(20, -2), Vector2(18, 3), Vector2(10, 5)]), Color(ink, 0.7))
		"mousetrap":
			Ink.fill(ci, PackedVector2Array([Vector2(-14, -8), Vector2(14, -8), Vector2(14, 8), Vector2(-14, 8)]), Color("d9b380", 0.7))
			Ink.fill(ci, PackedVector2Array([Vector2(4, -3), Vector2(10, 0), Vector2(4, 3)]), Color("f5d142"))
		"glue":
			Ink.fill(ci, PackedVector2Array([Vector2(-14, -7), Vector2(6, -7), Vector2(10, -3), Vector2(10, 3), Vector2(6, 7), Vector2(-14, 7)]), Color("f8f8f0", 0.9))
		"clicker":
			Ink.fill(ci, PackedVector2Array([Vector2(3, 0), Vector2(-8, -8), Vector2(8, -9), Vector2(15, -4), Vector2(16, 0), Vector2(15, 4), Vector2(8, 9), Vector2(-8, 8), Vector2(-10, 0), Vector2(-8, -8)]), Color(0.93, 0.93, 0.95, 0.95))
			Ink.fill(ci, PackedVector2Array([Vector2(12, -3), Vector2(8, -8), Vector2(15, -4), Vector2(16, 0), Vector2(6, 0), Vector2(8, -8)]), Color(glow_color, 0.6))
		"selectbox":
			Ink.fill(ci, PackedVector2Array([Vector2(-14, -11), Vector2(8, -11), Vector2(8, 9), Vector2(-14, 9)]), Color("5b8def", 0.25))
			Ink.fill(ci, PackedVector2Array([Vector2(12, 14), Vector2(8, 5), Vector2(8, 20), Vector2(12, 16), Vector2(19, 15)]), Color(1, 1, 1, 0.95))
		"deletekey":
			Ink.fill(ci, PackedVector2Array([Vector2(-14, -11), Vector2(14, -11), Vector2(14, 11), Vector2(-14, 11)]), Color(0.92, 0.91, 0.88, 0.95))
			Ink.fill(ci, PackedVector2Array([Vector2(-10, -7), Vector2(10, -7), Vector2(10, 5), Vector2(-10, 5)]), Color(glow_color, 0.35))
		"staticballoon":
			Ink.disc(ci, Vector2(2, 0), 10.5, Color("f5d142", 0.85))
		"cable":
			Ink.fill(ci, PackedVector2Array([Vector2(12, -4), Vector2(20, -4), Vector2(20, 4), Vector2(12, 4)]), Color(1, 1, 1, 0.9))
		"jar":
			Ink.fill(ci, PackedVector2Array([Vector2(-12, -10), Vector2(12, -10), Vector2(13, 11), Vector2(-13, 11)]), Color("cfe8ff", 0.45))
			Ink.disc(ci, Vector2(-3, -5), 5.0, Color("9aa3ad", 0.9))
			Ink.disc(ci, Vector2(3, -5), 5.0, Color("9aa3ad", 0.9))
		"saucebottle":
			Ink.fill(ci, PackedVector2Array([Vector2(-14, -7), Vector2(4, -7), Vector2(10, -3), Vector2(10, 3), Vector2(4, 7), Vector2(-14, 7)]), Color("e0412f", 0.8))
		"kettle":
			Ink.fill(ci, PackedVector2Array([Vector2(-12, 8), Vector2(-14, -2), Vector2(-8, -9), Vector2(4, -9), Vector2(10, -2), Vector2(8, 8)]), Color("9aa5b1", 0.7))
		"sprayer":
			Ink.fill(ci, PackedVector2Array([Vector2(-14, -6), Vector2(8, -6), Vector2(8, 6), Vector2(-14, 6)]), Color("8fd3ff", 0.75))
		"spyglass":
			Ink.fill(ci, PackedVector2Array([Vector2(5, -6), Vector2(17, -6), Vector2(17, 6), Vector2(5, 6)]), Color("b8862f", 0.9))
			Ink.fill(ci, PackedVector2Array([Vector2(-6, -4), Vector2(5, -4), Vector2(5, 4), Vector2(-6, 4)]), Color("d9b25a", 0.9))
			Ink.disc(ci, Vector2(17, 0), 2.0 + 2.0 * charge, Color("fff2b0"))
		"anchor":
			Ink.disc(ci, Vector2(0, -18), 2.0, Color("6b6f78"))
		"trumpet":
			Ink.fill(ci, PackedVector2Array([Vector2(6, -3), Vector2(13, -7), Vector2(19, -11), Vector2(19, 11), Vector2(13, 7), Vector2(6, 3)]), Color("e8b93a", 0.85))
			Ink.disc(ci, Vector2(-20, 0), 2.0, Color("e8b93a"))
			for k in 3:
				Ink.disc(ci, Vector2(-6 + 4 * k, -8), 1.8, Color("f5d77a"))
		"fork":
			if anim > 0.05:
				for k in 2:
					var r := 8.0 + 8.0 * k + 6.0 * (1.0 - anim)
					ci.draw_arc(Vector2(18, 0), r, -0.7, 0.7, 8, Color(ink, 0.5 * anim), 1.4)
			Ink.disc(ci, Vector2(-20, 0), 2.5, Color(ink, 0.9))
		"stamp":
			Ink.disc(ci, Vector2(-15, 0), 4.5, Color("b8875a", 0.9))
			Ink.fill(ci, PackedVector2Array([Vector2(1, -10), Vector2(10, -10), Vector2(10, 10), Vector2(1, 10)]), Color("8a6a4a", 0.8))
			Ink.fill(ci, PackedVector2Array([Vector2(10, -9), Vector2(14, -9), Vector2(14, 9), Vector2(10, 9)]), Color(ink, 0.7 + 0.3 * anim))
		"seal":
			Ink.fill(ci, PackedVector2Array([Vector2(-18, -3), Vector2(-6, -4), Vector2(-2, -2), Vector2(-2, 2), Vector2(-6, 4), Vector2(-18, 3)]), Color("7a4a2a", 0.85))
			Ink.fill(ci, PackedVector2Array([Vector2(6, -9), Vector2(11, -9), Vector2(11, 9), Vector2(6, 9)]), Color("d9b25a", 0.9))
			Ink.disc(ci, Vector2(13, 0), 3.0 + 2.0 * anim, Color(ink, 0.85))
		"setsquare":
			Ink.fill(ci, PackedVector2Array([Vector2(-13, 11), Vector2(15, 11), Vector2(-13, -15)]), Color("8fc4ff", 0.45))
		"level":
			Ink.fill(ci, PackedVector2Array([Vector2(-17, -6), Vector2(13, -6), Vector2(13, 6), Vector2(-17, 6)]), Color("f2c230", 0.85))
			Ink.disc(ci, Vector2(-3, 0), 2.0, Color("9be0a8"))
			Ink.disc(ci, Vector2(15, 0), 2.0 + 1.5 * charge, Color("e83a3a"))
		"duster":
			Ink.fill(ci, PackedVector2Array([Vector2(-15, -9), Vector2(15, -9), Vector2(15, 1), Vector2(-15, 1)]), Color("a8794c", 0.9))
			Ink.fill(ci, PackedVector2Array([Vector2(-15, 1), Vector2(15, 1), Vector2(15, 7), Vector2(-15, 7)]), Color("8d9196", 0.9))
		"abacus":
			for row in 3:
				for b in 3:
					Ink.disc(ci, Vector2(-8 + b * 5 + row * 3, -5 + row * 6), 2.4, Color(["e05a4f", "f2c230", "5b8def"][row], 0.95))
		"comet":
			Ink.fill(ci, PackedVector2Array([Vector2(-16, -6), Vector2(10, -6), Vector2(10, 6), Vector2(-16, 6)]), Color("3a4a7a", 0.75))
			Ink.disc(ci, Vector2(16, 0), 5.0, Color("ffb046", 0.95))
		"blackhole":
			Ink.disc(ci, Vector2(-2, 2), 10.0, Color("120a2a", 0.95))
			Ink.disc(ci, Vector2(-5, -1), 2.2, Color("b9a6ff", 0.9))
		"dish":
			Ink.fill(ci, PackedVector2Array([Vector2(-5, -12), Vector2(0, -6), Vector2(2, 0), Vector2(0, 6), Vector2(-5, 12), Vector2(-3, 0)]), Color("dfe6f5", 0.9))
			Ink.disc(ci, Vector2(14, 0), 2.5 + 1.5 * charge, Color("7fd0ff"))
		"rocket":
			Ink.fill(ci, PackedVector2Array([Vector2(2, -5), Vector2(16, -5), Vector2(22, 0), Vector2(16, 5), Vector2(2, 5)]), Color("e05a4f", 0.8))
		"cannon":
			Ink.fill(ci, PackedVector2Array([Vector2(-12, -7), Vector2(16, -5), Vector2(16, 5), Vector2(-12, 7)]), Color(ink, 0.6))
		"firework":
			Ink.fill(ci, PackedVector2Array([Vector2(-14, -6), Vector2(10, -6), Vector2(10, 6), Vector2(-14, 6)]), Color("c45ec9", 0.6))
		"staplegun":
			Ink.fill(ci, PackedVector2Array([Vector2(-14, -6), Vector2(16, -6), Vector2(16, 1), Vector2(-14, 1)]), Color("e05a4f", 0.75))
		"squirt":
			Ink.fill(ci, PackedVector2Array([Vector2(-12, -5), Vector2(10, -5), Vector2(14, -2), Vector2(14, 2), Vector2(10, 5), Vector2(-12, 5)]), Color("9be0a8", 0.8))
		"nailgun":
			Ink.fill(ci, PackedVector2Array([Vector2(-12, -8), Vector2(10, -8), Vector2(10, 3), Vector2(-12, 3)]), Color("f2c230", 0.75))
		"rifle":
			Ink.fill(ci, PackedVector2Array([Vector2(-8, -3), Vector2(-20, 2), Vector2(-20, 7), Vector2(-8, 4)]), Color("b8875a", 0.8))
		"bomb":
			Ink.disc(ci, Vector2(-2, 2), 10.0, Color(ink, 0.55))
			Ink.disc(ci, Vector2(-6, -2), 2.5, Color(1, 1, 1, 0.7))
		"balloon":
			Ink.disc(ci, Vector2(-2, 0), 10.5, Color("8cc4f5", 0.85))
			Ink.disc(ci, Vector2(-6, -4), 2.5, Color(1, 1, 1, 0.8))
		"grenade":
			Ink.fill(ci, PackedVector2Array([Vector2(-12, -6), Vector2(-4, -10), Vector2(6, -9), Vector2(11, -3), Vector2(11, 4), Vector2(5, 9), Vector2(-5, 10), Vector2(-12, 6)]), Color(ink, 0.45))
		"crayon":
			Ink.fill(ci, PackedVector2Array([Vector2(-20, -4), Vector2(10, -4), Vector2(18, 0), Vector2(10, 4), Vector2(-20, 4)]), Color(ink, 0.45))
		"shuriken", "plane":
			pass
	for k in shapes.size():
		Ink.stroke(ci, shapes[k], ink, widths[k], s + k * 5, 0.8)
