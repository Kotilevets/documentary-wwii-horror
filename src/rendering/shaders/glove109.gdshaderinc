// Open hands are expressed in the prop frame. For palms rubbing
// together the gap is a common plane. The other glove moves along it.
// For the cheek and collar the same channels hold the local support.
float touch109(inout vec3 p, vec3 stop, float side, float grip) {
	float weight = smoothstep(.31,.97,grip);
	float gap;
	vec3 outward;
	if(stop.x>1.) {
		vec2 slip = (p.yz-stop.yz)/vec2(.102,.054);
		weight *= 1.-smoothstep(.74,1.08,dot(slip,slip));
		outward = vec3(side,.0,.0);
		gap = side*p.x+.01865;
	} else {
		vec3 ray=p-stop;
		outward=ray/max(.0001,length(ray));
		gap=length(ray)-.084;
	}
	float load=weight*(1.-smoothstep(.0,.009,gap));
	// Ease the last millimetre onto the surface, then flatten the pad.
	p+=outward*weight*clamp(.00035-gap,-.0012,.015)*load;
	return load;
}

// The dorsal crown follows the head of the metacarpal. The saddle
// rolls towards the index when a long handle pulls against the thumb.
void leather109(inout vec3 v,vec3 p,float side,float digit,float thumb,float amount){
	float saddle=smoothstep(.262,.282,-p.y)*(1.-smoothstep(.289,.306,-p.y));
	float web=1.-smoothstep(.0,.037,abs(p.z+.153));
	float inward=1.-smoothstep(-.021,.001,p.x*side);
	v.x-=side*.0027*saddle*web*inward*amount;
	v.z+=.0013*saddle*web*amount;
	if(thumb>.5) {
		v.y-=.0017*amount*saddle;
	} else if(digit>.5 && digit<4.5) {
		float head=1.-smoothstep(.0,.022,abs(p.y+.316-.001*digit));
		float back=smoothstep(-.002,.01,p.x*side);
		v.x+=side*amount*head*(.0011+.0021*back);
		v.y+=amount*head*(.0016-.0033*back);
	}
}
