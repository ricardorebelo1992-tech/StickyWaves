extends SceneTree
## Phone performance bench (not a test: it times, it doesn't pass or fail). Plays the most crowded
## scenes and reports per scene: CPU ms a frame (process + draw, from /proc, so other programs on
## the machine don't count), wall-clock mean and p95, redraws a frame, and which scripts' _draw
## take the time (each item's draw signal to the next one's).
## Scenes: a Volume 1 fight, the Machine, Kraken and Mirror boss pages, Book 13 full of Smudge
## Blots and their smears, a full kit (Second Circle x2, mythics with stickers and gems), the Daily
## Page, the Boss Rush, the Margin with a sticker carried round the ring, the Volume transition and
## the Bookshelf. Each keeps 60 Scribbles on the page.
## Run one scene per process (they leave the save changed), e.g.:
##   for s in fight_v1 boss_machine boss_kraken boss_mirror book13_smears kit_full daily rush \
##     margin_drag volume_transition bookshelf; do
##     godot --headless --path . --fixed-fps 60 -s res://tests/perf_bench.gd -- /tmp/out.txt $s; cat /tmp/out.txt
##   done

const WARM := 90
const N := 240
const SCENES := ["fight_v1", "boss_machine", "boss_kraken", "boss_mirror", "book13_smears", "kit_full", "daily", "rush",
	"margin_drag", "volume_transition", "bookshelf"]

var _f := 0
var _main: Node
var _gs: Node
var _bf: Node
var _sb: Node
var _scenes: Array = SCENES
var _si := -1
var _phase := 0
var _times: Array[int] = []
var _draw_frames: Array[int] = []
var _draws := 0
var _last := 0
var _out := ""
var _crowd := 60
var _pool := "" ## "" = the Book's own Scribbles, else this one.
var _by_class := {}
var _draw_us := {}
var _prev_k := ""
var _prev_t := 0
var _cpu0 := 0
var _hooked := false
var _held := false
var _hold_from := Vector2.ZERO


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 1:
		_scenes = Array(args[1].split(","))
	seed(7)
	root.get_node("SaveGame").set("enabled", false)
	root.get_node("Store").set("enabled", false)
	var sb := root.get_node("Sketchbook")
	var hints: Array = sb.get("hints_seen")
	hints.append_array(["move", "pack", "loot", "sticker", "margin_ring", "books_and_pages", "volume_choice"])
	hints.append_array((root.get_node("GameState").get("HINTS") as Dictionary).keys())
	for w: Dictionary in root.get_node("Balance").get("data")["worlds"]:
		hints.append_array(["story_" + String(w["id"]), "boss_" + String(w.get("boss", "")), "strip_" + String(w["id"])])
	root.get_node("Balance").get("data")["page_events"]["chance"] = 0.0
	root.add_child(load("res://scenes/main.tscn").instantiate())


func _key(n: Node) -> String:
	var s: Script = n.get_script()
	if s == null:
		return n.get_class()
	var k := String(s.get_global_name())
	return k if k != "" else s.resource_path.get_file()


func _on_draw(n: Node) -> void:
	var now := Time.get_ticks_usec()
	_draws += 1
	if _prev_k != "":
		_draw_us[_prev_k] = int(_draw_us.get(_prev_k, 0)) + (now - _prev_t)
	_prev_k = _key(n)
	_prev_t = now
	_by_class[_prev_k] = int(_by_class.get(_prev_k, 0)) + 1
	_mark.call_deferred()


## Runs right after the last queued redraw: closes the last item's time.
func _mark() -> void:
	if _prev_k != "":
		_draw_us[_prev_k] = int(_draw_us.get(_prev_k, 0)) + (Time.get_ticks_usec() - _prev_t)
		_prev_k = ""


func _hook(n: Node) -> void:
	if n is CanvasItem and not n.has_meta("perf_bench"):
		n.set_meta("perf_bench", true)
		(n as CanvasItem).draw.connect(_on_draw.bind(n))
	for c in n.get_children():
		_hook(c)


func _cpu_ticks() -> int:
	var fa := FileAccess.open("/proc/self/stat", FileAccess.READ)
	if fa == null:
		return 0
	var st := fa.get_line()
	var parts := st.substr(st.rfind(")") + 2).split(" ")
	return int(parts[11]) + int(parts[12]) # utime + stime, in 1/100 s


