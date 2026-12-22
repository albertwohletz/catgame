shader_type canvas_item;

uniform vec4 outline_color : source_color = vec4(0.15, 0.95, 1.0, 1.0);
uniform float outline_width : hint_range(0.0, 20.0) = 6.0;
uniform float pulse_speed : hint_range(0.0, 12.0) = 3.0;
uniform float pulse_min : hint_range(0.0, 1.0) = 0.45;
uniform vec4 tint_color : source_color = vec4(1.0, 1.0, 1.0, 0.0);
uniform vec2 region_uv_min = vec2(0.0, 0.0);
uniform vec2 region_uv_max = vec2(1.0, 1.0);
uniform vec2 pixel_scale = vec2(1.0, 1.0);

varying vec4 v_modulate;

void vertex() {
	v_modulate = COLOR;
}

float sample_alpha_in_region(sampler2D tex, vec2 uv) {
	if (uv.x < region_uv_min.x || uv.x > region_uv_max.x || uv.y < region_uv_min.y || uv.y > region_uv_max.y) {
		return 0.0;
	}
	return texture(tex, uv).a;
}

float ring_max_alpha(sampler2D tex, vec2 uv, vec2 r) {
	float m = 0.0;
	m = max(m, sample_alpha_in_region(tex, uv + vec2(r.x, 0.0)));
	m = max(m, sample_alpha_in_region(tex, uv + vec2(-r.x, 0.0)));
	m = max(m, sample_alpha_in_region(tex, uv + vec2(0.0, r.y)));
	m = max(m, sample_alpha_in_region(tex, uv + vec2(0.0, -r.y)));
	vec2 d = r * 0.7071;
	m = max(m, sample_alpha_in_region(tex, uv + vec2(d.x, d.y)));
	m = max(m, sample_alpha_in_region(tex, uv + vec2(-d.x, d.y)));
	m = max(m, sample_alpha_in_region(tex, uv + vec2(d.x, -d.y)));
	m = max(m, sample_alpha_in_region(tex, uv + vec2(-d.x, -d.y)));
	return m;
}

void fragment() {
	vec4 base = texture(TEXTURE, UV);
	float pulse = 1.0;
	if (pulse_speed > 0.01) {
		pulse = mix(pulse_min, 1.0, 0.5 + 0.5 * sin(TIME * pulse_speed));
	}

	vec2 safe_scale = max(abs(pixel_scale), vec2(0.1));
	vec2 px = TEXTURE_PIXEL_SIZE / safe_scale;

	if (outline_width <= 0.01) {
		COLOR = vec4(mix(base.rgb, tint_color.rgb, tint_color.a), base.a) * v_modulate;
	} else if (base.a < 0.15) {
		// Multi-ring silhouette aura: solid crisp inner outline + softer outer bloom halo
		float near_a = ring_max_alpha(TEXTURE, UV, px * (outline_width * 0.55));
		float mid_a = ring_max_alpha(TEXTURE, UV, px * outline_width);
		float far_a = ring_max_alpha(TEXTURE, UV, px * (outline_width * 1.65));

		float glow_alpha = max(near_a, max(mid_a * 0.85, far_a * 0.42)) * outline_color.a * pulse * v_modulate.a;
		vec3 glow_rgb = mix(outline_color.rgb, vec3(1.0), near_a * 0.25);
		COLOR = vec4(glow_rgb, glow_alpha);
	} else {
		// Crisp inner rim so full-bleed sprites (no transparent border) also glow unmistakably
		vec2 inner_r = px * max(outline_width * 0.65, 2.5);
		float min_a = 1.0;
		min_a = min(min_a, sample_alpha_in_region(TEXTURE, UV + vec2(inner_r.x, 0.0)));
		min_a = min(min_a, sample_alpha_in_region(TEXTURE, UV + vec2(-inner_r.x, 0.0)));
		min_a = min(min_a, sample_alpha_in_region(TEXTURE, UV + vec2(0.0, inner_r.y)));
		min_a = min(min_a, sample_alpha_in_region(TEXTURE, UV + vec2(0.0, -inner_r.y)));
		vec2 inner_d = inner_r * 0.7071;
		min_a = min(min_a, sample_alpha_in_region(TEXTURE, UV + vec2(inner_d.x, inner_d.y)));
		min_a = min(min_a, sample_alpha_in_region(TEXTURE, UV + vec2(-inner_d.x, inner_d.y)));
		min_a = min(min_a, sample_alpha_in_region(TEXTURE, UV + vec2(inner_d.x, -inner_d.y)));
		min_a = min(min_a, sample_alpha_in_region(TEXTURE, UV + vec2(-inner_d.x, -inner_d.y)));

		float rim = (1.0 - min_a) * outline_color.a * pulse;
		vec3 rgb = mix(base.rgb, tint_color.rgb, tint_color.a * pulse);
		rgb = mix(rgb, outline_color.rgb, rim * 0.92);
		COLOR = vec4(rgb, base.a) * v_modulate;
	}
}
