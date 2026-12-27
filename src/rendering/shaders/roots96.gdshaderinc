// A thin, skin-bound layer under the opaque rooted hair. Also used for
// uncovered narrow temples on soldiers and in the looking glass. Coordinates
// are undeformed millimetres. Neither strand placement nor phase uses time.
uniform float hair_seed96=0.;

void hair_roots96(inout vec3 colour,vec3 p,float zone,float pinna,vec3 tone,float span){
	if(pinna>.5 || zone<.235 || zone>.504 || p.z>-14. || p.y<-.5 || p.y>99. || span>10.) return;
	float a96=atan(p.x,-p.z);
	float theta96=abs(a96);
	float side96=smoothstep(.57,1.08,theta96);
	float phase96=hair_seed96*.0381;
	// Follow the forehead, temporal arch and the narrower sideburn. Keep
	// the orbital area clear even at the outside corner of the eyebrow.
	float edge96=75.+4.*sin(4.5*theta96)+2.4*sin(7.*a96+phase96)+1.2*sin(17.*a96+phase96);
	edge96+=6.*smoothstep(.42,.88,tone.x)*(1.-side96);
	edge96-=54.*smoothstep(.65,1.18,theta96);
	edge96-=14.*exp(-pow(abs(theta96-1.17)*8.,2.));
	edge96=max(edge96,64.-61.*smoothstep(66.,87.,abs(p.x)));
	float h96=p.y-edge96;
	if(h96< -16. || h96>22.) return;
	float fade96=(1.-smoothstep(4.3,10.,span))*(1.-smoothstep(1.17,1.41,theta96));
	float grow96=mix(tanh((a96-.16*sin(phase96))*4.),-sign(a96)*.47,side96);
	float s96=94.*a96-h96*grow96*.51+.61*sin(a96*22.+h96*.19)+phase96;
	float group96=sin(s96*1.17)+.52*cos(s96*3.59+phase96);
	float fine96=1.-smoothstep(.38,2.4,span);
	// A curved row of different-length fine hairs tapers into the skin.
	// Filter it out before it can sparkle or form a dark continuous line.
	float shift96=h96+1.66*group96;
	float tips96=smoothstep(-13.,-2.,shift96)*(1.-smoothstep(1.,16.,shift96));
	float shaft96=sin(s96*10.34+.42*group96+.031*h96*h96)+.53*cos(s96*19.72-.11*h96+phase96);
	float cover96=.078*smoothstep(-14.,3.,shift96)*(1.-smoothstep(6.,22.,h96));
	cover96+=tips96*(.055+.045*group96+.38*fine96*smoothstep(.65,1.42,shaft96));
	// Fine vellus hair fans out from the temple. The two rows
	// have independent length, curl and root spacing in scalp space.
	float fine97=1.-smoothstep(.12,.72,span);
	float axis97=s96+.19*h96*(side96-.5)+.78*cos(phase96+s96*.51+h96*.16);
	float groove97=sin(9.54*axis97+.33*cos(1.7*axis97)+.021*h96*h96);
	float tip97=smoothstep(-13.,-4.,h96+3.1*cos(s96*1.53+phase96))*(1.-smoothstep(3.,16.,h96));
	float shadow97=tip97*(.055+.285*fine97*smoothstep(.44,.974,groove97));
	// Short regrowth in front of the ear and in the part, including
	// figures whose helmet or reflection leaves only a little scalp.
	float fan98=axis97+.023*h96*h96+.19*sin(phase96+axis97*.74);
	float line98=sin(10.73*fan98+.25*sin(2.6*s96))+.21*sin(s96*18.6);
	float shoot98=smoothstep(-12.,.0,h96+2.56*group96)*(1.-smoothstep(5.,19.,h96));
	float layer98=shoot98*(.04+fine97*.24*smoothstep(.42,.93,line98));
	float opacity97=clamp((cover96+shadow97+layer98)*fade96,.0,.75);
	colour*=vec3(1.)-vec3(.97,1.,1.02)*opacity97;
}
