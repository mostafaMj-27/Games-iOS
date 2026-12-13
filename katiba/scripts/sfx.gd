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


## طلقة بندقية قريبة: فرقعة أسرع من الصوت + ضربة صدر قوية + صدى ميداني واقعي
static func rifle() -> AudioStreamWAV:
	if _cache.has("rifle"):
		return _cache.rifle
	var n := int(RATE * 0.42)
	var d := PackedFloat32Array()
	d.resize(n)
	var lp := 0.0
	var lp2 := 0.0
	var ph := 0.0
	for i in n:
		var t := float(i) / RATE
		var w := _rand(i + 3000)
		lp += 0.28 * (w - lp)
		lp2 += 0.045 * (w - lp2)
		ph += TAU * maxf(48.0, 135.0 - 420.0 * t) / RATE
		var snap := w * exp(-t * 210.0) * 0.78
		var mech := sin(TAU * 1850.0 * t) * exp(-t * 140.0) * 0.22
		var body := lp * exp(-t * 28.0) * 1.25
		var punch := sin(ph) * exp(-t * 24.0) * 0.95
		var tail := lp2 * exp(-t * 6.8) * 1.35
		d[i] = snap + mech + body + punch + tail
	_cache.rifle = _wav(d)
	return _cache.rifle


## فك وإخراج المخزن الفارغ (نقرة زر الفك + انزلاق معدني سريع)
static func mag_out() -> AudioStreamWAV:
	if _cache.has("mag_out"):
		return _cache.mag_out
	var n := int(RATE * 0.18)
	var d := PackedFloat32Array()
	d.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		var w := _rand(i + 11200)
		lp += 0.32 * (w - lp)
		var click := (w * 0.6 + sin(TAU * 2200.0 * t) * 0.5) * exp(-t * 160.0)
		var slide := lp * clampf(t / 0.03, 0.0, 1.0) * exp(-maxf(0.0, t - 0.02) * 26.0) * 0.55
		d[i] = click + slide
	_cache.mag_out = _wav(d)
	return _cache.mag_out


## سقوط وارتداد المخزن الفارغ على الأرض (طقطقتان معدنية/بلاستيكية متتاليتان)
static func mag_drop() -> AudioStreamWAV:
	if _cache.has("mag_drop"):
		return _cache.mag_drop
	var n := int(RATE * 0.30)
	var d := PackedFloat32Array()
	d.resize(n)
	for i in n:
		var t := float(i) / RATE
		var w := _rand(i + 15400)
		var b1 := (w * 0.5 + sin(TAU * 620.0 * t) * 0.6 + sin(TAU * 1480.0 * t) * 0.35) * exp(-t * 58.0)
		var t2 := maxf(0.0, t - 0.115)
		var b2 := (w * 0.4 + sin(TAU * 710.0 * t2) * 0.45 + sin(TAU * 1620.0 * t2) * 0.25) * (exp(-t2 * 75.0) if t >= 0.115 else 0.0) * 0.55
		d[i] = b1 + b2
	_cache.mag_drop = _wav(d)
	return _cache.mag_drop


## تركيب وطرق المخزن الجديد داخل بيت المخزن (CLACK معدني ثقيل ومقنع!)
static func mag_in() -> AudioStreamWAV:
	if _cache.has("mag_in"):
		return _cache.mag_in
	var n := int(RATE * 0.16)
	var d := PackedFloat32Array()
	d.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		var w := _rand(i + 18900)
		lp += 0.22 * (w - lp)
		var thump := sin(TAU * 145.0 * t) * exp(-t * 42.0) * 0.95
		var t2 := maxf(0.0, t - 0.032)
		var lock := (w * 0.7 + sin(TAU * 1950.0 * t2) * 0.55 + sin(TAU * 3100.0 * t2) * 0.3) * (exp(-t2 * 130.0) if t >= 0.032 else 0.0)
		d[i] = thump + lp * exp(-t * 48.0) * 0.7 + lock
	_cache.mag_in = _wav(d)
	return _cache.mag_in


