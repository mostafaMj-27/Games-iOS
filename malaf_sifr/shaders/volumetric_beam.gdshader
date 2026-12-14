shader_type spatial;
// مخروط ضوء حجمي ناعم لمصابيح الشوارع والكشافات والسيارات في الضباب والمطر
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

uniform vec4 beam_color : source_color = vec4(1.0, 0.78, 0.42, 0.22);

void fragment() {
	float fres = pow(abs(dot(NORMAL, VIEW)), 1.5);
	float fade_v = smoothstep(0.0, 0.85, UV.y) * smoothstep(1.0, 0.72, UV.y);
	ALBEDO = beam_color.rgb;
	ALPHA = beam_color.a * fres * fade_v;
}
