// One chart across a phalanx, independent of the number of rings in the
// mesh. The two rims below are measured along the finger in millimetres.
// x = signed distance inside plate, y = from root, z = to tip, w = across.
vec4 plate107(vec2 q107, vec2 t107, float seed107, bool first107) {
	float thumb107=step(4.5,t107.y);
	float little107=1.-step(.5,abs(t107.y-4.));
	vec2 key107=fract((seed107+.536*t107.y+.19)*vec2(.7131,.5745))-.5;
	float length107=17.5+2.5*thumb107-2.1*little107;
	float width107=mix(.736+.046*thumb107,.707+.021*thumb107,float(first107));
	float x107=(q107.x+.025*key107.x)/((1.+.058*key107.y)*width107);
	float xx107=x107*x107;
	float start107=(first107?2.394:2.363)+.032*key107.x+.017*little107;
	float end107=3.091+.027*key107.y-.024*little107;
	float bottom107=(t107.x-start107-.091*xx107-.03*xx107*xx107-.043*x107*key107.y)*length107;
	float top107=(end107-t107.x-.047*xx107-.033*xx107*xx107+.027*x107*key107.x)*length107;
	float margin107=(1.-abs(x107)-.17*(t107.x-2.77)*(t107.x-2.77))*(6.05+thumb107-1.17*little107);
	// Rounded junction between the cuticle, lateral folds and free edge.
	vec2 box107=vec2(margin107,min(bottom107,top107));
	float radius107=.83+.21*thumb107;
	vec2 inset107=radius107-box107;
	float inside107=radius107-length(max(inset107,vec2(.0)))-min(max(inset107.x,inset107.y),.0);
	return vec4(inside107,bottom107,top107,x107);
}

float cover107(vec4 d107,float back107) {
	float blur107=clamp(.59*fwidth(d107.x),.075,.74);
	return smoothstep(.13,.48,back107)*smoothstep(-blur107,blur107,d107.x);
}

// A compressed pad displaces tissue towards the two sides of the nail.
// Flexion bunches the volar creases and draws the dorsal skin taut.
void digit_surface107(vec2 q107, vec2 t107, vec4 d107, float mask107,
		vec2 action107, float years107, float seed107, float dirt107, vec3 position107,
		inout vec3 n107, inout vec3 pigment107, inout float finish107) {
	vec3 dx107=dFdx(position107)*1000.;
	vec3 dy107=dFdy(position107)*1000.;
	float pixel107=max(length(dx107),length(dy107));
	float focus107=1.-smoothstep(.48,1.74,pixel107);
	float fine107=1.-smoothstep(.085,.36,pixel107);
	float dorsal107=smoothstep(.06,.68,q107.y);
	float volar107=smoothstep(.06,.78,-q107.y);
	float pressure107=clamp(action107.x,.0,1.);
	float bend107=clamp(action107.y,.0,1.);
	float age107a=clamp(years107,.0,1.);
	float k107=fract(.3713*seed107+.458*t107.y);
	float x107=q107.x;
	float y107=t107.x;
	float bow107=x107*x107;
	float hinge107=y107<1.5?1.:2.;
	float dist107=(y107-hinge107)*(hinge107<1.5?25.:18.);
	float arch107a=.92*bow107+.19*sin(x107*5.3+2.*k107)+.26*(k107-.5)*x107;
	float fold107=dist107+arch107a+.48*volar107;
	float gap107=mix(1.54,.89,bend107);
	// The central crease has two shorter, slightly oblique branches.
	vec3 u107=vec3(fold107,fold107-gap107+.38*x107,fold107+.86*gap107+.19*x107);
	vec3 lines107=exp(-u107*u107/(.099+.11*age107a+pixel107*pixel107));
	float clip107=(1.-smoothstep(.62,1.,abs(x107)))*focus107;
	float furrow107=clip107*dot(lines107,vec3(.86,.45,.34));
	float crease107=furrow107*(volar107*(.65+.47*bend107)+dorsal107*(.65-.36*bend107));
	float ridge107=exp(-.079*dist107*dist107)*dorsal107*clip107;
	float heel107=volar107*smoothstep(2.11,2.65,y107)*(1.-smoothstep(2.95,3.33,y107));
	// The whorl is continuous across the distal pad. Flatten its relief
	// under pressure and remove high frequencies ahead of the mip limit.
	vec2 pulp107=vec2((x107+.13*(k107-.5))*8.,(y107-2.62)*12.);
	pulp107.y+=.061*pulp107.x*pulp107.x;
	float print107=sin(13.7*sqrt(.42+dot(pulp107,pulp107))+.48*pulp107.x)*fine107*heel107;
	float under107=dorsal107*focus107;
	float lip107=exp(-3.6*(d107.x+.49)*(d107.x+.49))*under107;
	float groove107=exp(-10.*(d107.x+.12)*(d107.x+.12))*under107;
	float side107=smoothstep(.52,.98,abs(d107.w));
	float root107=1.-smoothstep(.12,.98,d107.y);
	float thumb107=step(4.5,t107.y);
	float moon107=(1.-smoothstep(.11,.84,d107.y+1.68*bow107-.9*thumb107))*(.32+.38*k107+.24*thumb107);
	float rail107=d107.w*6.4+.022*d107.z+.24*k107;
	// Fine longitudinal ridges should break up the highlight very
	// slightly. Attenuate in nail coordinates on foreshortened views.
	float glint107=fine107*(1.-smoothstep(.07,.24,fwidth(rail107)));
	float stria107=(.54*sin(rail107*9.1+.74*sin(rail107*2.1))+
			.23*sin(rail107*15.8+.37)+.23*sin(rail107*5.6))*glint107;
	float free107=1.-smoothstep(.28,.71,d107.z-.29*k107-.11*thumb107-.19*bow107+.054*stria107);
	float band107=exp(-7.*(d107.z-.91-.29*k107)*(d107.z-.91-.29*k107));
	float bed107=mask107*focus107;
	float polish107=.91-.16*age107a-.19*dirt107;
	vec3 keratin107=vec3(1.,.935,.957)+(.064*pressure107+.005*stria107)*vec3(.66,1.,.92);
	keratin107+=vec3(.086,.171,.186)*moon107+vec3(.078,.105,.108)*root107;
	keratin107-=band107*vec3(.037,.104,.099);
	keratin107=mix(keratin107,vec3(1.11,1.245,1.198)-.26*dirt107,free107);
	pigment107*=mix(vec3(1.),keratin107,bed107);
	pigment107*=1.-vec3(.16,.23,.22)*(crease107*(.79+.34*age107a)+groove107*(.93+.22*dirt107));
	pigment107*=1.+vec3(.054,-.05,-.052)*lip107+vec3(.025,.043,.056)*ridge107*bend107+.013*print107;
	finish107=mix(finish107,.51-.19*polish107+.11*free107+.064*side107+.008*stria107,bed107);
	finish107=clamp(finish107+.041*crease107+.033*lip107-.058*heel107*pressure107,.19,.96);

	float height107=bed107*(.115+.035*root107+.0016*stria107-.036*side107);
	height107+=.113*lip107-.08*groove107+.069*ridge107*bend107-.115*crease107;
	height107+=.012*print107*(1.-.81*pressure107);
	vec3 a107=cross(dy107,n107);
	vec3 b107=cross(n107,dx107);
	float det107=dot(dx107,a107);
	vec3 slope107=(a107*dFdx(height107)+b107*dFdy(height107))*sign(det107)/max(.00001,abs(det107));
	n107=normalize(n107-clamp(slope107,vec3(-.32),vec3(.32))*focus107);
}
