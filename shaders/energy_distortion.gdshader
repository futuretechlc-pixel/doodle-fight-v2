shader_type canvas_item;

// Controls animated energy stream intensity, shimmer, and optional rim/flash accents.
uniform float energy_intensity : hint_range(0.0, 3.0) = 0.75;
uniform vec4 rim_color : source_color = vec4(0.259, 0.914, 1.0, 1.0);
uniform float rim_strength : hint_range(0.0, 4.0) = 0.35;
uniform float rim_width : hint_range(0.0, 10.0) = 1.5;

// Shared contract uniforms kept for consistent material parameter binding across shaders.
uniform vec4 silhouette_color : source_color = vec4(0.035, 0.043, 0.075, 1.0);
uniform float shadow_opacity : hint_range(0.0, 1.0) = 1.0;
uniform float damage_flash : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_color : source_color = vec4(0.957, 0.969, 1.0, 1.0);
uniform float flash_strength : hint_range(0.0, 1.0) = 0.0;

// Computes lightweight procedural wave distortion for flowing energy streams and cracks.
vec2 compute_flow_offset(vec2 uv, float time_sec, float intensity) {
	float amp = 0.006 * clamp(intensity, 0.0, 2.5);
	float wave_x = sin(uv.y * 18.0 + time_sec * 3.2) * cos(uv.x * 10.0 - time_sec * 1.7);
	float wave_y = cos(uv.x * 16.0 - time_sec * 2.8) * sin(uv.y * 12.0 + time_sec * 2.1);
	return vec2(wave_x, wave_y) * amp;
}

// Animates flowing sanctum energy and floor fissure glow while keeping GPU cost low for mobile.
void fragment() {
	vec2 distorted_uv = UV + compute_flow_offset(UV, TIME, energy_intensity);
	vec4 tex_col = texture(TEXTURE, distorted_uv) * COLOR;

	if (tex_col.a <= 0.001) {
		discard;
	}

	// Pulse energy streams smoothly along UV coordinates over time.
	float pulse = 0.75 + 0.25 * sin(TIME * 4.5 + (UV.x * 8.0 + UV.y * 6.0));
	float stream_boost = clamp(energy_intensity * pulse, 0.0, 3.0);

	vec3 base_rgb = mix(tex_col.rgb, silhouette_color.rgb, clamp((1.0 - shadow_opacity) * 0.35, 0.0, 0.35));
	vec3 energy_rgb = rim_color.rgb * stream_boost * 0.45;
	vec3 rgb = base_rgb + energy_rgb;

	// Optional subtle edge rim accent.
	if (rim_strength > 0.001 && rim_width > 0.001) {
		vec2 px = TEXTURE_PIXEL_SIZE * rim_width;
		float edge_diff = clamp(1.0 - texture(TEXTURE, distorted_uv + vec2(px.x, 0.0)).a, 0.0, 1.0);
		rgb += rim_color.rgb * edge_diff * rim_strength * 0.5;
	}

	// Blend optional impact flash cleanly.
	float flash_amount = clamp(damage_flash * flash_strength, 0.0, 1.0);
	rgb = mix(rgb, flash_color.rgb, flash_amount);

	COLOR = vec4(rgb, tex_col.a);
}
