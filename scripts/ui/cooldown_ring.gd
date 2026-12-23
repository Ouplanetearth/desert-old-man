extends Control

var ratio: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_ratio(r: float) -> void:
	var clamped: float = clampf(r, 0.0, 1.0)
	if absf(ratio - clamped) > 0.004:
		ratio = clamped
		queue_redraw()


func _draw() -> void:
	if ratio <= 0.005:
		return
	var center := size * 0.5
	var radius := minf(size.x, size.y) * 0.45
	draw_circle(center, radius, Color(0.08, 0.05, 0.06, 0.58))
	var start_a: float = -PI * 0.5
	var end_a: float = start_a + TAU * ratio
	draw_arc(center, radius - 1.5, start_a, end_a, 24, Color(1.0, 0.84, 0.36, 0.92), 2.2, false)
