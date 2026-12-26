class_name Battlefield
extends Node2D
## The page where the fight happens. Runs the Line (wave) loop, spawns Scribbles,
## and answers the spatial queries weapons need. The Doodle stands at the origin.

signal enemies_left_changed(count: int)
## The eraser finished rubbing the Doodle out: turn to a fresh page.
signal page_turn_needed

enum State { PAUSED, SPAWNING, FIGHTING, ERASED }

## Visible play area in this node's local coordinates, set by Main on resize.
var play_rect := Rect2(-360, -500, 720, 1000)
## This page's twist (Ink Rain, Windy Page...): see PageEvents. "" on a normal page.
var page_event := ""
var events: PageEvents
signal page_event_changed(id: String)
var player_radius := 20.0
var enemies: Array[Enemy] = []
# separation(): this frame's Scribble spots, radii and grid (cell -> indices), built once a frame.
var _sep_frame := -1
var _sep_who: Array[Enemy] = []
var _sep_pos := PackedVector2Array()
var _sep_r := PackedFloat32Array()
var _sep_cells := {}
var _sep_cell := 1.0

var player: Player
var ring: WeaponRing
var friend: DoodleFriend ## The Doodle Friend that came along, if any.
var lifted := 0.0 ## Seconds the Origami Crane is still carrying the Doodle (no hits land).
var _stains: Node2D
var _smudges: Node2D ## Pencil smudges where weapons hit (short-lived, under the actors).
var _actors: Node2D
var _shots: Node2D
var _fx: Node2D

## Reveals per second for the redraw after an erase (about 2.5 s for the whole Doodle).
const REDRAW_SPEED := 0.4

var _state: State = State.PAUSED
var _pen: RedrawPen
var _eraser: EraserTool
## After an erase: "rub" (eraser rubs the Doodle out), "turn" (fresh page), "draw" (pen redraws).
var _erase_phase := ""
## Seconds the eraser rubs, and how long the page turn takes before the pen starts.
const RUB_TIME := 2.2
const TURN_TIME := 1.5
var _state_timer := 1.0
var _spawn_queue: Array[String] = []
var _spawn_timer := 0.0
var wave_pattern := "trickle" ## How this Line's Scribbles arrive: trickle, swarm, rows or ring.
var _wave_side := 0 ## The edge the last swarm or row came from (0 top, 1 right, 2 bottom, 3 left).
var _spawn_angle := randf() * TAU ## Steps round by the golden angle, so each Scribble comes from a new side.
var _shake := 0.0
var _redrawn := false
var _erased_from := 0 ## The line the Doodle was erased on (the redrawn picture counts back from it).
var base_position := Vector2.ZERO
## The camera: below 1 the whole fight is drawn smaller, so a Second Circle's outer ring and the
## Scribbles around it still fit on the page. It eases toward target_zoom(); play_rect grows to match.
var zoom := 1.0
var page_rect := Rect2(-360, -500, 720, 1000) ## The page on screen around base_position (at zoom 1).

## Touch and hold anywhere on the page: a joystick appears under the finger and the Doodle walks
## the way you slide it. Let go and it stops and keeps fighting.
const MOVE_SPEED := 230.0
var joystick := Joystick.new()
## The Star Chart: the Doodle's shots curve this many radians a second (low gravity).
var drift := 0.0
## The Black Hole on the page, if there is one: it drags the Doodle and the Doodle's shots in.
var hole: Enemy = null
var _horizon_timer := 0.0
var _dust: Array[Enemy] = [] ## Chalk Dust clouds on the page (refreshed every frame).
var any_dust := false ## Any Chalk Dust cloud on the page (so is_targetable can skip the check).
## Book 13: where the Doodle has walked (the ring's spot every TRAIL_STEP s, newest last), for the
## Echo, and the Smudge Blots' wet smears ([position, seconds left, slow]) that slow the Doodle.
const TRAIL_STEP := 0.1
const TRAIL_KEEP := 40
var trail: Array[Vector2] = []
var _trail_t := 0.0
var smears: Array = []


func _ready() -> void:
	player_radius = float(Balance.section("player")["body_radius"])
	_stains = _layer("Stains")
	_smudges = _layer("Smudges")
	var event_ground := _layer("EventGround")
	_actors = _layer("Actors")
	_actors.y_sort_enabled = true
	player = Player.new()
	player.name = "Doodle"
	player.on_page = true
	_actors.add_child(player)
	ring = WeaponRing.new()
	ring.name = "WeaponRing"
	ring.battlefield = self
	ring.position = Vector2(0, -player.height * 0.5)
	_shots = _layer("Projectiles")
	add_child(ring)
	_fx = _layer("Effects")
	events = PageEvents.new(self, event_ground)
	events.name = "PageEvents"
	add_child(events)
	add_child(joystick)
	GameState.page_started.connect(_on_page_started)
	Sketchbook.friends_changed.connect(_sync_friend)
	_sync_friend.call_deferred()
	_pause(1.2)


## Wipes the ink stains, as when a fresh sheet is turned over.
func clear_stains() -> void:
	for n in _stains.get_children():
		n.queue_free()


## A New Page (or a loaded save): clear the page and redraw the Doodle.
## Swaps in the chosen Doodle Friend next to the Doodle.
func _sync_friend() -> void:
	var want := Sketchbook.friend
	if friend != null and friend.friend_id == want:
		return
	if friend != null:
		friend.queue_free()
		friend = null
	if want == "":
		return
	friend = DoodleFriend.new()
	friend.friend_id = want
	friend.battlefield = self
	friend.position = player.position + Vector2(-70, 10)
	_actors.add_child(friend)


## Puts the Doodle back in the middle of the page (called while a page turn hides it).
func recenter() -> void:
	player.position = Vector2.ZERO
	joystick.release()
	ring.position = player.position + Vector2(0, -player.height * 0.5)


func _on_page_started() -> void:
	pages_since_smudge = 9999
	trail.clear()
	smears.clear()
	_spawn_queue.clear()
	for e in enemies.duplicate():
		enemies.erase(e)
		e.queue_free()
	for n in _shots.get_children() + _stains.get_children() + _fx.get_children():
		n.queue_free()
	_set_event("")
	_erase_phase = ""
	_eraser = null
	_pen = null
	player.position = Vector2.ZERO
	joystick.release()
	player.redraw()
	_redrawn = true
	_pause(1.8)


## Records the Doodle's path (for the Echo) and dries up old smears.
func _tick_trail(delta: float) -> void:
	_trail_t += delta
	if _trail_t >= TRAIL_STEP:
		_trail_t = 0.0
		trail.append(ring.position)
		if trail.size() > TRAIL_KEEP:
			trail.pop_front()
	for i in range(smears.size() - 1, -1, -1):
		smears[i][1] -= delta
		if smears[i][1] <= 0.0:
			smears.remove_at(i)


## Where the Doodle was `delay` seconds ago (where it is now if the path is shorter).
func echo_point(delay: float) -> Vector2:
	if trail.is_empty():
		return ring.position
	var back := clampi(int(round(delay / TRAIL_STEP)), 0, trail.size() - 1)
	return trail[trail.size() - 1 - back]


## A Smudge Blot leaves a wet grey smear: the Doodle walks through it at `slow` of its speed.
func add_smear(pos: Vector2, life: float, slow: float, radius := 30.0) -> void:
	smears.append([pos, life, slow, radius])
	if smears.size() > 40:
		smears.pop_front()
	spawn_splat(pos, Color(0.42, 0.42, 0.46, 0.35), radius * 0.8)


## How fast the Doodle can wade at `pos` (1 = no smear there).
func smear_slow(pos: Vector2) -> float:
	var mult := 1.0
	for sm: Array in smears:
		if pos.distance_squared_to(sm[0]) < float(sm[3]) * float(sm[3]):
			mult = minf(mult, float(sm[2]))
	return mult


## Where an open notebook screen hides the page (StickFigure.cover, WeaponRing): its paper, less
## the dog-eared corner and a rim, in this node's coordinates. When it closes, everything under it
## redraws at once.
func _update_cover() -> void:
	var was := StickFigure.cover.has_area()
	var r := Rect2()
	var scr := OnScreen.cover
	if is_instance_valid(scr) and scr.is_visible_in_tree():
		var g := scr.get_global_rect()
		g = Rect2(g.position + Vector2(10, 90), g.size - Vector2(20, 100))
		if g.size.x > 0.0 and g.size.y > 0.0:
			r = get_global_transform_with_canvas().affine_inverse() * g
	StickFigure.cover = r
	StickFigure.view = get_global_transform_with_canvas().affine_inverse() * get_viewport_rect()
	if was and not r.has_area():
		for e in enemies:
			e.queue_redraw()
		player.queue_redraw()
		ring.queue_redraw()


func _layer(layer_name: String) -> Node2D:
	var n := Node2D.new()
	n.name = layer_name
	add_child(n)
	return n


func combat_active() -> bool:
	return _state != State.ERASED


## Only a press that starts on the open page grabs the joystick: presses on the sticky-note bar,
## the gear or an open screen are left to the UI.
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if get_viewport().gui_get_hovered_control() == null:
			joystick.press(_to_local_pos(event.position) * zoom)


## Once the stick is held, sliding and letting go count wherever the finger is, even over a
## button, so the stick never gets stuck on.
func _input(event: InputEvent) -> void:
	if not joystick.active:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		joystick.release()
	elif event is InputEventMouseMotion:
		joystick.drag(_to_local_pos(event.position) * zoom)


func _to_local_pos(screen_pos: Vector2) -> Vector2:
	return get_global_transform_with_canvas().affine_inverse() * screen_pos


func _move_doodle(delta: float) -> void:
	var dir := joystick.direction() if _state != State.ERASED else Vector2.ZERO
	if dir != Vector2.ZERO:
		var r := walk_rect()
		var speed := MOVE_SPEED * Gear.move_mult() * smear_slow(player.position)
		player.position = (player.position + dir * speed * slow_at(player.position) * delta).clamp(r.position, r.end)
		player.move_speed = speed * dir.length()
		player.gait = StickFigure.Gait.WALK
		if absf(dir.x) > 0.1:
			player.facing = signf(dir.x)
	else:
		player.move_speed = move_toward(player.move_speed, 0.0, delta * 900.0)
		if player.move_speed <= 0.0:
			player.gait = StickFigure.Gait.IDLE
	_pull_doodle(delta)
	ring.position = player.position + Vector2(0, -player.height * 0.5)


