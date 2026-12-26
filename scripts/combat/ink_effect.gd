class_name InkEffect
extends Node2D
## Short-lived ink effects: splats, sword slashes, staff blasts and damage numbers.

enum Kind { SPLAT, SLASH, BLAST, TEXT, ZAP, BEAM, PULSE, CRIT, FLAME, CLICK, SELECT, NUMBER, ERASE, SMUDGE }

## Comic words over a crit's burst.
const CRIT_WORDS := ["POW!", "CRIT!", "BAM!", "WHAM!"]

var kind: Kind = Kind.SPLAT
var duration := 0.5
var color := Color.BLACK
var size := 10.0
var direction := Vector2.RIGHT
var spread := 0.5
var label := ""
var value := 0.0 ## NUMBER: the damage shown; more hits on the same Scribble add up here.
var source_id := 0 ## NUMBER: instance id of the Scribble it belongs to (0 = none).
var _life := 0.0
var _seed := 0
var _bump := 0.0 ## NUMBER: a little re-pop when another hit is added.


func _ready() -> void:
	_seed = randi() % 100000
	if kind == Kind.SPLAT:
		scale = Vector2.ONE * 0.05


func _process(delta: float) -> void:
	_life += delta
	if _life >= duration:
		queue_free()
		return
	var t := _life / duration
	# Stains and damage numbers are drawn once, then only moved, scaled and faded: redrawing
	# a hundred of them every frame was a big part of the lag in busy fights.
	if kind == Kind.SPLAT:
		scale = Vector2.ONE * clampf(_life / 0.08, 0.05, 1.0)
		modulate.a = 1.0 - t
		return
	if kind == Kind.TEXT:
		position.y -= 45.0 * delta
		modulate.a = 1.0 - t * t
		return
	if kind == Kind.NUMBER:
		# Pops in, wobbles like a hand-written number shaken loose, floats up, fades.
		position.y -= 38.0 * delta
		_bump = move_toward(_bump, 0.0, delta * 5.0)
		scale = Vector2.ONE * (lerpf(1.45, 1.0, clampf(_life / 0.1, 0.0, 1.0)) + 0.3 * _bump)
		rotation = sin(_life * 20.0 + _seed) * 0.13 * (1.0 - t)
		modulate.a = 1.0 - smoothstep(0.55, 1.0, t)
		return
	if kind == Kind.SMUDGE:
		modulate.a = clampf(_life / 0.05, 0.0, 1.0) * (1.0 - t)
		return
	if kind == Kind.CRIT:
		position.y -= 22.0 * delta
	queue_redraw()


## NUMBER: one more hit on the same Scribble. The number grows instead of a new one stacking up.
func add_hit(amount: float) -> void:
	value += amount
	label = str(SaveFile.count(ceil(value)))
	_life = minf(_life, 0.15)
	_bump = 1.0
	queue_redraw()


func age() -> float:
	return _life


