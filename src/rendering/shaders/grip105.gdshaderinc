// All measurements in the moving palm frame, in metres. Two tapered
// sections describe the sharpened pencil or the kink in a hazel rod.
uniform int contact_kind105=0;
uniform vec4 start105=vec4(0.);
uniform vec4 join105=vec4(0.);
uniform vec4 end105=vec4(0.);
uniform mat4 sheet105;

vec4 shaft105(vec3 p, vec4 a, vec4 b, vec3 fallback) {
	vec3 span=b.xyz-a.xyz;
	float extent=length(span);
	vec3 axis=span/max(.000001,extent);
	float u=clamp(dot(p-a.xyz,axis)/max(.000001,extent),.0,1.);
	vec3 d=p-mix(a.xyz,b.xyz,u);
	float r=length(d);
	vec3 n=r>.000001?d/r:fallback;
	if (u>.0 && u<1.) n=normalize(n-axis*((b.w-a.w)/extent));
	return vec4(n,r-mix(a.w,b.w,u));
}

// Called after the two morphs, digit-specific timing and pad pressure.
// Retain hard contact even when pressure drops during a small counterturn.
float limit105(inout vec3 p,inout vec3 normal,vec2 chart,vec2 phase,float opening) {
	if (contact_kind105==0 || phase.y<.5) return .0;
	bool thumb=phase.y>4.5;
	vec4 hit=vec4(.0);
	float active105=smoothstep(-.26,.24,phase.x);
	if (contact_kind105==1 || contact_kind105==2){
		vec4 a=shaft105(p,start105,join105,-normal);
		vec4 b=shaft105(p,join105,end105,-normal);
		hit=a.w<b.w?a:b;
	}else if (contact_kind105==3){
		vec3 page=(sheet105*vec4(p,1.)).xyz;
		float face=thumb?1.:-1.;
		vec2 edge=abs(page.xy)-vec2(.075,.0525);
		if(max(edge.x,edge.y)>.0) return .0;
		// The delivered sheet is folded twice. Cover the underside and
		// the fourth layer, accounting for the low bow across the spine.
		vec2 uv=page.xy/vec2(.15,.105);
		float bow=.0031*(uv.x*uv.x-.46)+.0018*uv.x*uv.y;
		hit=vec4(transpose(mat3(sheet105))*vec3(0.,0.,face),face*(page.z-bow-.00187)-.00217);
		// Once the other hand has taken the sheet, do not drag the
		// departing thumb after it as the two wrists move apart.
		active105*=1.-smoothstep(.007,.017,abs(page.z));
		active105*=1.-smoothstep(.42,.91,opening);
	}else{
		hit=vec4(.0,1.,.0,p.y);
	}
	float bearing=smoothstep(.03,.81,-dot(normal,hit.xyz));
	float soft=1.-smoothstep(.23,.79,chart.y);
	float cushion=smoothstep(1.48,2.52,phase.x)*soft*bearing;
	float seat=.00012;
	float flatten=clamp(seat-hit.w,.0,.0048);
	float suction=min(.00064,max(.0,hit.w-seat))*(1.-smoothstep(.00048,.00167,hit.w));
	p+=hit.xyz*active105*(flatten-suction*cushion*(1.-opening));
	float load105=active105*cushion*(1.-smoothstep(.00014,.0019,hit.w));
	normal=normalize(mix(normal,-hit.xyz,load105*.48));
	return load105;
}
