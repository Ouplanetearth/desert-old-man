extends Area2D

@export var speed: float = 250.0
@export var damage: int = 32
@export var lifetime: float = 0.95

const TEX_BURST: Texture2D = preload("res://assets/pixel16/vfx/vfx_burst.png")
const TEX_DUST: Texture2D = preload("res://assets/pixel16/vfx/dust_puff_2f.png")

const FOOT_OFFSET_Y: float = 20.0 # Bottom pixel of 56x40 sprite sits flush on floor/platform!

var direction: float = 1.0
var _hit_ids: Dictionary = {}
var _elapsed: float = 0.0
var _vy: float = 0.0
var _grounded: bool = false
var _dead: bool = false
var _trail: CPUParticles2D = null
var _trail_line: Line2D = null
var _base_scale: Vector2 = Vector2.ONE

@onready var anim: AnimatedSprite2D = $AnimatedSprite2D


func setup(dir: float, start_pos: Vector2) -> void:
	direction = 1.0 if dir >= 0.0 else -1.0
	global_position = start_pos
	if is_node_ready() and anim != null:
		anim.flip_h = direction < 0.0
		_snap_to_ground(true)
		if _trail != null and is_instance_valid(_trail):
			_trail.direction = Vector2(-direction, -0.75)
			_trail.position = Vector2(-direction * 14.0, FOOT_OFFSET_Y - 3.0)


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)
	anim.flip_h = direction < 0.0
	anim.play("wave")
	_base_scale = anim.scale
	_spawn_trail()
	call_deferred("_snap_to_ground")


func _snap_to_ground(_force: bool = false) -> void:
	var space := get_world_2d().direct_space_state
	if space == null:
		return
	var from := global_position + Vector2(0.0, -14.0)
	var to := global_position + Vector2(0.0, 48.0)
	var q := PhysicsRayQueryParameters2D.create(from, to, 1)
	q.collide_with_areas = false
	q.collide_with_bodies = true
	var hit := space.intersect_ray(q)
	if hit.size() > 0:
		var gy: float = (hit.position as Vector2).y
		global_position.y = gy - FOOT_OFFSET_Y
		_vy = 0.0
		_grounded = true


func _spawn_trail() -> void:
	_trail = CPUParticles2D.new()
	_trail.name = "SandTrail"
	_trail.texture = TEX_DUST
	_trail.position = Vector2(-direction * 14.0, FOOT_OFFSET_Y - 3.0)
	_trail.amount = 16
	_trail.lifetime = 0.42
	_trail.local_coords = false
	_trail.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_trail.emission_rect_extents = Vector2(9.0, 2.0)
	_trail.direction = Vector2(-direction, -0.75)
	_trail.spread = 30.0
	_trail.gravity = Vector2(0.0, 145.0)
	_trail.initial_velocity_min = 20.0
	_trail.initial_velocity_max = 48.0
	_trail.scale_amount_min = 0.65
	_trail.scale_amount_max = 1.25
	_trail.color = Color(0.95, 0.82, 0.50, 0.88)
	_trail.z_index = -1
	add_child(_trail)

	# Vệt sáng đường đạn/sóng kiếm sắc nét (Line2D trail ngắn)
	_trail_line = Line2D.new()
	_trail_line.width = 3.0
	_trail_line.top_level = true
	_trail_line.z_index = 19
	var add_m := CanvasItemMaterial.new()
	add_m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_trail_line.material = add_m
	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 0.86, 0.42, 0.0))
	grad.set_color(1, Color(1.0, 0.94, 0.62, 0.85))
	_trail_line.gradient = grad
	add_child(_trail_line)


func _on_area_entered(area: Area2D) -> void:
	if area != null and is_instance_valid(area) and area.is_in_group("chest") and area.has_method("open_chest"):
		area.open_chest()


