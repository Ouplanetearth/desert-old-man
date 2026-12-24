extends Node2D

const TEST_ARENA_SCENE: String = "res://scenes/levels/TestArena.tscn"

@onready var player: CharacterBody2D = $Player
@onready var action_hud: CanvasLayer = $ActionHUD
@onready var dummy: CharacterBody2D = $Dummy
@onready var dummy_sprite: AnimatedSprite2D = $Dummy/Sprite2D
@onready var dummy_shadow: Sprite2D = $Dummy/Shadow
@onready var player_shadow: Sprite2D = $PlayerShadow
@onready var dust_particles: CPUParticles2D = $DustParticles
@onready var white_flash: ColorRect = $FlashLayer/WhiteFlash
@onready var instruction_label: Label = $TutorialUILayer/Panel/VBox/InstructionLabel
@onready var step_label: Label = $TutorialUILayer/Panel/VBox/StepLabel
@onready var skip_button: Button = $TutorialUILayer/SkipButton
@onready var check_icon: Label = $TutorialUILayer/Panel/CheckIcon
@onready var panel: PanelContainer = $TutorialUILayer/Panel

var _step: int = 0
var _done: bool = false
var _transitioning: bool = false
var _step_hits: int = 0
var _moved_left: bool = false
var _moved_right: bool = false
var _jumped: bool = false
var _dash_done: bool = false
var _parry_done: bool = false
var _step_locked: bool = false

# Step 3 dash telegraph
var _dash_window_active: bool = false
var _dash_window_timer: float = 0.0
var _dash_telegraph_timer: float = 0.0
@onready var _dash_warn: ColorRect = $Dummy/DashWarn

# Step 4 parry telegraph
var _parry_window_active: bool = false
var _parry_window_timer: float = 0.0
var _parry_telegraph_timer: float = 0.0
var _parry_cooldown: float = 0.0
var _parry_flash_on: bool = false

var _highlight_tw: Tween
var _current_highlight_nodes: Array[CanvasItem] = []
var _dummy_base_pos: Vector2 = Vector2.ZERO
var _dummy_hit_tw: Tween
var _dummy_alive: bool = true

const C_BG := Color(0.11, 0.10, 0.10, 0.94)
const C_BORDER := Color(0.72, 0.52, 0.28, 0.96)
const C_TEXT := Color(0.95, 0.90, 0.78, 1.0)
const C_ACCENT := Color(0.95, 0.78, 0.42, 1.0)
const C_DUMMY := Color(0.72, 0.74, 0.82, 1.0)


func _ready() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	GameState.cutscene_active = false
	GameState.ensure_min_start_potions()
	GameState.hud_visible_changed.emit(true)
	if white_flash != null:
		white_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mm := get_node_or_null("/root/MusicManager")
	if mm != null:
		if mm.has_method("set_paused_duck"):
			mm.call("set_paused_duck", false)
		if mm.has_method("play_main_theme"):
			mm.call("play_main_theme", 0.8, -6.0)
	_dummy_base_pos = dummy.global_position
	_setup_world()
	_setup_ui_style()
	_setup_dummy()
	_connect_signals()
	_hide_backpack_for_tutorial()
	skip_button.pressed.connect(_on_skip_pressed)
	# Mờ nhanh để lộ nền tối (không giữ màn trắng xóa)
	_start_tutorial_intro_fade()
	_start_step(1)


