#ifndef THORAX104_INCLUDED
#define THORAX104_INCLUDED
// The lateral rib arc lifts and swings away from the costal margin.
// Compact support keeps the centre placket, waistband, shoulder and
// opposite side independent. q is relative to the leaning torso axis.
void ribs104(inout vec3 point104, inout vec3 norm104, vec3 q104, float height104,
		float half104, float facing104, float lean104, vec2 volume104){
	if(height104<.08 || half104<.055 || volume104.x+volume104.y<=0.) return;
	float side104=sign(q104.x);
	float x104=abs(q104.x)/half104-.602;
	float y104=q104.y/height104-.554+.119*x104;
	vec2 loc104=vec2(x104/.52,y104/.285);
	float bell104=1.-dot(loc104,loc104);
	if(bell104<=0.) return;
	float t104=clamp((facing104*q104.z/half104+.82)/1.31,0.,1.);
	float front104=.40+.60*t104*t104*(3.-2.*t104);
	vec2 grad104=-4.*bell104*front104*loc104/vec2(.52,.285);
	float dx104=side104*(grad104.x+.119*grad104.y)/half104;
	float dz104=bell104*bell104*3.6*t104*(1.-t104)*facing104/(1.31*half104);
	vec3 g104=vec3(dx104,grad104.y/height104-lean104*dx104,dz104);
	// At the turn of an inhale, the lower wall still pushes out as
	// the sternum begins to settle. Their ratio changes the direction.
	vec3 dir104=half104*vec3(side104*dot(volume104,vec2(.0085,.0048)),
			dot(volume104,vec2(.0089,-.0027)),facing104*.0026*volume104.x);
	point104+=dir104*(bell104*bell104*front104);
	norm104=normalize(norm104-g104*dot(norm104,dir104)/max(.6,1.+dot(dir104,g104)));
}

// The pectoral fold runs obliquely toward the humeral insertion. Its
// medial attachment is fixed while the outer end rotates on a reach.
void pec104(inout vec3 p104, inout vec3 n104, vec3 local104, float span104,
		float front104, float reach104, float raise104){
	float z104=front104*local104.z;
	if(z104<=.13) return;
	float side104=sign(local104.x);
	float x104=abs(local104.x)-(.579+.044*reach104);
	float slope104=.158+.214*raise104;
	float y104=local104.y+.365-.092*raise104-slope104*x104;
	vec2 chart104=vec2(x104/.422,y104/.368);
	float arc104=1.-dot(chart104,chart104);
	if(arc104<=.0) return;
	float d104=clamp((z104-.13)/.416,.0,1.);
	float cover104=d104*d104*(3.-2.*d104);
	vec2 slope_xy104=-4.*arc104*cover104*chart104/vec2(.422,.368);
	vec3 grad104=vec3(side104*(slope_xy104.x-slope104*slope_xy104.y),slope_xy104.y,
			front104*arc104*arc104*6.*d104*(1.-d104)/.416);
	vec3 tensor104=vec3(.010*side104*reach104,.018*raise104,
			front104*(.006+.021*reach104-.009*raise104));
	p104+=span104*tensor104*(arc104*arc104*cover104);
	n104=normalize(n104-grad104*dot(tensor104,n104)/max(.6,1.+dot(grad104,tensor104)));
}
#endif
