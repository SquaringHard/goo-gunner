extends Sprite2D
## White glow marking a level's exit (GDD). Place it in the exit opening; it pulses.

@export var min_alpha := 0.45
@export var max_alpha := 1.0
@export var pulse_time := 1.6   ## sec per pulse

var _t := 0.0

func _process(delta: float) -> void:
	_t += delta
	var k := 0.5 + 0.5 * sin(_t * TAU / pulse_time)
	modulate.a = lerpf(min_alpha, max_alpha, k)
