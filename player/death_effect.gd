extends Sprite2D
## One-shot death animation (frames from guy_dies.gif, as a horizontal strip).
## Drawn at 1:1 size, centered where it's placed; frees itself when done.

const FRAME_TIME := 0.05   # sec per frame (the gif's own timing)

var _t := 0.0

func _process(delta: float) -> void:
	_t += delta
	var f := int(_t / FRAME_TIME)
	if f >= hframes:
		queue_free()
		return
	frame = f
