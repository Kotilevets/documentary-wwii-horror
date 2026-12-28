// Local chest axes. The fourth component gives socket height.
// Sleeve meshes share the shader but have zero shoulder weights.
instance uniform vec4 left102;
instance uniform vec4 right102;
instance uniform vec2 frame102;

void clavicle102(inout vec3 point, inout vec3 normal_in) {
	float width102 = frame102.y;
	float lateral = point.x - frame102.x;
	vec4 socket_shift = lateral < 0.0 ? left102 : right102;
	if (width102 < .01 || socket_shift.w < .01) { return; }
	// The medial end remains at the sternum. Fade the lateral motion
	// into the blade below and the collar above. Use actual chest width
	// to keep the boy's curve proportional to the smaller jacket.
	float u = clamp((abs(lateral) / width102 - .24) / .76, 0., 1.);
	float h = (point.y - socket_shift.w) / width102;
	float low = clamp((h + 1.05) / 1.12, 0., 1.);
	float high = clamp((.69 - h) / .54, 0., 1.);
	vec3 q = vec3(u,low,high);
	vec3 bell = q*q*(3. - 2.*q);
	vec3 slope = 6.*q*(1. - q);
	float weight = bell.x*bell.y*bell.z;
	vec3 offset = socket_shift.xyz*.76;
	point += offset*weight;
	// Inverse transpose of I + offset * gradient^T. Keep the normals
	// coherent as the fabric lifts instead of freezing the highlights.
	vec3 grad = vec3(sign(lateral)*slope.x*bell.y*bell.z/.76,
		bell.x*(slope.y*bell.z/1.12 - bell.y*slope.z/.54),0.)/width102;
	normal_in = normalize(normal_in-grad*dot(normal_in,offset)/max(.25,1.+dot(grad,offset)));
}
