// Five transverse stations in rest-space millimetres. The solver supplies
// displacements in addition to authored phonemes and facial expression.
// Each pair is (height,depth), with negative Z facing out of the mouth.
uniform vec4 labial90[5];
uniform vec4 lingual90[5];
uniform vec4 pressure90 = vec4(0.);
uniform float jaw90 = 0.;
uniform float excursion90 = 8.35;

// The tubercle indents the lower lip in repose. Move both wet margins
// together, in their original chart, so the gap and the phoneme masks
// remain intact. Yield to active dental contact and large jaw travel.
float labial_curve99(float x99,float seam99){
	float u99=abs(x99);
	if(u99>=18. || abs(seam99)>=7.) return 0.;
	float active99=max(max(mouth84.x,mouth84.z),max(pressure90.x,pressure90.y));
	float free99=(1.-smoothstep(.0,.32,active99))*(1.-smoothstep(.0,.66,cheek98.x));
	float age99=1.-.24*complexion87.x;
	float rise99=1.-smoothstep(.0,7.4,abs(u99-7.9));
	float dip99=1.-smoothstep(.0,6.65,u99);
	float contour99=.46*rise99*(1.+.014*x99*support94.w)-.61*dip99;
	return contour99*age99*free99*(1.-smoothstep(2.,7.,abs(seam99)));
}

vec2 lip_motion90(vec2 p90,float seam90){
	if(abs(p90.x)>=27. || abs(seam90)>=8.) return vec2(0.);
	float k90=clamp(.1*p90.x+2.,0.,4.);
	int i90=min(int(k90),3);
	vec4 motion90=mix(labial90[i90],labial90[i90+1],k90-float(i90));
	float weight90=(1.-smoothstep(20.,27.,abs(p90.x)))*(1.-smoothstep(2.,8.,abs(seam90)));
	vec2 correction90=mix(motion90.zw,motion90.xy,smoothstep(-.76,.69,seam90));
	// Compression at the seal displaces tissue towards the lip roll.
	// Keep the actual contact points on the solver's constrained surface.
	float roll90=smoothstep(1.8,3.6,abs(seam90));
	correction90.y-=roll90*(.31*pressure90.x+.2*pressure90.y*(1.-step(0.,seam90)));
	return weight90*correction90+vec2(labial_curve99(p90.x,seam90),0.);
}

vec2 tongue_motion90(vec2 p90){
	float k90=clamp(.1*p90.x+2.,0.,4.);
	int i90=min(int(k90),3);
	vec4 motion90=mix(lingual90[i90],lingual90[i90+1],k90-float(i90));
	float tip90=smoothstep(-52.,-44.,p90.y);
	return mix(motion90.zw,motion90.xy,tip90)*smoothstep(-53.,-49.,p90.y);
}

// The same rest-space arch is used for colour, roughness and lighting.
// The two parameters at the end identify neck height and lateral distance
// from the local centre. No extra UV set on the skinned crowd surface.
vec4 crown_coords94(vec2 p94, bool upper94){
	float a94=abs(p94.x);
	vec4 cuts94=upper94?vec4(8.44,15.09,22.32,28.77):vec4(5.46,11.59,18.17,24.31);
	vec3 side94=step(cuts94.xyz,vec3(a94-.06));
	float index94=dot(side94,vec3(1.));
	float left94=dot(side94,cuts94.xyz-vec3(0.,cuts94.xy));
	float width94=cuts94.x+dot(side94,cuts94.yzw-2.*cuts94.xyz+vec3(0.,cuts94.xy));
	float u94=clamp(2.*(a94-.06-left94)/width94-1.,-1.,1.);
	float level94=p94.y+42.-.0023*a94*a94;
	float h94=upper94?level94+2.47-.46*(side94.x-side94.y):-level94-3.09;
	return vec4(index94,sign(p94.x),h94,abs(u94));
}

