class_name StickFigure
extends Node2D
## A stick figure built from a skeleton of joints and drawn as wobbly ink.
##
## Animation is procedural: a walk cycle driven by `move_speed`, plus layered
## reactions (hit flinch, attack lunge, cheer, death cross-out, draw-in).
## Subclasses set the inputs and call `animate(delta)` every frame.
## The node's origin is at the figure's feet.

enum Gait { IDLE, SHAMBLE, SPRINT, STOMP, WALK }

const GAIT_BY_NAME := {
	"idle": Gait.IDLE, "shamble": Gait.SHAMBLE, "sprint": Gait.SPRINT, "stomp": Gait.STOMP,
}

# Look
static var crowd := 0 ## How many Scribbles are on the page (set by the Battlefield each frame).
var crowd_throttle := false ## Scribbles redraw less often in a big crowd; the Doodle never does.
## The part of the fight hidden under an open notebook screen, in the fight's coordinates (set by
## the Battlefield each frame; empty when none is open). Figures on the page (`on_page`) that are
## wholly under it only redraw every COVERED_EVERY frames: the paper shows them at a few percent.
static var cover := Rect2()
## The screen, in the fight's coordinates (set by the Battlefield each frame): figures on the page
## wholly outside it (still walking in) redraw as rarely as covered ones.
static var view := Rect2()
const COVERED_EVERY := 8
var on_page := false
const BONE_PARTS := ["torso", "arm", "arm", "leg", "leg"]
var height := 48.0
var ink_color := Ink.PLAYER
var line_width := 3.0
var gait: Gait = Gait.IDLE
var head_style := "face" ## "face" (eyes), "scribble", "block" (an eraser) or "custom" (a Doodle Studio drawing).
var custom_head: Array = [] ## The Doodle Studio strokes, when head_style is "custom" (see DoodleSkin).
var custom_parts: Dictionary = {} ## Doodle Studio drawings on the bones: "torso", "arm", "leg" + "keep", and "arm_0" / "arm_1" / "leg_0" / "leg_1" for one limb only.
var free_drawing: Array = [] ## A whole Doodle Studio drawing that replaces the stick figure.
var figure_seed := 0
var fall_angle := 0.5 ## How far the figure slumps when it dies, in radians.

# Animation inputs
var move_speed := 0.0 ## Current ground speed in px/s; drives the walk cycle.
var facing := 1.0 ## 1 = facing right, -1 = facing left.
var reveal := 1.0 ## 0..1, strokes are drawn in one after another.
## 0..1 while an eraser rubs the figure out from the top: strokes vanish in drawing order
## (head first, legs last), each from its start, so the eraser works down the figure.
var erased := 0.0
var hit_flash := 0.0 ## 1 on hit, fades out: red tint, flinch and squash.
var lunge := 0.0 ## 1 on attack, fades out: lean and reach forward.
var cheer := 0.0 ## 1 on celebrate, fades out: arms up and hop.
var dying := false
var death := 0.0 ## 0..1 once dying: crossed out, slumps and fades.

var _walk_phase := 0.0
var _legs_src: Array = [] ## The free drawing `_legs` was worked out for.
var _legs_n := -1
var _legs: Dictionary = {"legs": true} ## DoodleSkin.free_legs(free_drawing): added walking legs, if any.
var _time := 0.0
var _tilt := 0.0

# Skeleton, recomputed every frame in local coordinates (facing right).
var _hip := Vector2.ZERO
var _neck := Vector2.ZERO
var _head := Vector2.ZERO
var _head_r := 5.0
var _leg_a := PackedVector2Array()
var _leg_b := PackedVector2Array()
var _arm_a := PackedVector2Array()
var _arm_b := PackedVector2Array()


func _init() -> void:
	figure_seed = randi() % 100000
	_time = randf() * 10.0


