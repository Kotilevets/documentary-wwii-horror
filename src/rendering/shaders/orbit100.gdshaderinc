// Signed mm on the unposed face. The flat centre extends beyond the
// entire aperture. Moving skin, wet margin and cornea get one Z offset
// through the whole blink, even with separate UVs on the street mesh.
float seat100(vec2 p100,float age100,vec2 shape100){
	float x100=abs(p100.x);
	float centre100=smoothstep(10.,23.,x100)*(1.-smoothstep(60.,78.,x100));
	centre100*=smoothstep(1.,16.,p100.y)*(1.-smoothstep(33.,55.,p100.y));
	float mature100=smoothstep(.10,.53,age100);
	float set100=mix(-1.25,.34,mature100)+.15*shape100.x;
	return centre100*(set100+sign(p100.x)*.18*shape100.y);
}

// Diffuse shelter under the brow. The nasal end runs deeper and the
// temporal end merges with the malar ridge. The fold itself is attached
// to the eyelid rows and has its own moving shadow in lids97.
float shelter100(vec2 p100,float age100,float blink100,float strain100,float lift100){
	float delta100=abs(p100.x)-42.;
	float arc100=36.4-.012*delta100*delta100-.065*delta100+1.66*lift100;
	float span100=smoothstep(10.,25.,abs(p100.x))*(1.-smoothstep(51.,68.,abs(p100.x)));
	float height100=1.-smoothstep(1.,10.,abs(p100.y-arc100));
	float medial100=1.-smoothstep(-11.,13.,delta100);
	float amount100=.104+.055*medial100+.093*strain100+.072*age100;
	return span100*height100*amount100*(1.-.44*blink100);
}
