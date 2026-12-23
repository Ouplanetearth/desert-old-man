extends Node2D
## WeatherFX - lightweight 60fps atmospheric VFX (no GPUParticles2D, no PointLight2D, no WorldEnvironment)
## Dùng cho hub ngoài trời: VillageStreet / VillageMarket.

@export var lightning_enabled: bool = true
@export var ash_enabled: bool = true
@export var smoke_enabled: bool = true
@export var smoke_points: Array[Vector2] = []

var _rng := RandomNumberGenerator.new()
var _lightning_timer: float = 3.5
var _bolt_main: Line2D = null
var _bolt_glow: Line2D = null
var _bolt_branch_a: Line2D = null
var _bolt_branch_b: Line2D = null
var _flash: ColorRect = null


func _ready() -> void:
	_rng.randomize()
	z_as_relative = false
	z_index = -4
	_lightning_timer = _rng.randf_range(2.5, 5.5)
	if lightning_enabled:
		_build_lightning()
	if ash_enabled:
		_build_embers_and_ash()
	if smoke_enabled:
		_build_smoke()
	set_process(true)


func _process(delta: float) -> void:
	if lightning_enabled:
		_lightning_timer -= delta
		if _lightning_timer <= 0.0:
			_lightning_timer = _rng.randf_range(4.5, 8.5)
			_trigger_lightning()


func _make_line(name_str: String, width: float, col: Color, z: int) -> Line2D:
	var ln := Line2D.new()
	ln.name = name_str
	ln.width = width
	ln.default_color = col
	ln.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ln.antialiased = false
	ln.z_index = z
	ln.visible = false
	ln.begin_cap_mode = Line2D.LINE_CAP_NONE
	ln.end_cap_mode = Line2D.LINE_CAP_NONE
	ln.joint_mode = Line2D.LINE_JOINT_SHARP
	return ln


func _build_lightning() -> void:
	# Backing đỏ mờ (width 4.0) + lõi trắng sáng (width 2.0) + 1-2 nhánh nhỏ
	_bolt_glow = _make_line("SkyBoltGlow", 4.0, Color(1.0, 0.27, 0.27, 0.45), -7)
	add_child(_bolt_glow)
	_bolt_main = _make_line("SkyBoltMain", 2.0, Color(1.0, 0.95, 0.93, 1.0), -6)
	add_child(_bolt_main)
	_bolt_branch_a = _make_line("SkyBoltBranchA", 1.1, Color(1.0, 0.86, 0.84, 0.9), -6)
	add_child(_bolt_branch_a)
	_bolt_branch_b = _make_line("SkyBoltBranchB", 0.9, Color(1.0, 0.80, 0.78, 0.75), -6)
	add_child(_bolt_branch_b)

	_flash = ColorRect.new()
	_flash.name = "LightningFlash"
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.color = Color(0.98, 0.78, 0.80, 0.0)
	_flash.position = Vector2.ZERO
	_flash.size = Vector2(630.0, 270.0)
	_flash.z_index = -5
	add_child(_flash)


