shader_type spatial;
render_mode cull_disabled, sss_mode_skin;
#include "res://src/rendering/shaders/scatter89.gdshaderinc"
#include "res://src/rendering/shaders/hand_maps91.gdshaderinc"
uniform float hand_age91 : hint_range(0.,1.) = .4;
uniform vec3 tint;
#include "res://src/rendering/shaders/grip105.gdshaderinc"
#include "res://src/rendering/shaders/palm106.gdshaderinc"
#include "res://src/rendering/shaders/nail107.gdshaderinc"
#include "res://src/rendering/shaders/wrist106.gdshaderinc"
#include "res://src/rendering/shaders/cast_contact108.gdshaderinc"
#include "res://src/rendering/shaders/cast_touch109.gdshaderinc"
uniform vec3 grip106;
varying float shadow108;
varying float free106;
uniform vec4 bends107[5];
varying float flex107;
uniform vec4 pressure88 = vec4(1.,1.,0.,0.);
uniform vec4 timing93=vec4(0.);
uniform vec4 loads93=vec4(1.);
varying vec3 rest;
varying vec3 pad88;
varying float shade88;

void vertex() {
	float pressure=mix(pressure88.x,pressure88.y,COLOR.a);
	float opening=mix(pressure88.z,pressure88.w,COLOR.a);
	// The common morph already opened the fingers together. Re-evaluate
	// at the local phase of this digit without moving the wrist or thumb.
	if(UV2.y>.5 && UV2.y<4.5){
		int id93=clamp(int(round(UV2.y))-1,0,3);
		float delta93=timing93[id93]-opening;
		VERTEX+=CUSTOM1.xyz*(.001*delta93);
		NORMAL=normalize(NORMAL+CUSTOM2.xyz*delta93);
		opening=timing93[id93];
		pressure=loads93[id93];
	}
	// The middle hinge leads the distal pad through the release.
	// Keep both authored poses exact, including the opposed thumb.
	if(UV2.y>.5){
		float arc105=smoothstep(.03,1.,UV2.x)*(.046-.095*smoothstep(1.23,2.88,UV2.x));
		float lag105=4.*opening*(1.-opening)*arc105;
		VERTEX+=CUSTOM1.xyz*(.001*lag105);
		NORMAL=normalize(NORMAL+CUSTOM2.xyz*lag105);
	}
	// The relative shape already contains (1 - opening) of the
	// compressed pad. Recover its natural shape as contact breaks.
	VERTEX+=CUSTOM0.xyz*.001*(pressure-(1.-opening));
	free106=1.;
	if(UV2.y<-.5){
		// Respect the fitted relief in the authored morph and leave
		// clearance for the actual shaft or moving sheet.
		float clearance=.005;
		if(contact_kind105==1 || contact_kind105==2){
			clearance=min(shaft105(VERTEX,start105,join105,-NORMAL).w,
				shaft105(VERTEX,join105,end105,-NORMAL).w);
		}else if(contact_kind105==3){
			clearance=abs((sheet105*vec4(VERTEX,1.)).z)-.005;
		}else if(contact_kind105==4){
			clearance=VERTEX.y;
		}
		free106=.63*smoothstep(.0001,.004,clearance);
		VERTEX+=NORMAL*(.001*palm_mm106(vec2(UV.x*36.,UV2.x*104.),UV.y,grip106,
			hand_seed91,hand_age91,free106));
	}
	flex107=.0;
	if(UV2.y>.5){
		int digit107=clamp(int(round(UV2.y))-1,0,4);
		vec4 curves107=bends107[digit107];
		vec2 angles107=mix(curves107.xy,curves107.zw,opening);
		flex107=mix(angles107.x,angles107.y,smoothstep(1.3,1.65,UV2.x));
	}
	// Separate digits first, then protect the garment and grip surface.
	shadow108=separate108(VERTEX,NORMAL,UV2);
	vec2 touch=touch109(VERTEX,NORMAL,UV2);
	shadow108=1.-(1.-shadow108)*(1.-.84*touch.x);
	float contact105=limit105(VERTEX,NORMAL,UV,UV2,opening);
	contact105=max(contact105,touch.y);
	bridge106=UV2.y<-.5?wrist106(VERTEX,mat3(MODELVIEW_MATRIX)):vec4(.0);
	rest=VERTEX*1000.;
	pad88=COLOR.rgb*vec3(pressure,sqrt(pressure),pressure);
	pad88.rg=max(pad88.rg,vec2(.72,.93)*contact105);
	pad88.b=max(pad88.b,contact105*(1.-contact105)*1.7);
	// Preserve the web and palm occlusion. Beyond the knuckle the
	// spacing is dynamic, including the opposite thumb.
	float root108=UV2.y>.5?1.-smoothstep(-.19,.47,UV2.x):1.;
	shade88=CUSTOM0.w*(1.-.38*opening)*root108;
}

