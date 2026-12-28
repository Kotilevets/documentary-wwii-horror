shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
#include "res://src/rendering/shaders/skin83.gdshaderinc"
#include "res://src/rendering/shaders/body103.gdshaderinc"
#include "res://src/rendering/shaders/arms105.gdshaderinc"
uniform vec2 mirror_air103=vec2(0.);
instance uniform vec4 panel103=vec4(0.);

uniform float fear = 0.0;
uniform float blink100 = 0.;
instance uniform float wool = 0.0;
varying vec3 at;

#include "res://src/rendering/shaders/contact103.gdshaderinc"
varying float cover103;
void vertex() {
	at = VERTEX;
	if(panel103.w>.5){
		if(panel103.w<1.5 && abs(panel103.x)>.10){
			// Only the sleeve is in frame. Keep the elbow tied to the
			// jumper and let the forearm turn inward as tension rises.
			bool low105=at.y<-.419;
			vec3 root105=low105?vec3(0.,-.419,-.032):vec3(0.,-.212,-.023);
			section105(VERTEX,NORMAL,root105,vec3(0.,-1.,0.),vec3(0.,0.,1.),
					low105?.216:.207,.08+.57*fear,low105?sign(panel103.x)*.215*fear:.0,low105);
			// A slight protective bend in the reflected sleeve. The
			// mirror shows the front of the jumper towards positive Z.
			float bend106=.246*clamp(fear,.0,1.);
			vec3 pivot106=vec3(.0,-.419,-.032);
			vec2 delta106=VERTEX.yz-pivot106.yz;
			float u106=clamp((.056-delta106.x)/.112,.0,1.);
			float angle106=bend106*u106*u106*(3.-2.*u106);
			float slope106=-bend106*6.*u106*(1.-u106)/.112;
			mat2 turn106=mat2(vec2(cos(angle106),-sin(angle106)),vec2(sin(angle106),cos(angle106)));
			NORMAL.y=(NORMAL.y+slope106*delta106.x*NORMAL.z)/(1.+slope106*delta106.y);
			NORMAL.yz=turn106*NORMAL.yz;
			NORMAL=normalize(NORMAL);
			VERTEX.yz=pivot106.yz+turn106*delta106;
			elbow106(VERTEX,NORMAL,pivot106,vec3(.0,-1.,.0),vec3(.0,-cos(bend106),sin(bend106)),
					.5-.5*cos(bend106),.057,fear,-sign(panel103.x));
		}
		// In the mirror the boy faces +Z. Move the buttons with the
		// front panel while retaining each button's size and local axes.
		vec3 flip103=vec3(1.,1.,-1.);
		vec3 rest103=(panel103.w>1.5 ? panel103.xyz : VERTEX+panel103.xyz)*flip103+vec3(0.,.653,-.018);
		vec3 point103=rest103;
		vec3 normal103=NORMAL*flip103;
		chest103(point103,normal103,mirror_air103);
		if(panel103.w>1.5) VERTEX+=(point103-rest103)*flip103/vec3(.012,.012,.008);
		else {
			VERTEX+=(point103-rest103)*flip103;
			NORMAL=normal103*flip103;
		}
	}
	if(wool<=0. && COLOR.b>=.16){
		eyelids100(VERTEX,UV,UV2,blink100);
		vec3 pose100=VERTEX;
		contour92(VERTEX,NORMAL,pose100*1000.,COLOR.b);
		VERTEX+=smoothstep(.049,.091,-pose100.z)*muscles84(pose100.xy*1000.,0.,blink100,fear);
		if (pose100.y<-.072)
			throat103(VERTEX,NORMAL,pose100*1000.,mat3(1.),vec3(.0,fear,complexion87.x));
	}
	cover103=wool<=.0 && at.y<-.072 ? neck_contact103(VERTEX,collar_frame97,false) : .0;
	if(panel103.w>.5 && panel103.w<1.5){
		cover103=facing103(VERTEX,NORMAL,vec3(.0,-.153,-.002),.056,1.);
	}
}

