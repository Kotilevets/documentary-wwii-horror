// Millimetres in the undeformed head. The maxilla stays put. Rotate the
// mandible about a transverse axis behind the teeth, without stretching it.
vec3 dental_pose89(vec2 p,float zone,float voice,float excursion89){
	bool upper89=(zone>.08 && zone<.105) || zone>.13;
	if(upper89) return vec3(0.);
	float aperture89=clamp(voice,0.,1.)*(1.-mouth84.x);
	float angle89=aperture89*excursion89/104.;
	float c=cos(angle89),s=sin(angle89);
	vec2 arm89=vec2(p.y+6.,-104.);
	vec2 swing89=vec2((c-1.)*arm89.x+s*arm89.y,(c-1.)*arm89.y-s*arm89.x);
	if(zone<.05){
		float tip89=smoothstep(-52.,-44.,p.y)*(1.-smoothstep(6.,16.,abs(p.x)));
		float lift89=tip89*mouth84.w*(1.-mouth84.x);
		swing89=swing89*.58+vec2(4.35,-1.97)*lift89;
	}
	return vec3(0.,swing89*.001);
}

// Self-occlusion from the lip rolls and the corners of the mouth.
// Colours are albedos. There is no emissive contribution.
vec3 oral_colour89(vec2 p,float zone,float voice){
	vec3 lining89=vec3(.024,.0046,.0051);
	if(zone>.16) return lining89;
	float x=abs(p.x);
	float aperture89=clamp(voice,0.,1.)*(1.-mouth84.x);
	float exposed89=smoothstep(.018,.21,aperture89)*(1.-smoothstep(5.,21.,x));
	float arch89=p.y+42.-.0023*x*x;
	vec3 colour89;
	if(zone<.05){
		float groove89=1.-smoothstep(.0,1.71,x);
		colour89=vec3(.184,.038,.034)*(.76-.21*groove89+.22*smoothstep(-10.,-3.,arch89));
		colour89*=.47+.53*smoothstep(-7.,-2.,arch89);
	}else if(zone<.105){
		colour89=vec3(.26,.061,.052)*(.93-.55*smoothstep(3.,10.,abs(arch89+2.)));
	}else{
		bool upper89=zone>.13;
		float h=upper89?arch89+2.47:-arch89-3.09;
		float edge89=1.-smoothstep(.14,1.2,h);
		float neck89=smoothstep(.68,4.1,h);
		colour89=mix(vec3(.35,.287,.224),vec3(.116,.071,.044),neck89);
		colour89=mix(colour89,vec3(.315,.283,.264),edge89*.64);
		colour89*=.72+.28*smoothstep(.16,.71,aperture89);
		colour89*=upper89?1.:.63;
	}
	return mix(lining89,colour89,exposed89);
}
