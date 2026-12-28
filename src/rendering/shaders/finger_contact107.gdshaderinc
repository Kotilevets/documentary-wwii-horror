// These are rigid object frames in skeleton space. Skinning, free curl,
// finger spread and pad recovery all precede the final shell constraint.
uniform mat4 object_l107;
uniform mat4 object_r107;

// Signed round-off from UV2.x selects a hand and a Palm.Form. UV2.y
// measures pressure on the closed surface before contact projection.
float fingertip107(inout vec3 p107,vec3 n107,vec4 chart107,float squeeze107,
		float contact107,float bend107){
	float t107=chart107.z;
	float dorsal107=max(.0,chart107.y);
	float volar107=max(.0,-chart107.y);
	float edge107=abs(chart107.x);
	float pip107=1.-smoothstep(.0,.32,abs(t107-.98));
	float dip107=1.-smoothstep(.0,.25,abs(t107-1.96));
	float joint107=(chart107.w>4.5?.24:1.)*pip107+.74*dip107;
	float tendon107=1.-smoothstep(.0,.53,edge107);
	float pad107=smoothstep(2.12,2.52,t107)*(1.-smoothstep(2.89,3.21,t107));
	float load107=clamp(squeeze107*contact107,.0,1.);
	// The rounded condyles become more distinct at flexion. The
	// extensor stands proud, while the soft inside of the hinge folds.
	float rise107=joint107*bend107*(.00049*tendon107*dorsal107
			+.00023*edge107-.00048*volar107*volar107);
	// The centre of a pressed patch is already fitted to its support.
	// Let only the margins swell, tapering away at the rigid nail bed.
	float shoulder107=4.*contact107*(1.-contact107);
	float spill107=pad107*edge107*edge107*(1.-smoothstep(.0,.53,dorsal107));
	rise107+=.00081*spill107*shoulder107*squeeze107;
	rise107*=1.-smoothstep(.18,.84,contact107);
	p107+=n107*rise107;
	return load107;
}

// A tapered sleeve has a flat end at the cuff. A spherical cap would
// push the hand forwards even when it is simply resting on the seam.
float seam107(inout vec3 p107,vec3 elbow107,vec3 arm107,float width107){
	float len107=length(arm107);
	if(len107<.08)return .0;
	vec3 axis107=arm107/len107;
	vec3 r107=p107-elbow107;
	float h107=dot(r107,axis107);
	float end107=.831*len107;
	if(h107<.0 || h107>end107+.002)return .0;
	vec3 away107=r107-h107*axis107;
	float d107=length(away107);
	float rim107=mix(.063,.048,smoothstep(.22,.91,h107/end107))*width107;
	float wall107=rim107-d107;
	if(wall107<=.0)return .0;
	float cap107=end107+.002-h107;
	// Follow the outside corner when wall and end are equally close.
	// Interpolating two projections directly would cut through the rim.
	float rim_gap107=wall107-cap107;
	float along107=d107<.0001?1.:smoothstep(-.003,.0,rim_gap107);
	float outward107=1.-smoothstep(.0,.003,rim_gap107);
	vec3 step107=away107/max(.0001,d107)*(wall107*outward107)+axis107*(cap107*along107);
	float travel107=length(step107);
	p107+=step107*min(1.,.012/max(.0001,travel107));
	return smoothstep(.0,.005,travel107);
}

// Rounded coat front, narrowing above the chest and at the waist.
// The cut follows the same tilted cloth frame and child scale as drape85.
float coat107(inout vec3 p107,mat3 coat_frame107,vec3 waist107,vec3 stretch107,float width107){
	if(dot(coat_frame107[0],coat_frame107[0])<.2)return .0;
	vec3 size107=max(stretch107,vec3(.35));
	vec3 q107=(transpose(coat_frame107)*(p107-waist107))/size107;
	if(q107.y<-.31 || q107.y>.50)return .0;
	float hem107=1.-smoothstep(-.31,.09,q107.y);
	float yoke107=smoothstep(.386,.512,q107.y);
	float chest107=smoothstep(.14,.30,q107.y)*(1.-yoke107);
	vec2 radii107=vec2(.171+.04*hem107+.025*chest107-.026*yoke107,
			.151+.039*hem107+.012*chest107-.04*yoke107);
	radii107*=vec2(width107,mix(1.,width107,.56));
	vec2 ray107=(q107.xz-vec2(.0,.004))/radii107;
	float length107=length(ray107);
	if(length107>=1. || length107<.0001)return .0;
	vec2 separate107=ray107*radii107*(1./length107-1.);
	float depth107=length(separate107);
	float fade107=smoothstep(-.31,-.23,q107.y)*(1.-smoothstep(.46,.5,q107.y));
	separate107*=min(1.,.017/max(.0001,depth107))*fade107;
	p107+=coat_frame107*(size107*vec3(separate107.x,.0,separate107.y));
	return smoothstep(.0,.006,depth107)*fade107;
}

// Correct in the moving prop's own space. The radial L3 surface exactly
// matches the bread mesh. Each paper corner follows its own hinge.
float shell107(inout vec3 p107,mat4 prop107,bool bread107,float side107){
	mat3 frame107=mat3(prop107);
	if(dot(frame107[0],frame107[0])<.01)return .0;
	vec3 v107=inverse(frame107)*(p107-prop107[3].xyz);
	vec3 old107=v107;
	if(bread107){
		vec3 u107=abs(v107)/vec3(.058,.034,.087);
		float field107=dot(u107*u107,u107);
		if(field107>=1.015076 || field107<.000001)return .0;
		v107*=1.005/pow(field107,1./3.);
	}else{
		// The plate face is 0.7 mm above the hinge, the raised type
		// reaches 2 mm. Release once the hand has cleared the edges.
		vec2 fold107=side107*v107.xy;
		vec2 gap107=max(-fold107,fold107-vec2(.141,.188));
		float overlap107=1.-smoothstep(.0,.006,max(gap107.x,gap107.y));
		if(overlap107==.0 || v107.z>=.00213 || v107.z<-.018)return .0;
		v107.z=mix(v107.z,.00213,overlap107*smoothstep(-.018,-.012,v107.z));
	}
	p107+=frame107*(v107-old107);
	return smoothstep(.0,.0036,length(v107-old107));
}
