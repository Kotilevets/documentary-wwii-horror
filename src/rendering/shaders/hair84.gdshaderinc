// Linear, premultiplied breakup atlas. Every card has its own UV island
// in [1,33) x [0,.8] while the shell and braids retain their metric UVs.
uniform sampler2D fibres93 : filter_linear_mipmap,repeat_disable;

// The crown has several times more hair shafts than visible locks.
// A rolling cross section, lit outer edge and a narrow occluded valley
// give neighbouring shafts separate highlights. Filter by projected size.
vec3 cortex98(vec2 chart98, float beam98, float fibre98) {
	float delta98=chart98.y;
	float ramp98=1.-smoothstep(.085,.61,beam98);
	float rim98=1.-smoothstep(.31,1.66,beam98);
	float curl98=.34*sin(.113*delta98+.14*fibre98)+.39*sin(.042*delta98+.23*fibre98);
	float arc98=6.283185*(2.61*fibre98+curl98);
	float wave98=sin(arc98+.39*sin(arc98*.43));
	float band98=cos(arc98+.39*sin(arc98*.43));
	float split98=sin(arc98*.49-.078*delta98+curl98);
	float cut98=smoothstep(.33,.99,-band98);
	float sparkle98=smoothstep(.38,.99,band98);
	float diffuse98=.21*rim98*split98+ramp98*(.245*sparkle98-.37*cut98+.028);
	return vec3(diffuse98,ramp98*wave98*.188+rim98*.048*split98,sparkle98*ramp98);
}

float strand_noise(float s) {
	float k=floor(s);
	float f=fract(s);
	float a=fract(52.982*fract(k*.06711056));
	float b=fract(52.982*fract((k+1.)*.06711056));
	return mix(a,b,f*f*(3.-2.*f))-.5;
}

vec2 hair_chart93(vec2 path) {
	if(path.x<-.6) return vec2(1.+path.x,path.y)*1000.;
	if(path.x<.9) return path*1000.;
	float family93=floor((path.x-1.)*.125);
	float breadth93=10.-2.6*family93;
	return vec2(fract(path.x)*breadth93+floor(path.x)*7.71,path.y*137.);
}

// Locks contain clusters of shafts with different medullae. The
// streak follows the local flow for several centimetres. Use the same
// phase for pigment, cuticle slope and the width of the light response.
vec3 bundle101(vec2 chart101,float width101){
	float s101=chart101.x+.49*sin(.036*chart101.y+.178*chart101.x)
			+.21*sin(.081*chart101.y+.25*chart101.x);
	float drift101=.48*strand_noise(.91*s101);
	float phase101=6.283185*(.436*s101+drift101);
	float coarse101=1.-smoothstep(.49,2.26,width101);
	float fine101=1.-smoothstep(.18,.87,width101);
	float crease101=pow(.5+.5*cos(phase101),3.);
	float silk101=sin(phase101*2.9+.13*chart101.y);
	return vec3(coarse101*(.102-.325*crease101)+fine101*.143*silk101,
			coarse101*.135*sin(phase101)+fine101*.057*silk101,
			coarse101*(.5-crease101)+fine101*.46*silk101);
}

