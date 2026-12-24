extends Node

# Pool vòng 8 AudioStreamPlayer (không tạo/xóa node khi đánh).
const POOL_SIZE: int = 8
const COOLDOWN_DEFAULT: float = 0.08

var _players: Array[AudioStreamPlayer] = []
var _last_play_time: Dictionary = {}
var _loaded: Dictionary = {}

func _ready() -> void:
	for i in range(POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.stream = null
		p.volume_db = 0.0
		p.finished.connect(Callable(self, "_on_playback_finished").bind(p))
		add_child(p)
		_players.append(p)

func _load(id: String) -> AudioStream:
	var path: String = "res://assets/audio/sfx/%s.ogg" % id
	if _loaded.has(id):
		return _loaded[id]
	var res: AudioStream = null
	if ResourceLoader.exists(path):
		res = load(path) as AudioStream
	_loaded[id] = res
	return res

# Phát SFX từ pool. cooldown (giây) tránh spam cùng id quá nhanh.
func play_sfx(id: String, min_pitch: float = 0.86, max_pitch: float = 1.14, volume_db: float = 0.0, cooldown: float = 0.08) -> void:
	var now: float = Time.get_ticks_msec() / 1000.0
	var last: float = _last_play_time.get(id, -999.0)
	if now - last < cooldown:
		return
	var target: AudioStreamPlayer = null
	for p in _players:
		if p != null and not p.is_playing():
			target = p
			break
	if target == null:
		target = _players[0] if _players.size() > 0 else null
	if target == null:
		return
	var stream: AudioStream = _load(id)
	if stream == null:
		push_warning("[SFXPool] thiếu file: %s.ogg" % id)
		return
	target.stream = stream
	target.volume_db = volume_db
	target.pitch_scale = randf_range(min_pitch, max_pitch)
	_last_play_time[id] = now
	target.play()

func _on_playback_finished(p: AudioStreamPlayer) -> void:
	# Trả player về pool (stream giữ lại để chơi lại nhanh).
	pass
