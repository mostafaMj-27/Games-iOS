shader_type spatial;
// مباني بواجهات مصوّرة حقيقية (ambientCG). نختار الواجهة من لون النسخة (COLOR.r)،
// والشبابيك تنور عشوائياً بالليل.
render_mode diffuse_burley;

uniform sampler2D facade_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D facade_b : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D facade_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nor_a : filter_linear_mipmap, repeat_enable;
uniform sampler2D nor_b : filter_linear_mipmap, repeat_enable;
uniform sampler2D nor_c : filter_linear_mipmap, repeat_enable;
uniform vec3 roof : source_color = vec3(0.32, 0.31, 0.3);
uniform float night = 0.0;
uniform float tile = 18.0; // كم متر تغطي صورة الواجهة

varying vec3 wpos;
varying vec3 wnorm;
varying float pick;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	pick = COLOR.r;
}

void fragment() {
	vec2 uv = (abs(wnorm.x) > abs(wnorm.z) ? wpos.zy : wpos.xy) / tile;
	uv.y = -uv.y;
	vec3 c;
	vec3 n;
	if (pick < 0.34) { c = texture(facade_a, uv).rgb; n = texture(nor_a, uv).rgb; }
	else if (pick < 0.67) { c = texture(facade_b, uv).rgb; n = texture(nor_b, uv).rgb; }
	else { c = texture(facade_c, uv).rgb; n = texture(nor_c, uv).rgb; }
	float is_roof = step(0.7, wnorm.y);
	vec3 col = mix(c, roof, is_roof);
	ALBEDO = col;
	NORMAL_MAP = mix(n, vec3(0.5, 0.5, 1.0), is_roof);
	ROUGHNESS = 0.75;
	// الزجاج: أزرق/غامق أكثر من الطوب
	float glass = smoothstep(0.03, 0.12, c.b - c.r) * (1.0 - is_roof);
	ROUGHNESS = mix(0.75, 0.15, glass);
	METALLIC = glass * 0.3;
	if (night > 0.0) {
		float lit = step(0.72, hash(floor(uv * vec2(6.0, 6.0)) + floor(wpos.xz / 40.0)));
		EMISSION = vec3(1.0, 0.78, 0.45) * glass * lit * night * 1.5;
	}
}
