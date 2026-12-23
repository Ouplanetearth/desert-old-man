extends CanvasLayer

signal cutscene_finished()

const TEX_KUISAR: Texture2D = preload("res://assets/pixel16/ui/portrait_kuisar.png")
const TEX_OLDMAN: Texture2D = preload("res://assets/pixel16/ui/portrait_oldman.png")
const TEX_PORTAL_8F: Texture2D = preload("res://assets/pixel16/vfx/void_portal_8f.png")
const TEX_OLDMAN_THROWN: Texture2D = preload("res://assets/pixel16/sprites/oldman_thrown_8f.png")
const TEX_FF: Texture2D = preload("res://assets/pixel16/vfx/firefly_2x2.png")
const TEX_GLOW: Texture2D = preload("res://assets/pixel16/vfx/glow_radial.png")

const LINE_INTRO_KUISAR: String = "Mười năm rồi... lão già vẫn vác thanh kiếm gỉ về Hormaruin à? Để ta chôn ngươi cùng đống tàn tích này!"
const LINE_INTRO_OLDMAN: String = "Chuyện mười năm trước, hôm nay dứt điểm."
const LINE_P2_KUISAR: String = "Khá lắm lão già... Xem ngươi chịu nổi ngọn lửa cổ đại này không!"
const LINE_OUTRO_KUISAR: String = "Ngươi sẽ chết dưới bàn tay của quyền năng... Ngươi... bỏ cuộc, hoặc chết!"
const LINE_OUTRO_OLDMAN: String = "Chỉ là phân thân thôi sao... Kuisar, ta nhất định sẽ tìm ra ngươi."
const LINE_VOID_OUTRO_OLDMAN: String = "Chỉ là thuộc hạ của ngươi mà đã mạnh đến mức này sao... Kuisar, dù ngươi ẩn náu ở đâu, ta cũng sẽ không dừng lại."

const PORTRAIT_W: float = 130.0
const LETTERBOX_H: float = 28.0

@onready var root_ctrl: Control = $Root
@onready var top_bar: ColorRect = $Root/TopBar
@onready var bottom_bar: ColorRect = $Root/BottomBar
@onready var flash_bar: ColorRect = $Root/SlashFlash
@onready var skip_btn: Button = $Root/SkipButton
@onready var portrait_wrap: Control = $Root/PortraitWrap
@onready var portrait_tex: TextureRect = $Root/PortraitWrap/PortraitTex
@onready var dialog_box: NinePatchRect = $Root/DialogBox
@onready var speaker_lbl: Label = $Root/DialogBox/SpeakerLabel
@onready var text_lbl: Label = $Root/DialogBox/TextLabel

var _active: bool = false
var _skipped: bool = false
var _advance_pressed: bool = false
var _camera: Camera2D = null
var _player: Node2D = null
var _boss: Node2D = null
var _orig_cam_pos: Vector2 = Vector2(0.0, -34.0)
var _orig_limit_top: int = 0
var _orig_limit_bottom: int = 270
var _orig_limit_left: int = 0
var _orig_limit_right: int = 1088


func _ready() -> void:
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS
	reset_cutscene_state()
	skip_btn.pressed.connect(_on_skip_pressed)


func reset_cutscene_state() -> void:
	_active = false
	_skipped = false
	_advance_pressed = false
	_set_bars_hidden()
	if flash_bar != null:
		flash_bar.visible = false
		flash_bar.color.a = 0.0
	if skip_btn != null:
		skip_btn.visible = false
	if portrait_wrap != null:
		portrait_wrap.visible = false
	if dialog_box != null:
		dialog_box.visible = false
	if root_ctrl != null:
		root_ctrl.visible = true
		root_ctrl.modulate = Color(1, 1, 1, 1)


func _set_bars_hidden() -> void:
	top_bar.offset_top = -34.0
	top_bar.offset_bottom = 0.0
	bottom_bar.offset_top = 4.0
	bottom_bar.offset_bottom = 38.0


func _input(event: InputEvent) -> void:
	if not _active:
		return
	if event is InputEventScreenTouch and event.pressed:
		_advance_pressed = true
	elif event is InputEventMouseButton and event.pressed:
		_advance_pressed = true
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_SPACE, KEY_ENTER, KEY_J, KEY_Z]:
			_advance_pressed = true


