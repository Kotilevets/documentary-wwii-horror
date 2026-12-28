// Knuckle relief in the continuous rest chart. The projected proximal
// direction measures actual curl, independent of interphalangeal bends.
// The signed height also drives the fragment normal on both sides of
// the palm-to-digit boundary.
vec3 heads109(vec2 chart,float face,out vec2 pressure){
	pressure=vec2(.0);
	if(chart.y<42. || chart.y>94. || face<=.0)return vec3(.0);
	vec3 lift=vec3(.0);
	float back=smoothstep(.04,.77,face);
	for(int i=0;i<4;i++){
		vec3 root=roots108[i].xyz;
		vec3 axis=normalize(pads88[i*3].xyz-root);
		float curl=smoothstep(.04,.9,-axis.y);
		vec2 local=chart-vec2(root.x,-root.z);
		local.y+=2.9-3.1*curl;
		local.x-=.056*local.y*root.x/24.;
		float head=hill106(local,vec2(8.7,13.4));
		float ridge=hill106(vec2(local.x,local.y+7.),vec2(3.9,14.));
		float side=hill106(vec2(abs(local.x)-4.5,local.y+1.3),vec2(3.4,9.1));
		float hollow=hill106(vec2(abs(local.x)-8.,local.y+3.),vec2(4.6,13.));
		float strain=back*curl;
		float swell=(2.65*head+.33*ridge+.49*side-.29*hollow)*strain;
		// Pressure moves onto the bisector of the bent knuckle. Preserve
		// the index/middle prominence and smaller, lower ulnar heads.
		vec3 direction=normalize(vec3(.12*axis.x,1.+abs(axis.z),min(.0,axis.y)));
		lift+=direction*swell*(1.07-.063*float(i));
		pressure+=strain*vec2(head+.26*ridge,side+.35*hollow);
	}
	return lift;
}

// Keep a full cross-section as the thenar pad rolls under the thumb.
// Interpolating two differently rotated vertex positions directly
// would flatten the first metacarpal and pinch its inside edge.
vec3 socket109(vec3 p,vec2 uv,float face,vec3 axis,float opposition,
		out vec3 rooted,out vec3 radial){
	vec3 origin=roots108[4].xyz;
	vec3 center=origin+axis*uv.y;
	float u=smoothstep(1.,24.,uv.y);
	vec3 side=vec3(-.386,.477,-.79)*uv.x*.79+vec3(-.452,.647,.61)*face*7.6;
	vec3 hub=vec3(-32.,-14.4,-30.);
	// Allow the belly to slide toward the wrist's centre as the thumb
	// opposes. The radial attachment of the web stays at the same rim.
	vec3 travel=axis*(uv.y-1.)*mix(.55,.36,opposition);
	travel.x*=1.-.84*opposition;
	hub+=travel;
	rooted=hub+side;
	vec3 spoke=p-center;
	vec3 blended=mix(side,spoke,u);
	float r=mix(length(side),length(spoke),u);
	float belly=sin(3.14159265*u)*(.48+1.04*opposition);
	radial=blended/max(.001,length(blended));
	return mix(hub,center,u)+radial*(r+belly);
}

// Thenar and first dorsal interosseous share a moving saddle. Shape
// the heel and its fold independently of the shorter thumb phalanges.
float pad109(vec2 chart,float face,float opposition,float freePad){
	vec2 v=chart-vec2(-18.+4.8*opposition,31.+2.7*opposition);
	float along=v.y+.46*v.x;
	float across=v.x-.28*v.y;
	float pad=hill106(vec2(across,along),vec2(15.,25.));
	float cleft=hill106(vec2(across-11.+.014*along*along,along),vec2(4.,24.));
	float web=hill106(chart-vec2(-24.,46.),vec2(12.,18.));
	float front=smoothstep(.11,.87,-face)*freePad;
	return (.6+1.04*opposition)*front*(pad-.38*cleft)
			+smoothstep(.0,.68,face)*web*(.43+.64*opposition);
}
