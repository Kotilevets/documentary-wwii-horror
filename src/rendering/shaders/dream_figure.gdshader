shader_type spatial;

#include "res://src/rendering/shaders/enemy_distort.gdshaderinc"

uniform sampler2D base_color : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normals : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D metal_rough : filter_linear_mipmap_anisotropic;

void vertex() {
	VERTEX = dix_distort(VERTEX, MODEL_MATRIX, distortion_strength(), TIME);
}

void fragment() {
	// Against the doorway light the figure stays dark even as panic subsides.
	vec3 tint = texture(base_color, UV).rgb;
	ALBEDO = vec3(dot(tint, vec3(0.2126, 0.7152, 0.0722))) * 0.55;
	NORMAL_MAP = texture(normals, UV).rgb;
	vec2 factors = texture(metal_rough, UV).gb;
	ROUGHNESS = factors.x;
	METALLIC = factors.y;
}