vec3 strand_pigment(vec3 pigment,vec2 path,vec3 point93,inout vec3 normal93) {
	vec2 p=hair_chart93(path);
	float x=p.x+.16*sin(.108*p.y+.156*p.x)+.33*sin(.047*p.y+.032*p.x);
	float span=fwidth(x);
	float broad=(1.-smoothstep(1.7,6.,span))*strand_noise(x*.23);
	float ribbon=(1.-smoothstep(.72,2.4,span))*strand_noise(x*.93+1.6*broad);
	float fine=(1.-smoothstep(.19,1.3,span))*strand_noise(x*3.1+.4*ribbon);
	// Separate shafts follow the local curl. Filter each scale before
	// sampling its neighbours. Skin and cloth never use these coordinates.
	float twist97=.086*sin(.217*p.y+.91*ribbon)+.28*ribbon+.63*broad;
	float fibre97=x+twist97;
	float resolve97=1.-smoothstep(.067,.41,span);
	float line97=strand_noise(fibre97*6.9)*resolve97;
	float split97=strand_noise(2.06*fibre97+.063*p.y)*(1.-smoothstep(.28,1.52,span));
	float value=.965+.30*broad+.43*ribbon+.63*fine+.88*line97+.31*split97;
	float ridge93=.087*ribbon+.185*fine+.241*line97+.081*split97;
	// Coarse, light strands keep their saturation near the root.
	// Desaturate just a few streaks, with a higher share on grey hair.
	float salt97=smoothstep(.57,.87,pigment.b/max(.007,pigment.r));
	float strand97=smoothstep(.27,.53,fine+.46*ribbon+.51*line97);
	pigment=mix(pigment,vec3(.35,.312,.262),(.037+.39*salt97)*strand97);
	vec3 strand98=cortex98(p,span,fibre97);
	value*=1.+strand98.r;
	ridge93+=strand98.g;
	// Warmer translucent ends and a denser root. Preserve the achromatic
	// palette of the column and the silver shine of older characters.
	float warm98=(1.-salt97)*smoothstep(.1,.8,path.y)*step(.9,path.x);
	pigment*=vec3(1.+warm98*.107,1.+warm98*.035,1.-warm98*.043);
	vec3 bundle=bundle101(p,span);
	value*=1.+bundle.x;
	ridge93+=bundle.y;
	if(path.x>.54 && path.x<.9) {
		// Isolated hairs use one tapered segment across their width.
		float u98=path.x<.77?clamp((path.y-.389)/.193,0.,1.):clamp(path.y/.148,0.,1.);
		value=1.+.21*u98+.115*fine;
		ridge93=.07*strand98.g;
	}
	vec3 dx93=dFdx(point93)*1000.,dy93=dFdy(point93)*1000.;
	vec2 du93=dFdx(p),dv93=dFdy(p);
	if(path.x<-.6) {
		// Narrow, irregular root line. Fade the finest notches at a distance.
		float close93=1.-smoothstep(.7,3.8,span);
		// The hairline becomes gradually denser. Each longitudinal
		// channel peels off at its own length, independent of the frame.
		float seam96=.5+.5*strand_noise(x*.7)+.52*strand_noise(x*1.57)+.73*strand_noise(x*3.4);
		float edge93=6.2+2.4*broad+close93*(10.*clamp(seam96+.56*line97+.38*split97,0.,1.)-5.);
		if(p.y<edge93) discard;
		float thin96=1.-smoothstep(3.,19.,p.y);
		float narrow101=smoothstep(6.,18.,p.y-edge93);
		value*=1.+thin96*(.47+.36*ribbon+.21*fine);
		// Short channels catch the light above the root in successive
		// rows. Keep a dark base between them instead of one bright rim.
		value*=1.-.18*(1.-narrow101)*smoothstep(.07,.41,-bundle.z);
		ridge93+=thin96*(.09*split97+.17*line97);
		ridge93+=.057*fine*thin96;
	} else if(path.x>.9) {
		float slot93=floor(path.x)-1.;
		vec2 local93=vec2(fract(path.x),path.y*1.25);
		vec2 pix93=vec2(mod(slot93,8.),floor(slot93/8.))*vec2(256.,512.);
		vec2 tile93=vec2(9.5)+vec2(237.,493.)*local93;
		vec2 a93=dFdx(tile93),b93=dFdy(tile93);
		float level93=clamp(.5*log2(max(1.,max(dot(a93,a93),dot(b93,b93)))),0.,4.);
		vec3 sample93=textureLod(fibres93,(pix93+tile93)/2048.,level93).rgb;
		// Cut across individual fibre ends. Keep the opaque character
		// pass and the same silhouette in shadow maps. Fine flyaways
		// disappear first when a whole section is smaller than a pixel.
		float cut93=mix(.39,.245,smoothstep(.35,2.9,level93));
		cut93-=.021*step(15.5,slot93);
		cut93+=.21*(1.-smoothstep(.0,.09,local93.y));
		// Let only a few fibres reach the very end. Filter tip breakup
		// with atlas mip level so braids and close wisps stay stable.
		cut93+=.12*smoothstep(.71,.95,local93.y)*(1.-smoothstep(1.3,3.8,level93));
		// Keep dense cards from forming squared off blocks on the forehead.
		float open97=1.-smoothstep(.0,.195,local93.y);
		float end97=smoothstep(.59,.98,local93.y);
		float notch97=(.28*split97+.39*fine+.46*line97)*(open97+end97);
		cut93+=notch97+.12*open97+.12*end97;
		// Break up the two sides through the middle of a lock as well.
		// This suppresses the slab edge facing a glancing camera.
		float margin101=smoothstep(.51,.99,abs(local93.x*2.-1.));
		float break101=(1.-smoothstep(1.1,3.8,level93))*margin101;
		cut93+=break101*(.14+.27*split97+.17*fine);
		if(sample93.b<clamp(cut93,.12,.87)) discard;
		vec2 fibre93=sample93.rg/max(.001,sample93.b)-.5;
		float airy98=1.-smoothstep(.68,3.55,level93);
		float edge98=abs(local93.x*2.-1.);
		value*=1.016+1.57*fibre93.x-.13*airy98*edge98*edge98;
		// Separate the rolls of the large cards. The slope follows the
		// masks in the current chart, including the lighter streaks.
		ridge93+=.092*airy98*fibre93.y+strand98.z*.046;
		ridge93+=fibre93.y*.42*(1.-smoothstep(1.4,3.8,level93));
	}
	vec3 tx93=cross(dy93,normal93)*du93.x+cross(normal93,dx93)*dv93.x;
	float sign93=sign(dot(cross(dx93,dy93),normal93));
	tx93*=sign93*inversesqrt(max(.000001,dot(tx93,tx93)));
	normal93=normalize(normal93+tx93*ridge93);
	return pigment*clamp(value,.305,2.095);
}

