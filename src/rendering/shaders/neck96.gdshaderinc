// The front chart ends under the chin. Continue its broad hue across
// the seam without stretching a freckle down the length of the throat.
float neck_skin96(vec3 p96,float zone96,float ear96){
	float low96=1.-smoothstep(-102.,-53.,p96.y);
	float skin96=smoothstep(.234,.246,zone96)*(1.-smoothstep(.26,.35,zone96));
	return low96*skin96*(1.-ear96)*smoothstep(-79.,24.,-p96.z);
}

vec3 neck_colour96(vec3 paint96,vec3 p96,float amount96,float px96){
	vec3 cast96=vec3(1.);
#ifdef FACE_CHART95
	if(face_layout95.x>.5){
		// Use broad, clean pigment below each cheek. Interpolate across
		// the throat so the lips and beard cannot bleed down the midline.
		float side101=.5+.5*tanh(p96.x/39.);
		float row101=-18.+3.*sin(.027*p96.y);
		vec3 left101=sample_chart95(vec2(-54.,row101),6.,0.);
		vec3 right101=sample_chart95(vec2(54.,row101),6.,0.);
		vec3 sample96=mix(left101,right101,side101);
		vec3 ratio96=clamp((sample96*255.+14.025)/vec3(204.025,162.025,139.025),vec3(.78),vec3(1.19));
		cast96=mix(cast96,ratio96*ratio96,.56);
	}
#endif
	// Occlusion tracks the curved lower jaw, not a horizontal shadow.
	float side96=smoothstep(.0,59.,abs(p96.x));
	float under96=(p96.y+104.-17.*side96)/17.5;
	float shade96=exp(-under96*under96)*smoothstep(-29.,45.,-p96.z);
	// Shallow oblique planes carry light from the angle of the jaw to
	// the clavicle. The atlas supplies the fine folds only once.
	float path101=abs(p96.x)-48.-.51*(p96.y+91.);
	float muscle101=exp(-path101*path101/82.)*smoothstep(-147.,-113.,p96.y);
	muscle101*=smoothstep(-12.,37.,-p96.z)*(1.-smoothstep(3.,9.,px96));
	float cavity96=1.-.099*shade96+.045*muscle101;
	return paint96*mix(vec3(1.),cast96*cavity96,amount96);
}
