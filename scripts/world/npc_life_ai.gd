class_name NpcLifeAI
extends Node2D

enum State {
	IDLE_STILL,
	GESTURE_ONCE,
	PATROL,
	NPC_CHAT,
	GREET_PLAYER,
}

const FRAME_NAMES: Array[String] = [
	"frame_0", "frame_1", "frame_2", "frame_3",
	"frame_4", "frame_5", "frame_6", "frame_7",
]

var npc_id: String = "npc"
var sprite_dir: String = ""
var home_min_x: float = 120.0
var home_max_x: float = 280.0
var walk_speed: float = 22.0
var blink_frame: int = 6
var keep_at_night: bool = false
var default_facing_left: bool = false
var paired_chat_mode: bool = false
var paired_partner_x: float = 0.0
var paired_speak_first: bool = true
var chat_lines: Array[String] = ["Chào nhé!", "Khỏe không?", "Trời ấm quá."]
var greet_lines: Array[String] = ["Chào ông lão!", "Đi cẩn thận nhé!"]

var _hub: Node = null
var _spr: AnimatedSprite2D = null
var _shadow: Sprite2D = null
var _bubble_panel: PanelContainer = null
var _bubble_lbl: Label = null
var _pixel_font: Font = null

var _state: int = State.IDLE_STILL
var _state_timer: float = 2.5
var _blink_timer: float = 2.8
var _blink_hold: float = 0.0
var _patrol_target_x: float = 0.0
var _bob_t: float = 0.0
var _greet_cooldown: float = 0.0
var _chat_cooldown: float = 4.0
var _chat_partner: NpcLifeAI = null
var _chat_turn_timer: float = 0.0
var _chat_speaker: bool = false
var _bubble_timer: float = 0.0
var _night_hidden: bool = false
var _sprite_half_h: float = 28.0


func setup(cfg: Dictionary, hub: Node, pixel_font: Font = null) -> void:
	_hub = hub
	_pixel_font = pixel_font
	npc_id = str(cfg.get("id", "npc"))
	sprite_dir = str(cfg.get("dir", ""))
	var start_x: float = float(cfg.get("x", 200.0))
	home_min_x = float(cfg.get("min_x", start_x - 40.0))
	home_max_x = float(cfg.get("max_x", start_x + 40.0))
	walk_speed = float(cfg.get("speed", 22.0))
	blink_frame = clampi(int(cfg.get("blink_frame", 6)), 0, 7)
	keep_at_night = bool(cfg.get("keep_at_night", false))
	default_facing_left = bool(cfg.get("flip", false))
	paired_chat_mode = bool(cfg.get("paired_chat", false))
	paired_partner_x = float(cfg.get("partner_x", start_x))
	paired_speak_first = bool(cfg.get("speak_first", true))
	if cfg.has("chat_lines"):
		chat_lines.assign(cfg["chat_lines"])
	if cfg.has("greet_lines"):
		greet_lines.assign(cfg["greet_lines"])

	var fy: float = float(hub.call("floor_y_at", start_x)) if hub.has_method("floor_y_at") else 220.0
	position = Vector2(start_x, fy)
	z_index = int(cfg.get("z", 8))

	# Bóng chân nhỏ sắc nét (không dùng đèn động hay particle GPU)
	if hub.has_method("_load_tex"):
		var sh_tex: Texture2D = hub.call("_load_tex", "res://assets/pixel16/vfx/shadow_blob.png")
		if sh_tex != null:
			_shadow = Sprite2D.new()
			_shadow.texture = sh_tex
			_shadow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			_shadow.scale = Vector2(1.25, 0.50)
			_shadow.modulate = Color(0.04, 0.02, 0.04, 0.52)
			_shadow.position = Vector2(0.0, -1.0)
			_shadow.z_index = -1
			add_child(_shadow)

	_spr = AnimatedSprite2D.new()
	_spr.name = "Sprite"
	_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_spr.centered = true
	var sf := SpriteFrames.new()
	if sf.has_animation("default"):
		sf.remove_animation("default")
	sf.add_animation("gesture")
	sf.set_animation_speed("gesture", 6.2)
	sf.set_animation_loop("gesture", false)
	for fn in FRAME_NAMES:
		var t: Texture2D = hub.call("_load_tex", sprite_dir + fn + ".png") if hub.has_method("_load_tex") else null
		if t != null:
			sf.add_frame("gesture", t)
	_spr.sprite_frames = sf
	var ft: Texture2D = sf.get_frame_texture("gesture", 0) if sf.get_frame_count("gesture") > 0 else null
	_sprite_half_h = float(ft.get_height()) * 0.5 if ft != null else 28.0
	_spr.offset = Vector2(0.0, -_sprite_half_h)
	_spr.flip_h = (paired_partner_x > position.x) if paired_chat_mode else default_facing_left
	_spr.play("gesture")
	_spr.pause()
	_spr.frame = 0
	add_child(_spr)

	_build_speech_bubble()
	if paired_chat_mode:
		_enter_idle(1.8 if paired_speak_first else 4.2)
	else:
		_enter_idle(randf_range(1.6, 3.8))


