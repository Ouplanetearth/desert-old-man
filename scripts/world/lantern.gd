extends Node2D

var _time: float = 0.0
var _base_alpha: float = 0.48
var _base_scale: float = 1.45
var _phase: float = 0.0
var _is_torch: bool = true

@onready var glow: Sprite2D = get_node_or_null("GlowSprite") as Sprite2D
@onready var sprite: Sprite2D = get_node_or_null("Sprite2D") as Sprite2D


func _ready() -> void:
	_phase = randf_range(0.0, TAU)
	_is_torch = has_meta("is_torch") and bool(get_meta("is_torch"))
	if glow != null:
		_base_alpha = glow.modulate.a
		_base_scale = glow.scale.x


func _process(delta: float) -> void:
	_time += delta
	var flicker: float = sin(_time * 6.8 + _phase) * 0.07 + sin(_time * 13.5 + _phase * 1.7) * 0.04
	if glow != null:
		glow.modulate.a = clampf(_base_alpha + flicker, 0.2, 0.85)
		var sc: float = _base_scale + flicker * 0.35
		glow.scale = Vector2(sc, sc)
	if _is_torch and sprite != null:
		var fi: int = int((_time + _phase) * 7.0) % 4
		sprite.region_rect.position.x = float(fi * 16)
