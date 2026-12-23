extends Area2D

@export var reward_moli: int = 50

const TEX_GLOW: Texture2D = preload("res://assets/pixel16/vfx/glow_radial.png")
const TEX_FF: Texture2D = preload("res://assets/pixel16/vfx/firefly_2x2.png")
const MOLI_SCENE: PackedScene = preload("res://scenes/world/MoliCoin.tscn")

var _opened: bool = false
var _time: float = 0.0
var _glow: Sprite2D = null
var _sparkle: CPUParticles2D = null

@onready var anim: AnimatedSprite2D = $AnimatedSprite2D


func _ready() -> void:
	add_to_group("chest")
	z_index = 18
	anim.play("closed")
	body_entered.connect(_on_body_entered)

	# Subtle pulsing golden glow (additive Sprite2D)
	_glow = Sprite2D.new()
	_glow.texture = TEX_GLOW
	var add_m := CanvasItemMaterial.new()
	add_m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow.material = add_m
	_glow.position = Vector2(0.0, -14.0)
	_glow.scale = Vector2(1.15, 0.95)
	_glow.modulate = Color(1.0, 0.85, 0.35, 0.38)
	_glow.z_index = -1
	add_child(_glow)

	_sparkle = CPUParticles2D.new()
	_sparkle.position = Vector2(0.0, -14.0)
	_sparkle.texture = TEX_FF
	_sparkle.amount = 10
	_sparkle.lifetime = 1.1
	_sparkle.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_sparkle.emission_rect_extents = Vector2(16.0, 11.0)
	_sparkle.direction = Vector2(0.0, -1.0)
	_sparkle.spread = 35.0
	_sparkle.gravity = Vector2(0.0, -18.0)
	_sparkle.initial_velocity_min = 8.0
	_sparkle.initial_velocity_max = 20.0
	_sparkle.scale_amount_min = 0.7
	_sparkle.scale_amount_max = 1.2
	_sparkle.color = Color(1.0, 0.92, 0.45, 0.92)
	add_child(_sparkle)


func _process(delta: float) -> void:
	_time += delta
	if _glow != null and is_instance_valid(_glow):
		var pulse: float = 0.34 + sin(_time * 4.2) * 0.14
		_glow.modulate.a = pulse if not _opened else 0.24
		var sc: float = (1.12 if not _opened else 1.28) + sin(_time * 4.2) * 0.10
		_glow.scale = Vector2(sc, sc * 0.88)


func _on_body_entered(body: Node) -> void:
	if _opened or body == null or not is_instance_valid(body):
		return
	if body.is_in_group("player"):
		open_chest()


func _clamped_cam_local(player: Node2D, cam: Camera2D, world_focus: Vector2, zoom_val: float) -> Vector2:
	var vp_size: Vector2 = get_viewport().get_visible_rect().size
	var half_w: float = (vp_size.x * 0.5) / maxf(1.0, zoom_val)
	var half_h: float = (vp_size.y * 0.5) / maxf(1.0, zoom_val)
	var min_x: float = float(cam.limit_left) + half_w
	var max_x: float = float(cam.limit_right) - half_w
	var min_y: float = float(cam.limit_top) + half_h
	var max_y: float = float(cam.limit_bottom) - half_h
	var cx: float = clampf(world_focus.x, min_x, max_x) if min_x <= max_x else (float(cam.limit_left) + float(cam.limit_right)) * 0.5
	var cy: float = clampf(world_focus.y, min_y, max_y) if min_y <= max_y else (float(cam.limit_top) + float(cam.limit_bottom)) * 0.5
	return Vector2(cx, cy) - player.global_position


