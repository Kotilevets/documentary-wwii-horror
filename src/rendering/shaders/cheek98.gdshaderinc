// Same rest chart and analytic partial derivatives as support_field94.
// The channel for each component is (mm, d/d|x|, d/dy). -Z is forward.
uniform vec4 cheek98=vec4(0.);

void speech_pads98(vec2 q98,float side98,inout vec3 dx98,inout vec3 dy98,inout vec3 dz98){
	if(q98.y>=3. || q98.y<=-92. || (q98.x<33. && q98.y>=-64.)) return;
	// Follow the measured opening and corner shape rather than the
	// amplitude of a voiced consonant. Lag remains local to the skin.
	float lag98=clamp(follow88.z,0.,1.)*(1.-follow88.x);
	float drop98=.71*cheek98.x+.29*lag98;
	float corners98=.76*cheek98.y+.24*follow88.y*(1.-follow88.x);
	float press98=.67*cheek98.z+.33*follow88.x;
	float bite98=cheek98.w;
	if(drop98+abs(corners98)+press98+bite98<.00001) return;
	float round98=max(0.,corners98);
	float broad98=max(0.,-corners98);
	float tone98=.92+.18*support94.z;
	if(q98.x>33. && q98.x<74.){
		// In the depth direction a thinning buccal pad feeds both banks.
		// Integral of a pad scales with its two radii. Counterweights
		// move 55% to the cheekbone and 45% toward the mandibular angle.
		vec3 hollow98=soft_pad94(q98,vec2(51.,-38.),vec2(18.,26.));
		vec3 upper98=soft_pad94(q98,vec2(54.,-15.),vec2(20.,18.));
		vec3 lower98=soft_pad94(q98,vec2(58.,-55.),vec2(13.,24.));
		float bias98=tone98*(1.+.117*side98*support94.w);
		float stretch98=bias98*(1.97*drop98+.87*round98-.66*broad98-1.16*press98);
		float clamp98=bias98*(.84*press98+.37*bite98);
		float lift98=bias98*(1.32*broad98-.68*round98-1.43*drop98);
		dx98+=side98*(hollow98*(.86*lift98-.41*round98)+lower98*(clamp98-.58*drop98));
		dy98+=hollow98*lift98+lower98*(.53*press98-1.27*drop98)+upper98*.86*broad98;
		dz98+=stretch98*(hollow98-.715*upper98-.675*lower98);
		dz98+=clamp98*((312./468.)*hollow98-lower98);
	}
	// The mentalis lifts the chin pad during a seal or bite. Its upper
	// edge presses into the labiomental fold. The lip loops, wet line,
	// nose, ears and fixed collar remain outside all five supports.
	if(q98.y< -64. && q98.x<31.){
		vec3 pad98=soft_pad94(q98,vec2(0.,-78.),vec2(31.,14.));
		vec3 groove98=soft_pad94(q98,vec2(0.,-70.),vec2(20.,6.));
		float lift98=tone98*(1.04*press98+.89*bite98+.34*round98);
		float swing98=drop98*(.82+.31*drop98);
		dy98+=pad98*(lift98-swing98);
		dz98+=pad98*(1.18*swing98-1.43*lift98)+groove98*.72*lift98;
	}
}