func _start_tutorial_intro_fade() -> void:
	# Nếu TestArena đã chuyển kèm flash trắng (persistent) thì dùng lại để không lóe
	if GameState.has_meta("tutorial_white_flash"):
		var old_layer = GameState.get_meta("tutorial_white_flash")
		if is_instance_valid(old_layer) and old_layer is CanvasLayer:
			GameState.remove_meta("tutorial_white_flash")
			var rect_old := (old_layer as CanvasLayer).get_node_or_null("WhiteFlash") as ColorRect
			if rect_old == null:
				rect_old = (old_layer as CanvasLayer).get_node_or_null("ColorRect") as ColorRect
			if rect_old != null:
				(old_layer as CanvasLayer).layer = 120
				if old_layer.get_parent() != get_tree().root:
					if old_layer.get_parent() != null:
						old_layer.get_parent().remove_child(old_layer)
					get_tree().root.add_child(old_layer)
				# Ẩn flash local để tránh chồng lớp
				if white_flash != null:
					white_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
					white_flash.color = Color(1.0, 1.0, 1.0, 0.0)
					white_flash.visible = false
				rect_old.mouse_filter = Control.MOUSE_FILTER_IGNORE
				rect_old.visible = true
				rect_old.color = Color(1.0, 1.0, 1.0, 1.0)
				var tw_ext := create_tween()
				tw_ext.tween_property(rect_old, "color:a", 0.0, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
				tw_ext.finished.connect(func() -> void:
					if is_instance_valid(old_layer):
						old_layer.queue_free()
				)
				return
		GameState.remove_meta("tutorial_white_flash")

	# Fallback: dùng flash local trong scene
	if white_flash != null:
		white_flash.visible = true
		white_flash.color = Color(1.0, 1.0, 1.0, 1.0)
		var tw_flash := create_tween()
		tw_flash.tween_property(white_flash, "color:a", 0.0, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _setup_world() -> void:
	# Camera giới hạn trong phòng tutorial
	if player.has_node("Camera2D"):
		var cam := player.get_node("Camera2D") as Camera2D
		cam.enabled = true
		cam.limit_left = 0
		cam.limit_right = 480
		cam.limit_top = 0
		cam.limit_bottom = 270
		cam.position_smoothing_enabled = true
		cam.position = Vector2(0.0, -34.0)
		cam.zoom = Vector2(1.0, 1.0)
		cam.reset_smoothing()
	# Bảo đảm filter NEAREST
	if player.has_node("AnimatedSprite2D"):
		var anim := player.get_node("AnimatedSprite2D") as AnimatedSprite2D
		anim.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	dummy_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	dummy_shadow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	player_shadow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _setup_ui_style() -> void:
	skip_button.text = "Bỏ qua >>"
	skip_button.add_theme_color_override("font_color", Color(0.95, 0.90, 0.78, 1.0))
	skip_button.add_theme_color_override("font_hover_color", Color(1.0, 0.86, 0.50, 1.0))
	skip_button.add_theme_color_override("font_pressed_color", Color(1.0, 0.92, 0.62, 1.0))
	skip_button.add_theme_font_size_override("font_size", 10)
	var skip_sb := StyleBoxFlat.new()
	skip_sb.bg_color = Color(0.12, 0.10, 0.09, 0.92)
	skip_sb.border_color = Color(0.72, 0.52, 0.28, 0.96)
	skip_sb.set_border_width_all(1)
	skip_sb.corner_radius_top_left = 2
	skip_sb.corner_radius_top_right = 2
	skip_sb.corner_radius_bottom_left = 2
	skip_sb.corner_radius_bottom_right = 2
	skip_sb.content_margin_left = 6
	skip_sb.content_margin_right = 6
	skip_sb.content_margin_top = 2
	skip_sb.content_margin_bottom = 2
	var skip_sb_hover := skip_sb.duplicate() as StyleBoxFlat
	skip_sb_hover.bg_color = Color(0.20, 0.16, 0.12, 0.96)
	skip_sb_hover.border_color = Color(0.95, 0.78, 0.42, 1.0)
	skip_button.add_theme_stylebox_override("normal", skip_sb)
	skip_button.add_theme_stylebox_override("hover", skip_sb_hover)
	skip_button.add_theme_stylebox_override("pressed", skip_sb_hover)
	skip_button.add_theme_stylebox_override("focus", skip_sb)

	check_icon.visible = false
	check_icon.text = "✓"
	check_icon.add_theme_color_override("font_color", Color(0.52, 0.92, 0.56, 1.0))
	step_label.add_theme_color_override("font_color", C_ACCENT)
	step_label.add_theme_font_size_override("font_size", 9)
	instruction_label.add_theme_color_override("font_color", C_TEXT)
	# Panel style đá đen obsidian + viền đồng cổ
	var sb := StyleBoxFlat.new()
	sb.bg_color = C_BG
	sb.border_color = C_BORDER
	sb.set_border_width_all(2)
	sb.corner_radius_top_left = 2
	sb.corner_radius_top_right = 2
	sb.corner_radius_bottom_left = 2
	sb.corner_radius_bottom_right = 2
	sb.set_content_margin_all(8)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.35)
	sb.shadow_size = 2
	panel.add_theme_stylebox_override("panel", sb)


func _setup_dummy() -> void:
	dummy.visible = true
	dummy.modulate = C_DUMMY
	dummy.add_to_group("enemy")
	_dash_warn.visible = false
	_dash_warn.color = Color(1.0, 0.2, 0.2, 0.0)
	_update_dummy_shadow()
	_update_player_shadow()
	_setup_dummy_anim()


func _setup_dummy_anim() -> void:
	if not is_instance_valid(dummy_sprite):
		return
	var tex: Texture2D = load("res://assets/dark_sheets/anim_tutorial_dummy_8f.png") as Texture2D
	var sf := SpriteFrames.new()
	var frames: Array[AtlasTexture] = []
	if tex != null:
		for i in range(8):
			var at := AtlasTexture.new()
			at.atlas = tex
			at.region = Rect2((i % 4) * 48, int(i / 4) * 48, 48, 48)
			frames.append(at)
	sf.add_animation("idle")
	sf.set_animation_speed("idle", 4.0)
	sf.set_animation_loop("idle", true)
	for i in [0, 1, 2, 3]:
		sf.add_frame("idle", frames[i])
	sf.add_animation("parry")
	sf.set_animation_speed("parry", 1.0)
	sf.set_animation_loop("parry", false)
	if frames.size() > 4:
		sf.add_frame("parry", frames[4])
	dummy_sprite.sprite_frames = sf
	dummy_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	dummy_sprite.play("idle")


func _hide_backpack_for_tutorial() -> void:
	if action_hud == null:
		return
	if action_hud.has_method("hide_backpack_button"):
		action_hud.call("hide_backpack_button")
	var bp = action_hud.get("_backpack_btn")
	if bp != null and is_instance_valid(bp):
		bp.visible = false
	var dot = action_hud.get("_backpack_dot")
	if dot != null and is_instance_valid(dot):
		dot.visible = false
	# Ẩn thanh EXP xám thừa dưới hàng icon vàng/bình máu trong hướng dẫn
	var exp_bg = action_hud.get("_exp_bar_bg")
	if exp_bg != null and is_instance_valid(exp_bg):
		exp_bg.visible = false


func _connect_signals() -> void:
	if is_instance_valid(dummy) and dummy.has_signal("hit_received"):
		dummy.hit_received.connect(_on_dummy_hit)


func _physics_process(delta: float) -> void:
	if _transitioning:
		return
	_update_player_shadow()
	_update_dummy_shadow()
	_keep_dummy_on_floor()

	var can_process_step := not (_done or _step_locked or (not _dummy_alive and _step != 5))
	if can_process_step:
		match _step:
			1:
				_process_step_move_jump()
			2:
				_process_step_attack()
			3:
				_process_step_dash(delta)
			4:
				_process_step_parry(delta)
			5:
				_process_step_skill()

	# Kẹp player trong phòng
	if is_instance_valid(player):
		player.global_position.x = clampf(player.global_position.x, 24.0, 456.0)
		if player.global_position.y > 320.0:
			player.global_position = Vector2(150.0, 190.0)
			player.velocity = Vector2.ZERO


func _process_step_move_jump() -> void:
	if not is_instance_valid(player):
		return
	var axis := Input.get_axis("move_left", "move_right")
	if axis < -0.2:
		_moved_left = true
	if axis > 0.2:
		_moved_right = true
	if Input.is_action_just_pressed("jump") or player.velocity.y < -10.0:
		_jumped = true
	if _moved_left and _moved_right and _jumped:
		_complete_step()


func _process_step_attack() -> void:
	# Đếm hit qua _step_hits (tăng trong _on_dummy_hit)
	pass


func _process_step_dash(delta: float) -> void:
	if not is_instance_valid(player) or not is_instance_valid(dummy):
		return
	# Chu kỳ cảnh báo đỏ
	_dash_telegraph_timer -= delta
	if not _dash_window_active:
		if _dash_telegraph_timer <= 0.0:
			_dash_window_active = true
			_dash_window_timer = 0.85
			_dash_telegraph_timer = 1.4
			_show_dash_warn(true)
	else:
		_dash_window_timer -= delta
		# Phát hiện dash xuyên qua vùng cảnh báo
		var in_zone: bool = absf(player.global_position.x - dummy.global_position.x) < 72.0
		var dashing: bool = player.get("_dash_timer") != null and float(player.get("_dash_timer")) > 0.0
		if in_zone and dashing:
			_dash_done = true
			_show_dash_warn(false)
			_complete_step()
			return
		if _dash_window_timer <= 0.0:
			_dash_window_active = false
			_show_dash_warn(false)


func _process_step_parry(delta: float) -> void:
	if not is_instance_valid(player) or not is_instance_valid(dummy):
		return
	_parry_cooldown = maxf(0.0, _parry_cooldown - delta)
	_parry_telegraph_timer -= delta

	if not _parry_window_active:
		if _parry_telegraph_timer <= 0.0 and _parry_cooldown <= 0.0:
			# Bắt đầu nháy vàng báo hiệu
			_parry_window_active = true
			_parry_window_timer = 0.55
			_parry_telegraph_timer = 99.0
			_set_dummy_flash_yellow(true)
	else:
		_parry_window_timer -= delta
		# Cửa sổ parry thành công: player đang parry trong lúc dummy "đánh"
		var parrying: bool = float(player.get("_parry_timer")) > 0.0
		var shielding: bool = float(player.get("_shield_timer")) > 0.0
		var close_enough: bool = absf(player.global_position.x - dummy.global_position.x) < 70.0
		if (parrying or shielding) and close_enough:
			_parry_done = true
			_parry_window_active = false
			_set_dummy_flash_yellow(false)
			_spawn_parry_success_fx()
			_complete_step()
			return
		# Hết cửa sổ -> dummy "đánh trượt"
		if _parry_window_timer <= 0.0:
			_parry_window_active = false
			_set_dummy_flash_yellow(false)
			# Phản hồi nhẹ để dạy nhịp
			_do_dummy_attack_whiff()
			_parry_cooldown = 0.7
			_parry_telegraph_timer = 0.8


func _process_step_skill() -> void:
	# hoàn tất khi dummy bị kết liễu (skill hit)
	pass


func _show_dash_warn(active: bool) -> void:
	_dash_warn.visible = active
	if active:
		_dash_warn.color = Color(1.0, 0.18, 0.18, 0.38)
		var tw := create_tween().set_loops()
		tw.tween_property(_dash_warn, "color:a", 0.08, 0.12)
		tw.tween_property(_dash_warn, "color:a", 0.42, 0.12)
		_dash_warn.set_meta("tw", tw)
	else:
		if _dash_warn.has_meta("tw"):
			var tw: Tween = _dash_warn.get_meta("tw")
			if tw and tw.is_valid():
				tw.kill()
		_dash_warn.color = Color(1.0, 0.2, 0.2, 0.0)


func _set_dummy_flash_yellow(active: bool) -> void:
	_parry_flash_on = active
	if not is_instance_valid(dummy_sprite):
		return
	if active:
		dummy_sprite.modulate = Color(1.0, 0.95, 0.35, 1.0)
		if dummy_sprite.sprite_frames != null and dummy_sprite.sprite_frames.has_animation("parry"):
			dummy_sprite.play("parry")
		var tw := create_tween().set_loops()
		tw.tween_property(dummy_sprite, "modulate", Color(1.0, 1.0, 0.7, 1.0), 0.1)
		tw.tween_property(dummy_sprite, "modulate", Color(1.0, 0.82, 0.2, 1.0), 0.1)
		dummy_sprite.set_meta("flash_tw", tw)
	else:
		if dummy_sprite.has_meta("flash_tw"):
			var tw: Tween = dummy_sprite.get_meta("flash_tw")
			if tw and tw.is_valid():
				tw.kill()
		dummy_sprite.modulate = C_DUMMY
		if dummy_sprite.sprite_frames != null and dummy_sprite.sprite_frames.has_animation("idle"):
			dummy_sprite.play("idle")


func _do_dummy_attack_whiff() -> void:
	# Nhát đánh hụt để tạo nhịp "đỡ đúng lúc"
	if not is_instance_valid(dummy_sprite):
		return
	var tw := create_tween()
	var start_x := dummy_sprite.position.x
	tw.tween_property(dummy_sprite, "position:x", start_x - 10.0, 0.06)
	tw.tween_property(dummy_sprite, "position:x", start_x, 0.12)
	# Nếu player đứng quá gần mà không parry/shield thì trừ nhẹ (không chết)
	var close_enough: bool = is_instance_valid(player) and absf(player.global_position.x - dummy.global_position.x) < 46.0
	var shielding: bool = is_instance_valid(player) and float(player.get("_shield_timer")) > 0.0
	var invuln: bool = is_instance_valid(player) and float(player.get("_invuln_timer")) > 0.0
	if close_enough and not shielding and not invuln and is_instance_valid(player) and player.has_method("take_damage"):
		player.take_damage(5, Vector2(signf(player.global_position.x - dummy.global_position.x) * 120.0, -120.0), dummy)


func _spawn_parry_success_fx() -> void:
	if is_instance_valid(player) and player.has_method("trigger_parry_success"):
		player.trigger_parry_success(dummy)
	else:
		GameState.spawn_floating_text(self, dummy.global_position + Vector2(0, -40), "KENG!", Color(1.0, 0.92, 0.28), true)
	GameState.spawn_floating_text(self, dummy.global_position + Vector2(0, -56), "KENG!", Color(1.0, 0.92, 0.28), true)


func _start_step(step: int) -> void:
	_step = step
	_step_locked = false
	_step_hits = 0
	_moved_left = false
	_moved_right = false
	_jumped = false
	_dash_done = false
	_parry_done = false
	_dash_window_active = false
	_parry_window_active = false
	_dash_telegraph_timer = 0.8
	_parry_telegraph_timer = 0.8
	_parry_cooldown = 0.0
	_show_dash_warn(false)
	_set_dummy_flash_yellow(false)
	_apply_step_ui()
	_apply_step_highlight()
	_reset_dummy_for_step()


func _apply_step_ui() -> void:
	step_label.text = "Bước %d/5" % _step
	check_icon.visible = false
	match _step:
		1:
			instruction_label.text = "Di chuyển trái/phải rồi nhảy lên.\n(Thử cả nhảy kép nếu muốn)"
		2:
			instruction_label.text = "Chém 3 nhát vào Hình Nhân Bóng Đen."
		3:
			instruction_label.text = "Khi vệt đỏ hiện ra, lướt né (Dash) xuyên qua Hình Nhân."
		4:
			instruction_label.text = "Đợi Hình Nhân nháy vàng, bấm Đỡ đúng nhịp để bật KENG!"
		5:
			instruction_label.text = "Dùng Lốc Xoáy hoặc Sóng Cát để kết liễu Hình Nhân."
		_:
			instruction_label.text = "Hoàn tất!"


func _apply_step_highlight() -> void:
	_clear_highlight()
	var names: Array[String] = []
	match _step:
		1:
			names = ["BtnLeft", "BtnRight", "BtnJump"]
		2:
			names = ["BtnAttack"]
		3:
			names = ["BtnDash"]
		4:
			names = ["BtnParry"]
		5:
			names = ["BtnSkill1", "BtnSkill2"]
		_:
			names = []
	var nodes: Array[CanvasItem] = []
	for n in names:
		var btn := action_hud.get_node_or_null("BottomRight/" + n)
		if btn == null:
			btn = action_hud.get_node_or_null("BottomLeft/" + n)
		if btn is CanvasItem:
			nodes.append(btn)
	_current_highlight_nodes = nodes
	if _current_highlight_nodes.is_empty():
		return
	_highlight_tw = create_tween().set_loops()
	_highlight_tw.tween_callback(_set_highlight_state.bind(true))
	_highlight_tw.tween_interval(0.28)
	_highlight_tw.tween_callback(_set_highlight_state.bind(false))
	_highlight_tw.tween_interval(0.18)


func _set_highlight_state(on: bool) -> void:
	for n in _current_highlight_nodes:
		if not is_instance_valid(n):
			continue
		if on:
			n.modulate = Color(1.8, 1.8, 1.2, 1.0)
			n.scale = Vector2(1.08, 1.08)
		else:
			n.modulate = Color(1.0, 1.0, 1.0, 1.0)
			n.scale = Vector2(1.0, 1.0)


func _clear_highlight() -> void:
	if _highlight_tw and _highlight_tw.is_valid():
		_highlight_tw.kill()
	_highlight_tw = null
	_set_highlight_state(false)
	_current_highlight_nodes.clear()


func _reset_dummy_for_step() -> void:
	if not is_instance_valid(dummy):
		return
	dummy.global_position = _dummy_base_pos
	dummy.visible = true
	dummy_sprite.modulate = C_DUMMY
	dummy_sprite.position = Vector2(0, -18)
	dummy_sprite.scale = Vector2(1.0, 1.0)
	if _step == 2:
		_step_hits = 0
	if _step == 5:
		_dummy_alive = true
		dummy.set_meta("hp", 1)


func _on_dummy_hit(amount: int, knockback: Vector2, attacker: Node = null) -> void:
	if _transitioning or _step_locked or not _dummy_alive:
		return
	if _step == 2:
		_step_hits += 1
		_play_dummy_hit_fx(knockback)
		_play_ting()
		_show_step_hit_feedback()
		if _step_hits >= 3:
			_complete_step()
		return

	if _step == 5:
		# Chỉ nhận skill: Lốc Xoáy (whirlwind active) hoặc Sóng Cát (sand wave)
		var is_whirlwind: bool = is_instance_valid(player) and float(player.get("_whirlwind_timer")) > 0.0
		var is_sand_wave: bool = attacker != null and is_instance_valid(attacker) and ("sand" in String(attacker.name).to_lower() or "wave" in String(attacker.name).to_lower())
		var is_skill: bool = is_whirlwind or is_sand_wave
		if not is_skill and is_instance_valid(player):
			# fallback: nếu không phải đòn chém thường thì nhận là skill
			var attacking: bool = float(player.get("_attack_timer")) > 0.0 and not is_whirlwind
			if not attacking:
				is_skill = true
		if not is_skill:
			_play_dummy_hit_fx(knockback * 0.3)
			return
		_play_dummy_hit_fx(knockback)
		_kill_dummy_with_skill_fx()
		return

	# Các bước khác: cho phản hồi nhẹ nếu bị đánh
	_play_dummy_hit_fx(knockback * 0.4)


func _play_dummy_hit_fx(knockback: Vector2) -> void:
	if not is_instance_valid(dummy_sprite):
		return
	if _dummy_hit_tw and _dummy_hit_tw.is_valid():
		_dummy_hit_tw.kill()
	dummy_sprite.modulate = Color(1.0, 1.0, 1.0, 1.0)
	var base_x := 0.0
	var push: float = clampf(knockback.x * 0.03, -10.0, 10.0)
	_dummy_hit_tw = create_tween()
	_dummy_hit_tw.tween_property(dummy_sprite, "position:x", base_x + push, 0.05)
	_dummy_hit_tw.parallel().tween_property(dummy_sprite, "modulate", C_DUMMY, 0.12)
	_dummy_hit_tw.tween_property(dummy_sprite, "position:x", base_x, 0.1)
	GameState.shake_camera(1.5, 0.08)


func _show_step_hit_feedback() -> void:
	instruction_label.text = "Chém 3 nhát vào Hình Nhân Bóng Đen. (%d/3)" % _step_hits


func _play_ting() -> void:
	# Ting nhẹ bằng AudioStreamGenerator đơn giản
	var p := AudioStreamPlayer.new()
	p.volume_db = -10.0
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = 22050.0
	gen.buffer_length = 0.2
	p.stream = gen
	add_child(p)
	p.play()
	var playback := p.get_stream_playback() as AudioStreamGeneratorPlayback
	if playback == null:
		p.queue_free()
		return
	var frames: int = int(22050.0 * 0.16)
	var phase: float = 0.0
	var freq: float = 1320.0
	for i in range(frames):
		var t: float = float(i) / 22050.0
		var env: float = exp(-t * 28.0)
		var sample: float = sin(phase) * 0.18 * env
		sample += sin(phase * 2.0) * 0.05 * env
		playback.push_frame(Vector2(sample, sample))
		phase += TAU * freq / 22050.0
	get_tree().create_timer(0.25).timeout.connect(func() -> void:
		if is_instance_valid(p):
			p.queue_free()
	)


func _complete_step() -> void:
	if _step_locked or _transitioning:
		return
	_step_locked = true
	_show_dash_warn(false)
	_set_dummy_flash_yellow(false)
	_clear_highlight()
	_play_ting()
	check_icon.visible = true
	step_label.text = "Bước %d/5 - Xong!" % _step
	await get_tree().create_timer(0.65).timeout
	if _transitioning:
		return
	if _step >= 5:
		_finish_tutorial()
		return
	_start_step(_step + 1)


func _kill_dummy_with_skill_fx() -> void:
	if not _dummy_alive:
		return
	_dummy_alive = false
	_step_locked = true
	_clear_highlight()
	_play_ting()
	check_icon.visible = true
	step_label.text = "Bước 5/5 - Xong!"
	# Tan thành hạt đen-xanh
	_spawn_dummy_burst()
	if is_instance_valid(dummy_sprite):
		var tw := create_tween().set_parallel(true)
		tw.tween_property(dummy_sprite, "modulate:a", 0.0, 0.25)
		tw.tween_property(dummy_sprite, "scale", Vector2(1.2, 0.2), 0.25)
	await get_tree().create_timer(0.85).timeout
	if _transitioning:
		return
	_finish_tutorial()


func _spawn_dummy_burst() -> void:
	var burst := CPUParticles2D.new()
	burst.position = dummy.global_position + Vector2(0, -14)
	burst.emitting = false
	burst.one_shot = true
	burst.explosiveness = 0.95
	burst.amount = 28
	burst.lifetime = 0.7
	burst.direction = Vector2(0, -1)
	burst.spread = 180.0
	burst.gravity = Vector2(0, 120)
	burst.initial_velocity_min = 40.0
	burst.initial_velocity_max = 120.0
	burst.scale_amount_min = 2.0
	burst.scale_amount_max = 4.0
	burst.color = Color(0.12, 0.95, 0.85, 0.95)
	var grad := Gradient.new()
	grad.set_color(0, Color(0.10, 0.10, 0.12, 1.0))
	grad.add_point(0.45, Color(0.12, 0.95, 0.85, 0.9))
	grad.set_color(1, Color(0.12, 0.95, 0.85, 0.0))
	burst.color_ramp = grad
	add_child(burst)
	burst.emitting = true
	get_tree().create_timer(1.2).timeout.connect(func() -> void:
		if is_instance_valid(burst):
			burst.queue_free()
	)


func _keep_dummy_on_floor() -> void:
	if not is_instance_valid(dummy):
		return
	# Hình nhân đứng yên trên sàn
	dummy.velocity.x = 0.0
	if not dummy.is_on_floor():
		dummy.velocity.y += 980.0 * get_physics_process_delta_time()
	else:
		dummy.velocity.y = 0.0
	dummy.move_and_slide()
	dummy.global_position.x = _dummy_base_pos.x


func _update_player_shadow() -> void:
	if not is_instance_valid(player) or not is_instance_valid(player_shadow):
		return
	var floor_y: float = 216.0
	player_shadow.global_position = Vector2(player.global_position.x, floor_y)
	var h: float = maxf(0.0, floor_y - (player.global_position.y))
	var t: float = clampf(h / 80.0, 0.0, 1.0)
	var s: float = lerpf(1.0, 0.35, t)
	player_shadow.scale = Vector2(s, s * 0.55)
	player_shadow.modulate = Color(0.0, 0.0, 0.0, lerpf(0.28, 0.06, t))


func _update_dummy_shadow() -> void:
	if not is_instance_valid(dummy) or not is_instance_valid(dummy_shadow):
		return
	var floor_y: float = 216.0
	dummy_shadow.global_position = Vector2(dummy.global_position.x, floor_y)
	var h: float = maxf(0.0, floor_y - (dummy.global_position.y))
	var t: float = clampf(h / 80.0, 0.0, 1.0)
	var s: float = lerpf(1.0, 0.35, t)
	dummy_shadow.scale = Vector2(s, s * 0.55)
	dummy_shadow.modulate = Color(0.0, 0.0, 0.0, lerpf(0.30, 0.08, t))


func _on_skip_pressed() -> void:
	if _transitioning:
		return
	_finish_tutorial()


func _finish_tutorial() -> void:
	if _transitioning:
		return
	_transitioning = true
	_clear_highlight()
	_show_dash_warn(false)
	_set_dummy_flash_yellow(false)
	# Lưu cờ hoàn thành
	GameState.tutorial_done = true
	GameState.save_game()
	GameState.tutorial_return_pending = true

	# Loé sáng trắng rồi chuyển về Ải 1
	var flash_layer := $FlashLayer
	white_flash.visible = true
	white_flash.color = Color(1.0, 1.0, 1.0, 0.0)
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(white_flash, "color:a", 1.0, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	await tw.finished
	if not is_inside_tree():
		return
	# Giữ flash trắng sống qua lúc đổi scene để không lóe
	if is_instance_valid(flash_layer) and flash_layer.get_parent() != null:
		flash_layer.get_parent().remove_child(flash_layer)
		get_tree().root.add_child(flash_layer)
		GameState.set_meta("tutorial_white_flash", flash_layer)
	get_tree().change_scene_to_file(TEST_ARENA_SCENE)