float fleck87(vec3 p) {
	p=fract(p*vec3(.1031,.1030,.0973));
	p+=dot(p,p.yzx+33.33);
	return fract((p.x+p.y)*p.z)-.5;
}
float line87(float u, float w, float aa) {
	return 1.-smoothstep(w,w+aa,abs(u));
}
void fragment(){
	float t=UV2.x;
	float x=UV.x;
	float z=UV.y;
	float pixel=max(.01,length(fwidth(rest)));
	float aa=clamp(fwidth(t)*.67,.008,.23);
	float dry=1.-smoothstep(.48,2.9,pixel);
	float grain=fleck87(floor(rest*1.35))*dry;
	float flush=.5+.24*sin(dot(rest,vec3(.127,.089,.056)))+.26*cos(rest.y*.127-rest.x*.051);
	float crease=0.;
	float spec=.31;
	vec3 c=tint*(.94+.037*grain);
	c*=mix(vec3(.949,.969,.992),vec3(1.055,1.023,.979),flush);
	float nail=0.;
	vec4 plateShape107=vec4(.0);
	if (UV2.y>.0){
		float fold=min(abs(t),min(abs(t-1.),abs(t-2.)));
		float side=pow(abs(x),3.)*(1.-smoothstep(.59,2.7,t));
		c*=1.-.069*side*smoothstep(-.08,.44,t);
		float red=1.-smoothstep(.012,.28,fold);
		c*=vec3(1.-red*.014,1.-red*.131,1.-red*.137);
		c*=mix(vec3(1.),vec3(1.067,.981,.936),smoothstep(2.16,2.83,t));
		float a=t+.043*x*x+.016*sin(7.*x+1.6*t);
		float k=a-floor(a+.50);
		float near_joint=step(-.11,t)*(1.-step(2.37,t))*abs(z);
		crease=near_joint*(line87(k,.012,aa)+.45*line87(k+.074,.009,aa)+.35*line87(k-.069,.007,aa));
		plateShape107=plate107(UV,UV2,hand_seed91,false);
		nail=cover107(plateShape107,z);
		crease*=.53;
		vec3 bed=tint*vec3(1.117,1.076,1.166);
		c=mix(c,bed,nail);
		spec+=.124*nail;
	}else{
		float tendon=.5+.5*cos((x+.23)*PI*3.93);
		c*=1.-.081*(1.-tendon)*max(z,0.)*smoothstep(.157,.76,t);
		float saddle=x-.20-3.8*(t-.56)*(t-.56)+.08*(1.-pressure88.w);
		float band=smoothstep(.18,.46,t)*(1.-smoothstep(.59,.87,t))*max(-z,.0);
		float fold109=band*line87(saddle,.013,.024+aa);
		c*=vec3(1.)-vec3(.11,.18,.19)*fold109*dry;
		crease+=fold109*(.42+.58*grip106.x);
		c*=1.-.079*smoothstep(.868,1.,t);
	}
	// A compressed centre blanches while the displaced rim reddens.
	// The broad occlusion lingers slightly longer than the pressure.
	float contact88=pad88.g*(1.-nail);
	c*=vec3(1.)+vec3(.113,.188,.166)*pad88.r+vec3(.107,-.085,-.089)*pad88.b;
	c*=1.-.102*crease*dry;
	float trapped=clamp(.65*contact88+.79*shade88,0.,1.);
	c*=1.-vec3(.39,.45,.48)*trapped;
	float contact108=clamp(shadow108,.0,1.);
	// Scatter warm light back into the shaded epidermis. Avoid double
	// darkening if a prop already occludes most of the hemisphere.
	c*=1.-vec3(.31,.41,.47)*contact108*(1.-.62*trapped);
	AO=(1.-.69*trapped)*(1.-.72*contact108);
	AO_LIGHT_AFFECT=.38+.17*contact108;
	float edge_light=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),3.);
	ALBEDO=c+edge_light*tint*vec3(.039,.017,.010);
	ROUGHNESS=.623-.274*nail+.044*grain+.07*crease-.058*pad88.r;
	NORMAL=wrist_normal106(NORMAL,bridge106);
	hand_maps91(UV,UV2,hand_age91,nail,VERTEX,NORMAL,ALBEDO,ROUGHNESS);
	if(UV2.y<-.5){
		palm_surface106(vec2(UV.x*36.,UV2.x*104.),UV.y,grip106,hand_seed91,hand_age91,
			free106,VERTEX,NORMAL,ALBEDO,ROUGHNESS);
	}
	if(UV2.y>.5){
		vec2 force107=vec2(max(pad88.r,.64*pressure88.x*flex107),flex107);
		digit_surface107(UV,UV2,plateShape107,nail,force107,hand_age91,hand_seed91,.26,
				VERTEX,NORMAL,ALBEDO,ROUGHNESS);
	}
	SPECULAR=spec*(1.-.38*contact108);
	vec3 transport89=hand_transport89(smoothstep(1.89,2.77,t),nail,max(pad88.r,trapped),footprint89(VERTEX));
	SSS_STRENGTH=transport89.x;
	SSS_TRANSMITTANCE_COLOR=vec4(1.,.217,.093,transport89.y);
	SSS_TRANSMITTANCE_DEPTH=transport89.z;
}
