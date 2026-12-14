class_name SpySfx
extends Node

const RATE := 22050

var _streams: Dictionary = {}
var _rain_player: AudioStreamPlayer
var _heartbeat_player: AudioStreamPlayer
var _pool: Array[AudioStreamPlayer] = []
var _pool_idx: int = 0

func _ready() -> void:
	_build_all_sounds()
	for i in range(10):
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)

	_rain_player = AudioStreamPlayer.new()
	_rain_player.stream = _streams["rain"]
	_rain_player.volume_db = -16.0
	add_child(_rain_player)

	_heartbeat_player = AudioStreamPlayer.new()
	_heartbeat_player.stream = _streams["heartbeat"]
	_heartbeat_player.volume_db = -18.0
	add_child(_heartbeat_player)

func start_rain(enabled: bool = true) -> void:
	if not _rain_player:
		return
	if enabled:
		if not _rain_player.playing:
			_rain_player.play()
	else:
		_rain_player.stop()

func set_tension(level: float) -> void:
	# level: 0.0 (هادئ) إلى 1.0 (خطر شديد)
	if not _heartbeat_player:
		return
	if level > 0.35:
		_heartbeat_player.volume_db = lerpf(-26.0, -7.0, (level - 0.35) / 0.65)
		_heartbeat_player.pitch_scale = lerpf(0.95, 1.38, level)
		if not _heartbeat_player.playing:
			_heartbeat_player.play()
	else:
		if _heartbeat_player.playing:
			_heartbeat_player.stop()

func play(sound_name: String, vol_db: float = -4.0, pitch: float = 1.0) -> void:
	if not _streams.has(sound_name):
		return
	var p := _pool[_pool_idx]
	_pool_idx = (_pool_idx + 1) % _pool.size()
	p.stream = _streams[sound_name]
	var gain := linear_to_db(maxf(0.001, Game.master_volume))
	p.volume_db = vol_db + gain
	p.pitch_scale = pitch * randf_range(0.96, 1.04)
	p.play()

