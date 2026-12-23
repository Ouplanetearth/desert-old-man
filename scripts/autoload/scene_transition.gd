extends CanvasLayer

signal transition_opened()

var _busy: bool = false
var _overlay: ColorRect
var _mat: ShaderMaterial
var _subtitle_label: Label
var _sub_bar: ColorRect
var _center: Control

const COLOR_DARK := Color(0.02, 0.015, 0.03, 1.0)


func _ready() -> void:
	layer = 128
	process_mode = Node.PROCESS_MODE_ALWAYS

	_overlay = ColorRect.new()
	_overlay.name = "Overlay"
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.color = COLOR_DARK
	_overlay.visible = false
	add_child(_overlay)

	var shader := Shader.new()
	shader.code = """
shader_type canvas_item;
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float softness : hint_range(0.01, 0.6) = 0.18;
void fragment() {
	vec2 res = vec2(480.0, 270.0);
	vec2 puv = (floor(UV * res / 4.0) * 4.0 + 2.0) / res;
	vec2 d = (puv - vec2(0.5)) * vec2(res.x / res.y, 1.0);
	float dist = length(d);
	float max_r = 1.25;
	float r = progress * (max_r + softness);
	float edge = smoothstep(r - softness, r, dist);
	// vignette đen sâu + viền mềm
	COLOR = vec4(0.02, 0.015, 0.03, edge);
}
"""
	_mat = ShaderMaterial.new()
	_mat.shader = shader
	_mat.set_shader_parameter("progress", 0.0)
	_mat.set_shader_parameter("softness", 0.18)
	_overlay.material = _mat

	_center = Control.new()
	_center.name = "Center"
	_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_center.visible = false
	add_child(_center)

	_subtitle_label = Label.new()
	_subtitle_label.name = "Subtitle"
	_subtitle_label.anchor_left = 0.0
	_subtitle_label.anchor_right = 1.0
	_subtitle_label.anchor_top = 0.5
	_subtitle_label.anchor_bottom = 0.5
	_subtitle_label.offset_left = 0.0
	_subtitle_label.offset_right = 0.0
	_subtitle_label.offset_top = -14.0
	_subtitle_label.offset_bottom = 8.0
	_subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_subtitle_label.add_theme_font_size_override("font_size", 8)
	_subtitle_label.add_theme_color_override("font_color", Color(0.96, 0.82, 0.45, 1.0))
	_subtitle_label.add_theme_color_override("font_outline_color", Color(0.04, 0.02, 0.03, 1.0))
	_subtitle_label.add_theme_constant_override("outline_size", 2)
	_subtitle_label.modulate.a = 0.0
	_subtitle_label.text = ""
	_center.add_child(_subtitle_label)

	_sub_bar = ColorRect.new()
	_sub_bar.name = "AccentBar"
	_sub_bar.anchor_left = 0.5
	_sub_bar.anchor_right = 0.5
	_sub_bar.anchor_top = 0.5
	_sub_bar.anchor_bottom = 0.5
	_sub_bar.offset_left = -34.0
	_sub_bar.offset_right = 34.0
	_sub_bar.offset_top = 10.0
	_sub_bar.offset_bottom = 11.0
	_sub_bar.color = Color(0.95, 0.72, 0.32, 0.0)
	_sub_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_center.add_child(_sub_bar)

	# Bắt đầu đen để che frame đầu (tránh lóe xám), rồi mở sáng
	_overlay.visible = true
	_mat.set_shader_parameter("progress", 0.0)
	_set_blocking(true)
	_busy = true
	await get_tree().process_frame
	await get_tree().process_frame
	await _open_screen(0.35)
	_set_blocking(false)
	_busy = false
	transition_opened.emit()


var _watchdog_until_msec: int = 0

func _arm_watchdog(sec: float = 6.0) -> void:
	_watchdog_until_msec = Time.get_ticks_msec() + int(sec * 1000.0)

func _disarm_watchdog() -> void:
	_watchdog_until_msec = 0

func _process(_delta: float) -> void:
	if _busy and _watchdog_until_msec > 0 and Time.get_ticks_msec() > _watchdog_until_msec:
		push_warning("[SceneTransition] Watchdog mở cưỡng bức màn bị kẹt")
		get_tree().paused = false
		GameState.cutscene_active = false
		force_reset_overlay()
		_disarm_watchdog()

func is_transitioning() -> bool:
	return _busy


func change_scene_fast(target_path: String, fade_sec: float = 0.25) -> void:
	if _busy:
		return
	_busy = true
	_arm_watchdog(6.0)
	_set_blocking(true)
	_overlay.visible = true
	_center.visible = false
	_subtitle_label.text = ""
	var dur: float = clampf(fade_sec, 0.12, 0.45)
	await _close_screen(dur)
	Engine.time_scale = 1.0
	get_tree().paused = false
	GameState.cutscene_active = false
	await _load_and_switch(target_path)
	await get_tree().process_frame
	# Luôn mở màn (không bao giờ kẹt đen)
	await _open_screen(dur)
	_set_blocking(false)
	_busy = false
	_disarm_watchdog()
	transition_opened.emit()


func force_reset_overlay() -> void:
	# Failsafe: gỡ kẹt màn đen nếu transition bị lỗi giữa chừng
	_busy = false
	_set_blocking(false)
	if _subtitle_label != null:
		_subtitle_label.text = ""
		_subtitle_label.modulate.a = 0.0
	if _sub_bar != null:
		_sub_bar.color.a = 0.0
	if _center != null:
		_center.visible = false
	if _overlay != null:
		_overlay.visible = false
	if _mat != null:
		_mat.set_shader_parameter("progress", 1.0)


