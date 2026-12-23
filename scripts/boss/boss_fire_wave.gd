extends Area2D

@export var speed: float = 230.0
@export var damage: int = 12
@export var lifetime: float = 1.2

const TEX_FLAME: Texture2D = preload("res://assets/pixel16/vfx/vfx_flame.png")
const TEX_BURST: Texture2D = preload("res://assets/pixel16/vfx/vfx_burst.png")
const TEX_GLOW: Texture2D = preload("res://assets/pixel16/vfx/glow_radial.png")
const TEX_FF: Texture2D = preload("res://assets/pixel16/vfx/firefly_2x2.png")

var direction: Vector2 = Vector2.RIGHT
var _elapsed: float = 0.0
var _dead: bool = false
var _trail: CPUParticles2D = null
var _trail_line: Line2D = null
var _smoke: CPUParticles2D = null
var _glow: Sprite2D = null
var _anim: AnimatedSprite2D = null


func setup(start_pos: Vector2, dir: Vector2, dmg: int) -> void:
	global_position = start_pos
	direction = dir.normalized() if dir.length() > 0.001 else Vector2.RIGHT
	damage = dmg
	if is_node_ready():
		_apply_dir()


func _ready() -> void:
	add_to_group("boss_fire_wave")
	collision_layer = 0
	collision_mask = 3 # player + world
	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)
	_build_visuals()
	_apply_dir()
	# Chớp lóe đầu đòn 0.05s
	GameState.spawn_muzzle_flash(get_parent(), global_position, Color(1.0, 0.55, 0.25, 0.95), 0.78)


func _build_visuals() -> void:
	_anim = AnimatedSprite2D.new()
	var sf := SpriteFrames.new()
	if sf.has_animation("default"):
		sf.remove_animation("default")
	sf.add_animation("burn")
	sf.set_animation_speed("burn", 14.0)
	sf.set_animation_loop("burn", true)
	for i in range(5):
		var at := AtlasTexture.new()
		at.atlas = TEX_FLAME
		at.region = Rect2(i * 48, 0, 48, 52)
		sf.add_frame("burn", at)
	_anim.sprite_frames = sf
	_anim.play("burn")
	_anim.scale = Vector2(0.72, 0.76)
	_anim.modulate = Color(2.1, 0.75, 0.55, 0.98)
	_anim.material = CanvasItemMaterial.new()
	(_anim.material as CanvasItemMaterial).blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	add_child(_anim)

	_glow = Sprite2D.new()
	_glow.texture = TEX_GLOW
	_glow.modulate = Color(1.0, 0.28, 0.12, 0.28)
	_glow.scale = Vector2(0.55, 0.55)
	_glow.material = CanvasItemMaterial.new()
	(_glow.material as CanvasItemMaterial).blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow.z_index = -1
	add_child(_glow)

	_trail = CPUParticles2D.new()
	_trail.amount = 16
	_trail.lifetime = 0.32
	_trail.local_coords = false
	_trail.texture = TEX_FF
	_trail.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	_trail.emission_sphere_radius = 4.0
	_trail.direction = -direction
	_trail.spread = 22.0
	_trail.gravity = Vector2(0.0, -10.0)
	_trail.initial_velocity_min = 18.0
	_trail.initial_velocity_max = 46.0
	_trail.scale_amount_min = 0.7
	_trail.scale_amount_max = 1.5
	_trail.color = Color(1.0, 0.42, 0.18, 0.92)
	_trail.z_index = -1
	add_child(_trail)

	_smoke = CPUParticles2D.new()
	_smoke.amount = 10
	_smoke.lifetime = 0.45
	_smoke.local_coords = false
	_smoke.texture = TEX_GLOW
	_smoke.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	_smoke.emission_sphere_radius = 5.0
	_smoke.direction = -direction
	_smoke.spread = 35.0
	_smoke.gravity = Vector2(0.0, -18.0)
	_smoke.initial_velocity_min = 8.0
	_smoke.initial_velocity_max = 24.0
	_smoke.scale_amount_min = 0.05
	_smoke.scale_amount_max = 0.12
	_smoke.color = Color(0.35, 0.08, 0.10, 0.28)
	_smoke.z_index = -2
	add_child(_smoke)

	# Vệt sáng đường đạn sắc nét (Line2D trail ngắn)
	_trail_line = Line2D.new()
	_trail_line.width = 2.6
	_trail_line.top_level = true
	_trail_line.z_index = 21
	var tl_mat := CanvasItemMaterial.new()
	tl_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_trail_line.material = tl_mat
	var tl_grad := Gradient.new()
	tl_grad.set_color(0, Color(1.0, 0.28, 0.14, 0.0))
	tl_grad.set_color(1, Color(1.0, 0.72, 0.32, 0.90))
	_trail_line.gradient = tl_grad
	add_child(_trail_line)

	var cs := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(22.0, 18.0)
	cs.shape = rect
	add_child(cs)


