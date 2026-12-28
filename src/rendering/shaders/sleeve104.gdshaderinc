#ifndef SLEEVE_104_INCLUDED
#define SLEEVE_104_INCLUDED
// Correct the shrinkage of a weighted rotation about the moving shoulder.
// The cap is sewn to two frames with different centres. Interpolate the
// centres before restoring only the part perpendicular to the twist axis.
void cap104(inout vec3 p,inout vec3 n,vec3 joint104,vec3 base104,vec4 turn104,float seam104){
	float loss=4.*seam104*(1.-seam104)*turn104.w;
	if(loss<.0001)return;
	vec3 ray=p-mix(joint104,base104,seam104);
	ray-=turn104.xyz*dot(ray,turn104.xyz);
	float recover=min(inversesqrt(max(.24,1.-loss))-1.,.019/max(.001,length(ray)));
	p+=ray*recover;
	n=normalize(n+turn104.xyz*(dot(n,turn104.xyz)*recover));
}

// A common padded support under the sleeve and armhole. Only the outer
// facing fabric can ride over it. The inner seam stays buried in the coat.
void armhole104(inout vec3 p,inout vec3 n,vec3 top,vec3 axis,float width){
	vec3 v=p-top;
	float along=dot(v,axis);
	if(along>.13 || along<-.11)return;
	vec3 ray=v-axis*clamp(along,0.,.049);
	float reach=length(ray);
	float radius=.073*width;
	if(reach<.024 || reach>radius+.028)return;
	vec3 outward=ray/reach;
	float contact=smoothstep(.14,.75,dot(n,outward))*
			(1.-smoothstep(.003,.028,abs(reach-radius)));
	p+=outward*min(.006,max(.0,radius-reach))*contact;
	n=normalize(mix(n,outward,.48*contact));
}

// A flexed upper arm shortens and thickens. Taper towards both tendons
// and differentiate the profile to keep the highlights on the same roll.
void muscle104(inout vec3 p,inout vec3 n,vec3 top,vec3 axis,float strain){
	vec3 rel=p-top;
	float along=dot(axis,rel);
	float t=(along-.156)/.121;
	float wave=1.-t*t;
	if(wave<=0. || strain<=.0)return;
	vec3 radial=rel-axis*along;
	float expansion=.119*clamp(strain,0.,1.);
	float swell=wave*wave*expansion;
	float slope=-4.*expansion*t*wave/.121;
	p+=radial*swell;
	n=normalize(n+axis*(dot(axis,n)*swell-dot(radial,n)*slope));
}

// A pair of short diagonal folds leaves the armhole as the sleeve is
// pulled. The lower edge of the collar and the front fastenings stay put.
void pull104(inout vec3 p,inout vec3 n,float span,vec2 motion){
	float side=sign(p.x);
	vec2 q=vec2(abs(p.x)/span,(p.y-.454)/span);
	float reach=clamp(motion.x,0.,1.);
	float rise=clamp(motion.y,0.,1.);
	vec2 uv=vec2((q.x-.78)/.44,(q.y+.41-.51*(q.x-.78)-.13*rise)/.59);
	float bell=1.-dot(uv,uv);
	if(bell<=.0)return;
	float strength=(.63*reach+.75*rise)*span;
	float across=uv.y*10.+uv.x*1.67;
	float arc=sin(across);
	vec3 draw=vec3(-side*.012*reach,.052*rise,-.043*reach);
	vec3 crease=vec3(side*.008,.0,sign(p.z)*.014)*strength*smoothstep(.008,.076,abs(p.z));
	vec3 direction=span*draw+arc*crease;
	vec2 grad=-4.*bell*uv;
	vec2 fold=grad*dot(n,direction)+bell*bell*cos(across)*dot(n,crease)*vec2(1.67,10.);
	n=normalize(n-vec3(side*(fold.x/.44-.51*fold.y/.59),fold.y/.59,.0)/span);
	p+=bell*bell*direction;
}

vec3 rotate104(vec3 v,vec4 q){
	return v+2.*cross(q.xyz,cross(q.xyz,v)+q.w*v);
}

// A blended wrist cross-section collapses when a glove turns against
// the sleeve. Interpolate the frame along its short arc instead.
vec4 wrist104(float angle,vec4 glove,float weight){
	vec4 start104=vec4(sin(.5*angle),0.,0.,cos(.5*angle));
	return normalize(mix(start104,dot(start104,glove)<0.?-glove:glove,weight));
}
#endif
