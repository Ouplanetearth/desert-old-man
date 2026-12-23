extends CharacterBody2D

const GRAVITY: float = 640.0
const MAGNET_RANGE: float = 72.0
const MAGNET_SPEED: float = 235.0
const COLLECT_DIST: float = 14.0

var _bounce_count: int = 0
var _anim_time: float = 0.0
var _magnetizing: bool = false
var _player: Node2D = null

@onready var sprite: Sprite2D = $Sprite2D


func _ready() -> void:
	add_to_group("pickup")
	z_index = 20


func launch(initial_vel: Vector2) -> void:
	velocity = initial_vel


func _physics_process(delta: float) -> void:
	_anim_time += delta
	# Crisp pixel-art coin spin shimmer using uniform vertical height & horizontal pulse
	sprite.position.y = sin(_anim_time * 8.0) * 1.2

	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D

	if _player != null and is_instance_valid(_player):
		var target_pos: Vector2 = _player.global_position + Vector2(0, -12)
		var dist: float = global_position.distance_to(target_pos)
		if dist < MAGNET_RANGE and _anim_time > 0.25:
			_magnetizing = true
		if _magnetizing:
			var dir: Vector2 = (target_pos - global_position).normalized()
			global_position += dir * MAGNET_SPEED * delta
			if dist <= COLLECT_DIST:
				GameState.add_moli(1)
				GameState.spawn_floating_text(get_parent(), target_pos + Vector2(0, -16), "+1", Color(1.0, 0.86, 0.30))
				queue_free()
			return

	velocity.y = minf(280.0, velocity.y + GRAVITY * delta)
	velocity.x = move_toward(velocity.x, 0.0, 90.0 * delta)
	var was_falling: bool = velocity.y > 0.0
	var pre_vy: float = velocity.y
	move_and_slide()
	if was_falling and is_on_floor() and _bounce_count < 2 and absf(pre_vy) > 45.0:
		_bounce_count += 1
		velocity.y = -absf(pre_vy) * 0.42
		velocity.x *= 0.65
