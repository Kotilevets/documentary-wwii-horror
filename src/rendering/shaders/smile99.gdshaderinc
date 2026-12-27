// Coordinates are head-local millimetres. Offset = pull * weight. The
// derivatives in slope follow the curved labial seam on both sides.
float smile_arc99(vec2 p, out vec3 pull, out vec2 slope) {
	float x=abs(p.x), side=sign(p.x);
	float seal=p.y+42.+.034*p.x+.0026*x*x;
	pull=vec3(0.);
	slope=vec2(0.);
	float cue=max(0.,action84.x);
	if(cue<=0. || x<=4. || x>=60. || abs(seal)>=32.) return 0.;
	// The leading side varies by portrait. Lag strengthens this bias
	// at onset, then reverses it slightly as the cheek relaxes.
	float lead=clamp(.53*bias94.w-.22*bias94.z,-1.,1.);
	float uneven=lead*(.086-.40*clamp(response89.x,-.23,.23))+.10*action84.w;
	float lift=cue*(1.+side*uneven)*(1.-.24*action84.y);
	// A rounded vowel recruits the same corners. Yield to it, especially
	// on /u/. The seam centre and the gap remain under phoneme control.
	float roundness=max(0.,mouth84.y)*(1.-mouth84.x);
	float effort99=lift*(1.-.55*roundness-.14*mouth84.x-.18*mouth84.z);
	pull=vec3(side*(4.35-.8*max(0.,-mouth84.y)),7.85+.28*frame94.y,2.1)*effort99;
	// Both margins move together over a 10 mm ribbon. Spread the
	// remaining lift into the cheek instead of ending at the lip edge.
	float u=clamp((x-4.)/29.,0.,1.);
	float v=clamp((x-33.)/27.,0.,1.);
	float w=clamp((abs(seal)-5.)/27.,0.,1.);
	float width=u*u*(3.-2.*u)-v*v*(3.-2.*v);
	float height=1.-w*w*(3.-2.*w);
	float dx=6.*side*(u*(1.-u)/29.-v*(1.-v)/27.)*height;
	float dy=-6.*width*w*(1.-w)*sign(seal)/27.;
	slope=vec2(dx+dy*(.034+.0052*p.x),dy);
	return width*height;
}

vec3 smile_pull99(vec2 p){
	vec3 pull;
	vec2 slope;
	float weight=smile_arc99(p,pull,slope);
	return weight*pull;
}

void smile_normal99(inout vec3 n,vec2 p,float front){
	vec3 pull;
	vec2 slope;
	if(smile_arc99(p,pull,slope)<=0.) return;
	// Inverse transpose for the rank-one change I + pull * gradient.
	pull*=front;
	float determinant99=1.+dot(slope,pull.xy);
	n=normalize(n-vec3(slope,0.)*(dot(pull,n)/max(.10,determinant99)));
}
