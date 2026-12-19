// View from a hiding spot through narrow gaps between boards.
// Drawn on a CanvasLayer above the 3D image: black boards and colourless
// light in the gaps when a torch beam passes over (leak). No colours.
// Dust: boots on the boards over a cellar shake grey specks loose; they
// fall past the gaps, seen best where light comes through (Player.dust).
// Band: the torch spot passing along the gaps (TraumaEcho, the cellar of
// Act I remembered on the road); -1 - off, the whole gap takes the leak.
shader_type canvas_item;

uniform bool vertical = false;
uniform float slit_width = 0.12;
uniform float slit_count = 3.0;
uniform float leak = 0.0;
uniform float dust = 0.0;
uniform float dust_time = 0.0;
uniform float band = -1.0;
uniform float band_width = 0.18;

// The same material is used for a memory without a physical foreground.
// All the new values affect the opaque boards only. They never resize
// the slits or modulate the beam, and have no oscillator of their own.
uniform float shelter : hint_range(0.0, 1.0) = 0.0;
uniform int shelter_kind = 0; // 0 timber, 1 hay, 2 stove plaster
uniform float strain : hint_range(0.0, 1.0) = 0.0;
uniform float pressure : hint_range(0.0, 1.0) = 0.0;
uniform float impact : hint_range(0.0, 1.0) = 0.0;
uniform float impact_x : hint_range(0.0, 1.0) = 0.5;

float fleck(vec2 p) {
	vec3 v = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	v += dot(v, v.yzx + 33.33);
	return fract((v.x + v.y) * v.z);
}

float pulp(vec2 p) {
	vec2 cell = floor(p);
	vec2 a = fract(p);
	a = a * a * (3.0 - 2.0 * a);
	return mix(
		mix(fleck(cell), fleck(cell + vec2(1.0, 0.0)), a.x),
		mix(fleck(cell + vec2(0.0, 1.0)), fleck(cell + vec2(1.0)), a.x), a.y);
}

// One continuous piece of wood from the lower lip of one slit to the
// upper lip of the next. Fibres fork around each elliptical knot.
float timber(vec2 p, float plank, float fine) {
	float part = floor(p.x * 0.43);
	vec2 seed = vec2(part, plank) + 37.0;
	vec2 knot = vec2((part + 0.26 + 0.48 * fleck(seed)) / 0.43,
			0.54 * (fleck(seed.yx + 3.0) - 0.5));
	vec2 q = p - knot;
	q.y *= 1.85;
	float r2 = dot(q, q);
	p += vec2(plank * 3.74, plank * 1.08);
	float grain = pulp(p * vec2(1.4, 7.5)) - 0.5;
	p.y += 0.05 * grain + 0.009 * sin(7.7 * p.x + 2.0 * grain);
	p.y -= q.y * 0.40 * exp(-15.0 * r2);
	float ring = sqrt(r2) * (1.0 + 0.21 * grain);
	float bands = p.y * 34.0 + 1.45 * pulp(p * vec2(2.7, 23.0));
	float strand = pulp(vec2(p.x * 5.0, bands * 2.7));
	float hair = pulp(vec2(p.x * 38.0, (bands + strand * 0.08) * 5.0));
	float rings = 1.0 - smoothstep(0.035, 0.20, abs(fract(bands) - 0.5));
	float knot_rings = 1.0 - smoothstep(0.042, 0.24, abs(fract(ring * 18.0) - 0.5));
	rings = mix(knot_rings, rings, smoothstep(0.11, 0.22, ring));
	float wood = 0.29 + grain * 0.63 + 0.64 * strand + (hair - 0.5) * 0.49 * fine;
	wood -= 0.30 * rings * fine;
	// Thin lengthwise splits and the small raised lip on their lit side.
	float split = fract(p.y * 8.0 + 0.38 * strand) - 0.5;
	float broken = smoothstep(0.56, 0.80, pulp(p * vec2(0.98, 11.0)));
	wood += broken * (smoothstep(0.018, 0.038, abs(split)) - 1.0) * 0.56;
	wood += broken * (1.0 - smoothstep(0.005, 0.032, abs(split - 0.044))) * 0.22;
	wood *= 0.26 + 0.74 * smoothstep(0.04, 0.12, ring);
	return clamp(wood, 0.025, 1.1);
}

