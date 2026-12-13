#include "res://src/rendering/shaders/enemy_distort.gdshaderinc"

// Same vertical distortion and head height as the capture camera. A gentler
// horizontal snap keeps teeth, eyelights and folds apart. Only the crown
// yields to a low ceiling; the armature never drives movement or collision.
vec3 creature_vertex(vec3 local, mat4 model, float t) {
	vec3 w = (model * vec4(local, 1.0)).xyz;
	float d = distortion_strength();
	float h = w.y - feet_origin.y;
	float head = smoothstep(1.35, 1.6, h);
	float torso = smoothstep(0.7, 1.2, h) * (1.0 - head);
	vec3 drawn = dix_distort_world(w, d, t);
	vec2 slim = feet_origin.xz + (w.xz - feet_origin.xz) *
		(1.0 - d * (0.07 * head + 0.13 * torso));
	drawn.xz = mix(slim, drawn.xz, 0.10);
	// The capsule and original helmet still govern the raycast in Enemy.
	float cap = clamp(stretch_cap, 0.0, 1.0);
	float limit = 1.82 + cap * (1.82 * 0.55 + 0.47 * 1.1);
	float base = 1.68 + min(d, cap) * (1.68 * 0.55 + 0.33 * 1.1);
	float height = drawn.y - feet_origin.y;
	float room = max(limit - base, 0.01);
	if (height > base) {
		float span = 0.53 * (1.0 + min(d, cap) * 1.65);
		drawn.y = feet_origin.y + base + min(room, (height - base) * min(1.0, room / span));
	}
	return (inverse(model) * vec4(drawn, 1.0)).xyz;
}