## Sets the page's rect on screen (around base_position); the play area is it, seen at this zoom.
func set_page_rect(r: Rect2) -> void:
	page_rect = r
	_apply_zoom()


## How far out the camera wants to be: 1 with only the Doodle's own ring, smaller with each outer
## ring, so the outermost ring keeps the same `ring.zoom_margin` of page around it.
func target_zoom() -> float:
	var outer := GameState.ring_radius_of(GameState.extra_rings())
	var margin := float(Balance.section("ring").get("zoom_margin", 300.0))
	return clampf((GameState.ring_radius + margin) / (outer + margin), 0.5, 1.0)


## The zoom it last aimed for (-1 before the first frame, so a loaded save zooms out quietly), and
## a short wait before the "zoom_out" whoosh so it lands after Second Circle's ring_grow swirl.
var _zoom_goal := -1.0
var _zoom_sound_in := -1.0


func _ease_zoom(delta: float) -> void:
	var want := target_zoom()
	if _zoom_goal >= 0.0 and want < _zoom_goal - 0.005:
		_zoom_sound_in = 0.45
	_zoom_goal = want
	if _zoom_sound_in >= 0.0:
		_zoom_sound_in -= delta
		if _zoom_sound_in < 0.0:
			Audio.play("zoom_out", 0.0)
	if is_equal_approx(zoom, want):
		return
	zoom = lerpf(zoom, want, minf(1.0, delta * float(Balance.section("ring").get("zoom_speed", 1.5))))
	if absf(zoom - want) < 0.001:
		zoom = want
	_apply_zoom()


func _apply_zoom() -> void:
	scale = Vector2.ONE * zoom
	joystick.scale = Vector2.ONE / zoom # the stick stays finger-sized when the fight zooms out
	play_rect = Rect2(page_rect.position / zoom, page_rect.size / zoom)
	# Keep the Doodle on the page as it shrinks back in.
	if player != null:
		player.position = player.position.clamp(walk_rect().position, walk_rect().end)


## Where the Doodle can walk: the page, minus a margin so it stays in view.
func walk_rect() -> Rect2:
	return play_rect.grow_individual(-50, -110, -50, -30)


## The Black Hole drags the Doodle toward its middle (harder the closer it is). Right at the
## middle it eats away at the Doodle, so the way to fight it is to keep walking away.
func _pull_doodle(delta: float) -> void:
	hole = null
	for e in enemies:
		if e.pull > 0.0 and not e.dying:
			hole = e
			break
	if hole == null or _state == State.ERASED or hole.reveal < 1.0:
		return
	var me := player.position + Vector2(0, -player.height * 0.5)
	var to := hole.body_center() - me
	var dist := to.length()
	if dist > hole.pull_radius or dist < 1.0:
		return
	var r := walk_rect()
	var strength := hole.pull * (0.5 + 0.5 * (1.0 - dist / hole.pull_radius))
	player.position = (player.position + to / dist * minf(strength * delta, dist)).clamp(r.position, r.end)
	_horizon_timer -= delta
	if dist < hole.height * 0.45 and _horizon_timer <= 0.0:
		_horizon_timer = 0.5
		hurt_player(hole.damage * 0.3, hole.type_id)


func _process(delta: float) -> void:
	StickFigure.crowd = enemies.size()
	_update_cover()
	_dust.clear()
	for e in enemies:
		e.on_page = true
		if e.dust_radius > 0.0 and not e.dying:
			_dust.append(e)
	any_dust = not _dust.is_empty()
	lifted = maxf(0.0, lifted - delta)
	_move_doodle(delta)
	_tick_trail(delta)
	_shake = move_toward(_shake, 0.0, delta * 30.0)
	_ease_zoom(delta)
	position = base_position + Vector2(randf_range(-1, 1), randf_range(-1, 1)) * _shake
	match _state:
		State.PAUSED:
			_state_timer -= delta
			if _state_timer <= 0.0 and not (BossRush.picking and BossRush.active):
				_start_line() # (the Boss Rush's next boss waits for its boon to be picked)
		State.SPAWNING:
			_spawn_timer -= delta
			var max_alive := _max_alive()
			if _spawn_timer <= 0.0 and not _spawn_queue.is_empty() and enemies.size() < max_alive:
				var burst := _spawn_burst()
				_spawn_timer = _spawn_interval() * burst / float(Balance.section("waves").get("count_mult", 1.0))
			if _spawn_queue.is_empty():
				_state = State.FIGHTING
		State.FIGHTING:
			if enemies.is_empty():
				_line_cleared()
			else:
				_watch_stall(delta)
		State.ERASED:
			_process_erase(delta)


# --- Line loop --------------------------------------------------------------

func _pause(seconds: float) -> void:
	_state = State.PAUSED
	_state_timer = seconds


func _start_line() -> void:
	_stall_count = -1
	drift = float(GameState.world().get("drift", 0.0))
	var cfg := Balance.section("lines")
	var loot := Balance.section("loot")
	var waves := Balance.section("waves")
	var count := mini(int(cfg["enemies_base"]) + int(cfg["enemies_per_line"]) * (GameState.line - 1), int(cfg["enemies_max"]))
	count = int(round(count * float(waves.get("count_mult", 1.0))))
	var boss_line := is_boss_line(GameState.line)
	var vcfg := {} if Daily.active else volume_cfg(GameState.world())
	count = int(round(count * float(vcfg.get("count_mult", 1.0)))) # Volume 2's Scribbles are tougher: fewer of them
	if boss_line:
		count = int(count * float(vcfg.get("boss_line_enemy_factor", loot["boss_line_enemy_factor"])))
	count = maxi(3, int(round(count * GameState.path_value("count_mult", 1.0))))
	if GameState.path_value("heal", 0.0) > 0.0:
		GameState.heal(GameState.max_hp * GameState.path_value("heal", 0.0))
	_spawn_queue.clear()
	for i in count:
		_spawn_queue.append(_pick_enemy_type())
	if boss_line:
		_set_event("") # Boss pages never have an event (none left over from the last page either).
		wave_pattern = "trickle"
		var boss_id := boss_for_line(GameState.line)
		_spawn_queue.insert(mini(2, _spawn_queue.size()), boss_id)
		if bool(GameState.world().get("endless", false)):
			GameState.announce("The Last Page: %s is back!" % _boss_name(boss_id), {"kind": "last_page", "boss": boss_id})
		else:
			GameState.announce("Last page of Book %d! %s is coming!" % [GameState.book_of(GameState.line), _boss_name(boss_id)],
				{"kind": "last_page", "boss": boss_id})
		# The first time ever a boss shows up, it bursts onto its page in a one-panel strip.
		GameState.show_strip_once("boss_" + boss_id, {"kind": "boss", "world": String(GameState.world().get("id", "")), "boss": boss_id})
		Audio.play("boss", 0.0)
		Audio.play_music("boss")
	else:
		# Smudges thin out once the first boss is down, so weapons stay something to hunt for.
		var late := GameState.line >= int(loot.get("miniboss_late_line", 9999))
		var smudge_chance := float(loot["miniboss_chance_late" if late else "miniboss_chance"]) + Sketchbook.bonus("smudge_rate") / 100.0
		# Bad-luck protection: the first Smudge of an Edition comes on its first Smudge page, and
		# after that a page never goes more than `miniboss_pity` (`_late` past the first boss)
		# pages without one. You still have to beat it to get the weapon.
		var pity := int(loot.get("miniboss_pity_late" if late else "miniboss_pity", 9999))
		if GameState.line >= int(loot["miniboss_first_line"]) and not Daily.active: # no loot on the Daily Page
			if randf() < smudge_chance or pages_since_smudge >= pity:
				_spawn_queue.insert(randi_range(1, _spawn_queue.size()), "smudge")
				pages_since_smudge = 0
			else:
				pages_since_smudge += 1
		# Challenge paths, and every page of The Last Page, always have an event.
		var challenge := GameState.path_value("event", 0.0) > 0.0 or bool(GameState.world().get("endless", false))
		if Daily.forced_event() != "":
			forced_event = Daily.forced_event()
		_set_event(forced_event if forced_event != "" else PageEvents.roll(GameState.line, challenge))
		forced_event = ""
		var elite := GameState.line >= int(waves.get("elite_first_line", 8)) and randf() < float(waves.get("elite_chance", 0.0))
		elite = elite or page_event == "double_elites" or GameState.path_value("elite", 0.0) > 0.0
		for i in (2 if page_event == "double_elites" else 1) if elite else 0:
			# An Elite leads part of the Line, arriving with an escort.
			var leader := _pick_elite_type()
			_spawn_queue.insert(randi_range(mini(3, _spawn_queue.size()), _spawn_queue.size()), "elite:" + leader)
		_pick_wave_pattern()
		var how := {"trickle": "", "swarm": ": swarms from every side!",
			"rows": ": here come lines of them!", "ring": ": they're closing in from every side!"}
		GameState.announce("Page %d%s" % [GameState.page_of(GameState.line), how[wave_pattern]],
			{"kind": "page", "page": GameState.page_of(GameState.line), "pattern": wave_pattern})
		if page_event != "":
			GameState.announce("%s! %s" % [events.def.get("name", page_event), events.def.get("desc", "")], {"kind": "event", "id": page_event})
		elif elite:
			GameState.announce("An Elite is leading this page!", {"kind": "elite"})
	_spawn_timer = 0.0
	_state = State.SPAWNING
	enemies_left_changed.emit(_spawn_queue.size())


## Each notebook world has its own boss: Eraser Spawn, The Compass, The Big Spill, Old Sticky.
static func boss_for_line(line: int) -> String:
	var w := GameState.world(line)
	if bool(w.get("endless", false)):
		# The Last Page: an old boss comes back at the end of every ten pages, in a set order
		# that never repeats two in a row.
		var bosses: Array[String] = []
		for x: Dictionary in Balance.data.get("worlds", []):
			if not bool(x.get("endless", false)) and int(x.get("volume", 1)) == 1 and String(x.get("boss", "")) not in bosses:
				bosses.append(String(x["boss"]))
		return bosses[(GameState.book_of(line) * 5) % bosses.size()]
	return String(w.get("boss", "eraser"))


