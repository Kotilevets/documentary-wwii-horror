#include "res://src/rendering/shaders/scapula103.gdshaderinc"
// Local chest axes. The fourth component gives socket height.
// Sleeve meshes share the shader but have zero shoulder weights.
instance uniform vec4 left102;
instance uniform vec4 right102;
instance uniform vec2 frame102;

// Local garment bounds. A single quilted panel in the roadside
// shelter contains two torsos with separate clocks.
instance uniform vec4 cage103;
instance uniform vec4 air103;
instance uniform vec2 daughter103;

void breath103(inout vec3 point, inout vec3 n) {
	if (cage103.z<.01) { return; }
	bool girl = air103.w>1.5 && point.x>.015;
	vec4 cut = girl ? vec4(.185,.021,.134,.328) : cage103;
	vec2 air = girl ? daughter103 : air103.xy;
	float facing = sign(air103.w);
	float span = cut.w-cut.y;
	float t = (point.y-cut.y)/span;
	if (t<=.0 || t>=1.12) { return; }
	float depth = girl ? .052 : air103.z;
	float axis = cut.x;
	// The baby lies diagonally across her mother's lap.
	float lean = depth>.21 ? .52 : 0.;
	axis += (point.y-.81)*lean;
	vec3 q = point-vec3(axis,0.,depth);
	vec2 u = (vec2(t)-vec2(.676,.308))/vec2(.444,.308);
	vec2 band = max(vec2(0.),1.-u*u);
	vec2 weight = air*band*band;
	vec2 dy = -4.*u*band*air/(vec2(.444,.308)*span);
	// The ribs widen laterally and lift the sternum. Abdominal movement
	// follows lower down, with less motion of the back.
	vec3 rib = vec3(.022*q.x,.009*cut.z,.029*q.z+.008*cut.z*facing);
	vec3 belly = vec3(.011*q.x,.002*cut.z,.024*q.z+.010*cut.z*facing);
	vec2 stretch = vec2(.022,.029)*weight.x+vec2(.011,.024)*weight.y;
	vec3 along = rib*dy.x+belly*dy.y;
	along.x -= lean*stretch.x;
	point += rib*weight.x+belly*weight.y;
	// The local Jacobian is diagonal except for its vertical column.
	n.xz /= 1.+stretch;
	n.y = (n.y-dot(n.xz,along.xz))/(1.+along.y);
	n = normalize(n);
	float axis104=cut.x+(point.y-.81)*lean;
	ribs104(point,n,point-vec3(axis104,cut.y,depth),span,cut.z,facing,lean,air);
}

void clavicle102(inout vec3 point, inout vec3 normal_in) {
	breath103(point,normal_in);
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
	float forwardS=sign(air103.w);
	blade103(point,normal_in,vec3(frame102.x,socket_shift.w,air103.z),width102,
		forwardS,forwardS*socket_shift.z/(.14*width102),socket_shift.y/(.12*width102));
}
