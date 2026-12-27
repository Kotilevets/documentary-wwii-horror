// The last loop of the same head mesh sits inside the collar. On a
// skinned walker the frame is relative to the skeleton. For a separate
// head node it is relative to that node, including its nonuniform scale.
uniform mat4 collar_frame97;
uniform bool open_collar97 = false;

void throat97(inout vec3 position97, inout vec3 normal97, vec3 rest97){
	if(rest97.y>=-72.) return;
	float width97=length(collar_frame97[0].xyz);
	if(width97<.01 || width97>.22) return;
	float low97=1.-smoothstep(-151.,-72.,rest97.y);
	float v97=clamp((rest97.y+154.)/75.,0.,1.1);
	vec2 radial97=vec2(rest97.x,rest97.z-12.);
	radial97/=max(length(radial97),.01);
	float slope97=1.-.145*smoothstep(.0,.72,v97);
	float tendon97=radial97.y+.49-.65*v97;
	slope97+=.038*exp(-20.*tendon97*tendon97)*sin(3.14159*clamp(v97,.0,1.));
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
	wall97+=cross(f97[2],f97[0])*(hollow97+.163*sin(3.14159*clamp(v97,.0,1.)));
	position97=mix(position97,target97,low97);
	normal97=normalize(mix(normal97,normalize(wall97),low97));
}
