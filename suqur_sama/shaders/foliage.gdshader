shader_type spatial;
// تاج الشجرة: صورة أوراق حقيقية ملوّنة أخضر بدرجات مختلفة لكل شجرة
render_mode diffuse_burley;
uniform sampler2D leaves : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D leaves_nor : filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(0.2, 0.36, 0.16);
varying vec3 wpos;
varying vec3 icol;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	icol = COLOR.rgb;
}
void fragment() {
	vec2 uv = vec2(atan(wpos.x, wpos.z) * 0.6, wpos.y * 0.25) + wpos.xz * 0.05;
	float l = texture(leaves, uv).r * 0.6 + texture(leaves, uv * 2.3).g * 0.4;
	ALBEDO = tint * icol * (0.55 + l * 1.1);
	NORMAL_MAP = texture(leaves_nor, uv * 2.0).rgb;
	ROUGHNESS = 0.85;
}
