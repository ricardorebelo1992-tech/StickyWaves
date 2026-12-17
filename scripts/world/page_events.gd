class_name PageEvents
extends Node2D
## Page events: about one page in four gets a twist (`page_events` in balance.json).
##   ink_rain:      shadows appear, then blots drop on them; they hurt the Doodle and Scribbles.
##   windy:         every shot drifts with the wind (`wind`, read by projectiles and enemy shots).
##   coffee:        coffee puddles slow down anyone walking through them (`slow_at`).
##   lights_out:    only a circle around the Doodle is lit.
##   double_elites: two Elites lead the page (set up by the Battlefield's spawn queue).
## This node draws what's above the fight (falling blots, wind streaks, the dark); `ground`, a
## child of the stains layer, draws what's on the paper (puddles, drop shadows).

var bf: Battlefield
var id := ""
var def: Dictionary = {}
var wind := Vector2.ZERO
var ground: Node2D
var _puddles: Array[Dictionary] = [] ## {pos, r, seed}
var _drops: Array[Dictionary] = [] ## {pos, t}: an ink blot on its way down
var _drop_timer := 0.0
var _time := 0.0


func _init(battlefield: Battlefield, ground_layer: Node2D) -> void:
	bf = battlefield
	z_index = 20
	ground = Node2D.new()
	ground.draw.connect(_draw_ground)
	ground_layer.add_child(ground)


static func defs() -> Dictionary:
	return Balance.section("page_events").get("events", {})


## Rolls this page's event ("" for none). Boss pages and the first pages never get one.
## With `always`, a page always gets one (a Challenge Page).
static func roll(at_line: int, always := false) -> String:
	var cfg := Balance.section("page_events")
	if not always and (at_line < int(cfg.get("first_line", 3)) or randf() >= float(cfg.get("chance", 0.25))):
		return ""
	var pool: Array[String] = []
	var total := 0.0
	for k: String in defs():
		if at_line >= int(defs()[k].get("first_line", 1)):
			pool.append(k)
			total += float(defs()[k].get("weight", 1.0))
	var r := randf() * total
	for k in pool:
		r -= float(defs()[k].get("weight", 1.0))
		if r <= 0.0:
			return k
	return "" if pool.is_empty() else pool[-1]


func start(event_id: String) -> void:
	stop()
	id = event_id
	def = defs().get(id, {})
	_time = 0.0
	match id:
		"windy":
			wind = Vector2.from_angle(randf() * TAU) * float(def.get("wind", 90.0))
		"coffee":
			var r := bf.play_rect.grow(-80.0)
			for i in int(def.get("puddles", 3)):
				# Not right on top of the Doodle, so the page doesn't start in a puddle.
				var p := Vector2.ZERO
				for _try in 12:
					p = Vector2(randf_range(r.position.x, r.end.x), randf_range(r.position.y, r.end.y))
					if p.distance_to(bf.player.position) > 170.0:
						break
				_puddles.append({"pos": p, "r": float(def.get("radius", 95.0)) * randf_range(0.8, 1.2), "seed": randi() % 1000})
	ground.queue_redraw()
	queue_redraw()


func stop() -> void:
	id = ""
	def = {}
	wind = Vector2.ZERO
	_puddles.clear()
	_drops.clear()
	ground.queue_redraw()
	queue_redraw()


## How fast something at `pos` can walk (1 = normal; less in a coffee puddle).
func slow_at(pos: Vector2) -> float:
	for p in _puddles:
		if pos.distance_to(p["pos"]) < float(p["r"]):
			return 1.0 - float(def.get("slow", 0.45))
	return 1.0


func _process(delta: float) -> void:
	if id == "":
		return
	_time += delta
	if id == "ink_rain" and bf.combat_active():
		_drop_timer -= delta
		if _drop_timer <= 0.0:
			_drop_timer = float(def.get("interval", 1.1)) * randf_range(0.7, 1.3)
			# Most blots aim near the Doodle, so it has to keep moving.
			var near := bf.player.position + Vector2(randf_range(-220, 220), randf_range(-260, 200))
			var anywhere := Vector2(randf_range(bf.play_rect.position.x, bf.play_rect.end.x), randf_range(bf.play_rect.position.y, bf.play_rect.end.y))
			_drops.append({"pos": near if randf() < 0.65 else anywhere, "t": 0.0})
		var warn := float(def.get("warn", 1.0))
		for d in _drops.duplicate():
			d["t"] = float(d["t"]) + delta
			if float(d["t"]) >= warn:
				_drops.erase(d)
				_land(d["pos"])
		ground.queue_redraw()
	if id in ["windy", "lights_out", "ink_rain"]:
		queue_redraw()


func _land(pos: Vector2) -> void:
	var r := float(def.get("radius", 46.0))
	bf.spawn_splat(pos, Ink.PLAYER, r * 0.45)
	Audio.play("splat")
	if bf.player.position.distance_to(pos) < r + 8.0:
		bf.hurt_player(GameState.max_hp * float(def.get("damage_pct", 0.08)), "ink_rain")
	for e in bf.enemies_near(pos, r):
		e.take_hit(e.max_hp * float(def.get("enemy_damage_pct", 0.35)), Vector2.DOWN, 40.0)


