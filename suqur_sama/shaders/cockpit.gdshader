// داخل القمرة: نضغط العمق قريب من الكاميرا عشان الغرفة تنرسم فوق جسم الطيارة والعالم
// (نفس حيلة "يد السلاح" في ألعاب المنظور الأول) مع بقاء ترتيب قطعها صحيح.
shader_type spatial;
render_mode shadows_disabled;

uniform vec4 albedo : source_color = vec4(0.13, 0.14, 0.15, 1.0);
uniform float roughness = 0.75;
uniform float metallic = 0.15;
uniform bool screen = false;
uniform sampler2D screen_tex : source_color, filter_linear;
uniform float screen_energy = 1.3;
uniform float near_scale = 0.002;

void vertex() {
	POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	// Godot 4 يستخدم عمق معكوس (القريب = 1) في كل المحركات
	POSITION.z = mix(POSITION.w, POSITION.z, near_scale);
}

void fragment() {
	if (screen) {
		vec3 c = texture(screen_tex, UV).rgb;
		ALBEDO = c * 0.05;
		EMISSION = c * screen_energy;
		ROUGHNESS = 0.15;
		METALLIC = 0.0;
		SPECULAR = 0.6;
	} else {
		ALBEDO = albedo.rgb;
		ROUGHNESS = roughness;
		METALLIC = metallic;
	}
}
