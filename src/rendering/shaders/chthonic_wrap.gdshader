shader_type spatial;
render_mode cull_disabled;
stencil_mode write, compare_always, 1;
#include "res://src/rendering/shaders/chthonic_surface.gdshaderinc"

void vertex() {
	bind_point = bind_at(VERTEX_ID);
	VERTEX = posed(VERTEX, bind_point, MODEL_MATRIX);
	// Only the loose ends below the knot trail the step. The five bound
	// layers and the attachment to LeftArm remain fixed to the arm.
	float loose = smoothstep(0.376, 0.468, bind_point.x) *
			(1.0 - smoothstep(1.212, 1.31, bind_point.y));
	VERTEX.xz += secondary.zw * loose / max(0.001, length(MODEL_MATRIX[0].xyz));
}

void fragment() {
	vec2 p = vec2(bind_point.x + 0.54*bind_point.z, bind_point.y - 0.41*bind_point.z);
	float detail = 1.0 - smoothstep(0.001, 0.007, length(fwidth(p)));
	vec3 wash = pores(p*26.0 + vec2(14.85, 7.57));
	vec3 thread = pores(p*vec2(79.0, 341.0) + wash.rg);
	vec3 cross_thread = pores(p*vec2(298.0, 67.0) + wash.bg);
	float wet = smoothstep(0.25, 0.78, wash.g + (thread.r-0.5)*0.28);
	float worn = smoothstep(0.62, 0.83, 0.57*wash.r + 0.24*thread.g + 0.19*cross_thread.b);
	float weave = 0.94 + 0.15*(thread.b + cross_thread.g - 1.0);
	float fold = COLOR.r * weave * (0.87 + 0.13*sin(UV.y*9.0));
	float height = 0.00043*(thread.b + cross_thread.g) + 0.0012*wash.r;
	NORMAL = weathered_normal(NORMAL, VERTEX, height, detail*0.76);
	// This is the original red armband, the only stencil-marked surface.
	ALBEDO = mix(vec3(0.83, 0.009, 0.014), vec3(0.94, 0.041, 0.039), worn) * fold * (1.0-0.19*wet);
	ROUGHNESS = 0.92 - 0.38*wet + 0.03*worn;
	float damp = patrol_wetness * (0.68 + 0.32 * wash.b);
	ALBEDO *= 1.0 - 0.26 * damp;
	ROUGHNESS -= 0.23 * damp;
	EMISSION = vec3(0.068, 0.0007, 0.001) * fold;
}