func _boss_name(id: String) -> String:
	var n := String(Balance.enemy(id).get("name", id))
	return n if n.begins_with("The ") else ("an " + n if id == "eraser" else n)


## Tests and screenshots can force the next page's event.
var forced_event := ""
## Pages since the last Smudge (bad-luck protection). Starts full, so an Edition's first
## Smudge page always has one.
var pages_since_smudge := 9999


func _set_event(id: String) -> void:
	if id == page_event and id == "":
		return
	page_event = id
	if id == "":
		events.stop()
	else:
		events.start(id)
	page_event_changed.emit(id)


## How fast something at `pos` can walk: slower in a Coffee Spill puddle.
func slow_at(pos: Vector2) -> float:
	return events.slow_at(pos) if page_event == "coffee" else 1.0


## How fast the Doodle's weapons charge: a Low Battery close by puts them in power saving.
func weapon_drain() -> float:
	var mult := 1.0
	for e in enemies:
		if e.drain_radius > 0.0 and not e.dying and e.reveal >= 1.0 \
				and e.body_center().distance_to(ring.position) <= e.drain_radius:
			mult = minf(mult, e.drain_mult)
	return mult


## How many Scribbles can be on the page at once. A Volume 2 boss page keeps it thin
## (`volume_pools.<v>.boss_max_alive`) so the boss reads.
func _max_alive() -> int:
	var n := int(Balance.section("waves").get("max_alive", 70))
	if not Daily.active and is_boss_line(GameState.line):
		n = mini(n, int(volume_cfg(GameState.world()).get("boss_max_alive", n)))
	return n


func is_boss_line(line: int) -> bool:
	return line % (Daily.boss_every() if Daily.active else int(Balance.section("loot")["boss_every"])) == 0


func _spawn_interval() -> float:
	var cfg := Balance.section("lines")
	return maxf(float(cfg["spawn_interval_min"]),
		float(cfg["spawn_interval"]) - float(cfg["spawn_interval_per_line"]) * (GameState.line - 1))


func _watch_stall(delta: float) -> void:
	if enemies.size() != _stall_count:
		_stall_count = enemies.size()
		_stall_time = 0.0
		return
	for e in enemies:
		if e.is_special:
			return # Boss and Smudge fights can rightly take a while.
	var before := _stall_time
	_stall_time += delta
	if before < STALL_CHARGE and _stall_time >= STALL_CHARGE:
		for e in enemies:
			e.keep_range = 0.0
			e.phased = false
			e.flicker_on = 0.0 # Stays lit from now on.
		GameState.announce("The last Scribbles charge in!", {"kind": "charge"})
	if before < STALL_CLEAR and _stall_time >= STALL_CLEAR:
		for e in enemies.duplicate():
			enemies.erase(e)
			e.queue_free()
		push_warning("Stalled page on Line %d cleared by the safety" % GameState.line)


func _line_cleared() -> void:
	if BossRush.active:
		_rush_breather()
		return
	var cfg := Balance.section("lines")
	var reward := GameState.line_reward(GameState.line)
	if page_event != "":
		Sketchbook.bump("page_events")
	if GameState.path != "":
		# A path from the fork sets the page's pay (a Challenge Page's beats its event's).
		reward *= GameState.path_value("reward_mult", 1.0)
		for i in int(GameState.path_value("stickers", 0.0)):
			GameState.add_sticker(GameState.roll_sticker())
		Gear.roll_drop(GameState.path, GameState.line) # A Treasure Page can leave a piece of gear.
	elif page_event != "":
		reward *= float(Balance.section("page_events").get("reward_mult", 1.5))
	GameState.clear_path()
	var earned := GameState.earn_shavings(reward)
	_set_event("")
	var regen := float(Balance.section("player")["regen_per_line_pct"]) + Sketchbook.bonus("regen") / 100.0 + GameState.note_bonus("page_heal") + Gear.page_heal()
	GameState.heal(GameState.max_hp * regen)
	GameState.announce("Page %d done!  +%d shavings" % [GameState.page_of(GameState.line), earned], {"kind": "shavings", "amount": earned})
	Audio.play("line_clear", 0.0)
	Audio.play_music("calm")
	GameState.complete_line()
	player.celebrate()
	_pause(float(cfg["pause_between_lines"]))
	if GameState.notes_due(GameState.line):
		GameState.offer_notes(GameState.line)
	if GameState.paths_due(GameState.line):
		GameState.offer_paths(GameState.line)


## The Boss Rush: a boss is down. A short breather (BossRush heals and offers a boon), then the
## next Book's boss on its own paper; after the last one, the results.
func _rush_breather() -> void:
	_set_event("")
	Audio.play("boss_beaten", 0.0)
	Audio.play_music("calm")
	player.celebrate()
	_pause(BossRush.BREATHER)
	BossRush.boss_down()


func _erase_doodle() -> void:
	GameState.request_hint("erased")
	Sketchbook.bump("erased")
	_state = State.ERASED
	_erase_phase = "rub"
	_state_timer = RUB_TIME
	_redrawn = false
	_spawn_queue.clear()
	_set_event("")
	GameState.clear_path()
	for e in enemies.duplicate():
		e.die(false)
	for shot in _shots.get_children():
		shot.queue_free()
	player.redraw_speed = 0.0
	shake(10.0)
	_erased_from = GameState.line
	GameState.announce("Erased!", {"kind": "erased"})
	Audio.play("erase", 0.0)
	Audio.play_music("calm")
	_eraser = EraserTool.new()
	_eraser.digital = String(GameState.world().get("tools", "")) == "digital"
	_eraser.touch = String(GameState.world().get("tools", "")) == "touch"
	_eraser.pixel = String(GameState.world().get("tools", "")) == "pixel"
	_eraser.chalk = String(GameState.world().get("tools", "")) == "chalk"
	_eraser.position = player.erase_tip() + Vector2(-240, -260)
	_eraser.target = player.erase_tip()
	_eraser.rubbing = true
	_fx.add_child(_eraser)


## The erase sequence: an eraser rubs the Doodle out, the page turns, then a pen
## draws the Doodle back in while the HP bar refills. Lines restart after that.
func _process_erase(delta: float) -> void:
	_state_timer -= delta
	match _erase_phase:
		"rub":
			# Top down: the eraser's corner follows each line from the head to the feet,
			# rubbing it out in the order the pen drew it.
			player.erased = clampf(1.0 - _state_timer / RUB_TIME, 0.0, 1.0)
			_eraser.target = player.erase_tip()
			if _state_timer <= 0.0:
				player.reveal = 0.0
				player.erased = 0.0
				spawn_splat(player.position + Vector2(0, -player.height * 0.5), Color(0.55, 0.5, 0.55, 0.22), player.height * 0.35)
				_eraser.leave()
				_eraser = null
				if Daily.active:
					# The Daily Page ends here: score it; Daily puts the notebook back after the results.
					_erase_phase = ""
					Daily.end_run()
					return
				GameState.apply_setback()
				page_turn_needed.emit()
				_erase_phase = "turn"
				_state_timer = TURN_TIME
		"turn":
			if _state_timer <= 0.0:
				_erase_phase = "draw"
				_redrawn = true
				player.redraw(REDRAW_SPEED)
				_pen = RedrawPen.new()
				_pen.digital = String(GameState.world().get("tools", "")) == "digital"
				_pen.touch = String(GameState.world().get("tools", "")) == "touch"
				_pen.pixel = String(GameState.world().get("tools", "")) == "pixel"
				_pen.chalk = String(GameState.world().get("tools", "")) == "chalk"
				_pen.position = player.reveal_tip() + Vector2(160, -220)
				_fx.add_child(_pen)
				Audio.play("pen", 0.0)
		"draw":
			GameState.set_hp(GameState.max_hp * player.reveal)
			if _pen != null:
				_pen.target = player.reveal_tip()
			if player.reveal >= 1.0:
				if _pen != null:
					_pen.leave()
					_pen = null
				_erase_phase = ""
				GameState.announce("Redrawn. Back to %s" % GameState.page_words(GameState.line), {"kind": "redrawn", "from": _erased_from, "to": GameState.line})
				_pause(1.6)


# --- Spawning ---------------------------------------------------------------

func _pick_enemy_type() -> String:
	var vpool := {} if Daily.active else volume_pool(GameState.line, GameState.world())
	if not vpool.is_empty():
		return _roll_weighted(vpool)
	var pool: Array[String] = []
	var weights: Array[float] = []
	var total := 0.0
	var defs: Dictionary = Balance.data["enemies"]
	var world_id := String(GameState.world().get("id", ""))
	var endless := bool(GameState.world().get("endless", false))
	for id: String in defs:
		var def: Dictionary = defs[id]
		if def.get("special", false) or not def.get("spawnable", true):
			continue
		if endless and GameState.world_volume(def.get("world")) == 2:
			continue # The Last Page is Volume 1's: Volume 2's Scribbles stay in their own Books.
		if def.has("world") and not endless:
			# World Scribbles only show up on their own kind of paper (one id, or a list of them).
			var home: Variant = def["world"]
			if (world_id not in home) if home is Array else String(home) != world_id:
				continue
		if Daily.active:
			# The Daily Page: the Book's own Scribbles from its first page, and more of them.
			if Daily.pool_line(def) <= GameState.line:
				pool.append(id)
				weights.append(Daily.pool_weight(def))
				total += weights[-1]
			continue
		if int(def["first_line"]) <= GameState.line:
			pool.append(id)
			weights.append(float(defs[id]["weight"]))
			total += weights[-1]
	var roll := randf() * total
	for i in pool.size():
		roll -= weights[i]
		if roll <= 0.0:
			return pool[i]
	return pool[0]


static func _roll_weighted(weights: Dictionary) -> String:
	var total := 0.0
	for id: String in weights:
		total += float(weights[id])
	var roll := randf() * total
	for id: String in weights:
		roll -= float(weights[id])
		if roll <= 0.0:
			return id
	return String(weights.keys()[0])


