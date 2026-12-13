shader_type sky;
// سماء واقعية: تدرّج جوي، شمس بهالة، سحب متحركة على ارتفاعين، ونجوم بالليل
uniform vec3 top_color : source_color = vec3(0.16, 0.38, 0.78);
uniform vec3 horizon_color : source_color = vec3(0.75, 0.83, 0.92);
uniform vec3 ground_color : source_color = vec3(0.5, 0.45, 0.4);
uniform vec3 sun_color : source_color = vec3(1.0, 0.93, 0.8);
uniform vec3 cloud_color : source_color = vec3(1.0, 1.0, 1.0);
uniform vec3 cloud_shadow : source_color = vec3(0.62, 0.66, 0.74);
uniform float coverage = 0.45; // كمية السحب 0..1
uniform float cloud_speed = 0.004;
uniform float stars = 0.0;
uniform float sun_size = 0.9997;
uniform sampler2D clouds : filter_linear_mipmap, repeat_enable;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void sky() {
	vec3 d = EYEDIR;
	float up = clamp(d.y, -1.0, 1.0);
	// تدرّج السماء: أفتح عند الأفق
	vec3 col = mix(horizon_color, top_color, pow(clamp(up, 0.0, 1.0), 0.45));
	col = mix(col, ground_color, smoothstep(0.0, -0.08, up));
	// الشمس والهالة
	vec3 sd = normalize(LIGHT0_DIRECTION);
	float sdot = dot(d, sd);
	if (LIGHT0_ENABLED) {
		col += sun_color * pow(max(sdot, 0.0), 8.0) * 0.35;
		col += sun_color * pow(max(sdot, 0.0), 300.0) * 1.5;
		col += sun_color * smoothstep(sun_size, sun_size + 0.0002, sdot) * 30.0 * LIGHT0_ENERGY;
	}
	// نجوم
	if (stars > 0.0 && up > 0.0) {
		vec2 g = floor(d.xz / (d.y + 0.3) * 400.0);
		float s = step(0.997, hash(g));
		col += vec3(s) * stars * up;
	}
	// السحب: نسقطها على سقف فوق الكاميرا
	if (up > 0.01) {
		vec2 uv = d.xz / (up + 0.08) * 0.35;
		float t = TIME * cloud_speed;
		float n = texture(clouds, uv + vec2(t, t * 0.4)).r * 0.65 + texture(clouds, uv * 2.7 - vec2(t * 1.7, 0.0)).r * 0.35;
		float c = smoothstep(1.0 - coverage, 1.0 - coverage + 0.28, n);
		float shade = texture(clouds, uv + vec2(t, t * 0.4) + sd.xz * 0.02).r;
		vec3 cc = mix(cloud_color, cloud_shadow, clamp((shade - n) * 4.0 + 0.35, 0.0, 1.0));
		cc += sun_color * pow(max(sdot, 0.0), 12.0) * 0.4; // حواف مضيئة قريب الشمس
		float fade = smoothstep(0.01, 0.25, up); // تختفي عند الأفق
		col = mix(col, cc, c * fade * 0.95);
	}
	COLOR = col;
}