void fragment() {
	float close89=footprint89(VERTEX);
	vec3 n = normalize(NORMAL);
	float key = max(dot(n, normalize(vec3(-0.77, 0.42, 0.34))), 0.0);
	float rim = max(dot(n, normalize(vec3(0.9, 0.4, -0.5))), 0.0);
	float detail = COLOR.r - COLOR.g;
	float hair = smoothstep(0.42, 0.48, COLOR.b) * (1.0 - smoothstep(0.56, 0.62, COLOR.b));
	float eye = smoothstep(0.66, 0.72, COLOR.b);
	float socket = length((vec2(abs(at.x), at.y) - vec2(0.042, 0.025)) * vec2(25.0, 40.0));
	float hollow = (1.0 - smoothstep(0.4, 1.18, socket)) * step(at.z, -0.035);
	float shade = 0.20 + 0.42 * key + rim * 0.28 + 0.26 * detail;
	shade *= 1.0 - (0.28 + fear * 0.64) * hollow;
	shade = mix(shade, 0.065 + 0.14 * key, hair);
	shade = mix(shade, (0.44 + detail * 0.47) * (1.0 - 0.94 * fear), eye);
	if (wool > 0.0) {
		shade = wool * (0.50 + 0.64 * key + 0.45 * rim) + 0.06 * rim;
	} else if (eye >= .5) {
		vec2 sight87=(VIEW*(mat3(VIEW_MATRIX)*mat3(MODEL_MATRIX))).xy;
		vec3 ball87=living_eye(vec3(shade),UV*1000.,vec2(0.),blink100,sign(at.x),sight87,COLOR.b);
		shade=mix(shade,sqrt(max(dot(ball87,vec3(.27,.61,.12)),0.))*(1.-.94*fear),.82*eye);
	} else {
		float front=smoothstep(.048,.09,-at.z);
		// This reflection has a painted light, independent of Forward+.
		float amount89=face_transport89(at.xy*1000.,COLOR.b,front,complexion87.x,close89).x;
		float diffuse89=max(0.,(dot(n,normalize(vec3(-.77,.42,.34)))+.32)/1.32);
		shade+=amount89*.76*(diffuse89-key)*(1.-.85*hollow);
		vec3 skin=living_skin(vec3(.3),at.xy*1000.,front,COLOR.b,at.y*1000.+42.,0.,blink100);
		float rough91=.6,shine91=.2;
		head_finish91(at*1000.,COLOR.b,step(.49,UV.x),vec3(1.),VERTEX,skin,n,rough91,shine91);
		float side91=COLOR.b<.505?1.-front:0.;
		shade=mix(shade,.21+.42*max(dot(n,normalize(vec3(-.77,.42,.34))),0.)+.28*rim,side91);
		shade*=mix(1.,clamp(dot(skin,vec3(.27,.61,.12))*3.4,.22,1.37),.68*front+.86*side91);
		vec2 incoming102=face_light102(at.xy*1000.,COLOR.b,front,complexion87.x,close89,blink100,rough91,shine91);
		vec3 lamp102=normalize(vec3(-.77,.42,.34));
		float ndl102=dot(n,lamp102);
		float half102=max(dot(n,normalize(lamp102+VIEW)),0.);
		float gleam102=pow(half102,mix(74.,9.,rough91))*max(ndl102,0.)*shine91;
		shade*=mix(1.,incoming102.x,.79-.47*max(ndl102,0.));
		shade+=.061*incoming102.y*max(-ndl102,0.)+.36*gleam102*epidermis95(at.xy*1000.,COLOR.b);
	}
	shade*=1.-.55*cover103;
	ALBEDO = vec3(pow(clamp(shade, 0.02, 0.9), 2.2));
	if(wool<=.0 && eye>=.5) ALBEDO+=(1.-.94*fear)*silver90(corneal90(
		UV*1000.,vec2(0.),blink100,COLOR.b,mat3(MODEL_MATRIX),mat3(INV_VIEW_MATRIX)*VIEW));
}