## The `volume_pools` settings for world `w` (a Volume 2+ Book), or {} for Volume 1, The Last Page
## and anything else that keeps the old every-Scribble-so-far pool.
static func volume_cfg(w: Dictionary) -> Dictionary:
	if bool(w.get("endless", false)):
		return {}
	var vol := int(w.get("volume", 1))
	if vol < 2:
		return {}
	return Balance.data.get("volume_pools", {}).get(str(vol), {})


## Who can walk a Volume 2+ Book's page on `line`, as {type_id: weight} (weights add up to 1):
## the Book's own Scribbles (`"world"` is its id) make up most of it; Scribbles of earlier Books
## of the same Volume share `earlier_share`; the curated Volume 1 guests (`guests`, or the
## world's own `guests`) share `guest_share_start` on the Book's first page down to `guest_share`
## on its last, and come inked through (see is_guest).
## Empty when `w` is not such a Book (Volume 1 and The Last Page keep their pool as it was).
static func volume_pool(line: int, w: Dictionary) -> Dictionary:
	var cfg := volume_cfg(w)
	if cfg.is_empty():
		return {}
	var vol := int(w.get("volume", 1))
	var wid := String(w.get("id", ""))
	var from := int(w.get("from_line", 0))
	var defs: Dictionary = Balance.data["enemies"]
	var own := {}
	var earlier := {}
	var guests := {}
	for id: String in defs:
		var def: Dictionary = defs[id]
		if def.get("special", false) or not def.get("spawnable", true) or int(def.get("first_line", 9999)) > line:
			continue
		var home: Variant = def.get("world")
		if home == null:
			continue
		var homes: Array = home if home is Array else [home]
		if wid in homes:
			own[id] = float(def.get("weight", 1.0))
			continue
		for x: Dictionary in Balance.data.get("worlds", []):
			if String(x.get("id", "")) in homes and int(x.get("volume", 1)) == vol and int(x.get("from_line", 0)) < from:
				earlier[id] = float(def.get("weight", 1.0))
				break
	var guest_cfg: Dictionary = w.get("guests", cfg.get("guests", {}))
	for id: String in guest_cfg:
		if defs.has(id) and int(defs[id].get("first_line", 9999)) <= line and float(guest_cfg[id]) > 0.0:
			guests[id] = float(guest_cfg[id])
	# The Book soaks through page by page: more guests on its first pages (`guest_share_start`),
	# down to `guest_share` by its last ones.
	var into := clampf(float(line - from) / 9.0, 0.0, 1.0)
	var guest_share := lerpf(float(cfg.get("guest_share_start", cfg.get("guest_share", 0.0))), float(cfg.get("guest_share", 0.0)), into)
	var share := {"own": 1.0, "earlier": float(cfg.get("earlier_share", 0.0)), "guests": guest_share}
	if earlier.is_empty():
		share["earlier"] = 0.0
	if guests.is_empty():
		share["guests"] = 0.0
	share["own"] = maxf(0.0, 1.0 - share["earlier"] - share["guests"]) if not own.is_empty() else 0.0
	var out := {}
	for group: Array in [[own, share["own"]], [earlier, share["earlier"]], [guests, share["guests"]]]:
		var g: Dictionary = group[0]
		var sum := 0.0
		for id: String in g:
			sum += float(g[id])
		if sum <= 0.0 or float(group[1]) <= 0.0:
			continue
		for id: String in g:
			out[id] = float(out.get(id, 0.0)) + float(g[id]) / sum * float(group[1])
	var total := 0.0
	for id: String in out:
		total += float(out[id])
	if total <= 0.0:
		return {}
	for id: String in out:
		out[id] = float(out[id]) / total
	return out


## True if `type_id` walks Volume 2+ Book `w` as a guest from Volume 1: it comes inked through,
## in grey. Bosses, Smudges and other specials never do.
static func is_guest(type_id: String, w: Dictionary) -> bool:
	if volume_cfg(w).is_empty():
		return false
	var def: Dictionary = Balance.data["enemies"].get(type_id, {})
	if def.is_empty() or def.get("special", false) or def.get("boss", false):
		return false
	return GameState.world_volume(def.get("world")) < int(w.get("volume", 1))


## Picks how this Line's Scribbles arrive (weights and first Lines in `waves.patterns`).
func _pick_wave_pattern() -> void:
	var patterns: Dictionary = Balance.section("waves").get("patterns", {})
	var total := 0.0
	var pool: Array[String] = []
	for id: String in patterns:
		if int(patterns[id]["first_line"]) <= GameState.line:
			pool.append(id)
			total += float(patterns[id]["weight"])
	wave_pattern = "trickle"
	var roll := randf() * total
	for id in pool:
		roll -= float(patterns[id]["weight"])
		if roll <= 0.0:
			wave_pattern = id
			break
	_side_bag.clear()


## An Elite is one of the tougher kinds that can show up on this Line.
func _pick_elite_type() -> String:
	for i in 8:
		var id := _pick_enemy_type()
		if Balance.enemy(id).get("splits_into", "") == "" and id not in ["fast", "crumbs", "paper", "bug"]:
			return id
	return "tanky" if GameState.line >= 6 else "basic"


## Spawns the next group from the queue, laid out by this Line's pattern. Returns how many.
func _spawn_burst() -> int:
	var patterns: Dictionary = Balance.section("waves").get("patterns", {})
	var size := int(patterns.get(wave_pattern, {}).get("burst", 1))
	var batch: Array[String] = []
	while batch.size() < size and not _spawn_queue.is_empty():
		var next: String = _spawn_queue[0]
		if next.begins_with("elite:") or next == "smudge" or Balance.enemy(next).get("boss", false):
			if batch.is_empty():
				batch.append(_spawn_queue.pop_front())
			break # Bosses, Smudges and Elites make their own entrance.
		batch.append(_spawn_queue.pop_front())
	if batch.size() == 1 and (wave_pattern == "trickle" or batch[0].begins_with("elite:") or Balance.enemy(batch[0]).get("special", false)):
		_spawn_enemy(batch[0])
		return 1
	var r := play_rect.grow(-30.0)
	match wave_pattern:
		"swarm":
			# A bunch from one spot on an edge; the next bunch comes from another side.
			var spot := _edge_point(_next_side(), randf_range(0.2, 0.8))
			for id in batch:
				_spawn_at(id, spot + Vector2(randf_range(-60, 60), randf_range(-60, 60)))
		"rows":
			# A row spread evenly along an edge; the next row marches in from another side.
			var side := _next_side()
			for i in batch.size():
				_spawn_at(batch[i], _edge_point(side, (i + 0.5) / batch.size()))
		"ring":
			# Evenly around the page, all closing in at once.
			var start := randf() * TAU
			for i in batch.size():
				_spawn_at(batch[i], _around_player(Vector2.from_angle(start + TAU * i / batch.size())))
		_:
			for id in batch:
				_spawn_enemy(id)
	return batch.size()


var _side_bag: Array[int] = []

## The next edge for a swarm or a row: all four sides in a shuffled order, then again, never the
## same side twice in a row, so a Line comes at the Doodle from all around.
func _next_side() -> int:
	if _side_bag.is_empty():
		_side_bag = [0, 1, 2, 3]
		_side_bag.shuffle()
		if _side_bag[0] == _wave_side:
			_side_bag.reverse()
	_wave_side = _side_bag.pop_front()
	return _wave_side


## A point on edge `side` (0 top, 1 right, 2 bottom, 3 left), `t` (0..1) of the way along it.
func _edge_point(side: int, t: float) -> Vector2:
	var r := play_rect.grow(-30.0)
	match side:
		0: return Vector2(lerpf(r.position.x, r.end.x, t), r.position.y)
		1: return Vector2(r.end.x, lerpf(r.position.y, r.end.y, t))
		2: return Vector2(lerpf(r.position.x, r.end.x, t), r.end.y)
	return Vector2(r.position.x, lerpf(r.position.y, r.end.y, t))


## Where a ray from `from` along `dir` leaves the page (just inside its edge).
func _edge_toward(from: Vector2, dir: Vector2) -> Vector2:
	var r := play_rect.grow(-30.0)
	var tx := INF
	var ty := INF
	if absf(dir.x) > 0.001:
		tx = ((r.end.x if dir.x > 0.0 else r.position.x) - from.x) / dir.x
	if absf(dir.y) > 0.001:
		ty = ((r.end.y if dir.y > 0.0 else r.position.y) - from.y) / dir.y
	return from + dir * minf(tx, ty)


func _spawn_at(type_id: String, pos: Vector2) -> void:
	var r := play_rect.grow(-20.0)
	pos = Vector2(clampf(pos.x, r.position.x, r.end.x), clampf(pos.y, r.position.y, r.end.y))
	# On a wide screen a row or swarm from a far edge would take ages to arrive: pull it in.
	var reach := float(Balance.section("waves").get("spawn_radius", 560.0)) * 1.15
	if pos.distance_to(player.position) > reach:
		pos = player.position + (pos - player.position).normalized() * reach
	if pos.distance_to(player.position) < 200.0:
		pos = player.position + (pos - player.position).normalized() * 200.0
	_place_enemy(Enemy.new(), type_id, pos)


## Scribbles crawl in from just inside the edges of the page.
func _spawn_enemy(type_id: String) -> void:
	if type_id.begins_with("elite:"):
		_spawn_elite(type_id.trim_prefix("elite:"))
		return
	var pos := _edge_spawn_point()
	for attempt in 6:
		if pos.distance_to(player.position) > 260.0:
			break
		pos = _edge_spawn_point()
	if Balance.enemy(type_id).get("from_top", false):
		# Notifications drop in from the top of the screen.
		pos = _around_player(Vector2(randf_range(-0.7, 0.7), -1.0).normalized())
	if int(Balance.enemy(type_id).get("formation", 0)) > 1:
		_spawn_formation(type_id, pos)
		return
	_place_enemy(Enemy.new(), type_id, pos)
	# Crumbs and the like arrive as a little group.
	for i in int(Balance.enemy(type_id).get("group", 1)) - 1:
		_place_enemy(Enemy.new(), type_id, pos + Vector2(randf_range(-45, 45), randf_range(-45, 45)))


