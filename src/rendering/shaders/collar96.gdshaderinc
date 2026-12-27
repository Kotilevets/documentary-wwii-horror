#ifndef COLLAR_SKIN96_INCLUDED
#define COLLAR_SKIN96_INCLUDED
// Neck below the head on the separate chest mesh. Angle in radians
// around the throat, height in mm measured down from the skull pivot.
vec3 collar_skin96(vec3 base96,float angle96,float depth96,float age96){
	float bend96=3.1*cos(2.*angle96)+.8*sin(5.*angle96);
	float h96=depth96+bend96;
	float span96=abs(fwidth(h96))+.21*abs(fwidth(angle96)*55.);
	float side96=abs(sin(angle96));
	float crest96=(side96-.94+.0028*(depth96-73.))/.134;
	float muscle96=exp(-crest96*crest96);
	float crease96=sin(h96*.298+.14*sin(2.*angle96));
	float ring96=1.-smoothstep(-.997,-.81,crease96);
	float under96=1.-smoothstep(54.,141.,depth96+26.*side96);
	float rim96=smoothstep(121.,169.,depth96);
	float pores96=fract(52.982*fract(dot(floor(vec2(angle96*74.,depth96*1.52)),vec2(.06711,.00583))))-.5;
	float detail96=(1.-smoothstep(.51,3.8,span96))*(.089*pores96-(.029+.083*age96)*ring96);
	vec3 tone96=base96*vec3(.994,.974,1.022);
	return tone96*(.955+.094*muscle96+detail96-.28*under96-.12*rim96);
}
#endif
