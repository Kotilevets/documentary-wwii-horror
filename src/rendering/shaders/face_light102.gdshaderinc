// Millimetres in the portrait at rest. The two outputs modulate incoming
// diffuse light (indirect visibility, thin tissue seen against a light).
// Leave the renderer in charge of colour, direction, shadows and Fresnel.
float falloff102(vec2 q){
	float weight=max(0.,1.-dot(q,q));
	return weight*weight;
}

vec2 face_light102(vec2 mm,float zone,float front,float age,float close_up,
		float blink102,inout float rough,inout float shine){
	float skin=smoothstep(.204,.244,zone)*(1.-smoothstep(.26,.32,zone))*close_up;
	if(skin<.001) return vec2(1.,0.);
	float x=abs(mm.x);
	float y=mm.y;
	vec2 q=vec2(x,y);
	float ear=smoothstep(85.,99.,x)*(1.-smoothstep(17.,38.,abs(y-3.)));
	float bowl=falloff102((q-vec2(98.,2.))/vec2(11.,20.));
	// The shelf is narrower over the closed lids. The outer temple is open.
	float lid=clamp(blink102,0.,1.);
	float brow=falloff102((q-vec2(37.,31.+5.*lid))/vec2(36.,23.-6.*lid));
	float duct=falloff102((q-vec2(21.,21.))/vec2(14.,21.));
	float ala=falloff102((q-vec2(14.,-12.))/vec2(9.,10.));
	float nose=falloff102((q-vec2(7.,-17.))/vec2(21.,12.));
	float underlip=falloff102((q-vec2(1.,-56.))/vec2(34.,11.));
	float throat=smoothstep(63.,93.,-y+.23*x)*(1.-smoothstep(50.,84.,x));
	float cavity=front*((.27+.11*age)*brow+.21*duct+.37*nose+.16*underlip)
		+.27*ear*bowl+.32*throat;
	float occluded=skin*min(.52,cavity);

	// Change the width and strength of the reflected lobe together. Keep
	// pore-scale variation and the dry inside of the nostril from head_maps91.
	float malar=falloff102((q-vec2(53.,6.+.29*(x-49.)))/vec2(32.,20.));
	float forehead=falloff102((q-vec2(12.,61.))/vec2(57.,32.));
	float relief=front*(.84*malar+.61*forehead)*(1.-.25*age);
	float film=front*epidermis95(mm,zone)*skin*smoothstep(.035,.16,shine);
	// Where the oil map is already smooth (notably the tip of the nose),
	// avoid stacking a second tight hotspot on top of it.
	float dry=smoothstep(.43,.62,rough);
	rough=clamp(rough+occluded*.13+film*(.016-dry*(.037+.075*relief)),.0,1.);
	shine=mix(shine,min(.415,shine*1.35+.027+.07*relief),film*(.32+.68*dry))*(1.-.78*occluded);

	// Selective transmission through helix and nasal wings. A shadowed
	// light contributes nothing here, including when a hat blocks the sun.
	float thin=ear*(1.-.81*bowl)+.38*front*ala*(1.-nose);
	return vec2(1.-occluded,skin*thin*(1.-.23*age));
}
