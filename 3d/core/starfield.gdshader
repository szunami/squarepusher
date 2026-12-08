// Soft, twinkling star sprite for the background starfield particles.
// Each particle is a camera-facing quad; the star itself is a bright core
// with a faint halo, tinted by the particle's color.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform float brightness = 1.6;
uniform float twinkle_speed = 1.3;
uniform float twinkle_amount : hint_range(0.0, 1.0) = 0.45;

varying float twinkle;

float hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

void vertex() {
	// Billboard the quad toward the camera while keeping the particle's scale.
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(
		vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
		vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
		vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
		vec4(0.0, 0.0, 0.0, 1.0));

	// Per-star random phase and rate, derived from the star's position.
	float h = hash13(MODEL_MATRIX[3].xyz);
	float wave = 0.5 + 0.5 * sin(TIME * twinkle_speed * (0.4 + 1.2 * h) + h * 6.2831);
	twinkle = 1.0 - twinkle_amount * wave * step(0.35, h);
}

void fragment() {
	vec2 d = UV * 2.0 - 1.0;
	float r2 = dot(d, d);
	float core = exp(-r2 * 14.0);
	float halo = exp(-r2 * 4.0) * 0.2;
	float mask = (core + halo) * (1.0 - smoothstep(0.8, 1.0, r2));
	if (mask < 0.002) {
		discard;
	}
	ALBEDO = COLOR.rgb * mask * brightness * twinkle;
}
