#ifndef GARMENT_CONTACT_103
#define GARMENT_CONTACT_103
// Local occlusion in metres. Only incoming light is attenuated. Eased
// cutoffs avoid a hard black seam at intersections and distant LODs.
float rim_gap103(vec3 qC103, float radiusC103, bool openedC103){
	if(radiusC103<.01 || radiusC103>.22) return 0.;
	float cutC103=openedC103 ? smoothstep(.47,.99,-qC103.z/max(.01,length(qC103.xz))) : 0.;
	// The dipped front of the open shirt meets a vest lower down.
	// The binder sits inside the garment. Its edge covers a short band
	// above the attachment plane (upturned collar, ribbing or scarf).
	float altitudeC103=qC103.y+.37*cutC103;
	altitudeC103-=clamp(altitudeC103,.0,.32*(1.-cutC103));
	float gapC103=length(vec2(length(qC103.xz)-1.+.62*cutC103,altitudeC103));
	float edgeC103=1.-smoothstep(.032,.42,gapC103);
	float softC103=1.-smoothstep(.03,.81,gapC103);
	return (.295*edgeC103+.155*softC103)*(1.-.39*cutC103);
}

// Rows of the inverse, including nonuniform and reflected head scales.
// Unlike a UV stain this follows a fixed collar when the head turns.
float neck_contact103(vec3 pC103, mat4 openingC103, bool openedC103){
	vec3 x=openingC103[0].xyz,y=openingC103[1].xyz,z=openingC103[2].xyz;
	float rC103=length(x);
	if(rC103<.01 || rC103>.22) return 0.;
	vec3 aC103=cross(y,z);
	float volumeC103=dot(x,aC103);
	if(abs(volumeC103)<1.e-8) return 0.;
	vec3 vC103=pC103-openingC103[3].xyz;
	vec3 qC103=vec3(dot(vC103,aC103),dot(vC103,cross(z,x)),dot(vC103,cross(x,y)))/volumeC103;
	qC103.y*=length(y)/rC103;
	return rim_gap103(qC103,rC103,openedC103);
}

float capsule103(vec3 pC103, vec3 nC103, vec3 aC103, vec3 bC103, float radiusC103){
	vec3 dC103=bC103-aC103;
	float ddC103=dot(dC103,dC103);
	if(ddC103<.0004 || radiusC103<.008) return 0.;
	vec3 vC103=aC103+dC103*clamp(dot(pC103-aC103,dC103)/ddC103,0.,1.)-pC103;
	float rrC103=dot(vC103,vC103);
	if(rrC103>radiusC103*radiusC103*2.56) return 0.;
	float gapC103=sqrt(rrC103);
	float facingC103=smoothstep(-.46,.63,dot(nC103,vC103)/max(.001,gapC103));
	return (1.-smoothstep(.92,1.54,gapC103/radiusC103))*(.11+.30*facingC103);
}

float facing103(vec3 pC103, vec3 nC103, vec3 centreC103, float radiusC103, float forwardC103){
	if(radiusC103<.01 || radiusC103>.16) return .0;
	vec3 qC103=(pC103-centreC103)/radiusC103;
	float gapC103=length(qC103.xz);
	float distC103=length(vec2(gapC103-1.,qC103.y));
	float innerC103=1.-smoothstep(.06,.68,distC103);
	// A broad, soft contact under the turned-down corner of the collar.
	float flapC103=abs(qC103.x)-1.12-.29*qC103.y;
	float overlapC103=1.-smoothstep(.07,.53,abs(flapC103));
	overlapC103*=smoothstep(.62,1.33,qC103.z*forwardC103)*smoothstep(-1.85,-.37,qC103.y)*(1.-smoothstep(-.34,.14,qC103.y));
	float underneathC103=.78-.22*nC103.y;
	return underneathC103*(.32*innerC103+.16*overlapC103);
}

// Fade detail smoothly before it is smaller than one screen pixel.
float visibility103(float amountC103,vec3 pC103){
	float weightC103=1.-smoothstep(3.2,12.,-pC103.z);
	return 1.-min(.53,max(.0,amountC103))*weightC103;
}
#endif
