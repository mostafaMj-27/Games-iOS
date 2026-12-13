class_name Terrain
extends RefCounted
## أرض ثري دي حقيقية من الضوضاء (noise): كثبان، جبال، جزر... حسب المنطقة.
## نفس الدالة تبني الشكل وتحسب الارتفاع وقت اللعب (للاصطدام والشاحنات).

const SIZE := 6400.0
const GRID := 300 # عدد المربعات في كل ضلع (~21 متر للمربع)

var kind := "desert"
var avoid: Array = [] # أماكن الأهداف: الأرض حولها مستوية
var base := 0.0 # ارتفاع الأرض المستوية
var blocks: Array = [] # المباني [القاعدة، العرض، الارتفاع، العمق] للاصطدام
var _grid := PackedFloat32Array() # ارتفاعات الشبكة المرسومة (عشان الأشياء تقعد على الأرض المرسومة بالضبط)
var _gn := 0
var _gstep := 1.0
var _n1 := FastNoiseLite.new()
var _n2 := FastNoiseLite.new()
var _warp := FastNoiseLite.new()


func _init(zone_kind: String, avoid_points: Array, seed_value: int) -> void:
	kind = zone_kind
	avoid = avoid_points
	_n1.seed = seed_value
	_n2.seed = seed_value + 11
	_warp.seed = seed_value + 23
	_warp.frequency = 0.0012
	match kind:
		"desert":
			_n1.noise_type = FastNoiseLite.TYPE_PERLIN
			_n1.fractal_type = FastNoiseLite.FRACTAL_RIDGED
			_n1.frequency = 0.0032
			_n1.fractal_octaves = 3
			_n2.frequency = 0.0007
		"mountains":
			_n1.noise_type = FastNoiseLite.TYPE_PERLIN
			_n1.fractal_type = FastNoiseLite.FRACTAL_RIDGED
			_n1.frequency = 0.0011
			_n1.fractal_octaves = 6
			_n2.frequency = 0.0005
		"coast":
			_n1.frequency = 0.0016
			_n1.fractal_octaves = 5
			_n2.frequency = 0.0004
			base = 3.0
		"snow":
			_n1.noise_type = FastNoiseLite.TYPE_PERLIN
			_n1.fractal_type = FastNoiseLite.FRACTAL_RIDGED
			_n1.frequency = 0.0014
			_n1.fractal_octaves = 5
			_n2.frequency = 0.0006
		"ocean":
			_n1.frequency = 0.0018
			_n1.fractal_octaves = 5
			_n2.frequency = 0.0005
			base = 3.0
		"canyon":
			_n1.noise_type = FastNoiseLite.TYPE_PERLIN
			_n1.frequency = 0.0019
			_n1.fractal_octaves = 3
			_n2.frequency = 0.0011
		"storm":
			_n1.noise_type = FastNoiseLite.TYPE_CELLULAR
			_n1.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
			_n1.frequency = 0.0022
			_n1.fractal_octaves = 3
			_n2.frequency = 0.0009
		_:
			_n1.frequency = 0.001
			_n2.frequency = 0.0005


## الارتفاع الطبيعي قبل تسوية أماكن الأهداف
func _raw(x: float, z: float) -> float:
	var d := Vector2(x, z + 150).length() # البعد عن وسط المهمة
	match kind:
		"desert":
			# كثبان طويلة باتجاه الريح + تموج كبير
			var wx := x + _warp.get_noise_2d(x, z) * 160.0
			var dunes := _n1.get_noise_2d(wx * 0.55, z) * 0.5 + 0.5
			return dunes * dunes * 115.0 + (_n2.get_noise_2d(x, z) * 0.5 + 0.5) * 55.0
		"mountains":
			var wx := x + _warp.get_noise_2d(x, z) * 300.0
			var wz := z + _warp.get_noise_2d(z, x) * 300.0
			var r := _n1.get_noise_2d(wx, wz) * 0.5 + 0.5
			var h := pow(r, 2.2) * 340.0 + (_n2.get_noise_2d(x, z) * 0.5 + 0.5) * 80.0
			return h * lerpf(0.35, 1.0, smoothstep(300.0, 1400.0, d)) # الوادي في الوسط أوطى
		"coast":
			var h := _n1.get_noise_2d(x, z) * 90.0 + _n2.get_noise_2d(x, z) * 70.0 - 25.0
			return maxf(h, -30.0)
		"snow":
			var wx := x + _warp.get_noise_2d(x, z) * 220.0
			var r := _n1.get_noise_2d(wx, z) * 0.5 + 0.5
			var h := pow(r, 2.2) * 200.0 + (_n2.get_noise_2d(x, z) * 0.5 + 0.5) * 50.0
			return h * lerpf(0.35, 1.0, smoothstep(300.0, 1500.0, d))
		"ocean":
			# بحر مفتوح بجزر صغيرة متفرقة
			var h := _n1.get_noise_2d(x, z) * 70.0 + _n2.get_noise_2d(x, z) * 60.0 - 48.0
			return maxf(h, -35.0)
		"canyon":
			# هضاب بمدرّجات (طبقات صخر) وأودية عميقة بينها
			var wx := x + _warp.get_noise_2d(x, z) * 120.0
			var c := _n1.get_noise_2d(wx, z)
			var mesa := smoothstep(-0.04, 0.08, c) * 170.0
			var step: float = floor(mesa / 28.0) * 28.0
			mesa = lerpf(mesa, step, 0.65) # طبقات
			return mesa + (_n2.get_noise_2d(x, z) * 0.5 + 0.5) * 30.0
		"storm":
			var c := _n1.get_noise_2d(x, z)
			var mesa := smoothstep(-0.05, 0.25, c) * 120.0 # صخور مسطحة الرأس
			return mesa + (_n2.get_noise_2d(x, z) * 0.5 + 0.5) * 35.0
		_:
			# المدينة: مستوية مع تلال بعيدة
			return smoothstep(1500.0, 2600.0, d) * (_n2.get_noise_2d(x, z) * 0.5 + 0.5) * 300.0


