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

// Additional moving supports in the grip frame. driver107 takes the
// current point from the hand into the prop. The free fingers are not
// bound to the parcel when the courier has put it down.
uniform mat4 driver107;
uniform vec4 hem107=vec4(.0);
uniform vec4 cuff107=vec4(.0);
uniform vec4 torso107=vec4(.0);
uniform vec4 hip107=vec4(.0);

vec4 round_box107(vec3 q,vec3 half107,float fillet107){
	vec3 d=abs(q)-half107+fillet107;
	vec3 outside107=max(d,vec3(.0));
	float size107=length(outside107);
	float inside107=max(d.x,max(d.y,d.z));
	vec3 axis107=d.x>=max(d.y,d.z)?vec3(1.,.0,.0):
			(d.y>=d.z?vec3(.0,1.,.0):vec3(.0,.0,1.));
	vec3 unit107=size107>.000001?outside107/size107:axis107;
	return vec4(unit107*sign(q+vec3(.0000001)),size107+min(.0,inside107)-fillet107);
}

vec4 bolster107(vec3 q,vec3 radii107){
	vec3 r=q/radii107;
	vec3 g=r/radii107;
	float l=length(g);
	if(l<.00001)return vec4(.0,1.,.0,-radii107.y);
	return vec4(g/l,(length(r)-1.)*length(r)/l);
}

// Parcel, rim of enamelware, folded linen, rye bread and field telephone.
vec4 article107(vec3 p){
	vec3 q=(driver107*vec4(p,1.)).xyz;
	vec4 result107;
	if(contact_kind105==5){
		result107=round_box107(q-vec3(.0,.050,.0),vec3(.105,.049,.077),.017);
	}else if(contact_kind105==6){
		// Intersect the four supporting planes of the lathed profile
		// from camp_worker.gd in (radius, height). This keeps the rolled
		// rim continuous when a fingertip straddles two adjacent faces.
		float r=length(q.xz);
		vec2 radial107=r>.000001?q.xz/r:vec2(1.,.0);
		vec2 point107=vec2(r,q.y);
		vec2 foot107=normalize(vec2(9.,-11.));
		vec2 side107=normalize(vec2(62.,-47.));
		vec2 lip107=normalize(vec2(7.,-3.));
		vec2 cap107=normalize(vec2(3.,6.));
		vec3 wall107=vec3(side107,dot(side107,point107-vec2(.078,.009)));
		float bevel107=dot(foot107,point107-vec2(.067,.0));
		if(bevel107>wall107.z)wall107=vec3(foot107,bevel107);
		float rim107=dot(lip107,point107-vec2(.125,.071));
		if(rim107>wall107.z)wall107=vec3(lip107,rim107);
		float roll107=dot(cap107,point107-vec2(.128,.078));
		if(roll107>wall107.z)wall107=vec3(cap107,roll107);
		float cover=max(-q.y,q.y-.081);
		vec3 n=vec3(radial107.x*wall107.x,wall107.y,radial107.y*wall107.x);
		result107=cover>wall107.z?vec4(.0,sign(q.y-.04),.0,cover):vec4(n,wall107.z);
	}else if(contact_kind105==7){
		result107=vec4(.0,.0,.0,1.);
		for(int j107=0;j107<3;j107++){
			float k107=float(j107);
			vec3 b=q-vec3(-.008*k107,.021+.049*k107,.0);
			vec4 bed107=bolster107(b,vec3(.164,.034,.096));
			if(bed107.w<result107.w)result107=bed107;
		}
	}else if(contact_kind105==9){
		// Upper face of the torn half in MorningBreakfast._bread().
		// Ignore fine crumb jitter and taper the support at the edge.
		float u=clamp(q.x/.077,-1.,1.);
		float z=q.z-.028;
		float depth=.058*pow(max(.0,1.-pow(abs(u),3.7)),.38);
		float seam=smoothstep(.0,.03,depth)*(.0035*sin(u*8.)+.002*cos(u*21.)+.0013*cos(u*58.)+.008*u);
		float edge=max(abs(q.x)-.077,max(z-seam,-z-depth*(.99+.055*cos(7.*u)+.025*sin(23.*u))));
		float top=.028+.0017*cos(z*46.+u*2.)+.0016*sin(q.x*91.)+.001*cos(u*19.+z*85.);
		result107=vec4(.0,1.,.0,q.y-top-.0007+smoothstep(.0,.003,edge)*.034);
	}else{
		float y=clamp(q.y,-.078,.072);
		vec3 local107=q-vec3(.023-4.089*(y+.003)*(y+.003),y,.0);
		result107=bolster107(local107,vec3(.0178));
		vec4 cap107=bolster107(q-vec3(-.018,sign(q.y)*.077,.0),vec3(.036,.037,.037));
		if(cap107.w<result107.w)result107=cap107;
	}
	result107.xyz=transpose(mat3(driver107))*result107.xyz;
	return result107;
}