func animate(delta: float) -> void:
	_time += delta
	var stride_len := height * (0.9 if gait == Gait.SPRINT else 0.55)
	_walk_phase += move_speed * delta / stride_len * PI
	hit_flash = move_toward(hit_flash, 0.0, delta * 5.0)
	lunge = move_toward(lunge, 0.0, delta * 4.0)
	cheer = move_toward(cheer, 0.0, delta * 0.7)
	if dying:
		death = minf(1.0, death + delta * 1.4)
	_compute_pose()
	var unseen := false
	if on_page:
		var box := Rect2(position + Vector2(-height * 1.3, -height * 1.7), Vector2(height * 2.6, height * 2.2))
		unseen = cover.encloses(box) or (view.has_area() and not view.intersects(box))
	if unseen:
		if (Engine.get_process_frames() + get_instance_id()) % COVERED_EVERY == 0:
			queue_redraw()
	elif not crowd_throttle or crowd < 16:
		queue_redraw()
	else:
		# In a big crowd each Scribble redraws its pose every 2nd or 3rd frame (staggered), like
		# hand animation "on twos". It still glides smoothly: only the pose updates less often.
		# One being hit or rubbed out redraws every frame, or on twos in a very big crowd.
		var every := 2 if crowd < 36 else 3
		if dying or hit_flash > 0.0:
			every = 1 if crowd < 36 else 2
		if every == 1 or (Engine.get_process_frames() + get_instance_id()) % every == 0:
			queue_redraw()


## Where the pen would be right now while the figure is drawn in (`reveal` < 1),
## in the parent's coordinates. Follows the same stroke order as `_draw`.
func reveal_tip() -> Vector2:
	var stage := clampf(reveal, 0.0, 1.0) * 6.0
	var tip: Vector2
	if stage < 1.0:
		var pts := Ink.trim(Ink.circle_points(_head, _head_r, Ink.boil_seed(figure_seed) + 1, 0.8), maxf(stage, 0.01))
		tip = pts[pts.size() - 1]
	else:
		var strokes: Array[PackedVector2Array] = [
			PackedVector2Array([_neck, _hip]), _arm_a, _arm_b, _leg_a, _leg_b,
		]
		var k := mini(int(stage) - 1, strokes.size() - 1)
		var pts := Ink.trim(strokes[k], maxf(stage - (k + 1), 0.01))
		tip = pts[pts.size() - 1]
	return position + Vector2(tip.x * facing, tip.y)


## Where the eraser's corner is while `erased` runs: the start of what is still left.
func erase_tip() -> Vector2:
	var strokes := _drawing_order()
	var stage := clampf(erased, 0.0, 1.0) * strokes.size()
	var k := mini(int(stage), strokes.size() - 1)
	var pts := Ink.trim(strokes[k], clampf(stage - k, 0.01, 1.0))
	var tip := pts[pts.size() - 1]
	return position + Vector2(tip.x * facing, tip.y)


## Every stroke of the figure in the order the pen draws it.
func _drawing_order() -> Array[PackedVector2Array]:
	return [Ink.circle_points(_head, _head_r, Ink.boil_seed(figure_seed) + 1, 0.8),
		PackedVector2Array([_neck, _hip]), _arm_a, _arm_b, _leg_a, _leg_b]


func _draw_erasing(col: Color, w: float, s: int) -> void:
	var strokes := _drawing_order()
	var stage := clampf(erased, 0.0, 1.0) * strokes.size()
	for k in strokes.size():
		var gone := clampf(stage - k, 0.0, 1.0)
		if gone >= 1.0:
			continue
		if k == 0 and head_style == "custom" and not custom_head.is_empty():
			# A drawn head fades out under the eraser instead of being rubbed along a path.
			DoodleSkin.draw_head(self, _head, _head_r, custom_head, Color(col, col.a * (1.0 - gone)), 0.0, s + 1)
			continue
		if k > 0:
			var part: String = BONE_PARTS[k - 1]
			var drawn := _bone_strokes(k - 1)
			if not drawn.is_empty():
				DoodleSkin.draw_part(self, strokes[k], part, drawn, Color(col, col.a * (1.0 - gone)), 0.0, _head_r, s + 40 + (k - 1) * 11)
				if not _keeps_line(k - 1):
					continue
		var pts := strokes[k]
		if gone > 0.0:
			# Keep only the end of the stroke the eraser hasn't reached yet.
			pts = pts.duplicate()
			pts.reverse()
			pts = Ink.trim(pts, 1.0 - gone)
			pts.reverse()
		Ink.stroke(self, pts, col, w, s + 1 if k == 0 else s + 10 + (k - 1) * 7, 0.8 if k == 0 else 1.1)
		if k == 0 and gone < 0.35 and head_style == "face":
			Ink.disc(self, _head + Vector2(_head_r * 0.2, -_head_r * 0.15), w * 0.45, col)
			Ink.disc(self, _head + Vector2(_head_r * 0.6, -_head_r * 0.15), w * 0.45, col)


