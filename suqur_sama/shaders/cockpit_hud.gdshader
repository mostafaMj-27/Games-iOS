// زجاج الـ HUD: رموز خضراء مضيئة مع حافة غامقة خفيفة عشان تبان حتى قدام السماء الساطعة
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

uniform sampler2D hud_tex : source_color, filter_linear;
uniform float energy = 1.6;
uniform float near_scale = 0.002;

void vertex() {
	POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	// Godot 4 يستخدم عمق معكوس (القريب = 1) في كل المحركات
	POSITION.z = mix(POSITION.w, POSITION.z, near_scale);
}

void fragment() {
	vec4 t = texture(hud_tex, UV);
	vec2 px = 2.0 / vec2(textureSize(hud_tex, 0));
	float o = 0.0; // الحافة: أكبر شفافية حول البكسل
	for (int i = 0; i < 8; i++) {
		float a = float(i) * 0.785398;
		o = max(o, texture(hud_tex, UV + vec2(cos(a), sin(a)) * px).a);
	}
	vec3 glow = t.rgb * energy;
	float k = t.a / max(o, 0.001);
	ALBEDO = mix(vec3(0.0, 0.07, 0.02), glow, clamp(k, 0.0, 1.0));
	ALPHA = max(t.a, o * 0.55);
}
