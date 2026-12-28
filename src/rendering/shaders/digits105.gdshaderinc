// Positions come directly from Palm.path. Rebuild the palm frame after
// skinning so a change of elbow pole cannot reverse the finger hinges.
uniform vec3 hinges105[30];
uniform mat4 ray_l105;
uniform mat4 ray_r105;
uniform vec3 swing_l108=vec3(.0);
uniform vec3 swing_r108=vec3(.0);

void pivot105(inout vec3 p,inout vec3 n,vec3 anchor,float a){
	float c=cos(a), s=sin(a);
	mat2 turn=mat2(vec2(c,s),vec2(-s,c));
	p.yz=anchor.yz+turn*(p.yz-anchor.yz);
	n.yz=turn*n.yz;
}

// Fit the extensor over the four metacarpal heads. Both copies of
// a joined seam see the same material point, regardless of UV island.
void flex109(inout vec3 p,inout vec3 n,float side,vec2 tension){
	float x=p.x*side;
	float k=clamp(floor(x/.0184+2.),.0,3.);
	float flex=clamp(mix(min(tension.x,tension.y),max(tension.x,tension.y),k/3.),.0,1.);
	float y=k==0.?.027:k==1.?.029:k==2.?.026:.019;
	vec2 d=vec2(x-(k-1.5)*.0184,p.y-y+.0036*flex);
	vec2 width=vec2(.0079-.0016*flex,.013-.002*flex);
	vec2 t=d/width;
	float rise=.0036*flex*smoothstep(.002,.011,p.z)*exp(-dot(t,t));
	p.z+=rise;
	n.xy+=2.*rise*(t/width)*vec2(side,1.);
	// Opposing the thumb brings the belly inwards across the palm.
	// The narrower crease moves with it. Keep the heel under the cuff.
	float drive=clamp(.65*tension.x+.35*tension.y,.0,1.);
	float ramp=smoothstep(-.046,-.024,p.y)*(1.-smoothstep(-.007,.014,p.y));
	float a=(x+.019+.33*(p.y+.017)-.003*drive)/.011;
	float pad=drive*ramp*smoothstep(.002,.013,-p.z)*exp(-a*a);
	p.z-=.0028*pad;
	p.x+=side*.0025*pad;
	n.x+=.51*a*pad*side;
	n=normalize(n);
}

void fingers105(inout vec3 p,inout vec3 n,vec4 chart,float tag,vec3 drive){
	mat4 ray=tag<0.?ray_l105:ray_r105;
	if(dot(ray[1].xyz,ray[1].xyz)<.01) return;
	mat3 axes=mat3(ray);
	vec3 q=inverse(axes)*(p-ray[3].xyz);
	vec3 normal=transpose(axes)*n;
	float side=sign(tag);
	vec2 tension=drive.xy/vec2(.018,.014);
	flex109(q,normal,side,tension);
	if(chart.w>.5 && chart.z>-.15){
		int digit=clamp(int(chart.w+.5)-1,0,4);
		bool thumb=digit==4;
		int first=(abs(tag)>3.5?15:0)+digit*3;
		float rank=thumb?.41:float(digit)/3.;
		float flex=mix(tension.y,tension.x,tension.x>tension.y?rank:1.-rank);
		float load=flex*mix(.81,1.08,rank);
		// Traverse tip to base. The nail and the end cap are rigid and a
		// narrow zone over each crease blends into the proximal segment.
		vec3 angle=thumb?vec3(.21,.17,.13):vec3(.37,.54,.29);
		vec3 weight=smoothstep(vec3(-.25,.68,1.69),vec3(.32,1.31,2.29),vec3(chart.z));
		vec3 bend=-angle*weight*mix(load,flex,.32);
		pivot105(q,normal,hinges105[first+2],bend.z);
		pivot105(q,normal,hinges105[first+1],bend.y);
		vec3 base=hinges105[first];
		base.x*=side;
		pivot105(q,normal,base,bend.x);
		float swing=(thumb?-.35:(rank-.5)*.117)*side*flex*weight.x;
		float c=cos(swing), s=sin(swing);
		mat2 fan=mat2(vec2(c,s),vec2(-s,c));
		q.xy=base.xy+fan*(q.xy-base.xy);
		normal.xy=fan*normal.xy;
	}else if(chart.w<-.5){
		// Extensors stand out slightly on the back of a loaded hand.
		float x=fract(q.x/.0184)-.5;
		float band=smoothstep(-.044,-.009,q.y)*(1.-smoothstep(.007,.032,q.y));
		float rise=.00085*abs(tension.x)*band*smoothstep(.002,.013,q.z);
		float ridge=exp(-19.*x*x);
		q.z+=rise*ridge;
		normal.x+=rise*ridge*38.*x/.0184;
	}
	vec3 lag108=(tag<.0?swing_l108:swing_r108)*smoothstep(-.057,-.028,q.y);
	pivot105(q,normal,vec3(.0,-.041,.0),lag108.x);
	vec2 wave108=sin(lag108.yz),cos108=cos(lag108.yz);
	mat2 roll108=mat2(vec2(cos108.x,-wave108.x),vec2(wave108.x,cos108.x));
	mat2 side108=mat2(vec2(cos108.y,wave108.y),vec2(-wave108.y,cos108.y));
	q.xz=roll108*q.xz;
	normal.xz=roll108*normal.xz;
	q.xy=side108*(q.xy+vec2(.0,.041))-vec2(.0,.041);
	normal.xy=side108*normal.xy;
	p=ray[3].xyz+axes*q;
	n=normalize(transpose(inverse(axes))*normal);
}
