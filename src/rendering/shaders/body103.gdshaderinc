#include "res://src/rendering/shaders/thorax104.gdshaderinc"
// Local torso space, pelvis at zero and the sternum facing -Z.
// Each compact profile returns displacement and its vertical derivative.
vec2 lobe103(float y,float mid,float radius){
	float u=(y-mid)/radius;
	float k=max(0.,1.-u*u);
	return vec2(k*k,-4.*k*u/radius);
}

void chest103(inout vec3 p,inout vec3 n,vec2 air){
	if(p.y<=.096 || p.y>=.531 || air.x+air.y<=0.) return;
	vec2 ribs=lobe103(p.y,.354,.177)*air.x;
	vec2 abdomen=lobe103(p.y,.201,.105)*air.y;
	// Side expansion tapers at the armhole. The anterior wall
	// advances further than the back without separating the placket.
	vec2 lateral=.029*ribs+.014*abdomen;
	vec2 deep=.034*ribs+.026*abdomen;
	vec2 forward=.0035*ribs+.0029*abdomen;
	vec2 lift=.0031*ribs+.0009*abdomen;
	// Inverse transpose of this triangular deformation gradient.
	n.x/=1.+lateral.x;
	n.z/=1.+deep.x;
	n.y=(n.y-n.x*p.x*lateral.y-n.z*(p.z*deep.y-forward.y))/(1.+lift.y);
	n=normalize(n);
	p+=vec3(p.x*lateral.x,lift.x,p.z*deep.x-forward.x);
	ribs104(p,n,p-vec3(0.,.096,0.),.435,.186,-1.,.0,air);
}