## Block Invaders arrive as a row, side by side across the way they're coming in, all hopping in
## step (they share one hop timer).
func _spawn_formation(type_id: String, center: Vector2, reveal_from := 0.0) -> void:
	var n := int(Balance.enemy(type_id).get("formation", 1))
	var across := (player.position - center).normalized().orthogonal()
	if across == Vector2.ZERO:
		across = Vector2.RIGHT
	var gap := float(Balance.enemy(type_id).get("size", 40)) * 1.3
	var first: Enemy = null
	for i in n:
		var e := Enemy.new()
		_place_enemy(e, type_id, center + across * (i - (n - 1) * 0.5) * gap)
		e.reveal = reveal_from
		if first == null:
			first = e
		else:
			e._step_timer = first._step_timer
			e.speed = first.speed


## An Elite and its escort, all from one spot on the edge.
func _spawn_elite(type_id: String) -> void:
	var pos := _edge_spawn_point()
	for attempt in 6:
		if pos.distance_to(player.position) > 300.0:
			break
		pos = _edge_spawn_point()
	var e := Enemy.new()
	_place_enemy(e, type_id, pos)
	e.make_elite()
	shake(4.0)
	for i in int(Balance.section("waves").get("elite_escorts", 0)):
		if _spawn_queue.is_empty():
			break
		var id: String = _spawn_queue[0]
		if id.begins_with("elite:") or Balance.enemy(id).get("special", false):
			break
		_spawn_queue.pop_front()
		_spawn_at(id, pos + Vector2.from_angle(TAU * i / 4.0) * 55.0)


## Where the next Scribble walks in from. Spawns go round the Doodle like a clock hand (the golden
## angle, plus a little jitter), so one after another they come from every side. They start at the
## same distance all round (`waves.spawn_radius`), or at the page's edge if that's nearer, so the
## ones from the far sides of a wide screen don't arrive long after the rest.
func _edge_spawn_point() -> Vector2:
	_spawn_angle = fmod(_spawn_angle + 2.39996 + randf_range(-0.35, 0.35), TAU)
	return _around_player(Vector2.from_angle(_spawn_angle))


## A spawn point in direction `dir` from the Doodle: `spawn_radius` away, or the page's edge if nearer.
func _around_player(dir: Vector2) -> Vector2:
	var edge := _edge_toward(player.position, dir)
	var reach := float(Balance.section("waves").get("spawn_radius", 560.0))
	return player.position + dir * minf(player.position.distance_to(edge), reach)


func _place_enemy(e: Enemy, type_id: String, pos: Vector2) -> void:
	e.battlefield = self
	e.setup(type_id, GameState.line)
	if Daily.active:
		Daily.tweak(e)
	elif is_guest(type_id, GameState.world()):
		e.ink_through(Color(String(volume_cfg(GameState.world()).get("guest_ink", "#56648a"))))
	e.position = pos
	e.died.connect(_on_enemy_died)
	enemies.append(e)
	_actors.add_child(e)
	var first_time := Sketchbook.meet(type_id)
	if type_id == "smudge":
		GameState.announce("A Smudge appeared!", {"kind": "smudge"})
		shake(5.0)
	elif Balance.enemy(type_id).get("boss", false):
		GameState.announce(String(Balance.enemy(type_id).get("name", type_id)).to_upper() + "!", {"kind": "boss", "id": type_id})
		shake(12.0)
	elif first_time and type_id != "basic":
		Audio.play("discover")
		GameState.announce("New Scribble: %s! (see the Field Guide)" % String(Balance.enemy(type_id).get("name", type_id)), {"kind": "scribble", "id": type_id})


func _on_enemy_died(e: Enemy, rewarded: bool) -> void:
	enemies.erase(e)
	if rewarded:
		Sketchbook.count_kill(e.type_id)
		GameState.earn_shavings(e.shavings * GameState.path_value("kill_mult", 1.0) * (1.0 if e.is_special else float(Balance.section("waves").get("shavings_mult", 1.0))))
		spawn_splat(e.position + Vector2(0, -e.height * 0.3), e.ink_color, e.height * 0.25)
		spawn_erase(e)
		Audio.play("splat")
		_drop_loot(e)
		if e.poison > 0:
			spread_poison(e)
		var def := Balance.enemy(e.type_id)
		if e.stolen > 0:
			GameState.add_shavings(e.stolen)
			spawn_combo_text(e.body_center() + Vector2(0, -e.height * 0.6), "+%d back!" % e.stolen, Ink.HIT)
		if e.rebuilds > 0.0 and not e.rebuilt and _state != State.ERASED:
			# Skeleton Doodle: the bones pull back together once, weaker.
			var again := Enemy.new()
			_place_enemy(again, e.type_id, e.position)
			again.rebuilt = true
			again.max_hp *= e.rebuilds
			again.hp = again.max_hp
			again.reveal = -1.0
			spawn_combo_text(e.body_center() + Vector2(0, -e.height * 0.5), "REBUILDS!", e.ink_color)
		if e.type_id == "exam_question":
			_question_answered(e)
		if def.get("boss", false):
			# A boss takes its helpers with it (parts, questions, tentacles).
			for x in enemies.duplicate():
				if not bool(Balance.enemy(x.type_id).get("spawnable", true)):
					x.die(false)
		if def.has("splits_into") and _state != State.ERASED:
			# Long Division: two smaller halves pop out on either side.
			var n := int(def.get("split_count", 2))
			if e.body == "ink_slime": Audio.play("slime_split")
			if def.has("split_text"):
				spawn_combo_text(e.body_center() + Vector2(0, -e.height * 0.5), String(def["split_text"]), e.ink_color)
			for i in n:
				var side := Vector2(cos(TAU * i / n + 0.6), sin(TAU * i / n + 0.6)) * 28.0
				var half := Enemy.new()
				_place_enemy(half, String(def["splits_into"]), e.position + side)
				half.reveal = float(def.get("split_reveal", 0.6)) # A Rider falls off whole; halves are drawn in.
				half._knockback = side * 6.0
	enemies_left_changed.emit(enemies.size() + _spawn_queue.size())


func _drop_loot(e: Enemy) -> void:
	if Daily.active:
		return # The Daily Page's loadout is fixed: no drops, no Ink, no outfits.
	var loot := Balance.section("loot")
	if Balance.enemy(e.type_id).get("boss", false):
		var drops := randi_range(int(loot["boss_drops_min"]), int(loot["boss_drops_max"]))
		if randf() < Sketchbook.bonus("boss_extra_loot") / 100.0:
			drops += 1
		var got := GameState.add_boss_loot(drops, GameState.boss_loot_weights())
		var showcase := GameState.showcase_drop(e.type_id)
		if not showcase.is_empty():
			GameState.announce("First time beaten: a %s for you!" % GameState.weapon_name(showcase), {"kind": "drop", "weapons": [showcase]})
		var ink := Sketchbook.boss_ink(GameState.line)
		Sketchbook.add_ink(ink)
		spawn_ink_drip(e.position + Vector2(0, -e.height * 0.5))
		GameState.announce("%s beaten! +%d Ink" % [String(Balance.enemy(e.type_id).get("name", "Boss")), ink], {"kind": "ink", "amount": ink})
		Sketchbook.bump("bosses")
		if Sketchbook.friend != "":
			Sketchbook.bump("boss_with_" + Sketchbook.friend) # Achievements for beating a boss with a friend along.
		GameState.boss_beaten_stars()
		GameState.boss_story(e.type_id, e.get_global_transform_with_canvas() * (e.body_center() - e.position))
		Audio.play("boss_beaten", 0.0)
		Audio.play_music("calm")
		GameState.announce("Dropped: " + ", ".join(PackedStringArray(got.map(func(w: Dictionary) -> String: return GameState.weapon_name(w)))), {"kind": "drop", "weapons": got})
		shake(14.0)
	var sticker_drops: Dictionary = Balance.section("stickers")["drops"]
	var kind_key := "boss" if Balance.enemy(e.type_id).get("boss", false) else ("elite" if e.elite else ("smudge" if e.type_id == "smudge" else ""))
	if kind_key != "" and randf() < float(sticker_drops.get(kind_key, 0.0)) * (1.0 + GameState.note_bonus("sticker_drops")):
		GameState.add_sticker(GameState.roll_sticker())
	if kind_key in ["boss", "elite"]:
		Gear.roll_drop(kind_key, GameState.line)
		var gem := GameState.roll_gem_drop(kind_key)
		if gem != "":
			spawn_combo_text(e.body_center() + Vector2(0, -e.height * 0.9), "GEM!", GameState.gem_color(gem))
	if e.elite:
		GameState.announce("Elite beaten!", {"kind": "elite_down"})
		if randf() < float(Balance.section("waves").get("elite_drop_chance", 0.0)):
			var w := GameState.roll_weapon(GameState.smudge_loot_weights())
			GameState.add_weapon(w)
			GameState.announce("The Elite dropped a %s!" % GameState.weapon_name(w), {"kind": "drop", "weapons": [w]})
			GameState.celebrate(w)
			Audio.play("loot", 0.0)
	match e.type_id:
		"smudge":
			var w := GameState.roll_weapon(GameState.smudge_loot_weights())
			GameState.add_weapon(w)
			GameState.announce("The Smudge dropped a %s!" % GameState.weapon_name(w), {"kind": "drop", "weapons": [w]})
			GameState.celebrate(w)
			Audio.play("loot", 0.0)
			shake(6.0)


# --- Called by enemies and weapons -----------------------------------------

func enemy_attacks(e: Enemy) -> void:
	if e.keep_range > 0.0:
		# Bows and Typing Bubbles lock their aim when they start winding up.
		var target := e.aim_at if (e.gear == "bow" or e.windup > 0.0) else ring.position
		var aim := (target - e.body_center()).normalized()
		var copies: Array[String] = []
		if e.copies_ring:
			copies = e.copied_ring()
		var count := copies.size() if not copies.is_empty() else e.shot_count
		for i in count:
			# An angry boss throws a fan of shots (`shot_count`); the middle one aims at you.
			var shot := EnemyShot.new()
			shot.battlefield = self
			shot.position = e.body_center()
			shot.velocity = aim.rotated((i - (count - 1) * 0.5) * 0.28) * e.shot_speed
			shot.damage = e.damage
			shot.source = e.type_id
			shot.shooter = e
			shot.kind = "arrow" if e.gear == "bow" else String(Balance.enemy(e.type_id).get("shot", "blot"))
			shot.color = e.ink_color
			if not copies.is_empty():
				shot.weapon_type = copies[i] # The Mirror throws your own weapons back at you.
			_shots.add_child(shot)
		Audio.play("bow" if e.gear == "bow" else ("letter_throw" if e.mirror_walk else "blot"))
		return
	hurt_player(e.damage, e.type_id)