## سحب وإطلاق ذراع الترباس / المزلاج (CHICK-CHACK معدني حاد!)
static func bolt_rack() -> AudioStreamWAV:
	if _cache.has("bolt_rack"):
		return _cache.bolt_rack
	var n := int(RATE * 0.24)
	var d := PackedFloat32Array()
	d.resize(n)
	for i in n:
		var t := float(i) / RATE
		var w := _rand(i + 23100)
		var pull := (w * 0.5 + sin(TAU * 2400.0 * t) * 0.45 + sin(TAU * 3800.0 * t) * 0.25) * exp(-t * 72.0)
		var t2 := maxf(0.0, t - 0.095)
		var snap := (w * 0.75 + sin(TAU * 1750.0 * t2) * 0.65 + sin(TAU * 2900.0 * t2) * 0.35 + sin(TAU * 210.0 * t2) * 0.5) * (exp(-t2 * 95.0) if t >= 0.095 else 0.0)
		d[i] = pull * 0.8 + snap
	_cache.bolt_rack = _wav(d)
	return _cache.bolt_rack


## صوت خطوة حذاء عسكري على التراب والحصى (أكثر واقعية من الضربة المكتومة)
static func step() -> AudioStreamWAV:
	if _cache.has("step"):
		return _cache.step
	var n := int(RATE * 0.14)
	var d := PackedFloat32Array()
	d.resize(n)
	var lp := 0.0
	var hp_prev := 0.0
	for i in n:
		var t := float(i) / RATE
		var w := _rand(i + 31700)
		lp += 0.14 * (w - lp)
		var grit := w - hp_prev
		hp_prev = w * 0.7
		var heel := sin(TAU * 78.0 * t) * exp(-t * 36.0) * 0.65
		var crunch := (lp * 0.9 + grit * 0.45) * minf(t / 0.012, 1.0) * exp(-t * 28.0)
		d[i] = heel + crunch
	_cache.step = _wav(d)
	return _cache.step


## صفير رصاصة أسرع من الصوت تمر بجانب رأسك!
static func whiz() -> AudioStreamWAV:
	if _cache.has("whiz"):
		return _cache.whiz
	var n := int(RATE * 0.22)
	var d := PackedFloat32Array()
	d.resize(n)
	var ph := 0.0
	for i in n:
		var t := float(i) / RATE
		var w := _rand(i + 44100)
		var freq := lerpf(3200.0, 520.0, clampf(t / 0.22, 0.0, 1.0))
		ph += TAU * freq / RATE
		var env := sin(clampf(t / 0.22, 0.0, 1.0) * PI)
		var crack := w * exp(-absf(t - 0.05) * 95.0) * 0.75
		d[i] = (sin(ph) * 0.35 + w * 0.25) * env + crack
	_cache.whiz = _wav(d)
	return _cache.whiz


## طلقة بعيدة (الأعداء): مكتومة وذيلها أطول
static func far_gun() -> AudioStreamWAV:
	if _cache.has("far"):
		return _cache.far
	var n := int(RATE * 0.45)
	var d := PackedFloat32Array()
	d.resize(n)
	var lp := 0.0
	var lp2 := 0.0
	for i in n:
		var t := float(i) / RATE
		var w := _rand(i + 9000)
		lp += 0.08 * (w - lp)
		lp2 += 0.03 * (w - lp2)
		d[i] = lp * exp(-t * 26.0) * 1.2 + lp2 * exp(-t * 6.0) * 1.6 + sin(TAU * 60.0 * t) * exp(-t * 18.0) * 0.4
	_cache.far = _wav(d)
	return _cache.far


## نقرة معدنية خفيفة (تعبئة، علامة إصابة، التقاط)
static func tick() -> AudioStreamWAV:
	if _cache.has("tick"):
		return _cache.tick
	var n := int(RATE * 0.05)
	var d := PackedFloat32Array()
	d.resize(n)
	for i in n:
		var t := float(i) / RATE
		d[i] = _rand(i + 5000) * exp(-t * 220.0) * 0.6 + sin(TAU * 900.0 * t) * exp(-t * 90.0) * 0.5
	_cache.tick = _wav(d)
	return _cache.tick


## ضربة مكتومة لما تنصاب
static func thud() -> AudioStreamWAV:
	if _cache.has("thud"):
		return _cache.thud
	var n := int(RATE * 0.18)
	var d := PackedFloat32Array()
	d.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		lp += 0.06 * (_rand(i + 7000) - lp)
		d[i] = lp * exp(-t * 25.0) + sin(TAU * 85.0 * t) * exp(-t * 20.0) * 0.8
	_cache.thud = _wav(d)
	return _cache.thud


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