func _apply_dir() -> void:
	# Sprite flame vẽ hướng lên, nên xoay theo góc bay + 90 độ
	var vel := direction * speed
	if _anim != null and is_instance_valid(_anim):
		_anim.rotation = vel.angle() + PI * 0.5
	if _trail != null and is_instance_valid(_trail):
		_trail.direction = -direction
	if _smoke != null and is_instance_valid(_smoke):
		_smoke.direction = -direction


func _physics_process(delta: float) -> void:
	if _dead:
		return
	_elapsed += delta
	global_position += direction * speed * delta
	if _trail_line != null and is_instance_valid(_trail_line):
		_trail_line.add_point(global_position)
		while _trail_line.get_point_count() > 7:
			_trail_line.remove_point(0)
	# gentle pulse glow
	if _glow != null and is_instance_valid(_glow):
		var p: float = 0.5 + sin(_elapsed * 18.0) * 0.08
		_glow.scale = Vector2(p, p)
	if _elapsed >= lifetime:
		_burst(false)


func _on_area_entered(_area: Area2D) -> void:
	pass


func _on_body_entered(body: Node) -> void:
	if _dead or body == null or not is_instance_valid(body):
		return
	if body.is_in_group("player") and body.has_method("take_damage"):
		body.take_damage(damage, Vector2(signf(direction.x) * 118.0, -76.0), self)
		_burst(true)
		return
	# wall / stone / tilemap
	if body is TileMapLayer or body is TileMap:
		_burst(true)
		return
	if body is StaticBody2D and not body.is_in_group("one_way_platform"):
		_burst(true)
		return


func _burst(hit: bool) -> void:
	if _dead:
		return
	_dead = true
	# sparks burst
	GameState.spawn_vfx(get_parent(), TEX_BURST, 5, 48, 48, global_position, false, 20.0, Color(2.4, 0.9, 0.45, 1.0))
	# ember sparks
	var sparks := CPUParticles2D.new()
	sparks.global_position = global_position
	sparks.texture = TEX_FF
	sparks.amount = 14
	sparks.lifetime = 0.35
	sparks.one_shot = true
	sparks.explosiveness = 1.0
	sparks.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	sparks.emission_sphere_radius = 4.0
	sparks.direction = -direction
	sparks.spread = 80.0
	sparks.gravity = Vector2(0.0, 120.0)
	sparks.initial_velocity_min = 50.0
	sparks.initial_velocity_max = 140.0
	sparks.scale_amount_min = 0.8
	sparks.scale_amount_max = 1.6
	sparks.color = Color(1.0, 0.55, 0.2, 0.98)
	sparks.z_index = 30
	get_parent().add_child(sparks)
	sparks.emitting = true
	var tws := sparks.create_tween()
	tws.tween_interval(0.5)
	tws.tween_callback(sparks.queue_free)

	GameState.spawn_projectile_sparks(get_parent(), global_position, -direction, Color(1.0, 0.62, 0.24, 0.98), 10)
	if hit:
		GameState.spawn_scorch_decal(get_parent(), global_position, Vector2(0.85, 0.45), Color(0.10, 0.04, 0.04, 0.68), 10.0)
	GameState.shake_camera(2.4 if hit else 1.2, 0.08)

	# detach trail/smoke so they fade naturally
	_detach_particle(_trail)
	_detach_particle(_smoke)
	_trail = null
	_smoke = null
	queue_free()


func _detach_particle(p: CPUParticles2D) -> void:
	if p == null or not is_instance_valid(p):
		return
	p.emitting = false
	var parent := get_parent()
	if parent == null:
		p.queue_free()
		return
	remove_child(p)
	parent.add_child(p)
	p.global_position = global_position
	var tw := p.create_tween()
	tw.tween_interval(0.6)
	tw.tween_callback(p.queue_free)
