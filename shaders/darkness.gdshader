shader_type canvas_item;
// Fog of night. The camera keeps the player at screen center.
// `light` is the player's light radius as a fraction of the shorter screen side (set from Main),
// and `lights` holds up to 8 more light circles (lit braziers): xy = screen uv, z = radius (same unit).
// The bright areas match the gameplay radii where enemies count as lit.

uniform float light = 0.42;
uniform vec4 lights[8];
uniform int light_count = 0;
uniform float hurt = 0.0;     // 0..1 red pulse when the player is hit
uniform float cold = 0.0;     // 0..1 blue tint while the lantern is empty

float shadow(vec2 frag, vec2 center, float r, float side) {
	float d = length(frag - center) / side;
	return smoothstep(r * 0.85, r * 1.3, d);
}

void fragment() {
	vec2 screen = 1.0 / SCREEN_PIXEL_SIZE;
	float side = min(screen.x, screen.y);
	float dark = shadow(FRAGCOORD.xy, screen * 0.5, light, side);
	for (int i = 0; i < 8; i++) {
		if (i >= light_count) {
			break;
		}
		dark = min(dark, shadow(FRAGCOORD.xy, lights[i].xy * screen, lights[i].z, side));
	}
	dark *= 0.84;
	float d = length(FRAGCOORD.xy - screen * 0.5) / side;
	float red = hurt * 0.4 * smoothstep(0.15, 0.8, d);
	vec3 night = mix(vec3(0.01, 0.01, 0.04), vec3(0.02, 0.06, 0.16), cold);
	vec3 tint = mix(night, vec3(0.45, 0.02, 0.04), red / max(dark + red, 0.001));
	COLOR = vec4(tint, clamp(dark + red + cold * 0.12, 0.0, 0.92));
}
