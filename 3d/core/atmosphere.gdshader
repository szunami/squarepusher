// Faint glowing atmosphere shell around a planet.
// Put this on a sphere slightly larger than the planet, centred on it.
// The glow is brightest just outside the planet's edge and fades out
// towards the shell's edge, with a faint haze over the planet's disc.
// It only shows where the direct light is above `light_threshold`
// (match this to the planet material's threshold), so the dark side has no glow.
shader_type spatial;
render_mode blend_add, depth_draw_never, cull_back, ambient_light_disabled, specular_disabled, fog_disabled;

uniform vec4 glow_color : source_color = vec4(0.45, 0.65, 1.0, 1.0);
uniform float glow_strength : hint_range(0.0, 4.0, 0.01) = 0.35;
// Radii in the shell's local units (before node scale).
uniform float planet_radius = 20.0;
uniform float atmosphere_radius = 22.0;
// Higher = glow hugs the planet edge more tightly.
uniform float falloff : hint_range(0.1, 8.0, 0.01) = 2.0;
// How much haze shows over the planet disc itself (0 = only a rim outside).
uniform float disc_haze : hint_range(0.0, 1.0, 0.01) = 0.4;
// Same meaning as on the planet material: below this direct light, no glow.
uniform float light_threshold : hint_range(0.0, 1.0, 0.001) = 0.05;
uniform float threshold_softness : hint_range(0.0, 0.5, 0.001) = 0.02;

void fragment() {
	float scale = length(MODEL_MATRIX[0].xyz);
	float r_planet = planet_radius * scale;
	float r_atmo = atmosphere_radius * scale;

	// View space: closest approach of this pixel's view ray to the planet centre.
	vec3 centre = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz;
	vec3 dir = -VIEW;
	vec3 to_c = centre - VERTEX;
	float d = length(to_c - dir * dot(to_c, dir));

	float glow;
	if (d >= r_planet) {
		float h = clamp((d - r_planet) / max(r_atmo - r_planet, 1e-4), 0.0, 1.0);
		glow = pow(1.0 - h, falloff);
	} else {
		glow = disc_haze * pow(d / r_planet, 6.0);
	}
	ALBEDO = glow_color.rgb * glow * glow_strength;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

// Gate the glow on/off by the light reaching this point; brightness stays
// constant (set by glow_strength) wherever it is on.
void light() {
	float ndotl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	vec3 direct = ndotl * ATTENUATION * LIGHT_COLOR / PI;
	float strength = max(direct.r, max(direct.g, direct.b));
	float lit = smoothstep(light_threshold, light_threshold + threshold_softness + 1e-5, strength);
	DIFFUSE_LIGHT = max(DIFFUSE_LIGHT, vec3(lit));
}
