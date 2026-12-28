// All dimensions in metres. Only the opposing hand uses simplified
// spans. The closer model for the five digits of this hand is retained.
uniform bool paired109=false;
uniform vec4 peer109[20];
uniform mat4 palm109;
uniform vec3 spans109=vec3(.039,.025,.048);
uniform vec4 elbow109=vec4(.0);
uniform vec4 edge109=vec4(.0);
uniform vec4 cheek109=vec4(.0);

vec4 near109(vec3 p,vec3 n){
	vec3 q=(palm109*vec4(p,1.)).xyz;
	vec4 result=bolster107(q,spans109);
	result.xyz=transpose(mat3(palm109))*result.xyz;
	for(int d=0;d<5;d++){
		vec4 a=peer109[d*4];
		for(int j=1;j<4;j++){
			vec4 b=peer109[d*4+j];
			vec4 contact=shaft105(p,a,b,-n);
			if(contact.w<result.w)result=contact;
			a=b;
		}
	}
	return result;
}

// Keep shadow and compression distinct. Soft contact yields on both
// skin surfaces while the cuff can move farther than the fingertip.
vec2 touch109(inout vec3 p,inout vec3 n,vec2 phase){
	float free_edge=phase.y>.5?smoothstep(-.26,.19,phase.x):smoothstep(.21,.54,phase.x);
	if(free_edge<=.0)return vec2(.0);
	vec4 hit=vec4(.0,.0,.0,1.);
	float give=.0;
	if(hem107.w>.0){
		hit=shaft105(p,hip107,torso107,-n);
		if(phase.y>.5){
			vec4 self_cuff=shaft105(p,hem107,cuff107,-n);
			if(self_cuff.w<hit.w)hit=self_cuff;
		}
	}
	if(paired109){
		vec4 other=near109(p,n);
		if(other.w<hit.w){
			hit=other;
			give=.44;
		}
		if(edge109.w>.0){
			vec4 cuff=shaft105(p,elbow109,edge109,-n);
			if(cuff.w<hit.w){
				hit=cuff;
				give=.24;
			}
		}
	}
	if(cheek109.w>.0){
		vec3 rel=p-cheek109.xyz;
		float radius=length(rel);
		float gap=radius-cheek109.w;
		if(gap<hit.w){
			hit=vec4(rel/max(.000001,radius),gap);
			give=.36;
		}
	}
	if(hit.w>=.016)return vec2(.0);
	float face=smoothstep(-.15,.88,-dot(n,hit.xyz))*free_edge;
	float press=face*(1.-smoothstep(-.0029,.00025,hit.w));
	float shade=face*(1.-smoothstep(.0,.016,hit.w))*(.32+.68*(1.-smoothstep(.0,.005,hit.w)));
	float distance109=clamp(.00012-hit.w,.0,.009);
	// The jacket and own cuff are already projected in limit105 for
	// digits. Deforming twice would push the fingertips off a support.
	if(give>.0 || phase.y<.5){
		p+=hit.xyz*free_edge*(distance109-min(give*distance109,.0026));
	}
	n=normalize(mix(n,-hit.xyz,.48*press));
	return vec2(shade,press);
}