## Bone `k`'s Studio strokes (0 the torso, 1-2 the arms, 3-4 the legs): the part's drawing, plus
## stickers stuck on just that arm or leg.
func _bone_strokes(k: int) -> Array:
	var own: Array = custom_parts.get(BONE_PARTS[k], [])
	var extra: Array = custom_parts.get("%s_%d" % [BONE_PARTS[k], (k - 1) % 2], []) if k > 0 else []
	return own if extra.is_empty() else own + extra


## True if bone `k`'s plain stick line shows (always, unless its drawing says otherwise).
func _keeps_line(k: int) -> bool:
	return (custom_parts.get(BONE_PARTS[k], []) as Array).is_empty() or bool(custom_parts.get("keep", {}).get(BONE_PARTS[k], true))


## Center of the torso, for aiming and hit tests.
func body_center() -> Vector2:
	return position + Vector2(0, -height * 0.5)


## The pose's bones in local coordinates (facing right), for placing Studio stickers on them:
## {"height", "head": centre, "head_r", "torso": [path], "arm": [path, path], "leg": [path, path]}.
func bones() -> Dictionary:
	return {"height": height, "head": _head, "head_r": _head_r, "torso": [PackedVector2Array([_neck, _hip])],
		"arm": [_arm_a, _arm_b], "leg": [_leg_a, _leg_b]}


func _compute_pose() -> void:
	var h := height
	var moving := clampf(move_speed / 30.0, 0.0, 1.0)
	var stride := 0.0
	var bob := 0.0
	var lean := 0.0
	var arm_swing := 0.0
	var arm_rest := 0.3
	match gait:
		Gait.SHAMBLE: # arms reaching forward, zombie-ish
			stride = 0.45; bob = 0.03; lean = 0.15; arm_swing = 0.25; arm_rest = 1.25
		Gait.SPRINT: # leaning, big pumping arms
			stride = 0.85; bob = 0.05; lean = 0.4; arm_swing = 1.1; arm_rest = 0.1
		Gait.STOMP: # short heavy steps
			stride = 0.35; bob = 0.07; lean = 0.08; arm_swing = 0.35; arm_rest = 0.55
		Gait.WALK: # the Doodle's own brisk walk
			stride = 0.55; bob = 0.04; lean = 0.12; arm_swing = 0.7; arm_rest = 0.2
	var p := _walk_phase
	var breathe := sin(_time * 2.4) * 0.012 * h * (1.0 - moving)
	var hop := absf(sin(_time * 9.0)) * 0.12 * h * clampf(cheer * 2.0, 0.0, 1.0)
	var cheer_pose := clampf(cheer * 3.0, 0.0, 1.0)

	_hip = Vector2(0, -0.46 * h - absf(sin(p)) * bob * h * moving - hop + breathe * 0.5)
	var body_lean := lean * moving + 0.45 * lunge - 0.5 * hit_flash
	var up := Vector2(sin(body_lean), -cos(body_lean))
	_neck = _hip + up * (0.33 * h) + Vector2(0, breathe)
	_head_r = 0.1 * h
	_head = _neck + up * (_head_r * 1.15)
	var shoulder := _hip.lerp(_neck, 0.88)

	var thigh := 0.24 * h
	var shin := 0.23 * h
	var upper := 0.18 * h
	var fore := 0.17 * h
	for side in 2:
		var off := PI * side
		var sgn := 1.0 if side == 0 else -1.0
		# Legs: swing from the hip. The knee bends (foot lifted) while the leg swings
		# forward, and the leg is straight while it pushes back on the ground, so the
		# figure walks the way it faces.
		var leg_a1 := sin(p + off) * stride * moving + 0.14 * sgn * (1.0 - moving)
		var knee_bend := -maxf(0.0, cos(p + off)) * 0.9 * moving - 0.3 * lunge
		var leg := _limb(_hip, leg_a1, knee_bend, thigh, shin)
		# Arms swing opposite to the legs.
		var rest := arm_rest if gait != Gait.IDLE else 0.3 * sgn
		var arm_a1 := sin(p + off + PI) * arm_swing * moving + rest + sin(_time * 2.4 + side) * 0.05
		var elbow := 0.5
		arm_a1 = lerpf(arm_a1, 1.7, lunge)
		elbow = lerpf(elbow, 0.1, lunge)
		arm_a1 = lerp_angle(arm_a1, 2.6 * sgn, cheer_pose)
		elbow = lerpf(elbow, 0.3 * sgn, cheer_pose)
		arm_a1 += sin(_time * 30.0 + side * 2.0) * 0.6 * hit_flash
		var arm := _limb(shoulder, arm_a1, elbow, upper, fore)
		if side == 0:
			_leg_a = leg
			_arm_a = arm
		else:
			_leg_b = leg
			_arm_b = arm
	_tilt = -fall_angle * death


