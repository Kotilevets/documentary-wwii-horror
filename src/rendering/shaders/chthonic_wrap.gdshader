shader_type spatial;
render_mode cull_disabled;
stencil_mode write, compare_always, 1;
#include "res://src/rendering/shaders/chthonic_shape.gdshaderinc"

varying vec3 weave;

void vertex() {
	weave = VERTEX;
	VERTEX = creature_vertex(VERTEX, MODEL_MATRIX, TIME);
}

void fragment() {
	float thread = 0.93 + 0.045 * sin(weave.x * 970.0) + 0.025 * sin(weave.y * 790.0);
	float fold = COLOR.r * thread * (0.87 + 0.13 * sin(UV.y * 9.0));
	ALBEDO = vec3(0.83, 0.009, 0.014) * fold;
	ROUGHNESS = 0.92;
	// Keep the folds readable in moonlight without adding a light to the scene.
	EMISSION = vec3(0.068, 0.0007, 0.001) * fold;
}

