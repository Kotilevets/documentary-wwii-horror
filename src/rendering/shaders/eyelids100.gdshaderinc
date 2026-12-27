// UV2 is the travel to ONE shared closed position, measured in metres.
// Move the lid before age, orbit and expressive fields sample the surface.
// Rest varyings still describe the unposed face for the skin atlas.
float closure100(float lid100, float gazeY100, float bias100){
	float relaxed100=clamp(bias100-.051*gazeY100,-.055,.33);
	return mix(relaxed100,1.,clamp(lid100,0.,1.));
}

vec2 glide100(vec2 track100,float progress100){
	// The tarsal plate rolls over the dome. Its outward excursion
	// vanishes at either endpoint, and the canthi remain anchored.
	float arc100=4.*progress100*(1.-progress100);
	float sweep100=max(0.,-track100.x);
	return vec2(track100.x*progress100,track100.y*progress100-.037*sweep100*arc100);
}

void eyelids100(inout vec3 position100, inout vec2 uv100, vec2 track100, float progress100){
	vec2 offset100=glide100(track100,progress100);
	position100.yz+=offset100;
	uv100.y+=offset100.x;
}

void stage_lid100(inout vec3 position100, inout vec2 uv100, vec2 track100,
		float lid100,vec2 aim100,float bias100){
	float fraction100=closure100(lid100,target88(aim100,lid100).y,bias100);
	eyelids100(position100,uv100,track100,fraction100);
}