func _draw() -> void:
	var t := _life / duration
	match kind:
		Kind.SPLAT:
			# Pops in fast (scale), then slowly fades (modulate): the page gets messier as you fight.
			var c := Color(color, 0.5)
			Ink.dot(self, Vector2.ZERO, size, c)
			for i in 6:
				var a := Ink.rand01(_seed, i) * TAU
				var d := size * (1.1 + Ink.rand01(_seed, i + 10) * 1.2)
				Ink.dot(self, Vector2.from_angle(a) * d, size * (0.15 + Ink.rand01(_seed, i + 20) * 0.3), c)
		Kind.SLASH:
			# A highlighter wedge sweeping across the swing, edged with an ink arc.
			var base := direction.angle()
			var sweep := clampf(t * 3.0, 0.0, 1.0)
			var fade := 1.0 - t
			var wedge := PackedVector2Array([Vector2.ZERO])
			var arc := PackedVector2Array()
			for j in 13:
				var a := base - spread + 2.0 * spread * sweep * j / 12.0
				wedge.append(Vector2.from_angle(a) * size)
				arc.append(Vector2.from_angle(a) * size)
			if sweep > 0.05:
				Ink.fill(self, wedge, Color(color, 0.22 * fade))
				Ink.glow(self, arc, color, 4.0, 1.4 * fade)
				Ink.stroke(self, arc, Color(Ink.PLAYER, 0.9 * fade), 2.4, _seed, 1.5)
				var inner := PackedVector2Array()
				for p in arc:
					inner.append(p * 0.82)
				Ink.stroke(self, inner, Color(Ink.PLAYER, 0.5 * fade), 1.6, _seed + 9, 1.5)
		Kind.BLAST:
			var r := size * (1.0 - pow(1.0 - t, 3.0))
			var halo := r * 1.2 # A soft burst of the rarity color instead of a flat disc.
			draw_texture_rect(Ink.soft_brush(), Rect2(-Vector2(halo, halo), Vector2(halo, halo) * 2.0), false, Color(color, 0.5 * (1.0 - t)))
			Ink.circle(self, Vector2.ZERO, r, Color(Ink.PLAYER, 1.0 - t), 2.5, Ink.boil_seed(_seed), 3.0)
			Ink.circle(self, Vector2.ZERO, r * 0.7, Color(color, 1.0 - t), 2.0, Ink.boil_seed(_seed + 1), 4.0)
		Kind.CRIT:
			# A crit: a comic "pow" burst in gold behind a big number that pops in with a
			# little overshoot, tilted, with a quick pen stroke under it.
			var pop := clampf(_life / 0.14, 0.0, 1.0)
			var zoom := lerpf(1.7, 1.0, pop) + 0.12 * sin(pop * PI)
			var fade := 1.0 - smoothstep(0.6, 1.0, t)
			var tilt := (Ink.rand01(_seed, 1) - 0.5) * 0.45
			draw_set_transform(Vector2.ZERO, tilt, Vector2.ONE * zoom)
			var burst := PackedVector2Array()
			var spikes := 9
			var br := size * 1.05 * (0.85 + 0.15 * pop)
			for i in spikes * 2:
				var a := TAU * i / (spikes * 2) + Ink.rand01(_seed, 2) * 0.5
				var r := br * (1.0 if i % 2 == 0 else 0.55) * (0.9 + 0.2 * Ink.rand01(_seed, 10 + i))
				burst.append(Vector2.from_angle(a) * r + Vector2(0, -size * 0.3))
			if _life < 0.05:
				# The impact frame (about 3 frames): a solid ink star before the gold, like a comic panel's
				# hit. It does the job hit-stop used to, without ever freezing the game.
				draw_colored_polygon(burst, Ink.PLAYER)
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
				return
			draw_colored_polygon(burst, Color("ffd23f", 0.9 * fade))
			Ink.line(self, burst + PackedVector2Array([burst[0]]), Color(Ink.PLAYER, 0.8 * fade), 2.0)
			var word: String = CRIT_WORDS[_seed % CRIT_WORDS.size()]
			var ws := int(size * 0.6)
			var ww := Ink.FONT.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, ws).x
			var wat := Vector2(-ww * 0.5 + size * 0.25, -size * 1.0)
			draw_string_outline(Ink.FONT, wat, word, HORIZONTAL_ALIGNMENT_LEFT, -1, ws, 5, Color(Ink.DARK_INK, fade))
			draw_string(Ink.FONT, wat, word, HORIZONTAL_ALIGNMENT_LEFT, -1, ws, Color("fff3c4", fade))
			var w := Ink.FONT.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, int(size)).x
			var at := Vector2(-w * 0.5, size * 0.05)
			draw_string_outline(Ink.FONT, at, label, HORIZONTAL_ALIGNMENT_LEFT, -1, int(size), 7, Color("fff3c4", fade))
			draw_string(Ink.FONT, at, label, HORIZONTAL_ALIGNMENT_LEFT, -1, int(size), Color(color, fade))
			var under := clampf((_life - 0.08) / 0.12, 0.0, 1.0)
			if under > 0.0:
				draw_line(at + Vector2(0, 7), at + Vector2(w * under, 9), Color(color, 0.9 * fade), 3.0, true)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		Kind.TEXT:
			Ink.text(self, Vector2.ZERO, label, int(size) if size > 12.0 else 26, color)
		Kind.NUMBER:
			# Drawn once (and again only when a hit is added); centered so it wobbles round its middle.
			var fs := int(size)
			var w := Ink.FONT.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			var at := Vector2(-w * 0.5, size * 0.32)
			# A paper-colored halo from 4 offset copies, not draw_string_outline: outlined glyphs live in
			# another font texture, and switching textures per number breaks the draw-call batching.
			for off in [Vector2(-1.5, -1.5), Vector2(1.5, -1.5), Vector2(-1.5, 1.5), Vector2(1.5, 1.5)]:
				draw_string(Ink.FONT, at + off, label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(Ink.PAPER, 0.85))
			draw_string(Ink.FONT, at, label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)
		Kind.ERASE:
			# Rubbed out: a quick pencil scribble scrubs over the Scribble (`size` = its height)
			# while pink eraser crumbs flick off and fall.
			var fade := 1.0 - smoothstep(0.4, 1.0, t)
			var scrub := clampf(t / 0.3, 0.0, 1.0)
			var zig := PackedVector2Array()
			var n := 8
			for j in int(n * scrub) + 1:
				var y := size * (-0.42 + 0.84 * j / n)
				var x := size * 0.26 * (1.0 if j % 2 == 0 else -1.0) + Ink.rand_signed(_seed, j) * size * 0.06
				zig.append(Vector2(x, y))
			Ink.line(self, zig, Color(Ink.PENCIL, 0.7 * fade), 2.0)
			for j in 8:
				var a := -PI * 0.5 + Ink.rand_signed(_seed, 30 + j) * 1.6
				var v := Vector2.from_angle(a) * (90.0 + 110.0 * Ink.rand01(_seed, 40 + j))
				var p := v * _life + Vector2(0, 420.0 * _life * _life) + Vector2(Ink.rand_signed(_seed, 50 + j) * size * 0.25, 0)
				var c := Color("e79aa4") if j % 3 != 0 else Color(Ink.PENCIL, 1.0)
				var tail := v.normalized() * 3.5
				Ink.line(self, PackedVector2Array([p - tail, p + tail]), Color(c, fade), 3.6)
		Kind.SMUDGE:
			# A graphite smear rubbed along the hit, drawn once, then only faded (see _process).
			# Dots only: mixing dots and lines in one item breaks the draw-call batching.
			var along := direction.normalized() if direction != Vector2.ZERO else Vector2.RIGHT
			var c := Color(Ink.PENCIL, 0.3)
			for j in 7:
				var p := along * (j * size * 0.3) + along.orthogonal() * Ink.rand_signed(_seed, j) * size * 0.25
				Ink.dot(self, p, size * (0.6 - j * 0.06), c)
		Kind.BEAM:
			# A highlighter stripe out along `direction`, thinning as it fades.
			var pts := PackedVector2Array([Vector2.ZERO, direction])
			Ink.glow(self, pts, color, size, 1.4 * (1.0 - t))
			draw_line(Vector2.ZERO, direction, Color(color, 0.55 * (1.0 - t)), size * (1.0 - t * 0.6))
			draw_line(Vector2.ZERO, direction, Color(Ink.PLAYER, 0.6 * (1.0 - t)), 1.6)
		Kind.PULSE:
			# A ring that swells out to the aura's edge.
			var r := size * (0.3 + 0.7 * (1.0 - pow(1.0 - t, 2.0)))
			Ink.disc(self, Vector2.ZERO, r, Color(color, 0.12 * (1.0 - t)))
			Ink.circle(self, Vector2.ZERO, r, Color(color.darkened(0.2), 0.8 * (1.0 - t)), 3.0, Ink.boil_seed(_seed), 3.0)
		Kind.FLAME:
			# A spray of flame puffs blowing out along the cone, growing and fading as they go.
			var base := direction.angle()
			var hot := Color("ffd84a") if color.r > color.b else Color("eaf6ff")
			for j in 9:
				var k := float(j) / 8.0
				var d := size * (0.15 + 0.85 * k) * (0.55 + 0.45 * t)
				var a := base + Ink.rand_signed(_seed, j) * spread * 0.8
				var r := (6.0 + 14.0 * k) * (0.7 + 0.5 * t)
				var c := hot.lerp(color, k)
				Ink.dot(self, Vector2.from_angle(a) * d, r, Color(c, (0.85 - 0.5 * k) * (1.0 - t)))
		Kind.CLICK:
			# A mouse click: two quick rings popping out, and the arrow cursor tapping down.
			for j in 2:
				var k := clampf(t * 1.6 - j * 0.35, 0.0, 1.0)
				if k > 0.0 and k < 1.0:
					Ink.circle(self, Vector2.ZERO, size * (0.3 + 0.9 * k), Color(color, 0.85 * (1.0 - k)), 2.4, Ink.boil_seed(_seed + j), 1.0)
			var press := 3.0 * (1.0 - absf(t * 2.0 - 1.0))
			var a := clampf(1.6 - t * 1.6, 0.0, 1.0)
			var tip := Vector2(4, 4 + press)
			var arrow := PackedVector2Array([tip, tip + Vector2(0, 22), tip + Vector2(6, 17), tip + Vector2(10, 26), tip + Vector2(14, 24),
				tip + Vector2(10, 15), tip + Vector2(17, 15), tip])
			draw_colored_polygon(arrow, Color(1, 1, 1, a))
			draw_polyline(arrow, Color(0.05, 0.05, 0.08, a), 1.6)
		Kind.SELECT:
			# A selection box (`direction` = half its size): blue tint and marching ants.
			var a := 1.0 - t * t
			var r := Rect2(-direction, direction * 2.0)
			draw_rect(r, Color(color, 0.16 * a))
			var march := fmod(_life * 40.0, 12.0)
			var corners := [r.position, r.position + Vector2(r.size.x, 0), r.end, r.position + Vector2(0, r.size.y)]
			for k in 4:
				var p0: Vector2 = corners[k]
				var p1: Vector2 = corners[(k + 1) % 4]
				var length := p0.distance_to(p1)
				var d := march
				while d < length:
					draw_line(p0.lerp(p1, d / length), p0.lerp(p1, minf(d + 7.0, length) / length), Color(color.darkened(0.3), 0.9 * a), 2.2)
					d += 13.0
			if label != "":
				Ink.text(self, r.position + Vector2(r.size.x * 0.5, -10), label, 26, Color(color.darkened(0.35), a))
		Kind.ZAP:
			# A highlighter zig-zag from here to `direction` (the other end, relative).
			var n := maxi(6, int(direction.length() / 45.0)) # long bolts from the sky get more zig-zags
			var pts := PackedVector2Array()
			var side := direction.orthogonal().normalized()
			for j in n + 1:
				var off := 0.0 if j == 0 or j == n else (Ink.rand_signed(_seed, j) * clampf(direction.length() * 0.06, 12.0, 26.0))
				pts.append(direction * (float(j) / n) + side * off)
			Ink.glow(self, pts, color, 3.0, 1.2 * (1.0 - t))
			Ink.line(self, pts, Color(color.darkened(0.3), 1.0 - t), 2.2)
