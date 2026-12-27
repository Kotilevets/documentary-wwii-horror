// The front chart ends under the chin. Continue its broad hue across
// the seam without stretching a freckle down the length of the throat.
float neck_skin96(vec3 p96,float zone96,float ear96){
	float low96=1.-smoothstep(-94.,-58.,p96.y);
	float skin96=smoothstep(.234,.246,zone96)*(1.-smoothstep(.26,.35,zone96));
	return low96*skin96*(1.-ear96)*smoothstep(-61.,51.,-p96.z);
}

vec3 neck_colour96(vec3 paint96,vec3 p96,float amount96,float px96){
	vec3 cast96=vec3(1.);
#ifdef FACE_CHART95
	if(face_layout95.x>.5){
		// Independent left/right pigment, averaged over several mm.
		vec2 chart96=vec2(46.*tanh(p96.x/53.),-58.-6.*sin(.035*p96.y));
		vec3 sample96=sample_chart95(chart96,5.,0.);
		vec3 ratio96=clamp((sample96*255.+14.025)/vec3(204.025,162.025,139.025),vec3(.78),vec3(1.19));
		cast96=mix(cast96,ratio96*ratio96,.76);
	}
#endif
	// Occlusion tracks the curved lower jaw, not a horizontal shadow.
	float side96=smoothstep(.0,59.,abs(p96.x));
	float under96=(p96.y+106.-16.*side96)/13.;
	float shade96=exp(-under96*under96)*smoothstep(-29.,45.,-p96.z);
	float crest96=(p96.y+125.-3.2*cos(p96.x*.074))/1.61;
	float ring96=exp(-crest96*crest96)*(1.-smoothstep(.97,4.7,px96));
	float cavity96=1.-.134*shade96-(.017+.043*complexion87.x)*ring96;
	return paint96*mix(vec3(1.),cast96*cavity96,amount96);
}
