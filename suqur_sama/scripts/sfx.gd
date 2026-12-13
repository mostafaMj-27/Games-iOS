class_name Sfx
extends RefCounted
## أصوات المعركة: تتولّد بالكود (بدون ملفات صوت). تنبني مرة وحدة وتنحفظ.
## الرشاش، إطلاق الصاروخ، هسهسة محرك الصاروخ، الانفجار، الشعلات، ضربة الطلقة.

const RATE := 22050
static var _cache := {}


static func _rand(i: int) -> float:
	# ضوضاء ثابتة (نفس الصوت كل مرة) بدون RandomNumberGenerator
	var x := sin(float(i) * 12.9898 + 78.233) * 43758.5453
	return (x - floor(x)) * 2.0 - 1.0


static func _wav(data: PackedFloat32Array, loop := false) -> AudioStreamWAV:
	var peak := 0.001
	for v in data:
		peak = maxf(peak, absf(v))
	var bytes := PackedByteArray()
	bytes.resize(data.size() * 2)
	for i in data.size():
		bytes.encode_s16(i * 2, int(clampf(data[i] / peak * 0.92, -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = bytes
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = data.size()
	return w


## طلقة رشاش: فرقعة حادة + ضربة منخفضة قصيرة
static func gun() -> AudioStreamWAV:
	if _cache.has("gun"):
		return _cache.gun
	var n := int(RATE * 0.13)
	var d := PackedFloat32Array()
	d.resize(n)
	var lp := 0.0
	var ph := 0.0
	for i in n:
		var t := float(i) / RATE
		var w := _rand(i)
		lp += 0.35 * (w - lp)
		ph += TAU * (110.0 - 300.0 * t) / RATE
		d[i] = (w * 0.5 + lp * 0.9) * exp(-t * 38.0) + sin(ph) * exp(-t * 26.0) * 0.9
	_cache.gun = _wav(d)
	return _cache.gun


## إطلاق صاروخ: دفّة انفصال + هدير/وشيش يعلى بعدين يبعد
static func launch() -> AudioStreamWAV:
	if _cache.has("launch"):
		return _cache.launch
	var n := int(RATE * 2.2)
	var d := PackedFloat32Array()
	d.resize(n)
	var lp := 0.0
	var lp2 := 0.0
	var ph := 0.0
	for i in n:
		var t := float(i) / RATE
		var w := _rand(i + 7000)
		var cut := lerpf(0.05, 0.35, minf(t / 0.35, 1.0)) * exp(-t * 0.5)
		lp += cut * (w - lp)
		lp2 += 0.02 * (w - lp2) # هدير منخفض
		var env := minf(t / 0.06, 1.0) * exp(-t * 1.3)
		ph += TAU * 70.0 / RATE
		var thunk := sin(ph) * exp(-t * 18.0) * 1.2
		d[i] = (lp * 1.6 + lp2 * 3.5) * env + thunk + w * 0.25 * exp(-t * 25.0)
	_cache.launch = _wav(d)
	return _cache.launch


## هسهسة محرك الصاروخ (تتكرر وهو طاير)
static func hiss() -> AudioStreamWAV:
	if _cache.has("hiss"):
		return _cache.hiss
	var n := RATE
	var d := PackedFloat32Array()
	d.resize(n)
	var lp := 0.0
	var lp2 := 0.0
	for i in n:
		var w := _rand(i + 20000)
		lp += 0.25 * (w - lp)
		lp2 += 0.03 * (w - lp2)
		var flick := 1.0 + 0.25 * sin(TAU * 23.0 * i / RATE)
		d[i] = (lp - lp2 * 0.5 + lp2 * 2.5) * flick
	# نخفي القفلة بين النهاية والبداية
	for i in 400:
		var k := float(i) / 400.0
		d[i] = d[i] * k + d[n - 400 + i] * (1.0 - k)
	_cache.hiss = _wav(d.slice(0, n - 400), true)
	return _cache.hiss


## انفجار: ضربة قوية + دوي منخفض طويل + طقطقة
static func boom() -> AudioStreamWAV:
	if _cache.has("boom"):
		return _cache.boom
	var n := int(RATE * 3.0)
	var d := PackedFloat32Array()
	d.resize(n)
	var brown := 0.0
	var lp := 0.0
	var lp3 := 0.0
	var crackle := 0.0
	var ph := 0.0
	for i in n:
		var t := float(i) / RATE
		var w := _rand(i + 40000)
		brown = clampf(brown + w * 0.04, -1.0, 1.0) * 0.998
		lp += 0.08 * (w - lp)
		lp3 += 0.4 * (w - lp3)
		ph += TAU * (55.0 - 25.0 * minf(t, 1.0)) / RATE
		var body := (brown * 2.2 + lp * 1.4) * minf(t / 0.004, 1.0) * exp(-t * 1.7)
		var crack := lp3 * exp(-t * 22.0) * 1.3
		var thump := sin(ph) * exp(-t * 4.0) * 1.1
		# طقطقة متفرقة في الذيل (حطام ونار)
		if _rand(i * 3 + 5) > 0.9985 - 0.002 * exp(-t * 1.5):
			crackle = 1.0
		crackle *= 0.93
		d[i] = body + crack + thump + crackle * _rand(i + 99) * 0.5 * exp(-t * 0.9)
	_cache.boom = _wav(d)
	return _cache.boom


## شعلة: "فشش" قصيرة
static func flare() -> AudioStreamWAV:
	if _cache.has("flare"):
		return _cache.flare
	var n := int(RATE * 0.35)
	var d := PackedFloat32Array()
	d.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		var w := _rand(i + 60000)
		lp += 0.5 * (w - lp)
		d[i] = (lp + w * 0.4) * minf(t / 0.01, 1.0) * exp(-t * 9.0) + sin(TAU * 140.0 * t) * exp(-t * 40.0)
	_cache.flare = _wav(d)
	return _cache.flare


## ضربة طلقة على معدن
static func hit() -> AudioStreamWAV:
	if _cache.has("hit"):
		return _cache.hit
	var n := int(RATE * 0.12)
	var d := PackedFloat32Array()
	d.resize(n)
	for i in n:
		var t := float(i) / RATE
		d[i] = _rand(i + 80000) * exp(-t * 60.0) + sin(TAU * 1650.0 * t) * exp(-t * 35.0) * 0.5 + sin(TAU * 2400.0 * t) * exp(-t * 50.0) * 0.3
	_cache.hit = _wav(d)
	return _cache.hit


## يشغّل صوت. pos = null: صوت قريب (اللاعب نفسه)، غير كذا صوت في مكان ثلاثي الأبعاد
static func play(parent: Node, stream: AudioStream, pos = null, vol := 0.0, pitch := 1.0, unit := 40.0) -> Node:
	if parent == null or not parent.is_inside_tree():
		return null
	var p: Node
	if pos == null:
		var a := AudioStreamPlayer.new()
		a.stream = stream
		a.volume_db = vol
		a.pitch_scale = pitch
		parent.add_child(a)
		a.finished.connect(a.queue_free)
		a.play()
		p = a
	else:
		var a := AudioStreamPlayer3D.new()
		a.stream = stream
		a.volume_db = vol
		a.pitch_scale = pitch
		a.unit_size = unit
		a.max_distance = 4000.0
		a.max_db = 6.0
		parent.add_child(a)
		a.global_position = pos
		a.finished.connect(a.queue_free)
		a.play()
		p = a
	return p


## انفجار بصوت يتأخر حسب البعد (الصوت أبطأ من الضوء: 343 م/ث)
static func explosion(parent: Node, pos: Vector3, size: float) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var cam := parent.get_viewport().get_camera_3d()
	var delay := 0.0
	if cam:
		delay = minf(cam.global_position.distance_to(pos) / 343.0, 1.2)
	var vol := lerpf(-6.0, 6.0, clampf(size / 2.0, 0.0, 1.0))
	var pitch := lerpf(1.35, 0.75, clampf(size / 2.4, 0.0, 1.0)) # الكبير أثقل
	var go := func():
		if is_instance_valid(parent) and parent.is_inside_tree():
			play(parent, boom(), pos, vol, pitch * randf_range(0.94, 1.06), 60.0 + 60.0 * size)
	if delay < 0.05:
		go.call()
	else:
		parent.get_tree().create_timer(delay).timeout.connect(go)
