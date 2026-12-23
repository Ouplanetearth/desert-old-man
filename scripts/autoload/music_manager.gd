extends Node

const MAIN_THEME_PATH: String = "res://assets/audio/ost_main_theme.ogg"
const STORY_THEME_PATH: String = "res://assets/audio/ost_opening_story.ogg"
const BOSS_THEME_PATH: String = "res://assets/audio/ost_boss_battle.ogg"
# Nhạc chiến đấu chung cho MỌI ải Chương 1–20.
const STAGE_COMBAT_PATH: String = "res://assets/audio/bgm_stage_combat.ogg"

const DUCK_DB: float = -6.0
const DEFAULT_FADE_SEC: float = 0.8
const STAGE_CROSSFADE_SEC: float = 0.6
const BOSS_CROSSFADE_SEC: float = 0.6
const DUCK_FADE_SEC: float = 0.55

var _players: Array[AudioStreamPlayer] = []
var _active_idx: int = 0
var _current_path: String = ""
var _return_path: String = MAIN_THEME_PATH
var _base_volume_db: float = 0.0
var _duck_offset_db: float = 0.0
var _fade_out_tw: Tween = null
var _vol_tw: Tween = null
var _stream_cache: Dictionary = {}
var _sound_enabled: bool = true
var _in_boss: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in range(2):
		var p := AudioStreamPlayer.new()
		p.name = "MusicPlayer%d" % i
		p.bus = "Master"
		p.volume_db = -80.0
		p.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(p)
		_players.append(p)
	var gs := get_node_or_null("/root/GameState")
	if gs != null:
		_sound_enabled = bool(gs.get("sound_enabled"))


func set_sound_enabled(enabled: bool) -> void:
	_sound_enabled = enabled
	if _players.is_empty():
		return
	var active: AudioStreamPlayer = _players[_active_idx]
	if not enabled:
		_kill_all_tweens()
		for p in _players:
			p.volume_db = -80.0
	else:
		active.volume_db = _target_volume_db()
		if _current_path != "" and not active.playing and active.stream != null:
			active.play()


func _target_volume_db() -> float:
	if not _sound_enabled:
		return -80.0
	return _base_volume_db + _duck_offset_db


func _kill_vol_tween() -> void:
	if _vol_tw != null and _vol_tw.is_valid():
		_vol_tw.kill()
	_vol_tw = null


func _kill_fade_out_tween() -> void:
	if _fade_out_tw != null and _fade_out_tw.is_valid():
		_fade_out_tw.kill()
	_fade_out_tw = null


func _kill_all_tweens() -> void:
	_kill_vol_tween()
	_kill_fade_out_tween()


