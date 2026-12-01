class_name GooTrail
extends Node2D
## Short-lived visual for a goo shot: a white streak plus a splat at the hit point.

const LIFETIME := 0.2
const WIDTH := 5.0
const SPLAT_RADIUS := 7.0

var from := Vector2.ZERO
var to := Vector2.ZERO
var show_splat := true

func _ready() -> void:
	top_level = true
	z_index = 10
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, LIFETIME).set_ease(Tween.EASE_IN)
	tween.tween_callback(queue_free)

func _draw() -> void:
	draw_line(from, to, Color.WHITE, WIDTH, true)
	draw_circle(from, WIDTH * 0.6, Color.WHITE)
	if show_splat:
		draw_circle(to, SPLAT_RADIUS, Color.WHITE)
