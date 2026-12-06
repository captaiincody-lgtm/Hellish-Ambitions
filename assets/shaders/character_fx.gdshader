shader_type canvas_item;

uniform float brightness_boost : hint_range(0.5, 2.0) = 1.0;
uniform float contrast_boost : hint_range(0.5, 1.8) = 1.0;
uniform float rim_strength : hint_range(0.0, 1.5) = 0.0;
uniform vec4 rim_color : source_color = vec4(1.0, 0.86, 0.70, 1.0);
uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;
uniform float overdrive_amount : hint_range(0.0, 1.0) = 0.0;
uniform float stagger_amount : hint_range(0.0, 1.0) = 0.0;
uniform float dodge_amount : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	vec3 col = tex.rgb;
	float alpha = tex.a;

	// Clean hero brightness + subtle contrast lift so Neil pops against dark city/gothic ruins!
	col = (col - 0.5) * contrast_boost + 0.5;
	col = clamp(col * brightness_boost, 0.0, 1.25);

	// Crisp warm silhouette rim-light around sprite edge (makes Neil pop without losing dark inks!)
	if (rim_strength > 0.01 && alpha > 0.15) {
		vec2 px = TEXTURE_PIXEL_SIZE * 2.5;
		float a_n = texture(TEXTURE, UV + vec2(0.0, -px.y)).a;
		float a_s = texture(TEXTURE, UV + vec2(0.0, px.y)).a;
		float a_e = texture(TEXTURE, UV + vec2(px.x, 0.0)).a;
		float a_w = texture(TEXTURE, UV + vec2(-px.x, 0.0)).a;
		float edge = clamp((1.0 - min(min(a_n, a_s), min(a_e, a_w))) * alpha, 0.0, 1.0);
		col = mix(col, max(col, rim_color.rgb), edge * rim_strength * 0.65);
	}

	// Pulsing Hellfire Overdrive crimson-gold glow
	if (overdrive_amount > 0.01 && alpha > 0.05) {
		float pulse = 0.5 + 0.5 * sin(TIME * 14.0 + UV.y * 8.0);
		vec3 fire_tint = mix(vec3(1.0, 0.25, 0.10), vec3(1.0, 0.78, 0.22), pulse);
		col = mix(col, col + fire_tint * 0.48, overdrive_amount);
	}

	// Stagger violet pulse
	if (stagger_amount > 0.01) {
		float sp = 0.5 + 0.5 * sin(TIME * 22.0);
		col = mix(col, vec3(0.75, 0.55, 1.0), stagger_amount * (0.25 + 0.20 * sp));
	}

	// Agile Dodge cyan phase
	if (dodge_amount > 0.01) {
		col = mix(col, vec3(0.45, 0.90, 1.0), dodge_amount * 0.45);
		alpha *= (1.0 - dodge_amount * 0.35);
	}

	// Pure-white Hit Flash
	col = mix(col, vec3(1.0, 0.98, 0.95), flash_amount * 0.88);

	COLOR = vec4(col, alpha) * COLOR;
}
