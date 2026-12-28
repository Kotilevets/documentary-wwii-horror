// Live skeleton-space centre lines. Four points define each digit.
// Interpolate along segments, not between fingertips of different lengths.
uniform vec4 rays_l108[20];
uniform vec4 rays_r108[20];

vec4 ray108(int k108,bool left108){
	return left108?rays_l108[k108]:rays_r108[k108];
}

vec3 closest108(vec3 p108,vec3 a108,vec3 b108){
	vec3 d108=b108-a108;
	return a108+d108*clamp(dot(p108-a108,d108)/max(.0000001,dot(d108,d108)),.0,1.);
}

float sweep108(inout vec3 p108,vec3 normal108,vec4 chart108,bool left108){
	int index108=clamp(int(chart108.w+.5)-1,0,4);
	float t108=chart108.z;
	float engage108=smoothstep(-.03,.47,t108);
	if(engage108==.0)return .0;
	int ph108=min(2,int(max(.0,t108)));
	int node108=4*index108+ph108;
	vec4 root108=ray108(node108,left108);
	if(root108.w<.001)return .0;
	vec3 centre108=mix(root108.xyz,ray108(node108+1,left108).xyz,t108-float(ph108));
	float shade108=.0;
	for(int digit108=0;digit108<5;digit108++){
		if(index108==digit108 || (index108<4 && digit108<4 && abs(index108-digit108)>1))continue;
		vec4 source108=ray108(4*digit108,left108);
		vec3 prev108=source108.xyz;
		vec3 near108=vec3(.0);
		float gap108=.001936;
		for(int j108=1;j108<4;j108++){
			vec3 end108=ray108(4*digit108+j108,left108).xyz;
			// The rounded pad extends beyond the terminal bone. Include
			// its cap or the normal points back into the distal crease.
			if(j108==3)end108+=.36*(end108-prev108);
			vec3 offset108=closest108(centre108,prev108,end108)-centre108;
			float d108=dot(offset108,offset108);
			if(d108<gap108){
				near108=offset108;
				gap108=d108;
			}
			prev108=end108;
		}
		if(gap108>=.001936 || gap108<.00000001)continue;
		float dist108=sqrt(gap108);
		vec3 dir108=near108/dist108;
		float h108=dot(p108-centre108,dir108);
		float bound108=dist108*root108.w/(root108.w+source108.w)-.00038;
		// Pin the centreline. Only compress the facing side of a ring.
		float push108=clamp(h108-bound108,.0,.008)*engage108;
		p108-=dir108*push108;
		float facing108=smoothstep(-.21,.77,dot(normal108,dir108));
		float edge108=dist108-h108+push108-source108.w*.92;
		float contact108=.22*(1.-smoothstep(-.001,.005,edge108));
		float broad108=.147*(1.-smoothstep(.0,.015,edge108));
		shade108=max(shade108,facing108*(contact108+broad108));
	}
	return shade108*engage108;
}
