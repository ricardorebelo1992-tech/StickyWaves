class_name Player
extends StickFigure
## The Doodle: stands in the middle of the page while its weapons circle around it.


func _init() -> void:
	super()
	height = 76.0
	ink_color = Ink.PLAYER
	line_width = 4.0
	gait = Gait.IDLE
	fall_angle = 1.35


func _process(delta: float) -> void:
	if not dying and reveal < 1.0:
		reveal = minf(1.0, reveal + delta * 1.1)
	animate(delta)


func flinch() -> void:
	hit_flash = 1.0


func celebrate() -> void:
	cheer = 1.0


func erase_out() -> void:
	dying = true
	death = 0.0


## Draws the Doodle back in, stroke by stroke, after a setback.
func redraw() -> void:
	dying = false
	death = 0.0
	hit_flash = 0.0
	reveal = 0.0