func _load_stream(path: String) -> AudioStream:
	if _stream_cache.has(path):
		return _stream_cache[path] as AudioStream
	if path == "":
		return null
	var res: AudioStream = null
	if ResourceLoader.exists(path):
		res = load(path) as AudioStream
	if res == null:
		# Fallback khi thiếu .import (chạy game không qua Editor): nạp thẳng từ file.
		# Ưu tiên path res:// (đọc được cả trong PCK khi export APK).
		var src: String = ""
		if FileAccess.file_exists(path):
			src = path
		else:
			var abs_p: String = ProjectSettings.globalize_path(path)
			if FileAccess.file_exists(abs_p):
				src = abs_p
		if src != "":
			if path.ends_with(".ogg"):
				res = AudioStreamOggVorbis.load_from_file(src)
			elif path.ends_with(".mp3"):
				res = AudioStreamMP3.load_from_file(src)
			elif path.ends_with(".wav"):
				res = AudioStreamWAV.load_from_file(src)
	if res == null:
		return null
	if res is AudioStreamOggVorbis:
		(res as AudioStreamOggVorbis).loop = true
	elif res is AudioStreamMP3:
		(res as AudioStreamMP3).loop = true
	elif res is AudioStreamWAV:
		(res as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
	_stream_cache[path] = res
	return res


func play_ost(path: String, fade_in_sec: float = DEFAULT_FADE_SEC, target_db: float = 0.0, start_db: float = -28.0) -> void:
	if _players.is_empty():
		return
	# Nếu đang phát đúng bản OST này thì giữ liền mạch, không restart!
	if _current_path == path:
		_base_volume_db = target_db
		var cur: AudioStreamPlayer = _players[_active_idx]
		if cur.stream != null:
			if not cur.playing:
				cur.volume_db = start_db if _sound_enabled else -80.0
				cur.play()
			_tween_active_volume(clampf(fade_in_sec, 0.1, 0.8))
		return

	# Kiểm tra tồn tại và nạp stream trước khi đổi track hoặc _base_volume_db
	var stream: AudioStream = _load_stream(path)
	if stream == null:
		return

	var old_idx: int = _active_idx
	var new_idx: int = 1 - _active_idx
	var old_p: AudioStreamPlayer = _players[old_idx]
	var new_p: AudioStreamPlayer = _players[new_idx]

	_kill_vol_tween()
	_kill_fade_out_tween()
	_active_idx = new_idx
	_current_path = path
	_base_volume_db = target_db

	var dur: float = maxf(0.05, fade_in_sec)
	new_p.stream = stream
	new_p.volume_db = start_db if _sound_enabled else -80.0
	new_p.play()

	if _sound_enabled:
		_vol_tw = create_tween()
		_vol_tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		_vol_tw.set_ignore_time_scale(true)
		_vol_tw.tween_property(new_p, "volume_db", _target_volume_db(), dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	if old_p.playing:
		if _sound_enabled:
			_fade_out_tw = create_tween()
			_fade_out_tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
			_fade_out_tw.set_ignore_time_scale(true)
			_fade_out_tw.tween_property(old_p, "volume_db", -40.0, minf(0.8, dur)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
			_fade_out_tw.tween_callback(func() -> void:
				if is_instance_valid(old_p) and _active_idx != old_idx:
					old_p.stop()
			)
		else:
			old_p.stop()


func play_main_theme(fade_in_sec: float = DEFAULT_FADE_SEC, target_db: float = 0.0) -> void:
	_in_boss = false
	_return_path = MAIN_THEME_PATH
	play_ost(MAIN_THEME_PATH, fade_in_sec, target_db)


func play_stage_combat(crossfade_sec: float = STAGE_CROSSFADE_SEC, target_db: float = -6.0) -> void:
	# Nhạc chung mọi ải chiến đấu Chương 1–20; cùng track thì không restart (không chồng nhạc).
	_in_boss = false
	_return_path = STAGE_COMBAT_PATH
	if _has_stream_file(STAGE_COMBAT_PATH):
		play_ost(STAGE_COMBAT_PATH, crossfade_sec, target_db)
	else:
		play_ost(MAIN_THEME_PATH, crossfade_sec, target_db)


func _has_stream_file(path: String) -> bool:
	if ResourceLoader.exists(path):
		return true
	return FileAccess.file_exists(path) or FileAccess.file_exists(ProjectSettings.globalize_path(path))


func get_current_path() -> String:
	return _current_path


func play_opening_story(crossfade_sec: float = DEFAULT_FADE_SEC, target_db: float = 0.0) -> void:
	_in_boss = false
	if ResourceLoader.exists(STORY_THEME_PATH):
		play_ost(STORY_THEME_PATH, crossfade_sec, target_db)
	else:
		# Fallback an toàn khi chưa có file ost_opening_story.ogg
		play_ost(MAIN_THEME_PATH, crossfade_sec, target_db)


func play_boss_music(crossfade_sec: float = BOSS_CROSSFADE_SEC, target_db: float = 0.0) -> void:
	# Nhớ track nền (thường là nhạc ải) để trả đúng sau khi xong Boss.
	if not _in_boss and _current_path != "":
		_return_path = _current_path
	_in_boss = true
	if ResourceLoader.exists(BOSS_THEME_PATH):
		play_ost(BOSS_THEME_PATH, crossfade_sec, target_db)
	else:
		# Fallback an toàn khi thiếu ost_boss_battle.ogg
		play_ost(MAIN_THEME_PATH, crossfade_sec, target_db)


func stop_boss_boost(crossfade_sec: float = DEFAULT_FADE_SEC, target_db: float = -6.0) -> void:
	var back: String = _return_path if _return_path != "" else MAIN_THEME_PATH
	if not _in_boss and _current_path == back and is_equal_approx(_base_volume_db, target_db):
		return
	_in_boss = false
	play_ost(back, crossfade_sec, target_db)


func set_paused_duck(ducked: bool, duration: float = DUCK_FADE_SEC) -> void:
	var want: float = DUCK_DB if ducked else 0.0
	if is_equal_approx(_duck_offset_db, want):
		return
	_duck_offset_db = want
	_tween_active_volume(duration)


func _tween_active_volume(duration: float) -> void:
	if _players.is_empty():
		return
	var active: AudioStreamPlayer = _players[_active_idx]
	if not _sound_enabled:
		_kill_vol_tween()
		active.volume_db = -80.0
		return
	_kill_vol_tween()
	_vol_tw = create_tween()
	_vol_tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_vol_tw.set_ignore_time_scale(true)
	_vol_tw.tween_property(active, "volume_db", _target_volume_db(), maxf(0.05, duration)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func _exit_tree() -> void:
	_kill_all_tweens()
	for p in _players:
		if is_instance_valid(p):
			p.stop()
			p.stream = null
	_stream_cache.clear()
