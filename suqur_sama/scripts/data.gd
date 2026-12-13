class_name Data
## بيانات اللعبة الثابتة: الطيارات والمناطق والمهمات.
## الطيارات مستوحاة من أصناف الطيارات الحديثة بس بأسماء وأشكال من عندنا.

const PLANES := [
	{
		"id": "saqr", "name": "صقر", "price": 0,
		"speed": 1.0, "armor": 100, "missiles": 2, "turn": 1.0, "gun": 1.0,
		"body": Color(0.56, 0.6, 0.63), "accent": Color(0.9, 0.68, 0.2), "shape": "single",
		"about": "مقاتلة خفيفة بمحرك واحد، مثل أغلب مقاتلات الجيل الرابع: خفيفة وسهلة المناورة وتنفع لكل المهمات.",
	},
	{
		"id": "shaheen", "name": "شاهين", "price": 1500,
		"speed": 1.25, "armor": 90, "missiles": 3, "turn": 0.95, "gun": 1.0,
		"body": Color(0.45, 0.5, 0.58), "accent": Color(0.25, 0.6, 0.95), "shape": "twin",
		"about": "اعتراضية بمحركين وذيلين، مصممة للسرعة العالية والصعود السريع عشان تلحق طيارات العدو قبل ما توصل.",
	},
	{
		"id": "oqab", "name": "عُقاب", "price": 3000,
		"speed": 0.85, "armor": 180, "missiles": 4, "turn": 0.85, "gun": 1.7,
		"body": Color(0.4, 0.47, 0.35), "accent": Color(0.92, 0.32, 0.2), "shape": "attack",
		"about": "طيارة هجوم أرضي مدرّعة: أبطأ من غيرها بس تتحمّل الضرب، ومدفعها الثقيل يكسّر الرادارات والمنصات.",
	},
	{
		"id": "nasr", "name": "نسر الليل", "price": 6000,
		"speed": 1.12, "armor": 110, "missiles": 4, "turn": 1.05, "gun": 1.1, "stealth": true,
		"body": Color(0.2, 0.22, 0.26), "accent": Color(0.62, 0.3, 0.9), "shape": "stealth",
		"about": "شبحية بزوايا حادة: شكلها يشتت موجات الرادار، فصواريخ الدفاع الجوي تتأخر لين تقفل عليها.",
	},
]

