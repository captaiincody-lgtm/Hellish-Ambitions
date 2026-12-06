shader_type canvas_item;

uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;
uniform float overdrive_amount : hint_range(0.0, 1.0) = 0.0;
uniform float stagger_amount : hint_range(0.0, 1.0) = 0.0;
uniform float dodge_amount : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	vec3 col = tex.rgb;
	float alpha = tex.a;

	// Pulsing Hellfire Overdrive crimson-gold rim tint
	if (overdrive_amount > 0.01 && alpha > 0.05) {
		float pulse = 0.5 + 0.5 * sin(TIME * 14.0 + UV.y * 8.0);
		vec3 fire_tint = mix(vec3(1.0, 0.25, 0.10), vec3(1.0, 0.78, 0.22), pulse);
		col = mix(col, col + fire_tint * 0.45, overdrive_amount);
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

	// Crisp pure-white Hit Flash
	col = mix(col, vec3(1.0, 0.98, 0.95), flash_amount * 0.88);

	COLOR = vec4(col, alpha) * COLOR;
}
