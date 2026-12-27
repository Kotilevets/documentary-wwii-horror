#ifndef SKIN101_INCLUDED
#define SKIN101_INCLUDED
// Diffuse band separation in linear light. The low band carries broad
// blood colour. Pigment remains at the surface. Do not scatter dark moles,
// nostrils or the edges of the eyelids into adjacent skin.
float intact101(vec2 mm,float seam) {
	float x=abs(mm.x);
	float mouth=(1.-smoothstep(8.,16.,abs(seam)))*(1.-smoothstep(25.,39.,x));
	float ala=(1.-smoothstep(13.,24.,x))*(1.-smoothstep(4.,12.,abs(mm.y+15.)));
	float eye=(1.-smoothstep(13.,25.,abs(x-41.)))*(1.-smoothstep(7.,16.,abs(mm.y-26.)));
	float brow=(1.-smoothstep(15.,29.,abs(x-39.)))*(1.-smoothstep(4.,12.,abs(mm.y-45.)));
	return (1.-max(max(eye,mouth),max(ala,brow)))*smoothstep(-88.,-64.,mm.y)
		*(1.-smoothstep(66.,89.,mm.y))*(1.-smoothstep(58.,82.,x));
}

vec3 diffuse101(vec3 fine,vec3 bed,vec3 sheet,vec3 averaged,float age,float shared101,float near101) {
	// Blur across a few millimetres, not the whole cheek. Long wavelength
	// light diffuses farther. Preserve local contrast in the amber channel.
	vec3 delta=clamp(fine-bed,vec3(-.14),vec3(.14));
	vec3 scatter=vec3(.46,.29,.19)*(.98-.52*age);
	vec3 diffuse=fine-delta*scatter*near101;
	// Shared portraits already contain skin marks. Suppress inherited
	// contrast before laying down the actor's own smaller pigment marks.
	diffuse-=delta*(.085+.21*shared101)*(1.-.39*age)*near101;
	vec3 scale=(sheet+vec3(.055))/(averaged+vec3(.055));
	float spots=1.-smoothstep(.59,.87,min(scale.r,scale.g));
	float absorption=mix(.76+.079*age,.97,spots);
	vec3 ratio=mix(averaged,sheet,absorption);
	vec3 pigment=clamp((ratio*255.+14.025)/vec3(204.025,162.025,139.025),vec3(.39),vec3(1.34));
	return max(vec3(0.),diffuse)*pow(pigment,vec3(1.79));
}

// Height and analytic derivatives of one smooth, signed noise field.
// Creasing its zero contour produces broken fine grooves rather than
// tinting every pore black. No screen-space or time-dependent texture.
float cell101(vec2 s){
	vec3 key=fract(s.xyx*vec3(.1473,.1191,.1237));
	key+=dot(key,key.yxz+19.19);
	return fract((key.x+key.z)*key.y);
}
vec3 grooves101(vec2 p,float width){
	vec2 cell=floor(p);
	vec2 uv=fract(p);
	vec2 f=uv*uv*(3.-2.*uv);
	float a=cell101(cell),b=cell101(cell+vec2(1.,0.));
	float c=cell101(cell+vec2(0.,1.)),d=cell101(cell+1.);
	float val=mix(mix(a,b,f.x),mix(c,d,f.x),f.y)-.49;
	vec2 grad=6.*uv*(1.-uv)*vec2(mix(b-a,d-c,f.y),mix(c-a,d-b,f.x));
	float span=.105+width*.29;
	float r=clamp(abs(val)/span,0.,1.);
	float slope=6.*r*(1.-r)*sign(val)/span;
	return vec3(grad*slope,1.-r*r*(3.-2.*r));
}

// In-plane strain direction turns from the malar ridge to the corner
// of the mouth. The palm has a different axis and uses the same surface.
vec3 relief101(vec2 mm,vec2 axis,float age,float px){
	float resolve=1.-smoothstep(.12,.49,px);
	if(resolve<=.001) return vec3(0.);
	mat2 flow=mat2(axis,vec2(-axis.y,axis.x));
	vec2 local=mm*flow;
	vec2 scale=vec2(.88,1.52);
	vec3 a=grooves101(local*scale,px);
	vec2 slope=a.xy*scale;
	float crossing=1.-smoothstep(.09,.29,px);
	if(crossing>.001){
		mat2 cross_axis=mat2(vec2(.64,.77),vec2(-.77,.64));
		vec3 b=grooves101((local*cross_axis)*1.78+vec2(.45,11.3),px);
		slope+=cross_axis*b.xy*(.93*crossing);
	}
	float depth=mix(.0023,.0051,age);
	return vec3(clamp(flow*slope*depth,vec2(-.096),vec2(.096)),a.z-.29)*resolve;
}
#endif