const ZONES := [
	{
		"name": "الصحراء", "ground": Color(0.86, 0.72, 0.47), "hill": Color(0.8, 0.6, 0.36),
		"sky_top": Color(0.22, 0.48, 0.85), "sky_horizon": Color(0.96, 0.86, 0.7), "fog": Color(0.96, 0.88, 0.74),
		"fog_density": 0.0008, "light": 1.25, "kind": "desert",
	},
	{
		"name": "الجبال", "ground": Color(0.42, 0.52, 0.33), "hill": Color(0.5, 0.45, 0.4),
		"sky_top": Color(0.3, 0.5, 0.8), "sky_horizon": Color(0.8, 0.86, 0.9), "fog": Color(0.78, 0.84, 0.9),
		"fog_density": 0.001, "light": 1.1, "kind": "mountains",
	},
	{
		"name": "الساحل", "ground": Color(0.12, 0.42, 0.62), "hill": Color(0.9, 0.8, 0.58),
		"sky_top": Color(0.2, 0.5, 0.9), "sky_horizon": Color(0.8, 0.9, 0.97), "fog": Color(0.8, 0.9, 0.96),
		"fog_density": 0.0008, "light": 1.2, "kind": "coast",
	},
	{
		"name": "المدينة ليلاً", "ground": Color(0.1, 0.11, 0.15), "hill": Color(0.2, 0.22, 0.3),
		"sky_top": Color(0.03, 0.04, 0.12), "sky_horizon": Color(0.18, 0.15, 0.3), "fog": Color(0.1, 0.1, 0.2),
		"fog_density": 0.0012, "light": 0.35, "kind": "city",
	},
	{
		"name": "العاصفة", "ground": Color(0.55, 0.47, 0.38), "hill": Color(0.45, 0.38, 0.32),
		"sky_top": Color(0.4, 0.38, 0.36), "sky_horizon": Color(0.7, 0.6, 0.5), "fog": Color(0.66, 0.57, 0.47),
		"fog_density": 0.0028, "light": 0.8, "kind": "storm",
	},
	{
		"name": "الثلوج", "ground": Color(0.9, 0.93, 0.97), "hill": Color(0.8, 0.84, 0.9),
		"sky_top": Color(0.35, 0.55, 0.85), "sky_horizon": Color(0.85, 0.9, 0.97), "fog": Color(0.86, 0.9, 0.96),
		"fog_density": 0.0011, "light": 1.15, "kind": "snow",
	},
	{
		"name": "البحر", "ground": Color(0.1, 0.35, 0.55), "hill": Color(0.85, 0.78, 0.6),
		"sky_top": Color(0.2, 0.45, 0.85), "sky_horizon": Color(0.8, 0.88, 0.95), "fog": Color(0.78, 0.86, 0.94),
		"fog_density": 0.0007, "light": 1.2, "kind": "ocean",
	},
	{
		"name": "الوادي الأحمر", "ground": Color(0.7, 0.42, 0.28), "hill": Color(0.6, 0.35, 0.22),
		"sky_top": Color(0.3, 0.45, 0.75), "sky_horizon": Color(0.95, 0.75, 0.55), "fog": Color(0.92, 0.72, 0.55),
		"fog_density": 0.0009, "light": 1.15, "kind": "canyon",
	},
]

## خطط المناطق الجديدة (من المنطقة 6): كل مهمة بأهدافها
## hangars = ملاجئ طيارات، parked = طيارات واقفة في المطار، ships = سفن حربية
const PLANS := {
	5: [
		{"title": "مطار الثلج", "hangars": 3, "parked": 4},
		{"title": "رادارات القمم", "radars": 3, "sams": 2},
		{"title": "صراع فوق الثلج", "fighters": 6},
		{"title": "قافلة الجليد", "trucks": 6, "sams": 2},
		{"title": "المطار المحصّن", "hangars": 3, "parked": 4, "sams": 2},
		{"title": "عاصفة جوية", "fighters": 5, "bombers": 2},
		{"title": "حزام الصواريخ", "sams": 4, "radars": 2},
		{"title": "قلعة الشمال", "boss": true, "fighters": 4, "sams": 3},
	],
	6: [
		{"title": "دورية بحرية", "ships": 2},
		{"title": "الأسطول", "ships": 3, "fighters": 2},
		{"title": "جزيرة الصواريخ", "sams": 3, "ships": 1},
		{"title": "معركة فوق البحر", "fighters": 6},
		{"title": "حصار الميناء", "ships": 4, "sams": 1},
		{"title": "جزيرة الرادار", "radars": 3, "sams": 2, "ships": 1},
		{"title": "قاذفات البحر", "bombers": 3, "fighters": 2},
		{"title": "قلعة الجزيرة", "boss": true, "ships": 2, "fighters": 3},
	],
	7: [
		{"title": "مطار الوادي", "hangars": 4, "parked": 5, "sams": 1},
		{"title": "ممر الموت", "sams": 4, "radars": 2},
		{"title": "نسور الوادي", "fighters": 7},
		{"title": "قافلة الوادي", "trucks": 7, "sams": 2},
		{"title": "الضربة الكبرى", "hangars": 3, "parked": 4, "radars": 2, "sams": 2},
		{"title": "سماء نار", "fighters": 6, "sams": 2},
		{"title": "القاذفات الأخيرة", "bombers": 4, "fighters": 3},
		{"title": "القلعة الأخيرة", "boss": true, "fighters": 5, "sams": 4, "radars": 2},
	],
}