uniform float wear_age94 = -1.;
float cast_seed94(){
	return (relief94.x>0.?relief94.x:complexion87.y)*1.711;
}

void oral_finish94(vec2 p94,float zone94,inout float rough94,inout float shine94){
	float wet94=1.-smoothstep(.48,2.1,length(fwidth(p94)));
	if(zone94>.105 && zone94<.16){
		vec4 loc94=crown_coords94(p94,zone94>.13);
		float margin94=smoothstep(2.,5.,loc94.z);
		float ridge94=1.-smoothstep(.37,.96,loc94.w);
		float bright94=ridge94*wet94*(1.-margin94);
		rough94=.39+.048*margin94-.119*bright94;
		shine94=.14+.102*bright94;
	}else{
		// Avoid isolated bright dots from the almost black inner lining.
		rough94=zone94>.16?.63:.45;
		shine94=zone94>.16?.02:.083+.051*wet94;
	}
}

// Millimetres in the undeformed head. The maxilla stays put. Rotate the
// mandible about a transverse axis behind the teeth, without stretching it.
vec3 dental_pose89(vec3 point90,float zone,float voice,float excursion89,inout vec3 n90){
	bool upper89=(zone>.08 && zone<.105) || zone>.13;
	// A slight difference in width and inclination is fixed on the
	// actor, never evaluated from the frame, voice or episode number.
	vec3 seat94=vec3(0.);
	if(zone>.05){
		float side94=sign(point90.x);
		float seed94=cast_seed94()+(upper89?0.:.84);
		float yaw94=sin(seed94+.81*side94);
		seat94.x=.013*point90.x*yaw94+.16*cos(seed94);
		seat94.y=(upper89?1.:-1.)*(.055+.05*cos(seed94+.22*point90.x));
		seat94.z=.071*(1.+yaw94);
		point90+=seat94;
	}
	if(upper89) return seat94*.001;
	vec2 p=point90.xy;
	float aperture89=clamp(voice,0.,1.)*(1.-mouth84.x);
	float angle89=clamp(aperture89*excursion89+jaw90,0.,excursion89+.6)/104.;
	float c=cos(angle89),s=sin(angle89);
	vec2 arm89=vec2(p.y+6.,point90.z);
	n90.yz=vec2(c*n90.y+s*n90.z,c*n90.z-s*n90.y);
	vec2 swing89=vec2((c-1.)*arm89.x+s*arm89.y,(c-1.)*arm89.y-s*arm89.x);
	if(zone<.05){
		float tip89=smoothstep(-52.,-44.,p.y)*(1.-smoothstep(6.,16.,abs(p.x)));
		float lift89=tip89*mouth84.w*(1.-mouth84.x);
		swing89=swing89*.58+vec2(4.35,-1.97)*lift89+tongue_motion90(p);
	}
	return (seat94+vec3(0.,swing89))*.001;
}

// Self-occlusion from the lip rolls and the corners of the mouth.
// Colours are albedos. There is no emissive contribution.
vec3 lining94(vec2 p94,float voice94){
	// Broad cooler shade behind the teeth, reflected warm colour from
	// the floor of the mouth and cheek. The soft gradient follows the
	// curved lip seam, never the outline of its two triangles.
	float x94=abs(p94.x);
	float level94=p94.y+42.+.034*p94.x+.0028*x94*x94;
	float floor94=1.-smoothstep(-.91,.37,level94+.0015*x94*x94);
	float opening94=smoothstep(.04,.44,voice94*(1.-mouth84.x));
	float side94=smoothstep(8.,29.,x94);
	float arc94=1.-smoothstep(.0,1.42,abs(level94+.36));
	float blend94=opening94*(.34*side94+.83*floor94+.19*arc94);
	return mix(vec3(.023,.0044,.0048),vec3(.072,.016,.015),min(1.,blend94));
}