## Two-bone limb. Angles are measured from straight down; positive points forward.
func _limb(root: Vector2, angle1: float, bend: float, len1: float, len2: float) -> PackedVector2Array:
	var mid := root + Vector2(sin(angle1), cos(angle1)) * len1
	var angle2 := angle1 + bend
	var end := mid + Vector2(sin(angle2), cos(angle2)) * len2
	return PackedVector2Array([root, mid, end])


func _draw() -> void:
	if reveal <= 0.0:
		return
	# Pencil-smudge shadow under the feet.
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.32))
	Ink.disc(self, Vector2.ZERO, height * 0.24, Color(0.2, 0.2, 0.3, 0.12 * reveal * (1.0 - death)))

	var sx := 1.0 + 0.14 * hit_flash
	draw_set_transform(Vector2.ZERO, _tilt * facing, Vector2(facing * sx, 1.0 / sx))
	var col := ink_color.lerp(Ink.HIT, hit_flash * 0.8)
	col.a *= 1.0 - smoothstep(0.45, 1.0, death)
	var s := Ink.boil_seed(figure_seed)
	var w := line_width
	var steps := 6.0

	var t := clampf(reveal * steps, 0.0, 1.0)
	if not free_drawing.is_empty():
		_draw_free(col)
		return
	if erased > 0.0:
		_draw_erasing(col, w, s)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	if head_style == "custom" and not custom_head.is_empty():
		DoodleSkin.draw_head(self, _head, _head_r, custom_head, col, hit_flash, s + 1, t)
	elif head_style == "block":
		_draw_block_head(col, w, s, t)
	elif head_style in ["square", "note", "fold"]:
		_draw_shape_head(col, w, s, t)
	else:
		Ink.circle(self, _head, _head_r, col, w, s + 1, 0.8, t)
	if t >= 1.0:
		if head_style == "scribble":
			Ink.scribble_fill(self, _head, _head_r * 0.75, col, maxf(1.2, w * 0.55), s + 2)
		elif head_style == "divide":
			# A ÷ sign for a face.
			var r := _head_r * 0.78
			Ink.stroke(self, PackedVector2Array([_head + Vector2(-r, 0), _head + Vector2(r, 0)]), col, maxf(2.0, w * 0.8), s + 2, 0.3)
			Ink.disc(self, _head + Vector2(0, -r * 0.62), maxf(1.8, w * 0.6), col)
			Ink.disc(self, _head + Vector2(0, r * 0.62), maxf(1.8, w * 0.6), col)
		elif head_style == "drip":
			# A coffee-soaked head with a drip running off it.
			Ink.scribble_fill(self, _head, _head_r * 0.7, Color(col, col.a * 0.6), maxf(1.2, w * 0.5), s + 2)
			var drip := _head + Vector2(-_head_r * 0.6, _head_r * 0.8)
			Ink.stroke(self, PackedVector2Array([drip, drip + Vector2(-1, _head_r * 0.7)]), col, w * 0.8, s + 3, 0.3)
			Ink.disc(self, drip + Vector2(-1, _head_r * 0.85), w * 0.9, col)
		elif head_style == "face":
			Ink.disc(self, _head + Vector2(_head_r * 0.2, -_head_r * 0.15), w * 0.45, col)
			Ink.disc(self, _head + Vector2(_head_r * 0.6, -_head_r * 0.15), w * 0.45, col)
	var strokes: Array[PackedVector2Array] = [
		PackedVector2Array([_neck, _hip]), _arm_a, _arm_b, _leg_a, _leg_b,
	]
	# A drawn torso (a coat, armour...) goes over the arms, so its chest details show at fight size.
	var order := [1, 2, 0, 3, 4] if not _bone_strokes(0).is_empty() else [0, 1, 2, 3, 4]
	for k: int in order:
		var tk := clampf(reveal * steps - (k + 1), 0.0, 1.0)
		var drawn := _bone_strokes(k)
		if _keeps_line(k):
			Ink.stroke(self, strokes[k], col, w, s + 10 + k * 7, 1.1, tk)
		if not drawn.is_empty():
			DoodleSkin.draw_part(self, strokes[k], BONE_PARTS[k], drawn, col, hit_flash, _head_r, s + 40 + k * 11, tk)

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if dying:
		_draw_cross_out(s)


