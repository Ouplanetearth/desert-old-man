extends Node

const RATE: int = 22050
const POOL_SIZE: int = 8
const SPAM_GUARD_USEC: int = 40000 # 0.04s

var _players: Array[AudioStreamPlayer] = []
var _next_idx: int = 0
var _streams: Dictionary = {}
var _last_played_usec: Dictionary = {}
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	for i in range(POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.name = "SfxPlayer%d" % i
		p.bus = "Master"
		p.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(p)
		_players.append(p)
	_synthesize_all()


func play_sfx(id: String, volume_db: float = 0.0, pitch_jitter: float = 0.08) -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs != null and not bool(gs.get("sound_enabled")):
		return
	var stream := _streams.get(id, null) as AudioStreamWAV
	if stream == null or _players.is_empty():
		return
	var now_usec: int = Time.get_ticks_usec()
	var prev: int = int(_last_played_usec.get(id, 0))
	if now_usec - prev < SPAM_GUARD_USEC:
		return
	_last_played_usec[id] = now_usec

	var p := _players[_next_idx]
	_next_idx = (_next_idx + 1) % POOL_SIZE
	p.stream = stream
	p.volume_db = volume_db
	p.pitch_scale = 1.0 + (_rng.randf_range(-pitch_jitter, pitch_jitter) if pitch_jitter > 0.0 else 0.0)
	p.play()


func play_boss_eye_explode(volume_db: float = 1.5, pitch_jitter: float = 0.03) -> void:
	play_sfx("boss_eye_explode", volume_db, pitch_jitter)


func _make_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var count: int = samples.size()
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in range(count):
		var v: int = clampi(int(samples[i] * 32767.0), -32768, 32767)
		data.encode_s16(i * 2, v)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = data
	return wav


func _buf(dur: float) -> PackedFloat32Array:
	var arr := PackedFloat32Array()
	arr.resize(maxi(1, int(dur * float(RATE))))
	return arr


func _n() -> float:
	return _rng.randf_range(-1.0, 1.0)


func _synthesize_all() -> void:
	# Ông lão
	_streams["slash_1"] = _gen_slash(0.11, 560.0, 180.0, 0.42)
	_streams["slash_2"] = _gen_slash(0.12, 680.0, 210.0, 0.46)
	_streams["slash_3"] = _gen_slash(0.16, 480.0, 125.0, 0.56)
	_streams["hit_enemy"] = _gen_hit_enemy()
	_streams["player_hurt"] = _gen_player_hurt()
	_streams["shoot_wave"] = _gen_shoot_wave()
	_streams["dash"] = _gen_dash()
	_streams["jump"] = _gen_jump()
	_streams["land"] = _gen_land()

	# Đỡ đòn & Kỹ năng
	_streams["block_clang"] = _gen_block_clang()
	_streams["parry_keng"] = _gen_parry_keng()
	_streams["skill_tornado"] = _gen_tornado()
	_streams["heal_potion"] = _gen_heal()
	_streams["energy_low"] = _gen_energy_low()

	# Quái & Boss
	_streams["mob_growl"] = _gen_mob_growl()
	_streams["mob_die"] = _gen_mob_die()
	_streams["boss_roar"] = _gen_boss_roar()
	_streams["boss_slam"] = _gen_boss_slam()
	_streams["void_scream"] = _gen_void_scream()
	_streams["boss_eye_explode"] = _gen_boss_eye_explode()

	# Tương tác
	_streams["dog_bark"] = _gen_dog_bark()
	_streams["loot_pickup"] = _gen_loot_pickup()
	_streams["chest_open"] = _gen_chest_open()
	_streams["bag_toggle"] = _gen_bag_toggle()
	_streams["ui_click"] = _gen_ui_click()
	# Quán Thuốc (Đợt 2)
	_streams["coin_sale"] = _gen_coin_sale()
	_streams["door_wood"] = _gen_door_wood()
	_streams["brew_bubble"] = _gen_brew_bubble()
	_streams["customer_happy"] = _gen_customer_happy()
	_streams["customer_angry"] = _gen_customer_angry()


func _gen_slash(dur: float, f_start: float, f_end: float, amp: float) -> AudioStreamWAV:
	var b := _buf(dur)
	var lp: float = 0.0
	var ph: float = 0.0
	var inv_n: float = 1.0 / float(b.size())
	for i in range(b.size()):
		var u: float = float(i) * inv_n
		var env: float = sin(u * PI) * (1.0 - u * 0.45)
		var f: float = lerpf(f_start, f_end, u)
		ph += TAU * f / float(RATE)
		lp = lp * 0.68 + _n() * 0.32
		b[i] = (lp * 0.72 + sin(ph) * 0.28) * env * amp
	return _make_wav(b)


func _gen_hit_enemy() -> AudioStreamWAV:
	var b := _buf(0.11)
	var ph: float = 0.0
	for i in range(b.size()):
		var t: float = float(i) / float(RATE)
		var env: float = exp(-t * 36.0)
		ph += TAU * lerpf(210.0, 58.0, minf(1.0, t / 0.10)) / float(RATE)
		b[i] = clampf((sin(ph) * 0.75 + _n() * 0.45) * env * 0.72, -1.0, 1.0)
	return _make_wav(b)


func _gen_player_hurt() -> AudioStreamWAV:
	var b := _buf(0.20)
	var ph: float = 0.0
	for i in range(b.size()):
		var t: float = float(i) / float(RATE)
		var env: float = exp(-t * 16.0)
		var f: float = lerpf(165.0, 62.0, minf(1.0, t / 0.20))
		ph += TAU * f / float(RATE)
		var sq: float = 1.0 if sin(ph) >= 0.0 else -1.0
		b[i] = (sin(ph) * 0.65 + sq * 0.20 + _n() * 0.25) * env * 0.62
	return _make_wav(b)


func _gen_shoot_wave() -> AudioStreamWAV:
	var b := _buf(0.22)
	var lp: float = 0.0
	var ph: float = 0.0
	var inv_n: float = 1.0 / float(b.size())
	for i in range(b.size()):
		var u: float = float(i) * inv_n
		var env: float = minf(1.0, u * 10.0) * (1.0 - u) * (1.0 - u * 0.3)
		var f: float = lerpf(540.0, 160.0, u)
		ph += TAU * f / float(RATE)
		lp = lp * 0.78 + _n() * 0.22
		b[i] = (sin(ph) * 0.45 + lp * 0.55) * env * 0.52
	return _make_wav(b)


func _gen_dash() -> AudioStreamWAV:
	var b := _buf(0.15)
	var lp: float = 0.0
	var inv_n: float = 1.0 / float(b.size())
	for i in range(b.size()):
		var u: float = float(i) * inv_n
		var env: float = sin(u * PI)
		var c: float = lerpf(0.85, 0.42, u)
		lp = lp * c + _n() * (1.0 - c)
		b[i] = lp * env * 0.62
	return _make_wav(b)


func _gen_jump() -> AudioStreamWAV:
	var b := _buf(0.12)
	var ph: float = 0.0
	var inv_n: float = 1.0 / float(b.size())
	for i in range(b.size()):
		var u: float = float(i) * inv_n
		var env: float = (1.0 - u) * minf(1.0, u * 16.0)
		ph += TAU * lerpf(160.0, 420.0, u * 0.85) / float(RATE)
		b[i] = sin(ph) * env * 0.38
	return _make_wav(b)


func _gen_land() -> AudioStreamWAV:
	var b := _buf(0.10)
	var ph: float = 0.0
	var lp: float = 0.0
	for i in range(b.size()):
		var t: float = float(i) / float(RATE)
		var env: float = exp(-t * 42.0)
		ph += TAU * lerpf(120.0, 45.0, minf(1.0, t / 0.1)) / float(RATE)
		lp = lp * 0.80 + _n() * 0.20
		b[i] = (sin(ph) * 0.65 + lp * 0.35) * env * 0.48
	return _make_wav(b)


func _gen_block_clang() -> AudioStreamWAV:
	var b := _buf(0.24)
	for i in range(b.size()):
		var t: float = float(i) / float(RATE)
		var env: float = exp(-t * 14.0)
		var s: float = sin(TAU * 620.0 * t) * 0.45 + sin(TAU * 1380.0 * t) * 0.35 + sin(TAU * 2240.0 * t) * 0.22
		b[i] = clampf((s + _n() * exp(-t * 60.0) * 0.4) * env * 0.56, -1.0, 1.0)
	return _make_wav(b)


func _gen_parry_keng() -> AudioStreamWAV:
	# Tiếng KENG kim loại ngân vang, sáng, uy lực
	var b := _buf(0.52)
	for i in range(b.size()):
		var t: float = float(i) / float(RATE)
		var e1: float = exp(-t * 7.2)
		var e2: float = exp(-t * 11.5)
		var e_hit: float = exp(-t * 75.0)
		var tone: float = (
			sin(TAU * 1180.0 * t) * 0.36 * e1
			+ sin(TAU * 2410.0 * t) * 0.30 * e1
			+ sin(TAU * 3680.0 * t) * 0.20 * e2
			+ sin(TAU * 4890.0 * t) * 0.12 * e2
			+ _n() * 0.35 * e_hit
		)
		b[i] = clampf(tone * 0.85, -1.0, 1.0)
	return _make_wav(b)


func _gen_tornado() -> AudioStreamWAV:
	var b := _buf(0.48)
	var lp: float = 0.0
	var ph: float = 0.0
	var inv_n: float = 1.0 / float(b.size())
	for i in range(b.size()):
		var u: float = float(i) * inv_n
		var t: float = float(i) / float(RATE)
		var env: float = sin(u * PI)
		var mod: float = 0.65 + 0.35 * sin(TAU * 9.0 * t)
		var c: float = lerpf(0.75, 0.45, mod)
		lp = lp * c + _n() * (1.0 - c)
		ph += TAU * lerpf(280.0, 740.0, sin(u * PI)) / float(RATE)
		b[i] = (lp * 0.72 + sin(ph) * 0.28) * env * mod * 0.62
	return _make_wav(b)


func _gen_heal() -> AudioStreamWAV:
	var b := _buf(0.36)
	var freqs := [523.25, 659.25, 783.99, 1046.5]
	for i in range(b.size()):
		var t: float = float(i) / float(RATE)
		var seg: int = mini(3, int(t / 0.08))
		var lt: float = t - float(seg) * 0.08
		var env: float = exp(-lt * 14.0) * (1.0 - t / 0.40)
		var f: float = freqs[seg]
		b[i] = (sin(TAU * f * t) * 0.70 + sin(TAU * f * 2.0 * t) * 0.20) * env * 0.44
	return _make_wav(b)


func _gen_energy_low() -> AudioStreamWAV:
	var b := _buf(0.09)
	var ph: float = 0.0
	var inv_n: float = 1.0 / float(b.size())
	for i in range(b.size()):
		var u: float = float(i) * inv_n
		var env: float = (1.0 - u) * (1.0 - u)
		ph += TAU * lerpf(195.0, 86.0, u) / float(RATE)
		b[i] = sin(ph) * env * 0.48
	return _make_wav(b)


func _gen_mob_growl() -> AudioStreamWAV:
	var b := _buf(0.24)
	var ph: float = 0.0
	var lp: float = 0.0
	for i in range(b.size()):
		var t: float = float(i) / float(RATE)
		var u: float = t / 0.24
		var env: float = sin(u * PI)
		var f: float = lerpf(160.0, 92.0, u) + sin(TAU * 28.0 * t) * 18.0
		ph += TAU * f / float(RATE)
		lp = lp * 0.72 + _n() * 0.28
		var saw: float = fmod(ph / TAU, 1.0) * 2.0 - 1.0
		b[i] = (saw * 0.48 + lp * 0.52) * env * 0.42
	return _make_wav(b)


func _gen_mob_die() -> AudioStreamWAV:
	var b := _buf(0.30)
	var ph: float = 0.0
	var lp: float = 0.0
	var inv_n: float = 1.0 / float(b.size())
	for i in range(b.size()):
		var u: float = float(i) * inv_n
		var env: float = (1.0 - u) * minf(1.0, u * 18.0)
		ph += TAU * lerpf(280.0, 52.0, u) / float(RATE)
		lp = lp * 0.76 + _n() * 0.24
		b[i] = (sin(ph) * 0.55 + lp * 0.45) * env * 0.52
	return _make_wav(b)


func _gen_boss_roar() -> AudioStreamWAV:
	# Gầm trầm khàn uy lực của Ảnh Thân Kuisar
	var b := _buf(0.72)
	var ph1: float = 0.0
	var ph2: float = 0.0
	var lp: float = 0.0
	for i in range(b.size()):
		var t: float = float(i) / float(RATE)
		var u: float = t / 0.72
		var env: float = minf(1.0, u * 9.0) * pow(1.0 - u, 0.72)
		var wob: float = sin(TAU * 19.0 * t) * 12.0 + sin(TAU * 7.0 * t) * 8.0
		var f1: float = lerpf(98.0, 48.0, u) + wob
		var f2: float = f1 * 1.498
		ph1 += TAU * f1 / float(RATE)
		ph2 += TAU * f2 / float(RATE)
		lp = lp * 0.80 + _n() * 0.20
		var raw: float = sin(ph1) * 0.52 + (fmod(ph2 / TAU, 1.0) * 2.0 - 1.0) * 0.30 + lp * 0.55
		# soft clip tạo độ khàn
		b[i] = tanh(raw * 1.75) * env * 0.68
	return _make_wav(b)


func _gen_boss_slam() -> AudioStreamWAV:
	# Nện đất / sóng xung kích / rơi đập sàn
	var b := _buf(0.45)
	var ph: float = 0.0
	var lp: float = 0.0
	for i in range(b.size()):
		var t: float = float(i) / float(RATE)
		var env_sub: float = exp(-t * 9.5)
		var env_hit: float = exp(-t * 24.0)
		ph += TAU * lerpf(118.0, 32.0, minf(1.0, t / 0.28)) / float(RATE)
		lp = lp * 0.84 + _n() * 0.16
		var raw: float = sin(ph) * env_sub * 0.88 + lp * env_hit * 0.95
		b[i] = tanh(raw * 1.55) * 0.76
	return _make_wav(b)


func _gen_void_scream() -> AudioStreamWAV:
	# Tiếng rít hư vô của Mắt Hư Vô
	var b := _buf(0.68)
	var ph1: float = 0.0
	var ph2: float = 0.0
	var lp: float = 0.0
	for i in range(b.size()):
		var t: float = float(i) / float(RATE)
		var u: float = t / 0.68
		var env: float = minf(1.0, u * 12.0) * pow(1.0 - u, 0.85)
		var fm: float = sin(TAU * 31.0 * t) * 42.0
		var f1: float = lerpf(620.0, 1280.0, sin(u * PI * 0.7)) + fm
		var f2: float = lerpf(240.0, 145.0, u)
		ph1 += TAU * f1 / float(RATE)
		ph2 += TAU * f2 / float(RATE)
		lp = lp * 0.72 + _n() * 0.28
		var raw: float = sin(ph1) * 0.36 + sin(ph2) * 0.32 + lp * 0.42
		b[i] = tanh(raw * 1.55) * env * 0.60
	return _make_wav(b)


func _gen_boss_eye_explode() -> AudioStreamWAV:
	# Vụ nổ uy lực khi Mắt Hư Vô bị tiêu diệt: sub-bass + boom dày + đuôi rền tối
	var dur: float = 1.40
	var b := _buf(dur)
	var ph_sub: float = 0.0
	var ph_rumble: float = 0.0
	var lp_boom: float = 0.0
	var lp_tail: float = 0.0
	var crackle: float = 0.0
	for i in range(b.size()):
		var t: float = float(i) / float(RATE)
		var u: float = t / dur
		var attack: float = 1.0 - exp(-t * 90.0)
		var master_tail: float = pow(1.0 - u, 1.55)

		# Lớp 1: sub-bass tụt mạnh 140Hz -> 26Hz, rung nền
		var f_sub: float = lerpf(140.0, 26.0, clampf(t / 0.55, 0.0, 1.0))
		ph_sub += TAU * f_sub / float(RATE)
		var env_sub: float = exp(-t * 2.9) * attack
		var sub: float = (sin(ph_sub) * 0.92 + sin(ph_sub * 0.5) * 0.18) * env_sub

		# Lớp 2: noise nổ bung qua low-pass (dày, không chói)
		var c_boom: float = lerpf(0.78, 0.935, clampf(t / 0.50, 0.0, 1.0))
		lp_boom = lp_boom * c_boom + _n() * (1.0 - c_boom)
		var env_boom: float = exp(-t * 5.8) * attack
		var thump: float = sin(TAU * 54.0 * t) * exp(-t * 22.0) * 0.35
		var boom: float = lp_boom * env_boom + thump

		# Lớp 3: đuôi rền tối + crackle nhẹ, ngân rồi tắt mượt
		var f_rumble: float = lerpf(48.0, 28.0, u) + sin(TAU * 7.0 * t) * 2.5
		ph_rumble += TAU * f_rumble / float(RATE)
		lp_tail = lp_tail * 0.965 + _n() * 0.035
		var env_tail: float = (0.35 + 0.65 * minf(1.0, t * 6.0)) * pow(1.0 - u, 1.25)
		# crackle thưa, giảm dần để không rè
		var crack_gate: float = 1.0 if _rng.randf() < (0.018 * (1.0 - u)) else 0.0
		crackle = crackle * 0.88 + crack_gate * _n() * 0.65
		var tail: float = (sin(ph_rumble) * 0.55 + lp_tail * 0.35 + crackle * 0.25) * env_tail

		var raw: float = sub * 0.78 + boom * 0.62 + tail * 0.30
		b[i] = clampf(tanh(raw * 1.18) * 0.90 * master_tail, -1.0, 1.0)
	return _make_wav(b)


func _gen_dog_bark() -> AudioStreamWAV:
	var b := _buf(0.18)
	var ph: float = 0.0
	var lp: float = 0.0
	for i in range(b.size()):
		var t: float = float(i) / float(RATE)
		var u: float = t / 0.18
		var env: float = sin(u * PI) * (1.0 - u * 0.25)
		var f: float = lerpf(320.0, 560.0, minf(1.0, u * 3.0)) if u < 0.35 else lerpf(560.0, 220.0, (u - 0.35) / 0.65)
		ph += TAU * f / float(RATE)
		lp = lp * 0.66 + _n() * 0.34
		var s: float = sin(ph) * 0.55 + (fmod(ph / TAU, 1.0) * 2.0 - 1.0) * 0.22 + lp * 0.28
		b[i] = s * env * 0.45
	return _make_wav(b)


func _gen_loot_pickup() -> AudioStreamWAV:
	var b := _buf(0.13)
	for i in range(b.size()):
		var t: float = float(i) / float(RATE)
		var env: float = exp(-t * 32.0)
		var s: float = sin(TAU * 1568.0 * t) * 0.52 + sin(TAU * 2349.0 * t) * 0.30
		b[i] = s * env * 0.42
	return _make_wav(b)


func _gen_chest_open() -> AudioStreamWAV:
	var b := _buf(0.55)
	var notes := [440.0, 554.37, 659.25, 880.0, 1108.73]
	for i in range(b.size()):
		var t: float = float(i) / float(RATE)
		var idx: int = mini(notes.size() - 1, int(t / 0.085))
		var lt: float = t - float(idx) * 0.085
		var env: float = exp(-lt * 10.0) * (1.0 - t / 0.62)
		var f: float = notes[idx]
		b[i] = (sin(TAU * f * t) * 0.55 + sin(TAU * f * 2.0 * t) * 0.22) * env * 0.48
	return _make_wav(b)


func _gen_bag_toggle() -> AudioStreamWAV:
	var b := _buf(0.10)
	var lp: float = 0.0
	var inv_n: float = 1.0 / float(b.size())
	for i in range(b.size()):
		var u: float = float(i) * inv_n
		var env: float = sin(u * PI)
		lp = lp * 0.72 + _n() * 0.28
		b[i] = (lp * 0.75 + sin(TAU * lerpf(280.0, 420.0, u) * float(i) / float(RATE)) * 0.25) * env * 0.38
	return _make_wav(b)


func _gen_ui_click() -> AudioStreamWAV:
	var b := _buf(0.05)
	var inv_n: float = 1.0 / float(b.size())
	for i in range(b.size()):
		var t: float = float(i) / float(RATE)
		var u: float = float(i) * inv_n
		var env: float = exp(-t * 95.0) * (1.0 - u * 0.3)
		b[i] = (sin(TAU * 920.0 * t) * 0.7 + _n() * 0.2) * env * 0.35
	return _make_wav(b)


func _gen_coin_sale() -> AudioStreamWAV:
	var b := _buf(0.32)
	var notes := [1318.5, 1760.0, 2637.0]
	for i in range(b.size()):
		var t: float = float(i) / float(RATE)
		var idx: int = mini(2, int(t / 0.065))
		var lt: float = t - float(idx) * 0.065
		var env: float = exp(-lt * 16.0) * (1.0 - t / 0.36)
		var f: float = notes[idx]
		b[i] = (sin(TAU * f * t) * 0.60 + sin(TAU * f * 2.0 * t) * 0.25) * env * 0.46
	return _make_wav(b)


func _gen_door_wood() -> AudioStreamWAV:
	var b := _buf(0.28)
	var ph: float = 0.0
	var lp: float = 0.0
	for i in range(b.size()):
		var t: float = float(i) / float(RATE)
		var u: float = t / 0.28
		var env: float = sin(u * PI)
		var f: float = lerpf(155.0, 95.0, u) + sin(TAU * 18.0 * t) * 14.0
		ph += TAU * f / float(RATE)
		lp = lp * 0.80 + _n() * 0.20
		b[i] = (sin(ph) * 0.45 + lp * 0.50) * env * 0.38
	return _make_wav(b)


func _gen_brew_bubble() -> AudioStreamWAV:
	var b := _buf(0.42)
	var ph: float = 0.0
	for i in range(b.size()):
		var t: float = float(i) / float(RATE)
		var seg: float = fmod(t, 0.10)
		var env: float = sin(clampf(seg / 0.10, 0.0, 1.0) * PI) * (1.0 - t / 0.46)
		var f: float = lerpf(290.0, 680.0, seg / 0.10)
		ph += TAU * f / float(RATE)
		b[i] = (sin(ph) * 0.62 + _n() * 0.12) * env * 0.40
	return _make_wav(b)


func _gen_customer_happy() -> AudioStreamWAV:
	var b := _buf(0.26)
	var notes := [659.25, 880.0, 1174.66]
	for i in range(b.size()):
		var t: float = float(i) / float(RATE)
		var idx: int = mini(2, int(t / 0.07))
		var lt: float = t - float(idx) * 0.07
		var env: float = exp(-lt * 14.0) * (1.0 - t / 0.30)
		b[i] = sin(TAU * notes[idx] * t) * env * 0.40
	return _make_wav(b)


func _gen_customer_angry() -> AudioStreamWAV:
	var b := _buf(0.28)
	var ph: float = 0.0
	for i in range(b.size()):
		var t: float = float(i) / float(RATE)
		var u: float = t / 0.28
		var env: float = (1.0 - u) * minf(1.0, u * 16.0)
		var f: float = lerpf(190.0, 96.0, u)
		ph += TAU * f / float(RATE)
		var saw: float = fmod(ph / TAU, 1.0) * 2.0 - 1.0
		b[i] = (saw * 0.45 + sin(ph) * 0.45) * env * 0.38
	return _make_wav(b)

func _exit_tree() -> void:
	for p in _players:
		if is_instance_valid(p):
			p.stop()
			p.stream = null
	_streams.clear()
