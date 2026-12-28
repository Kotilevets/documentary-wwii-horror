// Signed gap to the moving pad envelope, in millimetres. Radii taper
// along the distal phalanx. A vertex never tests its own finger.
uniform vec4 pads88[15];
// Root locations in local wrist space, also used to transport the
// continuous palm chart across each first joint. Distances are in mm.
const vec4 roots108[5]=vec4[5](
		vec4(-24.,.0,-68.,7.53),vec4(-8.,1.,-72.,7.73),
		vec4(8.,.0,-69.,7.24),vec4(23.,-2.,-62.,6.38),vec4(-19.,-4.,-26.,9.1));
vec4 link88(vec3 p, vec4 a, vec4 b) {
	vec3 ab=b.xyz-a.xyz;
	float l2=max(.001,dot(ab,ab));
	float t=dot(p-a.xyz,ab)/l2;
	// Minimiser of distance minus linearly changing radius. A normal
	// projection alone would stop too early on the tapered fingertip.
	float taper=b.w-a.w;
	float lateral=length(p-a.xyz-ab*t);
	t=clamp(t+taper*lateral*inversesqrt(max(.001,l2*(l2-taper*taper))),.0,1.);
	vec4 q=mix(a,b,t);
	vec3 off=p-q.xyz;
	float d=max(.001,length(off));
	return vec4(off/d,d-q.w);
}
vec4 chain108(vec3 p,int i,bool fromPalm){
	int k=i*3;
	vec4 base=mix(roots108[i],pads88[k],fromPalm?.71:(i==4?.43:.13));
	vec4 first=link88(p,base,pads88[k]);
	vec4 mid=link88(p,pads88[k],pads88[k+1]);
	vec4 tip=link88(p,pads88[k+1],pads88[k+2]);
	// Round the transition at the two hinges with shared end spheres.
	vec4 best=mid.w<first.w?mid:first;
	return tip.w<best.w?tip:best;
}

vec4 neighbours88(vec3 p, int own) {
	vec4 best=vec4(0.,1.,0.,100.);
	for(int i=0;i<5;i++){
		if(i==own) continue;
		vec4 a=chain108(p,i,false);
		if(a.w<best.w) best=a;
	}
	return best;
}

// Two fingers share one separating surface, even where an outer
// joint crosses the middle of its neighbour. Never shift the web.
vec3 split108(vec3 p,int own,vec4 other,float freePart){
	if(own<0 || freePart<=.0 || other.w>3.1)return vec3(.0);
	vec4 selfHit=chain108(p,own,false);
	float depth=selfHit.w-other.w+.16;
	if(depth<=.0)return vec3(.0);
	vec3 slope=other.xyz-selfHit.xyz;
	float l2=dot(slope,slope);
	// With near-parallel normals the first Newton step can slide past
	// the adjacent pad. Retreat towards this digit's axis in that case.
	vec3 delta=l2>.26?slope*(depth/l2):-selfHit.xyz*min(depth+1.,4.);
	return delta*(freePart*min(1.,5.8/max(.001,length(delta))));
}

// Approximate the angular area obscured by each digit. The core is
// confined to facing surfaces, a softer lobe survives as they part.
vec4 contact108(vec3 p,vec3 n,int own,float freePart,out vec2 shade){
	vec4 nearest=vec4(.0,1.,.0,100.);
	float open=.0;
	float squeeze=.0;
	for(int i=0;i<5;i++){
		if(i==own)continue;
		vec4 hit=chain108(p,i,own<0);
		if(hit.w<nearest.w)nearest=hit;
		float radius=pads88[i*3].w;
		float g=max(.0,hit.w);
		float cosine=-dot(hit.xyz,n);
		float width=radius/(radius+g);
		float contact=(1.-smoothstep(.0,2.1,g))*smoothstep(-.08,.72,cosine);
		float exposed=smoothstep(-.48,.88,cosine)*width*width*(1.-smoothstep(8.,20.,g));
		float cavity=.31*contact+.35*exposed;
		open+=(1.-open)*cavity;
		squeeze=max(squeeze,contact);
	}
	shade=freePart*vec2(min(.76,open),squeeze);
	return nearest;
}