## `e` throws `count` of its shots from `from` (not from its body) at the Doodle, in a fan: the
## Metronome's notes, flung from its swinging weight.
func throw_shots(e: Enemy, from: Vector2, count: int) -> void:
	var aim := (ring.position - from).normalized()
	for i in count:
		var shot := EnemyShot.new()
		shot.battlefield = self
		shot.position = from
		shot.velocity = aim.rotated((i - (count - 1) * 0.5) * 0.35) * e.shot_speed
		shot.damage = e.damage * 0.6
		shot.source = e.type_id
		shot.kind = String(Balance.enemy(e.type_id).get("shot", "blot"))
		shot.color = e.ink_color
		_shots.add_child(shot)
	Audio.play("blot")


## True if `e` is inside a Chalk Dust cloud (not a cloud itself): weapons can't aim at it.
func hidden_in_dust(e: Enemy) -> bool:
	if e.dust_radius > 0.0:
		return false
	for d in _dust:
		if is_instance_valid(d) and not d.dying and e.body_center().distance_squared_to(d.body_center()) < d.dust_radius * d.dust_radius:
			return true
	return false


## The Final Exam writes `count` questions on the board round itself; while any is left it's
## shielded (see Enemy.damage_taken_mult).
func write_questions(from: Enemy, count: int) -> void:
	var r := play_rect.grow(-80.0)
	for i in count:
		var a := PI * 0.5 + (i - (count - 1) * 0.5) * 0.9
		var e := Enemy.new()
		_place_enemy(e, "exam_question", (from.position + Vector2.from_angle(a) * 230.0).clamp(r.position, r.end))
		e.reveal = 0.4
	spawn_combo_text(from.body_center() + Vector2(0, -from.height * 0.7), "Q1 Q2 Q3", from.ink_color)
	shake(5.0)
	enemies_left_changed.emit(enemies.size() + _spawn_queue.size())


## A broken question cracks the Exam's chalk shield: a chalk zap flies back to the Exam and one
## arc of its shield ring goes (see Enemy._draw_exam); the last one shatters it.
func _question_answered(q: Enemy) -> void:
	for x in enemies:
		if x.questions <= 0 or x.dying:
			continue
		var fx := _effect(InkEffect.Kind.ZAP, q.body_center(), 0.35)
		fx.direction = x.body_center() - q.body_center()
		fx.color = Color(1, 1, 1)
		x.hit_flash = 0.4
		var last := questions_left(x) == 0
		var pulse := _effect(InkEffect.Kind.PULSE, x.body_center(), 0.5 if last else 0.3)
		pulse.size = x.height * (0.9 if last else 0.6)
		pulse.color = Color(1, 1, 1)
		if last:
			shake(6.0)
			Audio.play("blast")
		x.queue_redraw()


func questions_left(from: Enemy) -> int:
	var n := 0
	for e in enemies:
		if e.type_id == "exam_question" and not e.dying:
			n += 1
	return n


## The Ink Kraken raises `count` tentacles spread round the edges of the page.
func raise_tentacles(from: Enemy, count: int) -> void:
	var r := play_rect.grow(-70.0)
	var c := r.get_center()
	for i in count:
		var dir := Vector2.from_angle(TAU * i / count + randf_range(-0.25, 0.25) + PI * 0.25)
		var t := Enemy.new()
		_place_enemy(t, "kraken_tentacle", _edge_toward(c, dir).clamp(r.position, r.end))
		t.reveal = 0.2
		t._attack_timer = randf_range(0.8, 2.4)
	shake(6.0)
	enemies_left_changed.emit(enemies.size() + _spawn_queue.size())


func tentacles_left() -> int:
	var n := 0
	for e in enemies:
		if e.type_id == "kraken_tentacle" and not e.dying:
			n += 1
	return n


## The Machine starts drawing a part next to itself (see Enemy._build).
func spawn_part(from: Enemy, kind: String) -> Enemy:
	var r := play_rect.grow(-80.0)
	var side := -1.0 if from.built.size() % 2 == 0 else 1.0
	var e := Enemy.new()
	_place_enemy(e, "machine_part", (from.position + Vector2(side * 200.0, 90.0)).clamp(r.position, r.end))
	e.word = kind
	e.reveal = 0.4
	enemies_left_changed.emit(enemies.size() + _spawn_queue.size())
	return e


## Pop Quiz: poof, it swaps places with another Scribble (not a boss).
func quiz_swap(q: Enemy) -> void:
	var others := enemies.filter(func(x: Enemy) -> bool: return x != q and not x.dying and not x.is_special and x.reveal >= 1.0)
	if others.is_empty():
		return
	var o: Enemy = others.pick_random()
	var p := q.position
	q.position = o.position
	o.position = p
	q._trail.clear()
	o._trail.clear()
	spawn_splat(q.body_center(), Color(1, 1, 1, 0.5), 16.0)
	spawn_splat(o.body_center(), Color(1, 1, 1, 0.5), 16.0)
	spawn_combo_text(q.body_center() + Vector2(0, -q.height * 0.6), "?!", q.ink_color)


## The Broken Sign loses the last `count` letters of its word; each falls off and fights as a
## Fallen Letter.
func drop_letters(from: Enemy, count: int) -> void:
	for i in mini(count, from.word.length() - 1):
		var ch := from.word[from.word.length() - 1]
		from.word = from.word.substr(0, from.word.length() - 1)
		var e := Enemy.new()
		_place_enemy(e, "neon_letter", from.position + Vector2((i - 0.5) * 120.0, 60.0))
		e.letter = ch
		e.reveal = 0.4
	shake(8.0)
	enemies_left_changed.emit(enemies.size() + _spawn_queue.size())


## A boss calls in helpers (The Big Spill shakes Crumbs loose).
func summon(from: Enemy, type_id: String) -> void:
	if enemies.size() >= 40 or _state == State.ERASED:
		return
	if int(Balance.enemy(type_id).get("formation", 0)) > 1:
		_spawn_formation(type_id, from.position + (player.position - from.position).normalized() * 90.0, 0.3)
		Audio.play("splat")
		enemies_left_changed.emit(enemies.size() + _spawn_queue.size())
		return
	for i in int(Balance.enemy(type_id).get("group", 1)):
		var e := Enemy.new()
		_place_enemy(e, type_id, from.position + Vector2(randf_range(-60, 60), randf_range(-30, 40)))
		e.reveal = 0.3
	Audio.play("splat")
	enemies_left_changed.emit(enemies.size() + _spawn_queue.size())


## Damage the Doodle has taken this session, by Scribble type (for tuning).
var damage_taken_by: Dictionary = {}

## Stalled-page safety: seconds this page has gone without a single Scribble leaving it.
## A page must never get stuck (it happened once in a long test with a few Scribbles that
## nothing could reach), so stragglers charge in after STALL_CHARGE seconds and any that
## still haven't gone are taken off the page after STALL_CLEAR. Not on boss pages.
const STALL_CHARGE := 40.0
const STALL_CLEAR := 75.0
var _stall_time := 0.0
var _stall_count := -1


## Something reached the Doodle: an attack or an ink blot.
func hurt_player(amount: float, source := "") -> void:
	if _state == State.ERASED or lifted > 0.0:
		return
	if randf() < Gear.dodge_chance():
		# The charm's dodge: the hit misses completely.
		spawn_combo_text(player.position + Vector2(0, -player.height * 1.1), "dodge!", Ink.PLAYER)
		Audio.play("dodge")
		return
	if source != "":
		damage_taken_by[source] = float(damage_taken_by.get(source, 0.0)) + amount
	GameState.damage_player(amount)
	Audio.play("hurt")
	player.flinch()
	# The bigger the bite out of the Doodle's HP, the harder the page jolts.
	shake(clampf(2.0 + amount / maxf(GameState.max_hp, 1.0) * 80.0, 2.0, 12.0))
	if GameState.hp <= 0.0:
		_erase_doodle()
	elif friend != null:
		friend.on_hurt(amount)


## Pushes overlapping Scribbles apart so they crowd around instead of stacking.
## Once a frame their spots go into a grid of cells as wide as the biggest overlap, so each one
## only checks the cells round it instead of the whole crowd (60 Scribbles: 3600 checks → ~300).
func separation(e: Enemy) -> Vector2:
	if _sep_frame != Engine.get_process_frames():
		_sep_snapshot()
	var push := Vector2.ZERO
	var c := Vector2i((e.position / _sep_cell).floor())
	for cx in range(c.x - 1, c.x + 2):
		for cy in range(c.y - 1, c.y + 2):
			var cell: Variant = _sep_cells.get(Vector2i(cx, cy))
			if cell == null:
				continue
			for i: int in cell:
				if _sep_who[i] == e:
					continue
				var d := e.position - _sep_pos[i]
				var min_d := (e.hit_radius + _sep_r[i]) * 1.1
				var d2 := d.length_squared()
				if d2 < min_d * min_d and d2 > 0.0001:
					var dist := sqrt(d2)
					push += d / dist * (min_d - dist) * 6.0
	return push


func _sep_snapshot() -> void:
	_sep_frame = Engine.get_process_frames()
	var n := enemies.size()
	_sep_who = enemies.duplicate()
	_sep_pos.resize(n)
	_sep_r.resize(n)
	var big := 1.0
	for i in n:
		_sep_pos[i] = enemies[i].position
		_sep_r[i] = enemies[i].hit_radius
		big = maxf(big, enemies[i].hit_radius)
	_sep_cell = big * 2.2
	_sep_cells.clear()
	for i in n:
		var k := Vector2i((_sep_pos[i] / _sep_cell).floor())
		if _sep_cells.has(k):
			(_sep_cells[k] as Array).append(i)
		else:
			_sep_cells[k] = [i]