## ارتفاع الأرض عند نقطة (مع تسوية حول الأهداف)
func height(x: float, z: float) -> float:
	var h := _raw(x, z)
	var flat := 1.0
	for a in avoid:
		var dd := Vector2(x - a.x, z - a.z).length()
		if dd < 160.0:
			flat = minf(flat, smoothstep(55.0, 160.0, dd))
	return lerpf(base, h, flat)


## size/grid: مقاس الشبكة. drop: ننزل الأرض البعيدة شوي عشان ما تطلع فوق القريبة
func build_mesh(size := SIZE, grid := GRID, drop := 0.0) -> ArrayMesh:
	var n := grid + 1
	var step := size / grid
	var half := size / 2.0
	var hs := PackedFloat32Array()
	hs.resize(n * n)
	for j in n:
		for i in n:
			var x := i * step - half
			var z := j * step - half
			var d := maxf(absf(x), absf(z))
			var inside := d < SIZE / 2.0 - step
			# البعيدة أعلى شوي كل ما بعدت (جبال الأفق)، وداخل حدود القريبة نخليها تحتها
			var fac := 1.0 if drop == 0.0 else lerpf(1.0, 1.7, smoothstep(SIZE / 2.0, SIZE / 2.0 + 2500.0, d))
			var deep := d < SIZE / 2.0 - step * 2.0 # تحت الأرض القريبة تماماً: ننزلها بعيد عشان ما تغطي الأماكن المسوّاة
			hs[j * n + i] = height(x, z) * fac + drop * (100.0 if deep else (6.0 if inside else 1.0))
	if drop == 0.0:
		_grid = hs
		_gn = n
		_gstep = step
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	verts.resize(n * n)
	norms.resize(n * n)
	for j in n:
		for i in n:
			var h := hs[j * n + i]
			verts[j * n + i] = Vector3(i * step - half, h, j * step - half)
			var hl := hs[j * n + maxi(i - 1, 0)]
			var hr := hs[j * n + mini(i + 1, n - 1)]
			var hd := hs[maxi(j - 1, 0) * n + i]
			var hu := hs[mini(j + 1, n - 1) * n + i]
			norms[j * n + i] = Vector3(hl - hr, 2.0 * step, hd - hu).normalized()
	var idx := PackedInt32Array()
	idx.resize(grid * grid * 6)
	var k := 0
	for j in grid:
		for i in grid:
			var a := j * n + i
			idx[k] = a; idx[k + 1] = a + 1; idx[k + 2] = a + n
			idx[k + 3] = a + 1; idx[k + 4] = a + n + 1; idx[k + 5] = a + n
			k += 6
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return mesh


## ارتفاع سطح الأرض المرسوم (نفس مثلثات الشبكة) — الأدق للأشياء اللي تقعد على الأرض
func surface(x: float, z: float) -> float:
	if _gn == 0:
		return height(x, z)
	var fx := (x + SIZE / 2.0) / _gstep
	var fz := (z + SIZE / 2.0) / _gstep
	if fx < 0.0 or fz < 0.0 or fx >= _gn - 1 or fz >= _gn - 1:
		return height(x, z)
	var i := int(fx)
	var j := int(fz)
	var u := fx - i
	var v := fz - j
	var a := j * _gn + i
	var h00 := _grid[a]
	var h10 := _grid[a + 1]
	var h01 := _grid[a + _gn]
	var h11 := _grid[a + _gn + 1]
	if u + v <= 1.0:
		return h00 + (h10 - h00) * u + (h01 - h00) * v
	return h11 + (h01 - h11) * (1.0 - u) + (h10 - h11) * (1.0 - v)