func _make_jagged_points(start: Vector2, end: Vector2, segments: int, jitter: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	pts.append(start)
	for i in range(1, segments):
		var t := float(i) / float(segments)
		var p := start.lerp(end, t)
		p.x += _rng.randf_range(-jitter, jitter)
		p.y += _rng.randf_range(-jitter * 0.25, jitter * 0.25)
		pts.append(p)
	pts.append(end)
	return pts


func _trigger_lightning() -> void:
	if _bolt_main == null or _flash == null:
		return
	# Tia sét ngoằn ngoèo phía xa sau công trình/đồi (không che actor)
	var start := Vector2(_rng.randf_range(120.0, 520.0), _rng.randf_range(14.0, 34.0))
	var end := Vector2(start.x + _rng.randf_range(-55.0, 55.0), _rng.randf_range(96.0, 150.0))
	var main_pts := _make_jagged_points(start, end, _rng.randi_range(7, 10), 18.0)
	_bolt_main.points = main_pts
	_bolt_glow.points = main_pts
	_bolt_main.visible = true
	_bolt_glow.visible = true

	# Nhánh phụ 1-2 nhánh tách từ đoạn giữa
	_set_branch(_bolt_branch_a, main_pts, true)
	_set_branch(_bolt_branch_b, main_pts, _rng.randf() > 0.35)

	_flash.color = Color(0.98, 0.78, 0.80, 0.0)
	var tw := create_tween()
	# Double-flash: 0.05s -> 0.25, dip 0.04s -> 0.10, 0.08s -> 0.34, fade out 0.22s
	tw.tween_property(_flash, "color:a", 0.25, 0.05)
	tw.tween_property(_flash, "color:a", 0.10, 0.04)
	tw.tween_property(_flash, "color:a", 0.34, 0.08)
	tw.tween_property(_flash, "color:a", 0.0, 0.22)
	tw.parallel().tween_callback(func() -> void:
		if is_instance_valid(_bolt_main): _bolt_main.visible = false
		if is_instance_valid(_bolt_glow): _bolt_glow.visible = false
		if is_instance_valid(_bolt_branch_a): _bolt_branch_a.visible = false
		if is_instance_valid(_bolt_branch_b): _bolt_branch_b.visible = false
	).set_delay(0.16)

	# Sấm nhẹ tùy chọn (an toàn nếu SFX không tồn tại)
	var sfx := get_node_or_null("/root/SfxManager")
	if sfx != null and sfx.has_method("play_sfx"):
		sfx.call("play_sfx", "thunder_rumble", -10.0)


func _set_branch(line: Line2D, main_pts: PackedVector2Array, enabled: bool) -> void:
	if line == null:
		return
	if not enabled or main_pts.size() < 4:
		line.visible = false
		return
	var idx := _rng.randi_range(2, main_pts.size() - 3)
	var origin: Vector2 = main_pts[idx]
	var dir_x := _rng.randf_range(-42.0, 42.0)
	if absf(dir_x) < 14.0:
		dir_x = 14.0 * signf(dir_x if dir_x != 0.0 else 1.0)
	var target := origin + Vector2(dir_x, _rng.randf_range(24.0, 52.0))
	var bpts := _make_jagged_points(origin, target, _rng.randi_range(3, 5), 10.0)
	line.points = bpts
	line.visible = true


func _make_pixel_texture(w: int, h: int, col: Color) -> Texture2D:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(col)
	return ImageTexture.create_from_image(img)


func _build_embers_and_ash() -> void:
	# Ember cam-đỏ phát sáng trôi lên/trái (nhanh, nhỏ 1x1-2x2)
	var embers := CPUParticles2D.new()
	embers.name = "EmbersGlow"
	embers.amount = 48
	embers.lifetime = 3.8
	embers.preprocess = 2.0
	embers.local_coords = false
	embers.emitting = true
	embers.texture = _make_pixel_texture(2, 2, Color("#FFB347"))
	embers.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	embers.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	embers.emission_rect_extents = Vector2(340.0, 130.0)
	embers.direction = Vector2(-0.7, -1.0)
	embers.spread = 28.0
	embers.gravity = Vector2(-10.0, -18.0)
	embers.initial_velocity_min = 28.0
	embers.initial_velocity_max = 62.0
	embers.angular_velocity_min = -20.0
	embers.angular_velocity_max = 20.0
	embers.scale_amount_min = 0.5
	embers.scale_amount_max = 1.0
	var ember_grad := Gradient.new()
	ember_grad.set_color(0, Color("#FFB347"))
	ember_grad.add_point(0.45, Color("#FF7B2B"))
	ember_grad.set_color(1, Color(1.0, 0.35, 0.15, 0.0))
	embers.color_ramp = ember_grad
	embers.z_index = 6
	embers.position = Vector2(340.0, 150.0)
	add_child(embers)

	# Tro ấm nhạt quét nhanh theo gió ngang
	var ash := CPUParticles2D.new()
	ash.name = "AshSweep"
	ash.amount = 24
	ash.lifetime = 4.8
	ash.preprocess = 2.0
	ash.local_coords = false
	ash.emitting = true
	ash.texture = _make_pixel_texture(2, 1, Color("#C8B0A0"))
	ash.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ash.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	ash.emission_rect_extents = Vector2(360.0, 120.0)
	ash.direction = Vector2(-1.0, 0.08)
	ash.spread = 14.0
	ash.gravity = Vector2(-8.0, 3.0)
	ash.initial_velocity_min = 34.0
	ash.initial_velocity_max = 72.0
	ash.angular_velocity_min = -10.0
	ash.angular_velocity_max = 10.0
	ash.scale_amount_min = 0.5
	ash.scale_amount_max = 1.0
	ash.color = Color(0.78, 0.69, 0.63, 0.55)
	ash.z_index = 6
	ash.position = Vector2(360.0, 126.0)
	add_child(ash)


func _build_smoke() -> void:
	# Khói bốc lên từ đuốc/brazier (CPUParticles2D amount 14, puff 3x3-5x5)
	for i in range(smoke_points.size()):
		var sp: Vector2 = smoke_points[i]
		var smoke := CPUParticles2D.new()
		smoke.name = "TorchSmoke_%d" % i
		smoke.amount = 14
		smoke.lifetime = 2.6
		smoke.preprocess = 1.2
		smoke.local_coords = true
		smoke.emitting = true
		smoke.texture = _make_pixel_texture(4, 4, Color(0.82, 0.80, 0.78, 0.55))
		smoke.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		smoke.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		smoke.emission_rect_extents = Vector2(2.5, 1.5)
		smoke.direction = Vector2(-0.15, -1.0)
		smoke.spread = 22.0
		smoke.gravity = Vector2(-3.0, -10.0)
		smoke.initial_velocity_min = 10.0
		smoke.initial_velocity_max = 20.0
		smoke.scale_amount_min = 0.75
		smoke.scale_amount_max = 1.25
		var smoke_grad := Gradient.new()
		smoke_grad.set_color(0, Color(0.84, 0.82, 0.80, 0.28))
		smoke_grad.add_point(0.5, Color(0.74, 0.72, 0.70, 0.18))
		smoke_grad.set_color(1, Color(0.62, 0.60, 0.58, 0.0))
		smoke.color_ramp = smoke_grad
		smoke.z_index = 6
		smoke.position = sp
		add_child(smoke)
