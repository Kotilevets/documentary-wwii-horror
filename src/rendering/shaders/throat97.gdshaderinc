// The last loop of the same head mesh sits inside the collar. On a
// skinned walker the frame is relative to the skeleton. For a separate
// head node it is relative to that node, including its nonuniform scale.
uniform mat4 collar_frame97;
uniform bool open_collar97 = false;

// Straight interpolation of two rotated radii loses width halfway down
// the neck. Restore the missing arc without moving the centreline or
// changing a single point of the collar and jaw at either endpoint.
vec3 twist101(vec3 head101, vec3 chest101, float weight101, float radius101){
	vec3 chord101=mix(head101,chest101,weight101);
	float span101=length(chord101);
	float recover101=min(.012,radius101*max(0.,1.-span101));
	return chord101*(recover101/max(.41,span101));
}

#include "res://src/rendering/shaders/neck103.gdshaderinc"

void throat103(inout vec3 position97, inout vec3 normal97, vec3 rest97, mat3 head101, vec3 drive103){
	if(rest97.y>=-72.) return;
	float width97=length(collar_frame97[0].xyz);
	if(width97<.01 || width97>.22) return;
	float v97=clamp((rest97.y+154.)/75.,0.,1.1);
	vec2 radial97=vec2(rest97.x,rest97.z-12.);
	// The centre pole on the hidden lower fan has no radial direction.
	// The narrow and regular profiles place it at Z = 12 and 14 mm.
	if(length(radial97)<3.){
		position97=collar_frame97[3].xyz;
		normal97=-normalize(collar_frame97[1].xyz);
		return;
	}
	radial97/=max(length(radial97),.01);
	// The underside of the chin stays mobile during speech. The soft
	// flank begins following the collar before reaching that underside.
	float chin101=smoothstep(.45,.94,-radial97.y);
	float low97=1.-smoothstep(-153.,-72.-5.*chin101,rest97.y);
	float slope97=1.-.101*smoothstep(.0,.80,v97);
	vec3 tube97=vec3(radial97.x*slope97,v97,radial97.y*slope97);
	// In the open checked shirt continue the SAME skin to the inset
	// vest. Roll the tangent into the clavicle before the shirt edge.
	float hollow97=.0;
	if(open_collar97){
		float front97=smoothstep(.47,.99,-radial97.y);
		float u97=clamp(v97/.86,.0,1.);
		float inset97=front97*(1.-smoothstep(.0,1.,u97));
		tube97.yz-=vec2(.352,.671)*inset97;
		float grad97=front97*6.*u97*(1.-u97)/.86;
		hollow97=.671*grad97/(1.+.352*grad97);
	}
	vec3 target97=(collar_frame97*vec4(tube97,1.)).xyz;
	// Transform an elliptical normal independently of the vertex. Using
	// the column cofactors also handles a nonuniformly scaled actor.
	mat3 f97=mat3(collar_frame97);
	vec3 wall97=cross(f97[1],f97[2])*radial97.x+cross(f97[0],f97[1])*radial97.y;
	wall97+=cross(f97[2],f97[0])*(hollow97+.121*sin(3.14159*clamp(v97/.80,.0,1.)));
	position97=mix(position97,target97,low97);
	vec3 axis101=vec3(radial97.x,0.,radial97.y);
	vec3 root101=f97*axis101;
	vec3 crown101=normalize(head101*axis101);
	float radius101=min(.064,length(root101))*.90;
	position97+=twist101(crown101,normalize(root101),low97,radius101);
	normal97=normalize(mix(normal97,normalize(wall97),low97));
	neck_bend103(position97,normal97,radial97,rest97.y,head101,f97,low97,drive103);
}

// Compatibility for the isolated collar geometry probe.
void throat97(inout vec3 position97, inout vec3 normal97, vec3 rest97, mat3 head101){
	throat103(position97,normal97,rest97,head101,vec3(0.,0.,.38));
}