func enemies_in_cone(origin: Vector2, dir: Vector2, reach: float, half_angle: float) -> Array[Enemy]:
	var out: Array[Enemy] = []
	for e in enemies:
		var to := e.body_center() - origin
		var d := to.length()
		if d > reach + e.hit_radius * 0.5:
			continue
		if (d < e.hit_radius or absf(dir.angle_to(to)) <= half_angle) and e.is_targetable():
			out.append(e)
	return out


func player_body_radius() -> float:
	return float(Balance.section("player").get("body_radius", 26.0))


## The targetable Scribble inside the weapon ring (closer to the Doodle than `ring_radius`)
## that is nearest to `origin` and within `reach` of it, or null.
func nearest_inside_ring(origin: Vector2, ring_radius: float, reach: float) -> Enemy:
	var best: Enemy = null
	var best_d := INF
	for e in enemies:
		if e.body_center().distance_to(ring.position) > ring_radius or not e.is_targetable():
			continue
		var d := origin.distance_to(e.body_center())
		if d <= reach + e.hit_radius and d < best_d:
			best_d = d
			best = e
	return best


func nearest_in_cone(origin: Vector2, dir: Vector2, reach: float, half_angle: float) -> Enemy:
	var best: Enemy = null
	var best_d := INF
	for e in enemies_in_cone(origin, dir, reach, half_angle):
		var d := origin.distance_squared_to(e.body_center())
		if d < best_d:
			best_d = d
			best = e
	return best


func first_enemy_hit(pos: Vector2, radius: float) -> Enemy:
	for e in enemies:
		if e.touches(pos, radius) and e.is_targetable():
			return e
	return null


func blast(pos: Vector2, radius: float, damage: float, color: Color, spared: Enemy = null, element := "", bonus := {}) -> void:
	for e in enemies.duplicate():
		if e != spared and e.touches(pos, radius) and e.is_targetable():
			e.take_hit(damage, e.body_center() - pos, 220.0, element, bonus)
	Audio.play("blast")
	var fx := _effect(InkEffect.Kind.BLAST, pos, 0.45)
	fx.size = radius
	fx.color = color
	shake(3.0)


func spawn_projectile(kind: String, origin: Vector2, velocity: Vector2, damage: float, reach: float,
		aoe: float, color: Color, glow: float) -> Projectile:
	var p := Projectile.new()
	p.battlefield = self
	p.kind = kind
	p.position = origin
	p.velocity = velocity
	p.damage = damage
	p.max_range = reach
	p.aoe_radius = aoe
	p.glow_color = color
	p.glow_strength = glow
	_shots.add_child(p)
	return p


## A shot glancing off a shield: a little star of ink sparks.
func spawn_block(pos: Vector2, label := "blocked") -> void:
	Audio.play("block")
	var fx := _effect(InkEffect.Kind.TEXT, pos + Vector2(0, -10), 0.5)
	fx.label = label
	fx.color = Ink.PLAYER


func spawn_slash(origin: Vector2, dir: Vector2, reach: float, half_angle: float, color: Color) -> void:
	var fx := _effect(InkEffect.Kind.SLASH, origin, 0.25)
	fx.direction = dir
	fx.size = reach
	fx.spread = half_angle
	fx.color = color


## A flamethrower's puff of fire along a cone (fire colours, or icy for the Frost Spray).
func spawn_flame(origin: Vector2, dir: Vector2, reach: float, half_angle: float, color: Color) -> void:
	var fx := _effect(InkEffect.Kind.FLAME, origin, 0.3)
	fx.direction = dir
	fx.size = reach
	fx.spread = half_angle
	fx.color = color


## Click weapons: a click ripple and the cursor tapping at `pos`.
func spawn_click(pos: Vector2, color: Color, size := 22.0) -> void:
	var fx := _effect(InkEffect.Kind.CLICK, pos, 0.35)
	fx.color = color
	fx.size = size


## Click weapons: a selection box `half` its size around `center`, with an optional label.
func spawn_select(center: Vector2, half: Vector2, color: Color, duration := 0.45, label := "") -> void:
	var fx := _effect(InkEffect.Kind.SELECT, center, duration)
	fx.color = color
	fx.direction = half
	fx.label = label


## Every Scribble whose body touches the box `half` its size around `center`.
func enemies_in_box(center: Vector2, half: Vector2) -> Array[Enemy]:
	var out: Array[Enemy] = []
	var box := Rect2(center - half, half * 2.0)
	for e in enemies:
		if e.is_targetable() and box.grow(e.body_width()).has_point(e.body_center()):
			out.append(e)
	return out

## Big Ink splash where a boss fell.
func spawn_ink_drip(pos: Vector2) -> void:
	spawn_splat(pos, Ink.PLAYER, 40.0)
	var fx := _effect(InkEffect.Kind.TEXT, pos + Vector2(0, -40), 1.6)
	fx.label = "+Ink"
	fx.color = Ink.PLAYER


## Enemy ink blots and arrows currently in flight (for the Bookworm).
func incoming_shots() -> Array:
	return _shots.get_children().filter(func(n: Node) -> bool: return n is EnemyShot and not n.is_queued_for_deletion())


## The Ink Pot healing the Doodle: a "+N" in fresh ink.
func spawn_heal(pos: Vector2, amount: float) -> void:
	var fx := _effect(InkEffect.Kind.TEXT, pos, 1.0)
	fx.label = "+%d" % SaveFile.count(round(amount))
	fx.color = Color("#2a6cbf")
	Audio.play("blot")


const MAX_STAINS := 50

func spawn_splat(pos: Vector2, color: Color, size: float) -> void:
	var fx := InkEffect.new()
	fx.kind = InkEffect.Kind.SPLAT
	fx.position = pos
	fx.duration = 3.5
	fx.color = color
	fx.size = size
	_stains.add_child(fx)
	# Keep the page from filling up with old stains in a big fight.
	var splats := 0
	var oldest: Node = null
	for c in _stains.get_children():
		if c is InkEffect and not c.is_queued_for_deletion():
			splats += 1
			if oldest == null:
				oldest = c
	if splats > MAX_STAINS and oldest != null:
		oldest.queue_free()


## Damage numbers on screen at once; past this, hits join the nearest number or go unshown.
const MAX_NUMBERS := 18
## Hits on the same Scribble this soon after its last number add up into that number.
const MERGE_WINDOW := 0.4
var _numbers: Array[InkEffect] = []

## `from` (the Scribble hit) lets quick hits on it merge into one growing number.
func spawn_damage_text(pos: Vector2, amount: float, color := Color(0, 0, 0, 0), crit := false, from: Enemy = null) -> void:
	if crit:
		_crit_feedback()
	if not Settings.damage_numbers:
		return
	if crit and _crits_showing() < 3:
		# At most 3 big crit bursts at once, so a swarm doesn't turn into confetti.
		var burst := _effect(InkEffect.Kind.CRIT, pos + Vector2(randf_range(-10, 10), -6), 0.75)
		burst.label = str(SaveFile.count(ceil(amount)))
		burst.color = Color("c0392b") if color.a == 0.0 else color
		burst.size = 40.0
		burst.z_index = 5
		return
	var col := Color("c0392b") if crit else (Ink.PLAYER if color.a == 0.0 else color)
	for i in range(_numbers.size() - 1, -1, -1):
		if not is_instance_valid(_numbers[i]) or _numbers[i].is_queued_for_deletion():
			_numbers.remove_at(i)
	var join := _number_to_join(pos, col, from)
	if join != null:
		join.add_hit(amount)
		return
	if _numbers.size() >= MAX_NUMBERS:
		return
	var fx := _effect(InkEffect.Kind.NUMBER, pos + Vector2(randf_range(-10, 10), randf_range(-4, 4)), 0.75)
	fx.value = amount
	fx.label = str(SaveFile.count(ceil(amount)))
	fx.color = col
	fx.size = 30.0 if crit else 22.0
	fx.source_id = from.get_instance_id() if from != null else 0
	fx.z_index = 4
	_numbers.append(fx)


## The number a new hit should add to: this Scribble's own recent one, or (when the page is
## already full of numbers) the nearest one of the same color.
func _number_to_join(pos: Vector2, col: Color, from: Enemy) -> InkEffect:
	var id := from.get_instance_id() if from != null else 0
	var best: InkEffect = null
	var best_d := 90.0
	for n in _numbers:
		if n.color != col:
			continue
		if id != 0 and n.source_id == id and n.age() < MERGE_WINDOW:
			return n
		var d := n.position.distance_to(pos)
		if _numbers.size() >= MAX_NUMBERS and d < best_d:
			best = n
			best_d = d
	return best


const MAX_SMUDGES := 24

## A pencil smudge rubbed onto the paper where a weapon hit, smeared the way it hit. Fades fast.
func spawn_smudge(pos: Vector2, dir: Vector2) -> void:
	if _smudges.get_child_count() >= MAX_SMUDGES:
		_smudges.get_child(0).free()
	var fx := InkEffect.new()
	fx.kind = InkEffect.Kind.SMUDGE
	fx.position = pos
	fx.direction = dir
	fx.size = randf_range(7.0, 11.0)
	fx.duration = 1.4
	fx.modulate.a = 0.0
	_smudges.add_child(fx)


const MAX_ERASES := 10

## A Scribble beaten: scribbled out in pencil while eraser crumbs flick off it.
func spawn_erase(e: Enemy) -> void:
	var n := 0
	for fx in _fx.get_children():
		if fx is InkEffect and fx.kind == InkEffect.Kind.ERASE:
			n += 1
	if n >= MAX_ERASES:
		return
	var fx := _effect(InkEffect.Kind.ERASE, e.body_center(), 0.5)
	fx.size = clampf(e.height, 30.0, 140.0)
	fx.z_index = 3
	Audio.play("scratch", 0.15)


func _crits_showing() -> int:
	var n := 0
	for fx in _fx.get_children():
		if fx is InkEffect and fx.kind == InkEffect.Kind.CRIT:
			n += 1
	return n


## A crit lands with a sharp snap and a small kick of the page. (It used to freeze the game for a
## moment, "hit-stop", but with lots of crits that made the whole fight stutter.)
func _crit_feedback() -> void:
	Audio.play("pow", 0.15)
	shake(2.5)


