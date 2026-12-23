extends CanvasLayer
class_name CinematicDirector

# Bộ điện ảnh sự kiện dùng chung (Chương 3+).
# Dùng: var cine = CinematicDirector.new(); add_child(cine); cine.play_event(steps)
# Mỗi step: {type:"dialogue"/"pan"/"shake"/"hitstop"/"wait"/"focus",
#   speaker, text, target(Vector2/Node2D), zoom, duration, hold}

signal event_finished
signal step_started(index: int)

const BAR_H := 22.0
const FONT_PATH := "res://assets/fonts/VT323-Regular.ttf"

var _queue: Array[Dictionary] = []
var _playing := false
var _skip_requested := false
var _tween: Tween = null

var _bar_top: ColorRect
var _bar_bot: ColorRect
var _panel: PanelContainer
var _speaker: Label
var _body: Label
var _skip_btn: Button
var _overlay: Control
var _cam: Camera2D = null
var _saved_zoom := Vector2.ONE
var _saved_pos := Vector2.ZERO
var _saved_limit_left := 0
var _saved_limit_right := 0
var _saved_limit_top := 0
var _saved_limit_bottom := 0
var _saved_smoothing := true

func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	_hide_immediate()

func _build_ui() -> void:
	_overlay = Control.new()
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_overlay)

	_bar_top = ColorRect.new()
	_bar_top.color = Color(0,0,0,1)
	_bar_top.anchor_left = 0; _bar_top.anchor_right = 1
	_bar_top.anchor_top = 0; _bar_top.anchor_bottom = 0
	_bar_top.offset_left = 0; _bar_top.offset_right = 0
	_bar_top.offset_top = -BAR_H; _bar_top.offset_bottom = 0
	_bar_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(_bar_top)

	_bar_bot = ColorRect.new()
	_bar_bot.color = Color(0,0,0,1)
	_bar_bot.anchor_left = 0; _bar_bot.anchor_right = 1
	_bar_bot.anchor_top = 1; _bar_bot.anchor_bottom = 1
	_bar_bot.offset_left = 0; _bar_bot.offset_right = 0
	_bar_bot.offset_top = 0; _bar_bot.offset_bottom = BAR_H
	_bar_bot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(_bar_bot)

	_panel = PanelContainer.new()
	_panel.anchor_left = 0.08; _panel.anchor_right = 0.92
	_panel.anchor_top = 1.0; _panel.anchor_bottom = 1.0
	_panel.offset_top = -86; _panel.offset_bottom = -28
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.04, 0.06, 0.92)
	sb.border_color = Color(0.72, 0.55, 0.28, 1.0)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(2)
	sb.set_content_margin_all(8)
	_panel.add_theme_stylebox_override("panel", sb)
	_overlay.add_child(_panel)

	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(vb)

	_speaker = Label.new()
	_speaker.text = ""
	_speaker.modulate = Color(0.95, 0.78, 0.42, 1.0)
	_speaker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_apply_font(_speaker, 12)
	vb.add_child(_speaker)

	_body = Label.new()
	_body.text = ""
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_apply_font(_body, 11)
	vb.add_child(_body)

	_skip_btn = Button.new()
	_skip_btn.text = "BỎ QUA"
	_skip_btn.process_mode = Node.PROCESS_MODE_ALWAYS
	_skip_btn.focus_mode = Control.FOCUS_NONE
	_skip_btn.anchor_left = 1.0; _skip_btn.anchor_right = 1.0
	_skip_btn.anchor_top = 0.0; _skip_btn.anchor_bottom = 0.0
	_skip_btn.offset_left = -84; _skip_btn.offset_right = -10
	_skip_btn.offset_top = 8; _skip_btn.offset_bottom = 30
	var bsn := StyleBoxFlat.new()
	bsn.bg_color = Color(0.12,0.1,0.08,0.9)
	bsn.border_color = Color(0.72,0.55,0.28,1.0)
	bsn.set_border_width_all(1)
	_skip_btn.add_theme_stylebox_override("normal", bsn)
	_skip_btn.add_theme_stylebox_override("hover", bsn)
	_skip_btn.add_theme_stylebox_override("pressed", bsn)
	_apply_font(_skip_btn, 10)
	_skip_btn.pressed.connect(_on_skip)
	_overlay.add_child(_skip_btn)

func _apply_font(node: Control, size: int) -> void:
	if ResourceLoader.exists(FONT_PATH):
		var f := load(FONT_PATH) as Font
		if f:
			node.add_theme_font_override("font", f)
	node.add_theme_font_size_override("font_size", size)

func is_playing() -> bool:
	return _playing

func play_event(steps: Array) -> void:
	if _playing:
		# hàng đợi tuần tự: nối vào cuối
		for s in steps:
			if s is Dictionary:
				_queue.append(s)
		return
	_queue.clear()
	for s in steps:
		if s is Dictionary:
			_queue.append(s)
	if _queue.is_empty():
		return
	_skip_requested = false
	_playing = true
	_lock_player(true)
	_show_bars()
	await _run_queue()
	_finish()

func _get_cam() -> Camera2D:
	if _cam != null and is_instance_valid(_cam):
		return _cam
	var vp := get_viewport()
	if vp == null: return null
	_cam = vp.get_camera_2d()
	return _cam