const MISSIONS_PER_ZONE := 8

const TITLES := [
	"ضربة الرادارات", "اختراق الدفاعات", "معركة جوية", "كمين القافلة",
	"سماء ملتهبة", "تطهير القاعدة", "اعتراض القاذفات", "القلعة",
]

## كم عملة لكل نجمة زيادة لما يعيد مهمة
const STAR_COINS := 15


static func mission_count() -> int:
	return ZONES.size() * MISSIONS_PER_ZONE


static func plane(id: String) -> Dictionary:
	for p in PLANES:
		if p.id == id:
			return p
	return PLANES[0]


## تفاصيل المهمة رقم i: كم رادار ومنصة صواريخ وطيارة، وهل فيها قلعة
static func mission(i: int) -> Dictionary:
	var z: int = i / MISSIONS_PER_ZONE
	var k: int = i % MISSIONS_PER_ZONE
	var half: int = z / 2
	var m := {
		"index": i, "zone": z, "step": k, "radars": 0, "fighters": 0, "sams": 0, "boss": false, "trucks": 0, "bombers": 0,
		"ships": 0, "hangars": 0, "parked": 0,
		"title": TITLES[k], "reward": 40 + i * 6,
		# الصعوبة: من 0 لـ 1 على أول 5 مناطق، والمناطق الجديدة أصعب (لين 1.5)
		"difficulty": minf(float(i) / 39.0, 1.5),
	}
	if PLANS.has(z):
		for key in PLANS[z][k]:
			m[key] = PLANS[z][k][key]
		return m
	match k:
		0:
			m.radars = 2 + half
		1:
			m.radars = 2 + half
			m.sams = 1 + half
		2:
			m.fighters = 2 + z
		3: # قافلة تمشي على الطريق: دمّرها قبل توصل قاعدتهم
			m.trucks = 4 + half
			m.sams = 1 + half / 2
		4:
			m.fighters = 3 + z
			m.sams = 1 + half
		5:
			m.radars = 3 + half
			m.sams = 2 + half
		6: # قاذفات رايحة لمدينتنا ومعها حماية
			m.bombers = 2 + half
			m.fighters = 1 + half
		7:
			m.boss = true
			m.fighters = 1 + z
			m.sams = 2 + half
	return m


## وصف المهمة للاعب
static func briefing(m: Dictionary) -> String:
	var parts: Array[String] = []
	if m.boss:
		parts.append("دمّر قلعة الرادار")
	if m.radars > 0:
		parts.append("دمّر %d رادارات" % m.radars if m.radars > 2 else "دمّر الرادارين" if m.radars == 2 else "دمّر الرادار")
	if m.sams > 0:
		parts.append("دمّر %d منصات صواريخ" % m.sams if m.sams > 2 else "دمّر منصتين صواريخ" if m.sams == 2 else "دمّر منصة الصواريخ")
	if m.trucks > 0:
		parts.append("دمّر القافلة (%d شاحنات) قبل ما توصل قاعدتهم" % m.trucks)
	if m.bombers > 0:
		parts.append("أسقط %d قاذفات قبل ما توصل مدينتنا" % m.bombers)
	if m.ships > 0:
		parts.append("أغرق %d سفن حربية" % m.ships if m.ships > 2 else "أغرق السفينتين" if m.ships == 2 else "أغرق السفينة الحربية")
	if m.hangars > 0:
		parts.append("دمّر %d ملاجئ طيارات" % m.hangars)
	if m.parked > 0:
		parts.append("دمّر %d طيارات واقفة في المطار" % m.parked)
	if m.fighters > 0:
		parts.append("أسقط %d طيارات معادية" % m.fighters if m.fighters > 2 else "أسقط الطيارتين" if m.fighters == 2 else "أسقط الطيارة المعادية")
	return "، و".join(parts)