func _build_speech_bubble() -> void:
	_bubble_panel = PanelContainer.new()
	_bubble_panel.name = "SpeechBubble"
	_bubble_panel.visible = false
	_bubble_panel.z_index = 30
	_bubble_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bubble_panel.position = Vector2(-28.0, -64.0)

	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.98, 0.95, 0.86, 0.95)
	sb.border_color = Color(0.24, 0.16, 0.10, 1.0)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(2)
	sb.content_margin_left = 4.0
	sb.content_margin_right = 4.0
	sb.content_margin_top = 1.0
	sb.content_margin_bottom = 1.0
	_bubble_panel.add_theme_stylebox_override("panel", sb)

	_bubble_lbl = Label.new()
	_bubble_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_bubble_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _pixel_font != null:
		_bubble_lbl.add_theme_font_override("font", _pixel_font)
	_bubble_lbl.add_theme_font_size_override("font_size", 7)
	_bubble_lbl.add_theme_color_override("font_color", Color(0.14, 0.09, 0.06, 1.0))
	_bubble_panel.add_child(_bubble_lbl)
	add_child(_bubble_panel)


func apply_lighting(tint: Color, night_weight: float) -> void:
	if _spr == null:
		return
	var should_hide: bool = (not keep_at_night) and night_weight > 0.7
	if should_hide != _night_hidden:
		_night_hidden = should_hide
		if _night_hidden:
			_end_chat_if_active()
			_hide_bubble()
	visible = not _night_hidden
	_spr.modulate = tint


func get_visual_sprite() -> AnimatedSprite2D:
	return _spr


func is_available_for_chat() -> bool:
	return (not _night_hidden) and visible and _chat_cooldown <= 0.0 and (_state == State.IDLE_STILL or _state == State.PATROL)


func start_chat_with(partner: NpcLifeAI, duration: float, speak_first: bool) -> void:
	_chat_partner = partner
	_state = State.NPC_CHAT
	_state_timer = duration
	_chat_cooldown = randf_range(12.5, 18.0)
	_chat_speaker = speak_first
	_chat_turn_timer = 1.65
	_spr.offset = Vector2(0.0, -_sprite_half_h)
	# Cả 4 sheet NPC vẽ mặc định quay TRÁI (ngược ông lão quay PHẢI): flip_h = true để quay PHẢI
	_spr.flip_h = (partner.global_position.x > global_position.x)
	if speak_first:
		_play_gesture_once()
		_show_bubble(_pick_random(chat_lines), 1.6)
	else:
		_hold_calm_frame()