func _clear_overlays() -> void:
	for nm: String in ["WelcomeBack", "StoryStrip", "TitleScreen", "LoadingScreen", "StoryPage"]:
		for w in root.find_children(nm, "", true, false):
			w.queue_free()


## A ring of weapons; `full`: two Second Circles and mythics with every sticker and gem slot filled.
func _kit(full: bool) -> void:
	var weapons: Array = _gs.get("weapons")
	weapons.clear()
	var equipped: Array = _gs.get("equipped")
	for i in equipped.size():
		equipped[i] = {}
	for t: String in ["sword", "bow", "staff", "flamberge", "storm_bow", "thunder_jar", "laser_pointer", "chalk_bomb",
			"shuriken", "comet_launcher", "pirate_cannon", "cable_whip", "frost_spray"]:
		_gs.call("add_weapon", _gs.call("make_weapon", t, "mythic" if full else "rare"))
	if full:
		var notes: Array = _gs.get("notes")
		notes.append_array(["second_circle", "second_circle"])
		_gs.call("recalculate")
		var kinds := ["fire", "snowflake", "bolt", "lucky_star", "fangs", "battery"]
		var gems := ["ruby:3", "sapphire:3", "topaz:3", "onyx:3", "amethyst:3"]
		var k := 0
		for w: Dictionary in weapons:
			for j in int(_gs.call("sticker_slots", w)):
				_gs.call("add_sticker", kinds[k % kinds.size()])
				_gs.call("stick", w, kinds[k % kinds.size()])
				k += 1
			for j in int(_gs.call("gem_sockets", w)):
				_gs.call("add_gem", gems[k % gems.size()], true)
				_gs.call("socket", w, gems[k % gems.size()])
				k += 1
	_gs.call("equip_best")
	_gs.emit_signal("loadout_changed")


func _go_line(line: int, track := "v1_endless") -> void:
	_gs.set("track", track)
	_gs.set("line", line)
	_gs.set("best_line", maxi(int(_gs.get("best_line")), line))
	_sb.set("best_line_ever", maxi(int(_sb.get("best_line_ever")), line + 1))
	_gs.emit_signal("line_changed", line)
	var enemies: Array = _bf.get("enemies")
	for e: Node in enemies.duplicate():
		e.queue_free()
	enemies.clear()
	(_bf.get("smears") as Array).clear()
	_bf.call("_start_line")


func _setup(scene: String) -> void:
	_crowd = 60
	_pool = ""
	var ui: Node = _main.get("ui")
	ui.set("_current_tab", "")
	ui.call("_show_screen", "Page")
	match scene:
		"fight_v1":
			_kit(false)
			_go_line(55)
		"boss_machine":
			_kit(false)
			_go_line(110)
		"boss_kraken":
			_kit(false)
			_go_line(120)
		"boss_mirror":
			_kit(false)
			_go_line(130, "v2")
		"book13_smears":
			_kit(false)
			_pool = "smudge_blot"
			_go_line(125, "v2")
		"kit_full":
			_kit(true)
			_go_line(95)
		"daily":
			root.get_node("Daily").call("start")
		"rush":
			_kit(true)
			_sb.set("best_line_ever", 121)
			root.get_node("BossRush").call("start")
		"margin_drag":
			_kit(true)
			for i in 6:
				_gs.call("add_sticker", "fire")
			_go_line(95)
			ui.call("_show_screen", "Margin")
		"volume_transition":
			_crowd = 0
			load("res://scripts/ui/volume_transition.gd").call("play_switch", _main, "v2")
		"bookshelf":
			_go_line(95)
			ui.call("_show_screen", "Bookshelf")


