// Shared by the colour close-ups. Keep the speaker's own proportions,
// colour, gaze direction and voice envelope. Positions here are millimetres.
#include "res://src/rendering/shaders/skin83.gdshaderinc"
void family_features(inout vec3 pos, inout vec3 n, vec3 p, float child) {
	float front = smoothstep(46.,86.,-p.z);
	float x = abs(p.x);
	float arch = front*smoothstep(33.,40.,p.y)*(1.-smoothstep(49.,59.,p.y));
	float peak = 1.-smoothstep(2.,26.,abs(x-48.));
	pos.y += .001*arch*(1.4+2.05*peak-.29*(p.y-44.));
	// Retain the tip and wings after shortening a child's bridge.
	float tip = front*(1.-smoothstep(3.,17.,x))*(1.-smoothstep(4.,28.,abs(p.y+5.)));
	pos.z -= .001*tip*(1.+3.6*child);
	n.xy += .011*tip*vec2(p.x,p.y+5.);
}

void speaking_pose(inout vec3 pos, inout vec3 n, inout vec2 uv, vec2 seam,
		vec3 p, float mouth, float lid, vec2 aim) {
	float front = smoothstep(49.,91.,-p.z);
	float x = abs(p.x);
	// Narrow the upper face independently of the jaw and preserve the
	// relative width of each eye. The eyelid inserts follow the same field.
	float orbit=front*(1.-smoothstep(14.,42.,abs(p.y-27.)));
	pos.x-=.0042*sign(p.x)*orbit*smoothstep(4.,28.,x)*(1.-smoothstep(48.,78.,x));
	pos.z+=.0024*front*smoothstep(23.,42.,x)*(1.-smoothstep(50.,76.,x))*(1.-smoothstep(2.,21.,abs(p.y-46.)));
	// On a downward look the upper lid trails the pupil. Keep the two
	// lid margins welded at full closure. Slide the UV across the cornea
	// so the iris disappears behind a lid, instead of closing with it.
	float follow = clamp(-aim.y * .056,-.063,.23)*(1.-lid);
	pos.yz += seam*follow;
	uv.y += seam.x*(lid+follow);
	float inner = 1.-smoothstep(14.,49.,x);
	float brow = smoothstep(32.,43.,p.y)*(1.-smoothstep(47.,63.,p.y))*front;
	pos.y += .001*brow*inner*(.47*aim.y+1.6*mouth-.85*lid);

	// The lips purse on the way into a syllable and part as it opens.
	// The far corners are pulled into the cheeks. Small accompanying
	// changes in the normal let the upper lip catch the light in profile.
	float voice = clamp(mouth,0.,1.);
	float roundness = 2.45*voice*(1.-voice);
	float v = p.y+42.+.034*p.x+.0026*x*x;
	float band = front*(1.-smoothstep(4.,18.,abs(v)));
	float lip = band*(1.-smoothstep(15.,35.,x));
	float upper = smoothstep(.2,2.5,v)*(1.-smoothstep(6.,10.,v));
	float corner = band*smoothstep(13.,34.,x)*(1.-smoothstep(33.,57.,x));
	pos.x += .001*sign(p.x)*(corner*voice*1.62-lip*roundness*x*.102);
	pos.y += .001*(lip*upper*voice*1.69-corner*voice*(.95+.013*p.x));
	pos.z -= .001*lip*(2.35*roundness+.78*voice);
	pos += front*muscles84(p.xy,voice,lid,.0);
	pos.y += .0095*mouth84.x*voice*front*max(1.-smoothstep(-85.,-54.,p.y),lip*(1.-smoothstep(-1.5,1.1,v)));
	n.y -= upper*lip*roundness*.159;
	n.x += corner*voice*.122*sign(p.x);
	n = normalize(n);
}

vec3 portrait_tone(vec3 colour, vec3 p, vec2 uv, float zone, float line,
		float voice, float lid, vec2 aim, inout vec3 reflection) {
	float x = abs(p.x);
	float front = smoothstep(49.,91.,-p.z);
	if (zone > .65) {
		// Thin upper-lid shadow and the warm inner corner. Fade the
		// existing catchlights before the lids meet.
		float side = smoothstep(7.2,15.7,abs(uv.x));
		float shadow = smoothstep(-.15,3.9,uv.y);
		float duct = 1.-smoothstep(26.,33.,x);
		float wet = 1.-smoothstep(.44,.93,lid);
		reflection *= .52*wet*(1.-.36*shadow);
		colour *= .79-.32*side-.32*shadow;
		colour = mix(colour,vec3(.207,.073,.061),.67*duct);
		return living_eye(mix(vec3(.036,.018,.014),colour,wet),uv,aim,lid);
	}
	if (front <= .0) return colour;
	if (zone > .39) return living_skin(colour,p.xy,front,zone,line,voice,lid);
	// Tear troughs and a crease under the chin, subdued in deep shadow.
	float orbit = x-41.;
	float trough = p.y-12.-.012*orbit*orbit;
	float bag = (1.-smoothstep(.45,3.9,abs(trough)))*(1.-smoothstep(7.,23.,abs(orbit)));
	float chin = (1.-smoothstep(.45,5.,abs(p.y+55.-.006*x*x)))*(1.-smoothstep(8.,26.,x));
	float nostril = 1.-smoothstep(.42,1.,length(vec2((x-11.)*.215,(p.y+16.)*.383)));
	colour *= 1.-front*(.094*bag+.15*chin+.37*nostril);
	float lip = front*(1.-smoothstep(21.,33.,x))*(1.-smoothstep(2.,6.3,abs(line)));
	// Slight moisture below the seam, with a darker outer corner.
	float sheen = (1.-smoothstep(.24,1.54,abs(line+2.53)))*(1.-smoothstep(8.,22.,x));
	colour *= mix(vec3(1.),vec3(1.06,.86,.87),lip);
	colour += .032*lip*sheen;
	float gap = lip*(1.-smoothstep(.56,1.32,abs(line)));
	float tooth = (1.-smoothstep(.08,.53,abs(line-.45)))*(1.-smoothstep(10.,21.,x));
	float open = smoothstep(.33,.91,voice);
	colour=mix(colour,vec3(.49,.385,.295),gap*tooth*open*.47);
	return living_skin(colour,p.xy,front,zone,line,voice,lid);
}