func change_scene(target_path: String, subtitle: String = "") -> void:
	if _busy:
		# Nếu đang bận quá lâu có thể gọi force_reset_overlay() từ ngoài; tránh chồng transition.
		return
	if subtitle == "":
		await change_scene_fast(target_path, 0.25)
		return
	_busy = true
	_arm_watchdog(8.0)
	_set_blocking(true)
	_overlay.visible = true
	_center.visible = true
	_subtitle_label.text = subtitle
	_subtitle_label.modulate.a = 0.0
	_sub_bar.color.a = 0.0
	_sub_bar.offset_left = -6.0
	_sub_bar.offset_right = 6.0

	# 1) Đóng màn tối chậm rãi
	await _close_screen(0.65)

	# 2) Hiện tiêu đề (mờ vào 0.35s -> giữ 1.1s -> mờ ra 0.35s) trong lúc load scene
	var tw_in := create_tween()
	tw_in.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw_in.tween_property(_subtitle_label, "modulate:a", 1.0, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw_in.parallel().tween_property(_sub_bar, "color:a", 0.85, 0.35)
	tw_in.parallel().tween_property(_sub_bar, "offset_left", -44.0, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw_in.parallel().tween_property(_sub_bar, "offset_right", 44.0, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await tw_in.finished

	# Bắt đầu load trong lúc đang giữ tiêu đề
	Engine.time_scale = 1.0
	get_tree().paused = false
	GameState.cutscene_active = false
	await _load_and_switch(target_path)
	if target_path == GameState.GAMEPLAY_SCENE:
		GameState.begin_enemy_grace(2.85)

	# Giữ sáng rõ để người chơi đọc
	await get_tree().create_timer(1.1, true, false, true).timeout

	var tw_out := create_tween()
	tw_out.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw_out.tween_property(_subtitle_label, "modulate:a", 0.0, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw_out.parallel().tween_property(_sub_bar, "color:a", 0.0, 0.35)
	await tw_out.finished

	# 3) Đợi 2 frame cho scene mới dựng xong hoàn toàn
	await get_tree().process_frame
	await get_tree().process_frame

	# Giữ AI quái trong lúc mở sáng + 0.55s sau khi mở sáng xong
	if target_path == GameState.GAMEPLAY_SCENE and not GameState.enemy_grace_active:
		GameState.begin_enemy_grace(0.80 + 0.55)

	# Mở vòng sáng thật êm
	await _open_screen(0.80)

	_subtitle_label.text = ""
	_center.visible = false
	_set_blocking(false)
	_busy = false
	_disarm_watchdog()
	transition_opened.emit()


func _load_and_switch(target_path: String) -> void:
	var target: String = target_path
	if target == "" or not ResourceLoader.exists(target):
		push_warning("[SceneTransition] Không tìm thấy scene: " + target + " -> fallback SHOP")
		target = GameState.SHOP_SCENE
	if target == "" or not ResourceLoader.exists(target):
		push_warning("[SceneTransition] Fallback SHOP cũng không tồn tại: " + target)
		return
	var err := ResourceLoader.load_threaded_request(target)
	if err != OK:
		var err2 := get_tree().change_scene_to_file(target)
		if err2 != OK and ResourceLoader.exists(GameState.SHOP_SCENE):
			get_tree().change_scene_to_file(GameState.SHOP_SCENE)
		return
	# Chờ load xong (tối đa vài trăm frame; thường là tức thì)
	while true:
		var st := ResourceLoader.load_threaded_get_status(target)
		if st == ResourceLoader.THREAD_LOAD_LOADED:
			break
		if st == ResourceLoader.THREAD_LOAD_FAILED or st == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			push_warning("[SceneTransition] Load thất bại: " + target + " -> fallback SHOP")
			if target != GameState.SHOP_SCENE and ResourceLoader.exists(GameState.SHOP_SCENE):
				get_tree().change_scene_to_file(GameState.SHOP_SCENE)
			return
		await get_tree().process_frame
	var packed := ResourceLoader.load_threaded_get(target) as PackedScene
	if packed != null:
		var err3 := get_tree().change_scene_to_packed(packed)
		if err3 != OK:
			push_warning("[SceneTransition] change_scene_to_packed lỗi: %s" % str(err3))
			if target != GameState.SHOP_SCENE and ResourceLoader.exists(GameState.SHOP_SCENE):
				get_tree().change_scene_to_file(GameState.SHOP_SCENE)
	else:
		var err4 := get_tree().change_scene_to_file(target)
		if err4 != OK and target != GameState.SHOP_SCENE and ResourceLoader.exists(GameState.SHOP_SCENE):
			get_tree().change_scene_to_file(GameState.SHOP_SCENE)


func _close_screen(duration: float) -> void:
	_overlay.visible = true
	_mat.set_shader_parameter("progress", 1.0)
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_method(_set_progress, 1.0, 0.0, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	await tw.finished


func _open_screen(duration: float) -> void:
	_overlay.visible = true
	_mat.set_shader_parameter("progress", 0.0)
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_method(_set_progress, 0.0, 1.0, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	await tw.finished
	# Để overlay hơi "sẵn sàng" nhưng không bắt chuột; giữ visible=false khi mở hẳn
	_overlay.visible = false


func _set_progress(v: float) -> void:
	if _mat != null:
		_mat.set_shader_parameter("progress", clampf(v, 0.0, 1.0))


func _set_blocking(blocking: bool) -> void:
	if _overlay == null:
		return
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP if blocking else Control.MOUSE_FILTER_IGNORE


# API tương thích ngược với script cũ (nếu còn node cũ gọi)
func iris_open(duration: float = 0.45) -> void:
	_overlay.visible = true
	_set_blocking(false)
	await _open_screen(duration)


func iris_close(duration: float = 0.42) -> void:
	_set_blocking(true)
	await _close_screen(duration)
	_set_blocking(false)
