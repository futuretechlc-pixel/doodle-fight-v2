shader_type canvas_item;

// Primary silhouette tint and shadow opacity for fighter and environment cutouts.
uniform vec4 silhouette_color : source_color = vec4(0.035, 0.043, 0.075, 1.0);
uniform float shadow_opacity : hint_range(0.0, 1.0) = 1.0;

// Shared contract uniforms kept for consistent material parameter binding across shaders.
uniform vec4 rim_color : source_color = vec4(0.259, 0.914, 1.0, 1.0);
uniform float rim_strength : hint_range(0.0, 2.0) = 0.0;
uniform float rim_width : hint_range(0.0, 8.0) = 1.5;
uniform float damage_flash : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_color : source_color = vec4(0.957, 0.969, 1.0, 1.0);
uniform float flash_strength : hint_range(0.0, 1.0) = 0.0;
uniform float energy_intensity : hint_range(0.0, 2.0) = 0.0;

// Renders a solid shadow silhouette while preserving transparent sprite edges and optional impact flash.
void fragment() {
	vec4 tex_col = texture(TEXTURE, UV) * COLOR;

	// Exit early on fully transparent pixels to keep cutout edges sharp and cheap on mobile.
	if (tex_col.a <= 0.001) {
		discard;
	}

	// Blend base silhouette color with optional subtle energy tint when energy_intensity > 0.
	vec3 base_rgb = mix(silhouette_color.rgb, max(silhouette_color.rgb, rim_color.rgb * 0.25), clamp(energy_intensity * 0.25, 0.0, 0.5));

	// Apply impact flash when triggered by combat hit events.
	float flash_amount = clamp(damage_flash * flash_strength, 0.0, 1.0);
	base_rgb = mix(base_rgb, flash_color.rgb, flash_amount);

	COLOR = vec4(base_rgb, tex_col.a * silhouette_color.a * shadow_opacity);
}
