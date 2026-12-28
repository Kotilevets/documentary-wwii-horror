// Distances stay in the wrist frame of the surface being drawn. Convert
// the opposing field's gradient and its distance together under scale.
uniform mat4 peer109;
uniform vec4 peerPads109[15];
uniform float pressure109 = .0;
uniform mat4 bodyFrame109;
uniform vec4 body109 = vec4(.0);

vec4 local109(vec4 hit,mat4 into){
	vec3 slope=transpose(mat3(into))*hit.xyz;
	float scale109=max(.00001,length(slope));
	return vec4(slope/scale109,hit.w/scale109);
}

// A rounded palm cross section, heel, thenar eminence and five tapered
// chains. The heel of the thumb joins the first metacarpal partway up.
vec4 palm109(vec3 p,vec3 thumb){
	vec3 q=(p-vec3(.0,-.8,-34.))/vec3(34.,16.,43.);
	vec3 q2=q*q;
	float level=dot(q2,q2);
	vec3 grad=q2*q/vec3(34.,16.,43.);
	float size109=length(grad);
	vec4 arch109=size109<.00001?vec4(.0,1.,.0,-16.):
			vec4(grad/size109,(level-pow(max(.0000001,level),.75))/size109);
	vec4 thenar=link88(p,vec4(-16.,-4.,-19.,14.1),
			vec4(mix(vec3(-27.,-10.,-35.),thumb,.45),12.8));
	return arch109.w<thenar.w?arch109:thenar;
}

vec4 visitor109(vec3 p){
	vec3 q=(peer109*vec4(p,1.)).xyz;
	vec4 best=palm109(q,peerPads109[12].xyz);
	for(int i=0;i<5;i++){
		int k=i*3;
		vec4 a=link88(q,roots108[i],peerPads109[k]);
		vec4 b=link88(q,peerPads109[k],peerPads109[k+1]);
		vec4 c=link88(q,peerPads109[k+1],peerPads109[k+2]);
		if(a.w<best.w)best=a;
		if(b.w<best.w)best=b;
		if(c.w<best.w)best=c;
	}
	return local109(best,peer109);
}

// Both partners approach the same equal-distance surface. Splitting
// the correction stops a pair of opposed fingers opening a second gap.
// The warm rim rolls out sideways as the pads flatten under pressure.
vec3 yield109(vec3 p,int own,vec4 hit,vec3 n,float softness,float pulp,
		inout vec3 response,inout vec3 normal109){
	if(hit.w>13.)return vec3(.0);
	vec4 localHit=own<0?palm109(p,pads88[12].xyz):chain108(p,own,false);
	float delta=localHit.w-hit.w+.14;
	vec3 slope=hit.xyz-localHit.xyz;
	float l2=dot(slope,slope);
	vec3 retreat=l2>.32?slope*max(.0,delta)/l2:-localHit.xyz*max(.0,delta);
	float limit=own<0?2.45:4.7;
	retreat*=min(1.,limit/max(.0001,length(retreat)))*smoothstep(.0,.63,pressure109);
	float facing=smoothstep(-.16,.83,-dot(n,hit.xyz))*pressure109;
	float shade=facing*(1.-smoothstep(.0,13.,hit.w));
	response.x=max(response.x,.21*shade);
	// Compression is bilateral. Pass the residual gap to the soft pad
	// model without applying its one-sided solid stop a second time.
	hit.w=max(.10,hit.w+dot(hit.xyz,retreat));
	vec3 roll=cushion107(hit,n,pressure109,softness,pulp,response,normal109);
	return retreat+.56*roll;
}

vec3 body_stop109(vec3 p,vec3 n,float softness,float pulp,
		inout vec3 response,inout vec3 normal109){
	vec4 hit=prop107((bodyFrame109*vec4(p,1.)).xyz,body109.xyz,-1,.0);
	hit=local109(hit,bodyFrame109);
	if(hit.w>=8.)return vec3(.0);
	// Cloth yields through a thicker layer than a cheek. Its thread
	// pile carries part of the load before the full fingertip settles.
	float give=body109.w<.0?1.64:.76;
	float depth=max(.0,-hit.w);
	hit.w+=give*(1.-exp(-depth/give));
	float fraction=body109.w<.0?.65:.84;
	return cushion107(hit,n,abs(body109.w),softness*fraction,pulp,response,normal109);
}
