extends SceneTree
## Hit feedback stays readable in a crowd: quick hits on one Scribble merge into one number,
## numbers, smudges and erase effects are capped, and a bigger hit on the Doodle shakes harder.
## Run: godot --headless --fixed-fps 60 -s res://tests/juice_test.gd

## InkEffect.Kind values (class names can't be used here: autoloads aren't loaded at compile time).
const NUMBER := 11
const ERASE := 12

var _frame := 0
var _fails: Array[String] = []


func _initialize() -> void:
	seed(99)
	root.get_node("SaveGame").enabled = false
	root.add_child(load("res://scenes/main.tscn").instantiate())


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails.append(what)


func _effects(bf: Node, kind: int) -> Array:
	return bf._fx.get_children().filter(func(n: Node) -> bool:
		return n.get("kind") == kind and not n.is_queued_for_deletion())


func _numbers(bf: Node) -> Array:
	return _effects(bf, NUMBER)


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame < 30:
		return false
	if _frame > 30:
		return true
	var bf: Node = root.find_child("Battlefield", true, false)
	var settings := root.get_node("Settings")
	settings.damage_numbers = true
	settings.screen_shake = true
	bf._spawn_enemy("blob")
	bf._spawn_enemy("blob")
	var a: Node2D = bf.enemies[-2]
	var b: Node2D = bf.enemies[-1]
	for n in _numbers(bf):
		n.free()
	# Five quick hits on one Scribble: one number showing the total.
	for i in 5:
		bf.spawn_damage_text(a.body_center(), 3.0, Color(0, 0, 0, 0), false, a)
	var nums := _numbers(bf)
	_check(nums.size() == 1, "hits on one Scribble merge (got %d numbers)" % nums.size())
	_check(nums.size() == 1 and is_equal_approx(nums[0].value, 15.0) and nums[0].label == "15", "merged number adds up")
	bf.spawn_damage_text(b.body_center() + Vector2(300, 0), 4.0, Color(0, 0, 0, 0), false, b)
	_check(_numbers(bf).size() == 2, "another Scribble gets its own number")
	# A swarm of hits all over the page: capped.
	for i in 60:
		bf.spawn_damage_text(Vector2(i * 37 % 700 - 350, i * 53 % 900 - 450), 2.0)
	_check(_numbers(bf).size() <= bf.MAX_NUMBERS, "numbers capped at %d (got %d)" % [bf.MAX_NUMBERS, _numbers(bf).size()])
	# Smudges and erases are capped too.
	for i in 80:
		bf.spawn_smudge(Vector2(i, 0), Vector2.RIGHT)
	_check(bf._smudges.get_child_count() <= bf.MAX_SMUDGES, "smudges capped")
	for i in 30:
		bf.spawn_erase(a)
	var erases := _effects(bf, ERASE)
	_check(erases.size() <= bf.MAX_ERASES, "erase effects capped")
	# A bigger hit on the Doodle shakes the page harder.
	var gs := root.get_node("GameState")
	gs.hp = gs.max_hp
	bf._shake = 0.0
	bf.hurt_player(1.0)
	var small: float = bf._shake
	gs.hp = gs.max_hp
	bf._shake = 0.0
	bf.hurt_player(gs.max_hp * 0.12)
	_check(bf._shake > small, "bigger hit shakes harder (%.1f vs %.1f)" % [bf._shake, small])
	settings.screen_shake = false
	bf._shake = 0.0
	bf.hurt_player(gs.max_hp * 0.12)
	_check(bf._shake == 0.0, "no shake when screen shake is off")
	settings.screen_shake = true
	gs.hp = gs.max_hp
	for f in _fails:
		print("FAIL: ", f)
	print("JUICE TEST ", "PASSED" if _fails.is_empty() else "FAILED")
	quit(0 if _fails.is_empty() else 1)
	return true