// The anisotropic lobe is evaluated by the renderer for each real lamp.
// Use the cross-fibre direction as the broad axis of the reflection.
// Both the skinned and the static surfaces lack authored tangents.
vec3 strand_frame97(vec2 path97, vec3 point97, vec3 n97, out vec3 ax97, out vec3 ay97) {
	vec2 chart97=hair_chart93(path97);
	vec3 via97=dFdx(point97)*1000.;
	vec3 vib97=dFdy(point97)*1000.;
	vec2 du97=vec2(dFdx(chart97.x),dFdy(chart97.x));
	vec3 along97=via97*du97.y-vib97*du97.x;
	along97-=n97*dot(n97,along97);
	float d97=dot(along97,along97);
	if(d97<.000000001){
		vec3 fallback97=abs(n97.y)<.91 ? vec3(0.,1.,0.) : vec3(1.,0.,0.);
		along97=cross(n97,fallback97);
	}
	ay97=normalize(along97);
	ax97=normalize(cross(ay97,n97));
	float width97=abs(du97.x)+abs(du97.y);
	float close97=1.-smoothstep(.32,3.8,width97);
	float texture97=.55*strand_noise(chart97.x*.52)+.45*close97*strand_noise(chart97.x*1.73+.049*chart97.y);
	float tips97=smoothstep(.64,.8,path97.y)*step(.9,path97.x);
	float grain98=strand_noise(chart97.x*2.85+.24*sin(.17*chart97.y))*(1.-smoothstep(.13,.74,width97));
	float roll101=bundle101(chart97,width97).z;
	float rough97=.529-.028*close97+.11*texture97+.056*tips97+.09*grain98-.087*roll101;
	float spec97=.167+.05*texture97-.035*tips97-.06*grain98+.085*roll101;
	float anis97=(.45+.25*close97+.092*roll101)*smoothstep(.0,.000003,d97);
	// The azimuths converge over a few millimetres at the whorl.
	// A full directional lobe there sums to a bright disc. Integrate the
	// unresolved shafts into a rougher, much less directional surface.
	float whorl101=(1.-step(-.6,path97.x))*smoothstep(.098,.146,path97.y);
	float fringe101=smoothstep(.58,.8,path97.y)*step(.9,path97.x);
	float haze101=max(whorl101,.39*fringe101);
	rough97=mix(max(.464,rough97),.778,haze101);
	spec97=mix(min(.185,spec97),.032,haze101);
	anis97=mix(anis97,.103,haze101);
	return vec3(rough97,spec97,anis97);
}
