extends CanvasLayer

@onready var rect: ColorRect = $IrisRect
var _mat: ShaderMaterial = null
var _busy: bool = false


func _ready() -> void:
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS
	_mat = rect.material as ShaderMaterial
	if _mat != null:
		_mat.set_shader_parameter("progress", 0.0)
	rect.visible = true
	GameState.register_transition(_play_wipe_then_call)
	# Open iris smoothly when entering the level
	iris_open(0.45)


func iris_open(duration: float = 0.45) -> void:
	if _mat == null:
		return
	rect.visible = true
	_mat.set_shader_parameter("progress", 0.0)
	var tw := create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_method(func(v: float) -> void:
		_mat.set_shader_parameter("progress", v)
	, 0.0, 1.0, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await tw.finished
	rect.visible = false


func iris_close(duration: float = 0.42) -> void:
	if _mat == null:
		return
	rect.visible = true
	_mat.set_shader_parameter("progress", 1.0)
	var tw := create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_method(func(v: float) -> void:
		_mat.set_shader_parameter("progress", v)
	, 1.0, 0.0, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await tw.finished


func _play_wipe_then_call(callback: Callable) -> void:
	if _busy:
		return
	_busy = true
	await iris_close(0.42)
	_busy = false
	if callback.is_valid():
		callback.call()
