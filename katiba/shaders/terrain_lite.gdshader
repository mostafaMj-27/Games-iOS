shader_type spatial;
// نسخة خفيفة من terrain.gdshader للجوال: 5-6 قراءات خامة بدل ~18، بدون خرائط نورمال.
// نفس أسماء المتغيرات عشان world.gd يعبّيها بنفس الطريقة.

uniform sampler2D low_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D low_nor : filter_linear_mipmap, repeat_enable;
uniform sampler2D mid_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D mid_nor : filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_nor : filter_linear_mipmap, repeat_enable;
uniform sampler2D top_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D detail : filter_linear_mipmap, repeat_enable;
uniform vec3 low_tint : source_color = vec3(1.0);
uniform vec3 mid_tint : source_color = vec3(1.0);
uniform vec3 rock_tint : source_color = vec3(1.0);
uniform float tile = 45.0;
uniform float mid_height = 40.0;
uniform float top_height = 9999.0;
uniform float rock_slope = 0.78;
uniform sampler2D micro_nor : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float ripples = 0.0;
uniform vec3 patch_tint : source_color = vec3(0.92, 0.88, 0.82);

varying vec3 wpos;
varying vec3 wnorm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 p = wpos.xz / tile;
	float big = texture(detail, wpos.xz / 900.0).r;
	float h = wpos.y + (big - 0.5) * 40.0;
	vec3 lo = texture(low_tex, p).rgb * low_tint;
	vec3 md = texture(mid_tex, p * 0.77 + 0.31).rgb * mid_tint;
	float m = clamp(smoothstep(0.0, mid_height, h) + (big - 0.5) * 0.7, 0.0, 1.0);
	vec3 c = mix(lo, md, m);
	// الصخر: مزج Triplanar ناعم من ثلاث جهات (يمنع تمدد الخامة والخطوط الممطوطة على المنحدرات الحادة بدون تفرعات حادة!)
	vec3 bw = pow(abs(wnorm), vec3(4.0));
	bw /= max(bw.x + bw.y + bw.z, 0.0001);
	float rt = tile * 1.15;
	vec3 rk = (texture(rock_tex, wpos.zy / rt).rgb * bw.x
		+ texture(rock_tex, wpos.xz / rt).rgb * bw.y
		+ texture(rock_tex, wpos.xy / rt).rgb * bw.z) * rock_tint;
	float r = 1.0 - smoothstep(rock_slope - 0.14, rock_slope + 0.08, wnorm.y + (big - 0.5) * 0.10);
	c = mix(c, rk, r);
	float snow = 0.0;
	if (top_height < 5000.0) {
		snow = smoothstep(top_height - 30.0, top_height + 30.0, h) * smoothstep(0.5, 0.72, wnorm.y);
		c = mix(c, texture(top_tex, p).rgb, snow);
	}
	c *= 0.88 + big * 0.24;
	float patches = smoothstep(0.35, 0.75, texture(detail, wpos.xz / 2600.0 + 0.21).r);
	c = mix(c, c * patch_tint, patches * (1.0 - r) * 0.8);
	c *= mix(0.78, 1.0, smoothstep(0.45, 0.95, wnorm.y));
	ALBEDO = c;
	ROUGHNESS = mix(0.92, 0.6, snow);
	SPECULAR = 0.2;
}