func _process(delta: float) -> void:
	if _spr == null or get_tree().paused or _night_hidden:
		return

	if _greet_cooldown > 0.0:
		_greet_cooldown -= delta
	if _chat_cooldown > 0.0:
		_chat_cooldown -= delta
	if _bubble_timer > 0.0:
		_bubble_timer -= delta
		if _bubble_timer <= 0.0:
			_hide_bubble()

	match _state:
		State.IDLE_STILL:
			_tick_idle(delta)
		State.GESTURE_ONCE:
			_tick_gesture(delta)
		State.PATROL:
			_tick_patrol(delta)
		State.NPC_CHAT:
			_tick_chat(delta)
		State.GREET_PLAYER:
			_tick_greet(delta)


func _tick_idle(delta: float) -> void:
	_spr.offset = Vector2(0.0, -_sprite_half_h)
	if paired_chat_mode:
		_spr.flip_h = (paired_partner_x > global_position.x)
		_tick_blink(delta)
		_state_timer -= delta
		if _state_timer <= 0.0:
			_state = State.GESTURE_ONCE
			_state_timer = randf_range(1.1, 1.45)
			_play_gesture_once()
			_show_bubble(_pick_random(chat_lines), randf_range(1.6, 2.2))
		return
	_tick_blink(delta)
	if _check_player_greet():
		return
	if _check_nearby_npc_chat():
		return
	_state_timer -= delta
	if _state_timer <= 0.0:
		var r: float = randf()
		if home_max_x - home_min_x > 24.0 and r < 0.62:
			_enter_patrol()
		elif r < 0.88:
			_enter_gesture_once()
		else:
			_enter_idle(randf_range(2.5, 5.2))


func _tick_gesture(delta: float) -> void:
	_spr.offset = Vector2(0.0, -_sprite_half_h)
	_state_timer -= delta
	if _state_timer <= 0.0 or (not _spr.is_playing()):
		_enter_idle(randf_range(3.5, 6.0) if paired_chat_mode else randf_range(2.8, 5.8))


func _tick_patrol(delta: float) -> void:
	if _check_player_greet():
		return
	if _check_nearby_npc_chat():
		return
	var dx: float = _patrol_target_x - position.x
	if absf(dx) <= 2.0:
		_spr.offset = Vector2(0.0, -_sprite_half_h)
		if randf() < 0.35:
			_enter_gesture_once()
		else:
			_enter_idle(randf_range(2.5, 6.0))
		return

	var step: float = signf(dx) * minf(absf(dx), walk_speed * delta)
	position.x = clampf(position.x + step, home_min_x, home_max_x)
	if _hub != null and _hub.has_method("floor_y_at"):
		position.y = float(_hub.call("floor_y_at", position.x))
	# Sheet NPC mặc định quay TRÁI: flip_h = (dir > 0) khi đi sang PHẢI
	_spr.flip_h = (dx > 0.0)
	_spr.pause()
	_spr.frame = 0
	# Nhún bước đi nhẹ (~1.4px) sống động, không vẫy tay robot khi đang đi
	_bob_t += delta * 9.5
	_spr.offset = Vector2(0.0, -_sprite_half_h - absf(sin(_bob_t)) * 1.4)


func _tick_chat(delta: float) -> void:
	_spr.offset = Vector2(0.0, -_sprite_half_h)
	if _chat_partner == null or not is_instance_valid(_chat_partner) or _chat_partner._night_hidden:
		_end_chat_if_active()
		_enter_idle(2.5)
		return
	_spr.flip_h = (_chat_partner.global_position.x > global_position.x)
	_state_timer -= delta
	_chat_turn_timer -= delta
	if _chat_turn_timer <= 0.0:
		_chat_turn_timer = randf_range(1.4, 2.0)
		_chat_speaker = not _chat_speaker
		if _chat_speaker:
			_play_gesture_once()
			_show_bubble(_pick_random(chat_lines), 1.45)
		else:
			_hold_calm_frame()
	if _state_timer <= 0.0:
		_end_chat_if_active()
		_enter_patrol()


