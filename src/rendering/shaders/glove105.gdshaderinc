// The grip frame includes roll and pitch. Evaluate the contact in the
// wooden prop's own frame, then return to the glove before solving IK.
vec2 spin105(vec2 p,float a){
	return vec2(cos(a)*p.x-sin(a)*p.y,sin(a)*p.x+cos(a)*p.y);
}

vec3 stock_frame105(vec3 p,float side){
	p.yz=spin105(p.yz,side<0.?.50:.72);
	p.xy=spin105(p.xy,side<0.?1.13:.065);
	return p;
}

// Width, lower contour and upper contour near each support point.
// The left hand also wraps over the upper strip above the stock.
vec3 wood105(float z,float side){
	if(side<0.)return vec3(.021+clamp(.022*z,-.002,.002),-.020-.019*z,.038);
	float front=clamp(-z/.051,0.,1.);
	float rear=clamp(z/.063,0.,1.);
	return vec3(.019+.004*front,-.024+.002*front-.021*rear,.021+.003*front-.013*rear);
}

float press105(inout vec3 p,float side,float weight){
	vec3 seat=stock_frame105(p,side);
	vec3 limits=wood105(seat.z,side);
	vec2 radii=vec2(limits.x,.5*(limits.z-limits.y));
	vec2 ray=seat.xy-vec2(0.,.5*(limits.y+limits.z));
	vec2 norm=abs(ray)/radii;
	float k=pow(pow(norm.x,2.8)+pow(norm.y,2.8),1./2.8);
	if(k>=1.26)return .0;
	vec2 target=k<.001?vec2(side*radii.x,0.):ray/k;
	float pressure=weight*(1.-smoothstep(.99,1.26,k));
	// Bring penetrating samples up to the wood. Neighbouring leather
	// yields only across the final fraction of a millimetre.
	seat.xy+=pressure*(target-ray)*(1.-smoothstep(1.,1.036,k));
	seat.xy=spin105(seat.xy,side<0.?-1.13:-.065);
	seat.yz=spin105(seat.yz,side<0.?-.50:-.72);
	p=seat;
	return pressure;
}
