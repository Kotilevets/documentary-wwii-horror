// Sculpt controls expressed in mm in the unposed portrait. X widens the
// mandible, Y projects the dorsum, Z fills the cheeks, W lowers the chin.
uniform vec4 sculpt92=vec4(0.);
#include "res://src/rendering/shaders/throat97.gdshaderinc"

// Elliptical pad and its two first derivatives, with compact support.
// The derivative is zero at both extremities, including the mirror plane.
vec3 pad92(vec2 mm92,vec2 centre92,vec2 radius92) {
	vec2 v92=(mm92-centre92)/radius92;
	float w92=max(0.,1.-dot(v92,v92));
	return vec3(w92*w92,-4.*w92*v92/radius92);
}

void contour92(inout vec3 pos92,inout vec3 norm92,vec3 p92,float tag92) {
	if(tag92<.19 || tag92>.58 || p92.z>=-18. || p92.y>68.) return;
	float side92=sign(p92.x);
	vec2 mm92=vec2(abs(p92.x),p92.y);
	vec3 jaw92=pad92(mm92,vec2(63.,-55.),vec2(43.,49.))*sculpt92.x;
	vec3 cheek92=pad92(mm92,vec2(54.,-14.),vec2(34.,31.))*sculpt92.z;
	vec3 nose92=pad92(mm92,vec2(0.,-3.),vec2(21.,30.))*sculpt92.y;
	vec3 chin92=pad92(mm92,vec2(0.,-79.),vec2(54.,26.))*sculpt92.w;
	vec3 sx92=side92*(jaw92+.54*cheek92);
	vec3 sy92=-chin92;
	vec3 sz92=-nose92-cheek92-.26*chin92;
	// Rotate the lobule separately from the bridge. The child profiles
	// turn slightly upwards. Neither pad reaches an eyelid or a lip.
	vec3 lobule98=pad92(mm92,vec2(0.,-9.),vec2(15.,14.));
	vec3 ridge98=pad92(mm92,vec2(0.,12.),vec2(10.5,13.));
	sy92-=.49*sculpt92.y*lobule98;
	sz92-=(.33*sculpt92.y+.27*bias94.x)*ridge98;
	// Each pad carries its local derivatives. Use signed centre offsets
	// without mirroring the nose and chin together with jaw width.
	vec3 mand94=pad92(mm92,vec2(64.,-52.),vec2(42.,43.));
	vec3 malar94=pad92(mm92,vec2(56.,-13.),vec2(35.,27.));
	vec3 temple94=pad92(mm92,vec2(76.,33.),vec2(18.,34.));
	vec3 mental94=pad92(mm92,vec2(0.,-80.),vec2(43.,23.));
	vec3 axis94=pad92(mm92,vec2(0.,-5.),vec2(26.,29.));
	vec3 ala94=pad92(mm92,vec2(12.,-11.),vec2(12.,17.));
	sx92+=side92*(frame94.x*mand94+frame94.y*malar94-frame94.z*temple94+relief94.y*ala94);
	sx92+=bias94.x*axis94+bias94.z*mental94;
	sx92-=.36*bias94.x*ridge98;
	sy92+=side92*(bias94.w*mand94+.72*bias94.y*malar94);
	sz92+=.48*frame94.z*temple94-frame94.w*mental94-.63*frame94.y*malar94;
	float v92=clamp((-p92.z-18.)/54.,0.,1.);
	float weight92=v92*v92*(3.-2.*v92);
	vec3 delta92=vec3(sx92.x,sy92.x,sz92.x);
	pos92+=delta92*(.001*weight92);
	// Inverse-transpose to first order. Keep the texture's rest chart
	// independent of this deformation, like the existing speech offsets.
	vec3 tilt92=norm92.x*sx92+norm92.y*sy92+norm92.z*sz92;
	norm92=normalize(norm92-vec3(side92*weight92*tilt92.y,weight92*tilt92.z,
					-tilt92.x*v92*(1.-v92)/9.));
	soft_normal94(norm92,p92.xy,weight92);
	smile_normal99(norm92,p92.xy,smoothstep(49.,91.,-p92.z));
}