func _physics_process(delta: float) -> void:
	if _dead:
		return
	_elapsed += delta

	# Forward travel
	global_position.x += direction * speed * delta

	# Raycast ground snap so wave rides smoothly along floor & one-way platforms,
	# curving down naturally under gravity when leaving a platform ledge!
	var space := get_world_2d().direct_space_state
	var from := global_position + Vector2(0.0, -8.0)
	var to := global_position + Vector2(0.0, 34.0)
	var q := PhysicsRayQueryParameters2D.create(from, to, 1)
	q.collide_with_areas = false
	q.collide_with_bodies = true
	var hit := space.intersect_ray(q)

	if hit.size() > 0:
		var gy: float = (hit.position as Vector2).y
		var target_y: float = gy - FOOT_OFFSET_Y
		if _grounded and global_position.y >= target_y - 10.0 and global_position.y <= target_y + 12.0:
			global_position.y = target_y
			_vy = 0.0
		elif global_position.y >= target_y:
			global_position.y = target_y
			var hit_hard: bool = _vy > 110.0
			_vy = 0.0
			_grounded = true
			if hit_hard:
				_spawn_land_puff()
		else:
			_grounded = false
			_vy = minf(_vy + 900.0 * delta, 440.0)
			global_position.y += _vy * delta
			if global_position.y >= target_y:
				global_position.y = target_y
				_vy = 0.0
				_grounded = true
				_spawn_land_puff()
	else:
		# Left platform edge: fall in gravity arc!
		_grounded = false
		_vy = minf(_vy + 900.0 * delta, 460.0)
		global_position.y += _vy * delta
		if global_position.y > 320.0:
			_burst_out()
			return

	# Smooth rise-and-sink scale animation anchored cleanly at bottom!
	var t: float = clampf(_elapsed / maxf(lifetime, 0.01), 0.0, 1.0)
	var rise_t: float = clampf(t / 0.18, 0.0, 1.0)
	var sink_t: float = clampf((t - 0.68) / 0.32, 0.0, 1.0)
	var sy: float = lerpf(0.32, 1.12, sin(rise_t * PI * 0.5)) * lerpf(1.0, 0.35, sink_t)
	var sx: float = lerpf(0.75, 1.06, sin(rise_t * PI * 0.5)) * lerpf(1.0, 0.85, sink_t)
	anim.scale = Vector2(sx * _base_scale.x, sy * _base_scale.y)
	# Compensate bottom anchor when scaling vertically so feet stay planted on ground!
	anim.position.y = FOOT_OFFSET_Y * (1.0 - sy)

	if t >= 0.74:
		modulate.a = clampf((1.0 - t) / 0.26, 0.0, 1.0)
		if _trail != null and is_instance_valid(_trail):
			_trail.emitting = false

	if _trail != null and is_instance_valid(_trail):
		_trail.direction = Vector2(-direction, -0.75)
		_trail.position = Vector2(-direction * 14.0, FOOT_OFFSET_Y - 3.0)

	if _trail_line != null and is_instance_valid(_trail_line):
		var head := global_position + Vector2(0.0, FOOT_OFFSET_Y - 9.0)
		_trail_line.add_point(head)
		while _trail_line.get_point_count() > 7:
			_trail_line.remove_point(0)

	if _elapsed >= lifetime:
		_burst_out()


func _spawn_land_puff() -> void:
	GameState.spawn_dust(get_parent(), global_position + Vector2(0.0, FOOT_OFFSET_Y), direction < 0.0)


func _spawn_hit_burst(at: Vector2, big: bool = false) -> void:
	var sc: float = 24.0 if big else 20.0
	GameState.spawn_vfx(get_parent(), TEX_BURST, 5, 48, 48, at, false, sc, Color(1.9, 1.55, 0.78, 1.0))
	# sand dust clumps
	var p := CPUParticles2D.new()
	p.global_position = at
	p.texture = TEX_DUST
	p.amount = 10 if big else 7
	p.lifetime = 0.38
	p.one_shot = true
	p.explosiveness = 0.95
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 6.0
	p.direction = Vector2(-direction, -1.0)
	p.spread = 70.0
	p.gravity = Vector2(0.0, 220.0)
	p.initial_velocity_min = 40.0
	p.initial_velocity_max = 110.0
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.2
	p.color = Color(0.98, 0.86, 0.55, 0.95)
	p.z_index = 26
	get_parent().add_child(p)
	p.emitting = true
	# auto free
	var tw := p.create_tween()
	tw.tween_interval(0.55)
	tw.tween_callback(p.queue_free)


func _burst_out() -> void:
	if _dead:
		return
	_dead = true
	_spawn_hit_burst(global_position + Vector2(0.0, -2.0), false)
	_cleanup_and_free()


func _cleanup_and_free() -> void:
	if _trail != null and is_instance_valid(_trail):
		_trail.emitting = false
		# detach trail so it can fade out naturally
		var t := _trail
		_trail = null
		var parent := get_parent()
		remove_child(t)
		if parent != null:
			parent.add_child(t)
			t.global_position = global_position + Vector2(-direction * 10.0, 10.0)
			var tw := t.create_tween()
			tw.tween_interval(0.45)
			tw.tween_callback(t.queue_free)
	queue_free()


func _on_body_entered(body: Node) -> void:
	if _dead:
		return
	if body == null or not is_instance_valid(body):
		return
	if body.is_in_group("enemy"):
		var id: int = body.get_instance_id()
		if _hit_ids.has(id):
			return
		_hit_ids[id] = true
		if body.has_method("take_damage"):
			body.take_damage(damage, Vector2(direction * 115.0, -52.0))
			_spawn_hit_burst(body.global_position + Vector2(0.0, -14.0), true)
			GameState.spawn_projectile_sparks(get_parent(), body.global_position + Vector2(0.0, -14.0), Vector2(-direction, -0.4), Color(1.0, 0.88, 0.42, 0.98), 8)
			GameState.hitstop(0.035)
			GameState.shake_camera(2.4, 0.08)
	elif body is TileMapLayer or (body is StaticBody2D and not body.is_in_group("one_way_platform")):
		_spawn_hit_burst(global_position, true)
		GameState.spawn_projectile_sparks(get_parent(), global_position + Vector2(0.0, 8.0), Vector2(-direction, -0.35), Color(1.0, 0.88, 0.45, 0.98), 9)
		GameState.spawn_scorch_decal(get_parent(), global_position + Vector2(0.0, FOOT_OFFSET_Y - 2.0), Vector2(0.95, 0.42), Color(0.12, 0.08, 0.05, 0.60), 10.0)
		GameState.shake_camera(1.8, 0.08)
		_cleanup_and_free()