func _make_wav(samples: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = samples.size()
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in range(samples.size()):
		var v := clampi(int(samples[i] * 32767.0), -32768, 32767)
		bytes[i * 2] = v & 0xFF
		bytes[i * 2 + 1] = (v >> 8) & 0xFF
	wav.data = bytes
	return wav

func _build_all_sounds() -> void:
	# 1. صوت المطر الليلي (Loop 3 ثوانٍ بمرشح ناعم)
	var rain_n := RATE * 3
	var rain := PackedFloat32Array()
	rain.resize(rain_n)
	var lp := 0.0
	var lp2 := 0.0
	for i in range(rain_n):
		var white := randf_range(-1.0, 1.0)
		lp = lp * 0.84 + white * 0.16
		lp2 = lp2 * 0.94 + lp * 0.06
		var drop := 0.0
		if (i % 137) == 0:
			drop = randf_range(-0.18, 0.18)
		rain[i] = clampf((lp * 0.45 + lp2 * 0.35 + drop) * 0.55, -1.0, 1.0)
	_streams["rain"] = _make_wav(rain, true)

	# 2. نبض قلب متوتر (Loop 0.9 ثانية)
	var hb_n := int(RATE * 0.9)
	var hb := PackedFloat32Array()
	hb.resize(hb_n)
	for i in range(hb_n):
		var t := float(i) / float(RATE)
		var s := 0.0
		if t < 0.14:
			var env := sin((t / 0.14) * PI)
			s += sin(t * TAU * 56.0) * env * 0.75
		elif t > 0.22 and t < 0.34:
			var env2 := sin(((t - 0.22) / 0.12) * PI)
			s += sin((t - 0.22) * TAU * 48.0) * env2 * 0.52
		hb[i] = s
	_streams["heartbeat"] = _make_wav(hb, true)

	# 3. كاتم صوت واقعي (طقطقة سحب + هواء مكتوم سريع)
	var sup_n := int(RATE * 0.18)
	var sup := PackedFloat32Array()
	sup.resize(sup_n)
	var slp := 0.0
	for i in range(sup_n):
		var t := float(i) / float(RATE)
		var env := exp(-t * 36.0)
		var click := sin(t * TAU * 920.0) * exp(-t * 95.0) * 0.35
		var thump := sin(t * TAU * 145.0) * exp(-t * 48.0) * 0.48
		slp = slp * 0.55 + randf_range(-1.0, 1.0) * 0.45
		sup[i] = clampf((slp * env * 0.65 + click + thump), -1.0, 1.0)
	_streams["silenced_shot"] = _make_wav(sup)

	# 4. طلق ناري عادي (حارس)
	var gun_n := int(RATE * 0.32)
	var gun := PackedFloat32Array()
	gun.resize(gun_n)
	var glp := 0.0
	for i in range(gun_n):
		var t := float(i) / float(RATE)
		var env := exp(-t * 16.0)
		glp = glp * 0.35 + randf_range(-1.0, 1.0) * 0.65
		var boom := sin(t * TAU * 95.0) * exp(-t * 24.0) * 0.6
		gun[i] = clampf((glp * env * 0.85 + boom), -1.0, 1.0)
	_streams["guard_shot"] = _make_wav(gun)

	# 5. خطوة على أسفلت مبلل
	var step_n := int(RATE * 0.11)
	var step := PackedFloat32Array()
	step.resize(step_n)
	var stlp := 0.0
	for i in range(step_n):
		var t := float(i) / float(RATE)
		var env := sin(minf(1.0, t / 0.11) * PI) * exp(-t * 22.0)
		stlp = stlp * 0.72 + randf_range(-1.0, 1.0) * 0.28
		step[i] = clampf((stlp * 0.65 + sin(t * TAU * 110.0) * 0.25) * env, -1.0, 1.0)
	_streams["step"] = _make_wav(step)

	# 6. إخضاع صامت
	var tk_n := int(RATE * 0.26)
	var tk := PackedFloat32Array()
	tk.resize(tk_n)
	var tlp := 0.0
	for i in range(tk_n):
		var t := float(i) / float(RATE)
		var env := exp(-t * 14.0)
		tlp = tlp * 0.82 + randf_range(-1.0, 1.0) * 0.18
		tk[i] = clampf((tlp * 0.5 + sin(t * TAU * 72.0) * 0.55) * env, -1.0, 1.0)
	_streams["takedown"] = _make_wav(tk)

	# 7. رنين عملة معدنية لتشتيت الحارس
	var coin_n := int(RATE * 0.28)
	var coin := PackedFloat32Array()
	coin.resize(coin_n)
	for i in range(coin_n):
		var t := float(i) / float(RATE)
		var env := exp(-t * 18.0)
		var s := sin(t * TAU * 3150.0) * 0.35 + sin(t * TAU * 4720.0) * 0.25
		coin[i] = clampf(s * env, -1.0, 1.0)
	_streams["coin"] = _make_wav(coin)

	# 8. جهاز تشويش الكاميرا (Jammer)
	var jam_n := int(RATE * 0.36)
	var jam := PackedFloat32Array()
	jam.resize(jam_n)
	for i in range(jam_n):
		var t := float(i) / float(RATE)
		var freq := lerpf(1400.0, 320.0, t / 0.36)
		var env := exp(-t * 6.0)
		jam[i] = clampf((sin(t * TAU * freq) * 0.4 + randf_range(-0.18, 0.18)) * env, -1.0, 1.0)
	_streams["jammer"] = _make_wav(jam)

	# 9. إشارة راديو / هاتف مشفّر / RFID
	var beep_n := int(RATE * 0.14)
	var beep := PackedFloat32Array()
	beep.resize(beep_n)
	for i in range(beep_n):
		var t := float(i) / float(RATE)
		var env := sin((t / 0.14) * PI)
		beep[i] = sin(t * TAU * 1240.0) * env * 0.32
	_streams["radio"] = _make_wav(beep)

	var rfid_n := int(RATE * 0.12)
	var rfid := PackedFloat32Array()
	rfid.resize(rfid_n)
	for i in range(rfid_n):
		var t := float(i) / float(RATE)
		var env := sin((t / 0.12) * PI)
		rfid[i] = sin(t * TAU * 1880.0) * env * 0.26
	_streams["rfid"] = _make_wav(rfid)

	# 10. صوت إنذار كشف
	var al_n := int(RATE * 0.45)
	var al := PackedFloat32Array()
	al.resize(al_n)
	for i in range(al_n):
		var t := float(i) / float(RATE)
		var f := 660.0 if int(t * 10.0) % 2 == 0 else 490.0
		var env := exp(-t * 3.5)
		al[i] = sin(t * TAU * f) * env * 0.45
	_streams["alert"] = _make_wav(al)

	# 11. إعادة تعبئة / ضمادة
	var rel_n := int(RATE * 0.22)
	var rel := PackedFloat32Array()
	rel.resize(rel_n)
	for i in range(rel_n):
		var t := float(i) / float(RATE)
		var s := 0.0
		if t < 0.07:
			s = sin(t * TAU * 780.0) * exp(-t * 45.0) * 0.4
		elif t > 0.12:
			s = sin((t - 0.12) * TAU * 1120.0) * exp(-(t - 0.12) * 45.0) * 0.45
		rel[i] = s
	_streams["reload"] = _make_wav(rel)