// Scatter short stalks, a joint, a split tip and a highlight on one side.
// Each bundle has a separate direction and density. A stem can hide the
// one behind it, so crossed stalks cast dark seams rather than glowing.
float straw(vec2 p, vec2 axis, float span, float pitch, float under) {
	vec2 v = vec2(dot(p, axis), dot(p, vec2(-axis.y, axis.x))) * vec2(span, pitch);
	v.x += fleck(vec2(floor(v.y), span)) * 11.0;
	vec2 id = floor(v) + pitch;
	float h = fleck(id);
	float l = fleck(id.yx + 7.38);
	float m = fleck(id + 4.12);
	vec2 at = fract(v);
	float join_at = 0.32 + h * 0.37;
	float end_at = 0.68 + l * 0.31;
	float t = at.x - join_at;
	float bend = (l - 0.5) * t + (m - 0.5) * abs(t) * 0.62;
	float ridge = 1.0 - smoothstep(0.006, 0.022, abs(t));
	float y = at.y - 0.5 + (h - 0.5) * 0.32 - bend;
	float r = (0.045 + 0.095 * m) * (1.0 + 0.44 * ridge);
	float broken = end_at - at.x + 0.24 * y - 0.018 * sin(36.0 * y + h);
	float taper = smoothstep(-0.02, 0.14, broken);
	float body = (1.0 - smoothstep(r * taper - 0.026, r * taper + 0.037, abs(y)))
			* smoothstep(0.0, 0.04, at.x) * smoothstep(0.0, 0.01, broken)
			* smoothstep(0.0, 0.08, min(at.y, 1.0 - at.y));
	float lit = 1.0 - smoothstep(0.06, 0.70, abs(y / r + 0.37));
	float glint = (0.35 + 0.58 * lit + 0.42 * ridge) * (0.24 + 1.40 * h);
	return mix(under, glint, body);
}

// A sliver along a split in the bevel, random length, taper and pitch.
float splinter(float x, float depth, float plank) {
	float run = x * 5.63;
	vec2 id = vec2(floor(run), plank + 10.1);
	float u = fract(run);
	float h = fleck(id);
	float y = depth - 0.020 - h * 0.034 - u * (fleck(id + 2.4) - 0.32) * 0.079;
	float w = (1.0 - u) * 0.012;
	return (1.0 - smoothstep(w, w + 0.0045, abs(y))) * smoothstep(0.0, 0.028, u)
			* (1.0 - smoothstep(0.32 + h * 0.5, 1.0, u));
}

float surface_luma(vec2 uv, float along, float cell, float lip, float side, vec2 pixel) {
	float plank = floor(cell + 0.5);
	float count = max(slit_count, 1.0);
	float aspect = vertical ? pixel.x / pixel.y : pixel.y / pixel.x;
	float scale = max(1.0, 2.2 / count);
	vec2 p = vec2(along * aspect * count, cell - plank);
	float fine = 1.0 - smoothstep(0.0035, 0.012, (vertical ? pixel.x : pixel.y) * count * scale);
	vec2 v = p * scale + vec2(plank * 4.9, plank);
	float material;
	if (shelter_kind == 1) {
		vec2 h = v + 0.015 * (pulp(v * 3.0) - 0.5);
		material = 0.024 + 0.21 * pulp(v * 70.0) + 0.11 * pulp(v * 138.0);
		material = straw(h, vec2(0.78, -0.63), 6.40, 41.0, material);
		material = straw(h, vec2(0.40, 0.92), 4.91, 33.0, material);
		material = straw(h, vec2(0.93, 0.37), 3.82, 25.0, material);
		material = straw(h, vec2(0.63, -0.78), 3.40, 18.0, material);
		material = straw(h, vec2(0.73, 0.68), 2.02, 13.0, material);
		material = straw(h, vec2(0.96, -0.28), 1.72, 10.0, material);
		material *= 0.78 + 0.72 * pulp(v * 6.3);
	} else if (shelter_kind == 2) {
		float chalk = pulp(v * 9.0);
		float pits = pulp(v * 115.0);
		material = 0.16 + 0.41 * chalk + 0.25 * pulp(v * 36.0)
				+ 0.21 * pits - 0.25 * (1.0 - smoothstep(0.09, 0.26, pits));
	} else {
		material = timber(p * scale, plank, fine);
	}
	float run = v.x + plank * 12.31;
	float chips = pulp(vec2(run * 36.0, plank)) * 0.75 + pulp(vec2(run * 118.0, plank)) * 0.25;
	// A broken bevel, its pale cut and a narrow strip in its own shadow.
	float depth = max(lip, 0.0) * scale;
	float bevel = 0.018 + 0.052 * chips * chips;
	float ridge = 1.0 - smoothstep(0.001, 0.008, abs(depth - bevel));
	float cut = 1.0 - smoothstep(bevel - 0.008, bevel + 0.006, depth);
	float light_side = mix(0.46, 1.0, side);
	float relief = light_side * (0.62 * ridge + 0.46 * cut) * (0.28 + 1.15 * chips);
	if (shelter_kind == 0) {
		relief += splinter(run, depth, plank) * (0.12 + light_side * 0.54);
	} else if (shelter_kind == 1) {
		relief *= material;
	}
	float grazing = exp(-7.2 * depth);
	float x = uv.x - impact_x;
	float step_light = impact * exp(-33.0 * x * x);
	vec2 border = abs(uv - 0.5) * 2.0;
	float corners = smoothstep(0.40, 1.38, length(border));
	float shadow = 1.0 - 0.44 * corners - 0.15 * strain - 0.135 * pressure;
	float fill = (0.009 + 0.133 * material) * shadow;
	float spill = (0.119 + 0.079 * leak + 0.036 * pressure) * grazing * material;
	float glint = (0.136 + 0.077 * leak + 0.14 * step_light) * relief;
	return min(0.31, fill + (spill + glint) * (1.0 - 0.34 * corners));
}

