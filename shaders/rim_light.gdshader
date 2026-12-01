shader_type canvas_item;

// Rim light tint, intensity, and pixel thickness along sprite edges.
uniform vec4 rim_color : source_color = vec4(0.259, 0.914, 1.0, 1.0);
uniform float rim_strength : hint_range(0.0, 4.0) = 0.65;
uniform float rim_width : hint_range(0.0, 10.0) = 2.0;

// Shared contract uniforms kept for consistent material parameter binding across shaders.
uniform vec4 silhouette_color : source_color = vec4(0.035, 0.043, 0.075, 1.0);
uniform float shadow_opacity : hint_range(0.0, 1.0) = 1.0;
uniform float damage_flash : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_color : source_color = vec4(0.957, 0.969, 1.0, 1.0);
uniform float flash_strength : hint_range(0.0, 1.0) = 0.0;
uniform float energy_intensity : hint_range(0.0, 2.0) = 0.0;

// Samples neighboring alpha values in 8 directions to detect outer transparent boundaries.
float compute_edge_mask(sampler2D tex, vec2 uv, vec2 px_size, float width_px) {
	if (width_px <= 0.001) {
		return 0.0;
	}

	vec2 step_uv = px_size * width_px;
	float min_neighbor_alpha = 1.0;

	// Cardinal neighbors.
	min_neighbor_alpha = min(min_neighbor_alpha, texture(tex, uv + vec2(step_uv.x, 0.0)).a);
	min_neighbor_alpha = min(min_neighbor_alpha, texture(tex, uv - vec2(step_uv.x, 0.0)).a);
	min_neighbor_alpha = min(min_neighbor_alpha, texture(tex, uv + vec2(0.0, step_uv.y)).a);
	min_neighbor_alpha = min(min_neighbor_alpha, texture(tex, uv - vec2(0.0, step_uv.y)).a);

	// Diagonal neighbors for smoother curved silhouette rims.
	vec2 diag_uv = step_uv * 0.70710678;
	min_neighbor_alpha = min(min_neighbor_alpha, texture(tex, uv + vec2(diag_uv.x, diag_uv.y)).a);
	min_neighbor_alpha = min(min_neighbor_alpha, texture(tex, uv + vec2(-diag_uv.x, diag_uv.y)).a);
	min_neighbor_alpha = min(min_neighbor_alpha, texture(tex, uv + vec2(diag_uv.x, -diag_uv.y)).a);
	min_neighbor_alpha = min(min_neighbor_alpha, texture(tex, uv - vec2(diag_uv.x, diag_uv.y)).a);

	return clamp(1.0 - min_neighbor_alpha, 0.0, 1.0);
}

// Adds a crisp rim highlight along visible sprite edges while preserving transparent regions.
void fragment() {
	vec4 tex_col = texture(TEXTURE, UV) * COLOR;

	// Preserve full transparency outside the sprite so transparent edges are never filled in.
	if (tex_col.a <= 0.001) {
		discard;
	}

	float edge_factor = compute_edge_mask(TEXTURE, UV, TEXTURE_PIXEL_SIZE, rim_width);
	float active_rim = clamp(edge_factor * rim_strength * rim_color.a, 0.0, 2.0);

	// Modulate silhouette darkness slightly by shadow_opacity if needed while keeping base art readable.
	// The inner mix blends two vec3 colours, so the scalar 1.0 is promoted
	// to vec3(1.0); mix(float, vec3, float) is not a valid overload and
	// failed shader compilation ("Invalid arguments for the built-in
	// function: mix(float,vec3,float)").
	vec3 rgb = mix(tex_col.rgb, tex_col.rgb * mix(vec3(1.0), silhouette_color.rgb, 0.25), clamp(shadow_opacity * 0.25, 0.0, 0.25));
	rgb += rim_color.rgb * active_rim * (1.0 + energy_intensity * 0.25);

	// Blend optional impact flash cleanly on top.
	float flash_amount = clamp(damage_flash * flash_strength, 0.0, 1.0);
	rgb = mix(rgb, flash_color.rgb, flash_amount);

	COLOR = vec4(rgb, tex_col.a);
}
