shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
#include "res://src/rendering/shaders/skin83.gdshaderinc"

uniform float fear = 0.0;
instance uniform float wool = 0.0;
varying vec3 at;

void vertex() {
	at = VERTEX;
	if (wool <= 0.) VERTEX+=smoothstep(.049,.091,-at.z)*muscles84(at.xy*1000.,0.,0.,fear);
}

void fragment() {
	vec3 n = normalize(NORMAL);
	float key = max(dot(n, normalize(vec3(-0.77, 0.42, 0.34))), 0.0);
	float rim = max(dot(n, normalize(vec3(0.9, 0.4, -0.5))), 0.0);
	float detail = COLOR.r - COLOR.g;
	float hair = smoothstep(0.42, 0.48, COLOR.b) * (1.0 - smoothstep(0.56, 0.62, COLOR.b));
	float eye = smoothstep(0.66, 0.72, COLOR.b);
	float socket = length((vec2(abs(at.x), at.y) - vec2(0.042, 0.025)) * vec2(25.0, 40.0));
	float hollow = (1.0 - smoothstep(0.4, 1.18, socket)) * step(at.z, -0.035);
	float shade = 0.20 + 0.42 * key + rim * 0.28 + 0.26 * detail;
	shade *= 1.0 - (0.28 + fear * 0.64) * hollow;
	shade = mix(shade, 0.065 + 0.14 * key, hair);
	shade = mix(shade, (0.44 + detail * 0.47) * (1.0 - 0.94 * fear), eye);
	if (wool > 0.0) {
		shade = wool * (0.50 + 0.64 * key + 0.45 * rim) + 0.06 * rim;
	} else if (eye >= .5) {
		vec2 sight87=(VIEW*(mat3(VIEW_MATRIX)*mat3(MODEL_MATRIX))).xy;
		vec3 ball87=living_eye(vec3(shade),UV*1000.,vec2(0.),0.,sign(at.x),sight87);
		shade=mix(shade,sqrt(max(dot(ball87,vec3(.27,.61,.12)),0.))*(1.-.94*fear),.82*eye);
	} else {
		float front=smoothstep(.048,.09,-at.z);
		vec3 skin=living_skin(vec3(.3),at.xy*1000.,front,COLOR.b,at.y*1000.+42.,0.,0.);
		shade*=mix(1.,clamp(dot(skin,vec3(.27,.61,.12))*3.4,.37,1.37),.68*front);
	}
	ALBEDO = vec3(pow(clamp(shade, 0.02, 0.9), 2.2));
}
