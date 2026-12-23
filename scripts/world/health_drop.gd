extends CharacterBody2D

const GRAVITY: float = 640.0
const MAGNET_RANGE: float = 84.0
const MAGNET_SPEED: float = 250.0
const COLLECT_DIST: float = 18.0

var _bounce_count: int = 0
var _anim_time: float = 0.0
var _magnetizing: bool = false
var _player: Node2D = null
var _heal_amount: int = 24

@onready var sprite: Sprite2D = $Sprite2D


func _ready() -> void:
	add_to_group("pickup")
	z_index = 20
	_heal_amount = randi_range(20, 30)
	scale = Vector2(0.75, 0.75)


func launch(initial_vel: Vector2) -> void:
	velocity = initial_vel


func _physics_process(delta: float) -> void:
	_anim_time += delta
	if sprite != null:
		sprite.position.y = sin(_anim_time * 7.0) * 1.5

	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D

	if _player != null and is_instance_valid(_player):
		var target_pos: Vector2 = _player.global_position + Vector2(0, -12)
		var dist: float = global_position.distance_to(target_pos)
		if dist < MAGNET_RANGE and _anim_time > 0.2:
			_magnetizing = true
		if _magnetizing:
			var dir: Vector2 = (target_pos - global_position).normalized()
			global_position += dir * MAGNET_SPEED * delta
			if dist <= COLLECT_DIST:
				_collect()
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


func _collect() -> void:
	if _player == null or not is_instance_valid(_player):
		queue_free()
		return
	var gave_potion := false
	var healed := 0
	# Ưu tiên hồi HP nếu chưa đầy; nếu đầy thì +1 bình nếu chưa đầy bình.
	var max_hp: int = int(_player.get("_max_hp_cache")) if _player.get("_max_hp_cache") != null else 120
	if _player.has_method("_get_max_hp"):
		max_hp = int(_player.call("_get_max_hp"))
	var hp_now: int = int(_player.get("hp"))
	if hp_now < max_hp and _player.has_method("heal"):
		healed = int(_player.call("heal", _heal_amount))
	elif GameState.potions < GameState._max_potions():
		GameState.add_potion(1)
		gave_potion = true
	elif _player.has_method("heal"):
		healed = int(_player.call("heal", _heal_amount))

	if gave_potion:
		GameState.spawn_floating_text(get_parent(), _player.global_position + Vector2(0, -30), "+1 BÌNH", Color(0.55, 1.0, 0.62))
	elif healed > 0:
		GameState.spawn_floating_text(get_parent(), _player.global_position + Vector2(0, -30), "+%d HP" % healed, Color(0.45, 1.0, 0.55))
	var sfx := get_node_or_null("/root/SfxManager")
	if sfx != null and sfx.has_method("play_sfx"):
		sfx.call("play_sfx", "pickup", -2.0)
	queue_free()
