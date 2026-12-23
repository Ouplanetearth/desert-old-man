extends CharacterBody2D

const FOLLOW_DIST: float = 28.0
const DETECT_RANGE: float = 140.0
const BITE_RANGE: float = 24.0
const BITE_DAMAGE: int = 12
const BITE_COOLDOWN: float = 1.8
const BARK_INTERVAL: float = 12.0
const MOVE_SPEED: float = 122.0
const LUNGE_SPEED: float = 185.0
const GRAVITY: float = 760.0
const JUMP_VELOCITY: float = -260.0

const TEX_DOG: Texture2D = preload("res://assets/pixel16/sprites/dog_sheet.png")
const TEX_BURST: Texture2D = preload("res://assets/pixel16/vfx/vfx_burst.png")

var player: Node2D = null
var _bite_cd_timer: float = 0.0
var _bark_timer: float = 5.0
var _bark_anim_timer: float = 0.0
var _bite_anim_timer: float = 0.0
var _facing: float = 1.0

@onready var anim: AnimatedSprite2D = $AnimatedSprite2D


func _ready() -> void:
	add_to_group("pet")
	visible = true
	z_index = 20
	if anim.sprite_frames == null:
		var sf := SpriteFrames.new()
		if sf.has_animation("default"):
			sf.remove_animation("default")
		_add_f(sf, "idle", [0], 2.0, true)
		_add_f(sf, "run", [1, 2, 3], 10.0, true)
		_add_f(sf, "jump", [4], 6.0, false)
		_add_f(sf, "bark", [5], 6.0, false)
		anim.sprite_frames = sf
	anim.visible = true
	anim.modulate = Color(1, 1, 1, 1)
	anim.play("idle")


func _add_f(sf: SpriteFrames, nm: String, idxs: Array, fps: float, loop: bool) -> void:
	sf.add_animation(nm)
	sf.set_animation_speed(nm, fps)
	sf.set_animation_loop(nm, loop)
	for i in idxs:
		var a := AtlasTexture.new()
		a.atlas = TEX_DOG
		a.region = Rect2(int(i) * 34, 0, 34, 24)
		sf.add_frame(nm, a)


func _physics_process(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player") as Node2D
		if player == null:
			return

	# Đóng băng hoàn toàn AI, di chuyển, cắn và sủa trong mọi cutscene
	if GameState.cutscene_active:
		velocity.x = 0.0
		if not is_on_floor():
			velocity.y = minf(340.0, velocity.y + GRAVITY * delta)
			move_and_slide()
		else:
			velocity.y = 0.0
		if anim.animation != "idle":
			anim.play("idle")
		return

	_bite_cd_timer = maxf(0.0, _bite_cd_timer - delta)
	_bark_anim_timer = maxf(0.0, _bark_anim_timer - delta)
	_bite_anim_timer = maxf(0.0, _bite_anim_timer - delta)

	if not is_on_floor():
		velocity.y = minf(340.0, velocity.y + GRAVITY * delta)

	if global_position.distance_to(player.global_position) > 260.0:
		global_position = player.global_position + Vector2(-24.0, -8.0)
		velocity = Vector2.ZERO

	_bark_timer -= delta
	if _bark_timer <= 0.0:
		_bark_timer = BARK_INTERVAL
		_bark_anim_timer = 0.55
		if player.has_method("gain_energy"):
			player.gain_energy(10.0, true)
		var sfx := get_node_or_null("/root/SfxManager")
		if sfx != null and sfx.has_method("play_sfx"):
			sfx.call("play_sfx", "dog_bark", -2.0)
		GameState.spawn_floating_text(get_parent(), global_position + Vector2(0, -24), "GÂU! +10E", Color(0.5, 0.95, 1.0))

	var target: Node2D = _find_nearest_enemy()
	if _bark_anim_timer > 0.25:
		velocity.x = move_toward(velocity.x, 0.0, 500.0 * delta)
	elif target != null and is_instance_valid(target) and _bite_cd_timer <= 0.0:
		var dx: float = target.global_position.x - global_position.x
		var dy: float = target.global_position.y - global_position.y
		_facing = 1.0 if dx >= 0.0 else -1.0
		velocity.x = _facing * LUNGE_SPEED
		if is_on_floor() and (is_on_wall() or dy < -20.0):
			velocity.y = JUMP_VELOCITY
		if absf(dx) <= BITE_RANGE and absf(dy) <= 28.0:
			_bite_cd_timer = BITE_COOLDOWN
			_bite_anim_timer = 0.3
			if is_instance_valid(target) and target.has_method("take_damage"):
				target.take_damage(BITE_DAMAGE, Vector2(_facing * 85.0, -45.0))
				GameState.spawn_vfx(get_parent(), TEX_BURST, 5, 48, 48, target.global_position + Vector2(0, -12), false, 20.0, Color(1.8, 1.5, 0.8, 1.0))
			velocity.x = -_facing * 40.0
	else:
		var pf: float = float(player.get("facing"))
		var desired_x: float = player.global_position.x - pf * FOLLOW_DIST
		var dx: float = desired_x - global_position.x
		var dy: float = player.global_position.y - global_position.y
		if absf(dx) > 10.0:
			_facing = 1.0 if dx > 0.0 else -1.0
			velocity.x = move_toward(velocity.x, _facing * MOVE_SPEED, 780.0 * delta)
		else:
			velocity.x = move_toward(velocity.x, 0.0, 720.0 * delta)
			_facing = pf
		if is_on_floor() and (is_on_wall() or (dy < -24.0 and absf(dx) < 80.0)):
			velocity.y = JUMP_VELOCITY

	move_and_slide()
	anim.flip_h = _facing < 0.0
	var want: String = "idle"
	if _bark_anim_timer > 0.0:
		want = "bark"
	elif not is_on_floor():
		want = "jump"
	elif absf(velocity.x) > 10.0:
		want = "run"
	if anim.animation != want:
		anim.play(want)


func _find_nearest_enemy() -> Node2D:
	var best: Node2D = null
	var best_d: float = DETECT_RANGE
	for node in get_tree().get_nodes_in_group("enemy"):
		if node == null or not is_instance_valid(node):
			continue
		var e := node as Node2D
		if e == null or e.get("is_dead") == true:
			continue
		var d: float = global_position.distance_to(e.global_position)
		if d < best_d:
			best_d = d
			best = e
	return best