func _process(_delta: float) -> bool:
	_f += 1
	var now := Time.get_ticks_usec()
	var dt := now - _last
	_last = now
	if _f == 3:
		_main = root.get_node("Main")
		_gs = root.get_node("GameState")
		_bf = _main.get("battlefield")
		_sb = root.get_node("Sketchbook")
		for id: String in load("res://scripts/ui/field_guide_screen.gd").call("guide_ids"):
			_sb.call("meet", id)
		_clear_overlays()
	if _f > 3:
		_gs.set("hp", _gs.get("max_hp"))
	if _f == 100:
		_clear_overlays()
	if _f < 200:
		return false
	if _crowd > 0:
		var alive := 0
		for e: Node in _bf.get("enemies"):
			if not e.get("dying"):
				alive += 1
		var tries := 0
		while alive < _crowd and tries < 6:
			_bf.call("_spawn_enemy", _pool if _pool != "" else String(_bf.call("_pick_enemy_type")))
			alive += 1
			tries += 1
	if _si < 0 or _phase >= WARM + N:
		if _si >= 0:
			_report()
		_si += 1
		_phase = 0
		if _si >= _scenes.size():
			print(_out)
			var args := OS.get_cmdline_user_args()
			if args.size() > 0:
				FileAccess.open(args[0], FileAccess.WRITE).store_string(_out)
			quit()
			return false
		seed(11)
		_setup(String(_scenes[_si]))
		_times.clear()
		_draw_frames.clear()
	_phase += 1
	var scene := String(_scenes[_si])
	if scene == "margin_drag" and _phase >= 20:
		_drag_step()
	if scene == "volume_transition" and _phase > 5 and root.find_child("VolumeTransition", true, false) == null:
		load("res://scripts/ui/volume_transition.gd").call("play_switch", _main, "v2" if String(_gs.get("track")) != "v2" else "v1_endless")
	if _phase == WARM - 1:
		_cpu0 = _cpu_ticks()
		_by_class.clear()
		_draw_us.clear()
		if not _hooked:
			_hooked = true
			_hook(root)
			node_added.connect(func(n: Node) -> void: _hook(n))
	if _phase >= WARM:
		_times.append(dt)
		_draw_frames.append(_draws)
	_draws = 0
	return false


## Holds a sticker from the sheet and carries it round over the ring (KitDrag), all along.
func _drag_step() -> void:
	var margin: Node = _main.get("ui").call("screen", "Margin")
	if not _held:
		var sc: ScrollContainer = margin.find_children("*", "ScrollContainer", true, false)[0]
		var ring: Control = margin.find_children("*", "RingView", true, false)[0]
		sc.scroll_vertical = int(ring.global_position.y - sc.global_position.y + sc.scroll_vertical - 10)
		var sheet: Control = null
		for c in margin.find_children("*", "", true, false):
			if c is Control and c.get_script() and String(c.get_script().resource_path).contains("sticker_sheet"):
				sheet = c
		if sheet == null:
			return
		_hold_from = sheet.get_global_rect().position + Vector2(30, 30)
		_mouse(_hold_from, true)
		_held = true
		return
	var t := _phase * 0.05
	_motion(_hold_from + Vector2(sin(t) * 120.0, -200 + cos(t) * 80.0) if _phase > 50 else _hold_from)


func _mouse(pos: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	e.position = pos
	e.global_position = pos
	root.push_input(e, true)


func _motion(pos: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.button_mask = MOUSE_BUTTON_MASK_LEFT
	e.position = pos
	e.global_position = pos
	root.push_input(e, true)


func _report() -> void:
	var s: Array[int] = _times.duplicate()
	s.sort()
	var mean := 0.0
	for t in s:
		mean += t
	mean /= s.size()
	var rd := 0.0
	for d in _draw_frames:
		rd += d
	rd /= _draw_frames.size()
	var dsum := 0.0
	for k: String in _draw_us:
		dsum += _draw_us[k]
	var cpu := (_cpu_ticks() - _cpu0) * 10.0 / (N + 1)
	_out += "%-18s cpu=%6.2fms mean=%6.2fms p95=%6.2fms draw=%6.2fms redraws/f=%6.1f enemies=%d\n" % [
		_scenes[_si], cpu, mean / 1000.0, s[int(s.size() * 0.95)] / 1000.0, dsum / N / 1000.0, rd, (_bf.get("enemies") as Array).size()]
	var ks := _draw_us.keys()
	ks.sort_custom(func(a: String, b: String) -> bool: return _draw_us[a] > _draw_us[b])
	var parts: Array[String] = []
	for k: String in ks.slice(0, 9):
		parts.append("%s:%.2fms/%.1f" % [k, _draw_us[k] / float(N) / 1000.0, _by_class.get(k, 0) / float(N)])
	_out += "    " + ", ".join(parts) + "\n"
	if _held:
		_mouse(_hold_from, false)
		_held = false
