// Per camera, disabled outside the first izba. Preserve the actual timber
// grain by grading the scene's measured luminance at the two receivers.
uniform sampler2D pane_depth : hint_depth_texture, filter_nearest, repeat_disable;
instance uniform vec2 pane_light = vec2(-1.0);
instance uniform vec4 pane_north = vec4(0.0, 0.0, 1.5, 0.0);
instance uniform vec4 pane_west = vec4(0.0, 0.0, 1.5, 0.0);

// Position is in metres relative to the moving skull, +Y up.
float pane_outline(vec2 p, float facing) {
	float skull = (length((p - vec2(0.0, -0.016)) / vec2(0.098, 0.126)) - 1.0) * 0.1;
	float crown = (length((p - vec2(0.0, 0.058)) / vec2(0.134, 0.108)) - 1.0) * 0.11;
	crown = max(crown, 0.002 - p.y);
	float brim = max(abs(p.x) - 0.153, abs(p.y - 0.009) - 0.016);
	float collar = max(abs(p.x) - 0.082, abs(p.y + 0.123) - 0.080);
	float width = mix(0.159, 0.268, facing);
	float shoulder = max(abs(p.x) - width, p.y + 0.133 + 0.086 * pow(abs(p.x) / width, 2.0));
	return min(min(skull, crown), min(brim, min(collar, shoulder)));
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
	float umbra = strength * (1.0 - smoothstep(-blur, blur, pane_outline((at - body.xy) / body.z, body.w)));
	float opening = smoothstep(-0.045, 0.055, rim);
	float bars = smoothstep(0.003, 0.053, min(abs(at.x), abs(at.y - 0.075)));
	float pattern = (0.13 + 0.87 * bars) * (1.0 - 0.38 * dot(at, at));
	float lit = value + pattern * 0.82 * value * (1.0 - value);
	return mix(value, mix(lit, value * 0.52, umbra), opening);
}
