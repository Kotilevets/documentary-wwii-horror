// Each vec3 holds relief in mm, its derivative along the circumference
// (per radian) and its derivative along the neck (per unit height).
// The value and its first two derivatives vanish at the edges.
vec3 strip103(float distance103, float halfwidth103, vec2 gradient103) {
	float q103=distance103/halfwidth103;
	float r103=max(0.,1.-q103*q103);
	return r103*r103*vec3(r103,-6.*q103/halfwidth103*gradient103);
}

vec3 product103(vec3 a103, vec3 b103) {
	return vec3(a103.x*b103.x,a103.yz*b103.x+a103.x*b103.yz);
}

// drive = phonation, facial effort, maturity. Everything follows the
// current head relative to its collar, including a held or revisited pose.
void neck_bend103(inout vec3 p103, inout vec3 n103, vec2 radial103, float y103,
		mat3 head103, mat3 collar103, float low103, vec3 drive103) {
	if (y103<=-153. || y103>=-73.) return;
	vec3 right103=normalize(collar103[0]);
	vec3 back103=normalize(collar103[2]);
	vec3 up103=normalize(cross(back103,right103));
	// Sines avoid Euler wrapping. Positive yaw turns the face toward -X;
	// the band on +X shortens. A lateral tilt shortens its own side.
	float yaw103=dot(head103[2],right103);
	float lean103=-dot(head103[0],up103);
	float pitch103=-dot(head103[2],up103);
	float x103=radial103.x;
	float z103=radial103.y;
	float side103=2.*smoothstep(-.45,.45,x103)-1.;
	float t103=(y103+153.)/80.;
	float v103=t103*(1.-t103);
	vec3 window103=vec3(16.*v103*v103,0.,32.*v103*(1.-2.*t103));
	vec3 effort103=clamp(drive103,vec3(0.),vec3(1.));
	float voice103=effort103.x;
	float stress103=effort103.y;
	float adult103=smoothstep(.08,.40,effort103.z);

	// Split the sternocleidomastoid into a narrower sternal head and a
	// broad clavicular head which converge just below the mastoid.
	float turn103=side103*(yaw103+.57*lean103);
	float active103=clamp(.81*turn103+.44*max(0.,-pitch103)+.24*stress103+.09*voice103,-.35,1.);
	float slope103=.93+.071*active103;
	float d103=z103+.718-slope103*t103;
	vec2 grad103=vec2(x103,-slope103);
	vec3 cord103=strip103(d103,.35-.058*active103,grad103);
	vec3 fan103=strip103(d103-.41*(1.-t103),.43,grad103+vec2(0.,.41));
	vec3 groove103=strip103(d103+.278,.225,grad103);
	vec3 rise103=(1.01+2.17*active103)*cord103+(.62+.98*active103)*fan103
			-(.27+.54*active103)*groove103;
	rise103*=.58+.42*adult103;

	// Nape and lateral planes. The compressed side rolls out gently and
	// the opposite side lengthens. Preserve a channel above the spine.
	float rear103=max(.0,pitch103)+.41*max(.0,side103*lean103)+.17*stress103;
	rise103+=1.57*rear103*strip103(z103-.63-.19*t103,.39,vec2(x103,-.19));
	rise103+=1.16*vec3(x103*lean103+z103*pitch103,x103*pitch103-z103*lean103,.0);
	vec3 front103=strip103(x103,.56,vec2(-z103,0.))*step(z103,0.);
	vec3 fold103=strip103(t103-.42,.16,vec2(0.,1.));
	rise103-=1.13*max(0.,-pitch103)*product103(front103,fold103);

	// Speech shifts the relief under the hyoid as well as lifting the
	// skin. Subtract the resting larynx already present in the carving.
	float lift103=.041*voice103+.014*stress103;
	vec3 larynx103=strip103(t103-.406-lift103,.20,vec2(.0,1.));
	vec3 rest103=strip103(t103-.406,.20,vec2(.0,1.));
	vec3 hyoid103=strip103(t103-.623,.246,vec2(.0,1.));
	rise103+=product103(front103,(.64+.71*adult103)*(larynx103-rest103)
			+(.72*voice103+.31*stress103)*hyoid103);
	vec3 lift_skin103=(1.78*voice103+.48*stress103)*product103(front103,
			strip103(t103-.54,.40,vec2(.0,1.)));

	// Project both slopes onto the moving tangent plane. This is the same
	// displacement for the mesh and its normal, even on the silver pass.
	vec3 axis103=vec3(x103,.0,z103);
	vec3 root103=collar103*axis103;
	vec3 out103=normalize(mix(head103*axis103,normalize(root103),low103));
	vec3 along103=normalize(mix(head103[1],normalize(collar103[1]),low103));
	vec3 around103=normalize(cross(out103,along103));
	along103=cross(around103,out103);
	float radius103=clamp(length(root103),.035,.085);
	float height103=clamp(length(collar103[1]),.049,.105);
	float scale103=.001*clamp(radius103/.060,.72,1.08);
	rise103=scale103*product103(rise103,window103);
	lift_skin103=scale103*product103(lift_skin103,window103);
	p103+=out103*rise103.x+along103*lift_skin103.x;
	vec2 dn103=(dot(n103,out103)*rise103.yz+dot(n103,along103)*lift_skin103.yz)
			/vec2(radius103,height103);
	dn103=clamp(dn103,vec2(-.38),vec2(.38));
	n103=normalize(n103-around103*dn103.x-along103*dn103.y);
}
