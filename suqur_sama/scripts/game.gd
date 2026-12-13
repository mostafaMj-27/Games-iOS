extends Node
## بيانات اللاعب: العملات، نجوم المهمات، الطيارات والتطويرات. تنحفظ في user://save.json

const SAVE_PATH := "user://save.json"
const MAX_UPGRADE := 5

var coins := 150
var stars: Array = [] # نجوم كل مهمة (0 = ما خلصها)
var reached := 0 # آخر مهمة مفتوحة
var owned: Array = ["saqr"]
var plane_id := "saqr"
var upgrades := {"speed": 0, "armor": 0, "missiles": 0}
var no_ads := false


var bench := false # قياس الأداء على الجوال عبر adb logcat (للتجربة فقط)
var lite_scale := 1.0
var lite := false # وضع خفيف: بدون ظلال وتوهّج، أرض أبسط، أشياء أقل
var high := false # اختيار اللاعب: رسوميات عالية (مثل الكمبيوتر) حتى على الجوال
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
	# كل اللعبة تنرسم بدقة ثابتة وتتكبّر للشاشة (شاشات الجوال الكبيرة تقتل الأداء)
	get_tree().root.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	lite_scale = 1.5 if high else 1.0 # العالي: ثري دي ~1080p
	vp.scaling_3d_scale = lite_scale
	vp.msaa_3d = Viewport.MSAA_2X if high else Viewport.MSAA_DISABLED
	Engine.max_fps = 60


func toggle_quality() -> void:
	high = not high
	save_game()
	apply_quality()


var _fps_t := 0.0


func _process(delta: float) -> void:
	if not (lite and bench):
		return
	_fps_t += delta
	if _fps_t >= 2.0: # سجل للقياس عبر adb logcat
		_fps_t = 0.0
		print("PERF fps=%d draw=%d prims=%d" % [Engine.get_frames_per_second(),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])


func load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	var d = JSON.parse_string(f.get_as_text())
	if typeof(d) != TYPE_DICTIONARY:
		return # ملف تالف: نبدأ من جديد بدل ما تطيح اللعبة
	coins = int(d.get("coins", coins))
	stars = d.get("stars", []).map(func(x): return int(x))
	reached = int(d.get("reached", 0))
	owned = d.get("owned", owned)
	plane_id = str(d.get("plane", plane_id))
	var up: Dictionary = d.get("upgrades", {})
	for k in upgrades:
		upgrades[k] = int(up.get(k, 0))
	no_ads = bool(d.get("no_ads", false))
	high = bool(d.get("high", false))


func save_game() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify({
		"coins": coins, "stars": stars, "reached": reached, "owned": owned,
		"plane": plane_id, "upgrades": upgrades, "no_ads": no_ads, "high": high,
	}))


# ---------- المهمات ----------
func stars_of(i: int) -> int:
	return stars[i] if i < stars.size() else 0


func is_unlocked(i: int) -> bool:
	return i <= reached and i < Data.mission_count()


func total_stars() -> int:
	var t := 0
	for s in stars:
		t += s
	return t


## يخلص مهمة. أول مرة: مكافأة المهمة كاملة وتنفتح اللي بعدها.
## إعادة: عملات بس على النجوم الزيادة. يرجع كم عملة أخذ.
func complete_mission(i: int, earned: int) -> int:
	var before := stars_of(i)
	while stars.size() <= i:
		stars.append(0)
	stars[i] = maxi(before, earned)
	var gain := 0
	if i >= reached:
		gain = int(Data.mission(i).reward) + (earned - 1) * 10
		reached = mini(i + 1, Data.mission_count())
	else:
		gain = maxi(0, earned - before) * Data.STAR_COINS
	coins += gain
	save_game()
	return gain


func add_coins(n: int) -> void:
	coins += n
	save_game()


# ---------- الطيارة والتطويرات ----------
func current_plane() -> Dictionary:
	return Data.plane(plane_id)


func upgrade_cost(kind: String) -> int:
	return 120 * (int(upgrades[kind]) + 1)


func buy_upgrade(kind: String) -> bool:
	if upgrades[kind] >= MAX_UPGRADE or coins < upgrade_cost(kind):
		return false
	coins -= upgrade_cost(kind)
	upgrades[kind] += 1
	save_game()
	return true


func buy_plane(id: String) -> bool:
	var p := Data.plane(id)
	if id in owned or coins < int(p.price):
		return false
	coins -= int(p.price)
	owned.append(id)
	plane_id = id
	save_game()
	return true


func select_plane(id: String) -> void:
	if id in owned:
		plane_id = id
		save_game()


## أرقام الطيارة الفعلية بعد التطويرات
func stats(p: Dictionary = {}) -> Dictionary:
	if p.is_empty():
		p = current_plane()
	return {
		"speed": 75.0 * float(p.speed) * (1.0 + 0.06 * upgrades.speed),
		"hp": float(p.armor) * (1.0 + 0.15 * upgrades.armor),
		"missiles": int(p.missiles) + int(upgrades.missiles),
		"turn": 1.15 * float(p.turn),
		"gun": float(p.gun),
		"stealth": bool(p.get("stealth", false)),
	}
