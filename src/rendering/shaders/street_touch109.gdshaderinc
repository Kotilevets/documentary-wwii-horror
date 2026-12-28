// All distances in the wearer's skeleton space. Skinning and the motion
// of the upper arm have already been applied to the incoming vertex.
uniform mat4 clasp109;
uniform float grip_scale109=1.;
uniform vec4 lip109=vec4(.0);
uniform vec3 index109=vec3(.0);
uniform vec4 partner109[20];

float clasp_skin109(inout vec3 p,inout vec3 n,mat4 source,float side){
	if(dot(clasp109[1].xyz,clasp109[1].xyz)<.5 || dot(source[1].xyz,source[1].xyz)<.01)return .0;
	vec3 q=inverse(mat3(source))*(p-source[3].xyz);
	vec3 normal=normalize(transpose(mat3(source))*n);
	float w=smoothstep(-.063,-.022,q.y);
	// Opposed hands share a curved surface in physical metres. Convert
	// each to that surface before testing, including the child's scale.
	vec3 local=(q+vec3(.0,-.024,.0147))*grip_scale109;
	float halfWidth=side>.0?.026:.038;
	float across=1.-smoothstep(halfWidth-.003,halfWidth+.006,abs(local.x));
	float span=1.-smoothstep(.043,.061,abs(local.y));
	float sheet=side*(.0017-.0027*smoothstep(.0,.028,abs(local.x)));
	float gap=local.z-sheet;
	float contact=across*span*w*(1.-smoothstep(.0,.009,gap));
	float press=min(.0,gap-.00014)*across*span;
	local.z-=press;
	local.x+=sign(local.x)*min(.001,-.15*press);
	normal=normalize(mix(normal,vec3(.0,.0,-1.),.61*contact*smoothstep(.0,.003,-press)));
	n=normalize(mix(n,mat3(clasp109)*normal,w));
	p=mix(p,clasp109[3].xyz+mat3(clasp109)*(local/grip_scale109),w);
	return contact*(.13+.25*smoothstep(-.38,.55,-normal.z));
}

// Pose the fingertip against the measured lip roll. Allow about one
// millimetre of give on each side, without depressing teeth or hair.
float hush109(inout vec3 p,inout vec3 n,vec3 forward,vec3 up,float voice, bool face){
	float weight=lip109.w;
	if(weight<=.0)return .0;
	vec3 rim=lip109.xyz-up*(.0038*voice)+forward*(.0028*voice*(1.-voice));
	if(!face){
		float loose=1.-smoothstep(.081,.158,length(p-index109));
		p+=(rim+forward*.0067-index109)*loose*weight;
	}
	vec3 v=p-rim;
	float d=dot(v,forward);
	vec3 tangent=v-forward*d;
	float r=length(tangent);
	float spread=1.-smoothstep(.007,.023,r);
	float mark=weight*spread*(1.-smoothstep(.002,.016,abs(d)));
	if(face){
		float pressure=mark*(1.-smoothstep(.003,.012,r));
		p-=forward*.00126*pressure;
		n=normalize(n-tangent*pressure*33.);
		return .39*mark;
	}
	float sink=weight*spread*clamp(-.00092-d,.0,.004);
	p+=forward*sink;
	n=normalize(mix(n,-forward,.56*smoothstep(.0,.002,sink)));
	return .31*mark*smoothstep(-.19,.7,-dot(n,forward));
}

// Different people have independent scales. The adult and child pass
// the nearest hand's four centres per digit into the recipient's frame.
float exchange109(inout vec3 p,vec3 n,float phase){
	if(partner109[0].w<.001)return .0;
	vec3 delta=vec3(.0);
	float gap=.017;
	for(int i=0;i<5;i++){
		vec4 a=partner109[4*i];
		for(int j=1;j<4;j++){
			vec4 b=partner109[4*i+j];
			vec3 v=p-closest108(p,a.xyz,b.xyz);
			float d=length(v);
			float r=b.w*(1.-.068*float(j));
			if(d-r<gap && d>.0001){
				delta=v/d;
				gap=d-r;
			}
			a=b;
		}
	}
	float press=smoothstep(-.14,.42,phase);
	p+=delta*clamp(.0004-gap,.0,.004)*press;
	return (.13+.26*smoothstep(-.28,.67,-dot(delta,n)))*(1.-smoothstep(.0,.013,gap))*press;
}

// The larger weave deforms under an approaching finger. Use the same
// bent phalanges as the hand solver and only indent the facing surface.
float weave109(inout vec3 p,inout vec3 n,bool left){
	vec4 base=ray108(4,left);
	if(base.w<.001 || distance(p,base.xyz)>.15)return .0;
	float mark=.0;
	vec3 slope=vec3(.0);
	for(int i=0;i<5;i++){
		vec4 a=ray108(i*4+1,left);
		vec4 b=ray108(i*4+3,left);
		vec3 v=closest108(p,a.xyz,b.xyz)-p;
		float d=length(v);
		float h=dot(v,n);
		float contact=(1.-smoothstep(.007,.033,d))*smoothstep(-.007,.004,h);
		if(contact>mark){
			mark=contact;
			slope=v-h*n;
		}
	}
	p-=n*(.0038*mark*mark);
	n=normalize(n+slope*(12.*mark));
	return .32*mark;
}
