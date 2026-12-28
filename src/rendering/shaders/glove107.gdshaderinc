// The handle lies along glove Z. A document instead carries its unit
// face normal in XY and the contact point in wallet coordinates in ZW.
float fit_glove107(inout vec3 local107,vec4 stop107,float amount107,float side107) {
	if(amount107<=.0)return .0;
	vec2 axis107=stop107.xy;
	if(dot(axis107,axis107)>.5){
		// Project to the nearest face, including the narrow ends of the
		// wallet. The lettering and the stamped seal stand above its face.
		axis107=normalize(axis107);
		vec2 along107=vec2(axis107.y,-axis107.x);
		vec3 sheet107=vec3(dot(local107.xy,along107)+stop107.z,
				stop107.w-local107.z,dot(local107.xy,axis107));
		vec3 gap107=vec3(.0867,.1192,.00585)-abs(sheet107);
		float depth107=min(gap107.x,min(gap107.y,gap107.z));
		if(depth107>0.){
			float delta107=amount107*depth107;
			if(gap107.z<=min(gap107.x,gap107.y))
				local107.xy+=axis107*delta107*(sheet107.z<.0?-1.:1.);
			else if(gap107.x<=gap107.y)
				local107.xy+=along107*delta107*(sheet107.x<.0?-1.:1.);
			else local107.z-=delta107*(sheet107.y<.0?-1.:1.);
		}
		return amount107*smoothstep(-.003,.0005,depth107);
	}
	// Circumscribed section of the rail, handle or spoon. During
	// release the straightening fingers still have to travel around it.
	float radius107=stop107.w>.0?stop107.w:.0256;
	float r107=length(local107.xy);
	vec2 outward107=r107>.00001?local107.xy/r107:vec2(side107,.0);
	local107.xy+=outward107*amount107*max(.0,radius107+.00035-r107);
	return amount107*(1.-smoothstep(radius107,radius107+.006,r107));
}
