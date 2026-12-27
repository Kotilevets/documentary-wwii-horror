// Rest chart in millimetres. Keep the lip insert, dental arches and eyes
// in this field with the skull. The return value is in model metres.
vec3 juvenile100(vec3 p, float growth){
	float x=abs(p.x), y=p.y;
	float facial=smoothstep(35.,82.,-p.z);
	// Lower the eye line towards mid-height without flattening the rows
	// just below the orbit. Leave space between the nose and upper lip.
	float rim=y-26.;
	float socket=1.-smoothstep(8.,38.,abs(rim));
	float vault=smoothstep(35.,110.,y);
	float height=y*mix(.827+.024*growth,1.103,vault);
	float level=smoothstep(-43.,20.,y)*(1.-smoothstep(48.,99.,y));
	height+=facial*((.146-.017*growth)*rim*socket-(6.4-1.6*growth)*level);
	// A gentle fall from the zygoma into the fuller buccal pad. The
	// mandible tapers continuously rather than narrowing at the mouth.
	float jaw=1.-smoothstep(-94.,-17.,y);
	float side=smoothstep(29.,60.,x);
	float pad=exp(-pow(abs(y+33.)/25.,2.))*side*smoothstep(-24.,57.,-p.z);
	float arch=exp(-pow(abs(y+2.)/18.,2.))*side*facial;
	float width=.931-(.127-.021*growth)*jaw+(.039-.011*growth)*pad-.011*arch;
	float bridge=exp(-pow(.033*abs(y+4.),2.))*(1.-smoothstep(8.,24.,x));
	// Spread the shorter nose through the midface so the youngest
	// profile keeps volume behind the bridge as well as at the tip.
	float depth=.923*p.z+smoothstep(16.,82.,-p.z)*bridge*(8.-1.55*growth);
	depth+=1.36*arch-(2.22-.51*growth)*pad;
	return .001*vec3(width*p.x,height,depth);
}
