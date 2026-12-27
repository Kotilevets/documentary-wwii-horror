// Sculpt controls expressed in mm in the unposed portrait. X widens the
// mandible, Y projects the dorsum, Z fills the cheeks, W lowers the chin.
uniform vec4 sculpt92=vec4(0.);

// Elliptical pad and its two first derivatives, with compact support.
// The derivative is zero at both extremities, including the mirror plane.
vec3 pad92(vec2 mm92,vec2 centre92,vec2 radius92) {
	vec2 v92=(mm92-centre92)/radius92;
	float w92=max(0.,1.-dot(v92,v92));
	return vec3(w92*w92,-4.*w92*v92/radius92);
}

void contour92(inout vec3 pos92,inout vec3 norm92,vec3 p92,float tag92) {
	if(tag92<.19 || tag92>.58 || p92.z>=-18. || p92.y>48.) return;
	float side92=sign(p92.x);
	vec2 mm92=vec2(abs(p92.x),p92.y);
	vec3 jaw92=pad92(mm92,vec2(63.,-55.),vec2(43.,49.))*sculpt92.x;
	vec3 cheek92=pad92(mm92,vec2(54.,-14.),vec2(34.,31.))*sculpt92.z;
	vec3 nose92=pad92(mm92,vec2(0.,-3.),vec2(21.,30.))*sculpt92.y;
	vec3 chin92=pad92(mm92,vec2(0.,-79.),vec2(54.,26.))*sculpt92.w;
	vec3 sx92=side92*(jaw92+.54*cheek92);
	vec3 sy92=-chin92;
	vec3 sz92=-nose92-cheek92-.26*chin92;
	float v92=clamp((-p92.z-18.)/54.,0.,1.);
	float weight92=v92*v92*(3.-2.*v92);
	vec3 delta92=vec3(sx92.x,sy92.x,sz92.x);
	pos92+=delta92*(.001*weight92);
	// Inverse-transpose to first order. Keep the texture's rest chart
	// independent of this deformation, like the existing speech offsets.
	vec3 tilt92=norm92.x*sx92+norm92.y*sy92+norm92.z*sz92;
	norm92=normalize(norm92-vec3(side92*weight92*tilt92.y,weight92*tilt92.z,
					-tilt92.x*v92*(1.-v92)/9.));
}
