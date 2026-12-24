class_name SketchCard
extends Button
## One Sketchbook upgrade, told in pictures: a little animated icon of what it does (a heart
## that grows for HP, a blot that spreads for staff blasts...), the number now → next, the
## price as an Ink drop and a number, and rank pips that fill in as ranks are bought.
## The written description lives in the tooltip.

const ICON_R := 30.0
const ICON_C := Vector2(50, 86)
## Upgrades drawn with a Margin Note icon (NoteIcon) instead of one of their own.
const NOTE_FX := {"damage": "damage", "attack_speed": "attack_speed", "ring_size": "ring", "max_hp": "max_hp",
	"armor": "armor", "regen": "page_heal", "shavings_bonus": "shavings"}

var upgrade_id := ""
var _seed := 0
var _t := 0.0
var _step := 1.0 ## Time since the last redraw: the icon steps at OnScreen.ANIM_FPS.


func _init(id: String) -> void:
	upgrade_id = id
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(260, 168)
	_seed = randi() % 10000
	var e := Sketchbook.entry(id)
	var cost := Sketchbook.cost(id)
	tooltip_text = "%s\n%s" % [e["name"], Sketchbook.describe(id, maxi(1, mini(Sketchbook.rank(id) + 1, int(e["max"]))))]
	disabled = cost < 0 or cost > Sketchbook.ink
	pressed.connect(func() -> void: Sketchbook.buy(upgrade_id))


## Animates only while on screen, at OnScreen.ANIM_FPS.
func _process(delta: float) -> void:
	if not OnScreen.seen(self):
		_step = 1.0
		return
	_t += delta
	_step += delta
	if _step + 0.001 >= 1.0 / OnScreen.ANIM_FPS:
		_step = 0.0
		queue_redraw()


## The "now → next" numbers, or just the maxed value; empty for on/off upgrades.
func numbers() -> Array:
	var e := Sketchbook.entry(upgrade_id)
	var rank := Sketchbook.rank(upgrade_id)
	if int(e["max"]) <= 1:
		return []
	if rank >= int(e["max"]):
		return [Sketchbook.short_value(upgrade_id, rank)]
	return [Sketchbook.short_value(upgrade_id, rank), Sketchbook.short_value(upgrade_id, rank + 1)]


