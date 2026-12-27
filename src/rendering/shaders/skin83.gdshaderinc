// Calibrated to the undeformed portrait in mm. Sample only skin. The
// curved corneas, tear ducts, pupils and aperture remain independent.
uniform sampler2D cast_atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 cast_eyes = vec4(0.);
uniform vec4 cast_lips = vec4(0.);

// Radial colouring comes from the iris only. Its centre follows the
// actor's gaze in corneal space while the lids slide independently.
vec3 living_eye(vec3 base, vec2 uv, vec2 aim, float lid) {
	if (cast_eyes.z < 1.) return base;
	vec2 d=uv-aim;
	float r=length(d*vec2(.93,1.04));
	vec2 center=cast_eyes.xy+vec2(cast_eyes.z,0.);
	vec2 iris_uv=(center+clamp(d,vec2(-6.3,-4.7),vec2(6.3,4.7))*vec2(-1.83,-1.49))/1254.;
	vec3 fibers=textureLod(cast_atlas,iris_uv,clamp(log2(max(.01,1.3*length(fwidth(uv)))),0.,2.)).rgb;
	vec3 ring_color=mix(vec3(.012,.009,.007),min(fibers*1.14,vec3(.23)),smoothstep(2.27,3.54,r));
	ring_color=mix(ring_color,vec3(.034,.024,.021),smoothstep(4.74,6.43,r));
	float outer=smoothstep(6.,15.,abs(uv.x));
	vec3 white=mix(vec3(.315,.272,.236),vec3(.147,.061,.041),outer);
	vec3 ball=mix(ring_color,white,smoothstep(6.02,6.85,r));
	float lash=smoothstep(.72,3.66,uv.y+.009*uv.x*uv.x);
	ball*=(1.-lash*.61)*(1.-outer*.24);
	float glint=1.-smoothstep(.24,1.31,length(d-vec2(1.91,1.26)));
	ball+=vec3(.51,.52,.56)*glint;
	ball+=vec3(.051,.042,.034)*(1.-smoothstep(.0,.69,abs(uv.y+2.7-.014*uv.x*uv.x)));
	return mix(mix(base,ball,.78),vec3(.088,.032,.018),smoothstep(.49,.95,lid));
}

vec3 living_skin(vec3 base, vec2 mm, float front, float zone, float seam, float voice, float blink) {
	if (front < .001 || zone > .6 || cast_eyes.z < 1.) return base;
	float x=abs(mm.x);
	float y=mm.y;
	float mouth=1.-smoothstep(20.,46.,x);
	float perioral=mouth*(1.-smoothstep(6.,25.,abs(seam)));
	float bridge=(1.-smoothstep(12.,35.,x))*(1.-smoothstep(7.,28.,abs(y+12.)));
	float arch=1.-smoothstep(9.,24.,abs(x-41.));
	float lash=y-26.4;
	float eyelids=arch*(1.-smoothstep(5.,16.,abs(lash)));
	// Skip the photographed eye even at the extremes of lid travel. A
	// closed lid uses skin from above the lashes, never a painted pupil.
	float above=step(0.,lash);
	float sample_y=mix(y,26.4+mix(-1.,1.,above)*(7.8+.49*abs(lash)),eyelids);
	float sx=cast_eyes.z/42.+.26*smoothstep(42.,85.,x);
	sx=mix(sx,cast_lips.z/29.,perioral);
	sx=mix(sx,1.79,bridge);
	float py=cast_eyes.y+(26.4-sample_y)*(cast_eyes.w-cast_eyes.y)/42.;
	if (sample_y>26.4) py=cast_eyes.y-(sample_y-26.4)*1.94;
	if (y < -15.6) {
		float low=mix(y+42.,seam,perioral);
		py=cast_lips.x-low*(low>0.?(cast_lips.x-cast_eyes.w)/26.4:(cast_lips.y-cast_lips.x)/46.);
	}
	vec2 cell=vec2(mod(cast_lips.w,3.),floor(cast_lips.w/3.))*418.;
	vec2 at=clamp(vec2(cast_eyes.x-mm.x*sx,py)-cell,vec2(12.),vec2(406.));
	// Avoid thin dark borders leaking from neighbouring portraits at a distance.
	vec3 tint=textureLod(cast_atlas,(cell+at)/1254.,clamp(log2(max(.01,1.5*length(fwidth(mm)))),0.,3.8)).rgb;
	float blend=front*smoothstep(-96.,-73.,y)*(1.-smoothstep(78.,96.,y));
	blend*=1.-smoothstep(63.,90.,x);
	float brow=smoothstep(31.,39.,y)*(1.-smoothstep(49.,61.,y))*arch;
	blend*=1.-smoothstep(.325,.49,zone)*(1.-brow);
	// A second, very small scale of skin grain breaks the too smooth
	// highlights over the bridge of the nose. Tone stays in linear light.
	float noise=fract(52.982*fract(dot(floor(mm*2.35),vec2(.06711,.00583))))-.5;
	float near_detail=1.-smoothstep(.32,1.6,length(fwidth(mm)));
	tint*=vec3(1.055,.964,.825)*(.995+.093*noise*near_detail);
	tint*=1.-eyelids*(.08+.22*(1.-blink));
	float slit=1.-smoothstep(.46,1.55,abs(seam));
	float width=1.-smoothstep(14.,29.,x);
	float parted=slit*width*smoothstep(.04,.31,voice);
	tint=mix(tint,vec3(.029,.008,.006),parted);
	float teeth=(1.-smoothstep(.09,.49,abs(seam-.5)))*smoothstep(.34,.89,voice);
	tint=mix(tint,vec3(.44,.343,.263),parted*teeth*.77);
	return mix(base,tint,blend*mix(.86,.95,brow));
}
