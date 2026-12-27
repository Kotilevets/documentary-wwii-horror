// Fine hairs that lie flat along the brow. The raised portion consists
// of tapered ribbons on the mesh. Rest space in mm, not screen space.
vec3 brow_bed96(vec3 skin,vec2 p,float width){
	float u96=(abs(p.x)-16.)/52.;
	if(u96<=0. || u96>=1. || p.y<31. || p.y>54.) return skin;
	float side96=sign(p.x);
	float seed96=relief94.x*1.713+.73*side96;
	float density96=groom88.w;
	float tail96=1.-smoothstep(.51,1.,u96);
	float root96=smoothstep(.0,.125,u96)*(1.-smoothstep(.79,1.,u96));
	float arc96=45.94-22.*(u96-.46)*(u96-.46)+.51*sin(seed96)+.46*sin(seed96*.74+u96*4.2);
	float t96=p.y-arc96;
	float span96=1.38+tail96*(1.79+.96*density96);
	float broad96=(1.-smoothstep(.27,1.26+.13*width,abs(t96)/span96))*root96;
	if(broad96<.001) return skin;
	// Follow the local follicle direction. Two ranks interleave at the
	// arch. Remove high frequencies before reaching one pixel per fibre.
	float near96=1.-smoothstep(.21,.89,width);
	float inner96=1.-smoothstep(.0,.33,u96);
	float tilt96=inner96*1.14+.26*(1.-u96)-.22*u96-.19*t96*tail96;
	float x96=abs(p.x);
	vec2 chart96=vec2(.238*x96+.24*t96,(t96-tilt96*sin(x96*.64+seed96)*1.31)*1.19)+seed96;
	float bed96=variation87(vec2(.3*x96,t96*.9)+seed96);
	float n96=variation87(chart96);
	float filament96=variation87(vec2(.34*x96,(t96+.63*inner96*sin(x96*.69+seed96))*2.2)+seed96*.76);
	float hair96=clamp(.53+.26*bed96+near96*(.56*n96+.38*filament96),.09,1.);
	float cover96=clamp(broad96*(.365+.43*density96)*hair96,.0,.68);
	vec3 root_colour96=mix(vec3(.091,.054,.034),vec3(.039,.022,.014),density96);
	root_colour96=mix(root_colour96,vec3(.151,.128,.097),groom88.z*.81);
	return mix(skin,root_colour96,cover96);
}

// UNORM8 codes 144/145 on the upper lid, 146/147 on the lower. Keep
// ageing lashes lighter than the dark edge and softer below the iris.
vec3 lash_tone96(vec2 p,float tag){
	float index96=round(tag*255.)-144.;
	float lower96=step(1.5,index96);
	float strand96=mod(index96,2.);
	float pigment96=clamp(groom88.w*.76+.18*sin(relief94.x+sign(p.x)),.0,1.);
	float melanin96=mix(.057,.013,pigment96);
	float grey96=groom88.z*(.21+.53*strand96);
	vec3 fibre96=vec3(1.,.693,.53)*melanin96*(.86+.4*strand96);
	return mix(fibre96,vec3(.154,.127,.106),grey96)*(1.+.49*lower96);
}
