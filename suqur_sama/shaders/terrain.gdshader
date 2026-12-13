shader_type spatial;
// أرض بخامات مصوّرة حقيقية (Poly Haven): طبقة تحت، وسط، صخر للمنحدرات، وثلج للقمم.
// نخلط مقاسين لكل خامة عشان ما يبين التكرار.
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D low_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D low_nor : filter_linear_mipmap, repeat_enable;
uniform sampler2D mid_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mid_nor : filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_nor : filter_linear_mipmap, repeat_enable;
uniform sampler2D top_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D detail : filter_linear_mipmap, repeat_enable;
uniform vec3 low_tint : source_color = vec3(1.0);
uniform vec3 mid_tint : source_color = vec3(1.0);
uniform vec3 rock_tint : source_color = vec3(1.0);
uniform float tile = 45.0; // كم متر تغطي الخامة
uniform float mid_height = 40.0;
uniform float top_height = 9999.0;
uniform float rock_slope = 0.78;
uniform sampler2D micro_nor : hint_normal, filter_linear_mipmap, repeat_enable; // تفاصيل صغيرة قريبة
uniform float ripples = 0.0; // تموجات الرمل (الصحراء)
uniform vec3 patch_tint : source_color = vec3(0.92, 0.88, 0.82); // بقع لون كبيرة تكسر التكرار

varying vec3 wpos;
varying vec3 wnorm;

vec3 two_scale(sampler2D t, vec2 p) {
	return mix(texture(t, p / tile).rgb, texture(t, p / (tile * 4.3) + 0.37).rgb, 0.42);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float big = texture(detail, wpos.xz / 900.0).r;
	float mid = texture(detail, wpos.xz / 160.0).r;
	float h = wpos.y + (big - 0.5) * 40.0;

	vec3 lo = two_scale(low_tex, wpos.xz) * low_tint;
	vec3 md = two_scale(mid_tex, wpos.xz) * mid_tint;
	float m = clamp(smoothstep(0.0, mid_height, h) + (big - 0.5) * 0.7, 0.0, 1.0);
	vec3 c = mix(lo, md, m);
	vec3 n = mix(texture(low_nor, wpos.xz / tile).rgb, texture(mid_nor, wpos.xz / tile).rgb, m);

	// الصخر بإسقاط من ثلاث جهات عشان ما يتمدد على المنحدرات
	vec3 bw = pow(abs(wnorm), vec3(4.0));
	bw /= (bw.x + bw.y + bw.z);
	vec3 rk = (texture(rock_tex, wpos.zy / tile).rgb * bw.x + texture(rock_tex, wpos.xz / tile).rgb * bw.y
		+ texture(rock_tex, wpos.xy / tile).rgb * bw.z) * rock_tint;
	float r = 1.0 - smoothstep(rock_slope - 0.08, rock_slope + 0.06, wnorm.y + (mid - 0.5) * 0.12);
	c = mix(c, rk, r);
	n = mix(n, texture(rock_nor, wpos.xz / tile).rgb, r * bw.y);

	float snow = smoothstep(top_height - 30.0, top_height + 30.0, h) * smoothstep(0.5, 0.72, wnorm.y);
	c = mix(c, two_scale(top_tex, wpos.xz), snow);

	c *= 0.88 + big * 0.24; // تفاوت كبير في الإضاءة يكسر التكرار
	// بقع لون كبيرة (رمل أغمق/أفتح، تربة) مثل الصور الجوية الحقيقية
	float patches = smoothstep(0.35, 0.75, texture(detail, wpos.xz / 2600.0 + 0.21).r);
	c = mix(c, c * patch_tint, patches * (1.0 - r) * 0.8);
	// المنحدرات والوديان أغمق شوي (ظل محيطي تقريبي)
	c *= mix(0.78, 1.0, smoothstep(0.45, 0.95, wnorm.y));

	float dist = length(wpos - CAMERA_POSITION_WORLD);
	float near = 1.0 - smoothstep(60.0, 700.0, dist);
	// تموجات الرمل بفعل الريح: خطوط متعرجة على الأرض المستوية
	if (ripples > 0.0) {
		float wob = texture(detail, wpos.xz / 70.0).r * 9.0;
		float ph = dot(wpos.xz, vec2(0.83, 0.55)) * 1.6 + wob;
		float rip = cos(ph);
		float flatness = smoothstep(0.85, 0.98, wnorm.y) * (1.0 - r);
		n.xy += vec2(0.83, 0.55) * rip * 0.22 * ripples * flatness * (0.3 + near);
		c *= 1.0 + rip * 0.035 * ripples * flatness;
	}
	// تفاصيل صغيرة بس قريب من الكاميرا (حصى ونتوءات)
	vec3 mn = texture(micro_nor, wpos.xz / 9.0).rgb;
	n = mix(n, normalize(n + (mn - 0.5) * 0.9), near * 0.6);
	ALBEDO = c;
	NORMAL_MAP = n;
	NORMAL_MAP_DEPTH = 0.9;
	ROUGHNESS = mix(0.9, 0.6, snow);
	SPECULAR = 0.25;
}