func open_chest() -> void:
	if _opened:
		return
	_opened = true
	if _sparkle != null and is_instance_valid(_sparkle):
		_sparkle.emitting = false

	# Lock player control gently & hide combat HUD for cinematic chest zoom!
	GameState.reset_time_scale()
	GameState.cutscene_active = true
	GameState.status_message.emit("")
	GameState.hud_visible_changed.emit(false)
	GameState.boss_hp_changed.emit(false, 0, 1, 1)

	var player := get_tree().get_first_node_in_group("player") as Node2D
	var cam: Camera2D = null
	var orig_cam_pos: Vector2 = Vector2(0.0, -34.0)
	if player != null and is_instance_valid(player) and player.has_node("Camera2D"):
		cam = player.get_node("Camera2D") as Camera2D
		orig_cam_pos = cam.position
		cam.position_smoothing_enabled = false
		var target_local: Vector2 = _clamped_cam_local(player, cam, global_position + Vector2(0.0, -18.0), 2.0)
		var tw_in := create_tween().set_parallel(true)
		tw_in.set_ignore_time_scale(true)
		tw_in.tween_property(cam, "zoom", Vector2(2.0, 2.0), 0.48).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw_in.tween_property(cam, "position", target_local, 0.48).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		await tw_in.finished

	if not is_inside_tree():
		return

	# Play full 8-frame chest opening sequence (shake -> crack -> sparks -> rays -> coin burst -> overflowing gold)
	var sfx := get_node_or_null("/root/SfxManager")
	if sfx != null and sfx.has_method("play_sfx"):
		sfx.call("play_sfx", "chest_open")
	anim.play("open_anim")
	await get_tree().create_timer(0.55, true, false, true).timeout
	if not is_inside_tree():
		return

	# Burst golden particles, bouncing Moli coins & floating text (KHÔNG hồi đầy / cấp thuốc miễn phí)
	GameState.add_moli(reward_moli)
	GameState.shake_camera(2.8, 0.20)
	_spawn_burst_particles()
	GameState.spawn_floating_text(get_parent(), global_position + Vector2(0.0, -38.0), "+%d MOLI · CHIẾN LỢI PHẨM!" % reward_moli, Color(1.0, 0.90, 0.30), true)

	var p := get_parent()
	if p != null and is_instance_valid(p):
		for i in range(6):
			var coin := MOLI_SCENE.instantiate() as Node2D
			coin.global_position = global_position + Vector2(randf_range(-6.0, 6.0), -20.0)
			p.add_child(coin)
			if coin.has_method("launch"):
				coin.launch(Vector2(randf_range(-82.0, 82.0), randf_range(-175.0, -110.0)))
		_spawn_boss_loot(p)

	# Wait until frame 7 finishes cleanly
	if anim.is_playing():
		await anim.animation_finished
	if not is_inside_tree():
		return
	anim.play("opened")

	# Let player admire overflowing gold chest ~0.7s after final frame!
	await get_tree().create_timer(0.7, true, false, true).timeout
	if not is_inside_tree():
		return

	# Giữ nguyên HP, Energy & đúng số thuốc đã mua khi bước sang Vực Hư Vô (KHÔNG cấp miễn phí!)
	if player != null and is_instance_valid(player):
		var cur_hp_v: int = int(player.get("hp")) if player.get("hp") != null else 100
		var cur_en_v: float = float(player.get("energy")) if player.get("energy") != null else 50.0
		GameState.carry_hp = maxi(1, cur_hp_v)
		GameState.carry_energy = maxf(0.0, cur_en_v)
		GameState.carry_potions = -1

	GameState.reset_time_scale()
	if is_inside_tree():
		GameState.void_portal_sequence_requested.emit(global_position)


func _spawn_boss_loot(parent: Node) -> void:
	var inv := get_node_or_null("/root/InventoryManager")
	if inv == null or not inv.has_method("spawn_loot_burst"):
		return
	# Rương Chương I (sau Ảnh Thân Kuisar): rơi chắc chắn 3 món hiếm + 1 Cổ Vật Hiếm cho Quán Thuốc
	var drops: Array = [
		{"id": "kuisar_core", "count": 1, "chance": 1.0},
		{"id": "void_crystal", "count": 1, "chance": 1.0},
		{"id": "ancient_key", "count": 1, "chance": 1.0},
		{"id": "crimson_gem", "count": 1, "chance": 1.0},
	]
	inv.call("spawn_loot_burst", parent, global_position + Vector2(0.0, -14.0), drops)


func _spawn_burst_particles() -> void:
	var burst := CPUParticles2D.new()
	burst.position = Vector2(0.0, -18.0)
	burst.texture = TEX_FF
	burst.amount = 26
	burst.lifetime = 0.95
	burst.one_shot = true
	burst.explosiveness = 0.85
	burst.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	burst.emission_rect_extents = Vector2(12.0, 6.0)
	burst.direction = Vector2(0.0, -1.0)
	burst.spread = 65.0
	burst.gravity = Vector2(0.0, 145.0)
	burst.initial_velocity_min = 45.0
	burst.initial_velocity_max = 110.0
	burst.scale_amount_min = 0.9
	burst.scale_amount_max = 1.6
	burst.color = Color(1.0, 0.90, 0.36, 1.0)
	burst.z_index = 24
	add_child(burst)
	burst.emitting = true