func _draw_ground() -> void:
	for p in _puddles:
		var c: Vector2 = p["pos"]
		var r := float(p["r"])
		var s := int(p["seed"])
		# A coffee puddle: a brown blob with a darker rim and a couple of splashes.
		Ink.disc(ground, c, r, Color("8a5a2b", 0.28))
		Ink.disc(ground, c + Vector2(r * 0.15, -r * 0.1), r * 0.7, Color("8a5a2b", 0.16))
		Ink.circle(ground, c, r, Color("6b4220", 0.45), 2.5, s, 6.0)
		for i in 3:
			var a := Ink.rand01(s, i) * TAU
			Ink.disc(ground, c + Vector2.from_angle(a) * r * (1.15 + 0.2 * Ink.rand01(s, i + 5)), r * 0.09, Color("8a5a2b", 0.3))
	var warn := float(def.get("warn", 1.0))
	for d in _drops:
		# The blot's shadow grows as it falls.
		var k := clampf(float(d["t"]) / warn, 0.0, 1.0)
		var r := float(def.get("radius", 46.0))
		Ink.disc(ground, d["pos"], r * (0.35 + 0.65 * k), Color(0.1, 0.1, 0.2, 0.12 + 0.18 * k))
		Ink.circle(ground, d["pos"], r, Color(Ink.HIT, 0.25 + 0.35 * k), 2.0, 5, 1.5)


func _draw() -> void:
	match id:
		"ink_rain":
			var warn := float(def.get("warn", 1.0))
			for d in _drops:
				# The blot itself, dropping from above onto its shadow.
				var k := clampf(float(d["t"]) / warn, 0.0, 1.0)
				var p: Vector2 = d["pos"] + Vector2(0, -420.0 * (1.0 - k * k))
				Ink.disc(self, p, 9.0 + 5.0 * k, Color(Ink.PLAYER, 0.85))
				Ink.disc(self, p + Vector2(0, -10), 6.0, Color(Ink.PLAYER, 0.85))
		"windy":
			# Streaks blowing across the page.
			var dir := wind.normalized()
			var r := bf.play_rect
			for i in 14:
				var t := fmod(_time * 0.6 + Ink.rand01(3, i), 1.0)
				var start := r.position + Vector2(Ink.rand01(4, i) * r.size.x, Ink.rand01(5, i) * r.size.y)
				var p := start + dir * (t - 0.5) * 900.0
				Ink.line(self, PackedVector2Array([p, p + dir * 70.0]), Color(Ink.PENCIL, 0.35 * sin(t * PI)), 2.0)
		"lights_out":
			_draw_dark(bf.player.position + Vector2(0, -bf.player.height * 0.5), float(def.get("radius", 250.0)))


## Everything dark except a soft circle of light at `c`: a ring of quads with a soft inner
## edge, then wedges out to the screen's edges. The HUD band at the top stays lit, so the
## heading and the HP bar can still be read.
func _draw_dark(c: Vector2, radius: float) -> void:
	var dark := Color(0.04, 0.05, 0.09, 0.93)
	var clear := Color(dark, 0.0)
	var soft := 70.0
	var to_local := get_global_transform_with_canvas().affine_inverse()
	var vp := get_viewport_rect().size
	var box := Rect2(to_local * Vector2(0, Hud.HEIGHT + 22.0), Vector2.ZERO).expand(to_local * vp)
	var n := 48
	for i in n:
		var d0 := Vector2.from_angle(TAU * i / n)
		var d1 := Vector2.from_angle(TAU * (i + 1) / n)
		var r0 := c + d0 * (radius + soft)
		var r1 := c + d1 * (radius + soft)
		draw_primitive(PackedVector2Array([c + d0 * radius, c + d1 * radius, r1, r0]),
			PackedColorArray([clear, clear, dark, dark]), PackedVector2Array())
		var h0 := _edge(c, d0, box)
		var h1 := _edge(c, d1, box)
		if h0.z <= radius + soft or h1.z <= radius + soft:
			continue
		var e0 := Vector2(h0.x, h0.y)
		var e1 := Vector2(h1.x, h1.y)
		draw_primitive(PackedVector2Array([r0, r1, e1, e0]), PackedColorArray([dark, dark, dark, dark]), PackedVector2Array())
		if not is_equal_approx(e0.x, e1.x) and not is_equal_approx(e0.y, e1.y):
			# The wedge turns a corner of the screen: fill the corner too.
			var corner := Vector2(e0.x if is_equal_approx(e0.x, box.position.x) or is_equal_approx(e0.x, box.end.x) else e1.x,
				e0.y if is_equal_approx(e0.y, box.position.y) or is_equal_approx(e0.y, box.end.y) else e1.y)
			draw_primitive(PackedVector2Array([e0, corner, e1]), PackedColorArray([dark, dark, dark]), PackedVector2Array())


## Where a ray from `c` along `d` leaves `box`: x, y, and the distance as z.
static func _edge(c: Vector2, d: Vector2, box: Rect2) -> Vector3:
	var t := INF
	if absf(d.x) > 0.0001:
		t = minf(t, ((box.end.x if d.x > 0.0 else box.position.x) - c.x) / d.x)
	if absf(d.y) > 0.0001:
		t = minf(t, ((box.end.y if d.y > 0.0 else box.position.y) - c.y) / d.y)
	var p := c + d * t
	return Vector3(p.x, p.y, t)