func _draw() -> void:
	var e := Sketchbook.entry(upgrade_id)
	var max_rank := int(e["max"])
	var rank := Sketchbook.rank(upgrade_id)
	var cost := Sketchbook.cost(upgrade_id)
	var ink := Ink.PLAYER
	var dim := 1.0 if cost < 0 or cost <= Sketchbook.ink else 0.55
	var font := Ink.FONT
	draw_string(font, Vector2(14, 32), String(e["name"]), HORIZONTAL_ALIGNMENT_LEFT, size.x - 24, 23, Color(ink, 0.8 * dim))

	# The animated icon: it breathes from "now" to "next", so you see the upgrade grow.
	var t := _t + _seed * 0.01
	var grow := 0.5 - 0.5 * cos(fmod(t, 1.8) / 1.8 * TAU)
	var k := 0.86 + 0.2 * grow if cost >= 0 else 1.0
	var c := ICON_C
	# A cream sticker behind it, so the pencil picture reads on any page.
	Ink.disc(self, c, ICON_R * 1.3, Color(Pics.CREAM, 0.95 * dim))
	Ink.circle(self, c, ICON_R * 1.3, Color(Ink.DARK_INK, 0.5 * dim), 2.0, _seed + 9, 0.8)
	draw_set_transform(c, 0.0, Vector2(k, k))
	_icon(ICON_R, grow, Ink.boil_seed(_seed), k)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if dim < 1.0:
		Ink.disc(self, c, ICON_R * 1.3, Color(Ink.PAPER, 0.4))

	# Now → next.
	var nums := numbers()
	var x := 100.0
	if nums.size() == 2:
		var before := String(nums[0])
		draw_string(font, Vector2(x, 96), before, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(ink, 0.45 * dim))
		x += font.get_string_size(before, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x + 8
		Ink.stroke(self, PackedVector2Array([Vector2(x, 88), Vector2(x + 22, 88)]), Color(ink, 0.6 * dim), 2.5, _seed + 3, 0.3)
		Ink.stroke(self, PackedVector2Array([Vector2(x + 15, 81), Vector2(x + 23, 88), Vector2(x + 15, 95)]), Color(ink, 0.6 * dim), 2.5, _seed + 4, 0.3)
		x += 30
		draw_string(font, Vector2(x, 98), String(nums[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 32, Color(ink, dim))
	elif nums.size() == 1:
		draw_string(font, Vector2(x, 98), String(nums[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 32, ink)

	# Rank pips along the bottom.
	var step := 24.0 if max_rank <= 6 else 15.0
	var r := 8.0 if max_rank <= 6 else 5.5
	for i in max_rank:
		var pc := Vector2(20 + i * step, size.y - 22)
		if i < rank:
			Ink.disc(self, pc, r - 0.5, Color(ink, 0.9))
		Ink.circle(self, pc, r, Color(ink, 0.9 if i < rank else 0.4), 2.0, _seed + i, 1.0)

	# The price: an Ink drop and a number, or a tick once it's maxed.
	var right := Vector2(size.x - 16, size.y - 22)
	if cost < 0:
		Pics.tick(self, right + Vector2(-12, 0), 26.0, Color("2f9e57"), _seed + 7)
		return
	var price := Pics.group(cost)
	var pw := font.get_string_size(price, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x
	draw_string(font, Vector2(right.x - pw, right.y + 10), price, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(Ink.HIT, 0.9) if dim < 1.0 else ink)
	Pics.ink_drop(self, Vector2(right.x - pw - 14, right.y), 26.0, _seed + 8)


## Draws the upgrade's picture at the origin (the caller sets the transform). `g` (0..1)
## swings with the breathing, for the icons that move as well as grow.
func _icon(r: float, g: float, s: int, k := 1.0) -> void:
	if NOTE_FX.has(upgrade_id):
		NoteIcon.effect(self, NOTE_FX[upgrade_id], Vector2.ZERO, r, s)
		return
	var ink := Ink.DARK_INK
	match upgrade_id:
		"staff_aoe":
			Pics.blob(self, Vector2.ZERO, r * 0.55, Color("7a4fd0"), s)
			Ink.circle(self, Vector2.ZERO, r * (0.7 + 0.35 * g), Color("7a4fd0", 1.0 - g * 0.6), 2.5, s + 1, 0.8)
		"sword_cone":
			var half := 0.35 + 0.35 * g
			var fan := PackedVector2Array([Vector2(-r * 0.6, r * 0.4)])
			for i in 9:
				fan.append(Vector2(-r * 0.6, r * 0.4) + Vector2.from_angle(-PI * 0.25 - half + 2.0 * half * i / 8.0) * r * 1.4)
			Ink.fill(self, fan, Color("9fc6ef", 0.8))
			var edge := fan.duplicate()
			edge.append(fan[0])
			Ink.stroke(self, edge, ink, 2.5, s, 0.4)
		"bow_speed":
			var x := -r * 0.4 + r * 0.6 * g
			Ink.stroke(self, PackedVector2Array([Vector2(x - r * 0.7, 0), Vector2(x + r * 0.5, 0)]), ink, 3.0, s, 0.3)
			Ink.fill(self, PackedVector2Array([Vector2(x + r * 0.75, 0), Vector2(x + r * 0.4, -r * 0.22), Vector2(x + r * 0.4, r * 0.22)]), ink)
			for j in 3:
				var y := (j - 1) * r * 0.35
				Ink.stroke(self, PackedVector2Array([Vector2(x - r * 1.2, y), Vector2(x - r * 0.8, y)]), Color(ink, 0.5), 2.0, s + j, 0.3)
		"start_shavings":
			for i in 3:
				Pics.shaving(self, Vector2((i - 1) * r * 0.5, r * (0.25 - 0.2 * float(i == 1))), r * 0.85, -PI * 0.5 + (i - 1) * 0.5, s + i)
		"boss_extra_loot":
			Pics.chest(self, Vector2(0, r * 0.1), r * 0.95, g, s)
		"smudge_rate":
			for i in 7:
				var p := Vector2(Ink.rand_signed(_seed, i), Ink.rand_signed(_seed, i + 20)) * r * 0.6
				Ink.dot(self, p, r * (0.25 + 0.2 * Ink.rand01(_seed, i + 40)) * (0.8 + 0.4 * g), Color(0.3, 0.3, 0.38, 0.55))
		"loot_luck":
			for i in 4:
				var a := TAU * i / 4.0 + PI * 0.25 + g * 0.3
				Pics.heart(self, Vector2.from_angle(a) * r * 0.36, r * 0.75, Color("3fae5a"), s + i)
			Ink.stroke(self, PackedVector2Array([Vector2.ZERO, Vector2(r * 0.3, r * 0.6), Vector2(r * 0.2, r * 0.95)]), Color("2f7d3f"), 3.0, s + 5, 0.3)
		"upgrade_discount":
			var tag := PackedVector2Array([Vector2(-r * 0.8, 0), Vector2(-r * 0.35, -r * 0.5), Vector2(r * 0.85, -r * 0.5),
				Vector2(r * 0.85, r * 0.5), Vector2(-r * 0.35, r * 0.5)])
			Ink.fill(self, tag, Pics.TAG)
			var line := tag.duplicate()
			line.append(tag[0])
			Ink.stroke(self, line, ink, 2.5, s, 0.4)
			Ink.text(self, Vector2(r * 0.22, r * 0.3), "-%", int(r * 0.85), Ink.HIT)
		"seventh_slot":
			for i in 7:
				var p := Vector2.from_angle(-PI * 0.5 + TAU * i / 7.0) * r * 0.75
				if i == 6:
					Ink.disc(self, p, r * (0.16 + 0.1 * g), Color("e8b52e"))
				Ink.circle(self, p, r * 0.18, ink, 2.0, s + i, 0.3)
		"start_weapon":
			# The gift sets its own transform, so it's drawn in card space.
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			Pics.gift(self, ICON_C + Vector2(0, r * 0.15 * k), r * 1.3 * k, s, g)
		"ink_mult":
			Pics.ink_drop(self, Vector2(0, -r * 0.1), r * 1.4, s)
			Pics.ink_drop(self, Vector2(r * 0.7, r * 0.5), r * 0.6 * g, s + 1)
		_:
			Ink.circle(self, Vector2.ZERO, r * 0.7, ink, 2.5, s, 0.4)
