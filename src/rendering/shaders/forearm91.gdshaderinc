#include "res://src/rendering/shaders/hand_maps91.gdshaderinc"

// The brush and elbow pivots each use their own bind-space millimetres.
// Reflect only the proximal dorsal strip across the arm. No palmar lines,
// knuckle peaks, pads or nail plates above the cuff.
uniform float arm_age91 = .18;
void forearm91(vec3 mm, vec3 point, inout vec3 normal, inout vec3 tint, inout float finish) {
	float across = .88*sin(.027*mm.x+.024*mm.z+.31*sin(.046*mm.y));
	float wrist = .261+.173*sin(.055*mm.y-.025*mm.x+.018*mm.z);
	hand_maps91(vec2(across,1.),vec2(wrist,-1.),arm_age91,0.,point,normal,tint,finish);
}

// Superficial vessels in unrolled bind-space millimetres. A shorter
// tributary joins the main vessel above the wrist. The half-plane
// masks keep the same trace from appearing on the opposite surface.
float strand106(float distance106,float radius106){
	float u=distance106/radius106;
	float v=max(.0,1.-u*u);
	return v*v*v;
}

void vessels106(vec3 mm,vec3 point,inout vec3 n,inout vec3 tint,inout float finish,vec3 state106){
	float t=mm.y;
	float phase106=hand_seed91*.73+state106.z*.97;
	float main106=mm.x+8.+4.*sin(.035*t+phase106)+1.2*sin(.088*t+.67);
	float fork106=main106-.24*max(.0,t-135.)+1.6*sin(.049*(t-135.));
	float a=strand106(main106,4.35)*smoothstep(5.,22.,mm.z);
	float b=strand106(fork106,3.35)*smoothstep(7.,20.,mm.z)*smoothstep(135.,156.,t);
	float c=strand106(mm.z-4.+6.*sin(.028*t-phase106),3.96)*smoothstep(10.,25.,-mm.x);
	float px=length(fwidth(mm))*.58;
	float fade=smoothstep(-22.,42.,t)*(1.-smoothstep(262.,298.,t));
	fade*=1.-smoothstep(1.1,4.1,px);
	float vessel=max(a,.81*b)+.76*c;
	float strength=fade*(.37+.53*arm_age91+.23*state106.x+.49*state106.y);
	float height106=.39*strength*vessel;
	vec3 u=dFdx(point)*1000.;
	vec3 v=dFdy(point)*1000.;
	vec3 tx=cross(v,n);
	vec3 ty=cross(n,u);
	float volume=dot(tx,u);
	vec3 slope106=tx*dFdx(height106)+ty*dFdy(height106);
	n=normalize(n-sign(volume)*slope106/max(.05,abs(volume)));
	tint*=vec3(1.)-strength*vessel*vec3(.132,.043,.009);
	finish=clamp(finish-.023*strength*vessel,.18,.94);
}
