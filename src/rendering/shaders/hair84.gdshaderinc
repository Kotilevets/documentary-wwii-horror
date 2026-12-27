// UV.x is distance across a lock, UV.y follows it. Attenuate each
// frequency before it aliases at a distance or on a grazing angle.
float strand_noise(float s) {
	float k=floor(s);
	float f=fract(s);
	float a=fract(52.982*fract(k*.06711056));
	float b=fract(52.982*fract((k+1.)*.06711056));
	return mix(a,b,f*f*(3.-2.*f))-.5;
}

vec3 strand_pigment(vec3 pigment, vec2 path) {
	vec2 p=path*1000.;
	float x=p.x+.13*sin(.19*p.y+.3*p.x)+.31*sin(.077*p.y+.042*p.x);
	float span=fwidth(x);
	float broad=(1.-smoothstep(1.7,5.9,span))*strand_noise(x*.28);
	float ribbon=(1.-smoothstep(.76,2.4,span))*strand_noise(x*.93+1.6*broad);
	float fine=(1.-smoothstep(.19,1.3,span))*strand_noise(x*3.1+.4*ribbon);
	float value=.99+.31*broad+.61*ribbon+.75*fine;
	return pigment*value;
}

// Infer the local direction from a continuous strand chart. Both the
// moving head bone and the tilt of the camera change this silk highlight.
vec3 strand_gloss(vec2 path, vec3 point, vec3 n, vec3 sight) {
	vec2 chart=path*1000.;
	vec3 flow=dFdx(point)*dFdy(chart.x)-dFdy(point)*dFdx(chart.x);
	flow*=inversesqrt(max(1.e-14,dot(flow,flow)));
	vec3 key=normalize(sight+normalize(vec3(-.69,.75,.43)));
	float flank=abs(dot(key,flow));
	float soft=exp(-19.*flank*flank);
	float line=exp(-73.*flank*flank);
	float fibres=1.-smoothstep(.4,2.,fwidth(chart.x));
	float sheen=mix(.012*soft,.016*soft+.018*line,fibres);
	sheen*=.71+.53*strand_noise(chart.x*.81)*fibres;
	return vec3(1.,.951,.884)*sheen*max(.0,dot(n,key));
}
