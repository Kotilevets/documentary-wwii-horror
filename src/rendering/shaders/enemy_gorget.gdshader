// Feldgendarmerie gorget (Ringkragen): under distortion its upper edge grows
// trap teeth. Only the metal plate grows, leaving the chain intact.
shader_type spatial;

#include "res://src/rendering/shaders/enemy_distort.gdshaderinc"

uniform float teeth_count = 9.0;
uniform float teeth_height = 0.09;

void vertex() {
	float d = distortion_strength();
	if (VERTEX.y > 0.0 && COLOR.b > 0.5) {
		float saw = 1.0 - abs(fract(VERTEX.x * teeth_count * 2.0) - 0.5) * 2.0;
		VERTEX.y += saw * teeth_height * d;
	}
	VERTEX = dix_distort(VERTEX, MODEL_MATRIX, d, TIME);
}

void fragment() {
	ALBEDO = vec3(0.43 + 0.32 * (COLOR.r - COLOR.g));
	METALLIC = 0.9;
	ROUGHNESS = 0.35;
}
