extends Sprite2D

var _life: float = 0.16
var _max_life: float = 0.16
var _base_alpha: float = 0.55


func setup(tex: Texture2D, hframes_count: int, frame_idx: int, flip: bool, world_pos: Vector2, tint: Color) -> void:
	texture = tex
	hframes = hframes_count
	vframes = 1
	frame = clampi(frame_idx, 0, maxi(0, hframes_count - 1))
	flip_h = flip
	global_position = world_pos
	_life = 0.16
	_max_life = 0.16
	_base_alpha = clampf(tint.a, 0.05, 1.0)
	modulate = tint


func _process(delta: float) -> void:
	_life -= delta
	if _life <= 0.0:
		queue_free()
		return
	modulate.a = clampf(_life / _max_life, 0.0, 1.0) * _base_alpha
