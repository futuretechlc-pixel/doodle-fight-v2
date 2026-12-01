// Test and demo fixture only: a minimal shader exposing the shared damage-flash
// uniforms (damage_flash, flash_color, flash_strength). Fighters use Package 2's
// shaders/damage_flash.gdshader, which must expose the same uniform names.
shader_type canvas_item;

uniform bool damage_flash = false;
uniform vec4 flash_color : source_color = vec4(1.0);
uniform float flash_strength : hint_range(0.0, 1.0) = 0.0;
uniform bool flash_invert = false;

void fragment() {
	vec4 base = texture(TEXTURE, UV) * COLOR;
	if (damage_flash) {
		// Critical hits invert the silhouette before blending toward the flash colour.
		vec3 source = flash_invert ? vec3(1.0) - base.rgb : base.rgb;
		base.rgb = mix(base.rgb, mix(source, flash_color.rgb, 0.7), flash_strength);
	}
	COLOR = base;
}
