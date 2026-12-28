// Wrist coordinates and distances are millimetres. Per-instance fields
// belong to the hand material, including mirrored hands and retints.
uniform vec4 crust107[82];
uniform float bread107;
uniform mat4 cloth107;
uniform vec3 seam107 = vec3(.0,.0,-1.);
uniform mat4 wrap107;
uniform vec2 layers107;

// Finite paper has four edges. Fingers lying beyond an edge may curl
// around it, even when they cross the infinite plane of the sheet.
vec4 page107(vec3 q,vec3 size107,int own107){
	// Match Grip.sheet's bowed double fold. Its wrist frame has
	// already advanced 0.70 mm of the 1.87 mm sheet offset.
	if(size107.x>.0 && size107.z>.0 && abs(size107.y+2.17)<.001){
		vec2 chart107=.5*q.xz/size107.xz;
		q.y-=1.17+3.1*(chart107.x*chart107.x-.46)+1.8*chart107.x*chart107.y;
	}
	float side107=q.y<.0?-1.:1.;
	float cap107=abs(q.y)+size107.y;
	if(size107.x<=.0)return vec4(.0,side107,.0,cap107);
	vec2 edge107=abs(q.xz)-size107.xz;
	float border107=max(edge107.x,edge107.y);
	if(border107>cap107){
		vec3 toward107=edge107.x>edge107.y?vec3(sign(q.x),.0,.0):vec3(.0,.0,sign(q.z));
		return vec4(toward107,border107);
	}
	// The thumb opposes the other fingers. Follow the intended side
	// only inside the page, without pulling a free finger through it.
	if(own107>=0 && abs(q.y)<-size107.y){
		side107=own107==4?1.:-1.;
		cap107=q.y*side107+size107.y;
	}
	return vec4(.0,side107,.0,cap107);
}

vec4 envelope107(vec3 q,float size107){
	vec4 result107=vec4(.0,1.,.0,-10000.);
	for(int j107=0;j107<82;j107++){
		vec4 plane107=crust107[j107];
		float gap107=dot(plane107.xyz,q)-size107*plane107.w;
		if(gap107>result107.w)result107=vec4(plane107.xyz,gap107);
	}
	return result107;
}

// An ellipsoid's tangent at the radial intersection is a supporting
// plane. Projecting on that plane puts an inside point on or outside it.
// Negative X denotes half the length of a finite cylinder.
vec4 prop107(vec3 q,vec3 size107,int own107,float loaf107){
	if(size107.y<.0)return page107(q,size107,own107);
	if(size107.y==.0)return vec4(.0,1.,.0,q.y);
	if(loaf107>.0)return envelope107(q,loaf107);
	vec3 ir107=1./max(size107,vec3(.001));
	if(size107.x<=.0)ir107.x=.0;
	vec3 scaled107=q*ir107;
	vec3 grad107=scaled107*ir107;
	float norm107=length(grad107);
	float rho107=length(scaled107);
	vec4 result107=norm107>1.e-7?vec4(grad107/norm107,(rho107-1.)*rho107/norm107):
			vec4(.0,1.,.0,-size107.y);
	if(size107.x<.0 && abs(q.x)+size107.x>result107.w){
		result107=vec4(sign(q.x),.0,.0,abs(q.x)+size107.x);
	}
	return result107;
}

vec4 wrist_hit107(vec3 p,int own107,mat4 basis107,vec3 size107,float loaf107){
	vec4 hit107=prop107((basis107*vec4(p,1.)).xyz,size107,own107,loaf107);
	hit107.xyz=normalize(transpose(mat3(basis107))*hit107.xyz);
	return hit107;
}

// Cap and elliptical side of a cuff. The moving lip, not a sphere at
// the wrist, determines clearance when the hand folds back on itself.
vec4 wool107(vec3 p,mat4 local107,vec3 cuff107,float winding107){
	vec3 q=(local107*vec4(p,1.)).xyz;
	float z107=q.z;
	float hem107=9.+14.*cuff107.z-.49*dot(q.xy,cuff107.xy);
	float start107=hem107-z107;
	float rear107=z107-300.;
	float wide107=smoothstep(42.,68.,z107)*6.+smoothstep(80.,160.,z107)*11.;
	vec2 radius107=vec2(34.,31.)+wide107;
	q.xy-=.29*z107*cuff107.xy*(1.-smoothstep(43.,106.,z107));
	if(winding107>.0){
		float u107=(z107-13.)/(.08+.92*winding107);
		float layer107=smoothstep(-3.,.0,u107)*(1.-smoothstep(46.,50.,u107));
		radius107=mix(radius107,vec2(37.,35.)+6.*smoothstep(24.,45.,u107),layer107);
	}
	vec2 scaled107=q.xy/radius107;
	vec2 grad107=scaled107/radius107;
	float rho107=length(scaled107);
	vec4 result107=vec4(normalize(vec2(grad107.x+.0000001,grad107.y)),.0,
			(rho107-1.)*rho107/max(length(grad107),.0000001));
	if(rho107<.001)result107=vec4(1.,.0,.0,-radius107.x);
	if(start107>result107.w)result107=vec4(normalize(vec3(-.49*cuff107.xy,-1.)),start107);
	if(rear107>result107.w)result107=vec4(.0,.0,1.,rear107);
	result107.xyz=normalize(transpose(mat3(local107))*result107.xyz);
	return result107;
}

// Axial compression and lateral displacement are separate. The pad can
// flatten against a prop, while the sides bulge and the nail stays rigid.
// The final positional constraint also clears shallow intersections at
// the less compliant nail and the sides of each interphalangeal joint.
vec3 cushion107(vec4 hit107,vec3 n107,float load107,float soft107,float pulp107,
		inout vec3 response107,inout vec3 shaded107){
	float facing107=smoothstep(-.08,.72,-dot(n107,hit107.xyz));
	float amount107=load107*facing107;
	float core107=amount107*(1.-smoothstep(.0,2.85,hit107.w));
	float rim107=amount107*smoothstep(-.4,1.8,hit107.w)*(1.-smoothstep(1.8,5.4,hit107.w));
	float spread107=amount107*(1.-smoothstep(.0,7.6,hit107.w));
	float compliance107=soft107*(.53+.47*pulp107);
	vec3 shear107=n107-hit107.xyz*dot(n107,hit107.xyz);
	float rimRise107=compliance107*(.27+.32*pulp107)*rim107;
	float flatten107=.33*core107*compliance107;
	vec3 tangent107=shear107*(.82*rimRise107+.28*flatten107);
	float pin107=smoothstep(.0,.28,load107);
	float stop107=clamp(.10-hit107.w,.0,6.6)*pin107;
	float settle107=min(max(hit107.w-.10,.0),flatten107);
	vec3 move107=hit107.xyz*(stop107-settle107)+tangent107;
	move107+=n107*min(rimRise107,max(.0,hit107.w-.10-settle107));
	response107=max(response107,vec3(.37*core107+.24*spread107,
			core107*compliance107,rim107*compliance107));
	shaded107=normalize(mix(shaded107,-hit107.xyz,core107*compliance107*.72));
	return move107;
}
