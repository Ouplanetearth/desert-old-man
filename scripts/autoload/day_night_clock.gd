extends Node

signal phase_changed(phase_label: String)
signal day_advanced(new_day: int)

const SECONDS_PER_DAY: float = 240.0

const TINT_DAY: Color = Color(1.0, 1.0, 1.0, 1.0)         # #FFFFFF
const TINT_DUSK: Color = Color(0.878, 0.698, 0.698, 1.0)  # #E0B2B2 (crimson dusk)
const TINT_NIGHT: Color = Color(0.522, 0.439, 0.541, 1.0) # #85708A (crimson night)

var day: int = 1
var time_01: float = 0.14  # Bắt đầu buổi Sáng ấm áp

var _in_hub: bool = false
var _pause_reasons: Dictionary = {}
var _last_label: String = "Sáng"
var _skip_tw: Tween = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var sm := get_node_or_null("/root/ShopManager")
	if sm != null:
		day = maxi(1, int(sm.get("shop_day")))
	_last_label = get_phase_label()


func set_hub_active(active: bool) -> void:
	_in_hub = active
	if not active:
		_pause_reasons.clear()


func set_paused_reason(reason: String, paused: bool) -> void:
	if paused:
		_pause_reasons[reason] = true
	else:
		_pause_reasons.erase(reason)


func is_clock_paused() -> bool:
	return get_tree().paused or (not _pause_reasons.is_empty()) or (_skip_tw != null and _skip_tw.is_valid())


func _process(delta: float) -> void:
	if not _in_hub or is_clock_paused():
		return
	var next_t: float = time_01 + (delta / SECONDS_PER_DAY)
	if next_t >= 1.0:
		next_t -= floorf(next_t)
		day += 1
		day_advanced.emit(day)
		_sync_shop_manager()
	time_01 = next_t
	_emit_label_if_changed()


func _emit_label_if_changed() -> void:
	var lbl: String = get_phase_label()
	if lbl != _last_label:
		_last_label = lbl
		phase_changed.emit(lbl)
		_sync_shop_manager()


func _sync_shop_manager() -> void:
	var sm := get_node_or_null("/root/ShopManager")
	if sm == null:
		return
	sm.set("shop_day", day)
	var ph: int = 0
	var lbl: String = get_phase_label()
	if lbl == "Hoàng Hôn":
		ph = 1
	elif lbl == "Đêm":
		ph = 2
	sm.set("day_phase", ph)
	sm.set("time_of_day", ph)


func _smoothstep01(t: float) -> float:
	var c: float = clampf(t, 0.0, 1.0)
	return c * c * (3.0 - 2.0 * c)


func get_phase_weights() -> Vector3:
	var t: float = fposmod(time_01, 1.0)
	if t < 0.42:
		return Vector3(1.0, 0.0, 0.0)
	elif t < 0.56:
		var k: float = _smoothstep01((t - 0.42) / 0.14)
		return Vector3(1.0 - k, k, 0.0)
	elif t < 0.68:
		return Vector3(0.0, 1.0, 0.0)
	elif t < 0.80:
		var k: float = _smoothstep01((t - 0.68) / 0.12)
		return Vector3(0.0, 1.0 - k, k)
	elif t < 0.92:
		return Vector3(0.0, 0.0, 1.0)
	else:
		var k: float = _smoothstep01((t - 0.92) / 0.08)
		return Vector3(k, 0.0, 1.0 - k)


func get_phase_label() -> String:
	var w: Vector3 = get_phase_weights()
	if w.z >= w.x and w.z >= w.y:
		return "Đêm"
	if w.y >= w.x and w.y >= w.z:
		return "Hoàng Hôn"
	return "Sáng"


func get_actor_tint() -> Color:
	var w: Vector3 = get_phase_weights()
	return Color(
		TINT_DAY.r * w.x + TINT_DUSK.r * w.y + TINT_NIGHT.r * w.z,
		TINT_DAY.g * w.x + TINT_DUSK.g * w.y + TINT_NIGHT.g * w.z,
		TINT_DAY.b * w.x + TINT_DUSK.b * w.y + TINT_NIGHT.b * w.z,
		1.0
	)


func skip_to_morning(fade_duration: float = 0.8) -> void:
	if _skip_tw != null and _skip_tw.is_valid():
		_skip_tw.kill()
	day += 1
	day_advanced.emit(day)
	var start_t: float = time_01
	var target_t: float = 1.08 if start_t > 0.08 else 0.08
	if fade_duration <= 0.01:
		time_01 = 0.08
		_emit_label_if_changed()
		_sync_shop_manager()
		return
	_skip_tw = create_tween()
	_skip_tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_skip_tw.tween_method(func(v: float) -> void:
		time_01 = fposmod(v, 1.0)
		_emit_label_if_changed()
	, start_t, target_t, fade_duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_skip_tw.tween_callback(func() -> void:
		time_01 = 0.08
		_emit_label_if_changed()
		_sync_shop_manager()
		_skip_tw = null
	)