func _lock_player(lock: bool) -> void:
	if not is_inside_tree(): return
	var tree := get_tree()
	if tree == null: return
	GameState.cutscene_active = lock
	for p in tree.get_nodes_in_group("player"):
		if p == null or not is_instance_valid(p): continue
		p.set_physics_process(not lock)
		p.set_process_unhandled_input(not lock)
		if lock and p is CharacterBody2D:
			p.velocity = Vector2.ZERO
	# Ẩn/hiện HUD nhẹ
	var hud := tree.get_first_node_in_group("action_hud")
	if hud != null and is_instance_valid(hud):
		hud.visible = not lock

func _show_bars() -> void:
	_bar_top.visible = true
	_bar_bot.visible = true
	_panel.visible = false
	_skip_btn.visible = true
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(_bar_top, "offset_top", 0.0, 0.25).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(_bar_top, "offset_bottom", BAR_H, 0.25).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(_bar_bot, "offset_top", -BAR_H, 0.25).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(_bar_bot, "offset_bottom", 0.0, 0.25).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await tw.finished

func _hide_immediate() -> void:
	_bar_top.visible = false
	_bar_bot.visible = false
	_panel.visible = false
	_skip_btn.visible = false
	_bar_top.offset_top = -BAR_H; _bar_top.offset_bottom = 0
	_bar_bot.offset_top = 0; _bar_bot.offset_bottom = BAR_H

func _run_queue() -> void:
	var cam := _get_cam()
	if cam:
		_saved_zoom = cam.zoom
		_saved_pos = cam.global_position
		_saved_limit_left = cam.limit_left
		_saved_limit_right = cam.limit_right
		_saved_limit_top = cam.limit_top
		_saved_limit_bottom = cam.limit_bottom
		_saved_smoothing = cam.position_smoothing_enabled
	for i in range(_queue.size()):
		if _skip_requested or not is_inside_tree():
			break
		step_started.emit(i)
		await _play_step(_queue[i])
	_queue.clear()

func _play_step(step: Dictionary) -> void:
	var t := str(step.get("type", "dialogue"))
	match t:
		"dialogue":
			await _do_dialogue(step)
		"pan":
			await _do_pan(step)
		"shake":
			var mag := float(step.get("magnitude", 4.0))
			var dur := float(step.get("duration", 0.25))
			GameState.shake_camera(mag, dur)
			await _wait(dur)
		"hitstop":
			var d := float(step.get("duration", 0.06))
			GameState.hitstop(d)
			await _wait(d)
		"wait":
			await _wait(float(step.get("duration", 0.5)))
		"focus":
			await _do_pan(step)
		_:
			await _do_dialogue(step)

func _do_dialogue(step: Dictionary) -> void:
	_panel.visible = true
	_speaker.text = str(step.get("speaker", ""))
	_body.text = str(step.get("text", ""))
	var hold := float(step.get("hold", 2.2))
	await _wait(hold)
	if not _skip_requested:
		_panel.visible = false

func _do_pan(step: Dictionary) -> void:
	var cam := _get_cam()
	if cam == null:
		await _wait(float(step.get("duration", 0.6)))
		return
	var target_pos: Vector2 = cam.global_position
	var tgt = step.get("target", null)
	if tgt is Vector2:
		target_pos = tgt
	elif tgt is Node2D and is_instance_valid(tgt):
		target_pos = tgt.global_position
	var zoom_val = step.get("zoom", cam.zoom)
	var z := Vector2.ONE
	if zoom_val is Vector2:
		z = zoom_val
	elif zoom_val is float or zoom_val is int:
		z = Vector2(float(zoom_val), float(zoom_val))
	var dur := float(step.get("duration", 0.6))
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.set_parallel(true)
	tw.tween_property(cam, "global_position", _clamp_cam(cam, target_pos), dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(cam, "zoom", z, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tw.finished
	var hold := float(step.get("hold", 0.0))
	if hold > 0:
		await _wait(hold)

func _clamp_cam(cam: Camera2D, pos: Vector2) -> Vector2:
	var vp := get_viewport().get_visible_rect().size
	var half := (vp / cam.zoom) * 0.5
	var min_x := float(cam.limit_left) + half.x
	var max_x := float(cam.limit_right) - half.x
	var min_y := float(cam.limit_top) + half.y
	var max_y := float(cam.limit_bottom) - half.y
	var out := pos
	if max_x >= min_x:
		out.x = clampf(out.x, min_x, max_x)
	else:
		out.x = (float(cam.limit_left) + float(cam.limit_right)) * 0.5
	if max_y >= min_y:
		out.y = clampf(out.y, min_y, max_y)
	else:
		out.y = (float(cam.limit_top) + float(cam.limit_bottom)) * 0.5
	return out

func _wait(sec: float) -> void:
	if sec <= 0: return
	var t := 0.0
	while t < sec:
		if _skip_requested or not is_inside_tree():
			return
		await get_tree().process_frame
		t += get_process_delta_time()

func _on_skip() -> void:
	if not _playing: return
	_skip_requested = true

func _finish() -> void:
	_playing = false
	_skip_requested = false
	# restore camera
	var cam := _get_cam()
	if cam and is_instance_valid(cam):
		cam.zoom = _saved_zoom
		cam.position_smoothing_enabled = _saved_smoothing
		# don't force position hard; let player camera follow naturally
	_hide_bars()
	_lock_player(false)
	event_finished.emit()

func _hide_bars() -> void:
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(_bar_top, "offset_top", -BAR_H, 0.2)
	tw.parallel().tween_property(_bar_top, "offset_bottom", 0.0, 0.2)
	tw.parallel().tween_property(_bar_bot, "offset_top", 0.0, 0.2)
	tw.parallel().tween_property(_bar_bot, "offset_bottom", BAR_H, 0.2)
	tw.finished.connect(func():
		_hide_immediate()
	)
