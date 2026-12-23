extends Node2D

@export var amplitude_rad: float = 0.045
@export var speed: float = 1.6
var _phase: float = 0.0
var _time: float = 0.0


func _ready() -> void:
	_phase = randf_range(0.0, TAU)


func _process(delta: float) -> void:
	_time += delta
	rotation = sin(_time * speed + _phase) * amplitude_rad
