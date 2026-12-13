shader_type spatial;
// بحر: موج متحرك وانعكاس للسماء
render_mode specular_schlick_ggx;

uniform vec3 deep : source_color = vec3(0.03, 0.18, 0.3);
uniform vec3 shallow : source_color = vec3(0.1, 0.42, 0.5);
uniform sampler2D waves : hint_normal, filter_linear_mipmap, repeat_enable;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = wpos.xz / 70.0;
	vec3 n1 = texture(waves, uv + vec2(TIME * 0.02, TIME * 0.013)).rgb;
	vec3 n2 = texture(waves, uv * 0.43 - vec2(TIME * 0.011, -TIME * 0.017)).rgb;
	NORMAL_MAP = normalize(mix(n1, n2, 0.5));
	NORMAL_MAP_DEPTH = 0.6;
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	ALBEDO = mix(deep, shallow, 0.35 + fres * 0.4);
	METALLIC = 0.15;
	ROUGHNESS = 0.06;
	SPECULAR = 0.7;
}
