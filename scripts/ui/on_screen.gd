class_name OnScreen
## Helpers that keep menus cheap on phones: animated cards only move and redraw while you can
## actually see them (shown, and inside their scroll view and the screen), and lines that only
## "boil" (Ink.BOIL_FPS) redraw when the boil steps instead of every frame.

## The notebook screen open over the fight right now (NotebookScreen sets it), or null: the fight
## under its paper barely shows, so it redraws much less (see Battlefield._update_cover).
static var cover: Control = null

## Decorative loops (card pictures, little demos) step at this rate; the fight stays at full speed.
const ANIM_FPS := 30.0


## True while `item` is visible in the tree and its box overlaps the screen and every clipping
## parent (a ScrollContainer and the like). A Node2D uses the nearest Control above it.
static func seen(item: CanvasItem) -> bool:
	if not item.is_visible_in_tree():
		return false
	var box := item as Control
	var p := item.get_parent()
	while box == null and p != null:
		box = p as Control
		p = p.get_parent()
	if box == null:
		return true
	var r := box.get_global_rect()
	if not r.intersects(box.get_viewport_rect()):
		return false
	while p != null:
		var c := p as Control
		if c != null and c.clip_contents and not r.intersects(c.get_global_rect()):
			return false
		p = p.get_parent()
	return true


## The current boil step: lines drawn with Ink.boil_seed only change when this does.
static func boil_step() -> int:
	return int(Time.get_ticks_msec() * Ink.BOIL_FPS / 1000.0)
