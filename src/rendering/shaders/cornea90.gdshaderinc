// Light arriving from the reverse camera in this actor's own World3D.
// Its lens is centred at the level of the eyes. This texture never holds
// the game's HUD or a copy of the forward-facing player's view.
uniform sampler2D world_film90 : source_color, hint_default_black, filter_linear, repeat_disable;
uniform mat3 film_frame90 = mat3(1.);
uniform float world_gain90 = 0.;

vec3 corneal90(vec2 eye90, vec2 aim90, float closed90, float code90,
		mat3 axes90, vec3 toward90) {
	if(world_gain90<.001 || closed90>.975) return vec3(0.);
	vec2 look90=clamp(target88(aim90,closed90),vec2(-5.4,-3.45),vec2(5.4,3.45));
	// The cap follows ocular rotation about the deeper centre of the
	// globe. Keep a continuous tangent across the edge of the cornea.
	vec2 d90=eye90-.46*look90;
	float radius90=length(d90);
	float dome90=1.-smoothstep(4.55,8.45,radius90);
	vec2 tilt90=d90*mix(.069,.12,dome90);
	float h90=aperture89(code90);
	float edge90=1.-smoothstep(.025,.125,abs(h90-.049));
	tilt90.y+=edge90*.115;
	vec3 n90=normalize(normalize(axes90[0])*tilt90.x+normalize(axes90[1])*tilt90.y
		-normalize(axes90[2])*sqrt(max(.084,1.-dot(tilt90,tilt90))));
	vec3 ray90=film_frame90*reflect(-toward90,n90);
	float facing90=clamp(dot(n90,toward90),0.,1.);
	// Project into the matching 138 degree square lens and feather its
	// rim. At grazing angles the iris is hidden by the lid or sclera.
	vec2 ndc90=vec2(ray90.x,-ray90.y)/max(.015,-ray90.z*2.6050891);
	vec2 st90=.5+.5*ndc90;
	float field90=1.-smoothstep(.76,1.,max(abs(ndc90.x),abs(ndc90.y)));
	float distance90=length(fwidth(eye90));
	float coverage90=1.-smoothstep(1.23,4.39,distance90);
	float lid90=(1.-smoothstep(.46,.964,closed90))*(1.-.87*smoothstep(.62,.98,h90));
	float factor90=field90*coverage90*lid90*world_gain90*smoothstep(.12,.45,facing90);
	if(factor90<.001) return vec3(0.);
	// Four offsets bound sub-pixel motion on a small wet surface.
	vec2 pixel90=clamp(fwidth(st90)*.31,vec2(.0016),vec2(.041));
	vec3 sky90=textureLod(world_film90,st90,.0).rgb*.36;
	sky90+=.16*(textureLod(world_film90,st90+pixel90,.0).rgb
		+textureLod(world_film90,st90-pixel90,.0).rgb
		+textureLod(world_film90,st90+vec2(pixel90.x,-pixel90.y),.0).rgb
		+textureLod(world_film90,st90-vec2(pixel90.x,-pixel90.y),.0).rgb);
	float fresnel90=.021+.979*pow(1.-facing90,5.);
	float wet90=mix(.33,1.,dome90)+edge90*.43;
	// Forward+ receives the specular term separately from diffuse light.
	// Recover highlight contrast from the LDR reverse camera, keeping
	// black at zero. No light is added in a completely dark room.
	vec3 radiance90=sky90*(2.32+5.54*sky90);
	return radiance90*(factor90*fresnel90*wet90);
}

vec3 silver90(vec3 rgb90) {
	return vec3(dot(rgb90,vec3(.27,.61,.12)));
}