// A moving sleeve and a tapered volume inside the actor's jacket. These
// are in palm space so mirroring/scene transforms do not change widths.
void garment107(inout vec3 p,vec3 normal,float phase){
	if(hem107.w<=.0)return;
	float lock107=smoothstep(-.16,.31,phase);
	if(lock107<=.0)return;
	vec4 cloth107=shaft105(p,hem107,cuff107,normal);
	vec4 coat107=shaft105(p,hip107,torso107,normal);
	if(coat107.w<cloth107.w)cloth107=coat107;
	// Inset the cloth proxy for folds. Stop before a deeply misplaced
	// joint could drag the fingertip through the rest of the hand.
	p+=cloth107.xyz*lock107*clamp(.00016-cloth107.w,.0,.013);
}

// Called after the two morphs, digit-specific timing and pad pressure.
// Contact strength is independent of clearance: a released finger can
// graze the object without being stuck to it or passing through it.
float limit105(inout vec3 p,inout vec3 normal,vec2 chart,vec2 phase,float opening) {
	if(phase.y<.5)return .0;
	garment107(p,normal,phase.x);
	if(contact_kind105==0)return .0;
	bool thumb=phase.y>4.5;
	vec4 hit=vec4(.0);
	float active105=smoothstep(-.34,.0,phase.x);
	if(contact_kind105==1 || contact_kind105==2){
		vec4 a=shaft105(p,start105,join105,-normal);
		vec4 b=shaft105(p,join105,end105,-normal);
		hit=a.w<b.w?a:b;
	}else if(contact_kind105==3){
		vec3 page=(sheet105*vec4(p,1.)).xyz;
		vec2 edge=abs(page.xy)-vec2(.075,.0525);
		if(max(edge.x,edge.y)>.002)return .0;
		vec2 uv=page.xy/vec2(.15,.105);
		float bow=.0031*(uv.x*uv.x-.46)+.0018*uv.x*uv.y;
		float page_z107=page.z-bow-.00187;
		float face=thumb?1.:-1.;
		// Proximal joints can pass behind the corner. Keep each pad
		// on its own side only during the pinch.
		if(phase.x<1.27 || opening>.62 || abs(page_z107)>.009)
			face=page_z107>=.0?1.:-1.;
		hit=vec4(transpose(mat3(sheet105))*vec3(0.,0.,face),face*page_z107-.00217);
		active105*=1.-smoothstep(.0,.002,max(edge.x,edge.y));
	}else if(contact_kind105==4){
		hit=vec4(.0,1.,.0,p.y);
	}else{
		hit=article107(p);
	}
	float bearing=smoothstep(.03,.81,-dot(normal,hit.xyz));
	float soft=1.-smoothstep(.23,.79,chart.y);
	float cushion=smoothstep(1.48,2.52,phase.x)*soft*bearing;
	float seat=.00015;
	float flatten=clamp(seat-hit.w,.0,.016);
	float suction=min(.00064,max(.0,hit.w-seat))*(1.-smoothstep(.00048,.00167,hit.w));
	p+=hit.xyz*active105*(flatten-suction*cushion*(1.-opening));
	float load105=active105*cushion*(1.-smoothstep(.00014,.0019,hit.w))*(1.-opening);
	normal=normalize(mix(normal,-hit.xyz,load105*.48));
	return load105;
}
