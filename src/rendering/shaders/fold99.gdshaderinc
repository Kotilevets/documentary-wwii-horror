// Rest chart in millimetres. The groove begins just behind the alar wing,
// turns around the muzzle and finishes outside the oral commissure.
// Return horizontal distance, its y derivative, depth and cheek lift.
vec4 sulcus99(vec2 q,float side){
	float lift=clamp(action84.x+response89.x+.16*side*action84.w,0.,1.);
	float shape=.76*cheek98.y+.24*follow88.y*(1.-follow88.x);
	float travel=.71*cheek98.x+.29*follow88.z*(1.-follow88.x);
	float age=support94.z;
	float asym=side*support94.w;
	// Most of the travel is actual movement of the chart. The smaller
	// shift here is the lip-side edge turning under the moving cheek.
	float bend=28.+.72*asym+.53*age-.87*lift-.68*shape;
	float t=(-q.y-14.)*.025;
	float centre=18.75+t*(bend-11.35*t)+.18*asym;
	float depth=(.074+.82*age)*(1.+.098*asym)+.55*lift+.085*action84.y;
	depth+=.119*max(0.,-shape)+.074*cheek98.z-.071*max(0.,shape);
	depth*=1.-.18*travel;
	return vec4(q.x-centre,.025*(bend-22.7*t),clamp(depth,.024,1.42),lift);
}

// Differentiate the curved chart and the contact mask together. Each
// return channel is (mm, d/d|x|, d/dy), as in support_field94.
vec3 swept99(vec3 pad,float slope,vec3 gate){
	pad.z+=slope*pad.y;
	return vec3(pad.x*gate.x,pad.yz*gate.x+pad.x*gate.yz);
}

void fold_pads99(vec2 q,float side,float drop,inout vec3 dx,inout vec3 dy,inout vec3 dz){
	if(q.y>=-9. || q.y<=-55. || q.x<=7. || q.x>=57.) return;
	vec4 line=sulcus99(q,side);
	// Mask the rectangle swept by the wet lip and rigid teeth. A product
	// of cubic ramps leaves zero value and zero slope on both edges.
	vec2 t=clamp((q-vec2(33.,-28.))/vec2(7.,9.),vec2(0.),vec2(1.));
	vec2 stop=1.-t*t*(3.-2.*t);
	vec3 gate=vec3(1.-stop.x*stop.y,stop.yx*6.*t*(1.-t)/vec2(7.,9.));
	vec2 p=vec2(line.x,q.y);
	vec3 groove=swept99(soft_pad94(p,vec2(0.,-24.),vec2(6.6,15.)),line.y,gate);
	vec3 bank=swept99(soft_pad94(p,vec2(7.7,-32.),vec2(11.9,23.)),line.y,gate);
	dx-=side*.32*line.z*bank;
	dy+=(.75*line.w-.22*drop)*bank;
	dz+=line.z*(.66*groove-1.11*bank);
}

// Resolve the narrow return of the skin between vertex samples. The
// cavity fades at each end and loses contrast below a pixel. Output is
// local depression slope and a soft, non-directional occlusion factor.
vec3 fold_detail99(vec2 mm,float footprint){
	vec2 q=vec2(abs(mm.x),mm.y);
	if(q.y>=-10. || q.y<=-57. || q.x<=10. || q.x>=51. || footprint>=3.8) return vec3(0.);
	vec4 line=sulcus99(q,sign(mm.x));
	float a=smoothstep(-57.,-34.+5.*line.w,q.y)*(1.-smoothstep(-21.,-10.,q.y));
	a*=smoothstep(10.,17.,q.x)*(1.-smoothstep(42.,51.,q.x));
	a*=line.z*(1.-smoothstep(.59,3.8,footprint));
	float w=1.56-.34*line.w+.38*footprint;
	float x=line.x/w;
	float b=(line.x-3.62)/3.5;
	float pit=1./(1.+x*x);
	float lip=1./(1.+b*b);
	float slope=-.65*x*pit*pit/w+.174*b*lip*lip;
	return vec3(slope*vec2(sign(mm.x),line.y),.153*pit)*a;
}
