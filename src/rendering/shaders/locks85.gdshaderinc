// Hair alpha is stored in UNORM8. The rest shell never leaves its bone.
float lock_weight85(float mask85) {
	return clamp((mask85*255.-226.)/11.,0.,1.);
}

#ifdef STREET102
uniform vec4 loadA102 = vec4(0.);
uniform vec4 loadB102 = vec4(0.);
uniform vec4 loadC102 = vec4(0.);
uniform vec4 loadD102 = vec4(0.);
uniform vec4 loadE102 = vec4(0.);
uniform vec4 loadF102 = vec4(0.);
#else
instance uniform vec4 loadA102 = vec4(0.);
instance uniform vec4 loadB102 = vec4(0.);
instance uniform vec4 loadC102 = vec4(0.);
instance uniform vec4 loadD102 = vec4(0.);
instance uniform vec4 loadE102 = vec4(0.);
instance uniform vec4 loadF102 = vec4(0.);
#endif

// A first bending mode for each strip. Integrate constant acceleration
// over each interval by differencing the exact damped step response.
// A rotating, decaying pair carries exp(-d*t)*(cos(w*t),sin(w*t)).
vec3 strand102(vec2 strand, float mask85, vec3 bundle) {
	float mobility=lock_weight85(mask85);
	if (mobility<.001 || strand.x<.001) return bundle*mobility;
	float seed102=clamp((strand.x-.03)/.42,0.,1.);
	float w102=mix(24.,56.,seed102);
	float damping=mix(28.,35.,seed102);
	float dt102=1./32.;
	float age=loadA102.w*dt102;
	vec2 k102=vec2(1.,damping/w102);
	vec2 phase102=vec2(cos(age*w102),sin(age*w102))*exp(-damping*age);
	vec2 jump102=vec2(cos(dt102*w102),sin(dt102*w102))*exp(-damping*dt102);
	mat2 step102=mat2(jump102,vec2(-jump102.y,jump102.x));
	float prev102=dot(k102,phase102);
	vec3 bend102=loadA102.xyz*(1.-prev102);
	float now102;
	phase102=step102*phase102;
	now102=dot(k102,phase102);
	bend102+=loadB102.xyz*(prev102-now102);
	prev102=now102;
	phase102=step102*phase102;
	now102=dot(k102,phase102);
	bend102+=loadC102.xyz*(prev102-now102);
	prev102=now102;
	phase102=step102*phase102;
	now102=dot(k102,phase102);
	bend102+=loadD102.xyz*(prev102-now102);
	prev102=now102;
	phase102=step102*phase102;
	now102=dot(k102,phase102);
	// Window only the oldest interval. As the history shifts, the
	// final coefficient tends smoothly to zero rather than popping.
	now102*=1.-smoothstep(0.,1.,loadA102.w);
	bend102+=loadE102.xyz*(prev102-now102);
	bend102+=loadF102.xyz*now102;
	bend102*=1.85/(w102*w102+damping*damping);
	// Keep the roots attached and respect the clearance reserved by
	// the cap and scarf fitters, even after a violent head turn.
	vec3 response=mix(bundle,bend102,smoothstep(.0,.95,strand.y));
	return mobility*response*min(1.,.0045/max(length(response),.000001));
}

// Piecewise cubic between constrained particles. Both braids start on
// the same skull and move independently all the way to the bow.
vec3 plait85(float along85, vec3 middle85, vec3 end85) {
	float t85=clamp(along85/.32,0.,1.);
	float u85=min(1.,t85*2.);
	float v85=max(0.,t85*2.-1.);
	float c85=u85*u85*(u85-1.)+v85*(1.-v85)*(1.-v85);
	return middle85*smoothstep(0.,.5,t85)+(end85-middle85)*smoothstep(.5,1.,t85)+.5*end85*c85;
}
