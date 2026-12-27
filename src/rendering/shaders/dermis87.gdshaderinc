// Material in undeformed millimetres. Linear colour, real scale. The
// artist controls melanin and age per actor without replacing the atlas.
uniform vec4 iris87 = vec4(.094,.074,.042,2.4);

float seed87(vec2 uv87) {
	vec3 z87 = fract(vec3(uv87.xyx)*vec3(.1031,.1030,.0973));
	z87 += dot(z87,z87.yzx+33.33);
	return fract((z87.x+z87.y)*z87.z);
}

float variation87(vec2 uv87){
	vec2 f87=fract(uv87);
	f87=f87*f87*(3.-2.*f87);
	vec2 c87=floor(uv87);
	return mix(mix(seed87(c87),seed87(c87+vec2(1.,0.)),f87.x),
		mix(seed87(c87+vec2(.0,1.)),seed87(c87+1.),f87.x),f87.y)-.5;
}

// Refraction at a convex cornea displaces the iris relative to the
// reflected sky. The iris rotates with the gaze, the lid shadow does not.
vec3 living_eye(vec3 base, vec2 uv, vec2 aim, float lid, float side87, vec2 sight87) {
	float px87=clamp(.65*length(fwidth(uv)),.055,2.3);
	float near87=1.-smoothstep(.42,1.51,px87);
	vec2 look87=clamp(target88(aim,lid),vec2(-5.4,-3.45),vec2(5.4,3.45));
	vec2 d87=uv-look87-sight87*.81;
	d87.x*=.95+.19*abs(sight87.x);
	float r87=length(d87);
	float angle87=atan(d87.y,d87.x+.0001);
	float pupil87=clamp(iris87.w+.18+living88.z+.21*action84.y-.1*action84.z,1.88,2.94);
	float radius87=6.01+.059*sin(complexion87.y*2.);
	float irisMask87=1.-smoothstep(radius87-.21-px87,radius87+.22+px87,r87);
	float rim87=smoothstep(radius87-1.23,radius87-.19,r87);
	float band87=(r87-pupil87)/max(1.,radius87-pupil87);
	float collarette87=1.-smoothstep(.03,.22,abs(band87-.325-.061*sin(11.*angle87)));
	float ray87=sin(19.*angle87+.69*sin(7.*angle87+complexion87.y)+.41*r87);
	float weave87=sin(51.*angle87+ray87*1.1-.27*r87);
	float fleck87=.85+.19*ray87*near87+.16*weave87*(1.-smoothstep(.105,.32,px87));
	vec3 pigment87=mix(iris87.rgb,vec3(.079),.22)*.86*(fleck87+collarette87*.23+smoothstep(-2.,3.,-d87.y)*.36);
	pigment87+=vec3(.039,.015,.002)*collarette87;
	pigment87=mix(pigment87,vec3(.013,.012,.014),.91*rim87);
	vec3 irisColor87=mix(vec3(.004,.003,.004),pigment87,smoothstep(pupil87-.12-.7*px87,pupil87+.23+.7*px87,r87));
	float corner87=smoothstep(5.5,15.4,abs(uv.x));
	float nose87=1.-smoothstep(-14.35,-10.65,uv.x*side87);
	float ducts87=corner87*(.42+.52*nose87);
	vec3 sclera87=mix(vec3(.367,.306,.267),vec3(.174,.063,.056),ducts87);
	// Capillary branching is subtle and is filtered away before it shimmers.
	float vein87=abs(sin(uv.y*1.7+.61*sin(uv.x*.79+uv.y*.8)+.92*side87));
	sclera87*=vec3(1.,.992,.98)-vec3(.012,.14,.123)*corner87*near87*(1.-smoothstep(.02,.32,vein87));
	float edge87=uv.y+.012*uv.x*uv.x+2.7*lid;
	float upper87=smoothstep(-.66,3.8,edge87);
	float lower87=1.-smoothstep(.0,.33+px87,abs(uv.y+3.03-.014*uv.x*uv.x));
	vec3 globe87=mix(sclera87,irisColor87,irisMask87)*(1.-.65*upper87)*(1.-.52*corner87);
	globe87*=1.-.24*smoothstep(1.05,3.54,abs(edge87)+.008*uv.x*uv.x);
	globe87+=vec3(.074,.060,.059)*lower87*(.31+.69*near87);
	vec2 sky87=uv-(vec2(2.06,1.16)+look87*.39+vec2(4.29,3.91)*sight87);
	float glint87=1.-smoothstep(.17,.79+.51*px87,length(sky87*vec2(.86,1.16)));
	float glintB87=1.-smoothstep(.06,.48+.4*px87,length(sky87+vec2(1.43,.14)));
	float film87=1.-smoothstep(.3,2.9,length(sky87*vec2(.83,1.34)));
	globe87+=vec3(.96,.979,1.)*(glint87*.78+glintB87*.19+film87*.048)*(.28+.72*near87)*(1.-.72*upper87);
	// The tear film loses sky reflection under the moving upper lid.
	float roof88=4.8-.016*uv.x*uv.x-6.25*lid;
	float edge88=max(0.,roof88-uv.y);
	float shade88=1.-smoothstep(.0,1.66+px87,edge88);
	globe87*=1.-.31*shade88*(.34+.66*near87);
	return mix(globe87,vec3(.091,.039,.028),smoothstep(.63,.99,lid));
}