vec3 inner_roll94(vec3 outer94,vec2 p94,float zone94,float voice94){
	// Match the innermost lining before introducing the combined
	// skin and portrait tones. Neither base colour may leak through
	// along the threshold on the side wall of an open mouth.
	if(zone94>=.244) return outer94;
	float end94=smoothstep(15.,26.,abs(p94.x));
	float blend94=smoothstep(.177,.224+.020*end94,zone94);
	return mix(lining94(p94,voice94),outer94,blend94);
}

vec3 oral_colour89(vec2 p,float zone,float voice){
	vec3 lining89=lining94(p,voice);
	if(zone>.16) return lining89;
	float x=abs(p.x);
	float aperture89=clamp(voice,0.,1.)*(1.-mouth84.x);
	float gap94=max(0.,aperture89*excursion90+jaw90);
	float corner94=mix(17.3,22.4,smoothstep(.2,.8,aperture89))-2.*mouth84.y;
	float exposed89=smoothstep(.018,.21,aperture89)*(1.-smoothstep(5.,corner94,x));
	float arch89=p.y+42.-.0023*x*x;
	vec3 colour89;
	if(zone<.05){
		float groove89=1.-smoothstep(.0,1.71,x);
		colour89=vec3(.184,.038,.034)*(.76-.21*groove89+.22*smoothstep(-10.,-3.,arch89));
		colour89*=.47+.53*smoothstep(-7.,-2.,arch89);
		// Roll the tongue tip into shade before its actual silhouette.
		// Preserve the contact mesh and its five longitudinal samples.
		float tip94=-43.44-.00716*x*x-p.y;
		float roll94=smoothstep(-.12,1.04,tip94)*(1.-smoothstep(5.3,11.8,x));
		colour89=mix(lining89,colour89,.14+.86*roll94);
	}else if(zone<.105){
		vec4 loc94=crown_coords94(p,zone>.08);
		float papilla94=smoothstep(.51,.97,loc94.w);
		colour89=mix(vec3(.168,.033,.031),vec3(.272,.073,.064),papilla94);
		colour89*=.92-.57*smoothstep(3.,10.,abs(arch89+2.));
	}else{
		bool upper89=zone>.13;
		vec4 loc94=crown_coords94(p,upper89);
		float h94=loc94.z;
		float age94=clamp(wear_age94<0.?complexion87.x:wear_age94,0.,1.);
		float tooth94=sin(cast_seed94()+loc94.x*3.78+loc94.y*1.34);
		float wear94=clamp(age94+.093*tooth94+.046*loc94.x,0.,1.);
		float clear94=1.-smoothstep(.07,1.37-.49*wear94,h94);
		float neck94=smoothstep(1.56,5.25,h94);
		// Dentine shows through at the neck. Thin enamel near the edge
		// takes a cooler tint from the dark oral cavity behind it.
		vec3 dentine94=mix(vec3(.421,.368,.306),vec3(.315,.236,.153),wear94);
		colour89=mix(dentine94,vec3(.189,.116,.067),neck94);
		colour89=mix(colour89,vec3(.224,.219,.213),clear94*.61);
		float detail94=1.-smoothstep(.41,2.,length(fwidth(p)));
		float contact94=smoothstep(.55,1.,loc94.w);
		float grooves94=cos(8.3*loc94.w+.17*h94+tooth94);
		colour89*=1.+.049*tooth94-detail94*(.39*contact94+.026*grooves94);
		// The rolls attenuate the light across the crown, especially
		// at the lower lip when it touches the incisors.
		float light94=(upper89?2.54:1.04)+gap94*(upper89?.31:.23);
		float shadow94=smoothstep(light94-1.6,light94+1.24,h94);
		float bite94=max(pressure90.y,mouth84.z);
		colour89*=(1.-.78*shadow94)*(upper89?.94:.61);
		colour89*=.72+.28*smoothstep(.16,.71,aperture89)-.26*clear94*bite94;
	}
	return mix(lining89,colour89,exposed89);
}
