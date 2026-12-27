// Signed gap to the moving pad envelope, in millimetres. Radii taper
// along the distal phalanx. A vertex never tests its own finger.
uniform vec4 pads88[15];
vec4 link88(vec3 p, vec4 a, vec4 b) {
	vec3 ab=b.xyz-a.xyz;
	float t=clamp(dot(p-a.xyz,ab)/max(.001,dot(ab,ab)),0.,1.);
	vec4 q=mix(a,b,t);
	vec3 off=p-q.xyz;
	float d=max(.001,length(off));
	return vec4(off/d,d-q.w);
}
vec4 neighbours88(vec3 p, int own) {
	vec4 best=vec4(0.,1.,0.,100.);
	for(int i=0;i<5;i++){
		if(i==own) continue;
		int k=i*3;
		vec4 a=link88(p,pads88[k],pads88[k+1]);
		vec4 b=link88(p,pads88[k+1],pads88[k+2]);
		if(a.w<best.w) best=a;
		if(b.w<best.w) best=b;
	}
	return best;
}