## A whole free drawing (Doodle Studio "Draw anything") moving as one piece: it hops and sways
## when walking, breathes when idle, leans into attacks and hops when cheering. The hit squash,
## facing flip and death tilt come from the transform already set in _draw.
func _draw_free(col: Color) -> void:
	if not is_same(_legs_src, free_drawing) or _legs_n != free_drawing.size():
		_legs_src = free_drawing
		_legs_n = free_drawing.size()
		_legs = DoodleSkin.free_legs(free_drawing)
	var walker := not bool(_legs.get("legs", true))
	var moving := clampf(move_speed / 30.0, 0.0, 1.0)
	# A drawing with legs of its own hops along; one without walks on little added legs instead.
	var hop := absf(sin(_walk_phase)) * (0.025 if walker else 0.07) * height * moving \
		+ absf(sin(_time * 9.0)) * 0.12 * height * clampf(cheer * 2.0, 0.0, 1.0)
	var sway := sin(_walk_phase) * (0.03 if walker else 0.09) * moving + 0.3 * lunge - 0.25 * hit_flash
	var breathe := 1.0 + sin(_time * 2.4) * 0.02 * (1.0 - moving)
	var sx := 1.0 + 0.14 * hit_flash
	var fade := 1.0 - clampf(erased, 0.0, 1.0)
	var lift := 0.0
	if walker:
		var half := height * 0.5
		lift = maxf(0.0, float(_legs["bottom"]) - (1.0 - DoodleSkin.LEG_ROOM)) * half
		_draw_free_legs(Color(col, col.a * fade), half, lift, hop)
	draw_set_transform(Vector2(0, -hop - lift), _tilt * facing + sway * facing, Vector2(facing * sx, breathe / sx))
	DoodleSkin.draw_free(self, Vector2.ZERO, height, free_drawing, Color(col, col.a * fade), hit_flash,
		Ink.boil_seed(figure_seed), clampf(reveal * 1.2, 0.0, 1.0))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if dying:
		_draw_cross_out(Ink.boil_seed(figure_seed))


## Works the added walking legs out again (after a free drawing was edited in place).
func redo_legs() -> void:
	_legs_n = -1


## Two walking legs under a free drawing that has none: from under its bottom (raised by
## `lift` and `hop` pixels) to the ground, stepping with the walk cycle so it doesn't slide.
func _draw_free_legs(col: Color, half: float, lift: float, hop: float) -> void:
	var t := clampf(reveal * 1.2 - 0.2, 0.0, 1.0) # Drawn in last, after the body.
	if t <= 0.0:
		return
	var hip_y := -half + float(_legs["bottom"]) * half - lift - hop
	var mid := (float(_legs["x0"]) + float(_legs["x1"])) * 0.5 * half
	var spread := clampf((float(_legs["x1"]) - float(_legs["x0"])) * 0.25, 0.08, 0.2) * half
	var moving := clampf(move_speed / 30.0, 0.0, 1.0)
	var stride := 0.16 * height * moving
	var s := Ink.boil_seed(figure_seed) + 300
	for k in 2:
		var ph := _walk_phase + PI * k
		var hip := Vector2((mid + spread * (1 if k == 0 else -1)) * facing, hip_y)
		var foot := Vector2(hip.x + sin(ph) * stride * facing, -maxf(0.0, cos(ph)) * 0.06 * height * moving)
		var knee := hip.lerp(foot, 0.5) + Vector2(facing * 0.05 * height * (0.4 + 0.6 * maxf(0.0, cos(ph)) * moving), 0)
		Ink.stroke(self, PackedVector2Array([hip, knee, foot]), col, line_width, s + k * 7, 0.4, t)
		Ink.stroke(self, PackedVector2Array([foot, foot + Vector2(facing * 0.06 * height, 0)]), col, line_width, s + k * 7 + 3, 0.3, t)