float hash(float x) {
	return fract(sin(x * 127.1) * 43758.5453);
}

// Falling grit: at most one grain per cell, drawn as a short vertical
// streak (it falls), of uneven brightness; 16:9 cells.
float specks(vec2 uv, float t) {
	vec2 grid = vec2(64.0, 36.0);
	vec2 p = uv;
	p.y -= t * 0.09;
	vec2 cell = floor(p * grid);
	float h = hash(cell.x * 13.1 + cell.y * 71.7);
	vec2 c = vec2(hash(cell.x * 5.3 + cell.y * 1.9), hash(cell.y * 3.7 + cell.x * 9.2));
	vec2 q = fract(p * grid) - c;
	q.y *= 0.4;
	float bright = 0.45 + 0.55 * hash(cell.x * 2.9 + cell.y * 17.3);
	return step(h, 0.3) * bright * (1.0 - smoothstep(0.05, 0.11, length(q)));
}

void fragment() {
	float along = vertical ? UV.y : UV.x;
	float across = vertical ? UV.x : UV.y;
	float cell = across * slit_count;
	float id = floor(cell);
	float f = fract(cell);
	// Uneven board edges.
	float wobble = (hash(id + floor(along * 18.0)) - 0.5) * 0.03;
	float half_w = slit_width * 0.5 * (0.7 + 0.6 * hash(id * 3.7));
	float d = abs(f - 0.5 + wobble);
	float open = 1.0 - smoothstep(half_w - 0.015, half_w + 0.015, d);
	// Torch light through the gaps: brightest at the middle of a gap, with
	// dust in it - a still pattern along the gap and a faint tremble, 4 %
	// twelve times a second: never a flash (docs/ARCHITECTURE.md, the
	// section on flashes; 15 % at that rate made up to 5.5 flashes a second).
	float core = 1.0 - smoothstep(0.0, half_w + 0.015, d);
	float seg = floor(along * 40.0);
	float flicker = 0.89 + 0.07 * hash(seg * 1.7 + 0.3) + 0.04 * hash(seg + floor(TIME * 12.0));
	float spot = band < -0.5 ? 1.0 : mix(0.2, 1.0, exp(-pow((along - band) / band_width, 2.0)));
	float light = open * leak * spot * (0.55 + 0.45 * core) * flicker;
	vec3 pm = vec3(0.92) * light;
	float a = 1.0 - open + light;
	if (shelter > 0.0 && open < 1.0) {
		float tone = surface_luma(UV, along, cell, d - half_w, step(0.5, f), SCREEN_PIXEL_SIZE);
		pm += vec3(tone * shelter * (1.0 - open));
	}
	// Dust: seen where the light falls through - in and just by the gaps,
	// hardly in the dark under the boards; a fine haze sifts along the gap.
	float near = 1.0 - smoothstep(half_w, half_w * 3.0 + 0.1, d);
	float haze = (1.0 - smoothstep(half_w * 0.5, half_w + 0.08, d))
			* (0.4 + 0.6 * hash(floor(along * 90.0) + floor(dust_time * 14.0)));
	float s = dust * (specks(UV, dust_time) * (0.06 + 0.94 * near) + 0.22 * haze);
	s = clamp(s, 0.0, 1.0);
	pm = pm * (1.0 - s) + vec3(0.62) * s;
	a = a * (1.0 - s) + s;
	COLOR = vec4(pm / max(a, 0.001), clamp(a, 0.0, 1.0));
}
