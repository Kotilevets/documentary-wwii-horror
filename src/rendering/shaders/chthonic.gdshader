shader_type spatial;
render_mode cull_disabled;
#include "res://src/rendering/shaders/chthonic_surface.gdshaderinc"

void vertex() {
	bind_point = bind_at(VERTEX_ID);
	VERTEX = posed(VERTEX, bind_point, MODEL_MATRIX);
}

void fragment() {
	float id = round(UV.x);
	float c = COLOR.r;
	vec3 p = bind_point;
	float span = length(fwidth(p));
	float detail = 1.0 - smoothstep(0.0017, 0.013, span);
	// Oblique projections break up the pattern around the sides of limbs.
	vec2 cut = vec2(p.x + 0.62*p.z, p.y - 0.34*p.z);
	vec2 across = vec2(p.z - 0.53*p.x, p.y + 0.42*p.x);
	vec3 stain = pores(cut * vec2(27.0, 13.0) + vec2(19.2, 8.6));
	vec3 grain = pores(across * vec2(83.0, 46.0) + stain.gb * 1.9);
	vec3 fibres = pores(cut * vec2(207.0, 53.0) + grain.gb * 0.81 + stain.rb);
	vec3 fine = pores(across * 268.0 + grain.rg);
	float crease = (1.0 - smoothstep(0.015, 0.098, abs(grain.r - 0.46)))
			* smoothstep(0.21, 0.59, stain.g);
	float pits = smoothstep(0.62, 0.79, 0.6*fine.r + 0.4*grain.b);
	float wet = smoothstep(0.31, 0.71, 0.75*stain.r + 0.25*grain.g);
	float tooth = 0.80 + 0.31*stain.b + 0.17*(grain.g-0.5);
	float rough = 0.83 - 0.27*wet;
	float depth = 1.0;
	float rim = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 3.0);
	float light = 0.0;
	if (id == 1.0) {
		// Bleached, striated bone. The masked patrol wears paler porcelain.
		c *= (role > 1.5 ? 1.45 : 1.0);
		tooth += 0.30*(fibres.r-0.5) - 0.24*crease;
		rough = 0.71 - 0.19*wet;
		depth = 0.58;
		light = 0.020*c;
	} else if (id == 2.0) {
		depth = 0.28;
		rough = 0.91;
	} else if (id == 3.0) {
		light = 1.35 + 0.14*sin(secondary.x*2.4);
		tooth = 1.0;
		depth = 0.0;
	} else if (id == 4.0) {
		c *= (role > 0.5 && role < 1.5 ? 1.72 : 1.0);
		tooth += 0.25*(grain.b-0.5) - 0.26*pits;
		rough = 0.65 - 0.22*wet;
		depth = 0.61;
	} else if (id == 5.0) {
		c *= 0.5 + 0.55*UV.y;
		tooth += 0.34*(fibres.r-0.5) - 0.17*wet;
		rough = 0.87 - 0.39*wet;
	} else if (id == 6.0) {
		tooth += 0.18*(grain.b-0.5) - 0.38*pits;
		rough = 0.49 + 0.26*grain.r;
		depth = 0.72;
	} else {
		// Weathered, fluted hide with raised dry edges and darker hollows.
		tooth += 0.35*(fibres.r-0.5) - 0.39*crease - 0.23*pits;
		light = 0.008*c;
	}
	float height = 0.0015*(grain.g - 0.46*crease) + 0.00072*(fibres.r - 0.41*pits);
	NORMAL = weathered_normal(NORMAL, VERTEX, height, detail*depth);
	ALBEDO = vec3(c * max(0.24, tooth));
	METALLIC = id == 6.0 ? 0.63 : 0.04;
	ROUGHNESS = clamp(rough + 0.08*(fine.b-0.5), 0.43, 1.0);
	// Keep the sockets and eye lights intact. The same rain hits the
	// patrol's two silhouettes and travels with the skinned surface.
	if (patrol_wetness > 0.0 && id != 2.0 && id != 3.0) {
		float wick = smoothstep(0.0, 0.93, patrol_wetness + (stain.b - 0.5) * 0.46);
		float film = mix(patrol_wetness, wick, 0.6) * smoothstep(0.0, 0.24, patrol_wetness);
		float hard = (id == 1.0 || id == 6.0) ? 1.0 : 0.0;
		float sparkle = detail * smoothstep(0.76, 0.94, fine.g) * smoothstep(0.5, 0.86, grain.g);
		ALBEDO *= 1.0 - film * (0.39 - 0.23 * hard);
		ALBEDO += vec3(film * (0.17 * sparkle + rim * (0.011 + 0.032 * fibres.r)));
		ROUGHNESS = max(0.17, ROUGHNESS - film * (0.27 + 0.12 * sparkle));
	}
	EMISSION = vec3(light + (0.0045 + 0.003*wet)*rim*step(0.02, c));
}

