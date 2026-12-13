extends Node
## حالة اللاعب المحفوظة + إعدادات الجودة والحساسية وتخصيص أماكن الأزرار. ينحفظ في user://save.json

const SAVE_PATH := "user://save.json"

var reached := 0 # آخر مرحلة مفتوحة
var stars: Array = [] # نجوم كل مرحلة
var high := false # رسوميات عالية على الجوال
var fps_view := false # منظور أول (true) أو ثالث
var sens := 1.0 # حساسية اللمس / النظر العام
var ads_sens := 0.85 # حساسية التصويب (السكوب)
var hud_alpha := 0.88 # شفافية أزرار اللمس
var hud_layout := {} # أماكن وأحجام الأزرار المخصصة: id -> [nx, ny, scale]
var lite := false
var mobile := false


func _ready() -> void:
	load_game()
	mobile = OS.has_feature("mobile")
	apply_quality()


func apply_quality() -> void:
	var forced := "lite=1" in OS.get_cmdline_user_args()
	lite = (mobile or forced) and not high
	if not (mobile or forced):
		return
	var vp := get_viewport()
	get_tree().root.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	# في GL Compatibility (GLES3): content_scale_size هو الذي يضبط دقة الرندر الفعلية على أندرويد (بدل scaling_3d_scale)!
	get_tree().root.content_scale_size = Vector2i(1280, 720) if high else Vector2i(1152, 648)
	vp.msaa_3d = Viewport.MSAA_DISABLED
	RenderingServer.directional_shadow_atlas_set_size(1024 if high else 512, false)
	Engine.max_fps = 60


func load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if typeof(d) != TYPE_DICTIONARY:
		return
	reached = int(d.get("reached", 0))
	stars = d.get("stars", []).map(func(x): return int(x))
	high = bool(d.get("high", false))
	fps_view = bool(d.get("fps_view", false))
	sens = float(d.get("sens", 1.0))
	ads_sens = float(d.get("ads_sens", 0.85))
	hud_alpha = float(d.get("hud_alpha", 0.88))
	var hl = d.get("hud_layout", {})
	if typeof(hl) == TYPE_DICTIONARY:
		hud_layout = hl


func save_game() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify({
		"reached": reached, "stars": stars, "high": high, "fps_view": fps_view,
		"sens": sens, "ads_sens": ads_sens, "hud_alpha": hud_alpha, "hud_layout": hud_layout,
	}))


func complete(i: int, earned: int) -> void:
	while stars.size() <= i:
		stars.append(0)
	stars[i] = maxi(stars[i], earned)
	reached = maxi(reached, i + 1)
	save_game()
