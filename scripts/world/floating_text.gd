extends Node2D

var _velocity: Vector2 = Vector2(0, -48.0)
var _gravity: float = 115.0
var _life: float = 0.72
var _max_life: float = 0.72
var _age: float = 0.0
var _pooled: bool = false
var _active: bool = false

@onready var label: Label = $Label


func set_pooled(value: bool) -> void:
	_pooled = value


func is_active() -> bool:
	return _active


func setup(text: String, color: Color, is_crit: bool = false) -> void:
	if not is_node_ready():
		await ready
	_active = true
	_age = 0.0
	visible = true
	modulate = Color.WHITE
	label.text = text
	label.modulate = color
	label.add_theme_constant_override("outline_size", 2 if is_crit else 1)
	if is_crit:
		label.add_theme_font_size_override("font_size", 15)
		_velocity = Vector2(randf_range(-24.0, 24.0), -64.0)
		_max_life = 0.85
		_life = 0.85
	else:
		label.add_theme_font_size_override("font_size", 12)
		_velocity = Vector2(randf_range(-18.0, 18.0), -46.0)
		_max_life = 0.72
		_life = 0.72
	scale = Vector2(1.35, 1.35)
	set_process(true)


func _process(delta: float) -> void:
	if not _active:
		return
	_life -= delta
	_age += delta
	if _life <= 0.0:
		_active = false
		if _pooled:
			visible = false
			set_process(false)
			_life = 0.0
		else:
			queue_free()
		return
	global_position += _velocity * delta
	_velocity.y += _gravity * delta
	var t_pop: float = clampf(_age / 0.14, 0.0, 1.0)
	var sc: float = lerpf(1.35, 1.0, t_pop)
	scale = Vector2(sc, sc)
	modulate.a = clampf(_life / (_max_life * 0.5), 0.0, 1.0)
