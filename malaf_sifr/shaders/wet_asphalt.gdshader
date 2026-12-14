shader_type spatial;
// أسفلت ليلي مبلل فائق السرعة للموبايل (بدون حلقات ضوضاء ثقيلة)
render_mode specular_schlick_ggx;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(0.46, 0.52, 0.60);
uniform float uv_scale = 0.16;
uniform float wetness : hint_range(0.0, 1.0) = 0.78;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = wpos.xz * uv_scale;
	vec3 col = texture(albedo_tex, uv).rgb * tint;
	vec3 nrm = texture(normal_tex, uv).rgb;

	// برك ماء خفيفة وسريعة جداً على GPU الموبايل
	float w = sin(wpos.x * 0.23 + cos(wpos.z * 0.19)) * cos(wpos.z * 0.27 - sin(wpos.x * 0.17));
	float puddle = smoothstep(0.18, 0.58, w) * wetness;

	ALBEDO = col * mix(1.0, 0.54, puddle);
	ROUGHNESS = mix(0.64, 0.08, puddle);
	METALLIC = mix(0.04, 0.20, puddle);
	SPECULAR = mix(0.45, 0.88, puddle);
	NORMAL_MAP = mix(nrm, vec3(0.5, 0.5, 1.0), puddle * 0.85);
	NORMAL_MAP_DEPTH = mix(0.8, 0.15, puddle);
}