## A word over a Scribble when a combo goes off ("MELT!", "SHATTER!").
func spawn_combo_text(pos: Vector2, text: String, color: Color) -> void:
	var fx := _effect(InkEffect.Kind.TEXT, pos, 0.9)
	fx.label = text
	fx.color = color
	fx.size = 30.0


## Spark: the hit jumps to the nearest other Scribbles, drawn as a highlighter zig-zag.
## A Scribble already chilled enough shatters the cold onto them too.
func chain_lightning(from: Enemy, damage: float) -> void:
	var cfg := Balance.element("spark")
	var shatter := from.chill >= int(cfg.get("shatter_at", 3))
	var others: Array[Enemy] = []
	for e in enemies:
		if e != from and e.is_targetable() and e.body_center().distance_to(from.body_center()) <= float(cfg["chain_range"]):
			others.append(e)
	others.sort_custom(func(a: Enemy, b: Enemy) -> bool:
		return a.body_center().distance_squared_to(from.body_center()) < b.body_center().distance_squared_to(from.body_center()))
	var col := Color(String(cfg["color"]))
	if shatter:
		spawn_combo_text(from.body_center() + Vector2(0, -from.height * 0.6), "SHATTER!", Color(String(Balance.element("frost")["color"])).darkened(0.2))
	for e in others.slice(0, int(cfg["chain_count"])):
		var fx := _effect(InkEffect.Kind.ZAP, from.body_center(), 0.3)
		fx.direction = e.body_center() - from.body_center()
		fx.color = col
		e.take_hit(damage * float(cfg["chain_pct"]), e.body_center() - from.body_center(), 40.0)
		if shatter and not e.dying:
			e.apply_element("frost", 0.0)
			e.apply_element("frost", 0.0)


## Topaz: a crit arcs on to the `count` nearest Scribbles round `from`, each taking part of the hit.
func gem_arc(from: Enemy, damage: float, count: int) -> void:
	var gems := Balance.section("gems")
	var at := from.body_center()
	var col := Color(String(GameState.gem_def("topaz")["color"]))
	var near := enemies_near(at, float(gems["chain_range"])).filter(func(e: Enemy) -> bool: return e != from and e.is_targetable())
	near.sort_custom(func(a: Enemy, b: Enemy) -> bool: return a.body_center().distance_squared_to(at) < b.body_center().distance_squared_to(at))
	for e: Enemy in near.slice(0, count):
		var zap := _effect(InkEffect.Kind.ZAP, at, 0.3)
		zap.direction = e.body_center() - at
		zap.color = col
		e.take_hit(damage * float(gems["chain_damage"]), e.body_center() - at, 30.0)

## A bolt from the sky onto `target`, then jumping on to `chains` more Scribbles nearby (each
## jump to the nearest one not hit yet, within `chain_range` of one already hit; `chain_mult` less each).
## Only the first strike carries the element. `aoe` > 0 also blasts round the first strike.
func lightning_strike(target: Enemy, damage: float, chains: int, chain_range: float, chain_mult: float,
		element: String, bonus: Dictionary, color: Color, aoe := 0.0, sky := Vector2.INF) -> void:
	var top := target.body_center() + Vector2(randf_range(-60, 60), -420) if sky == Vector2.INF else sky
	var fx := _effect(InkEffect.Kind.ZAP, top, 0.3)
	fx.direction = target.body_center() - top
	fx.color = color
	target.take_hit(damage, Vector2.DOWN, 40.0, element, bonus)
	if aoe > 0.0:
		blast(target.body_center(), aoe, damage * 0.5, color, target, "", bonus)
	Audio.play("blast")
	var hit: Array[Enemy] = [target]
	var dmg := damage
	for k in chains:
		# The next jump: the closest Scribble not hit yet to any that was, so the chain spreads
		# through a crowd instead of getting stuck at one end.
		var next: Enemy = null
		var from: Enemy = null
		var best := chain_range * chain_range
		for e in enemies:
			if e in hit or not e.is_targetable():
				continue
			for h in hit:
				if not is_instance_valid(h):
					continue
				var d := e.body_center().distance_squared_to(h.body_center())
				if d < best:
					best = d
					next = e
					from = h
		if next == null:
			break
		dmg *= chain_mult
		var at := from.body_center()
		var zap := _effect(InkEffect.Kind.ZAP, at, 0.3)
		zap.direction = next.body_center() - at
		zap.color = color
		next.take_hit(dmg, next.body_center() - at, 30.0, "", bonus)
		hit.append(next)


## Every Scribble within `radius` of `pos`.
func enemies_near(pos: Vector2, radius: float) -> Array[Enemy]:
	var out: Array[Enemy] = []
	for e in enemies:
		if e.touches(pos, radius) and e.is_targetable():
			out.append(e)
	return out


func enemy_shots_near(pos: Vector2, radius: float) -> int:
	var n := 0
	for shot in _shots.get_children():
		if shot is EnemyShot and shot.position.distance_to(pos) <= radius:
			n += 1
	return n


## A beam from `origin` along `dir`: every Scribble it touches is hit.
func beam(origin: Vector2, dir: Vector2, length: float, width: float, damage: float, element: String, bonus: Dictionary, color: Color) -> void:
	var end := origin + dir * length
	var hits: Array[Enemy] = []
	for e in enemies:
		if not e.is_targetable():
			continue
		var p := Geometry2D.get_closest_point_to_segment(e.body_center(), origin, end)
		if e.touches(p, width):
			hits.append(e)
	# Nearest first: a Neon Moth in the way eats the beam, so nothing behind it gets hit.
	hits.sort_custom(func(a: Enemy, b: Enemy) -> bool: return a.body_center().distance_squared_to(origin) < b.body_center().distance_squared_to(origin))
	for e in hits:
		if e.eats_beams:
			e.hp = minf(e.max_hp, e.hp + damage * 0.5)
			e.hit_flash = 0.5
			spawn_combo_text(e.body_center() + Vector2(0, -e.height * 0.6), "nom!", e.ink_color)
			length = origin.distance_to(e.body_center())
			break
		e.take_hit(damage, dir, 60.0, element, bonus)
	var fx := _effect(InkEffect.Kind.BEAM, origin, 0.22)
	fx.direction = dir * length
	fx.size = width
	fx.color = color


## An aura going off around the Doodle: hits everything in range, and an Eraser Shield
## also rubs out enemy shots inside it.
## `reflect` > 0: each shot it rubs out flicks back at whoever threw it, for `damage` × reflect.
func pulse(pos: Vector2, radius: float, damage: float, element: String, bonus: Dictionary, color: Color, blocks_shots: bool,
		reflect := 0.0) -> void:
	for e in enemies_near(pos, radius):
		e.take_hit(damage, e.body_center() - pos, 90.0, element, bonus)
	if blocks_shots:
		for shot in _shots.get_children():
			if shot is EnemyShot and shot.position.distance_to(pos) <= radius:
				spawn_block(shot.position)
				if reflect > 0.0 and is_instance_valid(shot.shooter) and shot.shooter.is_targetable():
					var back: Enemy = shot.shooter
					var zap := _effect(InkEffect.Kind.ZAP, shot.position, 0.3)
					zap.direction = back.body_center() - shot.position
					zap.color = color
					back.take_hit(damage * reflect, back.body_center() - shot.position, 30.0, element, bonus)
				shot.queue_free()
	var fx := _effect(InkEffect.Kind.PULSE, pos, 0.4)
	fx.size = radius
	fx.color = color


## Lobs a bomb from `from` to `to`; see Bomb.
func spawn_bomb(weapon_type: String, from: Vector2, to: Vector2, damage: float, radius: float, element: String,
		bonus: Dictionary, color: Color, glow: float, fuse := 0.6) -> Bomb:
	var b := Bomb.new()
	b.battlefield = self
	b.weapon_type = weapon_type
	b.from = from
	b.to = to
	b.damage = damage
	b.radius = radius
	b.element = element
	b.bonus = bonus
	b.color = color
	b.glow = glow
	b.fuse = fuse
	b.flight = clampf(from.distance_to(to) / 650.0, 0.35, 0.8)
	_shots.add_child(b)
	return b


## The Scribble within `reach` of `origin` with the most others within `radius` of it: where a
## bomb does the most good.
func densest_near(origin: Vector2, reach: float, radius: float) -> Enemy:
	var best: Enemy = null
	var best_n := -1
	var r2 := radius * radius
	for e in enemies:
		if not e.is_targetable() or e.position.distance_squared_to(origin) > reach * reach:
			continue
		var n := 0
		for o in enemies:
			if o.position.distance_squared_to(e.position) <= r2:
				n += 1
		if n > best_n:
			best_n = n
			best = e
	return best


func spawn_trap(kind: String, weapon_type: String, pos: Vector2, damage: float, element: String, bonus: Dictionary,
		radius: float, life: float, color: Color, glow: float) -> Trap:
	var t := Trap.new()
	t.battlefield = self
	t.kind = kind
	t.weapon_type = weapon_type
	t.position = pos
	t.damage = damage
	t.element = element
	t.bonus = bonus
	t.radius = radius
	t.life = life
	t.color = color
	t.glow = glow
	_stains.add_child(t)
	return t


## Ink: a poisoned Scribble that dies splashes its poison onto the nearest others.
func spread_poison(from: Enemy) -> void:
	var cfg := Balance.element("ink")
	var n := 0
	for e in enemies:
		if n >= int(cfg["spread"]):
			break
		if e != from and e.is_targetable() and e.body_center().distance_to(from.body_center()) <= float(cfg["spread_range"]):
			e.poison = maxi(e.poison, from.poison / 2)
			e.poison_dps = maxf(e.poison_dps, from.poison_dps)
			e.poison_time = float(cfg["poison_time"])
			n += 1


func shake(amount: float) -> void:
	if not Settings.screen_shake:
		return
	_shake = maxf(_shake, amount)


func _effect(kind: InkEffect.Kind, pos: Vector2, duration: float) -> InkEffect:
	var fx := InkEffect.new()
	fx.kind = kind
	fx.position = pos
	fx.duration = duration
	_fx.add_child(fx)
	return fx
