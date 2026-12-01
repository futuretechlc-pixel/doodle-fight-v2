shader_type canvas_item;

// Controls impact flash activation, flash tint, and peak intensity on hit or block events.
uniform float damage_flash : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_color : source_color = vec4(0.957, 0.969, 1.0, 1.0);
uniform float flash_strength : hint_range(0.0, 1.0) = 1.0;

// Shared contract uniforms kept for consistent material parameter binding across shaders.
uniform vec4 silhouette_color : source_color = vec4(0.035, 0.043, 0.075, 1.0);
uniform vec4 rim_color : source_color = vec4(0.259, 0.914, 1.0, 1.0);
uniform float rim_strength : hint_range(0.0, 4.0) = 0.0;
uniform float rim_width : hint_range(0.0, 10.0) = 1.5;
uniform float shadow_opacity : hint_range(0.0, 1.0) = 1.0;
uniform float energy_intensity : hint_range(0.0, 2.0) = 0.0;

// Blends a high-contrast flash color over opaque sprite pixels without altering alpha boundaries.
void fragment() {
	vec4 tex_col = texture(TEXTURE, UV) * COLOR;

	// Keep transparent pixels transparent so hit flashes never create square bounding boxes.
	if (tex_col.a <= 0.001) {
		discard;
	}

	vec3 base_rgb = tex_col.rgb;

	// Optional subtle rim highlight when rim_strength > 0.
	if (rim_strength > 0.001 && rim_width > 0.001) {
		vec2 d = TEXTURE_PIXEL_SIZE * rim_width;
		float edge_a = max(
			max(texture(TEXTURE, UV + vec2(d.x, 0.0)).a, texture(TEXTURE, UV - vec2(d.x, 0.0)).a),
			max(texture(TEXTURE, UV + vec2(0.0, d.y)).a, texture(TEXTURE, UV - vec2(0.0, d.y)).a)
		);
		float rim_mask = clamp((1.0 - edge_a) * rim_strength, 0.0, 1.5);
		base_rgb += rim_color.rgb * rim_mask;
	}

	// Combine damage_flash and flash_strength for crisp white/tinted impact frames.
	float flash_mix = clamp(damage_flash * flash_strength * flash_color.a, 0.0, 1.0);
	vec3 final_rgb = mix(base_rgb, flash_color.rgb, flash_mix);

	// Respect shadow_opacity subtly when no flash is active.
	float alpha_out = clamp(tex_col.a * mix(1.0, shadow_opacity, 0.15), 0.0, 1.0);

	COLOR = vec4(final_rgb, alpha_out);
}