func _on_skip_pressed() -> void:
	_skipped = true
	_advance_pressed = true


func _clamped_cam_local(world_focus: Vector2, zoom_val: float) -> Vector2:
	# Account for actual viewport aspect ratio (keep_height widens horizontal view on Android!)
	var vp_size: Vector2 = get_viewport().get_visible_rect().size
	var half_w: float = (vp_size.x * 0.5) / maxf(1.0, zoom_val)
	var half_h: float = (vp_size.y * 0.5) / maxf(1.0, zoom_val)
	var min_x: float = float(_orig_limit_left) + half_w
	var max_x: float = float(_orig_limit_right) - half_w
	var min_y: float = float(_orig_limit_top) + half_h
	var max_y: float = float(_orig_limit_bottom) - half_h
	var cx: float = clampf(world_focus.x, min_x, max_x) if min_x <= max_x else (float(_orig_limit_left) + float(_orig_limit_right)) * 0.5
	var cy: float = clampf(world_focus.y, min_y, max_y) if min_y <= max_y else (float(_orig_limit_top) + float(_orig_limit_bottom)) * 0.5
	if _player != null and is_instance_valid(_player):
		return Vector2(cx, cy) - _player.global_position
	return Vector2.ZERO


func _begin_cutscene(player: Node2D, boss: Node2D) -> void:
	_active = true
	_skipped = false
	_advance_pressed = false
	_player = player
	_boss = boss
	GameState.reset_time_scale()
	GameState.cutscene_active = true
	GameState.hud_visible_changed.emit(false)
	GameState.boss_hp_changed.emit(false, 0, 1, 1)

	if _player != null and is_instance_valid(_player) and _player.has_node("Camera2D"):
		_camera = _player.get_node("Camera2D") as Camera2D
		_orig_cam_pos = Vector2(0.0, -34.0)
		_orig_limit_top = _camera.limit_top
		_orig_limit_bottom = _camera.limit_bottom
		_orig_limit_left = _camera.limit_left
		_orig_limit_right = _camera.limit_right
		_camera.position_smoothing_enabled = false

	# Keep dialog box symmetrically centered & sized cleanly inside real screen width
	var vp_w: float = maxf(480.0, get_viewport().get_visible_rect().size.x)
	var box_w: float = minf(440.0, vp_w - 36.0)
	dialog_box.offset_left = -box_w * 0.5
	dialog_box.offset_right = box_w * 0.5

	skip_btn.visible = true
	var tw_in := create_tween().set_parallel(true)
	tw_in.set_ignore_time_scale(true)
	tw_in.tween_property(top_bar, "offset_top", 0.0, 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw_in.tween_property(top_bar, "offset_bottom", LETTERBOX_H, 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw_in.tween_property(bottom_bar, "offset_top", -LETTERBOX_H, 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw_in.tween_property(bottom_bar, "offset_bottom", 4.0, 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await tw_in.finished


func _end_cutscene() -> void:
	portrait_wrap.visible = false
	dialog_box.visible = false
	skip_btn.visible = false

	var tw_out := create_tween().set_parallel(true)
	tw_out.set_ignore_time_scale(true)
	tw_out.tween_property(top_bar, "offset_top", -34.0, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw_out.tween_property(top_bar, "offset_bottom", 0.0, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw_out.tween_property(bottom_bar, "offset_top", 4.0, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw_out.tween_property(bottom_bar, "offset_bottom", 38.0, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	if _camera != null and is_instance_valid(_camera):
		tw_out.tween_property(_camera, "zoom", Vector2(1.0, 1.0), 0.42).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw_out.tween_property(_camera, "position", _orig_cam_pos, 0.42).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await tw_out.finished

	if _camera != null and is_instance_valid(_camera):
		_camera.limit_top = _orig_limit_top
		_camera.limit_bottom = _orig_limit_bottom
		_camera.limit_left = _orig_limit_left
		_camera.limit_right = _orig_limit_right
		_camera.zoom = Vector2(1.0, 1.0)
		_camera.position = _orig_cam_pos
		_camera.position_smoothing_enabled = true
		_camera.reset_smoothing()

	GameState.reset_time_scale()
	_active = false
	GameState.cutscene_active = false
	GameState.hud_visible_changed.emit(true)


func _zoom_to(world_focus: Vector2, zoom_val: float, dur: float) -> void:
	if _camera == null or not is_instance_valid(_camera):
		return
	var target_pos: Vector2 = _clamped_cam_local(world_focus, zoom_val)
	var tw := create_tween().set_parallel(true)
	tw.set_ignore_time_scale(true)
	tw.tween_property(_camera, "zoom", Vector2(zoom_val, zoom_val), dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_camera, "position", target_pos, dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await tw.finished


func play_intro(player: Node2D, boss: Node2D) -> void:
	if _active:
		return
	GameState.boss_intro_started.emit()
	await _begin_cutscene(player, boss)

	if not _skipped:
		if _boss != null and is_instance_valid(_boss) and _boss.has_method("start_cutscene_pose"):
			_boss.start_cutscene_pose()
		if _boss != null and is_instance_valid(_boss):
			await _zoom_to(_boss.global_position + Vector2(0.0, -48.0), 1.85, 0.72)
		GameState.shake_camera(2.8, 0.35)
		await _wait_skippable(0.5)

	if not _skipped:
		await _flash_slash(Color(1.0, 0.18, 0.18, 0.72))
		_show_cutin(TEX_KUISAR, true, "ẢNH THÂN KUISAR", Color(1.0, 0.42, 0.32))
		await _type_and_wait(LINE_INTRO_KUISAR)
		await _hide_cutin(true)

	if not _skipped:
		if _player != null and is_instance_valid(_player):
			await _zoom_to(_player.global_position + Vector2(0.0, -24.0), 1.85, 0.72)
			GameState.spawn_dust(_player.get_parent(), _player.global_position, false)
		await _flash_slash(Color(0.32, 0.92, 1.0, 0.45))
		await _wait_skippable(0.35)

	if not _skipped:
		_show_cutin(TEX_OLDMAN, false, "ÔNG GIÀ", Color(0.55, 0.94, 1.0))
		await _type_and_wait(LINE_INTRO_OLDMAN)
		await _hide_cutin(false)

	await _end_cutscene()
	GameState.boss_intro_ended.emit()
	if _boss != null and is_instance_valid(_boss) and _boss.has_method("activate_combat"):
		_boss.activate_combat()
	cutscene_finished.emit()


func play_phase2(player: Node2D, boss: Node2D) -> void:
	if _active:
		return
	await _begin_cutscene(player, boss)

	if _boss != null and is_instance_valid(_boss) and _boss.has_method("enter_phase2_cutscene_pose"):
		_boss.enter_phase2_cutscene_pose()

	# Bùng năng lượng hất tung ông lão ra xa an toàn (0 sát thương!)
	if _player != null and is_instance_valid(_player) and _boss != null and is_instance_valid(_boss):
		var kb_dir: float = -1.0 if _player.global_position.x <= _boss.global_position.x else 1.0
		if _player.has_method("apply_cinematic_knockback"):
			_player.apply_cinematic_knockback(Vector2(kb_dir * 215.0, -145.0), 0.46)
		GameState.spawn_floor_range_ring(_boss.get_parent(), _boss.global_position + Vector2(0.0, -2.0), 62.0, 13.0, Color(1.0, 0.42, 0.24, 0.94), 0.42)
		GameState.spawn_dust(_boss.get_parent(), _boss.global_position, kb_dir < 0.0)
		GameState.screen_flash_triggered.emit(Color(1.0, 0.42, 0.22, 0.16), 0.08)
		GameState.shake_camera(3.6, 0.30)

	if not _skipped:
		if _boss != null and is_instance_valid(_boss):
			await _zoom_to(_boss.global_position + Vector2(0.0, -52.0), 1.85, 0.65)
		await _flash_slash(Color(1.0, 0.22, 0.16, 0.65))
		GameState.shake_camera(3.6, 0.45)
		_show_cutin(TEX_KUISAR, true, "ẢNH THÂN KUISAR", Color(1.0, 0.34, 0.32))
		await _type_and_wait(LINE_P2_KUISAR)
		await _hide_cutin(true)

	await _end_cutscene()
	if _boss != null and is_instance_valid(_boss) and _boss.has_method("finish_phase2_cutscene"):
		_boss.finish_phase2_cutscene()
	cutscene_finished.emit()


func play_outro(player: Node2D, boss: Node2D) -> void:
	if _active:
		return
	await _begin_cutscene(player, boss)

	if _boss != null and is_instance_valid(_boss) and _boss.has_method("play_evaporate_effect"):
		_boss.play_evaporate_effect()

	if not _skipped:
		if _boss != null and is_instance_valid(_boss):
			await _zoom_to(_boss.global_position + Vector2(0.0, -54.0), 1.85, 0.68)
		GameState.shake_camera(3.8, 0.45)
		_show_cutin(TEX_KUISAR, true, "ẢNH THÂN KUISAR", Color(1.0, 0.44, 0.36))
		await _type_and_wait(LINE_OUTRO_KUISAR)
		await _hide_cutin(true)

	if not _skipped:
		if _player != null and is_instance_valid(_player):
			await _zoom_to(_player.global_position + Vector2(0.0, -24.0), 1.85, 0.72)
		await _wait_skippable(0.32)
		_show_cutin(TEX_OLDMAN, false, "ÔNG GIÀ", Color(0.55, 0.94, 1.0))
		await _type_and_wait(LINE_OUTRO_OLDMAN)
		await _hide_cutin(false)

	await _end_cutscene()
	if _boss != null and is_instance_valid(_boss) and _boss.has_method("finish_outro_cleanup"):
		_boss.finish_outro_cleanup()
	cutscene_finished.emit()


func play_void_portal_abduction(player: Node2D, _chest_pos: Vector2) -> void:
	if _active:
		return
	_active = true
	_skipped = false
	_advance_pressed = false
	_player = player
	GameState.reset_time_scale()
	GameState.cutscene_active = true
	GameState.hud_visible_changed.emit(false)
	GameState.boss_hp_changed.emit(false, 0, 1, 1)

	if _player == null or not is_instance_valid(_player):
		_active = false
		GameState.cutscene_active = false
		SceneTransition.change_scene("res://scenes/levels/VoidBossArena.tscn", "Chương II — Vực Hư Vô")
		return

	var world: Node = _player.get_parent()
	if _player.has_node("Camera2D"):
		_camera = _player.get_node("Camera2D") as Camera2D
		_orig_cam_pos = _camera.position
		_orig_limit_top = _camera.limit_top
		_orig_limit_bottom = _camera.limit_bottom
		_orig_limit_left = _camera.limit_left
		_orig_limit_right = _camera.limit_right
		_camera.position_smoothing_enabled = false

	# Keep dialog/letterbox centered Full Rect & pull bars in (no skip button on transition abduction!)
	skip_btn.visible = false
	var tw_bars := create_tween().set_parallel(true)
	tw_bars.set_ignore_time_scale(true)
	tw_bars.tween_property(top_bar, "offset_top", 0.0, 0.30).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw_bars.tween_property(top_bar, "offset_bottom", LETTERBOX_H, 0.30).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw_bars.tween_property(bottom_bar, "offset_top", -LETTERBOX_H, 0.30).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw_bars.tween_property(bottom_bar, "offset_bottom", 4.0, 0.30).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	# Ground tremor 0.3s while zooming smoothly behind old man's back (~1.9x, limit_bottom locked!)
	GameState.shake_camera(2.6, 0.30)
	var face: float = 1.0
	if _player.get("facing") != null:
		face = float(_player.get("facing"))
		if face == 0.0:
			face = 1.0
	var portal_pos: Vector2 = _player.global_position + Vector2(-face * 50.0, -30.0)
	portal_pos.x = clampf(portal_pos.x, float(_orig_limit_left) + 46.0, float(_orig_limit_right) - 46.0)
	var focus_pt: Vector2 = (_player.global_position + portal_pos) * 0.5 + Vector2(0.0, -10.0)
	await _zoom_to(focus_pt, 1.9, 0.55)
	if not is_inside_tree():
		return

	# Helper AtlasTexture builder for 8-frame portal (128x112)
	var add_mat := CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD

	var portal_spr := Sprite2D.new()
	var portal_atlas := AtlasTexture.new()
	portal_atlas.atlas = TEX_PORTAL_8F
	portal_atlas.region = Rect2(0, 0, 128, 112)
	portal_spr.texture = portal_atlas
	portal_spr.global_position = portal_pos
	portal_spr.flip_h = face > 0.0 # Portal art reaches LEFT; flip when portal sits LEFT behind hero facing RIGHT!
	portal_spr.material = add_mat
	portal_spr.scale = Vector2(0.76, 0.76)
	portal_spr.z_index = 23
	world.add_child(portal_spr)

	var portal_glow := Sprite2D.new()
	portal_glow.texture = TEX_GLOW
	portal_glow.material = add_mat
	portal_glow.global_position = portal_pos
	portal_glow.scale = Vector2(1.4, 1.4)
	portal_glow.modulate = Color(1.0, 0.14, 0.18, 0.45)
	portal_glow.z_index = 22
	world.add_child(portal_glow)

	var embers := CPUParticles2D.new()
	embers.global_position = portal_pos
	embers.texture = TEX_FF
	embers.amount = 22
	embers.lifetime = 0.75
	embers.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	embers.emission_sphere_radius = 18.0
	embers.direction = Vector2(0.0, -1.0)
	embers.spread = 180.0
	embers.gravity = Vector2(0.0, -24.0)
	embers.initial_velocity_min = 18.0
	embers.initial_velocity_max = 56.0
	embers.scale_amount_min = 0.8
	embers.scale_amount_max = 1.6
	embers.color = Color(1.0, 0.24, 0.18, 0.95)
	embers.z_index = 25
	world.add_child(embers)

	# 1. Portal tears open (frames 0 -> 1 -> 2 over 0.85s)
	for fi in [0, 1, 2]:
		portal_atlas.region = Rect2(fi * 128, 0, 128, 112)
		GameState.shake_camera(1.6 + fi * 0.8, 0.25)
		await get_tree().create_timer(0.28, true, false, true).timeout
		if not is_inside_tree():
			return

	# 2. Switch to normal alpha for solid demonic hand reaching out (frames 3 -> 4 over 0.45s)
	portal_spr.material = null
	portal_spr.z_index = 26
	portal_atlas.region = Rect2(3 * 128, 0, 128, 112)
	var hand_start: Vector2 = portal_pos + Vector2(face * 4.0, 2.0)
	var hand_grab_pos: Vector2 = portal_pos + Vector2(face * 18.0, 4.0)
	var tw_h := create_tween()
	tw_h.set_ignore_time_scale(true)
	tw_h.tween_property(portal_spr, "global_position", hand_grab_pos, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await tw_h.finished
	portal_atlas.region = Rect2(4 * 128, 0, 128, 112)
	await get_tree().create_timer(0.23, true, false, true).timeout
	if not is_inside_tree():
		return

	# 3. Hand grabs old man! Swap hero sprite to oldman_thrown_8f frame 0 + clenched fist frame 5!
	var orig_anim := _player.get_node_or_null("AnimatedSprite2D") as CanvasItem
	if orig_anim != null:
		orig_anim.visible = false
	var hero_cine := Sprite2D.new()
	var hero_atlas := AtlasTexture.new()
	hero_atlas.atlas = TEX_OLDMAN_THROWN
	hero_atlas.region = Rect2(0, 0, 56, 40)
	hero_cine.texture = hero_atlas
	hero_cine.flip_h = face < 0.0
	hero_cine.global_position = _player.global_position + Vector2(0.0, -18.0)
	hero_cine.z_index = 27
	world.add_child(hero_cine)

	portal_atlas.region = Rect2(5 * 128, 0, 128, 112)
	GameState.shake_camera(5.2, 0.30)
	await get_tree().create_timer(0.25, true, false, true).timeout
	if not is_inside_tree():
		return

	# 4. Yank old man swiftly back into the void portal (frame 6)!
	portal_atlas.region = Rect2(6 * 128, 0, 128, 112)
	var tw_yank := create_tween().set_parallel(true)
	tw_yank.set_ignore_time_scale(true)
	tw_yank.tween_property(portal_spr, "global_position", hand_start, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw_yank.tween_property(hero_cine, "global_position", portal_pos + Vector2(0.0, 2.0), 0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw_yank.tween_property(hero_cine, "scale", Vector2(0.18, 0.18), 0.24)
	tw_yank.tween_property(hero_cine, "modulate:a", 0.0, 0.24)
	await tw_yank.finished
	if not is_inside_tree():
		return

	# 5. Crisp FULL-RECT red-white flash burst (frame 7 + ColorRect 0.16s)!
	portal_spr.material = add_mat
	portal_atlas.region = Rect2(7 * 128, 0, 128, 112)
	portal_spr.scale = Vector2(1.45, 1.45)
	var full_flash := ColorRect.new()
	full_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	full_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	full_flash.color = Color(1.0, 0.90, 0.88, 0.0)
	root_ctrl.add_child(full_flash)
	var tw_fl := create_tween()
	tw_fl.set_ignore_time_scale(true)
	tw_fl.tween_property(full_flash, "color", Color(1.0, 0.94, 0.92, 1.0), 0.05)
	tw_fl.tween_property(full_flash, "color", Color(0.95, 0.18, 0.22, 1.0), 0.11)
	await tw_fl.finished

	# Cleanup & chuyển cảnh mượt qua SceneTransition
	if is_instance_valid(embers):
		embers.queue_free()
	if is_instance_valid(portal_spr):
		portal_spr.queue_free()
	if is_instance_valid(portal_glow):
		portal_glow.queue_free()
	if is_instance_valid(hero_cine):
		hero_cine.queue_free()
	if is_instance_valid(full_flash):
		full_flash.queue_free()
	portrait_wrap.visible = false
	dialog_box.visible = false
	skip_btn.visible = false
	flash_bar.visible = false
	_set_bars_hidden()
	top_bar.visible = false
	bottom_bar.visible = false
	root_ctrl.visible = false
	if _camera != null and is_instance_valid(_camera):
		_camera.limit_top = _orig_limit_top
		_camera.limit_bottom = _orig_limit_bottom
		_camera.limit_left = _orig_limit_left
		_camera.limit_right = _orig_limit_right
		_camera.zoom = Vector2.ONE
		_camera.position = _orig_cam_pos
	_active = false
	GameState.cutscene_active = false
	GameState.reset_time_scale()
	SceneTransition.change_scene("res://scenes/levels/VoidBossArena.tscn", "Chương II — Vực Hư Vô")


func show_void_victory_monologue(player: Node2D, cam: Camera2D) -> void:
	_active = true
	_skipped = false
	_advance_pressed = false
	_player = player
	_camera = cam
	_orig_cam_pos = Vector2(0.0, -34.0)
	if cam != null:
		_orig_limit_top = cam.limit_top
		_orig_limit_bottom = cam.limit_bottom
		_orig_limit_left = cam.limit_left
		_orig_limit_right = cam.limit_right

	var vp_w: float = maxf(480.0, get_viewport().get_visible_rect().size.x)
	var box_w: float = minf(440.0, vp_w - 36.0)
	dialog_box.offset_left = -box_w * 0.5
	dialog_box.offset_right = box_w * 0.5
	skip_btn.visible = true

	_show_cutin(TEX_OLDMAN, false, "ÔNG LÃO", Color(0.55, 0.94, 1.0))
	await _type_and_wait(LINE_VOID_OUTRO_OLDMAN)
	await _hide_cutin(false)
	skip_btn.visible = false
	await retract_letterbox_and_restore(cam)
	_active = false
	cutscene_finished.emit()


func pull_letterbox_instant() -> void:
	top_bar.offset_top = 0.0
	top_bar.offset_bottom = LETTERBOX_H
	bottom_bar.offset_top = -LETTERBOX_H
	bottom_bar.offset_bottom = 4.0


func pull_letterbox(dur: float = 0.30) -> void:
	var tw := create_tween().set_parallel(true)
	tw.set_ignore_time_scale(true)
	tw.tween_property(top_bar, "offset_top", 0.0, dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(top_bar, "offset_bottom", LETTERBOX_H, dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(bottom_bar, "offset_top", -LETTERBOX_H, dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(bottom_bar, "offset_bottom", 4.0, dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await tw.finished


func retract_letterbox_and_restore(cam: Camera2D = null) -> void:
	portrait_wrap.visible = false
	dialog_box.visible = false
	skip_btn.visible = false
	var tw_out := create_tween().set_parallel(true)
	tw_out.set_ignore_time_scale(true)
	tw_out.tween_property(top_bar, "offset_top", -34.0, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw_out.tween_property(top_bar, "offset_bottom", 0.0, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw_out.tween_property(bottom_bar, "offset_top", 4.0, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw_out.tween_property(bottom_bar, "offset_bottom", 38.0, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	if cam != null and is_instance_valid(cam):
		tw_out.tween_property(cam, "zoom", Vector2(1.0, 1.0), 0.42).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw_out.tween_property(cam, "position", Vector2(0.0, -34.0), 0.42).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await tw_out.finished


func _flash_slash(col: Color) -> void:
	flash_bar.color = col
	flash_bar.visible = true
	var tw := create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_property(flash_bar, "color:a", 0.0, 0.16)
	await tw.finished
	flash_bar.visible = false


func _portrait_targets(from_right: bool) -> Vector2:
	# Always align portrait symmetrically above the centered dialog box edges!
	var half_box: float = (dialog_box.offset_right - dialog_box.offset_left) * 0.5
	var vp_half: float = maxf(240.0, get_viewport().get_visible_rect().size.x * 0.5)
	if from_right:
		var target_l: float = half_box - PORTRAIT_W - 6.0
		var off_l: float = vp_half + 24.0
		return Vector2(off_l, target_l)
	else:
		var target_l: float = -half_box + 6.0
		var off_l: float = -vp_half - PORTRAIT_W - 24.0
		return Vector2(off_l, target_l)


func _show_cutin(tex: Texture2D, from_right: bool, speaker: String, sp_col: Color) -> void:
	portrait_tex.texture = tex
	portrait_wrap.visible = true
	var xs: Vector2 = _portrait_targets(from_right)
	portrait_wrap.offset_left = xs.x
	portrait_wrap.offset_right = xs.x + PORTRAIT_W
	var tw := create_tween().set_parallel(true)
	tw.set_ignore_time_scale(true)
	tw.tween_property(portrait_wrap, "offset_left", xs.y, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(portrait_wrap, "offset_right", xs.y + PORTRAIT_W, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	dialog_box.visible = true
	speaker_lbl.text = speaker
	speaker_lbl.modulate = sp_col
	text_lbl.text = ""
	dialog_box.modulate.a = 0.0
	var twd := create_tween()
	twd.set_ignore_time_scale(true)
	twd.tween_property(dialog_box, "modulate:a", 1.0, 0.2)


func _hide_cutin(to_right: bool) -> void:
	var xs: Vector2 = _portrait_targets(to_right)
	var tw := create_tween().set_parallel(true)
	tw.set_ignore_time_scale(true)
	tw.tween_property(portrait_wrap, "offset_left", xs.x, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_property(portrait_wrap, "offset_right", xs.x + PORTRAIT_W, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_property(dialog_box, "modulate:a", 0.0, 0.2)
	await tw.finished
	portrait_wrap.visible = false
	dialog_box.visible = false


func _type_and_wait(line: String) -> void:
	_advance_pressed = false
	for i in range(1, line.length() + 1):
		if _skipped:
			break
		if _advance_pressed:
			text_lbl.text = line
			_advance_pressed = false
			break
		text_lbl.text = line.substr(0, i)
		await get_tree().create_timer(0.025, true, false, true).timeout
	var waited: float = 0.0
	while waited < 3.0 and not _skipped and not _advance_pressed:
		await get_tree().create_timer(0.05, true, false, true).timeout
		waited += 0.05
	_advance_pressed = false


func _wait_skippable(dur: float) -> void:
	var waited: float = 0.0
	while waited < dur and not _skipped:
		await get_tree().create_timer(0.05, true, false, true).timeout
		waited += 0.05
