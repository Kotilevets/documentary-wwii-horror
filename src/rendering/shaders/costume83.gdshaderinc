// Sewn in rest space. Local coordinates in mm, including a signed distance
// across the side seam. Derivatives attenuate the thread before it aliases.
float thread_visibility(vec3 cloth_position) {
	return 1.-smoothstep(.85,3.8,length(fwidth(cloth_position))*.62);
}

#include "res://src/rendering/shaders/collar96.gdshaderinc"
vec3 costume_panel(vec3 tint, vec3 p, vec2 panel, vec3 pos, inout vec3 n) {
	if (panel.y < .5) { return tint; }
	float edge=abs(panel.x+.65*sin(panel.y*.073));
	float span=max(.4,length(fwidth(p))*.56);
	float hems=abs(panel.y-12.);
	float seam=min(edge,hems);
	float falloff=1.-smoothstep(3.,16.,span);
	float cut=(1.-smoothstep(.6,1.55+span,seam))*falloff;
	float raised=(1.-smoothstep(.7,1.9+span,abs(seam-2.95)))*falloff;
	float running=(hems<edge?p.x+.69*p.z:panel.y);
	float pricks=(.5+.5*cos(running*1.615))*(1.-smoothstep(.7,3.8,span));
	float thread=(1.-smoothstep(.38,1.14+span,abs(seam-5.8)))*pricks;
	// Compressed yarn near stitching, with a much broader worn selvedge.
	float worn=1.-smoothstep(0.,24.,seam);
	float puckering=sin(running*.427+.39*cos(.17*running))*worn*falloff;
	float flecks=sin(.128*p.x+.063*p.z+.19*p.y+sin(.37*p.y))*falloff;
	// Derivative bump in millimetres. Folded hems catch a moving lamp
	// without a tangent map or a second mesh for the stitching.
	float grain=.08*flecks+.22*puckering;
	float slope=sin(.04*p.x+.023*p.z+.16*sin(.145*p.x));
	float twill=sin(.093*panel.y+2.35*slope+.01*p.z);
	float height=grain-.69*cut+.43*raised+.21*thread+.46*twill*falloff;
	vec3 u=dFdx(pos)*1000.;
	vec3 v=dFdy(pos)*1000.;
	vec3 edge_x=cross(v,n);
	vec3 edge_y=cross(n,u);
	float volume=dot(u,edge_x);
	vec3 gradient=edge_x*dFdx(height)+edge_y*dFdy(height);
	n=normalize(n-sign(volume)*gradient/max(abs(volume),.05));
	return tint*(1.+.037*flecks+.043*puckering-.42*cut+.18*raised+.31*thread+.056*worn);
}