// Displacement gradient and cavity term of a small patch of epidermis.
vec3 pit87(vec2 p87){
	vec2 cell87=floor(p87);
	float h87=seed87(cell87);
	vec2 f87=fract(p87)-.32-.36*vec2(h87,seed87(cell87+vec2(3.21,4.52)));
	f87.y*=.87;
	float z87=dot(f87,f87);
	float weight87=(.27+.73*h87)*(1.-smoothstep(.015,.083,z87));
	return vec3(-12.*f87*weight87,(1.-smoothstep(.001,.036,z87))*(.4+.6*h87));
}

void surface87(vec2 mm87,float front87,float zone87,vec3 viewPoint87,vec3 view87,
		inout vec3 normal87,inout float rough87,inout float shine87) {
	vec2 u87=dFdx(mm87),v87=dFdy(mm87);
	if(zone87>.64){
		rough87=.225;
		shine87=.27;
		return;
	}
	if(zone87>.39 || zone87<.19) return;
	float span87=length(fwidth(mm87));
	float visible87=front87*(1.-smoothstep(1.24,2.85,span87));
	if(visible87<.003)return;
	float x87=abs(mm87.x),y87=mm87.y;
	float nose87=(1.-smoothstep(9.,23.,x87))*(1.-smoothstep(16.,38.,abs(y87-1.)));
	float forehead87=(1.-smoothstep(23.,55.,x87))*smoothstep(38.,62.,y87);
	float mouth87=(1.-smoothstep(19.,34.,x87))*(1.-smoothstep(3.,7.,abs(y87+42.+.0026*x87*x87)));
	float oil87=.95*nose87+.55*forehead87+.73*mouth87;
	float pore87=1.-smoothstep(.22,.96,span87);
	float age87=complexion87.x;
	vec2 here87=mm87+vec2(12.37,17.1)*complexion87.y;
	vec3 grain87=pit87(here87*vec2(.91,1.04));
	vec3 detail87=pit87(mat2(vec2(1.46,1.17),vec2(-1.17,1.46))*here87);
	float fleck87=variation87(here87*.31);
	rough87=mix(rough87,clamp(.591+.064*age87-.137*oil87+.092*fleck87+.058*pore87*grain87.z,.35,.76),visible87);
	shine87=mix(shine87,.243+.068*oil87-.029*age87,visible87);
	if(pore87>.002){
		vec2 gradient87=grain87.xy*.047+detail87.xy*.059*(1.-smoothstep(.14,.46,span87));
		gradient87.x+=.056*mouth87*sin(7.5*mm87.x+.25*mm87.y+fleck87);
		float tilt87=.58+.58*age87+.32*nose87;
		vec2 screen87=vec2(dot(u87,gradient87),dot(v87,gradient87));
		screen87*=inversesqrt(max(.00001,.5*(dot(u87,u87)+dot(v87,v87))));
		vec3 slope87=vec3(screen87.x,-screen87.y,0.);
		normal87=normalize(normal87+(slope87-normal87*dot(normal87,slope87))*visible87*pore87*tilt87);
	}
}

vec3 flush87(vec3 albedo87,vec2 mm87,float seam87,float span87,float zone87,float blink87){
	float x87=abs(mm87.x),y87=mm87.y;
	float cheek87=(1.-smoothstep(9.,35.,abs(x87-47.)))*(1.-smoothstep(6.,31.,abs(y87+6.)));
	float nose87=(1.-smoothstep(7.,19.,x87))*(1.-smoothstep(5.,17.,abs(y87+11.)));
	float orbit87=(1.-smoothstep(7.,23.,abs(x87-40.)))*(1.-smoothstep(4.,15.,abs(y87-25.)));
	float lip87=(1.-smoothstep(14.,29.,x87))*(1.-smoothstep(2.,6.,abs(seam87)));
	float near87=1.-smoothstep(.55,2.6,span87);
	vec2 here87=mm87+vec2(12.37,17.1)*complexion87.y;
	float patch87=variation87(here87*.135);
	float fine87=variation87(here87*.672);
	float warm87=.34*cheek87+.32*nose87+.22*lip87;
	vec3 tint87=albedo87;
	tint87*=1.+vec3(.146,-.046,-.074)*warm87;
	tint87*=1.+near87*(vec3(.047,.064,.073)*patch87+fine87*.05);
	// The dark lid margin is attached to the closing skin, not the iris.
	float edge87=smoothstep(.251,.358,zone87)*orbit87;
	float upper87=smoothstep(26.,29.,y87);
	float lash87=.85+.15*sin(mm87.x*3.1+y87*.71);
	tint87*=1.-edge87*mix(.14,.69,upper87)*lash87;
	tint87+=vec3(.048,.038,.033)*edge87*(1.-upper87)*(1.-blink87);
	if(near87>.01) {
		float pore87=pit87(here87*vec2(.91,1.04)).z;
		float freckles87=smoothstep(.28,.479,fine87)*complexion87.z*cheek87;
		tint87*=1.-near87*(freckles87*vec3(.16,.29,.36)+.129*pore87*(1.-smoothstep(.26,.9,span87)));
	}
	return tint87;
}
