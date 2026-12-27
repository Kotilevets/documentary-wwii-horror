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
	vec3 ear_light98=vec3(1.);
	float ear_finish98=.0;
	if(pinna>.5) {
		float h=(p.y-3.3)/32.5;
		vec2 local98=vec2(abs(p.x)-94.2,p.z+4.);
		float across98=dot(local98,vec2(.56,.8285));
		float w=(across98-5.7*h)/(15.8+3.5*h);
		// Inverse of the tilted ear frame. The atlas is shared between
		// the exposed bowl and the back, but the canal is only in front.
		float relief98=dot(local98,vec2(.8285,-.56))+.194*across98;
		float face98=smoothstep(.35,4.35,relief98);
		vec2 meatus98=(vec2(w-.31*(h+.16),h)+vec2(.242,.159))*vec2(5.1,8.2);
		float hole98=exp(-dot(meatus98,meatus98))*face98;
		// Follow actual cartilage height for each head. Avoid a painted
		// circular crease crossing the soft lobule or the rear surface.
		float bowl98=(1.-smoothstep(.42,.87,length(vec2(w,h))))*face98;
		float hollow98=bowl98*(1.-smoothstep(8.7,12.,relief98));
		float raised98=smoothstep(11.9,14.95,relief98);
		float warm98=(.12+.88*raised98)*smoothstep(-.74,-.29,h);
		ear_light98=vec3(1.)-hole98*vec3(.55,.63,.61)-hollow98*vec3(.15,.193,.19);
		ear_light98+=warm98*vec3(.084,.011,-.023);
		ear_light98*=.89+.11*smoothstep(-1.,6.,relief98);
		ear_finish98=.076*hollow98-.036*raised98;
		at=vec2(p.x<0.?192.:576.,960.)+clamp(vec2(w,-h),vec2(-1.09),vec2(1.09))*156.09756;
	} else if(abs(p.x)>78. && abs(p.z)<48. && abs(p.y-3.)<43.) {
		// Head and ear use separate charts. The mastoid recess stays in
		// skull space, behind the tilted concha, even in a full turn.
		float y98=(p.y-3.3)/32.5;
		float z98=(p.z+3.1-5.7*y98)/(15.6+3.5*y98);
		float contact98=1.-smoothstep(.42,1.26,length(vec2(z98,y98)));
		ear_light98*=1.-.315*contact98*smoothstep(78.,88.,abs(p.x));
	}
	vec2 du=dFdx(at),dv=dFdy(at);
	du.x-=1536.*round(du.x/1536.);
	dv.x-=1536.*round(dv.x/1536.);
	vec3 dx=dFdx(view_position)*1000.,dy=dFdy(view_position)*1000.;
	float lod91=level91(du,dv);
	vec3 paint=textureLod(head_colour91,at/size91,lod91).rgb*ear_light98;
	vec3 packed91=textureLod(head_surface91,at/size91,lod91).rgb;
	if(pinna>.5) packed91.b=clamp(packed91.b+ear_finish98,.12,.98);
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
	// The frontal portrait was also baked into the cylindrical preview.
	// On the outer jaw both projections can bring the old silhouette
	// (a piece of collar, a braid or a hard studio shadow) onto bare skin.
	// Continue the same side's clean temple pigment around the mandible.
	if(pinna<.5 && p.y< -14. && p.y> -96. && p.z<0.){
		float radius99=abs(at.x-768.);
		float down99=max(.0,-p.y-22.);
		float edge99=radius99+.022*down99*down99;
		float fade99=smoothstep(-93.,-76.,p.y)*(1.-smoothstep(-34.,-16.,p.y));
		float jaw99=fade99*smoothstep(137.,201.,edge99)*smoothstep(53.,121.,radius99);
		jaw99*=1.-smoothstep(242.,294.,radius99);
		if(jaw99>.001){
			// Reflect around a clean strip at full scale, with a small
			// shear so the pores on either side cannot form a mirror pair.
			float shift99=radius99-212.;
			vec2 bed99=vec2(768.+sign(at.x-768.)*(284.+abs(shift99)),at.y+.22*shift99);
			vec3 clean99=textureLod(head_colour91,bed99/size91,lod91).rgb;
			// Preserve the character's stubble and the fine relief of
			// the original skin. Roll off only the strongest impressions.
			float wash99=jaw99*(1.-smoothstep(.0,.85,groom88.x)*.89);
			front91*=1.-wash99;
			paint=mix(paint,clean99,wash99);
			bump*=1.-.24*wash99;
		}
	}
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
	// Close-cropped undergrowth between the shell and the back of the
	// ear. Suppress the broad baked streaks and resolve finer shafts
	// along the nape without blurring the pinna, earlobe or cheek.
	float nape98=(1.-pinna)*smoothstep(60.,87.,abs(p.x))*smoothstep(8.,23.,p.z);
	nape98*=smoothstep(-52.,-17.,p.y)*(1.-smoothstep(28.,67.,p.y));
	if(nape98>.001){
		float line98=p.z+.16*p.y+1.8*sin(.093*p.y+.022*p.z)+.49*cos(.56*p.z+.06*p.y);
		float shafts98=sin(line98*9.7)+.62*sin(line98*18.31+.64)+.77*sin(line98*4.83-.058*p.y);
		float fine98=(1.-smoothstep(.31,2.2,span91))*shafts98;
		float ash98=1.-smoothstep(.021,.119,paint.r-paint.b);
		float tuck98=nape98*max(hair91*.55,ash98);
		// The low-frequency hue survives the atlas' packed polar map.
		// Fine slopes come from the analytic fibres rather than texels.
		vec3 bed98=textureLod(head_colour91,at/size91,max(1.95,lod91)).rgb;
		paint=mix(paint,bed98,.84*tuck98);
		paint*=1.+tuck98*(.186*fine98-.44-.138*smoothstep(-18.,29.,p.y));
		bump*=1.-.77*tuck98;
		packed91.b=mix(packed91.b,.672,.61*tuck98);
	}
	float throat96=neck_skin96(p,zone,pinna);
	if(throat96>.001){
		// Reduce the ink-like contrast of the four baked folds. Retain
		// their submillimetre detail on top of a softer pigment field.
		float veil101=throat96*(1.-smoothstep(-91.,-68.,p.y));
		veil101*=.79-.20*complexion87.x;
		if(veil101>.001 && lod91<3.6){
			vec2 uv101=vec2(at.x,min(at.y,741.))/size91;
			vec3 band101=textureLod(head_colour91,uv101,max(1.29,lod91)).rgb;
			vec3 field101=textureLod(head_colour91,uv101,3.6).rgb;
			paint+=clamp(field101-band101,vec3(-.073),vec3(.073))*veil101;
		}
		bump*=1.-.39*veil101;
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
	// Keep the dry recess under each wing out of the oil highlight on
	// the tip. Use rest coordinates, including when a speaker inhales.
	if(front91>.5 && abs(p.x)<22. && p.y< -6. && p.y> -25.){
		float u98=(abs(p.x)-10.49)/4.3;
		float v98=(p.y+15.93+1.03*u98+.24*sign(p.x)-.29*u98*u98)/(2.27+.38*tanh(1.84*u98));
		float r98=length(vec2(u98,v98));
		float cave98=(1.-smoothstep(.45,1.53,r98))*(1.-smoothstep(1.19,3.8,px95));
		float shade98=1.-smoothstep(.2,1.14,r98);
		colour91*=1.-.56*cave98*shade98;
		glint91*=1.-.965*cave98;
		rough91=mix(rough91,.811,cave98);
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
