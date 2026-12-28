// Roadside embrace. The sewn wrist hinges move relative to the child's
// body. Contacts are recomputed from those poses, including on seek.
uniform mat4 wrap109;
uniform float hold109;
varying float shade109;

float cloth109(inout vec3 here109) {
	// In the mother's arm space the four fingers lie across the
	// child's left sleeve and continue onto the front of the jacket.
	vec3 q=(wrap109*vec4(here109,1.)).xyz;
	vec3 line=vec3(.195,.278,.175)+vec3(.114,-.021,-.021)*clamp((q.x-.195)/.114,.0,1.);
	vec3 d=(q-line)/vec3(.033,.048,.036);
	float brush=1.-smoothstep(.19,1.35,dot(d,d));
	float press=brush*(.47+.53*hold109);
	here109.z-=.0038*press;
	return press*.47;
}

#ifdef REFUGE_HANDS91
uniform mat4 clasp109;
uniform bool adult109;
uniform vec4 pads109[12];

// Three sections of each finger, sampled after fitting to the actual
// sleeve. The two sides share a reference pose, never last frame's mesh.
float partner109(inout vec3 here109, inout vec3 normal) {
	vec3 local=(clasp109*vec4(here109,1.)).xyz;
	if(local.x<-.035 || local.x>.111 || abs(local.z-.32)>.075 || abs(local.y-.092)>.057)
		return .0;
	float gap=.04;
	vec3 away=vec3(.0);
	for(int i=0;i<4;i++){
		vec4 a=pads109[3*i];
		for(int j=1;j<3;j++){
			vec4 b=pads109[3*i+j];
			vec3 line=b.xyz-a.xyz;
			float w=clamp(dot(local-a.xyz,line)/max(dot(line,line),.000001),.0,1.);
			vec4 pad=mix(a,b,w);
			vec3 ray=local-pad.xyz;
			float dist=length(ray);
			if(dist-pad.w<gap) {
				gap=dist-pad.w;
				away=ray/max(dist,.0001);
			}
			a=b;
		}
	}
	float sign109=adult109?1.:-1.;
	float active109=(1.-smoothstep(.0002,.008,gap))*smoothstep(-.39,.7,away.y*sign109);
	// Lift the covering fingers and let the smaller hand yield a little.
	float give109=adult109?.70:.30;
	vec3 dir=away*mat3(clasp109);
	here109+=dir*(give109*clamp(.0004-gap,-.0012,.006)*active109);
	normal=normalize(mix(normal,-dir,active109*.21));
	return active109*(.29+.14*hold109);
}

float shoulder109(inout vec3 here109,inout vec3 normal){
	vec3 pt=(wrap109*vec4(here109,1.)).xyz;
	vec3 coat=vec3(.185,.276,.066);
	float front=1.-pow(abs(pt.x-coat.x)/.13,2.)-pow(abs(pt.y-coat.y)/.243,2.);
	float y=clamp((.324-pt.y)/.230,.0,1.);
	float axis=.274+.01*y;
	float radial=(pt.x-axis)/.048;
	float sleeve=.09+.052*y+.048*sqrt(max(.0,1.-radial*radial));
	float limit=max(sleeve,coat.z+.102*sqrt(max(.0,front)));
	float gap=pt.z-limit;
	float load=(1.-smoothstep(.315,.351,pt.x))*(1.-smoothstep(.0,.012,gap));
	vec3 forward=vec3(.0,.0,1.)*mat3(wrap109);
	here109+=forward*clamp(-gap-.002,-.002,.021)*load;
	normal=normalize(mix(normal,-forward,.18*load*max(.0,-dot(normal,forward))));
	return load*(.31+.15*hold109);
}
#endif
