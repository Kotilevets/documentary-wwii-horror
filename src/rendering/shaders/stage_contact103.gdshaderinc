#include "res://src/rendering/shaders/contact103.gdshaderinc"
// Per-draw data. Jacket, sleeves and props often share the same material.
// Radii of zero deliberately opt all unbound objects out of the pass.
instance uniform vec4 neck_ring103;
instance uniform vec4 sleeve_l103;
instance uniform vec4 sleeve_r103;
instance uniform vec3 elbow_l103;
instance uniform vec3 elbow_r103;
instance uniform vec4 rib_side103;
instance uniform vec3 rib_bottom103;

float stage_contact103(vec3 pC103,vec3 nC103){
	if(rib_side103.w>.0)
		return .74*capsule103(pC103,nC103,rib_side103.xyz,rib_bottom103,rib_side103.w);
	if(cage103.z<.01) return .0;
	float directionC103=sign(air103.w);
	if(air103.w>1.5 && pC103.x>.015)
		return facing103(pC103,nC103,vec3(.176,.386,.073),.046,1.);
	vec4 rimC103=neck_ring103;
	if(rimC103.w<.01){
		if(air103.z>.21) rimC103=vec4(.185,.92,.242,.046);
		else if(air103.w>1.5) rimC103=vec4(-.163,.512,.026,.057);
		else if(air103.z<-.01) rimC103=vec4(-.056,1.023,.011,.058);
	}
	float collarC103=facing103(pC103,nC103,rimC103.xyz,rimC103.w,directionC103);
	bool leftC103=pC103.x<cage103.x;
	vec4 rootC103=leftC103?sleeve_l103:sleeve_r103;
	vec3 elbowC103=leftC103?elbow_l103:elbow_r103;
	return max(collarC103,capsule103(pC103,nC103,rootC103.xyz,elbowC103,rootC103.w));
}
