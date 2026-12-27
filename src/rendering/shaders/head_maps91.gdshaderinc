// 1536 x 1152, linear packed slope RG + perceptual roughness B.
// See tools/bake_heads91.py. Work in bind-space millimetres, including on
// animated actors. U is continuous at the nape even in a derivative quad.
#include "res://src/rendering/shaders/epidermis95.gdshaderinc"
#include "res://src/rendering/shaders/roots96.gdshaderinc"
#include "res://src/rendering/shaders/neck96.gdshaderinc"
#include "res://src/rendering/shaders/collar96.gdshaderinc"
uniform sampler2D head_colour91 : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D head_surface91 : filter_linear_mipmap, repeat_enable;

vec3 relief91(vec3 n,vec3 dx,vec3 dy,vec2 du,vec2 dv,vec2 slope) {
	vec3 perp_v=cross(dy,n),perp_u=cross(n,dx);
	vec3 t=perp_v*du.x+perp_u*dv.x;
	vec3 b=perp_v*du.y+perp_u*dv.y;
	// Correct handedness for the second ear and the back of a folded lobe.
	float handed=sign(dot(cross(dx,dy),n));
	t*=inversesqrt(max(.000001,dot(t,t)));
	b*=inversesqrt(max(.000001,dot(b,b)));
	return handed*(slope.x*t+slope.y*b);
}

float level91(vec2 dx,vec2 dy) {
	return clamp(.5*log2(max(1.,max(dot(dx,dx),dot(dy,dy)))),0.,4.);
}

