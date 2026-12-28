#ifndef SCAPULA_103_INCLUDED
#define SCAPULA_103_INCLUDED
#include "res://src/rendering/shaders/thorax104.gdshaderinc"
// A shallow rotating ridge over the back of the rib cage. The blade
// slides outwards on a forward reach and tilts on arm elevation.
// Inputs are the posed garment in chest coordinates and its half-width.
void blade103(inout vec3 vS, inout vec3 nS, vec3 centreS, float spanS,
		float frontS, float glideS, float liftS){
	if(spanS<.07 || spanS>.35) return;
	vec3 relS=(vS-centreS)/spanS;
	float rearS=-frontS*relS.z;
	float outS=clamp(glideS,0.,1.);
	float upS=clamp(liftS,0.,1.);
	if(rearS<.12){
		pec104(vS,nS,relS,spanS,frontS,outS,upS);
		return;
	}
	float uS=abs(relS.x)-(.52+.128*outS);
	float hS=relS.y+.28-.086*upS;
	float slopeS=.16+.18*upS-.10*outS;
	vec2 locS=vec2((uS-slopeS*hS)/.335,hS/.582);
	float bellS=1.-dot(locS,locS);
	if(bellS<=.0) return;
	float tS=clamp((rearS-.12)/.39,0.,1.);
	float depthS=tS*tS*(3.-2.*tS);
	float scaleS=.032+.014*upS-.012*outS;
	vec3 riseS=vec3(sign(relS.x)*outS*.018,.009*upS,-frontS*scaleS);
	vS+=riseS*(bellS*bellS*depthS*spanS);
	// Inverse-transpose update of the local rank-one displacement.
	vec2 partialS=-4.*bellS*depthS*locS/vec2(.335,.582);
	vec3 gradS=vec3(sign(relS.x)*partialS.x,partialS.y-slopeS*partialS.x,
			-frontS*bellS*bellS*6.*tS*(1.-tS)/.39);
	nS=normalize(nS-gradS*dot(riseS,nS)/max(.5,1.+dot(gradS,riseS)));
}
#endif
