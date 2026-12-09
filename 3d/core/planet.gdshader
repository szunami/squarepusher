// Planet surface. Lit only by direct light (no ambient, no reflections).
// Wherever a light's direct contribution falls below `light_threshold`,
// that light adds nothing, so the surface goes completely black.
shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 albedo_color : source_color = vec4(1.0);
// Direct light (N.L * attenuation * light energy) below this is cut to black.
uniform float light_threshold : hint_range(0.0, 1.0, 0.001) = 0.05;
// Width of the fade from black to lit just above the threshold (0 = hard edge).
uniform float threshold_softness : hint_range(0.0, 0.5, 0.001) = 0.02;

void fragment() {
	ALBEDO = texture(albedo_texture, UV).rgb * albedo_color.rgb;
	ROUGHNESS = 1.0;
	METALLIC = 0.0;
	SPECULAR = 0.0;
}

void light() {
	float ndotl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	vec3 direct = ndotl * ATTENUATION * LIGHT_COLOR / PI;
	float strength = max(direct.r, max(direct.g, direct.b));
	float lit = smoothstep(light_threshold, light_threshold + threshold_softness + 1e-5, strength);
	DIFFUSE_LIGHT += direct * lit;
}
