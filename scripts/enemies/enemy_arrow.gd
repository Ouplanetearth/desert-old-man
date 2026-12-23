extends Area2D

@export var damage: int = 10
@export var speed: float = 195.0
@export var lifetime: float = 2.6

const TEX_ARROW: Texture2D = preload("res://assets/pixel16/vfx/arrow_red.png")
const TEX_BURST: Texture2D = preload("res://assets/pixel16/vfx/vfx_burst.png")
const TEX_PARRY: Texture2D = preload("res://assets/pixel16/vfx/parry_burst_2f.png")

var direction: Vector2 = Vector2.LEFT
var reflected: bool = false
var _elapsed: float = 0.0
var _owner_enemy: Node2D = null
var _trail_line: Line2D = null

@onready var sprite: Sprite2D = $Sprite2D


func setup(dir: Vector2, start_pos: Vector2, shooter: Node2D = null) -> void:
	direction = dir.normalized() if dir.length_squared() > 0.001 else Vector2.LEFT
	global_position = start_pos
	_owner_enemy = shooter
	if is_node_ready() and sprite != null:
		rotation = direction.angle()


func _ready() -> void:
	add_to_group("enemy_arrow")
	z_index = 22
	rotation = direction.angle()
	body_entered.connect(_on_body_entered)
	# Chớp lóe đầu đòn 0.05s + vệt sáng đường đạn Line2D ngắn
	GameState.spawn_muzzle_flash(get_parent(), global_position, Color(1.0, 0.42, 0.32, 0.90), 0.45)
	_trail_line = Line2D.new()
	_trail_line.width = 1.6
	_trail_line.top_level = true
	_trail_line.z_index = 21
	var add_m := CanvasItemMaterial.new()
	add_m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_trail_line.material = add_m
	_set_trail_colors(Color(1.0, 0.25, 0.22, 0.0), Color(1.0, 0.56, 0.42, 0.85))
	add_child(_trail_line)


func _set_trail_colors(c0: Color, c1: Color) -> void:
	if _trail_line == null or not is_instance_valid(_trail_line):
		return
	var g := Gradient.new()
	g.set_color(0, c0)
	g.set_color(1, c1)
	_trail_line.gradient = g


func _physics_process(delta: float) -> void:
	_elapsed += delta
	global_position += direction * speed * delta
	if _trail_line != null and is_instance_valid(_trail_line):
		_trail_line.add_point(global_position)
		while _trail_line.get_point_count() > 6:
			_trail_line.remove_point(0)
	if _elapsed >= lifetime or GameState.cutscene_active or GameState.enemy_grace_active:
		if GameState.cutscene_active or GameState.enemy_grace_active:
			queue_free()
			return
		queue_free()


func reflect_arrow(fallback_dir: float) -> void:
	if reflected:
		return
	reflected = true
	if _owner_enemy != null and is_instance_valid(_owner_enemy):
		direction = (_owner_enemy.global_position + Vector2(0, -14) - global_position).normalized()
	else:
		direction = Vector2(fallback_dir, -0.05).normalized()
	speed *= 1.38
	damage = 32
	_elapsed = 0.0
	rotation = direction.angle()
	collision_mask = 5 # Hit World + Enemy
	if sprite != null:
		sprite.modulate = Color(1.8, 1.5, 0.45, 1.0)
	_set_trail_colors(Color(1.0, 0.85, 0.25, 0.0), Color(1.0, 0.96, 0.62, 0.92))
	GameState.spawn_muzzle_flash(get_parent(), global_position, Color(1.0, 0.92, 0.45, 0.95), 0.62)
	GameState.spawn_vfx(get_parent(), TEX_PARRY, 2, 44, 44, global_position, false, 12.0, Color(2.2, 1.9, 0.8, 1.0))
	GameState.spawn_floating_text(get_parent(), global_position + Vector2(0, -12), "PHẢN TÊN!", Color(1.0, 0.9, 0.35), true)


func _on_body_entered(body: Node) -> void:
	if body == null or not is_instance_valid(body):
		return
	if not reflected:
		if body.is_in_group("player"):
			# Let player Parry deflect arrow cleanly!
			if body.get("_parry_timer") != null and float(body.get("_parry_timer")) > 0.0:
				if body.has_method("trigger_parry_success"):
					body.trigger_parry_success(null)
				reflect_arrow(float(body.get("facing")))
				return
			if body.has_method("take_damage"):
				var kb_x: float = signf(direction.x) * 95.0
				body.take_damage(damage, Vector2(kb_x if kb_x != 0.0 else -95.0, -58.0), self)
			GameState.spawn_projectile_sparks(get_parent(), global_position, -direction, Color(1.0, 0.55, 0.35, 0.98), 7)
			GameState.spawn_vfx(get_parent(), TEX_BURST, 5, 48, 48, global_position, false, 20.0, Color(2.1, 0.65, 0.45, 1.0))
			GameState.shake_camera(1.6, 0.08)
			queue_free()
		elif body is TileMapLayer or (body is StaticBody2D and not body.is_in_group("one_way_platform")):
			GameState.spawn_projectile_sparks(get_parent(), global_position, -direction, Color(1.0, 0.68, 0.38, 0.95), 6)
			GameState.spawn_scorch_decal(get_parent(), global_position, Vector2(0.55, 0.38), Color(0.12, 0.05, 0.05, 0.62), 9.0)
			GameState.shake_camera(1.0, 0.08)
			queue_free()
	else:
		if body.is_in_group("enemy"):
			if body.has_method("take_damage"):
				body.take_damage(damage, Vector2(signf(direction.x) * 110.0, -55.0))
			if body.has_method("apply_stagger"):
				body.apply_stagger(0.9)
			GameState.spawn_projectile_sparks(get_parent(), global_position, -direction, Color(1.0, 0.90, 0.42, 0.98), 8)
			GameState.spawn_vfx(get_parent(), TEX_BURST, 5, 48, 48, global_position, false, 20.0, Color(2.2, 1.8, 0.7, 1.0))
			GameState.shake_camera(2.0, 0.08)
			queue_free()
		elif body is TileMapLayer or (body is StaticBody2D and not body.is_in_group("one_way_platform")):
			GameState.spawn_projectile_sparks(get_parent(), global_position, -direction, Color(1.0, 0.88, 0.42, 0.95), 7)
			GameState.spawn_scorch_decal(get_parent(), global_position, Vector2(0.60, 0.40), Color(0.12, 0.08, 0.04, 0.62), 9.0)
			GameState.shake_camera(1.2, 0.08)
			queue_free()
