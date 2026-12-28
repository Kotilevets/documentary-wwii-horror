// One unwrapped chart for the hand rigs. Distances are millimetres,
// +X is radial (toward the thumb), +Y runs from wrist to knuckles.
// drive = opposition of the thumb, finger flexion, weight on the palm.
float hill106(vec2 p,vec2 span){
	vec2 d=p/span;
	float t=max(0.,1.-dot(d,d));
	return t*t;
}

float border106(vec2 q){
	return smoothstep(0.,19.,q.y)*(1.-smoothstep(83.,104.,q.y))*
		(1.-smoothstep(28.,36.,abs(q.x)));
}

float arch106(vec2 q,float face,vec3 drive){
	// Opposition brings the thenar pad inwards. Across the transverse
	// arch it is the outer metacarpals that roll up to receive the grip.
	float dorsal=smoothstep(.04,.72,face);
	float volar=smoothstep(.04,.72,-face);
	float pinch=drive.x;
	float fold=drive.y;
	float force=drive.z;
	float ball=hill106(q-vec2(23.-5.*pinch,49.+5.*pinch),vec2(15.,26.));
	float heel=hill106(q-vec2(-24.+3.*fold,53.+8.*fold),vec2(14.,31.));
	float cup=hill106(q-vec2(.0,59.),vec2(18.,26.));
	float pad=hill106(q-vec2(-4.,78.),vec2(30.,13.));
	float palm=(1.68*pinch+.45*force)*ball+(1.54*fold+.39*force)*heel
		-(.38*pinch+.83*fold+.26*force)*cup+.84*fold*pad;
	// On the back a low ridge follows the transverse arch. The skin
	// over the first web tightens as the thumb moves across the palm.
	float crest=hill106(q-vec2(-4.,63.),vec2(27.,29.));
	float web=hill106(q-vec2(23.,68.),vec2(11.,20.));
	float back=(.93*fold+.33*force)*crest+.86*pinch*web-.45*fold*heel;
	return border106(q)*(volar*palm+dorsal*back);
}

// Two dorsal collectors and branching tributaries. Branches meet their
// parent exactly before fanning out near the metacarpal heads. Geometry
// uses the broad component, fragments resolve the narrow vessel walls.
float veins106(vec2 q,float face,vec3 drive,float seed,float age106,float blur){
	if(face<=.14 || q.y<=0. || q.y>=104.)return .0;
	vec2 key=fract(vec2(seed+.37,seed+.73)*vec2(.75487767,.56984029))-.5;
	float y=q.y;
	float u=smoothstep(29.+key.y*14.,83.,y);
	float wave=sin(.108*y+key.x*5.);
	float bend=sin(.065*y+key.y*4.);
	float radial=10.+8.*key.x+3.1*wave+.088*y-u*5.;
	float outer=-10.+6.*key.y+3.9*bend-.087*y;
	float s=smoothstep(39.+key.x*17.,88.,y);
	vec4 paths=vec4(radial,outer,mix(radial,24.+key.y*5.,s),mix(outer,-2.+key.x*6.,u));
	vec4 fade=vec4(1.,.87,.79*smoothstep(.0,.13,s),.85*smoothstep(.0,.13,u));
	vec4 radius=vec4(1.97,1.79,1.36,1.39)*mix(1.,.74,s);
	vec4 d=(q.x-paths)/(radius+blur);
	vec4 track=exp(-d*d)*fade;
	float profile=max(max(track.x,track.y),max(track.z,track.w));
	float scale=mix(.17,1.,smoothstep(.10,.71,age106));
	float fill=.58+.24*drive.y+.18*drive.z;
	float ends=smoothstep(1.,18.,y)*(1.-smoothstep(72.,96.,y));
	return profile*scale*fill*ends*smoothstep(.14,.72,face)*(1.-smoothstep(26.,34.,abs(q.x)));
}

float palm_mm106(vec2 q,float face,vec3 drive,float seed,float age106,float free_pad){
	float rise=arch106(q,face,drive);
	// Keep the fitted contact patch of a closed grip. Neighbouring soft
	// tissue is free to rise, while the fingers and nails stay anchored.
	rise*=mix(free_pad,1.,smoothstep(-.4,.0,face));
	return rise+.24*veins106(q,face,drive,seed,age106,1.35);
}

float folds106(vec2 q,float face,vec3 drive){
	float fold=q.y-72.+.14*q.x+.004*q.x*q.x;
	float thumb=q.x-5.+.026*(q.y-49.);
	float thenar=thumb-.012*(q.y-49.)*(q.y-49.)+drive.x*2.;
	float crease=exp(-.74*fold*fold)*drive.y;
	crease+=exp(-.81*thenar*thenar)*drive.x*hill106(q-vec2(9.,49.),vec2(20.,32.));
	return crease*border106(q)*smoothstep(.17,.72,-face);
}

// Compute the normal from the same millimetre displacement, in view
// space. This also handles mirroring, skewed wrists and rotated grips.
void palm_surface106(vec2 q,float face,vec3 drive,float seed,float age106,float free_pad,vec3 point,
		inout vec3 normal,inout vec3 tint106,inout float finish106){
	vec3 dx=dFdx(point)*1000.;
	vec3 dy=dFdy(point)*1000.;
	float pixel=max(length(dx),length(dy));
	float detail=1.-smoothstep(.62,2.52,pixel);
	float vein=veins106(q,face,drive,seed,age106,.0);
	float crease=folds106(q,face,drive);
	float rise=palm_mm106(q,face,drive,seed,age106,free_pad);
	float height=rise+.25*vein-.20*crease;
	vec3 across=cross(dy,normal);
	vec3 along=cross(normal,dx);
	float area=dot(across,dx);
	vec3 grad=(across*dFdx(height)+along*dFdy(height))*sign(area)/max(.000001,abs(area));
	normal=normalize(normal-detail*clamp(grad,vec3(-.32),vec3(.32)));
	// The vessel is seen through skin, with a warmer rim at compressed
	// flexion lines. Suppress both at a distance to avoid aliasing.
	tint106*=vec3(1.)-vec3(.159,.066,.032)*(vein*detail);
	tint106*=vec3(1.)-vec3(.078,.136,.159)*(detail*crease);
	finish106=clamp(finish106+detail*(.046*crease-.026*vein),.18,.98);
}