void head_finish91(vec3 p,float zone,float pinna,vec3 grade91,vec3 view_position,
		inout vec3 colour91,inout vec3 n,inout float rough91,inout float glint91) {
	if(zone<.234 || zone>.504 || cast_eyes.z<1.) return;
	const vec2 size91=vec2(1536.,1152.);
	vec2 polar=vec2(p.x,-p.z);
	float azimuth=atan(polar.x,polar.y+.00001);
	vec2 at=vec2(768.-azimuth*244.46199,clamp((140.-p.y)*2.526316,14.,754.));
	float shadow92=1.;
	if(pinna>.5) {
		float h=(p.y-3.3)/32.5;
		float w=(dot(vec2(abs(p.x)-94.2,p.z+4.),vec2(.56,.8285))-5.7*h)/(15.8+3.5*h);
		vec2 meatus92=(vec2(w,h)+vec2(.24,.16))*vec2(4.5,8.5);
		shadow92-=.46*exp(-dot(meatus92,meatus92));
		at=vec2(p.x<0.?192.:576.,960.)+clamp(vec2(w,-h),vec2(-1.09),vec2(1.09))*156.09756;
	}
	vec2 du=dFdx(at),dv=dFdy(at);
	du.x-=1536.*round(du.x/1536.);
	dv.x-=1536.*round(dv.x/1536.);
	vec3 dx=dFdx(view_position)*1000.,dy=dFdy(view_position)*1000.;
	float lod91=level91(du,dv);
	vec3 paint=textureLod(head_colour91,at/size91,lod91).rgb*shadow92;
	vec3 packed91=textureLod(head_surface91,at/size91,lod91).rgb;
	vec3 bump=relief91(n,dx,dy,du,dv,packed91.rg*2.-1.);
	// Use a second, planar basis through the skull fan. Blend *view-space*
	// perturbations rather than tangent normals from unrelated charts.
	float cap=smoothstep(98.,117.,p.y);
	vec2 cap_uv91=vec2(960.)+p.xz*(384./224.);
	vec2 tx=dFdx(cap_uv91),ty=dFdy(cap_uv91);
	if(cap>.0){
		float mip=level91(tx,ty);
		cap_uv91=clamp(cap_uv91,vec2(783.),vec2(1137.));
		vec3 tex=textureLod(head_surface91,cap_uv91/size91,mip).rgb;
		bump=mix(bump,relief91(n,dx,dy,tx,ty,tex.rg*2.-1.),cap);
		packed91.b=mix(packed91.b,tex.b,cap);
		paint=mix(paint,textureLod(head_colour91,cap_uv91/size91,mip).rgb,cap);
	}
	// The central animated face keeps its calibrated landmark sample.
	// Use the full atlas around the temples, jaw, neck, scalp and ears.
	float front91=(1.-smoothstep(54.,79.,abs(p.x)))*smoothstep(50.,79.,-p.z);
	front91*=smoothstep(-86.,-62.,p.y)*(1.-smoothstep(64.,83.,p.y));
	float blend91=1.-front91;
	float hair91=smoothstep(.35,.47,zone)*(1.-front91);
	float span91=max(length(du),length(dv));
	float micro=(1.-smoothstep(.42,1.42,span91))*(1.-hair91)*(1.-cap);
	if(micro>.001) {
		// 16 integer repeats around the head. All four edges of the
		// microdetail field are periodic. Fade inside the chart gutter.
		vec2 sub=fract(at/96.);
		vec2 edge91=min(sub,1.-sub);
		micro*=smoothstep(.008,.045,min(edge91.x,edge91.y));
		vec2 detail91=(vec2(1152.,768.)+384.*sub)/size91;
		vec3 fine=textureLod(head_surface91,detail91,min(2.5,log2(max(1.,span91*4.)))).rgb;
		bump+=relief91(n,dx,dy,du,dv,fine.rg*2.-1.)*(.46*micro);
		packed91.b+=(fine.b-.61)*(.38*micro);
	}
	float throat96=neck_skin96(p,zone,pinna);
	if(throat96>.001){
		paint=neck_colour96(paint,p,throat96,span91);
		packed91.b=mix(packed91.b,.645+.047*complexion87.x,.51*throat96);
	}
	if(grade91.x>=0.) paint=grade91*dot(paint,vec3(.27,.61,.12));
	colour91=mix(colour91,paint,blend91);
	hair_roots96(colour91,p,zone,pinna,complexion87,span91);
	float strength=mix(.43,.88,max(hair91,pinna));
	float visible91=1.-smoothstep(2.8,11.,mix(span91,max(length(tx),length(ty)),cap));
	vec2 u95=dFdx(p.xy),v95=dFdy(p.xy);
	float px95=max(length(u95),length(v95));
	float exposed95=front91*epidermis95(p.xy,zone)*(1.-pinna);
	// The frontal pores are in XY millimetres, not the cylindrical UV
	// of the scalp. Perturb in view space, following the deformed cheek.
	vec3 mapped91=n+bump*((strength+.18*exposed95)*visible91);
	rough91=mix(rough91,packed91.b,mix(.22,.85,blend91));
	glint91=mix(glint91,mix(.215,.261,hair91),.67*blend91);
	float visible95=exposed95*(1.-smoothstep(1.34,3.8,px95));
	if(visible95>.001){
		vec3 detail95=surface95(p.xy,px95);
		float grain95=1.-smoothstep(.24,1.14,px95);
		vec2 tilt95=clamp(detail95.xy,vec2(-.21),vec2(.21));
		mapped91+=relief91(n,dx,dy,u95,v95,tilt95)*(.78*visible95*grain95);
		vec2 optical95=finish95(p.xy,complexion87.x,detail95.z,px95);
		rough91=mix(rough91,optical95.x,.81*visible95);
		glint91=mix(glint91,optical95.y,.88*visible95);
	}
	float length91=dot(mapped91,mapped91);
	if(length91>.01 && length91<4.) n=mapped91*inversesqrt(length91);
}

void street_head91(vec2 mm,vec4 ink,vec3 grade91,vec3 view_position,
		inout vec3 colour91,inout vec3 n,inout float rough91,inout float glint91) {
	float pinna=step(.75,ink.b);
	float z=pinna>.5?(ink.b-.875)*(1000./2.9):(ink.b-.37)*(140./.37);
	head_finish91(vec3(mm,z),ink.g,pinna,grade91,view_position,colour91,n,rough91,glint91);
}
