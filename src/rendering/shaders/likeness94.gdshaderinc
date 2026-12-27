// Shape keys in head-local millimetres. Compute in the same rest chart
// as speech, before the head and the rest of the skeleton turn.
uniform vec4 frame94 = vec4(0.);
uniform vec4 bias94 = vec4(0.);
uniform vec4 relief94 = vec4(0.);

// Translate the two sockets separately, including the cornea. A constant
// plateau through the moving part prevents reopening a fully closed eye.
vec3 landmarks94(vec2 p) {
	float x=abs(p.x), side=sign(p.x);
	float orbit=smoothstep(9.,24.,x)*(1.-smoothstep(56.,78.,x))
		*smoothstep(-3.,12.,p.y)*(1.-smoothstep(38.,64.,p.y));
	float brow=smoothstep(32.,43.,p.y)*(1.-smoothstep(49.,67.,p.y))
		*smoothstep(9.,39.,x)*(1.-smoothstep(49.,66.,x));
	float arch=relief94.w+.82*side*bias94.y;
	return vec3(relief94.z*side*orbit,side*bias94.y*orbit+arch*brow,-.35*brow*arch);
}

// Small, fixed differences in the skin over each cheek. The broad tint
// and discrete pigmented spots stay on the rest chart when the face moves.
vec3 cheek_colour94(vec3 skin,vec2 p,float px) {
	float d=length((vec2(abs(p.x),p.y)-vec2(48.,-9.))/vec2(34.,25.));
	float mask=(1.-smoothstep(.31,1.,d))*(1.-smoothstep(.64,2.1,px));
	float seed=relief94.x;
	float warmth=.5+.5*sin(seed*3.47+sign(p.x)*1.32);
	skin*=1.+mask*warmth*vec3(.039,-.053,-.063);
	if(mask>.006) {
		vec2 chart=(p+vec2(seed*19.,seed*24.))*.178;
		vec2 cell=floor(chart);
		vec3 h=fract(vec3(cell.xyx)*vec3(.1031,.11369,.13787));
		h+=dot(h,h.yzx+19.19);
		h=fract((h.xxy+h.yzz)*h.zyx);
		vec2 v=(fract(chart)-(.21+.58*h.xy))*vec2(5.62,6.51);
		float w=.23+.38*h.y;
		float t=1.-smoothstep(.13,w+.28+.41*px,length(v));
		skin*=1.-mask*smoothstep(.71,.95,h.z)*t*vec3(.21,.29,.32);
	}
	return skin;
}
