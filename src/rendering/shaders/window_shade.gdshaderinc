// Per camera, disabled outside the first izba. Preserve the actual timber
// grain by grading the scene's measured luminance at the two receivers.
uniform sampler2D pane_depth : hint_depth_texture, filter_nearest, repeat_disable;
instance uniform vec2 pane_light = vec2(-1.0);
instance uniform vec4 pane_north = vec4(0.0, 0.0, 1.5, 0.0);
instance uniform vec4 pane_west = vec4(0.0, 0.0, 1.5, 0.0);
instance uniform vec2 profile_north = vec2(0.0);
instance uniform vec2 profile_west = vec2(0.0);
instance uniform vec4 shoulders_north = vec4(0.0);
instance uniform vec4 shoulders_west = vec4(0.0);
instance uniform vec4 sleeve_north = vec4(0.0);
instance uniform vec4 sleeve_west = vec4(0.0);

float pane_limb(vec2 p, vec2 a, vec2 b, float start, float end) {
	vec2 d = b - a;
	float t = clamp(dot(p - a, d) / max(dot(d, d), 0.00001), 0.0, 1.0);
	return length(p - a - t * d) - mix(start, end, t);
}

// Work in metres around the skull. The face turns independently of the
// coat. The helmet skirt follows the back of the neck, the peak the gaze.
float pane_head(vec2 p, vec2 look, bool cap) {
	vec2 q = p + vec2(-p.y, p.x) * look.y;
	float side = look.x;
	float skull = length(q - vec2(0.0, 0.015)) - 0.108;
	float jaw = pane_limb(q, vec2(0.0, -0.018), vec2(0.053 * side, -0.101), 0.093, 0.041);
	float nose = pane_limb(q, vec2(0.088 * side, 0.006), vec2(0.120 * side, -0.041), 0.018, 0.011);
	float face = min(skull, min(jaw, nose));
	if (cap) {
		float crown = max(abs(q.x - 0.011 * side) - 0.133, abs(q.y - 0.101) - 0.045);
		float peak = pane_limb(q, vec2(0.0, 0.056), vec2(0.177 * side, 0.027), 0.022, 0.009);
		return min(face, min(crown, peak));
	}
	float crown = max(length(q - vec2(0.0, 0.033)) - 0.137, 0.016 - q.y);
	float skirt = max(abs(q.x + 0.024 * side) - 0.137, abs(q.y - 0.014) - 0.040);
	skirt = max(skirt, 0.021 * smoothstep(-0.02, 0.045, q.x * side) - 0.011 - q.y);
	float brim = pane_limb(q, vec2(0.0, 0.028), vec2(0.162 * side, 0.009), 0.019, 0.013);
	return min(face, min(crown, min(skirt, brim)));
}

float pane_outline(vec2 at, vec4 body, bool north) {
	vec2 p = (at - body.xy) / body.z;
	float head = pane_head(p, north ? profile_north : profile_west, body.w > 0.5);
	vec4 shoulders = ((north ? shoulders_north : shoulders_west) - body.xyxy) / body.z;
	vec4 arm = ((north ? sleeve_north : sleeve_west) - body.xyxy) / body.z;
	vec2 mid = (shoulders.xy + shoulders.zw) * 0.5;
	float collar = pane_limb(p, vec2(0.0, -0.121), mid, 0.091, 0.138);
	float width = max(0.149, 0.5 * abs(shoulders.x - shoulders.z) + 0.072);
	float dx = abs(p.x - mid.x) / width;
	float coat = max((dx - 1.0) * width, p.y - mid.y - 0.109 + 0.072 * dx * dx);
	float upper = pane_limb(p, shoulders.zw, arm.xy, 0.08, 0.066);
	float cuff = pane_limb(p, arm.xy, arm.zw, 0.065, 0.035);
	float glove = pane_limb(p, arm.zw, arm.zw + 0.15 * (arm.zw - arm.xy), 0.05, 0.034);
	return min(min(head, min(collar, coat)), min(upper, min(cuff, glove)));
}

float pane_grade(float value, vec3 world) {
	bool north = abs(world.z - 8.3) < 0.012;
	if (!north && abs(world.x - 2.8) >= 0.012) {
		return value;
	}
	vec2 at = north ? world.xy - vec2(-0.2, 1.23) : world.zy - vec2(5.08, 1.23);
	vec2 edge = vec2(0.60, 0.45) - abs(at);
	float rim = min(edge.x, edge.y);
	if (rim < -0.045) {
		return value;
	}
	vec4 body = north ? pane_north : pane_west;
	float strength = north ? pane_light.x : pane_light.y;
	float blur = 0.012 + 0.014 * (body.z - 1.5);
	float umbra = 0.0;
	if (strength > 0.0) {
		umbra = strength * (1.0 - smoothstep(-blur, blur, pane_outline(at, body, north)));
	}
	float opening = smoothstep(-0.045, 0.055, rim);
	float bars = smoothstep(0.003, 0.053, min(abs(at.x), abs(at.y - 0.075)));
	float pattern = (0.13 + 0.87 * bars) * (1.0 - 0.38 * dot(at, at));
	float lit = value + pattern * 0.82 * value * (1.0 - value);
	return mix(value, mix(lit, value * 0.52, umbra), opening);
}