## Square, sticky-note and folded-paper heads for the world Scribbles.
func _draw_shape_head(col: Color, w: float, s: int, t: float) -> void:
	var r := _head_r * 1.15
	var c := _head
	match head_style:
		"square":
			# A little ruler end: a box with tick marks.
			var box := PackedVector2Array([c + Vector2(-r, -r), c + Vector2(r, -r), c + Vector2(r, r), c + Vector2(-r, r), c + Vector2(-r, -r)])
			Ink.stroke(self, box, col, w, s + 1, 0.8, t)
			if t >= 1.0:
				for i in 3:
					var y := -r + r * 0.5 * (i + 1)
					Ink.stroke(self, PackedVector2Array([c + Vector2(r, y), c + Vector2(r - r * (0.7 if i == 1 else 0.4), y)]), col, w * 0.6, s + 4 + i, 0.3)
				Ink.disc(self, c + Vector2(-r * 0.2, -r * 0.1), w * 0.45, col)
		"note":
			var box := PackedVector2Array([c + Vector2(-r, -r), c + Vector2(r, -r), c + Vector2(r, r * 0.4), c + Vector2(r * 0.4, r), c + Vector2(-r, r), c + Vector2(-r, -r)])
			Ink.fill(self, box.slice(0, 5), Color("#ffe873", col.a * t))
			Ink.stroke(self, box, col, w, s + 1, 0.8, t)
			if t >= 1.0:
				Ink.stroke(self, PackedVector2Array([c + Vector2(r, r * 0.4), c + Vector2(r * 0.4, r * 0.4), c + Vector2(r * 0.4, r)]), col, w * 0.6, s + 4, 0.3)
				Ink.scribble_fill(self, c + Vector2(-r * 0.1, -r * 0.2), r * 0.4, col, maxf(1.2, w * 0.5), s + 2)
		"fold":
			# A paper triangle, folded down the middle.
			var tri := PackedVector2Array([c + Vector2(0, -r * 1.2), c + Vector2(r * 1.1, r * 0.8), c + Vector2(-r * 1.1, r * 0.8), c + Vector2(0, -r * 1.2)])
			Ink.fill(self, tri.slice(0, 3), Color(col, 0.18 * col.a * t))
			Ink.stroke(self, tri, col, w, s + 1, 0.8, t)
			if t >= 1.0:
				Ink.stroke(self, PackedVector2Array([c + Vector2(0, -r * 1.2), c + Vector2(0, r * 0.8)]), col, w * 0.6, s + 4, 0.3)
				Ink.disc(self, c + Vector2(r * 0.35, r * 0.15), w * 0.45, col)


## A chunky eraser block for a head, with a worn edge and angry eyes.
func _draw_block_head(col: Color, w: float, s: int, t: float) -> void:
	var r := _head_r * 1.5
	var c := _head + Vector2(0, -r * 0.3)
	var box := PackedVector2Array([c + Vector2(-r, -r * 0.7), c + Vector2(r, -r * 0.7), c + Vector2(r, r * 0.7),
		c + Vector2(-r, r * 0.7), c + Vector2(-r, -r * 0.7)])
	Ink.fill(self, box.slice(0, 4), Color(col, 0.25 * col.a * t))
	Ink.stroke(self, box, col, w, s + 1, 1.5, t)
	if t >= 1.0:
		Ink.stroke(self, PackedVector2Array([c + Vector2(-r, r * 0.2), c + Vector2(r, r * 0.2)]), col, w * 0.6, s + 4, 1.0)
		Ink.stroke(self, PackedVector2Array([c + Vector2(r * 0.05, -r * 0.45), c + Vector2(r * 0.4, -r * 0.25)]), col, w * 0.7, s + 5, 0.5)
		Ink.stroke(self, PackedVector2Array([c + Vector2(r * 0.85, -r * 0.45), c + Vector2(r * 0.55, -r * 0.25)]), col, w * 0.7, s + 6, 0.5)


## Two quick red-pen strokes that cross the figure out.
func _draw_cross_out(s: int) -> void:
	var pen := Color(Ink.HIT, 0.9 * (1.0 - smoothstep(0.7, 1.0, death)))
	var a := Vector2(-0.35, -0.95) * height
	var b := Vector2(0.35, -0.05) * height
	var c := Vector2(0.35, -0.95) * height
	var d := Vector2(-0.35, -0.05) * height
	Ink.stroke(self, PackedVector2Array([a, b]), pen, line_width + 0.5, s + 50, 2.0, clampf(death * 4.0, 0.0, 1.0))
	Ink.stroke(self, PackedVector2Array([c, d]), pen, line_width + 0.5, s + 60, 2.0, clampf(death * 4.0 - 1.0, 0.0, 1.0))
