class_name RareReveal
extends Control
## The big moment when a Legendary or Mythic turns up (and the very first Epic): the page
## darkens, ink rays burst out in the rarity colour, the weapon drops in big and the pen
## writes its name. Tap to carry on (or it goes by itself). Finds that arrive together
## are shown one after another. The fight pauses underneath.

const DURATION := 3.6
const MIN_SHOW := 0.7 ## A tap can't skip it before this, so it's never missed by accident.

var _queue: Array[Dictionary] = []
var _w: Dictionary = {}
var _t := 0.0
var _written := 0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	GameState.rare_find.connect(show_find)


func show_find(w: Dictionary) -> void:
	_queue.append(w)
	if _w.is_empty():
		_next()


func showing() -> bool:
	return not _w.is_empty()


func _next() -> void:
	if _queue.is_empty():
		_w = {}
		visible = false
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_set_paused(false)
		return
	_w = _queue.pop_front()
	_t = 0.0
	_written = 0
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_set_paused(true)
	Audio.play("boss_beaten" if _w["rarity"] != "epic" else "discover", 0.0)


## Pauses the fight while the reveal is up (not in headless tests and sims, which keep
## their own clock).
func _set_paused(on: bool) -> void:
	if DisplayServer.get_name() == "headless":
		return
	get_tree().paused = on


func _gui_input(event: InputEvent) -> void:
	# Mouse only: on phones a touch also arrives as a mouse click, so counting both fires twice.
	var tap: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed
	if tap and _t >= MIN_SHOW:
		accept_event()
		_next()


func _process(delta: float) -> void:
	if _w.is_empty():
		return
	_t += delta
	var wname := GameState.weapon_name(_w)
	var letters := clampi(int((_t - 0.55) * 26.0), 0, wname.length())
	if letters > _written:
		if letters % 3 == 0:
			Audio.play("pen", 0.0)
		_written = letters
	if _t >= DURATION:
		_next()
		return
	queue_redraw()


func _draw() -> void:
	if _w.is_empty():
		return
	var view := get_viewport_rect().size
	var center := Vector2(view.x * 0.5, view.y * 0.44)
	var col := Balance.rarity_color(_w["rarity"])
	var fade_in := clampf(_t / 0.25, 0.0, 1.0)
	var fade_out := clampf((DURATION - _t) / 0.3, 0.0, 1.0)
	var a := fade_in * fade_out
	draw_rect(Rect2(Vector2.ZERO, view), Color(0.08, 0.08, 0.13, 0.82 * a))

	# Ink rays, slowly turning, in the rarity colour.
	var rays := 18
	var spin := _t * 0.35
	var burst := 1.0 - pow(1.0 - clampf(_t / 0.45, 0.0, 1.0), 3.0)
	for k in rays:
		var ang := spin + TAU * k / rays
		var ray_len := (view.x * 0.75) * burst * (0.75 + 0.25 * sin(k * 1.7))
		var half := 0.07 if k % 2 == 0 else 0.04
		var tri := PackedVector2Array([center, center + Vector2.from_angle(ang - half) * ray_len, center + Vector2.from_angle(ang + half) * ray_len])
		draw_colored_polygon(tri, Color(col, 0.22 * a))
	# Splash blots flying out of the burst.
	for k in 10:
		var ang := TAU * k / 10.0 + 0.3
		var dist := 90.0 + 150.0 * burst + k * 6.0
		var r := (14.0 - k * 0.6) * (1.0 - clampf((_t - 1.6) / 1.2, 0.0, 1.0))
		if r > 0.5:
			Ink.disc(self, center + Vector2.from_angle(ang) * dist, r, Color(col, 0.85 * a))
	# A soft halo, then the weapon itself dropping in with a little overshoot.
	Ink.glow_dot(self, center, 120.0, col, 1.4 * a)
	var pop := clampf((_t - 0.1) / 0.35, 0.0, 1.0)
	var zoom := 4.2 * (1.0 + 0.25 * sin(pop * PI)) * pop
	if zoom > 0.05:
		draw_set_transform(center, -0.5 + 0.08 * sin(_t * 2.0), Vector2.ONE * zoom)
		WeaponArt.draw(self, String(_w["type"]), col, 1.0, 1.0, 0.0, 77)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	var font := Ink.FONT
	# The rarity name, popping in big.
	var title := String(Balance.rarity(_w["rarity"])["name"]).to_upper() + "!"
	if _w.get("showcase", false):
		title = "FIRST VICTORY: " + title
	var tpop := clampf((_t - 0.2) / 0.3, 0.0, 1.0)
	var tsize := int(round(72.0 * (0.6 + 0.4 * tpop + 0.15 * sin(tpop * PI))))
	if _w.get("showcase", false):
		tsize = int(tsize * 0.7)
	var tw := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, tsize).x
	var tpos := Vector2(center.x - tw * 0.5, center.y - 190.0)
	draw_string_outline(font, tpos, title, HORIZONTAL_ALIGNMENT_LEFT, -1, tsize, 10, Color(0.08, 0.08, 0.13, a * tpop))
	draw_string(font, tpos, title, HORIZONTAL_ALIGNMENT_LEFT, -1, tsize, Color(col.lightened(0.25), a * tpop))

	# The name, written out letter by letter by the pen, with a line drawn under it.
	var wname := GameState.weapon_name(_w)
	var shown := wname.substr(0, _written)
	var nsize := 44
	var nw := font.get_string_size(wname, HORIZONTAL_ALIGNMENT_LEFT, -1, nsize).x
	var npos := Vector2(center.x - nw * 0.5, center.y + 175.0)
	draw_string(font, npos, shown, HORIZONTAL_ALIGNMENT_LEFT, -1, nsize, Color(1, 1, 1, a))
	var under := clampf((_t - 0.55 - wname.length() / 26.0) / 0.3, 0.0, 1.0)
	if under > 0.0:
		var y := npos.y + 14.0
		draw_line(Vector2(npos.x, y), Vector2(npos.x + nw * under, y + 3.0 * under), Color(col, a), 4.0, true)
	# What makes it special, once the name is written.
	var info_a := clampf((_t - 1.4) / 0.4, 0.0, 1.0) * a
	if info_a > 0.0:
		var lines: Array[String] = []
		var element := GameState.weapon_element(_w)
		var kind := GameState.weapon_type_name(String(_w["type"]))
		if element != "":
			kind += " · " + String(Balance.element(element).get("name", element))
		lines.append(kind)
		var perk := GameState.perk(_w)
		if perk.has("perk"):
			lines.append("★ " + String(perk["perk"]))
		var traits := GameState.traits_text(_w)
		if traits != "":
			lines.append(traits)
		for i in lines.size():
			var s := 26 if i == 0 else 24
			var lw := font.get_string_size(lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, s).x
			draw_string(font, Vector2(center.x - lw * 0.5, npos.y + 62.0 + i * 36.0), lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, s, Color(1, 1, 1, 0.85 * info_a))
	if _t > 1.2:
		var hint := "tap to carry on"
		var hw := font.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		draw_string(font, Vector2(center.x - hw * 0.5, view.y - 230.0), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 1, 1, 0.5 * a))