func _tick_greet(delta: float) -> void:
	_spr.offset = Vector2(0.0, -_sprite_half_h)
	_state_timer -= delta
	if _state_timer <= 0.0:
		_enter_idle(randf_range(2.6, 5.2))


func _tick_blink(delta: float) -> void:
	if _spr.is_playing():
		_spr.pause()
	if _blink_hold > 0.0:
		_blink_hold -= delta
		_spr.frame = blink_frame
		if _blink_hold <= 0.0:
			_spr.frame = 0
	else:
		_spr.frame = 0
		_blink_timer -= delta
		if _blink_timer <= 0.0:
			_blink_hold = 0.18
			_blink_timer = randf_range(2.4, 4.8)


func _enter_idle(dur: float) -> void:
	_state = State.IDLE_STILL
	_state_timer = dur
	_hold_calm_frame()


func _enter_gesture_once() -> void:
	_state = State.GESTURE_ONCE
	_state_timer = randf_range(1.1, 1.5)
	_play_gesture_once()


func _enter_patrol() -> void:
	var span: float = home_max_x - home_min_x
	if span <= 18.0:
		_enter_idle(randf_range(2.8, 5.5))
		return
	var target: float = position.x
	for _i in range(6):
		var dir: float = -1.0 if randf() < 0.5 else 1.0
		var cand: float = clampf(position.x + dir * randf_range(30.0, 75.0), home_min_x, home_max_x)
		if absf(cand - position.x) >= 22.0:
			target = cand
			break
	if absf(target - position.x) < 16.0:
		target = home_max_x if absf(position.x - home_min_x) < absf(position.x - home_max_x) else home_min_x
	_patrol_target_x = target
	_bob_t = 0.0
	_state = State.PATROL
	_hold_calm_frame()


func _check_player_greet() -> bool:
	if _greet_cooldown > 0.0 or _hub == null or not _hub.has_method("get_player_x"):
		return false
	var px: float = float(_hub.call("get_player_x"))
	if absf(px - position.x) <= 40.0:
		_greet_cooldown = 8.0
		_state = State.GREET_PLAYER
		_state_timer = 1.35
		_spr.flip_h = (px > global_position.x)
		_spr.offset = Vector2(0.0, -_sprite_half_h)
		_play_gesture_once()
		if randf() < 0.55:
			_show_bubble(_pick_random(greet_lines), 1.45)
		return true
	return false


func _check_nearby_npc_chat() -> bool:
	if _chat_cooldown > 0.0 or get_parent() == null:
		return false
	for sibling in get_parent().get_children():
		if sibling == self or not (sibling is NpcLifeAI):
			continue
		var other := sibling as NpcLifeAI
		if not other.is_available_for_chat():
			continue
		if absf(other.position.x - position.x) <= 36.0:
			var dur: float = randf_range(3.0, 5.0)
			start_chat_with(other, dur, true)
			other.start_chat_with(self, dur, false)
			return true
	return false


func _end_chat_if_active() -> void:
	_chat_partner = null
	_hide_bubble()


func _hold_calm_frame() -> void:
	if _spr != null:
		_spr.pause()
		_spr.frame = 0


func _play_gesture_once() -> void:
	if _spr != null and _spr.sprite_frames != null and _spr.sprite_frames.has_animation("gesture"):
		_spr.stop()
		_spr.frame = 0
		_spr.play("gesture")


func _show_bubble(txt: String, dur: float) -> void:
	if _bubble_panel == null or _bubble_lbl == null:
		return
	_bubble_lbl.text = txt
	_bubble_panel.reset_size()
	var bw: float = _bubble_panel.get_combined_minimum_size().x
	_bubble_panel.position = Vector2(-bw * 0.5, -62.0)
	_bubble_panel.visible = true
	_bubble_timer = dur


func _hide_bubble() -> void:
	if _bubble_panel != null:
		_bubble_panel.visible = false
	_bubble_timer = 0.0


func _pick_random(list: Array[String]) -> String:
	if list.is_empty():
		return "..."
	return list[randi() % list.size()]
