// Coordinates are attached to the palm. Each tapered span follows the
// measured centreline in the same phased release as its visible mesh.
uniform vec4 rays108[45];

vec4 distance108(vec3 p108,int id108) {
	int base108=id108*9;
	vec4 result108=vec4(.0,.0,.0,1.);
	vec4 a108=rays108[base108];
	for(int i108=1;i108<9;i108++){
		vec4 b108=rays108[base108+i108];
		vec3 ab108=b108.xyz-a108.xyz;
		float u108=clamp(dot(p108-a108.xyz,ab108)/max(.00000001,dot(ab108,ab108)),.0,1.);
		vec4 hit108=mix(a108,b108,u108);
		vec3 d108=p108-hit108.xyz;
		float r108=length(d108);
		float gap108=r108-hit108.w;
		if(gap108<result108.w)result108=vec4(d108/max(.000001,r108),gap108);
		a108=b108;
	}
	return result108;
}

// Two opposed surfaces meet at their weighted bisector. A symmetric
// correction prevents the thinner digit taking all the compression.
// Shade follows the actual solid angle facing the neighbouring surface,
// including the thumb when it swings over the index finger.
float separate108(inout vec3 p108,inout vec3 n108,vec2 phase108){
	if(phase108.y<.5 || phase108.x<=-.12)return .0;
	int id108=clamp(int(round(phase108.y))-1,0,4);
	float free108=smoothstep(-.12,.33,phase108.x);
	vec4 own108=distance108(p108,id108);
	float light108=1.;
	float travel108=.009;
	for(int other108=0;other108<5;other108++){
		if(other108==id108)continue;
		vec4 adjacent108=distance108(p108,other108);
		if(adjacent108.w>.020)continue;
		vec3 sep108=adjacent108.xyz-own108.xyz;
		float d2108=dot(sep108,sep108);
		float overlap108=own108.w-adjacent108.w+.00034;
		float pressed108=.0;
		if(overlap108>.0 && d2108>.07){
			float width108=sqrt(d2108);
			float correction108=min(travel108,overlap108/width108)*free108;
			vec3 shift108=sep108*(correction108/width108);
			p108+=shift108;
			travel108-=correction108;
			adjacent108.w+=dot(shift108,adjacent108.xyz);
			own108.w+=dot(shift108,own108.xyz);
			pressed108=smoothstep(.0,.002,correction108);
			n108=normalize(mix(n108,-sep108/width108,.68*pressed108));
		}
		float facing108=smoothstep(-.16,.94,-dot(n108,adjacent108.xyz));
		float gap108=max(.0,adjacent108.w);
		float umbra108=1.-smoothstep(.0,.0036,gap108);
		float penumbra108=1./(1.+gap108*166.);
		float shade108=(.55*umbra108+.45*penumbra108*penumbra108)*facing108;
		light108*=1.-.84*shade108*(1.-smoothstep(.014,.02,gap108));
	}
	return free108*(1.-light108);
}
